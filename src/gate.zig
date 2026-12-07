const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");
const harness = @import("harness.zig");
const recording = @import("recording.zig");
const mismatch = @import("mismatch.zig");
const fuzz = @import("fuzz.zig");
const state = @import("state.zig");
const audit = @import("audit.zig");
const Lang = @import("lang.zig").Lang;

pub const SCHEMA = "zig-anything/gate@1";
pub const HELD_OUT_CASES: usize = 50;

pub const GateOptions = struct {
    json: bool = false,
    json_events: bool = false,
    held_out_cases: usize = HELD_OUT_CASES,
    held_out_seed: ?u64 = null,
    node_args: []const []const u8 = &.{},
    accept_known_diffs: ?usize = null,
    accept_smaller_recording: bool = false,
    accept_dropped: ?usize = null,
};

pub const CheckResult = struct {
    name: []const u8,
    passed: bool,
    skipped: bool = false,
    detail: []const u8,
    fix: ?[]const u8 = null,
};

pub const GateReport = struct {
    schema: []const u8 = SCHEMA,
    pkg_dir: []const u8,
    passed: bool,
    checks_passed: usize,
    checks_total: usize,
    comparison: []const u8,
    checks: []const CheckResult,
    notes: []const []const u8,
};

fn emitEvent(io: std.Io, gpa: std.mem.Allocator, chk: CheckResult) void {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    std.json.Stringify.value(chk, .{ .whitespace = .minified }, &aw.writer) catch return;
    aw.writer.writeByte('\n') catch return;
    fs_util.writeStdout(io, aw.written()) catch {};
}

fn isPowerOfTwoOrTenStr(s: []const u8) bool {
    const clean = std.mem.trim(u8, s, " \t_");
    const v = std.fmt.parseInt(i128, clean, 10) catch return false;
    if (v <= 0) return false;
    // Power of two
    const u: u128 = @intCast(v);
    if ((u & (u - 1)) == 0) return true;
    // Power of ten
    var p: i128 = 10;
    while (p <= v) : (p *= 10) {
        if (p == v) return true;
    }
    return false;
}

fn collectRecordedLiterals(arena: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) !struct {
    strings: std.StringHashMapUnmanaged(void),
    numbers: std.StringHashMapUnmanaged(void),
} {
    var strs = std.StringHashMapUnmanaged(void).empty;
    var nums = std.StringHashMapUnmanaged(void).empty;
    const path = try fs_util.joinPath(arena, &.{ pkg_dir, recording.CASES });
    const bytes = fs_util.readFileOrNull(arena, io, path) orelse return .{ .strings = strs, .numbers = nums };

    var it = fs_util.splitLinesIter(bytes);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const p = std.json.parseFromSlice(std.json.Value, arena, line, .{}) catch continue;
        const Walk = struct {
            fn visit(ar: std.mem.Allocator, v: std.json.Value, sm: *std.StringHashMapUnmanaged(void), nm: *std.StringHashMapUnmanaged(void)) void {
                switch (v) {
                    .string => |s| {
                        if (s.len >= 8) sm.put(ar, s, {}) catch {};
                    },
                    .integer => |n| {
                        const s = std.fmt.allocPrint(ar, "{d}", .{n}) catch return;
                        if (s.len >= 5 and !isPowerOfTwoOrTenStr(s)) nm.put(ar, s, {}) catch {};
                    },
                    .float => |f| {
                        const s = std.fmt.allocPrint(ar, "{d}", .{f}) catch return;
                        if (s.len >= 6) nm.put(ar, s, {}) catch {};
                    },
                    .array => |arr| for (arr.items) |item| visit(ar, item, sm, nm),
                    .object => |obj| for (obj.values()) |val| visit(ar, val, sm, nm),
                    else => {},
                }
            }
        };
        Walk.visit(arena, p.value, &strs, &nums);
    }
    return .{ .strings = strs, .numbers = nums };
}

fn checkPortLiteralsAndSpawns(
    arena: std.mem.Allocator,
    io: std.Io,
    pkg_dir: []const u8,
    repo_root: []const u8,
    orig_files: []const []const u8,
    port_src: []const u8,
) !struct {
    literal_hits: usize,
    marked_literals: usize,
    spawn_hits: usize,
    orig_has_spawn: bool,
    unsafe_unmarked: usize,
    stub_hits: usize,
    test_fns: usize,
    expects: usize,
    test_untracked_alloc: usize,
} {
    const rec_lits = try collectRecordedLiterals(arena, io, pkg_dir);

    var orig_buf: std.Io.Writer.Allocating = .init(arena);
    for (orig_files) |rel| {
        const full = try fs_util.joinPath(arena, &.{ repo_root, rel });
        if (fs_util.readFileOrNull(arena, io, full)) |b| {
            try orig_buf.writer.writeAll(b);
            try orig_buf.writer.writeByte('\n');
        }
    }
    const orig_all = orig_buf.written();
    const orig_has_spawn = std.mem.indexOf(u8, orig_all, "child_process") != null or
        std.mem.indexOf(u8, orig_all, "subprocess") != null or
        std.mem.indexOf(u8, orig_all, "os/exec") != null or
        std.mem.indexOf(u8, orig_all, "system(") != null or
        std.mem.indexOf(u8, orig_all, "popen(") != null;

    var literal_hits: usize = 0;
    var marked_literals: usize = 0;
    var spawn_hits: usize = 0;
    var unsafe_unmarked: usize = 0;
    var stub_hits: usize = 0;
    var test_fns: usize = 0;
    var expects: usize = 0;
    var test_untracked_alloc: usize = 0;

    var in_test = false;
    var brace_depth: usize = 0;

    var it = fs_util.splitLinesIter(port_src);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (std.mem.startsWith(u8, line, "test ")) {
            in_test = true;
            test_fns += 1;
        }
        if (in_test) {
            const is_test_comment = std.mem.startsWith(u8, line, "//");
            if (!is_test_comment) {
                if (std.mem.indexOf(u8, line, "expect") != null) expects += 1;
                if (std.mem.indexOf(u8, line, "page_allocator") != null or
                    std.mem.indexOf(u8, line, "c_allocator") != null)
                {
                    test_untracked_alloc += 1;
                }
            }
            for (line) |ch| {
                if (ch == '{') brace_depth += 1 else if (ch == '}') {
                    if (brace_depth > 0) brace_depth -= 1;
                    if (brace_depth == 0) in_test = false;
                }
            }
            continue;
        }

        const is_comment = std.mem.startsWith(u8, line, "//");
        if (!is_comment) {
            if (std.mem.indexOf(u8, line, "error.NotImplemented") != null or
                std.mem.indexOf(u8, line, "@panic(\"not implemented") != null or
                std.mem.indexOf(u8, line, "TODO") != null)
            {
                stub_hits += 1;
            }
            if (std.mem.indexOf(u8, line, "std.process") != null or
                std.mem.indexOf(u8, line, "Child") != null or
                std.mem.indexOf(u8, line, "std.c.system") != null or
                std.mem.indexOf(u8, line, "fork(") != null or
                std.mem.indexOf(u8, line, "execv") != null)
            {
                const has_spawn_mark = std.mem.indexOf(u8, line, "// SPAWNS:") != null;
                if (!has_spawn_mark or !orig_has_spawn or std.mem.indexOf(u8, line, "std.process.run") != null or std.mem.indexOf(u8, line, "std.process.spawn") != null) {
                    spawn_hits += 1;
                }
            }
            if (std.mem.indexOf(u8, line, "@ptrFromInt") != null or
                std.mem.indexOf(u8, line, "@ptrCast") != null or
                std.mem.indexOf(u8, line, "@cImport") != null or
                std.mem.indexOf(u8, line, "asm ") != null)
            {
                if (std.mem.indexOf(u8, line, "// SAFETY:") == null) {
                    unsafe_unmarked += 1;
                }
            }

            // Scan quoted string literals >= 8 chars matching recorded cases
            const has_lit_mark = std.mem.indexOf(u8, line, "// recorded-literal:") != null;
            var pos: usize = 0;
            while (std.mem.indexOfScalarPos(u8, line, pos, '"')) |q1| {
                const q2 = std.mem.indexOfScalarPos(u8, line, q1 + 1, '"') orelse break;
                const s = line[q1 + 1 .. q2];
                if (s.len >= 8 and rec_lits.strings.contains(s) and std.mem.indexOf(u8, orig_all, s) == null) {
                    if (has_lit_mark) {
                        marked_literals += 1;
                        if (marked_literals > 2) literal_hits += 1;
                    } else {
                        literal_hits += 1;
                    }
                }
                pos = q2 + 1;
            }

            // Scan numeric tokens >= 5 chars matching recorded cases
            var i: usize = 0;
            while (i < line.len) {
                if (std.ascii.isDigit(line[i]) and (i == 0 or !std.ascii.isAlphanumeric(line[i - 1]))) {
                    var j = i;
                    while (j < line.len and (std.ascii.isDigit(line[j]) or line[j] == '.')) : (j += 1) {}
                    const tok = line[i..j];
                    if (tok.len >= 5 and !isPowerOfTwoOrTenStr(tok) and rec_lits.numbers.contains(tok) and std.mem.indexOf(u8, orig_all, tok) == null) {
                        if (has_lit_mark) {
                            marked_literals += 1;
                            if (marked_literals > 2) literal_hits += 1;
                        } else {
                            literal_hits += 1;
                        }
                    }
                    i = j;
                } else {
                    i += 1;
                }
            }
        }
    }

    return .{
        .literal_hits = literal_hits,
        .marked_literals = marked_literals,
        .spawn_hits = spawn_hits,
        .orig_has_spawn = orig_has_spawn,
        .unsafe_unmarked = unsafe_unmarked,
        .stub_hits = stub_hits,
        .test_fns = test_fns,
        .expects = expects,
        .test_untracked_alloc = test_untracked_alloc,
    };
}

fn scanRuntimeEscape(arena: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) !?[]const u8 {
    const src_dir_p = try fs_util.joinPath(arena, &.{ pkg_dir, "src" });
    var dir = fs_util.cwd().openDir(io, src_dir_p, .{ .iterate = true }) catch return null;
    defer dir.close(io);
    var walker = try dir.walk(arena);
    defer walker.deinit();

    while (try walker.next(io)) |entry| {
        if (entry.kind != .file) continue;
        if (!std.mem.endsWith(u8, entry.basename, ".zig")) continue;
        const is_ffi = std.mem.eql(u8, entry.basename, "ffi.zig");
        if (is_ffi) continue;
        const full = try fs_util.joinPath(arena, &.{ src_dir_p, entry.path });
        const bytes = fs_util.readFileOrNull(arena, io, full) orelse continue;

        if (std.mem.indexOf(u8, bytes, "std.process") != null or
            std.mem.indexOf(u8, bytes, "std.DynLib") != null)
        {
            return try std.fmt.allocPrint(arena, "{s} references runtime process/DynLib API", .{entry.path});
        }
        var lit = fs_util.splitLinesIter(bytes);
        while (lit.next()) |raw_line| {
            const trimmed = std.mem.trim(u8, raw_line, " \t\r");
            if (std.mem.startsWith(u8, trimmed, "//")) continue;
            if (std.mem.indexOf(u8, trimmed, "cases.jsonl") != null or
                std.mem.indexOf(u8, trimmed, "known-diffs.jsonl") != null or
                std.mem.indexOf(u8, trimmed, "recorded-from.json") != null)
            {
                return try std.fmt.allocPrint(arena, "{s} references recording file (cases.jsonl / known-diffs.jsonl / recorded-from.json)", .{entry.path});
            }
        }
        if (std.mem.indexOf(u8, bytes, "@embedFile(") != null and
            (std.mem.indexOf(u8, bytes, "cases.jsonl") != null or
                std.mem.indexOf(u8, bytes, "..") != null or
                std.mem.indexOf(u8, bytes, ".ts") != null or
                std.mem.indexOf(u8, bytes, ".py") != null))
        {
            return try std.fmt.allocPrint(arena, "{s} uses @embedFile referencing recording or external source", .{entry.path});
        }
        if (std.mem.indexOf(u8, bytes, "@import(\"..") != null) {
            return try std.fmt.allocPrint(arena, "{s} imports outside crate src/", .{entry.path});
        }
    }
    return null;
}

fn readSizeOverride(arena: std.mem.Allocator, io: std.Io, repo_root: []const u8, unit_id: []const u8) ?struct {
    max_mult: usize,
    adr: []const u8,
    reason: []const u8,
} {
    const dec_path = fs_util.joinPath(arena, &.{ repo_root, "zig/obligations-decisions.toml" }) catch return null;
    const text = fs_util.readFileOrNull(arena, io, dec_path) orelse return null;

    var cur_in_size = false;
    var adr: []const u8 = "";
    var reason: []const u8 = "";
    var unit: []const u8 = "";
    var max_mult: usize = 0;

    var it = fs_util.splitLinesIter(text);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0 or line[0] == '#') continue;
        if (std.mem.eql(u8, line, "[[size]]")) {
            if (cur_in_size and std.mem.eql(u8, unit, unit_id) and max_mult > 3) {
                return .{ .max_mult = max_mult, .adr = adr, .reason = reason };
            }
            cur_in_size = true;
            adr = "";
            reason = "";
            unit = "";
            max_mult = 0;
            continue;
        } else if (line[0] == '[') {
            if (cur_in_size and std.mem.eql(u8, unit, unit_id) and max_mult > 3) {
                return .{ .max_mult = max_mult, .adr = adr, .reason = reason };
            }
            cur_in_size = false;
            continue;
        }
        if (!cur_in_size) continue;
        if (std.mem.indexOfScalar(u8, line, '=')) |eq| {
            const k = std.mem.trim(u8, line[0..eq], " \t");
            const v = std.mem.trim(u8, line[eq + 1 ..], " \t\"");
            if (std.mem.eql(u8, k, "adr")) adr = v else if (std.mem.eql(u8, k, "reason")) reason = v else if (std.mem.eql(u8, k, "unit")) unit = v else if (std.mem.eql(u8, k, "max")) max_mult = std.fmt.parseInt(usize, v, 10) catch 0;
        }
    }
    if (cur_in_size and std.mem.eql(u8, unit, unit_id) and max_mult > 3) {
        return .{ .max_mult = max_mult, .adr = adr, .reason = reason };
    }
    return null;
}

pub fn gate(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, opts: GateOptions) !GateReport {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const repo_root = try m.resolveRoot(arena, io, pkg_dir);
    const port_path = try fs_util.joinPath(arena, &.{ pkg_dir, "src/port.zig" });
    const port_src = try fs_util.readFileAlloc(arena, io, port_path);

    var checks: std.ArrayList(CheckResult) = .empty;
    var notes: std.ArrayList([]const u8) = .empty;

    const addChk = struct {
        fn push(ar: std.mem.Allocator, i: std.Io, list: *std.ArrayList(CheckResult), json_ev: bool, c: CheckResult) !void {
            try list.append(ar, c);
            if (json_ev) emitEvent(i, ar, c);
        }
    }.push;

    // 1. fmt
    {
        var r = try fs_util.runProcess(arena, io, &.{ "zig", "fmt", "--check", "src/port.zig" }, pkg_dir, null);
        defer r.deinit(arena);
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "fmt",
            .passed = r.ok(),
            .detail = if (r.ok()) "zig fmt --check passed" else "src/port.zig needs formatting",
            .fix = if (r.ok()) null else "zig fmt src/port.zig",
        });
    }

    // 2. build
    {
        const build_ok = if (harness.buildPackage(arena, io, pkg_dir, false)) |_| true else |_| false;
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "build",
            .passed = build_ok,
            .detail = if (build_ok) "zig build succeeded" else "zig build failed",
            .fix = if (build_ok) null else "zig-anything build",
        });
    }

    const scan = try checkPortLiteralsAndSpawns(arena, io, pkg_dir, repo_root, m.files, port_src);

    // 3. tests (zig build test + non-regression against .zig-anything/tests.json)
    {
        var tr = try fs_util.runProcess(arena, io, &.{ "zig", "build", "test" }, pkg_dir, null);
        defer tr.deinit(arena);
        var ok_tests = tr.ok();
        var detail: []const u8 = if (ok_tests)
            try std.fmt.allocPrint(arena, "{d} test blocks, {d} assertions", .{ scan.test_fns, scan.expects })
        else
            "zig build test failed";

        if (ok_tests) {
            if (state.readStateFile(arena, io, pkg_dir, state.TESTS_FILE)) |prev_bytes| {
                const PrevT = struct { tests: usize = 0, expects: usize = 0 };
                if (std.json.parseFromSlice(PrevT, arena, prev_bytes, .{ .ignore_unknown_fields = true })) |pt| {
                    if (scan.test_fns < pt.value.tests or scan.expects < pt.value.expects) {
                        ok_tests = false;
                        detail = try std.fmt.allocPrint(arena, "tests/assertions dropped ({d}/{d} < {d}/{d})", .{ scan.test_fns, scan.expects, pt.value.tests, pt.value.expects });
                    }
                } else |_| {}
            }
        }
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "tests",
            .passed = ok_tests,
            .detail = detail,
            .fix = if (ok_tests) null else "restore failing tests or delete .zig-anything/tests.json if intended",
        });
        if (scan.test_untracked_alloc > 0) {
            try notes.append(arena, "test block uses page_allocator/c_allocator; prefer std.testing.allocator (DebugAllocator) to catch leaks and double-frees");
        }
    }

    // 4. stubs
    try addChk(arena, io, &checks, opts.json_events, .{
        .name = "stubs",
        .passed = scan.stub_hits == 0,
        .detail = if (scan.stub_hits == 0) "no stubs or TODO markers" else try std.fmt.allocPrint(arena, "{d} stub/TODO markers remain", .{scan.stub_hits}),
        .fix = if (scan.stub_hits == 0) null else "implement every stub in src/port.zig",
    });

    // 5. unsafe
    try addChk(arena, io, &checks, opts.json_events, .{
        .name = "unsafe",
        .passed = scan.unsafe_unmarked == 0,
        .detail = if (scan.unsafe_unmarked == 0) "no unmarked unsafe casts/pointers/asm" else try std.fmt.allocPrint(arena, "{d} unsafe constructs without `// SAFETY:`", .{scan.unsafe_unmarked}),
        .fix = if (scan.unsafe_unmarked == 0) null else "remove unsafe operation or document `// SAFETY: <why>` (wrap mature C libs via @cImport + build.zig)",
    });

    // 6. literals
    {
        const lit_ok = scan.literal_hits == 0;
        if (scan.marked_literals > 0) {
            try notes.append(arena, try std.fmt.allocPrint(arena, "{d} // recorded-literal marks used", .{scan.marked_literals}));
        }
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "literals",
            .passed = lit_ok,
            .detail = if (lit_ok)
                "no hardcoded recorded tables"
            else
                try std.fmt.allocPrint(arena, "{d} recorded literals hardcoded in src/port.zig", .{scan.literal_hits}),
            .fix = if (lit_ok) null else "compute results instead of embedding recorded cases",
        });
    }

    // 7. spawns
    try addChk(arena, io, &checks, opts.json_events, .{
        .name = "spawns",
        .passed = scan.spawn_hits == 0,
        .detail = if (scan.spawn_hits == 0) "no child process spawning" else "port spawns external processes",
        .fix = if (scan.spawn_hits == 0) null else "remove std.process / Child calls from src/port.zig",
    });

    // 8. runtime
    {
        const rt_err = try scanRuntimeEscape(arena, io, pkg_dir);
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "runtime",
            .passed = rt_err == null,
            .detail = rt_err orelse "no runtime escape or external @embedFile/@import",
            .fix = if (rt_err == null) null else "keep port self-contained inside src/port.zig",
        });
    }

    // 9. recording
    var vr = try recording.verifyRecording(
        arena,
        io,
        pkg_dir,
        repo_root,
        m.files,
        .{ .float_tolerance = m.float_tolerance, .ignore_key_order = m.ignore_key_order, .messages = m.messages },
        m.legacy_recording,
        opts.accept_dropped,
    );
    defer vr.deinit(arena);
    var rec_ok = vr.ok();
    var rec_detail: []const u8 = vr.message;
    if (vr.status == .legacy_recording) {
        try notes.append(arena, "legacy recording: recorded-from.json skipped by manifest");
    }
    if (rec_ok and !opts.accept_smaller_recording) {
        if (state.readStateFile(arena, io, pkg_dir, state.LAST_GATE)) |lg_bytes| {
            const PrevG = struct { cases: usize = 0 };
            if (std.json.parseFromSlice(PrevG, arena, lg_bytes, .{ .ignore_unknown_fields = true })) |pg| {
                if (vr.current_cases < pg.value.cases) {
                    rec_ok = false;
                    rec_detail = try std.fmt.allocPrint(arena, "recording shrank since last gate ({d} < {d}); pass --accept-smaller-recording", .{ vr.current_cases, pg.value.cases });
                }
            } else |_| {}
        }
    }
    try addChk(arena, io, &checks, opts.json_events, .{
        .name = "recording",
        .passed = rec_ok,
        .detail = rec_detail,
        .fix = if (rec_ok) null else "run `zig-anything record` without modifying cases.jsonl",
    });

    // 10. error-paths
    {
        const l = Lang.fromStr(m.lang) orelse .ts;
        var orig_err_paths: usize = 0;
        for (m.files) |rel| {
            const full = try fs_util.joinPath(arena, &.{ repo_root, rel });
            if (fs_util.readFileOrNull(arena, io, full)) |src| {
                const pf = try @import("parser.zig").parseSource(arena, l, rel, src);
                orig_err_paths += pf.error_paths.len;
            }
        }
        var rec_err_cases: usize = 0;
        const cases_bytes = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ pkg_dir, recording.CASES })) orelse "";
        var cit = fs_util.splitLinesIter(cases_bytes);
        while (cit.next()) |line| {
            if (std.mem.indexOf(u8, line, "\"err\":") != null) rec_err_cases += 1;
        }
        const ep_ok = orig_err_paths == 0 or rec_err_cases > 0;
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "error-paths",
            .passed = ep_ok,
            .detail = if (ep_ok)
                try std.fmt.allocPrint(arena, "{d} error cases recorded ({d} error paths in original)", .{ rec_err_cases, orig_err_paths })
            else
                try std.fmt.allocPrint(arena, "original has {d} error paths but 0 failing cases recorded", .{orig_err_paths}),
            .fix = if (ep_ok) null else "add failing inputs via `zig-anything record --inputs ...`",
        });
    }

    // 11. behavior (diff 100%)
    const diff_res = try harness.diff(arena, io, pkg_dir, .{ .accept_dropped = opts.accept_dropped });
    const beh_ok = diff_res.matched == diff_res.total and diff_res.total > 0;
    try addChk(arena, io, &checks, opts.json_events, .{
        .name = "behavior",
        .passed = beh_ok,
        .detail = try std.fmt.allocPrint(arena, "{d}/{d} cases match ({s})", .{ diff_res.matched, diff_res.total, diff_res.comparison }),
        .fix = if (beh_ok) null else "run `zig-anything diff` and fix mismatches in src/port.zig",
    });

    // 12. accepted-diffs
    {
        const known = try mismatch.loadKnownDiffs(arena, io, pkg_dir);
        const total_kd = known.len;
        var kd_ok = true;
        var kd_detail: []const u8 = "no accepted known differences";
        if (total_kd > 0) {
            const tenth = @max(@as(usize, 1), diff_res.total / 10);
            if (total_kd > tenth and (opts.accept_known_diffs orelse 0) < total_kd) {
                kd_ok = false;
                kd_detail = try std.fmt.allocPrint(arena, "{d} known-diffs (>10% of cases); pass --accept-known-diffs {d}", .{ total_kd, total_kd });
            } else if (diff_res.known_diffs_applied == 0 and total_kd > 0) {
                kd_ok = false;
                kd_detail = "known-diffs.jsonl contains entries that no longer differ; remove stale entries";
            } else {
                kd_detail = try std.fmt.allocPrint(arena, "{d} known-diffs verified", .{total_kd});
            }
        }
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "accepted-diffs",
            .passed = kd_ok,
            .detail = kd_detail,
            .fix = if (kd_ok) null else "review known-diffs.jsonl",
        });
    }

    // 13. size
    {
        var port_lines: usize = 0;
        var pit = fs_util.splitLinesIter(port_src);
        while (pit.next()) |_| port_lines += 1;
        const base_orig = if (m.orig_lines > 0) m.orig_lines else 20;
        var max_lines = base_orig * 3 + 50;
        var sz_note: []const u8 = "";
        if (port_lines > max_lines) {
            if (readSizeOverride(arena, io, repo_root, m.unit)) |ov| {
                max_lines = base_orig * ov.max_mult + 50;
                sz_note = try std.fmt.allocPrint(arena, " (allowed up to {d}x by {s}: {s})", .{ ov.max_mult, ov.adr, ov.reason });
                try notes.append(arena, sz_note);
            }
        }
        const sz_ok = port_lines <= max_lines;
        try addChk(arena, io, &checks, opts.json_events, .{
            .name = "size",
            .passed = sz_ok,
            .detail = try std.fmt.allocPrint(arena, "{d} lines <= {d} limit{s}", .{ port_lines, max_lines, sz_note }),
            .fix = if (sz_ok) null else "simplify src/port.zig or record a [[size]] ADR decision",
        });
    }

    // 14. held-out
    {
        const l = Lang.fromStr(m.lang) orelse .ts;
        if (opts.held_out_cases == 0) {
            try notes.append(arena, "held-out check turned off (--held-out-cases 0)");
            try addChk(arena, io, &checks, opts.json_events, .{
                .name = "held-out",
                .passed = true,
                .skipped = true,
                .detail = "skipped (--held-out-cases 0)",
            });
        } else if (l != .ts and l != .python and l != .c) {
            try addChk(arena, io, &checks, opts.json_events, .{
                .name = "held-out",
                .passed = true,
                .skipped = true,
                .detail = try std.fmt.allocPrint(arena, "skipped for {s}", .{m.lang}),
            });
        } else {
            const hseed = opts.held_out_seed orelse blk: {
                const ns = std.Io.Clock.real.now(io).toNanoseconds();
                break :blk @as(u64, @truncate(@as(u96, @bitCast(ns)))) ^ 0x5eed_cafe_1234;
            };
            const fz = try harness.runFuzz(arena, io, pkg_dir, .{
                .cases = opts.held_out_cases,
                .seed = hseed,
                .node_args = opts.node_args,
            });
            const ho_ok = fz.mismatches == 0 and fz.tested > 0;
            try addChk(arena, io, &checks, opts.json_events, .{
                .name = "held-out",
                .passed = ho_ok,
                .detail = if (ho_ok)
                    try std.fmt.allocPrint(arena, "{d} held-out inputs matched (seed {d})", .{ fz.tested, hseed })
                else
                    try std.fmt.allocPrint(arena, "{d}/{d} held-out inputs failed (replay: `zig-anything gate --held-out-seed {d}`)", .{ fz.mismatches, fz.tested, hseed }),
                .fix = if (ho_ok) null else try std.fmt.allocPrint(arena, "zig-anything fuzz --seed {d}", .{hseed}),
            });
        }
    }

    var passed_cnt: usize = 0;
    var failed_names: std.ArrayList([]const u8) = .empty;
    for (checks.items) |c| {
        if (c.passed) passed_cnt += 1 else try failed_names.append(arena, c.name);
    }
    const all_passed = failed_names.items.len == 0;

    if (all_passed) {
        const tests_json = try std.fmt.allocPrint(arena, "{{\"tests\":{d},\"expects\":{d}}}\n", .{ scan.test_fns, scan.expects });
        try state.saveStateFile(arena, io, pkg_dir, state.TESTS_FILE, tests_json);
    }

    const last_gate_json = try std.fmt.allocPrint(
        arena,
        "{{\"schema\":\"{s}\",\"passed\":{},\"cases\":{d},\"checks_passed\":{d},\"checks_total\":{d}}}\n",
        .{ SCHEMA, all_passed, vr.current_cases, passed_cnt, checks.items.len },
    );
    try state.saveStateFile(arena, io, pkg_dir, state.LAST_GATE, last_gate_json);

    try audit.appendEntry(arena, io, repo_root, .{
        .action = "gate",
        .unit = m.unit,
        .pkg = m.name,
        .cases = .{ .matched = diff_res.matched, .total = diff_res.total },
        .gate = .{
            .passed = all_passed,
            .checks_passed = passed_cnt,
            .checks = checks.items.len,
            .failed = failed_names.items,
        },
        .notes = notes.items,
    });

    return .{
        .pkg_dir = pkg_dir,
        .passed = all_passed,
        .checks_passed = passed_cnt,
        .checks_total = checks.items.len,
        .comparison = diff_res.comparison,
        .checks = try checks.toOwnedSlice(arena),
        .notes = try notes.toOwnedSlice(arena),
    };
}

test "gate catches stubs and literal tables, passes clean port" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const tmp = try std.fmt.allocPrint(arena, ".zig-cache/test-gate-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer fs_util.deleteTreeIfExists(io, tmp);

    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "package.json" }), "{\"name\":\"gdemo\"}\n");
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "half.ts" }),
        \\export function half(x: number): number {
        \\  return x / 2;
        \\}
    );

    const br = try bridge.bridgeUnit(arena, io, .{ .root = tmp, .unit = "half.ts", .end_state = .replace });
    _ = try harness.record(arena, io, br.pkg_dir, .{ .count = 12 });

    // 1. Clean formatted port should pass all checks
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, "src/port.zig" }),
        \\const std = @import("std");
        \\
        \\pub fn half(allocator: std.mem.Allocator, x: f64) !f64 {
        \\    _ = allocator;
        \\    return x / 2.0;
        \\}
        \\
        \\test "half" {
        \\    try std.testing.expectEqual(@as(f64, 5.0), try half(std.testing.allocator, 10.0));
        \\}
        \\
    );
    const g1 = try gate(arena, io, br.pkg_dir, .{ .held_out_cases = 10, .held_out_seed = 77 });
    try std.testing.expect(g1.passed);

    // 2. Stub fails stubs check
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, "src/port.zig" }),
        \\const std = @import("std");
        \\
        \\pub fn half(allocator: std.mem.Allocator, x: f64) !f64 {
        \\    _ = allocator;
        \\    _ = x;
        \\    return error.NotImplemented;
        \\}
        \\
        \\test "half" {
        \\    try std.testing.expect(true);
        \\}
        \\
    );
    const g2 = try gate(arena, io, br.pkg_dir, .{ .held_out_cases = 0 });
    try std.testing.expect(!g2.passed);

    // 3. Untracked page_allocator inside test block triggers DebugAllocator advisory note
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, "src/port.zig" }),
        \\const std = @import("std");
        \\
        \\pub fn half(allocator: std.mem.Allocator, x: f64) !f64 {
        \\    _ = allocator;
        \\    return x / 2.0;
        \\}
        \\
        \\test "half" {
        \\    const b = try std.heap.page_allocator.alloc(u8, 4);
        \\    std.heap.page_allocator.free(b);
        \\    try std.testing.expectEqual(@as(f64, 5.0), try half(std.testing.allocator, 10.0));
        \\}
        \\
    );
    const g3 = try gate(arena, io, br.pkg_dir, .{ .held_out_cases = 0 });
    try std.testing.expect(g3.passed);
    try std.testing.expect(g3.notes.len > 0);
}
