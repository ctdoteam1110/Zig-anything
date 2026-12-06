const std = @import("std");
const fs_util = @import("fs_util.zig");
const analyze = @import("analyze.zig");
const bridge = @import("bridge.zig");
const harness = @import("harness.zig");
const gate = @import("gate.zig");
const shadow = @import("shadow.zig");
const enable = @import("enable.zig");
const fuzz = @import("fuzz.zig");
const report = @import("report.zig");
const port_map = @import("port_map.zig");
const profile = @import("profile.zig");
const go = @import("go.zig");
const selftest = @import("selftest.zig");
const app = @import("app.zig");
const obligations = @import("obligations.zig");
const spec = @import("spec.zig");
const package = @import("package.zig");
const clean = @import("clean.zig");
const doctor = @import("doctor.zig");
const setup = @import("setup.zig");
const audit = @import("audit.zig");
const rules = @import("rules.zig");
const Lang = @import("lang.zig").Lang;

const INSTRUCTIONS =
    "Rewrite TypeScript/JavaScript, Python, C, Go, Ruby, Java, Kotlin, PHP, C#, PowerShell or Swift apps in Zig, one verified piece at a time. " ++
    "Loop per unit: analyze -> bridge -> record -> (port src/port.zig) -> build -> diff -> shadow -> gate. " ++
    "Never mark a port done before gate passes. Read zig/RULES.md (`rules`) before porting; when the user corrects behavior, add it with `rules`.";

const ToolDef = struct {
    name: []const u8,
    description: []const u8,
};

const TOOLS = [_]ToolDef{
    .{ .name = "analyze", .description = "Map a repository and write a ranked, ordered Zig migration plan." },
    .{ .name = "profile", .description = "Run a workload under the runtime profiler and advise what to port or batch." },
    .{ .name = "go", .description = "Profile, bridge the hottest portable function, record, write TASK.md, gate and enable." },
    .{ .name = "bridge", .description = "Scaffold a Zig package (WASM or C ABI) and host wrapper for one unit." },
    .{ .name = "refresh", .description = "Regenerate src/ffi.zig and wrappers from updated signatures in src/port.zig." },
    .{ .name = "record", .description = "Run the original unit on generated traps/inputs and save cases.jsonl + recorded-from.json." },
    .{ .name = "build", .description = "Build the Zig package artifact (.wasm or shared library)." },
    .{ .name = "diff", .description = "Replay recorded cases against the compiled Zig port." },
    .{ .name = "bench", .description = "Time recorded cases on original vs Zig port, bridge included." },
    .{ .name = "fuzz", .description = "Run fresh seeded inputs through original and Zig port." },
    .{ .name = "shadow", .description = "Generate drop-in shadow module running original and Zig side by side." },
    .{ .name = "gate", .description = "Run all 14 definition-of-done and anti-cheat checks for a port." },
    .{ .name = "enable", .description = "Switch a gated unit on in place for callers." },
    .{ .name = "disable", .description = "Remove enable block byte-for-byte." },
    .{ .name = "report", .description = "Generate report/REPORT.md and report/card.svg." },
    .{ .name = "rules", .description = "Read or append port behavior rules in zig/RULES.md." },
    .{ .name = "map", .description = "List every unit, Zig package, recording status and last gate." },
    .{ .name = "log", .description = "Read the append-only audit log (zig/audit.jsonl)." },
    .{ .name = "selftest", .description = "Plant wrong Zig ports and verify diff/gate refuse each." },
    .{ .name = "package", .description = "Lay out npm/release packaging files." },
    .{ .name = "doctor", .description = "Check Zig 0.16+ and language toolchains on PATH." },
    .{ .name = "app_record", .description = "Record whole-app CLI or HTTP behavior into zig/app-cases/." },
    .{ .name = "app_replay", .description = "Replay recorded whole-app cases against original or zig/app." },
    .{ .name = "app_front_door", .description = "Scaffold zig/app front-door executable." },
    .{ .name = "app_wire", .description = "Wire a gated unit into zig/app." },
    .{ .name = "app_lift", .description = "Lift zig/app into a pure Zig binary." },
    .{ .name = "app_drift", .description = "Check original and Zig build against zig/app-cases/." },
    .{ .name = "obligations", .description = "Inventory exports, commands, flags, routes, env vars and error paths." },
    .{ .name = "obligations_check", .description = "Report obligations blocking app lift." },
    .{ .name = "obligations_fallbacks", .description = "Process front-door fallback journals." },
    .{ .name = "new", .description = "Start a new Zig CLI app, spec first." },
    .{ .name = "spec_check", .description = "Build and verify a spec-first Zig app against approved cases." },
};

fn strArg(args: std.json.ObjectMap, key: []const u8) ?[]const u8 {
    if (args.get(key)) |v| if (v == .string) return v.string;
    return null;
}

fn boolArg(args: std.json.ObjectMap, key: []const u8) bool {
    if (args.get(key)) |v| if (v == .bool) return v.bool;
    return false;
}

fn intArg(args: std.json.ObjectMap, key: []const u8) ?i64 {
    if (args.get(key)) |v| if (v == .integer) return v.integer;
    return null;
}

fn jsonTextResult(arena: std.mem.Allocator, val: anytype) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(val, .{ .whitespace = .indent_2 }, &aw.writer);
    return aw.toOwnedSlice();
}

fn callTool(arena: std.mem.Allocator, io: std.Io, name: []const u8, args: std.json.ObjectMap) ![]u8 {
    if (std.mem.eql(u8, name, "doctor")) {
        return jsonTextResult(arena, try doctor.check(arena, io));
    } else if (std.mem.eql(u8, name, "analyze")) {
        const root = strArg(args, "root") orelse ".";
        const lang_opt = if (strArg(args, "lang")) |ls| Lang.fromStr(ls) else null;
        return jsonTextResult(arena, try analyze.analyze(arena, io, root, lang_opt, boolArg(args, "whole_app")));
    } else if (std.mem.eql(u8, name, "bridge")) {
        const root = strArg(args, "root") orelse ".";
        const unit = strArg(args, "unit") orelse return error.MissingUnit;
        const lang_opt = if (strArg(args, "lang")) |ls| Lang.fromStr(ls) else null;
        return jsonTextResult(arena, try bridge.bridgeUnit(arena, io, .{
            .root = root,
            .unit = unit,
            .name = strArg(args, "name"),
            .kind = strArg(args, "kind"),
            .force = boolArg(args, "force"),
            .lang = lang_opt,
        }));
    } else if (std.mem.eql(u8, name, "refresh")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try bridge.refreshPkg(arena, io, pkg, &.{}));
    } else if (std.mem.eql(u8, name, "record")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        const cnt: usize = if (intArg(args, "count")) |c| @intCast(@max(1, c)) else 50;
        return jsonTextResult(arena, try harness.record(arena, io, pkg, .{
            .count = cnt,
            .inputs_file = strArg(args, "inputs"),
            .no_traps = boolArg(args, "no_traps"),
        }));
    } else if (std.mem.eql(u8, name, "build")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        try harness.buildPackage(arena, io, pkg, boolArg(args, "release"));
        return jsonTextResult(arena, .{ .built = true, .pkg_dir = pkg });
    } else if (std.mem.eql(u8, name, "diff")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try harness.diff(arena, io, pkg, .{ .redact = boolArg(args, "redact") }));
    } else if (std.mem.eql(u8, name, "bench")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try harness.bench(arena, io, pkg, 200, &.{}));
    } else if (std.mem.eql(u8, name, "fuzz")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        const cnt: usize = if (intArg(args, "cases")) |c| @intCast(@max(1, c)) else 200;
        return jsonTextResult(arena, try harness.runFuzz(arena, io, pkg, .{ .cases = cnt }));
    } else if (std.mem.eql(u8, name, "shadow")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        const p = try shadow.generateShadow(arena, io, pkg, strArg(args, "out"));
        return jsonTextResult(arena, .{ .shadow_path = p });
    } else if (std.mem.eql(u8, name, "gate")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        const ho: usize = if (intArg(args, "held_out_cases")) |n| @intCast(@max(0, n)) else gate.HELD_OUT_CASES;
        return jsonTextResult(arena, try gate.gate(arena, io, pkg, .{ .held_out_cases = ho }));
    } else if (std.mem.eql(u8, name, "enable")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try enable.enable(arena, io, pkg, &.{}, boolArg(args, "partial"), boolArg(args, "force")));
    } else if (std.mem.eql(u8, name, "disable")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try enable.disable(arena, io, pkg));
    } else if (std.mem.eql(u8, name, "report")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try report.generate(arena, io, pkg, strArg(args, "out"), 200, &.{}));
    } else if (std.mem.eql(u8, name, "rules")) {
        const root = strArg(args, "root") orelse ".";
        if (strArg(args, "add")) |a| {
            return jsonTextResult(arena, try rules.addRules(arena, io, root, &.{a}));
        }
        const rl = try rules.listRules(arena, io, root);
        return jsonTextResult(arena, .{ .file = rl.file, .rules = rl.rules.items });
    } else if (std.mem.eql(u8, name, "map")) {
        const repo = strArg(args, "repo") orelse ".";
        return jsonTextResult(arena, try port_map.buildMap(arena, io, repo, &.{}));
    } else if (std.mem.eql(u8, name, "log")) {
        const repo = strArg(args, "repo") orelse ".";
        return audit.formatLog(arena, io, repo, true);
    } else if (std.mem.eql(u8, name, "selftest")) {
        return jsonTextResult(arena, try selftest.run(arena, io, .{ .strict = boolArg(args, "strict") }));
    } else if (std.mem.eql(u8, name, "package")) {
        const pkg = strArg(args, "crate_dir") orelse strArg(args, "pkg_dir") orelse ".";
        return jsonTextResult(arena, try package.scaffoldPackage(arena, io, pkg, strArg(args, "name"), strArg(args, "version"), strArg(args, "out"), boolArg(args, "dry_run")));
    } else if (std.mem.eql(u8, name, "app_replay")) {
        const repo = strArg(args, "repo") orelse ".";
        return jsonTextResult(arena, try app.replayApp(arena, io, repo, null));
    } else if (std.mem.eql(u8, name, "app_front_door")) {
        const repo = strArg(args, "repo") orelse ".";
        return jsonTextResult(arena, try app.frontDoor(arena, io, repo, boolArg(args, "no_check"), boolArg(args, "library"), &.{}));
    } else if (std.mem.eql(u8, name, "app_wire")) {
        const repo = strArg(args, "repo") orelse ".";
        const unit = strArg(args, "unit") orelse return error.MissingUnit;
        try app.wireUnit(arena, io, repo, unit, &.{}, &.{}, boolArg(args, "no_check"));
        return jsonTextResult(arena, .{ .wired = unit });
    } else if (std.mem.eql(u8, name, "app_lift")) {
        const repo = strArg(args, "repo") orelse ".";
        return jsonTextResult(arena, try app.liftApp(arena, io, repo));
    } else if (std.mem.eql(u8, name, "app_drift")) {
        const repo = strArg(args, "repo") orelse ".";
        return jsonTextResult(arena, try app.driftApp(arena, io, repo, null));
    } else if (std.mem.eql(u8, name, "obligations")) {
        const repo = strArg(args, "repo") orelse ".";
        if (boolArg(args, "evidence")) return jsonTextResult(arena, try obligations.collectEvidence(arena, io, repo, null));
        return jsonTextResult(arena, try obligations.collectLedger(arena, io, repo, null));
    } else if (std.mem.eql(u8, name, "obligations_check")) {
        const repo = strArg(args, "repo") orelse ".";
        return jsonTextResult(arena, try obligations.checkStanding(arena, io, repo, null));
    } else if (std.mem.eql(u8, name, "new")) {
        const dir = strArg(args, "dir") orelse return error.MissingDir;
        return jsonTextResult(arena, try spec.newApp(arena, io, dir, strArg(args, "name")));
    } else if (std.mem.eql(u8, name, "spec_check")) {
        const dir = strArg(args, "dir") orelse ".";
        return jsonTextResult(arena, try spec.check(arena, io, dir, strArg(args, "case")));
    }
    return error.UnknownTool;
}

pub fn handleJsonRpcLine(arena: std.mem.Allocator, io: std.Io, line: []const u8) !?[]u8 {
    const trimmed = std.mem.trim(u8, line, " \t\r\n");
    if (trimmed.len == 0) return null;

    const parsed = std.json.parseFromSlice(std.json.Value, arena, trimmed, .{}) catch {
        return try arena.dupe(u8, "{\"jsonrpc\":\"2.0\",\"id\":null,\"error\":{\"code\":-32700,\"message\":\"Parse error\"}}\n");
    };
    if (parsed.value != .object) return null;
    const obj = parsed.value.object;
    const method = if (obj.get("method")) |mv| (if (mv == .string) mv.string else "") else "";
    const id_val = obj.get("id") orelse return null; // notification

    var id_aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(id_val, .{}, &id_aw.writer);
    const id_json = id_aw.written();

    var out: std.Io.Writer.Allocating = .init(arena);
    if (std.mem.eql(u8, method, "initialize")) {
        try out.writer.print(
            "{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{\"protocolVersion\":\"2025-06-18\",\"capabilities\":{{\"tools\":{{}},\"prompts\":{{}}}},\"serverInfo\":{{\"name\":\"zig-anything\",\"version\":\"{s}\"}},\"instructions\":",
            .{ id_json, fs_util.VERSION },
        );
        try std.json.Stringify.value(INSTRUCTIONS, .{}, &out.writer);
        try out.writer.writeAll("}}\n");
    } else if (std.mem.eql(u8, method, "ping")) {
        try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{}}}}\n", .{id_json});
    } else if (std.mem.eql(u8, method, "tools/list")) {
        try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{\"tools\":[", .{id_json});
        for (TOOLS, 0..) |t, i| {
            if (i > 0) try out.writer.writeByte(',');
            try out.writer.writeAll("{\"name\":");
            try std.json.Stringify.value(t.name, .{}, &out.writer);
            try out.writer.writeAll(",\"description\":");
            try std.json.Stringify.value(t.description, .{}, &out.writer);
            try out.writer.writeAll(",\"inputSchema\":{\"type\":\"object\",\"properties\":{}}}");
        }
        try out.writer.writeAll("]}}\n");
    } else if (std.mem.eql(u8, method, "prompts/list")) {
        try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{\"prompts\":[{{\"name\":\"port-unit\",\"description\":\"Port one unit to Zig and prove behavior with gate\"}}]}}}}\n", .{id_json});
    } else if (std.mem.eql(u8, method, "prompts/get")) {
        try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{\"messages\":[{{\"role\":\"user\",\"content\":{{\"type\":\"text\",\"text\":", .{id_json});
        try std.json.Stringify.value(INSTRUCTIONS, .{}, &out.writer);
        try out.writer.writeAll("}}}]}}\n");
    } else if (std.mem.eql(u8, method, "tools/call")) {
        const empty_obj = std.json.ObjectMap.empty;
        const params = if (obj.get("params")) |pv| (if (pv == .object) pv.object else empty_obj) else empty_obj;
        const tname = strArg(params, "name") orelse "";
        const targs = if (params.get("arguments")) |av| (if (av == .object) av.object else empty_obj) else empty_obj;
        if (callTool(arena, io, tname, targs)) |text| {
            try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{\"content\":[{{\"type\":\"text\",\"text\":", .{id_json});
            try std.json.Stringify.value(text, .{}, &out.writer);
            try out.writer.writeAll("}]}}\n");
        } else |err| {
            try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"result\":{{\"isError\":true,\"content\":[{{\"type\":\"text\",\"text\":", .{id_json});
            try std.json.Stringify.value(@errorName(err), .{}, &out.writer);
            try out.writer.writeAll("}]}}\n");
        }
    } else {
        try out.writer.print("{{\"jsonrpc\":\"2.0\",\"id\":{s},\"error\":{{\"code\":-32601,\"message\":\"Method not found\"}}}}\n", .{id_json});
    }
    return try out.toOwnedSlice();
}

pub fn serve(gpa: std.mem.Allocator, io: std.Io) !void {
    var buf: [65536]u8 = undefined;
    var reader = std.Io.File.stdin().readerStreaming(io, &buf);
    while (try reader.interface.takeDelimiter('\n')) |line| {
        var arena_state = std.heap.ArenaAllocator.init(gpa);
        defer arena_state.deinit();
        if (try handleJsonRpcLine(arena_state.allocator(), io, line)) |resp| {
            try fs_util.writeStdout(io, resp);
        }
    }
}

test "mcp handleJsonRpcLine serves initialize and tools/list" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const r1 = (try handleJsonRpcLine(arena, io, "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\"}")).?;
    try std.testing.expect(std.mem.indexOf(u8, r1, "\"name\":\"zig-anything\"") != null);

    const r2 = (try handleJsonRpcLine(arena, io, "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/list\"}")).?;
    try std.testing.expect(std.mem.indexOf(u8, r2, "\"gate\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, r2, "\"selftest\"") != null);
}
