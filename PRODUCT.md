# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Systems engineers, performance-minded maintainers, and developers using coding agents (Claude Code, Codex, Gemini CLI, Cursor, OpenCode) who want to incrementally port hot functions or whole CLIs/apps from TypeScript, Python, C, and other languages into pure Zig 0.16+ without silent regressions.

## Product Purpose

`zig-anything` is a pure Zig 0.16.0 CLI and 32-tool MCP verification harness (zero Cargo, local-only) that records exact runtime behavior of existing functions and gates every candidate `src/port.zig` rewrite through a 14-point verification suite before callers switch over. The website (`website/`, published at `https://ctdoteam1110.github.io/Zig-anything/`) must persuade skeptical engineers to install or try `zig-anything` right away (build from source, download Release v0.1.0, copy the Agent Skill prompt, or auto-install Zig 0.16+) by proving its verification guarantees directly on the page.

## Positioning

Unlike AI code converters that rewrite files and hope tests pass, `zig-anything` locks original runtime outputs, errors, and edge traps into `cases.jsonl` with a SHA-256 `recorded-from.json` origin lock, enforces 14 automated hygiene and anti-cheat checks (including live held-out fuzz inputs), verifies its own guards via an adversarial 38/38 `selftest` across 13 planted tamper classes, and keeps every rollout reversible with a per-unit kill switch (`ZIG_ANYTHING_UNIT_<NAME>=original`).

## Operating Context

- Local terminal CLI (`zig-anything`) and stdio MCP server (`zig-anything mcp`, 32 tools) invoked by developers and coding agents.
- Core porting loop: `analyze` -> `bridge` (wasm32-freestanding or C-ABI) -> `record` -> write `src/port.zig` -> `gate` (14/14 checks) -> `enable` / `disable`.
- Prebuilt binaries published on GitHub Releases `v0.1.0` (`Linux x86_64`, `macOS arm64`, `Windows x86_64`, plus `SHA256SUMS.txt`).
- Companion agent skills shipped in `skills/zig-anything/SKILL.md` and `skills/zig-install/SKILL.md` (mirrored in `plugin/skills/`).

## Capabilities and Constraints

- Static Vite 6 + React 19 + TypeScript 5.7 + Tailwind CSS v4 site in `website/`, deployed to GitHub Pages under base path `/Zig-anything/` (`website/vite.config.ts`).
- Must preserve 100% factual repository data and interactive capabilities currently represented in `website/src/data.ts` and `website/src/App.tsx`:
  - 4 install/quickstart paths (`Build source`, `Agent prompt`, `Release v0.1.0`, `Install Zig 0.16+`) with working copy-to-clipboard feedback.
  - Interactive verification proof transcripts (`gate 14/14`, `selftest 38/38`, `diff -> fix` 1-ULP FMA case).
  - 6-step porting pipeline (`analyze`, `bridge`, `record`, `src/port.zig`, `gate`, `enable`).
  - 3 end-to-end verified demos (`demo/fuzzy-zig`, `demo/colorsys-zig`, `demo/c-math-zig`) plus adversarial `selftest` (`38/38 PASS`), including honest single-call marshaling overhead disclosures (`batch-recommended`).
  - Interactive 14-point gate inspector covering every check in `src/gate.zig`.
  - 11-language support matrix (3 `Verified`: TypeScript/JS, Python, C; 8 `Scaffolded`: Go, Ruby, Java & Kotlin, PHP/C#/Swift, PowerShell) linking to real language guides and `docs/STATUS.md`.
  - Searchable, phase-filterable 21 CLI command + 32 MCP tool ledger synchronized with URL query parameters (`?phase=` and `?q=`).
- No fabricated metrics, testimonials, customer logos, or unverified speed claims.
- All asset paths must work under `/Zig-anything/` base path; avoid `import.meta.env` unless `vite-env.d.ts` is added (`website/tsconfig.json` has `strict: true`).

## Brand Commitments

- Name: `zig-anything` / `Zig Anything`, targeting Zig `0.16.0+`, Release `v0.1.0`, repository `https://github.com/ctdoteam1110/Zig-anything`.
- No binding constraint to preserve the previous website visual appearance, dark-slate/amber theme, old layout, or prior `logo.svg` treatment — the user explicitly authorized a full visual-world replacement.

## Evidence on Hand

- `website/src/data.ts`: Verified metrics, transcripts, 14 gate checks, 11 language bridges, 21 CLI commands, and 32 MCP tool names.
- `demo/fuzzy-zig` (TypeScript -> `wasm32-freestanding`, `40/40 exact`, `50/50` held-out, `14/14 PASS`, `0.06x` single-call `batch-recommended`).
- `demo/colorsys-zig` (Python -> Host DLL/SO + `ctypes`, `80/80 exact`, `100/100` held-out, `14/14 PASS`, `0.02x` single-call `batch-recommended`).
- `demo/c-math-zig` (C -> Direct C ABI `-ffp-contract=off`, `80/80 exact`, `100/100` held-out, `14/14 PASS`, `0.36x` single-call `batch-recommended`).
- `src/selftest.zig`: `38/38 PASS` across 13 planted failure/tamper classes (`0 unexpected`, `0 not-caught`), verified on Linux/macOS/Windows CI.
- `website/public/logo.svg` and `docs/assets/*.svg` exist in the repository (not visually binding on the replacement world).
- Absent (must not fabricate): external customer logos, third-party testimonials, production user counts, paid tiers, or cloud hosted execution.

## Product Principles

- Proof beats promises: every engineering claim on the page is backed by a reproducible local command, exact pass ratio, or real failure diagnostic.
- Honest boundaries: disclose marshaling overhead (`batch-recommended`) and clearly distinguish `Verified` from `Scaffolded` languages.
- Zero friction to first run: a visitor can copy a real command, grab Release v0.1.0, or hand the Agent Skill prompt to their coding agent within seconds.
- Anti-cheat credibility: show exactly how `src/gate.zig` defeats shortcuts (hardcoded tables, shell-outs, reading `cases.jsonl`, tampering with tolerances).

## Accessibility & Inclusion

- Semantic HTML landmarks, keyboard-operable tabs/filters/controls, accessible names and live announcements for copy/filter feedback, readable contrast across all surfaces, and `prefers-reduced-motion` support.
