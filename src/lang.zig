const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const Lang = enum {
    ts,
    python,
    c,
    go,
    ruby,
    java,
    kotlin,
    php,
    csharp,
    powershell,
    swift,

    pub const all = [_]Lang{
        .ts,
        .python,
        .c,
        .go,
        .ruby,
        .java,
        .kotlin,
        .php,
        .csharp,
        .powershell,
        .swift,
    };

    pub fn id(self: Lang) []const u8 {
        return switch (self) {
            .ts => "ts",
            .python => "python",
            .c => "c",
            .go => "go",
            .ruby => "ruby",
            .java => "java",
            .kotlin => "kotlin",
            .php => "php",
            .csharp => "csharp",
            .powershell => "powershell",
            .swift => "swift",
        };
    }

    pub fn displayName(self: Lang) []const u8 {
        return switch (self) {
            .ts => "TypeScript/JavaScript",
            .python => "Python",
            .c => "C",
            .go => "Go",
            .ruby => "Ruby",
            .java => "Java",
            .kotlin => "Kotlin",
            .php => "PHP",
            .csharp => "C#",
            .powershell => "PowerShell",
            .swift => "Swift",
        };
    }

    pub fn defaultBridge(self: Lang) []const u8 {
        return switch (self) {
            .ts => "wasm",
            .python, .c, .go, .ruby, .java, .kotlin, .php, .csharp, .powershell, .swift => "c-abi",
        };
    }

    pub fn supportsShadow(self: Lang) bool {
        return switch (self) {
            .ts, .python, .c, .go, .ruby, .java, .kotlin => true,
            .php, .csharp, .powershell, .swift => false,
        };
    }

    pub fn supportsEnable(self: Lang) bool {
        return switch (self) {
            .ts, .python, .powershell => true,
            else => false,
        };
    }

    pub fn supportsBatch(self: Lang) bool {
        return switch (self) {
            .ts, .python, .go, .ruby, .java, .kotlin => true,
            .c, .php, .csharp, .powershell, .swift => false,
        };
    }

    pub fn supportsProfile(self: Lang) bool {
        return switch (self) {
            .ts, .python, .go, .java, .ruby => true,
            else => false,
        };
    }

    pub fn fromStr(s: []const u8) ?Lang {
        if (std.ascii.eqlIgnoreCase(s, "ts") or std.ascii.eqlIgnoreCase(s, "js") or
            std.ascii.eqlIgnoreCase(s, "typescript") or std.ascii.eqlIgnoreCase(s, "javascript"))
            return .ts;
        if (std.ascii.eqlIgnoreCase(s, "python") or std.ascii.eqlIgnoreCase(s, "py"))
            return .python;
        if (std.ascii.eqlIgnoreCase(s, "c")) return .c;
        if (std.ascii.eqlIgnoreCase(s, "go") or std.ascii.eqlIgnoreCase(s, "golang")) return .go;
        if (std.ascii.eqlIgnoreCase(s, "ruby") or std.ascii.eqlIgnoreCase(s, "rb")) return .ruby;
        if (std.ascii.eqlIgnoreCase(s, "java")) return .java;
        if (std.ascii.eqlIgnoreCase(s, "kotlin") or std.ascii.eqlIgnoreCase(s, "kt")) return .kotlin;
        if (std.ascii.eqlIgnoreCase(s, "php")) return .php;
        if (std.ascii.eqlIgnoreCase(s, "csharp") or std.ascii.eqlIgnoreCase(s, "cs") or std.ascii.eqlIgnoreCase(s, "c#"))
            return .csharp;
        if (std.ascii.eqlIgnoreCase(s, "powershell") or std.ascii.eqlIgnoreCase(s, "ps") or std.ascii.eqlIgnoreCase(s, "ps1"))
            return .powershell;
        if (std.ascii.eqlIgnoreCase(s, "swift")) return .swift;
        return null;
    }

    pub fn matchesExt(self: Lang, ext: []const u8) bool {
        return switch (self) {
            .ts => std.ascii.eqlIgnoreCase(ext, ".ts") or
                std.ascii.eqlIgnoreCase(ext, ".tsx") or
                std.ascii.eqlIgnoreCase(ext, ".mts") or
                std.ascii.eqlIgnoreCase(ext, ".cts") or
                std.ascii.eqlIgnoreCase(ext, ".js") or
                std.ascii.eqlIgnoreCase(ext, ".jsx") or
                std.ascii.eqlIgnoreCase(ext, ".mjs") or
                std.ascii.eqlIgnoreCase(ext, ".cjs"),
            .python => std.ascii.eqlIgnoreCase(ext, ".py"),
            .c => std.ascii.eqlIgnoreCase(ext, ".c") or std.ascii.eqlIgnoreCase(ext, ".h"),
            .go => std.ascii.eqlIgnoreCase(ext, ".go"),
            .ruby => std.ascii.eqlIgnoreCase(ext, ".rb"),
            .java => std.ascii.eqlIgnoreCase(ext, ".java"),
            .kotlin => std.ascii.eqlIgnoreCase(ext, ".kt") or std.ascii.eqlIgnoreCase(ext, ".kts"),
            .php => std.ascii.eqlIgnoreCase(ext, ".php"),
            .csharp => std.ascii.eqlIgnoreCase(ext, ".cs"),
            .powershell => std.ascii.eqlIgnoreCase(ext, ".ps1") or std.ascii.eqlIgnoreCase(ext, ".psm1"),
            .swift => std.ascii.eqlIgnoreCase(ext, ".swift"),
        };
    }

    pub fn fromPath(path: []const u8) ?Lang {
        const ext = std.fs.path.extension(path);
        if (ext.len == 0) return null;
        for (all) |l| {
            if (l.matchesExt(ext)) return l;
        }
        return null;
    }
};

pub fn shouldSkipDirName(name: []const u8) bool {
    const skip = [_][]const u8{
        ".git",     ".zig-cache",   "zig-out",       "zig",         "rust",
        "target",   "node_modules", "__pycache__",   ".venv",       "venv",
        "dist",     "build",        ".next",         ".nuxt",       ".svelte-kit",
        "coverage", "vendor",       ".gradle",       "bin",         "obj",
        ".idea",    ".vscode",      ".pytest_cache", ".mypy_cache",
    };
    for (skip) |s| {
        if (std.mem.eql(u8, name, s)) return true;
    }
    return false;
}

pub fn detect(gpa: std.mem.Allocator, io: std.Io, root: []const u8) !Lang {
    // 1. Check manifest files in priority order matching rust-anything
    const checks = [_]struct { file: []const u8, lang: Lang }{
        .{ .file = "go.mod", .lang = .go },
        .{ .file = "pom.xml", .lang = .java },
        .{ .file = "pyproject.toml", .lang = .python },
        .{ .file = "setup.py", .lang = .python },
        .{ .file = "setup.cfg", .lang = .python },
        .{ .file = "Gemfile", .lang = .ruby },
        .{ .file = "composer.json", .lang = .php },
        .{ .file = "Package.swift", .lang = .swift },
        .{ .file = "package.json", .lang = .ts },
    };

    for (checks) |c| {
        const p = try fs_util.joinPath(gpa, &.{ root, c.file });
        defer gpa.free(p);
        if (fs_util.fileExists(io, p)) return c.lang;
    }

    // Check Gradle / .csproj / .sln
    var counts = [_]usize{0} ** Lang.all.len;
    var has_gradle = false;
    var has_csproj = false;
    var has_psd1 = false;

    var dir = fs_util.cwd().openDir(io, root, .{ .iterate = true }) catch return .ts;
    defer dir.close(io);

    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        if (entry.kind == .file) {
            if (std.mem.eql(u8, entry.name, "build.gradle") or std.mem.eql(u8, entry.name, "build.gradle.kts")) {
                has_gradle = true;
            } else if (std.mem.endsWith(u8, entry.name, ".csproj") or std.mem.endsWith(u8, entry.name, ".sln") or std.mem.endsWith(u8, entry.name, ".slnx")) {
                has_csproj = true;
            } else if (std.mem.endsWith(u8, entry.name, ".psd1")) {
                has_psd1 = true;
            }
        }
    }
    if (has_csproj) return .csharp;
    if (has_psd1) return .powershell;

    var walker = try dir.walk(gpa);
    defer walker.deinit();
    var scanned: usize = 0;
    while (try walker.next(io)) |entry| {
        if (entry.kind == .directory) {
            if (shouldSkipDirName(entry.basename)) {
                walker.leave(io);
            }
            continue;
        }
        if (entry.kind != .file) continue;
        scanned += 1;
        if (scanned > 4000) break;
        if (Lang.fromPath(entry.path)) |l| {
            counts[@intFromEnum(l)] += 1;
        }
    }

    if (has_gradle) {
        if (counts[@intFromEnum(Lang.kotlin)] > 0 and counts[@intFromEnum(Lang.java)] == 0) {
            return .kotlin;
        }
        return .java;
    }

    var best: Lang = .ts;
    var best_count: usize = 0;
    for (Lang.all, 0..) |l, i| {
        if (counts[i] > best_count) {
            best_count = counts[i];
            best = l;
        }
    }
    return best;
}

test "Lang lookup and extension mapping" {
    try std.testing.expectEqual(Lang.ts, Lang.fromStr("javascript").?);
    try std.testing.expectEqual(Lang.python, Lang.fromStr("py").?);
    try std.testing.expectEqual(Lang.csharp, Lang.fromStr("cs").?);
    try std.testing.expectEqual(Lang.ts, Lang.fromPath("src/index.mts").?);
    try std.testing.expectEqual(Lang.python, Lang.fromPath("pkg/colorsys.py").?);
    try std.testing.expectEqual(Lang.c, Lang.fromPath("math/vec.c").?);
    try std.testing.expect(Lang.ts.supportsShadow());
    try std.testing.expect(!Lang.php.supportsShadow());
}
