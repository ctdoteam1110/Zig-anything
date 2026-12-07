import { LOCALES, type Locale, type LocaleInfo, type Messages } from './types';
import { LOCALE_SEO, OG_IMAGE_VERSION, SITE_BASE_URL } from './meta';
import { en } from './en';

const STORAGE_KEY = 'zig-anything-lang';

const messageCache = new Map<Locale, Messages>([['en', en]]);

export { LOCALES, type Locale, type LocaleInfo, type Messages };

function computeSiteRootUrl(): string {
  if (typeof window === 'undefined' || typeof document === 'undefined') {
    return '/';
  }
  const meta = document.querySelector<HTMLMetaElement>('meta[name="zig-root-prefix"]');
  const prefix = meta?.content?.trim() || './';
  try {
    return new URL(prefix, window.location.href).href;
  } catch {
    return window.location.href;
  }
}

const SITE_ROOT_URL = computeSiteRootUrl();

export function assetUrl(relativePath: string): string {
  const clean = relativePath.replace(/^\.?\//, '');
  if (typeof window === 'undefined') {
    return `./${clean}`;
  }
  try {
    return new URL(clean, SITE_ROOT_URL).href;
  } catch {
    return `./${clean}`;
  }
}

export function getLocaleInfo(locale: Locale): LocaleInfo {
  return LOCALES.find((item) => item.code === locale) ?? LOCALES[0];
}

export function normalizeLocale(raw: string | null | undefined): Locale | null {
  if (!raw) return null;
  const lower = raw.trim().toLowerCase();
  if (lower === 'en' || lower.startsWith('en-')) return 'en';
  if (lower === 'vi' || lower.startsWith('vi-')) return 'vi';
  if (lower === 'ja' || lower.startsWith('ja-')) return 'ja';
  if (lower === 'ko' || lower.startsWith('ko-')) return 'ko';
  if (lower === 'zh' || lower.startsWith('zh-')) return 'zh';
  return null;
}

export function detectLocaleFromPath(pathname: string): Locale | null {
  const segments = pathname.split('/').filter(Boolean);
  for (let i = segments.length - 1; i >= 0; i -= 1) {
    const seg = segments[i];
    if (seg === 'index.html') continue;
    const matched = LOCALES.find((item) => item.pathSegment !== '' && item.pathSegment === seg);
    return matched ? matched.code : null;
  }
  return null;
}

export function detectInitialLocale(): Locale {
  if (typeof window === 'undefined') return 'en';
  try {
    const pathLocale = detectLocaleFromPath(window.location.pathname);
    if (pathLocale) return pathLocale;

    const params = new URLSearchParams(window.location.search);
    const queryLocale = normalizeLocale(params.get('lang'));
    if (queryLocale) return queryLocale;

    const stored = normalizeLocale(window.localStorage.getItem(STORAGE_KEY));
    if (stored) return stored;

    const navList = Array.isArray(navigator.languages) && navigator.languages.length > 0
      ? navigator.languages
      : [navigator.language];
    for (const candidate of navList) {
      const matched = normalizeLocale(candidate);
      if (matched) return matched;
    }
  } catch {
    // Ignore storage/location access issues
  }
  return 'en';
}

export async function loadMessages(locale: Locale): Promise<Messages> {
  const cached = messageCache.get(locale);
  if (cached) return cached;

  let loaded: Messages;
  switch (locale) {
    case 'vi':
      loaded = (await import('./vi')).vi;
      break;
    case 'ja':
      loaded = (await import('./ja')).ja;
      break;
    case 'ko':
      loaded = (await import('./ko')).ko;
      break;
    case 'zh':
      loaded = (await import('./zh')).zh;
      break;
    default:
      loaded = en;
      break;
  }
  messageCache.set(locale, loaded);
  return loaded;
}

function upsertMeta(selector: string, createAttr: 'name' | 'property', key: string, content: string): void {
  let el = document.querySelector<HTMLMetaElement>(selector);
  if (!el) {
    el = document.createElement('meta');
    el.setAttribute(createAttr, key);
    document.head.appendChild(el);
  }
  el.content = content;
}

function upsertLink(selector: string, rel: string, href: string): void {
  let el = document.querySelector<HTMLLinkElement>(selector);
  if (!el) {
    el = document.createElement('link');
    el.rel = rel;
    document.head.appendChild(el);
  }
  el.href = href;
}

export function applyDocumentMeta(locale: Locale, messages: Messages): void {
  if (typeof document === 'undefined') return;
  const info = getLocaleInfo(locale);
  const seo = LOCALE_SEO[locale];
  const canonical = `${SITE_BASE_URL}${info.pathSegment ? `${info.pathSegment}/` : ''}`;
  const ogImageUrl = `${SITE_BASE_URL}${info.ogImage}?v=${OG_IMAGE_VERSION}`;

  document.documentElement.lang = info.htmlLang;
  document.title = messages.metaTitle;
  upsertMeta('meta[name="description"]', 'name', 'description', messages.metaDescription);
  upsertMeta('meta[name="keywords"]', 'name', 'keywords', seo.keywords.join(', '));
  upsertLink('link[rel="canonical"]', 'canonical', canonical);

  upsertMeta('meta[property="og:title"]', 'property', 'og:title', messages.metaTitle);
  upsertMeta('meta[property="og:description"]', 'property', 'og:description', messages.metaDescription);
  upsertMeta('meta[property="og:url"]', 'property', 'og:url', canonical);
  upsertMeta('meta[property="og:locale"]', 'property', 'og:locale', info.ogLocale);
  upsertMeta('meta[property="og:image"]', 'property', 'og:image', ogImageUrl);
  upsertMeta('meta[property="og:image:secure_url"]', 'property', 'og:image:secure_url', ogImageUrl);
  upsertMeta('meta[property="og:image:alt"]', 'property', 'og:image:alt', seo.ogImageAlt);

  upsertMeta('meta[name="twitter:title"]', 'name', 'twitter:title', messages.metaTitle);
  upsertMeta('meta[name="twitter:description"]', 'name', 'twitter:description', messages.metaDescription);
  upsertMeta('meta[name="twitter:url"]', 'name', 'twitter:url', canonical);
  upsertMeta('meta[name="twitter:image"]', 'name', 'twitter:image', ogImageUrl);
  upsertMeta('meta[name="twitter:image:alt"]', 'name', 'twitter:image:alt', seo.ogImageAlt);
}

export function persistAndSyncLocaleUrl(locale: Locale): void {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(STORAGE_KEY, locale);
  } catch {
    // Ignore storage quota / privacy mode errors
  }

  try {
    const info = getLocaleInfo(locale);
    const rootUrl = new URL(SITE_ROOT_URL);
    const currentUrl = new URL(window.location.href);
    const targetPath = info.pathSegment ? `${rootUrl.pathname}${info.pathSegment}/` : rootUrl.pathname;
    const params = new URLSearchParams(currentUrl.search);
    params.delete('lang');
    const search = params.toString();
    const nextUrl = `${targetPath}${search ? `?${search}` : ''}${currentUrl.hash}`;
    window.history.replaceState(null, '', nextUrl);
  } catch {
    // Ignore history replaceState errors in sandboxes
  }
}
