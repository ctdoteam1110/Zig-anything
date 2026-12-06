const std = @import("std");
const fs_util = @import("fs_util.zig");
const analyze = @import("analyze.zig");
const bridge = @import("bridge.zig");
const audit = @import("audit.zig");
const Lang = @import("lang.zig").Lang;

pub const SCHEMA_OBLIGATIONS = "zig-anything/obligations@1";
pub const SCHEMA_EVIDENCE = "zig-anything/evidence@1";
pub const SCHEMA_STANDING = "zig-anything/standing@1";
pub const SCHEMA_FALLBACKS = "zig-anything/fallbacks@1";

pub const DECISIONS_TOML = "zig/obligations-decisions.toml";
pub const DECISIONS_MD = "zig/DECISIONS.md";
pub const LEDGER_JSON = "zig/OBLIGATIONS.json";
pub const EVIDENCE_JSON = "zig/OBLIGATIONS.evidence.json";
pub const FALLBACKS_JSONL = "zig/obligations-fallbacks.jsonl";

pub const Family = enum {
    @"export",
    command,
    flag,
    route,
    env,
    @"error-path",

    pub fn label(self: Family) []const u8 {
        return switch (self) {
            .@"export" => "export",
            .command => "command",
            .flag => "flag",
            .route => "route",
            .env => "env",
            .@"error-path" => "error-path",
        };
    }

    pub fn fromStr(s: []const u8) ?Family {
        inline for (@typeInfo(Family).@"enum".fields) |f| {
            if (std.mem.eql(u8, s, f.name)) return @enumFromInt(f.value);
        }
        return null;
    }
};

pub const Obligation = struct {
    id: []const u8,
    family: []const u8,
    file: []const u8,
    line: usize,
    name: []const u8,
};

pub const Ledger = struct {
    schema: []const u8 = SCHEMA_OBLIGATIONS,
    repo: []const u8,
    lang: []const u8,
    complete_families: []const []const u8,
    incomplete_families: []const []const u8,
    obligations: []const Obligation,
    fingerprint: []const u8,
};

pub const EvidenceLink = struct {
    obligation_id: []const u8,
    covered_by: []const []const u8,
    candidate_input: ?[]const u8 = null,
};

pub const EvidenceReport = struct {
    schema: []const u8 = SCHEMA_EVIDENCE,
    repo: []const u8,
    covered: usize,
    uncovered: usize,
    links: []const EvidenceLink,
};

pub const StandingReport = struct {
    schema: []const u8 = SCHEMA_STANDING,
    repo: []const u8,
    ready_to_lift: bool,
    blocking_obligations: []const []const u8,
    unattested_families: []const []const u8,
    uncovered_fallbacks: usize,
    notes: []const []const u8,
};

fn wildcardMatch(pattern: []const u8, text: []const u8) bool {
    var pi: usize = 0;
    var ti: usize = 0;
    var star_idx: ?usize = null;
    var match_idx: usize = 0;
    while (ti < text.len) {
        if (pi < pattern.len and pattern[pi] == text[ti]) {
            pi += 1;
            ti += 1;
        } else if (pi < pattern.len and pattern[pi] == '*') {
            star_idx = pi;
            match_idx = ti;
            pi += 1;
        } else if (star_idx) |si| {
            pi = si + 1;
            match_idx += 1;
            ti = match_idx;
        } else return false;
    }
    while (pi < pattern.len and pattern[pi] == '*') : (pi += 1) {}
    return pi == pattern.len;
}

pub fn collectLedger(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, lang_opt: ?Lang) !Ledger {
    const plan = try analyze.analyze(arena, io, repo_in, lang_opt, false);
    var obs: std.ArrayList(Obligation) = .empty;
    var h = std.hash.Fnv1a_64.init();

    for (plan.units) |u| {
        for (u.exports) |ex| {
            const id = try std.fmt.allocPrint(arena, "export:{s}#{s}", .{ u.id, ex.name });
            try obs.append(arena, .{ .id = id, .family = "export", .file = u.id, .line = ex.line, .name = ex.name });
            h.update(id);
            h.update("\n");
        }
        for (u.parsed_files) |pf| {
            for (pf.cli_commands) |cmd| {
                const id = try std.fmt.allocPrint(arena, "command:{s}", .{cmd});
                try obs.append(arena, .{ .id = id, .family = "command", .file = pf.rel_path, .line = 1, .name = cmd });
                h.update(id);
                h.update("\n");
            }
            for (pf.cli_flags) |flg| {
                const id = try std.fmt.allocPrint(arena, "flag:{s}", .{flg});
                try obs.append(arena, .{ .id = id, .family = "flag", .file = pf.rel_path, .line = 1, .name = flg });
                h.update(id);
                h.update("\n");
            }
            for (pf.http_routes) |rt| {
                const id = try std.fmt.allocPrint(arena, "route:{s}", .{rt});
                try obs.append(arena, .{ .id = id, .family = "route", .file = pf.rel_path, .line = 1, .name = rt });
                h.update(id);
                h.update("\n");
            }
            for (pf.env_vars) |ev| {
                const id = try std.fmt.allocPrint(arena, "env:{s}", .{ev});
                try obs.append(arena, .{ .id = id, .family = "env", .file = pf.rel_path, .line = 1, .name = ev });
                h.update(id);
                h.update("\n");
            }
            for (pf.error_paths) |ep| {
                const id = try std.fmt.allocPrint(arena, "error-path:{s}:{d}", .{ ep.file, ep.line });
                try obs.append(arena, .{ .id = id, .family = "error-path", .file = ep.file, .line = ep.line, .name = ep.kind });
                h.update(id);
                h.update("\n");
            }
        }
    }

    return .{
        .repo = plan.root,
        .lang = plan.lang,
        .complete_families = &.{"export"},
        .incomplete_families = &.{ "command", "flag", "route", "env", "error-path" },
        .obligations = try obs.toOwnedSlice(arena),
        .fingerprint = try std.fmt.allocPrint(arena, "{x:0>16}", .{h.final()}),
    };
}

pub fn collectEvidence(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, lang_opt: ?Lang) !EvidenceReport {
    const ledger = try collectLedger(arena, io, repo_in, lang_opt);

    // Gather recorded function names from zig/*-zig/cases.jsonl and app-cases/*.toml
    var recorded_tokens = std.StringHashMapUnmanaged(void).empty;
    const zig_dir = try fs_util.joinPath(arena, &.{ ledger.repo, "zig" });
    if (fs_util.dirExists(io, zig_dir)) {
        var zd = try fs_util.cwd().openDir(io, zig_dir, .{ .iterate = true });
        defer zd.close(io);
        var it = zd.iterate();
        while (try it.next(io)) |entry| {
            if (entry.kind != .directory) continue;
            const cp = try fs_util.joinPath(arena, &.{ zig_dir, entry.name, "cases.jsonl" });
            if (fs_util.readFileOrNull(arena, io, cp)) |bytes| {
                var lit = fs_util.splitLinesIter(bytes);
                while (lit.next()) |line| {
                    if (std.json.parseFromSlice(std.json.Value, arena, line, .{})) |p| {
                        if (p.value == .object) {
                            if (p.value.object.get("fn")) |fv| {
                                if (fv == .string) try recorded_tokens.put(arena, fv.string, {});
                            }
                        }
                    } else |_| {}
                }
            }
        }
    }

    const app_cases_dir = try fs_util.joinPath(arena, &.{ ledger.repo, "zig/app-cases" });
    var app_case_text = std.Io.Writer.Allocating.init(arena);
    if (fs_util.dirExists(io, app_cases_dir)) {
        var acd = try fs_util.cwd().openDir(io, app_cases_dir, .{ .iterate = true });
        defer acd.close(io);
        var w = try acd.walk(arena);
        defer w.deinit();
        while (try w.next(io)) |entry| {
            if (entry.kind == .file and (std.mem.endsWith(u8, entry.basename, ".toml") or std.mem.endsWith(u8, entry.basename, ".jsonl"))) {
                if (fs_util.readFileOrNull(arena, io, try fs_util.joinPath(arena, &.{ app_cases_dir, entry.path }))) |b| {
                    try app_case_text.writer.writeAll(b);
                    try app_case_text.writer.writeByte('\n');
                }
            }
        }
    }
    const app_blob = app_case_text.written();

    var links: std.ArrayList(EvidenceLink) = .empty;
    var covered_cnt: usize = 0;
    var uncovered_cnt: usize = 0;

    for (ledger.obligations) |ob| {
        var hits: std.ArrayList([]const u8) = .empty;
        if (std.mem.eql(u8, ob.family, "export") and recorded_tokens.contains(ob.name)) {
            try hits.append(arena, ob.name);
        } else if (app_blob.len > 0 and std.mem.indexOf(u8, app_blob, ob.name) != null) {
            try hits.append(arena, "app-cases");
        }
        if (hits.items.len > 0) {
            covered_cnt += 1;
        } else {
            uncovered_cnt += 1;
        }
        const cand: ?[]const u8 = if (hits.items.len > 0)
            null
        else if (std.mem.eql(u8, ob.family, "export"))
            try std.fmt.allocPrint(arena, "{{\"fn\":\"{s}\",\"args\":[]}}", .{ob.name})
        else
            try std.fmt.allocPrint(arena, "{{\"name\":\"case-{s}\",\"args\":[\"{s}\"]}}", .{ ob.name, ob.name });

        try links.append(arena, .{
            .obligation_id = ob.id,
            .covered_by = try hits.toOwnedSlice(arena),
            .candidate_input = cand,
        });
    }

    return .{
        .repo = ledger.repo,
        .covered = covered_cnt,
        .uncovered = uncovered_cnt,
        .links = try links.toOwnedSlice(arena),
    };
}

fn loadWaiversAndAttestations(arena: std.mem.Allocator, io: std.Io, repo: []const u8) !struct {
    waivers: [][]const u8,
    attested: [][]const u8,
} {
    const p = try fs_util.joinPath(arena, &.{ repo, DECISIONS_TOML });
    const bytes = fs_util.readFileOrNull(arena, io, p) orelse return .{ .waivers = &.{}, .attested = &.{} };
    var waivers: std.ArrayList([]const u8) = .empty;
    var attested: std.ArrayList([]const u8) = .empty;
    var section: enum { none, waive, attest, other } = .none;

    var it = fs_util.splitLinesIter(bytes);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0 or line[0] == '#') continue;
        if (std.mem.eql(u8, line, "[[waive]]")) {
            section = .waive;
            continue;
        } else if (std.mem.eql(u8, line, "[[attest]]")) {
            section = .attest;
            continue;
        } else if (line[0] == '[') {
            section = .other;
            continue;
        }
        if (std.mem.indexOfScalar(u8, line, '=')) |eq| {
            const k = std.mem.trim(u8, line[0..eq], " \t");
            const v = std.mem.trim(u8, line[eq + 1 ..], " \t\"");
            if (section == .waive and std.mem.eql(u8, k, "item")) try waivers.append(arena, try arena.dupe(u8, v));
            if (section == .attest and std.mem.eql(u8, k, "family")) try attested.append(arena, try arena.dupe(u8, v));
        }
    }
    return .{
        .waivers = try waivers.toOwnedSlice(arena),
        .attested = try attested.toOwnedSlice(arena),
    };
}

pub fn checkStanding(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, lang_opt: ?Lang) !StandingReport {
    const ev = try collectEvidence(arena, io, repo_in, lang_opt);
    const ledger = try collectLedger(arena, io, repo_in, lang_opt);
    const dec = try loadWaiversAndAttestations(arena, io, ledger.repo);

    var blocking: std.ArrayList([]const u8) = .empty;
    for (ev.links) |link| {
        if (link.covered_by.len > 0) continue;
        var waived = false;
        for (dec.waivers) |w| {
            if (wildcardMatch(w, link.obligation_id)) {
                waived = true;
                break;
            }
        }
        if (!waived) try blocking.append(arena, link.obligation_id);
    }

    var unattested: std.ArrayList([]const u8) = .empty;
    for (ledger.incomplete_families) |fam| {
        var has_any_obs = false;
        for (ledger.obligations) |ob| {
            if (std.mem.eql(u8, ob.family, fam)) {
                has_any_obs = true;
                break;
            }
        }
        if (!has_any_obs) continue;
        var att = false;
        for (dec.attested) |af| {
            if (std.mem.eql(u8, af, fam)) {
                att = true;
                break;
            }
        }
        if (!att) try unattested.append(arena, fam);
    }

    var uncovered_fb: usize = 0;
    const fb_path = try fs_util.joinPath(arena, &.{ ledger.repo, FALLBACKS_JSONL });
    if (fs_util.readFileOrNull(arena, io, fb_path)) |fb_bytes| {
        var fit = fs_util.splitLinesIter(fb_bytes);
        while (fit.next()) |line| {
            if (std.mem.trim(u8, line, " \t\r").len > 0) uncovered_fb += 1;
        }
    }

    const ready = blocking.items.len == 0 and unattested.items.len == 0 and uncovered_fb == 0;
    return .{
        .repo = ledger.repo,
        .ready_to_lift = ready,
        .blocking_obligations = try blocking.toOwnedSlice(arena),
        .unattested_families = try unattested.toOwnedSlice(arena),
        .uncovered_fallbacks = uncovered_fb,
        .notes = &.{},
    };
}

pub fn waive(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, items: []const []const u8, reason: []const u8) !usize {
    if (std.mem.trim(u8, reason, " \t\r\n").len == 0 or std.mem.indexOfScalar(u8, reason, '\n') != null) {
        return error.InvalidReason;
    }
    const st = try checkStanding(arena, io, repo_in, null);
    var matched: std.ArrayList([]const u8) = .empty;
    for (items) |pat| {
        var found = false;
        for (st.blocking_obligations) |b| {
            if (wildcardMatch(pat, b)) {
                try matched.append(arena, b);
                found = true;
            }
        }
        if (!found) return error.ItemNotBlocking;
    }

    const today = try fs_util.utcTimestamp(arena, io);
    const dec_toml_p = try fs_util.joinPath(arena, &.{ st.repo, DECISIONS_TOML });
    const dec_md_p = try fs_util.joinPath(arena, &.{ st.repo, DECISIONS_MD });
    const adr_id = try std.fmt.allocPrint(arena, "ADR-{x:0>4}", .{@as(u16, @truncate(fs_util.fnv1a64(reason)))});

    for (matched.items) |m_item| {
        const entry = try std.fmt.allocPrint(arena,
            \\[[waive]]
            \\adr = "{s}"
            \\date = "{s}"
            \\item = "{s}"
            \\reason = "{s}"
            \\
        , .{ adr_id, today[0..10], m_item, reason });
        try fs_util.appendLine(arena, io, dec_toml_p, entry);
    }

    const md_entry = try std.fmt.allocPrint(arena,
        \\## {s}: Waive `{s}`
        \\Status: accepted ({s})
        \\Decision: {s}
        \\
    , .{ adr_id, matched.items[0], today[0..10], reason });
    try fs_util.appendLine(arena, io, dec_md_p, md_entry);
    return matched.items.len;
}

pub fn attest(arena: std.mem.Allocator, io: std.Io, repo_in: []const u8, families: []const Family, reason: []const u8) !void {
    if (std.mem.trim(u8, reason, " \t\r\n").len == 0) return error.InvalidReason;
    const ledger = try collectLedger(arena, io, repo_in, null);
    const today = try fs_util.utcTimestamp(arena, io);
    const dec_toml_p = try fs_util.joinPath(arena, &.{ ledger.repo, DECISIONS_TOML });
    const dec_md_p = try fs_util.joinPath(arena, &.{ ledger.repo, DECISIONS_MD });
    const adr_id = try std.fmt.allocPrint(arena, "ADR-{x:0>4}", .{@as(u16, @truncate(fs_util.fnv1a64(reason)))});

    for (families) |fam| {
        if (fam == .@"export") return error.ExportFamilyAlreadyComplete;
        const entry = try std.fmt.allocPrint(arena,
            \\[[attest]]
            \\adr = "{s}"
            \\date = "{s}"
            \\family = "{s}"
            \\fingerprint = "{s}"
            \\reason = "{s}"
            \\
        , .{ adr_id, today[0..10], fam.label(), ledger.fingerprint, reason });
        try fs_util.appendLine(arena, io, dec_toml_p, entry);
    }
    const md_entry = try std.fmt.allocPrint(arena,
        \\## {s}: Attest family coverage
        \\Status: accepted ({s})
        \\Decision: {s}
        \\
    , .{ adr_id, today[0..10], reason });
    try fs_util.appendLine(arena, io, dec_md_p, md_entry);
}

pub fn processFallbacks(
    arena: std.mem.Allocator,
    io: std.Io,
    repo_in: []const u8,
    journals: []const []const u8,
    write_flag: bool,
    inputs_out: ?[]const u8,
) !struct {
    schema: []const u8 = SCHEMA_FALLBACKS,
    entries: usize,
    written: bool,
} {
    const repo = try fs_util.realPathAlloc(arena, io, repo_in);
    var distinct = std.StringArrayHashMapUnmanaged(void).empty;
    for (journals) |j| {
        const bytes = try fs_util.readFileAlloc(arena, io, j);
        var it = fs_util.splitLinesIter(bytes);
        while (it.next()) |raw| {
            const line = std.mem.trim(u8, raw, " \t\r");
            if (line.len == 0) continue;
            const p = std.json.parseFromSlice(std.json.Value, arena, line, .{}) catch return error.InvalidFallbackJournalLine;
            p.deinit();
            try distinct.put(arena, try arena.dupe(u8, line), {});
        }
    }

    if (write_flag) {
        const out_p = try fs_util.joinPath(arena, &.{ repo, FALLBACKS_JSONL });
        var aw: std.Io.Writer.Allocating = .init(arena);
        for (distinct.keys()) |k| {
            try aw.writer.writeAll(k);
            try aw.writer.writeByte('\n');
        }
        try fs_util.writeFileAtomic(arena, io, out_p, aw.written());
    }
    if (inputs_out) |ip| {
        var aw: std.Io.Writer.Allocating = .init(arena);
        for (distinct.keys()) |k| {
            try aw.writer.writeAll(k);
            try aw.writer.writeByte('\n');
        }
        try fs_util.writeFileAtomic(arena, io, ip, aw.written());
    }

    return .{ .entries = distinct.count(), .written = write_flag };
}
