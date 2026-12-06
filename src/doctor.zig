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
    try list.append(arena, probeTool(arena, io, "zig", &.{"zig"}, "version", true, "Install Zig 0.16.0+: https://ziglang.org/download/"));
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

    var healthy = true;
    for (list.items) |t| {
        if (t.required and !t.found) healthy = false;
    }

    return .{
        .healthy = healthy,
        .tools = try list.toOwnedSlice(arena),
    };
}
