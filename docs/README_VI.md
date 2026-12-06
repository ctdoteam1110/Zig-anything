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

Xem tài liệu tiếng Anh đầy đủ tại [README.md](../README.md).
