# Python -> Zig 0.16

- **Default bridge**: host shared library (`zig-out/bin/<name>.dll` or `lib/lib<name>.so|dylib`) loaded by `python/<pkg>/__init__.py` via stdlib `ctypes.CDLL` (zero pip dependencies).
- **Floor division & modulo**: Python `a // b` and `a % b` use **floor** semantics! Use Zig `@divFloor(a, b)` and `@mod(a, b)` — NEVER `@divTrunc` / `@rem` for negative operands. Check zero divisors first and return `error.ZeroDivisionError`.
- **Exceptions**: return `error.ValueError`, `error.TypeError`, `error.ZeroDivisionError`, `error.KeyError`, or `error.IndexError`.
- **Strings**: Python `len(s)` and slicing `s[a:b]` count **Unicode codepoints** (`std.unicode.utf8CountCodepoints`), whereas Zig `s.len` is UTF-8 bytes.
- **Big ints**: Python `int` is arbitrary-precision. For values fitting in `i64` use `i64`; if an original exceeds `i64` either handle `std.math.big.int` or document an explicit `known-diffs.jsonl` rule `{"fn": ..., "when": "int-beyond-i64", ...}` with user approval.
- **Clock / Random**: with `record --pin-clock`, import `pinned = @import("pinned.zig")` inside `src/port.zig`.
