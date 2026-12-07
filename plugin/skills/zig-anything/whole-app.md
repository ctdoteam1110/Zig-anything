# Whole App to a Pure Zig 0.16 Binary (or Library)

Goal: a standalone **Zig 0.16.0+** executable (or library crate) under `<repo>/zig/app/` that reproduces the entire original application's behavior end-to-end, keeping the original only as reference. The app stays runnable at every commit: a Zig **front door** owns the entry point early, hands unported commands/routes to the original, moves units to Zig one at a time through [SKILL.md](SKILL.md), and finishes with `app lift` removing the fallback.

Artifacts under `<repo>/zig/`:
- `zig/MAP.md` — Migration roadmap, unit claim status, open questions, out-of-scope boundary.
- `zig/PORT_MAP.md` — Generated measured truth (`zig-anything map --write`).
- `zig/DECISIONS.md` — Numbered ADRs settled with the user (`ADR-001`, ...).
- `zig/GLOSSARY.md` — Domain terms mapped from original names to canonical Zig types/modules.
- `zig/RULES.md` — Persistent behavioral rules (`zig-anything rules --add`).
- `zig/HANDOFF.md` — Cross-session resume pointer at each checkpoint.
- `zig/research/<topic>.md` — Primary-source research notes on external deps and high-risk modules.
- `zig/app-cases/` — Recorded whole-app CLI/HTTP contract (`zig-anything.app.json`, cases, fixtures).
- `zig/app/` — Native Zig front-door package (`.zigversion`, `build.zig`, `src/main.zig`, `src/compat.zig`, `src/units/`).
- `zig/<unit>-zig/` — Individually gated unit packages.

---

## The map (`zig/MAP.md` vs `zig/PORT_MAP.md`)

A multi-unit migration outlasts a single context window:
- Write `zig/MAP.md` immediately after the decision interview: overall goal, ADR index, every unit with state (`open`, `claimed by <session> <date>`, `done`), and out-of-scope boundaries. Point to files; never duplicate ADRs or code inside `MAP.md`.
- Claim **one unit** in `zig/MAP.md` before porting it (`claimed by <session> <date>`), mark it `done` once `gate` (`14/14`) and `app replay` both pass.
- Run `zig-anything map <repo> --write` at every checkpoint to regenerate `zig/PORT_MAP.md` from actual files, recordings, and gate results, then verify `zig/MAP.md` against it (and run `map --check` to catch stale recordings after upstream edits).

---

## 1. Grill the user (resolve architecture before porting)

Interview the user until every architectural decision is settled. First gather facts yourself without bothering the user:

```sh
zig-anything analyze <repo> --whole-app -o zig/whole-app-plan.md
zig-anything analyze <repo> --whole-app --json
zig-anything profile <repo> -- <representative workload>
```

Build a **decision tree** and ask in **frontier rounds** (every decision whose prerequisites are already known), numbering each question with a concrete recommendation so `"yes"` approves the frontier:

```text
Q1 - <title>: <question with choices>
-> Recommended: <default answer and why>
```

Cover these seed branches:
- **Shape & entry points**: CLI, HTTP server, worker, or library (`--library`). Exact entry binary name and subcommands.
- **Scope**: Port all active commands/routes, retire dead features, or mark `keep` boundaries.
- **Equivalence bar**: Exact stdout/stderr/body parity vs normalized noise (`values` timestamps/IDs, `order` map/concurrent output, float precision `--float-tolerance` such as `1e-9`), exit codes, HTTP headers/status codes.
- **Compatibility**: Config files, environment variables, wire/on-disk formats, CLI flags, SQL schemas.
- **Dependencies -> Zig stdlib / C-interop**: How each external dependency in `analyze` maps (`std.json`, `std.http`, `std.crypto`, or mature C/C++ libs like SQLite, OpenSSL, zlib, libcurl, libuv linked via `@cImport` + `build.zig`). Never silently invent an incompatible custom replacement for fit `none` or `unknown`; surface C-interop vs host options in the interview.
- **Zig version pinning, concurrency & polymorphism**: Pin `0.16.0` (`.zigversion` / `mise.toml` / `zvm`), route volatile stdlib calls through `src/compat.zig`, use `std.Io.Threaded`+`Queue` or `io_uring`/`libuv` instead of Tokio, and choose `comptime` / `union(enum)` / `ptr+vtable` instead of traits (see [zig-engineering.md](zig-engineering.md)).
- **Targets & Build**: OS/CPU targets (`x86_64-linux`, `aarch64-macos`, `x86_64-windows`, ReleaseFast vs ReleaseSmall), minimum Zig `0.16.0+`.
- **Checkpoints & Cutover**: Pause cadence (default: end of each wave) and cutover strategy (shadow/parallel vs switch once `fallback == 0%`).

Write settled decisions to `zig/DECISIONS.md` as immutable numbered ADRs (never renumber; supersede via a later ADR):

```markdown
## ADR-001: Target Zig 0.16 CLI shape and std.process.Init
Status: accepted (2026-12-06)
Context: Original CLI parses subcommands and writes JSON to stdout.
Decision: Use `pub fn main(init: std.process.Init) !u8` with arena + explicit allocator per unit.
Consequences: Zero hidden globals; units stay independently testable via `std.testing.allocator`.
```

Maintain `zig/GLOSSARY.md` beside it so every unit names domain concepts consistently (`slug`, `Config`, `Diagnostic`, etc.).

---

## 2. Research dependencies in parallel

For each framework decision or `high` risk flagged by `analyze`, consult **primary sources only** (Zig 0.16 stdlib source `lib/std`, upstream source library code/docs, specs) and record concise findings + semantic traps in `zig/research/<topic>.md` with source citations. Read the relevant research note before porting any unit that touches it.

---

## 3. Record the outside boundary (`app record`)

Capture real end-to-end behavior before writing `zig/app`:

- **CLI**: args, stdin, env -> exit code, stdout, stderr, written files.
- **HTTP server**: `zig-anything app record <repo> --http -- <server cmd>` (captures requests/responses into `zig/app-cases/`).
- **Library**: skip `app record` and verify public API coverage via each unit's `record` + `app front-door --library`.

Feed real workloads, error paths (bad flags, missing files, invalid JSON), and semantic traps (`NaN`, Unicode, negative division/modulo, overflow) via `--inputs cases.jsonl`:

```sh
# CLI inputs JSONL lines: {"name":"bad-flag","args":["--nope"],"stdin":""}
zig-anything app record <repo> --inputs workload.jsonl -- <original cmd>
zig-anything app replay <repo>       # Original baseline must pass 100%
```

Triage non-deterministic noise honestly:
- `values` (timestamps/UUIDs): normalize pattern in test cases after user confirms.
- `order` (map/concurrency ordering): clarify during grilling whether order is part of the contract or should be sorted (`std.StringArrayHashMap`).
- `lines`: never silently leave broad wildcards masking broken behavior; narrow inputs to make output deterministic.

---

## 4. Stand up the Zig front door (`app front-door`)

Create `zig/app/`, a native Zig 0.16 executable owning the CLI/HTTP/library boundary:

```sh
zig-anything app front-door <repo>
# Or for a library package:
zig-anything app front-door <repo> --library
zig-anything app replay <repo>
```

- Unported commands/routes transparently proxy to the original command with identical args, stdin, and env.
- Every wired unit keeps a runtime kill switch (`ZIG_ANYTHING_UNIT_<NAME>=original`) and fallback journal logging so regressions remain instantaneously diagnosable.
- Once scaffolded, `zig/app` is your code (`app front-door` does not overwrite your edits). Ensure `app replay` is **100%** before wiring the first unit.

---

## 5. Port unit by unit, wire, and replay

Proceed wave-by-wave (lowest dependency wave first; tangled clusters together). For each unit:
1. Claim it in `zig/MAP.md`.
2. Complete `SKILL.md` steps: `bridge` -> `record` -> implement `src/port.zig` -> `build` -> `diff` -> `gate` (**14/14**).
3. Wire into `zig/app`:
   - CLI subcommand:
     ```sh
     zig-anything app wire <repo> <unit-pkg> --command <subcmd>
     ```
   - HTTP route:
     ```sh
     zig-anything app wire <repo> <unit-pkg> --route "GET /users/{id}"
     ```
   - Library unit:
     ```sh
     zig-anything app wire <repo> <unit-pkg>
     ```
4. Implement the dispatch glue inside `zig/app` calling `<unit>`'s Zig implementation cleanly (preserving exact stdout/stderr/exit code or status/headers/body), then re-run:
   ```sh
   zig-anything app replay <repo>
   ```
5. **Debug red replays one case at a time**: isolate the failing case diff, fix `src/port.zig` (or unit wiring), re-run `gate` on the unit package, then re-run full `app replay` until **100%** passes and `fallback_rate` drops monotonically.

Independent units in the same wave can be ported in parallel by subagents (`DECISIONS.md`, `GLOSSARY.md`, `RULES.md`, and research files passed as context), then wired and replayed sequentially. Feed every discovered bug back into `zig-anything rules <repo> --add` or `GLOSSARY.md` so later waves avoid repeating it.

At each checkpoint: update `zig/MAP.md`, regenerate `zig/PORT_MAP.md` (`map --write`), and write a concise `zig/HANDOFF.md` pointing to active files, wave state, `fallback_rate`, and failing/pending items.

---

## 6. Clear obligations and `app lift`

Track completeness using `obligations`:

```sh
zig-anything obligations <repo>                    # inventory exports, commands, flags, routes, env, error paths
zig-anything obligations <repo> --evidence         # match items against recorded cases
zig-anything obligations fallbacks <repo> --write  # convert front-door fallback logs into test/case tasks
zig-anything obligations <repo> --check            # exit 1 if anything blocks lift
```

Only the **human user** (or explicitly approved CLI invocation) waives or attests obligations:
- `zig-anything obligations waive <item-id> --repo <repo> --reason "<ADR/reason>"`
- `zig-anything obligations attest <family> --repo <repo> --reason "<why covered>"`

Once `fallback_calls == 0`, every unit passes `gate`, and `obligations <repo> --check` passes:

```sh
zig-anything app lift <repo>
```

`app lift` verifies zero remaining fallbacks, strips original runtime dispatch/kill switches from `zig/app`, consolidates unit Zig modules directly into `zig/app`, verifies `zig fmt --check`, `zig build`, `zig build test`, and re-runs `app replay` on the standalone pure Zig binary (refusing cleanly without corrupting files if anything fails).

---

## 7. Prove, reshape, and cut over

After `app lift` passes:
- Check upstream drift any time original files change: `zig-anything app drift <repo>`.
- Optionally perform a controlled **idiomatic Zig reshape** (coalesce artificial FFI adapters, deduplicate shared helpers, convert temporary JSON wire structs to native Zig structs), re-running `zig build test` and `app replay` after each refactor.
- Report final evidence to the user: `app replay` count (`N/N`), `gate` (`14/14`) across all units, `bench` speed comparison, `zig-out/bin/` binary size, and any waived/accepted differences.
- Leave original source intact until the user confirms cutover. If deployment requires human actions (DNS, hosting swap, service restart), write a clear interactive `zig/cutover.sh` (POSIX) or `zig/cutover.ps1` (Windows) with smoke checks and instant rollback instructions.
