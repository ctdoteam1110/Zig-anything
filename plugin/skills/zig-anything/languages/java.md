# Java -> Zig 0.16

- **Bridge**: C-ABI shared library + generated Java wrapper (`java/<Name>Zig.java`), JNI/JSON call boundary.
- **Strings**: Java `String.length()` counts UTF-16 code units; translate carefully when slicing UTF-8 Zig strings.
- **Arithmetic & division**: Java `/` and `%` truncate toward zero (`@divTrunc`/`@rem`); signed integer arithmetic wraps on overflow (`+%`, `-%`, `*%`).
- **Regex**: `\w`, `\d`, `\s` in `java.util.regex` default to ASCII unless `UNICODE_CHARACTER_CLASS` is enabled.
- **Collections**: `HashMap` / `HashSet` order is unspecified; `LinkedHashMap` preserves insertion order (`std.StringArrayHashMap`).
