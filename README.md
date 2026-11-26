# Xiangqi — bản iPhone (PWA)

Ứng dụng giải thế cờ tướng chạy offline, dùng engine [Pikafish](https://github.com/official-pikafish/Pikafish) biên dịch sang WebAssembly.

**Cài lên iPhone:** mở trang bằng Safari → nút Chia sẻ → *Thêm vào Màn hình chính*.
Lần mở đầu tải khoảng 50MB (mạng NNUE), sau đó chạy offline.

## Mã nguồn

Thư mục này là bản đã build. Phần liên quan tới Pikafish (GPL-3.0) nằm trong `source/`:

- `source/build-engine.sh` — script build, target `wasm` (Emscripten): cờ biên dịch và hai chỗ vá nhỏ vào mã Pikafish
  (`uci.cpp` đọc lệnh từ hàng đợi thay cho `std::cin`; `misc.h` bật `u128` trên wasm32).
- `source/io.cpp` — hàng đợi lệnh UCI giữa JavaScript và Pikafish.
- `engine/worker.js` — Web Worker chạy engine.
- Mã Pikafish: commit `4c17cee11f888ae1d48a9494f2e2239f019f0a1f` của https://github.com/official-pikafish/Pikafish

`sw.js` thêm header COOP/COEP (GitHub Pages không cho đặt header) để trang được cross-origin isolated,
điều kiện để Pikafish chạy đa luồng bằng SharedArrayBuffer.

Thư viện giao diện: xiangqi.js (BSD-2), xiangqiboard.js (MIT), quân cờ Wikimedia.
