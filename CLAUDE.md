# CLAUDE.md

`zig-anything` is a pure Zig 0.16.0 project (pinned in `.zigversion`, `mise.toml`, and `.github/workflows/ci.yml` via `zvm`, `mise`, or `asdf`).

- Build CLI: `zig build` (`-Doptimize=ReleaseFast` for release binary)
- Run tests: `zig build test` (uses `std.testing.allocator` / `std.heap.DebugAllocator`)
- Format check: `zig fmt --check build.zig src`
- Verify checking engine: `./zig-out/bin/zig-anything selftest`

Zig 0.16 conventions used throughout `src/`:
- Entrypoints use `pub fn main(init: std.process.Init) !u8`
- `std.ArrayList(T)` is unmanaged (`.empty`, pass `gpa` to `append`/`deinit`)
- File and process operations receive `io: std.Io` (`init.io` in `main`, `std.testing.io` in tests) and are isolated through `src/fs_util.zig` (`src/compat.zig` in scaffolded apps)
- Unit tests use `std.testing.allocator` (`DebugAllocator`), prefer request/task-scoped `std.heap.ArenaAllocator`, and place `defer` / `errdefer` immediately below allocations
- Never commit `.zig-cache/` or `zig-out/`
