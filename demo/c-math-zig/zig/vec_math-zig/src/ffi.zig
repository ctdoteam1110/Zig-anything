//! Generated bridge dispatcher for `vec_math.c` — do not edit by hand; run `zig-anything refresh`.
const std = @import("std");
const port = @import("port");

fn ffiAllocImpl() std.mem.Allocator {
    return std.heap.page_allocator;
}

export fn zig_anything_alloc(len: usize) callconv(.c) usize {
    if (len == 0) return 0;
    const buf = ffiAllocImpl().alloc(u8, len) catch return 0;
    return @intFromPtr(buf.ptr);
}

export fn zig_anything_free(ptr: usize, len: usize) callconv(.c) void {
    if (ptr == 0 or len == 0) return;
    const slice: [*]u8 = @ptrFromInt(ptr);
    ffiAllocImpl().free(slice[0..len]);
}

fn writeJsonString(w: *std.Io.Writer, s: []const u8) !void {
    try std.json.Stringify.value(s, .{}, w);
}

fn writeJsonFloat(w: *std.Io.Writer, v: f64) !void {
    if (std.math.isNan(v)) {
        try w.writeAll("{\"$num\":\"NaN\"}");
    } else if (std.math.isPositiveInf(v)) {
        try w.writeAll("{\"$num\":\"Infinity\"}");
    } else if (std.math.isNegativeInf(v)) {
        try w.writeAll("{\"$num\":\"-Infinity\"}");
    } else if (v == 0.0 and (@as(u64, @bitCast(v)) >> 63) == 1) {
        try w.writeAll("{\"$num\":\"-0\"}");
    } else {
        try std.json.Stringify.value(v, .{}, w);
    }
}

fn decodeNumber(val: std.json.Value) !f64 {
    return switch (val) {
        .integer => |i| @floatFromInt(i),
        .float => |f| f,
        .number_string => |s| try std.fmt.parseFloat(f64, s),
        .object => |obj| blk: {
            if (obj.get("$num")) |nv| {
                if (nv == .string) {
                    if (std.mem.eql(u8, nv.string, "NaN")) break :blk std.math.nan(f64);
                    if (std.mem.eql(u8, nv.string, "Infinity")) break :blk std.math.inf(f64);
                    if (std.mem.eql(u8, nv.string, "-Infinity")) break :blk -std.math.inf(f64);
                    if (std.mem.eql(u8, nv.string, "-0")) break :blk -0.0;
                }
            }
            return error.InvalidType;
        },
        else => error.InvalidType,
    };
}

fn decodeInt(val: std.json.Value) !i64 {
    return switch (val) {
        .integer => |i| i,
        .float => |f| @intFromFloat(f),
        .number_string => |s| try std.fmt.parseInt(i64, s, 10),
        else => error.InvalidType,
    };
}

fn decodeBool(val: std.json.Value) !bool {
    return switch (val) {
        .bool => |b| b,
        else => error.InvalidType,
    };
}

fn decodeString(val: std.json.Value) ![]const u8 {
    return switch (val) {
        .string => |s| s,
        else => error.InvalidType,
    };
}

fn decodeStringList(alloc: std.mem.Allocator, val: std.json.Value) ![]const []const u8 {
    if (val != .array) return error.InvalidType;
    const out = try alloc.alloc([]const u8, val.array.items.len);
    for (val.array.items, 0..) |item, i| out[i] = try decodeString(item);
    return out;
}

fn decodeFloatList(alloc: std.mem.Allocator, val: std.json.Value) ![]const f64 {
    if (val != .array) return error.InvalidType;
    const out = try alloc.alloc(f64, val.array.items.len);
    for (val.array.items, 0..) |item, i| out[i] = try decodeNumber(item);
    return out;
}

fn decodeIntList(alloc: std.mem.Allocator, val: std.json.Value) ![]const i64 {
    if (val != .array) return error.InvalidType;
    const out = try alloc.alloc(i64, val.array.items.len);
    for (val.array.items, 0..) |item, i| out[i] = try decodeInt(item);
    return out;
}

fn formatErrorJson(alloc: std.mem.Allocator, err_name: []const u8) ![]u8 {
    var type_name: []const u8 = "Error";
    const msg: []const u8 = err_name;
    if (std.mem.eql(u8, err_name, "InvalidType") or std.mem.eql(u8, err_name, "TypeError")) {
        type_name = "TypeError";
    } else if (std.mem.eql(u8, err_name, "RangeError") or std.mem.eql(u8, err_name, "Overflow") or std.mem.eql(u8, err_name, "OutOfRange")) {
        type_name = "RangeError";
    } else if (std.mem.eql(u8, err_name, "ValueError") or std.mem.eql(u8, err_name, "InvalidCharacter") or std.mem.eql(u8, err_name, "InvalidInput")) {
        type_name = "ValueError";
    } else if (std.mem.eql(u8, err_name, "ZeroDivisionError") or std.mem.eql(u8, err_name, "DivisionByZero")) {
        type_name = "ZeroDivisionError";
    }
    var aw: std.Io.Writer.Allocating = .init(alloc);
    defer aw.deinit();
    try aw.writer.writeAll("{\"err\":{\"type\":");
    try writeJsonString(&aw.writer, type_name);
    try aw.writer.writeAll(",\"message\":");
    try writeJsonString(&aw.writer, msg);
    try aw.writer.writeAll("}}");
    return alloc.dupe(u8, aw.written());
}

fn dispatch(arena: std.mem.Allocator, fn_name: []const u8, args_json: []const u8) ![]u8 {
    const parsed = std.json.parseFromSlice(std.json.Value, arena, args_json, .{}) catch {
        return formatErrorJson(arena, "SyntaxError");
    };
    const args = if (parsed.value == .array) parsed.value.array.items else &[_]std.json.Value{};
    if (std.mem.eql(u8, fn_name, "clamp_double")) {
        if (args.len < 3) return formatErrorJson(arena, "TypeError");
        const arg_0 = decodeNumber(args[0]) catch return formatErrorJson(arena, "TypeError");
        const arg_1 = decodeNumber(args[1]) catch return formatErrorJson(arena, "TypeError");
        const arg_2 = decodeNumber(args[2]) catch return formatErrorJson(arena, "TypeError");
        const res = port.clamp_double(arena, arg_0, arg_1, arg_2) catch |err| return formatErrorJson(arena, @errorName(err));
        var aw: std.Io.Writer.Allocating = .init(arena);
        try aw.writer.writeAll("{\"ok\":");
        try writeJsonFloat(&aw.writer, res);
        try aw.writer.writeByte('}');
        return arena.dupe(u8, aw.written());
    }
    if (std.mem.eql(u8, fn_name, "lerp_double")) {
        if (args.len < 3) return formatErrorJson(arena, "TypeError");
        const arg_0 = decodeNumber(args[0]) catch return formatErrorJson(arena, "TypeError");
        const arg_1 = decodeNumber(args[1]) catch return formatErrorJson(arena, "TypeError");
        const arg_2 = decodeNumber(args[2]) catch return formatErrorJson(arena, "TypeError");
        const res = port.lerp_double(arena, arg_0, arg_1, arg_2) catch |err| return formatErrorJson(arena, @errorName(err));
        var aw: std.Io.Writer.Allocating = .init(arena);
        try aw.writer.writeAll("{\"ok\":");
        try writeJsonFloat(&aw.writer, res);
        try aw.writer.writeByte('}');
        return arena.dupe(u8, aw.written());
    }
    return formatErrorJson(arena, "ReferenceError");
}

export fn zig_anything_call(
    fn_ptr: usize,
    fn_len: usize,
    args_ptr: usize,
    args_len: usize,
    out_len_ptr: usize,
) callconv(.c) usize {
    const base_alloc = ffiAllocImpl();
    var arena_state = std.heap.ArenaAllocator.init(base_alloc);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const fn_name: []const u8 = if (fn_ptr != 0 and fn_len > 0) @as([*]const u8, @ptrFromInt(fn_ptr))[0..fn_len] else "";
    const args_json: []const u8 = if (args_ptr != 0 and args_len > 0) @as([*]const u8, @ptrFromInt(args_ptr))[0..args_len] else "[]";

    const payload = dispatch(arena, fn_name, args_json) catch "{\"err\":{\"type\":\"Error\",\"message\":\"oom\"}}";
    const out_buf = base_alloc.alloc(u8, payload.len) catch return 0;
    @memcpy(out_buf, payload);
    if (out_len_ptr != 0) {
        const len_ptr: *usize = @ptrFromInt(out_len_ptr);
        len_ptr.* = out_buf.len;
    }
    return @intFromPtr(out_buf.ptr);
}

export fn clamp_double(x: f64, lo: f64, hi: f64) callconv(.c) f64 {
    return port.clamp_double(std.heap.page_allocator, x, lo, hi) catch 0;
}

export fn lerp_double(a: f64, b: f64, t: f64) callconv(.c) f64 {
    return port.lerp_double(std.heap.page_allocator, a, b, t) catch 0;
}
