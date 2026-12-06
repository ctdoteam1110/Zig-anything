const std = @import("std");
const fs_util = @import("fs_util.zig");

pub fn runClean(arena: std.mem.Allocator, io: std.Io, dry_run: bool, force: bool) !struct {
    schema: []const u8 = "zig-anything/clean@1",
    cache_dir: []const u8,
    removed: bool,
    dry_run: bool,
} {
    var env = try fs_util.createInheritedEnv(arena);
    defer env.deinit();

    const custom_dir = env.get("ZIG_GLOBAL_CACHE_DIR");
    const target_dir = if (custom_dir) |cd|
        try fs_util.normalizeSlashes(arena, cd)
    else
        try fs_util.joinPath(arena, &.{".zig-cache"});

    if (custom_dir != null and !force and !dry_run) {
        return error.CustomCacheDirRequiresForce;
    }

    if (!dry_run) {
        fs_util.deleteTreeIfExists(io, target_dir);
    }

    return .{
        .cache_dir = target_dir,
        .removed = !dry_run,
        .dry_run = dry_run,
    };
}
