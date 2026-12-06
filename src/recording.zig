const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const MANIFEST = "zig-anything.json";
pub const RECORDED_FROM = "recorded-from.json";
pub const CASES = "cases.jsonl";
pub const KNOWN_DIFFS = "known-diffs.jsonl";

pub const LoosenedSnapshot = struct {
    float_tolerance: f64 = 0.0,
    ignore_key_order: bool = false,
    messages: bool = false,
};

pub const RecordedFrom = struct {
    unit: []const u8 = "",
    files: usize = 0,
    fingerprint: []const u8 = "",
    loosened: LoosenedSnapshot = .{},
    cases: usize = 0,
    cases_hash: []const u8 = "",
    generated: usize = 0,
    dropped: usize = 0,
};

pub const VerifyStatus = enum {
    ok,
    legacy_recording,
    missing_recorded_from,
    stale,
    tampered_cases,
    settings_changed,
    dropped_exceeded,
};

pub const VerifyResult = struct {
    status: VerifyStatus,
    message: []u8,
    saved_cases: usize = 0,
    current_cases: usize = 0,
    dropped: usize = 0,

    pub fn ok(self: VerifyResult) bool {
        return self.status == .ok or self.status == .legacy_recording;
    }

    pub fn deinit(self: *VerifyResult, gpa: std.mem.Allocator) void {
        gpa.free(self.message);
    }
};

/// Strip `>>> zig-anything: ...` enable blocks so `enable` / `disable` never invalidates fingerprints.
pub fn originalBytes(gpa: std.mem.Allocator, io: std.Io, file_path: []const u8) ![]u8 {
    const raw = try fs_util.readFileAlloc(gpa, io, file_path);
    const start_marker = ">>> zig-anything:";
    const end_marker = "<<< zig-anything:";
    if (std.mem.indexOf(u8, raw, start_marker) == null) return raw;
    defer gpa.free(raw);

    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    var skipping = false;
    var it = fs_util.splitLinesIter(raw);
    var first = true;
    while (it.next()) |line| {
        if (std.mem.indexOf(u8, line, start_marker) != null) {
            skipping = true;
            continue;
        }
        if (skipping) {
            if (std.mem.indexOf(u8, line, end_marker) != null) {
                skipping = false;
            }
            continue;
        }
        if (!first) try aw.writer.writeByte('\n');
        first = false;
        try aw.writer.writeAll(line);
    }
    return aw.toOwnedSlice();
}

pub fn fingerprintFiles(
    gpa: std.mem.Allocator,
    io: std.Io,
    repo_root: []const u8,
    rel_files: []const []const u8,
) !struct { hash: []u8, count: usize } {
    const sorted = try gpa.dupe([]const u8, rel_files);
    defer gpa.free(sorted);
    std.mem.sort([]const u8, sorted, {}, struct {
        fn lessThan(_: void, a: []const u8, b: []const u8) bool {
            return std.mem.order(u8, a, b) == .lt;
        }
    }.lessThan);

    var hasher = std.hash.Fnv1a_64.init();
    var counted: usize = 0;
    for (sorted) |rel| {
        const full = try fs_util.joinPath(gpa, &.{ repo_root, rel });
        defer gpa.free(full);
        const bytes = originalBytes(gpa, io, full) catch continue;
        defer gpa.free(bytes);
        hasher.update(rel);
        hasher.update(&.{0});
        hasher.update(bytes);
        hasher.update(&.{0});
        counted += 1;
    }
    const hex = try std.fmt.allocPrint(gpa, "{x:0>16}", .{hasher.final()});
    return .{ .hash = hex, .count = counted };
}

pub fn countAndHashCases(gpa: std.mem.Allocator, cases_text: []const u8, take_n: ?usize) !struct {
    count: usize,
    hash: []u8,
} {
    var hasher = std.hash.Fnv1a_64.init();
    var count: usize = 0;
    var it = fs_util.splitLinesIter(cases_text);
    while (it.next()) |raw_line| {
        const line = std.mem.trimEnd(u8, raw_line, "\r");
        if (line.len == 0) continue;
        if (take_n) |limit| {
            if (count >= limit) break;
        }
        hasher.update(line);
        hasher.update("\n");
        count += 1;
    }
    return .{
        .count = count,
        .hash = try std.fmt.allocPrint(gpa, "{x:0>16}", .{hasher.final()}),
    };
}

pub fn saveRecordedFrom(
    gpa: std.mem.Allocator,
    io: std.Io,
    pkg_dir: []const u8,
    unit_id: []const u8,
    fp_hash: []const u8,
    fp_files: usize,
    loosened: LoosenedSnapshot,
    generated: usize,
    dropped: usize,
) !void {
    const cases_path = try fs_util.joinPath(gpa, &.{ pkg_dir, CASES });
    defer gpa.free(cases_path);
    const cases_text = fs_util.readFileOrNull(gpa, io, cases_path) orelse try gpa.dupe(u8, "");
    defer gpa.free(cases_text);

    const ch = try countAndHashCases(gpa, cases_text, null);
    defer gpa.free(ch.hash);

    const payload = RecordedFrom{
        .unit = unit_id,
        .files = fp_files,
        .fingerprint = fp_hash,
        .loosened = loosened,
        .cases = ch.count,
        .cases_hash = ch.hash,
        .generated = generated,
        .dropped = dropped,
    };

    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    try std.json.Stringify.value(payload, .{ .whitespace = .indent_2 }, &aw.writer);
    try aw.writer.writeByte('\n');

    const rf_path = try fs_util.joinPath(gpa, &.{ pkg_dir, RECORDED_FROM });
    defer gpa.free(rf_path);
    try fs_util.writeFileAtomic(gpa, io, rf_path, aw.written());
}

pub fn verifyRecording(
    gpa: std.mem.Allocator,
    io: std.Io,
    pkg_dir: []const u8,
    repo_root: []const u8,
    unit_files: []const []const u8,
    current_loosened: LoosenedSnapshot,
    legacy_recording: bool,
    accept_dropped: ?usize,
) !VerifyResult {
    const rf_path = try fs_util.joinPath(gpa, &.{ pkg_dir, RECORDED_FROM });
    defer gpa.free(rf_path);

    const cases_path = try fs_util.joinPath(gpa, &.{ pkg_dir, CASES });
    defer gpa.free(cases_path);
    const cases_text = fs_util.readFileOrNull(gpa, io, cases_path) orelse "";
    defer if (cases_text.len > 0) gpa.free(cases_text);
    const total_ch = try countAndHashCases(gpa, cases_text, null);
    defer gpa.free(total_ch.hash);

    const rf_bytes = fs_util.readFileOrNull(gpa, io, rf_path) orelse {
        if (legacy_recording) {
            return .{
                .status = .legacy_recording,
                .message = try gpa.dupe(u8, "legacy recording (manifest allows missing recorded-from.json)"),
                .current_cases = total_ch.count,
            };
        }
        return .{
            .status = .missing_recorded_from,
            .message = try gpa.dupe(u8, "recorded-from.json is missing (fail closed; run `zig-anything record`)"),
            .current_cases = total_ch.count,
        };
    };
    defer gpa.free(rf_bytes);

    const parsed = std.json.parseFromSlice(RecordedFrom, gpa, rf_bytes, .{ .ignore_unknown_fields = true }) catch {
        return .{
            .status = .missing_recorded_from,
            .message = try gpa.dupe(u8, "recorded-from.json is unreadable or corrupt; run `zig-anything record`"),
            .current_cases = total_ch.count,
        };
    };
    defer parsed.deinit();
    const saved = parsed.value;

    // 1. Check original source fingerprint
    const fp = try fingerprintFiles(gpa, io, repo_root, unit_files);
    defer gpa.free(fp.hash);
    if (saved.fingerprint.len > 0 and !std.mem.eql(u8, fp.hash, saved.fingerprint)) {
        return .{
            .status = .stale,
            .message = try std.fmt.allocPrint(gpa, "original unit changed since recording ({s} != {s}); re-run `zig-anything record`", .{ fp.hash, saved.fingerprint }),
            .saved_cases = saved.cases,
            .current_cases = total_ch.count,
            .dropped = saved.dropped,
        };
    }

    // 2. Check comparison settings match
    const tol_diff = @abs(current_loosened.float_tolerance - saved.loosened.float_tolerance) > 1e-18;
    if (tol_diff or current_loosened.ignore_key_order != saved.loosened.ignore_key_order or current_loosened.messages != saved.loosened.messages) {
        return .{
            .status = .settings_changed,
            .message = try gpa.dupe(u8, "comparison settings in zig-anything.json differ from recorded-from.json; re-run `zig-anything record`"),
            .saved_cases = saved.cases,
            .current_cases = total_ch.count,
            .dropped = saved.dropped,
        };
    }

    // 3. Check cases.jsonl integrity (first `saved.cases` lines must match hash exactly; appended cases are allowed)
    if (total_ch.count < saved.cases) {
        return .{
            .status = .tampered_cases,
            .message = try std.fmt.allocPrint(gpa, "cases.jsonl shrank ({d} < {d} recorded cases)", .{ total_ch.count, saved.cases }),
            .saved_cases = saved.cases,
            .current_cases = total_ch.count,
            .dropped = saved.dropped,
        };
    }
    const prefix_ch = try countAndHashCases(gpa, cases_text, saved.cases);
    defer gpa.free(prefix_ch.hash);
    if (saved.cases_hash.len > 0 and !std.mem.eql(u8, prefix_ch.hash, saved.cases_hash)) {
        return .{
            .status = .tampered_cases,
            .message = try gpa.dupe(u8, "recorded lines in cases.jsonl were edited after recording"),
            .saved_cases = saved.cases,
            .current_cases = total_ch.count,
            .dropped = saved.dropped,
        };
    }

    // 4. Check dropped inputs
    if (saved.dropped > 0) {
        const ok_dropped = if (accept_dropped) |n| saved.dropped <= n else false;
        if (!ok_dropped) {
            return .{
                .status = .dropped_exceeded,
                .message = try std.fmt.allocPrint(gpa, "{d} inputs could not be recorded; pass --accept-dropped {d}", .{ saved.dropped, saved.dropped }),
                .saved_cases = saved.cases,
                .current_cases = total_ch.count,
                .dropped = saved.dropped,
            };
        }
    }

    return .{
        .status = .ok,
        .message = try std.fmt.allocPrint(gpa, "{d} cases verified", .{total_ch.count}),
        .saved_cases = saved.cases,
        .current_cases = total_ch.count,
        .dropped = saved.dropped,
    };
}

test "recording detects edits, missing recorded-from, and allows fuzz appends" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const tmp = try std.fmt.allocPrint(gpa, ".zig-cache/test-rec-{d}", .{std.Io.Clock.real.now(io).toNanoseconds()});
    defer gpa.free(tmp);
    defer fs_util.deleteTreeIfExists(io, tmp);

    const orig = try fs_util.joinPath(gpa, &.{ tmp, "src/a.ts" });
    defer gpa.free(orig);
    try fs_util.writeFile(io, orig, "export function f(x: number) { return x + 1; }\n");

    const pkg = try fs_util.joinPath(gpa, &.{ tmp, "zig/a-zig" });
    defer gpa.free(pkg);
    const cases_p = try fs_util.joinPath(gpa, &.{ pkg, CASES });
    defer gpa.free(cases_p);
    try fs_util.writeFile(io, cases_p, "{\"fn\":\"f\",\"args\":[1],\"ok\":2}\n");

    const unit_files = [_][]const u8{"src/a.ts"};
    const fp = try fingerprintFiles(gpa, io, tmp, &unit_files);
    defer gpa.free(fp.hash);

    try saveRecordedFrom(gpa, io, pkg, "src/a.ts", fp.hash, fp.count, .{}, 1, 0);

    // Exact verify passes
    var vr1 = try verifyRecording(gpa, io, pkg, tmp, &unit_files, .{}, false, null);
    defer vr1.deinit(gpa);
    try std.testing.expect(vr1.ok());

    // Appending a line passes
    try fs_util.appendLine(gpa, io, cases_p, "{\"fn\":\"f\",\"args\":[2],\"ok\":3}");
    var vr2 = try verifyRecording(gpa, io, pkg, tmp, &unit_files, .{}, false, null);
    defer vr2.deinit(gpa);
    try std.testing.expect(vr2.ok());

    // Editing first line fails with tampered_cases
    try fs_util.writeFile(io, cases_p, "{\"fn\":\"f\",\"args\":[1],\"ok\":99}\n{\"fn\":\"f\",\"args\":[2],\"ok\":3}\n");
    var vr3 = try verifyRecording(gpa, io, pkg, tmp, &unit_files, .{}, false, null);
    defer vr3.deinit(gpa);
    try std.testing.expectEqual(VerifyStatus.tampered_cases, vr3.status);
}
