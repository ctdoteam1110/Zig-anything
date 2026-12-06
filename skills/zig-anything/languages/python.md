# Python -> Zig 0.16

- **Verification status**: **Verified end-to-end** (`python3`/`python` 3.10+ live `record`, `diff`, `bench`, `fuzz`, `gate`, `enable`/`disable`, `selftest`).
- **Default bridge**: Native shared library (`zig-out/bin/<pkg>.dll` on Windows, `zig-out/lib/lib<pkg>.so|dylib` on POSIX) loaded by `python/<pkg>/__init__.py` via stdlib `ctypes.CDLL` (zero `pip` dependencies).

## Type & Error Mapping

| Python | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `str` | string | `[]const u8` | Codepoint len != `s.len` on non-ASCII |
| `int` | integer | `i64` | Check bounds if original creates arbitrary-precision `int` |
| `float` | number / `{"$num":...}` | `f64` | Preserves `nan`, `inf`, `-inf`, `-0.0` |
| `bool` | boolean | `bool` | Note in Python `isinstance(True, int)` is true; match type checks |
| `list[str]` / `list[float]` / `list[int]` | array | `[]const []const u8` / `[]const f64` / `[]const i64` | Arena-owned input slices |
| `dict` / dynamic | `std.json.Value` | `std.json.Value` | Return `std.json.Value` or typed slices |
| `raise ValueError(...)` | `{"err":{"type":"ValueError"}}` | `return error.ValueError;` | Supports `ValueError`, `TypeError`, `ZeroDivisionError`, `KeyError`, `IndexError` |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn floorModStep(allocator: std.mem.Allocator, x: i64, step: i64) !i64 {
    _ = allocator;
    if (step == 0) return error.ZeroDivisionError;
    return @mod(x, step); // floor modulo, matches Python `%` on negatives
}

test "floorModStep" {
    try std.testing.expectEqual(@as(i64, 2), try floorModStep(std.testing.allocator, -1, 3));
    try std.testing.expectError(error.ZeroDivisionError, floorModStep(std.testing.allocator, 5, 0));
}
```

## Semantic Traps to Watch

1. **Floor division (`//`) & modulo (`%`)**: Python `-7 // 3 == -3` and `-7 % 3 == 2`. Zig `/`, `@divTrunc`, and `@rem` truncate toward zero (`-2` and `-1`). **Always use `@divFloor(a, b)` and `@mod(a, b)`** after checking `b == 0 -> error.ZeroDivisionError`.
2. **Codepoint indexing & `len(s)`**: Python counts Unicode codepoints (`std.unicode.utf8CountCodepoints(s)`), not UTF-8 bytes.
3. **`round()` half-to-even**: Python 3 `round(2.5) == 2` and `round(3.5) == 4` (banker's rounding); Zig `@round` rounds half away from zero (`3.0` and `4.0`). Implement round-to-even explicitly if tested on `.5` boundaries.
4. **Multiple return values / tuples**: Python functions returning tuples `(r, g, b)` bridge cleanly as JSON arrays (`[]const f64`). Check `demo/colorsys-zig/zig/colorsys_demo-zig/src/port.zig` in the repo for a verified example (`80/80 exact`).
5. **Pinned clocks & random**: When `record --pin-clock` is active, import `const pinned = @import("pinned.zig");` (`pinned.nowMs()`, `pinned.nowSecs()`, `pinned.random()`).
6. **Batch hot loops**: Use `--batch fn:param` for search/scoring over lists so CPython does not marshal lists across `ctypes` per item.
