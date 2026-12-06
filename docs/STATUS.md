# Implementation Status

| Language | Analyzer & Risks | Bridge & Codegen | Live Record / Diff / Gate | Selftest |
| --- | --- | --- | --- | --- |
| TypeScript / JavaScript | Full | `wasm32` + `index.cjs` | Verified (`node`) | Verified |
| Python | Full | Host DLL/SO + `ctypes` | Verified (`python`) | Verified |
| C | Full | Direct C-ABI + `zig cc` | Verified (`zig cc` + `ctypes`) | Verified |
| Go | Full | C-ABI + `go/<pkg>` | Scaffolded | - |
| Ruby, Java, Kotlin, PHP, C#, PowerShell, Swift | Full | C-ABI + host wrapper | Scaffolded | - |
