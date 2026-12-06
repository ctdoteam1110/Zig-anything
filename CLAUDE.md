# CLAUDE.md

`zig-anything` is a pure Zig 0.16.0 project.

- Build CLI: `zig build` (`-Doptimize=ReleaseFast` for release binary)
- Run tests: `zig build test`
- Format check: `zig fmt --check build.zig src`
- Verify checking engine: `./zig-out/bin/zig-anything selftest`

Zig 0.16 conventions used throughout `src/`:
- Entrypoints use `pub fn main(init: std.process.Init) !u8`
- `std.ArrayList(T)` is unmanaged (`.empty`, pass `gpa` to `append`/`deinit`)
- File and process operations receive `io: std.Io` (`init.io` in `main`, `std.testing.io` in tests)
- Never commit `.zig-cache/` or `zig-out/`
