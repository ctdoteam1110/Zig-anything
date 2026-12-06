# Contributing to `zig-anything`

1. Install **Zig 0.16.0** (plus Node.js 22+ and Python 3.12+ for end-to-end bridge tests).
2. Run `zig fmt --check build.zig src`.
3. Run `zig build test`.
4. Run `./zig-out/bin/zig-anything selftest` and verify all rows pass.
5. Keep all new library code testable with `std.testing.allocator` and `std.testing.io`.
