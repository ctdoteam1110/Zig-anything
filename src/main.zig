const std = @import("std");
const za = @import("zig_anything");

const HELP_TEXT =
    \\zig-anything — Rewrite TypeScript/JavaScript, Python, C, Go, Ruby, Java, Kotlin, PHP, C#, PowerShell or Swift apps in Zig, one verified piece at a time.
    \\
    \\Usage: zig-anything <COMMAND> [OPTIONS]
    \\
    \\Loop per unit: analyze -> bridge -> record -> port src/port.zig -> build -> diff -> shadow -> gate
    \\Only the slow part: go --agent claude -- <workload>, then enable/disable and report
    \\
    \\Commands:
    \\  analyze       Map a repository and write a ranked, ordered Zig migration plan
    \\  profile       Run a workload under the runtime profiler and advise what to port
    \\  go            Hot-path loop end to end: profile, bridge, record, TASK.md, gate, enable
    \\  bridge        Scaffold a Zig package (WASM or C ABI) with bindings for one unit
    \\  refresh       Regenerate src/ffi.zig and host wrappers from src/port.zig
    \\  record        Run the original on traps and inputs, saving cases.jsonl
    \\  build         Build the Zig package (.wasm or dynamic library)
    \\  diff          Replay recorded cases against the compiled Zig port
    \\  bench         Time recorded cases on original vs Zig port, bridge included
    \\  fuzz          Run fresh seeded inputs through original and Zig port
    \\  shadow        Generate a drop-in module running original and Zig side by side
    \\  gate          Check the 14-point definition of done & anti-cheat rules
    \\  selftest      Plant deliberately wrong ports and verify diff/gate refuse each
    \\  enable        Switch a gated unit on in place for callers (TS/JS, Python, PowerShell)
    \\  disable       Remove enable blocks byte-for-byte
    \\  report        Write report/REPORT.md and report/card.svg
    \\  map           Show every unit, Zig package, recording status, and last gate
    \\  log           Read zig/audit.jsonl
    \\  rules         Show or append zig/RULES.md corrections
    \\  obligations   Inventory exports, commands, flags, routes, env vars, error paths
    \\  app           Whole-app commands: record, replay, front-door, wire, lift, drift
    \\  new           Start a new Zig CLI app, spec first
    \\  spec          Approve or check spec-first Zig CLI cases (approve, check)
    \\  package       Lay out installable npm and CI release files
    \\  clean         Remove shared Zig cache folder
    \\  doctor        Check Zig 0.16+ and language toolchains on PATH
    \\  setup         Register zig-anything MCP server with coding agents
    \\  mcp           Serve every step as MCP tools over stdio
    \\
    \\Options:
    \\  -h, --help     Print help
    \\  -V, --version  Print version (--version --json for schema list)
    \\
;

fn printJson(gpa: std.mem.Allocator, io: std.Io, val: anytype) !void {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    try std.json.Stringify.value(val, .{ .whitespace = .indent_2 }, &aw.writer);
    try aw.writer.writeByte('\n');
    try za.fs_util.writeStdout(io, aw.written());
}

fn nextArg(args: []const []const u8, i: *usize) ![]const u8 {
    if (i.* + 1 >= args.len) return error.MissingFlagValue;
    i.* += 1;
    return args[i.*];
}

pub fn main(init: std.process.Init) !u8 {
    za.fs_util.initProcessEnviron(init.minimal.environ);
    const arena = init.arena.allocator();
    const io = init.io;
    const argv = try init.minimal.args.toSlice(arena);

    if (argv.len <= 1) {
        try za.fs_util.writeStdout(io, HELP_TEXT);
        return 0;
    }

    const cmd = argv[1];
    const rest = argv[2..];

    if (std.mem.eql(u8, cmd, "-h") or std.mem.eql(u8, cmd, "--help") or std.mem.eql(u8, cmd, "help")) {
        try za.fs_util.writeStdout(io, HELP_TEXT);
        return 0;
    }

    if (std.mem.eql(u8, cmd, "-V") or std.mem.eql(u8, cmd, "--version")) {
        var json_mode = false;
        for (rest) |a| if (std.mem.eql(u8, a, "--json")) {
            json_mode = true;
        };
        if (json_mode) {
            try printJson(arena, io, .{
                .name = "zig-anything",
                .version = za.fs_util.VERSION,
                .min_zig = za.fs_util.MIN_ZIG,
                .schemas = &za.state.SCHEMAS,
            });
        } else {
            try za.fs_util.printStdout(arena, io, "zig-anything {s} (min zig {s})\n", .{ za.fs_util.VERSION, za.fs_util.MIN_ZIG });
        }
        return 0;
    }

    return dispatchCmd(arena, io, cmd, rest) catch |err| {
        try za.fs_util.writeStderr(io, try std.fmt.allocPrint(arena, "error: {s}\n", .{@errorName(err)}));
        return 1;
    };
}

fn dispatchCmd(arena: std.mem.Allocator, io: std.Io, cmd: []const u8, args: []const []const u8) !u8 {
    _ = std.mem;
    if (std.mem.eql(u8, cmd, "mcp")) {
        try za.mcp.serve(arena, io);
        return 0;
    }

    if (std.mem.eql(u8, cmd, "doctor")) {
        var json_mode = false;
        for (args) |a| if (std.mem.eql(u8, a, "--json")) {
            json_mode = true;
        };
        const rep = try za.doctor.check(arena, io);
        if (json_mode) {
            try printJson(arena, io, rep);
        } else {
            for (rep.tools) |t| {
                const tag = if (t.found) "OK" else if (t.required) "MISSING (required)" else "missing";
                try za.fs_util.printStdout(arena, io, "  {s:<12} [{s}]  {s}\n", .{ t.name, tag, t.path_or_version });
                if (t.fix) |fx| try za.fs_util.printStdout(arena, io, "               fix: {s}\n", .{fx});
            }
        }
        return if (rep.healthy) 0 else 1;
    }

    if (std.mem.eql(u8, cmd, "clean")) {
        var dry = false;
        var force = false;
        var json_mode = false;
        for (args) |a| {
            if (std.mem.eql(u8, a, "--dry-run")) dry = true else if (std.mem.eql(u8, a, "--force")) force = true else if (std.mem.eql(u8, a, "--json")) json_mode = true;
        }
        const res = try za.clean.runClean(arena, io, dry, force);
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "{s} ({s})\n", .{ res.cache_dir, if (res.dry_run) "dry-run" else "removed" });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "setup")) {
        var agents: std.ArrayList(za.setup.Agent) = .empty;
        var remove = false;
        var dry = false;
        var no_bak = false;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--remove")) remove = true else if (std.mem.eql(u8, a, "--dry-run")) dry = true else if (std.mem.eql(u8, a, "--no-backup")) no_bak = true else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (std.mem.eql(u8, a, "--agent")) {
                const v = try nextArg(args, &i);
                if (za.setup.Agent.fromStr(v)) |ag| try agents.append(arena, ag);
            }
        }
        const rep = try za.setup.run(arena, io, .{ .agents = agents.items, .remove = remove, .dry_run = dry, .no_backup = no_bak });
        if (json_mode) try printJson(arena, io, rep) else {
            for (rep.actions) |act| {
                try za.fs_util.printStdout(arena, io, "  {s:<10} {s} -> {s}\n", .{ act.agent, act.config_file, act.status });
            }
        }
        return 0;
    }

    if (std.mem.eql(u8, cmd, "analyze")) {
        var root: []const u8 = ".";
        var json_mode = false;
        var whole_app = false;
        var out_file: ?[]const u8 = null;
        var lang_opt: ?za.lang.Lang = null;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--json")) json_mode = true else if (std.mem.eql(u8, a, "--whole-app")) whole_app = true else if (std.mem.eql(u8, a, "--out") or std.mem.eql(u8, a, "-o")) {
                out_file = try nextArg(args, &i);
            } else if (std.mem.eql(u8, a, "--lang")) {
                lang_opt = za.lang.Lang.fromStr(try nextArg(args, &i)) orelse return error.UnknownLanguage;
            } else if (!std.mem.startsWith(u8, a, "-")) {
                root = a;
            }
        }
        const rep = try za.analyze.analyze(arena, io, root, lang_opt, whole_app);
        const body = if (json_mode) try za.analyze.formatJson(arena, rep) else try za.analyze.formatMarkdown(arena, rep);
        if (out_file) |of| {
            try za.fs_util.writeFileAtomic(arena, io, of, body);
            try za.fs_util.printStdout(arena, io, "wrote {s}\n", .{of});
        } else {
            try za.fs_util.writeStdout(io, body);
        }
        return 0;
    }

    if (std.mem.eql(u8, cmd, "bridge")) {
        var pos: std.ArrayList([]const u8) = .empty;
        var kind: ?[]const u8 = null;
        var out_dir: ?[]const u8 = null;
        var name_opt: ?[]const u8 = null;
        var force = false;
        var keep: std.ArrayList([]const u8) = .empty;
        var batch: std.ArrayList([]const u8) = .empty;
        var end_state: ?za.bridge.EndState = null;
        var lang_opt: ?za.lang.Lang = null;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--kind")) kind = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--out") or std.mem.eql(u8, a, "-o")) out_dir = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--name")) name_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--force")) force = true else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (std.mem.eql(u8, a, "--keep")) try keep.append(arena, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--batch")) try batch.append(arena, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--end-state")) end_state = za.bridge.EndState.fromStr(try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--lang")) lang_opt = za.lang.Lang.fromStr(try nextArg(args, &i)) else if (!std.mem.startsWith(u8, a, "-")) try pos.append(arena, a);
        }
        if (pos.items.len < 2) return error.ExpectedRootAndUnit;
        const res = try za.bridge.bridgeUnit(arena, io, .{
            .root = pos.items[0],
            .unit = pos.items[1],
            .kind = kind,
            .out_dir = out_dir,
            .name = name_opt,
            .force = force,
            .keep = keep.items,
            .batch = batch.items,
            .end_state = end_state,
            .lang = lang_opt,
        });
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "bridged `{s}` ({s} via {s}) -> {s}\n", .{ res.unit, res.lang, res.kind, res.pkg_dir });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "refresh")) {
        var pkg: []const u8 = ".";
        var batch: std.ArrayList([]const u8) = .empty;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--batch")) try batch.append(arena, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const res = try za.bridge.refreshPkg(arena, io, pkg, batch.items);
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "refreshed {s} ({d} exports)\n", .{ res.pkg_dir, res.bridged_exports });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "record")) {
        var pkg: []const u8 = ".";
        var opts = za.harness.RecordOptions{};
        var node_args: std.ArrayList([]const u8) = .empty;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--count")) opts.count = std.fmt.parseInt(usize, try nextArg(args, &i), 10) catch 50 else if (std.mem.eql(u8, a, "--seed")) opts.seed = std.fmt.parseInt(u64, try nextArg(args, &i), 10) catch opts.seed else if (std.mem.eql(u8, a, "--no-traps")) opts.no_traps = true else if (std.mem.eql(u8, a, "--inputs")) opts.inputs_file = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--float-tolerance")) opts.float_tolerance = try std.fmt.parseFloat(f64, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--allow-large-tolerance")) opts.allow_large_tolerance = true else if (std.mem.eql(u8, a, "--ignore-key-order")) opts.ignore_key_order = true else if (std.mem.eql(u8, a, "--no-ignore-key-order")) opts.ignore_key_order = false else if (std.mem.eql(u8, a, "--messages")) opts.messages = true else if (std.mem.eql(u8, a, "--no-messages")) opts.messages = false else if (std.mem.eql(u8, a, "--pin-clock")) opts.pin_clock = true else if (std.mem.eql(u8, a, "--no-pin-clock")) opts.pin_clock = false else if (std.mem.eql(u8, a, "--allow-dropped")) opts.allow_dropped = try std.fmt.parseInt(usize, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--node-arg")) try node_args.append(arena, try nextArg(args, &i)) else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        opts.node_args = node_args.items;
        const r = try za.harness.record(arena, io, pkg, opts);
        try za.fs_util.printStdout(arena, io, "recorded {d} cases (dropped {d}, nondeterministic {d}, fp {s})\n", .{
            r.cases_recorded, r.dropped, r.nondeterministic, r.fingerprint,
        });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "build")) {
        var pkg: []const u8 = ".";
        var release = false;
        for (args) |a| {
            if (std.mem.eql(u8, a, "--release")) release = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        try za.harness.buildPackage(arena, io, pkg, release);
        try za.fs_util.printStdout(arena, io, "built {s}\n", .{pkg});
        return 0;
    }

    if (std.mem.eql(u8, cmd, "diff")) {
        var pkg: []const u8 = ".";
        var opts = za.harness.DiffOptions{};
        var node_args: std.ArrayList([]const u8) = .empty;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--ignore-key-order")) opts.ignore_key_order = true else if (std.mem.eql(u8, a, "--float-tolerance")) opts.float_tolerance = try std.fmt.parseFloat(f64, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--allow-large-tolerance")) opts.allow_large_tolerance = true else if (std.mem.eql(u8, a, "--redact")) opts.redact = true else if (std.mem.eql(u8, a, "--json")) opts.json = true else if (std.mem.eql(u8, a, "--node-arg")) try node_args.append(arena, try nextArg(args, &i)) else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        opts.node_args = node_args.items;
        const d = try za.harness.diff(arena, io, pkg, opts);
        if (opts.json) {
            try printJson(arena, io, d);
        } else {
            try za.fs_util.printStdout(arena, io, "comparison: {s}\n{d}/{d} matched\n", .{ d.comparison, d.matched, d.total });
            if (d.groups.len > 0) {
                try za.fs_util.printStdout(arena, io, "{d} distinct differences:\n", .{d.groups.len});
                for (d.groups) |g| {
                    try za.fs_util.printStdout(arena, io, "  [{s}] {s} {s} at {s} ({d} cases): expected {s}, got {s}\n", .{
                        g.id, g.channel, g.kind, g.at_path, g.count, g.sample_expected, g.sample_actual,
                    });
                }
            }
        }
        return if (d.recording_ok and d.matched == d.total) 0 else 1;
    }

    if (std.mem.eql(u8, cmd, "bench")) {
        var pkg: []const u8 = ".";
        var min_ms: u64 = 200;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--min-ms")) min_ms = try std.fmt.parseInt(u64, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const b = try za.harness.bench(arena, io, pkg, min_ms, &.{});
        if (json_mode) try printJson(arena, io, b) else {
            for (b.functions) |f| {
                try za.fs_util.printStdout(arena, io, "  {s}: orig {d:.3} ms, zig {d:.3} ms -> {d:.2}x ({s})\n", .{
                    f.fn_name, f.orig_ms, f.zig_ms, f.speedup, f.verdict,
                });
            }
            try za.fs_util.printStdout(arena, io, "overall: {d:.2}x ({s})\n", .{ b.overall_speedup, b.verdict });
        }
        return 0;
    }

    if (std.mem.eql(u8, cmd, "fuzz")) {
        var pkg: []const u8 = ".";
        var opts = za.harness.FuzzRunOptions{};
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--cases")) opts.cases = try std.fmt.parseInt(usize, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--seed")) opts.seed = try std.fmt.parseInt(u64, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--time")) opts.time_secs = try std.fmt.parseFloat(f64, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--keep")) opts.keep = .mismatches else if (std.mem.eql(u8, a, "--keep=all")) opts.keep = .all else if (std.mem.eql(u8, a, "--generator")) opts.generator = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--json")) opts.json = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const fz = try za.harness.runFuzz(arena, io, pkg, opts);
        if (opts.json) try printJson(arena, io, fz) else {
            try za.fs_util.printStdout(arena, io, "fuzz seed={d} rounds={d} tested={d} mismatches={d} kept={d}\n", .{
                fz.seed, fz.rounds, fz.tested, fz.mismatches, fz.kept_added,
            });
        }
        return if (fz.mismatches == 0) 0 else 1;
    }

    if (std.mem.eql(u8, cmd, "shadow")) {
        var pkg: []const u8 = ".";
        var out_p: ?[]const u8 = null;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--out") or std.mem.eql(u8, a, "-o")) out_p = try nextArg(args, &i) else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const sp = try za.shadow.generateShadow(arena, io, pkg, out_p);
        try za.fs_util.printStdout(arena, io, "wrote shadow wrapper: {s}\n", .{sp});
        return 0;
    }

    if (std.mem.eql(u8, cmd, "gate")) {
        var pkg: []const u8 = ".";
        var opts = za.gate.GateOptions{};
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--json")) opts.json = true else if (std.mem.eql(u8, a, "--json-events")) opts.json_events = true else if (std.mem.eql(u8, a, "--held-out-cases")) opts.held_out_cases = try std.fmt.parseInt(usize, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--held-out-seed")) opts.held_out_seed = try std.fmt.parseInt(u64, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--accept-known-diffs")) opts.accept_known_diffs = try std.fmt.parseInt(usize, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--accept-smaller-recording")) opts.accept_smaller_recording = true else if (std.mem.eql(u8, a, "--accept-dropped")) opts.accept_dropped = try std.fmt.parseInt(usize, try nextArg(args, &i), 10) else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const gr = try za.gate.gate(arena, io, pkg, opts);
        if (opts.json) {
            try printJson(arena, io, gr);
        } else if (!opts.json_events) {
            try za.fs_util.printStdout(arena, io, "comparison: {s}\n", .{gr.comparison});
            for (gr.notes) |n| try za.fs_util.printStdout(arena, io, "note: {s}\n", .{n});
            for (gr.checks) |c| {
                const st = if (c.skipped) "SKIP" else if (c.passed) "PASS" else "FAIL";
                try za.fs_util.printStdout(arena, io, "  [{s}] {s:<16} {s}\n", .{ st, c.name, c.detail });
                if (c.fix) |fx| try za.fs_util.printStdout(arena, io, "         fix: {s}\n", .{fx});
            }
            try za.fs_util.printStdout(arena, io, "gate: {s} ({d}/{d})\n", .{ if (gr.passed) "PASSED" else "FAILED", gr.checks_passed, gr.checks_total });
        }
        return if (gr.passed) 0 else 1;
    }

    if (std.mem.eql(u8, cmd, "selftest")) {
        var langs: std.ArrayList(za.lang.Lang) = .empty;
        var only: std.ArrayList([]const u8) = .empty;
        var keep = false;
        var strict = false;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--lang")) {
                if (za.lang.Lang.fromStr(try nextArg(args, &i))) |l| try langs.append(arena, l);
            } else if (std.mem.eql(u8, a, "--only")) {
                try only.append(arena, try nextArg(args, &i));
            } else if (std.mem.eql(u8, a, "--keep")) keep = true else if (std.mem.eql(u8, a, "--strict")) strict = true else if (std.mem.eql(u8, a, "--json")) json_mode = true;
        }
        const rep = try za.selftest.run(arena, io, .{ .langs = langs.items, .keep = keep, .strict = strict, .only = only.items });
        if (json_mode) try printJson(arena, io, rep) else {
            for (rep.rows) |r| {
                try za.fs_util.printStdout(arena, io, "  {s:<6} {s:<22} {s:<10} by={s:<16} {s}\n", .{ r.language, r.id, r.status, r.by, r.detail });
            }
            for (rep.not_run) |nr| {
                try za.fs_util.printStdout(arena, io, "  {s:<6} not run ({s})\n", .{ nr.language, nr.reason });
            }
            try za.fs_util.printStdout(arena, io, "selftest: {s}\n", .{if (rep.passed) "PASSED" else "FAILED"});
        }
        return if (rep.passed) 0 else 1;
    }

    if (std.mem.eql(u8, cmd, "enable")) {
        var pkg: []const u8 = ".";
        var only: std.ArrayList([]const u8) = .empty;
        var partial = false;
        var force = false;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--only")) try only.append(arena, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--partial")) partial = true else if (std.mem.eql(u8, a, "--force")) force = true else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const res = try za.enable.enable(arena, io, pkg, only.items, partial, force);
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "enabled {s} ({d} files updated)\n", .{ res.unit, res.files_modified.len });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "disable")) {
        var pkg: []const u8 = ".";
        var json_mode = false;
        for (args) |a| if (std.mem.eql(u8, a, "--json")) {
            json_mode = true;
        } else if (!std.mem.startsWith(u8, a, "-")) {
            pkg = a;
        };
        const res = try za.enable.disable(arena, io, pkg);
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "disabled {s} ({d} files restored)\n", .{ res.unit, res.files_modified.len });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "report")) {
        var pkg: []const u8 = ".";
        var out_opt: ?[]const u8 = null;
        var min_ms: u64 = 200;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--out") or std.mem.eql(u8, a, "-o")) out_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--min-ms")) min_ms = try std.fmt.parseInt(u64, try nextArg(args, &i), 10) else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const rep = try za.report.generate(arena, io, pkg, out_opt, min_ms, &.{});
        if (json_mode) try printJson(arena, io, rep) else try za.fs_util.printStdout(arena, io, "wrote {s} and {s}\n", .{ rep.report_md, rep.card_svg });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "map")) {
        var repo: []const u8 = ".";
        var write_flag = false;
        var check_flag = false;
        var json_mode = false;
        var extra: std.ArrayList([]const u8) = .empty;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--write")) write_flag = true else if (std.mem.eql(u8, a, "--check")) check_flag = true else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (std.mem.eql(u8, a, "--crates")) try extra.append(arena, try nextArg(args, &i)) else if (!std.mem.startsWith(u8, a, "-")) repo = a;
        }
        const rep = try za.port_map.buildMap(arena, io, repo, extra.items);
        if (write_flag) {
            const md = try za.port_map.formatMarkdown(arena, rep);
            const p = try za.fs_util.joinPath(arena, &.{ rep.repo, "zig/PORT_MAP.md" });
            try za.fs_util.writeFileAtomic(arena, io, p, md);
            try za.fs_util.printStdout(arena, io, "wrote {s}\n", .{p});
        } else if (json_mode) {
            try printJson(arena, io, rep);
        } else {
            try za.fs_util.writeStdout(io, try za.port_map.formatMarkdown(arena, rep));
        }
        return if (check_flag and rep.stale_or_untrusted > 0) 1 else 0;
    }

    if (std.mem.eql(u8, cmd, "log")) {
        var repo: []const u8 = ".";
        var json_mode = false;
        for (args) |a| if (std.mem.eql(u8, a, "--json")) {
            json_mode = true;
        } else if (!std.mem.startsWith(u8, a, "-")) {
            repo = a;
        };
        try za.fs_util.writeStdout(io, try za.audit.formatLog(arena, io, repo, json_mode));
        return 0;
    }

    if (std.mem.eql(u8, cmd, "rules")) {
        var root: []const u8 = ".";
        var adds: std.ArrayList([]const u8) = .empty;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--add")) try adds.append(arena, try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) root = a;
        }
        if (adds.items.len > 0) {
            const res = try za.rules.addRules(arena, io, root, adds.items);
            if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "{s}: added {d}, skipped {d}\n", .{ res.file, res.added, res.skipped });
        } else {
            const rl = try za.rules.listRules(arena, io, root);
            if (json_mode) try printJson(arena, io, .{ .file = rl.file, .rules = rl.rules.items }) else {
                for (rl.rules.items) |r| try za.fs_util.printStdout(arena, io, "- {s}\n", .{r});
            }
        }
        return 0;
    }

    if (std.mem.eql(u8, cmd, "profile") or std.mem.eql(u8, cmd, "go")) {
        var repo: []const u8 = ".";
        var json_mode = false;
        var lang_opt: ?za.lang.Lang = null;
        var agent_opt: ?[]const u8 = null;
        var fn_opt: ?[]const u8 = null;
        var sep_idx: ?usize = null;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--")) {
                sep_idx = i + 1;
                break;
            } else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (std.mem.eql(u8, a, "--lang")) lang_opt = za.lang.Lang.fromStr(try nextArg(args, &i)) else if (std.mem.eql(u8, a, "--agent")) agent_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--function")) fn_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--root")) repo = try nextArg(args, &i) else if (!std.mem.startsWith(u8, a, "-")) repo = a;
        }
        const wl_cmd = if (sep_idx) |si| args[si..] else return error.MissingCommandAfterDashDash;
        if (std.mem.eql(u8, cmd, "profile")) {
            const rep = try za.profile.profile(arena, io, repo, lang_opt, wl_cmd);
            if (json_mode) try printJson(arena, io, rep) else {
                for (rep.hot_functions) |hf| {
                    try za.fs_util.printStdout(arena, io, "  {s} ({s}) ~{d:.1}% — {s}\n", .{ hf.name, hf.unit, hf.inclusive_pct, hf.advice });
                    if (hf.batch_command) |bc| try za.fs_util.printStdout(arena, io, "    batch: {s}\n", .{bc});
                }
            }
        } else {
            const gr = try za.go.runGo(arena, io, .{ .root = repo, .agent = agent_opt, .function_name = fn_opt, .lang = lang_opt, .command = wl_cmd });
            if (json_mode) try printJson(arena, io, gr) else try za.fs_util.printStdout(arena, io, "go stage={s} pkg={s} task={s}\n", .{ gr.stage, gr.pkg_dir, gr.task_md });
        }
        return 0;
    }

    if (std.mem.eql(u8, cmd, "package")) {
        var pkg: []const u8 = ".";
        var name_opt: ?[]const u8 = null;
        var ver_opt: ?[]const u8 = null;
        var out_opt: ?[]const u8 = null;
        var dry = false;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--name")) name_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--version")) ver_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--out") or std.mem.eql(u8, a, "-o")) out_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--dry-run")) dry = true else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) pkg = a;
        }
        const res = try za.package.scaffoldPackage(arena, io, pkg, name_opt, ver_opt, out_opt, dry);
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "packaged {d} files -> {s}\n", .{ res.files.len, res.out_dir });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "new")) {
        var dir: ?[]const u8 = null;
        var name_opt: ?[]const u8 = null;
        var json_mode = false;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--name")) name_opt = try nextArg(args, &i) else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) dir = a;
        }
        const d = dir orelse return error.MissingDirectory;
        const res = try za.spec.newApp(arena, io, d, name_opt);
        if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "created spec-first Zig app `{s}` in {s}\n", .{ res.name, res.dir });
        return 0;
    }

    if (std.mem.eql(u8, cmd, "spec")) {
        if (args.len == 0) return error.ExpectedSpecSubcommand;
        const sub = args[0];
        const sargs = args[1..];
        var dir: []const u8 = ".";
        var json_mode = false;
        var cases: std.ArrayList([]const u8) = .empty;
        var i: usize = 0;
        while (i < sargs.len) : (i += 1) {
            const a = sargs[i];
            if (std.mem.eql(u8, a, "--case")) try cases.append(arena, try nextArg(sargs, &i)) else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (!std.mem.startsWith(u8, a, "-")) dir = a;
        }
        if (std.mem.eql(u8, sub, "approve")) {
            const res = try za.spec.approve(arena, io, dir, cases.items);
            if (json_mode) try printJson(arena, io, res) else try za.fs_util.printStdout(arena, io, "approved {d} spec cases\n", .{res.approved_count});
            return 0;
        } else if (std.mem.eql(u8, sub, "check")) {
            const one: ?[]const u8 = if (cases.items.len > 0) cases.items[0] else null;
            const res = try za.spec.check(arena, io, dir, one);
            if (json_mode) try printJson(arena, io, res) else {
                try za.fs_util.printStdout(arena, io, "spec check: {d}/{d} cases passed (open questions: {d})\nNext: {s}\n", .{
                    res.cases_passed, res.cases_total, res.open_questions, res.next,
                });
            }
            return if (res.done) 0 else 1;
        }
        return error.UnknownSpecSubcommand;
    }

    if (std.mem.eql(u8, cmd, "obligations")) {
        if (args.len > 0 and (std.mem.eql(u8, args[0], "waive") or std.mem.eql(u8, args[0], "attest") or std.mem.eql(u8, args[0], "fallbacks"))) {
            const sub = args[0];
            const sargs = args[1..];
            var repo: []const u8 = ".";
            var reason: []const u8 = "";
            var write_flag = false;
            var inputs_opt: ?[]const u8 = null;
            var pos: std.ArrayList([]const u8) = .empty;
            var i: usize = 0;
            while (i < sargs.len) : (i += 1) {
                const a = sargs[i];
                if (std.mem.eql(u8, a, "--repo")) repo = try nextArg(sargs, &i) else if (std.mem.eql(u8, a, "--reason")) reason = try nextArg(sargs, &i) else if (std.mem.eql(u8, a, "--write")) write_flag = true else if (std.mem.eql(u8, a, "--inputs")) inputs_opt = try nextArg(sargs, &i) else if (!std.mem.startsWith(u8, a, "-")) try pos.append(arena, a);
            }
            if (std.mem.eql(u8, sub, "waive")) {
                const n = try za.obligations.waive(arena, io, repo, pos.items, reason);
                try za.fs_util.printStdout(arena, io, "waived {d} obligation(s)\n", .{n});
            } else if (std.mem.eql(u8, sub, "attest")) {
                var fams: std.ArrayList(za.obligations.Family) = .empty;
                for (pos.items) |fstr| if (za.obligations.Family.fromStr(fstr)) |f| try fams.append(arena, f);
                try za.obligations.attest(arena, io, repo, fams.items, reason);
                try za.fs_util.printStdout(arena, io, "attested {d} family(s)\n", .{fams.items.len});
            } else {
                const fb = try za.obligations.processFallbacks(arena, io, repo, pos.items, write_flag, inputs_opt);
                try printJson(arena, io, fb);
            }
            return 0;
        }

        var repo: []const u8 = ".";
        var check_f = false;
        var write_f = false;
        var json_f = false;
        var ev_f = false;
        var lang_opt: ?za.lang.Lang = null;
        var i: usize = 0;
        while (i < args.len) : (i += 1) {
            const a = args[i];
            if (std.mem.eql(u8, a, "--check")) check_f = true else if (std.mem.eql(u8, a, "--write")) write_f = true else if (std.mem.eql(u8, a, "--json")) json_f = true else if (std.mem.eql(u8, a, "--evidence")) ev_f = true else if (std.mem.eql(u8, a, "--lang")) lang_opt = za.lang.Lang.fromStr(try nextArg(args, &i)) else if (!std.mem.startsWith(u8, a, "-")) repo = a;
        }
        if (check_f) {
            const st = try za.obligations.checkStanding(arena, io, repo, lang_opt);
            if (json_f) try printJson(arena, io, st) else {
                try za.fs_util.printStdout(arena, io, "standing: {s} (blocking: {d}, unattested: {d}, fallbacks: {d})\n", .{
                    if (st.ready_to_lift) "READY" else "BLOCKED", st.blocking_obligations.len, st.unattested_families.len, st.uncovered_fallbacks,
                });
            }
            return if (st.ready_to_lift) 0 else 1;
        } else if (ev_f) {
            const ev = try za.obligations.collectEvidence(arena, io, repo, lang_opt);
            if (write_f) {
                var aw: std.Io.Writer.Allocating = .init(arena);
                try std.json.Stringify.value(ev, .{ .whitespace = .indent_2 }, &aw.writer);
                try aw.writer.writeByte('\n');
                try za.fs_util.writeFileAtomic(arena, io, try za.fs_util.joinPath(arena, &.{ ev.repo, za.obligations.EVIDENCE_JSON }), aw.written());
            }
            try printJson(arena, io, ev);
            return 0;
        } else {
            const led = try za.obligations.collectLedger(arena, io, repo, lang_opt);
            if (write_f) {
                var aw: std.Io.Writer.Allocating = .init(arena);
                try std.json.Stringify.value(led, .{ .whitespace = .indent_2 }, &aw.writer);
                try aw.writer.writeByte('\n');
                try za.fs_util.writeFileAtomic(arena, io, try za.fs_util.joinPath(arena, &.{ led.repo, za.obligations.LEDGER_JSON }), aw.written());
            }
            if (json_f or !write_f) try printJson(arena, io, led);
            return 0;
        }
    }

    if (std.mem.eql(u8, cmd, "app")) {
        if (args.len == 0) return error.ExpectedAppSubcommand;
        const sub = args[0];
        const sargs = args[1..];
        var repo: []const u8 = ".";
        var json_mode = false;
        var no_check = false;
        var lib_mode = false;
        var http_mode = false;
        var sep_idx: ?usize = null;
        var pos: std.ArrayList([]const u8) = .empty;
        var cmds: std.ArrayList([]const u8) = .empty;
        var routes: std.ArrayList([]const u8) = .empty;
        var inputs_opt: ?[]const u8 = null;
        var i: usize = 0;
        while (i < sargs.len) : (i += 1) {
            const a = sargs[i];
            if (std.mem.eql(u8, a, "--")) {
                sep_idx = i + 1;
                break;
            } else if (std.mem.eql(u8, a, "--json")) json_mode = true else if (std.mem.eql(u8, a, "--no-check")) no_check = true else if (std.mem.eql(u8, a, "--library")) lib_mode = true else if (std.mem.eql(u8, a, "--http")) http_mode = true else if (std.mem.eql(u8, a, "--inputs")) inputs_opt = try nextArg(sargs, &i) else if (std.mem.eql(u8, a, "--command")) try cmds.append(arena, try nextArg(sargs, &i)) else if (std.mem.eql(u8, a, "--route")) try routes.append(arena, try nextArg(sargs, &i)) else if (!std.mem.startsWith(u8, a, "-")) try pos.append(arena, a);
        }
        if (pos.items.len > 0) repo = pos.items[0];
        if (std.mem.eql(u8, sub, "record")) {
            const wl = if (sep_idx) |si| sargs[si..] else return error.MissingCommandAfterDashDash;
            const res = try za.app.recordApp(arena, io, repo, .{ .inputs_file = inputs_opt, .http = http_mode, .command = wl });
            try printJson(arena, io, res);
            return 0;
        } else if (std.mem.eql(u8, sub, "replay")) {
            const rep = try za.app.replayApp(arena, io, repo, null);
            try printJson(arena, io, rep);
            return if (rep.failed == 0) 0 else 1;
        } else if (std.mem.eql(u8, sub, "front-door")) {
            const fd = try za.app.frontDoor(arena, io, repo, no_check, lib_mode, cmds.items);
            try printJson(arena, io, fd);
            return 0;
        } else if (std.mem.eql(u8, sub, "wire")) {
            if (pos.items.len < 2) return error.ExpectedRepoAndUnit;
            try za.app.wireUnit(arena, io, pos.items[0], pos.items[1], cmds.items, routes.items, no_check);
            try za.fs_util.printStdout(arena, io, "wired {s}\n", .{pos.items[1]});
            return 0;
        } else if (std.mem.eql(u8, sub, "lift")) {
            const rep = try za.app.liftApp(arena, io, repo);
            try printJson(arena, io, rep);
            return if (rep.failed == 0) 0 else 1;
        } else if (std.mem.eql(u8, sub, "drift")) {
            const rep = try za.app.driftApp(arena, io, repo, null);
            try printJson(arena, io, rep);
            return if (rep.passed) 0 else 1;
        }
        return error.UnknownAppSubcommand;
    }

    return error.UnknownCommand;
}

test "main version and cli smoke" {
    try std.testing.expectEqualStrings("0.1.0", za.fs_util.VERSION);
}
