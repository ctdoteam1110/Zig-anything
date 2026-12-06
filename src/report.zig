const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");
const harness = @import("harness.zig");
const gate = @import("gate.zig");
const card = @import("card.zig");

pub const SCHEMA = "zig-anything/report@1";

pub const ReportSummary = struct {
    schema: []const u8 = SCHEMA,
    pkg_dir: []const u8,
    report_md: []const u8,
    card_svg: []const u8,
    matched: usize,
    total: usize,
    speedup: f64,
    gate_passed: bool,
    comparison: []const u8,
};

pub fn generate(
    arena: std.mem.Allocator,
    io: std.Io,
    pkg_dir_in: []const u8,
    out_dir_opt: ?[]const u8,
    min_ms: u64,
    node_args: []const []const u8,
) !ReportSummary {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const d = try harness.diff(arena, io, pkg_dir, .{ .node_args = node_args });
    const b = try harness.bench(arena, io, pkg_dir, min_ms, node_args);
    const g = try gate.gate(arena, io, pkg_dir, .{ .held_out_cases = 0 });

    const out_dir = out_dir_opt orelse try fs_util.joinPath(arena, &.{ pkg_dir, "report" });
    try fs_util.ensureDir(io, out_dir);

    const md_path = try fs_util.joinPath(arena, &.{ out_dir, "REPORT.md" });
    const svg_path = try fs_util.joinPath(arena, &.{ out_dir, "card.svg" });
    const json_path = try fs_util.joinPath(arena, &.{ out_dir, "report.json" });

    var aw: std.Io.Writer.Allocating = .init(arena);
    try aw.writer.print("# Port Report: `{s}`\n\n", .{m.name});
    try aw.writer.print("- **Unit:** `{s}` ({s} via `{s}`)\n", .{ m.unit, m.lang, m.kind });
    try aw.writer.print("- **Comparison:** `{s}`\n", .{d.comparison});
    try aw.writer.print("- **Recorded cases matched:** {d}/{d}\n", .{ d.matched, d.total });
    try aw.writer.print("- **Bench speedup:** {d:.2}x (`{s}`)\n", .{ b.overall_speedup, b.verdict });
    try aw.writer.print("- **Gate:** {s} ({d}/{d} checks)\n", .{ if (g.passed) "PASS" else "FAIL", g.checks_passed, g.checks_total });
    if (m.end_state) |es| {
        try aw.writer.print("- **End state:** `{s}`\n", .{es});
    }
    try aw.writer.writeAll("\n![zig-anything card](card.svg)\n");

    try fs_util.writeFileAtomic(arena, io, md_path, aw.written());
    const svg = try card.renderSvg(arena, m.name, m.unit, m.lang, d.matched, d.total, b.overall_speedup, g.passed, d.comparison);
    try fs_util.writeFileAtomic(arena, io, svg_path, svg);

    const summary = ReportSummary{
        .pkg_dir = pkg_dir,
        .report_md = md_path,
        .card_svg = svg_path,
        .matched = d.matched,
        .total = d.total,
        .speedup = b.overall_speedup,
        .gate_passed = g.passed,
        .comparison = d.comparison,
    };
    var jaw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(summary, .{ .whitespace = .indent_2 }, &jaw.writer);
    try jaw.writer.writeByte('\n');
    try fs_util.writeFileAtomic(arena, io, json_path, jaw.written());

    return summary;
}
