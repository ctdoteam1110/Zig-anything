const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");

pub const SplitMix64 = struct {
    state: u64,

    pub fn init(seed: u64) SplitMix64 {
        return .{ .state = if (seed == 0) 0x9e3779b97f4a7c15 else seed };
    }

    pub fn next(self: *SplitMix64) u64 {
        self.state +%= 0x9e3779b97f4a7c15;
        var z = self.state;
        z = (z ^ (z >> 30)) *% 0xbf58476d1ce4e5b9;
        z = (z ^ (z >> 27)) *% 0x94d049bb133111eb;
        return z ^ (z >> 31);
    }

    pub fn nextRange(self: *SplitMix64, upper: usize) usize {
        if (upper == 0) return 0;
        return @intCast(self.next() % upper);
    }
};

pub const STRING_TRAPS = [_][]const u8{
    "",
    " ",
    "   \t\n  ",
    "hello",
    "İstanbul",
    "straße",
    "SS",
    "K",
    "a\u{200d}b",
    "café",
    "🎉🚀✨",
    "0",
    "-1",
    "__proto__",
    "constructor",
    "{\"a\":1}",
    "   foo   bar   ",
    "long_ascii_string_with_numbers_1234567890_and_symbols_!@#",
};

pub const FLOAT_TRAPS = [_][]const u8{
    "0",
    "{\"$num\":\"-0\"}",
    "1",
    "-1",
    "0.5",
    "-0.5",
    "3.141592653589793",
    "1e-12",
    "1e21",
    "{\"$num\":\"NaN\"}",
    "{\"$num\":\"Infinity\"}",
    "{\"$num\":\"-Infinity\"}",
};

pub const INT_TRAPS = [_]i64{
    0,
    1,
    -1,
    2,
    -2,
    42,
    -42,
    255,
    256,
    65535,
    2147483647,
    -2147483648,
};

pub const GeneratedCall = struct {
    fn_name: []const u8,
    args_json: []const u8,
};

fn randomString(arena: std.mem.Allocator, rng: *SplitMix64) ![]u8 {
    if (rng.nextRange(4) == 0) {
        return arena.dupe(u8, STRING_TRAPS[rng.nextRange(STRING_TRAPS.len)]);
    }
    const len = rng.nextRange(24);
    const out = try arena.alloc(u8, len);
    const alphabet = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-./:";
    for (out) |*c| c.* = alphabet[rng.nextRange(alphabet.len)];
    return out;
}

fn writeRandomArg(arena: std.mem.Allocator, w: *std.Io.Writer, ptype: []const u8, rng: *SplitMix64) !void {
    if (std.mem.eql(u8, ptype, "string")) {
        const s = try randomString(arena, rng);
        try std.json.Stringify.value(s, .{}, w);
    } else if (std.mem.eql(u8, ptype, "int")) {
        if (rng.nextRange(3) == 0) {
            try w.print("{d}", .{INT_TRAPS[rng.nextRange(INT_TRAPS.len)]});
        } else {
            const v: i64 = @as(i64, @intCast(rng.next() % 20000)) - 10000;
            try w.print("{d}", .{v});
        }
    } else if (std.mem.eql(u8, ptype, "float")) {
        if (rng.nextRange(4) == 0) {
            try w.writeAll(FLOAT_TRAPS[rng.nextRange(FLOAT_TRAPS.len)]);
        } else {
            const raw: i64 = @as(i64, @intCast(rng.next() % 200000)) - 100000;
            const val: f64 = @as(f64, @floatFromInt(raw)) / 1000.0;
            try w.print("{d:.6}", .{val});
        }
    } else if (std.mem.eql(u8, ptype, "bool_t")) {
        try w.writeAll(if ((rng.next() & 1) == 0) "false" else "true");
    } else if (std.mem.eql(u8, ptype, "string_list")) {
        const n = rng.nextRange(6);
        try w.writeByte('[');
        for (0..n) |i| {
            if (i > 0) try w.writeByte(',');
            const s = try randomString(arena, rng);
            try std.json.Stringify.value(s, .{}, w);
        }
        try w.writeByte(']');
    } else if (std.mem.eql(u8, ptype, "float_list")) {
        const n = rng.nextRange(6);
        try w.writeByte('[');
        for (0..n) |i| {
            if (i > 0) try w.writeByte(',');
            try writeRandomArg(arena, w, "float", rng);
        }
        try w.writeByte(']');
    } else if (std.mem.eql(u8, ptype, "int_list")) {
        const n = rng.nextRange(6);
        try w.writeByte('[');
        for (0..n) |i| {
            if (i > 0) try w.writeByte(',');
            try writeRandomArg(arena, w, "int", rng);
        }
        try w.writeByte(']');
    } else {
        // json_value: pick randomly among string, float, int, bool
        switch (rng.nextRange(4)) {
            0 => try writeRandomArg(arena, w, "string", rng),
            1 => try writeRandomArg(arena, w, "int", rng),
            2 => try writeRandomArg(arena, w, "float", rng),
            else => try writeRandomArg(arena, w, "bool_t", rng),
        }
    }
}

pub fn generateInputsForManifest(
    arena: std.mem.Allocator,
    m: bridge.Manifest,
    count_per_fn: usize,
    seed: u64,
    include_traps: bool,
) ![]GeneratedCall {
    var rng = SplitMix64.init(seed);
    var calls: std.ArrayList(GeneratedCall) = .empty;
    var seen = std.StringHashMapUnmanaged(void).empty;

    for (m.exports) |ex| {
        // 1. Systematic edge traps
        if (include_traps and ex.param_types.len > 0) {
            if (ex.param_types.len == 1 and std.mem.eql(u8, ex.param_types[0], "string")) {
                for (STRING_TRAPS) |trap| {
                    var aw: std.Io.Writer.Allocating = .init(arena);
                    try aw.writer.writeByte('[');
                    try std.json.Stringify.value(trap, .{}, &aw.writer);
                    try aw.writer.writeByte(']');
                    const key = try std.fmt.allocPrint(arena, "{s}:{s}", .{ ex.name, aw.written() });
                    if (!seen.contains(key)) {
                        try seen.put(arena, key, {});
                        try calls.append(arena, .{ .fn_name = ex.name, .args_json = try aw.toOwnedSlice() });
                    }
                }
            }
        }

        // 2. Random seed-reproducible inputs
        var n: usize = 0;
        var attempts: usize = 0;
        while (n < count_per_fn and attempts < count_per_fn * 4) : (attempts += 1) {
            var aw: std.Io.Writer.Allocating = .init(arena);
            try aw.writer.writeByte('[');
            for (ex.param_types, 0..) |pt, pi| {
                if (pi > 0) try aw.writer.writeByte(',');
                try writeRandomArg(arena, &aw.writer, pt, &rng);
            }
            try aw.writer.writeByte(']');
            const args_slice = try aw.toOwnedSlice();
            const key = try std.fmt.allocPrint(arena, "{s}:{s}", .{ ex.name, args_slice });
            if (!seen.contains(key)) {
                try seen.put(arena, key, {});
                try calls.append(arena, .{ .fn_name = ex.name, .args_json = args_slice });
                n += 1;
            }
        }
    }
    return calls.toOwnedSlice(arena);
}

pub fn runGeneratorCommand(
    arena: std.mem.Allocator,
    io: std.Io,
    pkg_dir: []const u8,
    cmd_str: []const u8,
    seed: u64,
    cases_count: usize,
) ![]GeneratedCall {
    var env = try fs_util.createInheritedEnv(arena);
    const seed_s = try std.fmt.allocPrint(arena, "{d}", .{seed});
    const cases_s = try std.fmt.allocPrint(arena, "{d}", .{cases_count});
    try env.put("ZIG_ANYTHING_SEED", seed_s);
    try env.put("ZIG_ANYTHING_CASES", cases_s);

    const shell_cmd: []const []const u8 = if (@import("builtin").os.tag == .windows)
        &.{ "cmd.exe", "/C", cmd_str }
    else
        &.{ "sh", "-c", cmd_str };

    var res = try fs_util.runProcess(arena, io, shell_cmd, pkg_dir, &env);
    defer res.deinit(arena);
    if (!res.ok()) return error.GeneratorFailed;

    var calls: std.ArrayList(GeneratedCall) = .empty;
    var it = fs_util.splitLinesIter(res.stdout);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const parsed = std.json.parseFromSlice(std.json.Value, arena, line, .{}) catch return error.InvalidGeneratorOutput;
        if (parsed.value != .object) return error.InvalidGeneratorOutput;
        const fn_v = parsed.value.object.get("fn") orelse return error.InvalidGeneratorOutput;
        const args_v = parsed.value.object.get("args") orelse return error.InvalidGeneratorOutput;
        if (fn_v != .string or args_v != .array) return error.InvalidGeneratorOutput;
        var aw: std.Io.Writer.Allocating = .init(arena);
        try std.json.Stringify.value(args_v, .{ .whitespace = .minified }, &aw.writer);
        try calls.append(arena, .{
            .fn_name = fn_v.string,
            .args_json = try aw.toOwnedSlice(),
        });
    }
    return calls.toOwnedSlice(arena);
}

test "generateInputsForManifest produces deterministic cases across identical seeds" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const m = bridge.Manifest{
        .root = "../..",
        .unit = "math.ts",
        .name = "math-zig",
        .lang = "ts",
        .kind = "wasm",
        .files = &.{"math.ts"},
        .exports = &.{.{ .name = "add", .params = 2, .param_types = &.{ "float", "float" }, .return_type = "float" }},
    };

    const a = try generateInputsForManifest(arena, m, 10, 42, true);
    const b = try generateInputsForManifest(arena, m, 10, 42, true);
    try std.testing.expectEqual(a.len, b.len);
    for (a, b) |ca, cb| {
        try std.testing.expectEqualStrings(ca.args_json, cb.args_json);
    }
}
