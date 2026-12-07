# Zig 0.16 vs Rust: Mitigating Zig's Practical Trade-offs in `zig-anything`

Rust is widely adopted for memory safety, Cargo's package ecosystem, Tokio async, traits, and post-1.0 stability. When porting an application to **Zig 0.16** or writing greenfield Zig CLI tools with `zig-anything`, five practical weaknesses come up most often. Here is how both the language patterns and `zig-anything` itself handle each one.

| # | Zig Weakness vs Rust | Concrete Mitigation Strategy | Built-in `zig-anything` Support |
| --- | --- | --- | --- |
| 1 | **No Borrow Checker** (risk of use-after-free, dangling pointers, release memory leaks) | Enable `std.testing.allocator` / `std.heap.DebugAllocator(.{})` (Zig 0.16 successor to `GeneralPurposeAllocator`) in every unit test; scope allocations with `ArenaAllocator` + immediate `defer` / `errdefer`; run fuzzing & sanitizers. | `ffi.zig` wraps calls in `ArenaAllocator`; `port.zig` templates include a `DebugAllocator` test; `gate` warns on `page_allocator`/`c_allocator` in tests; generated `build.zig` adds `-Dsanitize-c` & `-Dsanitize-thread`; `fuzz` & `gate` run live held-out fuzzing. |
| 2 | **Pre-1.0 Breaking Changes** (`0.14`, `0.15`, `0.16` stdlib shifts) | Pin exact Zig version (`0.16.0`) in CI and repo config (`zvm`, `mise`, `asdf`); wrap volatile stdlib APIs behind one internal module. | `zig-anything` pins `0.16.0` in `.zigversion`, `mise.toml`, and CI; emits `.zigversion` on `bridge`, `new`, `app`, and `package`; `doctor` verifies `>= 0.16.0` + pin alignment and probes `zvm`/`mise`; `new` & `app` isolate `std.Io` inside `src/compat.zig`. |
| 3 | **Smaller Package Ecosystem** (fewer pure packages than crates.io) | Lean into C/C++ interop: compile or link mature C/C++ libraries (`SQLite`, `OpenSSL`, `zlib`, `zstd`, `libcurl`, `libuv`, `pcre2`, `libpq`) via `@cImport` and `zig build` instead of rewriting them. | `packages.zig` maps common JS/Python/Go/C libraries to `@cImport + zig build`; `analyze` recommends C-interop for unmapped native deps; `gate` accepts `@cImport` cleanly when documented with `// SAFETY:`. |
| 4 | **Async / Concurrency vs Tokio** (no full Tokio-style `async/await` ecosystem) | Use thread pool + queue (`std.Io.Threaded` + `std.Io.Queue` + `std.Io.Group`) for general parallelism; use `std.Io.Evented` (`std.Io.Uring` on Linux, `Kqueue`, `Dispatch`) or wrapped `libuv` for high-concurrency I/O. | `analyze` & `risks.zig` emit `std.Io.Threaded`/`Queue` and `io_uring`/`libuv` guidance for `async` and `concurrency` risks plus `-Dsanitize-thread=true`. |
| 5 | **No Standard Trait / Interface System** | Use `comptime` duck-typing (`anytype` + `@hasDecl`) for compile-time generics; use `union(enum)` or `{ ptr: *anyopaque, vtable: *const VTable }` (exact `std.mem.Allocator` pattern) for runtime polymorphism. | `analyze` & `risks.zig` flag OOP inheritance, callbacks, and reflection with concrete `comptime` / `union(enum)` / `ptr+vtable` refactoring advice. |

For copy-paste Zig 0.16 code patterns for each of these 5 strategies (used directly by coding agents), see [skills/zig-anything/zig-engineering.md](../skills/zig-anything/zig-engineering.md).

---

## Quick Verification Commands

```sh
# 1. Verify pinned toolchain (matches .zigversion / mise.toml) and zvm/mise availability
zig-anything doctor

# 2. Run leak-checked DebugAllocator unit tests + ThreadSanitizer / C UB sanitizer
zig build test -Dsanitize-c=full -Dsanitize-thread=true

# 3. Run behavioral differential fuzzing & 14-check definition-of-done gate
zig-anything fuzz zig/<pkg>-zig --cases 200 --keep
zig-anything gate zig/<pkg>-zig
```
