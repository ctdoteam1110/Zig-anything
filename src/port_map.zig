const std = @import("std");
const fs_util = @import("fs_util.zig");
const analyze = @import("analyze.zig");
const bridge = @import("bridge.zig");
const recording = @import("recording.zig");
const state = @import("state.zig");

pub const SCHEMA = "zig-anything/map@1";

pub const PortEntry = struct {
    unit: []const u8,
    pkg_dir: []const u8,
    name: []const u8,
    lang: []const u8,
    exports: usize,
    kept: usize,
    cases: usize,
    recording_status: []const u8,
    recording_ok: bool,
    gate_passed: ?bool,
};

pub const MapReport = struct {
    schema: []const u8 = SCHEMA,
    repo: []const u8,
    ports: []const PortEntry,
    unported_units: []const []const u8,
    stale_or_untrusted: usize,
};

pub fn buildMap(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, extra_crates: []const []const u8) !MapReport {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const plan = try analyze.analyze(arena, io, repo, null, false);

    var search_dirs: std.ArrayList([]const u8) = .empty;
    const default_zig_dir = try fs_util.joinPath(arena, &.{ repo, "zig" });
    if (fs_util.dirExists(io, default_zig_dir)) try search_dirs.append(arena, default_zig_dir);
    for (extra_crates) |ec| {
        if (fs_util.dirExists(io, ec)) try search_dirs.append(arena, ec);
    }

    var ports: std.ArrayList(PortEntry) = .empty;
    var ported_units = std.StringHashMapUnmanaged(void).empty;
    var bad_count: usize = 0;

    for (search_dirs.items) |sdir| {
        var d = fs_util.cwd().openDir(io, sdir, .{ .iterate = true }) catch continue;
        defer d.close(io);
        var it = d.iterate();
        while (try it.next(io)) |entry| {
            if (entry.kind != .directory) continue;
            const pkg_dir = try fs_util.joinPath(arena, &.{ sdir, entry.name });
            const man_path = try fs_util.joinPath(arena, &.{ pkg_dir, bridge.MANIFEST });
            if (!fs_util.fileExists(io, man_path)) continue;

            const m = bridge.loadManifest(arena, io, pkg_dir) catch continue;
            try ported_units.put(arena, m.unit, {});

            var vr = try recording.verifyRecording(
                arena,
                io,
                pkg_dir,
                repo,
                m.files,
                .{ .float_tolerance = m.float_tolerance, .ignore_key_order = m.ignore_key_order, .messages = m.messages },
                m.legacy_recording,
                null,
            );
            defer vr.deinit(arena);
            if (!vr.ok() or vr.status == .legacy_recording) bad_count += 1;

            var g_pass: ?bool = null;
            if (state.readStateFile(arena, io, pkg_dir, state.LAST_GATE)) |lg| {
                if (std.json.parseFromSlice(struct { passed: bool = false }, arena, lg, .{ .ignore_unknown_fields = true })) |pg| {
                    g_pass = pg.value.passed;
                } else |_| {}
            }

            try ports.append(arena, .{
                .unit = m.unit,
                .pkg_dir = pkg_dir,
                .name = m.name,
                .lang = m.lang,
                .exports = m.exports.len,
                .kept = m.kept.len,
                .cases = vr.current_cases,
                .recording_status = @tagName(vr.status),
                .recording_ok = vr.ok(),
                .gate_passed = g_pass,
            });
        }
    }

    var unported: std.ArrayList([]const u8) = .empty;
    for (plan.units) |u| {
        if (!ported_units.contains(u.id)) {
            try unported.append(arena, u.id);
        }
    }

    return .{
        .repo = repo,
        .ports = try ports.toOwnedSlice(arena),
        .unported_units = try unported.toOwnedSlice(arena),
        .stale_or_untrusted = bad_count,
    };
}

pub fn formatMarkdown(gpa: std.mem.Allocator, rep: MapReport) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    try aw.writer.print("# Zig Port Map\n\nRepository: `{s}`\n\n", .{rep.repo});
    try aw.writer.writeAll("| Unit | Package | Exports/Kept | Cases | Recording | Gate |\n");
    try aw.writer.writeAll("| --- | --- | ---: | ---: | --- | --- |\n");
    for (rep.ports) |p| {
        const g_str = if (p.gate_passed) |gp| (if (gp) "PASS" else "FAIL") else "-";
        try aw.writer.print("| `{s}` | `{s}` | {d}/{d} | {d} | {s} | {s} |\n", .{
            p.unit, p.name, p.exports, p.kept, p.cases, p.recording_status, g_str,
        });
    }
    if (rep.unported_units.len > 0) {
        try aw.writer.writeAll("\n## Remaining Units\n\n");
        for (rep.unported_units) |u| {
            try aw.writer.print("- `{s}`\n", .{u});
        }
    }
    return aw.toOwnedSlice();
}
