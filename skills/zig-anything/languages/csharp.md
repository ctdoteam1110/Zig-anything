# C# / .NET -> Zig 0.16

- **Verification status**: **Scaffolded** (AST/risk analysis, C-ABI dynamic library + C# P/Invoke wrapper under `csharp/`). Check `dotnet --version` via `zig-anything doctor`. Whole .NET apps can be recorded via `app record -- dotnet out/App.dll` or `--http` with `--urls http://127.0.0.1:{port}`.
- **Default bridge**: Host dynamic library loaded via `[DllImport]` / `NativeLibrary.Load` P/Invoke calling `zig_anything_call` / `zig_anything_free` and direct C exports.

## Type & Error Mapping

| C# | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `string` | string | `[]const u8` | C# `string.Length` / indexing counts **UTF-16 `char`s** |
| `int` / `long` | integer | `i64` (cast internal `i32` for `int`) | Check `unchecked` (wraps) vs `checked` (throws `OverflowException`) |
| `double` / `float` | number / `{"$num":...}` | `f64` | Handles `double.NaN`, `PositiveInfinity`, `-0.0` |
| `bool` | boolean | `bool` | Exact |
| `string[]` / `double[]` / `int[]` | array | `[]const []const u8` / `[]const f64` / `[]const i64` | Watch null arrays |
| `throw new ArgumentException(...)` | `{"err":{"type":...}}` | `return error.ArgumentException;` | Maps cleanly to structured errors |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn safeDivideCheck(allocator: std.mem.Allocator, a: i64, b: i64) !i64 {
    _ = allocator;
    if (b == 0) return error.DivideByZeroException;
    if (a == std.math.minInt(i64) and b == -1) return error.OverflowException;
    return @divTrunc(a, b);
}

test "safeDivideCheck" {
    try std.testing.expectEqual(@as(i64, -3), try safeDivideCheck(std.testing.allocator, -10, 3));
    try std.testing.expectError(error.DivideByZeroException, safeDivideCheck(std.testing.allocator, 5, 0));
}
```

## Semantic Traps to Watch

1. **`decimal` vs `f64`**: .NET `decimal` is base-10 128-bit floating point used heavily in finance/billing. Converting `decimal` to `f64` introduces binary rounding drift (`0.1m + 0.2m == 0.3m`); use fixed-point `i128` scaled integer math when porting `decimal` routines.
2. **`Math.Round` default**: C# `Math.Round(x)` defaults to `MidpointRounding.ToEven` (banker's rounding), whereas Zig `@round` uses away-from-zero (`MidpointRounding.AwayFromZero`). Match the exact rounding mode.
3. **UTF-16 `string` offsets & `CultureInfo`**: C# `string.ToLower()` / `Compare()` depends on current culture unless `InvariantCulture` or `Ordinal` is used; `analyze` flags locale-sensitive string ops.
4. **Overflow (`checked` vs `unchecked`)**: C# integer operators default to `unchecked` wrap unless inside a `checked` block; use Zig `+%`, `-%`, `*%` for `unchecked` math and checked arithmetic helpers (`std.math.add`) for `checked` regions.
5. **LINQ / `async Task` / Reflection**: Flagged by `analyze` as high coupling; isolate synchronous computational helpers first or migrate service endpoints with `app front-door` + `--batch`.
