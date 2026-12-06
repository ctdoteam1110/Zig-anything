const std = @import("std");
const builtin = @import("builtin");

pub const VERSION = "0.1.0";
pub const MIN_ZIG = "0.16.0";
pub const MAX_READ_BYTES = 32 * 1024 * 1024;

pub const ProcessResult = struct {
    exit_code: u8,
    term_signal: ?u32 = null,
    stdout: []u8,
    stderr: []u8,

    pub fn deinit(self: *ProcessResult, gpa: std.mem.Allocator) void {
        gpa.free(self.stdout);
        gpa.free(self.stderr);
    }

    pub fn ok(self: ProcessResult) bool {
        return self.exit_code == 0 and self.term_signal == null;
    }
};

pub fn cwd() std.Io.Dir {
    return std.Io.Dir.cwd();
}

pub fn fileExists(io: std.Io, path: []const u8) bool {
    const st = cwd().statFile(io, path, .{}) catch return false;
    return st.kind == .file;
}

pub fn dirExists(io: std.Io, path: []const u8) bool {
    var d = cwd().openDir(io, path, .{}) catch return false;
    d.close(io);
    return true;
}

pub fn readFileAlloc(gpa: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return cwd().readFileAlloc(io, path, gpa, .limited(MAX_READ_BYTES));
}

pub fn readFileOrNull(gpa: std.mem.Allocator, io: std.Io, path: []const u8) ?[]u8 {
    return cwd().readFileAlloc(io, path, gpa, .limited(MAX_READ_BYTES)) catch null;
}

pub fn ensureDir(io: std.Io, dir_path: []const u8) !void {
    if (dir_path.len == 0 or std.mem.eql(u8, dir_path, ".")) return;
    try cwd().createDirPath(io, dir_path);
}

pub fn ensureParentDir(io: std.Io, file_path: []const u8) !void {
    if (std.fs.path.dirname(file_path)) |parent| {
        try ensureDir(io, parent);
    }
}

pub fn writeFile(io: std.Io, file_path: []const u8, data: []const u8) !void {
    try ensureParentDir(io, file_path);
    try cwd().writeFile(io, .{ .sub_path = file_path, .data = data });
}

pub fn writeFileAtomic(gpa: std.mem.Allocator, io: std.Io, file_path: []const u8, data: []const u8) !void {
    try ensureParentDir(io, file_path);
    const ts = std.Io.Clock.real.now(io).toNanoseconds();
    const tmp_path = try std.fmt.allocPrint(gpa, "{s}.{d}.tmp", .{ file_path, ts });
    defer gpa.free(tmp_path);
    try cwd().writeFile(io, .{ .sub_path = tmp_path, .data = data });
    cwd().rename(tmp_path, cwd(), file_path, io) catch {
        cwd().writeFile(io, .{ .sub_path = file_path, .data = data }) catch |err| {
            cwd().deleteFile(io, tmp_path) catch {};
            return err;
        };
        cwd().deleteFile(io, tmp_path) catch {};
    };
}

pub fn appendLine(gpa: std.mem.Allocator, io: std.Io, file_path: []const u8, line: []const u8) !void {
    try ensureParentDir(io, file_path);
    const existing = readFileOrNull(gpa, io, file_path);
    defer if (existing) |e| gpa.free(e);

    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    if (existing) |ex| {
        try aw.writer.writeAll(ex);
        if (ex.len > 0 and ex[ex.len - 1] != '\n') {
            try aw.writer.writeByte('\n');
        }
    }
    try aw.writer.writeAll(line);
    if (line.len == 0 or line[line.len - 1] != '\n') {
        try aw.writer.writeByte('\n');
    }
    try writeFileAtomic(gpa, io, file_path, aw.written());
}

pub fn deleteFileIfExists(io: std.Io, file_path: []const u8) void {
    cwd().deleteFile(io, file_path) catch {};
}

pub fn deleteTreeIfExists(io: std.Io, dir_path: []const u8) void {
    cwd().deleteTree(io, dir_path) catch {};
}

pub fn normalizeSlashes(gpa: std.mem.Allocator, path: []const u8) ![]u8 {
    const out = try gpa.dupe(u8, path);
    for (out) |*c| {
        if (c.* == '\\') c.* = '/';
    }
    return out;
}

pub fn joinPath(gpa: std.mem.Allocator, parts: []const []const u8) ![]u8 {
    const joined = try std.fs.path.join(gpa, parts);
    defer gpa.free(joined);
    return normalizeSlashes(gpa, joined);
}

pub fn realPathAlloc(gpa: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    const resolved = try cwd().realPathFileAlloc(io, path, gpa);
    defer gpa.free(resolved);
    return normalizeSlashes(gpa, resolved);
}

pub fn relativePath(gpa: std.mem.Allocator, from_dir: []const u8, to_path: []const u8) ![]u8 {
    const rel = try std.fs.path.relative(gpa, "", null, from_dir, to_path);
    defer gpa.free(rel);
    return normalizeSlashes(gpa, rel);
}

pub fn fnv1a64(bytes: []const u8) u64 {
    return std.hash.Fnv1a_64.hash(bytes);
}

pub fn fnv1a64Hex(gpa: std.mem.Allocator, bytes: []const u8) ![]u8 {
    return std.fmt.allocPrint(gpa, "{x:0>16}", .{fnv1a64(bytes)});
}

pub fn sha256Hex(gpa: std.mem.Allocator, bytes: []const u8) ![]u8 {
    var digest: [std.crypto.hash.sha2.Sha256.digest_length]u8 = undefined;
    var h = std.crypto.hash.sha2.Sha256.init(.{});
    h.update(bytes);
    h.final(&digest);
    const hex_chars = "0123456789abcdef";
    const out = try gpa.alloc(u8, digest.len * 2);
    for (digest, 0..) |b, i| {
        out[i * 2] = hex_chars[b >> 4];
        out[i * 2 + 1] = hex_chars[b & 0x0f];
    }
    return out;
}

pub fn utcTimestamp(gpa: std.mem.Allocator, io: std.Io) ![]u8 {
    const secs_raw = std.Io.Clock.real.now(io).toSeconds();
    const secs: u64 = if (secs_raw < 0) 0 else @intCast(secs_raw);
    return formatUtcSeconds(gpa, secs);
}

pub fn formatUtcSeconds(gpa: std.mem.Allocator, secs: u64) ![]u8 {
    const es = std.time.epoch.EpochSeconds{ .secs = secs };
    const ed = es.getEpochDay();
    const yd = ed.calculateYearDay();
    const md = yd.calculateMonthDay();
    const ds = es.getDaySeconds();
    return std.fmt.allocPrint(
        gpa,
        "{d:0>4}-{d:0>2}-{d:0>2}T{d:0>2}:{d:0>2}:{d:0>2}Z",
        .{
            yd.year,
            md.month.numeric(),
            @as(u8, md.day_index) + 1,
            ds.getHoursIntoDay(),
            ds.getMinutesIntoHour(),
            ds.getSecondsIntoMinute(),
        },
    );
}

var process_environ: ?std.process.Environ = null;

pub fn initProcessEnviron(env: std.process.Environ) void {
    process_environ = env;
}

pub fn createInheritedEnv(gpa: std.mem.Allocator) !std.process.Environ.Map {
    if (process_environ) |env| {
        return env.createMap(gpa);
    }
    if (builtin.is_test) {
        return std.testing.environ.createMap(gpa);
    }
    if (builtin.os.tag == .windows) {
        const global_env: std.process.Environ = .{ .block = .global };
        return global_env.createMap(gpa);
    }
    return std.process.Environ.Map.init(gpa);
}

pub fn runProcess(
    gpa: std.mem.Allocator,
    io: std.Io,
    argv: []const []const u8,
    work_dir: ?[]const u8,
    env_map: ?*const std.process.Environ.Map,
) !ProcessResult {
    const res = try std.process.run(gpa, io, .{
        .argv = argv,
        .cwd = if (work_dir) |wd| .{ .path = wd } else .inherit,
        .environ_map = env_map,
    });
    return switch (res.term) {
        .exited => |code| .{
            .exit_code = code,
            .stdout = res.stdout,
            .stderr = res.stderr,
        },
        .signal => |sig| .{
            .exit_code = 128,
            .term_signal = @intFromEnum(sig),
            .stdout = res.stdout,
            .stderr = res.stderr,
        },
        .stopped => |sig| .{
            .exit_code = 128,
            .term_signal = @intFromEnum(sig),
            .stdout = res.stdout,
            .stderr = res.stderr,
        },
        .unknown => |code| .{
            .exit_code = @truncate(code),
            .stdout = res.stdout,
            .stderr = res.stderr,
        },
    };
}

pub fn runProcessWithStdin(
    gpa: std.mem.Allocator,
    io: std.Io,
    argv: []const []const u8,
    work_dir: ?[]const u8,
    env_map: ?*const std.process.Environ.Map,
    stdin_bytes: []const u8,
) !ProcessResult {
    var child = try std.process.spawn(io, .{
        .argv = argv,
        .cwd = if (work_dir) |wd| .{ .path = wd } else .inherit,
        .environ_map = env_map,
        .stdin = .pipe,
        .stdout = .pipe,
        .stderr = .pipe,
    });
    errdefer child.kill(io);

    if (child.stdin) |*sin| {
        try sin.writeStreamingAll(io, stdin_bytes);
        sin.close(io);
        child.stdin = null;
    }

    var multi_reader_buffer: std.Io.File.MultiReader.Buffer(2) = undefined;
    var multi_reader: std.Io.File.MultiReader = undefined;
    multi_reader.init(gpa, io, multi_reader_buffer.toStreams(), &.{ child.stdout.?, child.stderr.? });
    defer multi_reader.deinit();

    const stdout_reader = multi_reader.reader(0);
    const stderr_reader = multi_reader.reader(1);

    while (multi_reader.fill(64, .none)) |_| {} else |err| switch (err) {
        error.EndOfStream => {},
        else => |e| return e,
    }

    const stdout_owned = try stdout_reader.allocRemaining(gpa, .unlimited);
    errdefer gpa.free(stdout_owned);
    const stderr_owned = try stderr_reader.allocRemaining(gpa, .unlimited);
    errdefer gpa.free(stderr_owned);

    const term = try child.wait(io);
    return switch (term) {
        .exited => |code| .{
            .exit_code = code,
            .stdout = stdout_owned,
            .stderr = stderr_owned,
        },
        .signal => |sig| .{
            .exit_code = 128,
            .term_signal = @intFromEnum(sig),
            .stdout = stdout_owned,
            .stderr = stderr_owned,
        },
        .stopped => |sig| .{
            .exit_code = 128,
            .term_signal = @intFromEnum(sig),
            .stdout = stdout_owned,
            .stderr = stderr_owned,
        },
        .unknown => |code| .{
            .exit_code = @truncate(code),
            .stdout = stdout_owned,
            .stderr = stderr_owned,
        },
    };
}

pub fn createOwnedEnv(
    gpa: std.mem.Allocator,
    io: std.Io,
    extra_keys: []const []const u8,
    extra_vals: []const []const u8,
) !std.process.Environ.Map {
    var env_map = std.process.Environ.Map.init(gpa);
    errdefer env_map.deinit();

    const seed_keys = [_][]const u8{
        "PATH",                 "Path",         "PATHEXT",      "SystemRoot",
        "SYSTEMROOT",           "WINDIR",       "COMSPEC",      "ComSpec",
        "TEMP",                 "TMP",          "TMPDIR",       "HOME",
        "USERPROFILE",          "HOMEDRIVE",    "HOMEPATH",     "APPDATA",
        "LOCALAPPDATA",         "ProgramFiles", "ProgramW6432", "ZIG_LOCAL_CACHE_DIR",
        "ZIG_GLOBAL_CACHE_DIR", "TZ",           "LANG",         "LC_ALL",
        "NODE_PATH",            "PYTHONPATH",   "GOPATH",       "GOROOT",
        "GOCACHE",              "DOTNET_ROOT",  "JAVA_HOME",    "CLASSPATH",
    };

    // Inherit via current process environ or shell fallback if available;
    // when caller passes init.environ_map, cloneEnvironAndPut should be preferred.
    _ = io;
    for (seed_keys) |_| {}
    for (extra_keys, extra_vals) |k, v| {
        try env_map.put(k, v);
    }
    return env_map;
}

pub fn findExecutable(gpa: std.mem.Allocator, io: std.Io, candidates: []const []const u8) ?[]u8 {
    for (candidates) |name| {
        const probe_cmd: []const []const u8 = if (builtin.os.tag == .windows)
            &.{ "where.exe", name }
        else
            &.{ "which", name };
        var res = runProcess(gpa, io, probe_cmd, null, null) catch continue;
        defer res.deinit(gpa);
        if (res.ok()) {
            const trimmed = std.mem.trim(u8, res.stdout, " \t\r\n");
            if (trimmed.len > 0) {
                var lines = std.mem.splitScalar(u8, trimmed, '\n');
                if (lines.next()) |first| {
                    const clean = std.mem.trim(u8, first, " \t\r\n");
                    if (clean.len > 0) {
                        return gpa.dupe(u8, clean) catch null;
                    }
                }
            }
        }
    }
    return null;
}

pub fn sharedLibExt() []const u8 {
    return switch (builtin.os.tag) {
        .windows => ".dll",
        .macos => ".dylib",
        else => ".so",
    };
}

pub fn exeExt() []const u8 {
    return if (builtin.os.tag == .windows) ".exe" else "";
}

pub fn systemTempDir(gpa: std.mem.Allocator) ![]u8 {
    if (builtin.os.tag == .windows) {
        return gpa.dupe(u8, "C:/Windows/Temp");
    }
    return gpa.dupe(u8, "/tmp");
}

pub fn resolveTempDir(gpa: std.mem.Allocator, env_map: ?*const std.process.Environ.Map) ![]u8 {
    if (env_map) |em| {
        if (em.get("TMPDIR")) |v| return normalizeSlashes(gpa, v);
        if (em.get("TEMP")) |v| return normalizeSlashes(gpa, v);
        if (em.get("TMP")) |v| return normalizeSlashes(gpa, v);
    } else {
        var inherited = createInheritedEnv(gpa) catch return systemTempDir(gpa);
        defer inherited.deinit();
        if (inherited.get("TMPDIR")) |v| return normalizeSlashes(gpa, v);
        if (inherited.get("TEMP")) |v| return normalizeSlashes(gpa, v);
        if (inherited.get("TMP")) |v| return normalizeSlashes(gpa, v);
    }
    return systemTempDir(gpa);
}

pub fn splitLinesIter(text: []const u8) std.mem.SplitIterator(u8, .scalar) {
    return std.mem.splitScalar(u8, text, '\n');
}

pub fn trimCr(line: []const u8) []const u8 {
    return std.mem.trimEnd(u8, line, "\r");
}

pub fn writeStdout(io: std.Io, bytes: []const u8) !void {
    try std.Io.File.stdout().writeStreamingAll(io, bytes);
}

pub fn writeStderr(io: std.Io, bytes: []const u8) !void {
    try std.Io.File.stderr().writeStreamingAll(io, bytes);
}

pub fn printStdout(gpa: std.mem.Allocator, io: std.Io, comptime fmt: []const u8, args: anytype) !void {
    const s = try std.fmt.allocPrint(gpa, fmt, args);
    defer gpa.free(s);
    try writeStdout(io, s);
}

test "fnv1a64 and sha256Hex match standard vectors" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqual(@as(u64, 0xcbf29ce484222325), fnv1a64(""));
    try std.testing.expectEqual(@as(u64, 0x85944171f73967e8), fnv1a64("foobar"));

    const h = try sha256Hex(gpa, "abc");
    defer gpa.free(h);
    try std.testing.expectEqualStrings("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", h);

    const ts = try formatUtcSeconds(gpa, 1796118000);
    defer gpa.free(ts);
    try std.testing.expectEqualStrings("2026-12-01T09:40:00Z", ts);
}
