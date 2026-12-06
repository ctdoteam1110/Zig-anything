const std = @import("std");
const fs_util = @import("fs_util.zig");

pub const SCHEMA = "zig-anything/setup@1";

pub const Agent = enum {
    claude,
    codex,
    cursor,
    gemini,
    opencode,

    pub const all = [_]Agent{ .claude, .codex, .cursor, .gemini, .opencode };

    pub fn label(self: Agent) []const u8 {
        return @tagName(self);
    }

    pub fn fromStr(s: []const u8) ?Agent {
        inline for (@typeInfo(Agent).@"enum".fields) |f| {
            if (std.ascii.eqlIgnoreCase(s, f.name)) return @enumFromInt(f.value);
        }
        return null;
    }

    pub fn configRelPath(self: Agent) []const u8 {
        return switch (self) {
            .claude => ".claude.json",
            .codex => ".codex/config.toml",
            .cursor => ".cursor/mcp.json",
            .gemini => ".gemini/settings.json",
            .opencode => ".config/opencode/opencode.json",
        };
    }
};

pub const SetupOptions = struct {
    agents: []const Agent = &.{},
    remove: bool = false,
    dry_run: bool = false,
    no_backup: bool = false,
};

pub const SetupAction = struct {
    agent: []const u8,
    config_file: []const u8,
    status: []const u8,
};

pub const SetupReport = struct {
    schema: []const u8 = SCHEMA,
    dry_run: bool,
    remove: bool,
    actions: []const SetupAction,
};

pub fn run(arena: std.mem.Allocator, io: std.Io, opts: SetupOptions) !SetupReport {
    var env = try fs_util.createInheritedEnv(arena);
    defer env.deinit();

    const home = env.get("USERPROFILE") orelse env.get("HOME") orelse ".";
    const targets = if (opts.agents.len > 0) opts.agents else &Agent.all;

    var actions: std.ArrayList(SetupAction) = .empty;
    for (targets) |ag| {
        const cfg_p = try fs_util.joinPath(arena, &.{ home, ag.configRelPath() });
        const exists = fs_util.fileExists(io, cfg_p);
        if (!exists and opts.remove) {
            try actions.append(arena, .{ .agent = ag.label(), .config_file = cfg_p, .status = "skipped (not present)" });
            continue;
        }

        if (opts.dry_run) {
            try actions.append(arena, .{
                .agent = ag.label(),
                .config_file = cfg_p,
                .status = if (opts.remove) "would remove zig-anything MCP" else "would register zig-anything MCP",
            });
            continue;
        }

        if (exists and !opts.no_backup) {
            const raw = fs_util.readFileOrNull(arena, io, cfg_p);
            if (raw) |b| {
                const bak = try std.fmt.allocPrint(arena, "{s}.zig-anything.bak", .{cfg_p});
                try fs_util.writeFileAtomic(arena, io, bak, b);
            }
        }

        if (ag == .codex) {
            const prev = fs_util.readFileOrNull(arena, io, cfg_p) orelse "";
            const marker = "[mcp_servers.zig-anything]";
            if (opts.remove) {
                if (std.mem.indexOf(u8, prev, marker)) |idx| {
                    try fs_util.writeFileAtomic(arena, io, cfg_p, prev[0..idx]);
                }
            } else if (std.mem.indexOf(u8, prev, marker) == null) {
                var aw: std.Io.Writer.Allocating = .init(arena);
                try aw.writer.writeAll(prev);
                if (prev.len > 0 and prev[prev.len - 1] != '\n') try aw.writer.writeByte('\n');
                try aw.writer.writeAll("\n[mcp_servers.zig-anything]\ncommand = \"zig-anything\"\nargs = [\"mcp\"]\n");
                try fs_util.writeFileAtomic(arena, io, cfg_p, aw.written());
            }
        } else {
            // JSON MCP config merge
            const prev = fs_util.readFileOrNull(arena, io, cfg_p) orelse "{}";
            var root_obj = blk: {
                if (std.json.parseFromSlice(std.json.Value, arena, prev, .{})) |p| {
                    if (p.value == .object) break :blk p.value.object;
                } else |_| {}
                break :blk std.json.ObjectMap.empty;
            };
            const key = if (ag == .opencode) "mcp" else "mcpServers";
            var srv_obj = if (root_obj.get(key)) |v|
                (if (v == .object) v.object else std.json.ObjectMap.empty)
            else
                std.json.ObjectMap.empty;

            if (opts.remove) {
                _ = srv_obj.orderedRemove("zig-anything");
            } else {
                var entry = std.json.ObjectMap.empty;
                try entry.put(arena, "command", .{ .string = "zig-anything" });
                var args_arr = std.json.Array.init(arena);
                try args_arr.append(.{ .string = "mcp" });
                try entry.put(arena, "args", .{ .array = args_arr });
                try srv_obj.put(arena, "zig-anything", .{ .object = entry });
            }
            try root_obj.put(arena, key, .{ .object = srv_obj });

            var aw: std.Io.Writer.Allocating = .init(arena);
            try std.json.Stringify.value(std.json.Value{ .object = root_obj }, .{ .whitespace = .indent_2 }, &aw.writer);
            try aw.writer.writeByte('\n');
            try fs_util.writeFileAtomic(arena, io, cfg_p, aw.written());
        }

        try actions.append(arena, .{
            .agent = ag.label(),
            .config_file = cfg_p,
            .status = if (opts.remove) "removed" else "configured",
        });
    }

    return .{
        .dry_run = opts.dry_run,
        .remove = opts.remove,
        .actions = try actions.toOwnedSlice(arena),
    };
}
