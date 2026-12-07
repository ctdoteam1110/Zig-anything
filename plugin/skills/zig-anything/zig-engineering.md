# Zig 0.16 Engineering Playbook (Trade-offs vs Rust & Mitigations)

When porting code to Zig 0.16 or building greenfield Zig apps with `zig-anything`, follow these 5 concrete engineering mitigations for the areas where Zig differs from Rust.

| Area vs Rust | Concrete Mitigation in Zig 0.16 | How `zig-anything` Supports It |
| --- | --- | --- |
| **No Borrow Checker** (UAF, dangling pointers, release leaks) | Enable `std.testing.allocator` / `std.heap.DebugAllocator(.{})` (Zig 0.16 successor to `GeneralPurposeAllocator`) in every unit test; scope allocations with `ArenaAllocator` + immediate `defer` / `errdefer`; run fuzzing & sanitizers. | `ffi.zig` wraps every call in `ArenaAllocator`; `port.zig` starts with a `DebugAllocator` test; `gate` warns if tests use `page_allocator`/`c_allocator`; generated `build.zig` exposes `-Dsanitize-c` & `-Dsanitize-thread`; `fuzz` + `gate` held-out run live differential fuzzing. |
| **Pre-1.0 Breaking Changes** (`0.14` / `0.15` / `0.16` API churn) | Pin exact Zig version in CI & repo config (`0.16.0` via `.zigversion`, `mise.toml`, `zvm` / `mise` / `asdf`); isolate volatile stdlib calls behind a single wrapper module. | Emits `.zigversion` on `bridge`, `new`, `app front-door`, and `package`; `doctor` checks `>= 0.16.0`, checks pin drift vs `.zigversion`/`mise.toml`, and probes `zvm`/`mise`; `new` & `app` isolate `std.Io` in `src/compat.zig`. |
| **Smaller Package Ecosystem** (fewer native crates than crates.io) | Reuse mature C/C++ libraries directly (`SQLite`, `OpenSSL`, `zlib`, `libcurl`, `libuv`, `pcre2`, `zstd`, `libpq`) via `@cImport` and `zig build` (`zig cc`) instead of rewriting from scratch. | `packages.zig` maps common JS/Python/Go/C libs to `@cImport + zig build`; generated `build.zig` includes C/C++ wiring hooks; `gate` permits `@cImport` cleanly when annotated with `// SAFETY: <why>`. |
| **Async / Concurrency vs Tokio** (no full Tokio-style `async/await`) | Use `std.Io.Threaded` + `std.Io.Queue(T)` + `std.Io.Group` (thread pool + bounded queue) for parallel CPU/blocking work; use `std.Io.Evented` (`std.Io.Uring` on Linux, `Kqueue` on BSD, `Dispatch` on Darwin) or wrapped `libuv` via `@cImport` for high-concurrency I/O. | `analyze` & `risks.zig` flag `async` / `concurrency` sites with `std.Io.Threaded`, `std.Io.Queue`, `std.Io.Uring`, and `libuv` migration guidance plus `-Dsanitize-thread=true` verification. |
| **No Rust Traits / Interfaces** | Use `comptime` duck-typing (`anytype` + `@hasDecl` checks) for generics; use `union(enum)` for closed polymorphism and `{ ptr: *anyopaque, vtable: *const VTable }` fat pointers (the `std.mem.Allocator` pattern) for runtime dispatch. | `analyze` flags `class-inheritance`, `reflection`, and `callbacks` with concrete `comptime` / `union(enum)` / `ptr+vtable` remediation advice. |

---

## 1. Memory Safety Without a Borrow Checker

### A. `std.testing.allocator` / `std.heap.DebugAllocator(.{})` in Every Test

In Zig 0.16, `std.heap.DebugAllocator(.{})` replaced pre-0.16 `GeneralPurposeAllocator`, and `std.testing.allocator` is a preconfigured `DebugAllocator` that automatically fails `zig build test` on memory leaks, double-frees, and resize mismatches with allocation/free stack traces.

```zig
const std = @import("std");

fn buildGreeting(gpa: std.mem.Allocator, name: []const u8) ![]u8 {
    return std.fmt.allocPrint(gpa, "hello, {s}", .{name});
}

test "no leaks caught by DebugAllocator" {
    const gpa = std.testing.allocator;
    const msg = try buildGreeting(gpa, "zig");
    defer gpa.free(msg); // immediately below allocation
    try std.testing.expectEqualStrings("hello, zig", msg);
}
```

For production CLI entrypoints or long-running processes during QA, instantiate `var dbg: std.heap.DebugAllocator(.{}) = .init; defer _ = dbg.deinit();` in debug/test builds instead of `page_allocator`. Never use `std.heap.page_allocator` or `c_allocator` inside `test` blocks (`zig-anything gate` emits an advisory note if detected).

### B. Request/Task-Scoped `ArenaAllocator` + Immediate `defer` / `errdefer`

Avoid lifetime bookkeeping across helper chains by scoping temporary allocations to one request/task `ArenaAllocator` and pairing every owned resource with `defer` or `errdefer` on the very next line:

```zig
pub fn handleRequest(backing: std.mem.Allocator, input: []const u8) !usize {
    var arena_state = std.heap.ArenaAllocator.init(backing);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const copy = try arena.dupe(u8, input);
    // Everything allocated on `arena` frees together when `handleRequest` exits.
    return copy.len;
}

pub fn buildPair(gpa: std.mem.Allocator, a: []const u8, b: []const u8) !struct { []u8, []u8 } {
    const first = try gpa.dupe(u8, a);
    errdefer gpa.free(first); // frees `first` only if allocating `second` returns an error
    const second = try gpa.dupe(u8, b);
    return .{ first, second };
}
```

### C. Fuzzing & Sanitizers

1. **Behavioral & held-out fuzzing**:
   ```sh
   zig-anything fuzz <pkg> --cases 200 --keep
   zig-anything gate <pkg> --held-out-seed 42
   ```
2. **Zig native coverage-guided fuzzing** (`std.testing.fuzz`):
   ```zig
   test "fuzz parser" {
       try std.testing.fuzz({}, struct {
           fn testOne(_: void, smith: *std.testing.Smith) !void {
               const in = smith.in orelse return;
               _ = in.len;
           }
       }.testOne, .{});
   }
   ```
   Run via `zig build test --fuzz` (on Linux/supported targets).
3. **Sanitizers exposed in generated `build.zig`**:
   ```sh
   zig build test -Dsanitize-c=full
   zig build test -Dsanitize-thread=true
   ```
   When compiling C/C++ sources via `zig cc` in `build.zig` (`addCSourceFile`), pass `.flags = &.{ "-fsanitize=address,undefined", "-fno-omit-frame-pointer" }` in debug/fuzz builds for complex parsers.

---

## 2. Coping With Pre-1.0 Breaking Changes (`0.14` / `0.15` / `0.16`...)

1. **Pin exact Zig version everywhere**:
   - Commit `.zigversion` (`0.16.0`) and/or `mise.toml` (`[tools]\nzig = "0.16.0"`) in the repository root.
   - Pin the same version in CI (`.github/workflows/ci.yml`: `mlugg/setup-zig@v2` with `version: 0.16.0`).
   - Switch versions locally with **`zvm`** (`zvm install 0.16.0 && zvm use 0.16.0`), **`mise`** (`mise install`), or **`asdf`**.
   - Run `zig-anything doctor` to verify both `>= 0.16.0` and pin alignment against `.zigversion` / `mise.toml`.
2. **Isolate volatile stdlib APIs behind `src/compat.zig`**:
   - Between Zig `0.14` -> `0.16`, `std.ArrayList`, `main` (`std.process.Init`), and `std.Io` (`std.io.getStdOut()` -> `std.Io.File.stdout().writerStreaming(...)`) all changed signatures.
   - Keep `src/compat.zig` (created by `zig-anything new` and `zig-anything app front-door`, matching `src/fs_util.zig` inside `zig-anything` itself) as the single choke point for I/O, process spawning, time, and allocator wrappers. When upgrading to `0.17.0`, update `compat.zig` once instead of hunting through 40 files.

---

## 3. Bridging the Smaller Native Ecosystem With C/C++ Interop

Instead of clean-room rewrites for TLS, compression, HTTP clients, databases, or regex engines (`SQLite`, `OpenSSL`, `zlib`, `zstd`, `libcurl`, `pcre2`, `libuv`, `libpq`, `libsodium`), compile or link mature C/C++ libraries directly:

```zig
// In build.zig (for host native library / binary):
port_mod.link_libc = true;
port_mod.addCSourceFile(.{ .file = b.path("vendor/sqlite3.c"), .flags = &.{ "-O2" } });
// Or link system libraries:
// port_mod.linkSystemLibrary("ssl", .{});
// port_mod.linkSystemLibrary("z", .{});
```

```zig
// In a thin Zig wrapper (annotate @cImport cleanly with // SAFETY: for `gate`):
// SAFETY: Read-only C bindings to vendored sqlite3 C API with explicit close/free defers.
const c = @cImport({
    @cInclude("sqlite3.h");
});
```

Note: `wasm32-freestanding` builds (used by TS/JS unit bridges) have no host libc; for WASM targets, stick to pure Zig stdlib/self-contained C sources without OS syscalls or keep host C libraries behind `--kind c-abi` / host boundary.

---

## 4. Async & Concurrency Without Tokio

### Pattern A: Worker Pool + Bounded Queue (`std.Io.Threaded` + `std.Io.Queue` + `std.Io.Group`)

Best for parallel CPU work, batch processing, and blocking tasks:

```zig
const std = @import("std");

fn worker(io: std.Io, q: *std.Io.Queue(u32)) std.Io.Cancelable!void {
    while (true) {
        const job = q.getOne(io) catch |err| switch (err) {
            error.Closed => return,
            error.Canceled => |e| return e,
        };
        _ = job; // process item
    }
}

pub fn runPool(gpa: std.mem.Allocator) !void {
    var threaded: std.Io.Threaded = .init(gpa, .{});
    defer threaded.deinit();
    const io = threaded.io();

    var ring: [64]u32 = undefined;
    var q = std.Io.Queue(u32).init(&ring);

    var group: std.Io.Group = .init;
    try group.concurrent(io, worker, .{ io, &q });
    try group.concurrent(io, worker, .{ io, &q });

    try q.putOne(io, 1);
    try q.putOne(io, 2);
    q.close(io);
    try group.await(io);
}
```

### Pattern B: High-Concurrency Network / Disk I/O (`std.Io.Evented` / `io_uring` / `libuv`)

When scaling to thousands of concurrent sockets/timers:
- On Linux/BSD/macOS where `std.Io.fiber.supported` is true, `std.Io.Evented` selects `std.Io.Uring` (`io_uring` on Linux), `Kqueue` (BSD), or `Dispatch` (Darwin) behind the same `std.Io` interface.
- For cross-platform callback/event-loop workloads (including Windows IOCP), link **`libuv`** via `@cImport({ @cInclude("uv.h"); })` and `build.zig` rather than building a custom reactor.

---

## 5. Polymorphism Without Rust Traits

### A. Static Dispatch via `comptime` Duck-Typing (`@hasDecl`)

```zig
pub fn writeAll(writer: anytype, data: []const u8) !void {
    const T = switch (@typeInfo(@TypeOf(writer))) {
        .pointer => |p| p.child,
        else => @TypeOf(writer),
    };
    comptime {
        if (!@hasDecl(T, "writeSlice")) {
            @compileError(@typeName(T) ++ " must define pub fn writeSlice(self, []const u8) !void");
        }
    }
    try writer.writeSlice(data);
}
```

### B. Closed Polymorphism via Tagged Unions (`union(enum)`)

When all concrete variants are known upfront (parsers, storage engines, AST nodes), prefer `union(enum)` — zero heap indirection, exhaustive `switch`:

```zig
pub const Codec = union(enum) {
    json,
    toml,

    pub fn encode(self: Codec, value: []const u8) []const u8 {
        return switch (self) {
            .json => value,
            .toml => value,
        };
    }
};
```

### C. Open Runtime Polymorphism via `{ ptr: *anyopaque, vtable: *const VTable }` (Allocator Pattern)

Matches `std.mem.Allocator` and `std.Io` in Zig 0.16 stdlib:

```zig
pub const Hasher = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        update: *const fn (ctx: *anyopaque, bytes: []const u8) void,
        digest: *const fn (ctx: *anyopaque) u64,
    };

    pub fn update(self: Hasher, bytes: []const u8) void {
        self.vtable.update(self.ptr, bytes);
    }

    pub fn digest(self: Hasher) u64 {
        return self.vtable.digest(self.ptr);
    }
};
```
