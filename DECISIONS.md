# Architecture Decisions (`zig-anything`)

## ADR-001: Pure Zig 0.16.0 Core CLI (Zero Rust/Cargo Dependency)
- **Status:** accepted
- **Decision:** Implement the entire `zig-anything` CLI, analyzer, codegen, harness, anti-cheat gate, selftest, and MCP server in pure Zig 0.16.0 using `std.Io`, `std.json`, `std.process`, `std.crypto`, and `std.hash`.

## ADR-002: Zero-Dependency Unit Bridges (WASM32 + C-ABI Shared Libraries)
- **Status:** accepted
- **Decision:** TypeScript/JavaScript units compile to freestanding `wasm32` (`index.cjs` synchronous WebAssembly loader). Python, C, Go, and other languages compile to native shared libraries (`.dll`/`.so`/`.dylib`) with stdlib FFI wrappers (`ctypes`, cgo, Fiddle, etc.), avoiding external native build toolchains such as Cargo, node-gyp, or maturin.

## ADR-003: `zig cc` for C Original Compilation
- **Status:** accepted
- **Decision:** Use Zig's built-in C compiler (`zig cc -shared -Wl,--export-all-symbols` on Windows) to compile original `.c` files for ground-truth recording and diffing.

## ADR-004: Strict 14-Check Gate & Selftest
- **Status:** accepted
- **Decision:** Port completion requires passing all 14 checks (`fmt`, `build`, `tests`, `stubs`, `unsafe`, `literals`, `spawns`, `runtime`, `recording`, `error-paths`, `behavior`, `accepted-diffs`, `size`, `held-out`) verified continuously by `zig-anything selftest`.
