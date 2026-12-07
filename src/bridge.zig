const std = @import("std");
const Lang = @import("lang.zig").Lang;
const fs_util = @import("fs_util.zig");
const analyze = @import("analyze.zig");
const parser = @import("parser.zig");
const codegen = @import("codegen.zig");
const recording = @import("recording.zig");

pub const MANIFEST = "zig-anything.json";
pub const SCHEMA = "zig-anything/bridge@1";

pub const EndState = enum {
    replace,
    bindings,
    scaffold,

    pub fn label(self: EndState) []const u8 {
        return @tagName(self);
    }

    pub fn fromStr(s: []const u8) ?EndState {
        if (std.mem.eql(u8, s, "replace")) return .replace;
        if (std.mem.eql(u8, s, "bindings")) return .bindings;
        if (std.mem.eql(u8, s, "scaffold")) return .scaffold;
        return null;
    }
};

pub const ExportMeta = struct {
    name: []const u8,
    params: usize = 0,
    param_types: []const []const u8 = &.{},
    return_type: []const u8 = "json_value",
    can_throw: bool = false,
    prints_stdout: bool = false,
};

pub const KeptMeta = struct {
    name: []const u8,
    reason: []const u8,
};

pub const Manifest = struct {
    schema: []const u8 = SCHEMA,
    root: []const u8,
    unit: []const u8,
    name: []const u8,
    lang: []const u8,
    kind: []const u8,
    allocator: []const u8 = "smp",
    end_state: ?[]const u8 = null,
    files: []const []const u8,
    orig_lines: usize = 0,
    exports: []const ExportMeta = &.{},
    kept: []const KeptMeta = &.{},
    batches: []const []const u8 = &.{},
    float_tolerance: f64 = 0.0,
    ignore_key_order: bool = false,
    messages: bool = false,
    pin_clock: bool = false,
    legacy_recording: bool = false,

    pub fn resolveRoot(self: Manifest, gpa: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) ![]u8 {
        if (std.fs.path.isAbsolute(self.root)) {
            return fs_util.normalizeSlashes(gpa, self.root);
        }
        const joined = try fs_util.joinPath(gpa, &.{ pkg_dir, self.root });
        defer gpa.free(joined);
        return fs_util.realPathAlloc(gpa, io, joined) catch fs_util.normalizeSlashes(gpa, joined);
    }

    pub fn save(self: Manifest, gpa: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) !void {
        var aw: std.Io.Writer.Allocating = .init(gpa);
        defer aw.deinit();
        try std.json.Stringify.value(self, .{ .whitespace = .indent_2 }, &aw.writer);
        try aw.writer.writeByte('\n');
        const path = try fs_util.joinPath(gpa, &.{ pkg_dir, MANIFEST });
        defer gpa.free(path);
        try fs_util.writeFileAtomic(gpa, io, path, aw.written());
    }
};

pub fn loadManifest(arena: std.mem.Allocator, io: std.Io, pkg_dir: []const u8) !Manifest {
    const path = try fs_util.joinPath(arena, &.{ pkg_dir, MANIFEST });
    const bytes = try fs_util.readFileAlloc(arena, io, path);
    const parsed = try std.json.parseFromSlice(Manifest, arena, bytes, .{ .ignore_unknown_fields = true });
    return parsed.value;
}

pub const BridgeOptions = struct {
    root: []const u8,
    unit: []const u8,
    kind: ?[]const u8 = null,
    out_dir: ?[]const u8 = null,
    name: ?[]const u8 = null,
    force: bool = false,
    keep: []const []const u8 = &.{},
    batch: []const []const u8 = &.{},
    allocator_kind: []const u8 = "smp",
    end_state: ?EndState = null,
    lang: ?Lang = null,
};

pub const BridgeResult = struct {
    schema: []const u8 = SCHEMA,
    pkg_dir: []const u8,
    name: []const u8,
    unit: []const u8,
    lang: []const u8,
    kind: []const u8,
    files_written: []const []const u8,
    bridged_exports: usize,
    kept_exports: usize,
};

fn computeRelativeRoot(arena: std.mem.Allocator, io: std.Io, pkg_dir: []const u8, root_dir: []const u8) ![]const u8 {
    const abs_root = try fs_util.realPathAlloc(arena, io, root_dir);
    try fs_util.ensureDir(io, pkg_dir);
    const abs_pkg = try fs_util.realPathAlloc(arena, io, pkg_dir);
    if (std.mem.startsWith(u8, abs_pkg, abs_root) and abs_pkg.len > abs_root.len) {
        const sub = std.mem.trim(u8, abs_pkg[abs_root.len..], "/\\");
        var depth: usize = 0;
        var it = std.mem.tokenizeScalar(u8, sub, '/');
        while (it.next()) |_| depth += 1;
        if (depth > 0) {
            var aw: std.Io.Writer.Allocating = .init(arena);
            for (0..depth) |i| {
                if (i > 0) try aw.writer.writeByte('/');
                try aw.writer.writeAll("..");
            }
            return aw.toOwnedSlice();
        }
    }
    return abs_root;
}

pub fn bridgeUnit(arena: std.mem.Allocator, io: std.Io, opts: BridgeOptions) !BridgeResult {
    const plan = try analyze.analyze(arena, io, opts.root, opts.lang, false);
    const detected_lang = Lang.fromStr(plan.lang) orelse .ts;

    var matched_unit: ?analyze.Unit = null;
    for (plan.units) |u| {
        if (std.mem.eql(u8, u.id, opts.unit)) {
            matched_unit = u;
            break;
        }
        for (u.files) |f| {
            if (std.mem.eql(u8, f, opts.unit)) {
                matched_unit = u;
                break;
            }
        }
        if (matched_unit != null) break;
    }

    const u = matched_unit orelse return error.UnitNotFound;
    if ((u.status == .keep or u.status == .blocked) and !opts.force) {
        return error.UnitBlockedOrKeep;
    }

    const pkg_name = opts.name orelse try analyze.defaultCrateName(arena, u.id);
    const lib_ident = try codegen.sanitizeIdent(arena, pkg_name);
    const pkg_dir = opts.out_dir orelse try fs_util.joinPath(arena, &.{ plan.root, "zig", pkg_name });
    const kind = opts.kind orelse detected_lang.defaultBridge();

    // Apply --keep overrides onto exports
    const exports_copy = try arena.dupe(parser.ExportedFn, u.exports);
    var kept_list: std.ArrayList(KeptMeta) = .empty;
    var bridged_meta: std.ArrayList(ExportMeta) = .empty;
    var bridged_count: usize = 0;

    for (exports_copy) |*ex| {
        for (opts.keep) |k| {
            var k_it = std.mem.splitScalar(u8, k, ':');
            const kn = std.mem.trim(u8, k_it.next() orelse "", " \t");
            const kr = std.mem.trim(u8, k_it.next() orelse "kept by --keep", " \t");
            if (std.mem.eql(u8, ex.name, kn)) {
                ex.keep_reason = kr;
            }
        }
        if (ex.keep_reason) |kr| {
            try kept_list.append(arena, .{ .name = ex.name, .reason = kr });
        } else {
            var pt_names = try arena.alloc([]const u8, ex.params.len);
            for (ex.params, 0..) |p, pi| pt_names[pi] = p.ty.label();
            try bridged_meta.append(arena, .{
                .name = ex.name,
                .params = ex.params.len,
                .param_types = pt_names,
                .return_type = ex.return_type.label(),
                .can_throw = ex.can_throw,
                .prints_stdout = ex.prints_stdout,
            });
            bridged_count += 1;
        }
    }

    if (opts.batch.len > 0 and !detected_lang.supportsBatch()) {
        return error.BatchUnsupportedForLanguage;
    }

    const cg_spec = codegen.CodegenSpec{
        .pkg_name = pkg_name,
        .lib_ident = lib_ident,
        .unit_id = u.id,
        .lang = detected_lang,
        .kind = kind,
        .exports = exports_copy,
        .batches = opts.batch,
    };

    try fs_util.ensureDir(io, pkg_dir);
    var written: std.ArrayList([]const u8) = .empty;

    const build_zig = try codegen.generateBuildZig(arena, cg_spec);
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "build.zig" }), build_zig);
    try written.append(arena, "build.zig");

    const ffi_zig = try codegen.generateFfiZig(arena, cg_spec);
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "src/ffi.zig" }), ffi_zig);
    try written.append(arena, "src/ffi.zig");

    // Never overwrite existing src/port.zig
    const port_path = try fs_util.joinPath(arena, &.{ pkg_dir, "src/port.zig" });
    if (!fs_util.fileExists(io, port_path)) {
        const port_zig = try codegen.generatePortZig(arena, cg_spec);
        try fs_util.writeFile(io, port_path, port_zig);
        try written.append(arena, "src/port.zig");
    }

    const build_zon_path = try fs_util.joinPath(arena, &.{ pkg_dir, "build.zig.zon" });
    try fs_util.writeFile(io, build_zon_path, try codegen.generateBuildZigZon(arena, lib_ident, null));
    // Zig 0.16 requires a computed `.fingerprint` in build.zig.zon; probe `zig build` once if missing
    var fp_probe = fs_util.runProcess(arena, io, &.{ "zig", "build" }, pkg_dir, null) catch null;
    if (fp_probe) |*res| {
        defer res.deinit(arena);
        if (!res.ok()) {
            const needle = "suggested value: ";
            if (std.mem.indexOf(u8, res.stderr, needle)) |idx| {
                const rest = res.stderr[idx + needle.len ..];
                var end: usize = 0;
                while (end < rest.len and !std.ascii.isWhitespace(rest[end])) : (end += 1) {}
                if (end > 2) {
                    try fs_util.writeFile(io, build_zon_path, try codegen.generateBuildZigZon(arena, lib_ident, rest[0..end]));
                }
            }
        }
    }
    try written.append(arena, "build.zig.zon");

    const gitignore_path = try fs_util.joinPath(arena, &.{ pkg_dir, ".gitignore" });
    if (!fs_util.fileExists(io, gitignore_path)) {
        try fs_util.writeFile(io, gitignore_path, "/.zig-cache\n/zig-out\n/.zig-anything\n");
        try written.append(arena, ".gitignore");
    }

    const zigver_path = try fs_util.joinPath(arena, &.{ pkg_dir, ".zigversion" });
    if (!fs_util.fileExists(io, zigver_path)) {
        try fs_util.writeFile(io, zigver_path, try codegen.generateZigVersion(arena));
        try written.append(arena, ".zigversion");
    }

    // Write language wrapper
    if (detected_lang == .ts) {
        const cjs = try codegen.generateNodeWrapper(arena, cg_spec);
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "index.cjs" }), cjs);
        try written.append(arena, "index.cjs");
    } else if (detected_lang == .python) {
        const py_init = try codegen.generatePythonWrapper(arena, cg_spec);
        const rel_py = try std.fmt.allocPrint(arena, "python/{s}/__init__.py", .{lib_ident});
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, rel_py }), py_init);
        try written.append(arena, rel_py);
    } else if (detected_lang == .c) {
        const hdr = try codegen.generateCHeader(arena, cg_spec);
        const rel_h = try std.fmt.allocPrint(arena, "include/{s}.h", .{lib_ident});
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, rel_h }), hdr);
        try written.append(arena, rel_h);
    } else {
        if (detected_lang == .go) {
            const hdr = try codegen.generateCHeader(arena, cg_spec);
            const rel_h = try std.fmt.allocPrint(arena, "include/{s}.h", .{lib_ident});
            try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, rel_h }), hdr);
            try written.append(arena, rel_h);
        }
        if (try codegen.generateSecondaryWrapper(arena, cg_spec)) |sec| {
            try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, sec.rel_path }), sec.content);
            try written.append(arena, sec.rel_path);
        }
    }

    const rel_root = try computeRelativeRoot(arena, io, pkg_dir, plan.root);
    const manifest = Manifest{
        .root = rel_root,
        .unit = u.id,
        .name = pkg_name,
        .lang = detected_lang.id(),
        .kind = kind,
        .allocator = opts.allocator_kind,
        .end_state = if (opts.end_state) |es| es.label() else null,
        .files = u.files,
        .orig_lines = u.lines,
        .exports = try bridged_meta.toOwnedSlice(arena),
        .kept = try kept_list.toOwnedSlice(arena),
        .batches = opts.batch,
    };
    try manifest.save(arena, io, pkg_dir);
    try written.append(arena, MANIFEST);

    return .{
        .pkg_dir = pkg_dir,
        .name = pkg_name,
        .unit = u.id,
        .lang = detected_lang.id(),
        .kind = kind,
        .files_written = try written.toOwnedSlice(arena),
        .bridged_exports = bridged_count,
        .kept_exports = kept_list.items.len,
    };
}

pub fn refreshPkg(arena: std.mem.Allocator, io: std.Io, pkg_dir_in: []const u8, extra_batch: []const []const u8) !BridgeResult {
    const pkg_dir = try fs_util.realPathAlloc(arena, io, pkg_dir_in);
    var m = try loadManifest(arena, io, pkg_dir);
    const root = try m.resolveRoot(arena, io, pkg_dir);
    const l = Lang.fromStr(m.lang) orelse .ts;

    // Inspect src/port.zig for pub fn signatures so user edits in port.zig are picked up
    const port_bytes = try fs_util.readFileAlloc(arena, io, try fs_util.joinPath(arena, &.{ pkg_dir, "src/port.zig" }));
    var exports_list: std.ArrayList(parser.ExportedFn) = .empty;
    var it = fs_util.splitLinesIter(port_bytes);
    var line_no: usize = 0;
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (!std.mem.startsWith(u8, line, "pub fn ")) continue;
        const rest = line["pub fn ".len..];
        const open_p = std.mem.indexOfScalar(u8, rest, '(') orelse continue;
        const close_p = std.mem.indexOfScalarPos(u8, rest, open_p + 1, ')') orelse continue;
        const fn_name = std.mem.trim(u8, rest[0..open_p], " \t");
        if (std.mem.eql(u8, fn_name, "main")) continue;

        const raw_params = rest[open_p + 1 .. close_p];
        var params: std.ArrayList(parser.Param) = .empty;
        var prints_stdout = false;
        var p_it = std.mem.splitScalar(u8, raw_params, ',');
        while (p_it.next()) |raw_p| {
            const p = std.mem.trim(u8, raw_p, " \t");
            if (p.len == 0) continue;
            const col = std.mem.indexOfScalar(u8, p, ':') orelse continue;
            const pn = std.mem.trim(u8, p[0..col], " \t");
            const pt = std.mem.trim(u8, p[col + 1 ..], " \t");
            if (std.mem.eql(u8, pt, "std.mem.Allocator")) continue;
            if (std.mem.eql(u8, pn, "stdout_buf")) {
                prints_stdout = true;
                continue;
            }
            const pty: parser.ParamType = if (std.mem.eql(u8, pt, "[]const u8"))
                .string
            else if (std.mem.eql(u8, pt, "f64"))
                .float
            else if (std.mem.eql(u8, pt, "i64"))
                .int
            else if (std.mem.eql(u8, pt, "bool"))
                .bool_t
            else if (std.mem.eql(u8, pt, "[]const []const u8"))
                .string_list
            else if (std.mem.eql(u8, pt, "[]const f64"))
                .float_list
            else if (std.mem.eql(u8, pt, "[]const i64"))
                .int_list
            else
                .json_value;

            try params.append(arena, .{
                .name = try arena.dupe(u8, pn),
                .ty = pty,
                .raw_type = try arena.dupe(u8, pt),
            });
        }

        const after = std.mem.trim(u8, rest[close_p + 1 ..], " \t{");
        const ret_clean = std.mem.trimStart(u8, after, "!");
        const rty: parser.ParamType = if (std.mem.eql(u8, ret_clean, "[]const u8"))
            .string
        else if (std.mem.eql(u8, ret_clean, "f64"))
            .float
        else if (std.mem.eql(u8, ret_clean, "i64"))
            .int
        else if (std.mem.eql(u8, ret_clean, "bool"))
            .bool_t
        else if (std.mem.eql(u8, ret_clean, "[]const []const u8"))
            .string_list
        else if (std.mem.eql(u8, ret_clean, "[]const f64"))
            .float_list
        else if (std.mem.eql(u8, ret_clean, "[]const i64"))
            .int_list
        else
            .json_value;

        try exports_list.append(arena, .{
            .name = try arena.dupe(u8, fn_name),
            .params = try params.toOwnedSlice(arena),
            .return_type = rty,
            .raw_return = try arena.dupe(u8, ret_clean),
            .prints_stdout = prints_stdout,
            .line = line_no,
        });
    }

    var batches: std.ArrayList([]const u8) = .empty;
    for (m.batches) |b| try batches.append(arena, b);
    for (extra_batch) |eb| {
        var dup = false;
        for (batches.items) |b| if (std.mem.eql(u8, b, eb)) {
            dup = true;
            break;
        };
        if (!dup) try batches.append(arena, eb);
    }

    const lib_ident = try codegen.sanitizeIdent(arena, m.name);
    const cg_spec = codegen.CodegenSpec{
        .pkg_name = m.name,
        .lib_ident = lib_ident,
        .unit_id = m.unit,
        .lang = l,
        .kind = m.kind,
        .exports = exports_list.items,
        .batches = batches.items,
        .pin_clock = m.pin_clock,
    };

    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "src/ffi.zig" }), try codegen.generateFfiZig(arena, cg_spec));
    if (m.pin_clock) {
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "src/pinned.zig" }), try codegen.generatePinnedZig(arena));
    }
    if (l == .ts) {
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, "index.cjs" }), try codegen.generateNodeWrapper(arena, cg_spec));
    } else if (l == .python) {
        const rel_py = try std.fmt.allocPrint(arena, "python/{s}/__init__.py", .{lib_ident});
        try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ pkg_dir, rel_py }), try codegen.generatePythonWrapper(arena, cg_spec));
    }

    var bridged_meta: std.ArrayList(ExportMeta) = .empty;
    for (exports_list.items) |ex| {
        var pt_names = try arena.alloc([]const u8, ex.params.len);
        for (ex.params, 0..) |p, pi| pt_names[pi] = p.ty.label();
        try bridged_meta.append(arena, .{
            .name = ex.name,
            .params = ex.params.len,
            .param_types = pt_names,
            .return_type = ex.return_type.label(),
            .prints_stdout = ex.prints_stdout,
        });
    }
    m.exports = try bridged_meta.toOwnedSlice(arena);
    m.batches = try batches.toOwnedSlice(arena);
    try m.save(arena, io, pkg_dir);
    _ = root;

    return .{
        .pkg_dir = pkg_dir,
        .name = m.name,
        .unit = m.unit,
        .lang = m.lang,
        .kind = m.kind,
        .files_written = &.{"src/ffi.zig"},
        .bridged_exports = exports_list.items.len,
        .kept_exports = m.kept.len,
    };
}

test "bridgeUnit scaffolds and compiles both TS wasm and Python DLL packages" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const tmp = try std.fmt.allocPrint(arena, ".zig-cache/test-bridge-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer fs_util.deleteTreeIfExists(io, tmp);

    // 1. TS unit -> wasm
    const ts_repo = try fs_util.joinPath(arena, &.{ tmp, "ts-app" });
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ ts_repo, "package.json" }), "{\"name\":\"ts-app\"}\n");
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ ts_repo, "add.ts" }),
        \\export function add(a: number, b: number): number {
        \\  return a + b;
        \\}
    );
    const ts_res = try bridgeUnit(arena, io, .{
        .root = ts_repo,
        .unit = "add.ts",
        .end_state = .replace,
    });
    var b1 = try fs_util.runProcess(arena, io, &.{ "zig", "build" }, ts_res.pkg_dir, null);
    defer b1.deinit(arena);
    if (!b1.ok()) {
        std.debug.print("TS bridge zig build stderr:\n{s}\n", .{b1.stderr});
    }
    try std.testing.expect(b1.ok());
    const wasm_out = try fs_util.joinPath(arena, &.{ ts_res.pkg_dir, "zig-out/bin/add_zig.wasm" });
    try std.testing.expect(fs_util.fileExists(io, wasm_out));

    // 2. Python unit -> c-abi DLL
    const py_repo = try fs_util.joinPath(arena, &.{ tmp, "py-app" });
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ py_repo, "pyproject.toml" }), "[project]\nname = \"py-app\"\n");
    try fs_util.writeFile(io, try fs_util.joinPath(arena, &.{ py_repo, "calc.py" }),
        \\def mul(a: float, b: float) -> float:
        \\    return a * b
    );
    const py_res = try bridgeUnit(arena, io, .{
        .root = py_repo,
        .unit = "calc.py",
        .end_state = .replace,
    });
    var b2 = try fs_util.runProcess(arena, io, &.{ "zig", "build" }, py_res.pkg_dir, null);
    defer b2.deinit(arena);
    if (!b2.ok()) {
        std.debug.print("PY bridge zig build stderr:\n{s}\n", .{b2.stderr});
    }
    try std.testing.expect(b2.ok());
}
