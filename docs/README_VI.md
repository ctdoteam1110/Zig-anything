# Zig Anything (Tiếng Việt)

**Port ứng dụng sang Zig (0.16+) từng phần một, kiểm chứng hành vi khớp 100% với bản gốc ở mọi bước. Mã nguồn mở MIT, chạy hoàn toàn trên máy bạn.**

> `zig-anything` là bản rewrite thuần Zig 0.16.0 của `erkamyaman/rust-anything`: mục tiêu port là **Zig** (`build.zig`, `src/port.zig`, WebAssembly `wasm32-freestanding` & thư viện động C-ABI), không cần Rust/Cargo.

## Quy trình chuẩn
1. `zig-anything analyze <repo>` — Lập kế hoạch phân rã unit theo wave, phát hiện 36 rủi ro ngữ nghĩa.
2. `zig-anything bridge <repo> <unit>` — Tạo package Zig (`zig/<unit>-zig/`), sinh `src/ffi.zig` và wrapper cho ngôn ngữ gốc (`index.cjs` WASM hoặc `python/<pkg>/__init__.py` ctypes).
3. `zig-anything record <pkg>` — Chạy bản gốc trên các edge cases & traps để lưu `cases.jsonl` + fingerprint `recorded-from.json`.
4. Tự viết hoặc để AI agent viết code Zig sạch vào `src/port.zig`.
5. `zig-anything build <pkg>` -> `zig-anything diff <pkg>` -> `zig-anything bench <pkg>` -> `zig-anything gate <pkg>`.
6. `zig-anything enable <pkg>` (hoặc `app front-door` -> `app wire` -> `app lift` cho toàn bộ app).

## Khắc phục 5 điểm yếu của Zig so với Rust

Xem chi tiết tại [docs/zig-vs-rust.md](zig-vs-rust.md) và playbook cho AI agent tại [skills/zig-anything/zig-engineering.md](../skills/zig-anything/zig-engineering.md):

| Điểm yếu của Zig so với Rust | Phương án xử lý trong `zig-anything` |
| --- | --- |
| **1. Không có Borrow Checker** (use-after-free, dangling pointer, rò rỉ bộ nhớ ở Release) | Dùng `std.testing.allocator` / `std.heap.DebugAllocator(.{})` trong mọi unit test; gom cấp phát theo request/task bằng `ArenaAllocator` + đặt `defer` / `errdefer` ngay dưới dòng cấp phát; chạy `zig-anything fuzz`, `std.testing.fuzz`, `-Dsanitize-c=full`, `-Dsanitize-thread=true`, hoặc ASan via `zig cc`. |
| **2. Chưa lên 1.0 — hay có breaking changes** (`0.14`, `0.15`, `0.16`) | Ghim cứng `0.16.0` trong `.zigversion`, `mise.toml`, CI (`mlugg/setup-zig@v2`) và `zvm` / `mise` / `asdf` (`doctor` tự kiểm tra lệch pin); bọc các API stdlib dễ đổi (`std.Io`, allocator) vào `src/compat.zig`. |
| **3. Hệ sinh thái thư viện còn nhỏ** (ít package sẵn như `crates.io`) | Tận dụng C/C++ interop: gọi thẳng thư viện chín muồi (`SQLite`, `OpenSSL`, `zlib`, `libcurl`, `libuv`, `pcre2`, `libpq`) qua `@cImport` + `build.zig` thay vì viết lại từ đầu (`packages.zig` & `analyze` gợi ý sẵn). |
| **4. Async / Concurrency chưa mạnh bằng Tokio** | Dùng thread pool + queue (`std.Io.Threaded` + `std.Io.Queue` + `std.Io.Group`) cho xử lý song song thông thường; cần I/O đồng thời cao thì dùng `std.Io.Uring` (`io_uring` Linux) / `std.Io.Evented` hoặc bọc `libuv` qua `@cImport`. |
| **5. Không có Trait / Interface chuẩn kiểu Rust** | Dùng `comptime` duck-typing (`anytype` + `@hasDecl`) cho generic lúc biên dịch; dùng `union(enum)` hoặc pattern `{ ptr: *anyopaque, vtable: *const VTable }` (giống `std.mem.Allocator`) cho runtime polymorphism. |

Xem tài liệu tiếng Anh đầy đủ tại [README.md](../README.md).
