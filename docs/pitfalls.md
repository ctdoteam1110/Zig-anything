# Pitfalls & Semantic Traps

1. **UTF-8 bytes vs UTF-16 code units**: JS/Java/C# indices count UTF-16 code units while Zig `[]const u8` slices UTF-8 bytes.
2. **Division & Modulo**: Python/Ruby `//` and `%` floor toward `-Infinity` (`@divFloor`, `@mod` in Zig). JS/C/Go/Java truncate toward zero (`@divTrunc`, `@rem`).
3. **Signed zero & NaN**: JSON has no native `-0`, `NaN`, or `Infinity`. `zig-anything`'s `src/ffi.zig` and wrappers use `{"$num":"-0"}` / `{"$num":"NaN"}` lossless markers automatically.
4. **Zig 0.16 API shifts**: `std.ArrayList` is unmanaged, `main` receives `std.process.Init`, and file/process APIs take `io: std.Io`.
5. **Hash map iteration order**: `std.StringHashMap` order is unspecified; use `std.StringArrayHashMap` when insertion order reaches JSON or string output.
