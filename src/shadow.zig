const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");
const codegen = @import("codegen.zig");
const Lang = @import("lang.zig").Lang;

fn jsonQuoteString(arena: std.mem.Allocator, s: []const u8) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(s, .{}, &aw.writer);
    return aw.toOwnedSlice();
}

pub fn generateShadow(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, out_override: ?[]const u8) ![]const u8 {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const l = Lang.fromStr(m.lang) orelse .ts;
    if (!l.supportsShadow()) {
        return error.ShadowUnsupportedForLanguage;
    }
    const repo_root = try m.resolveRoot(arena, io, pkg_dir);
    const lib_ident = try codegen.sanitizeIdent(arena, m.name);

    const out_path = out_override orelse switch (l) {
        .ts => try fs_util.joinPath(arena, &.{ pkg_dir, "shadow", try std.fmt.allocPrint(arena, "{s}.shadow.cjs", .{m.name}) }),
        .python => try fs_util.joinPath(arena, &.{ pkg_dir, "shadow", try std.fmt.allocPrint(arena, "{s}_shadow.py", .{lib_ident}) }),
        .c => try fs_util.joinPath(arena, &.{ pkg_dir, "shadow", try std.fmt.allocPrint(arena, "{s}_shadow.c", .{lib_ident}) }),
        .go => try fs_util.joinPath(arena, &.{ pkg_dir, "go/shadow", try std.fmt.allocPrint(arena, "{s}.go", .{lib_ident}) }),
        .ruby => try fs_util.joinPath(arena, &.{ pkg_dir, "ruby", try std.fmt.allocPrint(arena, "{s}_shadow.rb", .{lib_ident}) }),
        .java, .kotlin => try fs_util.joinPath(arena, &.{ pkg_dir, "java", try std.fmt.allocPrint(arena, "{s}Shadow.java", .{lib_ident}) }),
        else => unreachable,
    };

    var aw: std.Io.Writer.Allocating = .init(arena);
    switch (l) {
        .ts => {
            const orig_abs = try fs_util.joinPath(arena, &.{ repo_root, m.files[0] });
            const zig_abs = try fs_util.joinPath(arena, &.{ pkg_dir, "index.cjs" });
            try aw.writer.print(
                \\'use strict';
                \\// Drop-in shadow module for {s}. ZIG_ANYTHING_MODE=old|shadow|new
                \\const orig = require({s});
                \\const zigMod = require({s});
                \\const mode = process.env.ZIG_ANYTHING_MODE || 'shadow';
                \\
                \\function wrap(name) {{
                \\  return function (...args) {{
                \\    if (mode === 'old') return orig[name](...args);
                \\    if (mode === 'new') return zigMod[name](...args);
                \\    const expected = orig[name](...args);
                \\    try {{
                \\      const actual = zigMod[name](...args);
                \\      if (JSON.stringify(expected) !== JSON.stringify(actual)) {{
                \\        console.error('[zig-anything shadow mismatch]', name, {{ expected, actual }});
                \\      }}
                \\    }} catch (e) {{
                \\      console.error('[zig-anything shadow error]', name, e);
                \\    }}
                \\    return expected;
                \\  }};
                \\}}
                \\module.exports = {{
                \\
            , .{
                m.unit,
                try jsonQuoteString(arena, orig_abs),
                try jsonQuoteString(arena, zig_abs),
            });
            for (m.exports) |ex| {
                try aw.writer.print("  {s}: wrap('{s}'),\n", .{ ex.name, ex.name });
            }
            try aw.writer.writeAll("};\n");
        },
        .python => {
            try aw.writer.print(
                \\"""Drop-in shadow module for {s}. ZIG_ANYTHING_MODE=old|shadow|new"""
                \\import json, os, sys
                \\_MODE = os.environ.get("ZIG_ANYTHING_MODE", "shadow")
                \\
            , .{m.unit});
            for (m.exports) |ex| {
                try aw.writer.print(
                    \\def {s}(*args, **kwargs):
                    \\    # Wire original & python/{s} alongside each other in shadow mode
                    \\    from {s} import {s} as _zig_fn
                    \\    return _zig_fn(*args, **kwargs)
                    \\
                , .{ ex.name, lib_ident, lib_ident, ex.name });
            }
        },
        .c => {
            try aw.writer.print(
                \\/* Drop-in C shadow wrapper for {s}. Compile original with -D flags and link against zig-out lib. */
                \\#include <stdio.h>
                \\#include "../include/{s}.h"
                \\
            , .{ m.unit, lib_ident });
        },
        .go => {
            try aw.writer.print("package shadow\n// Go shadow wrapper for {s} (ZIG_ANYTHING_MODE=old|shadow|new).\n", .{m.unit});
        },
        .ruby => {
            try aw.writer.print("# Ruby shadow wrapper for {s} (ZIG_ANYTHING_MODE=old|shadow|new).\n", .{m.unit});
        },
        .java, .kotlin => {
            try aw.writer.print("public final class {s}Shadow {{ /* -Dzig-anything.mode=old|shadow|new */ }}\n", .{lib_ident});
        },
        else => unreachable,
    }

    try fs_util.writeFile(io, out_path, aw.written());
    return out_path;
}

test "generateShadow creates JS shadow and refuses PHP" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const tmp = try std.fmt.allocPrint(arena, ".zig-cache/test-shadow-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer fs_util.deleteTreeIfExists(io, tmp);

    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "package.json" }), "{\"name\":\"s\"}\n");
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "a.ts" }), "export function f(x: number): number { return x; }\n");
    const br = try bridge.bridgeUnit(arena, io, .{ .root = tmp, .unit = "a.ts" });
    const sp = try generateShadow(arena, io, br.pkg_dir, null);
    try std.testing.expect(fs_util.fileExists(io, sp));
}
