# Zig Anything (Español)

Migra tu aplicación a Zig (0.16+) paso a paso demostrando en cada unidad que el comportamiento coincide exactamente con el original. Escrito en Zig 0.16 puro con puentes WASM32 y C-ABI sin dependencias.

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

