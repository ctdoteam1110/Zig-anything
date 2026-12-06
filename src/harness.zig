const std = @import("std");
const fs_util = @import("fs_util.zig");
const bridge = @import("bridge.zig");
const codegen = @import("codegen.zig");
const codec = @import("codec.zig");
const mismatch = @import("mismatch.zig");
const fuzz = @import("fuzz.zig");
const recording = @import("recording.zig");
const Lang = @import("lang.zig").Lang;

pub const SCHEMA_DIFF = "zig-anything/diff@1";
pub const SCHEMA_BENCH = "zig-anything/bench@1";
pub const SCHEMA_FUZZ = "zig-anything/fuzz@1";

pub const RecordOptions = struct {
    count: usize = 50,
    seed: u64 = 0x51a7_c0de_2026_0001,
    no_traps: bool = false,
    inputs_file: ?[]const u8 = null,
    float_tolerance: ?f64 = null,
    allow_large_tolerance: bool = false,
    ignore_key_order: ?bool = null,
    messages: ?bool = null,
    pin_clock: ?bool = null,
    allow_dropped: ?usize = null,
    resolve_from: ?[]const u8 = null,
    module: ?[]const u8 = null,
    node_args: []const []const u8 = &.{},
    from_tests: bool = false,
    test_command: []const []const u8 = &.{},
    sandbox: bool = false,
};

pub const RecordSummary = struct {
    cases_recorded: usize,
    generated: usize,
    dropped: usize,
    nondeterministic: usize,
    files: usize,
    fingerprint: []const u8,
};

pub const DiffOptions = struct {
    ignore_key_order: bool = false,
    float_tolerance: ?f64 = null,
    allow_large_tolerance: bool = false,
    redact: bool = false,
    json: bool = false,
    module: ?[]const u8 = null,
    node_args: []const []const u8 = &.{},
    accept_dropped: ?usize = null,
};

pub const DiffSummary = struct {
    schema: []const u8 = SCHEMA_DIFF,
    matched: usize,
    total: usize,
    known_diffs_applied: usize,
    stalled: bool,
    comparison: []const u8,
    mismatches: []const mismatch.Mismatch,
    groups: []const mismatch.Group,
    recording_ok: bool,
    recording_message: []const u8,
};

pub const BenchFnStat = struct {
    fn_name: []const u8,
    cases: usize,
    orig_ms: f64,
    zig_ms: f64,
    speedup: f64,
    verdict: []const u8,
};

pub const BenchSummary = struct {
    schema: []const u8 = SCHEMA_BENCH,
    pkg_dir: []const u8,
    functions: []const BenchFnStat,
    overall_speedup: f64,
    verdict: []const u8,
};

pub const FuzzRunOptions = struct {
    cases: usize = 200,
    seed: ?u64 = null,
    time_secs: ?f64 = null,
    keep: ?enum { mismatches, all } = null,
    generator: ?[]const u8 = null,
    json: bool = false,
    node_args: []const []const u8 = &.{},
};

pub const FuzzSummary = struct {
    schema: []const u8 = SCHEMA_FUZZ,
    seed: u64,
    rounds: usize,
    tested: usize,
    mismatches: usize,
    kept_added: usize,
    groups: []const mismatch.Group,
    sample_mismatches: []const mismatch.Mismatch,
};

fn buildUnitNameEnvKey(arena: std.mem.Allocator, pkg_name: []const u8) ![]u8 {
    var trimmed = pkg_name;
    if (std.mem.endsWith(u8, trimmed, "-zig")) {
        trimmed = trimmed[0 .. trimmed.len - 4];
    } else if (std.mem.endsWith(u8, trimmed, "-rs")) {
        trimmed = trimmed[0 .. trimmed.len - 3];
    }
    var aw: std.Io.Writer.Allocating = .init(arena);
    try aw.writer.writeAll("ZIG_ANYTHING_UNIT_");
    for (trimmed) |c| {
        if (std.ascii.isAlphanumeric(c)) {
            try aw.writer.writeByte(std.ascii.toUpper(c));
        } else {
            try aw.writer.writeByte('_');
        }
    }
    return aw.toOwnedSlice();
}

pub fn buildPackage(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, release: bool) !void {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const argv: []const []const u8 = if (release)
        &.{ "zig", "build", "-Doptimize=ReleaseFast" }
    else
        &.{ "zig", "build" };
    var res = try fs_util.runProcess(arena, io, argv, pkg_dir, null);
    defer res.deinit(arena);
    if (!res.ok()) {
        try fs_util.writeStderr(io, res.stderr);
        return error.BuildFailed;
    }
}

fn findPythonBin(arena: std.mem.Allocator, io: std.Io) []const u8 {
    if (fs_util.findExecutable(arena, io, &.{ "python3", "python" })) |p| return p;
    return "python";
}

fn compileCShared(arena: std.mem.Allocator, io: std.Io, repo_root: []const u8, files: []const []const u8, out_lib: []const u8) !void {
    var argv: std.ArrayList([]const u8) = .empty;
    try argv.appendSlice(arena, &.{ "zig", "cc", "-shared", "-O2", "-ffp-contract=off" });
    if (@import("builtin").os.tag == .windows) {
        try argv.append(arena, "-Wl,--export-all-symbols");
    } else {
        try argv.append(arena, "-fPIC");
    }
    for (files) |f| {
        if (std.mem.endsWith(u8, f, ".c")) {
            try argv.append(arena, try fs_util.joinPath(arena, &.{ repo_root, f }));
        }
    }
    try argv.appendSlice(arena, &.{ "-o", out_lib });
    var res = try fs_util.runProcess(arena, io, argv.items, repo_root, null);
    defer res.deinit(arena);
    if (!res.ok()) {
        try fs_util.writeStderr(io, res.stderr);
        return error.CCompileFailed;
    }
}

fn jsonQuoteString(arena: std.mem.Allocator, s: []const u8) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(s, .{}, &aw.writer);
    return aw.toOwnedSlice();
}

/// Write a standalone Node.js driver script that invokes either original TS/JS exports or `index.cjs`.
fn writeNodeDriver(
    arena: std.mem.Allocator,
    io: std.Io,
    driver_path: []const u8,
    target_mod_path: []const u8,
    pin_clock: bool,
) !void {
    const body = try std.fmt.allocPrint(arena,
        \\import fs from 'node:fs';
        \\import path from 'node:path';
        \\import {{ createRequire }} from 'node:module';
        \\import {{ pathToFileURL }} from 'node:url';
        \\const require = createRequire(import.meta.url);
        \\
        \\function encode(v) {{
        \\  if (v === undefined) return {{ $undefined: true }};
        \\  if (typeof v === 'number') {{
        \\    if (Number.isNaN(v)) return {{ $num: 'NaN' }};
        \\    if (v === Infinity) return {{ $num: 'Infinity' }};
        \\    if (v === -Infinity) return {{ $num: '-Infinity' }};
        \\    if (Object.is(v, -0)) return {{ $num: '-0' }};
        \\    return v;
        \\  }}
        \\  if (Array.isArray(v)) return v.map(encode);
        \\  if (v && typeof v === 'object') {{
        \\    const out = {{}};
        \\    for (const k of Object.keys(v)) out[k] = encode(v[k]);
        \\    return out;
        \\  }}
        \\  return v;
        \\}}
        \\
        \\function decode(v) {{
        \\  if (v && typeof v === 'object' && !Array.isArray(v)) {{
        \\    const ks = Object.keys(v);
        \\    if (ks.length === 1) {{
        \\      if (v.$undefined === true) return undefined;
        \\      if (typeof v.$num === 'string') {{
        \\        if (v.$num === 'NaN') return NaN;
        \\        if (v.$num === 'Infinity') return Infinity;
        \\        if (v.$num === '-Infinity') return -Infinity;
        \\        if (v.$num === '-0') return -0;
        \\      }}
        \\    }}
        \\    const out = {{}};
        \\    for (const k of ks) out[k] = decode(v[k]);
        \\    return out;
        \\  }}
        \\  if (Array.isArray(v)) return v.map(decode);
        \\  return v;
        \\}}
        \\
        \\async function main() {{
        \\  const pin = {s};
        \\  if (pin) {{
        \\    let seed = 1234567;
        \\    Date.now = () => 1700000000000;
        \\    Math.random = () => {{ seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }};
        \\  }}
        \\  const targetPath = {s};
        \\  let mod;
        \\  if (targetPath.endsWith('.cjs')) {{
        \\    mod = require(targetPath);
        \\  }} else {{
        \\    mod = await import(pathToFileURL(targetPath).href);
        \\  }}
        \\  const reqPath = process.argv[2];
        \\  const lines = fs.readFileSync(reqPath, 'utf8').split(/\r?\n/).filter(Boolean);
        \\  const origWrite = process.stdout.write.bind(process.stdout);
        \\  const results = [];
        \\  for (const line of lines) {{
        \\    const c = JSON.parse(line);
        \\    const fn = mod[c.fn];
        \\    let captured = '';
        \\    process.stdout.write = (chunk) => {{ captured += String(chunk); return true; }};
        \\    const args = (c.args || []).map(decode);
        \\    const beforeJson = JSON.stringify(args.map(encode));
        \\    const t0 = performance.now();
        \\    let entry;
        \\    try {{
        \\      if (typeof fn !== 'function') throw new ReferenceError('missing export ' + c.fn);
        \\      let ret = fn(...args);
        \\      if (ret && typeof ret.then === 'function') ret = await ret;
        \\      const dt = performance.now() - t0;
        \\      const afterJson = JSON.stringify(args.map(encode));
        \\      entry = {{ fn: c.fn, args: c.args, ok: encode(ret), post: true, dt_ms: dt }};
        \\      if (afterJson !== beforeJson) entry.args_after = JSON.parse(afterJson);
        \\      if (captured.length > 0) entry.stdout = captured;
        \\    }} catch (err) {{
        \\      const dt = performance.now() - t0;
        \\      const afterJson = JSON.stringify(args.map(encode));
        \\      entry = {{
        \\        fn: c.fn,
        \\        args: c.args,
        \\        err: {{ type: (err && err.name) || 'Error', message: (err && err.message) || String(err) }},
        \\        post: true,
        \\        dt_ms: dt,
        \\      }};
        \\      if (afterJson !== beforeJson) entry.args_after = JSON.parse(afterJson);
        \\      if (captured.length > 0) entry.stdout = captured;
        \\    }} finally {{
        \\      process.stdout.write = origWrite;
        \\    }}
        \\    results.push(JSON.stringify(entry));
        \\  }}
        \\  origWrite(results.join('\n') + (results.length ? '\n' : ''));
        \\}}
        \\main().catch((e) => {{ console.error(e); process.exit(1); }});
        \\
    , .{
        if (pin_clock) "true" else "false",
        try jsonQuoteString(arena, target_mod_path),
    });
    try fs_util.writeFile(io, driver_path, body);
}

fn writePythonDriver(
    arena: std.mem.Allocator,
    io: std.Io,
    driver_path: []const u8,
    sys_path_dir: []const u8,
    module_name: []const u8,
    pin_clock: bool,
) !void {
    const body = try std.fmt.allocPrint(arena,
        \\import importlib, io, json, math, os, sys, time
        \\sys.path.insert(0, {s})
        \\if {s}:
        \\    import random
        \\    time.time = lambda: 1700000000.0
        \\    random.seed(1234567)
        \\
        \\def encode(v):
        \\    if isinstance(v, float):
        \\        if math.isnan(v): return {{"$num": "NaN"}}
        \\        if math.isinf(v): return {{"$num": "Infinity" if v > 0 else "-Infinity"}}
        \\        if v == 0.0 and math.copysign(1.0, v) < 0: return {{"$num": "-0"}}
        \\        return v
        \\    if isinstance(v, tuple): return [encode(x) for x in v]
        \\    if isinstance(v, list): return [encode(x) for x in v]
        \\    if isinstance(v, dict): return {{str(k): encode(val) for k, val in v.items()}}
        \\    return v
        \\
        \\def decode(v):
        \\    if isinstance(v, dict):
        \\        if len(v) == 1 and "$num" in v:
        \\            s = v["$num"]
        \\            if s == "NaN": return float("nan")
        \\            if s == "Infinity": return float("inf")
        \\            if s == "-Infinity": return float("-inf")
        \\            if s == "-0": return -0.0
        \\        return {{k: decode(val) for k, val in v.items()}}
        \\    if isinstance(v, list): return [decode(x) for x in v]
        \\    return v
        \\
        \\mod = importlib.import_module({s})
        \\req_path = sys.argv[1]
        \\with open(req_path, "r", encoding="utf-8") as fh:
        \\    lines = [l.strip() for l in fh if l.strip()]
        \\real_out = sys.stdout
        \\out_lines = []
        \\for line in lines:
        \\    c = json.loads(line)
        \\    fn = getattr(mod, c["fn"])
        \\    args = [decode(a) for a in c.get("args", [])]
        \\    before = json.dumps([encode(a) for a in args])
        \\    buf = io.StringIO()
        \\    sys.stdout = buf
        \\    t0 = time.perf_counter()
        \\    try:
        \\        ret = fn(*args)
        \\        dt = (time.perf_counter() - t0) * 1000.0
        \\        after = json.dumps([encode(a) for a in args])
        \\        rec = {{"fn": c["fn"], "args": c["args"], "ok": encode(ret), "post": True, "dt_ms": dt}}
        \\        if after != before: rec["args_after"] = json.loads(after)
        \\        if buf.getvalue(): rec["stdout"] = buf.getvalue()
        \\    except Exception as exc:
        \\        dt = (time.perf_counter() - t0) * 1000.0
        \\        after = json.dumps([encode(a) for a in args])
        \\        rec = {{"fn": c["fn"], "args": c["args"], "err": {{"type": type(exc).__name__, "message": str(exc)}}, "post": True, "dt_ms": dt}}
        \\        if after != before: rec["args_after"] = json.loads(after)
        \\        if buf.getvalue(): rec["stdout"] = buf.getvalue()
        \\    finally:
        \\        sys.stdout = real_out
        \\    out_lines.append(json.dumps(rec))
        \\real_out.write("\n".join(out_lines) + ("\n" if out_lines else ""))
        \\
    , .{
        try jsonQuoteString(arena, sys_path_dir),
        if (pin_clock) "True" else "False",
        try jsonQuoteString(arena, module_name),
    });
    try fs_util.writeFile(io, driver_path, body);
}

fn writeCDriver(
    arena: std.mem.Allocator,
    io: std.Io,
    driver_path: []const u8,
    shared_lib_path: []const u8,
    m: bridge.Manifest,
    use_ffi_dispatcher: bool,
) !void {
    var aw: std.Io.Writer.Allocating = .init(arena);
    try aw.writer.print(
        \\import ctypes, json, math, sys, time
        \\lib = ctypes.CDLL({s})
        \\use_ffi = {s}
        \\if use_ffi:
        \\    lib.zig_anything_call.argtypes = [ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t]
        \\    lib.zig_anything_call.restype = ctypes.c_size_t
        \\    lib.zig_anything_free.argtypes = [ctypes.c_size_t, ctypes.c_size_t]
        \\    lib.zig_anything_free.restype = None
        \\
    , .{
        try jsonQuoteString(arena, shared_lib_path),
        if (use_ffi_dispatcher) "True" else "False",
    });

    if (!use_ffi_dispatcher) {
        try aw.writer.writeAll("SIGS = {\n");
        for (m.exports) |ex| {
            const ret_ct = if (std.mem.eql(u8, ex.return_type, "int"))
                "ctypes.c_longlong"
            else if (std.mem.eql(u8, ex.return_type, "bool_t"))
                "ctypes.c_bool"
            else
                "ctypes.c_double";
            try aw.writer.print("  \"{s}\": ({s}, [", .{ ex.name, ret_ct });
            for (ex.param_types, 0..) |pt, i| {
                if (i > 0) try aw.writer.writeAll(", ");
                const arg_ct = if (std.mem.eql(u8, pt, "int"))
                    "ctypes.c_longlong"
                else if (std.mem.eql(u8, pt, "bool_t"))
                    "ctypes.c_bool"
                else
                    "ctypes.c_double";
                try aw.writer.writeAll(arg_ct);
            }
            try aw.writer.writeAll("]),\n");
        }
        try aw.writer.writeAll("}\n");
    }

    try aw.writer.writeAll(
        \\with open(sys.argv[1], "r", encoding="utf-8") as fh:
        \\    lines = [l.strip() for l in fh if l.strip()]
        \\out = []
        \\for line in lines:
        \\    c = json.loads(line)
        \\    t0 = time.perf_counter()
        \\    if use_ffi:
        \\        fb = c["fn"].encode("utf-8")
        \\        ab = json.dumps(c.get("args", [])).encode("utf-8")
        \\        fbuf = ctypes.create_string_buffer(fb)
        \\        abuf = ctypes.create_string_buffer(ab)
        \\        olen = ctypes.c_size_t(0)
        \\        optr = lib.zig_anything_call(ctypes.addressof(fbuf), len(fb), ctypes.addressof(abuf), len(ab), ctypes.addressof(olen))
        \\        raw = ctypes.string_at(optr, olen.value)
        \\        lib.zig_anything_free(optr, olen.value)
        \\        dt = (time.perf_counter() - t0) * 1000.0
        \\        payload = json.loads(raw.decode("utf-8"))
        \\        rec = {"fn": c["fn"], "args": c["args"], "dt_ms": dt, "post": True}
        \\        if "err" in payload: rec["err"] = payload["err"]
        \\        else: rec["ok"] = payload.get("ok")
        \\        out.append(json.dumps(rec))
        \\    else:
        \\        ret_t, arg_ts = SIGS[c["fn"]]
        \\        fn = getattr(lib, c["fn"])
        \\        fn.restype = ret_t
        \\        fn.argtypes = arg_ts
        \\        cargs = []
        \\        for val, at in zip(c.get("args", []), arg_ts):
        \\            if at is ctypes.c_longlong:
        \\                cargs.append(int(val))
        \\            elif at is ctypes.c_bool:
        \\                cargs.append(bool(val))
        \\            else:
        \\                if isinstance(val, dict) and "$num" in val:
        \\                    s = val["$num"]
        \\                    cargs.append(float("nan") if s == "NaN" else float("inf") if s == "Infinity" else float("-inf") if s == "-Infinity" else -0.0)
        \\                else:
        \\                    cargs.append(float(val))
        \\        res = fn(*cargs)
        \\        dt = (time.perf_counter() - t0) * 1000.0
        \\        if isinstance(res, float):
        \\            if math.isnan(res): res = {"$num": "NaN"}
        \\            elif math.isinf(res): res = {"$num": "Infinity" if res > 0 else "-Infinity"}
        \\            elif res == 0.0 and math.copysign(1.0, res) < 0: res = {"$num": "-0"}
        \\        out.append(json.dumps({"fn": c["fn"], "args": c["args"], "ok": res, "dt_ms": dt, "post": True}))
        \\sys.stdout.write("\n".join(out) + ("\n" if out else ""))
        \\
    );
    try fs_util.writeFile(io, driver_path, aw.written());
}

fn executeCalls(
    arena: std.mem.Allocator,
    io: std.Io,
    pkg_dir_in: []const u8,
    m: bridge.Manifest,
    calls: []const fuzz.GeneratedCall,
    on_port: bool,
    node_args: []const []const u8,
    module_override: ?[]const u8,
) ![]const []const u8 {
    if (calls.len == 0) return &.{};
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const repo_root = try m.resolveRoot(arena, io, pkg_dir);
    const l = Lang.fromStr(m.lang) orelse .ts;

    const work_dir = try fs_util.joinPath(arena, &.{ pkg_dir, ".zig-anything" });
    try fs_util.ensureDir(io, work_dir);
    const req_path = try fs_util.joinPath(arena, &.{ work_dir, if (on_port) "req_port.jsonl" else "req_orig.jsonl" });

    var req_aw: std.Io.Writer.Allocating = .init(arena);
    for (calls) |c| {
        try req_aw.writer.writeAll("{\"fn\":");
        try std.json.Stringify.value(c.fn_name, .{}, &req_aw.writer);
        try req_aw.writer.writeAll(",\"args\":");
        try req_aw.writer.writeAll(c.args_json);
        try req_aw.writer.writeAll("}\n");
    }
    try fs_util.writeFile(io, req_path, req_aw.written());

    var env = try fs_util.createInheritedEnv(arena);
    if (m.pin_clock) try env.put("TZ", "UTC");
    const unit_key = try buildUnitNameEnvKey(arena, m.name);
    if (!on_port) {
        try env.put(unit_key, "original");
        try env.put("ZIG_ANYTHING_MODE", "old");
    } else {
        try env.put("ZIG_ANYTHING_MODE", "new");
    }

    var res: fs_util.ProcessResult = undefined;
    if (l == .ts) {
        const drv = try fs_util.joinPath(arena, &.{ work_dir, if (on_port) "drv_port.mjs" else "drv_orig.mjs" });
        const target = if (on_port)
            (module_override orelse try fs_util.joinPath(arena, &.{ pkg_dir, "index.cjs" }))
        else
            try fs_util.joinPath(arena, &.{ repo_root, m.files[0] });
        try writeNodeDriver(arena, io, drv, target, m.pin_clock);

        var argv: std.ArrayList([]const u8) = .empty;
        try argv.append(arena, "node");
        for (node_args) |na| try argv.append(arena, na);
        if (!on_port and std.mem.endsWith(u8, target, ".ts")) {
            try argv.append(arena, "--experimental-strip-types");
        }
        try argv.appendSlice(arena, &.{ drv, req_path });
        res = try fs_util.runProcess(arena, io, argv.items, repo_root, &env);
    } else if (l == .python) {
        const py_bin = findPythonBin(arena, io);
        const drv = try fs_util.joinPath(arena, &.{ work_dir, if (on_port) "drv_port.py" else "drv_orig.py" });
        if (on_port) {
            const lib_ident = try codegen.sanitizeIdent(arena, m.name);
            const py_dir = try fs_util.joinPath(arena, &.{ pkg_dir, "python" });
            try writePythonDriver(arena, io, drv, py_dir, lib_ident, m.pin_clock);
        } else {
            const orig_full = try fs_util.joinPath(arena, &.{ repo_root, m.files[0] });
            const orig_dir = std.fs.path.dirname(orig_full) orelse repo_root;
            const stem = std.fs.path.stem(m.files[0]);
            try writePythonDriver(arena, io, drv, orig_dir, stem, m.pin_clock);
        }
        res = try fs_util.runProcess(arena, io, &.{ py_bin, drv, req_path }, repo_root, &env);
    } else if (l == .c) {
        const py_bin = findPythonBin(arena, io);
        const drv = try fs_util.joinPath(arena, &.{ work_dir, if (on_port) "drv_c_port.py" else "drv_c_orig.py" });
        const lib_ident = try codegen.sanitizeIdent(arena, m.name);
        const lib_path = if (on_port) blk: {
            const win_p = try fs_util.joinPath(arena, &.{ pkg_dir, "zig-out/bin", try std.fmt.allocPrint(arena, "{s}{s}", .{ lib_ident, fs_util.sharedLibExt() }) });
            const unix_p = try fs_util.joinPath(arena, &.{ pkg_dir, "zig-out/lib", try std.fmt.allocPrint(arena, "lib{s}{s}", .{ lib_ident, fs_util.sharedLibExt() }) });
            break :blk if (fs_util.fileExists(io, win_p)) win_p else unix_p;
        } else blk: {
            const tmp_c_lib = try fs_util.joinPath(arena, &.{ work_dir, try std.fmt.allocPrint(arena, "orig_{s}{s}", .{ lib_ident, fs_util.sharedLibExt() }) });
            try compileCShared(arena, io, repo_root, m.files, tmp_c_lib);
            break :blk tmp_c_lib;
        };
        try writeCDriver(arena, io, drv, lib_path, m, on_port);
        res = try fs_util.runProcess(arena, io, &.{ py_bin, drv, req_path }, repo_root, &env);
    } else {
        // Fallback for non-TS/Py/C languages using built shared library when on_port
        if (!on_port) return error.RuntimeDriverUnavailable;
        const py_bin = findPythonBin(arena, io);
        const drv = try fs_util.joinPath(arena, &.{ work_dir, "drv_c_port.py" });
        const lib_ident = try codegen.sanitizeIdent(arena, m.name);
        const win_p = try fs_util.joinPath(arena, &.{ pkg_dir, "zig-out/bin", try std.fmt.allocPrint(arena, "{s}{s}", .{ lib_ident, fs_util.sharedLibExt() }) });
        const unix_p = try fs_util.joinPath(arena, &.{ pkg_dir, "zig-out/lib", try std.fmt.allocPrint(arena, "lib{s}{s}", .{ lib_ident, fs_util.sharedLibExt() }) });
        try writeCDriver(arena, io, drv, if (fs_util.fileExists(io, win_p)) win_p else unix_p, m, true);
        res = try fs_util.runProcess(arena, io, &.{ py_bin, drv, req_path }, repo_root, &env);
    }
    defer res.deinit(arena);
    if (!res.ok()) {
        try fs_util.writeStderr(io, res.stderr);
        return error.DriverExecutionFailed;
    }

    var lines: std.ArrayList([]const u8) = .empty;
    var it = fs_util.splitLinesIter(res.stdout);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len > 0) try lines.append(arena, try arena.dupe(u8, line));
    }
    return lines.toOwnedSlice(arena);
}

pub fn record(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, opts: RecordOptions) !RecordSummary {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    var m = try bridge.loadManifest(arena, io, pkg_dir);
    const repo_root = try m.resolveRoot(arena, io, pkg_dir);

    if (opts.float_tolerance) |tol| {
        if (tol > 1e-6 and !opts.allow_large_tolerance) {
            return error.ToleranceTooLargeWithoutAllowFlag;
        }
        m.float_tolerance = tol;
    }
    if (opts.ignore_key_order) |iko| m.ignore_key_order = iko;
    if (opts.messages) |msg| m.messages = msg;
    if (opts.pin_clock) |pc| m.pin_clock = pc;
    try m.save(arena, io, pkg_dir);

    if (m.pin_clock) {
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "src/pinned.zig" }), try codegen.generatePinnedZig(arena));
    }

    var all_calls: std.ArrayList(fuzz.GeneratedCall) = .empty;
    const gen_calls = try fuzz.generateInputsForManifest(arena, m, opts.count, opts.seed, !opts.no_traps);
    try all_calls.appendSlice(arena, gen_calls);

    if (opts.inputs_file) |inp| {
        const bytes = try fs_util.readFileAlloc(arena, io, inp);
        var it = fs_util.splitLinesIter(bytes);
        while (it.next()) |raw| {
            const line = std.mem.trim(u8, raw, " \t\r");
            if (line.len == 0) continue;
            const p = std.json.parseFromSlice(std.json.Value, arena, line, .{}) catch return error.InvalidInputLine;
            const fn_v = p.value.object.get("fn") orelse return error.InvalidInputLine;
            const args_v = p.value.object.get("args") orelse return error.InvalidInputLine;
            var aw: std.Io.Writer.Allocating = .init(arena);
            try std.json.Stringify.value(args_v, .{ .whitespace = .minified }, &aw.writer);
            try all_calls.append(arena, .{ .fn_name = fn_v.string, .args_json = try aw.toOwnedSlice() });
        }
    }

    // Fingerprint original before recording
    const fp = try recording.fingerprintFiles(arena, io, repo_root, m.files);

    // Run twice to detect nondeterminism
    const run1 = try executeCalls(arena, io, pkg_dir, m, all_calls.items, false, opts.node_args, opts.module);
    const run2 = try executeCalls(arena, io, pkg_dir, m, all_calls.items, false, opts.node_args, opts.module);

    var cases_aw: std.Io.Writer.Allocating = .init(arena);
    var recorded_cnt: usize = 0;
    var nondet_cnt: usize = 0;
    for (run1, 0..) |line1, i| {
        const p1 = std.json.parseFromSlice(std.json.Value, arena, line1, .{}) catch continue;
        // Strip dt_ms from persisted case record
        var obj = p1.value.object;
        _ = obj.orderedRemove("dt_ms");
        if (i < run2.len) {
            const p2 = std.json.parseFromSlice(std.json.Value, arena, run2[i], .{}) catch null;
            if (p2) |pv2| {
                var o2 = pv2.value.object;
                _ = o2.orderedRemove("dt_ms");
                if (try codec.jsonEqual(arena, .{ .object = obj }, .{ .object = o2 }, .{ .float_tolerance = m.float_tolerance, .ignore_key_order = m.ignore_key_order }, "$")) |_| {
                    nondet_cnt += 1;
                }
            }
        }
        try std.json.Stringify.value(std.json.Value{ .object = obj }, .{ .whitespace = .minified }, &cases_aw.writer);
        try cases_aw.writer.writeByte('\n');
        recorded_cnt += 1;
    }

    const dropped = all_calls.items.len -| recorded_cnt;
    if (dropped > 0) {
        const allow = opts.allow_dropped orelse 0;
        if (dropped > allow) return error.DroppedInputsExceeded;
    }

    try fs_util.writeFileAtomic(arena, io, try fs_util.joinPath(arena, &.{ pkg_dir, recording.CASES }), cases_aw.written());
    try recording.saveRecordedFrom(
        arena,
        io,
        pkg_dir,
        m.unit,
        fp.hash,
        fp.count,
        .{
            .float_tolerance = m.float_tolerance,
            .ignore_key_order = m.ignore_key_order,
            .messages = m.messages,
        },
        all_calls.items.len,
        dropped,
    );

    return .{
        .cases_recorded = recorded_cnt,
        .generated = all_calls.items.len,
        .dropped = dropped,
        .nondeterministic = nondet_cnt,
        .files = fp.count,
        .fingerprint = fp.hash,
    };
}

fn compareCaseLines(
    arena: std.mem.Allocator,
    case_idx: usize,
    exp_line: []const u8,
    act_line: []const u8,
    cmp_opts: codec.CompareOptions,
    compare_messages: bool,
    known: []mismatch.KnownDiff,
) !?mismatch.Mismatch {
    const pe = try std.json.parseFromSlice(std.json.Value, arena, exp_line, .{});
    const pa = try std.json.parseFromSlice(std.json.Value, arena, act_line, .{});
    const eo = pe.value.object;
    const ao = pa.value.object;
    const fn_name = if (eo.get("fn")) |v| if (v == .string) v.string else "" else "";
    const args_v = eo.get("args") orelse std.json.Value{ .array = std.json.Array.init(arena) };
    var args_aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(args_v, .{ .whitespace = .minified }, &args_aw.writer);
    const args_min = args_aw.written();

    var act_min_aw: std.Io.Writer.Allocating = .init(arena);
    if (ao.get("ok")) |ok_v| {
        try std.json.Stringify.value(ok_v, .{ .whitespace = .minified }, &act_min_aw.writer);
    } else if (ao.get("err")) |err_v| {
        try std.json.Stringify.value(err_v, .{ .whitespace = .minified }, &act_min_aw.writer);
    }
    const act_min = act_min_aw.written();

    if (mismatch.matchesKnownDiff(arena, known, fn_name, args_min, act_min, eo.get("ok"))) {
        return null;
    }

    // Compare return / error channel
    if (eo.get("err")) |e_err| {
        const a_err = ao.get("err") orelse {
            const gid = try mismatch.makeGroupId(arena, "throw", "missing-error", "$");
            return .{
                .case_index = case_idx,
                .fn_name = fn_name,
                .args_json = args_min,
                .channel = "throw",
                .at_path = "$",
                .kind = "missing-error",
                .expected_preview = try codec.formatValuePreview(arena, e_err),
                .actual_preview = try codec.formatValuePreview(arena, ao.get("ok") orelse .null),
                .group_id = gid,
            };
        };
        const e_type = if (e_err == .object) (if (e_err.object.get("type")) |v| if (v == .string) v.string else "" else "") else "";
        const a_type = if (a_err == .object) (if (a_err.object.get("type")) |v| if (v == .string) v.string else "" else "") else "";
        if (!std.mem.eql(u8, e_type, a_type)) {
            const gid = try mismatch.makeGroupId(arena, "throw", "error-type-mismatch", "$.err.type");
            return .{
                .case_index = case_idx,
                .fn_name = fn_name,
                .args_json = args_min,
                .channel = "throw",
                .at_path = "$.err.type",
                .kind = "error-type-mismatch",
                .expected_preview = e_type,
                .actual_preview = a_type,
                .group_id = gid,
            };
        }
        if (compare_messages) {
            const e_msg = if (e_err == .object) (if (e_err.object.get("message")) |v| if (v == .string) v.string else "" else "") else "";
            const a_msg = if (a_err == .object) (if (a_err.object.get("message")) |v| if (v == .string) v.string else "" else "") else "";
            if (!std.mem.eql(u8, e_msg, a_msg)) {
                const gid = try mismatch.makeGroupId(arena, "throw", "error-message-mismatch", "$.err.message");
                return .{
                    .case_index = case_idx,
                    .fn_name = fn_name,
                    .args_json = args_min,
                    .channel = "throw",
                    .at_path = "$.err.message",
                    .kind = "error-message-mismatch",
                    .expected_preview = e_msg,
                    .actual_preview = a_msg,
                    .group_id = gid,
                };
            }
        }
    } else {
        if (ao.get("err")) |a_err| {
            const gid = try mismatch.makeGroupId(arena, "return", "unexpected-error", "$");
            return .{
                .case_index = case_idx,
                .fn_name = fn_name,
                .args_json = args_min,
                .channel = "return",
                .at_path = "$",
                .kind = "unexpected-error",
                .expected_preview = try codec.formatValuePreview(arena, eo.get("ok") orelse .null),
                .actual_preview = try codec.formatValuePreview(arena, a_err),
                .group_id = gid,
            };
        }
        const e_ok = eo.get("ok") orelse .null;
        const a_ok = ao.get("ok") orelse .null;
        if (try codec.jsonEqual(arena, e_ok, a_ok, cmp_opts, "$")) |dl| {
            const gid = try mismatch.makeGroupId(arena, "return", dl.kind, dl.path);
            return .{
                .case_index = case_idx,
                .fn_name = fn_name,
                .args_json = args_min,
                .channel = "return",
                .at_path = dl.path,
                .kind = dl.kind,
                .expected_preview = dl.expected_preview,
                .actual_preview = dl.actual_preview,
                .group_id = gid,
            };
        }
    }

    // Compare post-call stdout and args_after if recorded with post: true
    const has_post = if (eo.get("post")) |pv| pv == .bool and pv.bool else false;
    if (has_post) {
        const e_out = if (eo.get("stdout")) |v| if (v == .string) v.string else "" else "";
        const a_out = if (ao.get("stdout")) |v| if (v == .string) v.string else "" else "";
        if (!std.mem.eql(u8, e_out, a_out)) {
            const gid = try mismatch.makeGroupId(arena, "stdout", "stdout-mismatch", "stdout");
            return .{
                .case_index = case_idx,
                .fn_name = fn_name,
                .args_json = args_min,
                .channel = "stdout",
                .at_path = "stdout",
                .kind = "stdout-mismatch",
                .expected_preview = e_out,
                .actual_preview = a_out,
                .group_id = gid,
            };
        }
        if (eo.get("args_after")) |e_aa| {
            const a_aa = ao.get("args_after") orelse args_v;
            if (try codec.jsonEqual(arena, e_aa, a_aa, cmp_opts, "args_after")) |dl| {
                const gid = try mismatch.makeGroupId(arena, "args_after", dl.kind, dl.path);
                return .{
                    .case_index = case_idx,
                    .fn_name = fn_name,
                    .args_json = args_min,
                    .channel = "args_after",
                    .at_path = dl.path,
                    .kind = dl.kind,
                    .expected_preview = dl.expected_preview,
                    .actual_preview = dl.actual_preview,
                    .group_id = gid,
                };
            }
        }
    }

    return null;
}

pub fn diff(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, opts: DiffOptions) !DiffSummary {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const repo_root = try m.resolveRoot(arena, io, pkg_dir);

    const eff_tol = opts.float_tolerance orelse m.float_tolerance;
    if (eff_tol > 1e-6 and !opts.allow_large_tolerance) {
        return error.ToleranceTooLargeWithoutAllowFlag;
    }
    const eff_iko = opts.ignore_key_order or m.ignore_key_order;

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

    const cases_path = try fs_util.joinPath(arena, &.{ pkg_dir, recording.CASES });
    const cases_bytes = fs_util.readFileOrNull(arena, io, cases_path) orelse return error.MissingCasesFile;

    var calls: std.ArrayList(fuzz.GeneratedCall) = .empty;
    var case_lines: std.ArrayList([]const u8) = .empty;
    var it = fs_util.splitLinesIter(cases_bytes);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const p = try std.json.parseFromSlice(std.json.Value, arena, line, .{});
        const fn_v = p.value.object.get("fn") orelse continue;
        const args_v = p.value.object.get("args") orelse continue;
        var aw: std.Io.Writer.Allocating = .init(arena);
        try std.json.Stringify.value(args_v, .{ .whitespace = .minified }, &aw.writer);
        try calls.append(arena, .{ .fn_name = fn_v.string, .args_json = try aw.toOwnedSlice() });
        try case_lines.append(arena, try arena.dupe(u8, line));
    }

    const actual_lines = try executeCalls(arena, io, pkg_dir, m, calls.items, true, opts.node_args, opts.module);
    const known = try mismatch.loadKnownDiffs(arena, io, pkg_dir);

    const l = Lang.fromStr(m.lang) orelse .ts;
    const compare_msgs = m.messages or l == .go or l == .c or l == .swift;

    var mismatches: std.ArrayList(mismatch.Mismatch) = .empty;
    var matched: usize = 0;
    for (case_lines.items, 0..) |exp_l, i| {
        if (i >= actual_lines.len) {
            const gid = try mismatch.makeGroupId(arena, "return", "driver-stopped", "$");
            try mismatches.append(arena, .{
                .case_index = i,
                .fn_name = calls.items[i].fn_name,
                .args_json = calls.items[i].args_json,
                .channel = "return",
                .at_path = "$",
                .kind = "driver-stopped",
                .expected_preview = "result",
                .actual_preview = "<no output>",
                .group_id = gid,
            });
            continue;
        }
        if (try compareCaseLines(
            arena,
            i,
            exp_l,
            actual_lines[i],
            .{ .float_tolerance = eff_tol, .ignore_key_order = eff_iko },
            compare_msgs,
            known,
        )) |mm_raw| {
            var mm = mm_raw;
            if (opts.redact) {
                const pe = try std.json.parseFromSlice(std.json.Value, arena, exp_l, .{});
                const pa = try std.json.parseFromSlice(std.json.Value, arena, actual_lines[i], .{});
                mm.args_json = "[redacted]";
                mm.expected_preview = try codec.redactShape(arena, pe.value.object.get("ok") orelse .null);
                mm.actual_preview = try codec.redactShape(arena, pa.value.object.get("ok") orelse .null);
            }
            try mismatches.append(arena, mm);
        } else {
            matched += 1;
        }
    }

    var known_applied: usize = 0;
    for (known) |kd| known_applied += kd.matched_count;

    const cmp_label = if (eff_tol == 0.0 and !eff_iko and known_applied == 0 and vr.dropped == 0)
        try arena.dupe(u8, "exact")
    else
        try std.fmt.allocPrint(
            arena,
            "loosened (tol={e}, ignore_key_order={}, known_diffs={d}, dropped={d})",
            .{ eff_tol, eff_iko, known_applied, vr.dropped },
        );

    const groups = try mismatch.groupMismatches(arena, mismatches.items);

    const summary = DiffSummary{
        .matched = matched,
        .total = case_lines.items.len,
        .known_diffs_applied = known_applied,
        .stalled = false,
        .comparison = cmp_label,
        .mismatches = try mismatches.toOwnedSlice(arena),
        .groups = groups,
        .recording_ok = vr.ok(),
        .recording_message = try arena.dupe(u8, vr.message),
    };

    // Persist last-diff.json
    var aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(summary, .{ .whitespace = .indent_2 }, &aw.writer);
    try aw.writer.writeByte('\n');
    try @import("state.zig").saveStateFile(arena, io, pkg_dir, @import("state.zig").LAST_DIFF, aw.written());

    return summary;
}

pub fn bench(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, min_ms: u64, node_args: []const []const u8) !BenchSummary {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const cases_path = try fs_util.joinPath(arena, &.{ pkg_dir, recording.CASES });
    const cases_bytes = fs_util.readFileOrNull(arena, io, cases_path) orelse return error.MissingCasesFile;

    var calls: std.ArrayList(fuzz.GeneratedCall) = .empty;
    var it = fs_util.splitLinesIter(cases_bytes);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        const p = try std.json.parseFromSlice(std.json.Value, arena, line, .{});
        const fn_v = p.value.object.get("fn") orelse continue;
        const args_v = p.value.object.get("args") orelse continue;
        var aw: std.Io.Writer.Allocating = .init(arena);
        try std.json.Stringify.value(args_v, .{ .whitespace = .minified }, &aw.writer);
        try calls.append(arena, .{ .fn_name = fn_v.string, .args_json = try aw.toOwnedSlice() });
    }

    // Repeat cases until min_ms target is reasonably sampled
    var repeated: std.ArrayList(fuzz.GeneratedCall) = .empty;
    const target_calls: usize = @max(calls.items.len, @min(@as(usize, 500), @as(usize, @intCast(min_ms))));
    while (repeated.items.len < target_calls and calls.items.len > 0) {
        try repeated.appendSlice(arena, calls.items);
    }

    const orig_lines = try executeCalls(arena, io, pkg_dir, m, repeated.items, false, node_args, null);
    const port_lines = try executeCalls(arena, io, pkg_dir, m, repeated.items, true, node_args, null);

    var stats: std.ArrayList(BenchFnStat) = .empty;
    var tot_orig: f64 = 0;
    var tot_zig: f64 = 0;
    for (m.exports) |ex| {
        var o_ms: f64 = 0;
        var z_ms: f64 = 0;
        var cnt: usize = 0;
        for (repeated.items, 0..) |c, i| {
            if (!std.mem.eql(u8, c.fn_name, ex.name)) continue;
            cnt += 1;
            if (i < orig_lines.len) {
                if (std.json.parseFromSlice(std.json.Value, arena, orig_lines[i], .{})) |p| {
                    if (p.value.object.get("dt_ms")) |dt| {
                        o_ms += switch (dt) {
                            .float => |f| f,
                            .integer => |n| @floatFromInt(n),
                            else => 0,
                        };
                    }
                } else |_| {}
            }
            if (i < port_lines.len) {
                if (std.json.parseFromSlice(std.json.Value, arena, port_lines[i], .{})) |p| {
                    if (p.value.object.get("dt_ms")) |dt| {
                        z_ms += switch (dt) {
                            .float => |f| f,
                            .integer => |n| @floatFromInt(n),
                            else => 0,
                        };
                    }
                } else |_| {}
            }
        }
        if (cnt == 0) continue;
        tot_orig += o_ms;
        tot_zig += z_ms;
        const sp = if (z_ms > 0.0001) o_ms / z_ms else 1.0;
        const verdict = if (sp >= 1.05) "ship" else if (sp >= 0.85) "neutral" else "keep-original-or-batch";
        try stats.append(arena, .{
            .fn_name = ex.name,
            .cases = cnt,
            .orig_ms = o_ms,
            .zig_ms = z_ms,
            .speedup = sp,
            .verdict = verdict,
        });
    }
    const overall_sp = if (tot_zig > 0.0001) tot_orig / tot_zig else 1.0;
    return .{
        .pkg_dir = pkg_dir,
        .functions = try stats.toOwnedSlice(arena),
        .overall_speedup = overall_sp,
        .verdict = if (overall_sp >= 1.05) "ship" else "batch-recommended",
    };
}

pub fn runFuzz(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, opts: FuzzRunOptions) !FuzzSummary {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    const m = try bridge.loadManifest(arena, io, pkg_dir);
    const seed = opts.seed orelse blk: {
        const ns = std.Io.Clock.real.now(io).toNanoseconds();
        break :blk @as(u64, @truncate(@as(u96, @bitCast(ns))));
    };

    const known = try mismatch.loadKnownDiffs(arena, io, pkg_dir);
    const l = Lang.fromStr(m.lang) orelse .ts;
    const compare_msgs = m.messages or l == .go or l == .c or l == .swift;

    var all_mismatches: std.ArrayList(mismatch.Mismatch) = .empty;
    var total_tested: usize = 0;
    var kept_added: usize = 0;
    var rounds: usize = 0;

    const start_ms = std.Io.Clock.awake.now(io).toMilliseconds();
    const budget_ms: i64 = if (opts.time_secs) |ts| @intFromFloat(ts * 1000.0) else 0;

    const cases_path = try fs_util.joinPath(arena, &.{ pkg_dir, recording.CASES });

    while (true) {
        const round_seed = seed +% rounds;
        rounds += 1;

        const calls = if (opts.generator) |cmd|
            try fuzz.runGeneratorCommand(arena, io, pkg_dir, cmd, round_seed, opts.cases)
        else
            try fuzz.generateInputsForManifest(arena, m, opts.cases, round_seed, false);

        const orig_lines = try executeCalls(arena, io, pkg_dir, m, calls, false, opts.node_args, null);
        const port_lines = try executeCalls(arena, io, pkg_dir, m, calls, true, opts.node_args, null);

        for (calls, 0..) |_, i| {
            total_tested += 1;
            if (i >= orig_lines.len or i >= port_lines.len) continue;
            const mm = try compareCaseLines(
                arena,
                i,
                orig_lines[i],
                port_lines[i],
                .{ .float_tolerance = m.float_tolerance, .ignore_key_order = m.ignore_key_order },
                compare_msgs,
                known,
            );
            var keep_line = false;
            if (mm) |m_item| {
                try all_mismatches.append(arena, m_item);
                if (opts.keep != null) keep_line = true;
            } else if (opts.keep == .all) {
                keep_line = true;
            }
            if (keep_line) {
                // Strip dt_ms before appending to cases.jsonl
                const pe = try std.json.parseFromSlice(std.json.Value, arena, orig_lines[i], .{});
                var o = pe.value.object;
                _ = o.orderedRemove("dt_ms");
                var aw: std.Io.Writer.Allocating = .init(arena);
                try std.json.Stringify.value(std.json.Value{ .object = o }, .{ .whitespace = .minified }, &aw.writer);
                try fs_util.appendLine(arena, io, cases_path, aw.written());
                kept_added += 1;
            }
        }

        if (opts.time_secs == null) break;
        const elapsed = std.Io.Clock.awake.now(io).toMilliseconds() - start_ms;
        if (elapsed >= budget_ms) break;
    }

    return .{
        .seed = seed,
        .rounds = rounds,
        .tested = total_tested,
        .mismatches = all_mismatches.items.len,
        .kept_added = kept_added,
        .groups = try mismatch.groupMismatches(arena, all_mismatches.items),
        .sample_mismatches = all_mismatches.items[0..@min(10, all_mismatches.items.len)],
    };
}

test "end-to-end TS bridge -> record -> port -> build -> diff passes 100%" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const tmp = try std.fmt.allocPrint(arena, ".zig-cache/test-harness-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer fs_util.deleteTreeIfExists(io, tmp);

    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "package.json" }), "{\"name\":\"hdemo\"}\n");
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ tmp, "slug.ts" }),
        \\export function doubleVal(x: number): number {
        \\  if (Number.isNaN(x)) throw new RangeError("nan");
        \\  return x * 2;
        \\}
    );

    const br = try bridge.bridgeUnit(arena, io, .{ .root = tmp, .unit = "slug.ts", .end_state = .replace });
    const rec = try record(arena, io, br.pkg_dir, .{ .count = 15 });
    try std.testing.expect(rec.cases_recorded >= 15);

    // Before porting: build + diff must FAIL (stub returns NotImplemented)
    try buildPackage(arena, io, br.pkg_dir, false);
    const d_fail = try diff(arena, io, br.pkg_dir, .{});
    try std.testing.expect(d_fail.matched < d_fail.total);

    // Write matching Zig port into src/port.zig
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ br.pkg_dir, "src/port.zig" }),
        \\const std = @import("std");
        \\pub fn doubleVal(allocator: std.mem.Allocator, x: f64) !f64 {
        \\    _ = allocator;
        \\    if (std.math.isNan(x)) return error.RangeError;
        \\    return x * 2.0;
        \\}
        \\test "doubleVal" {
        \\    try std.testing.expectEqual(@as(f64, 6.0), try doubleVal(std.testing.allocator, 3.0));
        \\}
    );
    try buildPackage(arena, io, br.pkg_dir, false);
    const d_pass = try diff(arena, io, br.pkg_dir, .{});
    try std.testing.expectEqual(d_pass.total, d_pass.matched);
    try std.testing.expect(d_pass.recording_ok);
}
