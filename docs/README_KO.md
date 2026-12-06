# Zig Anything (한국어)

TypeScript/JavaScript, Python, C, Go 등의 애플리케이션을 Zig (0.16+)로 한 단위씩 포팅하고, 기록된 원본 동작과의 일치 여부를 매 단계 검증합니다. WASM32 및 C-ABI 브리지, 14가지 Gate 검사 및 MCP 서버 내장.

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

