const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");
const codegen = @import("codegen.zig");
const harness = @import("harness.zig");
const audit = @import("audit.zig");
const Lang = @import("lang.zig").Lang;

pub const SCHEMA_ENABLE = "zig-anything/enable@1";
pub const SCHEMA_DISABLE = "zig-anything/disable@1";

pub const SwitchOutcome = struct {
    schema: []const u8,
    pkg_dir: []const u8,
    unit: []const u8,
    action: []const u8,
    files_modified: []const []const u8,
    functions: []const []const u8,
    forced: bool = false,
};

fn buildUnitEnvName(arena: std.mem.Allocator, pkg_name: []const u8) ![]u8 {
    var trimmed = pkg_name;
    if (std.mem.endsWith(u8, trimmed, "-zig")) trimmed = trimmed[0 .. trimmed.len - 4];
    var aw: std.Io.Writer.Allocating = .init(arena);
    try aw.writer.writeAll("ZIG_ANYTHING_UNIT_");
    for (trimmed) |c| {
        try aw.writer.writeByte(if (std.ascii.isAlphanumeric(c)) std.ascii.toUpper(c) else '_');
    }
    return aw.toOwnedSlice();
}

pub fn removeBlock(arena: std.mem.Allocator, content: []const u8, pkg_name: []const u8) !?[]u8 {
    const start_tag = try std.fmt.allocPrint(arena, ">>> zig-anything: {s} is on.", .{pkg_name});
    const end_tag = try std.fmt.allocPrint(arena, "<<< zig-anything: {s} ends.", .{pkg_name});
    const s_idx = std.mem.indexOf(u8, content, start_tag) orelse return null;

    // Walk back to start of line containing start_tag
    var line_start = s_idx;
    while (line_start > 0 and content[line_start - 1] != '\n') : (line_start -= 1) {}

    const e_idx = std.mem.indexOfPos(u8, content, s_idx, end_tag) orelse return null;
    var block_end = e_idx + end_tag.len;
    while (block_end < content.len and content[block_end] != '\n') : (block_end += 1) {}
    if (block_end < content.len and content[block_end] == '\n') block_end += 1;

    var aw: std.Io.Writer.Allocating = .init(arena);
    try aw.writer.writeAll(content[0..line_start]);
    try aw.writer.writeAll(content[block_end..]);
    return try aw.toOwnedSlice();
}

pub fn enable(
    arena: std.mem.Allocator,
    io: std.Io,
    pkg_dir_in: []const u8,
    only: []const []const u8,
    partial: bool,
    force: bool,
) !SwitchOutcome {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const l = Lang.fromStr(m.lang) orelse .ts;
    if (!l.supportsEnable()) return error.EnableUnsupportedForLanguage;

    if (!force and !partial) {
        const d = try harness.diff(arena, io, pkg_dir, .{});
        if (!d.recording_ok or d.matched < d.total) return error.DiffFailedBeforeEnable;
    }

    const repo_root = try m.resolveRoot(arena, io, pkg_dir);
    const env_key = try buildUnitEnvName(arena, m.name);

    var selected: std.ArrayList([]const u8) = .empty;
    for (m.exports) |ex| {
        if (only.len > 0) {
            var keep = false;
            for (only) |o| if (std.mem.eql(u8, o, ex.name)) {
                keep = true;
                break;
            };
            if (!keep) continue;
        }
        try selected.append(arena, ex.name);
    }

    var modified: std.ArrayList([]const u8) = .empty;
    for (m.files) |rel| {
        const full = try fs_util.joinPath(arena, &.{ repo_root, rel });
        const orig_raw = try fs_util.readFileAlloc(arena, io, full);
        const clean = (try removeBlock(arena, orig_raw, m.name)) orelse orig_raw;

        const file_dir = std.fs.path.dirname(full) orelse repo_root;
        var block: std.Io.Writer.Allocating = .init(arena);
        if (clean.len > 0 and clean[clean.len - 1] != '\n') try block.writer.writeByte('\n');

        if (l == .ts) {
            const target = try fs_util.joinPath(arena, &.{ pkg_dir, "index.cjs" });
            const rel_mod = try fs_util.relativePath(arena, file_dir, target);
            try block.writer.print("// >>> zig-anything: {s} is on.\n", .{m.name});
            try block.writer.print("if (process.env.ZIG_ANYTHING_MODE !== 'old' && process.env.{s} !== 'original') {{\n", .{env_key});
            try block.writer.print("  try {{\n    const __zig = require('./{s}');\n", .{rel_mod});
            for (selected.items) |fn_name| {
                try block.writer.print("    if (typeof __zig.{s} === 'function') {s} = __zig.{s};\n", .{ fn_name, fn_name, fn_name });
            }
            try block.writer.writeAll("  } catch (__zig_err) { if (process.env.ZIG_ANYTHING_MODE === 'new') throw __zig_err; }\n}\n");
            try block.writer.print("// <<< zig-anything: {s} ends.\n", .{m.name});
        } else if (l == .python) {
            const py_dir = try fs_util.joinPath(arena, &.{ pkg_dir, "python" });
            const rel_py = try fs_util.relativePath(arena, file_dir, py_dir);
            const lib_ident = try codegen.sanitizeIdent(arena, m.name);
            try block.writer.print("# >>> zig-anything: {s} is on.\n", .{m.name});
            try block.writer.print("import os as _z_os, sys as _z_sys\n", .{});
            try block.writer.print("if _z_os.environ.get('ZIG_ANYTHING_MODE') != 'old' and _z_os.environ.get('{s}') != 'original':\n", .{env_key});
            try block.writer.print("    try:\n        _z_sys.path.insert(0, _z_os.path.join(_z_os.path.dirname(__file__), '{s}'))\n        import {s} as _zig_mod\n", .{ rel_py, lib_ident });
            for (selected.items) |fn_name| {
                try block.writer.print("        {s} = _zig_mod.{s}\n", .{ fn_name, fn_name });
            }
            try block.writer.writeAll("    except Exception:\n        if _z_os.environ.get('ZIG_ANYTHING_MODE') == 'new': raise\n");
            try block.writer.print("# <<< zig-anything: {s} ends.\n", .{m.name});
        } else if (l == .powershell) {
            const lib_ident = try codegen.sanitizeIdent(arena, m.name);
            const ps_file = try fs_util.joinPath(arena, &.{ pkg_dir, "ps", try std.fmt.allocPrint(arena, "{s}.ps1", .{lib_ident}) });
            const rel_ps = try fs_util.relativePath(arena, file_dir, ps_file);
            try block.writer.print("# >>> zig-anything: {s} is on.\n", .{m.name});
            try block.writer.print("if ($env:ZIG_ANYTHING_MODE -ne 'old' -and $env:{s} -ne 'original') {{ . \"$PSScriptRoot/{s}\" }}\n", .{ env_key, rel_ps });
            try block.writer.print("# <<< zig-anything: {s} ends.\n", .{m.name});
        }

        var merged: std.Io.Writer.Allocating = .init(arena);
        try merged.writer.writeAll(clean);
        try merged.writer.writeAll(block.written());
        try fs_util.writeFileAtomic(arena, io, full, merged.written());
        try modified.append(arena, rel);
    }

    try audit.appendEntry(arena, io, repo_root, .{
        .action = "enable",
        .unit = m.unit,
        .pkg = m.name,
        .functions = selected.items,
        .forced = force,
    });

    return .{
        .schema = SCHEMA_ENABLE,
        .pkg_dir = pkg_dir,
        .unit = m.unit,
        .action = "enable",
        .files_modified = try modified.toOwnedSlice(arena),
        .functions = try selected.toOwnedSlice(arena),
        .forced = force,
    };
}

pub fn disable(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8) !SwitchOutcome {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const repo_root = try m.resolveRoot(arena, io, pkg_dir);
    var modified: std.ArrayList([]const u8) = .empty;

    for (m.files) |rel| {
        const full = try fs_util.joinPath(arena, &.{ repo_root, rel });
        const raw = fs_util.readFileOrNull(arena, io, full) orelse continue;
        if (try removeBlock(arena, raw, m.name)) |restored| {
            try fs_util.writeFileAtomic(arena, io, full, restored);
            try modified.append(arena, rel);
        }
    }

    try audit.appendEntry(arena, io, repo_root, .{
        .action = "disable",
        .unit = m.unit,
        .pkg = m.name,
    });

    return .{
        .schema = SCHEMA_DISABLE,
        .pkg_dir = pkg_dir,
        .unit = m.unit,
        .action = "disable",
        .files_modified = try modified.toOwnedSlice(arena),
        .functions = &.{},
    };
}

test "enable and disable restore original source byte-for-byte" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const tmp = try std.fmt.allocPrint(arena, ".zig-cache/test-enable-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer fs_util.deleteTreeIfExists(io, tmp);

    const orig_text = "export function f(x: number): number { return x + 1; }\n";
    const src_p = try fs_util.joinPath(arena, &.{ tmp, "fn.ts" });
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "package.json" }), "{\"name\":\"e\"}\n");
    try fs_util.writeFile(io, src_p, orig_text);

    const br = try bridge.bridgeUnit(arena, io, .{ .root = tmp, .unit = "fn.ts" });
    _ = try enable(arena, io, br.pkg_dir, &.{}, false, true);
    const on_text = try fs_util.readFileAlloc(arena, io, src_p);
    try std.testing.expect(std.mem.indexOf(u8, on_text, ">>> zig-anything:") != null);

    _ = try disable(arena, io, br.pkg_dir);
    const off_text = try fs_util.readFileAlloc(arena, io, src_p);
    try std.testing.expectEqualStrings(orig_text, off_text);
}
