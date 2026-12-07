---
name: zig-anything
description: Orthographic Diazo Engineering Blueprint design system for deterministic cross-language Zig porting verification.
world: "diazo-engineering-blueprint"
colors:
  primary: "#e9a82a"
  primary-hover: "#f5b63b"
  primary-ink: "#082032"
  secondary: "#7dd3fc"
  status-ok: "#4ade80"
  status-ok-tint: "rgba(74, 222, 128, 0.14)"
  status-fail: "#fca5a5"
  status-fail-tint: "rgba(248, 113, 113, 0.14)"
  neutral-ground: "#09283b"
  surface-deep: "#061a2d"
  surface-header: "#07273b"
  surface-margin: "#071e38"
  surface-panel: "#072238"
  chalk: "#e8eff5"
  chalk-dim: "#cfe0ee"
  chalk-muted: "#9eb9d0"
  rule-primary: "rgba(232, 239, 245, 0.78)"
  rule-mid: "rgba(207, 224, 238, 0.56)"
  rule-soft: "rgba(207, 224, 238, 0.28)"
  field-border: "#b6cbe0"
typography:
  display:
    fontFamily: "Big Shoulders, sans-serif"
    fontSize: "2.25rem"
    fontWeight: 700
    lineHeight: 1.02
    letterSpacing: "0.012em"
  headline:
    fontFamily: "Finlandica Headline, system-ui, -apple-system, sans-serif"
    fontSize: "1.9375rem"
    fontWeight: 500
    lineHeight: 1.05
    letterSpacing: "-0.015em"
  title:
    fontFamily: "Blueprint Mono, Iosevka Charon Mono, ui-monospace, SFMono-Regular, monospace"
    fontSize: "1.125rem"
    fontWeight: 500
    lineHeight: 1.25
    letterSpacing: "0.025em"
  body:
    fontFamily: "Finlandica Headline, system-ui, -apple-system, sans-serif"
    fontSize: "1rem"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0em"
  label:
    fontFamily: "Blueprint Mono, Iosevka Charon Mono, ui-monospace, SFMono-Regular, monospace"
    fontSize: "0.75rem"
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: "0.04em"
  mono:
    fontFamily: "Blueprint Mono, Iosevka Charon Mono, ui-monospace, SFMono-Regular, monospace"
    fontSize: "0.875rem"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0.015em"
rounded:
  none: "0px"
  sm: "4px"
  md: "6px"
  lg: "9px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.primary-ink}"
    typography: "{typography.mono}"
    rounded: "{rounded.lg}"
    padding: "12px 24px"
    height: "46px"
  button-primary-hover:
    backgroundColor: "{colors.primary-hover}"
  button-copy:
    backgroundColor: "{colors.surface-header}"
    textColor: "{colors.chalk}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    padding: "8px 16px"
    height: "36px"
  tab-quickstart:
    backgroundColor: "{colors.surface-panel}"
    textColor: "{colors.chalk}"
    typography: "{typography.label}"
    rounded: "{rounded.none}"
    padding: "8px 12px"
    height: "44px"
  tab-quickstart-active:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.primary-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.none}"
    padding: "8px 12px"
    height: "44px"
  input-search:
    backgroundColor: "{colors.surface-deep}"
    textColor: "{colors.chalk}"
    typography: "{typography.mono}"
    rounded: "{rounded.sm}"
    padding: "8px 12px"
    height: "40px"
  nav-primary:
    backgroundColor: "{colors.surface-header}"
    textColor: "{colors.chalk-dim}"
    typography: "{typography.mono}"
    rounded: "{rounded.none}"
    padding: "4px 0"
  badge-verified:
    backgroundColor: "{colors.status-ok-tint}"
    textColor: "{colors.status-ok}"
    typography: "{typography.label}"
    rounded: "{rounded.none}"
    padding: "2px 8px"
  card-title-block:
    backgroundColor: "{colors.surface-panel}"
    textColor: "{colors.chalk}"
    typography: "{typography.mono}"
    rounded: "{rounded.none}"
    padding: "12px"
  panel-inspector:
    backgroundColor: "{colors.surface-panel}"
    textColor: "{colors.chalk}"
    typography: "{typography.body}"
    rounded: "{rounded.none}"
    padding: "16px"
---

# Design System: zig-anything

## Overview

**Creative North Star: "The Diazo Engineering Blueprint"**

The `zig-anything` design system translates mid-century ammonia-line mechanical and electrical drafting sheets into a live interactive verification surface. Rather than dark-slate cards floating in blank margins, the entire viewport operates as a continuous Prussian diazo sheet (`#09283b`) tiled with a millimeter graph raster (`assets/plates/blueprint-grid-texture.png`), framed by double-ruled `A1`–`F1` and `1`–`12` perimeter coordinate rails, and anchored by a stepped architectural Title Block.

Visual density is high, crisp, and engineering-honest. Chalk-white orthographic linework (`1.5px solid`) and high-contrast monospace telemetry (`tabular-nums`) carry reproducible local verification data—pass ratios, held-out counts, marshaling notes, and anti-cheat diagnostics—without decorative gradients, glass blurs, or ambient shadows. Drafting-tape amber (`#e9a82a`) is rationed strictly for the primary release download, active inspection selectors, and interactive hover focus, while fine cyan (`#7dd3fc`) marks dimension callouts and live telemetry readouts.

**Key Characteristics:**
- Continuous full-bleed Prussian diazo millimeter grid ground tiled from `assets/plates/blueprint-grid-texture.png` (`780px × 148px` repeat) with zero dead margin.
- Double-ruled perimeter coordinate registration (`A1`–`F1` horizontal zones, `1`–`4` hero rows, `5`–`12` ledger rows) on viewports `>= 900px`.
- Four self-hosted fonts (`Big Shoulders`, `Finlandica Headline`, `Blueprint Mono`, `Iosevka Charon Mono`) balancing condensed display authority with tabular diagnostic legibility.
- Three raster plates (`verified-seal.png`, `flow-schematic-plate.png`, `blueprint-grid-texture.png`) paired with semantic HTML/React interactive overlays, corner registration reticles, and a sharp `0px` orthographic geometry punctuated only by tactical rounding on quickstart controls.
- Single exponential motion curve (`cubic-bezier(0.16, 1, 0.3, 1)`) for color shifts, trace pulses, and inspector settle bars, honoring `prefers-reduced-motion`.

## Colors

A disciplined high-contrast blueprint palette anchored in deep Prussian diazo indigo, chalk-white drafting ink, fine cyan callouts, and rationed drafting-tape amber.

### Primary
- **Drafting-Tape Amber** (`#e9a82a`): Reserved for the primary download CTA (`Download Release v0.1.0`), active quickstart/transcript/filter tabs, selected gate check tiles, `REPORT.md` and release links, text selection highlight, and keyboard focus rings.
- **Lit Drafting Amber** (`#f5b63b`): Hover state for the primary CTA and interactive amber links.
- **Amber Ink Navy** (`#082032`): High-contrast dark ink paired against Drafting-Tape Amber fills on active tabs, selected gate buttons, and text selection.

### Secondary
- **Dimension Callout Cyan** (`#7dd3fc`): Used for schematic proof readouts (`40/40 exact`, `80/80 0-ULP`, `38/38 caught`), the `PASS` status in the gate schematic node, station telemetry counters, inline code spans, pipeline role tags, CLI phase badges, `Scaffolded` status chips, and trace-pulse borders.

### Tertiary
- **Verified Pass Green** (`#4ade80`): Marks `14/14 PASS` schedule cells, `Verified` language badges, and `[PASS]` lines inside verification transcripts.
- **Verified Pass Tint** (`rgba(74, 222, 128, 0.14)`): Subtle translucent wash filling `Verified` status badges.
- **Gate Divergence Red** (`#fca5a5`): Marks typical gate failure `<pre>` blocks in the 14-point inspector and `[DIFF]` float-mismatch lines in transcripts.
- **Gate Divergence Tint** (`rgba(248, 113, 113, 0.14)`): Defined semantic failure wash token alongside divergence diagnostics.

### Neutral
- **Prussian Diazo Indigo** (`#09283b`): Primary root sheet ground and repeating millimeter grid base.
- **Deep Blueprint Cavity** (`#061a2d`): Recessed containers including terminal transcripts, failure `<pre>` readouts, command search input, inactive filter buttons, and MCP tool chips.
- **Blueprint Strip Blue** (`#07273b`): Structural band fill for the top drawing header, sequential station index bars, table `<thead>` rows, inspector/pipeline headers, and footer bar.
- **Perimeter Rail Indigo** (`#071e38`): Outer coordinate frame strips housing `A1`–`F1` and `1`–`12` zone ticks.
- **Title Block Slate** (`#072238`): Container background for the quickstart Title Block, verified demo tables, gate selector matrix, diagnostic inspector, and command ledger rows.
- **Chalk White** (`#e8eff5`): Primary headlines, schematic stage labels, active nav links, command snippets, and the `zig-anything` geometric Z brand mark.
- **Drafted Chalk Dim** (`#cfe0ee`): Technical body prose, inactive navigation links, secondary table columns, and `card.svg` artifact links.
- **Faded Graphite Chalk** (`#9eb9d0`): Muted single-call marshaling disclosures, uppercase diagnostic field labels, transcript ratio counts, and input placeholders.
- **Orthographic Line Primary** (`rgba(232, 239, 245, 0.78)`): Primary `1.5px` structural rules enclosing the sheet frame, station bars, Title Block, and table headers.
- **Orthographic Line Mid** (`rgba(207, 224, 238, 0.56)`): Secondary `1px` dividers between tabs, table header columns, pipeline cells, and inactive button borders.
- **Orthographic Line Soft** (`rgba(207, 224, 238, 0.28)`): Subtle hairline borders separating ledger rows, mobile header dividers, and MCP tool chips.
- **Command Field Border** (`#b6cbe0`): Crisp `1.5px` light-slate border framing the quickstart command copy bar, Copy action buttons, and `#cmd-search` field.

### Named Rules
**The Rationed Amber Rule.** Drafting-Tape Amber (`#e9a82a`) appears exclusively on primary download actions, active selection fills, report/release hyperlinks, and `:focus-visible` outlines so the focal hierarchy never dilutes across dense indigo tables.

**The Cyan Dimension Rule.** Dimension Callout Cyan (`#7dd3fc`) carries telemetry metrics, inline code names, and proof status indicators—never decorative background washes outside one-shot trace highlight pulses.

## Typography

**Display Font:** `Big Shoulders` (self-hosted WOFF2, weight `700`, fallback `sans-serif`)
**Body Font:** `Finlandica Headline` (self-hosted WOFF2, weights `400` and `500`, fallback `system-ui, -apple-system, sans-serif`)
**Label/Mono Font:** `Blueprint Mono` (weights `400`, `500`, `600`) paired with `Iosevka Charon Mono` (weight `400`, fallback `ui-monospace, SFMono-Regular, monospace`)

**Character:** Tight, high-authority condensed uppercase display lettering (`Big Shoulders`) paired with clean technical prose (`Finlandica Headline`) and crisp tabular monospace (`Blueprint Mono` / `Iosevka Charon Mono`) engineered for zero-ambiguity float diffs, CLI flags, and metric tables.

### Hierarchy
- **Display** (`700`, `2.25rem` mobile / `3.6337cqw` [`~50px` at `1376px`] desktop, `lineHeight: 1.02`, `letterSpacing: "0.012em"`, uppercase): Hero thesis headline (`PORT TO ZIG. PROVE BEHAVIOR MATCHES.`).
- **Headline** (`500`, `1.25rem` mobile / `2.25cqw` desktop, `lineHeight: 1.05`, `letterSpacing: "-0.015em"`): Brand wordmark (`zig-anything`) in header and footer using `Finlandica Headline`.
- **Title** (`500`, `1rem`–`1.125rem` [`1.52cqw` fold header], `lineHeight: 1.25`, `letterSpacing: "0.025em"`): Numbered station bar headings (`02 // VERIFIED DEMOS` through `06 // COMMAND & 32-TOOL MCP LEDGER`) in `Blueprint Mono`.
- **Body** (`400`, `0.875rem`–`1rem` [`14px`–`16px`], `lineHeight: 1.5`, max line length `65ch`–`75ch`): Engineering explanations, marshaling notes, and gate enforcement descriptions in `Finlandica Headline` (desktop first-viewport hero summary renders in `Blueprint Mono` at `1.34cqw`, `lineHeight: 1.48`).
- **Label** (`600`, `0.75rem` [`12px`, `11px` compact chips], `lineHeight: 1.3`, `letterSpacing: "0.04em"`, `tabular-nums`): Table column headers (`TARGET`, `SOURCE`, `GATE`), perimeter coordinate ticks (`A1`–`F1`, `1`–`12`), uppercase diagnostic labels, status badges, and filter pills.
- **Mono** (`400`, `0.875rem` [`14px`], `lineHeight: 1.5`, `letterSpacing: "0.015em"`): Quickstart command bar, `Download Release v0.1.0` CTA (`Iosevka Charon Mono`), live terminal transcripts, failure `<pre>` blocks, and the 32 MCP tool name tiles.

### Named Rules
**The Tabular Metric Rule.** Every ratio (`40/40`, `80/80`, `14/14`, `38/38`), multiplier (`0.02x–0.36x`), step index (`01`–`06`), and coordinate label uses `font-variant-numeric: tabular-nums` so schematic nodes, schedules, and counter strips align vertically without jitter.

**The Single-Canvas Proportional Type Rule.** Within the desktop hero sheet (`>= 900px`), typography scales via container-query units (`cqw`) against the `1376 / 768` sheet width so all 33 regions maintain exact comp geometry without line-wrap drift.

## Layout

The page lives inside a centered `max-w-[1600px]` blueprint sheet split at the `900px` responsive threshold:

- **Desktop Orthographic Sheet (`>= 900px`):**
  - **First Viewport:** Locked to `aspect-ratio: 1376 / 768` (`container-type: inline-size`, `overflow: hidden`), tiling `blueprint-grid-texture.png` at `56.686% auto`. Percentage tokens (`--r-*-x/y/w/h`) position the `3.65%` top and bottom `A1`–`F1` rails, `2.18%` left and right `1`–`4` rails, `10.94%` header bar (`BrandMarkSvg`, wordmark, `Drawing ID: ZA-0.16.0`, 5 navigation links, and `verified-seal.png`), dominant `86.34% × 31.77%` `flow-schematic-plate.png` with 5 semantic stage labels and 4 clickable cyan proof callout buttons, lower-left display thesis + `Agent Skill Guide` link, lower-right `43.31% × 30.99%` stepped Title Block, and the `5.99%` Section `02 // VERIFIED DEMOS` fold preview strip.
  - **Sheet Body & Rails:** Transitions directly into a 3-column CSS Grid (`2.18% minmax(0, 1fr) 2.18%`), flanking Sections `02` through `06` and the footer with continuous row `5`–`12` coordinate rails and closing with a `28px` (`h-7`) bottom `A1`–`F1` coordinate bar.
- **Mobile Stack (`< 900px`):**
  - Drops absolute `cqw` positioning and side rails in favor of a full-width `1.5px`-framed vertical sheet (`16px`–`24px` section padding). The schematic collapses into a numbered `01`–`05` vertical stack with downward SVG arrows and a `2 × 2` proof callout grid, while dense multi-column desktop tables (`hidden md:block`) reflow into `1.5px`-bordered `<article>` cards (`md:hidden`).
- **Spacing Rhythm & Multi-Column Sections:**
  - Consistent `16px` (`p-4`) mobile / `24px` (`p-6`) desktop internal section padding and `16px`–`24px` (`gap-4` / `space-y-6`) vertical stacking.
  - Section `04` uses an asymmetric `1.15fr / 0.85fr` two-column desktop layout pairing three grouped gate selector matrices with the live diagnostic inspector. Section `05` arranges the 6-step porting loop in a `1 -> 2 -> 6` responsive station grid, and Section `06` arranges the 32 MCP tools in a `2 -> 4 -> 6` column grid (`8px` gap).

## Elevation & Depth

This design system is strictly flat and orthographic, carrying **zero ambient drop shadows** (`box-shadow` blur is never used to lift cards). Depth and structural hierarchy rely on five crisp tonal steps (`#071e38` outer margin -> `#07273b` header/station strip -> `#09283b` grid ground -> `#072238` panel slate -> `#061a2d` recessed code cavity) separated by `1.5px solid` chalk rules.

### Shadow Vocabulary
- **Perimeter Double-Rule Frame** (`box-shadow: inset -1.5px 0 0 rgba(232, 239, 245, 0.88), inset -5px 0 0 #071e38, inset -6.5px 0 0 rgba(232, 239, 245, 0.68)` and mirrored directional variants): Hard-edged `0px`-blur inset shadows drawing crisp double-ruled registration margins along the desktop coordinate rails.
- **Trace Jump Pulse** (`700ms cubic-bezier(0.16, 1, 0.3, 1) 1` keyframe pulsing `box-shadow: inset 0 0 0 1.5px var(--bp-cyan)` over `rgba(125, 211, 252, 0.34)` down to `0.14`): One-shot highlight when jumping from a hero schematic callout to a demo schedule row or proof transcript.
- **Inspector Settle Datum** (`260ms cubic-bezier(0.16, 1, 0.3, 1) 1` keyframe sweeping `box-shadow: inset 0 2px 0 0 var(--bp-amber)` to transparent): Top-edge amber registration line signaling active gate check updates.

### Named Rules
**The Flat Orthographic Rule.** Surfaces never cast blurred elevation shadows; hierarchy is established solely through recessed indigo cavities (`#061a2d` inside `#072238`), `1.5px` chalk framing, and double-ruled margin hairlines.

**The Single-Curve Motion Rule.** Every transition (`220ms` control state, `280ms` row highlight) and keyframe pulse (`260ms` settle, `700ms` trace) shares `cubic-bezier(0.16, 1, 0.3, 1)` and collapses to `0.01ms` under `prefers-reduced-motion: reduce`.

## Shapes

Sharp `0px` orthographic corners govern the structural sheet, coordinate rails, station bars, data tables, segmented tabs, gate selector grids, and status badges. Tactical corner rounding is restricted exclusively to three interactive control families inside quickstart and search surfaces:

- **0px (`none`):** Sheet frame, stepped Title Block, station bars, tables, gate tiles, transcript panels, status chips, filter buttons, and skip link.
- **4px (`sm`):** Secondary framed `Copy` buttons (`36px`–`40px` height), `Reset` action, and the CLI/MCP search input (`40px` height).
- **6px (`md`):** Framed quickstart command readout container (`#08243A` fill, `1.5px solid #b6cbe0` border).
- **9px (`lg`):** Primary CTA button (`Download Release v0.1.0`, `46px` height mobile / `6.77%` sheet height desktop).

Recurring geometric signatures include **8px chalk corner reticles** (overlapping `8px × 1.5px` and `1.5px × 8px` linear-gradient L-brackets anchored on all four corners of mobile schematic steps, transcript logs, and the diagnostic inspector), the **stepped architectural Title Block crown** (`63.5%` left label flange, `8.5%` recessed `36%`-height notch, `28%` right `DWG` stamp flange), and the scalloped metallic amber **14/14 Verified seal plate** (`assets/plates/verified-seal.png`).

## Components

### Buttons
Crisp, high-contrast rectangular triggers that snap immediately between Blueprint Panel/Header states and Drafting-Tape Amber without vertical lift.
- **Shape:** `9px` radius on primary CTA; `4px` radius on Copy triggers; `0px` radius on gate/filter/pagination controls.
- **Primary:** Drafting-Tape Amber (`#e9a82a`) fill, dark navy ink (`#082032` / `#0E1721`), `Iosevka Charon Mono` `14px`–`1.44cqw`, `46px` mobile height (`6.77%` desktop sheet height).
- **Hover / Focus:** Background shifts to Lit Drafting Amber (`#f5b63b`) across `220ms cubic-bezier(0.16, 1, 0.3, 1)`; keyboard focus draws a `2px solid` Drafting-Tape Amber ring offset `2px`.
- **Copy & Pagination:** Framed `1.5px solid #b6cbe0` (or `1px` mid-rule on inspector Prev/Next) over deep header/panel blue, shifting border and label text to `#e9a82a` on hover.

### Tabs & Filter Chips
Segmented blueprint selectors with zero outer radius and `1px` internal divider rules.
- **Style:** `0px` radius, `Blueprint Mono` `12px` (`tabular-nums`), minimum `36px`–`44px` touch target height, `1px solid` mid-rule borders.
- **State:** Unselected tabs rest on `#072238` / `#061a2d` with `#e8eff5` ink; active tab (`aria-selected="true"` or `aria-pressed="true"`) snaps to `#e9a82a` fill with `#082032` semibold ink. Status chips (`Verified` / `Scaffolded` / CLI phase tags) remain `0px` outlined rectangles in `#4ade80` (with `rgba(74, 222, 128, 0.14)` wash) or `#7dd3fc`.

### Cards / Containers
Ruled engineering compartments stepped down in lightness from panel slate (`#072238`) to deep cavity (`#061a2d`).
- **Corner Style:** Strictly `0px` radius.
- **Background:** `#072238` outer container with `#07273b` ruled header strip and `#061a2d` inner code/log well.
- **Shadow Strategy:** Flat; zero blurred drop shadows. One-shot inset cyan/amber border pulses mark active selections.
- **Border:** `1.5px solid rgba(232, 239, 245, 0.78)` outer perimeter with `1px` internal hairlines.
- **Internal Padding:** `12px`–`16px` (`p-3` to `p-4`) inside containers and `14px` (`px-3.5 py-3`) on desktop table cells.

### Inputs / Fields
Recessed search and command display bars framed by crisp light-slate ink borders.
- **Style:** `1.5px solid #b6cbe0`, `4px` radius (`6px` on command display bar), `#061a2d` deep cavity fill, `#e8eff5` monospace text, `#9eb9d0` placeholder.
- **Focus:** `2px solid #e9a82a` outline with `2px` offset and amber text caret (`caret-color: #e9a82a`).

### Navigation
Single-row monospace drawing header (`Proof`, `Gate`, `Languages`, `Commands`, `GitHub`) paired with the geometric bracketed Z mark (`logo.svg` / inline SVG), `zig-anything` wordmark, `Drawing ID: ZA-0.16.0`, and `verified-seal.png`.
- **Style & States:** `Blueprint Mono` (`1.35cqw` desktop, `12px` wrapping strip mobile), `1.5px` `#e8eff5` bottom underline on the active `Proof` anchor, shifting both text and underline to `#e9a82a` on hover.

### Stepped Architectural Title Block
Signature corner quickstart unit housing the asymmetric 3-flange notched crown (`LOCAL QUICKSTART // ZERO-CARGO` + `DWG ZA-0.16.0`), 4-tab install method switcher (`Build source`, `Agent prompt`, `Release v0.1.0`, `Install Zig 0.16+`), live command preview bar with `Copy`, and primary `Download Release v0.1.0` CTA.

### Gate Diagnostic Inspector
Signature two-pane interactive 14-point check explorer pairing 3 grouped selector grids (`Hygiene & Build`, `Anti-Cheat Guards`, `Behavior & Coverage`) with a corner-reticled diagnostic readout (`CHECK 01 // ...`, cyan group badge, `Enforces` prose, `--bp-fail` failure `<pre>`, `Selftest Proof`, and Prev/Next step buttons).

### Orthographic Verification Schematic
Signature hero diagram combining the raster `flow-schematic-plate.png` linework (5 horizontal stations + upper cyan feedback loop + 4 lower cyan leader elbows) with crisp semantic HTML stage labels and clickable proof callout buttons (`demo/fuzzy-zig`, `demo/colorsys-zig`, `demo/c-math-zig`, `selftest`) that smooth-scroll and trigger trace pulses below the fold.

## Do's and Don'ts

### Do:
- **Do** keep all data tables, station bars, segmented tabs, and diagnostic panels at `0px` radius with `1.5px` chalk perimeter rules and `1px` internal cell dividers.
- **Do** reserve Drafting-Tape Amber (`#e9a82a`) strictly for primary download actions, active selection fills, report/release links, and keyboard focus outlines.
- **Do** render schematic text labels, interactive callout buttons, tabs, and copyable commands as semantic HTML/React controls over raster plates rather than baking legible UI text into PNG images.
- **Do** apply `tabular-nums` (`font-variant-numeric: tabular-nums`) to every verification ratio, metric multiplier, step number, and coordinate tick.
- **Do** collapse the proportional `1376 / 768` sheet and `2.18%` side coordinate rails cleanly below `900px` into a single-column vertical flow stack and responsive `<article>` cards with `>= 36px`–`44px` tap targets.

### Don't:
- **Don't** add blurred ambient `box-shadow` elevations, glassmorphism blurs, or gradient card backgrounds on top of the flat Prussian diazo sheet.
- **Don't** introduce unrendered light-paper (`vellum`) surfaces into tables or panels, or mix soft pill radii (`rounded-full`) onto engineering badges and filter tabs.
- **Don't** replace `Big Shoulders`, `Finlandica Headline`, `Blueprint Mono`, or `Iosevka Charon Mono` with generic system UI sans/mono stacks or external icon-font packages.
- **Don't** omit `prefers-reduced-motion: reduce` overrides or `cubic-bezier(0.16, 1, 0.3, 1)` settle timing on trace pulses and state transitions.
- **Don't** strip honest engineering disclosures (`batch-recommended` single-call overhead, `Verified` vs `Scaffolded` status distinctions) or hardcode inline hex colors outside `:root` CSS custom properties.
