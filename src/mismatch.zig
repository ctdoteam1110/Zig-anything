const std = @import("std");
const fs_util = @import("fs_util.zig");
const codec = @import("codec.zig");

pub const CaseRecord = struct {
    fn_name: []const u8,
    args_json: []const u8,
    kwargs_json: ?[]const u8 = null,
    expected_kind: enum { ok, err },
    expected_ok: ?std.json.Value = null,
    err_type: []const u8 = "",
    err_message: []const u8 = "",
    args_after: ?std.json.Value = null,
    stdout: []const u8 = "",
    post: bool = false,
};

pub const Mismatch = struct {
    case_index: usize,
    fn_name: []const u8,
    args_json: []const u8,
    channel: []const u8, // "return", "throw", "stdout", "args_after"
    at_path: []const u8,
    kind: []const u8,
    expected_preview: []const u8,
    actual_preview: []const u8,
    group_id: []const u8,
};

pub const Group = struct {
    id: []const u8,
    channel: []const u8,
    kind: []const u8,
    at_path: []const u8,
    count: usize,
    sample_fn: []const u8,
    sample_expected: []const u8,
    sample_actual: []const u8,
};

pub const KnownDiff = struct {
    fn_name: []const u8 = "",
    args_json: ?[]const u8 = null,
    actual_json: ?[]const u8 = null,
    when: ?[]const u8 = null,
    reason: []const u8 = "",
    matched_count: usize = 0,
};

pub fn loadKnownDiffs(arena: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) ![]KnownDiff {
    const path = try fs_util.joinPath(arena, &.{ pkg_dir, "known-diffs.jsonl" });
    const bytes = fs_util.readFileOrNull(arena, io, path) orelse return &.{};
    var list: std.ArrayList(KnownDiff) = .empty;
    var it = fs_util.splitLinesIter(bytes);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const parsed = std.json.parseFromSlice(std.json.Value, arena, line, .{}) catch continue;
        if (parsed.value != .object) continue;
        const obj = parsed.value.object;
        const fn_name = if (obj.get("fn")) |v| if (v == .string) v.string else "" else "";
        const when_val = if (obj.get("when")) |v| if (v == .string) v.string else null else null;
        const reason = if (obj.get("reason")) |v| if (v == .string) v.string else "" else "";
        var args_s: ?[]const u8 = null;
        if (obj.get("args")) |av| {
            args_s = try codec.formatValuePreview(arena, av);
            var aw: std.Io.Writer.Allocating = .init(arena);
            try std.json.Stringify.value(av, .{ .whitespace = .minified }, &aw.writer);
            args_s = aw.written();
        }
        var act_s: ?[]const u8 = null;
        if (obj.get("actual")) |actv| {
            var aw: std.Io.Writer.Allocating = .init(arena);
            try std.json.Stringify.value(actv, .{ .whitespace = .minified }, &aw.writer);
            act_s = aw.written();
        }
        try list.append(arena, .{
            .fn_name = fn_name,
            .args_json = args_s,
            .actual_json = act_s,
            .when = when_val,
            .reason = reason,
        });
    }
    return list.toOwnedSlice(arena);
}

pub fn makeGroupId(arena: std.mem.Allocator, channel: []const u8, kind: []const u8, path: []const u8) ![]const u8 {
    var h = std.hash.Fnv1a_64.init();
    h.update(channel);
    h.update(":");
    h.update(kind);
    h.update(":");
    h.update(path);
    return std.fmt.allocPrint(arena, "{x:0>6}", .{@as(u32, @truncate(h.final())) & 0xffffff});
}

pub fn groupMismatches(arena: std.mem.Allocator, mismatches: []const Mismatch) ![]const Group {
    var map = std.StringArrayHashMapUnmanaged(Group).empty;
    for (mismatches) |m| {
        const gop = try map.getOrPut(arena, m.group_id);
        if (!gop.found_existing) {
            gop.value_ptr.* = .{
                .id = m.group_id,
                .channel = m.channel,
                .kind = m.kind,
                .at_path = m.at_path,
                .count = 1,
                .sample_fn = m.fn_name,
                .sample_expected = m.expected_preview,
                .sample_actual = m.actual_preview,
            };
        } else {
            gop.value_ptr.count += 1;
        }
    }
    const groups = try arena.dupe(Group, map.values());
    std.mem.sort(Group, groups, {}, struct {
        fn lessThan(_: void, a: Group, b: Group) bool {
            return a.count > b.count;
        }
    }.lessThan);
    return groups;
}

pub fn matchesKnownDiff(
    arena: std.mem.Allocator,
    known: []KnownDiff,
    fn_name: []const u8,
    args_minified: []const u8,
    actual_obj_json: []const u8,
    expected_ok_val: ?std.json.Value,
) bool {
    _ = arena;
    for (known) |*kd| {
        if (!std.mem.eql(u8, kd.fn_name, fn_name)) continue;
        if (kd.when) |w| {
            if (std.mem.eql(u8, w, "int-beyond-i64")) {
                if (expected_ok_val) |ev| {
                    if (ev == .number_string) {
                        kd.matched_count += 1;
                        return true;
                    }
                    if (ev == .integer) {
                        kd.matched_count += 1;
                        return true;
                    }
                }
            }
        }
        if (kd.args_json) |aj| {
            if (std.mem.eql(u8, aj, args_minified)) {
                if (kd.actual_json == null or std.mem.eql(u8, kd.actual_json.?, actual_obj_json)) {
                    kd.matched_count += 1;
                    return true;
                }
            }
        }
    }
    return false;
}

test "groupMismatches aggregates by stable group id" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const gid = try makeGroupId(arena, "return", "number-mismatch", "$");
    const items = [_]Mismatch{
        .{ .case_index = 0, .fn_name = "f", .args_json = "[1]", .channel = "return", .at_path = "$", .kind = "number-mismatch", .expected_preview = "2", .actual_preview = "0", .group_id = gid },
        .{ .case_index = 1, .fn_name = "f", .args_json = "[2]", .channel = "return", .at_path = "$", .kind = "number-mismatch", .expected_preview = "3", .actual_preview = "0", .group_id = gid },
    };
    const groups = try groupMismatches(arena, &items);
    try std.testing.expectEqual(@as(usize, 1), groups.len);
    try std.testing.expectEqual(@as(usize, 2), groups[0].count);
}
