const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const CompareOptions = struct {
    float_tolerance: f64 = 0.0,
    ignore_key_order: bool = false,
};

pub const DiffLocation = struct {
    path: []u8,
    kind: []const u8,
    expected_preview: []u8,
    actual_preview: []u8,

    pub fn deinit(self: *DiffLocation, gpa: std.mem.Allocator) void {
        gpa.free(self.path);
        gpa.free(self.expected_preview);
        gpa.free(self.actual_preview);
    }
};

pub fn formatValuePreview(gpa: std.mem.Allocator, val: std.json.Value) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    try std.json.Stringify.value(val, .{ .whitespace = .minified }, &aw.writer);
    const s = aw.written();
    if (s.len <= 120) return gpa.dupe(u8, s);
    return std.fmt.allocPrint(gpa, "{s}...({d} bytes)", .{ s[0..100], s.len });
}

pub fn markerKind(obj: std.json.ObjectMap) ?[]const u8 {
    if (obj.count() != 1) return null;
    if (obj.get("$undefined")) |_| return "undefined";
    if (obj.get("$num")) |v| {
        if (v == .string) return v.string;
    }
    if (obj.get("$utf16")) |_| return "utf16";
    if (obj.get("$bytes")) |_| return "bytes";
    return null;
}

fn floatsEqual(a: f64, b: f64, tol: f64) bool {
    if (std.math.isNan(a) and std.math.isNan(b)) return true;
    if (std.math.isNan(a) or std.math.isNan(b)) return false;
    if (a == b) {
        // Distinguish -0.0 and +0.0 strictly when tolerance == 0
        if (tol == 0.0) {
            return @as(u64, @bitCast(a)) == @as(u64, @bitCast(b));
        }
        return true;
    }
    if (tol <= 0.0) return false;
    if (std.math.isInf(a) or std.math.isInf(b)) return a == b;
    const diff = @abs(a - b);
    const scale = @max(1.0, @max(@abs(a), @abs(b)));
    return diff <= tol * scale;
}

fn numberAsFloat(v: std.json.Value) ?f64 {
    return switch (v) {
        .integer => |i| @floatFromInt(i),
        .float => |f| f,
        .number_string => |s| std.fmt.parseFloat(f64, s) catch null,
        else => null,
    };
}

fn isIntValue(v: std.json.Value) ?i128 {
    return switch (v) {
        .integer => |i| @as(i128, i),
        .number_string => |s| std.fmt.parseInt(i128, s, 10) catch null,
        .float => |f| blk: {
            if (!std.math.isFinite(f)) break :blk null;
            if (@floor(f) == f and f >= -9007199254740992.0 and f <= 9007199254740992.0) {
                break :blk @as(i128, @intFromFloat(f));
            }
            break :blk null;
        },
        else => null,
    };
}

pub fn jsonEqual(
    gpa: std.mem.Allocator,
    expected: std.json.Value,
    actual: std.json.Value,
    opts: CompareOptions,
    path: []const u8,
) !?DiffLocation {
    if (expected == .object and actual == .object) {
        const em = markerKind(expected.object);
        const am = markerKind(actual.object);
        if (em != null or am != null) {
            if (em != null and am != null and std.mem.eql(u8, em.?, am.?)) {
                if (std.mem.eql(u8, em.?, "utf16") or std.mem.eql(u8, em.?, "bytes")) {
                    const es = try formatValuePreview(gpa, expected);
                    defer gpa.free(es);
                    const as = try formatValuePreview(gpa, actual);
                    defer gpa.free(as);
                    if (std.mem.eql(u8, es, as)) return null;
                } else {
                    return null;
                }
            }
            return .{
                .path = try gpa.dupe(u8, path),
                .kind = "marker-mismatch",
                .expected_preview = try formatValuePreview(gpa, expected),
                .actual_preview = try formatValuePreview(gpa, actual),
            };
        }
    }

    // Numeric comparison (supports int vs float lossless check + tolerance)
    if ((expected == .integer or expected == .float or expected == .number_string) and
        (actual == .integer or actual == .float or actual == .number_string))
    {
        if (isIntValue(expected)) |ei| {
            if (isIntValue(actual)) |ai| {
                if (ei == ai) return null;
                // Integer values must match exactly unless tolerance explicitly requested?
                // rust-anything: "Integers, strings and the same value written differently (3 and 3.0) still must match exactly."
                return .{
                    .path = try gpa.dupe(u8, path),
                    .kind = "number-mismatch",
                    .expected_preview = try formatValuePreview(gpa, expected),
                    .actual_preview = try formatValuePreview(gpa, actual),
                };
            }
        }
        const ef = numberAsFloat(expected) orelse return .{
            .path = try gpa.dupe(u8, path),
            .kind = "number-parse-mismatch",
            .expected_preview = try formatValuePreview(gpa, expected),
            .actual_preview = try formatValuePreview(gpa, actual),
        };
        const af = numberAsFloat(actual) orelse return .{
            .path = try gpa.dupe(u8, path),
            .kind = "number-parse-mismatch",
            .expected_preview = try formatValuePreview(gpa, expected),
            .actual_preview = try formatValuePreview(gpa, actual),
        };
        if (floatsEqual(ef, af, opts.float_tolerance)) return null;
        return .{
            .path = try gpa.dupe(u8, path),
            .kind = "float-mismatch",
            .expected_preview = try formatValuePreview(gpa, expected),
            .actual_preview = try formatValuePreview(gpa, actual),
        };
    }

    if (@as(std.meta.Tag(std.json.Value), expected) != @as(std.meta.Tag(std.json.Value), actual)) {
        return .{
            .path = try gpa.dupe(u8, path),
            .kind = "type-mismatch",
            .expected_preview = try formatValuePreview(gpa, expected),
            .actual_preview = try formatValuePreview(gpa, actual),
        };
    }

    switch (expected) {
        .null => return null,
        .bool => |eb| {
            if (eb == actual.bool) return null;
            return .{
                .path = try gpa.dupe(u8, path),
                .kind = "bool-mismatch",
                .expected_preview = try formatValuePreview(gpa, expected),
                .actual_preview = try formatValuePreview(gpa, actual),
            };
        },
        .string => |es| {
            const as = actual.string;
            if (std.mem.eql(u8, es, as)) return null;
            var diff_idx: usize = 0;
            const min_len = @min(es.len, as.len);
            while (diff_idx < min_len and es[diff_idx] == as[diff_idx]) : (diff_idx += 1) {}
            const p = try std.fmt.allocPrint(gpa, "{s}[byte:{d}]", .{ path, diff_idx });
            return .{
                .path = p,
                .kind = "string-mismatch",
                .expected_preview = try formatValuePreview(gpa, expected),
                .actual_preview = try formatValuePreview(gpa, actual),
            };
        },
        .array => |ea| {
            const aa = actual.array;
            if (ea.items.len != aa.items.len) {
                return .{
                    .path = try gpa.dupe(u8, path),
                    .kind = "array-length-mismatch",
                    .expected_preview = try std.fmt.allocPrint(gpa, "len={d}", .{ea.items.len}),
                    .actual_preview = try std.fmt.allocPrint(gpa, "len={d}", .{aa.items.len}),
                };
            }
            for (ea.items, aa.items, 0..) |ev, av, i| {
                const sub_path = try std.fmt.allocPrint(gpa, "{s}[{d}]", .{ path, i });
                defer gpa.free(sub_path);
                if (try jsonEqual(gpa, ev, av, opts, sub_path)) |diff| {
                    return diff;
                }
            }
            return null;
        },
        .object => |eo| {
            const ao = actual.object;
            if (eo.count() != ao.count()) {
                return .{
                    .path = try gpa.dupe(u8, path),
                    .kind = "object-size-mismatch",
                    .expected_preview = try formatValuePreview(gpa, expected),
                    .actual_preview = try formatValuePreview(gpa, actual),
                };
            }
            if (!opts.ignore_key_order) {
                const ekeys = eo.keys();
                const akeys = ao.keys();
                for (ekeys, akeys) |ek, ak| {
                    if (!std.mem.eql(u8, ek, ak)) {
                        const sub_path = try std.fmt.allocPrint(gpa, "{s}.{s}", .{ path, ek });
                        return .{
                            .path = sub_path,
                            .kind = "key-order-mismatch",
                            .expected_preview = try gpa.dupe(u8, ek),
                            .actual_preview = try gpa.dupe(u8, ak),
                        };
                    }
                }
            }
            var it = eo.iterator();
            while (it.next()) |entry| {
                const av = ao.get(entry.key_ptr.*) orelse {
                    const sub_path = try std.fmt.allocPrint(gpa, "{s}.{s}", .{ path, entry.key_ptr.* });
                    return .{
                        .path = sub_path,
                        .kind = "missing-key",
                        .expected_preview = try formatValuePreview(gpa, entry.value_ptr.*),
                        .actual_preview = try gpa.dupe(u8, "<missing>"),
                    };
                };
                const sub_path = try std.fmt.allocPrint(gpa, "{s}.{s}", .{ path, entry.key_ptr.* });
                defer gpa.free(sub_path);
                if (try jsonEqual(gpa, entry.value_ptr.*, av, opts, sub_path)) |diff| {
                    return diff;
                }
            }
            return null;
        },
        else => return null,
    }
}

/// Redact values into type + length + FNV-64 hash for safe pasting (`diff --redact`).
pub fn redactShape(gpa: std.mem.Allocator, val: std.json.Value) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    try std.json.Stringify.value(val, .{ .whitespace = .minified }, &aw.writer);
    const hash = try fs_util.fnv1a64Hex(gpa, aw.written());
    defer gpa.free(hash);
    return switch (val) {
        .null => try gpa.dupe(u8, "null"),
        .bool => try std.fmt.allocPrint(gpa, "bool#{s}", .{hash[0..8]}),
        .integer, .float, .number_string => try std.fmt.allocPrint(gpa, "number#{s}", .{hash[0..8]}),
        .string => |s| try std.fmt.allocPrint(gpa, "string(len={d},fnv={s})", .{ s.len, hash[0..12] }),
        .array => |a| try std.fmt.allocPrint(gpa, "array(len={d},fnv={s})", .{ a.items.len, hash[0..12] }),
        .object => |o| try std.fmt.allocPrint(gpa, "object(keys={d},fnv={s})", .{ o.count(), hash[0..12] }),
    };
}

test "jsonEqual handles exact, tolerance, and key order" {
    const gpa = std.testing.allocator;
    const p1 = try std.json.parseFromSlice(std.json.Value, gpa, "{\"a\":1.0000001,\"b\":[1,2]}", .{});
    defer p1.deinit();
    const p2 = try std.json.parseFromSlice(std.json.Value, gpa, "{\"b\":[1,2],\"a\":1.0000002}", .{});
    defer p2.deinit();

    // Strict fails on key order
    if (try jsonEqual(gpa, p1.value, p2.value, .{}, "$")) |d_const| {
        var d = d_const;
        defer d.deinit(gpa);
        try std.testing.expectEqualStrings("key-order-mismatch", d.kind);
    } else return error.TestExpectedEqual;

    // Ignore key order + tolerance succeeds
    const d2 = try jsonEqual(gpa, p1.value, p2.value, .{ .float_tolerance = 1e-5, .ignore_key_order = true }, "$");
    try std.testing.expect(d2 == null);
}
