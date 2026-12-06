# TypeScript / JavaScript -> Zig 0.16

- **Default bridge**: `wasm32-freestanding` compiled by `zig build`, loaded synchronously by `index.cjs` via Node's `WebAssembly.Instance`.
- **String indexing**: JS `.length`, `.slice()`, `.indexOf()`, `.charCodeAt()` count **UTF-16 code units**; Zig `[]const u8` counts **UTF-8 bytes**. For ASCII fast paths check `std.ascii`, otherwise decode via `std.unicode.Utf8View` and translate surrogate pairs carefully.
- **Lossless JSON bridge markers**: `undefined` (`{"$undefined":true}`), `NaN`, `Infinity`, `-Infinity`, `-0` (`{"$num":"-0"}`), and lone UTF-16 surrogates (`{"$utf16":[...]}`). `index.cjs` and `src/ffi.zig` translate automatically.
- **Number semantics**: JS `number` is IEEE-754 `f64`; `| 0` / `>>> 0` convert to 32-bit ints; `Math.round(-0.5)` rounds toward `+Infinity` (`-0`), unlike Zig `@round(-0.5)` (`-1.0`).
- **Errors**: return `error.TypeError`, `error.RangeError`, `error.SyntaxError`, or `error.Error` from `src/port.zig`.
- **Ordered objects**: use `std.StringArrayHashMap` when key insertion order reaches JSON/string output.
- **Hot loops**: use `--batch fn:param` to keep arrays on the Zig side across queries.
