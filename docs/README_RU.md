# Zig Anything (Русский)

Пошаговая миграция приложений на Zig (0.16+) с проверкой полного совпадения поведения с оригиналом на каждом шаге. Чистый Zig 0.16, мосты WASM32 и C-ABI без сторонних зависимостей, 14 проверок Gate и сервер MCP.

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

