# Zig Anything (Türkçe)

Uygulamanızı parça parça Zig'e (0.16+) taşıyın ve her adımda orijinal davranışla birebir aynı çalıştığını kanıtlayın. Saf Zig 0.16 ile yazılmış olup WASM32, C-ABI köprüleri, 14 Gate kontrolü ve MCP sunucusu içerir.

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

