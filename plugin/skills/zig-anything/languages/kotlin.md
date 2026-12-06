# Kotlin -> Zig 0.16

- **Bridge**: C-ABI shared library + JVM wrapper (`java/<Name>Zig.java`), compatible with desktop JVM and Android NDK (`zig build -Dtarget=aarch64-linux-android`).
- **Null safety**: Kotlin `T?` maps directly to Zig optionals `?T`.
- **Arithmetic & strings**: Same UTF-16 `String` indexing and signed wrapping arithmetic (`+%`, `-%`, `*%`) as Java.
- **UI**: Jetpack Compose / Android `Activity` / XML UI units stay marked `keep`.
