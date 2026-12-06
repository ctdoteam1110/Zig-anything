# Zig Anything (Deutsch)

Portieren Sie Ihre App Stück für Stück nach Zig (0.16+) und beweisen Sie bei jedem Schritt identisches Verhalten durch Aufzeichnung und Replay. Vollständig in Zig 0.16 implementiert mit WASM32- und C-ABI-Bridges sowie 14 Gate-Prüfungen.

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

