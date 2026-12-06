# Whole app to a pure Zig binary

Goal: a standalone Zig 0.16 executable (or library) in `<repo>/zig/app/` that reproduces the original app's behavior end-to-end, keeping the original only as reference.

Artifacts under `<repo>/zig/`: `MAP.md`, `DECISIONS.md`, `RULES.md`, `app-cases/`, `app/`, and each unit `<name>-zig/`.

## Workflow

1. **Grill the user**: run `zig-anything analyze <repo> --whole-app` and settle every open decision (CLI flags, HTTP routes, compatibility, equivalence bar, dependency fits, checkpoints, cutover) into `zig/DECISIONS.md` as numbered ADRs.
2. **Record the outside boundary**:
   ```sh
   zig-anything app record <repo> -- <original command>
   ```
   Use `--http` for servers, `--inputs` for real workloads, `--float-tolerance` only when explicitly approved.
3. **Stand up the Zig front door**:
   ```sh
   zig-anything app front-door <repo>
   zig-anything app replay <repo>
   ```
   `zig/app` builds a native Zig executable that handles wired commands/routes directly and proxies unhandled ones to the original while honoring `ZIG_ANYTHING_UNIT_<NAME>=original` kill switches and `ZIG_ANYTHING_FALLBACK_JOURNAL`.
4. **Port unit by unit and wire**:
   For each unit in wave order: `bridge` -> `record` -> port `src/port.zig` -> `build` -> `diff` -> `gate` -> `zig-anything app wire <repo> <pkg> --command <cmd>` -> `zig-anything app replay <repo>`.
5. **Clear obligations & Lift**:
   ```sh
   zig-anything obligations <repo> --evidence
   zig-anything obligations waive ... --reason "..."     # only with user approval
   zig-anything obligations attest ... --reason "..."    # only with user approval
   zig-anything obligations <repo> --check
   zig-anything app lift <repo>
   zig-anything app drift <repo>
   ```
