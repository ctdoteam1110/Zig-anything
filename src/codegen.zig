const std = @import("std");
const Lang = @import("lang.zig").Lang;
const parser = @import("parser.zig");
const fs_util = @import("fs_util.zig");

pub const AllocatorKind = enum {
    smp,
    page,
    wasm,

    pub fn label(self: AllocatorKind) []const u8 {
        return @tagName(self);
    }

    pub fn fromStr(s: []const u8) ?AllocatorKind {
        if (std.mem.eql(u8, s, "smp")) return .smp;
        if (std.mem.eql(u8, s, "page")) return .page;
        if (std.mem.eql(u8, s, "wasm")) return .wasm;
        return null;
    }
};

pub const CodegenSpec = struct {
    pkg_name: []const u8,
    lib_ident: []const u8,
    unit_id: []const u8,
    lang: Lang,
    kind: []const u8, // "wasm" or "c-abi"
    exports: []const parser.ExportedFn,
    batches: []const []const u8 = &.{}, // "fn:param"
    pin_clock: bool = false,
};

pub fn sanitizeIdent(gpa: std.mem.Allocator, name: []const u8) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    for (name, 0..) |c, i| {
        if (i == 0 and std.ascii.isDigit(c)) try aw.writer.writeByte('_');
        if (std.ascii.isAlphanumeric(c) or c == '_') {
            try aw.writer.writeByte(c);
        } else {
            try aw.writer.writeByte('_');
        }
    }
    if (aw.written().len == 0) try aw.writer.writeAll("unit_zig");
    return aw.toOwnedSlice();
}

pub fn generateBuildZig(gpa: std.mem.Allocator, spec: CodegenSpec) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    if (std.mem.eql(u8, spec.kind, "wasm")) {
        try aw.writer.print(
            \\const std = @import("std");
            \\
            \\pub fn build(b: *std.Build) void {{
            \\    const target = b.standardTargetOptions(.{{}});
            \\    const optimize = b.standardOptimizeOption(.{{}});
            \\    const sanitize_c = b.option(std.zig.SanitizeC, "sanitize-c", "Override C/UB sanitizer mode (off, trap, full)");
            \\    const sanitize_thread = b.option(bool, "sanitize-thread", "Enable ThreadSanitizer on native tests");
            \\
            \\    const port_mod = b.addModule("port", .{{
            \\        .root_source_file = b.path("src/port.zig"),
            \\        .target = target,
            \\        .optimize = optimize,
            \\        .sanitize_c = sanitize_c,
            \\        .sanitize_thread = sanitize_thread,
            \\    }});
            \\
            \\    const wasm_target = b.resolveTargetQuery(.{{
            \\        .cpu_arch = .wasm32,
            \\        .os_tag = .freestanding,
            \\    }});
            \\    const wasm_opt = b.option(std.builtin.OptimizeMode, "wasm-optimize", "Optimize mode for wasm") orelse .ReleaseSmall;
            \\    const wasm_port = b.createModule(.{{
            \\        .root_source_file = b.path("src/port.zig"),
            \\        .target = wasm_target,
            \\        .optimize = wasm_opt,
            \\    }});
            \\    const wasm_exe = b.addExecutable(.{{
            \\        .name = "{s}",
            \\        .root_module = b.createModule(.{{
            \\            .root_source_file = b.path("src/ffi.zig"),
            \\            .target = wasm_target,
            \\            .optimize = wasm_opt,
            \\            .imports = &.{{
            \\                .{{ .name = "port", .module = wasm_port }},
            \\            }},
            \\        }}),
            \\    }});
            \\    wasm_exe.entry = .disabled;
            \\    wasm_exe.rdynamic = true;
            \\    b.installArtifact(wasm_exe);
            \\
            \\    const port_tests = b.addTest(.{{
            \\        .root_module = port_mod,
            \\    }});
            \\    const run_tests = b.addRunArtifact(port_tests);
            \\    const test_step = b.step("test", "Run port unit tests");
            \\    test_step.dependOn(&run_tests.step);
            \\}}
            \\
        , .{spec.lib_ident});
    } else {
        try aw.writer.print(
            \\const std = @import("std");
            \\
            \\pub fn build(b: *std.Build) void {{
            \\    const target = b.standardTargetOptions(.{{}});
            \\    const optimize = b.standardOptimizeOption(.{{}});
            \\    const sanitize_c = b.option(std.zig.SanitizeC, "sanitize-c", "Override C/UB sanitizer mode (off, trap, full)");
            \\    const sanitize_thread = b.option(bool, "sanitize-thread", "Enable ThreadSanitizer on native tests");
            \\
            \\    const port_mod = b.addModule("port", .{{
            \\        .root_source_file = b.path("src/port.zig"),
            \\        .target = target,
            \\        .optimize = optimize,
            \\        .sanitize_c = sanitize_c,
            \\        .sanitize_thread = sanitize_thread,
            \\    }});
            \\
            \\    // C/C++ interop for mature libs (SQLite, OpenSSL, zlib, libcurl, libuv):
            \\    // port_mod.link_libc = true;
            \\    // port_mod.addCSourceFile(.{{ .file = b.path("vendor/sqlite3.c"), .flags = &.{{ "-O2" }} }});
            \\    // port_mod.linkSystemLibrary("ssl", .{{}});
            \\
            \\    const lib = b.addLibrary(.{{
            \\        .linkage = .dynamic,
            \\        .name = "{s}",
            \\        .root_module = b.createModule(.{{
            \\            .root_source_file = b.path("src/ffi.zig"),
            \\            .target = target,
            \\            .optimize = optimize,
            \\            .imports = &.{{
            \\                .{{ .name = "port", .module = port_mod }},
            \\            }},
            \\        }}),
            \\    }});
            \\    b.installArtifact(lib);
            \\
            \\    const port_tests = b.addTest(.{{
            \\        .root_module = port_mod,
            \\    }});
            \\    const run_tests = b.addRunArtifact(port_tests);
            \\    const test_step = b.step("test", "Run port unit tests");
            \\    test_step.dependOn(&run_tests.step);
            \\}}
            \\
        , .{spec.lib_ident});
    }
    return aw.toOwnedSlice();
}

pub fn generateBuildZigZon(gpa: std.mem.Allocator, lib_ident: []const u8, fingerprint: ?[]const u8) ![]u8 {
    if (fingerprint) |fp| {
        return std.fmt.allocPrint(gpa,
            \\.{{
            \\    .name = .{s},
            \\    .version = "0.1.0",
            \\    .fingerprint = {s},
            \\    .minimum_zig_version = "0.16.0",
            \\    .dependencies = .{{}},
            \\    .paths = .{{ "build.zig", "build.zig.zon", "src" }},
            \\}}
            \\
        , .{ lib_ident, fp });
    }
    return std.fmt.allocPrint(gpa,
        \\.{{
        \\    .name = .{s},
        \\    .version = "0.1.0",
        \\    .minimum_zig_version = "0.16.0",
        \\    .dependencies = .{{}},
        \\    .paths = .{{ "build.zig", "build.zig.zon", "src" }},
        \\}}
        \\
    , .{lib_ident});
}

pub fn generatePortZig(gpa: std.mem.Allocator, spec: CodegenSpec) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    try aw.writer.print(
        \\//! Zig port for `{s}` ({s}).
        \\//! Edit ONLY this file (`src/port.zig`). `src/ffi.zig` and host wrappers are generated by `zig-anything`.
        \\//! Memory & safety: use `allocator` (request ArenaAllocator in ffi.zig) + immediate `defer`/`errdefer`,
        \\//! test with `std.testing.allocator` (DebugAllocator), wrap mature C libs via `@cImport` (`// SAFETY:`),
        \\//! use `comptime`/`union(enum)`/`ptr+vtable` instead of traits, and `std.Io.Threaded`/`Queue` or `io_uring`/`libuv` for async I/O.
        \\
        \\const std = @import("std");
        \\
    , .{ spec.unit_id, spec.lang.displayName() });
    if (spec.pin_clock) {
        try aw.writer.writeAll("pub const pinned = @import(\"pinned.zig\");\n");
    }
    try aw.writer.writeAll("\n");

    for (spec.exports) |ex| {
        if (ex.keep_reason != null) continue;
        try aw.writer.print("/// Original `{s}` at line {d}.\n", .{ ex.name, ex.line });
        try aw.writer.print("pub fn {s}(allocator: std.mem.Allocator", .{ex.name});
        for (ex.params) |p| {
            try aw.writer.print(", {s}: {s}", .{ p.name, p.ty.zigParamType(p.mutable) });
        }
        if (ex.prints_stdout) {
            try aw.writer.writeAll(", stdout_buf: *std.ArrayList(u8)");
        }
        try aw.writer.print(") !{s} {{\n", .{ex.return_type.zigReturnType()});
        try aw.writer.writeAll("    _ = allocator;\n");
        for (ex.params) |p| {
            try aw.writer.print("    _ = {s};\n", .{p.name});
        }
        if (ex.prints_stdout) {
            try aw.writer.writeAll("    _ = stdout_buf;\n");
        }
        try aw.writer.writeAll("    return error.NotImplemented;\n}\n\n");
    }

    try aw.writer.writeAll(
        \\test "port compiles with leak-checked DebugAllocator" {
        \\    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
        \\    defer arena_state.deinit();
        \\    const buf = try arena_state.allocator().alloc(u8, 4);
        \\    try std.testing.expectEqual(@as(usize, 4), buf.len);
        \\}
        \\
    );
    return aw.toOwnedSlice();
}

pub fn generateZigVersion(gpa: std.mem.Allocator) ![]u8 {
    return std.fmt.allocPrint(gpa, "{s}\n", .{fs_util.MIN_ZIG});
}

pub fn generateCompatZig(gpa: std.mem.Allocator) ![]u8 {
    return gpa.dupe(u8,
        \\//! Internal Zig stdlib compatibility wrapper (Zig 0.16.0+).
        \\//! Isolate volatile `std.Io`, process, and allocator APIs here so future
        \\//! Zig upgrades only require updating one module.
        \\
        \\const std = @import("std");
        \\const builtin = @import("builtin");
        \\
        \\comptime {
        \\    if (builtin.zig_version.major == 0 and builtin.zig_version.minor < 16) {
        \\        @compileError("requires Zig 0.16.0 or newer; pin version in .zigversion / mise.toml");
        \\    }
        \\}
        \\
        \\pub fn initArena(backing: std.mem.Allocator) std.heap.ArenaAllocator {
        \\    return std.heap.ArenaAllocator.init(backing);
        \\}
        \\
        \\pub fn writeStdout(io: std.Io, bytes: []const u8) !void {
        \\    try std.Io.File.stdout().writeStreamingAll(io, bytes);
        \\}
        \\
        \\pub fn writeStderr(io: std.Io, bytes: []const u8) !void {
        \\    try std.Io.File.stderr().writeStreamingAll(io, bytes);
        \\}
        \\
        \\test "compat arena and version check" {
        \\    var arena_state = initArena(std.testing.allocator);
        \\    defer arena_state.deinit();
        \\    const copy = try arena_state.allocator().dupe(u8, "zig-0.16");
        \\    try std.testing.expectEqualStrings("zig-0.16", copy);
        \\}
        \\
    );
}

pub fn generatePinnedZig(gpa: std.mem.Allocator) ![]u8 {
    return gpa.dupe(u8,
        \\//! Deterministic clock & PRNG helper when `record --pin-clock` is active.
        \\const std = @import("std");
        \\
        \\var fixed_now_ms: i64 = 1700000000000;
        \\var prng_state: u64 = 0x9e3779b97f4a7c15;
        \\
        \\pub fn setState(now_ms_val: i64, seed: u64) void {
        \\    fixed_now_ms = now_ms_val;
        \\    prng_state = if (seed == 0) 0x9e3779b97f4a7c15 else seed;
        \\}
        \\
        \\pub fn nowMs() i64 {
        \\    return fixed_now_ms;
        \\}
        \\
        \\pub fn nowSecs() f64 {
        \\    return @as(f64, @floatFromInt(fixed_now_ms)) / 1000.0;
        \\}
        \\
        \\pub fn nextU64() u64 {
        \\    prng_state +%= 0x9e3779b97f4a7c15;
        \\    var z = prng_state;
        \\    z = (z ^ (z >> 30)) *% 0xbf58476d1ce4e5b9;
        \\    z = (z ^ (z >> 27)) *% 0x94d049bb133111eb;
        \\    return z ^ (z >> 31);
        \\}
        \\
        \\pub fn random() f64 {
        \\    const v = nextU64() >> 11;
        \\    return @as(f64, @floatFromInt(v)) / 9007199254740992.0;
        \\}
        \\
    );
}

fn writeJsonEncodeExpr(w: *std.Io.Writer, ty: parser.ParamType, expr: []const u8) !void {
    switch (ty) {
        .string => try w.print("try writeJsonString(&aw.writer, {s});", .{expr}),
        .int => try w.print("try aw.writer.print(\"{{d}}\", .{{{s}}});", .{expr}),
        .bool_t => try w.print("try aw.writer.writeAll(if ({s}) \"true\" else \"false\");", .{expr}),
        .float => try w.print("try writeJsonFloat(&aw.writer, {s});", .{expr}),
        .string_list => try w.print(
            \\try aw.writer.writeByte('[');
            \\for ({s}, 0..) |item, idx| {{
            \\    if (idx > 0) try aw.writer.writeByte(',');
            \\    try writeJsonString(&aw.writer, item);
            \\}}
            \\try aw.writer.writeByte(']');
        , .{expr}),
        .float_list => try w.print(
            \\try aw.writer.writeByte('[');
            \\for ({s}, 0..) |item, idx| {{
            \\    if (idx > 0) try aw.writer.writeByte(',');
            \\    try writeJsonFloat(&aw.writer, item);
            \\}}
            \\try aw.writer.writeByte(']');
        , .{expr}),
        .int_list => try w.print(
            \\try aw.writer.writeByte('[');
            \\for ({s}, 0..) |item, idx| {{
            \\    if (idx > 0) try aw.writer.writeByte(',');
            \\    try aw.writer.print("{{d}}", .{{item}});
            \\}}
            \\try aw.writer.writeByte(']');
        , .{expr}),
        .json_value => try w.print("try std.json.Stringify.value({s}, .{{ .whitespace = .minified }}, &aw.writer);", .{expr}),
    }
}

pub fn generateFfiZig(gpa: std.mem.Allocator, spec: CodegenSpec) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    const is_wasm = std.mem.eql(u8, spec.kind, "wasm");
    const alloc_expr = if (is_wasm) "std.heap.wasm_allocator" else "std.heap.page_allocator";

    try aw.writer.print(
        \\//! Generated bridge dispatcher for `{s}` — do not edit by hand; run `zig-anything refresh`.
        \\const std = @import("std");
        \\const port = @import("port");
        \\
        \\fn ffiAllocImpl() std.mem.Allocator {{
        \\    return {s};
        \\}}
        \\
        \\export fn zig_anything_alloc(len: usize) callconv(.c) usize {{
        \\    if (len == 0) return 0;
        \\    const buf = ffiAllocImpl().alloc(u8, len) catch return 0;
        \\    return @intFromPtr(buf.ptr);
        \\}}
        \\
        \\export fn zig_anything_free(ptr: usize, len: usize) callconv(.c) void {{
        \\    if (ptr == 0 or len == 0) return;
        \\    const slice: [*]u8 = @ptrFromInt(ptr);
        \\    ffiAllocImpl().free(slice[0..len]);
        \\}}
        \\
        \\fn writeJsonString(w: *std.Io.Writer, s: []const u8) !void {{
        \\    try std.json.Stringify.value(s, .{{}}, w);
        \\}}
        \\
        \\fn writeJsonFloat(w: *std.Io.Writer, v: f64) !void {{
        \\    if (std.math.isNan(v)) {{
        \\        try w.writeAll("{{\"$num\":\"NaN\"}}");
        \\    }} else if (std.math.isPositiveInf(v)) {{
        \\        try w.writeAll("{{\"$num\":\"Infinity\"}}");
        \\    }} else if (std.math.isNegativeInf(v)) {{
        \\        try w.writeAll("{{\"$num\":\"-Infinity\"}}");
        \\    }} else if (v == 0.0 and (@as(u64, @bitCast(v)) >> 63) == 1) {{
        \\        try w.writeAll("{{\"$num\":\"-0\"}}");
        \\    }} else {{
        \\        try std.json.Stringify.value(v, .{{}}, w);
        \\    }}
        \\}}
        \\
        \\fn decodeNumber(val: std.json.Value) !f64 {{
        \\    return switch (val) {{
        \\        .integer => |i| @floatFromInt(i),
        \\        .float => |f| f,
        \\        .number_string => |s| try std.fmt.parseFloat(f64, s),
        \\        .object => |obj| blk: {{
        \\            if (obj.get("$num")) |nv| {{
        \\                if (nv == .string) {{
        \\                    if (std.mem.eql(u8, nv.string, "NaN")) break :blk std.math.nan(f64);
        \\                    if (std.mem.eql(u8, nv.string, "Infinity")) break :blk std.math.inf(f64);
        \\                    if (std.mem.eql(u8, nv.string, "-Infinity")) break :blk -std.math.inf(f64);
        \\                    if (std.mem.eql(u8, nv.string, "-0")) break :blk -0.0;
        \\                }}
        \\            }}
        \\            return error.InvalidType;
        \\        }},
        \\        else => error.InvalidType,
        \\    }};
        \\}}
        \\
        \\fn decodeInt(val: std.json.Value) !i64 {{
        \\    return switch (val) {{
        \\        .integer => |i| i,
        \\        .float => |f| @intFromFloat(f),
        \\        .number_string => |s| try std.fmt.parseInt(i64, s, 10),
        \\        else => error.InvalidType,
        \\    }};
        \\}}
        \\
        \\fn decodeBool(val: std.json.Value) !bool {{
        \\    return switch (val) {{
        \\        .bool => |b| b,
        \\        else => error.InvalidType,
        \\    }};
        \\}}
        \\
        \\fn decodeString(val: std.json.Value) ![]const u8 {{
        \\    return switch (val) {{
        \\        .string => |s| s,
        \\        else => error.InvalidType,
        \\    }};
        \\}}
        \\
        \\fn decodeStringList(alloc: std.mem.Allocator, val: std.json.Value) ![]const []const u8 {{
        \\    if (val != .array) return error.InvalidType;
        \\    const out = try alloc.alloc([]const u8, val.array.items.len);
        \\    for (val.array.items, 0..) |item, i| out[i] = try decodeString(item);
        \\    return out;
        \\}}
        \\
        \\fn decodeFloatList(alloc: std.mem.Allocator, val: std.json.Value) ![]const f64 {{
        \\    if (val != .array) return error.InvalidType;
        \\    const out = try alloc.alloc(f64, val.array.items.len);
        \\    for (val.array.items, 0..) |item, i| out[i] = try decodeNumber(item);
        \\    return out;
        \\}}
        \\
        \\fn decodeIntList(alloc: std.mem.Allocator, val: std.json.Value) ![]const i64 {{
        \\    if (val != .array) return error.InvalidType;
        \\    const out = try alloc.alloc(i64, val.array.items.len);
        \\    for (val.array.items, 0..) |item, i| out[i] = try decodeInt(item);
        \\    return out;
        \\}}
        \\
        \\fn formatErrorJson(alloc: std.mem.Allocator, err_name: []const u8) ![]u8 {{
        \\    var type_name: []const u8 = "Error";
        \\    const msg: []const u8 = err_name;
        \\    if (std.mem.eql(u8, err_name, "InvalidType") or std.mem.eql(u8, err_name, "TypeError")) {{
        \\        type_name = "TypeError";
        \\    }} else if (std.mem.eql(u8, err_name, "RangeError") or std.mem.eql(u8, err_name, "Overflow") or std.mem.eql(u8, err_name, "OutOfRange")) {{
        \\        type_name = "RangeError";
        \\    }} else if (std.mem.eql(u8, err_name, "ValueError") or std.mem.eql(u8, err_name, "InvalidCharacter") or std.mem.eql(u8, err_name, "InvalidInput")) {{
        \\        type_name = "ValueError";
        \\    }} else if (std.mem.eql(u8, err_name, "ZeroDivisionError") or std.mem.eql(u8, err_name, "DivisionByZero")) {{
        \\        type_name = "ZeroDivisionError";
        \\    }}
        \\    var aw: std.Io.Writer.Allocating = .init(alloc);
        \\    defer aw.deinit();
        \\    try aw.writer.writeAll("{{\"err\":{{\"type\":");
        \\    try writeJsonString(&aw.writer, type_name);
        \\    try aw.writer.writeAll(",\"message\":");
        \\    try writeJsonString(&aw.writer, msg);
        \\    try aw.writer.writeAll("}}}}");
        \\    return alloc.dupe(u8, aw.written());
        \\}}
        \\
        \\fn dispatch(arena: std.mem.Allocator, fn_name: []const u8, args_json: []const u8) ![]u8 {{
        \\    const parsed = std.json.parseFromSlice(std.json.Value, arena, args_json, .{{}}) catch {{
        \\        return formatErrorJson(arena, "SyntaxError");
        \\    }};
        \\    const args = if (parsed.value == .array) parsed.value.array.items else &[_]std.json.Value{{}};
        \\
    , .{ spec.unit_id, alloc_expr });

    for (spec.exports) |ex| {
        if (ex.keep_reason != null) continue;
        try aw.writer.print("    if (std.mem.eql(u8, fn_name, \"{s}\")) {{\n", .{ex.name});
        try aw.writer.print("        if (args.len < {d}) return formatErrorJson(arena, \"TypeError\");\n", .{ex.params.len});
        for (ex.params, 0..) |p, pi| {
            switch (p.ty) {
                .string => try aw.writer.print("        const arg_{d} = decodeString(args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .float => try aw.writer.print("        const arg_{d} = decodeNumber(args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .int => try aw.writer.print("        const arg_{d} = decodeInt(args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .bool_t => try aw.writer.print("        const arg_{d} = decodeBool(args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .string_list => try aw.writer.print("        const arg_{d} = decodeStringList(arena, args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .float_list => try aw.writer.print("        const arg_{d} = decodeFloatList(arena, args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .int_list => try aw.writer.print("        const arg_{d} = decodeIntList(arena, args[{d}]) catch return formatErrorJson(arena, \"TypeError\");\n", .{ pi, pi }),
                .json_value => try aw.writer.print("        const arg_{d} = args[{d}];\n", .{ pi, pi }),
            }
        }
        if (ex.prints_stdout) {
            try aw.writer.writeAll("        var stdout_buf: std.ArrayList(u8) = .empty;\n");
        }
        try aw.writer.print("        const res = port.{s}(arena", .{ex.name});
        for (0..ex.params.len) |pi| {
            try aw.writer.print(", arg_{d}", .{pi});
        }
        if (ex.prints_stdout) {
            try aw.writer.writeAll(", &stdout_buf");
        }
        try aw.writer.writeAll(") catch |err| return formatErrorJson(arena, @errorName(err));\n");
        try aw.writer.writeAll("        var aw: std.Io.Writer.Allocating = .init(arena);\n");
        try aw.writer.writeAll("        try aw.writer.writeAll(\"{\\\"ok\\\":\");\n        ");
        try writeJsonEncodeExpr(&aw.writer, ex.return_type, "res");
        try aw.writer.writeByte('\n');
        if (ex.prints_stdout) {
            try aw.writer.writeAll(
                \\        if (stdout_buf.items.len > 0) {
                \\            try aw.writer.writeAll(",\"stdout\":");
                \\            try writeJsonString(&aw.writer, stdout_buf.items);
                \\        }
                \\
            );
        }
        try aw.writer.writeAll("        try aw.writer.writeByte('}');\n");
        try aw.writer.writeAll("        return arena.dupe(u8, aw.written());\n    }\n");
    }

    try aw.writer.writeAll(
        \\    return formatErrorJson(arena, "ReferenceError");
        \\}
        \\
        \\export fn zig_anything_call(
        \\    fn_ptr: usize,
        \\    fn_len: usize,
        \\    args_ptr: usize,
        \\    args_len: usize,
        \\    out_len_ptr: usize,
        \\) callconv(.c) usize {
        \\    const base_alloc = ffiAllocImpl();
        \\    var arena_state = std.heap.ArenaAllocator.init(base_alloc);
        \\    defer arena_state.deinit();
        \\    const arena = arena_state.allocator();
        \\
        \\    const fn_name: []const u8 = if (fn_ptr != 0 and fn_len > 0) @as([*]const u8, @ptrFromInt(fn_ptr))[0..fn_len] else "";
        \\    const args_json: []const u8 = if (args_ptr != 0 and args_len > 0) @as([*]const u8, @ptrFromInt(args_ptr))[0..args_len] else "[]";
        \\
        \\    const payload = dispatch(arena, fn_name, args_json) catch "{\"err\":{\"type\":\"Error\",\"message\":\"oom\"}}";
        \\    const out_buf = base_alloc.alloc(u8, payload.len) catch return 0;
        \\    @memcpy(out_buf, payload);
        \\    if (out_len_ptr != 0) {
        \\        const len_ptr: *usize = @ptrFromInt(out_len_ptr);
        \\        len_ptr.* = out_buf.len;
        \\    }
        \\    return @intFromPtr(out_buf.ptr);
        \\}
        \\
    );

    // Direct C-ABI exports for C units with primitive signatures
    if (spec.lang == .c) {
        for (spec.exports) |ex| {
            if (ex.keep_reason != null) continue;
            const ok_ret = ex.return_type == .int or ex.return_type == .float or ex.return_type == .bool_t;
            var ok_params = true;
            for (ex.params) |p| {
                if (p.ty != .int and p.ty != .float and p.ty != .bool_t) {
                    ok_params = false;
                    break;
                }
            }
            if (ok_ret and ok_params) {
                try aw.writer.print("\nexport fn {s}(", .{ex.name});
                for (ex.params, 0..) |p, pi| {
                    if (pi > 0) try aw.writer.writeAll(", ");
                    try aw.writer.print("{s}: {s}", .{ p.name, p.ty.zigReturnType() });
                }
                try aw.writer.print(") callconv(.c) {s} {{\n", .{ex.return_type.zigReturnType()});
                try aw.writer.writeAll("    var arena_state = std.heap.ArenaAllocator.init(std.heap.page_allocator);\n");
                try aw.writer.writeAll("    defer arena_state.deinit();\n");
                try aw.writer.print("    return port.{s}(arena_state.allocator()", .{ex.name});
                for (ex.params) |p| {
                    try aw.writer.print(", {s}", .{p.name});
                }
                try aw.writer.writeAll(") catch 0;\n}\n");
            }
        }
    }

    return aw.toOwnedSlice();
}

pub fn generateNodeWrapper(gpa: std.mem.Allocator, spec: CodegenSpec) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    try aw.writer.print(
        \\'use strict';
        \\const fs = require('node:fs');
        \\const path = require('node:path');
        \\
        \\const wasmPath = path.join(__dirname, 'zig-out', 'bin', '{s}.wasm');
        \\let instanceCache = null;
        \\
        \\function getInstance() {{
        \\  if (instanceCache) return instanceCache;
        \\  if (!fs.existsSync(wasmPath)) {{
        \\    throw new Error('zig-anything: missing compiled WASM at ' + wasmPath + ' (run `zig-anything build`)');
        \\  }}
        \\  const mod = new WebAssembly.Module(fs.readFileSync(wasmPath));
        \\  instanceCache = new WebAssembly.Instance(mod, {{}});
        \\  return instanceCache;
        \\}}
        \\
        \\function encodeLossless(val) {{
        \\  if (val === undefined) return {{ $undefined: true }};
        \\  if (typeof val === 'number') {{
        \\    if (Number.isNaN(val)) return {{ $num: 'NaN' }};
        \\    if (val === Infinity) return {{ $num: 'Infinity' }};
        \\    if (val === -Infinity) return {{ $num: '-Infinity' }};
        \\    if (Object.is(val, -0)) return {{ $num: '-0' }};
        \\    return val;
        \\  }}
        \\  if (Array.isArray(val)) return val.map(encodeLossless);
        \\  if (val && typeof val === 'object') {{
        \\    const out = {{}};
        \\    for (const k of Object.keys(val)) out[k] = encodeLossless(val[k]);
        \\    return out;
        \\  }}
        \\  return val;
        \\}}
        \\
        \\function decodeLossless(val) {{
        \\  if (val && typeof val === 'object' && !Array.isArray(val)) {{
        \\    const keys = Object.keys(val);
        \\    if (keys.length === 1) {{
        \\      if (val.$undefined === true) return undefined;
        \\      if (typeof val.$num === 'string') {{
        \\        if (val.$num === 'NaN') return NaN;
        \\        if (val.$num === 'Infinity') return Infinity;
        \\        if (val.$num === '-Infinity') return -Infinity;
        \\        if (val.$num === '-0') return -0;
        \\      }}
        \\      if (Array.isArray(val.$utf16)) return String.fromCharCode(...val.$utf16);
        \\    }}
        \\    const out = {{}};
        \\    for (const k of keys) out[k] = decodeLossless(val[k]);
        \\    return out;
        \\  }}
        \\  if (Array.isArray(val)) return val.map(decodeLossless);
        \\  return val;
        \\}}
        \\
        \\function makeError(typeName, message) {{
        \\  const map = {{ TypeError, RangeError, SyntaxError, URIError, ReferenceError, Error }};
        \\  const Ctor = map[typeName] || Error;
        \\  const err = new Ctor(message || '');
        \\  err.name = typeName || 'Error';
        \\  return err;
        \\}}
        \\
        \\function callZig(fnName, args) {{
        \\  const inst = getInstance();
        \\  const exp = inst.exports;
        \\  const enc = new TextEncoder();
        \\  const dec = new TextDecoder();
        \\  const fnBytes = enc.encode(fnName);
        \\  const argsBytes = enc.encode(JSON.stringify(args.map(encodeLossless)));
        \\  const fnPtr = exp.zig_anything_alloc(fnBytes.length);
        \\  const argsPtr = exp.zig_anything_alloc(argsBytes.length);
        \\  const outLenPtr = exp.zig_anything_alloc(4);
        \\  try {{
        \\    new Uint8Array(exp.memory.buffer, fnPtr, fnBytes.length).set(fnBytes);
        \\    new Uint8Array(exp.memory.buffer, argsPtr, argsBytes.length).set(argsBytes);
        \\    const outPtr = exp.zig_anything_call(fnPtr, fnBytes.length, argsPtr, argsBytes.length, outLenPtr);
        \\    const outLen = new DataView(exp.memory.buffer).getUint32(outLenPtr, true);
        \\    const outBytes = new Uint8Array(exp.memory.buffer, outPtr, outLen);
        \\    const payload = JSON.parse(dec.decode(outBytes));
        \\    exp.zig_anything_free(outPtr, outLen);
        \\    if (payload.stdout) process.stdout.write(payload.stdout);
        \\    if (payload.err) throw makeError(payload.err.type, payload.err.message);
        \\    return decodeLossless(payload.ok);
        \\  }} finally {{
        \\    exp.zig_anything_free(fnPtr, fnBytes.length);
        \\    exp.zig_anything_free(argsPtr, argsBytes.length);
        \\    exp.zig_anything_free(outLenPtr, 4);
        \\  }}
        \\}}
        \\
    , .{spec.lib_ident});

    for (spec.exports) |ex| {
        if (ex.keep_reason != null) continue;
        try aw.writer.print("function {s}(...args) {{ return callZig('{s}', args); }}\n", .{ ex.name, ex.name });
    }

    // Batch helper classes if configured (`fn:param`)
    for (spec.batches) |b| {
        var it = std.mem.splitScalar(u8, b, ':');
        const fn_name = it.next() orelse continue;
        const cap_first = std.ascii.toUpper(fn_name[0]);
        try aw.writer.print(
            \\class {c}{s}Batch {{
            \\  constructor(items) {{ this.items = Array.from(items); }}
            \\  run(...rest) {{ return this.items.map((item) => {s}(item, ...rest)); }}
            \\  rank(...args) {{
            \\    const minScore = args.length > 0 ? args[args.length - 1] : 0;
            \\    const rest = args.slice(0, -1);
            \\    const scored = [];
            \\    for (let i = 0; i < this.items.length; i++) {{
            \\      const s = {s}(...rest, this.items[i]);
            \\      if (s >= minScore) scored.push([i, s]);
            \\    }}
            \\    scored.sort((a, b) => (b[1] - a[1]) || (a[0] - b[0]));
            \\    return Uint32Array.from(scored, (p) => p[0]);
            \\  }}
            \\}}
            \\
        , .{ cap_first, fn_name[1..], fn_name, fn_name });
    }

    try aw.writer.writeAll("module.exports = { ");
    var first = true;
    for (spec.exports) |ex| {
        if (ex.keep_reason != null) continue;
        if (!first) try aw.writer.writeAll(", ");
        first = false;
        try aw.writer.writeAll(ex.name);
    }
    for (spec.batches) |b| {
        var it = std.mem.splitScalar(u8, b, ':');
        const fn_name = it.next() orelse continue;
        const cap_first = std.ascii.toUpper(fn_name[0]);
        if (!first) try aw.writer.writeAll(", ");
        first = false;
        try aw.writer.print("{c}{s}Batch", .{ cap_first, fn_name[1..] });
    }
    try aw.writer.writeAll(" };\n");
    return aw.toOwnedSlice();
}

pub fn generatePythonWrapper(gpa: std.mem.Allocator, spec: CodegenSpec) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    try aw.writer.print(
        \\"""Generated zig-anything Python ctypes bridge for {s}."""
        \\import ctypes
        \\import json
        \\import math
        \\import os
        \\import sys
        \\
        \\_PKG_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
        \\_CANDIDATES = [
        \\    os.path.join(_PKG_ROOT, "zig-out", "bin", "{s}.dll"),
        \\    os.path.join(_PKG_ROOT, "zig-out", "lib", "lib{s}.so"),
        \\    os.path.join(_PKG_ROOT, "zig-out", "lib", "lib{s}.dylib"),
        \\    os.path.join(_PKG_ROOT, "zig-out", "lib", "{s}.dll"),
        \\]
        \\_LIB = None
        \\
        \\def _load_lib():
        \\    global _LIB
        \\    if _LIB is not None:
        \\        return _LIB
        \\    for p in _CANDIDATES:
        \\        if os.path.exists(p):
        \\            lib = ctypes.CDLL(p)
        \\            lib.zig_anything_call.argtypes = [ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t]
        \\            lib.zig_anything_call.restype = ctypes.c_size_t
        \\            lib.zig_anything_free.argtypes = [ctypes.c_size_t, ctypes.c_size_t]
        \\            lib.zig_anything_free.restype = None
        \\            _LIB = lib
        \\            return lib
        \\    raise RuntimeError("zig-anything: missing shared library under zig-out (run `zig-anything build`)")
        \\
        \\def _encode(v):
        \\    if isinstance(v, float):
        \\        if math.isnan(v):
        \\            return {{"$num": "NaN"}}
        \\        if math.isinf(v):
        \\            return {{"$num": "Infinity" if v > 0 else "-Infinity"}}
        \\        if v == 0.0 and math.copysign(1.0, v) < 0:
        \\            return {{"$num": "-0"}}
        \\        return v
        \\    if isinstance(v, (list, tuple)):
        \\        return [_encode(x) for x in v]
        \\    if isinstance(v, dict):
        \\        return {{str(k): _encode(val) for k, val in v.items()}}
        \\    return v
        \\
        \\def _decode(v):
        \\    if isinstance(v, dict):
        \\        if len(v) == 1 and "$num" in v:
        \\            s = v["$num"]
        \\            if s == "NaN": return float("nan")
        \\            if s == "Infinity": return float("inf")
        \\            if s == "-Infinity": return float("-inf")
        \\            if s == "-0": return -0.0
        \\        return {{k: _decode(val) for k, val in v.items()}}
        \\    if isinstance(v, list):
        \\        return [_decode(x) for x in v]
        \\    return v
        \\
        \\_ERRORS = {{
        \\    "ValueError": ValueError,
        \\    "TypeError": TypeError,
        \\    "ZeroDivisionError": ZeroDivisionError,
        \\    "KeyError": KeyError,
        \\    "IndexError": IndexError,
        \\    "RangeError": OverflowError,
        \\    "RuntimeError": RuntimeError,
        \\}}
        \\
        \\def _call_zig(fn_name, *args):
        \\    lib = _load_lib()
        \\    fn_b = fn_name.encode("utf-8")
        \\    args_b = json.dumps([_encode(a) for a in args]).encode("utf-8")
        \\    fn_buf = ctypes.create_string_buffer(fn_b)
        \\    args_buf = ctypes.create_string_buffer(args_b)
        \\    out_len = ctypes.c_size_t(0)
        \\    out_ptr = lib.zig_anything_call(
        \\        ctypes.addressof(fn_buf), len(fn_b),
        \\        ctypes.addressof(args_buf), len(args_b),
        \\        ctypes.addressof(out_len),
        \\    )
        \\    raw = ctypes.string_at(out_ptr, out_len.value)
        \\    lib.zig_anything_free(out_ptr, out_len.value)
        \\    payload = json.loads(raw.decode("utf-8"))
        \\    if "stdout" in payload and payload["stdout"]:
        \\        sys.stdout.write(payload["stdout"])
        \\    if "err" in payload:
        \\        e = payload["err"]
        \\        cls = _ERRORS.get(e.get("type", "RuntimeError"), RuntimeError)
        \\        raise cls(e.get("message", ""))
        \\    return _decode(payload.get("ok"))
        \\
    , .{ spec.unit_id, spec.lib_ident, spec.lib_ident, spec.lib_ident, spec.lib_ident });

    for (spec.exports) |ex| {
        if (ex.keep_reason != null) continue;
        try aw.writer.print("def {s}(*args):\n    return _call_zig(\"{s}\", *args)\n\n", .{ ex.name, ex.name });
    }
    return aw.toOwnedSlice();
}

pub fn generateCHeader(gpa: std.mem.Allocator, spec: CodegenSpec) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    try aw.writer.print(
        \\#ifndef ZIG_ANYTHING_{s}_H
        \\#define ZIG_ANYTHING_{s}_H
        \\#include <stddef.h>
        \\#ifdef __cplusplus
        \\extern "C" {{
        \\#endif
        \\
        \\size_t zig_anything_call(size_t fn_ptr, size_t fn_len, size_t args_ptr, size_t args_len, size_t out_len_ptr);
        \\void zig_anything_free(size_t ptr, size_t len);
        \\
    , .{ spec.lib_ident, spec.lib_ident });

    for (spec.exports) |ex| {
        if (ex.keep_reason != null) continue;
        const c_ret: []const u8 = switch (ex.return_type) {
            .int => "long long",
            .float => "double",
            .bool_t => "bool",
            else => continue,
        };
        try aw.writer.print("{s} {s}(", .{ c_ret, ex.name });
        for (ex.params, 0..) |p, pi| {
            if (pi > 0) try aw.writer.writeAll(", ");
            const pt: []const u8 = switch (p.ty) {
                .int => "long long",
                .float => "double",
                .bool_t => "bool",
                else => "double",
            };
            try aw.writer.print("{s} {s}", .{ pt, p.name });
        }
        try aw.writer.writeAll(");\n");
    }

    try aw.writer.writeAll("#ifdef __cplusplus\n}\n#endif\n#endif\n");
    return aw.toOwnedSlice();
}

pub fn generateSecondaryWrapper(gpa: std.mem.Allocator, spec: CodegenSpec) !?struct {
    rel_path: []u8,
    content: []u8,
} {
    const content = switch (spec.lang) {
        .go => try std.fmt.allocPrint(gpa,
            \\package {s}
            \\/*
            \\#include "../../include/{s}.h"
            \\*/
            \\import "C"
            \\// Generated cgo bridge placeholder for {s}.
            \\
        , .{ spec.lib_ident, spec.lib_ident, spec.unit_id }),
        .ruby => try std.fmt.allocPrint(gpa,
            \\# Generated zig-anything Ruby FFI wrapper for {s}
            \\require 'fiddle'
            \\require 'json'
            \\
        , .{spec.unit_id}),
        .java, .kotlin => try std.fmt.allocPrint(gpa,
            \\// Generated zig-anything JVM wrapper for {s}
            \\public final class {s}Zig {{
            \\    private {s}Zig() {{}}
            \\}}
            \\
        , .{ spec.unit_id, spec.lib_ident, spec.lib_ident }),
        .php => try std.fmt.allocPrint(gpa,
            \\<?php
            \\// Generated zig-anything PHP FFI wrapper for {s}
            \\
        , .{spec.unit_id}),
        .csharp => try std.fmt.allocPrint(gpa,
            \\// Generated zig-anything C# P/Invoke wrapper for {s}
            \\namespace ZigAnything {{
            \\    public static class {s} {{}}
            \\}}
            \\
        , .{ spec.unit_id, spec.lib_ident }),
        .powershell => try std.fmt.allocPrint(gpa,
            \\# Generated zig-anything PowerShell P/Invoke wrapper for {s}
            \\
        , .{spec.unit_id}),
        .swift => try std.fmt.allocPrint(gpa,
            \\// Generated zig-anything Swift C-ABI wrapper for {s}
            \\import Foundation
            \\
        , .{spec.unit_id}),
        else => return null,
    };

    const rel_path = switch (spec.lang) {
        .go => try std.fmt.allocPrint(gpa, "go/{s}/{s}.go", .{ spec.lib_ident, spec.lib_ident }),
        .ruby => try std.fmt.allocPrint(gpa, "ruby/{s}.rb", .{spec.lib_ident}),
        .java, .kotlin => try std.fmt.allocPrint(gpa, "java/{s}Zig.java", .{spec.lib_ident}),
        .php => try std.fmt.allocPrint(gpa, "php/{s}.php", .{spec.lib_ident}),
        .csharp => try std.fmt.allocPrint(gpa, "cs/{s}.cs", .{spec.lib_ident}),
        .powershell => try std.fmt.allocPrint(gpa, "ps/{s}.ps1", .{spec.lib_ident}),
        .swift => try std.fmt.allocPrint(gpa, "swift/{s}.swift", .{spec.lib_ident}),
        else => unreachable,
    };
    return .{ .rel_path = rel_path, .content = content };
}
