# PowerShell -> Zig 0.16

- **Verification status**: **Scaffolded** (AST/risk analysis, C-ABI dynamic library + PowerShell module wrapper `powershell/<pkg>.psm1`). Verify `pwsh >= 7.4` with `zig-anything doctor`.
- **Default bridge**: Native `.dll`/`.so`/`.dylib` loaded cleanly via PowerShell `Add-Type` P/Invoke wrapper, exposing pure Zig speed to scripts without recompiling C# helpers every run.

## Type & Error Mapping

| PowerShell | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `[string]` | string | `[]const u8` | PowerShell string comparison (`-eq`, `-like`, `-replace`) is **case-insensitive** by default! |
| `[int]` / `[long]` | integer | `i64` | Check `[int]` vs `[long]` width |
| `[double]` | number / `{"$num":...}` | `f64` | Handles `NaN`, `Infinity`, `-0.0` |
| `[bool]` | boolean | `bool` | Careful with `$null`, empty arrays, and single-element array unwrapping |
| `[string[]]` / `[double[]]` | array | `[]const []const u8` / `[]const f64` | PowerShell unwraps 1-element arrays unless `@(...)` is enforced |
| `throw "..."` / `Write-Error` | `{"err":{...}}` | `return error.RuntimeException;` | Propagate explicitly via error unions |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn containsIgnoreCase(allocator: std.mem.Allocator, haystack: []const u8, needle: []const u8) !bool {
    _ = allocator;
    return std.ascii.indexOfIgnoreCase(haystack, needle) != null; // matches PS default `-match`/`-like` ASCII CI
}

test "containsIgnoreCase" {
    try std.testing.expect(try containsIgnoreCase(std.testing.allocator, "PowerShell", "shell"));
    try std.testing.expect(!try containsIgnoreCase(std.testing.allocator, "PowerShell", "bash"));
}
```

## Semantic Traps to Watch

1. **Case-insensitive by default (`-eq`, `-ne`, `-contains`, `-replace`)**: Almost all PowerShell operators are case-insensitive (`"Foo" -eq "foo"` is `$true`) unless prefixed with `c` (`-ceq`, `-cmatch`). Use `std.ascii.eqlIgnoreCase` / `std.ascii.indexOfIgnoreCase` unless `c`-prefixed!
2. **Pipeline & implicit output capture**: In PowerShell functions, any uncaptured expression (even `[void]` omissions like `$list.Add(x)` or stray strings) becomes part of the function's return array. Inspect AST outputs carefully to avoid extra elements.
3. **1-element array unwrapping**: Returning a 1-item array `[object[]]` from a PowerShell function often collapses to a scalar `T` unless wrapped in `, $arr`. Keep JSON array shape consistent (`[]const ...` vs scalar).
4. **Windows vs POSIX path separators & line endings**: Check whether scripts assume `\` vs `/` or `\r\n` vs `\n` when normalizing string output.
5. **Direct bridging workflow**: `profile` does not instrument PowerShell directly; walk units manually with `analyze` -> `bridge` -> `record` -> `diff` -> `gate` -> `enable`.
