# C -> Zig 0.16

- **Default bridge**: C-ABI shared library exporting both `zig_anything_call` and direct `export fn <name>(...) callconv(.c)` symbols plus `include/<pkg>.h`.
- **Recording**: `zig-anything record` compiles the original `.c` files with **`zig cc -shared`** automatically (no separate gcc/clang installation needed).
- **Integer widths & overflow**: C signed overflow is UB while unsigned wraps; match C explicit widths (`c_int`, `c_longlong`, `usize`, `u32`, `f64`) and use Zig wrapping operators (`+%`, `-%`, `*%`) where unsigned wrap is intended.
- **Strings & pointers**: C `char*` NUL-terminated strings map to `[*:0]const u8` / `std.mem.span(ptr)`; represent output buffers cleanly with Zig slices inside `src/port.zig`.
- **Platform-specific C**: inline `asm`, `volatile` MMIO, packed bitfields, and compiler-specific attributes stay flagged by `analyze` as `platform-specific`.
