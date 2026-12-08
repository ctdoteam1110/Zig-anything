import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig, type Plugin, type ResolvedConfig } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';
import { LOCALES, type LocaleInfo } from './src/i18n/types';
import {
  LOCALE_SEO,
  OG_IMAGE_VERSION,
  RELEASE_URL,
  REPO_URL,
  SITE_BASE_URL,
  type LocaleSeoMeta,
} from './src/i18n/meta';

const LASTMOD_DATE = '2026-12-08';

function escapeHtml(raw: string): string {
  return raw
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

function escapeXml(raw: string): string {
  return escapeHtml(raw).replaceAll("'", '&apos;');
}

function localeCanonical(item: LocaleInfo): string {
  return `${SITE_BASE_URL}${item.pathSegment ? `${item.pathSegment}/` : ''}`;
}

function buildJsonLd(item: LocaleInfo, seo: LocaleSeoMeta): string {
  const canonical = localeCanonical(item);
  const ogImageUrl = `${SITE_BASE_URL}${item.ogImage}?v=${OG_IMAGE_VERSION}`;

  const breadcrumbItems = item.pathSegment
    ? [
        {
          '@type': 'ListItem',
          position: 1,
          name: 'Zig Anything',
          item: SITE_BASE_URL,
        },
        {
          '@type': 'ListItem',
          position: 2,
          name: item.nativeName,
          item: canonical,
        },
      ]
    : [
        {
          '@type': 'ListItem',
          position: 1,
          name: 'Zig Anything',
          item: SITE_BASE_URL,
        },
      ];

  const graph = [
    {
      '@type': 'WebSite',
      '@id': `${SITE_BASE_URL}#website`,
      url: SITE_BASE_URL,
      name: 'Zig Anything',
      alternateName: 'zig-anything',
      description: LOCALE_SEO.en.description,
      inLanguage: LOCALES.map((l) => l.htmlLang),
    },
    {
      '@type': 'WebPage',
      '@id': `${canonical}#webpage`,
      url: canonical,
      name: seo.title,
      headline: seo.headline,
      description: seo.description,
      inLanguage: item.htmlLang,
      isPartOf: { '@id': `${SITE_BASE_URL}#website` },
      about: { '@id': `${SITE_BASE_URL}#software` },
      mainEntity: { '@id': `${SITE_BASE_URL}#software` },
      primaryImageOfPage: {
        '@type': 'ImageObject',
        url: ogImageUrl,
        width: 1200,
        height: 630,
        caption: seo.ogImageAlt,
      },
      breadcrumb: { '@id': `${canonical}#breadcrumb` },
    },
    {
      '@type': 'SoftwareApplication',
      '@id': `${SITE_BASE_URL}#software`,
      name: 'Zig Anything',
      alternateName: 'zig-anything',
      applicationCategory: 'DeveloperApplication',
      applicationSubCategory: 'Build & Behavioral Verification Tool',
      operatingSystem: 'Linux, macOS, Windows',
      softwareVersion: '0.1.0',
      license: 'https://opensource.org/license/mit',
      url: SITE_BASE_URL,
      downloadUrl: RELEASE_URL,
      codeRepository: REPO_URL,
      inLanguage: item.htmlLang,
      description: seo.description,
      screenshot: ogImageUrl,
      isAccessibleForFree: true,
      offers: {
        '@type': 'Offer',
        price: '0',
        priceCurrency: 'USD',
        availability: 'https://schema.org/InStock',
      },
      featureList: [
        'Pure Zig 0.16.0 CLI with zero Cargo or Rust dependencies',
        '32-tool MCP stdio server for coding agents',
        'SHA-256 recorded ground truth (cases.jsonl and recorded-from.json)',
        '14-point automated anti-cheat and behavioral verification gate',
        '38/38 adversarial selftest across 13 planted fault classes',
        'wasm32-freestanding and C-ABI shared library bridges',
        'Reversible per-unit kill switch (ZIG_ANYTHING_UNIT_<NAME>=original) and byte-for-byte disable',
      ],
    },
    {
      '@type': 'SoftwareSourceCode',
      '@id': `${SITE_BASE_URL}#source`,
      name: 'zig-anything',
      codeRepository: REPO_URL,
      programmingLanguage: 'Zig',
      runtimePlatform: 'Zig 0.16.0+',
      license: 'https://opensource.org/license/mit',
      targetProduct: { '@id': `${SITE_BASE_URL}#software` },
    },
    {
      '@type': 'HowTo',
      '@id': `${canonical}#howto`,
      name: seo.howToName,
      description: seo.noscriptLead,
      inLanguage: item.htmlLang,
      tool: [
        { '@type': 'HowToTool', name: 'Zig 0.16.0+' },
        { '@type': 'HowToTool', name: 'zig-anything CLI / MCP' },
      ],
      step: seo.howToSteps.map((step, idx) => ({
        '@type': 'HowToStep',
        position: idx + 1,
        name: step.name,
        text: step.text,
      })),
    },
    {
      '@type': 'FAQPage',
      '@id': `${canonical}#faq`,
      inLanguage: item.htmlLang,
      mainEntity: seo.faq.map((entry) => ({
        '@type': 'Question',
        name: entry.question,
        acceptedAnswer: {
          '@type': 'Answer',
          text: entry.answer,
        },
      })),
    },
    {
      '@type': 'BreadcrumbList',
      '@id': `${canonical}#breadcrumb`,
      itemListElement: breadcrumbItems,
    },
  ];

  return JSON.stringify({ '@context': 'https://schema.org', '@graph': graph }).replaceAll('<', '\\u003c');
}

function buildStaticFallbackHtml(item: LocaleInfo, seo: LocaleSeoMeta): string {
  const stepsHtml = seo.howToSteps
    .map((step) => `          <li><strong>${escapeHtml(step.name)}</strong>: ${escapeHtml(step.text)}</li>`)
    .join('\n');

  const faqHtml = seo.faq
    .map(
      (entry) =>
        `          <dt><strong>${escapeHtml(entry.question)}</strong></dt>\n          <dd>${escapeHtml(entry.answer)}</dd>`
    )
    .join('\n');

  const localeLinks = LOCALES.map(
    (loc) => `<a href="${localeCanonical(loc)}" style="color:#7dd3fc;margin-right:12px;">${escapeHtml(loc.nativeName)}</a>`
  ).join('');

  return [
    '<main style="background:#09283b;color:#e8eff5;font-family:system-ui,-apple-system,sans-serif;max-width:960px;margin:0 auto;padding:32px 24px;line-height:1.6;">',
    `      <header style="border-bottom:1px solid rgba(232,239,245,0.28);padding-bottom:16px;margin-bottom:24px;">`,
    `        <p style="font-family:monospace;font-size:13px;color:#e9a82a;margin:0 0 8px;">zig-anything · Pure Zig 0.16.0 · Zero Cargo · Release v0.1.0 · MIT</p>`,
    `        <h1 style="font-size:32px;line-height:1.15;margin:0 0 12px;">${escapeHtml(seo.headline)}</h1>`,
    `        <p style="margin:0;color:#cfe0ee;">${escapeHtml(seo.noscriptLead)}</p>`,
    `      </header>`,
    `      <section style="margin-bottom:24px;">`,
    `        <h2 style="font-size:20px;margin:0 0 8px;">Verified Demos &amp; Adversarial Selftest</h2>`,
    `        <ul>`,
    `          <li><strong>demo/fuzzy-zig</strong> — TypeScript (fuzzy.ts) to wasm32-freestanding: 40/40 exact, 50/50 held-out, 14/14 PASS (0.06x single call, batch-recommended).</li>`,
    `          <li><strong>demo/colorsys-zig</strong> — Python (colorsys_demo.py) to Host DLL/SO + ctypes: 80/80 exact, 100/100 held-out, 14/14 PASS (0.02x single call, batch-recommended).</li>`,
    `          <li><strong>demo/c-math-zig</strong> — C (vec_math.c) to Direct C ABI (-ffp-contract=off): 80/80 exact, 100/100 held-out, 14/14 PASS (0.36x single call, batch-recommended).</li>`,
    `          <li><strong>zig-anything selftest</strong> — 38/38 planted fault and tamper classes caught across TS, Python, and C (0 unexpected).</li>`,
    `        </ul>`,
    `      </section>`,
    `      <section style="margin-bottom:24px;">`,
    `        <h2 style="font-size:20px;margin:0 0 8px;">${escapeHtml(seo.howToName)}</h2>`,
    `        <ol>`,
    stepsHtml,
    `        </ol>`,
    `      </section>`,
    `      <section style="margin-bottom:24px;">`,
    `        <h2 style="font-size:20px;margin:0 0 8px;">FAQ</h2>`,
    `        <dl>`,
    faqHtml,
    `        </dl>`,
    `      </section>`,
    `      <footer style="border-top:1px solid rgba(232,239,245,0.28);padding-top:16px;font-size:14px;">`,
    `        <nav aria-label="Languages and References">`,
    `          <div style="margin-bottom:8px;">${localeLinks}</div>`,
    `          <div>`,
    `            <a href="${SITE_BASE_URL}llms.txt" style="color:#e9a82a;margin-right:12px;">llms.txt</a>`,
    `            <a href="${SITE_BASE_URL}llms-full.txt" style="color:#e9a82a;margin-right:12px;">llms-full.txt</a>`,
    `            <a href="${REPO_URL}" style="color:#cfe0ee;margin-right:12px;">GitHub Repository</a>`,
    `            <a href="${RELEASE_URL}" style="color:#cfe0ee;">Release v0.1.0</a>`,
    `          </div>`,
    `        </nav>`,
    `      </footer>`,
    '    </main>',
  ].join('\n');
}

function buildSitemapXml(): string {
  const urls = LOCALES.map((item) => {
    const canonical = localeCanonical(item);
    const seo = LOCALE_SEO[item.code];
    const ogImageUrl = `${SITE_BASE_URL}${item.ogImage}`;
    const priority = item.code === 'en' ? '1.0' : '0.9';

    const xhtmlLinks = [
      ...LOCALES.map(
        (alt) => `    <xhtml:link rel="alternate" hreflang="${alt.hrefLang}" href="${localeCanonical(alt)}" />`
      ),
      `    <xhtml:link rel="alternate" hreflang="x-default" href="${SITE_BASE_URL}" />`,
    ].join('\n');

    return [
      '  <url>',
      `    <loc>${canonical}</loc>`,
      `    <lastmod>${LASTMOD_DATE}</lastmod>`,
      '    <changefreq>weekly</changefreq>',
      `    <priority>${priority}</priority>`,
      xhtmlLinks,
      '    <image:image>',
      `      <image:loc>${ogImageUrl}</image:loc>`,
      `      <image:title>${escapeXml(seo.title)}</image:title>`,
      `      <image:caption>${escapeXml(seo.ogImageAlt)}</image:caption>`,
      '    </image:image>',
      '  </url>',
    ].join('\n');
  }).join('\n');

  return [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<?xml-stylesheet type="text/xsl" href="sitemap.xsl"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"',
    '        xmlns:xhtml="http://www.w3.org/1999/xhtml"',
    '        xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">',
    urls,
    '</urlset>',
    '',
  ].join('\n');
}

function emitLocaleHtmlPages(): Plugin {
  const rootDir = dirname(fileURLToPath(import.meta.url));
  let outDir = resolve(rootDir, 'dist');

  return {
    name: 'zig-anything-emit-locale-html',
    apply: 'build',
    configResolved(config: ResolvedConfig) {
      outDir = resolve(config.root, config.build.outDir);
    },
    closeBundle() {
      const baseHtmlPath = resolve(outDir, 'index.html');
      const templateHtml = readFileSync(baseHtmlPath, 'utf8');

      const hreflangTags = [
        ...LOCALES.map((item) => {
          const href = localeCanonical(item);
          return `    <link rel="alternate" hreflang="${item.hrefLang}" href="${href}" />`;
        }),
        `    <link rel="alternate" hreflang="x-default" href="${SITE_BASE_URL}" />`,
        `    <link rel="alternate" type="text/plain" title="LLMs.txt" href="${SITE_BASE_URL}llms.txt" />`,
      ].join('\n');

      for (const item of LOCALES) {
        const seo = LOCALE_SEO[item.code];
        const prefix = item.pathSegment ? '../' : './';
        const canonical = localeCanonical(item);
        const ogImageUrl = `${SITE_BASE_URL}${item.ogImage}?v=${OG_IMAGE_VERSION}`;
        const alternateOgLocales = LOCALES.filter((other) => other.code !== item.code)
          .map((other) => `    <meta property="og:locale:alternate" content="${other.ogLocale}" />`)
          .join('\n');

        let html = templateHtml
          .replace(/<html lang="[^"]*">/, `<html lang="${item.htmlLang}">`)
          .replace(
            /<meta\s+name="zig-root-prefix"\s+content="[^"]*"\s*\/?>/,
            `<meta name="zig-root-prefix" content="${prefix}" />`
          )
          .replace(
            /<meta\s+name="description"[\s\S]*?\/?>/,
            `<meta\n      name="description"\n      content="${escapeHtml(seo.description)}"\n    />`
          )
          .replace(/<title>[\s\S]*?<\/title>/, `<title>${escapeHtml(seo.title)}</title>`)
          .replaceAll('href="./favicon.ico"', `href="${prefix}favicon.ico"`)
          .replaceAll('href="./logo.svg"', `href="${prefix}logo.svg"`)
          .replaceAll('href="./apple-touch-icon.png"', `href="${prefix}apple-touch-icon.png"`)
          .replaceAll('href="./manifest.webmanifest"', `href="${prefix}manifest.webmanifest"`)
          .replaceAll('src="./assets/', `src="${prefix}assets/`)
          .replaceAll('href="./assets/', `href="${prefix}assets/`);

        const jsonLd = buildJsonLd(item, seo);

        const seoBlock = [
          `    <meta name="keywords" content="${escapeHtml(seo.keywords.join(', '))}" />`,
          `    <link rel="canonical" href="${canonical}" />`,
          hreflangTags,
          `    <meta property="og:type" content="website" />`,
          `    <meta property="og:site_name" content="Zig Anything" />`,
          `    <meta property="og:title" content="${escapeHtml(seo.title)}" />`,
          `    <meta property="og:description" content="${escapeHtml(seo.description)}" />`,
          `    <meta property="og:url" content="${canonical}" />`,
          `    <meta property="og:locale" content="${item.ogLocale}" />`,
          alternateOgLocales,
          `    <meta property="og:image" content="${ogImageUrl}" />`,
          `    <meta property="og:image:secure_url" content="${ogImageUrl}" />`,
          `    <meta property="og:image:type" content="image/png" />`,
          `    <meta property="og:image:width" content="1200" />`,
          `    <meta property="og:image:height" content="630" />`,
          `    <meta property="og:image:alt" content="${escapeHtml(seo.ogImageAlt)}" />`,
          `    <meta name="twitter:card" content="summary_large_image" />`,
          `    <meta name="twitter:title" content="${escapeHtml(seo.title)}" />`,
          `    <meta name="twitter:description" content="${escapeHtml(seo.description)}" />`,
          `    <meta name="twitter:url" content="${canonical}" />`,
          `    <meta name="twitter:image" content="${ogImageUrl}" />`,
          `    <meta name="twitter:image:alt" content="${escapeHtml(seo.ogImageAlt)}" />`,
          `    <script type="application/ld+json">${jsonLd}</script>`,
        ].join('\n');

        html = html
          .replace('  </head>', `${seoBlock}\n  </head>`)
          .replace('<div id="root"></div>', `<div id="root">\n    ${buildStaticFallbackHtml(item, seo)}\n    </div>`);

        const targetPath = item.pathSegment
          ? resolve(outDir, item.pathSegment, 'index.html')
          : baseHtmlPath;
        mkdirSync(dirname(targetPath), { recursive: true });
        writeFileSync(targetPath, html, 'utf8');
      }

      writeFileSync(resolve(outDir, 'sitemap.xml'), buildSitemapXml(), 'utf8');
    },
  };
}

export default defineConfig({
  base: './',
  plugins: [tailwindcss(), react(), emitLocaleHtmlPages()],
});
