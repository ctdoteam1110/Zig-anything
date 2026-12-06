# Zig Anything (日本語)

TypeScript/JavaScript、Python、C、Go などのアプリを Zig (0.16+) へ段階的に移植し、すべてのステップで元の動作と一致することを検証します。WASM32 および C-ABI 共有ライブラリブリッジ、14 項目の Gate チェック、MCP サーバーを標準搭載。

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

