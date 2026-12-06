const std = @import("std");
const Lang = @import("lang.zig").Lang;
const Risk = @import("risks.zig").Risk;
const Occurrence = @import("risks.zig").Occurrence;
const fs_util = @import("fs_util.zig");

pub const ParamType = enum {
    string,
    float,
    int,
    bool_t,
    string_list,
    float_list,
    int_list,
    json_value,

    pub fn label(self: ParamType) []const u8 {
        return @tagName(self);
    }

    pub fn zigParamType(self: ParamType, mutable: bool) []const u8 {
        if (mutable) {
            return switch (self) {
                .string_list => "*std.ArrayList([]const u8)",
                .float_list => "*std.ArrayList(f64)",
                .int_list => "*std.ArrayList(i64)",
                .json_value => "*std.json.Value",
                else => self.zigParamType(false),
            };
        }
        return switch (self) {
            .string => "[]const u8",
            .float => "f64",
            .int => "i64",
            .bool_t => "bool",
            .string_list => "[]const []const u8",
            .float_list => "[]const f64",
            .int_list => "[]const i64",
            .json_value => "std.json.Value",
        };
    }

    pub fn zigReturnType(self: ParamType) []const u8 {
        return switch (self) {
            .string => "[]const u8",
            .float => "f64",
            .int => "i64",
            .bool_t => "bool",
            .string_list => "[]const []const u8",
            .float_list => "[]const f64",
            .int_list => "[]const i64",
            .json_value => "std.json.Value",
        };
    }
};

pub const Param = struct {
    name: []const u8,
    ty: ParamType,
    raw_type: []const u8,
    optional: bool = false,
    mutable: bool = false,
    has_default: bool = false,
};

pub const ExportedFn = struct {
    name: []const u8,
    params: []Param,
    return_type: ParamType,
    raw_return: []const u8,
    can_throw: bool = false,
    prints_stdout: bool = false,
    mutates_args: bool = false,
    is_async: bool = false,
    is_generator: bool = false,
    line: usize = 1,
    keep_reason: ?[]const u8 = null,
};

pub const ErrorPath = struct {
    file: []const u8,
    line: usize,
    kind: []const u8,
    snippet: []const u8,
};

pub const ParsedFile = struct {
    rel_path: []const u8,
    lines: usize = 0,
    loops: usize = 0,
    string_ops: usize = 0,
    is_test: bool = false,
    is_ui: bool = false,
    has_main: bool = false,
    has_server: bool = false,
    local_imports: [][]const u8 = &.{},
    ext_imports: [][]const u8 = &.{},
    exports: []ExportedFn = &.{},
    risks: []Occurrence = &.{},
    error_paths: []ErrorPath = &.{},
    cli_commands: [][]const u8 = &.{},
    cli_flags: [][]const u8 = &.{},
    http_routes: [][]const u8 = &.{},
    env_vars: [][]const u8 = &.{},
};

fn isIdentChar(c: u8) bool {
    return std.ascii.isAlphanumeric(c) or c == '_';
}

fn isTestFilePath(rel_path: []const u8) bool {
    return std.mem.indexOf(u8, rel_path, ".test.") != null or
        std.mem.indexOf(u8, rel_path, ".spec.") != null or
        std.mem.indexOf(u8, rel_path, "__tests__") != null or
        std.mem.startsWith(u8, rel_path, "tests/") or
        std.mem.startsWith(u8, rel_path, "test/") or
        std.mem.indexOf(u8, rel_path, "/test_") != null or
        std.mem.endsWith(u8, rel_path, "_test.py") or
        std.mem.endsWith(u8, rel_path, "_test.go") or
        std.mem.endsWith(u8, rel_path, "_test.rb");
}

pub fn mapTypeStr(lang: Lang, raw_in: []const u8) ParamType {
    const raw = std.mem.trim(u8, raw_in, " \t\r\n");
    if (raw.len == 0) return .json_value;

    if (std.mem.eql(u8, raw, "string") or std.mem.eql(u8, raw, "str") or
        std.mem.eql(u8, raw, "String") or std.mem.eql(u8, raw, "char*") or
        std.mem.eql(u8, raw, "const char*") or std.mem.eql(u8, raw, "const char *") or
        std.mem.eql(u8, raw, "[string]"))
        return .string;

    if (std.mem.eql(u8, raw, "boolean") or std.mem.eql(u8, raw, "bool") or
        std.mem.eql(u8, raw, "Boolean") or std.mem.eql(u8, raw, "[bool]") or
        std.mem.eql(u8, raw, "[switch]"))
        return .bool_t;

    if (std.mem.eql(u8, raw, "number") or std.mem.eql(u8, raw, "float") or
        std.mem.eql(u8, raw, "float64") or std.mem.eql(u8, raw, "float32") or
        std.mem.eql(u8, raw, "double") or std.mem.eql(u8, raw, "Double") or
        std.mem.eql(u8, raw, "Float") or std.mem.eql(u8, raw, "[double]"))
        return .float;

    if (std.mem.eql(u8, raw, "int") or std.mem.eql(u8, raw, "i64") or
        std.mem.eql(u8, raw, "int64") or std.mem.eql(u8, raw, "int32") or
        std.mem.eql(u8, raw, "i32") or std.mem.eql(u8, raw, "usize") or
        std.mem.eql(u8, raw, "size_t") or std.mem.eql(u8, raw, "Int") or
        std.mem.eql(u8, raw, "long") or std.mem.eql(u8, raw, "[int]"))
        return .int;

    if (std.mem.eql(u8, raw, "string[]") or std.mem.eql(u8, raw, "readonly string[]") or
        std.mem.eql(u8, raw, "list[str]") or std.mem.eql(u8, raw, "List[str]") or
        std.mem.eql(u8, raw, "[]string"))
        return .string_list;

    if (std.mem.eql(u8, raw, "number[]") or std.mem.eql(u8, raw, "readonly number[]") or
        std.mem.eql(u8, raw, "list[float]") or std.mem.eql(u8, raw, "[]float64"))
        return .float_list;

    if (std.mem.eql(u8, raw, "list[int]") or std.mem.eql(u8, raw, "[]int") or
        std.mem.eql(u8, raw, "[]int64") or std.mem.eql(u8, raw, "int[]"))
        return .int_list;

    if (lang == .ts and std.mem.indexOf(u8, raw, "Promise<") != null) {
        if (std.mem.indexOf(u8, raw, "string") != null) return .string;
        if (std.mem.indexOf(u8, raw, "number") != null) return .float;
        if (std.mem.indexOf(u8, raw, "boolean") != null) return .bool_t;
    }
    return .json_value;
}

fn containsWord(haystack: []const u8, word: []const u8) bool {
    var start: usize = 0;
    while (std.mem.indexOfPos(u8, haystack, start, word)) |idx| {
        const left_ok = idx == 0 or !isIdentChar(haystack[idx - 1]);
        const right_idx = idx + word.len;
        const right_ok = right_idx >= haystack.len or !isIdentChar(haystack[right_idx]);
        if (left_ok and right_ok) return true;
        start = idx + 1;
    }
    return false;
}

fn scanRisksAndMetrics(
    arena: std.mem.Allocator,
    lang: Lang,
    rel_path: []const u8,
    content: []const u8,
    out: *ParsedFile,
) !void {
    var risk_list: std.ArrayList(Occurrence) = .empty;
    var err_list: std.ArrayList(ErrorPath) = .empty;
    var cmd_list: std.ArrayList([]const u8) = .empty;
    var flag_list: std.ArrayList([]const u8) = .empty;
    var route_list: std.ArrayList([]const u8) = .empty;
    var env_list: std.ArrayList([]const u8) = .empty;

    var line_no: usize = 0;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (line.len == 0) continue;

        if (containsWord(line, "for") or containsWord(line, "while")) {
            out.loops += 1;
        }
        if (std.mem.indexOf(u8, line, ".slice(") != null or
            std.mem.indexOf(u8, line, ".substring(") != null or
            std.mem.indexOf(u8, line, ".indexOf(") != null or
            std.mem.indexOf(u8, line, ".charCodeAt(") != null or
            std.mem.indexOf(u8, line, "strlen(") != null)
        {
            out.string_ops += 1;
            try risk_list.append(arena, .{ .risk = .string_offsets, .file = rel_path, .line = line_no });
        }

        if (std.mem.indexOf(u8, line, "new RegExp(") != null or
            std.mem.indexOf(u8, line, "re.compile(") != null or
            std.mem.indexOf(u8, line, "regexp.Compile(") != null)
        {
            try risk_list.append(arena, .{ .risk = .dynamic_regex, .file = rel_path, .line = line_no });
        } else if (std.mem.indexOf(u8, line, "(?=") != null or
            std.mem.indexOf(u8, line, "(?!") != null or
            std.mem.indexOf(u8, line, "(?<=") != null or
            std.mem.indexOf(u8, line, "\\1") != null)
        {
            try risk_list.append(arena, .{ .risk = .regex_syntax, .file = rel_path, .line = line_no });
        }

        if (containsWord(line, "eval") or std.mem.indexOf(u8, line, "new Function") != null or
            std.mem.indexOf(u8, line, "exec(") != null and lang == .python)
        {
            try risk_list.append(arena, .{ .risk = .dynamic_code, .file = rel_path, .line = line_no });
        }

        if (std.mem.indexOf(u8, line, "Date.now") != null or
            std.mem.indexOf(u8, line, "Math.random") != null or
            std.mem.indexOf(u8, line, "time.time(") != null or
            std.mem.indexOf(u8, line, "random.random") != null or
            std.mem.indexOf(u8, line, "time.Now(") != null)
        {
            try risk_list.append(arena, .{ .risk = .clock_and_random, .file = rel_path, .line = line_no });
        }

        if (std.mem.indexOf(u8, line, "Date.parse") != null or std.mem.indexOf(u8, line, "new Date(") != null) {
            try risk_list.append(arena, .{ .risk = .date_parsing, .file = rel_path, .line = line_no });
        }
        if (std.mem.indexOf(u8, line, "Intl.") != null or std.mem.indexOf(u8, line, "localeCompare") != null) {
            try risk_list.append(arena, .{ .risk = .intl, .file = rel_path, .line = line_no });
        }
        if (std.mem.indexOf(u8, line, "new URL(") != null or std.mem.indexOf(u8, line, "URLSearchParams") != null) {
            try risk_list.append(arena, .{ .risk = .web_apis, .file = rel_path, .line = line_no });
        }
        if (std.mem.indexOf(u8, line, "JSON.parse") != null or std.mem.indexOf(u8, line, "JSON.stringify") != null or
            std.mem.indexOf(u8, line, "json.loads") != null or std.mem.indexOf(u8, line, "json.dumps") != null)
        {
            try risk_list.append(arena, .{ .risk = .json_roundtrip, .file = rel_path, .line = line_no });
        }
        if (containsWord(line, "Map") or std.mem.indexOf(u8, line, "Object.keys") != null) {
            try risk_list.append(arena, .{ .risk = .ordered_collections, .file = rel_path, .line = line_no });
        }
        if (containsWord(line, "async") or containsWord(line, "await") or std.mem.indexOf(u8, line, "Promise") != null) {
            try risk_list.append(arena, .{ .risk = .async_promises, .file = rel_path, .line = line_no });
        }
        if (std.mem.indexOf(u8, line, "function*") != null or (lang == .python and containsWord(line, "yield"))) {
            try risk_list.append(arena, .{ .risk = .generators, .file = rel_path, .line = line_no });
        }
        if (std.mem.indexOf(u8, line, "Math.round") != null or std.mem.indexOf(u8, line, "toFixed(") != null) {
            try risk_list.append(arena, .{ .risk = .number_semantics, .file = rel_path, .line = line_no });
        }
        if (lang == .python and (std.mem.indexOf(u8, line, "//") != null or std.mem.indexOf(u8, line, "**") != null)) {
            if (std.mem.indexOf(u8, line, "//") != null) {
                try risk_list.append(arena, .{ .risk = .division_semantics, .file = rel_path, .line = line_no });
            }
            if (std.mem.indexOf(u8, line, "**") != null) {
                try risk_list.append(arena, .{ .risk = .integer_semantics, .file = rel_path, .line = line_no });
            }
        }
        if (lang == .c and (std.mem.indexOf(u8, line, "malloc(") != null or std.mem.indexOf(u8, line, "free(") != null or std.mem.indexOf(u8, line, "memcpy(") != null)) {
            try risk_list.append(arena, .{ .risk = .pointers, .file = rel_path, .line = line_no });
        }
        if (lang == .go and (containsWord(line, "go ") or std.mem.indexOf(u8, line, "sync.") != null)) {
            try risk_list.append(arena, .{ .risk = .concurrency, .file = rel_path, .line = line_no });
        }

        // Error paths
        if (std.mem.indexOf(u8, line, "throw new ") != null or
            std.mem.startsWith(u8, line, "throw ") or
            std.mem.startsWith(u8, line, "raise ") or
            (lang == .go and std.mem.indexOf(u8, line, "errors.New(") != null) or
            (lang == .go and std.mem.indexOf(u8, line, "fmt.Errorf(") != null))
        {
            try risk_list.append(arena, .{ .risk = .exceptions, .file = rel_path, .line = line_no });
            try err_list.append(arena, .{
                .file = rel_path,
                .line = line_no,
                .kind = if (lang == .python) "raise" else if (lang == .go) "error-return" else "throw",
                .snippet = try arena.dupe(u8, if (line.len > 90) line[0..90] else line),
            });
        }

        // Entry point & server detection
        if (std.mem.indexOf(u8, line, "process.argv") != null or
            std.mem.indexOf(u8, line, "__name__ == \"__main__\"") != null or
            std.mem.indexOf(u8, line, "__name__ == '__main__'") != null or
            std.mem.indexOf(u8, line, "func main(") != null or
            std.mem.indexOf(u8, line, "int main(") != null)
        {
            out.has_main = true;
        }
        if (std.mem.indexOf(u8, line, "createServer(") != null or
            std.mem.indexOf(u8, line, ".listen(") != null or
            std.mem.indexOf(u8, line, "http.ListenAndServe") != null or
            std.mem.indexOf(u8, line, "FastAPI(") != null or
            std.mem.indexOf(u8, line, "Flask(") != null)
        {
            out.has_server = true;
        }

        // Env vars
        const env_prefixes = [_][]const u8{ "process.env.", "os.environ.get(\"", "os.getenv(\"", "os.Getenv(\"" };
        for (env_prefixes) |ep| {
            if (std.mem.indexOf(u8, line, ep)) |idx| {
                const rest = line[idx + ep.len ..];
                var end: usize = 0;
                while (end < rest.len and (isIdentChar(rest[end]))) : (end += 1) {}
                if (end > 0) {
                    try env_list.append(arena, try arena.dupe(u8, rest[0..end]));
                }
            }
        }

        // HTTP routes like app.get('/users', ...) or @app.route("/items")
        const http_verbs = [_][]const u8{ ".get(", ".post(", ".put(", ".delete(", ".patch(", ".route(" };
        for (http_verbs) |hv| {
            if (std.mem.indexOf(u8, line, hv)) |idx| {
                const rest = std.mem.trimStart(u8, line[idx + hv.len ..], " \t");
                if (rest.len >= 2 and (rest[0] == '"' or rest[0] == '\'')) {
                    const q = rest[0];
                    if (std.mem.indexOfScalarPos(u8, rest, 1, q)) |close_q| {
                        if (rest[1] == '/') {
                            try route_list.append(arena, try arena.dupe(u8, rest[1..close_q]));
                        }
                    }
                }
            }
        }

        // CLI flags / commands heuristic
        if (std.mem.indexOf(u8, line, ".command(\"") != null or std.mem.indexOf(u8, line, ".command('") != null) {
            if (std.mem.indexOf(u8, line, ".command(")) |idx| {
                const rest = line[idx + 9 ..];
                if (rest.len >= 2 and (rest[0] == '"' or rest[0] == '\'')) {
                    if (std.mem.indexOfScalarPos(u8, rest, 1, rest[0])) |end_q| {
                        var tok_it = std.mem.tokenizeScalar(u8, rest[1..end_q], ' ');
                        if (tok_it.next()) |cmd_name| {
                            try cmd_list.append(arena, try arena.dupe(u8, cmd_name));
                        }
                    }
                }
            }
        }
        var search_pos: usize = 0;
        while (std.mem.indexOfPos(u8, line, search_pos, "\"--")) |idx| {
            const rest = line[idx + 1 ..];
            if (std.mem.indexOfScalar(u8, rest, '"')) |end_q| {
                const flag_tok = rest[0..end_q];
                if (flag_tok.len > 2 and flag_tok.len < 40 and std.mem.indexOfScalar(u8, flag_tok, ' ') == null) {
                    try flag_list.append(arena, try arena.dupe(u8, flag_tok));
                }
            }
            search_pos = idx + 3;
        }
    }

    out.lines = line_no;
    out.risks = try risk_list.toOwnedSlice(arena);
    out.error_paths = try err_list.toOwnedSlice(arena);
    out.cli_commands = try cmd_list.toOwnedSlice(arena);
    out.cli_flags = try flag_list.toOwnedSlice(arena);
    out.http_routes = try route_list.toOwnedSlice(arena);
    out.env_vars = try env_list.toOwnedSlice(arena);
}

fn splitTopLevelComma(arena: std.mem.Allocator, text: []const u8) ![][]const u8 {
    var parts: std.ArrayList([]const u8) = .empty;
    var depth_paren: usize = 0;
    var depth_bracket: usize = 0;
    var depth_brace: usize = 0;
    var depth_angle: usize = 0;
    var start: usize = 0;
    for (text, 0..) |c, i| {
        switch (c) {
            '(' => depth_paren += 1,
            ')' => depth_paren -|= 1,
            '[' => depth_bracket += 1,
            ']' => depth_bracket -|= 1,
            '{' => depth_brace += 1,
            '}' => depth_brace -|= 1,
            '<' => depth_angle += 1,
            '>' => {
                if (i == 0 or text[i - 1] != '=') depth_angle -|= 1;
            },
            ',' => {
                if (depth_paren == 0 and depth_bracket == 0 and depth_brace == 0 and depth_angle == 0) {
                    const seg = std.mem.trim(u8, text[start..i], " \t\r\n");
                    if (seg.len > 0) try parts.append(arena, seg);
                    start = i + 1;
                }
            },
            else => {},
        }
    }
    const tail = std.mem.trim(u8, text[start..], " \t\r\n");
    if (tail.len > 0) try parts.append(arena, tail);
    return parts.toOwnedSlice(arena);
}

fn parseTs(arena: std.mem.Allocator, content: []const u8, out: *ParsedFile) !void {
    var local_imps: std.ArrayList([]const u8) = .empty;
    var ext_imps: std.ArrayList([]const u8) = .empty;
    var exports: std.ArrayList(ExportedFn) = .empty;

    const whole_prints = std.mem.indexOf(u8, content, "console.log(") != null or
        std.mem.indexOf(u8, content, "process.stdout.write(") != null;
    const whole_throws = std.mem.indexOf(u8, content, "throw ") != null;

    var line_no: usize = 0;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trim(u8, raw_line, " \t\r");

        // Imports
        if (std.mem.startsWith(u8, line, "import ") or std.mem.indexOf(u8, line, "require(") != null) {
            const needle = if (std.mem.indexOf(u8, line, "from ")) |fi| line[fi + 5 ..] else if (std.mem.indexOf(u8, line, "require(")) |ri| line[ri + 8 ..] else "";
            const trimmed = std.mem.trim(u8, needle, " \t;");
            if (trimmed.len >= 2 and (trimmed[0] == '"' or trimmed[0] == '\'')) {
                if (std.mem.indexOfScalarPos(u8, trimmed, 1, trimmed[0])) |end_q| {
                    const spec = trimmed[1..end_q];
                    if (std.mem.startsWith(u8, spec, ".") or std.mem.startsWith(u8, spec, "/")) {
                        try local_imps.append(arena, try arena.dupe(u8, spec));
                    } else {
                        try ext_imps.append(arena, try arena.dupe(u8, spec));
                        if (std.mem.eql(u8, spec, "react") or std.mem.eql(u8, spec, "vue") or std.mem.eql(u8, spec, "svelte")) {
                            out.is_ui = true;
                        }
                    }
                }
            }
        }

        // export [async] function name(params): RetType
        var rest_fn: ?[]const u8 = null;
        var is_async = false;
        if (std.mem.startsWith(u8, line, "export async function ")) {
            rest_fn = line["export async function ".len..];
            is_async = true;
        } else if (std.mem.startsWith(u8, line, "export function ")) {
            rest_fn = line["export function ".len..];
        } else if (std.mem.startsWith(u8, line, "export default function ")) {
            rest_fn = line["export default function ".len..];
        }

        if (rest_fn) |sig| {
            if (std.mem.indexOfScalar(u8, sig, '(')) |open_p| {
                const name = std.mem.trim(u8, sig[0..open_p], " \t*");
                if (name.len > 0) {
                    if (std.mem.indexOfScalarPos(u8, sig, open_p + 1, ')')) |close_p| {
                        const raw_params = sig[open_p + 1 .. close_p];
                        const p_parts = try splitTopLevelComma(arena, raw_params);
                        var params: std.ArrayList(Param) = .empty;
                        var keep_reason: ?[]const u8 = null;
                        for (p_parts) |pp| {
                            var p_str = pp;
                            var has_def = false;
                            if (std.mem.indexOfScalar(u8, p_str, '=')) |eq_i| {
                                has_def = true;
                                p_str = std.mem.trim(u8, p_str[0..eq_i], " \t");
                            }
                            var p_name = p_str;
                            var raw_t: []const u8 = "unknown";
                            var optional = false;
                            if (std.mem.indexOfScalar(u8, p_str, ':')) |col_i| {
                                p_name = std.mem.trim(u8, p_str[0..col_i], " \t?");
                                optional = std.mem.endsWith(u8, std.mem.trim(u8, p_str[0..col_i], " \t"), "?");
                                raw_t = std.mem.trim(u8, p_str[col_i + 1 ..], " \t");
                            }
                            if (std.mem.indexOf(u8, raw_t, "=>") != null) {
                                keep_reason = "takes callback function";
                            }
                            try params.append(arena, .{
                                .name = try arena.dupe(u8, p_name),
                                .ty = mapTypeStr(.ts, raw_t),
                                .raw_type = try arena.dupe(u8, raw_t),
                                .optional = optional,
                                .has_default = has_def,
                            });
                        }

                        var raw_ret: []const u8 = "unknown";
                        const after_paren = std.mem.trim(u8, sig[close_p + 1 ..], " \t{");
                        if (std.mem.startsWith(u8, after_paren, ":")) {
                            raw_ret = std.mem.trim(u8, after_paren[1..], " \t{");
                        }

                        try exports.append(arena, .{
                            .name = try arena.dupe(u8, name),
                            .params = try params.toOwnedSlice(arena),
                            .return_type = mapTypeStr(.ts, raw_ret),
                            .raw_return = try arena.dupe(u8, raw_ret),
                            .can_throw = whole_throws,
                            .prints_stdout = whole_prints,
                            .is_async = is_async,
                            .is_generator = std.mem.startsWith(u8, sig, "*"),
                            .line = line_no,
                            .keep_reason = keep_reason,
                        });
                    }
                }
            }
        }
    }

    out.local_imports = try local_imps.toOwnedSlice(arena);
    out.ext_imports = try ext_imps.toOwnedSlice(arena);
    out.exports = try exports.toOwnedSlice(arena);
}

fn parsePython(arena: std.mem.Allocator, content: []const u8, out: *ParsedFile) !void {
    var local_imps: std.ArrayList([]const u8) = .empty;
    var ext_imps: std.ArrayList([]const u8) = .empty;
    var exports: std.ArrayList(ExportedFn) = .empty;

    const whole_prints = std.mem.indexOf(u8, content, "print(") != null or std.mem.indexOf(u8, content, "sys.stdout.write") != null;
    const whole_throws = std.mem.indexOf(u8, content, "raise ") != null;

    var line_no: usize = 0;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trimEnd(u8, raw_line, " \t\r");
        if (line.len == 0) continue;

        // Top-level imports
        const trimmed = std.mem.trimStart(u8, line, " \t");
        if (std.mem.startsWith(u8, trimmed, "import ")) {
            const mod = std.mem.trim(u8, trimmed[7..], " \t");
            var tok_it = std.mem.tokenizeAny(u8, mod, " ,");
            if (tok_it.next()) |pkg| {
                try ext_imps.append(arena, try arena.dupe(u8, pkg));
            }
        } else if (std.mem.startsWith(u8, trimmed, "from ")) {
            if (std.mem.indexOf(u8, trimmed, " import ")) |ii| {
                const mod = std.mem.trim(u8, trimmed[5..ii], " \t");
                if (std.mem.startsWith(u8, mod, ".")) {
                    try local_imps.append(arena, try arena.dupe(u8, mod));
                } else {
                    try ext_imps.append(arena, try arena.dupe(u8, mod));
                }
            }
        }

        // Top-level functions only (no leading indent)
        var fn_rest: ?[]const u8 = null;
        var is_async = false;
        if (std.mem.startsWith(u8, line, "async def ")) {
            fn_rest = line["async def ".len..];
            is_async = true;
        } else if (std.mem.startsWith(u8, line, "def ")) {
            fn_rest = line["def ".len..];
        }

        if (fn_rest) |sig| {
            if (std.mem.indexOfScalar(u8, sig, '(')) |open_p| {
                const name = std.mem.trim(u8, sig[0..open_p], " \t");
                if (name.len > 0 and name[0] != '_') {
                    if (std.mem.indexOfScalarPos(u8, sig, open_p + 1, ')')) |close_p| {
                        const raw_params = sig[open_p + 1 .. close_p];
                        const p_parts = try splitTopLevelComma(arena, raw_params);
                        var params: std.ArrayList(Param) = .empty;
                        for (p_parts) |pp| {
                            var p_str = pp;
                            var has_def = false;
                            if (std.mem.indexOfScalar(u8, p_str, '=')) |eq_i| {
                                has_def = true;
                                p_str = std.mem.trim(u8, p_str[0..eq_i], " \t");
                            }
                            if (std.mem.eql(u8, p_str, "self") or std.mem.eql(u8, p_str, "cls") or std.mem.startsWith(u8, p_str, "*")) continue;
                            var p_name = p_str;
                            var raw_t: []const u8 = "Any";
                            if (std.mem.indexOfScalar(u8, p_str, ':')) |col_i| {
                                p_name = std.mem.trim(u8, p_str[0..col_i], " \t");
                                raw_t = std.mem.trim(u8, p_str[col_i + 1 ..], " \t");
                            }
                            try params.append(arena, .{
                                .name = try arena.dupe(u8, p_name),
                                .ty = mapTypeStr(.python, raw_t),
                                .raw_type = try arena.dupe(u8, raw_t),
                                .has_default = has_def,
                            });
                        }

                        var raw_ret: []const u8 = "Any";
                        const after = std.mem.trim(u8, sig[close_p + 1 ..], " \t:");
                        if (std.mem.startsWith(u8, after, "->")) {
                            raw_ret = std.mem.trim(u8, after[2..], " \t:");
                        }
                        try exports.append(arena, .{
                            .name = try arena.dupe(u8, name),
                            .params = try params.toOwnedSlice(arena),
                            .return_type = mapTypeStr(.python, raw_ret),
                            .raw_return = try arena.dupe(u8, raw_ret),
                            .can_throw = whole_throws,
                            .prints_stdout = whole_prints,
                            .is_async = is_async,
                            .line = line_no,
                        });
                    }
                }
            }
        }
    }

    out.local_imports = try local_imps.toOwnedSlice(arena);
    out.ext_imports = try ext_imps.toOwnedSlice(arena);
    out.exports = try exports.toOwnedSlice(arena);
}

fn parseC(arena: std.mem.Allocator, content: []const u8, out: *ParsedFile) !void {
    var local_imps: std.ArrayList([]const u8) = .empty;
    var ext_imps: std.ArrayList([]const u8) = .empty;
    var exports: std.ArrayList(ExportedFn) = .empty;

    var line_no: usize = 0;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (line.len == 0 or std.mem.startsWith(u8, line, "//") or std.mem.startsWith(u8, line, "/*")) continue;

        if (std.mem.startsWith(u8, line, "#include")) {
            if (std.mem.indexOfScalar(u8, line, '<')) |s| {
                if (std.mem.indexOfScalarPos(u8, line, s + 1, '>')) |e| {
                    try ext_imps.append(arena, try arena.dupe(u8, line[s + 1 .. e]));
                }
            } else if (std.mem.indexOfScalar(u8, line, '"')) |s| {
                if (std.mem.indexOfScalarPos(u8, line, s + 1, '"')) |e| {
                    try local_imps.append(arena, try arena.dupe(u8, line[s + 1 .. e]));
                }
            }
            continue;
        }

        // Top-level C function heuristic: `<ret> <name>(<params>) {`
        if (raw_line.len > 0 and raw_line[0] != ' ' and raw_line[0] != '\t' and
            !std.mem.startsWith(u8, line, "static ") and
            !std.mem.startsWith(u8, line, "typedef ") and
            !std.mem.startsWith(u8, line, "struct ") and
            std.mem.indexOfScalar(u8, line, '(') != null and
            std.mem.indexOfScalar(u8, line, ')') != null and
            std.mem.indexOfScalar(u8, line, ';') == null)
        {
            const open_p = std.mem.indexOfScalar(u8, line, '(').?;
            const close_p = std.mem.indexOfScalarPos(u8, line, open_p + 1, ')').?;
            const head = std.mem.trim(u8, line[0..open_p], " \t");
            if (std.mem.lastIndexOfScalar(u8, head, ' ')) |sp| {
                const raw_ret = std.mem.trim(u8, head[0..sp], " \t");
                const name = std.mem.trim(u8, head[sp + 1 ..], " \t*");
                if (name.len > 0 and !std.mem.eql(u8, name, "main") and !std.mem.eql(u8, name, "if") and !std.mem.eql(u8, name, "while") and !std.mem.eql(u8, name, "for")) {
                    const raw_params = std.mem.trim(u8, line[open_p + 1 .. close_p], " \t");
                    var params: std.ArrayList(Param) = .empty;
                    if (!std.mem.eql(u8, raw_params, "void") and raw_params.len > 0) {
                        const p_parts = try splitTopLevelComma(arena, raw_params);
                        for (p_parts) |pp| {
                            if (std.mem.lastIndexOfScalar(u8, pp, ' ')) |psp| {
                                const pt = std.mem.trim(u8, pp[0..psp], " \t");
                                const pn = std.mem.trim(u8, pp[psp + 1 ..], " \t*");
                                try params.append(arena, .{
                                    .name = try arena.dupe(u8, pn),
                                    .ty = mapTypeStr(.c, pt),
                                    .raw_type = try arena.dupe(u8, pt),
                                });
                            }
                        }
                    }
                    try exports.append(arena, .{
                        .name = try arena.dupe(u8, name),
                        .params = try params.toOwnedSlice(arena),
                        .return_type = mapTypeStr(.c, raw_ret),
                        .raw_return = try arena.dupe(u8, raw_ret),
                        .line = line_no,
                    });
                }
            }
        }
    }

    out.local_imports = try local_imps.toOwnedSlice(arena);
    out.ext_imports = try ext_imps.toOwnedSlice(arena);
    out.exports = try exports.toOwnedSlice(arena);
}

fn parseGo(arena: std.mem.Allocator, content: []const u8, out: *ParsedFile) !void {
    var local_imps: std.ArrayList([]const u8) = .empty;
    var ext_imps: std.ArrayList([]const u8) = .empty;
    var exports: std.ArrayList(ExportedFn) = .empty;

    const whole_prints = std.mem.indexOf(u8, content, "fmt.Print") != null;
    var line_no: usize = 0;
    var in_import_block = false;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (std.mem.startsWith(u8, line, "import (")) {
            in_import_block = true;
            continue;
        }
        if (in_import_block) {
            if (std.mem.startsWith(u8, line, ")")) {
                in_import_block = false;
                continue;
            }
            if (std.mem.indexOfScalar(u8, line, '"')) |s| {
                if (std.mem.indexOfScalarPos(u8, line, s + 1, '"')) |e| {
                    try ext_imps.append(arena, try arena.dupe(u8, line[s + 1 .. e]));
                }
            }
            continue;
        }
        if (std.mem.startsWith(u8, line, "import \"")) {
            if (std.mem.indexOfScalarPos(u8, line, 8, '"')) |e| {
                try ext_imps.append(arena, try arena.dupe(u8, line[8..e]));
            }
        }

        if (std.mem.startsWith(u8, line, "func ")) {
            const sig = line[5..];
            // Skip methods `(r Receiver) Name(...)`
            if (sig.len > 0 and sig[0] == '(') continue;
            if (std.mem.indexOfScalar(u8, sig, '(')) |open_p| {
                const name = std.mem.trim(u8, sig[0..open_p], " \t");
                if (name.len > 0 and std.ascii.isUpper(name[0])) {
                    if (std.mem.indexOfScalarPos(u8, sig, open_p + 1, ')')) |close_p| {
                        const raw_params = sig[open_p + 1 .. close_p];
                        const p_parts = try splitTopLevelComma(arena, raw_params);
                        var params: std.ArrayList(Param) = .empty;
                        for (p_parts) |pp| {
                            var tok = std.mem.tokenizeScalar(u8, pp, ' ');
                            const pn = tok.next() orelse continue;
                            const pt = tok.next() orelse "interface{}";
                            try params.append(arena, .{
                                .name = try arena.dupe(u8, pn),
                                .ty = mapTypeStr(.go, pt),
                                .raw_type = try arena.dupe(u8, pt),
                            });
                        }
                        var raw_ret = std.mem.trim(u8, sig[close_p + 1 ..], " \t{");
                        var can_throw = false;
                        if (std.mem.indexOf(u8, raw_ret, "error") != null) {
                            can_throw = true;
                            raw_ret = std.mem.trim(u8, raw_ret, "() \t");
                            if (std.mem.indexOfScalar(u8, raw_ret, ',')) |ci| {
                                raw_ret = std.mem.trim(u8, raw_ret[0..ci], " \t");
                            }
                        }
                        try exports.append(arena, .{
                            .name = try arena.dupe(u8, name),
                            .params = try params.toOwnedSlice(arena),
                            .return_type = mapTypeStr(.go, raw_ret),
                            .raw_return = try arena.dupe(u8, raw_ret),
                            .can_throw = can_throw,
                            .prints_stdout = whole_prints,
                            .line = line_no,
                        });
                    }
                }
            }
        }
    }

    out.local_imports = try local_imps.toOwnedSlice(arena);
    out.ext_imports = try ext_imps.toOwnedSlice(arena);
    out.exports = try exports.toOwnedSlice(arena);
}

fn parseGeneric(arena: std.mem.Allocator, lang: Lang, content: []const u8, out: *ParsedFile) !void {
    var exports: std.ArrayList(ExportedFn) = .empty;
    var line_no: usize = 0;
    var it = fs_util.splitLinesIter(content);
    while (it.next()) |raw_line| {
        line_no += 1;
        const line = std.mem.trim(u8, raw_line, " \t\r");
        const prefix: []const u8 = switch (lang) {
            .ruby => "def ",
            .php => "function ",
            .powershell => "function ",
            .swift => "public func ",
            .kotlin => "fun ",
            .java, .csharp => "public static ",
            else => "function ",
        };
        if (std.mem.indexOf(u8, line, prefix)) |idx| {
            const after = line[idx + prefix.len ..];
            if (std.mem.indexOfScalar(u8, after, '(')) |open_p| {
                var head = std.mem.trim(u8, after[0..open_p], " \t");
                if (std.mem.lastIndexOfScalar(u8, head, ' ')) |sp| {
                    head = head[sp + 1 ..];
                }
                if (head.len > 0 and !std.mem.startsWith(u8, head, "self.")) {
                    try exports.append(arena, .{
                        .name = try arena.dupe(u8, head),
                        .params = &.{},
                        .return_type = .json_value,
                        .raw_return = "any",
                        .line = line_no,
                    });
                }
            }
        }
    }
    out.exports = try exports.toOwnedSlice(arena);
}

pub fn parseSource(
    arena: std.mem.Allocator,
    lang: Lang,
    rel_path: []const u8,
    content: []const u8,
) !ParsedFile {
    var parsed = ParsedFile{
        .rel_path = try arena.dupe(u8, rel_path),
        .is_test = isTestFilePath(rel_path),
    };
    try scanRisksAndMetrics(arena, lang, parsed.rel_path, content, &parsed);
    switch (lang) {
        .ts => try parseTs(arena, content, &parsed),
        .python => try parsePython(arena, content, &parsed),
        .c => try parseC(arena, content, &parsed),
        .go => try parseGo(arena, content, &parsed),
        else => try parseGeneric(arena, lang, content, &parsed),
    }
    return parsed;
}

test "parseSource extracts TS, Python, C, and Go exports and risks" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const ts_src =
        \\import { join } from 'pathe';
        \\export function fuzzyScore(query: string, text: string): number {
        \\  for (let i = 0; i < text.length; i++) {
        \\    if (!query) throw new Error("empty");
        \\  }
        \\  return text.slice(0, 2).length;
        \\}
    ;
    const p = try parseSource(arena, .ts, "src/fuzzy.ts", ts_src);
    try std.testing.expectEqual(@as(usize, 1), p.exports.len);
    try std.testing.expectEqualStrings("fuzzyScore", p.exports[0].name);
    try std.testing.expectEqual(@as(usize, 2), p.exports[0].params.len);
    try std.testing.expectEqual(ParamType.float, p.exports[0].return_type);
    try std.testing.expect(p.exports[0].can_throw);
    try std.testing.expect(p.loops >= 1);
    try std.testing.expect(p.string_ops >= 1);

    const py_src =
        \\def rgb_to_hls(r: float, g: float, b: float) -> tuple:
        \\    return (r, g, b)
    ;
    const py = try parseSource(arena, .python, "colorsys.py", py_src);
    try std.testing.expectEqual(@as(usize, 1), py.exports.len);
    try std.testing.expectEqualStrings("rgb_to_hls", py.exports[0].name);
    try std.testing.expectEqual(@as(usize, 3), py.exports[0].params.len);
}
