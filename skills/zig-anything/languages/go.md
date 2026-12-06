# Go -> Zig 0.16

- **Bridge**: C-ABI dynamic/static library + `include/<pkg>.h` + generated `go/<pkg>/<pkg>.go` cgo wrapper.
- **Errors**: Go `(T, error)` maps to Zig `!T`; return explicit error sets and remember Go comparisons include error message text.
- **Division & shifts**: Go `/` and `%` truncate toward zero, matching Zig `@divTrunc` and `@rem`.
- **Maps**: Go `map` iteration order is deliberately randomized; sort keys before serializing or use `--ignore-key-order` only if approved.
- **Slices & nil**: Go slices have pointer+len+cap and distinguish empty vs nil; map nil slices to empty or optional `?[]const T` cleanly.
