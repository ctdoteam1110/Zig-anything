const std = @import("std");
const Lang = @import("lang.zig").Lang;

pub const Fit = enum {
    good,
    partial,
    none,
    unknown,

    pub fn label(self: Fit) []const u8 {
        return @tagName(self);
    }
};

pub const Mapping = struct {
    name: []const u8,
    zig_pkg: []const u8,
    fit: Fit,
    note: []const u8,
};

const Entry = struct {
    lang: Lang,
    prefix: bool = false,
    names: []const []const u8,
    zig_pkg: []const u8,
    fit: Fit,
    note: []const u8 = "",
};

const TABLE = [_]Entry{
    // TypeScript / JavaScript
    .{ .lang = .ts, .names = &.{ "json5", "jsonc-parser" }, .zig_pkg = "std.json / custom scanner", .fit = .partial, .note = "std.json covers strict JSON; comments/trailing commas need a small scanner." },
    .{ .lang = .ts, .names = &.{ "yaml", "js-yaml" }, .zig_pkg = "zig-yaml", .fit = .partial, .note = "Parsing covered; comment-preserving formatting is not." },
    .{ .lang = .ts, .names = &.{"semver"}, .zig_pkg = "std.SemanticVersion", .fit = .partial, .note = "std covers core semver; npm range syntax needs custom matching." },
    .{ .lang = .ts, .names = &.{ "pathe", "upath" }, .zig_pkg = "std.fs.path", .fit = .good, .note = "Normalize separators to '/'." },
    .{ .lang = .ts, .names = &.{ "picocolors", "chalk", "kleur", "colorette" }, .zig_pkg = "std.Io.tty / ANSI escapes", .fit = .good, .note = "Respect NO_COLOR and FORCE_COLOR." },
    .{ .lang = .ts, .names = &.{ "cac", "commander", "yargs", "minimist", "citty" }, .zig_pkg = "zig-clap / manual argv", .fit = .partial, .note = "Record exact flag edge cases and error exit codes." },
    .{ .lang = .ts, .names = &.{ "picomatch", "minimatch", "micromatch", "glob", "fast-glob", "tinyglobby", "globby" }, .zig_pkg = "std.Io.Dir.walk + glob matcher", .fit = .partial, .note = "Check brace and extglob edge cases." },
    .{ .lang = .ts, .names = &.{ "express", "fastify", "hono", "koa", "tinyhttp" }, .zig_pkg = "std.http.Server / http.zig / zap", .fit = .partial, .note = "Match exact routing, trailing slash, and status codes." },
    .{ .lang = .ts, .names = &.{ "zod", "valibot", "yup", "superstruct", "ajv" }, .zig_pkg = "std.json + validation", .fit = .partial, .note = "Schemas become Zig structs; error messages will differ." },
    .{ .lang = .ts, .names = &.{ "jiti", "tsx", "esbuild-register", "unconfig", "c12" }, .zig_pkg = "-", .fit = .none, .note = "Dynamic TS/JS config loading; keep in JS and pass data." },
    .{ .lang = .ts, .names = &.{ "react", "react-dom", "vue", "svelte", "@vue/compiler-sfc", "solid-js" }, .zig_pkg = "-", .fit = .none, .note = "UI/framework runtime; keep UI in JS/TS." },
    .{ .lang = .ts, .prefix = true, .names = &.{"node:"}, .zig_pkg = "std.Io / std.fs / std.os", .fit = .partial, .note = "Standard library covers fs, path, process, crypto, http." },
    .{ .lang = .ts, .names = &.{ "fs", "path", "crypto", "url", "util", "os", "http", "https" }, .zig_pkg = "std", .fit = .partial, .note = "Use std.Io, std.fs.path, std.crypto, std.Uri, std.http." },
    .{ .lang = .ts, .names = &.{ "better-sqlite3", "sqlite3" }, .zig_pkg = "zqlite / sqlite3 C ABI", .fit = .good, .note = "Zig compiles sqlite3.c natively via addCSourceFile." },
    .{ .lang = .ts, .names = &.{ "lodash", "ramda", "remeda" }, .zig_pkg = "std.mem / std.sort", .fit = .good, .note = "Replace utility helpers with typed slices." },

    // Python
    .{ .lang = .python, .names = &.{ "json", "orjson", "ujson" }, .zig_pkg = "std.json", .fit = .good, .note = "Use std.json.parseFromSlice and Stringify." },
    .{ .lang = .python, .names = &.{ "re", "regex" }, .zig_pkg = "mvzr / pcre2", .fit = .partial, .note = "std has no regex; lookaround/backrefs need pcre2 via zig cc." },
    .{ .lang = .python, .names = &.{ "argparse", "click", "typer" }, .zig_pkg = "zig-clap / manual argv", .fit = .partial, .note = "Record exact CLI help, flag aliases, and exit codes." },
    .{ .lang = .python, .names = &.{ "fastapi", "flask", "starlette", "aiohttp", "django" }, .zig_pkg = "http.zig / std.http.Server", .fit = .partial, .note = "Keep framework-heavy plugins in Python behind front-door." },
    .{ .lang = .python, .names = &.{ "numpy", "scipy", "pandas", "torch", "jax", "numba" }, .zig_pkg = "-", .fit = .none, .note = "Already C/Fortran/CUDA backed; pass buffers across C ABI if batching." },
    .{ .lang = .python, .names = &.{ "beautifulsoup4", "bs4", "lxml" }, .zig_pkg = "-", .fit = .none, .note = "HTML quirk trees are hard to mirror exactly." },
    .{ .lang = .python, .names = &.{"sqlite3"}, .zig_pkg = "sqlite3 C ABI", .fit = .good, .note = "Compile sqlite3 directly in build.zig." },
    .{ .lang = .python, .names = &.{ "hashlib", "hmac", "base64", "binascii", "urllib", "colorsys", "math", "statistics", "csv", "pathlib", "os", "sys", "time", "datetime", "random" }, .zig_pkg = "std", .fit = .good, .note = "Direct Zig stdlib equivalents exist." },

    // Go
    .{ .lang = .go, .names = &.{ "encoding/json", "fmt", "strings", "bytes", "math", "sort", "crypto/sha256", "net/http", "net/url", "os", "path", "path/filepath", "regexp" }, .zig_pkg = "std", .fit = .partial, .note = "Most Go stdlib packages map to Zig std; regexp needs a regex package." },
    .{ .lang = .go, .names = &.{ "github.com/spf13/cobra", "github.com/urfave/cli" }, .zig_pkg = "zig-clap", .fit = .partial, .note = "Check exact subcommand/help formatting." },

    // C
    .{ .lang = .c, .names = &.{ "stdio.h", "stdlib.h", "string.h", "stdint.h", "math.h", "ctype.h", "errno.h" }, .zig_pkg = "std / @cImport", .fit = .good, .note = "Zig translates cleanly and exports identical C ABI symbols." },
    .{ .lang = .c, .names = &.{"pthread.h"}, .zig_pkg = "std.Thread", .fit = .good, .note = "Replace pthreads with std.Thread / std.Io." },
};

pub fn lookup(lang: Lang, pkg_name: []const u8) Mapping {
    for (TABLE) |e| {
        if (e.lang != lang) continue;
        for (e.names) |n| {
            const matched = if (e.prefix)
                std.mem.startsWith(u8, pkg_name, n)
            else
                std.mem.eql(u8, pkg_name, n);
            if (matched) {
                return .{
                    .name = pkg_name,
                    .zig_pkg = e.zig_pkg,
                    .fit = e.fit,
                    .note = e.note,
                };
            }
        }
    }
    return .{
        .name = pkg_name,
        .zig_pkg = "unknown",
        .fit = .unknown,
        .note = "No entry in packages table yet; inspect before porting.",
    };
}

test "packages lookup matches known and unknown deps" {
    const m1 = lookup(.ts, "pathe");
    try std.testing.expectEqual(Fit.good, m1.fit);
    const m2 = lookup(.ts, "node:fs");
    try std.testing.expectEqual(Fit.partial, m2.fit);
    const m3 = lookup(.python, "numpy");
    try std.testing.expectEqual(Fit.none, m3.fit);
    const m4 = lookup(.go, "example.com/custom-internal-lib");
    try std.testing.expectEqual(Fit.unknown, m4.fit);
}
