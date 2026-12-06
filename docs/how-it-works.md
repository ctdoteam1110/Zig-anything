# How `zig-anything` Works

```
profile ──> analyze ──> bridge ──> record ──> src/port.zig ──> diff ──> bench ──> shadow ──> gate
```

1. **Analyze (`analyze`)**: Scans source units, builds an SCC-compressed dependency wave graph, detects 36 semantic risks with `file:line`, evaluates Zig stdlib/package fits, and ranks `start_here` units without using LLM tokens.
2. **Bridge (`bridge`)**: Scaffolds a Zig 0.16 package under `<repo>/zig/<unit>-zig/` with `build.zig`, `build.zig.zon`, generated `src/ffi.zig`, host wrapper (`index.cjs` WASM loader for TS/JS; `ctypes` DLL/SO loader for Python; C header + C-ABI exports for C/Go/others), and typed stubs in `src/port.zig`.
3. **Record (`record`)**: Runs the original code twice across edge-case traps (empty strings, Unicode Turks/German `ß`/ZWJ/emoji, `-0`, `NaN`, `Infinity`, `1e21`, int bounds) and custom `--inputs`, capturing return values, error classes/messages, post-call `args_after`, and `stdout`. Saves `cases.jsonl` and FNV-1a fingerprints in `recorded-from.json`.
4. **Port & Diff (`build`, `diff`, `fuzz`, `bench`)**: You or your agent edit ONLY `src/port.zig`. `diff` replays every case against the compiled Zig artifact and groups mismatches by stable FNV-1a IDs. `fuzz` tests unseen inputs from a seed. `bench` measures original vs Zig speed.
5. **Gate (`gate`)**: Runs all 14 checks (`fmt`, `build`, `tests`, `stubs`, `unsafe`, `literals`, `spawns`, `runtime`, `recording`, `error-paths`, `behavior`, `accepted-diffs`, `size`, `held-out`).
6. **Whole Apps (`app`) & Spec-First (`new`, `spec`)**: Incrementally replace a CLI/server behind `zig/app` until `obligations --check` clears and `app lift` produces a standalone Zig binary.
