---
name: zig-anything
description: Port or migrate TypeScript/JavaScript, Python, C, Go, Ruby, Java, Kotlin, PHP, C#, PowerShell or Swift code and apps to pure Zig (0.16.0+) using the zig-anything CLI or MCP server — profile hot functions, analyze migration plans, bridge one unit at a time (WASM or C ABI), record ground-truth behavior, port src/port.zig, diff, bench, shadow, gate all 14 checks, migrate whole apps via zig/app, or build spec-first Zig CLIs with zig-anything new. Use when asked to rewrite, port, or migrate code or an application to Zig, speed up slow code with Zig, plan a Zig migration, or install Zig 0.16+ for porting.
---

# Migration to Zig 0.16 with `zig-anything`

`zig-anything` captures ground truth; you write idiomatic **Zig 0.16.0+** in `src/port.zig`. Migrate **one unit at a time**, even when porting an entire repository, and call a unit done only when `zig-anything gate <pkg>` passes all 14 checks.

## Route first by goal

- **Zig is missing or `< 0.16.0` on this machine**: read [install-zig.md](install-zig.md) (or the full cross-OS [`zig-install` skill](../zig-install/SKILL.md)) and install `0.16.0+` before running any build or port.
- **Whole app to a pure Zig binary or library** (keeping the original only as reference): read [whole-app.md](whole-app.md) first and follow it end to end (`analyze --whole-app` -> ADR interview -> `app record` -> `app front-door` -> unit-by-unit `app wire` -> `obligations --check` -> `app lift`).
- **Brand new Zig CLI app with no existing codebase**: read [new-app.md](new-app.md) first (`new` -> `SPEC.md` + `spec/cases/*.toml` -> user `spec approve` -> `spec check`).
- **Memory safety, Zig version pinning, C-interop, concurrency, and polymorphism patterns**: read [zig-engineering.md](zig-engineering.md) (practical mitigations where Zig 0.16 differs from Rust).
- **Language-specific porting rules & Zig 0.16 type maps**: before editing `src/port.zig`, read the matching file in [languages/](languages/):
  [typescript.md](languages/typescript.md), [python.md](languages/python.md), [c.md](languages/c.md),
  [go.md](languages/go.md), [ruby.md](languages/ruby.md), [java.md](languages/java.md),
  [kotlin.md](languages/kotlin.md), [php.md](languages/php.md), [csharp.md](languages/csharp.md),
  [powershell.md](languages/powershell.md), [swift.md](languages/swift.md).

## Tooling & environment readiness

Check Zig and source-language runtimes first:

```sh
zig-anything doctor            # or --json (checks zig >= 0.16.0, node, python3, go, ruby, javac, php, dotnet, pwsh, swiftc, git)
```

- **MCP vs CLI**: `zig-anything setup` registers `.mcp.json` (`zig-anything mcp`, exposing 32 tools). Use MCP tools when available, or invoke the CLI identically (`zig-anything <cmd>`).
- **If `zig-anything` itself is not installed**: clone `https://github.com/ctdoteam1110/Zig-anything.git`, run `zig build -Doptimize=ReleaseFast`, put `./zig-out/bin` on `PATH` (or run `./zig-out/bin/zig-anything`), and run `zig-anything doctor` + `zig-anything setup`.
- **Execution status matrix**:
  - **Live end-to-end verified**: TypeScript/JavaScript (`wasm32-freestanding` + `index.cjs` via Node 22+), Python (host DLL/SO/DYLIB + `ctypes` via Python 3), and C (direct C-ABI symbols via `zig cc -shared -ffp-contract=off` + `include/<pkg>.h`).
  - **Scaffolded C-ABI + wrapper codegen**: Go (`cgo`), Ruby, Java, Kotlin, PHP, C#, PowerShell, Swift (`bridge`, `analyze`, 36 risks, and host wrappers compile; live runtime drivers require explicit native test commands or C-ABI driver wiring). Tell the user upfront when a language relies on scaffolded C-ABI wrappers rather than an automated Node/Python/C live driver.

## Only the slow part: `go`

When the user wants a slow workload accelerated rather than a full repo migration, `go` chains profiling, bridging, recording, task creation, verification, and enabling:

```sh
zig-anything go -- python3 app.py     # Step A: profiles, bridges hottest unit, records cases, writes zig/<fn>-zig/TASK.md
# Edit ONLY zig/<fn>-zig/src/port.zig according to TASK.md and zig/RULES.md, then re-run:
zig-anything go -- python3 app.py     # Step B: builds, diffs, runs gate (14/14), and enables when passing
```

- **Do NOT pass `--agent` when you are the agent**: `--agent "<cmd>"` spawns a second external agent process. Leave `--agent` unset, inspect `TASK.md`, port `src/port.zig` yourself, verify `build`, `diff`, `bench`, `gate`, and re-run `go`.
- Use `--function <name>` to target a specific function instead of the profiler's top pick, or `--root <repo>` / `--lang <lang>` when invoking outside repo root.
- If `bench` reports `batch-recommended` (micro-call slower due to WASM/FFI marshaling overhead), re-bridge with `--batch <fn>:<param>` or port the caller loop too.

## 0. Profile: measure before optimizing

When speed is the goal, profile a real workload first:

```sh
zig-anything profile <repo> -- node bench.mjs
zig-anything profile <repo> --json
```

- **Tiny leaf functions**: A trivial helper called one element at a time across JSON/WASM/FFI will test **slower** than V8/CPython/JVM native JIT (`0.02x–0.36x` per single crossing). Either keep tiny helpers in the host language, batch them with `--batch fn:param`, or port the enclosing hot loop.
- **Migration without speed goal**: Skip profiling and start at Step 1 (`analyze`).

## 1. Plan, then stop

Run `analyze` (strictly local, zero LLM tokens):

```sh
zig-anything analyze <repo> -o plan.md     # human-readable Markdown plan
zig-anything analyze <repo> --json         # machine schema: zig-anything/analyze@1
```

Present clearly to the user:
1. **`start_here` units** and wave order based on dependency coupling and risk score.
2. **`keep` units** (UI views, framework glue, thin orchestration best left in host language).
3. **`blocked` units** with exact blockers (36 risk detectors: `unsafe`, reflection/eval, async/event-loop coupling, dynamic `this`/closures, platform intrinsics, complex structs/`**` pointers).
4. **Zig stdlib / package matches** recommended for dependencies (never silently invent a clean-room replacement for an unmapped library).

**STOP and wait for the user's approval** of the plan, the first unit to port, and its end state:
- `replace`: Caller files will be switched to Zig via `enable` (or wired into `zig/app`).
- `bindings`: Build a reusable Zig library + host bindings alongside existing code.
- `scaffold`: Generate `zig/<pkg>` + recordings only; no caller edits.

## 2. Port one unit

Scaffold and capture ground truth first (never write `src/port.zig` blind):

```sh
zig-anything bridge <repo> <unit-id> --end-state replace
zig-anything record <pkg>
```

Useful `bridge` & `record` flags:
- `--kind wasm|c-abi`: Override target (`wasm32-freestanding` default for TS/JS; native dynamic lib `.dll`/`.so`/`.dylib` default for Python, C, Go, etc.).
- `--batch <fn>:<param>`: Generate batch wrapper (`<Name>Batch`) keeping slice arguments across repeated calls in Zig.
- `--count <n>` / `--seed <u64>`: Control generated input sweep size and seed.
- `--no-traps`: Skip automatic edge traps (`NaN`, `Infinity`, `-Infinity`, `-0`, empty/whitespace, `İstanbul`/`straße`, `__proto__`, `constructor`, int limits) only when explicitly requested.
- `--inputs <file.jsonl>`: Supply structured domain inputs (`{"fn":"name","args":[...]}` per line), especially to reach every error path.
- `--pin-clock`: Deterministic clock & RNG seeding across both original and Zig (`src/pinned.zig`).
- `--module <dist/file.mjs>` / `--node-arg=--import=tsx`: Replay TS projects that require transpiled output or loader flags.
- `--float-tolerance <eps>`: Only with explicit user approval for genuine floating-point non-associativity (`> 1e-6` also requires `--allow-large-tolerance`).

### Editing rules for `src/port.zig` (Zig 0.16.0+)

Edit **ONLY `src/port.zig`** inside `<pkg>`. `src/ffi.zig`, `build.zig`, `build.zig.zon`, and wrappers (`index.cjs`, `python/<pkg>/__init__.py`, `include/<pkg>.h`, `go/<pkg>/`) are generated. After editing function signatures or exports in `src/port.zig`, run:

```sh
zig-anything refresh <pkg>
```

Before coding `src/port.zig`:
1. **Check rules first**: Run `zig-anything rules <repo>`. Whenever the user corrects behavior, persist it silently or via `zig-anything rules <repo> --add "<rule>"` so later ports inherit it.
2. **Use Zig 0.16.0 APIs cleanly**:
   - Accept `allocator: std.mem.Allocator` as the first parameter on exported bridged functions so the FFI arena owns temporary allocations with zero leaks.
   - `std.ArrayList(T)` is **unmanaged** in Zig 0.16: initialize with `.empty` and pass `allocator` to `.append(allocator, x)`, `.toOwnedSlice(allocator)`, `.deinit(allocator)`.
   - Use `std.Io.Writer.Allocating.init(allocator)` for dynamic string building and `std.StringArrayHashMapUnmanaged(V)` when JSON/object key insertion order reaches output.
3. **Preserve exact semantics**:
   - Inspect every risk line reported by `analyze` at its `file:line` before translating.
   - Match host error types using Zig error unions `!T`: return `error.RangeError`, `error.ValueError`, `error.TypeError`, `error.ZeroDivisionError`, `error.KeyError`, etc. (`ffi.zig` converts `@errorName(err)` to host `{"err":{"type":...,"message":...}}`). Never `@panic` where the original throws or returns an error.
   - Watch string units: JS & Java index **UTF-16 code units**, Python indexes **Unicode codepoints**, Zig slices index **UTF-8 bytes**.
   - Watch integer division/modulo: Python/Ruby `//` and `%` use **floor** semantics (`@divFloor`, `@mod`); JS/C `/` and `%` use **truncation** toward zero (`@divTrunc`, `@rem`).
4. **Add real Zig `test` blocks** inside `src/port.zig` using `std.testing.allocator` (`DebugAllocator`, catching leaks & double-frees automatically; avoid `page_allocator`/`c_allocator` in tests).
5. **Apply Zig 0.16 engineering guardrails (vs Rust)** — see [zig-engineering.md](zig-engineering.md):
   - **Memory safety**: Prefer request/task `ArenaAllocator` (`allocator` param) and place `defer` / `errdefer` immediately under allocations; fuzz (`zig-anything fuzz` / `zig build test --fuzz`) and run sanitizers (`-Dsanitize-c=full`, `-Dsanitize-thread=true`) on complex parsers/concurrency.
   - **Version stability**: Keep Zig pinned (`0.16.0` in `.zigversion` / `mise.toml` / CI via `zvm` or `mise`) and wrap volatile stdlib APIs behind `src/compat.zig` (or `src/fs_util.zig`).
   - **Ecosystem gaps**: Wrap mature C/C++ libraries (`SQLite`, `OpenSSL`, `zlib`, `libcurl`, `libuv`, `pcre2`) via `@cImport` (`// SAFETY:`) and `build.zig` rather than rewriting them.
   - **Async / concurrency**: Use `std.Io.Threaded` + `std.Io.Queue` + `std.Io.Group` for worker pools, or `std.Io.Evented` (`io_uring` / `kqueue`) / wrapped `libuv` for high-concurrency I/O.
   - **Polymorphism (no traits)**: Use `comptime` duck-typing (`anytype` + `@hasDecl`) for generics, `union(enum)` for closed variants, and `{ ptr: *anyopaque, vtable: *const VTable }` (`Allocator` pattern) for runtime dispatch.
6. **Respect anti-cheat invariants** enforced by `gate`:
   - Never hardcode recorded case values (`// recorded-literal: <why>` allows at most 2 intentional constants).
   - Never use `@ptrFromInt`, `@ptrCast`, `@cImport`, or inline `asm` unless genuinely needed and annotated on the same line with `// SAFETY: <why>`.
   - Never reference `std.process`, `std.DynLib`, `cases.jsonl`, `known-diffs.jsonl`, `recorded-from.json`, `@embedFile("..")`, or `@import("..")` inside `src/*.zig` (except generated `ffi.zig`).

## 2b. Batch a hot loop

```sh
zig-anything bridge <repo> <unit> --batch search:haystack
# or add batching to an existing bridged package:
zig-anything refresh <pkg> --batch search:haystack
```

Keep invariant datasets (haystacks, lookup tables, rule lists) cached on the Zig side across calls to eliminate per-call JSON/WASM/FFI serialization overhead. Verify `diff` and `gate` still pass identically with batching enabled.

## 3. Prove it

Iterate tightly after every edit to `src/port.zig`:

```sh
zig-anything build <pkg>                # or --release (-Doptimize=ReleaseFast)
zig-anything diff <pkg>                 # must reach N/N matched (exit 0)
zig-anything bench <pkg>                # original vs Zig latency, bridge included
zig-anything fuzz <pkg> --cases 200     # fresh seeded inputs (--keep to save mismatches)
```

Rules for handling differences:
- **Fix the port, never tamper with `cases.jsonl` or `recorded-from.json`.**
- **Redacted bug sharing**: Use `zig-anything diff <pkg> --redact` before sharing outputs containing proprietary payloads (hashes shapes with FNV-64).
- **Stalled diff rule**: `diff` tracks `stalled` when consecutive runs make no progress (`mismatch` repeats across 3 attempts). Stop guessing, inspect `diff <pkg> --json`, present the minimal counterexample to the user, and verify the missing rule.
- **Intended behavior fixes (`known-diffs.jsonl`)**: Only if the user explicitly approves fixing an original bug in Zig, add one JSON line per exact case to `<pkg>/known-diffs.jsonl`: `{"fn":"...","args":[...],"actual":...,"reason":"..."}`. Keep entries minimal (`<= 10%` of cases); `gate` fails if an entry becomes stale (no longer differs).
- **Upstream original changes**: After pulling changes in the source repo, run `zig-anything map <repo> --check`. Any unit flagged as stale or changed must be re-recorded (`record`) and re-diffed (`diff`).

## 4. Ship safely

Test live side-by-side in production callers without risk:

```sh
zig-anything shadow <pkg>               # writes shadow wrapper preserving original API
```

- `ZIG_ANYTHING_MODE=shadow` (default): runs both original and Zig, returns original result, logs discrepancies.
- `ZIG_ANYTHING_MODE=new`: switches live callers to Zig.
- `ZIG_ANYTHING_MODE=old`: forces original only.

For TS/JS, Python, and PowerShell units with `--end-state replace`, ask the user before switching callers on in place:

```sh
zig-anything enable <pkg>               # injects reversible ZIG_ANYTHING marker block
zig-anything disable <pkg>              # restores original files byte-for-byte
```

Runtime per-unit kill switch for any enabled unit: set `ZIG_ANYTHING_UNIT_<UPPERCASE_UNIT_NAME>=original` in the environment.

## 5. Done means `gate` passes (all 14 checks)

Never claim a unit is ported until `zig-anything gate <pkg>` exits `0`:

```sh
zig-anything gate <pkg>
zig-anything report <pkg>               # writes report/REPORT.md, report.json, report/card.svg
zig-anything map <repo> --write         # updates zig/PORT_MAP.md
```

The **14 `gate` checks** (implemented in `src/gate.zig` in the `zig-anything` repository):
1. `fmt`: `zig fmt --check src/port.zig` passes.
2. `build`: `zig build` succeeds cleanly.
3. `tests`: `zig build test` passes without test/assertion regression against `.zig-anything/tests.json`.
4. `stubs`: Zero `error.NotImplemented`, `@panic("not implemented`, or `TODO` markers.
5. `unsafe`: Zero unmarked `@ptrFromInt`, `@ptrCast`, `@cImport`, or `asm` without `// SAFETY:`.
6. `literals`: Zero hardcoded recorded strings (`len >= 8`) or numbers (`len >= 5`, max 2 `// recorded-literal:`).
7. `spawns`: Zero `std.process`, `Child`, `std.c.system`, `fork(`, or `execv`.
8. `runtime`: Zero `std.process`/`std.DynLib` refs, recording file refs (`cases.jsonl`/`known-diffs.jsonl`/`recorded-from.json`), external `@embedFile`, or `@import("..")`.
9. `recording`: `cases.jsonl` matches `recorded-from.json` SHA-256 fingerprint, case count didn't drop vs last gate, and comparison settings didn't drift.
10. `error-paths`: If original has error paths (`throw`/`raise`), at least 1 recorded error case exists in `cases.jsonl`.
11. `behavior`: `diff` matches `N/N` (`matched == total > 0`).
12. `accepted-diffs`: `known-diffs.jsonl` <= 10% of cases and zero stale entries.
13. `size`: `src/port.zig` lines <= `orig_lines * 3 + 50` (unless an explicit `[[size]]` ADR exists in `zig/obligations-decisions.toml`).
14. `held-out`: Live fresh fuzz comparison passes `50/50` mismatches == 0 on TS/JS, Python, and C.

**Never weaken `gate`** with `--held-out-cases 0`, `--accept-known-diffs`, `--accept-smaller-recording`, `--accept-dropped`, or relaxed `--float-tolerance` unless the user explicitly asks and accepts the trade-off.

Before moving to the next unit, report to the user:
- Files changed (`src/port.zig`, wrappers, `enable` changes if approved)
- Exact `diff`, `gate` (`14/14`), and `bench` numbers (calling out any `batch-recommended` slowdown honestly)
- Remaining behavioral nuances (e.g., error message text, float tolerance, batch usage) and next unit in plan.

## MCP Tool Reference (32 tools)

When connected via `zig-anything mcp` (configured by `zig-anything setup`):

| Category | MCP Tools |
| --- | --- |
| Plan & Profile | `analyze`, `profile`, `go`, `doctor`, `rules`, `map`, `log` |
| Unit Port Loop | `bridge`, `refresh`, `record`, `build`, `diff`, `bench`, `fuzz`, `shadow`, `gate`, `selftest`, `enable`, `disable`, `report`, `package` |
| Whole-App Migration | `app_record`, `app_replay`, `app_front_door`, `app_wire`, `app_lift`, `app_drift`, `obligations`, `obligations_check`, `obligations_fallbacks` |
| Spec-First New Apps | `new`, `spec_check` |

**Human-only governance operations** (intentionally NOT exposed to MCP writes; run by the human or only on explicit human confirmation via CLI): `zig-anything obligations waive`, `zig-anything obligations attest`, `zig-anything spec approve`, and `zig-anything clean`.
