# Swift -> Zig 0.16

- **Bridge**: C-ABI shared library + Swift wrapper (`swift/<Name>.swift`) and C module header (`include/<name>.h`).
- **Safety traps**: Swift traps on signed integer overflow (`std.math.add`/`mul`), force-unwrap `!` on `nil`, and out-of-range array indexing.
- **Strings**: Swift `String.count` counts Unicode **extended grapheme clusters** (`Character`) and compares with canonical equivalence — not raw UTF-8 byte lengths.
- **Throws**: Return Zig errors such as `error.InvalidInput` mapped by the wrapper into Swift `<Pkg>Error` enums.
