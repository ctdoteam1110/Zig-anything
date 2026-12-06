# C# -> Zig 0.16

- **Bridge**: C-ABI shared library + P/Invoke wrapper (`cs/<Name>.cs`) in `<Namespace>.Zig`. No `shadow` mode.
- **Strings & decimals**: C# `string` is UTF-16; `decimal` (128-bit base-10 float) differs from IEEE-754 `f64` — flag any `decimal` usage as a precision risk.
- **Arithmetic**: `unchecked` wraps (`+%`, `*%`), `checked` traps (`std.math.add`/`mul`).
- **Nulls**: Nullable types map to Zig `?T`.
