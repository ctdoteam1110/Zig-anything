# C -> Zig 0.16

- **Verification status**: **Verified end-to-end** (live `record`, `diff`, `bench`, `fuzz`, `gate`, `selftest` via `zig cc -shared -ffp-contract=off`).
- **Default bridge**: Dual-export host shared library exporting both `zig_anything_call` / `zig_anything_free` and direct C-ABI symbols (`export fn <name>(...) callconv(.c)`), plus generated `include/<pkg>.h`.
- **Zero external C compiler needed**: `zig-anything` invokes Zig's built-in Clang toolchain (`zig cc`) automatically during `record` and `fuzz`.

## Type & Error Mapping

| C Signature Type | Direct C-ABI `ffi.zig` | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `int` / `int64_t` / `long long` | `c_longlong` | `i64` | Keep overflow rules consistent with C widths (`i32` if 32-bit math required) |
| `double` / `float` | `f64` | `f64` | Compiled with `-ffp-contract=off` on original C side to match non-FMA IEEE-754 |
| `bool` / `_Bool` | `bool` | `bool` | C99 `bool` maps directly |
| `const char *` / `char *` | `[*:0]const u8` / slice bridge | `[]const u8` | Prefer explicit slices inside `port.zig` |
| `const T *arr, size_t len` | pointer + length wrapper | `[]const T` / `[]T` | Bounds-safe in Zig; check `null` pointers explicitly |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn clampDouble(allocator: std.mem.Allocator, x: f64, lo: f64, hi: f64) !f64 {
    _ = allocator;
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

pub fn wrapAddU32(allocator: std.mem.Allocator, a: i64, b: i64) !i64 {
    _ = allocator;
    const ua: u32 = @truncate(@as(u64, @bitCast(a)));
    const ub: u32 = @truncate(@as(u64, @bitCast(b)));
    return @as(i64, ua +% ub);
}

test "clampDouble" {
    try std.testing.expectEqual(@as(f64, 10.0), try clampDouble(std.testing.allocator, 25.0, 0.0, 10.0));
}
```

## Semantic Traps to Watch

1. **Signed vs unsigned overflow**: Zig Debug builds trap on signed or unsigned integer overflow (`+`), whereas C unsigned integers wrap modulo $2^N$. Use Zig wrapping operators (`+%`, `-%`, `*%`) wherever the C algorithm relies on unsigned modular wrap (hashes, CRCs, PRNGs).
2. **Shift amounts >= bit width**: Zig requires shift RHS to have log2-int type (`u5` for `u32`, `u6` for `u64`); mask or check shift counts (`@as(u6, @intCast(n & 63))`) and handle UB edge cases consistently.
3. **Floating-point contraction (FMA)**: Original C is compiled with `zig cc -shared -O2 -ffp-contract=off` so expressions like `a + (b - a) * t` match Zig's strict IEEE-754 order without 1-ULP FMA divergence (verified 80/80 exact in `demo/c-math-zig`).
4. **Mutable pointers, `char **`, and complex structs**: `analyze` flags arbitrary out-pointers, linked structs, and platform intrinsics (`asm`, `volatile` MMIO). Isolate complex ABI wrappers at the boundary or propose a thin scalar/slice adapter.
5. **Safety annotations**: Avoid `@ptrFromInt` / `@ptrCast` in `src/port.zig`; if strictly needed for hardware or C interop, isolate it and annotate the exact line with `// SAFETY: <why bounds/alignment hold>`.
