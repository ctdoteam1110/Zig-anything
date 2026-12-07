# Pitfalls & Semantic Traps

1. **UTF-8 bytes vs UTF-16 code units**: JS/Java/C# indices count UTF-16 code units while Zig `[]const u8` slices UTF-8 bytes.
2. **Division & Modulo**: Python/Ruby `//` and `%` floor toward `-Infinity` (`@divFloor`, `@mod` in Zig). JS/C/Go/Java truncate toward zero (`@divTrunc`, `@rem`).
3. **Signed zero & NaN**: JSON has no native `-0`, `NaN`, or `Infinity`. `zig-anything`'s `src/ffi.zig` and wrappers use `{"$num":"-0"}` / `{"$num":"NaN"}` lossless markers automatically.
4. **Zig 0.16 API shifts & version churn**: `std.ArrayList` is unmanaged, `main` receives `std.process.Init`, and file/process APIs take `io: std.Io`. Pin Zig (`0.16.0` in `.zigversion` / `mise.toml` via `zvm`/`mise`/`asdf`) and isolate stdlib shims inside `src/compat.zig` (`src/fs_util.zig` in `zig-anything`).
5. **Hash map iteration order**: `std.StringHashMap` order is unspecified; use `std.StringArrayHashMap` when insertion order reaches JSON or string output.

## Zig vs Rust Engineering Trade-offs (and Fixes)

See the full guide in [zig-vs-rust.md](zig-vs-rust.md) and [skills/zig-anything/zig-engineering.md](../skills/zig-anything/zig-engineering.md):

- **No Borrow Checker**: Test every unit with `std.testing.allocator` / `std.heap.DebugAllocator(.{})` to catch leaks and double-frees; prefer request/task-scoped `ArenaAllocator` with `defer`/`errdefer` directly beneath allocations; run `zig-anything fuzz`, `std.testing.fuzz`, `-Dsanitize-c=full`, `-Dsanitize-thread=true`, or C ASan via `zig cc`.
- **Smaller Ecosystem**: Call mature C/C++ libraries (`SQLite`, `OpenSSL`, `zlib`, `libcurl`, `libuv`, `pcre2`) via `@cImport` (`// SAFETY:`) and `build.zig` rather than clean-room rewrites.
- **No Tokio-style Async**: Use `std.Io.Threaded` + `std.Io.Queue` + `std.Io.Group` for parallel workers; use `std.Io.Evented` (`io_uring` / `kqueue`) or wrapped `libuv` via `@cImport` for high-concurrency I/O.
- **No Rust Traits**: Use `comptime` duck-typing (`anytype` + `@hasDecl`) for static dispatch, `union(enum)` for closed sets, and `{ ptr: *anyopaque, vtable: *const VTable }` (`std.mem.Allocator` pattern) for runtime polymorphism.
