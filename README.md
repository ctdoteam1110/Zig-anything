<p align="center">
  <a href="https://ctdoteam1110.github.io/Zig-anything/">
    <img src="docs/assets/logo.svg" width="140" height="140" alt="Zig Anything logo">
  </a>
</p>

<h1 align="center">Zig Anything</h1>

<p align="center"><b>Port your app to Zig (0.16+) with your coding agent, and prove the port still behaves the same. Free and open source, runs on your machine, no account.</b></p>

<p align="center">
  <a href="https://ziglang.org/"><img src="https://img.shields.io/badge/zig-0.16.0%2B-F7A41D?style=flat&colorA=111111&colorB=F7A41D&logo=zig&logoColor=white" alt="Zig 0.16.0+"></a>
  <a href="https://github.com/ctdoteam1110/Zig-anything/stargazers"><img src="https://img.shields.io/github/stars/ctdoteam1110/Zig-anything?style=flat&colorA=111111&colorB=F7A41D&label=stars" alt="GitHub stars"></a>
  <a href="https://github.com/ctdoteam1110/Zig-anything/network/members"><img src="https://img.shields.io/github/forks/ctdoteam1110/Zig-anything?style=flat&colorA=111111&colorB=F7A41D&label=forks" alt="GitHub forks"></a>
  <a href="https://github.com/ctdoteam1110/Zig-anything/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/ctdoteam1110/Zig-anything/ci.yml?branch=main&style=flat&colorA=111111&colorB=F7A41D&label=CI" alt="CI status"></a>
  <a href="#verified-demos"><img src="https://img.shields.io/badge/gate-14%2F14%20checks-16a34a?style=flat&colorA=111111&colorB=16a34a" alt="14-point gate"></a>
  <a href="#verified-demos"><img src="https://img.shields.io/badge/selftest-38%2F38%20caught-16a34a?style=flat&colorA=111111&colorB=16a34a" alt="Selftest 38/38"></a>
  <a href="#license"><img src="https://img.shields.io/badge/license-MIT-111111?style=flat&colorA=111111&colorB=F7A41D" alt="MIT license"></a>
</p>

<p align="center">
  <sub>
    <a href="docs/README_VI.md">Tiếng Việt</a> ·
    <a href="docs/README_ZH.md">简体中文</a> ·
    <a href="docs/README_ZH-TW.md">繁體中文</a> ·
    <a href="docs/README_JA.md">日本語</a> ·
    <a href="docs/README_KO.md">한국어</a> ·
    <a href="docs/README_TR.md">Türkçe</a> ·
    <a href="docs/README_DE.md">Deutsch</a> ·
    <a href="docs/README_FR.md">Français</a> ·
    <a href="docs/README_ES.md">Español</a> ·
    <a href="docs/README_PT.md">Português</a> ·
    <a href="docs/README_RU.md">Русский</a>
  </sub>
</p>

> **Pure Zig 0.16.0 rewrite** inspired by and compatible in workflow with [`erkamyaman/rust-anything`](https://github.com/erkamyaman/rust-anything) — targeting **Zig** (`build.zig`, `src/port.zig`, `wasm32-freestanding`, C-ABI shared libraries, and zero Cargo/Rust dependencies).
>
> Zig Anything has no magic translator inside. You or your coding agent write the Zig. Zig Anything records what the original code returns, throws, mutates, and prints, replays every recorded case against your port, and calls the unit done only when all 14 checks in `gate` pass. [Website](https://ctdoteam1110.github.io/Zig-anything/) · [How it works](docs/how-it-works.md) · [Demos](demo/README.md) · [Language Status](docs/STATUS.md)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/how-it-works-dark.svg">
    <img src="docs/assets/how-it-works-light.svg" width="880" alt="Unit port pipeline: analyze plans what to port; zig-anything go bridges, records, hands the port to your agent, gates all 14 checks, and switches callers on">
  </picture>
</p>

**Contents:** [Why](#why) · [Install](#install) · [Try it](#try-it) · [Verified Demos](#verified-demos) · [How it works](#how-it-works) · [Languages](#languages) · [Commands](#commands) · [Security and privacy](#security-and-privacy) · [License](#license) · [Community](#community)

## Why

Coding agents made rewriting cheap. The hard part is proving the Zig version is actually the same: same outputs, same errors, same edge cases (`NaN`, `-0`, Unicode, boundary traps).

- **Done means identical behavior, not "it compiles".** `gate` passes only when 100% of recorded cases match, `zig fmt --check` and `zig build test` pass, anti-cheat checks (`literals`, `spawns`, `runtime`, `recording`, `unsafe`, `stubs`, `size`) pass, and fresh held-out fuzz inputs match live.
- **One function at a time.** TS/JS units compile to `wasm32-freestanding` (loaded synchronously via Node `WebAssembly`); Python, C, Go, and other languages compile to host dynamic libraries (`.dll` / `.so` / `.dylib`). Callers keep their exact API, and `disable` restores source files byte-for-byte.
- **Whole apps too.** `app front-door` scaffolds `zig/app`, a native Zig binary owning the CLI entry point that serves wired units in Zig and routes remaining commands to the original until `app lift` removes the fallback.
- **Zero-external-dependency runtime.** Written completely in pure Zig 0.16.0 (`std.Io`, `std.json`, `std.process`, `std.crypto`, `zig cc`). No Rust/Cargo toolchain, no remote API, zero telemetry, no accounts.
- **Verified against adversaries.** Tested end-to-end across TS/WASM, Python/`ctypes`, and C/`zig cc` demos at **14/14 PASS**, plus `zig-anything selftest` catching **38/38** planted wrong ports and tamper scenarios with `0 unexpected`. See [Verified Demos](#verified-demos).

## Install

Requires **Zig 0.16.0+**.

Paste this into your coding agent:

```text
Clone https://github.com/ctdoteam1110/Zig-anything.git, build with `zig build -Doptimize=ReleaseFast`, and run `zig-anything setup` and `zig-anything doctor`. Then run `zig-anything go -- <slow command of this app>` and finish the port until `zig-anything gate` passes.
```

Or build from source yourself:

```sh
git clone https://github.com/ctdoteam1110/Zig-anything.git
cd Zig-anything
zig build -Doptimize=ReleaseFast
./zig-out/bin/zig-anything doctor   # checks runtimes your original needs + fixes
./zig-out/bin/zig-anything setup    # configures Claude Code, Codex, Cursor, Gemini CLI, OpenCode
```

Optional Node/NPM CLI wrapper after building:

```sh
npm link ./npm/zig-anything
```

**Agents:** see [skills/zig-anything/SKILL.md](skills/zig-anything/SKILL.md), [skills/zig-anything/zig-engineering.md](skills/zig-anything/zig-engineering.md) (memory safety, version pinning, C-interop, concurrency & polymorphism guardrails vs Rust), per-language guides under [skills/zig-anything/languages/](skills/zig-anything/languages/), [skills/zig-install/SKILL.md](skills/zig-install/SKILL.md) (cross-OS auto-install + `zvm`/`mise`/`asdf` pinning), and [CLAUDE.md](CLAUDE.md).

## Why Zig 0.16 Guardrails Matter (vs Rust)

- **No Borrow Checker**: Unit tests enforce `std.testing.allocator` (`DebugAllocator`) leak & double-free checks; bridged calls scope temporary allocations in per-request `ArenaAllocator`s with immediate `defer`/`errdefer`; generated `build.zig` exposes `-Dsanitize-c=full` & `-Dsanitize-thread=true` alongside `zig-anything fuzz` and `std.testing.fuzz`.
- **Pre-1.0 Stability**: Zig `0.16.0` is pinned in `.zigversion`, `mise.toml`, and CI (`doctor` checks pin drift and `zvm`/`mise`); volatile stdlib APIs live behind `src/compat.zig` (and `src/fs_util.zig`).
- **Ecosystem, Concurrency & Polymorphism**: Mature C/C++ libraries (`SQLite`, `OpenSSL`, `zlib`, `libcurl`, `libuv`) link directly via `@cImport` + `zig build`; parallel tasks use `std.Io.Threaded` + `std.Io.Queue` (`io_uring` / `libuv` for high-concurrency I/O); interfaces use `comptime` duck-typing, `union(enum)`, or `{ ptr, vtable }` (`Allocator` pattern). See [docs/zig-vs-rust.md](docs/zig-vs-rust.md).

## Try it

Paste this into your agent after setup, replacing `<slow command of this app>`:

```text
Run zig-anything go -- <slow command of this app> and finish the port until zig-anything gate passes.
```

`go` profiles your workload, selects the hottest portable unit, scaffolds `zig/<unit>-zig/`, records ground truth + traps, hands only `src/port.zig` to your agent, gates it, and switches callers on when every check passes.

Want the manual step-by-step workflow first?

```sh
# 1. Rank migration plan (zero LLM tokens)
zig-anything analyze /path/to/repo -o plan.md

# 2. Scaffold a Zig package (`zig/<unit>-zig/`)
zig-anything bridge /path/to/repo src/fuzzy.ts --end-state replace

# 3. Record ground truth + boundary traps (or `--from-tests`)
zig-anything record /path/to/repo/zig/fuzzy-zig --count 40

# 4. Implement src/port.zig, then build, diff, bench, and gate
zig-anything build /path/to/repo/zig/fuzzy-zig
zig-anything diff /path/to/repo/zig/fuzzy-zig
zig-anything bench /path/to/repo/zig/fuzzy-zig
zig-anything gate /path/to/repo/zig/fuzzy-zig

# 5. Switch callers on and generate PR card + port map
zig-anything enable /path/to/repo/zig/fuzzy-zig
zig-anything report /path/to/repo/zig/fuzzy-zig
zig-anything map /path/to/repo --write
```

## Verified Demos

Real local runs built, recorded, diffed, gated, and reported with `./zig-out/bin/zig-anything` ([demo overview](demo/README.md)):

| Suite / Demo | Source | Bridge / Verification | Behavior & Held-out | Gate / Result |
| --- | --- | --- | --- | --- |
| [`demo/fuzzy-zig`](demo/fuzzy-zig/) | TypeScript (`fuzzy.ts`) | `wasm32-freestanding` + `index.cjs` | **40/40** recorded (`exact`) + **50/50** held-out | **14/14 PASS** · [Report](demo/fuzzy-zig/zig/fuzzy-zig/report/REPORT.md) · [Card](demo/fuzzy-zig/zig/fuzzy-zig/report/card.svg) |
| [`demo/colorsys-zig`](demo/colorsys-zig/) | Python (`colorsys_demo.py`) | Host DLL/SO + `ctypes` | **80/80** recorded (`exact`) + **100/100** held-out | **14/14 PASS** · [Report](demo/colorsys-zig/zig/colorsys_demo-zig/report/REPORT.md) · [Card](demo/colorsys-zig/zig/colorsys_demo-zig/report/card.svg) |
| [`demo/c-math-zig`](demo/c-math-zig/) | C (`vec_math.c`) | Direct C ABI (`zig cc -ffp-contract=off`) | **80/80** recorded (`exact`) + **100/100** held-out | **14/14 PASS** · [Report](demo/c-math-zig/zig/vec_math-zig/report/REPORT.md) · [Card](demo/c-math-zig/zig/vec_math-zig/report/card.svg) |
| `zig-anything selftest` | TS, Python, C fixtures | 13 planted bug & tamper classes per language | Every planted bug caught by its expected check (`0 unexpected`) | **38/38 PASS** |

> [!NOTE]
> Crossing an FFI or JSON/WASM boundary on a single tiny function per call carries marshaling overhead (`bench` marks micro-calls as `batch-recommended`, e.g., `0.02x`–`0.36x` per call in these small demos). Use `--batch fn:param` or port hot loops and multi-step units so the native Zig speedup amortizes boundary crossings.

## How it works

**What counts as done.** Behavior, not hand-written unit tests alone. `record` captures inputs, return values, typed errors, mutated arguments, and stdout from the original into `cases.jsonl`, plus a `recorded-from.json` origin lock (`SHA` + settings). A port passes `gate` only when 100% of recorded cases match, `zig fmt --check`, `zig build`, and `zig build test` succeed, static & runtime guards detect no hardcoded tables, stubs, child spawns, or recording file reads, and 50+ freshly generated held-out fuzz inputs match live.

**Semantic trap inputs.** Generated recordings include adversarial inputs automatically (`NaN`, `Infinity`, `-Infinity`, `-0`, large exponents, empty/whitespace strings, Unicode case-folding traps like `İstanbul`/`straße`, `__proto__`, `constructor`, boundaries around integer limits). For C units compiled with `zig cc`, `-ffp-contract=off` preserves strict IEEE-754 non-FMA parity across Debug/Release Zig builds.

**Your existing tests become cases.** `record --from-tests -- npx jest` (or `pytest`) instruments calls made by your own test suite. `--pin-clock` synchronizes clocks and deterministic PRNG seeds across original and Zig (`src/pinned.zig`).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/how-it-works-app-dark.svg">
    <img src="docs/assets/how-it-works-app-light.svg" width="880" alt="Whole-app migration: analyze maps modules and routes, app record captures CLI/HTTP behavior and side effects, zig/app owns the front door, app wire moves units over one by one until obligations --check passes and app lift removes the legacy runtime">
  </picture>
</p>

**Whole apps: CLIs and servers.** `app record` captures CLI invocations (exit code, stdout, stderr, written files) or HTTP responses (`--http`), plus side effects (`--effects http,smtp`, `--db-dump`). `app front-door` creates a native Zig CLI entry point (`zig/app`) delegating unported units back to the original. `app wire` moves gated units over incrementally while `app replay` enforces 100% parity at every commit until fallback reaches 0% and `app lift` finalizes a standalone Zig binary.

**Spec-first new apps.** Starting greenfield? `zig-anything new <dir>` creates a structured `SPEC.md` + `cases.jsonl` contract; `spec approve` locks the spec before `spec check` verifies your Zig implementation (`src/main.zig`) matches every case.

**Obligations and rules.** `obligations <repo> --evidence` maps exports, CLI commands, flags, HTTP routes, env vars, and error paths to recorded cases; `obligations --check` blocks `app lift` until uncovered items are exercised, attested (`obligations attest`), or waived (`obligations waive`) via ADRs. Behavioral fixes saved via `rules --add "<rule>"` are injected into every subsequent bridge/port workflow.

**MCP & AI agent tooling.** `zig-anything setup` configures `.mcp.json` and agent skills (`skills/zig-anything/SKILL.md`), and `zig-anything mcp` runs a built-in JSON-RPC stdio server exposing **32** inspection, porting, verification, and whole-app tools.

## Languages

| Language | Status | Bridge Strategy | Notes |
| --- | --- | --- | --- |
| TypeScript / JavaScript | **Verified** | `wasm32-freestanding` + `index.cjs` | Live `record`, `diff`, `fuzz`, `gate` (`14/14`), `selftest` via Node 22+ |
| Python | **Verified** | Host `.dll`/`.so`/`.dylib` + `ctypes` | Live `record`, `diff`, `fuzz`, `gate` (`14/14`), `selftest` via Python 3 |
| C | **Verified** | Direct C ABI (`zig cc -shared -ffp-contract=off`) | Live `record`, `diff`, `fuzz`, `gate` (`14/14`), `selftest` + `include/<pkg>.h` |
| Go | Scaffolded | C-ABI + `go/<pkg>/<pkg>.go` (`cgo`) | Static analysis, risk detection & cgo bridge codegen ready |
| Ruby, Java, Kotlin, PHP, C#, PowerShell, Swift | Scaffolded | C-ABI + language-native FFI wrapper | Full static analysis, 36 risk patterns & wrapper generation ready |

Details and support matrix: [docs/STATUS.md](docs/STATUS.md) · [docs/languages.md](docs/languages.md) · [docs/types.md](docs/types.md)

## Commands

| Command | What it does |
| --- | --- |
| `zig-anything go <repo> -- <workload>` | Profile, bridge the hottest unit, record it, hand `src/port.zig` to your agent, gate it, switch on |
| `zig-anything analyze <repo>` | Ranked migration plan: units, readiness scores, 36 risk patterns, call graph (`--json`, `--whole-app`) |
| `zig-anything profile <repo> -- <cmd>` | Benchmark workload & advise hot units and `--batch` candidates (`--json`) |
| `zig-anything bridge <repo> <unit>` | Scaffold Zig package (`zig/<unit>-zig/`) with `build.zig`, `src/ffi.zig`, `src/port.zig`, host glue |
| `zig-anything refresh <pkg>` | Regenerate `src/ffi.zig` and host wrappers after updating exports in `src/port.zig` |
| `zig-anything record <pkg>` | Record original outputs, errors, stdout, mutations, and semantic traps (`--inputs`, `--from-tests`, `--pin-clock`) |
| `zig-anything build <pkg>` | Run `zig build` (`--release` for `-Doptimize=ReleaseFast`) |
| `zig-anything diff <pkg>` | Replay every recorded case against Zig (`--redact`, `--json`) |
| `zig-anything bench <pkg>` | Compare original vs Zig latency across recorded calls, bridge included (`--json`) |
| `zig-anything fuzz <pkg>` | Run fresh seeded inputs against both sides (`--keep`, `--generator`, `--time`) |
| `zig-anything shadow <pkg>` | Generate side-by-side shadow wrapper (`ZIG_ANYTHING_MODE=old\|shadow\|new`) |
| `zig-anything gate <pkg>` | Run all 14 definition-of-done & anti-cheat checks + held-out fuzz (`--json`, `--json-events`) |
| `zig-anything selftest` | Plant adversarial wrong ports across TS, Python, C in temp dirs and verify `diff`/`gate` catch every one |
| `zig-anything enable` / `disable <pkg>` | Switch callers to Zig (`enable`), or restore original code byte-for-byte (`disable`) |
| `zig-anything report <pkg>` | Generate `report/REPORT.md`, `report/report.json`, and SVG `report/card.svg` |
| `zig-anything app record\|front-door\|wire\|replay\|lift\|drift` | Record, front-door, incrementally wire, replay, lift, and drift-check a whole CLI or HTTP app |
| `zig-anything new` / `spec approve\|check` | Scaffold and verify greenfield spec-first Zig applications |
| `zig-anything rules` / `obligations` / `map` / `log` | Manage behavioral rules, obligation ADRs, unit port maps, and append-only `zig/audit.jsonl` |
| `zig-anything setup` / `doctor` / `package` / `clean` / `mcp` | Configure coding agents, check toolchains, package artifacts, clean caches, run MCP stdio server |

## Security and privacy

Recording runs your original codebase directly. Run against a test workspace or staging database; use `record --sandbox` / `app record --sandbox` on POSIX systems when isolation is available (`doctor` reports host capabilities).

- **Local-only execution:** The CLI, MCP server, analyzer, and skills make zero network calls with your source code, recordings, or reports.
- **Zero accounts & zero telemetry:** Everything writes strictly under your repo's `zig/` folder or `.zig-anything/` state.
- **Safe public bug reports:** Pass `--redact` to `diff` or `gate` to replace raw payloads with types, byte lengths, and FNV-64 structural hashes.

See [docs/privacy.md](docs/privacy.md) and [SECURITY.md](SECURITY.md) for details.

## License

Licensed under [MIT](./LICENSE-MIT). Ports and generated code in your repository are yours.

Pure Zig 0.16.0 rewrite inspired by [`erkamyaman/rust-anything`](https://github.com/erkamyaman/rust-anything). Unless you explicitly state otherwise, contributions submitted to this repository are licensed under MIT without additional terms or conditions.

## Community

- Source & Releases: [ctdoteam1110/Zig-anything](https://github.com/ctdoteam1110/Zig-anything)
- Bug Reports & Feature Requests: [GitHub Issues](https://github.com/ctdoteam1110/Zig-anything/issues)
- Contributions: [CONTRIBUTING.md](CONTRIBUTING.md) · [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) · [DECISIONS.md](DECISIONS.md)
