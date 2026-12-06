const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const AUDIT_FILE = "zig/audit.jsonl";

pub const Count = struct {
    matched: usize,
    total: usize,
};

pub const GateSummary = struct {
    passed: bool,
    checks_passed: usize,
    checks: usize,
    failed: []const []const u8 = &.{},
};

pub const Entry = struct {
    time: []const u8 = "",
    action: []const u8,
    unit: ?[]const u8 = null,
    pkg: ?[]const u8 = null,
    functions: []const []const u8 = &.{},
    forced: bool = false,
    selection: ?[]const u8 = null,
    skipped_gate: bool = false,
    cases: ?Count = null,
    gate: ?GateSummary = null,
    routes: []const []const u8 = &.{},
    units: []const []const u8 = &.{},
    version: []const u8 = fs_util.VERSION,
    commit: ?[]const u8 = null,
    notes: []const []const u8 = &.{},
};

pub fn repoOfIo(gpa: std.mem.Allocator, io: std.Io, root_or_pkg: []const u8) ![]u8 {
    const manifest_path = try fs_util.joinPath(gpa, &.{ root_or_pkg, "zig-anything.json" });
    defer gpa.free(manifest_path);
    if (fs_util.readFileOrNull(gpa, io, manifest_path)) |bytes| {
        defer gpa.free(bytes);
        if (std.json.parseFromSlice(struct { root: ?[]const u8 = null }, gpa, bytes, .{ .ignore_unknown_fields = true })) |parsed| {
            defer parsed.deinit();
            if (parsed.value.root) |r| {
                if (std.fs.path.isAbsolute(r)) {
                    return fs_util.normalizeSlashes(gpa, r);
                }
                const combined = try fs_util.joinPath(gpa, &.{ root_or_pkg, r });
                defer gpa.free(combined);
                return fs_util.realPathAlloc(gpa, io, combined) catch fs_util.normalizeSlashes(gpa, combined);
            }
        } else |_| {}
    }
    return fs_util.normalizeSlashes(gpa, root_or_pkg);
}

pub fn gitCommit(gpa: std.mem.Allocator, io: std.Io, repo: []const u8) ?[]u8 {
    var res = fs_util.runProcess(gpa, io, &.{ "git", "-C", repo, "rev-parse", "--short=12", "HEAD" }, null, null) catch return null;
    defer res.deinit(gpa);
    if (!res.ok()) return null;
    const trimmed = std.mem.trim(u8, res.stdout, " \t\r\n");
    if (trimmed.len == 0) return null;
    return gpa.dupe(u8, trimmed) catch null;
}

pub fn appendEntry(gpa: std.mem.Allocator, io: std.Io, repo: []const u8, entry: Entry) !void {
    var e = entry;
    const now = try fs_util.utcTimestamp(gpa, io);
    defer gpa.free(now);
    const cmt = gitCommit(gpa, io, repo);
    defer if (cmt) |c| gpa.free(c);

    e.time = now;
    e.version = fs_util.VERSION;
    e.commit = cmt;

    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    try std.json.Stringify.value(e, .{ .whitespace = .minified, .emit_null_optional_fields = false }, &aw.writer);

    const path = try fs_util.joinPath(gpa, &.{ repo, AUDIT_FILE });
    defer gpa.free(path);
    try fs_util.appendLine(gpa, io, path, aw.written());
}

pub fn readLog(gpa: std.mem.Allocator, io: std.Io, root_or_pkg: []const u8) !struct {
    file: []u8,
    lines: std.ArrayList([]u8),
    unreadable: usize,
} {
    const repo = try repoOfIo(gpa, io, root_or_pkg);
    defer gpa.free(repo);
    const file = try fs_util.joinPath(gpa, &.{ repo, AUDIT_FILE });
    errdefer gpa.free(file);

    var lines: std.ArrayList([]u8) = .empty;
    errdefer {
        for (lines.items) |l| gpa.free(l);
        lines.deinit(gpa);
    }

    const content = fs_util.readFileOrNull(gpa, io, file) orelse return .{
        .file = file,
        .lines = lines,
        .unreadable = 0,
    };
    defer gpa.free(content);

    var unreadable: usize = 0;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        if (std.json.parseFromSlice(std.json.Value, gpa, line, .{})) |p| {
            p.deinit();
            try lines.append(gpa, try gpa.dupe(u8, line));
        } else |_| {
            unreadable += 1;
        }
    }
    return .{
        .file = file,
        .lines = lines,
        .unreadable = unreadable,
    };
}

pub fn formatLog(gpa: std.mem.Allocator, io: std.Io, root_or_pkg: []const u8, json_mode: bool) ![]u8 {
    var log = try readLog(gpa, io, root_or_pkg);
    defer {
        gpa.free(log.file);
        for (log.lines.items) |l| gpa.free(l);
        log.lines.deinit(gpa);
    }

    var aw: std.Io.Writer.Allocating = .init(gpa);
    errdefer aw.deinit();

    if (json_mode) {
        try aw.writer.print("{{\"schema\":\"zig-anything/log@1\",\"file\":", .{});
        try std.json.Stringify.value(log.file, .{}, &aw.writer);
        try aw.writer.print(",\"unreadable\":{d},\"entries\":[", .{log.unreadable});
        for (log.lines.items, 0..) |line, i| {
            if (i > 0) try aw.writer.writeByte(',');
            try aw.writer.writeAll(line);
        }
        try aw.writer.writeAll("]}\n");
        return aw.toOwnedSlice();
    }

    try aw.writer.print("Audit log: {s} ({d} entries", .{ log.file, log.lines.items.len });
    if (log.unreadable > 0) {
        try aw.writer.print(", {d} unreadable", .{log.unreadable});
    }
    try aw.writer.writeAll(")\n");
    for (log.lines.items) |line| {
        const p = std.json.parseFromSlice(std.json.Value, gpa, line, .{}) catch continue;
        defer p.deinit();
        const obj = p.value.object;
        const t = if (obj.get("time")) |v| if (v == .string) v.string else "" else "";
        const act = if (obj.get("action")) |v| if (v == .string) v.string else "" else "";
        const pkg = if (obj.get("pkg")) |v| if (v == .string) v.string else "-" else "-";
        const forced = if (obj.get("forced")) |v| (v == .bool and v.bool) else false;
        try aw.writer.print("  {s}  {s:<8}  {s}", .{ t, act, pkg });
        if (forced) try aw.writer.writeAll("  [FORCED]");
        if (obj.get("gate")) |gv| {
            if (gv == .object) {
                const passed = if (gv.object.get("passed")) |pv| pv == .bool and pv.bool else false;
                const cp = if (gv.object.get("checks_passed")) |v| if (v == .integer) v.integer else 0 else 0;
                const ct = if (gv.object.get("checks")) |v| if (v == .integer) v.integer else 0 else 0;
                try aw.writer.print("  gate={s} ({d}/{d})", .{ if (passed) "PASS" else "FAIL", cp, ct });
            }
        }
        try aw.writer.writeByte('\n');
    }
    return aw.toOwnedSlice();
}

test "audit appendEntry and readLog round-trip" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const tmp = try std.fmt.allocPrint(gpa, ".zig-cache/test-audit-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer gpa.free(tmp);
    defer fs_util.deleteTreeIfExists(io, tmp);

    try appendEntry(gpa, io, tmp, .{
        .action = "gate",
        .unit = "src/math.ts",
        .pkg = "zig/math-zig",
        .version = fs_util.VERSION,
        .gate = .{ .passed = true, .checks_passed = 14, .checks = 14 },
    });
    const out = try formatLog(gpa, io, tmp, true);
    defer gpa.free(out);
    try std.testing.expect(std.mem.indexOf(u8, out, "\"action\":\"gate\"") != null);
}
