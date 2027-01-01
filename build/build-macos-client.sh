#!/usr/bin/env bash
# Builds the portable SDL3 FreeRDP client for macOS, natively with Apple
# clang (build-macos.sh runs it; it needs bash 4.4+, see there):
#
#   build-macos-client.sh <kit dir> <sources dir> <output dir> <arm64|x86_64>
#
# Each source in sources.lock is checked against its SHA-256, built as a
# static library into $WORK/deps (WORK: ~/.cache/rdp-release-kit/macos-<arch>
# by default) for the one architecture, and FreeRDP's SDL3 client is linked
# against them. The client needs only macOS's own libraries and frameworks.
# The result is <output dir>/sdl3-freerdp-<version>-macos-<arch>.tar.xz with
# the client, the licences of everything inside it and a manifest.
#
# HOST=1 builds the macOS host instead: FreeRDP's shadow server
# (ScreenCaptureKit capture, AV1 with libaom, AV2 with libavm, the sound the
# Mac plays) from freerdp_mac_host, our FreeRDP release with the macOS
# shadow work, as an app: FreeRDP-Shadow.app with a fixed bundle id, signed ad
# hoc (so macOS grants Screen Recording and Accessibility to each build anew: an
# ad hoc signature's identity is the build's hash), a LaunchAgent that starts it
# in the user's session at login, the daemon mode (FreeRDP's freerdp-shadow-agent
# in the same app, a root LaunchDaemon and a LaunchAgent for the login window and
# each session, install-daemon.sh and uninstall-daemon.sh) and a README
# (freerdp-host-<version>-macos-<arch>.zip). The host's camera extension (FreeRDP's
# server/shadow/camera/mac, a CoreMediaIO Camera Extension) is built and unit-tested here but
# not shipped: macOS activates a system extension only when it is Developer ID signed and
# notarized, and this build is signed ad hoc, so the server is built without the camera.
#
# The client is FreeRDP.app (CLIENT_ID below) with bin/sdl-freerdp a shell shim that execs it:
# the camera (MS-RDPECAM, /dvc:rdpecam) needs an app's Info.plist with NSCameraUsageDescription.
set -Eeuo pipefail

KIT=$1
SOURCES=$2
OUT=$3
ARCH=$4
WORK=${WORK:-$HOME/.cache/rdp-release-kit/macos-$ARCH}
STAGE=$WORK/stage
# the bundle ids, our own prefix (the product owner, 2026-11-28: org.freerdp.* is the FreeRDP
# project's): the client's FreeRDP.app, and the host's, moved from org.freerdp.shadow with the
# Developer ID signing (B5a), so users allow it once more only then; its agent is $HOST_ID.agent,
# the plists build/macos/$HOST_ID{,.daemon,.agent}.plist; install-daemon.sh and
# uninstall-daemon.sh remove the old daemon mode's org.freerdp.shadow.{daemon,agent}
HOST_ID=io.github.congzhangzh.freerdp-shadow
CLIENT_ID=io.github.congzhangzh.freerdp
# FreeRDP.app's usage words and the client README's camera paragraph, byte for byte
# (build/macos/make-strings.py writes this file from the product owner's words)
EXPECTED_STRINGS=$KIT/build/macos/expected-strings.txt

if ((BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 404)); then
    echo "build-macos-client.sh needs bash 4.4 or newer (brew install bash)" >&2
    exit 1
fi
case $ARCH in
    arm64 | x86_64) ;;
    *) echo "build-macos-client.sh: unknown architecture $ARCH" >&2; exit 1 ;;
esac
# the tools from Homebrew (build-macos.sh); nasm for dav1d's x86 code
for tool in cmake ninja meson pkg-config $([ "$ARCH" = x86_64 ] && echo nasm); do
    if ! command -v "$tool" > /dev/null; then
        echo "$tool is missing: brew install bash cmake ninja meson nasm pkgconf ccache" >&2
        exit 1
    fi
done

# macOS 12 (Monterey, 2021) as the oldest system: it is the oldest macOS
# that received security updates until recently (to September 2024), it
# runs on every Apple Silicon Mac and on Intel Macs from 2015 on, and
# today's Xcode still targets it. FreeRDP's SDL client needs 10.15 at the
# least (C++17 <filesystem> in libc++). Every object is compiled for it:
# Apple's headers then reject an API that is newer, and the linker warns
# about an object built for a newer macOS (checked below).
MACOS_MIN=12.0
# the host (HOST=1) captures with ScreenCaptureKit (macOS 12.3) and its sound
# with it too (macOS 13)
[ -z "${HOST:-}" ] || MACOS_MIN=13.0
export MACOSX_DEPLOYMENT_TARGET=$MACOS_MIN

# GNU tools lib.sh uses, with the same output. sha256sum is always
# shasum: macOS 14+ has a sha256sum of its own, but its -c passes (exit 0)
# when the checksum line is malformed, a sources.lock typo say; shasum
# fails then, as GNU's does
sha256sum() { shasum -a 256 "$@"; }
command -v nproc > /dev/null || nproc() { sysctl -n hw.logicalcpu; }

# Apple clang, whatever else is on PATH (Homebrew's llvm, say)
export CC=/usr/bin/clang CXX=/usr/bin/clang++
# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"
# shellcheck source=build/quic.sh
. "$KIT/build/quic.sh"
# QUIC in the client and the host (build/quic.sh)
quic_setup on
# the session hub's program (connect by ID), beside the client and in the server's app; needs ngtcp2
[ -z "$QUIC" ] || QUIC_OPTS+=(-DWITH_SESSION_HUB=ON)
mkdir -p "$OUT"

# lib.sh's on_error finds the newest log with GNU find's -printf
on_error() {
    local log
    if [ "$BASH_SUBSHELL" = 0 ]; then
        log=$(stat -f '%m %N' "$WORK"/log/*.log | sort -n | tail -1 | cut -d' ' -f2-)
        echo "failed, the end of $log:" >&2
        tail -30 "$log" >&2
    fi
}

# pkg-config sees $DEPS only, and CMake ignores Homebrew's and MacPorts'
# prefixes (found through PATH): a library installed there must not end
# up in the client, which would then need it on every Mac.
# CMAKE_APPLE_SILICON_PROCESSOR makes CMake treat an Apple Silicon Mac as
# a host of <arch>: x86_64 is then an ordinary build with -arch x86_64,
# not a cross build, and the projects that pick their SIMD code from
# CMAKE_SYSTEM_PROCESSOR (Opus, FreeRDP) pick x86's. An Intel Mac ignores it.
export PKG_CONFIG_LIBDIR=$DEPS/lib/pkgconfig
unset PKG_CONFIG_PATH
MAC=(-DCMAKE_OSX_ARCHITECTURES="$ARCH" -DCMAKE_APPLE_SILICON_PROCESSOR="$ARCH"
     -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN"
     -DCMAKE_IGNORE_PREFIX_PATH="/opt/homebrew;/usr/local;/opt/local"
     -DPKG_CONFIG_EXECUTABLE="$(command -v pkg-config)")
# what compiles the dependencies, for the stamps: Apple clang and the
# architecture (both share $SOURCES, not their work trees)
TOOLCHAIN_ID="$("$CC" --version | head -1) $ARCH macOS $MACOS_MIN"

# zlib and OpenSSL are not CMake projects: -arch and the target name the
# architecture. Code on macOS is always position independent (no -fPIC).
if ! built zlib; then
    src=$(unpack zlib)
    (cd "$src" && CFLAGS="-O2 -arch $ARCH" ./configure --static --prefix="$DEPS" &&
         make -j"$JOBS" install) > "$WORK/log/zlib.log" 2>&1
    stamp zlib
fi

# macOS keeps a CA bundle at /etc/ssl/cert.pem (and its LibreSSL's
# openssl.cnf next to it), the place OpenSSL looks with --openssldir=/etc/ssl,
# as on Linux
if ! built openssl; then
    src=$(unpack openssl)
    (cd "$src" && ./Configure "darwin64-$ARCH-cc" no-shared no-tests no-docs no-apps \
         --prefix="$DEPS" --libdir=lib --openssldir=/etc/ssl && make -j"$JOBS" &&
         make install_sw) > "$WORK/log/openssl.log" 2>&1
    stamp openssl
fi
# QUIC: ngtcp2 with its OpenSSL backend
quic_ngtcp2 "${MAC[@]}"

cmake_dep opus "${MAC[@]}" -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF
cmake_dep jansson "${MAC[@]}" -DJANSSON_BUILD_DOCS=OFF -DJANSSON_WITHOUT_TESTS=ON \
    -DJANSSON_EXAMPLES=OFF
# libavm, AV2's reference (FreeRDP#13925 decodes with it), with the AVM
# release kit's options: its two ML encoder experiments off, which also keeps
# TensorFlow Lite and what it would download out of the build
cmake_dep avm "${MAC[@]}" -DAVM_TARGET_CPU="$ARCH" -DENABLE_TESTS=0 -DENABLE_EXAMPLES=0 \
    -DENABLE_DOCS=0 -DENABLE_TOOLS=0 \
    -DCONFIG_ML_PART_SPLIT=0 -DCONFIG_DIP_EXT_PRUNING=0

# x86_64 on Apple Silicon: a meson cross file names the target (meson has
# no -arch of its own); nasm assembles the x86 code natively or crossed
if ! built dav1d; then
    src=$(unpack dav1d)
    rm -rf "$WORK/build/dav1d"
    CROSS=()
    if [ "$(uname -m)" != "$ARCH" ]; then
        CROSS=(--cross-file "$KIT/build/macos/meson-$ARCH.conf")
    fi
    meson setup "$WORK/build/dav1d" "$src" "${CROSS[@]}" --prefix="$DEPS" --libdir=lib \
        --buildtype=release --default-library=static -Denable_tools=false \
        -Denable_tests=false > "$WORK/log/dav1d.log" 2>&1
    meson install -C "$WORK/build/dav1d" >> "$WORK/log/dav1d.log" 2>&1
    stamp dav1d
fi

# No HVF: FreeType 2.15 turns its HVF driver on when the SDK has Apple's
# libhvf (the macOS 26 SDK does), a recent system library with no plain
# arm64 slice (arm64e only), which the static library does not pass on to
# the client's link either
cmake_dep freetype "${MAC[@]}" -DFT_DISABLE_ZLIB=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON \
    -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_HVF=ON
# no libusb in SDL: in a rebuild ours is there already, static, and SDL stops at it
cmake_dep sdl3 "${MAC[@]}" -DSDL_HIDAPI_LIBUSB=OFF -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
cmake_dep sdl3_ttf "${MAC[@]}" -DSDLTTF_VENDORED=OFF -DSDLTTF_HARFBUZZ=OFF \
    -DSDLTTF_PLUTOSVG=OFF -DSDLTTF_SAMPLES=OFF

# libusb, the client's USB redirection (MS-RDPEUSB: FreeRDP's urbdrc, /usb:id:<vid>:<pid>):
# the library alone, on IOKit; its libusb-1.0.pc names what a static link needs after it
# (libobjc, IOKit, CoreFoundation, Security: system libraries), which FreeRDP's Findlibusb-1.0
# links since FreeRDP c035e3788. An Intel build on Apple Silicon is a cross build for
# autotools (--host), CC the one above. Taking a device from a macOS driver (a USB stick, a
# keyboard, a security key) needs root or Apple's com.apple.vm.device-access entitlement,
# which an ad hoc signature cannot carry: without them only devices no macOS driver holds
# are redirected, and the client logs the others
if [ -z "${HOST:-}" ] && ! built libusb; then
    src=$(unpack libusb)
    LIBUSB_HOST=()
    [ "$ARCH" = "$(uname -m)" ] || LIBUSB_HOST=(--host="${ARCH/arm64/aarch64}-apple-darwin")
    (cd "$src" && CFLAGS="-O2 -arch $ARCH" ./configure "${LIBUSB_HOST[@]}" --prefix="$DEPS" \
         --libdir="$DEPS/lib" --disable-shared --enable-static --disable-examples-build \
         --disable-tests-build && make -j"$JOBS" install) > "$WORK/log/libusb.log" 2>&1
    stamp libusb
fi

# FFmpeg, the client's H.264 and HEVC decoder in software, between VideoToolbox's hardware decoder
# and VideoToolbox's own software decoder (FreeRDP's decode order: hardware first, proven; then
# the software decoders, Apple's last). As on Linux: LGPL 2.1 only, never GPL, nonfree or version
# 3; the two decoders and their parsers alone, static, no programs; libswscale for FreeRDP's
# h264_ffmpeg.c. No VideoToolbox hwaccel (--disable-autodetect): FreeRDP's own VideoToolbox code
# is the hardware decoder. NEON on arm64, nasm on x86_64. The client only: the host decodes nothing
if [ -z "${HOST:-}" ] && ! built ffmpeg; then
    src=$(unpack ffmpeg)
    rm -rf "$WORK/build/ffmpeg"
    mkdir -p "$WORK/build/ffmpeg"
    FFCC=(--cc="$CC")
    [ ${#LAUNCHER[@]} = 0 ] || FFCC=(--cc="ccache $CC")
    FFCROSS=()
    [ "$(uname -m)" = "$ARCH" ] || FFCROSS=(--enable-cross-compile --arch="$ARCH" --target-os=darwin)
    (cd "$WORK/build/ffmpeg" && "$src/configure" --prefix="$DEPS" --libdir="$DEPS/lib" "${FFCC[@]}" \
        "${FFCROSS[@]}" --extra-cflags="-arch $ARCH -mmacosx-version-min=$MACOS_MIN" \
        --extra-ldflags="-arch $ARCH -mmacosx-version-min=$MACOS_MIN" \
        --enable-static --disable-shared --enable-pic \
        --disable-gpl --disable-nonfree --disable-version3 \
        --disable-autodetect --enable-pthreads --disable-everything \
        --disable-programs --disable-doc --disable-network \
        --disable-avformat --disable-avdevice --disable-avfilter --disable-swresample \
        --enable-avcodec --enable-avutil --enable-swscale \
        --enable-decoder=hevc,h264 --enable-parser=hevc,h264) > "$WORK/log/ffmpeg.log" 2>&1
    ffcheck() {  # ffcheck <what> <ERE that a line of configure's summary must match>
        grep -q -E "$2" "$WORK/log/ffmpeg.log" ||
            { echo "ffmpeg: configure does not say $1 (log/ffmpeg.log)" >&2; exit 1; }
    }
    ffcheck "LGPL 2.1" '^License: LGPL version 2\.1 or later$'
    ffcheck pthreads '^threading support +pthreads$'
    case $ARCH in
        x86_64) ffcheck "nasm" '^x86 assembler +nasm$' ;;
        arm64) ffcheck "NEON" '^NEON enabled +yes$' ;;
    esac
    ffsection() { sed -n "/^Enabled $1:\$/,/^\$/p" "$WORK/log/ffmpeg.log" | sed 1d | xargs; }
    [ "$(ffsection decoders)" = "h264 hevc" ] ||
        { echo "ffmpeg: decoders: '$(ffsection decoders)', not h264 and hevc alone (log/ffmpeg.log)" >&2; exit 1; }
    [ -z "$(ffsection encoders)" ] || { echo "ffmpeg: encoders enabled: $(ffsection encoders)" >&2; exit 1; }
    [ -z "$(ffsection hwaccels)" ] || { echo "ffmpeg: hwaccels enabled: $(ffsection hwaccels)" >&2; exit 1; }
    make -C "$WORK/build/ffmpeg" -j"$JOBS" install >> "$WORK/log/ffmpeg.log" 2>&1
    stamp ffmpeg
fi

# FreeRDP: only the SDL3 client, with the Linux client's options where
# macOS has the same choice. Sound plays and the microphone records
# through Core Audio (WITH_MACAUDIO), a system framework, where Linux uses
# PulseAudio. libc++ is part of macOS, so C++ needs no static runtime.
# The native Mac client (MacFreeRDP) stays off; so do CUPS and PC/SC,
# which macOS has as system libraries, as on Linux. JSON must be our
# jansson, never one CMake finds elsewhere. MD4 and RC4 are FreeRDP's own:
# OpenSSL 3 has them only in its legacy provider, and NTLM needs them.
# HOST=1: the shadow server instead of the client, and libaom to encode AV1
# (its decoder stays: FreeRDP's av1.c includes aom_decoder.h with libaom; dav1d
# still decodes), as the Windows host is built
FREERDP=freerdp
# HEVC and H.264: VideoToolbox's hardware decoder, then our FFmpeg (above), then VideoToolbox's
# software decoder; since FreeRDP 20261128.5 a client that names no codec prefers HEVC, then AV1,
# then AV2, and /gfx:HEVC:i420,AVC420 names its own order. libswscale.a needs libavutil.a after
# it: both go at the end of every link line, as on Linux
# The camera (MS-RDPECAM, /dvc:rdpecam): AVFoundation's frames, H.264 from VideoToolbox, no
# FFmpeg; the movie and GStreamer backends off by name, so a Homebrew FFmpeg or GStreamer on
# the machine is never linked
# UDP (MS-RDPEUDP, experimental; needs OpenSSL, which this client has): built in, used only when
# asked for (/multitransport:udp): WITH_RDPEUDP_DEFAULT=OFF (FreeRDP release-20261129.3); no UDP
# server side. The host below has UDP's server side built in (WITH_RDPEUDP_SERVER), offered only
# with /multitransport, which none of its plists has, so as shipped it opens no UDP port
WHAT=(-DWITH_CLIENT=ON -DWITH_CLIENT_SDL=ON -DWITH_CLIENT_SDL3=ON -DWITH_CLIENT_SDL2=OFF
      -DWITH_CLIENT_MAC=OFF -DWITH_SERVER=OFF -DWITH_GFX_AZURE=ON
      -DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_CLIENT=ON -DWITH_APPLE_VIDEOTOOLBOX=ON
      -DWITH_RDPECAM_MOVIE=OFF -DWITH_RDPECAM_GSTREAMER=OFF
      -DWITH_RDPEUDP=ON -DWITH_RDPEUDP_DEFAULT=OFF -DWITH_RDPEUDP_SERVER=OFF
      -DCHANNEL_URBDRC=ON -DCHANNEL_URBDRC_CLIENT=ON
      -DWITH_FFMPEG=ON -DWITH_VIDEO_FFMPEG=ON -DWITH_DSP_FFMPEG=OFF -DWITH_FFMPEG_HWACCEL=OFF
      -DCMAKE_C_STANDARD_LIBRARIES="$DEPS/lib/libavutil.a"
      -DCMAKE_CXX_STANDARD_LIBRARIES="$DEPS/lib/libavutil.a")
if [ -n "${HOST:-}" ]; then
    FREERDP=freerdp_mac_host
    host_source "$FREERDP"
    cmake_dep aom "${MAC[@]}" -DENABLE_TESTS=OFF -DENABLE_EXAMPLES=OFF -DENABLE_DOCS=OFF \
        -DENABLE_TOOLS=OFF
    # Kvazaar (BSD-3-Clause): HEVC in software where VideoToolbox can't (4:4:4, 10 bit);
    # VideoToolbox stays first for 4:2:0 8-bit
    cmake_dep kvazaar "${MAC[@]}" -DBUILD_TESTS=OFF -DBUILD_KVAZAAR_BINARY=OFF
    WHAT=(-DWITH_CLIENT=OFF -DWITH_SERVER=ON -DWITH_SHADOW=ON -DWITH_PROXY=OFF
          -DWITH_PLATFORM_SERVER=OFF -DWITH_AOM=ON -DWITH_AOM_INTRABC_DV_FIX=ON -DWITH_WINPR_TOOLS=ON
          -DWITH_GFX_AZURE=ON  # HEVC: VideoToolbox (4:2:0 8-bit), Kvazaar (the other modes)
          -DWITH_KVAZAAR=ON
          # no server camera in an ad hoc signed build (the extension needs the Developer ID),
          # said, not left out
          -DWITH_SHADOW_CAMERA_MAC=OFF -DCHANNEL_URBDRC=OFF
          -DWITH_RDPEUDP=ON -DWITH_RDPEUDP_SERVER=ON -DWITH_RDPEUDP_DEFAULT=OFF
          -DWITH_FFMPEG=OFF)  # the host decodes nothing (the client's FFmpeg is above)
fi
echo "== $FREERDP ${VERSION[$FREERDP]}"
src=$(unpack "$FREERDP")
# always a fresh configure: a kept CMake cache would keep options that
# were removed from this script, and the release must match a clean build
rm -rf "$STAGE" "$WORK/build/freerdp"
configure "$WORK/build/freerdp" \
    cmake -G Ninja -S "$src" -B "$WORK/build/freerdp" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" \
    "${MAC[@]}" -DCMAKE_INSTALL_PREFIX=/opt/freerdp -DCMAKE_PREFIX_PATH="$DEPS" \
    -DCMAKE_SKIP_RPATH=ON -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF \
    -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON \
    -DCMAKE_DISABLE_FIND_PACKAGE_X11=ON \
    "${WHAT[@]}" -DWITH_SDL_LINK_SHARED=OFF -DWITH_X11=OFF -DWITH_WAYLAND=OFF \
    -DWITH_SAMPLE=OFF \
    -DWITH_MACAUDIO=ON -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF \
    -DWITH_PCSC=OFF -DWITH_KRB5=OFF -DWITH_FUSE=OFF -DWITH_SWSCALE=OFF \
    -DWITH_OPENH264=OFF -DWITH_GFX_AV1=ON -DWITH_DAV1D=ON -DWITH_OPUS=ON \
    -DWITH_GFX_AV2=ON -DWITH_AVM=ON \
    -DWITH_JANSSON_REQUIRED=ON \
    -DWITH_SYSTEMD=OFF -DWITH_UNICODE_BUILTIN=ON -DWITH_INTERNAL_MD4=ON \
    -DWITH_INTERNAL_RC4=ON -DWITH_SSO_MIB=OFF \
    -DWITH_MANPAGES=OFF "${QUIC_OPTS[@]}" > "$WORK/log/freerdp.log" 2>&1
quic_cache_check "$WORK/build/freerdp"
grep -q -e "AV1 decoder: dav1d" -e "configuration kept" "$WORK/log/freerdp.log"
# the host's HEVC: the Azure extension, Kvazaar its encoder in software
if [ -n "${HOST:-}" ]; then
    for found in "WITH_GFX_AZURE:BOOL=ON" "WITH_KVAZAAR:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no HEVC (log/freerdp.log)" >&2; exit 1; }
    done
    # Kvazaar found: pkg-config's entry, or the library FreeRDP's Findkvazaar.cmake found without it
    # (a cross build has no pkg-config: next87 round 46570244855 had no KVAZAAR_FOUND to see)
    grep -q -E '^(KVAZAAR_FOUND:INTERNAL=1|KVAZAAR_LIBRARY:FILEPATH=.*kvazaar[^/]*)$' "$WORK/build/freerdp/CMakeCache.txt" ||
        { echo "HOST=1: Kvazaar not found in the CMake cache, no HEVC (log/freerdp.log)" >&2; exit 1; }
fi
# the client's HEVC and H.264 software decoder: our static LGPL FFmpeg, never Homebrew's
if [ -z "${HOST:-}" ]; then
    for found in "AVCODEC_LIBRARIES:FILEPATH=$DEPS/lib/libavcodec.a" "AVUTIL_LIBRARIES:FILEPATH=$DEPS/lib/libavutil.a" \
        "SWSCALE_LIBRARIES:FILEPATH=$DEPS/lib/libswscale.a" "WITH_VIDEO_FFMPEG:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache (log/freerdp.log)" >&2; exit 1; }
    done
fi
cmake --build "$WORK/build/freerdp" >> "$WORK/log/freerdp.log" 2>&1
# an object built for a newer macOS than MACOS_MIN may call what an older
# one lacks; ld only warns
if grep -i "built for newer" "$WORK/log/freerdp.log" >&2; then
    echo "objects built for a newer macOS than $MACOS_MIN" >&2
    exit 1
fi
DESTDIR=$STAGE cmake --install "$WORK/build/freerdp" >> "$WORK/log/freerdp.log" 2>&1
# the client's camera: the channel and its AVFoundation backend (a FreeRDP without them would
# build no camera: CMake only warns about an option it does not know)
if [ -z "${HOST:-}" ]; then
    for found in "CHANNEL_RDPECAM_CLIENT:BOOL=ON" "WITH_RDPECAM_MOVIE:BOOL=OFF" \
        "WITH_RDPECAM_GSTREAMER:BOOL=OFF"; do
        grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache, no camera (log/freerdp.log)" >&2; exit 1; }
    done
    # UDP built in, not the default (CMake only warns about an option it does not know)
    for found in "WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_DEFAULT:BOOL=OFF" "WITH_RDPEUDP_SERVER:BOOL=OFF"; do
        grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache, UDP (log/freerdp.log)" >&2; exit 1; }
    done
    # USB redirection through our static libusb, never a Homebrew one
    for found in "CHANNEL_URBDRC_CLIENT:BOOL=ON" "LIBUSB_1_LIBRARY:FILEPATH=$DEPS/lib/libusb-1.0.a"; do
        grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
            { echo "freerdp: no $found in its CMake cache, no USB (log/freerdp.log)" >&2; exit 1; }
    done
else
    # RDP's UDP server side (MS-RDPEMT reliable tunnel, with this build's OpenSSL)
    for found in "WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_SERVER:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
            { echo "HOST=1: no $found in its CMake cache, no UDP (log/freerdp.log)" >&2; exit 1; }
    done
fi

# HOST=1: the camera extension, on its own (its CMake builds standalone), with its unit tests
# (ctest: the placeholder, the frame conversion, the sink helper's buffers, VideoToolbox's MJPG
# and H.264 decoding); built and tested only, never put in the app (see the top)
CAMERA_SRC=$src/server/shadow/camera/mac
if [ -n "${HOST:-}" ] && [ -d "$CAMERA_SRC" ]; then
    CAMERA_BUILD=$WORK/build/camera
    echo "== camera extension ($HOST_ID.camera; built and tested, not shipped)"
    rm -rf "$CAMERA_BUILD"
    OBJC_LAUNCHER=()
    [ ${#LAUNCHER[@]} = 0 ] || OBJC_LAUNCHER=(-DCMAKE_OBJC_COMPILER_LAUNCHER=ccache)
    cmake -G Ninja -S "$CAMERA_SRC" -B "$CAMERA_BUILD" -DCMAKE_BUILD_TYPE=Release \
        "${LAUNCHER[@]}" "${OBJC_LAUNCHER[@]}" -DCMAKE_OSX_ARCHITECTURES="$ARCH" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN" -DBUILD_TESTING=ON \
        -DCAMERA_MAC_BUNDLE_ID="$HOST_ID" -DCAMERA_MAC_TEAM_ID=UNSIGNED00 \
        -DCAMERA_MAC_VERSION="${VERSION[$FREERDP]}" > "$WORK/log/camera.log" 2>&1
    cmake --build "$CAMERA_BUILD" >> "$WORK/log/camera.log" 2>&1
    ctest --test-dir "$CAMERA_BUILD" --output-on-failure > "$WORK/log/camera-ctest.log" 2>&1 ||
        { cat "$WORK/log/camera-ctest.log" >&2; exit 1; }
    grep -E "tests passed|SKIP" "$WORK/log/camera-ctest.log" || true
fi

# the client: its 10-bit HEVC decode, by FreeRDP's own unit tests from the same source, in a second
# build tree with the tests on (the client's has none), built and run, never shipped. Only libfreerdp
# and the two test programs are built: TestPrimitivesYUV (10-bit YUV to RGB) and
# TestFreeRDPCodecH264, whose Main 10 test stream VideoToolbox must decode to its source picture (a
# mode no decoder takes is skipped and still says SUCCESS, so VideoToolbox's 10-bit line is
# required; the 4:4:4 modes are skipped here: VideoToolbox decodes 4:2:0 only, and no FFmpeg).
# With Kvazaar (the macOS host's software encoder) the test also encodes each mode: VideoToolbox
# encodes 4:2:0 8-bit, Kvazaar the others, and each stream's SPS must say its mode; that is the
# macOS host's 4:4:4 checked on the encoder side (no client here decodes 4:4:4). TestFreeRDPCodecHEVC
# then asks each HEVC encoder which backend made its picture: on macOS 4:2:0 8-bit is VideoToolbox in
# hardware, 4:4:4 8-bit VideoToolbox in hardware where its probe proves it, else Kvazaar (the
# product's rule; what the runner's virtual Mac does is printed, never a reason to fail)
if [ -z "${HOST:-}" ]; then
    cmake_dep kvazaar "${MAC[@]}" -DBUILD_TESTS=OFF -DBUILD_KVAZAAR_BINARY=OFF
    TESTS_BUILD=$WORK/build/freerdp-tests
    echo "== $FREERDP unit tests (HEVC 10-bit; built and run, not shipped)"
    rm -rf "$TESTS_BUILD"
    OBJC_LAUNCHER=()
    [ ${#LAUNCHER[@]} = 0 ] || OBJC_LAUNCHER=(-DCMAKE_OBJC_COMPILER_LAUNCHER=ccache)
    cmake -G Ninja -S "$src" -B "$TESTS_BUILD" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" \
        "${OBJC_LAUNCHER[@]}" "${MAC[@]}" -DCMAKE_PREFIX_PATH="$DEPS" -DBUILD_SHARED_LIBS=OFF \
        -DBUILD_TESTING=ON -DBUILD_TESTING_INTERNAL=ON -DWITH_GFX_AZURE=ON -DWITH_KVAZAAR=ON \
        -DWITH_APPLE_VIDEOTOOLBOX=ON -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON \
        -DWITH_CLIENT=OFF -DWITH_SERVER=OFF -DWITH_CHANNELS=OFF -DWITH_SAMPLE=OFF \
        -DCMAKE_DISABLE_FIND_PACKAGE_X11=ON -DWITH_X11=OFF -DWITH_WAYLAND=OFF \
        -DWITH_MACAUDIO=OFF -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF \
        -DWITH_PCSC=OFF -DWITH_KRB5=OFF -DWITH_FUSE=OFF -DWITH_FFMPEG=OFF -DWITH_SWSCALE=OFF \
        -DWITH_OPENH264=OFF -DWITH_GFX_AV1=OFF -DWITH_GFX_AV2=OFF -DWITH_OPUS=OFF \
        -DWITH_JSON_DISABLED=ON -DWITH_SYSTEMD=OFF -DWITH_UNICODE_BUILTIN=ON \
        -DWITH_INTERNAL_MD4=ON -DWITH_INTERNAL_RC4=ON -DWITH_SSO_MIB=OFF \
        -DWITH_MANPAGES=OFF > "$WORK/log/freerdp-tests.log" 2>&1
    cmake --build "$TESTS_BUILD" --target TestPrimitives TestFreeRDPCodec >> "$WORK/log/freerdp-tests.log" 2>&1
    for t in TestPrimitives:TestPrimitivesYUV TestFreeRDPCodec:TestFreeRDPCodecH264 \
        TestFreeRDPCodec:TestFreeRDPCodecHEVC; do
        WLOG_LEVEL=INFO WLOG_FILTER=com.freerdp.codec:DEBUG "$TESTS_BUILD/Testing/${t%%:*}" "${t#*:}" > "$WORK/log/${t#*:}.log" 2>&1 ||
            { cat "$WORK/log/${t#*:}.log" >&2; echo "${t#*:} failed" >&2; exit 1; }
        echo "${t#*:}: passed"
    done
    for line in "testDecodeHEVCModes 4:2:0 10-bit: SUCCESS" "HEVC 10-bit decoder: VideoToolbox" \
        "testEncodeHEVCModes 4:4:4 8-bit: SPS profile 4, chroma_format_idc 3, 8 bits" \
        "testEncodeHEVCModes 4:4:4 10-bit: SPS profile 4, chroma_format_idc 3, 10 bits" \
        "HEVC 4:4:4 10-bit encoder: Kvazaar (software)" \
        "testEncodeHEVCModes 4:2:0 10-bit: SUCCESS"; do
        grep -F "$line" "$WORK/log/TestFreeRDPCodecH264.log" ||
            { echo "TestFreeRDPCodecH264: no \"$line\" (log/TestFreeRDPCodecH264.log)" >&2; exit 1; }
    done
    # the encoder of each chroma, printed as the test says it (hardware 2: yes, 1: no); 4:2:0 is
    # VideoToolbox in hardware, 4:4:4 one of the chain's two, never empty or another backend
    for re in "HEVC 4:2:0 encoder: VideoToolbox, hardware 2," \
        "HEVC 4:4:4 encoder: (VideoToolbox, hardware 2|Kvazaar, hardware 1),"; do
        grep -E "$re" "$WORK/log/TestFreeRDPCodecHEVC.log" ||
            { echo "TestFreeRDPCodecHEVC: no \"$re\" (log/TestFreeRDPCodecHEVC.log)" >&2; exit 1; }
    done
fi
ccache_stats

# --- HOST=1: the host's app, LaunchAgent, README, licences, manifest; then done
if [ -n "${HOST:-}" ]; then
    NAME=freerdp-host-${VERSION[$FREERDP]}-macos-$ARCH
    PKG=$WORK/pkg/$NAME
    APP=$PKG/FreeRDP-Shadow.app
    rm -rf "$WORK/pkg"
    mkdir -p "$APP/Contents/MacOS" "$PKG/licenses"
    # the agent (the daemon mode's capture and input in a session) beside the server in
    # the app, so one bundle in /Applications holds both and its seal covers both
    # the session hub's helper too (rdp-kit-server hub join makes a LaunchDaemon of it)
    for tool in freerdp-shadow-cli freerdp-shadow-agent winpr-hash ${QUIC:+freerdp-session-hub}; do
        f=$(find "$STAGE/opt/freerdp/bin" -name "$tool" | head -1)
        [ -n "$f" ] || { echo "HOST=1: no $tool in the build" >&2; exit 1; }
        dest=$APP/Contents/MacOS
        [ "$tool" != winpr-hash ] || dest=$PKG
        cp "$f" "$dest/"
        strip -S "$dest/$tool"
    done
    quic_program_check "$APP/Contents/MacOS/freerdp-shadow-cli"
    sed "s/@VERSION@/${VERSION[$FREERDP]}/; s/@MACOS_MIN@/$MACOS_MIN/" \
        "$KIT/build/macos/host-Info.plist" > "$APP/Contents/Info.plist"
    # the id is written in host-Info.plist itself: it must be HOST_ID (the plists' labels)
    id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Contents/Info.plist")
    [ "$id" = "$HOST_ID" ] || { echo "host-Info.plist: CFBundleIdentifier $id is not $HOST_ID" >&2; exit 1; }
    cp "$KIT/build/macos/$HOST_ID.plist" "$KIT/build/macos/$HOST_ID.daemon.plist" \
        "$KIT/build/macos/$HOST_ID.agent.plist" "$KIT/build/macos/install-daemon.sh" \
        "$KIT/build/macos/uninstall-daemon.sh" "$KIT/build/macos/host-README.txt" "$PKG/"
    chmod 755 "$PKG/install-daemon.sh" "$PKG/uninstall-daemon.sh"
    mv "$PKG/host-README.txt" "$PKG/README.txt"
    for f in "$PKG"/*.plist; do plutil -lint "$f"; done
    # ad hoc: TCC knows this build by its hash, so an update asks again (a stable
    # identity needs a signing certificate). Inside out: the agent, a second program in
    # Contents/MacOS, is signed first with its own identifier (the one Screen Recording
    # and Accessibility list), then the app, whose seal then covers it
    codesign --force --sign - "$PKG/winpr-hash"
    # the remover inside the app, so it is installed (and sealed) with it and outlives the
    # unzipped download: sudo bash /Applications/FreeRDP-Shadow.app/Contents/Resources/uninstall-daemon.sh
    mkdir -p "$APP/Contents/Resources"
    install -m 755 "$KIT/build/macos/uninstall-daemon.sh" "$APP/Contents/Resources/uninstall-daemon.sh"
    codesign --force --sign - --identifier "$HOST_ID.agent" "$APP/Contents/MacOS/freerdp-shadow-agent"
    if [ -n "$QUIC" ]; then
        codesign --force --sign - --identifier "$HOST_ID.session-hub" "$APP/Contents/MacOS/freerdp-session-hub"
        "$KIT/build/check-macos.sh" "$APP/Contents/MacOS/freerdp-session-hub" "$MACOS_MIN"
        grep -a -q -F "freerdp-session-hub join <folder>" "$APP/Contents/MacOS/freerdp-session-hub" ||
            { echo "freerdp-session-hub: no join in it" >&2; exit 1; }
    fi
    codesign --force --sign - --identifier "$HOST_ID" "$APP"
    codesign --verify --strict --deep "$APP"
    codesign --verify --strict "$APP/Contents/MacOS/freerdp-shadow-agent"
    licenses "$PKG/licenses" freerdp_mac_host openssl ${QUIC:+ngtcp2} opus dav1d aom avm kvazaar zlib jansson
    {
        echo "FreeRDP's shadow server for macOS ${VERSION[$FREERDP]}, $ARCH, built $(date -u +%F)"
        echo "build environment: macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))," \
            "$("$CC" --version | head -1), SDK $(xcrun --show-sdk-version)"
        echo "minimum macOS: $MACOS_MIN"
        echo
        manifest_kit_line
        manifest_upstream_line
        echo "sources (sources.lock):"
        for name in freerdp_mac_host openssl ${QUIC:+ngtcp2} opus dav1d aom avm kvazaar zlib jansson; do
            printf '  %-16s %-10s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
        done
    } > "$PKG/MANIFEST"
    "$KIT/build/check-macos.sh" "$APP/Contents/MacOS/freerdp-shadow-cli" "$MACOS_MIN"
    "$KIT/build/check-macos.sh" "$APP/Contents/MacOS/freerdp-shadow-agent" "$MACOS_MIN"
    # ditto keeps the app's signature and attributes as macOS's own zips do
    (cd "$WORK/pkg" && ditto -c -k --keepParent "$NAME" "$OUT/$NAME.zip")
    (cd "$OUT" && sha256sum "$NAME.zip" > "$NAME.zip.sha256")
    echo "== done: $OUT/$NAME.zip"
    exit 0
fi

# --- package: the client, licences, manifest
NAME=sdl3-freerdp-${VERSION[freerdp]}-macos-$ARCH
PKG=$WORK/pkg/$NAME
rm -rf "$WORK/pkg"
mkdir -p "$PKG/bin" "$PKG/licenses"
# The client lives in FreeRDP.app (CLIENT_ID): the camera needs an Info.plist with
# NSCameraUsageDescription (AVFoundation refuses to ask without it) and its words in four
# languages (Resources/<lang>.lproj/InfoPlist.strings, UTF-8), which only a bundle carries.
# bin/sdl-freerdp stays the command: a shell script that execs the app's binary (same pid,
# output, exit code), so every command line that ran it before still works. It execs through
# FreeRDP.app/Contents/MacOS/freerdp-disclaim (build/macos/freerdp-disclaim.c), which makes
# FreeRDP.app answer for itself: macOS asks for FreeRDP's camera permission however the client
# was started (Terminal, rdp-kit-client, Finder), not for the program that started it
APP=$PKG/FreeRDP.app
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$STAGE/opt/freerdp/bin/sdl-freerdp" "$APP/Contents/MacOS/"
sed "s/@CLIENT_ID@/$CLIENT_ID/; s/@VERSION@/${VERSION[freerdp]}/g; s/@MACOS_MIN@/$MACOS_MIN/" \
    "$KIT/build/macos/client-Info.plist" > "$APP/Contents/Info.plist"
cp -R "$KIT/build/macos/client-lproj/"*.lproj "$APP/Contents/Resources/"
for f in "$APP/Contents/Info.plist" "$APP"/Contents/Resources/*.lproj/InfoPlist.strings; do plutil -lint "$f"; done
python3 -I "$KIT/build/macos/check-bundle-strings.py" "$EXPECTED_STRINGS" client "$APP"
install -m 755 "$KIT/build/macos/client-shim.sh" "$PKG/bin/sdl-freerdp"
"$CC" -arch "$ARCH" -mmacosx-version-min="$MACOS_MIN" -O2 -Wall -Wextra -Werror \
    -o "$APP/Contents/MacOS/freerdp-disclaim" "$KIT/build/macos/freerdp-disclaim.c"
"$KIT/build/check-macos.sh" "$APP/Contents/MacOS/freerdp-disclaim" "$MACOS_MIN"
# strip invalidates the linker's ad-hoc signature, without which Apple
# Silicon does not start the binary: sign it again (ad hoc, no identity), as
# the app, whose seal covers its Info.plist and strings, with the camera's
# and the microphone's entitlements (enforced once the hardened runtime is on)
strip -S "$APP/Contents/MacOS/sdl-freerdp"
# the helper first (no entitlements: it only replaces itself with sdl-freerdp), the app's seal after
codesign --force --sign - --identifier "$CLIENT_ID.disclaim" "$APP/Contents/MacOS/freerdp-disclaim"
codesign --force --sign - --identifier "$CLIENT_ID" --entitlements "$KIT/build/macos/client.entitlements" "$APP"
codesign --verify --strict --deep "$APP"
# the session hub's program (rdp-kit-client hub starts it)
if [ -n "$QUIC" ]; then
    cp "$STAGE/opt/freerdp/bin/freerdp-session-hub" "$PKG/bin/"
    strip -S "$PKG/bin/freerdp-session-hub"
    codesign --force --sign - --identifier "$CLIENT_ID.session-hub" "$PKG/bin/freerdp-session-hub"
    "$KIT/build/check-macos.sh" "$PKG/bin/freerdp-session-hub" "$MACOS_MIN"
    grep -a -q -F "freerdp-session-hub join <folder>" "$PKG/bin/freerdp-session-hub" ||
        { echo "freerdp-session-hub: no join in it" >&2; exit 1; }
fi
# USB redirection is in the client (urbdrc's log tag)
grep -a -q -F "com.freerdp.channels.urbdrc.client" "$APP/Contents/MacOS/sdl-freerdp" ||
    { echo "freerdp: no urbdrc (USB redirection) in sdl-freerdp" >&2; exit 1; }
licenses "$PKG/licenses" freerdp sdl3 sdl3_ttf freetype openssl ${QUIC:+ngtcp2} opus dav1d avm zlib jansson libusb
# FFmpeg: its LICENSE.md and the LGPL 2.1 it is built under (not the GPL and LGPL 3 texts of its
# tree: none of that code is in); its libraries say LGPL 2.1 themselves
for lib in avcodec avutil swscale; do
    grep -a -q -F "lib$lib license: LGPL version 2.1 or later" "$DEPS/lib/lib$lib.a" ||
        { echo "ffmpeg: lib$lib.a does not say LGPL 2.1" >&2; exit 1; }
done
mkdir -p "$PKG/licenses/ffmpeg"
cp "$WORK/src/ffmpeg/LICENSE.md" "$WORK/src/ffmpeg/COPYING.LGPLv2.1" "$PKG/licenses/ffmpeg/"
# the connection window: rdp-kit-client (and the thin freerdp-tk, its old name) and its Python (build/launcher.sh)
# shellcheck source=build/launcher.sh
. "$KIT/build/launcher.sh"
add_launcher "$PKG" macos "$ARCH"
check_launcher "$PKG"
# the camera paragraph of the README, in four languages (the product owner's words,
# build/macos/client-README-camera.txt, made by build/macos/make-strings.py)
{ echo; cat "$KIT/build/macos/client-README-camera.txt"; } >> "$PKG/README.txt"
python3 -I "$KIT/build/macos/check-bundle-strings.py" "$EXPECTED_STRINGS" readme "$PKG/README.txt"
# the manifest runs the client: x86_64 on Apple Silicon needs Rosetta 2
if ! "$PKG/bin/sdl-freerdp" --version > /dev/null 2>&1; then
    echo "the $ARCH client does not run here (for x86_64 on Apple Silicon:" \
        "softwareupdate --install-rosetta)" >&2
    exit 1
fi
{
    echo "sdl3-freerdp ${VERSION[freerdp]} for macOS $ARCH, built $(date -u +%F)"
    echo "build environment: macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))," \
        "$("$CC" --version | head -1), SDK $(xcrun --show-sdk-version)"
    echo "minimum macOS: $MACOS_MIN"
    echo
    manifest_kit_line
    manifest_upstream_line
    echo "sources (sources.lock):"
    for name in freerdp sdl3 sdl3_ttf freetype openssl ${QUIC:+ngtcp2} opus dav1d avm zlib jansson ffmpeg; do
        printf '  %-9s %-8s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
    done
    echo "ffmpeg configuration: $(sed -n 's/^#define FFMPEG_CONFIGURATION "\(.*\)"$/\1/p' "$WORK/build/ffmpeg/config.h")"
    echo "$LAUNCHER_MANIFEST"
    echo
    # LC_ALL=C: the order of the Linux manifest (macOS's sort skips the
    # punctuation in a UTF-8 locale), so the two compare line by line
    "$PKG/bin/sdl-freerdp" /buildconfig 2> /dev/null | tr ' ' '\n' | grep -E '^WITH_' |
        LC_ALL=C sort
} > "$PKG/MANIFEST"
"$KIT/build/check-macos.sh" "$APP/Contents/MacOS/sdl-freerdp" "$MACOS_MIN"
# macOS's tar (bsdtar): no AppleDouble ._ files or extended attributes in
# the archive, and the files belong to root as in the Linux one
COPYFILE_DISABLE=1 /usr/bin/tar -cJf "$OUT/$NAME.tar.xz" --no-mac-metadata --uid 0 --gid 0 \
    -C "$WORK/pkg" "$NAME"
(cd "$OUT" && sha256sum "$NAME.tar.xz" > "$NAME.tar.xz.sha256")
echo "== done: $OUT/$NAME.tar.xz"
