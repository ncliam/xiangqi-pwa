// Ban WebAssembly cua Pikafish: thay std::cin bang hang doi lenh do JS day vao.
//
// main() chay trong pthread rieng (-sPROXY_TO_PTHREAD), nen vong lap UCI duoc phep
// ngu cho lenh moi. Phia JS (worker.js) goi cothe_push() tu luong chinh cua worker,
// ham nay chi khoa mutex trong tich tac roi danh thuc vong lap.

#include <condition_variable>
#include <deque>
#include <mutex>
#include <string>

#include <emscripten/emscripten.h>

namespace {
std::mutex              mtx;
std::condition_variable cv;
std::deque<std::string> lines;
}

namespace Stockfish {

bool wasm_getline(std::string& out) {
    std::unique_lock lock(mtx);
    cv.wait(lock, [] { return !lines.empty(); });
    out = std::move(lines.front());
    lines.pop_front();
    return true;
}

}  // namespace Stockfish

extern "C" EMSCRIPTEN_KEEPALIVE void cothe_push(const char* line) {
    {
        std::lock_guard lock(mtx);
        lines.emplace_back(line);
    }
    cv.notify_one();
}
