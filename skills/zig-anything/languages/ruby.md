# Ruby, Java, Kotlin, PHP, C#, PowerShell, Swift -> Zig 0.16

Short reference summary for the remaining 7 source languages supported by `zig-anything`:
- **Ruby** (`ruby.md`): floor division (`@divFloor`/`@mod`), `Symbol` vs `String`, ordered `Hash` (`std.StringArrayHashMap`), Fiddle C-ABI bridge.
- **Java / Kotlin** (`java.md`, `kotlin.md`): UTF-16 `String.length()`, signed 32/64-bit wrapping (`+%`, `*%`), nullables (`?T`), C-ABI/JNI JSON bridge.
- **PHP** (`php.md`): PHP `ext-ffi` C-ABI wrapper (`php/<name>.php`), associative arrays vs lists (`ArrayHashMap`), loose `==` vs strict `===`.
- **C#** (`csharp.md`): P/Invoke C-ABI wrapper (`cs/<Name>.cs`), UTF-16 strings, `checked` vs `unchecked` arithmetic, `Dictionary` ordering.
- **PowerShell** (`powershell.md`): P/Invoke wrapper (`ps/<name>.ps1`) + `enable`/`disable`, case-insensitive string ops (`std.ascii.eqlIgnoreCase`), `5 / 2 == 2.5` (`f64`).
- **Swift** (`swift.md`): C module map + `swift/<Name>.swift`, integer overflow traps (`std.math.add`/`mul`), grapheme cluster counting, shortest round-trip `f64` formatting.
