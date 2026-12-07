const std = @import("std");
const fs_util = @import("fs_util.zig");
const profile = @import("profile.zig");
const bridge = @import("bridge.zig");
const harness = @import("harness.zig");
const gate = @import("gate.zig");
const enable_mod = @import("enable.zig");
const rules = @import("rules.zig");
const Lang = @import("lang.zig").Lang;

pub const DEFAULT_MIN_CASES: usize = 20;
pub const SCHEMA = "zig-anything/go@1";

pub const GoOptions = struct {
    root: []const u8 = ".",
    agent: ?[]const u8 = null,
    function_name: ?[]const u8 = null,
    lang: ?Lang = null,
    count: usize = 200,
    rounds: usize = 3,
    min_cases: usize = DEFAULT_MIN_CASES,
    command: []const []const u8,
};

pub const GoResult = struct {
    schema: []const u8 = SCHEMA,
    stage: []const u8,
    pkg_dir: []const u8,
    unit: []const u8,
    function_name: []const u8,
    task_md: []const u8,
    gate_passed: bool = false,
    enabled: bool = false,
};

pub fn runGo(arena: std.mem.Allocator, io: std.Io, opts: GoOptions) !GoResult {
    const prof = try profile.profile(arena, io, opts.root, opts.lang, opts.command);
    const pick_unit = prof.top_pick_unit orelse return error.NoPortableFunctionFound;
    var pick_fn = opts.function_name orelse (prof.top_pick_fn orelse return error.NoPortableFunctionFound);
    for (prof.hot_functions) |hf| {
        if (std.mem.eql(u8, hf.name, pick_fn)) {
            pick_fn = hf.name;
            break;
        }
    }

    const l = opts.lang orelse Lang.fromStr(prof.lang);
    const br = try bridge.bridgeUnit(arena, io, .{
        .root = opts.root,
        .unit = pick_unit,
        .end_state = .replace,
        .lang = l,
    });

    const cases_p = try fs_util.joinPath(arena, &.{ br.pkg_dir, "cases.jsonl" });
    if (!fs_util.fileExists(io, cases_p)) {
        _ = try harness.record(arena, io, br.pkg_dir, .{ .count = opts.count });
    }

    var rl = try rules.listRules(arena, io, opts.root);
    defer {
        for (rl.rules.items) |r| arena.free(r);
        rl.rules.deinit(arena);
        arena.free(rl.file);
    }

    const task_path = try fs_util.joinPath(arena, &.{ br.pkg_dir, "TASK.md" });
    var task_aw: std.Io.Writer.Allocating = .init(arena);
    try task_aw.writer.print(
        \\# Task: Port `{s}` (`{s}`) to Zig
        \\
        \\1. Edit ONLY `src/port.zig` in `{s}`.
        \\2. Run `zig-anything build {s}` and `zig-anything diff {s}` until N/N cases match.
        \\3. Run `zig-anything gate {s}` until all 14 checks pass.
        \\4. Re-run `zig-anything go` to benchmark and enable.
        \\
        \\## Zig Safety & Architecture Checklist
        \\
        \\- **Memory safety**: Prefer the passed request `allocator` (`ArenaAllocator`) and place `defer`/`errdefer` immediately below any manual allocation; test with `std.testing.allocator` (`DebugAllocator`) plus `zig-anything fuzz` / sanitizers (`-Dsanitize-c=full`, `-Dsanitize-thread=true`).
        \\- **Version & stdlib stability**: Keep Zig pinned (`0.16.0` in `.zigversion`) and isolate volatile stdlib helpers behind a thin internal wrapper.
        \\- **Ecosystem**: Wrap mature C/C++ libraries (SQLite, OpenSSL, zlib, libcurl, libuv) via `@cImport` (`// SAFETY:`) and `build.zig` instead of clean-room rewrites.
        \\- **Concurrency**: Use `std.Io.Threaded` + `std.Io.Queue` for worker pools, or `std.Io.Uring` (`io_uring`) / wrapped `libuv` for high-concurrency I/O.
        \\- **Polymorphism**: Use `comptime` duck-typing (`anytype` + `@hasDecl`) for generics and tagged unions (`union(enum)`) or `{{ ptr: *anyopaque, vtable: *const VTable }}` for runtime dispatch.
        \\
    , .{ pick_fn, pick_unit, br.pkg_dir, br.pkg_dir, br.pkg_dir, br.pkg_dir });
    if (rl.rules.items.len > 0) {
        try task_aw.writer.writeAll("\n## Rules to follow\n\n");
        for (rl.rules.items) |rule| {
            try task_aw.writer.print("- {s}\n", .{rule});
        }
    }
    try fs_util.writeFileAtomic(arena, io, task_path, task_aw.written());

    if (opts.agent) |agent_cmd| {
        const shell: []const []const u8 = if (@import("builtin").os.tag == .windows)
            &.{ "cmd.exe", "/C", agent_cmd }
        else
            &.{ "sh", "-c", agent_cmd };
        var ar = try fs_util.runProcessWithStdin(arena, io, shell, opts.root, null, task_aw.written());
        defer ar.deinit(arena);
    }

    // Check if gate passes now (when resuming or after agent ran)
    const g = gate.gate(arena, io, br.pkg_dir, .{}) catch return .{
        .stage = "awaiting-port",
        .pkg_dir = br.pkg_dir,
        .unit = pick_unit,
        .function_name = pick_fn,
        .task_md = task_path,
    };

    if (!g.passed) {
        return .{
            .stage = "gate-failed",
            .pkg_dir = br.pkg_dir,
            .unit = pick_unit,
            .function_name = pick_fn,
            .task_md = task_path,
            .gate_passed = false,
        };
    }

    const b = try harness.bench(arena, io, br.pkg_dir, 100, &.{});
    if (b.overall_speedup < 0.9) {
        return .{
            .stage = "slower",
            .pkg_dir = br.pkg_dir,
            .unit = pick_unit,
            .function_name = pick_fn,
            .task_md = task_path,
            .gate_passed = true,
        };
    }

    const lang_val = Lang.fromStr(br.lang) orelse .ts;
    var enabled = false;
    if (lang_val.supportsEnable()) {
        _ = try enable_mod.enable(arena, io, br.pkg_dir, &.{}, false, false);
        enabled = true;
    }

    return .{
        .stage = if (enabled) "enabled" else "gated",
        .pkg_dir = br.pkg_dir,
        .unit = pick_unit,
        .function_name = pick_fn,
        .task_md = task_path,
        .gate_passed = true,
        .enabled = enabled,
    };
}
