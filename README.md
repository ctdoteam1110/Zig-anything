# Zig Anything

**Port your app to Zig (0.16+) with your coding agent, and prove the port still behaves the same. Free and open source, runs on your machine, zero accounts.**

> `zig-anything` is a pure Zig 0.16.0 rewrite of [erkamyaman/rust-anything](https://github.com/erkamyaman/rust-anything), targeting **Zig** (`build.zig`, `src/port.zig`, WebAssembly + C-ABI shared libraries) instead of Rust/Cargo. Repository: [ctdoteam1110/Zig-anything](https://github.com/ctdoteam1110/Zig-anything).
>
> `zig-anything` has no magic translator inside. You or your coding agent write idiomatic Zig in `src/port.zig`. `zig-anything` records what the original code returns, throws, mutates, and prints, replays every recorded case against your Zig port, and calls the unit done only when `zig-anything gate` passes all 14 checks.

## Why

- **Done means identical behavior, not "it compiles".** `gate` passes only when 100% of recorded cases match, `zig fmt --check` passes, `zig build test` passes, anti-cheat checks (`literals`, `spawns`, `runtime`, `recording`, `size`) pass, and fresh held-out inputs match live.
- **One unit at a time.** TS/JS units compile to freestanding `wasm32` (loaded synchronously via Node `WebAssembly`), Python/C/Go/other units compile to host shared libraries (`.dll`/`.so`/`.dylib` loaded via zero-dep stdlib FFI). Callers keep the original API, and `disable` restores source files byte-for-byte.
- **Whole apps too.** `zig-anything app front-door` creates a native Zig CLI entry point (`zig/app`) that handles wired units in Zig and routes remaining commands to the original until `app lift` removes the fallback.
- **Zero-external-dependency runtime.** Written completely in Zig 0.16.0 (`std.Io`, `std.json`, `std.process`, `std.crypto`, `zig cc`). No Rust/Cargo toolchain required.

## Install & Build

Requires **Zig 0.16.0+**.

```sh
zig build -Doptimize=ReleaseFast
./zig-out/bin/zig-anything doctor
./zig-out/bin/zig-anything setup
```

Or install the npm wrapper after building:

```sh
npm link ./npm/zig-anything
```

## Quick Start

```sh
# 1. Rank migration plan (zero LLM tokens)
zig-anything analyze /path/to/repo -o plan.md

# 2. Scaffold a Zig package (`zig/<unit>-zig/`)
zig-anything bridge /path/to/repo src/fuzzy.ts --end-state replace

# 3. Record ground-truth edge cases + semantic traps from original
zig-anything record /path/to/repo/zig/fuzzy-zig

# 4. Implement the Zig logic in src/port.zig, then build + diff + gate
zig-anything build /path/to/repo/zig/fuzzy-zig
zig-anything diff /path/to/repo/zig/fuzzy-zig
zig-anything bench /path/to/repo/zig/fuzzy-zig
zig-anything gate /path/to/repo/zig/fuzzy-zig

# 5. Switch callers on (TS/JS, Python, PowerShell) and generate PR card
zig-anything enable /path/to/repo/zig/fuzzy-zig
zig-anything report /path/to/repo/zig/fuzzy-zig
```

One-command hot-path automation:

```sh
zig-anything go -- node bench.mjs
```

Verify the verifier itself (`diff` & `gate` catching planted wrong ports):

```sh
zig-anything selftest
```

## Languages

| Language | Unit | Bridge | Recorded and Replayed by |
| --- | --- | --- | --- |
| TypeScript / JavaScript | folder or file | `wasm32-freestanding` + `index.cjs` | Node.js |
| Python | module or folder | host dynamic lib + `ctypes` (`python/<pkg>/__init__.py`) | Python 3 |
| C | `.c` file | direct C-ABI symbols + `include/<pkg>.h` | Compiled via `zig cc -shared` |
| Go | package | C-ABI + `go/<pkg>/<pkg>.go` (cgo) | `go` toolchain |
| Ruby / Java / Kotlin / PHP / C# / PowerShell / Swift | module/file | C-ABI shared lib + generated FFI wrapper | Native runtime |

## Commands

| Command | Purpose |
| --- | --- |
| `analyze <repo>` | Ranked migration plan (`--json`, `--whole-app`, `-o plan.md`) |
| `profile <repo> -- <cmd>` | Time workload & advise hot/batch units |
| `go <repo> -- <cmd>` | End-to-end hot-path loop (`--agent`, `--function`) |
| `bridge <repo> <unit>` | Scaffold Zig package (`--kind wasm\|c-abi`, `--batch fn:param`, `--end-state`) |
| `refresh <pkg>` | Regenerate `src/ffi.zig` and wrapper after signature edits in `src/port.zig` |
| `record <pkg>` | Capture edge cases & traps into `cases.jsonl` + `recorded-from.json` |
| `build <pkg>` | Run `zig build` (`--release` for `ReleaseFast`) |
| `diff <pkg>` | Replay recorded cases against Zig port (`--redact`, `--json`) |
| `bench <pkg>` | Compare original vs Zig port execution speed |
| `fuzz <pkg>` | Run fresh seeded inputs (`--keep`, `--generator`, `--time`) |
| `shadow <pkg>` | Generate side-by-side shadow wrapper (`ZIG_ANYTHING_MODE=old\|shadow\|new`) |
| `gate <pkg>` | 14-point definition-of-done & anti-cheat check (`--json`, `--json-events`) |
| `selftest` | Plant wrong Zig ports in temp dir and confirm `diff`/`gate` catch every bug |
| `enable` / `disable <pkg>` | Switch callers on/off in place |
| `report <pkg>` | Write `report/REPORT.md` and `report/card.svg` |
| `map <repo>` | Unit/package port map (`--write`, `--check`, `--json`) |
| `log <repo>` | Read append-only `zig/audit.jsonl` |
| `rules <repo>` | List or `--add` behavioral rules in `zig/RULES.md` |
| `obligations <repo>` | Surface obligations inventory (`--evidence`, `--check`, `waive`, `attest`, `fallbacks`) |
| `app record\|replay\|front-door\|wire\|lift\|drift` | Whole-app incremental Zig rewrite |
| `new <dir>` / `spec approve\|check` | Spec-first brand new Zig CLI app |
| `package <pkg>` / `clean` / `doctor` / `setup` / `mcp` | Packaging, cache cleanup, diagnostics, agent setup, MCP stdio server |

## License

[MIT](./LICENSE-MIT). Rewritten in pure Zig 0.16.0 inspired by and compatible in workflow with `erkamyaman/rust-anything`.
