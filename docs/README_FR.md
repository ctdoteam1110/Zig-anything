# Zig Anything (Français)

Portez votre application vers Zig (0.16+) module par module tout en prouvant un comportement identique à l'original à chaque étape. Réécrit en pur Zig 0.16 avec ponts WASM32 / C-ABI sans dépendances et validation Gate en 14 points.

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

