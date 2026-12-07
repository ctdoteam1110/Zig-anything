#!/usr/bin/env python3
"""Generate Diazo Engineering Blueprint OG images (1200x630) and raster app icons."""

from __future__ import annotations

import base64
import html
from pathlib import Path
import os
from PIL import Image
from playwright.sync_api import sync_playwright

WEBSITE_DIR = Path(__file__).resolve().parent.parent
PUBLIC_DIR = WEBSITE_DIR / "public"
OG_DIR = PUBLIC_DIR / "og"
FONTS_DIR = WEBSITE_DIR / "src" / "assets" / "fonts"
PLATES_DIR = PUBLIC_DIR / "assets" / "plates"


def b64_file(path: Path) -> str:
    return base64.b64encode(path.read_bytes()).decode("ascii")


def build_font_css() -> str:
    specs = [
        ("Big Shoulders", 700, FONTS_DIR / "big-shoulders-700.woff2", None),
        (
            "Big Shoulders",
            700,
            FONTS_DIR / "big-shoulders-700-vi.woff2",
            "U+0102-0103, U+0110-0111, U+0128-0129, U+0168-0169, U+01A0-01A1, U+01AF-01B0, U+0300-0301, U+0303-0304, U+0308-0309, U+0323, U+0329, U+1EA0-1EF9, U+20AB",
        ),
        ("Finlandica Headline", 400, FONTS_DIR / "finlandica-400.woff2", None),
        ("Finlandica Headline", 500, FONTS_DIR / "finlandica-500.woff2", None),
        ("Be Vietnam Pro", 400, FONTS_DIR / "be-vietnam-pro-400-latin.woff2", None),
        (
            "Be Vietnam Pro",
            400,
            FONTS_DIR / "be-vietnam-pro-400-vi.woff2",
            "U+0102-0103, U+0110-0111, U+0128-0129, U+0168-0169, U+01A0-01A1, U+01AF-01B0, U+0300-0301, U+0303-0304, U+0308-0309, U+0323, U+0329, U+1EA0-1EF9, U+20AB",
        ),
        ("Be Vietnam Pro", 500, FONTS_DIR / "be-vietnam-pro-500-latin.woff2", None),
        (
            "Be Vietnam Pro",
            500,
            FONTS_DIR / "be-vietnam-pro-500-vi.woff2",
            "U+0102-0103, U+0110-0111, U+0128-0129, U+0168-0169, U+01A0-01A1, U+01AF-01B0, U+0300-0301, U+0303-0304, U+0308-0309, U+0323, U+0329, U+1EA0-1EF9, U+20AB",
        ),
        ("Blueprint Mono", 400, FONTS_DIR / "iosevka-charon-mono-400.woff2", None),
        ("Blueprint Mono", 500, FONTS_DIR / "blueprint-mono-500.woff2", None),
        ("Blueprint Mono", 600, FONTS_DIR / "blueprint-mono-600.woff2", None),
        (
            "Blueprint Mono",
            "400 600",
            FONTS_DIR / "blueprint-mono-vi.woff2",
            "U+0102-0103, U+0110-0111, U+0128-0129, U+0168-0169, U+01A0-01A1, U+01AF-01B0, U+0300-0301, U+0303-0304, U+0308-0309, U+0323, U+0329, U+1EA0-1EF9, U+20AB",
        ),
    ]
    blocks = []
    for family, weight, path, urange in specs:
        b64 = b64_file(path)
        range_rule = f"  unicode-range: {urange};\n" if urange else ""
        blocks.append(
            f"@font-face {{\n"
            f'  font-family: "{family}";\n'
            f'  src: url("data:font/woff2;base64,{b64}") format("woff2");\n'
            f"  font-weight: {weight};\n"
            f"  font-style: normal;\n"
            f"  font-display: block;\n"
            f"{range_rule}}}"
        )
    return "\n".join(blocks)


LOCALE_CARDS = [
    {
        "code": "en",
        "html_lang": "en",
        "badge": "EN · DWG ZA-0.16.0",
        "eyebrow": "PURE ZIG 0.16.0 // WASM & C-ABI LOCAL VERIFICATION HARNESS",
        "line1": "PORT TO ZIG.",
        "line2": "PROVE BEHAVIOR MATCHES.",
        "subtitle": "Port TypeScript, Python, or C functions with your coding agent — locked to SHA-256 recordings and verified by 14 anti-cheat checks.",
        "steps": [
            ("01", "Original Code"),
            ("02", "SHA-256 Lock"),
            ("03", "src/port.zig"),
            ("04", "14/14 Gate PASS"),
            ("05", "Kill Switch"),
        ],
        "metrics": [
            ("14/14", "Anti-Cheat Gate", "#4ade80"),
            ("38/38", "Selftest Caught", "#4ade80"),
            ("32", "MCP Stdio Tools", "#7dd3fc"),
            ("0", "Cargo / Telemetry", "#e9a82a"),
        ],
        "url_suffix": "",
        "headline_size": "70px",
    },
    {
        "code": "vi",
        "html_lang": "vi",
        "badge": "VI · DWG ZA-0.16.0",
        "eyebrow": "THUẦN ZIG 0.16.0 // KIỂM CHỨNG CỤC BỘ WASM & C-ABI",
        "line1": "PORT SANG ZIG.",
        "line2": "CHỨNG MINH HÀNH VI KHỚP.",
        "subtitle": "Chuyển mã nguồn TypeScript, Python hoặc C sang Zig 0.16+ cùng coding agent — khóa bản ghi SHA-256 và kiểm soát qua 14 chốt chống gian lận.",
        "steps": [
            ("01", "Mã gốc"),
            ("02", "Khóa SHA-256"),
            ("03", "src/port.zig"),
            ("04", "Gate 14/14 PASS"),
            ("05", "Ngắt đảo ngược"),
        ],
        "metrics": [
            ("14/14", "Gate chống gian lận", "#4ade80"),
            ("38/38", "Selftest đối kháng", "#4ade80"),
            ("32", "Công cụ MCP", "#7dd3fc"),
            ("0", "Cargo / Telemetry", "#e9a82a"),
        ],
        "url_suffix": "vi/",
        "headline_size": "62px",
    },
    {
        "code": "ja",
        "html_lang": "ja",
        "badge": "JA · DWG ZA-0.16.0",
        "eyebrow": "純粋 ZIG 0.16.0 // WASM & C-ABI ローカル挙動検証ハーネス",
        "line1": "ZIGへ移植。",
        "line2": "挙動の一致を証明。",
        "subtitle": "TypeScript・Python・Cの既存コードをコーディングエージェントとZig 0.16+へ移植。SHA-256記録ロックと14項目不正防止ゲートで一致を証明。",
        "steps": [
            ("01", "元のコード"),
            ("02", "SHA-256 ロック"),
            ("03", "src/port.zig"),
            ("04", "14/14 Gate PASS"),
            ("05", "可逆スイッチ"),
        ],
        "metrics": [
            ("14/14", "不正防止ゲート", "#4ade80"),
            ("38/38", "自己テスト検出", "#4ade80"),
            ("32", "MCP ツール数", "#7dd3fc"),
            ("0", "Cargo / 外部送信", "#e9a82a"),
        ],
        "url_suffix": "ja/",
        "headline_size": "56px",
    },
    {
        "code": "ko",
        "html_lang": "ko",
        "badge": "KO · DWG ZA-0.16.0",
        "eyebrow": "순수 ZIG 0.16.0 // WASM & C-ABI 로컬 동작 검증 하네스",
        "line1": "ZIG로 이식.",
        "line2": "동작 일치를 증명.",
        "subtitle": "코딩 에이전트와 함께 TypeScript·Python·C 코드를 Zig 0.16+로 이식하고 SHA-256 원본 잠금과 14단계 편법 방지 게이트로 동작 일치를 검증합니다.",
        "steps": [
            ("01", "원본 코드"),
            ("02", "SHA-256 잠금"),
            ("03", "src/port.zig"),
            ("04", "14/14 Gate PASS"),
            ("05", "가역 스위치"),
        ],
        "metrics": [
            ("14/14", "편법 방지 게이트", "#4ade80"),
            ("38/38", "자체테스트 적발", "#4ade80"),
            ("32", "MCP Stdio 도구", "#7dd3fc"),
            ("0", "Cargo / 텔레메트리", "#e9a82a"),
        ],
        "url_suffix": "ko/",
        "headline_size": "56px",
    },
    {
        "code": "zh",
        "html_lang": "zh-CN",
        "badge": "ZH · DWG ZA-0.16.0",
        "eyebrow": "纯 ZIG 0.16.0 // WASM & C-ABI 本地行为等价验证框架",
        "line1": "迁移至 ZIG。",
        "line2": "证明行为完全一致。",
        "subtitle": "借助编程 Agent 将 TypeScript、Python 或 C 迁移至纯 Zig 0.16+，基于 SHA-256 原始录制锁定与 14 项防作弊门禁确保本地行为一致。",
        "steps": [
            ("01", "原始代码"),
            ("02", "SHA-256 锁定"),
            ("03", "src/port.zig"),
            ("04", "14/14 Gate PASS"),
            ("05", "可逆熔断开关"),
        ],
        "metrics": [
            ("14/14", "防作弊门禁", "#4ade80"),
            ("38/38", "对抗自检拦截", "#4ade80"),
            ("32", "MCP 工具数量", "#7dd3fc"),
            ("0", "Cargo / 遥测", "#e9a82a"),
        ],
        "url_suffix": "zh/",
        "headline_size": "56px",
    },
]


def render_og_html(
    card: dict,
    font_css: str,
    grid_b64: str,
    seal_b64: str,
    logo_svg_inner: str,
) -> str:
    step_nodes = []
    for idx, (num, label) in enumerate(card["steps"]):
        accent_class = ""
        if num == "03":
            accent_class = " step-port"
        elif num == "04":
            accent_class = " step-pass"
        step_nodes.append(
            f'<div class="step{accent_class}">'
            f'<span class="step-num">{html.escape(num)}</span>'
            f'<span class="step-label">{html.escape(label)}</span>'
            f"</div>"
        )
        if idx < len(card["steps"]) - 1:
            step_nodes.append(
                '<svg class="step-arrow" viewBox="0 0 24 14" fill="none">'
                '<path d="M1 7H21M16 2L21 7L16 12" stroke="#7dd3fc" stroke-width="1.8" stroke-linecap="square"/>'
                "</svg>"
            )

    metric_cells = []
    for value, label, color in card["metrics"]:
        metric_cells.append(
            '<div class="metric-cell">'
            f'<div class="metric-val" style="color:{color}">{html.escape(value)}</div>'
            f'<div class="metric-lbl">{html.escape(label)}</div>'
            "</div>"
        )

    headline_font = (
        '"Big Shoulders", "Be Vietnam Pro", sans-serif'
        if card["code"] in ("en", "vi")
        else '"Finlandica Headline", "Hiragino Sans", "Yu Gothic UI", "Malgun Gothic", "Microsoft YaHei UI", sans-serif'
    )
    body_font = {
        "en": '"Finlandica Headline", system-ui, sans-serif',
        "vi": '"Be Vietnam Pro", "Finlandica Headline", system-ui, sans-serif',
        "ja": '"Finlandica Headline", "Hiragino Sans", "Yu Gothic UI", "Meiryo", sans-serif',
        "ko": '"Finlandica Headline", "Apple SD Gothic Neo", "Malgun Gothic", sans-serif',
        "zh": '"Finlandica Headline", "PingFang SC", "Microsoft YaHei UI", sans-serif',
    }[card["code"]]

    return f"""<!doctype html>
<html lang="{card['html_lang']}">
<head>
<meta charset="utf-8" />
<style>
{font_css}
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
html, body {{
  width: 1200px;
  height: 630px;
  overflow: hidden;
  background: #09283b;
  color: #e8eff5;
  font-family: {body_font};
  -webkit-font-smoothing: antialiased;
}}
.canvas {{
  position: relative;
  width: 1200px;
  height: 630px;
  background-color: #09283b;
  background-image: url("data:image/png;base64,{grid_b64}");
  background-repeat: repeat;
  background-size: 780px 148px;
  display: grid;
  grid-template-rows: 22px 1fr 22px;
  grid-template-columns: 24px 1fr 24px;
}}
.rail-top, .rail-bottom {{
  grid-column: 1 / -1;
  background: #071e38;
  display: grid;
  grid-template-columns: 24px repeat(4, 1fr) 24px;
  align-items: center;
  font-family: "Blueprint Mono", monospace;
  font-size: 11px;
  letter-spacing: 0.14em;
  color: #cfe0ee;
}}
.rail-top {{ border-bottom: 1.5px solid rgba(232,239,245,0.84); }}
.rail-bottom {{ border-top: 1.5px solid rgba(232,239,245,0.84); }}
.rail-cell {{
  text-align: center;
  border-right: 1px solid rgba(232,239,245,0.45);
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
}}
.rail-cell:nth-child(5) {{ border-right: none; }}
.rail-left, .rail-right {{
  background: #071e38;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  font-family: "Blueprint Mono", monospace;
  font-size: 11px;
  color: #cfe0ee;
}}
.rail-left {{ border-right: 1.5px solid rgba(232,239,245,0.84); }}
.rail-right {{ border-left: 1.5px solid rgba(232,239,245,0.84); }}
.row-tick {{
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  border-bottom: 1px solid rgba(232,239,245,0.45);
}}
.row-tick:last-child {{ border-bottom: none; }}

.sheet {{
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  height: 100%;
  border: 1px solid rgba(232,239,245,0.36);
}}

.header {{
  height: 76px;
  background: #07273b;
  border-bottom: 1.5px solid rgba(232,239,245,0.80);
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 28px;
}}
.brand-group {{
  display: flex;
  align-items: center;
  gap: 16px;
}}
.brand-logo {{
  width: 46px;
  height: 46px;
  border: 1.5px solid rgba(232,239,245,0.75);
  background: #09283b;
  display: flex;
  align-items: center;
  justify-content: center;
  position: relative;
}}
.brand-logo::after {{
  content: "";
  position: absolute;
  top: 4px;
  right: 4px;
  width: 5px;
  height: 5px;
  background: #e9a82a;
}}
.wordmark {{
  font-family: "Blueprint Mono", monospace;
  font-size: 23px;
  font-weight: 600;
  letter-spacing: 0.02em;
  color: #e8eff5;
}}
.dwg-divider {{
  width: 1px;
  height: 24px;
  background: rgba(207,224,238,0.4);
}}
.dwg-id {{
  font-family: "Blueprint Mono", monospace;
  font-size: 13px;
  letter-spacing: 0.08em;
  color: #9eb9d0;
}}
.header-right {{
  display: flex;
  align-items: center;
  gap: 16px;
}}
.locale-pill {{
  font-family: "Blueprint Mono", monospace;
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.08em;
  padding: 6px 12px;
  border: 1.5px solid #e9a82a;
  background: #061a2d;
  color: #e9a82a;
}}
.seal-wrap {{
  width: 56px;
  height: 56px;
  border-radius: 50%;
  overflow: hidden;
  border: 1px solid rgba(233,168,42,0.55);
  background: #07273b;
  display: flex;
  align-items: center;
  justify-content: center;
}}
.seal-wrap img {{
  width: 64px;
  height: 64px;
  object-fit: cover;
}}

.hero-main {{
  flex: 1;
  padding: 28px 34px 22px;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
}}
.eyebrow {{
  display: inline-flex;
  align-items: center;
  gap: 10px;
  font-family: "Blueprint Mono", monospace;
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.08em;
  color: #7dd3fc;
  margin-bottom: 12px;
}}
.eyebrow-dot {{
  width: 8px;
  height: 8px;
  background: #e9a82a;
}}
h1 {{
  font-family: {headline_font};
  font-weight: 700;
  font-size: {card['headline_size']};
  line-height: 1.03;
  letter-spacing: {"0.015em" if card["code"] in ("en", "vi") else "0.01em"};
  margin-bottom: 14px;
}}
.h1-line1 {{ color: #e8eff5; display: block; }}
.h1-line2 {{ color: #e9a82a; display: block; }}
.subtitle {{
  font-size: 20px;
  line-height: 1.42;
  color: #cfe0ee;
  max-width: 1040px;
}}

.pipeline {{
  display: flex;
  align-items: center;
  gap: 10px;
  margin-top: 16px;
}}
.step {{
  flex: 1;
  min-width: 0;
  background: #072238;
  border: 1.5px solid rgba(232,239,245,0.68);
  padding: 10px 12px;
  display: flex;
  flex-direction: column;
  gap: 3px;
}}
.step-port {{
  border-color: rgba(233,168,42,0.88);
}}
.step-pass {{
  border-color: rgba(74,222,128,0.88);
  background: rgba(74,222,128,0.09);
}}
.step-num {{
  font-family: "Blueprint Mono", monospace;
  font-size: 11px;
  color: #9eb9d0;
  letter-spacing: 0.08em;
}}
.step-pass .step-num {{ color: #4ade80; }}
.step-port .step-num {{ color: #e9a82a; }}
.step-label {{
  font-family: "Blueprint Mono", monospace;
  font-size: 13.5px;
  font-weight: 600;
  color: #e8eff5;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}}
.step-pass .step-label {{ color: #4ade80; }}
.step-arrow {{
  width: 22px;
  height: 14px;
  flex: 0 0 22px;
}}

.title-block {{
  height: 92px;
  background: #072238;
  border-top: 1.5px solid rgba(232,239,245,0.80);
  display: grid;
  grid-template-columns: repeat(4, 175px) 1fr;
}}
.metric-cell {{
  padding: 12px 18px;
  border-right: 1px solid rgba(207,224,238,0.45);
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 4px;
}}
.metric-val {{
  font-family: "Blueprint Mono", monospace;
  font-size: 28px;
  font-weight: 600;
  line-height: 1;
}}
.metric-lbl {{
  font-size: 13px;
  color: #cfe0ee;
  white-space: nowrap;
}}
.stamp-cell {{
  padding: 12px 24px;
  display: flex;
  flex-direction: column;
  justify-content: center;
  align-items: flex-end;
  gap: 5px;
  background: #061a2d;
}}
.stamp-top {{
  font-family: "Blueprint Mono", monospace;
  font-size: 12px;
  letter-spacing: 0.08em;
  color: #e9a82a;
}}
.stamp-url {{
  font-family: "Blueprint Mono", monospace;
  font-size: 15px;
  font-weight: 600;
  color: #e8eff5;
}}
</style>
</head>
<body>
  <div class="canvas">
    <div class="rail-top">
      <div></div>
      <div class="rail-cell">A1</div>
      <div class="rail-cell">B1</div>
      <div class="rail-cell">C1</div>
      <div class="rail-cell">D1</div>
      <div></div>
    </div>

    <div class="rail-left">
      <div class="row-tick">1</div>
      <div class="row-tick">2</div>
      <div class="row-tick">3</div>
    </div>

    <div class="sheet">
      <header class="header">
        <div class="brand-group">
          <div class="brand-logo">
            <svg viewBox="0 0 64 54" width="30" height="25" fill="none">{logo_svg_inner}</svg>
          </div>
          <span class="wordmark">zig-anything</span>
          <span class="dwg-divider"></span>
          <span class="dwg-id">MIT · RELEASE v0.1.0</span>
        </div>
        <div class="header-right">
          <div class="locale-pill">{html.escape(card['badge'])}</div>
          <div class="seal-wrap">
            <img src="data:image/png;base64,{seal_b64}" alt="14/14 Verified" />
          </div>
        </div>
      </header>

      <main class="hero-main">
        <div>
          <div class="eyebrow"><span class="eyebrow-dot"></span><span>{html.escape(card['eyebrow'])}</span></div>
          <h1>
            <span class="h1-line1">{html.escape(card['line1'])}</span>
            <span class="h1-line2">{html.escape(card['line2'])}</span>
          </h1>
          <p class="subtitle">{html.escape(card['subtitle'])}</p>
        </div>

        <div class="pipeline">
          {"".join(step_nodes)}
        </div>
      </main>

      <footer class="title-block">
        {"".join(metric_cells)}
        <div class="stamp-cell">
          <span class="stamp-top">OPEN SOURCE · LOCAL VERIFICATION</span>
          <span class="stamp-url">ctdoteam1110.github.io/Zig-anything/{card['url_suffix']}</span>
        </div>
      </footer>
    </div>

    <div class="rail-right">
      <div class="row-tick">1</div>
      <div class="row-tick">2</div>
      <div class="row-tick">3</div>
    </div>

    <div class="rail-bottom">
      <div></div>
      <div class="rail-cell">A1</div>
      <div class="rail-cell">B1</div>
      <div class="rail-cell">C1</div>
      <div class="rail-cell">D1</div>
      <div></div>
    </div>
  </div>
</body>
</html>"""


def launch_chromium(playwright_obj):
    local_app = os.environ.get("LOCALAPPDATA", "")
    candidates: list[Path] = []
    if local_app:
        pw_dir = Path(local_app) / "ms-playwright"
        if pw_dir.exists():
            candidates.extend(sorted(pw_dir.glob("chromium_headless_shell-*/chrome-headless-shell-win64/chrome-headless-shell.exe"), reverse=True))
            candidates.extend(sorted(pw_dir.glob("chromium-*/chrome-win64/chrome.exe"), reverse=True))
    candidates.extend([
        Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe"),
        Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"),
    ])
    try:
        return playwright_obj.chromium.launch()
    except Exception:
        for exe in candidates:
            if exe.is_file():
                return playwright_obj.chromium.launch(executable_path=str(exe))
        raise


def main() -> None:
    OG_DIR.mkdir(parents=True, exist_ok=True)
    font_css = build_font_css()
    grid_b64 = b64_file(PLATES_DIR / "blueprint-grid-texture.png")
    seal_b64 = b64_file(PLATES_DIR / "verified-seal.png")
    logo_svg = (PUBLIC_DIR / "logo.svg").read_text(encoding="utf-8")
    logo_svg_inner = (
        '<polygon points="5,11 24,11 14,21 14,37 5,46" fill="#E8EFF5"/>'
        '<polygon points="27,11 43,11 57,4 30,36 42,36 34,45 17,45 6,51 33,19 20,19" fill="#E8EFF5"/>'
        '<polygon points="58,10 58,45 39,45 49,35 49,19" fill="#E8EFF5"/>'
    )

    with sync_playwright() as p:
        browser = launch_chromium(p)
        try:
            page = browser.new_page(viewport={"width": 1200, "height": 630}, device_scale_factor=1)
            for card in LOCALE_CARDS:
                doc = render_og_html(card, font_css, grid_b64, seal_b64, logo_svg_inner)
                page.set_content(doc, wait_until="load")
                page.evaluate("() => document.fonts.ready")
                out_path = OG_DIR / f"og-{card['code']}.png"
                page.screenshot(path=str(out_path), type="png", clip={"x": 0, "y": 0, "width": 1200, "height": 630})
                print(f"Generated {out_path.relative_to(WEBSITE_DIR)}")

            # Render 512x512 raster app icons from logo.svg
            icon_page = browser.new_page(viewport={"width": 512, "height": 512}, device_scale_factor=1)
            icon_html = (
                '<!doctype html><html><body style="margin:0;padding:0;width:512px;height:512px;overflow:hidden;background:#09283B;">'
                f'<img src="data:image/svg+xml;base64,{base64.b64encode(logo_svg.encode("utf-8")).decode("ascii")}" '
                'style="width:512px;height:512px;display:block;" />'
                "</body></html>"
            )
            icon_page.set_content(icon_html, wait_until="load")
            icon_512_path = PUBLIC_DIR / "icon-512.png"
            icon_page.screenshot(path=str(icon_512_path), type="png", clip={"x": 0, "y": 0, "width": 512, "height": 512})
            print(f"Generated {icon_512_path.relative_to(WEBSITE_DIR)}")
        finally:
            browser.close()

    with Image.open(PUBLIC_DIR / "icon-512.png") as im:
        rgba = im.convert("RGBA")
        rgba.resize((192, 192), Image.Resampling.LANCZOS).save(PUBLIC_DIR / "icon-192.png", format="PNG")
        rgba.resize((180, 180), Image.Resampling.LANCZOS).save(PUBLIC_DIR / "apple-touch-icon.png", format="PNG")
        rgba.save(PUBLIC_DIR / "favicon.ico", format="ICO", sizes=[(16, 16), (32, 32), (48, 48)])
    print("Generated icon-192.png, apple-touch-icon.png, favicon.ico")


if __name__ == "__main__":
    main()
