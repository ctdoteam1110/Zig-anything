# Installing `zig-anything`

## Prerequisites
- **Zig 0.16.0+** (`zig version` must print `0.16.0` or newer; coding agents can follow [skills/zig-install/SKILL.md](../skills/zig-install/SKILL.md) for automated Windows, macOS, and Linux/WSL installation)
- Optional language runtimes for the units you port: Node.js 22+ (TypeScript/JavaScript), Python 3.10+ (Python and C recording), Go, Ruby, JDK, PHP, .NET, PowerShell, Swift.

## Build from Source

```sh
git clone https://github.com/ctdoteam1110/Zig-anything.git zig-anything
cd zig-anything
zig build -Doptimize=ReleaseFast
```

Binary output: `zig-out/bin/zig-anything` (`zig-out/bin/zig-anything.exe` on Windows).

Add `zig-out/bin` to your `PATH`, then run:

```sh
zig-anything doctor
zig-anything setup
```
