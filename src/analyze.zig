const std = @import("std");
const Lang = @import("lang.zig").Lang;
const lang_mod = @import("lang.zig");
const fs_util = @import("fs_util.zig");
const parser = @import("parser.zig");
const risks = @import("risks.zig");
const packages = @import("packages.zig");

pub const SCHEMA = "zig-anything/analyze@1";

pub const Status = enum {
    ready,
    caution,
    keep,
    blocked,

    pub fn label(self: Status) []const u8 {
        return @tagName(self);
    }
};

pub const RiskSummary = struct {
    id: []const u8,
    title: []const u8,
    severity: []const u8,
    count: usize,
    locations: []const []const u8,
};

pub const Unit = struct {
    id: []const u8,
    files: []const []const u8,
    parsed_files: []const parser.ParsedFile,
    lines: usize,
    exports: []const parser.ExportedFn,
    bridgeable_exports: usize,
    kept_exports: usize,
    bridge: []const u8,
    status: Status,
    readiness: u8,
    priority: u8,
    wave: usize,
    fan_in: usize,
    loops: usize,
    string_ops: usize,
    density: f64,
    direct_tests: bool,
    pkg_tests: bool,
    high_risk_count: usize,
    risk_summaries: []const RiskSummary,
    deps: []const packages.Mapping,
    local_deps: []const []const u8,
    notes: []const []const u8,
};

pub const WholeAppDecision = struct {
    number: usize,
    title: []const u8,
    question: []const u8,
    recommended: []const u8,
};

pub const Report = struct {
    schema: []const u8,
    root: []const u8,
    lang: []const u8,
    shape: []const u8,
    entry_points: []const []const u8,
    units: []const Unit,
    start_here: []const []const u8,
    dependencies: []const packages.Mapping,
    decisions: []const WholeAppDecision,
    total_files: usize,
    total_lines: usize,
};

fn unitIdForFile(arena: std.mem.Allocator, rel_path: []const u8) ![]const u8 {
    // Group files in subdirectories (`src/foo/a.ts` -> `src/foo`); root-level files stay per-file.
    if (std.fs.path.dirname(rel_path)) |dir| {
        if (!std.mem.eql(u8, dir, ".")) {
            return arena.dupe(u8, dir);
        }
    }
    return arena.dupe(u8, rel_path);
}

pub fn defaultCrateName(gpa: std.mem.Allocator, unit_id: []const u8) ![]u8 {
    var base = unit_id;
    if (std.mem.lastIndexOfScalar(u8, base, '/')) |i| {
        if (i + 1 < base.len) base = base[i + 1 ..];
    }
    if (std.mem.lastIndexOfScalar(u8, base, '.')) |dot| {
        if (dot > 0) base = base[0..dot];
    }
    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    for (base) |c| {
        if (std.ascii.isAlphanumeric(c) or c == '-' or c == '_') {
            try aw.writer.writeByte(std.ascii.toLower(c));
        } else {
            try aw.writer.writeByte('-');
        }
    }
    if (aw.written().len == 0) try aw.writer.writeAll("unit");
    try aw.writer.writeAll("-zig");
    return aw.toOwnedSlice();
}

fn tarjanWaves(arena: std.mem.Allocator, n: usize, adj: []const []const usize) ![]usize {
    const State = struct {
        index: usize = 0,
        indices: []?usize,
        lowlink: []usize,
        on_stack: []bool,
        stack: std.ArrayList(usize),
        comp_id: []usize,
        num_comps: usize = 0,
        adj: []const []const usize,
        arena: std.mem.Allocator,

        fn strongConnect(self: *@This(), v: usize) !void {
            self.indices[v] = self.index;
            self.lowlink[v] = self.index;
            self.index += 1;
            try self.stack.append(self.arena, v);
            self.on_stack[v] = true;

            for (self.adj[v]) |w| {
                if (w >= self.adj.len or w == v) continue;
                if (self.indices[w] == null) {
                    try self.strongConnect(w);
                    self.lowlink[v] = @min(self.lowlink[v], self.lowlink[w]);
                } else if (self.on_stack[w]) {
                    self.lowlink[v] = @min(self.lowlink[v], self.indices[w].?);
                }
            }

            if (self.lowlink[v] == self.indices[v].?) {
                const cid = self.num_comps;
                self.num_comps += 1;
                while (true) {
                    const w = self.stack.pop().?;
                    self.on_stack[w] = false;
                    self.comp_id[w] = cid;
                    if (w == v) break;
                }
            }
        }
    };

    var st = State{
        .indices = try arena.alloc(?usize, n),
        .lowlink = try arena.alloc(usize, n),
        .on_stack = try arena.alloc(bool, n),
        .stack = .empty,
        .comp_id = try arena.alloc(usize, n),
        .adj = adj,
        .arena = arena,
    };
    @memset(st.indices, null);
    @memset(st.on_stack, false);
    @memset(st.comp_id, 0);

    for (0..n) |i| {
        if (st.indices[i] == null) {
            try st.strongConnect(i);
        }
    }

    // Component wave = 1 + max(wave of dependencies in other components)
    const comp_wave = try arena.alloc(usize, st.num_comps);
    @memset(comp_wave, 0);
    // Tarjan produces components in reverse topological order!
    var c: usize = 0;
    while (c < st.num_comps) : (c += 1) {
        var max_dep: usize = 0;
        var has_dep = false;
        for (0..n) |u| {
            if (st.comp_id[u] != c) continue;
            for (adj[u]) |w| {
                if (w >= n) continue;
                const wc = st.comp_id[w];
                if (wc != c) {
                    has_dep = true;
                    max_dep = @max(max_dep, comp_wave[wc] + 1);
                }
            }
        }
        comp_wave[c] = if (has_dep) max_dep else 1;
    }

    const waves = try arena.alloc(usize, n);
    for (0..n) |i| {
        waves[i] = comp_wave[st.comp_id[i]];
    }
    return waves;
}

pub fn analyze(
    arena: std.mem.Allocator,
    io: std.Io,
    root_in: []const u8,
    lang_override: ?Lang,
    whole_app: bool,
) !Report {
    const root = try fs_util.realPathAlloc(arena, io, root_in);
    const lang = lang_override orelse try lang_mod.detect(arena, io, root);

    var files: std.ArrayList([]const u8) = .empty;
    var root_dir = try fs_util.cwd().openDir(io, root, .{ .iterate = true });
    defer root_dir.close(io);

    var walker = try root_dir.walk(arena);
    defer walker.deinit();

    while (try walker.next(io)) |entry| {
        if (entry.kind == .directory) {
            if (lang_mod.shouldSkipDirName(entry.basename)) {
                walker.leave(io);
            }
            continue;
        }
        if (entry.kind != .file) continue;
        const norm = try fs_util.normalizeSlashes(arena, entry.path);
        if (Lang.fromPath(norm)) |fl| {
            if (fl == lang or (lang == .c and std.mem.endsWith(u8, norm, ".h"))) {
                try files.append(arena, norm);
            }
        }
    }

    std.mem.sort([]const u8, files.items, {}, struct {
        fn lessThan(_: void, a: []const u8, b: []const u8) bool {
            return std.mem.order(u8, a, b) == .lt;
        }
    }.lessThan);

    var parsed_non_tests: std.ArrayList(parser.ParsedFile) = .empty;
    var test_files: std.ArrayList(parser.ParsedFile) = .empty;
    var entry_points: std.ArrayList([]const u8) = .empty;
    var has_server = false;
    var has_main = false;
    var total_lines: usize = 0;

    for (files.items) |rel| {
        const full = try fs_util.joinPath(arena, &.{ root, rel });
        const content = fs_util.readFileOrNull(arena, io, full) orelse continue;
        const pf = try parser.parseSource(arena, lang, rel, content);
        if (pf.has_main) {
            has_main = true;
            try entry_points.append(arena, pf.rel_path);
        }
        if (pf.has_server) has_server = true;
        if (pf.is_test) {
            try test_files.append(arena, pf);
        } else {
            total_lines += pf.lines;
            try parsed_non_tests.append(arena, pf);
        }
    }

    // Group non-test files by unit id
    var unit_map = std.StringArrayHashMapUnmanaged(std.ArrayList(parser.ParsedFile)).empty;
    for (parsed_non_tests.items) |pf| {
        const uid = try unitIdForFile(arena, pf.rel_path);
        const gop = try unit_map.getOrPut(arena, uid);
        if (!gop.found_existing) {
            gop.value_ptr.* = .empty;
        }
        try gop.value_ptr.append(arena, pf);
    }

    const num_units = unit_map.count();
    const uid_list = unit_map.keys();
    const adj = try arena.alloc([]const usize, num_units);
    const fan_in = try arena.alloc(usize, num_units);
    @memset(fan_in, 0);

    const local_dep_ids = try arena.alloc([][]const u8, num_units);
    for (0..num_units) |ui| {
        const pfs = unit_map.values()[ui].items;
        var deps_idx: std.ArrayList(usize) = .empty;
        var dep_names: std.ArrayList([]const u8) = .empty;
        for (pfs) |pf| {
            const from_dir = std.fs.path.dirname(pf.rel_path) orelse "";
            for (pf.local_imports) |imp| {
                const resolved_joined = if (from_dir.len > 0)
                    try fs_util.joinPath(arena, &.{ from_dir, imp })
                else
                    try arena.dupe(u8, imp);
                for (uid_list, 0..) |cand_id, ci| {
                    if (ci == ui) continue;
                    if (std.mem.indexOf(u8, cand_id, std.fs.path.stem(resolved_joined)) != null or
                        std.mem.startsWith(u8, resolved_joined, cand_id))
                    {
                        var dup = false;
                        for (deps_idx.items) |d| if (d == ci) {
                            dup = true;
                            break;
                        };
                        if (!dup) {
                            try deps_idx.append(arena, ci);
                            try dep_names.append(arena, cand_id);
                            fan_in[ci] += 1;
                        }
                    }
                }
            }
        }
        adj[ui] = try deps_idx.toOwnedSlice(arena);
        local_dep_ids[ui] = try dep_names.toOwnedSlice(arena);
    }

    const waves = if (num_units > 0) try tarjanWaves(arena, num_units, adj) else &[_]usize{};

    var units_out: std.ArrayList(Unit) = .empty;
    var global_deps = std.StringArrayHashMapUnmanaged(packages.Mapping).empty;

    for (0..num_units) |ui| {
        const uid = uid_list[ui];
        const pfs = unit_map.values()[ui].items;

        var u_files: std.ArrayList([]const u8) = .empty;
        var u_exports: std.ArrayList(parser.ExportedFn) = .empty;
        var u_lines: usize = 0;
        var u_loops: usize = 0;
        var u_str_ops: usize = 0;
        var is_ui = false;
        var bridgeable: usize = 0;
        var kept: usize = 0;

        var risk_counts = [_]usize{0} ** risks.Risk.count;
        var risk_locs: [risks.Risk.count]std.ArrayList([]const u8) = undefined;
        for (&risk_locs) |*rl| rl.* = .empty;
        var ext_set = std.StringArrayHashMapUnmanaged(void).empty;

        for (pfs) |pf| {
            try u_files.append(arena, pf.rel_path);
            u_lines += pf.lines;
            u_loops += pf.loops;
            u_str_ops += pf.string_ops;
            if (pf.is_ui) is_ui = true;
            for (pf.exports) |ex| {
                try u_exports.append(arena, ex);
                if (ex.keep_reason == null) bridgeable += 1 else kept += 1;
            }
            for (pf.risks) |occ| {
                const ri = @intFromEnum(occ.risk);
                risk_counts[ri] += 1;
                if (risk_locs[ri].items.len < 6) {
                    const loc = try std.fmt.allocPrint(arena, "{s}:{d}", .{ occ.file, occ.line });
                    try risk_locs[ri].append(arena, loc);
                }
            }
            for (pf.ext_imports) |ext| {
                try ext_set.put(arena, ext, {});
            }
        }

        // Direct / package test check
        var direct_tests = false;
        const pkg_tests = test_files.items.len > 0;
        const unit_stem = std.fs.path.stem(uid);
        for (test_files.items) |tf| {
            for (tf.local_imports) |imp| {
                if (std.mem.indexOf(u8, imp, unit_stem) != null or std.mem.indexOf(u8, imp, uid) != null) {
                    direct_tests = true;
                    break;
                }
            }
            if (direct_tests) break;
        }

        var u_deps: std.ArrayList(packages.Mapping) = .empty;
        var dep_penalty: f64 = 0.0;
        for (ext_set.keys()) |ext| {
            const m = packages.lookup(lang, ext);
            try u_deps.append(arena, m);
            try global_deps.put(arena, ext, m);
            switch (m.fit) {
                .none => dep_penalty += 12.0,
                .unknown => dep_penalty += 4.0,
                else => {},
            }
        }

        var risk_penalty: f64 = 0.0;
        var high_risk_count: usize = 0;
        var r_summaries: std.ArrayList(RiskSummary) = .empty;
        for (std.meta.tags(risks.Risk), 0..) |rk, ri| {
            const cnt = risk_counts[ri];
            if (cnt == 0) continue;
            const sev = rk.severity();
            risk_penalty += sev.weight() * @log(1.0 + @as(f64, @floatFromInt(cnt)));
            if (sev == .high) high_risk_count += cnt;
            try r_summaries.append(arena, .{
                .id = rk.id(),
                .title = rk.title(),
                .severity = sev.name(),
                .count = cnt,
                .locations = try risk_locs[ri].toOwnedSlice(arena),
            });
        }

        const test_bonus: f64 = if (direct_tests) 10.0 else if (pkg_tests) 4.0 else 0.0;
        const size_pen: f64 = @as(f64, @floatFromInt(u_lines)) / 40.0;
        const fan_pen: f64 = @min(15.0, @as(f64, @floatFromInt(fan_in[ui])) * 1.5);
        const raw_readiness = std.math.clamp(
            100.0 - risk_penalty - size_pen - fan_pen - dep_penalty + test_bonus,
            0.0,
            100.0,
        );
        const readiness: u8 = @intFromFloat(@round(raw_readiness));

        const status: Status = if (is_ui)
            .keep
        else if (u_exports.items.len > 0 and bridgeable == 0)
            .blocked
        else if (readiness >= 50 and high_risk_count <= 25)
            .ready
        else
            .caution;

        const density: f64 = if (u_lines > 0)
            @round(@as(f64, @floatFromInt(u_loops + u_str_ops)) * 1000.0 / @as(f64, @floatFromInt(u_lines))) / 10.0
        else
            0.0;
        const loop_density: f64 = if (u_lines > 0)
            @as(f64, @floatFromInt(u_loops)) * 100.0 / @as(f64, @floatFromInt(u_lines))
        else
            0.0;
        const compute_val: f64 = @min(50.0, loop_density * 4.0);
        const test_val: f64 = if (direct_tests) 30.0 else if (pkg_tests) 15.0 else 0.0;
        const size_val: f64 = if (u_lines < 80)
            @as(f64, @floatFromInt(u_lines)) / 4.0
        else if (u_lines < 600)
            20.0
        else
            10.0;
        const total_value = @min(100.0, compute_val + test_val + size_val);
        const priority: u8 = @intFromFloat(@round(std.math.clamp(0.5 * raw_readiness + 0.5 * total_value, 0.0, 100.0)));

        var notes: std.ArrayList([]const u8) = .empty;
        if (is_ui) try notes.append(arena, "UI/framework unit: keep in source language");
        if (bridgeable == 0 and u_exports.items.len > 0) try notes.append(arena, "No bridgeable exports");
        if (high_risk_count > 25) try notes.append(arena, "More than 25 high-severity risk occurrences");

        try units_out.append(arena, .{
            .id = uid,
            .files = try u_files.toOwnedSlice(arena),
            .parsed_files = pfs,
            .lines = u_lines,
            .exports = try u_exports.toOwnedSlice(arena),
            .bridgeable_exports = bridgeable,
            .kept_exports = kept,
            .bridge = lang.defaultBridge(),
            .status = status,
            .readiness = readiness,
            .priority = priority,
            .wave = waves[ui],
            .fan_in = fan_in[ui],
            .loops = u_loops,
            .string_ops = u_str_ops,
            .density = density,
            .direct_tests = direct_tests,
            .pkg_tests = pkg_tests,
            .high_risk_count = high_risk_count,
            .risk_summaries = try r_summaries.toOwnedSlice(arena),
            .deps = try u_deps.toOwnedSlice(arena),
            .local_deps = local_dep_ids[ui],
            .notes = try notes.toOwnedSlice(arena),
        });
    }

    // Rank start_here (ready units >= 20 lines & >= 1 bridgeable export, fallback to caution / smaller)
    var candidates: std.ArrayList(Unit) = .empty;
    for (units_out.items) |u| {
        if (u.status == .ready and u.lines >= 20 and u.bridgeable_exports > 0) {
            try candidates.append(arena, u);
        }
    }
    if (candidates.items.len < 3) {
        candidates.clearRetainingCapacity();
        for (units_out.items) |u| {
            if ((u.status == .ready or u.status == .caution) and u.lines >= 20 and u.bridgeable_exports > 0) {
                try candidates.append(arena, u);
            }
        }
    }
    if (candidates.items.len == 0) {
        for (units_out.items) |u| {
            if ((u.status == .ready or u.status == .caution) and u.bridgeable_exports > 0) {
                try candidates.append(arena, u);
            }
        }
    }
    std.mem.sort(Unit, candidates.items, {}, struct {
        fn lessThan(_: void, a: Unit, b: Unit) bool {
            if (a.priority != b.priority) return a.priority > b.priority;
            if (a.readiness != b.readiness) return a.readiness > b.readiness;
            if (a.wave != b.wave) return a.wave < b.wave;
            if (a.density != b.density) return a.density > b.density;
            return std.mem.order(u8, a.id, b.id) == .lt;
        }
    }.lessThan);

    const top_n = @min(10, candidates.items.len);
    var start_here = try arena.alloc([]const u8, top_n);
    for (0..top_n) |i| start_here[i] = candidates.items[i].id;

    const shape: []const u8 = if (has_server) "server" else if (has_main) "cli" else "library";

    var decs: std.ArrayList(WholeAppDecision) = .empty;
    if (whole_app) {
        try decs.append(arena, .{
            .number = 1,
            .title = "Application shape & cutover",
            .question = "Keep the original runnable behind `zig/app` front-door during unit ports?",
            .recommended = "Yes — build `zig-anything app front-door` first and wire each gated unit incrementally.",
        });
        try decs.append(arena, .{
            .number = 2,
            .title = "Equivalence strictness",
            .question = "Require exact byte-for-byte JSON/text equivalence or configure float tolerance / key-order?",
            .recommended = "Exact match (`comparison: exact`); opt into `--float-tolerance 1e-9` only for numeric units.",
        });
        try decs.append(arena, .{
            .number = 3,
            .title = "Zig version pin & stdlib wrapper",
            .question = "Pin Zig 0.16.0 (.zigversion + mise.toml / zvm) and isolate volatile stdlib APIs behind src/compat.zig?",
            .recommended = "Yes — pin 0.16.0 in CI/.zigversion and route std.Io/process/allocator helpers through src/compat.zig so future Zig upgrades touch one file.",
        });
        var d_num: usize = 4;
        for (global_deps.values()) |m| {
            if (m.fit == .none or m.fit == .unknown) {
                try decs.append(arena, .{
                    .number = d_num,
                    .title = try std.fmt.allocPrint(arena, "Dependency `{s}` ({s} fit)", .{ m.name, m.fit.label() }),
                    .question = try std.fmt.allocPrint(arena, "How should `{s}` be handled in Zig ({s})?", .{ m.name, m.note }),
                    .recommended = if (m.fit == .none) "Keep behind host boundary until lift" else "Wrap a mature C/C++ library via @cImport + zig build (SQLite, OpenSSL, zlib, libcurl, libuv) or keep behind host boundary",
                });
                d_num += 1;
            }
        }
    }

    return .{
        .schema = SCHEMA,
        .root = root,
        .lang = lang.id(),
        .shape = shape,
        .entry_points = try entry_points.toOwnedSlice(arena),
        .units = try units_out.toOwnedSlice(arena),
        .start_here = start_here,
        .dependencies = global_deps.values(),
        .decisions = try decs.toOwnedSlice(arena),
        .total_files = files.items.len,
        .total_lines = total_lines,
    };
}

pub fn formatMarkdown(gpa: std.mem.Allocator, r: Report) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    errdefer aw.deinit();

    try aw.writer.print("# Zig Migration Plan\n\n", .{});
    try aw.writer.print("- **Root:** `{s}`\n", .{r.root});
    try aw.writer.print("- **Language:** `{s}`\n", .{r.lang});
    try aw.writer.print("- **Shape:** `{s}`\n", .{r.shape});
    try aw.writer.print("- **Units:** {d} ({d} source files, {d} non-test lines)\n\n", .{ r.units.len, r.total_files, r.total_lines });

    if (r.start_here.len > 0) {
        try aw.writer.writeAll("## Start here\n\n");
        for (r.start_here, 0..) |uid, i| {
            try aw.writer.print("{d}. `{s}`\n", .{ i + 1, uid });
        }
        try aw.writer.writeByte('\n');
    }

    try aw.writer.writeAll("## Units by Wave\n\n");
    try aw.writer.writeAll("| Wave | Unit | Status | Readiness | Priority | Bridge | Exports (bridge/keep) | Lines | Risks |\n");
    try aw.writer.writeAll("| ---: | --- | --- | ---: | ---: | --- | ---: | ---: | --- |\n");
    for (r.units) |u| {
        try aw.writer.print("| {d} | `{s}` | {s} | {d} | {d} | {s} | {d}/{d} | {d} | ", .{
            u.wave, u.id, u.status.label(), u.readiness, u.priority, u.bridge, u.bridgeable_exports, u.kept_exports, u.lines,
        });
        if (u.risk_summaries.len == 0) {
            try aw.writer.writeAll("none");
        } else {
            for (u.risk_summaries, 0..) |rs, ri| {
                if (ri > 0) try aw.writer.writeAll(", ");
                try aw.writer.print("{s} x{d}", .{ rs.title, rs.count });
            }
        }
        try aw.writer.writeAll(" |\n");
    }

    if (r.dependencies.len > 0) {
        try aw.writer.writeAll("\n## External Dependencies\n\n");
        try aw.writer.writeAll("| Package | Fit | Zig Equivalent | Note |\n| --- | --- | --- | --- |\n");
        for (r.dependencies) |d| {
            try aw.writer.print("| `{s}` | {s} | {s} | {s} |\n", .{ d.name, d.fit.label(), d.zig_pkg, d.note });
        }
    }

    if (r.decisions.len > 0) {
        try aw.writer.writeAll("\n## Decisions\n\n");
        for (r.decisions) |dec| {
            try aw.writer.print("{d}. **{s}** — {s}\n   - Recommended: {s}\n", .{
                dec.number, dec.title, dec.question, dec.recommended,
            });
        }
    }
    return aw.toOwnedSlice();
}

pub fn formatJson(gpa: std.mem.Allocator, r: Report) ![]u8 {
    var aw: std.Io.Writer.Allocating = .init(gpa);
    errdefer aw.deinit();
    try std.json.Stringify.value(r, .{ .whitespace = .indent_2 }, &aw.writer);
    try aw.writer.writeByte('\n');
    return aw.toOwnedSlice();
}

test "analyze scans synthetic TS repo with waves and scoring" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = std.testing.io;

    const tmp = try std.fmt.allocPrint(arena, ".zig-cache/test-analyze-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer fs_util.deleteTreeIfExists(io, tmp);

    const pkg_json = try fs_util.joinPath(arena, &.{ tmp, "package.json" });
    try fs_util.writeFile(io, pkg_json, "{\"name\":\"demo\"}\n");

    const f1 = try fs_util.joinPath(arena, &.{ tmp, "src/core/math.ts" });
    try fs_util.writeFile(io, f1,
        \\export function addScore(a: number, b: number): number {
        \\  let total = a + b;
        \\  for (let i = 0; i < 10; i++) total += i;
        \\  return total;
        \\}
    );
    const f2 = try fs_util.joinPath(arena, &.{ tmp, "src/app/runner.ts" });
    try fs_util.writeFile(io, f2,
        \\import { addScore } from '../core/math';
        \\export function run(x: number): number {
        \\  return addScore(x, 1);
        \\}
    );

    const rep = try analyze(arena, io, tmp, null, true);
    try std.testing.expectEqualStrings("ts", rep.lang);
    try std.testing.expectEqual(@as(usize, 2), rep.units.len);
    const md = try formatMarkdown(arena, rep);
    try std.testing.expect(std.mem.indexOf(u8, md, "Zig Migration Plan") != null);
    const js = try formatJson(arena, rep);
    try std.testing.expect(std.mem.indexOf(u8, js, "zig-anything/analyze@1") != null);
}
