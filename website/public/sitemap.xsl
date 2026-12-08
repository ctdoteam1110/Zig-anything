<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:sm="http://www.sitemaps.org/schemas/sitemap/0.9"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:image="http://www.google.com/schemas/sitemap-image/1.1"
  exclude-result-prefixes="sm xhtml image">

  <xsl:output method="html" encoding="UTF-8" indent="yes" doctype-system="about:legacy-compat" />

  <xsl:template match="/">
    <html lang="en">
      <head>
        <meta charset="UTF-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1.0" />
        <meta name="color-scheme" content="dark" />
        <title>Zig Anything — XML Sitemap Blueprint Index</title>
        <link rel="icon" type="image/svg+xml" href="logo.svg" />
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

          * {
            box-sizing: border-box;
          }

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
            background-image: url("assets/plates/blueprint-grid-texture.png");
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

          .coord-cell:last-child {
            border-right: none;
          }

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

          .brand-logo img {
            width: 40px;
            height: 40px;
            display: block;
          }

          .brand-title {
            display: flex;
            flex-direction: column;
            gap: 2px;
          }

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
            transition: border-color 180ms ease, color 180ms ease, background-color 180ms ease;
          }

          .nav-chip:hover {
            border-color: var(--bp-amber);
            color: var(--bp-amber);
          }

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

          .kpi-cell:last-child {
            border-right: none;
          }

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

          .url-thumb img {
            width: 100%;
            height: 100%;
            object-fit: cover;
            display: block;
          }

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

          .url-loc:hover {
            color: var(--bp-amber);
            text-decoration: underline;
          }

          .url-caption {
            margin: 0;
            font-size: 13px;
            color: var(--bp-chalk-dim);
          }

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

          .hreflang-chip:hover {
            border-color: var(--bp-cyan);
            color: var(--bp-cyan);
          }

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

          .meta-kv {
            display: flex;
            flex-direction: column;
            gap: 2px;
          }

          .meta-k {
            font-size: 10.5px;
            letter-spacing: 0.08em;
            text-transform: uppercase;
            color: var(--bp-muted);
          }

          .meta-v {
            font-size: 13px;
            font-weight: 600;
            color: var(--bp-chalk);
          }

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

          .sheet-footer a {
            color: var(--bp-cyan);
            text-decoration: none;
          }

          .sheet-footer a:hover {
            color: var(--bp-amber);
            text-decoration: underline;
          }

          @media (max-width: 820px) {
            .topbar, .content, .sheet-footer {
              padding-left: 16px;
              padding-right: 16px;
            }
            .kpi-grid {
              grid-template-columns: repeat(2, minmax(0, 1fr));
            }
            .kpi-cell:nth-child(2n) {
              border-right: none;
            }
            .kpi-cell:nth-child(-n+2) {
              border-bottom: 1px solid var(--bp-line-mid);
            }
            .url-card {
              grid-template-columns: 1fr;
            }
            .url-thumb-wrap {
              border-right: none;
              border-bottom: 1px solid var(--bp-line-mid);
            }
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
                <img src="logo.svg" alt="Zig Anything" />
              </div>
              <div class="brand-title">
                <span class="brand-kicker">DWG ZA-0.16.0 // DIAZO BLUEPRINT INDEX</span>
                <h1>zig-anything // XML SITEMAP</h1>
              </div>
            </div>
            <nav class="nav-strip" aria-label="Sitemap Quick Links">
              <a class="nav-chip nav-chip-primary" href="./">Home Sheet</a>
              <a class="nav-chip" href="robots.txt">robots.txt</a>
              <a class="nav-chip" href="llms.txt">llms.txt</a>
              <a class="nav-chip" href="llms-full.txt">llms-full.txt</a>
              <a class="nav-chip" href="https://github.com/ctdoteam1110/Zig-anything" target="_blank" rel="noreferrer">GitHub</a>
            </nav>
          </header>

          <main class="content">
            <section class="intro-banner">
              <p>
                Human-readable blueprint view generated via <code>sitemap.xsl</code>. Search crawlers (Googlebot, Bingbot, GPTBot, PerplexityBot, ClaudeBot) continue reading the underlying <code>sitemaps.org/0.9</code> XML with <code>xhtml:link</code> hreflang alternates and <code>image:image</code> Open Graph previews.
              </p>
              <span class="status-pill">XML 0.9 + XSLT 1.0 VALID</span>
            </section>

            <section class="kpi-grid" aria-label="Sitemap Summary Metrics">
              <div class="kpi-cell">
                <span class="kpi-val" style="color: var(--bp-amber);">
                  <xsl:value-of select="count(sm:urlset/sm:url)" />
                </span>
                <span class="kpi-lbl">Indexed Locale URLs</span>
              </div>
              <div class="kpi-cell">
                <span class="kpi-val" style="color: var(--bp-cyan);">
                  <xsl:value-of select="count(sm:urlset/sm:url[1]/xhtml:link)" />
                </span>
                <span class="kpi-lbl">Hreflang Links / Page</span>
              </div>
              <div class="kpi-cell">
                <span class="kpi-val" style="color: var(--bp-ok);">
                  <xsl:value-of select="count(sm:urlset/sm:url/image:image)" />
                </span>
                <span class="kpi-lbl">1200x630 OG Images</span>
              </div>
              <div class="kpi-cell">
                <span class="kpi-val" style="color: var(--bp-chalk); font-size: 22px;">
                  <xsl:value-of select="sm:urlset/sm:url[1]/sm:lastmod" />
                </span>
                <span class="kpi-lbl">Last Modified</span>
              </div>
            </section>

            <section aria-label="URL Schedule">
              <div class="schedule-head">
                <h2 class="schedule-title">01 // LOCALIZED URL &amp; OPEN GRAPH SCHEDULE</h2>
                <span class="schedule-meta">
                  <xsl:value-of select="count(sm:urlset/sm:url)" /> CANONICAL ROUTES · 5 LANGUAGES
                </span>
              </div>

              <div class="url-list" style="margin-top: 14px;">
                <xsl:for-each select="sm:urlset/sm:url">
                  <xsl:variable name="ogRel" select="substring-after(image:image/image:loc, '/Zig-anything/')" />
                  <article class="url-card">
                    <div class="url-thumb-wrap">
                      <a class="url-thumb" href="{image:image/image:loc}" target="_blank" rel="noreferrer">
                        <img src="{$ogRel}" alt="{image:image/image:title}" loading="lazy" />
                      </a>
                      <span class="thumb-cap">
                        <xsl:value-of select="$ogRel" /> · 1200x630
                      </span>
                    </div>

                    <div class="url-body">
                      <div>
                        <h3 class="url-title">
                          <xsl:value-of select="image:image/image:title" />
                        </h3>
                        <a class="url-loc" href="{sm:loc}">
                          <xsl:value-of select="sm:loc" />
                        </a>
                      </div>

                      <p class="url-caption">
                        <xsl:value-of select="image:image/image:caption" />
                      </p>

                      <div class="hreflang-row">
                        <span class="hreflang-label">HREFLANG:</span>
                        <xsl:for-each select="xhtml:link">
                          <a class="hreflang-chip" href="{@href}">
                            <xsl:value-of select="@hreflang" />
                          </a>
                        </xsl:for-each>
                      </div>
                    </div>

                    <div class="url-meta">
                      <div class="meta-kv">
                        <span class="meta-k">Priority</span>
                        <xsl:choose>
                          <xsl:when test="sm:priority = '1.0'">
                            <span class="prio-badge prio-primary">
                              <xsl:value-of select="sm:priority" />
                            </span>
                          </xsl:when>
                          <xsl:otherwise>
                            <span class="prio-badge prio-secondary">
                              <xsl:value-of select="sm:priority" />
                            </span>
                          </xsl:otherwise>
                        </xsl:choose>
                      </div>
                      <div class="meta-kv">
                        <span class="meta-k">Change Freq</span>
                        <span class="meta-v">
                          <xsl:value-of select="sm:changefreq" />
                        </span>
                      </div>
                      <div class="meta-kv">
                        <span class="meta-k">Last Mod</span>
                        <span class="meta-v">
                          <xsl:value-of select="sm:lastmod" />
                        </span>
                      </div>
                    </div>
                  </article>
                </xsl:for-each>
              </div>
            </section>
          </main>

          <footer class="sheet-footer">
            <span>Standards: Sitemaps XML 0.9 · XHTML Hreflang · Google Image Sitemap 1.1</span>
            <span>
              <a href="https://ctdoteam1110.github.io/Zig-anything/">https://ctdoteam1110.github.io/Zig-anything/</a>
            </span>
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
  </xsl:template>
</xsl:stylesheet>
