# Zig Anything (简体中文)

将 TypeScript/JavaScript、Python、C、Go 等应用逐步迁移到 Zig (0.16+)，每一步都通过录制原始行为并重放比对来证明行为完全一致。纯 Zig 0.16 实现，支持 WASM32 与 C-ABI 零依赖桥接、14 项 Gate 门禁及全应用 front-door/lift。

## Quick Commands
```sh
zig build -Doptimize=ReleaseFast
zig-anything analyze <repo>
zig-anything bridge <repo> <unit>
zig-anything record <pkg>
zig-anything build <pkg>
zig-anything diff <pkg>
zig-anything gate <pkg>
zig-anything selftest
```

Full documentation: [README.md](../README.md) · [How it works](./how-it-works.md)

