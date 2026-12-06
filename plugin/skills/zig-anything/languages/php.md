# PHP -> Zig 0.16

- **Bridge**: C-ABI shared library + PHP `ext-ffi` wrapper (`php/<name>.php`). No `shadow` mode; swap `require` to the generated wrapper after `diff` passes.
- **Arrays**: PHP `array` serves as both indexed list and ordered dictionary (`std.StringArrayHashMap`); preserve key order on JSON serialization.
- **Loose equality & division**: PHP `==` performs type juggling while `===` does not; `5 / 2` yields `2.5` (`f64`), `intdiv` truncates (`@divTrunc`).
- **Kept exports**: Keep functions accepting `Closure` / `callable` or writing top-level constants in a separate PHP file.
