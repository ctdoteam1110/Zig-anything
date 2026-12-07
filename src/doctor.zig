const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const SCHEMA = "zig-anything/doctor@1";

pub const ToolCheck = struct {
    name: []const u8,
    required: bool,
    found: bool,
    path_or_version: []const u8,
    fix: ?[]const u8 = null,
};

pub const DoctorReport = struct {
    schema: []const u8 = SCHEMA,
    healthy: bool,
    tools: []const ToolCheck,
};

pub fn zigVersionMeetsMin(ver_str: []const u8) bool {
    const trimmed = std.mem.trim(u8, ver_str, " \t\r\n");
    if (trimmed.len == 0) return false;
    var parts = std.mem.splitScalar(u8, trimmed, '.');
    const maj_s = parts.next() orelse return false;
    const min_raw = parts.next() orelse return false;
    var min_end: usize = 0;
    while (min_end < min_raw.len and std.ascii.isDigit(min_raw[min_end])) : (min_end += 1) {}
    if (min_end == 0) return false;
    const major = std.fmt.parseInt(u32, maj_s, 10) catch return false;
    const minor = std.fmt.parseInt(u32, min_raw[0..min_end], 10) catch return false;
    return major > 0 or minor >= 16;
}

pub fn parseMiseZigVersion(content: []const u8) ?[]const u8 {
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0 or line[0] == '#') continue;
        const eq = std.mem.indexOfScalar(u8, line, '=') orelse continue;
        const key = std.mem.trim(u8, line[0..eq], " \t");
        if (!std.mem.eql(u8, key, "zig")) continue;
        var val = std.mem.trim(u8, line[eq + 1 ..], " \t");
        if (std.mem.indexOfScalar(u8, val, '#')) |hash| {
            val = std.mem.trim(u8, val[0..hash], " \t");
        }
        if (val.len >= 2 and ((val[0] == '"' and val[val.len - 1] == '"') or (val[0] == '\'' and val[val.len - 1] == '\''))) {
            const inner = std.mem.trim(u8, val[1 .. val.len - 1], " \t");
            if (inner.len > 0) return inner;
        }
    }
    return null;
}

fn readPinnedZigVersion(arena: std.mem.Allocator, io: std.Io) ?[]const u8 {
    if (fs_util.readFileOrNull(arena, io, ".zigversion")) |zv| {
        const clean = std.mem.trim(u8, zv, " \t\r\n");
        if (clean.len > 0) return clean;
    }
    if (fs_util.readFileOrNull(arena, io, "mise.toml")) |mt| {
        if (parseMiseZigVersion(mt)) |v| return v;
    }
    return null;
}

fn probeTool(arena: std.mem.Allocator, io: std.Io, name: []const u8, bins: []const []const u8, ver_arg: []const u8, required: bool, fix_hint: []const u8) ToolCheck {
    const exe = fs_util.findExecutable(arena, io, bins) orelse return .{
        .name = name,
        .required = required,
        .found = false,
        .path_or_version = "missing",
        .fix = fix_hint,
    };
    var res = fs_util.runProcess(arena, io, &.{ exe, ver_arg }, null, null) catch return .{
        .name = name,
        .required = required,
        .found = true,
        .path_or_version = exe,
    };
    defer res.deinit(arena);
    const raw = if (res.stdout.len > 0) res.stdout else res.stderr;
    var it = fs_util.splitLinesIter(raw);
    const first = std.mem.trim(u8, it.next() orelse exe, " \t\r");
    return .{
        .name = name,
        .required = required,
        .found = true,
        .path_or_version = arena.dupe(u8, first) catch exe,
    };
}

pub fn check(arena: std.mem.Allocator, io: std.Io) !DoctorReport {
    var list: std.ArrayList(ToolCheck) = .empty;
    var zig_chk = probeTool(arena, io, "zig", &.{"zig"}, "version", true, "Install Zig 0.16.0+: https://ziglang.org/download/ (or zvm/mise)");
    var zig_ver_ok = zig_chk.found;
    if (zig_chk.found) {
        if (!zigVersionMeetsMin(zig_chk.path_or_version)) {
            zig_ver_ok = false;
            zig_chk.fix = "Upgrade to Zig >= 0.16.0 (pin with `zvm use 0.16.0` or `mise use zig@0.16.0`)";
        } else if (readPinnedZigVersion(arena, io)) |pinned| {
            if (!std.mem.eql(u8, zig_chk.path_or_version, pinned)) {
                zig_chk.fix = try std.fmt.allocPrint(
                    arena,
                    "Pinned Zig is {s} (.zigversion/mise.toml), found {s}; run `zvm use {s}` or `mise use zig@{s}`",
                    .{ pinned, zig_chk.path_or_version, pinned, pinned },
                );
            }
        }
    }
    try list.append(arena, zig_chk);
    try list.append(arena, probeTool(arena, io, "node", &.{"node"}, "--version", false, "Install Node.js 22+ for TypeScript/JavaScript ports"));
    try list.append(arena, probeTool(arena, io, "python", &.{ "python3", "python" }, "--version", false, "Install Python 3.10+ for Python and C recording"));
    try list.append(arena, probeTool(arena, io, "go", &.{"go"}, "version", false, "Install Go 1.22+ for Go ports"));
    try list.append(arena, probeTool(arena, io, "ruby", &.{"ruby"}, "--version", false, "Install Ruby 3.2+ for Ruby ports"));
    try list.append(arena, probeTool(arena, io, "javac", &.{"javac"}, "-version", false, "Install JDK 17+ for Java/Kotlin ports"));
    try list.append(arena, probeTool(arena, io, "php", &.{"php"}, "--version", false, "Install PHP 8.2+ with ext-ffi for PHP ports"));
    try list.append(arena, probeTool(arena, io, "dotnet", &.{"dotnet"}, "--version", false, "Install .NET 8+ SDK for C# ports"));
    try list.append(arena, probeTool(arena, io, "pwsh", &.{ "pwsh", "powershell" }, "--version", false, "Install PowerShell 7.4+ for PowerShell ports"));
    try list.append(arena, probeTool(arena, io, "swiftc", &.{"swiftc"}, "--version", false, "Install Swift 5.9+ toolchain for Swift ports"));
    try list.append(arena, probeTool(arena, io, "git", &.{"git"}, "--version", false, "Install Git to populate commit hashes in zig/audit.jsonl"));
    try list.append(arena, probeTool(arena, io, "zvm", &.{"zvm"}, "--version", false, "Optional: pin Zig versions with zvm (https://www.zvm.app/) or mise"));
    try list.append(arena, probeTool(arena, io, "mise", &.{"mise"}, "--version", false, "Optional: pin Zig via mise.toml (`mise use zig@0.16.0`) or asdf"));

    var healthy = zig_ver_ok;
    for (list.items) |t| {
        if (t.required and !t.found) healthy = false;
    }

    return .{
        .healthy = healthy,
        .tools = try list.toOwnedSlice(arena),
    };
}

test "zigVersionMeetsMin enforces 0.16+" {
    try std.testing.expect(zigVersionMeetsMin("0.16.0"));
    try std.testing.expect(zigVersionMeetsMin("0.16.1"));
    try std.testing.expect(zigVersionMeetsMin("0.17.0-dev.123+abc"));
    try std.testing.expect(zigVersionMeetsMin("1.0.0"));
    try std.testing.expect(!zigVersionMeetsMin("0.14.1"));
    try std.testing.expect(!zigVersionMeetsMin("0.15.2"));
    try std.testing.expect(!zigVersionMeetsMin(""));
    try std.testing.expect(!zigVersionMeetsMin("missing"));
}

test "parseMiseZigVersion extracts pinned zig version" {
    const sample =
        \\[tools]
        \\node = "22"
        \\zig = "0.16.0" # pinned
    ;
    try std.testing.expectEqualStrings("0.16.0", parseMiseZigVersion(sample).?);
    try std.testing.expectEqualStrings("0.16.1", parseMiseZigVersion("zig = '0.16.1'\n").?);
    try std.testing.expect(parseMiseZigVersion("[tools]\nnode = \"22\"\n") == null);
}
