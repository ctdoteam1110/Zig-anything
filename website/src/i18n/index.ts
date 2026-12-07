import { LOCALES, type Locale, type LocaleInfo, type Messages } from './types';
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

export function applyDocumentMeta(locale: Locale, messages: Messages): void {
  if (typeof document === 'undefined') return;
  const info = getLocaleInfo(locale);
  document.documentElement.lang = info.htmlLang;
  document.title = messages.metaTitle;
  const desc = document.querySelector<HTMLMetaElement>('meta[name="description"]');
  if (desc) {
    desc.content = messages.metaDescription;
  }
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
