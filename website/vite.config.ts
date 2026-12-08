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
    '<?xml-stylesheet type="text/css" href="sitemap.css"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"',
    '        xmlns:xhtml="http://www.w3.org/1999/xhtml"',
    '        xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">',
    urls,
    '</urlset>',
    '',
  ].join('\n');
}

function buildSitemapTxt(): string {
  return [...LOCALES.map((item) => localeCanonical(item)), `${SITE_BASE_URL}sitemap/`, ''].join('\n');
}

function buildAtomFeedXml(): string {
  const updatedIso = `${LASTMOD_DATE}T00:00:00Z`;
  const localeEntries = LOCALES.map((item) => {
    const canonical = localeCanonical(item);
    const seo = LOCALE_SEO[item.code];
    return [
      '  <entry>',
      `    <id>${escapeXml(canonical)}</id>`,
      `    <title>${escapeXml(seo.title)}</title>`,
      `    <link rel="alternate" type="text/html" hreflang="${escapeXml(item.hrefLang)}" href="${escapeXml(canonical)}" />`,
      `    <updated>${updatedIso}</updated>`,
      `    <summary type="text">${escapeXml(seo.description)}</summary>`,
      '  </entry>',
    ].join('\n');
  });

  const releaseEntry = [
    '  <entry>',
    `    <id>${escapeXml(RELEASE_URL)}</id>`,
    '    <title>Zig Anything Release v0.1.0 — Pure Zig 0.16.0 CLI &amp; 32-Tool MCP Server</title>',
    `    <link rel="alternate" type="text/html" href="${escapeXml(RELEASE_URL)}" />`,
    `    <updated>${updatedIso}</updated>`,
    '    <summary type="text">Prebuilt archives for Linux x86_64, macOS arm64, and Windows x86_64 with SHA256SUMS.txt, 14-point anti-cheat gate, and 38/38 selftest.</summary>',
    '  </entry>',
  ].join('\n');

  return [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<feed xmlns="http://www.w3.org/2005/Atom">',
    `  <id>${escapeXml(SITE_BASE_URL)}</id>`,
    '  <title>Zig Anything — Localized Documentation &amp; Release Feed</title>',
    '  <subtitle>Port to Zig 0.16+ with your coding agent and prove behavior matches.</subtitle>',
    `  <link rel="self" type="application/atom+xml" href="${escapeXml(`${SITE_BASE_URL}feed.xml`)}" />`,
    `  <link rel="alternate" type="text/html" href="${escapeXml(SITE_BASE_URL)}" />`,
    `  <updated>${updatedIso}</updated>`,
    '  <author><name>zig-anything contributors</name></author>',
    ...localeEntries,
    releaseEntry,
    '</feed>',
    '',
  ].join('\n');
}

function buildHtmlSitemapPage(): string {
  const cardsHtml = LOCALES.map((item) => {
    const seo = LOCALE_SEO[item.code];
    const canonical = localeCanonical(item);
    const localHref = item.pathSegment ? `../${item.pathSegment}/` : '../';
    const priority = item.code === 'en' ? '1.0' : '0.9';
    const prioClass = item.code === 'en' ? 'prio-badge prio-primary' : 'prio-badge prio-secondary';

    const hreflangChips = [
      ...LOCALES.map(
        (alt) =>
          `<a class="hreflang-chip" href="${alt.pathSegment ? `../${alt.pathSegment}/` : '../'}">${escapeHtml(alt.hrefLang)}</a>`
      ),
      `<a class="hreflang-chip" href="../">x-default</a>`,
    ].join('');

    return `        <article class="url-card">
          <div class="url-thumb-wrap">
            <a class="url-thumb" href="../${item.ogImage}?v=${OG_IMAGE_VERSION}" target="_blank" rel="noreferrer">
              <img src="../${item.ogImage}?v=${OG_IMAGE_VERSION}" alt="${escapeHtml(seo.ogImageAlt)}" width="1200" height="630" loading="lazy" />
            </a>
            <span class="thumb-cap">${item.ogImage} · 1200x630</span>
          </div>
          <div class="url-body">
            <div>
              <h3 class="url-title">${escapeHtml(seo.title)}</h3>
              <a class="url-loc" href="${localHref}">${canonical}</a>
            </div>
            <p class="url-caption">${escapeHtml(seo.ogImageAlt)}</p>
            <div class="hreflang-row">
              <span class="hreflang-label">HREFLANG:</span>
              ${hreflangChips}
            </div>
          </div>
          <div class="url-meta">
            <div class="meta-kv">
              <span class="meta-k">Priority</span>
              <span class="${prioClass}">${priority}</span>
            </div>
            <div class="meta-kv">
              <span class="meta-k">Change Freq</span>
              <span class="meta-v">weekly</span>
            </div>
            <div class="meta-kv">
              <span class="meta-k">Last Mod</span>
              <span class="meta-v">${LASTMOD_DATE}</span>
            </div>
          </div>
        </article>`;
  }).join('\n');

  return `<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <meta name="color-scheme" content="dark" />
    <meta name="theme-color" content="#09283b" />
    <meta name="robots" content="index, follow" />
    <meta name="description" content="Diazo Engineering Blueprint HTML Sitemap for Zig Anything — all 5 localized routes, hreflang alternates, and 1200x630 Open Graph previews." />
    <link rel="canonical" href="${SITE_BASE_URL}sitemap/" />
    <link rel="icon" href="../favicon.ico" sizes="48x48" />
    <link rel="icon" type="image/svg+xml" href="../logo.svg" />
    <title>Zig Anything — Blueprint Sitemap Index</title>
    <style>
      :root {
        color-scheme: dark;
        --bp-ground: #09283b;
        --bp-deep: #061a2d;
        --bp-header: #07273b;
        --bp-margin: #071e38;
        --bp-panel: #072238;
        --bp-chalk: #e8eff5;
        --bp-chalk-dim: #cfe0ee;
        --bp-muted: #9eb9d0;
        --bp-line: rgba(232, 239, 245, 0.78);
        --bp-line-mid: rgba(207, 224, 238, 0.45);
        --bp-line-soft: rgba(207, 224, 238, 0.24);
        --bp-cyan: #7dd3fc;
        --bp-amber: #e9a82a;
        --bp-amber-hover: #f5b63b;
        --bp-amber-ink: #082032;
        --bp-ok: #4ade80;
        --bp-ok-tint: rgba(74, 222, 128, 0.14);
        --bp-mono: ui-monospace, SFMono-Regular, "Cascadia Mono", Menlo, Monaco, Consolas, "Liberation Mono", monospace;
        --bp-sans: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
      }
      * { box-sizing: border-box; }
      html, body {
        margin: 0;
        padding: 0;
        background-color: var(--bp-ground);
        color: var(--bp-chalk);
        font-family: var(--bp-sans);
        line-height: 1.5;
        -webkit-font-smoothing: antialiased;
      }
      .sheet-shell {
        min-height: 100vh;
        max-width: 1440px;
        margin: 0 auto;
        background-color: var(--bp-ground);
        background-image: url("../assets/plates/blueprint-grid-texture.png");
        background-repeat: repeat;
        background-size: 780px 148px;
        border-left: 1.5px solid var(--bp-line);
        border-right: 1.5px solid var(--bp-line);
        display: flex;
        flex-direction: column;
      }
      .coord-rail {
        display: grid;
        grid-template-columns: repeat(4, 1fr);
        background: var(--bp-margin);
        font-family: var(--bp-mono);
        font-size: 11px;
        letter-spacing: 0.14em;
        color: var(--bp-chalk-dim);
      }
      .coord-rail-top {
        border-bottom: 1.5px solid var(--bp-line);
        box-shadow: inset 0 -4px 0 var(--bp-margin), inset 0 -5.5px 0 var(--bp-line-mid);
      }
      .coord-rail-bottom {
        border-top: 1.5px solid var(--bp-line);
        box-shadow: inset 0 4px 0 var(--bp-margin), inset 0 5.5px 0 var(--bp-line-mid);
        margin-top: auto;
      }
      .coord-cell {
        text-align: center;
        padding: 6px 0;
        border-right: 1px solid var(--bp-line-mid);
      }
      .coord-cell:last-child { border-right: none; }
      .topbar {
        background: var(--bp-header);
        border-bottom: 1.5px solid var(--bp-line);
        padding: 18px 28px;
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        justify-content: space-between;
        gap: 16px 24px;
      }
      .brand-wrap {
        display: flex;
        align-items: center;
        gap: 14px;
        min-width: 0;
      }
      .brand-logo {
        width: 44px;
        height: 44px;
        border: 1.5px solid var(--bp-line);
        background: var(--bp-ground);
        display: inline-flex;
        align-items: center;
        justify-content: center;
        flex-shrink: 0;
      }
      .brand-logo img { width: 40px; height: 40px; display: block; }
      .brand-title { display: flex; flex-direction: column; gap: 2px; }
      .brand-kicker {
        font-family: var(--bp-mono);
        font-size: 11px;
        letter-spacing: 0.09em;
        color: var(--bp-amber);
        text-transform: uppercase;
      }
      h1 {
        margin: 0;
        font-family: var(--bp-mono);
        font-size: 20px;
        font-weight: 700;
        letter-spacing: 0.03em;
        color: var(--bp-chalk);
      }
      .nav-strip {
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        gap: 10px;
      }
      .nav-chip {
        display: inline-flex;
        align-items: center;
        padding: 6px 12px;
        border: 1px solid var(--bp-line-mid);
        background: var(--bp-deep);
        color: var(--bp-chalk-dim);
        text-decoration: none;
        font-family: var(--bp-mono);
        font-size: 12px;
        letter-spacing: 0.04em;
      }
      .nav-chip:hover { border-color: var(--bp-amber); color: var(--bp-amber); }
      .nav-chip-primary {
        background: var(--bp-amber);
        border-color: var(--bp-amber);
        color: var(--bp-amber-ink);
        font-weight: 700;
      }
      .nav-chip-primary:hover {
        background: var(--bp-amber-hover);
        border-color: var(--bp-amber-hover);
        color: var(--bp-amber-ink);
      }
      .content {
        padding: 24px 28px 32px;
        display: flex;
        flex-direction: column;
        gap: 24px;
      }
      .intro-banner {
        background: var(--bp-panel);
        border: 1.5px solid var(--bp-line);
        padding: 16px 20px;
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        justify-content: space-between;
        gap: 12px 24px;
      }
      .intro-banner p {
        margin: 0;
        font-size: 14px;
        color: var(--bp-chalk-dim);
        max-width: 780px;
      }
      .intro-banner code {
        font-family: var(--bp-mono);
        font-size: 12.5px;
        padding: 2px 6px;
        background: var(--bp-deep);
        border: 1px solid var(--bp-line-soft);
        color: var(--bp-cyan);
      }
      .status-pill {
        font-family: var(--bp-mono);
        font-size: 12px;
        font-weight: 700;
        letter-spacing: 0.06em;
        padding: 6px 12px;
        border: 1px solid rgba(74, 222, 128, 0.55);
        background: var(--bp-ok-tint);
        color: var(--bp-ok);
        white-space: nowrap;
      }
      .kpi-grid {
        display: grid;
        grid-template-columns: repeat(4, minmax(0, 1fr));
        border: 1.5px solid var(--bp-line);
        background: var(--bp-panel);
      }
      .kpi-cell {
        padding: 16px 20px;
        border-right: 1px solid var(--bp-line-mid);
        display: flex;
        flex-direction: column;
        gap: 4px;
      }
      .kpi-cell:last-child { border-right: none; }
      .kpi-val {
        font-family: var(--bp-mono);
        font-size: 28px;
        font-weight: 700;
        line-height: 1.1;
        font-variant-numeric: tabular-nums;
      }
      .kpi-lbl {
        font-family: var(--bp-mono);
        font-size: 11.5px;
        letter-spacing: 0.08em;
        text-transform: uppercase;
        color: var(--bp-muted);
      }
      .schedule-head {
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        justify-content: space-between;
        gap: 8px 16px;
        border-bottom: 1.5px solid var(--bp-line);
        padding-bottom: 10px;
      }
      .schedule-title {
        margin: 0;
        font-family: var(--bp-mono);
        font-size: 15px;
        font-weight: 700;
        letter-spacing: 0.06em;
        color: var(--bp-chalk);
      }
      .schedule-meta {
        font-family: var(--bp-mono);
        font-size: 12px;
        color: var(--bp-muted);
      }
      .url-list {
        display: flex;
        flex-direction: column;
        gap: 14px;
        margin-top: 14px;
      }
      .url-card {
        background: var(--bp-panel);
        border: 1.5px solid var(--bp-line);
        display: grid;
        grid-template-columns: 200px minmax(0, 1fr) 170px;
        overflow: hidden;
      }
      .url-thumb-wrap {
        background: var(--bp-deep);
        border-right: 1px solid var(--bp-line-mid);
        padding: 12px;
        display: flex;
        flex-direction: column;
        align-items: center;
        justify-content: center;
        gap: 6px;
      }
      .url-thumb {
        display: block;
        width: 100%;
        aspect-ratio: 1200 / 630;
        border: 1px solid var(--bp-line-mid);
        overflow: hidden;
        background: var(--bp-ground);
      }
      .url-thumb img { width: 100%; height: 100%; object-fit: cover; display: block; }
      .thumb-cap {
        font-family: var(--bp-mono);
        font-size: 10.5px;
        color: var(--bp-muted);
        letter-spacing: 0.04em;
      }
      .url-body {
        padding: 14px 18px;
        display: flex;
        flex-direction: column;
        justify-content: space-between;
        gap: 10px;
        min-width: 0;
      }
      .url-title {
        margin: 0;
        font-size: 16px;
        font-weight: 700;
        color: var(--bp-chalk);
        line-height: 1.3;
      }
      .url-loc {
        display: inline-block;
        font-family: var(--bp-mono);
        font-size: 13px;
        color: var(--bp-cyan);
        text-decoration: none;
        word-break: break-all;
      }
      .url-loc:hover { color: var(--bp-amber); text-decoration: underline; }
      .url-caption { margin: 0; font-size: 13px; color: var(--bp-chalk-dim); }
      .hreflang-row {
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        gap: 6px;
        padding-top: 4px;
      }
      .hreflang-label {
        font-family: var(--bp-mono);
        font-size: 11px;
        color: var(--bp-muted);
        margin-right: 4px;
      }
      .hreflang-chip {
        font-family: var(--bp-mono);
        font-size: 11px;
        padding: 2px 7px;
        background: var(--bp-deep);
        border: 1px solid var(--bp-line-soft);
        color: var(--bp-chalk-dim);
        text-decoration: none;
      }
      .hreflang-chip:hover { border-color: var(--bp-cyan); color: var(--bp-cyan); }
      .url-meta {
        background: var(--bp-deep);
        border-left: 1px solid var(--bp-line-mid);
        padding: 14px 16px;
        display: flex;
        flex-direction: column;
        justify-content: center;
        gap: 10px;
        font-family: var(--bp-mono);
        font-variant-numeric: tabular-nums;
      }
      .meta-kv { display: flex; flex-direction: column; gap: 2px; }
      .meta-k {
        font-size: 10.5px;
        letter-spacing: 0.08em;
        text-transform: uppercase;
        color: var(--bp-muted);
      }
      .meta-v { font-size: 13px; font-weight: 600; color: var(--bp-chalk); }
      .prio-badge {
        display: inline-block;
        width: fit-content;
        padding: 2px 8px;
        font-size: 12px;
        font-weight: 700;
        border: 1px solid var(--bp-line-mid);
      }
      .prio-primary {
        background: rgba(233, 168, 42, 0.16);
        border-color: rgba(233, 168, 42, 0.72);
        color: var(--bp-amber);
      }
      .prio-secondary {
        background: rgba(125, 211, 252, 0.12);
        border-color: rgba(125, 211, 252, 0.52);
        color: var(--bp-cyan);
      }
      .sheet-footer {
        background: var(--bp-header);
        border-top: 1.5px solid var(--bp-line);
        padding: 16px 28px;
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        justify-content: space-between;
        gap: 12px 24px;
        font-family: var(--bp-mono);
        font-size: 12px;
        color: var(--bp-muted);
      }
      .sheet-footer a { color: var(--bp-cyan); text-decoration: none; }
      .sheet-footer a:hover { color: var(--bp-amber); text-decoration: underline; }
      @media (max-width: 820px) {
        .topbar, .content, .sheet-footer { padding-left: 16px; padding-right: 16px; }
        .kpi-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
        .kpi-cell:nth-child(2n) { border-right: none; }
        .kpi-cell:nth-child(-n+2) { border-bottom: 1px solid var(--bp-line-mid); }
        .url-card { grid-template-columns: 1fr; }
        .url-thumb-wrap { border-right: none; border-bottom: 1px solid var(--bp-line-mid); }
        .url-meta {
          border-left: none;
          border-top: 1px solid var(--bp-line-mid);
          flex-direction: row;
          flex-wrap: wrap;
          justify-content: space-between;
        }
      }
    </style>
  </head>
  <body>
    <div class="sheet-shell">
      <div class="coord-rail coord-rail-top" aria-hidden="true">
        <div class="coord-cell">A1</div>
        <div class="coord-cell">B1</div>
        <div class="coord-cell">C1</div>
        <div class="coord-cell">D1</div>
      </div>

      <header class="topbar">
        <div class="brand-wrap">
          <div class="brand-logo">
            <img src="../logo.svg" alt="Zig Anything" />
          </div>
          <div class="brand-title">
            <span class="brand-kicker">DWG ZA-0.16.0 // DIAZO BLUEPRINT INDEX</span>
            <h1>zig-anything // SITEMAP</h1>
          </div>
        </div>
        <nav class="nav-strip" aria-label="Sitemap Quick Links">
          <a class="nav-chip nav-chip-primary" href="../">Home Sheet</a>
          <a class="nav-chip" href="../sitemap.xml">sitemap.xml</a>
          <a class="nav-chip" href="../robots.txt">robots.txt</a>
          <a class="nav-chip" href="../llms.txt">llms.txt</a>
          <a class="nav-chip" href="../llms-full.txt">llms-full.txt</a>
          <a class="nav-chip" href="${REPO_URL}" target="_blank" rel="noreferrer">GitHub</a>
        </nav>
      </header>

      <main class="content">
        <section class="intro-banner">
          <p>
            Interactive HTML5 Diazo Blueprint index with clickable routes, hreflang alternates, and 1200x630 Open Graph previews. Search bots (Googlebot, Bingbot, GPTBot, PerplexityBot, ClaudeBot) consume the pure XML feed at <code>sitemap.xml</code>.
          </p>
          <span class="status-pill">NO XSLT · PURE HTML5 + XML 0.9</span>
        </section>

        <section class="kpi-grid" aria-label="Sitemap Summary Metrics">
          <div class="kpi-cell">
            <span class="kpi-val" style="color: var(--bp-amber);">${LOCALES.length}</span>
            <span class="kpi-lbl">Indexed Locale URLs</span>
          </div>
          <div class="kpi-cell">
            <span class="kpi-val" style="color: var(--bp-cyan);">${LOCALES.length + 1}</span>
            <span class="kpi-lbl">Hreflang Links / Page</span>
          </div>
          <div class="kpi-cell">
            <span class="kpi-val" style="color: var(--bp-ok);">${LOCALES.length}</span>
            <span class="kpi-lbl">1200x630 OG Images</span>
          </div>
          <div class="kpi-cell">
            <span class="kpi-val" style="color: var(--bp-chalk); font-size: 22px;">${LASTMOD_DATE}</span>
            <span class="kpi-lbl">Last Modified</span>
          </div>
        </section>

        <section aria-label="URL Schedule">
          <div class="schedule-head">
            <h2 class="schedule-title">01 // LOCALIZED URL &amp; OPEN GRAPH SCHEDULE</h2>
            <span class="schedule-meta">${LOCALES.length} CANONICAL ROUTES · 5 LANGUAGES</span>
          </div>
          <div class="url-list">
${cardsHtml}
          </div>
        </section>
      </main>

      <footer class="sheet-footer">
        <span>Pure HTML5 Blueprint Index · XML Feed: <a href="../sitemap.xml">sitemap.xml</a></span>
        <span><a href="../">${SITE_BASE_URL}</a></span>
      </footer>

      <div class="coord-rail coord-rail-bottom" aria-hidden="true">
        <div class="coord-cell">A1</div>
        <div class="coord-cell">B1</div>
        <div class="coord-cell">C1</div>
        <div class="coord-cell">D1</div>
      </div>
    </div>
  </body>
</html>
`;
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
        `    <link rel="sitemap" type="application/xml" title="Sitemap" href="${SITE_BASE_URL}sitemap.xml" />`,
        `    <link rel="alternate" type="application/atom+xml" title="Zig Anything Atom Feed" href="${SITE_BASE_URL}feed.xml" />`,
        `    <link rel="alternate" type="text/plain" title="LLMs.txt" href="${SITE_BASE_URL}llms.txt" />`,
        `    <link rel="alternate" type="text/markdown" title="LLMs Full Reference" href="${SITE_BASE_URL}llms-full.txt" />`,
        `    <link rel="author" type="text/plain" href="${SITE_BASE_URL}humans.txt" />`,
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
      const htmlSitemapDir = resolve(outDir, 'sitemap');
      mkdirSync(htmlSitemapDir, { recursive: true });
      writeFileSync(resolve(htmlSitemapDir, 'index.html'), buildHtmlSitemapPage(), 'utf8');
      writeFileSync(resolve(outDir, 'sitemap.txt'), buildSitemapTxt(), 'utf8');
      writeFileSync(resolve(outDir, 'feed.xml'), buildAtomFeedXml(), 'utf8');
      writeFileSync(resolve(outDir, '.nojekyll'), '', 'utf8');

      const llmsContent = readFileSync(resolve(outDir, 'llms.txt'), 'utf8');
      writeFileSync(resolve(outDir, 'llm.txt'), llmsContent, 'utf8');
      const wellKnownDir = resolve(outDir, '.well-known');
      mkdirSync(wellKnownDir, { recursive: true });
      writeFileSync(resolve(wellKnownDir, 'llms.txt'), llmsContent, 'utf8');
    },
  };
}

export default defineConfig({
  base: './',
  plugins: [tailwindcss(), react(), emitLocaleHtmlPages()],
});
