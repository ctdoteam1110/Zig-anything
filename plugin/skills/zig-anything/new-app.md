# Spec-First New Zig 0.16 App (`new` & `spec`)

Use this workflow when building a **new Zig 0.16+ CLI application from scratch** (no existing implementation to record). Approved fixtures under `spec/cases/` act as the ground-truth contract.

## 1. Scaffold the project

```sh
zig-anything new <dir> [--name <bin>]
# MCP equivalent: tool `new` with {"dir": "<dir>", "name": "<bin>"}
```

Scaffolds a valid Zig 0.16.0 project (with valid `build.zig.zon` fingerprint probed automatically):
- `<dir>/.zigversion` (`0.16.0` pin for `zvm`/`mise`/`asdf`)
- `<dir>/build.zig` & `<dir>/build.zig.zon`
- `<dir>/src/main.zig` (Zig 0.16 `pub fn main(init: std.process.Init) !u8` entry point using `src/compat.zig` and `std.testing.allocator` / `DebugAllocator`)
- `<dir>/src/compat.zig` (isolated `std.Io` & `ArenaAllocator` wrapper so future Zig upgrades only touch one file)
- `<dir>/spec/SPEC.md` (inputs, outputs, errors, out of scope, `## Open questions` checklist)
- `<dir>/spec/RULES.md` (persistent behavioral rules enforced across revisions)
- `<dir>/spec/cases/zig-anything.app.json`
- `<dir>/spec/cases/hello.toml` & `<dir>/spec/cases/hello.stdout`

## 2. Nail down the spec and cases (`spec/SPEC.md` & `spec/cases/`)

Work with the user until **every** requirement is crisp:
- Replace placeholder sections in `spec/SPEC.md` (`## Inputs`, `## Outputs`, `## Errors`, `## Out of scope`).
- Record any unresolved choice as `- [ ] <question>` under `## Open questions`, interview the user, and check off `- [x]` once settled (`spec check` refuses to mark `done: true` while any unchecked `- [ ]` item exists).
- Author comprehensive test cases under `spec/cases/` covering normal flows, flags, stdin, bad inputs, and error exit codes:

```toml
# spec/cases/sum-ints.toml
bin.name = "mycli"
args = ["sum", "10", "20"]
status.code = 0
fs.sandbox = true
```

Paired fixture files in `spec/cases/` matching the stem (`sum-ints`):
- `sum-ints.stdout` — exact expected stdout
- `sum-ints.stderr` — optional exact expected stderr
- `sum-ints.stdin` — optional stdin piped to the binary

Check your `build.zig.zon` binary name matches `bin.name` in `.toml` and `spec/cases/zig-anything.app.json`.

## 3. Lock approval with the user (Human Gate)

**Do NOT approve your own spec silently.** Ask the user to review `spec/SPEC.md` and `spec/cases/*.toml`, then run:

```sh
zig-anything spec approve <dir>
# Or approve specific cases only:
zig-anything spec approve <dir> --case hello --case sum-ints
```

This writes `spec/approved.json` containing cryptographic hashes of each approved spec file and case fixture. Editing any approved case afterwards invalidates its hash until the user re-approves.

## 4. Implement in Zig 0.16 (`src/main.zig`) until `spec check` passes

Follow Zig 0.16.0 stdlib idioms (`init: std.process.Init`, explicit allocator, unmanaged collections, `std.Io`):

```zig
const std = @import("std");
const compat = @import("compat.zig");

pub fn main(init: std.process.Init) !u8 {
    const arena = init.arena.allocator();
    const io = init.io;
    const args = try init.minimal.args.toSlice(arena);

    if (args.len < 2) {
        try compat.writeStderr(io, "usage: mycli <arg>\n");
        return 2;
    }

    var out_buf: [256]u8 = undefined;
    var fw = std.Io.File.stdout().writerStreaming(io, &out_buf);
    try fw.interface.print("Hello, {s}!\n", .{args[1]});
    try fw.interface.flush();
    return 0;
}

test "logic smoke test" {
    var arena_state = compat.initArena(std.testing.allocator);
    defer arena_state.deinit();
    const copy = try arena_state.allocator().dupe(u8, "zig");
    try std.testing.expectEqualStrings("zig", copy);
}
```

Watch Zig 0.16 engineering hygiene (see [zig-engineering.md](zig-engineering.md)):
- Always call `try fw.interface.flush()` on buffered stdout/stderr writers before returning, or use `compat.writeStdout` / `compat.writeStderr`.
- Add real unit tests in `src/main.zig` using `std.testing.allocator` (`DebugAllocator`) so leaks and double-frees fail `zig build test` automatically.
- Prefer request/task-scoped `ArenaAllocator` + immediate `defer`/`errdefer`, and keep stdlib I/O shims isolated inside `src/compat.zig`.
- Keep `spec/RULES.md` updated whenever the user corrects an output format or edge-case behavior.

Run the verification gate:

```sh
zig-anything spec check <dir>
# Or debug one failing case quickly:
zig-anything spec check <dir> --case sum-ints
# JSON output (schema: zig-anything/spec-check@1):
zig-anything spec check <dir> --json
```

`spec check` automatically checks all of:
1. All `- [ ]` open questions in `spec/SPEC.md` are resolved (`open_questions == 0`).
2. Every case hash matches `spec/approved.json`.
3. `zig fmt --check src` passes.
4. `zig build` builds the executable cleanly.
5. `zig build test` passes.
6. Every fixture in `spec/cases/` matches stdout, stderr, and `status.code`.

Only report the app done when `spec check` exits `0` (`done: true`).
