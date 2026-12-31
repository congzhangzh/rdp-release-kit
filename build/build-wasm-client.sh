#!/bin/bash
# Builds the FreeRDP web client (SDL3, WebAssembly) and its page, inside the
# Emscripten container:
#
#   build-wasm-client.sh <kit dir> <sources dir> <output dir>
#
# Every library is built from sources.lock with -pthread (the client shares
# memory between threads) and linked statically. FreeRDP is the preview
# branch with the open Emscripten pull requests; the page is freerdp-web.
# The result is <output dir>/web/, the page ready to serve, and
# <output dir>/freerdp-web-<version>.zip. It redirects the browser's camera
# (MS-RDPECAM, H.264 from WebCodecs), when the user ticks Camera.
#
# PAGE_SRC=<dir> takes the page from a local checkout instead of the pinned
# commit, while the page is being changed (not for releases); a local
# FreeRDP comes the same way, as SRC_freerdp (build/overrides.sh).
set -Eeuo pipefail

KIT=$1
SOURCES=$2
OUT=$3
WORK=/work
# USB redirection in the JSPI client (on) or not at all (off: a local FreeRDP dev loop only)
WEB_USB=${WEB_USB:-on}
case $WEB_USB in on | off) ;; *) echo "WEB_USB: on or off, not '$WEB_USB'" >&2; exit 2 ;; esac

# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"
export CFLAGS="-pthread -O2"
export CXXFLAGS="-pthread -O2"
export LDFLAGS="-pthread"
export PKG_CONFIG_PATH=$DEPS/lib/pkgconfig
export PKG_CONFIG_LIBDIR=$DEPS/lib/pkgconfig
mkdir -p "$OUT"
# ccache wraps the clang that emcc runs, not emcc itself
if [ ${#LAUNCHER[@]} != 0 ]; then
    export EM_COMPILER_WRAPPER=ccache
    LAUNCHER=()
fi

# emcmake points CMake at Emscripten's toolchain
wasm_dep() {
    local name=$1 src
    shift
    built "$name" && return 0
    src=$(unpack "$name")
    overridden "$name" || rm -rf "${WORK:?}/build/$name"
    emcmake cmake -G Ninja -S "$src" -B "$WORK/build/$name" -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$DEPS" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_PREFIX_PATH="$DEPS" \
        -DCMAKE_FIND_ROOT_PATH="$DEPS" -DBUILD_SHARED_LIBS=OFF "$@" > "$WORK/log/$name.log" 2>&1
    cmake --build "$WORK/build/$name" >> "$WORK/log/$name.log" 2>&1
    cmake --install "$WORK/build/$name" >> "$WORK/log/$name.log" 2>&1
    stamp "$name"
}

wasm_dep zlib -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=OFF
# OpenSSL 3.5, static, as in the desktop clients (LibreSSL until 2026-12-12): FreeRDP builds RDP's
# UDP (WITH_RDPEUDP, below) with OpenSSL only. WebAssembly is ILP32, so the generic 32-bit target
# (32-bit bignum words), no assembly. no-async: its fibres need makecontext(), which Emscripten
# lacks; no-dso, no-module: nothing is loaded at run time, the legacy provider (MD4, RC4, which
# WinPR asks for by name) is built into libcrypto; no-secure-memory: no mlock() in a browser;
# no thread pool: libcrypto starts no threads of its own. Random numbers come from
# /dev/urandom, which Emscripten serves from crypto.getRandomValues(). It replaces LibreSSL's
# libcrypto.a, libssl.a and openssl/*.h in $DEPS: LibreSSL's stamp goes, so a switch back builds
# that one again over it
rm -f "$WORK/stamp/libressl"
if ! built openssl; then
    src=$(unpack openssl)
    (cd "$src" && CC=emcc AR=emar RANLIB=emranlib \
         ./Configure linux-generic32 no-asm no-shared no-dso no-module no-async no-afalgeng \
             no-secure-memory no-thread-pool no-default-thread-pool no-tests no-docs no-apps \
             --prefix="$DEPS" --libdir=lib --openssldir=/etc/ssl &&
         make -j"$JOBS" build_libs && make install_sw) > "$WORK/log/openssl.log" 2>&1
    stamp openssl
fi
wasm_dep opus -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF -DOPUS_DISABLE_INTRINSICS=ON
wasm_dep jansson -DJANSSON_BUILD_DOCS=OFF -DJANSSON_WITHOUT_TESTS=ON -DJANSSON_EXAMPLES=OFF
wasm_dep freetype -DFT_DISABLE_ZLIB=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON \
    -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON
wasm_dep sdl3_wasm -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_PTHREADS=ON
wasm_dep sdl3_ttf -DSDLTTF_VENDORED=OFF -DSDLTTF_HARFBUZZ=OFF -DSDLTTF_PLUTOSVG=OFF \
    -DSDLTTF_SAMPLES=OFF

# dav1d decodes AV1 where the browser's WebCodecs cannot
# libavm decoder-only for the browser, as the AVM release kit builds it for wasm;
# AVM_TARGET_CPU=x86 compiles its SSE2-SSE4.1 kernels to WebAssembly SIMD128
# (1.3-1.5x faster decoding than the generic C, bit-exact; libavm 20261030.2)
# (CONFIG_AV2_ENCODER=0; FreeRDP then -DWITH_AVM_ENCODER=OFF): the whole library
# made sdl-freerdp.wasm 10.6 -> 15.9 MB, mostly its encoder. Its two ML encoder
# experiments stay off too (they would pull in TensorFlow Lite). libavm links
# its own avmenc and avmdec whatever ENABLE_EXAMPLES says: they need more than
# Emscripten's default memory; the kit uses the library only
wasm_dep avm -DAVM_TARGET_CPU=x86 -DCONFIG_MULTITHREAD=1 -DCONFIG_AV2_ENCODER=0 \
    -DCMAKE_C_FLAGS="-pthread -O2" -DCMAKE_CXX_FLAGS="-pthread -O2" \
    -DCMAKE_EXE_LINKER_FLAGS="-sINITIAL_MEMORY=67108864 -sALLOW_MEMORY_GROWTH=1" -DENABLE_TESTS=0 \
    -DENABLE_EXAMPLES=0 -DENABLE_DOCS=0 -DENABLE_TOOLS=0 \
    -DCONFIG_ML_PART_SPLIT=0 -DCONFIG_DIP_EXT_PRUNING=0

if ! built dav1d; then
    src=$(unpack dav1d)
    rm -rf "$WORK/build/dav1d"
    meson setup "$WORK/build/dav1d" "$src" --cross-file "$KIT/build/wasm/meson-emscripten.conf" \
        --prefix="$DEPS" --libdir=lib --buildtype=release --default-library=static \
        -Denable_asm=false -Denable_tools=false -Denable_tests=false > "$WORK/log/dav1d.log" 2>&1
    meson install -C "$WORK/build/dav1d" >> "$WORK/log/dav1d.log" 2>&1
    stamp dav1d
fi

# libusb 1.0.30 with its Emscripten backend (WebUSB, emscripten_webusb.cpp: embind and C++20
# coroutines; device calls go to the browser's main thread, proxied from the others), static, with
# -pthread (so _REENTRANT: a worker blocks by proxying, not by Asyncify), for the JSPI client's USB
# (below). It sees only the devices the page already holds (navigator.usb.getDevices()), has no
# hotplug and no isochronous transfers. Built after the other libraries, so none of them finds it
if [ "$WEB_USB" = on ] && ! built libusb; then
    src=$(unpack libusb)
    # its configure links every test with its own "--bind -s ASYNCIFY": embind needs the C++
    # runtime, which emcc as a C linker leaves out, so each test fails ("clock_gettime() is
    # required"); -sDEFAULT_TO_CXX links them as C++ (emcc's own hint). Only its tests see these
    # flags: the client's link is FreeRDP's (JSPI, -lembind below)
    (cd "$src" && LDFLAGS="$LDFLAGS -sDEFAULT_TO_CXX" \
         emconfigure ./configure --host=wasm32-emscripten --prefix="$DEPS" \
         --libdir="$DEPS/lib" --disable-shared --enable-static --disable-examples-build \
         --disable-tests-build && emmake make -j"$JOBS" install) > "$WORK/log/libusb.log" 2>&1
    # its libusb-1.0.pc names its own link flags as libraries ("Libs.private: --bind -s ASYNCIFY",
    # configure.ac:239): FreeRDP's static finder then links "-lASYNCIFY", and Asyncify is not the
    # USB client's way (JSPI). Embind comes with the client's own link (-lembind below)
    sed -i 's/^Libs\.private:.*/Libs.private:/' "$DEPS/lib/pkgconfig/libusb-1.0.pc"
    stamp libusb
fi

# The client runs on the browser's main thread and yields to its event loop
# while it waits (ASYNCIFY); the page starts it with callMain() and calls
# into it with ccall, _malloc, _free and HEAPU8. MODULARIZE: the script
# defines createFreeRDP(), and each call is a new runtime (memory, threads,
# C globals), so the page reconnects with a fresh client instead of a reload
# (freerdp-web 20261024.1 and later; older pages expect the global Module)
echo "== freerdp ${VERSION[freerdp]} (preview)"
src=$(unpack freerdp)
# fresh_tree <build dir>: once per tree, before its first link. A pinned FreeRDP starts from an
# empty tree (ccache keeps the objects); a kept tree configured from another source directory
# (the pin was freerdp_preview until 2026-10-25) is one CMake refuses: start it again
fresh_tree() {
    overridden freerdp || rm -rf "$1"
    grep -qx "CMAKE_HOME_DIRECTORY:INTERNAL=$src" "$1/CMakeCache.txt" 2> /dev/null || rm -rf "$1"
}
# freerdp_tree <build dir> <log name> <usb: on|off> <engine's link flags>: configure, build and
# link the client in that tree.
# FreeRDP with wasm SIMD (Boss Cong 2026-11-19, "A"): its SSE primitives built with -msimd128
# (WinPR reports SSE..SSE4.1 under __wasm_simd128__): bit-exact, ~10.7 ms less per 1440p AV2 frame
# (16->8 narrowing 3.1x, YUV->RGB 1.8x). Needs Safari 16.4 / iOS 16.4, Chrome 91, Firefox 89.
# Camera redirection (MS-RDPECAM): the rdpecam client channel with its "emscripten" backend, the
# browser's camera (getUserMedia) encoded to H.264 by WebCodecs' VideoEncoder, key frames only at
# a stream's start (no V4L, no FFmpeg, nothing more to link); the page's Camera box turns it on.
# USB redirection (MS-RDPEUSB, usb on): FreeRDP's urbdrc client channel over libusb's WebUSB
# backend; the page offers it where navigator.usb exists and the client exports libusb_get_version.
freerdp_tree() {
    local dir=$1 log=$WORK/log/$2.log usb=$3 link=$4 rel='' found
    local usb_flags=(-DCHANNEL_URBDRC=OFF)
    if [ "$usb" = on ]; then
        usb_flags=(-DCHANNEL_URBDRC=ON -DCHANNEL_URBDRC_CLIENT=ON -DCHANNEL_URBDRC_SERVER=OFF)
        # embind for libusb's backend (its own build links with --bind), and -sDEFAULT_TO_CXX
        # with it: these flags reach CMake's check links too (C programs), which embind's C++
        # runtime would otherwise fail one by one ("Could NOT find Threads")
        link="$link -lembind -sDEFAULT_TO_CXX"
        # libusb_get_version exported too, the page's sign that this client has USB (as
        # _camera_emscripten_release is the camera's). Only in the Release link flags: CMake's
        # check programs get CMAKE_EXE_LINKER_FLAGS and have no libusb, so an export there fails
        # every check. They come after the others, and emcc keeps the last -sEXPORTED_FUNCTIONS
        rel="-sEXPORTED_FUNCTIONS=_main,_malloc,_free,_libusb_get_version"
    fi
    # a local FreeRDP keeps ThinLTO's code generation between links: a relink
    # redoes only the changed modules
    if overridden freerdp; then
        rel="-Wl,--thinlto-cache-dir=$WORK/thinlto${2#freerdp}${rel:+ $rel}"
    fi
    local dev=()
    [ -z "$rel" ] || dev=(-DCMAKE_EXE_LINKER_FLAGS_RELEASE="$rel")
    configure "$dir" \
        emcmake cmake -G Ninja -S "$src" -B "$dir" -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_PREFIX_PATH="$DEPS" -DCMAKE_FIND_ROOT_PATH="$DEPS" -DBUILD_SHARED_LIBS=OFF \
        -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON -DWITH_LIBRESSL=OFF \
        -DWITH_INTERNAL_MD4=ON -DWITH_INTERNAL_RC4=ON \
        -DWITH_RDPEUDP=ON -DWITH_RDPEUDP_DEFAULT=OFF -DWITH_RDPEUDP_SERVER=OFF \
        -DWITH_CLIENT_SDL=ON -DWITH_CLIENT_SDL3=ON -DWITH_CLIENT_SDL2=OFF \
        -DWITH_SDL_LINK_SHARED=OFF -DWITH_SDL_IMAGE_DIALOGS=OFF \
        -DWITHOUT_WINPR_3x_DEPRECATED=ON -DWITHOUT_FREERDP_3x_DEPRECATED=ON \
        -DWITH_SERVER=OFF -DWITH_SHADOW=OFF -DWITH_PROXY=OFF -DWITH_SAMPLE=OFF \
        -DWITH_PLATFORM_SERVER=OFF -DWITH_X11=OFF -DWITH_WAYLAND=OFF -DWITH_ALSA=OFF \
        -DWITH_PULSE=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF -DWITH_PCSC=OFF -DWITH_KRB5=OFF \
        -DWITH_FUSE=OFF -DWITH_SYSTEMD=OFF -DWITH_FFMPEG=OFF -DWITH_SWSCALE=OFF \
        -DWITH_DSP_FFMPEG=OFF -DWITH_OPENH264=OFF "${usb_flags[@]}" -DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_CLIENT=ON \
        -DWITH_SIMD=ON -DWITH_AVX2=OFF -DWITH_MANPAGES=OFF -DWITH_TIMEZONE_ICU=OFF -DWITH_UNICODE_BUILTIN=ON \
        -DUSE_UNWIND=OFF -DWITH_OPUS=ON -DWITH_GFX_AV1=ON -DWITH_DAV1D=ON -DWITH_GFX_AZURE=ON \
        -DWITH_GFX_AV2=ON -DWITH_AVM=ON -DWITH_AVM_ENCODER=OFF \
        -DCMAKE_C_FLAGS="-pthread -O2 -msimd128" -DCMAKE_CXX_FLAGS="-pthread -O2 -msimd128" \
        -DCMAKE_EXE_LINKER_FLAGS="-pthread -msimd128 $link \
-sALLOW_MEMORY_GROWTH=1 -sINITIAL_MEMORY=134217728 -sMAXIMUM_MEMORY=1073741824 \
-sSTACK_SIZE=1048576 -sPTHREAD_POOL_SIZE=32 -sWEBSOCKET_SUBPROTOCOL=binary \
-sENVIRONMENT=web,worker -sINVOKE_RUN=0 -sEXIT_RUNTIME=1 -sFORCE_FILESYSTEM=1 \
-sMODULARIZE=1 -sEXPORT_NAME=createFreeRDP --post-js=$KIT/build/wasm/sockfs-datagram.js \
-sEXPORTED_RUNTIME_METHODS=callMain,FS,ENV,ccall,HEAPU8 -sEXPORTED_FUNCTIONS=_main,_malloc,_free" \
        "${dev[@]}" >> "$log" 2>&1
    grep -q -e "AV1 decoder: dav1d" -e "configuration kept" "$log"
    # the channels in the CMake cache (CMake only warns about an option it does not know)
    local want=("CHANNEL_RDPECAM:BOOL=ON" "CHANNEL_RDPECAM_CLIENT:BOOL=ON"
                "WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_DEFAULT:BOOL=OFF" "WITH_LIBRESSL:BOOL=OFF")
    [ "$usb" = off ] ||
        want+=("CHANNEL_URBDRC_CLIENT:BOOL=ON" "LIBUSB_1_LIBRARY:FILEPATH=$DEPS/lib/libusb-1.0.a")
    for found in "${want[@]}"; do
        grep -q -x -F "$found" "$dir/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache (log/$2.log)" >&2; exit 1; }
    done
    cmake --build "$dir" --target sdl3-freerdp >> "$log" 2>&1
    # and the camera's JavaScript side linked in (camera_emscripten.js). A FreeRDP without the
    # emscripten backend stops at configure instead ("libv4l-dev required for
    # CHANNEL_RDPECAM_CLIENT"): this needs fork feature-camera-web (b4f178a86) in the pinned FreeRDP
    grep -q -F "_cam_web_start" "$dir/client/SDL/SDL3/sdl-freerdp.js" ||
        { echo "freerdp: the client has no browser camera (_cam_web_start), log/$2.log" >&2; exit 1; }
    # RDP's UDP in the client, and the page's way to carry it (build/wasm/sockfs-datagram.js)
    grep -a -q -F "RDP-UDP connected" "$dir/client/SDL/SDL3/sdl-freerdp.wasm" ||
        { echo "freerdp: no RDP-UDP in sdl-freerdp.wasm (log/$2.log)" >&2; exit 1; }
    grep -q -F "freerdpSockfsPeer" "$dir/client/SDL/SDL3/sdl-freerdp.js" ||
        { echo "freerdp: the client has no datagram hook (sockfs-datagram.js), log/$2.log" >&2; exit 1; }
    if [ "$usb" = on ]; then
        grep -a -q -F "com.freerdp.channels.urbdrc.client" "$dir/client/SDL/SDL3/sdl-freerdp.wasm" ||
            { echo "freerdp: no urbdrc channel in sdl-freerdp.wasm (log/$2.log)" >&2; exit 1; }
        grep -q -F "_libusb_get_version" "$dir/client/SDL/SDL3/sdl-freerdp.js" ||
            { echo "freerdp: the USB client does not export libusb_get_version (log/$2.log)" >&2; exit 1; }
    fi
}
# Asyncify, which every browser with WebAssembly runs, in dist/wasm/web; JSPI (smaller and
# faster, no Asyncify rewrite, in Chrome 137+ for now) in its jspi/ folder. The page picks one.
# USB is the JSPI client's only (WebUSB is Chromium's, and Chromium has JSPI; Boss Cong
# 2026-11-29 "jspi only", 2026-11-30 "as a feature"), so it has a build tree of its own: the
# static channel table (channels/client/tables.c) and config.h name urbdrc, so the same objects
# would bring urbdrc and libusb into the Asyncify client too. The Asyncify client is built as
# before 2026-11-30. WEB_USB=off (a local FreeRDP dev loop: one tree, half the compiling): both
# links from the one tree and no USB, as before; the MANIFEST says so.
mkdir -p "$WORK/client/jspi"
if [ "$WEB_USB" = on ]; then
    : > "$WORK/log/freerdp.log"
    : > "$WORK/log/freerdp-usb.log"
    fresh_tree "$WORK/build/freerdp"
    fresh_tree "$WORK/build/freerdp-usb"
    freerdp_tree "$WORK/build/freerdp" freerdp off "-sASYNCIFY -sASYNCIFY_STACK_SIZE=131072"
    cp "$WORK/build/freerdp/client/SDL/SDL3/sdl-freerdp."{js,wasm} "$WORK/client/"
    freerdp_tree "$WORK/build/freerdp-usb" freerdp-usb on "-sJSPI"
    cp "$WORK/build/freerdp-usb/client/SDL/SDL3/sdl-freerdp."{js,wasm} "$WORK/client/jspi/"
else
    : > "$WORK/log/freerdp.log"
    fresh_tree "$WORK/build/freerdp"
    freerdp_tree "$WORK/build/freerdp" freerdp off "-sJSPI"
    cp "$WORK/build/freerdp/client/SDL/SDL3/sdl-freerdp."{js,wasm} "$WORK/client/jspi/"
    freerdp_tree "$WORK/build/freerdp" freerdp off "-sASYNCIFY -sASYNCIFY_STACK_SIZE=131072"
    cp "$WORK/build/freerdp/client/SDL/SDL3/sdl-freerdp."{js,wasm} "$WORK/client/"
fi
ccache_stats

# --- hub-seal: what the page needs of the session hub (FreeRDP's session-hub/web/page_seal.c and hub_seal.c): TLS 1.3
# to the hub and to a computer behind it, with the client's own OpenSSL. A FreeRDP from before it has none.
hub=$WORK/src/freerdp/session-hub
rm -f "$WORK/client/hub-seal."{js,wasm}
if [ -f "$hub/web/page_seal.c" ]; then
    emcc -O2 -pthread -Wall -Wno-pthreads-mem-growth -I"$hub" -I"$DEPS/include" \
        "$hub/web/page_seal.c" "$hub/hub_seal.c" "$DEPS/lib/libssl.a" "$DEPS/lib/libcrypto.a" \
        -sALLOW_MEMORY_GROWTH=1 -sINITIAL_MEMORY=33554432 -sMODULARIZE=1 -sEXPORT_NAME=createHubSeal \
        -sENVIRONMENT=web,worker,node -sEXPORTED_FUNCTIONS=_malloc,_free \
        -sEXPORTED_RUNTIME_METHODS=FS,HEAPU8,stringToUTF8,UTF8ToString,lengthBytesUTF8 \
        -o "$WORK/client/hub-seal.js"
fi

# --- the page: freerdp-web's web/ plus the client
if [ -n "${PAGE_SRC:-}" ]; then
    page=$PAGE_SRC
    page_rev=${PAGE_REV:-"local checkout (not pinned)"}
else
    page=$(unpack freerdp_web)
    page_rev=${SHA[freerdp_web]}
fi
NAME=freerdp-web-${VERSION[freerdp]}${OVERRIDES:+-local}
rm -rf "$OUT/web" "$OUT/$NAME.zip"
mkdir -p "$OUT/web/licenses"
cp -r "$page/web/." "$OUT/web/"
rm -rf "$OUT/web/tests"
cp "$WORK/client/sdl-freerdp.js" "$WORK/client/sdl-freerdp.wasm" "$OUT/web/"
if [ -f "$WORK/client/hub-seal.js" ]; then
    cp "$WORK/client/hub-seal.js" "$WORK/client/hub-seal.wasm" "$OUT/web/"
elif [ -f "$OUT/web/hub.js" ]; then
    echo "the page can join a hub (hub.js), but this FreeRDP has no session-hub/web/page_seal.c for it" >&2
    exit 1
fi
mkdir -p "$OUT/web/jspi"
cp "$WORK/client/jspi/sdl-freerdp.js" "$WORK/client/jspi/sdl-freerdp.wasm" "$OUT/web/jspi/"
# what the client loads as files of their own beside it (FREERDP_EMSCRIPTEN_ASSETS): without the
# microphone's worklet every microphone fails to open
for dir in "$OUT/web" "$OUT/web/jspi"; do
    cp "$WORK/src/freerdp/channels/audin/client/emscripten/audin_emscripten_worklet.js" "$dir/"
done
# libusb is in the JSPI client (LGPL 2.1, static), so its licence and its line go with it
WEB_SOURCES=(freerdp sdl3_wasm sdl3_ttf freetype openssl opus dav1d avm zlib jansson)
[ "$WEB_USB" = off ] || WEB_SOURCES+=(libusb)
licenses "$OUT/web/licenses" "${WEB_SOURCES[@]}"
{
    echo "FreeRDP web client (preview), built $(date -u +%F) with $(emcc --version | head -1)"
    echo "page: freerdp-web $page_rev"
    override_manifest
    [ "$WEB_USB" = on ] || echo "usb: off (WEB_USB=off: a local build, not for a release)"
    echo
    manifest_kit_line
    manifest_upstream_line
    echo "sources (sources.lock):"
    for name in "${WEB_SOURCES[@]}"; do
        printf '  %-16s %-9s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
    done
} > "$OUT/web/MANIFEST"
(cd "$OUT/web" && zip -qr "$OUT/$NAME.zip" .)
(cd "$OUT" && sha256sum "$NAME.zip" > "$NAME.zip.sha256")
echo "== done: $OUT/web ($(du -sh --apparent-size "$OUT/web" | cut -f1)), $OUT/$NAME.zip"
