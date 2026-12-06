---
name: zig-anything
description: Port or migrate TypeScript/JavaScript, Python, C, Go, Ruby, Java, Kotlin, PHP, C#, PowerShell and Swift to Zig (0.16+) with the zig-anything CLI or MCP tools, from one hot function up to a whole app rewritten as a pure Zig binary — profile, plan, bridge one unit at a time (WASM or C ABI), record the original's behavior, port, diff, bench, shadow and gate. Also builds new CLI apps in Zig spec-first, verified against user-approved cases.
---

# Migration to Zig with `zig-anything`

`zig-anything` gives you ground truth; you write idiomatic Zig 0.16 (`src/port.zig`). Port one unit at a time, even when the goal is the whole app, and call a unit's port done only when `gate` passes. A whole app is done only when `zig-anything obligations <repo> --check` lists nothing blocking and `app lift` has passed.

- **Whole app to pure Zig binary**: read [whole-app.md](whole-app.md) first and follow it.
- **New Zig CLI app, spec first**: read [new-app.md](new-app.md) first and follow it.
- **Language guide**: before porting a unit, read its guide in [languages/](languages/):
  [typescript.md](languages/typescript.md), [python.md](languages/python.md), [c.md](languages/c.md),
  [go.md](languages/go.md), [ruby.md](languages/ruby.md), [java.md](languages/java.md),
  [kotlin.md](languages/kotlin.md), [php.md](languages/php.md), [csharp.md](languages/csharp.md),
  [powershell.md](languages/powershell.md), [swift.md](languages/swift.md).

## Only the slow part: `go`

```sh
zig-anything go -- python3 app.py     # profile, bridge, record, write zig/<fn>-zig/TASK.md
# Edit src/port.zig as TASK.md instructs, then re-run:
zig-anything go -- python3 app.py     # build, diff, gate, bench, enable
```

## 1. Plan, then stop

```sh
zig-anything analyze <repo> -o plan.md
zig-anything analyze <repo> --json      # schema zig-anything/analyze@1
```

Present `start_here` units, `keep` units (UI/framework code), `blocked` units, and Zig stdlib/package fits. Wait for user approval of the unit and its end state (`replace`, `bindings`, or `scaffold`).

## 2. Port one unit

```sh
zig-anything bridge <repo> <unit-id> --end-state replace
zig-anything record <pkg>
```

Write the implementation in `src/port.zig` ONLY; `src/ffi.zig`, `build.zig`, and host wrappers (`index.cjs`, `python/<pkg>/__init__.py`, `include/<pkg>.h`) are generated. After changing signatures in `src/port.zig`, run `zig-anything refresh <pkg>`.

Before writing Zig code:
- Run `zig-anything rules <repo>` and follow every rule in `zig/RULES.md`.
- Always accept an explicit `allocator: std.mem.Allocator` on bridged functions so callers/FFI arenas control lifetime with zero leaks.
- Return error unions (`!T`) such as `error.RangeError`, `error.ValueError`, `error.TypeError` rather than `@panic` on bad input.
- Remember UTF-8 bytes vs UTF-16 code units, `@divFloor`/`@mod` vs `@divTrunc`/`@rem`, and `std.StringArrayHashMap` when object key order matters.
- Never hardcode recorded case results, never shell out to the original runtime, and never use unmarked pointer casts or `@embedFile("../cases.jsonl")`.
- Add Zig `test` blocks inside `src/port.zig`.

## 3. Prove it

```sh
zig-anything build <pkg>
zig-anything diff <pkg>
zig-anything bench <pkg>
zig-anything fuzz <pkg>
```

## 4. Ship safely & Gate

```sh
zig-anything shadow <pkg>
zig-anything gate <pkg>
zig-anything enable <pkg>          # TS/JS, Python, PowerShell (disable removes byte-for-byte)
zig-anything report <pkg>          # report/REPORT.md + report/card.svg
```

Never weaken `gate` verdicts (`--held-out-cases 0`, `--accept-known-diffs`, `--accept-smaller-recording`, `--float-tolerance`) without the user's explicit consent.
