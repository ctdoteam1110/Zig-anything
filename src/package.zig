const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");

pub fn scaffoldPackage(
    arena: std.mem.Allocator,
    io: std.Io,
    pkg_dir_in: []const u8,
    name_opt: ?[]const u8,
    version_opt: ?[]const u8,
    out_opt: ?[]const u8,
    dry_run: bool,
) !struct {
    schema: []const u8 = "zig-anything/package@1",
    out_dir: []const u8,
    files: []const []const u8,
    dry_run: bool,
} {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const pkg_name = name_opt orelse m.name;
    const version = version_opt orelse "0.1.0";
    const out_dir = out_opt orelse try fs_util.joinPath(arena, &.{ pkg_dir, "package" });

    var files: std.ArrayList([]const u8) = .empty;

    const npm_json = try std.fmt.allocPrint(arena,
        \\{{
        \\  "name": "{s}",
        \\  "version": "{s}",
        \\  "main": "index.cjs",
        \\  "license": "MIT",
        \\  "files": ["index.cjs", "zig-out/"]
        \\}}
        \\
    , .{ pkg_name, version });
    try files.append(arena, "package.json");

    const release_yml = try std.fmt.allocPrint(arena,
        \\name: Release {s}
        \\on:
        \\  push:
        \\    tags: ["v*"]
        \\jobs:
        \\  build:
        \\    strategy:
        \\      matrix:
        \\        os: [ubuntu-latest, macos-latest, windows-latest]
        \\    runs-on: ${{{{ matrix.os }}}}
        \\    steps:
        \\      - uses: actions/checkout@v4
        \\      - uses: mlugg/setup-zig@v2
        \\        with:
        \\          version: 0.16.0
        \\      - run: zig build -Doptimize=ReleaseFast
        \\
    , .{pkg_name});
    try files.append(arena, ".github/workflows/release.yml");
    const zig_ver = try @import("codegen.zig").generateZigVersion(arena);
    try files.append(arena, ".zigversion");

    if (!dry_run) {
        try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ out_dir, "package.json" }), npm_json);
        try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ out_dir, ".github/workflows/release.yml" }), release_yml);
        try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ out_dir, ".zigversion" }), zig_ver);
    }

    return .{
        .out_dir = out_dir,
        .files = try files.toOwnedSlice(arena),
        .dry_run = dry_run,
    };
}
