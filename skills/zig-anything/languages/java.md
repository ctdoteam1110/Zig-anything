# Java -> Zig 0.16

- **Verification status**: **Scaffolded** (static analysis, 36 risks, C-ABI dynamic library + Java JNI/FFM wrapper template under `java/`). Check JDK availability (`javac >= 17`) with `zig-anything doctor`.
- **Default bridge**: Native shared library loaded via `System.load(...)` / Panama FFM cleanly with typed exception translation.

## Type & Error Mapping

| Java | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `String` | string | `[]const u8` | Java `String` length/indexing is **UTF-16 `char` code units**! |
| `byte` / `short` / `int` / `long` | integer | `i64` (cast internal `i8`/`i16`/`i32`) | Match Java exact two's-complement wrap (`+%`, `-%`, `*%`) |
| `double` / `float` | number / `{"$num":...}` | `f64` | Check `Double.isNaN` / `Float.POSITIVE_INFINITY` parity |
| `boolean` | boolean | `bool` | Exact |
| `List<String>`, `double[]`, `int[]` | array | `[]const []const u8` / `[]const f64` / `[]const i64` | Avoid null arrays or handle `.null` via `std.json.Value` |
| `throw new IllegalArgumentException(...)` | `{"err":{"type":...}}` | `return error.IllegalArgumentException;` | Propagated into typed host errors |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn safeClampInt32(allocator: std.mem.Allocator, value: i64, min_val: i64, max_val: i64) !i64 {
    _ = allocator;
    if (min_val > max_val) return error.IllegalArgumentException;
    const v: i32 = @truncate(value);
    const lo: i32 = @truncate(min_val);
    const hi: i32 = @truncate(max_val);
    return @as(i64, @min(@max(v, lo), hi));
}

test "safeClampInt32" {
    try std.testing.expectEqual(@as(i64, 100), try safeClampInt32(std.testing.allocator, 250, 0, 100));
    try std.testing.expectError(error.IllegalArgumentException, safeClampInt32(std.testing.allocator, 1, 10, 5));
}
```

## Semantic Traps to Watch

1. **UTF-16 `char` units & `Character.isLetterOrDigit`**: Java `String.length()`, `.charAt()`, and `.substring()` work on UTF-16 `u16` code units; non-BMP codepoints (emoji) count as `2` UTF-16 units and `Character.isLetterOrDigit(char)` rejects surrogate halves. Match UTF-16 semantics rather than Zig byte slicing.
2. **Signed `byte` (`-128..127`) & silent 32/64-bit wrap**: Java has no unsigned integers except `char`; `int`/`long` overflow silently wraps two's complement without throwing. Emulate Java wrap arithmetic explicitly with `i32` / `i64` and `+%`, `-%`, `*%`!
3. **`>>>` unsigned shift**: Java's `x >>> n` shifts logically with zero-fill; in Zig cast to unsigned (`@as(u32, @bitCast(x)) >> @truncate(n)`) then `@bitCast` back to signed.
4. **Java Regex `\w`/`\d` default ASCII**: Unless `Pattern.UNICODE_CHARACTER_CLASS` is enabled, Java `\w` / `\d` / `\s` only match ASCII (`[A-Za-z0-9_]`). Match ASCII classes explicitly.
5. **JVM JIT amortization**: The JVM optimizes tiny leaf methods aggressively; use `--batch fn:param` or port coarse processing pipelines rather than single scalar helpers.
