const std = @import("std");

pub const Severity = enum {
    low,
    medium,
    high,

    pub fn weight(self: Severity) f64 {
        return switch (self) {
            .low => 1.0,
            .medium => 3.0,
            .high => 6.0,
        };
    }

    pub fn name(self: Severity) []const u8 {
        return @tagName(self);
    }
};

pub const Risk = enum {
    string_offsets,
    regex_syntax,
    dynamic_regex,
    dynamic_code,
    dynamic_typing,
    ordered_collections,
    exceptions,
    async_promises,
    generators,
    class_inheritance,
    reflection,
    callbacks,
    number_semantics,
    json_roundtrip,
    integer_semantics,
    division_semantics,
    unordered_iteration,
    pointers,
    concurrency,
    null_references,
    monkeypatching,
    already_compiled,
    array_parameters,
    platform_specific,
    clock_and_random,
    pipeline_output,
    case_insensitive,
    loose_conversion,
    intl,
    date_parsing,
    web_apis,
    swift_traps,
    grapheme_strings,
    double_formatting,
    shared_state,
    app_state,

    pub const count = @typeInfo(Risk).@"enum".fields.len;

    pub fn id(self: Risk) []const u8 {
        return switch (self) {
            .string_offsets => "string-offsets",
            .regex_syntax => "regex-syntax",
            .dynamic_regex => "dynamic-regex",
            .dynamic_code => "dynamic-code",
            .dynamic_typing => "dynamic-typing",
            .ordered_collections => "ordered-collections",
            .exceptions => "exceptions",
            .async_promises => "async",
            .generators => "generators",
            .class_inheritance => "class-inheritance",
            .reflection => "reflection",
            .callbacks => "callbacks",
            .number_semantics => "number-semantics",
            .json_roundtrip => "json",
            .integer_semantics => "integer-semantics",
            .division_semantics => "division-semantics",
            .unordered_iteration => "unordered-iteration",
            .pointers => "pointers",
            .concurrency => "concurrency",
            .null_references => "null-references",
            .monkeypatching => "monkeypatching",
            .already_compiled => "already-compiled",
            .array_parameters => "array-parameters",
            .platform_specific => "platform-specific",
            .clock_and_random => "clock-and-random",
            .pipeline_output => "pipeline-output",
            .case_insensitive => "case-insensitive",
            .loose_conversion => "loose-conversion",
            .intl => "intl",
            .date_parsing => "date-parsing",
            .web_apis => "web-apis",
            .swift_traps => "swift-traps",
            .grapheme_strings => "grapheme-strings",
            .double_formatting => "double-formatting",
            .shared_state => "shared-state",
            .app_state => "app-state",
        };
    }

    pub fn severity(self: Risk) Severity {
        return switch (self) {
            .string_offsets,
            .regex_syntax,
            .dynamic_regex,
            .dynamic_code,
            .pointers,
            .monkeypatching,
            .unordered_iteration,
            .platform_specific,
            .array_parameters,
            .intl,
            .date_parsing,
            => .high,

            .exceptions,
            .number_semantics,
            .json_roundtrip,
            .clock_and_random,
            .double_formatting,
            => .low,

            else => .medium,
        };
    }

    pub fn title(self: Risk) []const u8 {
        return switch (self) {
            .string_offsets => "String offsets and slicing",
            .regex_syntax => "Regex features Zig lacks natively",
            .dynamic_regex => "Regexes built at runtime",
            .dynamic_code => "Dynamic code (eval, code built at runtime, computed import)",
            .dynamic_typing => "Dynamic typing",
            .ordered_collections => "Insertion-ordered maps and object keys",
            .exceptions => "Exceptions",
            .async_promises => "Async and promises",
            .generators => "Generators",
            .class_inheritance => "Class inheritance",
            .reflection => "Reflection and prototypes",
            .callbacks => "Callback-shaped APIs",
            .number_semantics => "Number semantics",
            .json_roundtrip => "JSON round-trips",
            .integer_semantics => "Integer width and overflow",
            .division_semantics => "Division and modulo",
            .unordered_iteration => "Hash iteration order",
            .pointers => "Pointers and manual memory",
            .concurrency => "Concurrency",
            .null_references => "Null references",
            .monkeypatching => "Runtime changes to code",
            .already_compiled => "Already compiled (numba, Cython, JAX)",
            .array_parameters => "numpy array parameters",
            .platform_specific => "Platform-specific C (asm, volatile, bitfields, packing)",
            .clock_and_random => "Clock and random numbers",
            .pipeline_output => "Implicit output and the pipeline",
            .case_insensitive => "Case-insensitive comparison",
            .loose_conversion => "Implicit type conversion",
            .intl => "Intl and locale-aware strings",
            .date_parsing => "Date parsing",
            .web_apis => "URL and encoding APIs",
            .swift_traps => "Runtime traps (overflow, !, index out of range)",
            .grapheme_strings => "Strings counted in grapheme clusters",
            .double_formatting => "Double to text",
            .shared_state => "State outside the arguments (globals, environment)",
            .app_state => "Global and app state",
        };
    }

    pub fn zigAdvice(self: Risk) []const u8 {
        return switch (self) {
            .string_offsets => "Zig []const u8 indexes UTF-8 bytes; translate UTF-16 code units or Unicode scalar offsets via std.unicode.Utf8View.",
            .regex_syntax => "Zig std has no built-in regex engine; match ASCII/byte scanners manually or add a regex package (mvzr/pcre2).",
            .dynamic_regex => "Compile-time regexes cannot cover runtime patterns unless backed by a dynamic engine.",
            .dynamic_code => "Keep eval/dynamic module loading in the original runtime and pass parsed data into Zig.",
            .dynamic_typing => "Use tagged unions (union(enum)) or std.json.Value where inputs are heterogeneous.",
            .ordered_collections => "Use std.StringArrayHashMap or std.AutoArrayHashMap to preserve insertion order.",
            .exceptions => "Return error unions (!T) or structured error messages; never @panic on expected bad input.",
            .async_promises => "Zig has no Tokio-style async/await; use std.Io.Threaded (thread pool + std.Io.Queue) for parallel tasks, std.Io.Evented (Linux io_uring / kqueue / Dispatch) or wrapped C libuv via @cImport for high-concurrency I/O, or keep orchestration in host.",
            .generators => "Materialize slices or state-machine iterators with a next() method.",
            .class_inheritance => "No Rust traits/OOP inheritance: use comptime duck-typing (anytype + @hasDecl) for generics, tagged unions (union(enum)) for closed sets, or explicit ptr+vtable structs (like std.mem.Allocator) for runtime polymorphism.",
            .reflection => "Replace runtime reflection with comptime duck-typing (@typeInfo / @hasDecl / inline for) where types are known at compile time.",
            .callbacks => "Use comptime generic callbacks (anytype) for zero-cost static dispatch, or an explicit { ptr: *anyopaque, vtable: *const VTable } interface (Allocator pattern) for runtime polymorphism.",
            .number_semantics => "Match JS/Python float rounding, -0, NaN, and std.math semantics explicitly.",
            .json_roundtrip => "Use std.json.Value / Stringify and preserve key order when output compares JSON.",
            .integer_semantics => "Use wrapping arithmetic (+%, -%, *%) for C/Go/JVM wrap semantics or checked math for traps.",
            .division_semantics => "Zig @divFloor / @mod match Python/Ruby floor semantics; @divTrunc / @rem match C/Go/Java/JS.",
            .unordered_iteration => "Sort keys before emitting or use ArrayHashMap to avoid nondeterministic order.",
            .pointers => "Represent pointers safely with Zig slices, optional pointers (?*T), request/task ArenaAllocator + immediate defer/errdefer, and test with std.testing.allocator (DebugAllocator) + fuzzing/sanitizers.",
            .concurrency => "Use std.Io.Threaded + std.Io.Queue / std.Io.Group (thread pool + queue) for parallel work, std.Io.Uring (Linux io_uring) or C libuv for high-concurrency I/O, and std.atomic; verify with -Dsanitize-thread=true.",
            .null_references => "Represent nullable values with Zig optionals (?T).",
            .monkeypatching => "Keep dynamic runtime patching in the host language.",
            .already_compiled => "Already native code; Zig gains little unless batching or removing interpreter glue.",
            .array_parameters => "Pass contiguous typed slices or typed buffers rather than opaque numpy objects.",
            .platform_specific => "Check target endianness, alignment, packed struct layout, and C ABI widths.",
            .clock_and_random => "Use src/pinned.zig with --pin-clock during record/diff; std.Io.Clock / std.Random in production.",
            .pipeline_output => "Collect pipeline items into an explicit ArrayList rather than relying on implicit output.",
            .case_insensitive => "Use std.ascii.eqlIgnoreCase / std.ascii.lowerString explicitly.",
            .loose_conversion => "Implement explicit parsing/coercion helpers matching the original language rules.",
            .intl => "Locale collation and ICU rules differ from ASCII; consider keeping locale formatting in host or linking ICU.",
            .date_parsing => "Replicate exact legacy date parser behavior and timezone rules; test with --pin-clock.",
            .web_apis => "std.Uri, std.base64, and std.unicode cover URLSearchParams, base64, and TextEncoder/Decoder.",
            .swift_traps => "Use checked arithmetic / explicit assertions matching Swift runtime traps.",
            .grapheme_strings => "Count UTF-8 codepoints or grapheme clusters explicitly instead of byte length.",
            .double_formatting => "Match shortest round-trip formatting and special float strings (inf, nan, -0).",
            .shared_state => "Thread state explicitly as parameters or keep stateful wrappers in the original.",
            .app_state => "Pass explicit context structs rather than mutable module globals.",
        };
    }
};

pub const Occurrence = struct {
    risk: Risk,
    file: []const u8,
    line: usize,
};

test "all 36 risks have titles and severities" {
    try std.testing.expectEqual(@as(usize, 36), Risk.count);
    for (std.meta.tags(Risk)) |r| {
        try std.testing.expect(r.title().len > 0);
        try std.testing.expect(r.id().len > 0);
        try std.testing.expect(r.zigAdvice().len > 0);
    }
}
