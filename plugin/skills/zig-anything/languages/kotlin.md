# Kotlin -> Zig 0.16

- **Verification status**: **Scaffolded** (AST/risk analysis, C-ABI dynamic library + JVM JNI wrapper under `kotlin/`). Check JVM toolchain availability (`javac`) via `zig-anything doctor`.
- **Default bridge**: Native shared library loaded into JVM via JNI / Java FFM (`zig_anything_call`).

## Type & Error Mapping

| Kotlin | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `String` / `String?` | string / `null` | `[]const u8` or `std.json.Value` | JVM `String.length` / `.get(i)` indexes UTF-16 code units |
| `Int` / `Long` | integer | `i64` (cast internal `i32` if 32-bit math) | Kotlin `Int`/`Long` overflow wraps silently; match via `+%`, `-%`, `*%` |
| `Double` / `Float` | number / `{"$num":...}` | `f64` | Check `Double.isNaN` / `-0.0` |
| `Boolean` | boolean | `bool` | Exact |
| `List<String>`, `DoubleArray`, `IntArray` | array | `[]const []const u8` / `[]const f64` / `[]const i64` | Preserve array element ordering |
| `throw IllegalArgumentException(...)` | `{"err":{"type":...}}` | `return error.IllegalArgumentException;` | Never panic on bad user input |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn floorDivKotlin(allocator: std.mem.Allocator, a: i64, b: i64) !i64 {
    _ = allocator;
    if (b == 0) return error.ArithmeticException;
    return @divFloor(a, b); // Matches Kotlin `a.floorDiv(b)`, NOT `a / b` (`@divTrunc`)
}

test "floorDivKotlin" {
    try std.testing.expectEqual(@as(i64, -3), try floorDivKotlin(std.testing.allocator, -7, 3));
    try std.testing.expectError(error.ArithmeticException, floorDivKotlin(std.testing.allocator, 10, 0));
}
```

## Semantic Traps to Watch

1. **`/` vs `.floorDiv()` & `%` vs `.mod()`**: Kotlin `-7 / 3 == -2` (`@divTrunc`) and `-7 % 3 == -1` (`@rem`), whereas Kotlin stdlib `-7.floorDiv(3) == -3` and `-7.mod(3) == 2` (`@divFloor` / `@mod`). Check which operator the original used!
2. **UTF-16 string indexing**: Like Java, Kotlin on JVM indexes UTF-16 `Char`s (`16`-bit). Beware indexing strings containing emoji or non-BMP runes directly by UTF-8 byte offset.
3. **Null safety & default arguments**: Kotlin functions often pass `null` or rely on default argument expressions. Represent nullable mixed inputs with `std.json.Value` and check `== .null`.
4. **`BigDecimal` / `BigInteger`**: Watch financial or crypto calculations tagged by `analyze`; fixed-width `f64` loses decimal precision (`0.1 + 0.2`) where `BigDecimal` was used intentionally.
5. **Coroutines & `suspend`**: `analyze` flags coroutine scopes, `Flow`, and reflection (`kotlin.reflect`). Extract synchronous pure functions before bridging, and use `--batch` for hot list operations.
