# Changelog

## 0.1.0 (2026-12-06)
- Complete rewrite of `rust-anything` into pure **Zig 0.16.0** (`zig-anything`).
- Implemented all core commands: `analyze`, `profile`, `go`, `bridge`, `refresh`, `record`, `build`, `diff`, `bench`, `fuzz`, `shadow`, `gate`, `selftest`, `enable`, `disable`, `report`, `map`, `log`, `rules`, `obligations`, `app`, `new`, `spec`, `package`, `clean`, `doctor`, `setup`, and `mcp`.
- Zero-dependency bridges for TS/JS (`wasm32-freestanding` + `index.cjs`), Python (`ctypes` DLL/SO/Dylib), C (`zig cc` + C ABI), Go (cgo), and wrappers for Ruby, Java, Kotlin, PHP, C#, PowerShell, and Swift.
- Verified real-world demos (`demo/fuzzy-zig`, `demo/colorsys-zig`, `demo/c-math-zig`), agent skills/plugins, i18n READMEs, and documentation website.
