const std = @import("std");
const fs_util = @import("fs_util.zig");
const codegen = @import("codegen.zig");

pub const SPEC_MD = "spec/SPEC.md";
pub const RULES_MD = "spec/RULES.md";
pub const CASES_DIR = "spec/cases";
pub const APPROVED_JSON = "spec/approved.json";

pub const SCHEMA_NEW = "zig-anything/new@1";
pub const SCHEMA_APPROVED = "zig-anything/spec-approved@1";
pub const SCHEMA_CHECK = "zig-anything/spec-check@1";

pub const ApprovalEntry = struct {
    hash: []const u8,
    at: []const u8,
};

fn validBinName(name: []const u8) bool {
    if (name.len == 0 or !std.ascii.isAlphabetic(name[0])) return false;
    for (name) |c| {
        if (!std.ascii.isAlphanumeric(c) and c != '-' and c != '_') return false;
    }
    const reserved = [_][]const u8{ "zig-out", "zig-cache", "src", "spec" };
    for (reserved) |r| if (std.mem.eql(u8, name, r)) return false;
    return true;
}

pub fn newApp(arena: std.mem.Allocator, io: std.Io, dir: []const u8, name_opt: ?[]const u8) !struct {
    schema: []const u8 = SCHEMA_NEW,
    dir: []const u8,
    name: []const u8,
    files: []const []const u8,
} {
    if (fs_util.dirExists(io, dir)) {
        var d = try fs_util.cwd().openDir(io, dir, .{ .iterate = true });
        defer d.close(io);
        var it = d.iterate();
        if (try it.next(io) != null) return error.DirectoryNotEmpty;
    }

    const name = name_opt orelse std.fs.path.basename(dir);
    if (!validBinName(name)) return error.InvalidAppName;
    const pkg_ident = try codegen.sanitizeIdent(arena, name);

    try fs_util.ensureDir(io, dir);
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
        \\    const test_step = b.step("test", "Run app tests");
        \\    test_step.dependOn(&run_tests.step);
        \\}}
        \\
    , .{name});
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, "build.zig" }), build_zig);

    const main_zig = try std.fmt.allocPrint(arena,
        \\const std = @import("std");
        \\const compat = @import("compat.zig");
        \\
        \\pub fn main(init: std.process.Init) !u8 {{
        \\    try compat.writeStderr(init.io, "{s}: not written yet, see spec/SPEC.md\n");
        \\    return 1;
        \\}}
        \\
        \\test "starter" {{
        \\    var arena_state = compat.initArena(std.testing.allocator);
        \\    defer arena_state.deinit();
        \\    const buf = try arena_state.allocator().alloc(u8, 4);
        \\    try std.testing.expectEqual(@as(usize, 4), buf.len);
        \\}}
        \\
    , .{name});
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, "src/main.zig" }), main_zig);
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, "src/compat.zig" }), try codegen.generateCompatZig(arena));
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, ".zigversion" }), try codegen.generateZigVersion(arena));
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, ".gitignore" }), "/zig-out\n/.zig-cache\n");

    const spec_md = try std.fmt.allocPrint(arena,
        \\# {s}
        \\
        \\What {s} does: who runs it, what goes in, what comes out.
        \\
        \\## Inputs
        \\
        \\Arguments, standard input and files it reads.
        \\
        \\## Outputs
        \\
        \\What it prints, files it writes and exit codes.
        \\
        \\## Errors
        \\
        \\What it does with bad input: message, stderr and exit code.
        \\
        \\## Out of scope
        \\
        \\What it does not do.
        \\
        \\## Open questions
        \\
        \\- [x] Initial template created: replace `hello` case with real requirements
        \\
    , .{ name, name });
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, SPEC_MD }), spec_md);
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, RULES_MD }), "# Rules\n\nBehavior the app must keep, learned from corrections.\n\n");

    const app_cfg = try std.fmt.allocPrint(arena, "{{\"name\":\"{s}\"}}\n", .{name});
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, CASES_DIR, "zig-anything.app.json" }), app_cfg);
    const hello_toml = try std.fmt.allocPrint(arena, "bin.name = \"{s}\"\nargs = [\"world\"]\nstatus.code = 0\nfs.sandbox = true\n", .{name});
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, CASES_DIR, "hello.toml" }), hello_toml);
    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ dir, CASES_DIR, "hello.stdout" }), "Hello, world!\n");

    // Populate build.zig.zon fingerprint
    const zon_path = try fs_util.joinPath(arena, &.{ dir, "build.zig.zon" });
    try fs_util.writeFileAtomic(arena, io, zon_path, try codegen.generateBuildZigZon(arena, pkg_ident, null));
    var probe = fs_util.runProcess(arena, io, &.{ "zig", "build" }, dir, null) catch null;
    if (probe) |*r| {
        defer r.deinit(arena);
        if (!r.ok()) {
            if (std.mem.indexOf(u8, r.stderr, "suggested value: ")) |idx| {
                const rest = r.stderr[idx + 17 ..];
                var end: usize = 0;
                while (end < rest.len and !std.ascii.isWhitespace(rest[end])) : (end += 1) {}
                try fs_util.writeFileAtomic(arena, io, zon_path, try codegen.generateBuildZigZon(arena, pkg_ident, rest[0..end]));
            }
        }
    }

    return .{
        .dir = dir,
        .name = name,
        .files = &.{ ".zigversion", "build.zig", "build.zig.zon", "src/main.zig", "src/compat.zig", SPEC_MD, RULES_MD, "spec/cases/hello.toml", "spec/cases/hello.stdout" },
    };
}

fn hashCaseFiles(arena: std.mem.Allocator, io: std.Io, cases_dir: []const u8, stem: []const u8) ![]u8 {
    var h = std.hash.Fnv1a_64.init();
    const exts = [_][]const u8{ ".toml", ".stdin", ".stdout", ".stderr" };
    for (exts) |ext| {
        const f = try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}{s}", .{ stem, ext }) });
        if (fs_util.readFileOrNull(arena, io, f)) |b| {
            h.update(ext);
            h.update(&.{0});
            h.update(b);
            h.update(&.{0});
        }
    }
    return std.fmt.allocPrint(arena, "{x:0>16}", .{h.final()});
}

pub fn approve(arena: std.mem.Allocator, io: std.Io, dir: []const u8, only_cases: []const []const u8) !struct {
    schema: []const u8 = SCHEMA_APPROVED,
    dir: []const u8,
    approved_count: usize,
} {
    const cases_dir = try fs_util.joinPath(arena, &.{ dir, CASES_DIR });
    var d = try fs_util.cwd().openDir(io, cases_dir, .{ .iterate = true });
    defer d.close(io);
    var it = d.iterate();

    const now = try fs_util.utcTimestamp(arena, io);
    var map = std.StringArrayHashMapUnmanaged(ApprovalEntry).empty;

    const app_json_p = try fs_util.joinPath(arena, &.{ dir, APPROVED_JSON });
    if (fs_util.readFileOrNull(arena, io, app_json_p)) |prev_b| {
        const Prev = struct { cases: std.json.ArrayHashMap(ApprovalEntry) = .{} };
        if (std.json.parseFromSlice(Prev, arena, prev_b, .{ .ignore_unknown_fields = true })) |p| {
            var pit = p.value.cases.map.iterator();
            while (pit.next()) |e| {
                try map.put(arena, e.key_ptr.*, e.value_ptr.*);
            }
        } else |_| {}
    }

    var approved_now: usize = 0;
    while (try it.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".toml")) continue;
        const stem = entry.name[0 .. entry.name.len - 5];
        if (only_cases.len > 0) {
            var wanted = false;
            for (only_cases) |oc| if (std.mem.eql(u8, oc, stem)) {
                wanted = true;
                break;
            };
            if (!wanted) continue;
        }
        const hash = try hashCaseFiles(arena, io, cases_dir, stem);
        try map.put(arena, try arena.dupe(u8, stem), .{ .hash = hash, .at = now });
        approved_now += 1;
    }

    var aw: std.Io.Writer.Allocating = .init(arena);
    try aw.writer.print("{{\"schema\":\"{s}\",\"cases\":{{", .{SCHEMA_APPROVED});
    var first = true;
    for (map.keys(), map.values()) |k, v| {
        if (!first) try aw.writer.writeByte(',');
        first = false;
        try std.json.Stringify.value(k, .{}, &aw.writer);
        try aw.writer.writeByte(':');
        try std.json.Stringify.value(v, .{}, &aw.writer);
    }
    try aw.writer.writeAll("}}\n");
    try fs_util.writeFileAtomic(arena, io, app_json_p, aw.written());

    return .{ .dir = dir, .approved_count = approved_now };
}

pub fn check(arena: std.mem.Allocator, io: std.Io, dir: []const u8, only_case: ?[]const u8) !struct {
    schema: []const u8 = SCHEMA_CHECK,
    dir: []const u8,
    done: bool,
    cases_passed: usize,
    cases_total: usize,
    open_questions: usize,
    fmt_ok: bool,
    tests_ok: bool,
    next: []const u8,
} {
    const spec_txt = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ dir, SPEC_MD }));
    var open_q: usize = 0;
    var sit = fs_util.splitLinesIter(spec_txt);
    while (sit.next()) |raw| {
        const l = std.mem.trim(u8, raw, " \t\r");
        if (std.mem.startsWith(u8, l, "- [ ]")) open_q += 1;
    }

    var fmt_r = try fs_util.runProcess(arena, io, &.{ "zig", "fmt", "--check", "src" }, dir, null);
    defer fmt_r.deinit(arena);
    const fmt_ok = fmt_r.ok();

    var build_r = try fs_util.runProcess(arena, io, &.{ "zig", "build" }, dir, null);
    defer build_r.deinit(arena);
    if (!build_r.ok()) {
        return .{
            .dir = dir,
            .done = false,
            .cases_passed = 0,
            .cases_total = 0,
            .open_questions = open_q,
            .fmt_ok = fmt_ok,
            .tests_ok = false,
            .next = "fix compile errors in src/main.zig",
        };
    }

    var test_r = try fs_util.runProcess(arena, io, &.{ "zig", "build", "test" }, dir, null);
    defer test_r.deinit(arena);
    const tests_ok = test_r.ok();

    const cfg_b = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ dir, CASES_DIR, "zig-anything.app.json" }));
    const bin_name = (try std.json.parseFromSlice(struct { name: []const u8 }, arena, cfg_b, .{ .ignore_unknown_fields = true })).value.name;
    const bin_path = try fs_util.joinPath(arena, &.{ dir, "zig-out/bin", try std.fmt.allocPrint(arena, "{s}{s}", .{ bin_name, fs_util.exeExt() }) });

    const app_json_p = try fs_util.joinPath(arena, &.{ dir, APPROVED_JSON });
    var approved_map = std.StringHashMapUnmanaged([]const u8).empty;
    if (fs_util.readFileOrNull(arena, io, app_json_p)) |ab| {
        const Prev = struct { cases: std.json.ArrayHashMap(ApprovalEntry) = .{} };
        if (std.json.parseFromSlice(Prev, arena, ab, .{ .ignore_unknown_fields = true })) |p| {
            var pit = p.value.cases.map.iterator();
            while (pit.next()) |e| try approved_map.put(arena, e.key_ptr.*, e.value_ptr.hash);
        } else |_| {}
    }

    const cases_dir = try fs_util.joinPath(arena, &.{ dir, CASES_DIR });
    var cd = try fs_util.cwd().openDir(io, cases_dir, .{ .iterate = true });
    defer cd.close(io);
    var it = cd.iterate();

    var passed: usize = 0;
    var total: usize = 0;
    var unapproved: usize = 0;

    while (try it.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".toml")) continue;
        const stem = entry.name[0 .. entry.name.len - 5];
        if (only_case) |oc| if (!std.mem.eql(u8, oc, stem)) continue;

        total += 1;
        const cur_hash = try hashCaseFiles(arena, io, cases_dir, stem);
        const app_hash = approved_map.get(stem);
        if (app_hash == null or !std.mem.eql(u8, app_hash.?, cur_hash)) {
            unapproved += 1;
        }

        const toml_txt = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, entry.name }));
        var exp_code: u8 = 0;
        var args_list: std.ArrayList([]const u8) = .empty;
        var lit = fs_util.splitLinesIter(toml_txt);
        while (lit.next()) |raw| {
            const l = std.mem.trim(u8, raw, " \t\r");
            if (std.mem.startsWith(u8, l, "status.code =")) {
                exp_code = std.fmt.parseInt(u8, std.mem.trim(u8, l["status.code =".len..], " \t"), 10) catch 0;
            } else if (std.mem.startsWith(u8, l, "args =")) {
                if (std.json.parseFromSlice([][]const u8, arena, std.mem.trim(u8, l["args =".len..], " \t"), .{})) |ap| {
                    try args_list.appendSlice(arena, ap.value);
                } else |_| {}
            }
        }
        const exp_stdout = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stdout", .{stem}) }));
        const exp_stderr = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stderr", .{stem}) }));
        const stdin_b = fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ cases_dir, try std.fmt.allocPrint(arena, "{s}.stdin", .{stem}) }));

        var argv: std.ArrayList([]const u8) = .empty;
        try argv.append(arena, bin_path);
        try argv.appendSlice(arena, args_list.items);
        var res = if (stdin_b) |sb|
            try fs_util.runProcessWithStdin(arena, io, argv.items, dir, null, sb)
        else
            try fs_util.runProcess(arena, io, argv.items, dir, null);
        defer res.deinit(arena);

        var ok = res.exit_code == exp_code;
        if (ok and exp_stdout != null and !std.mem.eql(u8, exp_stdout.?, res.stdout)) ok = false;
        if (ok and exp_stderr != null and !std.mem.eql(u8, exp_stderr.?, res.stderr)) ok = false;
        if (ok) passed += 1;
    }

    const done = passed == total and total > 0 and unapproved == 0 and open_q == 0 and fmt_ok and tests_ok;
    const next = if (done)
        "done: all approved spec cases, fmt, and tests pass"
    else if (open_q > 0)
        "resolve open questions in spec/SPEC.md"
    else if (unapproved > 0)
        "run `zig-anything spec approve` for unapproved/modified cases"
    else if (passed < total)
        "fix failing spec cases in src/main.zig"
    else if (!fmt_ok)
        "run `zig fmt src`"
    else
        "fix unit tests";

    return .{
        .dir = dir,
        .done = done,
        .cases_passed = passed,
        .cases_total = total,
        .open_questions = open_q,
        .fmt_ok = fmt_ok,
        .tests_ok = tests_ok,
        .next = next,
    };
}
