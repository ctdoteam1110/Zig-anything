# Zig Anything (繁體中文)

將 TypeScript/JavaScript、Python、C、Go 等應用逐步遷移到 Zig (0.16+)，每一步都透過錄製原始行為與重放比對證明行為完全一致。純 Zig 0.16 實作，支援 WASM32 與 C-ABI 零依賴橋接與 14 項 Gate 檢查。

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

