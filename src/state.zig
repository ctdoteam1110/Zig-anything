const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const STATE_DIR = ".zig-anything";
pub const LAST_DIFF = ".zig-anything/last-diff.json";
pub const LAST_GATE = ".zig-anything/last-gate.json";
pub const TESTS_FILE = ".zig-anything/tests.json";

pub const SCHEMAS = [_][]const u8{
    "map",
    "gate",
    "diff",
    "report",
    "enable",
    "disable",
    "selftest",
    "error",
    "spec-check",
    "spec-approved",
    "analyze",
    "profile",
    "obligations",
    "evidence",
    "standing",
    "fallbacks",
};

pub fn schemaName(gpa: std.mem.Allocator, command: []const u8) ![]u8 {
    return std.fmt.allocPrint(gpa, "zig-anything/{s}@1", .{command});
}

pub const Stamp = struct {
    schema: []const u8,
    at: []const u8,
    port: []const u8,

    pub fn deinit(self: *Stamp, gpa: std.mem.Allocator) void {
        gpa.free(self.schema);
        gpa.free(self.at);
        gpa.free(self.port);
    }
};

pub fn makeStamp(gpa: std.mem.Allocator, io: std.Io, pkg_dir: []const u8, command: []const u8) !Stamp {
    return .{
        .schema = try schemaName(gpa, command),
        .at = try fs_util.utcTimestamp(gpa, io),
        .port = try portVersion(gpa, io, pkg_dir),
    };
}

/// 16 hex digits of SHA-256 over src/, build.zig, build.zig.zon, cases.jsonl, known-diffs.jsonl, zig-anything.json.
pub fn portVersion(gpa: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) ![]u8 {
    var rel_paths: std.ArrayList([]u8) = .empty;
    defer {
        for (rel_paths.items) |p| gpa.free(p);
        rel_paths.deinit(gpa);
    }

    const src_dir_path = try fs_util.joinPath(gpa, &.{ pkg_dir, "src" });
    defer gpa.free(src_dir_path);

    if (fs_util.dirExists(io, src_dir_path)) {
        var src_dir = try fs_util.cwd().openDir(io, src_dir_path, .{ .iterate = true });
        defer src_dir.close(io);
        var walker = try src_dir.walk(gpa);
        defer walker.deinit();
        while (try walker.next(io)) |entry| {
            if (entry.kind != .file) continue;
            if (entry.basename.len > 0 and entry.basename[0] == '.') continue;
            const rel = try fs_util.joinPath(gpa, &.{ "src", entry.path });
            try rel_paths.append(gpa, rel);
        }
    }

    const extra = [_][]const u8{
        "build.zig",
        "build.zig.zon",
        "cases.jsonl",
        "known-diffs.jsonl",
        "zig-anything.json",
    };
    for (extra) |f| {
        const full = try fs_util.joinPath(gpa, &.{ pkg_dir, f });
        defer gpa.free(full);
        if (fs_util.fileExists(io, full)) {
            try rel_paths.append(gpa, try gpa.dupe(u8, f));
        }
    }

    std.mem.sort([]u8, rel_paths.items, {}, struct {
        fn lessThan(_: void, a: []u8, b: []u8) bool {
            return std.mem.order(u8, a, b) == .lt;
        }
    }.lessThan);

    var h = std.crypto.hash.sha2.Sha256.init(.{});
    for (rel_paths.items) |rel| {
        const full = try fs_util.joinPath(gpa, &.{ pkg_dir, rel });
        defer gpa.free(full);
        const bytes = fs_util.readFileOrNull(gpa, io, full) orelse &.{};
        defer if (bytes.len > 0) gpa.free(bytes);
        h.update(rel);
        h.update(&.{0});
        h.update(bytes);
        h.update(&.{0});
    }
    var digest: [32]u8 = undefined;
    h.final(&digest);

    const hex_chars = "0123456789abcdef";
    const out = try gpa.alloc(u8, 16);
    for (digest[0..8], 0..) |b, i| {
        out[i * 2] = hex_chars[b >> 4];
        out[i * 2 + 1] = hex_chars[b & 0x0f];
    }
    return out;
}

pub fn saveStateFile(gpa: std.mem.Allocator, io: std.Io, pkg_dir: []const u8, rel_file: []const u8, json_bytes: []const u8) !void {
    const full = try fs_util.joinPath(gpa, &.{ pkg_dir, rel_file });
    defer gpa.free(full);
    try fs_util.writeFileAtomic(gpa, io, full, json_bytes);
}

pub fn readStateFile(gpa: std.mem.Allocator, io: std.Io, pkg_dir: []const u8, rel_file: []const u8) ?[]u8 {
    const full = fs_util.joinPath(gpa, &.{ pkg_dir, rel_file }) catch return null;
    defer gpa.free(full);
    return fs_util.readFileOrNull(gpa, io, full);
}

test "schemaName formats zig-anything/<cmd>@1" {
    const gpa = std.testing.allocator;
    const s = try schemaName(gpa, "gate");
    defer gpa.free(s);
    try std.testing.expectEqualStrings("zig-anything/gate@1", s);
}
