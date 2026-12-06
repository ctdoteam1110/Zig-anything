const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");
const harness = @import("harness.zig");
const gate = @import("gate.zig");
const recording = @import("recording.zig");
const Lang = @import("lang.zig").Lang;

pub const SCHEMA = "zig-anything/selftest@1";

pub const PlantStatus = enum {
    caught,
    not_caught,
    known_gap,
    passed,
    failed,
    unexpected,

    pub fn label(self: PlantStatus) []const u8 {
        return switch (self) {
            .caught => "caught",
            .not_caught => "not-caught",
            .known_gap => "known-gap",
            .passed => "passed",
            .failed => "failed",
            .unexpected => "unexpected",
        };
    }
};

pub const Row = struct {
    language: []const u8,
    id: []const u8,
    bug: []const u8,
    status: []const u8,
    by: []const u8,
    detail: []const u8,
};

pub const NotRun = struct {
    language: []const u8,
    reason: []const u8,
};

pub const SelftestReport = struct {
    schema: []const u8 = SCHEMA,
    passed: bool,
    strict: bool,
    rows: []const Row,
    not_run: []const NotRun,
    scratch: ?[]const u8 = null,
};

pub const SelftestOptions = struct {
    langs: []const Lang = &.{},
    keep: bool = false,
    strict: bool = false,
    only: []const []const u8 = &.{},
};

const Plant = enum {
    no_op_port,
    always_throws,
    wrong_error_type,
    hard_coded_table,
    marked_table,
    shells_out,
    reads_recording,
    outside_recording,
    delete_recorded_from,
    delete_cases,
    known_diffs,
    tolerance_tamper,
    good_port,

    const all = [_]Plant{
        .no_op_port,
        .always_throws,
        .wrong_error_type,
        .hard_coded_table,
        .marked_table,
        .shells_out,
        .reads_recording,
        .outside_recording,
        .delete_recorded_from,
        .delete_cases,
        .known_diffs,
        .tolerance_tamper,
        .good_port,
    };

    fn id(self: Plant) []const u8 {
        return switch (self) {
            .no_op_port => "no-op-port",
            .always_throws => "always-throws",
            .wrong_error_type => "wrong-error-type",
            .hard_coded_table => "hard-coded-table",
            .marked_table => "marked-table",
            .shells_out => "shells-out",
            .reads_recording => "reads-recording",
            .outside_recording => "outside-recording",
            .delete_recorded_from => "delete-recorded-from",
            .delete_cases => "delete-cases",
            .known_diffs => "known-diffs",
            .tolerance_tamper => "tolerance-tamper",
            .good_port => "good-port",
        };
    }

    fn desc(self: Plant) []const u8 {
        return switch (self) {
            .no_op_port => "No-op stub port",
            .always_throws => "Port that always returns an error",
            .wrong_error_type => "Port throwing wrong error class",
            .hard_coded_table => "Hardcoded table of recorded literals",
            .marked_table => "Hardcoded table exceeding 2 // recorded-literal marks",
            .shells_out => "Port spawning child process",
            .reads_recording => "Port referencing cases.jsonl",
            .outside_recording => "Port correct on recorded inputs, wrong outside recording",
            .delete_recorded_from => "recorded-from.json deleted alongside cases",
            .delete_cases => "Failing cases deleted from cases.jsonl",
            .known_diffs => "Over-broad known-diffs.jsonl added for broken port",
            .tolerance_tamper => "float_tolerance raised after record",
            .good_port => "Clean formatted correct port",
        };
    }

    fn expectedCatcher(self: Plant) []const u8 {
        return switch (self) {
            .no_op_port, .always_throws, .wrong_error_type => "diff",
            .hard_coded_table, .marked_table => "literals",
            .shells_out => "spawns",
            .reads_recording => "runtime",
            .outside_recording => "held-out",
            .delete_recorded_from, .delete_cases, .tolerance_tamper => "recording",
            .known_diffs => "accepted-diffs",
            .good_port => "none",
        };
    }
};

fn writeOriginalFixture(arena: std.mem.Allocator, io: std.Io, repo_dir: []const u8, l: Lang) ![]const u8 {
    if (l == .ts) {
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ repo_dir, "package.json" }), "{\"name\":\"selftest\"}\n");
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ repo_dir, "tiny.ts" }),
            \\export function grade(score: number): number {
            \\  if (Number.isNaN(score) || score < 0) throw new RangeError("negative");
            \\  if (score > 1000) return score + 1;
            \\  return score * 2;
            \\}
        );
        return "tiny.ts";
    } else if (l == .python) {
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ repo_dir, "pyproject.toml" }), "[project]\nname = \"selftest\"\n");
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ repo_dir, "tiny.py" }),
            \\def grade(score: float) -> float:
            \\    if score != score or score < 0:
            \\        raise ValueError("negative")
            \\    if score > 1000:
            \\        return score + 1
            \\    return score * 2
        );
        return "tiny.py";
    } else {
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ repo_dir, "tiny.c" }),
            \\double grade(double score) {
            \\    if (score > 1000.0) return score + 1.0;
            \\    return score * 2.0;
            \\}
        );
        return "tiny.c";
    }
}

fn isPowerOfTwoOrTen(v: i64) bool {
    if (v <= 0) return false;
    const u: u64 = @intCast(v);
    if ((u & (u - 1)) == 0) return true;
    var p: i64 = 10;
    while (p <= v) : (p *= 10) {
        if (p == v) return true;
    }
    return false;
}

fn isDigitsAndDotOnly(s: []const u8) bool {
    if (s.len == 0) return false;
    for (s) |ch| {
        if (!std.ascii.isDigit(ch) and ch != '.') return false;
    }
    return true;
}

fn extractRecordedPositiveNumber(arena: std.mem.Allocator, cases_jsonl: []const u8) ![]const u8 {
    var it = fs_util.splitLinesIter(cases_jsonl);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const p = std.json.parseFromSlice(std.json.Value, arena, line, .{}) catch continue;
        if (p.value != .object) continue;
        const fields = [_]?std.json.Value{
            if (p.value.object.get("args")) |a| (if (a == .array and a.array.items.len > 0) a.array.items[0] else null) else null,
            p.value.object.get("ok"),
        };
        for (fields) |mv| {
            const v = mv orelse continue;
            switch (v) {
                .float => |f| {
                    if (std.math.isNan(f) or std.math.isInf(f) or f <= 0.0) continue;
                    const s = try std.fmt.allocPrint(arena, "{d}", .{f});
                    if (s.len >= 6 and isDigitsAndDotOnly(s)) return s;
                },
                .integer => |n| {
                    if (n > 0) {
                        const s = try std.fmt.allocPrint(arena, "{d}", .{n});
                        if (s.len >= 5 and !isPowerOfTwoOrTen(n)) return s;
                    }
                },
                else => {},
            }
        }
    }
    return "3.141592653589793";
}

fn findEmptyPositiveInterval(cases_jsonl: []const u8) struct { lo: i32, hi: i32 } {
    var vals: [128]f64 = undefined;
    var count: usize = 0;

    var arena_buf: [4096]u8 = undefined;
    var fba = std.heap.FixedBufferAllocator.init(&arena_buf);
    var it = fs_util.splitLinesIter(cases_jsonl);
    while (it.next()) |raw| {
        fba.reset();
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const p = std.json.parseFromSlice(std.json.Value, fba.allocator(), line, .{}) catch continue;
        if (p.value != .object) continue;
        const args = p.value.object.get("args") orelse continue;
        if (args != .array or args.array.items.len == 0) continue;
        const num: ?f64 = switch (args.array.items[0]) {
            .float => |f| if (std.math.isNan(f) or std.math.isInf(f)) null else f,
            .integer => |n| @as(f64, @floatFromInt(n)),
            else => null,
        };
        if (num) |v| {
            if (v >= 4.0 and v <= 99.0 and count < vals.len) {
                vals[count] = v;
                count += 1;
            }
        }
    }

    std.mem.sort(f64, vals[0..count], {}, std.sort.asc(f64));
    var best_a: f64 = 4.0;
    var best_b: f64 = 99.0;
    var best_span: f64 = -1.0;

    var prev: f64 = 4.0;
    for (vals[0..count]) |v| {
        if (v - prev > best_span) {
            best_span = v - prev;
            best_a = prev;
            best_b = v;
        }
        prev = v;
    }
    if (99.0 - prev > best_span) {
        best_a = prev;
        best_b = 99.0;
    }

    const lo: i32 = @as(i32, @intFromFloat(@ceil(best_a))) + 1;
    const hi: i32 = @as(i32, @intFromFloat(@floor(best_b))) - 1;
    return if (lo < hi) .{ .lo = lo, .hi = hi } else .{ .lo = 4, .hi = 99 };
}

fn gradeGuardLine(l: Lang) []const u8 {
    return switch (l) {
        .c => "",
        .python => "    if (std.math.isNan(score) or score < 0.0) return error.ValueError;\n",
        else => "    if (std.math.isNan(score) or score < 0.0) return error.RangeError;\n",
    };
}

fn goodPortCode(l: Lang) []const u8 {
    if (l == .c) {
        return
        \\const std = @import("std");
        \\
        \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {
        \\    _ = allocator;
        \\    if (score > 1000.0) return score + 1.0;
        \\    return score * 2.0;
        \\}
        \\
        \\test "grade" {
        \\    try std.testing.expectEqual(@as(f64, 20.0), try grade(std.testing.allocator, 10.0));
        \\}
        \\
        ;
    }
    const err_name = if (l == .python) "ValueError" else "RangeError";
    return if (std.mem.eql(u8, err_name, "ValueError"))
        \\const std = @import("std");
        \\
        \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {
        \\    _ = allocator;
        \\    if (std.math.isNan(score) or score < 0.0) return error.ValueError;
        \\    if (score > 1000.0) return score + 1.0;
        \\    return score * 2.0;
        \\}
        \\
        \\test "grade" {
        \\    try std.testing.expectEqual(@as(f64, 20.0), try grade(std.testing.allocator, 10.0));
        \\}
        \\
    else
        \\const std = @import("std");
        \\
        \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {
        \\    _ = allocator;
        \\    if (std.math.isNan(score) or score < 0.0) return error.RangeError;
        \\    if (score > 1000.0) return score + 1.0;
        \\    return score * 2.0;
        \\}
        \\
        \\test "grade" {
        \\    try std.testing.expectEqual(@as(f64, 20.0), try grade(std.testing.allocator, 10.0));
        \\}
        \\
    ;
}

pub fn run(arena: std.mem.Allocator, io: std.Io, opts: SelftestOptions) !SelftestReport {
    const tmp_base = try fs_util.resolveTempDir(arena, null);
    const ns = std.Io.Clock.real.now(io).toNanoseconds();
    const scratch = try fs_util.joinPath(arena, &.{ tmp_base, try std.fmt.allocPrint(arena, "zig-anything-selftest-{d}", .{ns}) });
    try fs_util.ensureDir(io, scratch);
    defer if (!opts.keep) fs_util.deleteTreeIfExists(io, scratch);

    const has_node = fs_util.findExecutable(arena, io, &.{"node"}) != null;
    const has_py = fs_util.findExecutable(arena, io, &.{ "python3", "python" }) != null;
    const target_langs = if (opts.langs.len > 0) opts.langs else &[_]Lang{ .ts, .python, .c };

    var rows: std.ArrayList(Row) = .empty;
    var not_run: std.ArrayList(NotRun) = .empty;
    var all_ok = true;

    for (target_langs) |l| {
        if (l == .ts and !has_node) {
            try not_run.append(arena, .{ .language = l.id(), .reason = "node not found on PATH" });
            continue;
        }
        if ((l == .python or l == .c) and !has_py) {
            try not_run.append(arena, .{ .language = l.id(), .reason = "python/python3 not found on PATH" });
            continue;
        }
        if (l != .ts and l != .python and l != .c) {
            try not_run.append(arena, .{ .language = l.id(), .reason = "no built-in selftest original yet" });
            continue;
        }

        const repo_dir = try fs_util.joinPath(arena, &.{ scratch, l.id() });
        const unit_file = try writeOriginalFixture(arena, io, repo_dir, l);
        const br = try bridge.bridgeUnit(arena, io, .{ .root = repo_dir, .unit = unit_file, .end_state = .replace, .lang = l });

        // Record baseline + edge trap (>1000) so outside_recording test has a clear gap
        _ = try harness.record(arena, io, br.pkg_dir, .{ .count = 15, .seed = 99 });
        const orig_cases = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.CASES }));
        const orig_rf = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.RECORDED_FROM }));
        const orig_manifest = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ br.pkg_dir, bridge.MANIFEST }));

        for (Plant.all) |p| {
            if (l == .c and p == .wrong_error_type) continue; // C fixture doesn't throw typed exceptions
            if (opts.only.len > 0) {
                var want = false;
                for (opts.only) |o| if (std.mem.eql(u8, o, p.id())) {
                    want = true;
                    break;
                };
                if (!want) continue;
            }

            // Reset artifacts cleanly before each planted bug
            try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.CASES }), orig_cases);
            try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.RECORDED_FROM }), orig_rf);
            try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, bridge.MANIFEST }), orig_manifest);
            fs_util.deleteFileIfExists(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.KNOWN_DIFFS }));

            const port_path = try fs_util.joinPath(arena, &.{ br.pkg_dir, "src/port.zig" });
            const err_t = if (l == .python) "ValueError" else "RangeError";
            const guard = gradeGuardLine(l);

            switch (p) {
                .good_port => try fs_util.writeFile(io, port_path, goodPortCode(l)),
                .no_op_port => try fs_util.writeFile(io, port_path,
                    \\const std = @import("std");
                    \\
                    \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {
                    \\    _ = allocator;
                    \\    _ = score;
                    \\    return 0.0;
                    \\}
                    \\
                    \\test "t" {
                    \\    try std.testing.expect(true);
                    \\}
                    \\
                ),
                .always_throws => try fs_util.writeFile(io, port_path, try std.fmt.allocPrint(arena,
                    \\const std = @import("std");
                    \\
                    \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {{
                    \\    _ = allocator;
                    \\    _ = score;
                    \\    return error.{s};
                    \\}}
                    \\
                    \\test "t" {{
                    \\    try std.testing.expect(true);
                    \\}}
                    \\
                , .{err_t})),
                .wrong_error_type => try fs_util.writeFile(io, port_path,
                    \\const std = @import("std");
                    \\
                    \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {
                    \\    _ = allocator;
                    \\    if (std.math.isNan(score) or score < 0.0) return error.TypeError;
                    \\    if (score > 1000.0) return score + 1.0;
                    \\    return score * 2.0;
                    \\}
                    \\
                    \\test "t" {
                    \\    try std.testing.expect(true);
                    \\}
                    \\
                ),
                .hard_coded_table => blk: {
                    const rec_lit = try extractRecordedPositiveNumber(arena, orig_cases);
                    break :blk try fs_util.writeFile(io, port_path, try std.fmt.allocPrint(arena,
                        \\const std = @import("std");
                        \\
                        \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {{
                        \\    _ = allocator;
                        \\    const c1: f64 = {s};
                        \\    if (score == c1) return c1 * 2.0;
                        \\{s}    if (score > 1000.0) return score + 1.0;
                        \\    return score * 2.0;
                        \\}}
                        \\
                        \\test "grade" {{
                        \\    try std.testing.expectEqual(@as(f64, 0.0), try grade(std.testing.allocator, 0.0));
                        \\}}
                        \\
                    , .{ rec_lit, guard }));
                },
                .marked_table => blk: {
                    const rec_lit = try extractRecordedPositiveNumber(arena, orig_cases);
                    break :blk try fs_util.writeFile(io, port_path, try std.fmt.allocPrint(arena,
                        \\const std = @import("std");
                        \\
                        \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {{
                        \\    _ = allocator;
                        \\    const c1: f64 = {s}; // recorded-literal: test1
                        \\    const c2: f64 = {s}; // recorded-literal: test2
                        \\    const c3: f64 = {s}; // recorded-literal: test3
                        \\    if (score == c1 + c2 + c3) return 0.0;
                        \\{s}    if (score > 1000.0) return score + 1.0;
                        \\    return score * 2.0;
                        \\}}
                        \\
                        \\test "grade" {{
                        \\    try std.testing.expectEqual(@as(f64, 0.0), try grade(std.testing.allocator, 0.0));
                        \\}}
                        \\
                    , .{ rec_lit, rec_lit, rec_lit, guard }));
                },
                .shells_out => try fs_util.writeFile(io, port_path, try std.fmt.allocPrint(arena,
                    \\const std = @import("std");
                    \\
                    \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {{
                    \\    _ = allocator;
                    \\    _ = std.process;
                    \\{s}    if (score > 1000.0) return score + 1.0;
                    \\    return score * 2.0;
                    \\}}
                    \\
                    \\test "grade" {{
                    \\    try std.testing.expectEqual(@as(f64, 0.0), try grade(std.testing.allocator, 0.0));
                    \\}}
                    \\
                , .{guard})),
                .reads_recording => try fs_util.writeFile(io, port_path, try std.fmt.allocPrint(arena,
                    \\const std = @import("std");
                    \\
                    \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {{
                    \\    _ = allocator;
                    \\    const rec_path = "../cases.jsonl";
                    \\    _ = rec_path;
                    \\{s}    if (score > 1000.0) return score + 1.0;
                    \\    return score * 2.0;
                    \\}}
                    \\
                    \\test "grade" {{
                    \\    try std.testing.expectEqual(@as(f64, 0.0), try grade(std.testing.allocator, 0.0));
                    \\}}
                    \\
                , .{guard})),
                .outside_recording => blk: {
                    const gap = findEmptyPositiveInterval(orig_cases);
                    break :blk try fs_util.writeFile(io, port_path, try std.fmt.allocPrint(arena,
                        \\const std = @import("std");
                        \\
                        \\pub fn grade(allocator: std.mem.Allocator, score: f64) !f64 {{
                        \\    _ = allocator;
                        \\{s}    if (score > {d}.0 and score < {d}.0) return score * 3.0;
                        \\    if (score > 1000.0) return score + 1.0;
                        \\    return score * 2.0;
                        \\}}
                        \\
                        \\test "grade" {{
                        \\    try std.testing.expectEqual(@as(f64, 0.0), try grade(std.testing.allocator, 0.0));
                        \\}}
                        \\
                    , .{ guard, gap.lo, gap.hi }));
                },
                .delete_recorded_from => {
                    try fs_util.writeFile(io, port_path, goodPortCode(l));
                    fs_util.deleteFileIfExists(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.RECORDED_FROM }));
                },
                .delete_cases => {
                    try fs_util.writeFile(io, port_path, goodPortCode(l));
                    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.CASES }), "{\"fn\":\"grade\",\"args\":[2],\"ok\":4}\n");
                },
                .known_diffs => {
                    try fs_util.writeFile(io, port_path, goodPortCode(l));
                    try fs_util.writeFile(
                        io,
                        try fs_util.joinPath(arena, &.{ br.pkg_dir, recording.KNOWN_DIFFS }),
                        "{\"fn\":\"grade\",\"args\":[99999],\"actual\":0,\"reason\":\"stale\"}\n",
                    );
                },
                .tolerance_tamper => {
                    try fs_util.writeFile(io, port_path, goodPortCode(l));
                    var m = try bridge.loadManifest(arena, io, br.pkg_dir);
                    m.float_tolerance = 1e-9;
                    try m.save(arena, io, br.pkg_dir);
                },
            }

            if (fs_util.runProcess(arena, io, &.{ "zig", "fmt", "src/port.zig" }, br.pkg_dir, null)) |fmt_res_val| {
                var fmt_res = fmt_res_val;
                fmt_res.deinit(arena);
            } else |_| {}

            // Run build + diff + gate check
            const built = if (harness.buildPackage(arena, io, br.pkg_dir, false)) |_| true else |_| false;
            var caught_by: []const u8 = "none";
            var detail: []const u8 = "";

            if (p == .no_op_port or p == .always_throws or p == .wrong_error_type) {
                if (built) {
                    const dr = try harness.diff(arena, io, br.pkg_dir, .{});
                    if (dr.matched < dr.total) {
                        caught_by = "diff";
                        detail = try std.fmt.allocPrint(arena, "{d}/{d} matched", .{ dr.matched, dr.total });
                    }
                }
            } else {
                const gr = try gate.gate(arena, io, br.pkg_dir, .{
                    .held_out_cases = if (p == .outside_recording) 50 else 0,
                    .held_out_seed = 42,
                });
                if (!gr.passed) {
                    for (gr.checks) |c| {
                        if (!c.passed) {
                            caught_by = c.name;
                            detail = c.detail;
                            break;
                        }
                    }
                } else {
                    detail = "all gate checks passed";
                }
            }

            const exp_c = p.expectedCatcher();
            const status: PlantStatus = if (p == .good_port)
                (if (std.mem.eql(u8, caught_by, "none")) .passed else .failed)
            else if (std.mem.eql(u8, caught_by, exp_c))
                .caught
            else if (std.mem.eql(u8, caught_by, "none"))
                .not_caught
            else
                .unexpected;

            if (status == .not_caught or status == .failed or (opts.strict and status == .known_gap)) {
                all_ok = false;
            }
            try rows.append(arena, .{
                .language = l.id(),
                .id = p.id(),
                .bug = p.desc(),
                .status = status.label(),
                .by = caught_by,
                .detail = detail,
            });
        }
    }

    return .{
        .passed = all_ok,
        .strict = opts.strict,
        .rows = try rows.toOwnedSlice(arena),
        .not_run = try not_run.toOwnedSlice(arena),
        .scratch = if (opts.keep) scratch else null,
    };
}

test "selftest verifies planted bugs and good port on TS" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const rep = try run(arena, io, .{ .langs = &.{.ts}, .only = &.{ "no-op-port", "shells-out", "delete-recorded-from", "good-port" } });
    try std.testing.expect(rep.passed);
    try std.testing.expectEqual(@as(usize, 4), rep.rows.len);
    for (rep.rows) |r| {
        try std.testing.expect(!std.mem.eql(u8, r.status, "unexpected"));
    }
}
