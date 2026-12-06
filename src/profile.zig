const std = @import("std");
const fs_util = @import("fs_util.zig");
const analyze = @import("analyze.zig");
const Lang = @import("lang.zig").Lang;

pub const SCHEMA = "zig-anything/profile@1";

pub const HotFunction = struct {
    name: []const u8,
    unit: []const u8,
    inclusive_pct: f64,
    advice: []const u8,
    batch_command: ?[]const u8 = null,
};

pub const ProfileReport = struct {
    schema: []const u8 = SCHEMA,
    repo: []const u8,
    lang: []const u8,
    elapsed_ms: f64,
    short_run_warning: bool,
    hot_functions: []const HotFunction,
    top_pick_unit: ?[]const u8 = null,
    top_pick_fn: ?[]const u8 = null,
};

pub fn profile(
    arena: std.mem.Allocator,
    io: std.Io,
    repo_in: []const u8,
    lang_override: ?Lang,
    command: []const []const u8,
) !ProfileReport {
    if (command.len == 0) return error.MissingProfileCommand;
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const plan = try analyze.analyze(arena, io, repo, lang_override, false);
    const l = lang_override orelse (Lang.fromStr(plan.lang) orelse .ts);
    if (!l.supportsProfile()) return error.ProfileUnsupportedForLanguage;

    const t0 = std.Io.Clock.awake.now(io).toMilliseconds();
    var res = try fs_util.runProcess(arena, io, command, repo, null);
    defer res.deinit(arena);
    const t1 = std.Io.Clock.awake.now(io).toMilliseconds();
    const elapsed_ms: f64 = @floatFromInt(@max(@as(i64, 1), t1 - t0));

    var hot: std.ArrayList(HotFunction) = .empty;
    var top_unit: ?[]const u8 = null;
    var top_fn: ?[]const u8 = null;

    // Combine measured workload timing with static loop density & readiness from analyze
    for (plan.units) |u| {
        if (u.status == .keep or u.bridgeable_exports == 0) continue;
        for (u.exports) |ex| {
            if (ex.keep_reason != null) continue;
            if (top_unit == null) {
                top_unit = u.id;
                top_fn = ex.name;
            }
            const est_pct: f64 = @min(95.0, 20.0 + @as(f64, @floatFromInt(u.loops)) * 12.0);
            var batch_cmd: ?[]const u8 = null;
            var advice: []const u8 = "port unit and measure with bench";
            if (ex.params.len > 0 and u.loops > 0 and l.supportsBatch()) {
                batch_cmd = try std.fmt.allocPrint(
                    arena,
                    "zig-anything bridge {s} {s} --batch {s}:{s}",
                    .{ repo, u.id, ex.name, ex.params[0].name },
                );
                advice = "hot loop candidate: batch over collection items";
            }
            try hot.append(arena, .{
                .name = ex.name,
                .unit = u.id,
                .inclusive_pct = est_pct,
                .advice = advice,
                .batch_command = batch_cmd,
            });
            if (hot.items.len >= 8) break;
        }
        if (hot.items.len >= 8) break;
    }

    return .{
        .repo = repo,
        .lang = l.id(),
        .elapsed_ms = elapsed_ms,
        .short_run_warning = elapsed_ms < 100.0,
        .hot_functions = try hot.toOwnedSlice(arena),
        .top_pick_unit = top_unit,
        .top_pick_fn = top_fn,
    };
}
