const std = @import("std");
const fs_util = @import("fs_util.zig");
const audit = @import("audit.zig");

pub const FILE = "zig/RULES.md";
pub const SPEC_RULES_FILE = "spec/RULES.md";

pub fn rulesFile(gpa: std.mem.Allocator, io: std.Io, root_or_pkg: []const u8) ![]u8 {
    const spec_cfg = try fs_util.joinPath(gpa, &.{ root_or_pkg, "spec/cases/zig-anything.app.json" });
    defer gpa.free(spec_cfg);
    if (fs_util.fileExists(io, spec_cfg)) {
        return fs_util.joinPath(gpa, &.{ root_or_pkg, SPEC_RULES_FILE });
    }
    const repo = try audit.repoOfIo(gpa, io, root_or_pkg);
    defer gpa.free(repo);
    return fs_util.joinPath(gpa, &.{ repo, FILE });
}

pub fn listRules(gpa: std.mem.Allocator, io: std.Io, root_or_pkg: []const u8) !struct {
    file: []u8,
    rules: std.ArrayList([]u8),
} {
    const file = try rulesFile(gpa, io, root_or_pkg);
    errdefer gpa.free(file);
    var rules: std.ArrayList([]u8) = .empty;
    errdefer {
        for (rules.items) |r| gpa.free(r);
        rules.deinit(gpa);
    }

    const content = fs_util.readFileOrNull(gpa, io, file) orelse return .{
        .file = file,
        .rules = rules,
    };
    defer gpa.free(content);

    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (std.mem.startsWith(u8, line, "- ")) {
            const rule = std.mem.trim(u8, line[2..], " \t");
            if (rule.len > 0) {
                try rules.append(gpa, try gpa.dupe(u8, rule));
            }
        }
    }
    return .{ .file = file, .rules = rules };
}

pub fn addRules(gpa: std.mem.Allocator, io: std.Io, root_or_pkg: []const u8, additions: []const []const u8) !struct {
    file: []u8,
    added: usize,
    skipped: usize,
} {
    var current = try listRules(gpa, io, root_or_pkg);
    defer {
        for (current.rules.items) |r| gpa.free(r);
        current.rules.deinit(gpa);
    }

    const file = current.file;
    var existing = fs_util.readFileOrNull(gpa, io, file);
    defer if (existing) |e| gpa.free(e);

    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();

    if (existing) |ex| {
        try aw.writer.writeAll(ex);
        if (ex.len > 0 and ex[ex.len - 1] != '\n') try aw.writer.writeByte('\n');
    } else {
        try aw.writer.writeAll("# Port Rules\n\nBehavior the Zig port must keep, learned from corrections.\n\n");
    }

    var added: usize = 0;
    var skipped: usize = 0;
    for (additions) |raw| {
        const clean = std.mem.trim(u8, raw, " \t\r\n");
        if (clean.len == 0) continue;
        var dup = false;
        for (current.rules.items) |ex| {
            if (std.mem.eql(u8, ex, clean)) {
                dup = true;
                break;
            }
        }
        if (dup) {
            skipped += 1;
            continue;
        }
        try aw.writer.print("- {s}\n", .{clean});
        try current.rules.append(gpa, try gpa.dupe(u8, clean));
        added += 1;
    }

    if (added > 0 or existing == null) {
        try fs_util.writeFileAtomic(gpa, io, file, aw.written());
    }
    existing = null;
    return .{ .file = file, .added = added, .skipped = skipped };
}

test "addRules deduplicates exact rules" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const tmp = try std.fmt.allocPrint(gpa, ".zig-cache/test-rules-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer gpa.free(tmp);
    defer fs_util.deleteTreeIfExists(io, tmp);

    try fs_util.ensureDir(io, tmp);
    const res = try addRules(gpa, io, tmp, &.{ "Keep -0.0 sign", "Keep -0.0 sign", "Dates are UTC" });
    defer gpa.free(res.file);
    try std.testing.expectEqual(@as(usize, 2), res.added);
    try std.testing.expectEqual(@as(usize, 1), res.skipped);
}
