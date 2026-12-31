#!/bin/bash
# The helper's own tests, from the FreeRDP the kit has just built, with its compiler and libraries:
#   build-tests.sh windows|macos <out dir>       after build-windows.sh x86_64 / build-macos.sh arm64
set -euo pipefail
KIT=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$2"
OUT=$(cd "$2" && pwd)
CACHE=${KIT_CACHE:-$HOME/.cache/rdp-release-kit}
if [ "$1" = windows ]; then
    WORK=$CACHE/win-x86_64
    ENGINE=${ENGINE:-$(command -v docker || command -v podman)}
    # shellcheck source=build/builder.sh
    . "$KIT/build/builder.sh"
    IMAGE=$(builder debian:13 windows)
    # shellcheck disable=SC2016  # the container's shell expands it
    "$ENGINE" run --rm -v "$WORK":/work:ro -v "$KIT":/kit:ro -v "$OUT":/out -v "$WORK/src/llvm_mingw":/llvm-mingw:ro \
        -e PKG_CONFIG_LIBDIR=/work/deps/lib/pkgconfig "$IMAGE" bash -euc '
        cmake -G Ninja -S /work/src/freerdp/session-hub -B /b -DCMAKE_TOOLCHAIN_FILE=/kit/build/windows/llvm-mingw-x86_64.cmake \
            -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON -DOPENSSL_ROOT_DIR=/work/deps -DOPENSSL_USE_STATIC_LIBS=ON \
            -DCMAKE_FIND_ROOT_PATH=/work/deps -DPKG_CONFIG_EXECUTABLE="$(command -v pkg-config)" \
            -DCMAKE_C_FLAGS=-DNGTCP2_STATICLIB -DCMAKE_EXE_LINKER_FLAGS=-static > /b.log || { tail -20 /b.log; exit 1; }
        ninja -C /b | tail -1
        /llvm-mingw/bin/x86_64-w64-mingw32-clang -O2 -Wall -static -o /out/hub-listen.exe /kit/test/hub-app/listen.c -lws2_32
        cp /b/Test*.exe /out/; chmod a+rw /out/*'
else
    WORK=$CACHE/macos-arm64
    PKG_CONFIG_LIBDIR=$WORK/deps/lib/pkgconfig cmake -G Ninja -S "$WORK/src/freerdp/session-hub" -B "$OUT/build" \
        -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON -DOPENSSL_ROOT_DIR="$WORK/deps" -DOPENSSL_USE_STATIC_LIBS=ON
    ninja -C "$OUT/build" | tail -1
    cp "$OUT"/build/Test* "$OUT/" 2> /dev/null || true
fi
ls "$OUT"
