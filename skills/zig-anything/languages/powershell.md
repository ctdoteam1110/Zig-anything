# PowerShell -> Zig 0.16

- **Bridge**: C-ABI shared library + P/Invoke wrapper (`ps/<name>.ps1`). Supports `zig-anything enable` / `disable` dot-sourcing at the bottom of the original `.psm1`/`.ps1`.
- **Case insensitivity**: `-eq`, `-like`, `-match`, `-contains`, `switch`, and hashtable keys are case-insensitive (`std.ascii.eqlIgnoreCase`).
- **Conversions & pipeline**: `5 / 2` is `2.5` (`f64`), `[int]2.5` is banker's rounding (`2`), and uncaptured expressions enter the pipeline.
- **Note**: Most PowerShell CLI latency comes from `pwsh` startup (~250–450 ms); port inner loops or keep a persistent host process.
