# Type Mapping Reference

| Source Type | Zig Port Type (`src/port.zig`) | Notes |
| --- | --- | --- |
| `string` / `str` / `char*` | `[]const u8` | UTF-8 encoded slice; translate UTF-16 offsets when matching JS/Java |
| `number` / `float` / `double` | `f64` | IEEE-754 double; `-0`, `NaN`, `Infinity` preserved losslessly |
| `int` / `int64` / `long` | `i64` | Use `@divFloor` / `@mod` for Python/Ruby |
| `boolean` / `bool` | `bool` | Exact boolean |
| `string[]` / `list[str]` | `[]const []const u8` | Passed via JSON array across bridge |
| `number[]` / `list[float]` | `[]const f64` | Lossless numeric array |
| `int[]` / `list[int]` | `[]const i64` | Exact 64-bit integer slice |
| Arbitrary objects / unions | `std.json.Value` | Preserves dynamic keys and nested structures |
