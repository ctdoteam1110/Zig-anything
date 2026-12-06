# Zig Anything (Italiano)

Porta la tua app in Zig (0.16+) un'unità alla volta dimostrando che il comportamento resta identico all'originale in ogni fase. Scritto interamente in Zig 0.16 con bridge WASM32 e C-ABI.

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

