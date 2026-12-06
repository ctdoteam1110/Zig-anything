# Go -> Zig 0.16

- **Verification status**: **Scaffolded** (full AST/risk analysis + C-ABI library + generated cgo package `go/<pkg>/<pkg>.go`). Test end-to-end with your Go test suite and C-ABI harness (`zig-anything doctor` checks `go`).
- **Default bridge**: Native dynamic library (`.dll`/`.so`/`.dylib`) plus generated cgo wrapper linking `zig_anything_call` / direct C symbols cleanly.

## Type & Error Mapping

| Go | JSON Wire | Zig 0.16 `src/port.zig` | Notes |
| --- | --- | --- | --- |
| `string` | string | `[]const u8` | Both Go `string` and Zig `[]const u8` are UTF-8 bytes (`len` matches!) |
| `rune` (`int32`) | integer | `i64` / `u21` | Watch `utf8.DecodeRune` invalid-UTF-8 U+FFFD replacement behavior |
| `int` / `int64` | integer | `i64` | Zig checks overflow in Debug/ReleaseSafe; use wrapping if Go relies on 64-bit wrap |
| `float64` | number / `{"$num":...}` | `f64` | Handle `math.IsNaN` / `math.IsInf` |
| `bool` | boolean | `bool` | Exact |
| `[]string`, `[]float64`, `[]int64` | array | `[]const []const u8` / `[]const f64` / `[]const i64` | Notice Go nil slice vs empty slice JSON difference (`null` vs `[]`) |
| `(T, error)` return | `ok` or `err` | `!T` | Return clear Zig error tags mapped to Go `errors.New(...)` |

## Idiomatic Zig 0.16 Example

```zig
const std = @import("std");

pub fn cleanJoinPath(allocator: std.mem.Allocator, parts: []const []const u8) ![]const u8 {
    if (parts.len == 0) return error.EmptyInput;
    var aw: std.Io.Writer.Allocating = .init(allocator);
    for (parts) |seg| {
        const clean = std.mem.trim(u8, seg, "/");
        if (clean.len == 0) continue;
        if (aw.written().len > 0) try aw.writer.writeByte('/');
        try aw.writer.writeAll(clean);
    }
    return try aw.toOwnedSlice();
}

test "cleanJoinPath" {
    const joined = try cleanJoinPath(std.testing.allocator, &.{ "/api/", "/v1/", "users/" });
    defer std.testing.allocator.free(joined);
    try std.testing.expectEqualStrings("api/v1/users", joined);
}
```

## Semantic Traps to Watch

1. **Deferred cleanup vs arenas**: Go relies on garbage collection + `defer`; inside `src/port.zig`, pass `allocator` into unmanaged `std.ArrayList(T)` / `std.StringArrayHashMapUnmanaged` and free scratch buffers with `defer`, or allocate only return values from `allocator` (the FFI layer frees per call on host wrappers).
2. **`nil` vs `[]` slice semantics**: Check how callers treat `nil` slices vs allocated 0-length slices in JSON.
3. **Go two's-complement wrap**: Integer arithmetic in Go wraps silently (`uint32`/`int64`); use `+%` / `-%` / `*%` where algorithms expect wrap-around (checksums, hashing).
4. **Goroutines & channels**: Units tightly coupled to goroutines, channels, `context.Context`, or `reflect` are flagged by `analyze` as `blocked` or `high` risk. Refactor pure compute out first, or plan concurrency with `std.Thread` / `std.Io` in a whole-app ADR (`zig/DECISIONS.md`).
5. **`cgo` boundary overhead**: Single-call `cgo` transitions incur ~50–100ns overhead; batch multi-item workloads with `--batch fn:param` to make Zig beat Go's JIT-free compiled speed.
