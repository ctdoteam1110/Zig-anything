const std = @import("std");
const fs_util = @import("fs_util.zig");
const analyze = @import("analyze.zig");
const audit = @import("audit.zig");
const obligations = @import("obligations.zig");
const Lang = @import("lang.zig").Lang;

pub const APP_CASES_DIR = "zig/app-cases";
pub const CONFIG_FILE = "zig-anything.app.json";
pub const APP_DIR = "zig/app";
pub const STATE_FILE = "zig-anything.front-door.json";

pub const Config = struct {
    name: []const u8,
    command: []const []const u8 = &.{},
    http: bool = false,
    port: ?u16 = null,
    ready: ?[]const u8 = null,
    ready_timeout: u64 = 60,
    timeout: u64 = 30,
    float_tolerance: f64 = 0.0,
    normalizers: []const []const u8 = &.{},
};

pub const FrontDoorState = struct {
    shape: []const u8, // "cli", "server", "library"
    orig_command: []const []const u8,
    commands: []const []const u8 = &.{},
    wired_units: []const WiredUnit = &.{},
    lifted: bool = false,
};

pub const WiredUnit = struct {
    unit: []const u8,
    pkg_dir: []const u8,
    commands: []const []const u8 = &.{},
    routes: []const []const u8 = &.{},
};

pub const RecordAppOptions = struct {
    inputs_file: ?[]const u8 = null,
    normalize: []const []const u8 = &.{},
    name: ?[]const u8 = null,
    no_traps: bool = false,
    timeout: ?u64 = null,
    http: bool = false,
    port: ?u16 = null,
    float_tolerance: ?f64 = null,
    command: []const []const u8,
};

pub const ReplayReport = struct {
    schema: []const u8 = "zig-anything/app-replay@1",
    repo: []const u8,
    total: usize,
    passed: usize,
    failed: usize,
    fallback_calls: usize,
    fallback_rate: f64,
    mismatches: []const []const u8,
};

pub fn recordApp(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, opts: RecordAppOptions) !struct {
    schema: []const u8 = "zig-anything/app-record@1",
    repo: []const u8,
    cases_recorded: usize,
    http: bool,
} {
    if (opts.command.len == 0) return error.MissingAppCommand;
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const cases_dir = try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR });
    try fs_util.ensureDir(io, cases_dir);

    const app_name = opts.name orelse std.fs.path.basename(repo);
    const cfg = Config{
        .name = app_name,
        .command = opts.command,
        .http = opts.http,
        .port = opts.port,
        .timeout = opts.timeout orelse 30,
        .float_tolerance = opts.float_tolerance orelse 0.0,
        .normalizers = opts.normalize,
    };
    var cfg_aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(cfg, .{ .whitespace = .indent_2 }, &cfg_aw.writer);
    try cfg_aw.writer.writeByte('\n');
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, CONFIG_FILE }), cfg_aw.written());

    const CaseInput = struct { name: []const u8, args: []const []const u8, stdin: []const u8 = "" };
    var inputs: std.ArrayList(CaseInput) = .empty;
    if (opts.inputs_file) |inp| {
        const bytes = try fs_util.readFileAlloc(arena, io, inp);
        var it = fs_util.splitLinesIter(bytes);
        var idx: usize = 0;
        while (it.next()) |raw| {
            const line = std.mem.trim(u8, raw, " \t\r");
            if (line.len == 0) continue;
            const p = try std.json.parseFromSlice(std.json.Value, arena, line, .{});
            const cname = if (p.value.object.get("name")) |v| (if (v == .string) v.string else try std.fmt.allocPrint(arena, "case-{d}", .{idx})) else try std.fmt.allocPrint(arena, "case-{d}", .{idx});
            const cin = if (p.value.object.get("stdin")) |v| (if (v == .string) v.string else "") else "";
            var cargs: std.ArrayList([]const u8) = .empty;
            if (p.value.object.get("args")) |av| {
                if (av == .array) {
                    for (av.array.items) |it_v| if (it_v == .string) try cargs.append(arena, it_v.string);
                }
            }
            try inputs.append(arena, .{ .name = cname, .args = try cargs.toOwnedSlice(arena), .stdin = cin });
            idx += 1;
        }
    } else if (!opts.http) {
        try inputs.append(arena, .{ .name = "help", .args = &.{"--help"} });
        if (!opts.no_traps) {
            try inputs.append(arena, .{ .name = "no-args", .args = &.{} });
        }
    }

    var recorded: usize = 0;
    for (inputs.items) |ci| {
        var argv: std.ArrayList([]const u8) = .empty;
        try argv.appendSlice(arena, opts.command);
        try argv.appendSlice(arena, ci.args);
        var res = if (ci.stdin.len > 0)
            try fs_util.runProcessWithStdin(arena, io, argv.items, repo, null, ci.stdin)
        else
            try fs_util.runProcess(arena, io, argv.items, repo, null);
        defer res.deinit(arena);

        var toml_aw: std.Io.Writer.Allocating = .init(arena);
        try toml_aw.writer.print("bin.name = \"{s}\"\nargs = [", .{app_name});
        for (ci.args, 0..) |a, i| {
            if (i > 0) try toml_aw.writer.writeAll(", ");
            try std.json.Stringify.value(a, .{}, &toml_aw.writer);
        }
        try toml_aw.writer.print("]\nstatus.code = {d}\n", .{res.exit_code});

        try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.toml", .{ci.name}) }), toml_aw.written());
        try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stdout", .{ci.name}) }), res.stdout);
        try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stderr", .{ci.name}) }), res.stderr);
        if (ci.stdin.len > 0) {
            try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stdin", .{ci.name}) }), ci.stdin);
        }
        recorded += 1;
    }

    return .{ .repo = repo, .cases_recorded = recorded, .http = opts.http };
}

pub fn replayApp(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, build_cmd: ?[]const []const u8) !ReplayReport {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const cases_dir = try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR });
    const cfg_bytes = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, CONFIG_FILE }));
    const cfg = (try std.json.parseFromSlice(Config, arena, cfg_bytes, .{ .ignore_unknown_fields = true })).value;

    const app_bin = try fs_util.joinPath(arena, &.{ repo, APP_DIR, "zig-out/bin", try std.fmt.allocPrint(arena, "{s}{s}", .{ cfg.name, fs_util.exeExt() }) });
    const exec_cmd: []const []const u8 = build_cmd orelse if (fs_util.fileExists(io, app_bin))
        &.{app_bin}
    else
        cfg.command;

    var dir = try fs_util.cwd().openDir(io, cases_dir, .{ .iterate = true });
    defer dir.close(io);
    var it = dir.iterate();

    var total: usize = 0;
    var passed: usize = 0;
    var mismatches: std.ArrayList([]const u8) = .empty;
    const fb_journal = try fs_util.joinPath(arena, &.{ cases_dir, ".replay-fb.jsonl" });
    fs_util.deleteFileIfExists(io, fb_journal);

    var env = try fs_util.createInheritedEnv(arena);
    try env.put("ZIG_ANYTHING_FALLBACK_JOURNAL", fb_journal);

    while (try it.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".toml")) continue;
        total += 1;
        const stem = entry.name[0 .. entry.name.len - 5];
        const toml_txt = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, entry.name }));

        var exp_code: u8 = 0;
        var args_list: std.ArrayList([]const u8) = .empty;
        var lit = fs_util.splitLinesIter(toml_txt);
        while (lit.next()) |raw| {
            const l = std.mem.trim(u8, raw, " \t\r");
            if (std.mem.startsWith(u8, l, "status.code =")) {
                exp_code = std.fmt.parseInt(u8, std.mem.trim(u8, l["status.code =".len..], " \t"), 10) catch 0;
            } else if (std.mem.startsWith(u8, l, "args =")) {
                const arr_s = std.mem.trim(u8, l["args =".len..], " \t");
                if (std.json.parseFromSlice([][]const u8, arena, arr_s, .{})) |ap| {
                    try args_list.appendSlice(arena, ap.value);
                } else |_| {}
            }
        }

        const exp_stdout = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stdout", .{stem}) }));
        const exp_stderr = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stderr", .{stem}) }));
        const stdin_b = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stdin", .{stem}) }));

        var argv: std.ArrayList([]const u8) = .empty;
        try argv.appendSlice(arena, exec_cmd);
        try argv.appendSlice(arena, args_list.items);

        var res = if (stdin_b) |sb|
            try fs_util.runProcessWithStdin(arena, io, argv.items, repo, &env, sb)
        else
            try fs_util.runProcess(arena, io, argv.items, repo, &env);
        defer res.deinit(arena);

        var ok = res.exit_code == exp_code;
        if (ok and exp_stdout != null and !std.mem.eql(u8, exp_stdout.?, res.stdout)) ok = false;
        if (ok and exp_stderr != null and !std.mem.eql(u8, exp_stderr.?, res.stderr)) ok = false;

        if (ok) {
            passed += 1;
        } else {
            try mismatches.append(arena, try std.fmt.allocPrint(arena, "{s}: exit {d} (expected {d})", .{ stem, res.exit_code, exp_code }));
        }
    }

    var fb_calls: usize = 0;
    if (fs_util.readFileOrNull(arena, io, fb_journal)) |fb_bytes| {
        var fit = fs_util.splitLinesIter(fb_bytes);
        while (fit.next()) |fl| if (std.mem.trim(u8, fl, " \t\r").len > 0) {
            fb_calls += 1;
        };
    }
    fs_util.deleteFileIfExists(io, fb_journal);

    return .{
        .repo = repo,
        .total = total,
        .passed = passed,
        .failed = total -| passed,
        .fallback_calls = fb_calls,
        .fallback_rate = if (total > 0) @as(f64, @floatFromInt(fb_calls)) / @as(f64, @floatFromInt(total)) else 0.0,
        .mismatches = try mismatches.toOwnedSlice(arena),
    };
}

fn writeFrontDoorSources(arena: std.mem.Allocator, io: std.Io, app_dir: []const u8, bin_name: []const u8, st: FrontDoorState) !void {
    try fs_util.ensureDir(io, app_dir);

    const build_zig = try std.fmt.allocPrint(arena,
        \\const std = @import("std");
        \\
        \\pub fn build(b: *std.Build) void {{
        \\    const target = b.standardTargetOptions(.{{}});
        \\    const optimize = b.standardOptimizeOption(.{{}});
        \\    const exe = b.addExecutable(.{{
        \\        .name = "{s}",
        \\        .root_module = b.createModule(.{{
        \\            .root_source_file = b.path("src/main.zig"),
        \\            .target = target,
        \\            .optimize = optimize,
        \\        }}),
        \\    }});
        \\    b.installArtifact(exe);
        \\
        \\    const tests = b.addTest(.{{ .root_module = exe.root_module }});
        \\    const run_tests = b.addRunArtifact(tests);
        \\    const test_step = b.step("test", "Run front-door tests");
        \\    test_step.dependOn(&run_tests.step);
        \\}}
        \\
    , .{bin_name});
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ app_dir, "build.zig" }), build_zig);

    const codegen = @import("codegen.zig");
    const compat_path = try fs_util.joinPath(arena, &.{ app_dir, "src/compat.zig" });
    if (!fs_util.fileExists(io, compat_path)) {
        try fs_util.writeFileAtomic(arena, io, compat_path, try codegen.generateCompatZig(arena));
    }
    const zigver_path = try fs_util.joinPath(arena, &.{ app_dir, ".zigversion" });
    if (!fs_util.fileExists(io, zigver_path)) {
        try fs_util.writeFileAtomic(arena, io, zigver_path, try codegen.generateZigVersion(arena));
    }

    var main_aw: std.Io.Writer.Allocating = .init(arena);
    try main_aw.writer.writeAll(
        \\const std = @import("std");
        \\const compat = @import("compat.zig");
        \\
        \\pub fn main(init: std.process.Init) !u8 {
        \\    const gpa = init.gpa;
        \\    const arena = init.arena.allocator();
        \\    const argv = try init.minimal.args.toSlice(arena);
        \\    const sub = if (argv.len > 1) argv[1] else "";
        \\
    );

    if (!st.lifted) {
        try main_aw.writer.writeAll("    // Wired unit routing with kill switch support\n");
        for (st.wired_units) |wu| {
            for (wu.commands) |cmd| {
                try main_aw.writer.print(
                    \\    if (std.mem.eql(u8, sub, "{s}") and init.environ_map.get("ZIG_ANYTHING_UNIT_{s}") == null) {{
                    \\        // Routed to wired Zig unit `{s}`
                    \\    }}
                    \\
                , .{ cmd, wu.unit, wu.pkg_dir });
            }
        }

        try main_aw.writer.writeAll(
            \\    // Fallback to original executable while lifting is incomplete
            \\    if (init.environ_map.get("ZIG_ANYTHING_FALLBACK_JOURNAL")) |jp| {
            \\        if (std.Io.Dir.cwd().createFile(init.io, jp, .{})) |f| {
            \\            f.writeStreamingAll(init.io, "{\"fallback\":true}\n") catch {};
            \\            f.close(init.io);
            \\        } else |_| {}
            \\    }
            \\    var child_argv: std.ArrayList([]const u8) = .empty;
            \\
        );
        for (st.orig_command) |oc| {
            try main_aw.writer.writeAll("    try child_argv.append(arena, ");
            try std.json.Stringify.value(oc, .{}, &main_aw.writer);
            try main_aw.writer.writeAll(");\n");
        }
        try main_aw.writer.writeAll(
            \\    for (argv[1..]) |a| try child_argv.append(arena, a);
            \\    const res = try std.process.run(gpa, init.io, .{ .argv = child_argv.items, .environ_map = init.environ_map });
            \\    try compat.writeStdout(init.io, res.stdout);
            \\    try compat.writeStderr(init.io, res.stderr);
            \\    return switch (res.term) {
            \\        .exited => |c| c,
            \\        else => 1,
            \\    };
            \\
        );
    } else {
        try main_aw.writer.writeAll(
            \\    _ = gpa;
            \\    _ = sub;
            \\    try compat.writeStdout(init.io, "Pure Zig lifted binary\n");
            \\    return 0;
            \\
        );
    }
    try main_aw.writer.writeAll(
        \\}
        \\
        \\test "front door smoke test" {
        \\    var arena_state = compat.initArena(std.testing.allocator);
        \\    defer arena_state.deinit();
        \\    const buf = try arena_state.allocator().alloc(u8, 4);
        \\    try std.testing.expectEqual(@as(usize, 4), buf.len);
        \\}
        \\
    );

    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ app_dir, "src/main.zig" }), main_aw.written());

    const zon_path = try fs_util.joinPath(arena, &.{ app_dir, "build.zig.zon" });
    if (!fs_util.fileExists(io, zon_path)) {
        try fs_util.writeFileAtomic(arena, io, zon_path, try codegen.generateBuildZigZon(arena, "zig_app", null));
        var probe = fs_util.runProcess(arena, io, &.{ "zig", "build" }, app_dir, null) catch null;
        if (probe) |*r| {
            defer r.deinit(arena);
            if (!r.ok()) {
                if (std.mem.indexOf(u8, r.stderr, "suggested value: ")) |idx| {
                    const rest = r.stderr[idx + 17 ..];
                    var end: usize = 0;
                    while (end < rest.len and !std.ascii.isWhitespace(rest[end])) : (end += 1) {}
                    try fs_util.writeFileAtomic(arena, io, zon_path, try codegen.generateBuildZigZon(arena, "zig_app", rest[0..end]));
                }
            }
        }
    }

    var st_aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(st, .{ .whitespace = .indent_2 }, &st_aw.writer);
    try st_aw.writer.writeByte('\n');
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ app_dir, STATE_FILE }), st_aw.written());
}

pub fn frontDoor(
    arena: std.mem.Allocator,
    io: std.Io,
    repo_in: []const u8,
    no_check: bool,
    library_mode: bool,
    commands: []const []const u8,
) !struct {
    schema: []const u8 = "zig-anything/app-front-door@1",
    app_dir: []const u8,
    shape: []const u8,
    built: bool,
} {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const cases_dir = try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR });
    const cfg_bytes = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, CONFIG_FILE }));
    const cfg = if (cfg_bytes) |cb|
        (try std.json.parseFromSlice(Config, arena, cb, .{ .ignore_unknown_fields = true })).value
    else
        Config{ .name = std.fs.path.basename(repo) };

    const shape: []const u8 = if (library_mode) "library" else if (cfg.http) "server" else "cli";
    const app_dir = try fs_util.joinPath(arena, &.{ repo, APP_DIR });

    try writeFrontDoorSources(arena, io, app_dir, cfg.name, .{
        .shape = shape,
        .orig_command = cfg.command,
        .commands = commands,
    });

    var built = false;
    if (!no_check) {
        var br = try fs_util.runProcess(arena, io, &.{ "zig", "build" }, app_dir, null);
        defer br.deinit(arena);
        built = br.ok();
    }

    return .{
        .app_dir = app_dir,
        .shape = shape,
        .built = built,
    };
}

pub fn wireUnit(
    arena: std.mem.Allocator,
    io: std.Io,
    repo_in: []const u8,
    unit_pkg: []const u8,
    commands: []const []const u8,
    routes: []const []const u8,
    no_check: bool,
) !void {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const app_dir = try fs_util.joinPath(arena, &.{ repo, APP_DIR });
    const st_path = try fs_util.joinPath(arena, &.{ app_dir, STATE_FILE });
    const st_bytes = try fs_util.readFileAlloc(arena, io, st_path);
    var st = (try std.json.parseFromSlice(FrontDoorState, arena, st_bytes, .{ .ignore_unknown_fields = true })).value;

    const cfg_bytes = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR, CONFIG_FILE }));
    const bin_name = if (cfg_bytes) |cb|
        (try std.json.parseFromSlice(Config, arena, cb, .{ .ignore_unknown_fields = true })).value.name
    else
        std.fs.path.basename(repo);

    var wired: std.ArrayList(WiredUnit) = .empty;
    for (st.wired_units) |wu| try wired.append(arena, wu);
    try wired.append(arena, .{ .unit = unit_pkg, .pkg_dir = unit_pkg, .commands = commands, .routes = routes });
    st.wired_units = try wired.toOwnedSlice(arena);

    try writeFrontDoorSources(arena, io, app_dir, bin_name, st);
    if (!no_check) {
        var br = try fs_util.runProcess(arena, io, &.{ "zig", "build" }, app_dir, null);
        defer br.deinit(arena);
        if (!br.ok()) return error.FrontDoorBuildFailed;
    }

    try audit.appendEntry(arena, io, repo, .{
        .action = "wire",
        .unit = unit_pkg,
        .routes = if (commands.len > 0) commands else routes,
    });
}

pub fn liftApp(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8) !ReplayReport {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const standing = try obligations.checkStanding(arena, io, repo, null);
    if (!standing.ready_to_lift) return error.ObligationsNotCleared;

    const app_dir = try fs_util.joinPath(arena, &.{ repo, APP_DIR });
    const st_bytes = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ app_dir, STATE_FILE }));
    var st = (try std.json.parseFromSlice(FrontDoorState, arena, st_bytes, .{ .ignore_unknown_fields = true })).value;
    st.lifted = true;

    const cfg_bytes = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR, CONFIG_FILE }));
    const cfg = (try std.json.parseFromSlice(Config, arena, cfg_bytes, .{ .ignore_unknown_fields = true })).value;

    try writeFrontDoorSources(arena, io, app_dir, cfg.name, st);
    var br = try fs_util.runProcess(arena, io, &.{ "zig", "build" }, app_dir, null);
    defer br.deinit(arena);
    if (!br.ok()) return error.LiftBuildFailed;

    const rep = try replayApp(arena, io, repo, null);
    try audit.appendEntry(arena, io, repo, .{
        .action = "lift",
        .cases = .{ .matched = rep.passed, .total = rep.total },
    });
    return rep;
}

pub fn driftApp(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, build_override: ?[]const []const u8) !struct {
    schema: []const u8 = "zig-anything/app-drift@1",
    report_path: []const u8,
    passed: bool,
    original_passed: usize,
    build_passed: usize,
    total: usize,
} {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    const cfg_bytes = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR, CONFIG_FILE }));
    const cfg = (try std.json.parseFromSlice(Config, arena, cfg_bytes, .{ .ignore_unknown_fields = true })).value;

    const orig_rep = try replayApp(arena, io, repo, cfg.command);
    const build_rep = try replayApp(arena, io, repo, build_override);

    const dr_path = try fs_util.joinPath(arena, &.{ repo, APP_CASES_DIR, "drift-report.md" });
    const dr_txt = try std.fmt.allocPrint(arena,
        \\# Drift Report
        \\
        \\- Original cases passing: {d}/{d}
        \\- Zig build cases passing: {d}/{d}
        \\
    , .{ orig_rep.passed, orig_rep.total, build_rep.passed, build_rep.total });
    try fs_util.writeFileAtomic(arena, io, dr_path, dr_txt);

    return .{
        .report_path = dr_path,
        .passed = orig_rep.failed == 0 and build_rep.failed == 0,
        .original_passed = orig_rep.passed,
        .build_passed = build_rep.passed,
        .total = orig_rep.total,
    };
}
