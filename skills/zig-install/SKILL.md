---
name: zig-install
description: Automatically detect OS/architecture and install, upgrade, verify, and configure Zig (0.16.0+) cleanly on Windows, macOS, and Linux/WSL with SHA-256 verification and persistent PATH setup. Use whenever `zig` is missing, `zig version` is older than 0.16.0, `zig-anything doctor` reports `zig` missing, or a build/CI step fails because the Zig toolchain is unavailable or shadowed.
---

# Auto-Install & Verify Zig (`0.16.0+`) Across Windows, macOS, and Linux

Follow these steps in order to make `zig` (`>= 0.16.0`) and `zig cc` working on `PATH` without breaking existing toolchains or bypassing checksum verification.

**Completion criterion:** Stop only after `zig version` prints `0.16.0` or newer, `zig cc --version` succeeds, and a minimal Zig compile smoke test exits `0`.

---

## Step 0: Probe current host & short-circuit if already ready

Run the probe command for the active shell before downloading anything:

**Windows (PowerShell):**
```powershell
$cmd = Get-Command zig -ErrorAction SilentlyContinue
if ($cmd) {
    $v = (& zig version).Trim()
    Write-Output "found=$($cmd.Source) version=$v arch=$([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture)"
} else {
    Write-Output "zig=missing arch=$([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture)"
}
```

**macOS / Linux / WSL (`sh` / `bash` / `zsh`):**
```sh
uname -s -m
if command -v zig >/dev/null 2>&1; then
    echo "found=$(command -v zig) version=$(zig version)"
else
    echo "zig=missing"
fi
```

**Decision rule:**
- Parse `major.minor.patch` from `zig version`.
- **If `major > 0` or (`major == 0` and `minor >= 16`)**: Zig is already installed cleanly — **do NOT reinstall**. Simply check `zig cc --version` and exit.
- **If missing or `< 0.16.0`**: proceed to the OS section below (**prefer exact verified official release archives** when distro managers ship `< 0.16.0`).
- **Environment overrides**: honor `$env:ZIG_VERSION` / `ZIG_VERSION` if the user pinned a version (default: latest `0.16.x` from `https://ziglang.org/download/index.json`).

---

## Step 1: Windows (`x86_64-windows` / `aarch64-windows`)

Execute commands in PowerShell (`pwsh` or Windows PowerShell 5.1). Admin privileges are **NOT** required for Option A or Option C.

### Option A: Non-admin package manager (`scoop`)

```powershell
if (Get-Command scoop -ErrorAction SilentlyContinue) {
    if (scoop list zig | Select-String -Quiet '\bzig\b') {
        scoop update zig
    } else {
        scoop install zig
    }
    zig version
}
```

> Verify `zig version` is `>= 0.16.0`. If `scoop` ships an older release (or `scoop` is not installed), proceed immediately to **Option C**.

### Option B: `winget` (interactive / desktop Windows)

```powershell
if (Get-Command winget -ErrorAction SilentlyContinue) {
    winget install -e --id zig.zig --accept-package-agreements --accept-source-agreements
    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
    zig version
}
```

> If `winget` installs `< 0.16.0`, fails without Store certificates, or requires interactive UAC, proceed to **Option C**.

### Option C: Guaranteed official release + SHA-256 verify (recommended fallback / exact `0.16.x`)

Installs cleanly into `$env:LOCALAPPDATA\Programs\zig`, verifies SHA-256 strictly, prepends to User `PATH` ahead of stale entries, and exports into the active session:

```powershell
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$rawArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
$zigArch = switch ($rawArch) {
    'Arm64' { 'aarch64-windows' }
    'X64'   { 'x86_64-windows' }
    default { throw "Unsupported Windows architecture: $rawArch" }
}

$index = Invoke-RestMethod -Uri 'https://ziglang.org/download/index.json'
$targetVer = if ($env:ZIG_VERSION) {
    $env:ZIG_VERSION
} else {
    $index.PSObject.Properties.Name |
        Where-Object { $_ -match '^0\.16\.\d+$' } |
        Sort-Object { [version]$_ } -Descending |
        Select-Object -First 1
}
if (-not $targetVer) { throw 'No Zig 0.16.x stable release found in index.json (check ZIG_VERSION or master).' }

$entry = $index.$targetVer.$zigArch
if (-not $entry) { throw "No Windows build for $zigArch at version $targetVer" }

$zipPath = Join-Path $env:TEMP "zig-$zigArch-$targetVer.zip"
$stageDir = Join-Path $env:TEMP "zig-stage-$([guid]::NewGuid().ToString('N'))"
$installDir = Join-Path $env:LOCALAPPDATA 'Programs\zig'

Invoke-WebRequest -Uri $entry.tarball -OutFile $zipPath -UseBasicParsing
$actualSha = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualSha -ne $entry.shasum.ToLowerInvariant()) {
    Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
    throw "SHA-256 mismatch: expected $($entry.shasum), got $actualSha"
}

Expand-Archive -Path $zipPath -DestinationPath $stageDir -Force
$extracted = Get-ChildItem -Path $stageDir -Directory | Select-Object -First 1
if (-not $extracted) { throw 'Archive extraction produced no root directory.' }

New-Item -ItemType Directory -Path (Split-Path $installDir -Parent) -Force | Out-Null
if (Test-Path $installDir) { Remove-Item -Path $installDir -Recurse -Force }
Move-Item -Path $extracted.FullName -Destination $installDir
Remove-Item -Path $zipPath, $stageDir -Recurse -Force -ErrorAction SilentlyContinue

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$parts = @($userPath -split ';' | Where-Object { $_ -and $_ -ne $installDir })
[Environment]::SetEnvironmentVariable('Path', (@($installDir) + $parts) -join ';', 'User')
$env:PATH = "$installDir;$env:PATH"

& (Join-Path $installDir 'zig.exe') version
```

---

## Step 2: macOS (`aarch64-macos` / `x86_64-macos`)

### Option A: Homebrew (if `brew` is installed)

```sh
if command -v brew >/dev/null 2>&1; then
    brew list zig >/dev/null 2>&1 && brew upgrade zig || brew install zig
    zig version
fi
```

> Confirm `zig version` is `>= 0.16.0`. If Homebrew installs `< 0.16.0` or is absent, run **Option B**.

### Option B: Official `.tar.xz` into `$HOME/.local/zig` (no `sudo` or Homebrew needed)

```sh
set -euo pipefail

case "$(uname -m)" in
    arm64|aarch64) ZIG_ARCH="aarch64-macos" ;;
    x86_64)        ZIG_ARCH="x86_64-macos" ;;
    *) echo "Unsupported macOS architecture: $(uname -m)" >&2; exit 1 ;;
esac

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsSL "https://ziglang.org/download/index.json" -o "$TMP_DIR/index.json"

READ_META() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - "$TMP_DIR/index.json" "$ZIG_ARCH" "${ZIG_VERSION:-}" <<'PY'
import json, os, sys
data = json.load(open(sys.argv[1]))
arch, pin = sys.argv[2], sys.argv[3]
if pin:
    ver = pin
else:
    vers = sorted([k for k in data if k.startswith("0.16.") and "." in k],
                  key=lambda s: [int(x) for x in s.split(".") if x.isdigit()], reverse=True)
    if not vers:
        raise SystemExit("No 0.16.x entry found")
    ver = vers[0]
info = data[ver][arch]
print(ver, info["tarball"], info["shasum"])
PY
    elif command -v jq >/dev/null 2>&1; then
        jq -r --arg a "$ZIG_ARCH" --arg p "${ZIG_VERSION:-}" '
          (if $p != "" then $p else ([keys[] | select(startswith("0.16."))] | sort | last) end) as $v |
          "\($v) \(.[$v][$a].tarball) \(.[$v][$a].shasum)"
        ' "$TMP_DIR/index.json"
    else
        echo "Need python3 or jq to parse index.json safely" >&2; exit 1
    fi
}

read -r VER TARBALL SHA <<< "$(READ_META)"
curl -fL "$TARBALL" -o "$TMP_DIR/zig.tar.xz"
echo "$SHA  $TMP_DIR/zig.tar.xz" | shasum -a 256 -c -

rm -rf "$HOME/.local/zig"
mkdir -p "$HOME/.local/zig" "$HOME/.local/bin"
tar -xf "$TMP_DIR/zig.tar.xz" --strip-components=1 -C "$HOME/.local/zig"
ln -sf "$HOME/.local/zig/zig" "$HOME/.local/bin/zig"

# Clear quarantine bit if macOS Gatekeeper tagged the download
xattr -dr com.apple.quarantine "$HOME/.local/zig" 2>/dev/null || true

for rc in "$HOME/.zshrc" "$HOME/.bash_profile"; do
    touch "$rc"
    grep -qF '$HOME/.local/bin' "$rc" || printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
done
export PATH="$HOME/.local/bin:$PATH"
zig version
```

---

## Step 3: Linux & WSL2 (`x86_64-linux` / `aarch64-linux`)

> [!IMPORTANT]
> Distro repositories (`apt`, `dnf`, `yum`) almost always lag on older Zig releases (`0.11`–`0.13`). Prefer the official `ziglang.org` `.tar.xz` (**Option A**) or modern rolling toolchains (**Option B**) unless you verify the repo provides `0.16.0+`.

### WSL2 Pre-check (avoid calling Windows `zig.exe`)

Inside WSL2, run `which -a zig`. Never confuse `/mnt/c/.../zig.exe` with native Linux ELF `zig`: building Linux targets, `.so` libraries, or running `zig cc` inside WSL expects native Linux binaries inside `$HOME/.local/bin`.

### Option A: Official `.tar.xz` + strict `sha256sum` (zero `sudo`, distro-agnostic)

Ensure `curl`, `tar`, and `xz` exist first (on minimal Alpine/Debian/Docker images without `xz`, install `xz-utils` / `xz`):

```sh
set -euo pipefail

case "$(uname -m)" in
    x86_64|amd64)  ZIG_ARCH="x86_64-linux" ;;
    aarch64|arm64) ZIG_ARCH="aarch64-linux" ;;
    *) echo "Unsupported Linux architecture: $(uname -m)" >&2; exit 1 ;;
esac

command -v xz >/dev/null 2>&1 || {
    echo "Missing 'xz' decompressor. Install xz-utils (Debian/Ubuntu), xz (Fedora/Arch/Alpine) first." >&2
    exit 1
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsSL "https://ziglang.org/download/index.json" -o "$TMP_DIR/index.json"

READ_META() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - "$TMP_DIR/index.json" "$ZIG_ARCH" "${ZIG_VERSION:-}" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
arch, pin = sys.argv[2], sys.argv[3]
ver = pin or sorted([k for k in data if k.startswith("0.16.") and "." in k],
                    key=lambda s: [int(x) for x in s.split(".") if x.isdigit()], reverse=True)[0]
info = data[ver][arch]
print(ver, info["tarball"], info["shasum"])
PY
    elif command -v jq >/dev/null 2>&1; then
        jq -r --arg a "$ZIG_ARCH" --arg p "${ZIG_VERSION:-}" '
          (if $p != "" then $p else ([keys[] | select(startswith("0.16."))] | sort | last) end) as $v |
          "\($v) \(.[$v][$a].tarball) \(.[$v][$a].shasum)"
        ' "$TMP_DIR/index.json"
    elif command -v node >/dev/null 2>&1; then
        node -e '
          const fs=require("fs"), data=JSON.parse(fs.readFileSync(process.argv[1],"utf8"));
          const arch=process.argv[2], pin=process.argv[3];
          const ver=pin || Object.keys(data).filter(k=>k.startsWith("0.16.")).sort().pop();
          console.log(ver, data[ver][arch].tarball, data[ver][arch].shasum);
        ' "$TMP_DIR/index.json" "$ZIG_ARCH" "${ZIG_VERSION:-}"
    else
        echo "Install python3, jq, or node to parse ziglang.org download metadata." >&2; exit 1
    fi
}

read -r VER TARBALL SHA <<< "$(READ_META)"
curl -fL "$TARBALL" -o "$TMP_DIR/zig.tar.xz"
echo "$SHA  $TMP_DIR/zig.tar.xz" | sha256sum -c -

rm -rf "$HOME/.local/zig"
mkdir -p "$HOME/.local/zig" "$HOME/.local/bin"
tar -xf "$TMP_DIR/zig.tar.xz" --strip-components=1 -C "$HOME/.local/zig"
ln -sf "$HOME/.local/zig/zig" "$HOME/.local/bin/zig"

for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
    touch "$rc"
    grep -qF '$HOME/.local/bin' "$rc" || printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
done
export PATH="$HOME/.local/bin:$PATH"
zig version
```

### Option B: Modern version / package managers (pin exact `0.16.0`!)

Pre-1.0 Zig releases (`0.14`, `0.15`, `0.16`) change stdlib APIs frequently. Pin `0.16.0` in `.zigversion`, `mise.toml`, or `.tool-versions` (and CI `mlugg/setup-zig@v2`) so upgrades never break teammates silently:

- **zvm**: `zvm install 0.16.0 && zvm use 0.16.0`
- **mise**: `mise use -g zig@0.16.0` (or commit `mise.toml`)
- **asdf**: `asdf plugin add zig && asdf install zig 0.16.0 && asdf set zig 0.16.0`
- **Arch Linux**: `sudo pacman -Syu zig`
- **Nix**: `nix profile install nixpkgs#zig`
- **Snap**: `sudo snap install zig --classic --beta`

Always run `zig version` immediately afterwards to confirm `0.16.0+`.

---

## Step 4: Mandatory Verification Gate

Run all three checks before declaring Zig installed:

```sh
zig version
zig cc --version
```

Compile smoke test (create in temp dir and delete immediately):

**POSIX (`sh`):**
```sh
TMP_SMOKE="$(mktemp -d)"
printf 'const std = @import("std");\ntest "ok" { try std.testing.expectEqual(@as(i32, 4), 2 + 2); }\n' > "$TMP_SMOKE/smoke.zig"
zig test "$TMP_SMOKE/smoke.zig"
rm -rf "$TMP_SMOKE"
```

**Windows (PowerShell):**
```powershell
$smoke = Join-Path $env:TEMP "zig-smoke.zig"
'const std = @import("std"); test "ok" { try std.testing.expectEqual(@as(i32, 4), 2 + 2); }' | Set-Content $smoke
zig test $smoke
Remove-Item $smoke -Force
```

If inside a `zig-anything` repo, also run:
```sh
zig-anything doctor
```

---

## Step 5: Troubleshooting & Agent Guardrails

1. **SHA-256 verification fails closed**: Never remove checksum comparison or extract a corrupt download; retry download or inspect proxy/mirror URLs.
2. **Stale `zig` shadowing on `PATH`**: Run `Get-Command -All zig` (Windows) or `which -a zig` (macOS/Linux). Prepend `$HOME/.local/bin` (POSIX) or `$env:LOCALAPPDATA\Programs\zig` (Windows) **before** distro or older Scoop/Brew folders.
3. **Subshell `PATH` isolation for agents**: Updating `~/.zshrc`, `~/.bashrc`, or User Registry `Path` persists across future logins, **not** automatically across separate non-interactive subshells spawned inside an active agent session. When a subsequent tool invocation spawns a fresh shell without reloading profile RC files, prepend the install directory explicitly in that command (`export PATH="$HOME/.local/bin:$PATH"` or `$env:PATH = "$env:LOCALAPPDATA\Programs\zig;$env:PATH"`).
4. **Corporate TLS / proxy environments**: Keep HTTPS verification intact; configure `HTTPS_PROXY` / system trust stores cleanly if downloads fail behind TLS inspection rather than disabling certificate verification.
