# TypeScript / JavaScript -> Zig 0.16

- **Verification status**: **Verified end-to-end** (`node` 22+ live `record`, `diff`, `bench`, `fuzz`, `gate`, `enable`/`disable`, `selftest`).
- **Default bridge**: `wasm32-freestanding` compiled by `zig build`, loaded synchronously by generated `index.cjs` via Node `WebAssembly.Instance`. Override with `--kind c-abi` for native dynamic library targets.

## Type & Error Mapping

| TS / JS | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `string` | JSON string | `[]const u8` | Lossless `$utf16` surrogate bridge handled by `index.cjs`/`ffi.zig` |
| `number` (float) | number / `{"$num":...}` | `f64` | `NaN`, `Infinity`, `-Infinity`, `-0` preserved |
| `number` (int) | integer | `i64` | Match JS `\| 0` (`@as(i32, @truncate(...))`) or `>>> 0` explicitly |
| `boolean` | boolean | `bool` | Exact parity |
| `string[]` / `number[]` | JSON array | `[]const []const u8` / `[]const f64` / `[]const i64` | Allocated in arena per call |
| dynamic / mixed | `std.json.Value` | `std.json.Value` | Check `undefined` (`object.get("$undefined")`) if needed |
| `throw new RangeError(...)` | `{"err":{"type":"RangeError"}}` | `return error.RangeError;` | `TypeError`, `RangeError`, `SyntaxError`, `Error` |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn parsePositiveScore(allocator: std.mem.Allocator, raw: []const u8) !f64 {
    _ = allocator;
    const trimmed = std.mem.trim(u8, raw, " \t\r\n");
    if (trimmed.len == 0) return error.RangeError;
    const val = std.fmt.parseFloat(f64, trimmed) catch return error.TypeError;
    if (std.math.isNan(val) or val < 0.0) return error.RangeError;
    return val;
}

test "parsePositiveScore" {
    try std.testing.expectEqual(@as(f64, 42.5), try parsePositiveScore(std.testing.allocator, " 42.5 "));
    try std.testing.expectError(error.RangeError, parsePositiveScore(std.testing.allocator, "-1"));
}
```

## Semantic Traps to Watch

1. **UTF-16 code units vs UTF-8 bytes**: JS `.length`, `.slice(a, b)`, `.indexOf()`, and `.charCodeAt()` index UTF-16 code units; Zig `s.len` counts UTF-8 bytes. Count code units (`1` for BMP, `2` for `>= U+10000`) when indexes cross the boundary.
2. **`Math.round` vs `@round`**: JS `Math.round(-0.5)` returns `-0.0` (rounds toward `+Infinity`), whereas Zig `@round(-0.5)` returns `-1.0`. Adjust negative half-way cases with `@floor(x + 0.5)` while preserving `-0.0`.
3. **NaN comparisons & sorting**: In IEEE-754 / Zig, `NaN == NaN` is false; guard with `std.math.isNan(x)` before numeric range checks (`x < 0` is false for `NaN`).
4. **Object key order**: JS preserves non-integer string key insertion order; use `std.StringArrayHashMapUnmanaged` (`.empty`, pass `allocator` in Zig 0.16) when formatting objects.
5. **TS build flags & loaders**: If source TS cannot run natively under `node --experimental-strip-types` (path aliases, extensionless imports), pass `--module dist/unit.mjs` or `--node-arg=--import=tsx` to `record` and `diff`.
6. **Batching micro-calls**: Use `--batch fn:param` for search/scoring/formatting over large arrays so Node avoids marshaling the array on every query.
