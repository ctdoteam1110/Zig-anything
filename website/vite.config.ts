import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig, type Plugin, type ResolvedConfig } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';
import { LOCALES } from './src/i18n/types';
import { LOCALE_SEO } from './src/i18n/meta';

const SITE_BASE_URL = 'https://ctdoteam1110.github.io/Zig-anything/';

function escapeHtml(raw: string): string {
  return raw
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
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
          const href = `${SITE_BASE_URL}${item.pathSegment ? `${item.pathSegment}/` : ''}`;
          return `    <link rel="alternate" hreflang="${item.hrefLang}" href="${href}" />`;
        }),
        `    <link rel="alternate" hreflang="x-default" href="${SITE_BASE_URL}" />`,
      ].join('\n');

      for (const item of LOCALES) {
        const seo = LOCALE_SEO[item.code];
        const prefix = item.pathSegment ? '../' : './';
        const canonical = `${SITE_BASE_URL}${item.pathSegment ? `${item.pathSegment}/` : ''}`;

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
          .replaceAll('href="./logo.svg"', `href="${prefix}logo.svg"`)
          .replaceAll('src="./assets/', `src="${prefix}assets/`)
          .replaceAll('href="./assets/', `href="${prefix}assets/`);

        const seoBlock = [
          `    <link rel="canonical" href="${canonical}" />`,
          `    <meta property="og:type" content="website" />`,
          `    <meta property="og:title" content="${escapeHtml(seo.title)}" />`,
          `    <meta property="og:description" content="${escapeHtml(seo.description)}" />`,
          `    <meta property="og:url" content="${canonical}" />`,
          hreflangTags,
        ].join('\n');

        html = html.replace('  </head>', `${seoBlock}\n  </head>`);

        const targetPath = item.pathSegment
          ? resolve(outDir, item.pathSegment, 'index.html')
          : baseHtmlPath;
        mkdirSync(dirname(targetPath), { recursive: true });
        writeFileSync(targetPath, html, 'utf8');
      }
    },
  };
}

export default defineConfig({
  base: './',
  plugins: [tailwindcss(), react(), emitLocaleHtmlPages()],
});
