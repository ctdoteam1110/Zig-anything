# Installing Zig 0.16.0+ (Quick Agent Reference)

`zig-anything` requires **Zig 0.16.0 or newer** on `PATH` (for compiling itself, running `zig cc` on C originals, building freestanding `wasm32`, and building native dynamic libraries).

For full troubleshooting, PATH precedence, subshell persistence, and CI tips, load the dedicated [`zig-install` skill](../zig-install/SKILL.md).

## 0. Check first

```sh
zig version
```

If output is `0.16.0` or newer (e.g., `0.16.0`, `0.16.1`, `0.17.0-dev`), stop — Zig is already ready. Otherwise follow the host OS section below.

---

## Windows (PowerShell 5.1 / `pwsh` 7+, x86_64 or aarch64)

Fastest non-admin package manager option:
```powershell
scoop install zig    # or: scoop update zig
zig version          # MUST verify >= 0.16.0
```

Official exact release install (zero admin, zero package manager required):
```powershell
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'aarch64-windows' } else { 'x86_64-windows' }
$idx = Invoke-RestMethod 'https://ziglang.org/download/index.json'
$ver = ($idx.PSObject.Properties.Name | Where-Object { $_ -match '^0\.16\.' } | Sort-Object { [version]$_ } -Descending | Select-Object -First 1)
if (-not $ver) { throw 'No Zig 0.16.x entry found in ziglang.org/download/index.json' }
$pkg = $idx.$ver.$arch
$zip = Join-Path $env:TEMP "zig-$ver.zip"
Invoke-WebRequest $pkg.tarball -OutFile $zip
if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $pkg.shasum.ToLower()) { throw 'SHA-256 mismatch' }
$root = Join-Path $env:LOCALAPPDATA 'Programs\zig'
if (Test-Path $root) { Remove-Item $root -Recurse -Force }
Expand-Archive $zip $env:TEMP -Force
Move-Item (Get-ChildItem $env:TEMP -Directory -Filter "zig-*$ver*").FullName $root
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath -notlike "*$root*") { [Environment]::SetEnvironmentVariable('Path', "$root;$userPath", 'User') }
$env:PATH = "$root;$env:PATH"
zig version
```

---

## macOS (Apple Silicon `arm64` / Intel `x86_64`)

Fastest Homebrew option:
```sh
brew install zig || brew upgrade zig
zig version          # MUST verify >= 0.16.0
```

Official tarball install into `$HOME/.local/zig` (works without Homebrew or `sudo`):
```sh
set -euo pipefail
ARCH=$([ "$(uname -m)" = "arm64" ] && echo "aarch64-macos" || echo "x86_64-macos")
URL=$(python3 - "$ARCH" <<'PY'
import json, sys, urllib.request
data = json.load(urllib.request.urlopen("https://ziglang.org/download/index.json"))
vers = sorted([k for k in data if k.startswith("0.16.")], key=lambda s: [int(x) for x in s.split(".")], reverse=True)
info = data[vers[0]][sys.argv[1]]
print(info["tarball"], info["shasum"])
PY
)
TAR=$(echo "$URL" | awk '{print $1}')
SHA=$(echo "$URL" | awk '{print $2}')
TMP=$(mktemp -d)
curl -fL "$TAR" -o "$TMP/zig.tar.xz"
echo "$SHA  $TMP/zig.tar.xz" | shasum -a 256 -c -
rm -rf "$HOME/.local/zig" && mkdir -p "$HOME/.local/zig" "$HOME/.local/bin"
tar -xf "$TMP/zig.tar.xz" --strip-components=1 -C "$HOME/.local/zig"
ln -sf "$HOME/.local/zig/zig" "$HOME/.local/bin/zig"
rm -rf "$TMP"
grep -q 'HOME/.local/bin' "$HOME/.zshrc" 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
export PATH="$HOME/.local/bin:$PATH"
zig version
```

---

## Linux / WSL2 (`x86_64` / `aarch64`)

> [!IMPORTANT]
> Most distro repositories (`apt`, `dnf`) ship older Zig versions (`0.11`–`0.13`) that fail to build `zig-anything`. Install from the official `ziglang.org` `.tar.xz` (or `mise` / Nix unstable) unless you already confirmed distro version `>= 0.16.0`.

```sh
set -euo pipefail
ARCH=$([ "$(uname -m)" = "aarch64" ] && echo "aarch64-linux" || echo "x86_64-linux")
URL=$(python3 - "$ARCH" <<'PY'
import json, sys, urllib.request
data = json.load(urllib.request.urlopen("https://ziglang.org/download/index.json"))
vers = sorted([k for k in data if k.startswith("0.16.")], key=lambda s: [int(x) for x in s.split(".")], reverse=True)
info = data[vers[0]][sys.argv[1]]
print(info["tarball"], info["shasum"])
PY
)
TAR=$(echo "$URL" | awk '{print $1}')
SHA=$(echo "$URL" | awk '{print $2}')
TMP=$(mktemp -d)
curl -fL "$TAR" -o "$TMP/zig.tar.xz"
echo "$SHA  $TMP/zig.tar.xz" | sha256sum -c -
rm -rf "$HOME/.local/zig" && mkdir -p "$HOME/.local/zig" "$HOME/.local/bin"
tar -xf "$TMP/zig.tar.xz" --strip-components=1 -C "$HOME/.local/zig"
ln -sf "$HOME/.local/zig/zig" "$HOME/.local/bin/zig"
rm -rf "$TMP"
grep -q 'HOME/.local/bin' "$HOME/.bashrc" 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
export PATH="$HOME/.local/bin:$PATH"
zig version
```

## Final Check & Version Pinning (`zvm` / `mise` / `asdf`)

Pre-1.0 Zig versions (`0.14`, `0.15`, `0.16`) change stdlib APIs across minor releases. Pin `0.16.0` in `.zigversion` / `mise.toml` (or switch via `zvm install 0.16.0 && zvm use 0.16.0`, `mise use zig@0.16.0`, `asdf set zig 0.16.0`).

After installing on any OS, verify both Zig and `zig cc`, then run `zig-anything doctor`:

```sh
zig version
zig cc --version
zig-anything doctor
```
