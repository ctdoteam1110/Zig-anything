# Frequently Asked Questions

**Does `zig-anything` translate code automatically?**
No. Coding agents (or you) write clean Zig in `src/port.zig`. `zig-anything` gives ground-truth recording, bridge scaffolding, diffing, fuzzing, benchmarking, and the 14-check gate.

**Why Zig 0.16?**
Zig 0.16 ships built-in `wasm32-freestanding`, `zig cc` for C compilation, `std.Io`, `std.json`, and `zig fmt`/`zig build test` in a single zero-dependency toolchain — meaning zero Cargo, zero node-gyp, and zero C compiler setup headaches.

**Can I switch back to the original at any time?**
Yes: `zig-anything disable <pkg>` removes injected `enable` blocks byte-for-byte, or set `ZIG_ANYTHING_MODE=old` / `ZIG_ANYTHING_UNIT_<NAME>=original`.
