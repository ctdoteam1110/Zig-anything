# Ruby -> Zig 0.16

- **Verification status**: **Scaffolded** (static analysis, risk detection, C-ABI dynamic library + generated Ruby FFI wrapper `ruby/<pkg>.rb`). Confirm Ruby availability via `zig-anything doctor`.
- **Default bridge**: Native shared library loaded via Ruby stdlib `Fiddle` (`zig_anything_call` JSON dispatcher + typed wrappers).

## Type & Error Mapping

| Ruby | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `String` | string | `[]const u8` | Watch Encoding (`UTF-8` vs `ASCII-8BIT`/binary strings) |
| `Symbol` | string | `[]const u8` | Normalized to string across FFI |
| `Integer` | integer | `i64` | Ruby auto-promotes to Bignum beyond 64-bit |
| `Float` | number / `{"$num":...}` | `f64` | Handles `Float::NAN`, `Float::INFINITY`, `-0.0` |
| `true` / `false` | boolean | `bool` | Note Ruby truthiness: `0`, `""`, and `[]` are **truthy** in Ruby (`nil` and `false` only are falsy!) |
| `nil` | `null` | nullable / `std.json.Value` | Guard optional fields carefully |
| `raise ArgumentError` | `{"err":{"type":"ArgumentError"}}` | `return error.ArgumentError;` | `StandardError`, `ArgumentError`, `TypeError`, `ZeroDivisionError`, `RangeError` |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn shellQuote(allocator: std.mem.Allocator, text: []const u8) ![]const u8 {
    if (text.len == 0) return try allocator.dupe(u8, "''");
    var aw: std.Io.Writer.Allocating = .init(allocator);
    for (text) |c| {
        if (c == ' ' or c == '\'' or c == '"' or c == '\\' or c == '$') {
            try aw.writer.writeByte('\\');
        }
        try aw.writer.writeByte(c);
    }
    return try aw.toOwnedSlice();
}

test "shellQuote" {
    const out = try shellQuote(std.testing.allocator, "hello world");
    defer std.testing.allocator.free(out);
    try std.testing.expectEqualStrings("hello\\ world", out);
}
```

## Semantic Traps to Watch

1. **Floor division & modulo**: Ruby `a / b` on integers and `a % b` use **floor** semantics (`-7 / 3 == -3`, `-7 % 3 == 2`). Always use Zig `@divFloor` and `@mod` on integers, checking divisor zero first (`error.ZeroDivisionError`).
2. **Truthiness (`0` and `""` are truthy)**: Unlike C/JS/Python, only `false` and `nil` are falsy in Ruby. Never write `if (x == 0)` to emulate `unless x`.
3. **`Regexp` multiline / encoding**: Ruby `.` does not match `\n` unless `/m` is set, and `\A` / `\z` differ from JS/Python `^` / `$` (Ruby `^`/`$` match line boundaries!).
4. **`Hash` insertion order & symbol vs string keys**: Modern Ruby Hashes preserve insertion order (`std.StringArrayHashMapUnmanaged`); keep symbol vs string key normalization explicit in `src/port.zig`.
5. **Metaprogramming & blocks**: Units heavy on `define_method`, `method_missing`, `eval`, or OpenStruct mutation are flagged by `analyze`; extract pure deterministic core first.
