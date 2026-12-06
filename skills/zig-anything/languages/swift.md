# Swift -> Zig 0.16

- **Verification status**: **Scaffolded** (AST/risk analysis, C-ABI dynamic library + generated C header `include/<pkg>.h` + Swift wrapper under `swift/`). Verify `swiftc` availability via `zig-anything doctor`.
- **Default bridge**: Direct C-ABI dynamic library imported cleanly into Swift via generated modulemap / C header (`include/<pkg>.h`) or `zig_anything_call`.

## Type & Error Mapping

| Swift | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `String` | string | `[]const u8` | Swift `String.count` counts **extended grapheme clusters**, NOT UTF-8 bytes! |
| `Int` / `Int64` | integer | `i64` | Swift traps on overflow (`+`), wraps on `&+` |
| `Double` | number / `{"$num":...}` | `f64` | Preserves `.nan`, `.infinity`, `-0.0` |
| `Bool` | boolean | `bool` | Exact |
| `[String]`, `[Double]`, `[Int]` | array | `[]const []const u8` / `[]const f64` / `[]const i64` | Zero-overhead value semantics |
| `throws` (`enum MyError: Error`) | `{"err":{...}}` | `return error.MyError;` | Never trap/fatalError where Swift throws cleanly |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn safeAsciiClamp(allocator: std.mem.Allocator, val: i64, lo: i64, hi: i64) !i64 {
    _ = allocator;
    if (lo > hi) return error.InvalidBounds;
    return @min(@max(val, lo), hi);
}

test "safeAsciiClamp" {
    try std.testing.expectEqual(@as(i64, 10), try safeAsciiClamp(std.testing.allocator, 42, 0, 10));
    try std.testing.expectError(error.InvalidBounds, safeAsciiClamp(std.testing.allocator, 5, 10, 0));
}
```

## Semantic Traps to Watch

1. **Grapheme clusters vs UTF-8 bytes**: Swift `String.count` and `String.Index` operate on Unicode extended grapheme clusters (`"e\u{0301}".count == 1`), whereas Zig `s.len` counts UTF-8 bytes (`3`). Match grapheme or `.utf8.count` behavior explicitly!
2. **Checked overflow vs `&+` / `&-` / `&*`**: Like Zig, Swift `+`/`-`/`*` trap on signed/unsigned overflow while `&+` / `&-` / `&*` wrap modularly — mapping directly to Zig's `+` vs `+%`.
3. **Closed vs half-open ranges (`a...b` vs `a..<b`)**: Double-check loop upper bounds and slice indexing when porting Swift ranges.
4. **ARC closures & `Optional<T>`**: Watch capture lists, escaping closures, and Foundation APIs (`NSRegularExpression` uses UTF-16 `NSRange`!), which `analyze` flags under `platform-specific` or `regex`.
5. **Direct C-ABI speed**: Because Swift imports `include/<pkg>.h` via Clang importer directly, calling direct `export fn <name>` C-ABI symbols avoids JSON marshaling overhead cleanly.
