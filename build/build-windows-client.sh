#!/bin/bash
# Cross-compiles the SDL3 FreeRDP client for Windows with llvm-mingw
# (clang, libc++, UCRT), inside a Debian container:
#
#   build-windows-client.sh <kit dir> <sources dir> <output dir> <x86_64|aarch64>
#
# HOST=1 builds the Windows host instead: FreeRDP's shadow server
# (freerdp-shadow-cli, DXGI capture, AV1 with libaom), freerdp-shadow-service,
# which runs it as SYSTEM on the console session (logon and lock screens,
# UAC, Ctrl+Alt+Del), and winpr-hash, from freerdp_host: our FreeRDP release
# with the Windows shadow work (FreeRDP#13931-#13935), and a client's camera as
# the virtual camera "FreeRDP Camera" (freerdp-shadow-camera-source.dll). The
# result is then <output dir>/freerdp-host-<version>-windows-<arch>.zip.
#
# One toolchain covers both architectures; aarch64 is native Windows on
# ARM64 (GCC's mingw-w64 has no aarch64 target). Every library is built
# from sources.lock and linked statically, together with libc++ and
# libunwind, so the client is one .exe that needs only Windows' own DLLs.
# The result is <output dir>/sdl3-freerdp-<version>-windows-<arch>.zip. It
# redirects the local camera (MS-RDPECAM, Media Foundation).
set -Eeuo pipefail

KIT=$1
SOURCES=$2
OUT=$3
ARCH=$4
WORK=/work
STAGE=$WORK/stage
# TLS for both Windows builds, the client and the host, on both architectures: OpenSSL, which
# RDP's UDP needs (FreeRDP builds WITH_RDPEUDP with OpenSSL only). This one line set to libressl
# builds both with LibreSSL again, as before 2026-11-30, with UDP off; the checks follow it
# (sources.lock has no libressl line since 2026-12-12: restore its 4.4.1 line from git first)
WIN_TLS=openssl

# a stock image: the tools are not in it yet (build/builder.sh)
[ -n "${KIT_TOOLS:-}" ] || "$KIT/build/tools.sh" "$KIT" windows

# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"
# shellcheck source=build/quic.sh
. "$KIT/build/quic.sh"
# the compiler is behind the CMake toolchain file: name it for the stamps
TOOLCHAIN_ID="llvm-mingw ${VERSION[llvm_mingw]}"
mkdir -p "$OUT"

if ! built llvm_mingw; then
    unpack llvm_mingw > /dev/null
    stamp llvm_mingw
fi
# the toolchain files expect it at /llvm-mingw
ln -sfn "$WORK/src/llvm_mingw" /llvm-mingw
TC=$KIT/build/windows/llvm-mingw-$ARCH.cmake
CROSS=(-DCMAKE_TOOLCHAIN_FILE="$TC")
# pkg-config must see the Windows libraries only, never the container's
export PKG_CONFIG_LIBDIR=$DEPS/lib/pkgconfig
unset PKG_CONFIG_PATH

cmake_dep zlib "${CROSS[@]}" -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=OFF

# Both install libcrypto.a, libssl.a and openssl/*.h into $DEPS: the one built here drops the
# other's stamp, so a switch back builds that one again over it
if [ "$WIN_TLS" = libressl ]; then
    rm -f "$WORK/stamp/openssl"
    # clang >= 23 brings its own <endian.h>: LibreSSL then skips its Windows
    # fallback, so the probe is forced off. On ARM64 Windows (LLP64) LibreSSL's
    # aarch64 bignum assembly assumes 64-bit BN_ULONG and breaks TLS: no asm
    LIBRESSL_ARCH=()
    if [ "$ARCH" = aarch64 ]; then
        LIBRESSL_ARCH=(-DCMAKE_C_FLAGS=-DOPENSSL_NO_ASM)
    fi
    cmake_dep libressl "${CROSS[@]}" -DLIBRESSL_TESTS=OFF -DLIBRESSL_APPS=OFF \
        -DHAVE_ENDIAN_H=OFF "${LIBRESSL_ARCH[@]}"
else
    rm -f "$WORK/stamp/libressl"
    # OpenSSL, static, with the llvm-mingw clang. Its mingw64 target serves both architectures
    # (3.5 has no MinGW ARM64 target): Windows is LLP64 on both, which its SIXTY_FOUR_BIT bignum
    # is, and clang keeps aarch64 under its -m64. Its assembly is x86_64's, so aarch64 builds
    # without (no-asm, as LibreSSL did there). no-module: the legacy provider (MD4, RC4), which
    # WinPR loads by name, is built into libcrypto instead of a legacy.dll found at run time.
    # Where OpenSSL looks at run time (openssl.cnf, which FreeRDP loads, CA certificates,
    # modules) would follow --prefix: /work/deps/..., which Windows takes as \work\deps\... on
    # the current drive, a folder any user may create (CVE-2019-1552), with the host running as
    # SYSTEM. So they point into C:\Windows, which only administrators change; given to make,
    # as Configure would put the prefix before a path that does not start with /
    if ! built openssl; then
        src=$(unpack openssl)
        sslcc=/llvm-mingw/bin/$ARCH-w64-mingw32-clang
        [ ${#LAUNCHER[@]} = 0 ] || sslcc="ccache $sslcc"
        SSL_ARCH=()
        [ "$ARCH" != aarch64 ] || SSL_ARCH=(no-asm)
        (cd "$src" && CC="$sslcc" AR=/llvm-mingw/bin/llvm-ar RANLIB=/llvm-mingw/bin/llvm-ranlib \
             RC=/llvm-mingw/bin/$ARCH-w64-mingw32-windres \
             ./Configure mingw64 "${SSL_ARCH[@]}" no-shared no-module no-tests no-docs no-apps \
                 --prefix="$DEPS" --libdir=lib &&
             make -j"$JOBS" OPENSSLDIR=C:/Windows/OpenSSL ENGINESDIR=C:/Windows/OpenSSL/engines \
                 MODULESDIR=C:/Windows/OpenSSL/modules &&
             make install_sw) > "$WORK/log/openssl.log" 2>&1
        stamp openssl
    fi
fi
# QUIC in the client and the host (build/quic.sh): ngtcp2 with its OpenSSL backend, which LibreSSL
# has not
if [ "$WIN_TLS" = openssl ]; then quic_setup on; else quic_setup off; fi
if [ -n "$QUIC" ]; then
    quic_ngtcp2 "${CROSS[@]}"
    # FreeRDP finds ngtcp2 by pkg-config, which the cross toolchain does not find on its own:
    # the image's, which sees the Windows libraries only (PKG_CONFIG_LIBDIR above)
    QUIC_OPTS+=(-DPKG_CONFIG_EXECUTABLE="$(command -v pkg-config)")
    # the session hub's program (connect by ID), beside the client and beside the server; needs ngtcp2
    QUIC_OPTS+=(-DWITH_SESSION_HUB=ON)
fi
# add_session_hub <package dir>: from the build into the package
add_session_hub() {
    cp "$(find "$STAGE" -name freerdp-session-hub.exe | head -1)" "$1/" ||
        { echo "no freerdp-session-hub.exe in the build (WITH_SESSION_HUB, log/freerdp.log)" >&2; return 1; }
    /llvm-mingw/bin/llvm-strip --strip-debug "$1/freerdp-session-hub.exe"
    "$KIT/build/check-windows.sh" "$1/freerdp-session-hub.exe"
    grep -a -q -F "freerdp-session-hub join <folder>" "$1/freerdp-session-hub.exe" ||
        { echo "freerdp-session-hub.exe: no join in it" >&2; return 1; }
}

# Opus has no runtime NEON detection for MinGW on ARM64; AArch64 always has
# NEON, so it is used unconditionally, as autotools --disable-rtcd does
OPUS_ARCH=()
if [ "$ARCH" = aarch64 ]; then
    OPUS_ARCH=(-DOPUS_MAY_HAVE_NEON=OFF
               "-DCMAKE_C_FLAGS=-DOPUS_ARM_MAY_HAVE_NEON -DOPUS_ARM_MAY_HAVE_NEON_INTR")
fi
cmake_dep opus "${CROSS[@]}" -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF "${OPUS_ARCH[@]}"

if ! built dav1d; then
    src=$(unpack dav1d)
    rm -rf "$WORK/build/dav1d"
    meson setup "$WORK/build/dav1d" "$src" --cross-file "$KIT/build/windows/meson-$ARCH.conf" \
        --prefix="$DEPS" --libdir=lib --buildtype=release --default-library=static \
        -Denable_tools=false -Denable_tests=false > "$WORK/log/dav1d.log" 2>&1
    meson install -C "$WORK/build/dav1d" >> "$WORK/log/dav1d.log" 2>&1
    stamp dav1d
fi

cmake_dep jansson "${CROSS[@]}" -DJANSSON_BUILD_DOCS=OFF -DJANSSON_WITHOUT_TESTS=ON \
    -DJANSSON_EXAMPLES=OFF
cmake_dep freetype "${CROSS[@]}" -DFT_DISABLE_ZLIB=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON \
    -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON
cmake_dep sdl3 "${CROSS[@]}" -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
cmake_dep sdl3_ttf "${CROSS[@]}" -DSDLTTF_VENDORED=OFF -DSDLTTF_HARFBUZZ=OFF \
    -DSDLTTF_PLUTOSVG=OFF -DSDLTTF_SAMPLES=OFF

# libavm, AV2's reference (FreeRDP#13925 decodes with it), with the AVM
# release kit's options: its two ML encoder experiments off, which also keeps
# TensorFlow Lite and what it would download out of the build
# (since 20261030.3 libavm asks an ARM64 Windows CPU what it has with mingw
# too, so the aarch64 build keeps its run-time CPU check)
cmake_dep avm "${CROSS[@]}" -DENABLE_TESTS=0 -DENABLE_EXAMPLES=0 -DENABLE_DOCS=0 -DENABLE_TOOLS=0 \
    -DCONFIG_ML_PART_SPLIT=0 -DCONFIG_DIP_EXT_PRUNING=0

# FFmpeg. The client: its HEVC (and H.264) decoder when Windows has no Media Foundation one
# (the HEVC Video Extensions are not installed: every CI runner, many PCs): the hevc and h264
# decoders and parsers (h264_ffmpeg.c calls av_parser_init) and libswscale, which h264_ffmpeg.c
# includes and calls. The host: the GPU's HEVC encoder through D3D12 Video Encode, the thin
# path, before Media Foundation (Boss Cong, 2026-12-03): the hevc_d3d12va encoder and its
# d3d12va hwcontext alone, no decoder, no swscale. Both: LGPL 2.1 only, nothing GPL or nonfree,
# libavcodec and libavutil, no programs, no other component. Its SIMD assembly stays on (nasm
# on x86_64, NEON on aarch64): the configure summary of what it picked is printed and kept in
# log/ffmpeg.log. Threads: Win32 (requested, so a missing one fails).
FFMPEG_SYSLIBS=
if [ -n "${HOST:-}" ]; then
    # AV1 too (the decided encode order, 2026-12-04: the thin path to the GPU first): av1_d3d12va,
    # before Media Foundation's MFT
    FFMPEG_WHAT=(--disable-swscale --enable-d3d12va --enable-encoder=hevc_d3d12va,av1_d3d12va)
    # HEVC 4:4:4 on the GPU (build/patches/ffmpeg/host/0002-*: Main 4:4:4 through D3D12 Video
    # Encode, which FFmpeg 8.1 lacks): the host's FFmpeg only, the client's has no encoder
    PATCH_SET=host
    FFMPEG_PC=(libavcodec)
else
    # the GPU decodes H.264 and HEVC first (FreeRDP's decoder order, Boss Cong 2026-12-04:
    # D3D11VA, then D3D12VA, then Media Foundation): both hwaccels for both codecs. D3D12VA
    # loads d3d12.dll at run time; nothing GPL or nonfree
    FFMPEG_WHAT=(--enable-swscale --enable-decoder=hevc,h264 --enable-parser=hevc,h264
                 --enable-d3d11va --enable-d3d12va
                 --enable-hwaccel=hevc_d3d11va,hevc_d3d11va2,h264_d3d11va,h264_d3d11va2,hevc_d3d12va,h264_d3d12va)
    FFMPEG_PC=(libavcodec libswscale)
fi
if ! built ffmpeg; then
    src=$(unpack ffmpeg)
    rm -rf "$WORK/build/ffmpeg"
    mkdir -p "$WORK/build/ffmpeg"
    ffcc=/llvm-mingw/bin/$ARCH-w64-mingw32-clang
    [ ${#LAUNCHER[@]} = 0 ] || ffcc="ccache $ffcc"
    (cd "$WORK/build/ffmpeg" &&
        "$src/configure" --prefix="$DEPS" --libdir="$DEPS/lib" \
            --enable-cross-compile --target-os=mingw32 --arch="$ARCH" \
            --cc="$ffcc" --ar=/llvm-mingw/bin/llvm-ar --ranlib=/llvm-mingw/bin/llvm-ranlib \
            --nm=/llvm-mingw/bin/llvm-nm --strip=/llvm-mingw/bin/llvm-strip \
            --enable-static --disable-shared --disable-debug \
            --disable-gpl --disable-version3 --disable-nonfree \
            --disable-everything --disable-programs --disable-doc --disable-network \
            --disable-autodetect --enable-w32threads \
            --disable-avformat --disable-avdevice --disable-avfilter --disable-swresample \
            --enable-avcodec --enable-avutil "${FFMPEG_WHAT[@]}") \
            > "$WORK/log/ffmpeg.log" 2>&1
    # LGPL or nothing: configure names the licence it built for
    if ! grep -qx "License: LGPL version 2.1 or later" "$WORK/log/ffmpeg.log"; then
        echo "ffmpeg: configure did not say LGPL 2.1: $(grep '^License:' "$WORK/log/ffmpeg.log")" >&2
        exit 1
    fi
    # the SIMD it picked, on screen and in the log; none at all is a failure
    grep -E '^(ARCH|x86 assembler|[A-Z0-9 -]+ enabled|threading support) ' "$WORK/log/ffmpeg.log" || true
    case $ARCH in
        x86_64) simd=HAVE_X86ASM ;;
        aarch64) simd=HAVE_NEON ;;
    esac
    grep -q "^#define $simd 1" "$WORK/build/ffmpeg/config.h" ||
        { echo "ffmpeg: built without its SIMD assembly ($simd)" >&2; exit 1; }
    make -C "$WORK/build/ffmpeg" -j"$JOBS" >> "$WORK/log/ffmpeg.log" 2>&1
    make -C "$WORK/build/ffmpeg" install >> "$WORK/log/ffmpeg.log" 2>&1
    stamp ffmpeg
fi
# The host: configure drops an encoder whose headers it misses (llvm-mingw's d3d12video.h must
# have D3D12 Video Encode) without an error; checked on a kept build too
if [ -n "${HOST:-}" ]; then
    grep -q "^#define CONFIG_HEVC_D3D12VA_ENCODER 1" "$WORK/build/ffmpeg/config_components.h" ||
        { echo "ffmpeg: built without the hevc_d3d12va encoder (remove $WORK/stamp/ffmpeg)" >&2; exit 1; }
    grep -q "^#define CONFIG_AV1_D3D12VA_ENCODER 1" "$WORK/build/ffmpeg/config_components.h" ||
        { echo "ffmpeg: built without the av1_d3d12va encoder (remove $WORK/stamp/ffmpeg)" >&2; exit 1; }
    # FreeRDP's D3D12VA slot asks for Main 4:4:4 (AYUV); without the patch it declines 4:4:4,
    # said once, and Kvazaar encodes it: a quiet loss, so a source without the patch fails here
    grep -q "AV_PIX_FMT_VUYX" "$WORK/src/ffmpeg/libavutil/hwcontext_d3d12va.c" ||
        { echo "ffmpeg: hwcontext_d3d12va has no AYUV (host/0002 patch not applied; remove $WORK/stamp/ffmpeg)" >&2; exit 1; }
fi
if [ -z "${HOST:-}" ]; then
    # FreeRDP decodes on the GPU with a D3D11 device context: FFmpeg offers that format
    # (AV_PIX_FMT_D3D11) under hevc_d3d11va but sets it up only with hevc_d3d11va2; with the
    # first alone it hands back D3D11 frames it can't allocate and every HEVC picture fails on
    # a GPU (CI runners have none, so only this check sees it). Checked on a kept build too:
    # the build stamp doesn't follow configure's options
    # The same for H.264, and for D3D12VA (FreeRDP's second hardware decoder; FFmpeg's
    # configure drops one whose headers llvm-mingw lacks without an error)
    for hw in HEVC_D3D11VA HEVC_D3D11VA2 H264_D3D11VA H264_D3D11VA2 HEVC_D3D12VA H264_D3D12VA; do
        grep -q "^#define CONFIG_${hw}_HWACCEL 1" "$WORK/build/ffmpeg/config_components.h" ||
            { echo "ffmpeg: built without the ${hw,,} hwaccel (remove $WORK/stamp/ffmpeg)" >&2; exit 1; }
    done
    # HEVC 4:4:4 on the GPU (build/patches/ffmpeg/0001-*: D3D11VA HEVC RExt, which FFmpeg 8.1
    # lacks): its configure check finds DXVA_PicParams_HEVC_RangeExt in llvm-mingw's dxva.h, or
    # the patch's code is compiled out and FreeRDP, told it is there
    # (-DWITH_FFMPEG_D3D11VA_HEVC444=ON below), would decode every 4:4:4 picture in software
    grep -q "^#define HAVE_DXVA_PICPARAMS_HEVC_RANGEEXT 1" "$WORK/build/ffmpeg/config.h" ||
        { echo "ffmpeg: no D3D11VA HEVC 4:4:4 (patch not applied, or dxva.h lacks DXVA_PicParams_HEVC_RangeExt; remove $WORK/stamp/ffmpeg)" >&2; exit 1; }
fi
# FreeRDP's FindFFmpeg skips pkg-config on Windows: the Windows libraries FFmpeg's own
# need (bcrypt for libavutil's random seed, ...) come from its pkg-config files
FFMPEG_SYSLIBS=$(pkg-config --static --libs-only-l "${FFMPEG_PC[@]}" | tr ' ' '\n' |
    { grep -v -x -E -e '-l(avcodec|swscale|avutil)' -e '' || true; } | sort -u | tr '\n' ' ')
echo "== ffmpeg: Windows libraries ${FFMPEG_SYSLIBS:-none}"

# libusb, the client's USB redirection (MS-RDPEUSB: FreeRDP's urbdrc, /usb:id:<vid>:<pid>), for the
# client only: the host receives no devices on Windows yet. Static, Windows backend: WinUSB by
# default (libusb's windows_common.c), and UsbDk only if a user installed it. Its Windows libraries
# (Cfgmgr32, AdvAPI32, SetupAPI, WinUSB, hid) are loaded at run time (windows_common.h's
# DLL_GET_HANDLE), so check-windows.sh still holds. A device opens only once it is bound to WinUSB
# (Zadig, README); without that the client lists it and logs that it cannot open it. Windows
# hotplug stays at libusb's default, off (1.0.30's --enable-windows-hotplug is new): a device is
# found when the client starts, so one plugged in later needs a new connection
if [ -z "${HOST:-}" ] && ! built libusb; then
    src=$(unpack libusb)
    usbcc=/llvm-mingw/bin/$ARCH-w64-mingw32-clang
    [ ${#LAUNCHER[@]} = 0 ] || usbcc="ccache $usbcc"
    (cd "$src" && CC="$usbcc" AR=/llvm-mingw/bin/llvm-ar RANLIB=/llvm-mingw/bin/llvm-ranlib \
         RC=/llvm-mingw/bin/$ARCH-w64-mingw32-windres CFLAGS=-O2 \
         ./configure --host="$ARCH-w64-mingw32" --prefix="$DEPS" --libdir="$DEPS/lib" \
         --disable-shared --enable-static --disable-examples-build --disable-tests-build &&
         make -j"$JOBS" install) > "$WORK/log/libusb.log" 2>&1
    stamp libusb
fi

# The host's FreeRDP and its AV1 encoder (libaom keeps its decoder: FreeRDP's
# av1.c includes aom_decoder.h whenever libaom is there; dav1d still decodes)
FREERDP=freerdp
WHAT=(-DWITH_CLIENT=ON -DWITH_CLIENT_SDL=ON -DWITH_CLIENT_SDL3=ON -DWITH_CLIENT_SDL2=OFF
      -DWITH_SERVER=OFF -DWITH_GFX_AV2=ON -DWITH_AVM=ON)
if [ -n "${HOST:-}" ]; then
    FREERDP=freerdp_host
    host_source "$FREERDP"
    cmake_dep aom "${CROSS[@]}" -DENABLE_TESTS=OFF -DENABLE_EXAMPLES=OFF -DENABLE_DOCS=OFF \
        -DENABLE_TOOLS=OFF
    # Kvazaar (BSD-3-Clause): HEVC in software in all four modes (4:2:0 and 4:4:4, 8 and 10 bit),
    # for a machine whose GPU has no HEVC encoder (Media Foundation encodes H.264 only); built
    # with llvm-mingw's clang, as Kvazaar's README advises for MinGW
    cmake_dep kvazaar "${CROSS[@]}" -DBUILD_TESTS=OFF -DBUILD_KVAZAAR_BINARY=OFF
    # H.264 (AVC420) from Windows' own Media Foundation encoder (FreeRDP#13970), no
    # OpenH264; CMake calls it experimental. The SDL3 client built along with it
    # decodes H.264 through Media Foundation too: it is only the host test's client
    # (h264-test-client-*.exe), never shipped; the kit's Windows client keeps H.264
    # off, or it would ask Windows' own Remote Desktop for AVC444 by default
    WHAT=(-DWITH_CLIENT=ON -DWITH_CLIENT_SDL=ON -DWITH_CLIENT_SDL3=ON -DWITH_CLIENT_SDL2=OFF
          -DWITH_SERVER=ON -DWITH_SHADOW=ON -DWITH_PROXY=OFF
          -DWITH_PLATFORM_SERVER=OFF -DWITH_SHADOW_WIN_DXGI=ON -DWITH_SHADOW_WIN_SERVICE=ON
          -DWITH_AOM=ON -DWITH_AOM_INTRABC_DV_FIX=ON -DWITH_WINPR_TOOLS=ON -DWITH_GFX_AV2=ON -DWITH_AVM=ON
          -DWITH_MEDIA_FOUNDATION=ON -DWITH_GFX_AZURE=ON -DWITH_KVAZAAR=ON)
    # the virtual camera: a client's camera (MS-RDPECAM) as "FreeRDP Camera" on the host
    # (Windows build 22000 and later; MJPG with Windows' own decoder, H.264 with Media
    # Foundation's), its media source freerdp-shadow-camera-source.dll in the package
    WHAT+=(-DWITH_SHADOW_CAMERA=ON -DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_SERVER=ON)
fi

# FreeRDP: the SDL3 client only, static. Its fonts and icons are compiled
# into the .exe (a resource path would point into this container). zlib's
# static library is named explicitly: zlib 1.3.2 calls it libzs.a, which
# the FindZLIB of Debian 13's CMake (3.31) does not look for. Without the
# deprecated 3.x API, as upstream's scripts/mingw.sh: on Windows its
# freerdp_keyboard_init_ex passes DWORD* as UINT32* and does not compile
# with clang (3.32.2, and master as of the preview).
# A local FreeRDP (SRC_freerdp) keeps its build tree, so Ninja rebuilds
# only what changed; its link reuses the ThinLTO cache (clang's IPO is
# ThinLTO), or LTO=off leaves link-time optimisation out.
if overridden "$FREERDP"; then
    echo "== $FREERDP (local)"
else
    echo "== $FREERDP ${VERSION[$FREERDP]}"
fi
src=$(unpack "$FREERDP")
rm -rf "$STAGE"
overridden "$FREERDP" || rm -rf "$WORK/build/$FREERDP"
DEV=()
if overridden "$FREERDP"; then
    if [ "${LTO:-}" = off ]; then
        DEV=(-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF)
    else
        # the kept build tree remembers an earlier LTO=off: drop it (-U)
        DEV=(-UCMAKE_INTERPROCEDURAL_OPTIMIZATION
             -DCMAKE_EXE_LINKER_FLAGS_RELEASE="-Wl,--thinlto-cache-dir=$WORK/thinlto")
    fi
fi
# The client decodes HEVC 4:2:0 with Media Foundation when Windows has the HEVC Video
# Extensions, else (and HEVC 4:4:4 always) with the LGPL FFmpeg above; a client that names no
# codec prefers HEVC, then AV1, then AV2 (FreeRDP 20261128.5). H.264 comes with both
# decoders but stays off unless asked for (/gfx:AVC420, /gfx:AVC444): offered by default it
# would get AVC444 from Windows' own Remote Desktop (WITH_GFX_H264_DEFAULT=OFF). The host
# keeps its options. test/windows-hevc/inject.cmake adds the CI's HEVC decode test to the
# same build tree, outside "all": the client and its zip do not change with it.
# Camera redirection (MS-RDPECAM): the rdpecam client channel and its Media Foundation backend
# (sys:mf, WITH_RDPECAM_MF, FreeRDP's default on Windows; mfplat.dll, mf.dll and mfreadwrite.dll
# are loaded at run time, so check-windows.sh still passes and the client starts without Media
# Foundation). Its movie and GStreamer backends are off by name: neither would be found (no
# avformat, no GStreamer under /deps), but their options would stay ON in the cache.
EXE_LDFLAGS="-static${FFMPEG_SYSLIBS:+ ${FFMPEG_SYSLIBS% }}"
# The host: HEVC 4:2:0 8-bit on the GPU through D3D12 Video Encode (FFmpeg's hevc_d3d12va),
# then Media Foundation's hardware MFT, then Kvazaar; FFmpeg for that alone (no FFmpeg video
# decoder or audio, no swscale)
CODECS=(-DWITH_FFMPEG=ON -DWITH_DSP_FFMPEG=OFF -DWITH_VIDEO_FFMPEG=OFF -DWITH_SWSCALE=OFF
        -DWITH_HEVC_D3D12VA=ON -DWITH_AV1_D3D12VA=ON)
USB=(-DCHANNEL_URBDRC=OFF)
if [ -z "${HOST:-}" ]; then
    # HEVC decoded on the GPU through D3D11VA (FFmpeg's hevc_d3d11va2 hwaccel; Boss: D3D11VA
    # only, NVDEC parked): FreeRDP's hardware path, and swscale for its NV12/P010 -> planar copy;
    # 4:4:4 too (VUYX/XV30), with the kit's FFmpeg patch, checked above: the build has it (level
    # 3), the GPU's DXVA profiles decide at run time (level 4)
    CODECS=(-DWITH_GFX_AZURE=ON -DWITH_MEDIA_FOUNDATION=ON -DWITH_FFMPEG=ON -DWITH_VIDEO_FFMPEG=ON
            -DWITH_DSP_FFMPEG=OFF -DWITH_SWSCALE=ON -DWITH_FFMPEG_HWACCEL=ON
            -DWITH_FFMPEG_D3D11VA_HEVC444=ON
            -DWITH_GFX_H264_DEFAULT=OFF
            -DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_CLIENT=ON -DWITH_RDPECAM_MOVIE=OFF
            -DWITH_RDPECAM_GSTREAMER=OFF
            -DCMAKE_PROJECT_FreeRDP_INCLUDE="$KIT/test/windows-hevc/inject.cmake")
    # urbdrc's two backends: libusb (the default, a device on WinUSB through Zadig) and usbip
    # (/usb:sys:usbip: a device usbipd-win shares from this computer, its own driver kept)
    USB=(-DCHANNEL_URBDRC=ON -DCHANNEL_URBDRC_CLIENT=ON -DCHANNEL_URBDRC_SERVER=OFF
         -DWITH_URBDRC_USBIP=ON)
fi
# TLS, and RDP's UDP (MS-RDPEUDP and MS-RDPEMT's reliable tunnel, experimental in FreeRDP) with
# OpenSSL: the client has it built in, used only when asked for (/multitransport:udp;
# WITH_RDPEUDP_DEFAULT=OFF), no server side; the host has the server side, offered only with
# /multitransport, which neither the service's install line (README, host-README.txt) nor
# test/windows-host.ps1's service has, so as shipped it opens no UDP port. Each option is named
# ON or OFF, as a kept build tree (a local FreeRDP) remembers the other choice otherwise.
# CMake's FindOpenSSL gives FreeRDP's OPENSSL_LIBRARIES only the two archives on Windows (it
# adds ws2_32 and crypt32 to its imported targets alone), and libcrypto's random numbers come
# from bcrypt (BCryptGenRandom, whose #pragma comment(lib) clang ignores for MinGW): so the
# Windows libraries of OpenSSL's own mingw link line, and bcrypt, are named here
if [ "$WIN_TLS" = openssl ]; then
    TLS=(-DWITH_LIBRESSL=OFF -DOPENSSL_USE_STATIC_LIBS=ON)
    EXE_LDFLAGS="$EXE_LDFLAGS -lws2_32 -lgdi32 -lcrypt32 -lbcrypt"
    if [ -n "${HOST:-}" ]; then
        UDP=(-DWITH_RDPEUDP=ON -DWITH_RDPEUDP_SERVER=ON -DWITH_RDPEUDP_DEFAULT=OFF)
        UDP_CACHE=("WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_SERVER:BOOL=ON" "WITH_RDPEUDP_DEFAULT:BOOL=OFF")
    else
        UDP=(-DWITH_RDPEUDP=ON -DWITH_RDPEUDP_DEFAULT=OFF -DWITH_RDPEUDP_SERVER=OFF)
        UDP_CACHE=("WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_DEFAULT:BOOL=OFF" "WITH_RDPEUDP_SERVER:BOOL=OFF")
    fi
else
    TLS=(-DWITH_LIBRESSL=ON)
    UDP=(-DWITH_RDPEUDP=OFF -DWITH_RDPEUDP_SERVER=OFF)
    UDP_CACHE=("WITH_RDPEUDP:BOOL=OFF")
fi
configure "$WORK/build/$FREERDP" \
    cmake -G Ninja -S "$src" -B "$WORK/build/$FREERDP" "${CROSS[@]}" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/freerdp -DCMAKE_PREFIX_PATH="$DEPS" \
    -DCMAKE_EXE_LINKER_FLAGS="$EXE_LDFLAGS" -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF \
    -DOPENSSL_ROOT_DIR="$DEPS" "${TLS[@]}" "${UDP[@]}" -DZLIB_LIBRARY="$DEPS/lib/libzs.a" \
    "${WHAT[@]}" -DWITH_SDL_LINK_SHARED=OFF -DSDL_USE_COMPILED_RESOURCES=ON \
    -DWITH_SAMPLE=OFF "${CODECS[@]}" \
    -DWITH_OPENH264=OFF -DWITH_GFX_AV1=ON -DWITH_DAV1D=ON -DWITH_OPUS=ON -DWITH_SIMD=ON \
    -DWITH_INTERNAL_MD4=ON -DWITH_INTERNAL_RC4=ON "${USB[@]}" -DUSE_UNWIND=OFF \
    -DWITHOUT_WINPR_3x_DEPRECATED=ON -DWITHOUT_FREERDP_3x_DEPRECATED=ON \
    -DWITH_MANPAGES=OFF "${LAUNCHER[@]}" "${DEV[@]}" "${QUIC_OPTS[@]}" > "$WORK/log/freerdp.log" 2>&1
quic_cache_check "$WORK/build/$FREERDP"
grep -q -e "AV1 decoder: dav1d" -e "configuration kept" "$WORK/log/freerdp.log"
grep -q -e "Found FFmpeg" -e "configuration kept" "$WORK/log/freerdp.log"
# the TLS library chosen above, and UDP as it goes with it (CMake only warns about an option it
# does not know)
if [ "$WIN_TLS" = openssl ]; then
    grep -q -e "Found OpenSSL: .*(found version \"${VERSION[openssl]}\")" -e "configuration kept" \
        "$WORK/log/freerdp.log" ||
        { echo "freerdp: not configured with OpenSSL ${VERSION[openssl]} (log/freerdp.log)" >&2; exit 1; }
fi
for found in "${UDP_CACHE[@]}"; do
    grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "freerdp: no $found in its CMake cache, UDP not as WIN_TLS=$WIN_TLS wants (log/freerdp.log)" >&2; exit 1; }
done
# the host's camera: the shadow server's virtual camera and the rdpecam server channel
if [ -n "${HOST:-}" ]; then
    for found in "WITH_SHADOW_CAMERA:BOOL=ON" "CHANNEL_RDPECAM_SERVER:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no camera (log/freerdp.log)" >&2; exit 1; }
    done
    # HEVC through the GFX channel's Azure extension: D3D12 Video Encode, Media Foundation's
    # hardware MFT, Kvazaar its encoder in software
    for found in "WITH_GFX_AZURE:BOOL=ON" "WITH_KVAZAAR:BOOL=ON" "WITH_HEVC_D3D12VA:BOOL=ON" \
        "WITH_HEVC_MF:BOOL=ON" "WITH_AV1_D3D12VA:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no HEVC (log/freerdp.log)" >&2; exit 1; }
    done
    # Kvazaar found: pkg-config's entry, or the library FreeRDP's Findkvazaar.cmake found without it
    # (a cross build has no pkg-config: next87 round 46570244855 had no KVAZAAR_FOUND to see)
    grep -q -E '^(KVAZAAR_FOUND:INTERNAL=1|KVAZAAR_LIBRARY:FILEPATH=.*kvazaar[^/]*)$' "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: Kvazaar not found in the CMake cache, no HEVC (log/freerdp.log)" >&2; exit 1; }
fi
# the client's camera: the channel and its Media Foundation backend (a FreeRDP without them
# would build no camera: CMake only warns about an option it does not know)
if [ -z "${HOST:-}" ]; then
    for found in "CHANNEL_RDPECAM_CLIENT:BOOL=ON" "WITH_RDPECAM_MF:BOOL=ON" \
        "WITH_RDPECAM_MOVIE:BOOL=OFF" "WITH_RDPECAM_GSTREAMER:BOOL=OFF"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache, no camera (log/freerdp.log)" >&2; exit 1; }
    done
    # USB redirection through our static libusb (CMake only warns about a missing libusb)
    for found in "CHANNEL_URBDRC_CLIENT:BOOL=ON" "LIBUSB_1_LIBRARY:FILEPATH=$DEPS/lib/libusb-1.0.a" \
        "WITH_URBDRC_USBIP:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache, no USB (log/freerdp.log)" >&2; exit 1; }
    done
fi
cmake --build "$WORK/build/$FREERDP" >> "$WORK/log/freerdp.log" 2>&1
DESTDIR=$STAGE cmake --install "$WORK/build/$FREERDP" >> "$WORK/log/freerdp.log" 2>&1
ccache_stats

# --- the host's package: its three programs, licences, manifest, a README
if [ -n "${HOST:-}" ]; then
    NAME=freerdp-host-${VERSION[freerdp_host]}-windows-$ARCH${OVERRIDES:+-local}
    PKG=$WORK/pkg/$NAME
    rm -rf "$WORK/pkg"
    mkdir -p "$PKG/licenses"
    for tool in freerdp-shadow-cli freerdp-shadow-service winpr-hash; do
        f=$(find "$STAGE" -name "$tool.exe" | head -1)
        [ -n "$f" ] || { echo "HOST=1: no $tool.exe in the build" >&2; exit 1; }
        cp "$f" "$PKG/"
        /llvm-mingw/bin/llvm-strip --strip-debug "$PKG/$tool.exe"
        "$KIT/build/check-windows.sh" "$PKG/$tool.exe"
    done
    # UDP is in the server: its /multitransport switch, and the tunnel's own words
    if [ "$WIN_TLS" = openssl ]; then
        grep -a -q -F "Offer clients the UDP multitransport tunnel" "$PKG/freerdp-shadow-cli.exe" &&
            grep -a -q -F "proposing a reliable UDP tunnel" "$PKG/freerdp-shadow-cli.exe" ||
            { echo "HOST=1: no UDP (/multitransport) in freerdp-shadow-cli.exe" >&2; exit 1; }
    fi
    quic_program_check "$PKG/freerdp-shadow-cli.exe"
    # the session hub's helper (rdp-kit-server hub join makes a service of it)
    if [ -n "$QUIC" ]; then
        add_session_hub "$PKG"
        grep -a -q -F -- "--service <log file>" "$PKG/freerdp-session-hub.exe" ||
            { echo "freerdp-session-hub.exe: it can't be a service" >&2; exit 1; }
    fi
    # the camera's media source: Frame Server loads it, where Media Foundation is (mfplat.dll
    # is Windows' own)
    f=$(find "$STAGE" -name "freerdp-shadow-camera-source.dll" | head -1)
    [ -n "$f" ] || { echo "HOST=1: no freerdp-shadow-camera-source.dll in the build" >&2; exit 1; }
    cp "$f" "$PKG/"
    /llvm-mingw/bin/llvm-strip --strip-debug "$PKG/freerdp-shadow-camera-source.dll"
    CHECK_WINDOWS_ALSO=mfplat "$KIT/build/check-windows.sh" "$PKG/freerdp-shadow-camera-source.dll"
    # the GPU's HEVC encoders are in the server: D3D12 Video Encode first (4:2:0 and 4:4:4: its log
    # lines name the form, FreeRDP b0aa82f9d), then Media Foundation (4:2:0; since FreeRDP 03a5cf66e
    # its lines name the form too, as it also makes H.264: "Media Foundation hardware", before
    # Microsoft's software H.264 encoder)
    grep -a -q -F "HEVC %s encoder: D3D12VA %s (hardware)" "$PKG/freerdp-shadow-cli.exe" &&
        { grep -a -q -F "HEVC 4:2:0 encoder: Media Foundation" "$PKG/freerdp-shadow-cli.exe" ||
            grep -a -q -F "%s encoder: Media Foundation %s (hardware)" "$PKG/freerdp-shadow-cli.exe"; } ||
        { echo "HOST=1: no D3D12VA / Media Foundation HEVC encoder in freerdp-shadow-cli.exe" >&2; exit 1; }
    if grep -a -q -F "FREERDP_H264_MF" "$PKG/freerdp-shadow-cli.exe"; then
        echo "HOST=1: H.264 on the GPU through Media Foundation: in freerdp-shadow-cli.exe"
    fi
    licenses "$PKG/licenses" freerdp_host "$WIN_TLS" ${QUIC:+ngtcp2} opus dav1d aom avm kvazaar zlib jansson llvm_mingw
    # FFmpeg's LGPL texts only: its tarball also carries the GPL ones, for code not built here
    mkdir -p "$PKG/licenses/ffmpeg"
    cp "$WORK/src/ffmpeg/LICENSE.md" "$WORK/src/ffmpeg/COPYING.LGPLv2.1" "$PKG/licenses/ffmpeg/"
    cp "$KIT/build/windows/host-README.txt" "$PKG/README.txt"
    {
        echo "FreeRDP's shadow server for Windows ${VERSION[freerdp_host]}, $ARCH, built $(date -u +%F)"
        echo "toolchain: llvm-mingw ${VERSION[llvm_mingw]} (clang, libc++, UCRT)"
        echo
        manifest_kit_line
        manifest_upstream_line
        echo "sources (sources.lock):"
        for name in freerdp_host "$WIN_TLS" ${QUIC:+ngtcp2} opus dav1d aom avm kvazaar ffmpeg zlib jansson llvm_mingw; do
            printf '  %-12s %-10s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
        done
        echo "ffmpeg: LGPL 2.1, the hevc_d3d12va and av1_d3d12va encoders (D3D12 Video Encode; with the kit's HEVC 4:4:4 patch, build/patches/ffmpeg/host/), libavcodec libavutil"
        override_manifest
    } > "$PKG/MANIFEST"
    rm -f "$OUT/$NAME.zip"
    (cd "$WORK/pkg" && zip -qr "$OUT/$NAME.zip" "$NAME")
    (cd "$OUT" && sha256sum "$NAME.zip" > "$NAME.zip.sha256")
    # the H.264 test client (Media Foundation decoder), for test/windows-host.ps1 only
    f=$(find "$STAGE" -name "sdl-freerdp.exe" | head -1)
    [ -n "$f" ] || { echo "HOST=1: no sdl-freerdp.exe (the H.264 test client) in the build" >&2; exit 1; }
    cp "$f" "$OUT/h264-test-client-windows-$ARCH.exe"
    /llvm-mingw/bin/llvm-strip --strip-debug "$OUT/h264-test-client-windows-$ARCH.exe"
    echo "== done: $OUT/$NAME.zip (and $OUT/h264-test-client-windows-$ARCH.exe)"
    exit 0
fi

# --- package: the client, licences, manifest
# a local build says so in its name
NAME=sdl3-freerdp-${VERSION[freerdp]}-windows-$ARCH${OVERRIDES:+-local}
PKG=$WORK/pkg/$NAME
rm -rf "$WORK/pkg"
mkdir -p "$PKG/licenses"
EXE=$(find "$STAGE" -name 'sdl*-freerdp.exe' | head -1)
cp "$EXE" "$PKG/"
/llvm-mingw/bin/llvm-strip --strip-debug "$PKG/$(basename "$EXE")"
# the session hub's program (rdp-kit-client hub starts it)
[ -z "$QUIC" ] || add_session_hub "$PKG"
# the camera's Media Foundation backend is in the client
grep -a -q -F "rdpecam-mf.client" "$PKG/$(basename "$EXE")" ||
    { echo "freerdp: no rdpecam Media Foundation backend in $(basename "$EXE")" >&2; exit 1; }
# and the USB channel (urbdrc with its libusb backend)
grep -a -q -F "com.freerdp.channels.urbdrc.client" "$PKG/$(basename "$EXE")" ||
    { echo "freerdp: no urbdrc (USB) channel in $(basename "$EXE")" >&2; exit 1; }
# and its usbip backend (its "no server" line: only that backend has it)
grep -a -q -F "(is usbipd running?)" "$PKG/$(basename "$EXE")" ||
    { echo "freerdp: no usbip backend for urbdrc in $(basename "$EXE")" >&2; exit 1; }
licenses "$PKG/licenses" freerdp sdl3 sdl3_ttf freetype "$WIN_TLS" ${QUIC:+ngtcp2} opus dav1d avm zlib jansson \
    libusb llvm_mingw
# FFmpeg's LGPL texts only: its tarball also carries the GPL ones, for code not built here
mkdir -p "$PKG/licenses/ffmpeg"
cp "$WORK/src/ffmpeg/LICENSE.md" "$WORK/src/ffmpeg/COPYING.LGPLv2.1" "$PKG/licenses/ffmpeg/"
# shellcheck source=build/launcher.sh
. "$KIT/build/launcher.sh"
add_launcher "$PKG" windows "$ARCH"
{
    echo "$(basename "$EXE") ${VERSION[freerdp]} for Windows $ARCH, built $(date -u +%F)"
    echo "toolchain: llvm-mingw ${VERSION[llvm_mingw]} (clang, libc++, UCRT)"
    echo
    manifest_kit_line
    manifest_upstream_line
    echo "sources (sources.lock):"
    for name in freerdp sdl3 sdl3_ttf freetype "$WIN_TLS" ${QUIC:+ngtcp2} opus dav1d avm ffmpeg zlib jansson libusb llvm_mingw; do
        printf '  %-10s %-8s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
    done
    echo "ffmpeg: LGPL 2.1, the hevc and h264 decoders and parsers (D3D11VA and D3D12VA hwaccels), libavcodec libavutil libswscale"
    echo "$LAUNCHER_MANIFEST"
    override_manifest
    [ "${DEV[0]:-}" != -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF ] || echo "LTO off (local build)"
} > "$PKG/MANIFEST"
"$KIT/build/check-windows.sh" "$PKG/$(basename "$EXE")"
# zip adds to an existing archive: start a new one
rm -f "$OUT/$NAME.zip"
(cd "$WORK/pkg" && zip -qr "$OUT/$NAME.zip" "$NAME")
(cd "$OUT" && sha256sum "$NAME.zip" > "$NAME.zip.sha256")

# the CI's HEVC decode test (test/windows-hevc), from this build tree's own libraries: FreeRDP's
# and FFmpeg's, the ones the client above links. Not in the zip and never released: its own file
# beside it, which kit.yml's windows job leaves out (it uploads dist/*.zip)
cmake --build "$WORK/build/$FREERDP" --target kit-hevc-decode >> "$WORK/log/freerdp.log" 2>&1
cp "$WORK/build/$FREERDP/kit-hevc-decode/kit-hevc-decode.exe" "$OUT/hevc-decode-test-windows-$ARCH.exe"
/llvm-mingw/bin/llvm-strip --strip-debug "$OUT/hevc-decode-test-windows-$ARCH.exe"
echo "== done: $OUT/$NAME.zip (and $OUT/hevc-decode-test-windows-$ARCH.exe, CI only)"
