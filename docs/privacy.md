# Privacy

`zig-anything` runs strictly locally on your machine.
- Zero telemetry, zero analytics, zero remote accounts.
- `analyze`, `bridge`, `record`, `diff`, `gate`, `selftest`, `map`, `obligations`, `app`, and `mcp` never send source code or recordings over the network.
- Use `zig-anything diff --redact` before pasting mismatch reports publicly (replaces inputs and outputs with type, length, and FNV-64 shape hashes).
