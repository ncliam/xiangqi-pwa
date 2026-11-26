#!/bin/sh
# Build Pikafish tu ma nguon trong third_party/pikafish.
#   android : arm64-universal (tu chon armv8 / armv8-dotprod luc chay), static.
#             binary -> android/app/src/main/jniLibs/arm64-v8a/libpikafish.so
#             NNUE   -> android/app/src/main/assets/engine/pikafish.nnue
#   mac     : apple-silicon, o build/engine-mac/src/ - chi dung cho `npm run dev`
#   wasm    : WebAssembly cho ban iPhone (PWA), o build/pwa-engine/
#
# Ban Pikafish nay KHONG nhung mang NNUE vao binary (file .nnue la du lieu nen zstd,
# nap luc chay tu thu muc lam viec hoac thu muc chua binary), nen phai mang file theo.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TARGET=${1:-android}
REPO="$ROOT/third_party/pikafish"
SRC="$REPO/src"
OUT="$ROOT/build/engine-$TARGET"
JOBS=$(sysctl -n hw.ncpu 2>/dev/null || nproc)

[ -f "$SRC/pikafish.nnue" ] || (cd "$SRC" && make net)

mkdir -p "$OUT"
# Makefile goi ../scripts/net.sh nen phai chep ca repo, khong chi src/
rsync -a --delete --exclude .git --exclude '*.o' "$REPO/" "$OUT/"
cd "$OUT/src"

case "$TARGET" in
  android)
    ANDROID_HOME=${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}
    NDK=$(ls -d "$ANDROID_HOME"/ndk/* | sort -V | tail -1)
    export PATH="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin:$PATH"
    make -j"$JOBS" build ARCH=arm64-universal COMP=ndk
    llvm-strip pikafish
    # Android chi cho exec file nam trong nativeLibraryDir, va chi giai nen file ten lib*.so
    LIBS="$ROOT/android/app/src/main/jniLibs/arm64-v8a"
    ASSETS="$ROOT/android/app/src/main/assets/engine"
    mkdir -p "$LIBS" "$ASSETS"
    cp pikafish "$LIBS/libpikafish.so"
    cp pikafish.nnue "$ASSETS/pikafish.nnue"
    echo "-> $LIBS/libpikafish.so"
    echo "-> $ASSETS/pikafish.nnue"
    ;;
  mac)
    make -j"$JOBS" build ARCH=apple-silicon
    echo "-> $OUT/src/pikafish"
    ;;
  wasm)
    # Cho ban iPhone (PWA). Can Emscripten (brew install emscripten).
    #  - SIMD: dung nhanh SSE4.1 cua Pikafish, Emscripten dich intrinsic SSE sang
    #    wasm simd128 (Safari >= 16.4).
    #  - Threads: pthread tren SharedArrayBuffer, nen trang phai cross-origin
    #    isolated (sw.js tu them COOP/COEP vi GitHub Pages khong cho dat header).
    #  - main() chay trong pthread rieng; std::cin thay bang hang doi o wasm/io.cpp.
    #  - Stack pthread mac dinh cua Emscripten chi 64KB, tim nuoc de quy can nhieu hon.
    WASM_OUT="$ROOT/build/pwa-engine"
    grep -q 'wasm_getline(cmd)' uci.cpp || {
      sed -i '' 's/!getline(std::cin, cmd)/!wasm_getline(cmd)/' uci.cpp
      sed -i '' 's/^namespace Stockfish {$/namespace Stockfish {\
bool wasm_getline(std::string\& out);/' uci.cpp
      grep -q 'wasm_getline(cmd)' uci.cpp || { echo "va uci.cpp that bai" >&2; exit 1; }
    }
    # Bitboard 90 o la u128; clang wasm32 co __int128 du khong phai IS_64BIT
    sed -i '' 's/^#if defined(__GNUC__) && defined(IS_64BIT)$/#if defined(__GNUC__) \&\& (defined(IS_64BIT) || defined(__EMSCRIPTEN__))/' misc.h
    grep -q '__EMSCRIPTEN__' misc.h || { echo "va misc.h that bai" >&2; exit 1; }
    SRCS=$(find . -name '*.cpp' | grep -v -e universal -e temp_builds)
    FLAGS="-std=c++17 -O3 -DNDEBUG -DNO_PREFETCH -DUSE_POPCNT -DUSE_SSE2 -DUSE_SSSE3 -DUSE_SSE41
      -msimd128 -msse4.1 -pthread -fno-exceptions -Wno-deprecated"
    mkdir -p "$WASM_OUT"
    # shellcheck disable=SC2086
    em++ $FLAGS $SRCS "$ROOT/wasm/io.cpp" -o "$WASM_OUT/pikafish.js" \
      -sPROXY_TO_PTHREAD -sEXIT_RUNTIME=0 \
      -sMODULARIZE -sEXPORT_NAME=createPikafish -sENVIRONMENT=worker \
      -sEXPORTED_RUNTIME_METHODS=ccall,FS -sFORCE_FILESYSTEM \
      -sALLOW_MEMORY_GROWTH -sINITIAL_MEMORY=256MB -sMAXIMUM_MEMORY=1GB \
      -sSTACK_SIZE=4MB -sDEFAULT_PTHREAD_STACK_SIZE=8MB -sPTHREAD_POOL_SIZE=4
    cp pikafish.nnue "$ROOT/wasm/worker.js" "$WASM_OUT/"
    ls -la "$WASM_OUT"
    exit 0
    ;;
  *) echo "target khong hop le: $TARGET (android|mac|wasm)" >&2; exit 2 ;;
esac
file pikafish
