# Frequently Asked Questions

**Does `zig-anything` translate code automatically?**
No. Coding agents (or you) write clean Zig in `src/port.zig`. `zig-anything` gives ground-truth recording, bridge scaffolding, diffing, fuzzing, benchmarking, and the 14-check gate.

**Why Zig 0.16?**
Zig 0.16 ships built-in `wasm32-freestanding`, `zig cc` for C compilation, `std.Io`, `std.json`, and `zig fmt`/`zig build test` in a single zero-dependency toolchain — meaning zero Cargo, zero node-gyp, and zero C compiler setup headaches.

**How does `zig-anything` address Zig's weaknesses compared to Rust (no borrow checker, pre-1.0 churn, smaller package ecosystem, async/Tokio, traits)?**
- **Memory safety**: Every `zig-anything` FFI invocation runs inside a request `ArenaAllocator`, unit test templates use `std.testing.allocator` (`DebugAllocator`), `gate` warns if tests bypass it, generated `build.zig` exposes `-Dsanitize-c` / `-Dsanitize-thread`, and `fuzz`/`gate` run differential fuzzing.
- **Pre-1.0 API churn**: `zig-anything` pins `0.16.0` in `.zigversion`, `mise.toml`, and CI, validates toolchain pinning in `doctor`, and isolates volatile `std.Io` calls in `src/compat.zig`.
- **Ecosystem, async, and traits**: `analyze`, `packages.zig`, and `skills/zig-anything/zig-engineering.md` guide agents to link mature C/C++ libraries (`SQLite`, `OpenSSL`, `zlib`, `libcurl`, `libuv`) via `@cImport` + `zig build`, use `std.Io.Threaded`+`Queue` or `io_uring`/`libuv` for concurrency, and model interfaces with `comptime` duck-typing, `union(enum)`, or `ptr+vtable` fat pointers. See [zig-vs-rust.md](zig-vs-rust.md).

**Can I switch back to the original at any time?**
Yes: `zig-anything disable <pkg>` removes injected `enable` blocks byte-for-byte, or set `ZIG_ANYTHING_MODE=old` / `ZIG_ANYTHING_UNIT_<NAME>=original`.
