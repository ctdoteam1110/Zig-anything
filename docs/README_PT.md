# Zig Anything (Português)

Porte sua aplicação para Zig (0.16+) unidade por unidade, comprovando comportamento idêntico ao original em cada etapa. Reescrito em Zig 0.16 puro com pontes WASM32 e C-ABI sem dependências externas.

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

