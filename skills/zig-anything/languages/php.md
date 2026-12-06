# PHP -> Zig 0.16

- **Verification status**: **Scaffolded** (static analysis, 36 risk checks, C-ABI dynamic library + PHP `ext-ffi` wrapper under `php/`). Check `php --version` and `ffi` extension via `zig-anything doctor`.
- **Default bridge**: Host `.dll`/`.so`/`.dylib` loaded by PHP `FFI::cdef(...)`. Whole-app PHP servers can also be recorded/fronted using `app record --http -- php -S 127.0.0.1:{port} router.php`.

## Type & Error Mapping

| PHP | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `string` | string | `[]const u8` | Watch `strlen` (UTF-8 bytes) vs `mb_strlen` (codepoints) |
| `int` | integer | `i64` | 64-bit PHP `int` promotes to `float` on overflow! Check float fallback |
| `float` | number / `{"$num":...}` | `f64` | `NAN`, `INF`, `-INF`, `-0.0` supported |
| `bool` | boolean | `bool` | Careful with PHP loose coercion (`"0"`, `""`, `[]` are falsy in PHP!) |
| `array` (list) | JSON array | `[]const []const u8` / `[]const f64` / `[]const i64` | Check `array_is_list`! |
| `array` (associative) | JSON object | `std.json.Value` | PHP arrays preserve insertion order (`std.StringArrayHashMapUnmanaged`) |
| `throw new InvalidArgumentException(...)` | `{"err":{"type":...}}` | `return error.InvalidArgumentException;` | Maps cleanly via error union |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn intDivStrict(allocator: std.mem.Allocator, a: i64, b: i64) !i64 {
    _ = allocator;
    if (b == 0) return error.DivisionByZeroError;
    return @divTrunc(a, b); // Matches PHP `intdiv($a, $b)` truncation toward zero
}

test "intDivStrict" {
    try std.testing.expectEqual(@as(i64, -2), try intDivStrict(std.testing.allocator, -7, 3));
    try std.testing.expectError(error.DivisionByZeroError, intDivStrict(std.testing.allocator, 10, 0));
}
```

## Semantic Traps to Watch

1. **Loose comparison (`==` vs `===`) & falsy values**: In PHP, `"0" == false`, `"42abc" == 42` (older rules), and `"" == []` semantics can surprise static ports. Inspect `==` vs `===` sites flagged by `analyze` before porting!
2. **PHP array duality (list vs ordered map)**: Every PHP `array` is an ordered map (`list` vs `assoc`). When filtered/unset (`unset($arr[1])`), keys may remain sparse so `json_encode` switches from `[...]` to `{"0":...,"2":...}`. Preserve keys or document array normalization in `zig/RULES.md`.
3. **Byte vs multibyte string helpers**: `strlen`/`substr`/`strpos` operate on raw bytes (matching Zig `[]const u8` directly!), whereas `mb_strlen`/`mb_substr` operate on codepoints (`std.unicode`).
4. **Integer overflow promotion**: In 64-bit PHP, `PHP_INT_MAX + 1` silently becomes `float` unless `intdiv` is used. Verify numeric range behavior with edge traps.
5. **Superglobals & request state**: Functions reading `$_GET`, `$_POST`, `$_SERVER`, or global INI settings are flagged; pass explicit values as parameters or route whole-app HTTP requests through `zig/app` + `app record --http`.
