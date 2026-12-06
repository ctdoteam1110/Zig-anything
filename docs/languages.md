# Supported Languages

`zig-anything` detects the source language automatically from project manifests (`go.mod`, `pyproject.toml`, `package.json`, `Cargo`/`pom.xml`, `Gemfile`, `composer.json`, `Package.swift`, `.csproj`, `.psd1`) or file extension counts. `--lang` overrides detection.

| Language | Default Bridge | Driver / Replay | Shadow | Enable |
| --- | --- | --- | --- | --- |
| TypeScript / JavaScript | `wasm32-freestanding` + `index.cjs` | Node.js | Yes | Yes |
| Python | host DLL/SO + `python/<pkg>/__init__.py` | Python 3 `ctypes` | Yes | Yes |
| C | direct C-ABI symbols + `include/<pkg>.h` | `zig cc -shared` + `ctypes` | Yes | No |
| Go | C-ABI + `go/<pkg>/<pkg>.go` (cgo) | `go` / `ctypes` | Yes | No |
| Ruby | C-ABI + `ruby/<pkg>.rb` | Ruby `Fiddle` | Yes | No |
| Java / Kotlin | C-ABI + `java/<Pkg>Zig.java` | JVM | Yes | No |
| PHP | C-ABI + `php/<pkg>.php` | `ext-ffi` | No | No |
| C# | C-ABI + `cs/<Pkg>.cs` | P/Invoke | No | No |
| PowerShell | C-ABI + `ps/<pkg>.ps1` | P/Invoke | No | Yes |
| Swift | C-ABI + `swift/<Pkg>.swift` | C module map | No | No |
