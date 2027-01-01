#!/bin/bash
# FreeRDP's whole unit test suite (ctest) in Debug builds, as near to what the kit ships as Ubuntu
# 24.04 allows. Two builds:
# - static, the products' options: the SDL3 client and its channels, the shadow server with its session
#   manager and every desktop, the session hub, the web gateway, QUIC, every codec; and the proxy and the
#   samples, which are not shipped but have tests, or tests that need them (TestConnect: the sample server).
# - shared, what is not shipped: the login tests (TestSspi) once more with Kerberos, and the X11
#   client's. TestKerberosWrap and TestX11DeferredAlt define functions of the library themselves, which
#   a static library refuses ("multiple definition").
# The libraries whose version matters come from sources.lock (Ubuntu 24.04's OpenSSL is too old for
# QUIC, its libei has no ping, it has no SDL3), the others are Ubuntu's.
#
#   test/freerdp-unit.sh --packages            Ubuntu's packages it needs, for apt-get
#   test/freerdp-unit.sh <FreeRDP source>      build and test; the source is only read
#
#   WORK=<dir>     build tree and libraries (default ~/.cache/rdp-release-kit/unit), kept: the next run
#                  builds only what changed
#   LOGS=<dir>     the logs (default $WORK/log)
#   JOBS=<n>       compile jobs and tests at a time (default: the processors)
#   CCACHE_DIR     with ccache installed: its folder
#
# Red when a test fails, when a test did not run, and when one passed but says that it skipped
# something, unless it is in the list below.
set -Eeuo pipefail

# The tests that may leave something out, each with the reason: "<test> <all|part> <why>". all: it does
# not run here at all; part: it runs, without one part.
MAY_SKIP="
TestWtsApiEnumerateProcesses all asks a terminal server's own library (WTSAPI_LIBRARY), none runs here
TestWtsApiEnumerateSessions all asks a terminal server's own library (WTSAPI_LIBRARY), none runs here
TestWtsApiQuerySessionInformation all asks a terminal server's own library (WTSAPI_LIBRARY), none runs here
TestWtsApiSessionNotification all asks a terminal server's own library (WTSAPI_LIBRARY), none runs here
TestWtsApiShutdownSystem all asks a terminal server's own library (WTSAPI_LIBRARY), none runs here
TestWtsApiWaitSystemEvent all asks a terminal server's own library (WTSAPI_LIBRARY), none runs here
TestFreeRDPCodecHevcVaapi all encodes on a graphics card, there is none here
TestFreeRDPCodecHevcVaapiVpp part its second half encodes on a graphics card, there is none here
"
# GitHub's machines have /dev/fuse: there the test must run
[ -e /dev/fuse ] || MAY_SKIP+="TestShadowDriveFuse all mounts a folder, a container has no /dev/fuse
"

# They measure pauses of a few hundred milliseconds, and fail beside other tests on a busy machine:
# these run after the others, one at a time.
ALONE="TestClientReconnectCount"

PACKAGES=(build-essential cmake ninja-build ccache pkg-config meson nasm perl python3 python3-jinja2 git curl gnupg xz-utils
    # libraries of the products
    zlib1g-dev libjansson-dev libpng-dev libopus-dev libfreetype-dev libkrb5-dev uuid-dev
    libavcodec-dev libavutil-dev libswscale-dev libswresample-dev libva-dev libdrm-dev
    libpam0g-dev libsystemd-dev libdbus-1-dev libpipewire-0.3-dev libfuse3-dev
    libusb-1.0-0-dev libpulse-dev
    libx11-dev libxext-dev libxrandr-dev libxcursor-dev libxi-dev libxfixes-dev libxrender-dev
    libxinerama-dev libxdamage-dev libxtst-dev libxv-dev libxss-dev libxkbfile-dev libxkbcommon-dev
    libwayland-dev libegl-dev libgles-dev
    # programs the tests start
    dbus-daemon fuse3 nodejs openssl xauth xvfb)

if [ "${1:-}" = --packages ]; then
    echo "${PACKAGES[@]}"
    exit 0
fi
[ -f "${1:-}/libfreerdp/CMakeLists.txt" ] || { echo "usage: $0 --packages | <FreeRDP source>" >&2; exit 2; }

SRC=$(cd "$1" && pwd)
KIT=$(cd "$(dirname "$0")/.." && pwd)
SOURCES=${SOURCES:-$HOME/.cache/rdp-release-kit/sources}
WORK=${WORK:-$HOME/.cache/rdp-release-kit/unit}
mkdir -p "$WORK"
WORK=$(cd "$WORK" && pwd)
WANT_JOBS=${JOBS:-$(nproc)}
# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"
JOBS=$WANT_JOBS
export CMAKE_BUILD_PARALLEL_LEVEL=$JOBS
LOGS=${LOGS:-$WORK/log}
mkdir -p "$LOGS"
LOGS=$(cd "$LOGS" && pwd)
[ "$LOGS" = "$WORK/log" ] || trap 'cp "$WORK"/log/* "$LOGS/"' EXIT
export PKG_CONFIG_PATH=$DEPS/lib/pkgconfig

began=$SECONDS
# OpenSSL shared, unlike in the products: Ubuntu's Kerberos brings libcrypto.so.3 (3.0) along, and
# one process must have one OpenSSL
if ! built openssl; then
    src=$(unpack openssl)
    (cd "$src" && ./Configure shared no-tests no-docs no-apps --prefix="$DEPS" --libdir=lib \
         --openssldir=/etc/ssl && make -j"$JOBS" && make install_sw) > "$WORK/log/openssl.log" 2>&1
    stamp openssl
fi
cmake_dep ngtcp2 -DENABLE_OPENSSL=ON -DENABLE_LIB_ONLY=ON -DENABLE_STATIC_LIB=ON -DENABLE_SHARED_LIB=OFF \
    -DBUILD_TESTING=OFF -DOPENSSL_ROOT_DIR="$DEPS"
# the codecs, libei and SDL with the options of build/build-sdl3-client.sh
if ! built dav1d; then
    src=$(unpack dav1d)
    rm -rf "${WORK:?}/build/dav1d"
    meson setup "$WORK/build/dav1d" "$src" --prefix="$DEPS" --libdir=lib --buildtype=release \
        --default-library=static -Denable_tools=false -Denable_tests=false > "$WORK/log/dav1d.log" 2>&1
    ninja -C "$WORK/build/dav1d" -j"$JOBS" install >> "$WORK/log/dav1d.log" 2>&1
    stamp dav1d
fi
if ! built libei; then
    src=$(unpack libei)
    rm -rf "${WORK:?}/build/libei"
    meson setup "$WORK/build/libei" "$src" --prefix="$DEPS" --libdir=lib --buildtype=release \
        --default-library=static -Dlibei=enabled -Dlibeis=disabled -Dliboeffis=disabled \
        -Dtests=disabled > "$WORK/log/libei.log" 2>&1
    ninja -C "$WORK/build/libei" -j"$JOBS" install >> "$WORK/log/libei.log" 2>&1
    stamp libei
fi
cmake_dep aom -DENABLE_TESTS=OFF -DENABLE_EXAMPLES=OFF -DENABLE_DOCS=OFF -DENABLE_TOOLS=OFF
cmake_dep avm -DENABLE_TESTS=0 -DENABLE_EXAMPLES=0 -DENABLE_DOCS=0 -DENABLE_TOOLS=0 \
    -DCONFIG_ML_PART_SPLIT=0 -DCONFIG_DIP_EXT_PRUNING=0
cmake_dep kvazaar -DBUILD_TESTS=OFF -DBUILD_KVAZAAR_BINARY=OFF
cmake_dep sdl3 -DSDL_HIDAPI_LIBUSB=OFF -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
cmake_dep sdl3_ttf -DSDLTTF_VENDORED=OFF -DSDLTTF_HARFBUZZ=OFF -DSDLTTF_PLUTOSVG=OFF -DSDLTTF_SAMPLES=OFF
PLASMA_WP=$(unpack plasma-wayland-protocols)
WAYLAND_P=$(unpack wayland-protocols)
echo "== libraries: $((SECONDS - began)) s"

began=$SECONDS
BUILD=$WORK/build/freerdp-unit
# no LTO (FreeRDP's default): it only makes a test build slow; two links at a time, for the memory
COMMON=(--fresh -G Ninja -S "$SRC" -DCMAKE_BUILD_TYPE=Debug "${LAUNCHER[@]}" -DBUILD_TESTING=ON -DBUILD_TESTING_INTERNAL=ON
    -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF -DCMAKE_JOB_POOLS=link=2 -DCMAKE_JOB_POOL_LINK=link
    -DCMAKE_PREFIX_PATH="$DEPS" -DOPENSSL_ROOT_DIR="$DEPS" -DCMAKE_BUILD_RPATH="$DEPS/lib"
    -DWITH_UNICODE_BUILTIN=ON -DWITH_INTERNAL_MD4=ON -DWITH_INTERNAL_RC4=ON -DWITH_MANPAGES=OFF)
echo "== FreeRDP $(git -C "$SRC" rev-parse HEAD 2> /dev/null || echo "of $SRC")"
configure "$BUILD" cmake -B "$BUILD" "${COMMON[@]}" -DBUILD_SHARED_LIBS=OFF \
    -DWITH_CLIENT=ON -DWITH_CLIENT_SDL=ON -DWITH_CLIENT_SDL3=ON -DWITH_CLIENT_SDL2=OFF -DWITH_SDL_LINK_SHARED=OFF \
    -DWITH_SERVER=ON -DWITH_SHADOW=ON -DWITH_SHADOW_X11=ON -DWITH_SHADOW_MUTTER=ON -DWITH_SHADOW_KWIN=ON \
    -DWITH_SHADOW_WLROOTS=ON -DWITH_SHADOW_PIPEWIRE=ON -DWITH_SHADOW_SESMAN=ON -DWITH_SHADOW_CAMERA=ON \
    -DWITH_SHADOW_USB=ON -DWITH_SHADOW_DRIVE=ON \
    -DPLASMA_WAYLAND_PROTOCOLS_DIR="$PLASMA_WP/src/protocols" -DWAYLAND_PROTOCOLS_DIR="$WAYLAND_P" \
    -DWITH_PROXY=ON -DWITH_SAMPLE=ON -DWITH_WINPR_TOOLS=ON -DWITH_X11=OFF -DWITH_WAYLAND=OFF \
    -DCHANNEL_URBDRC=ON -DCHANNEL_URBDRC_CLIENT=ON -DCHANNEL_URBDRC_SERVER=ON \
    -DCHANNEL_RDPDR=ON -DCHANNEL_RDPDR_SERVER=ON -DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_SERVER=ON \
    -DWITH_QUIC=ON -DWITH_SESSION_HUB=ON -DWITH_WEB_GATEWAY=ON -DWITH_RDPEUDP=ON -DWITH_RDPEUDP_SERVER=ON \
    -DWITH_GFX_AV1=ON -DWITH_AOM=ON -DWITH_AOM_INTRABC_DV_FIX=ON -DWITH_DAV1D=ON -DWITH_AV1_VAAPI=ON \
    -DWITH_GFX_AV2=ON -DWITH_AVM=ON -DWITH_GFX_AZURE=ON -DWITH_KVAZAAR=ON -DWITH_OPENH264=OFF \
    -DWITH_FFMPEG=ON -DWITH_VIDEO_FFMPEG=ON -DWITH_DSP_FFMPEG=OFF -DWITH_SWSCALE=ON \
    -DWITH_OPUS=ON -DWITH_SOXR=OFF -DWITH_PULSE=ON -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF \
    -DWITH_PCSC=OFF -DWITH_SMARTCARD_EMULATE=ON -DWITH_KRB5=OFF -DWITH_FUSE=ON -DWITH_SYSTEMD=ON \
    -DWITH_SSO_MIB=OFF -DWINPR_UTILS_IMAGE_PNG=ON > "$WORK/log/configure.log" 2>&1
# every program, past a failed one: its tests are then named below as not run
built_all=yes
cmake --build "$BUILD" -- -k 0 > "$WORK/log/build.log" 2>&1 || built_all=
configure "$BUILD-shared" cmake -B "$BUILD-shared" "${COMMON[@]}" -DBUILD_SHARED_LIBS=ON -DWITH_KRB5=ON \
    -DWITH_CLIENT=ON -DWITH_CLIENT_SDL=OFF -DWITH_X11=ON -DWITH_WAYLAND=OFF -DWITH_SERVER=OFF -DWITH_SAMPLE=OFF \
    -DCHANNEL_URBDRC=OFF -DWITH_FFMPEG=OFF -DWITH_SWSCALE=OFF -DWITH_FUSE=OFF -DWITH_PCSC=OFF \
    -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF > "$WORK/log/configure-shared.log" 2>&1
cmake --build "$BUILD-shared" --target TestSspi client/X11/test/all -- -k 0 \
    > "$WORK/log/build-shared.log" 2>&1 || built_all=
ccache_stats
echo "== FreeRDP built: $((SECONDS - began)) s"
if [ -z "$built_all" ]; then
    grep -h -A 15 '^FAILED: ' "$WORK"/log/build*.log | cut -c1-300 | head -60 || true
fi

# the tests get a home, a folder for temporary files and no desktop of whoever runs this
began=$SECONDS
rm -rf "${WORK:?}/home" "${WORK:?}/tmp"
mkdir -p "$WORK/home/.config" "$WORK/tmp"
rm -f "${WORK:?}"/log/ctest*.xml
# Kerberos asks no name server for the tests' made-up realm (15 seconds each time)
printf '[libdefaults]\n dns_lookup_kdc = false\n dns_lookup_realm = false\n' > "$WORK/home/krb5.conf"
# tests <log name> <build tree> [ctest options]
tests() {
    env -u DISPLAY -u WAYLAND_DISPLAY -u DBUS_SESSION_BUS_ADDRESS -u XDG_RUNTIME_DIR \
        HOME="$WORK/home" XDG_CONFIG_HOME="$WORK/home/.config" TMPDIR="$WORK/tmp" \
        KRB5_CONFIG="$WORK/home/krb5.conf" LD_LIBRARY_PATH="$DEPS/lib" \
        ctest --test-dir "$2" --timeout 300 --output-on-failure --no-tests=error \
        --test-output-size-passed 50000000 --test-output-size-failed 50000000 \
        --output-junit "$WORK/log/$1.xml" "${@:3}" > "$WORK/log/$1.log" 2>&1 || true
}
tests ctest "$BUILD" -j "$JOBS" -E "^(${ALONE// /|})\$"
tests ctest-login-kerberos "$BUILD-shared/winpr/libwinpr/sspi/test" -j "$JOBS"
tests ctest-x11-client "$BUILD-shared/client/X11/test" -j "$JOBS"
tests ctest-alone "$BUILD" -R "^(${ALONE// /|})\$"
echo "== ctest: $((SECONDS - began)) s"

trap - ERR
BUILT_ALL=$built_all MAY_SKIP=$MAY_SKIP python3 - "$WORK"/log/ctest{,-login-kerberos,-x11-client,-alone}.xml <<'PY'
import os
import re
import sys
import xml.etree.ElementTree as ET

may = {}
for line in os.environ["MAY_SKIP"].splitlines():
    if line.strip():
        name, how, why = line.split(None, 2)
        may[name] = (how, why)
# what the tests print when they leave something out ("no HEVC encoder in this build: skipped"),
# not their own subject ("auto: QUIC skipped, no answer last time")
SAYS = re.compile(r"^(?!.*QUIC skipped)(?=.*(skipp(ing|ed)|not tested))(?=.*\b(no|not|cannot)\b)", re.I)
LOG = re.compile(r"^\[\d\d:\d\d:\d\d:\d+\] ")
passed, failed, not_run, part, empty = [], [], {}, {}, []
cases = []
for path in sys.argv[1:]:
    of = "@kerberos" if "kerberos" in path else ""
    cases += [(c.get("name") + of, c) for c in ET.parse(path).getroot().iter("testcase")]
for name, case in cases:
    status = case.get("status")
    out = case.findtext("system-out") or ""
    left = [x.strip() for x in out.splitlines() if SAYS.search(x) and not LOG.search(x)]
    if status == "run" and left and may.get(name, ("",))[0] == "all":
        not_run[name] = left[0]
    elif status == "run":
        passed.append(name)
        if left:
            part[name] = left
        if f"{name} is not implemented!" in out:
            empty.append(name)
    elif status == "fail":
        failed.append((name, case.find("failure").get("message")))
        print(f"---- the end of {name}:", *out.splitlines()[-20:], sep="\n")
    else:
        skipped = case.find("skipped")
        not_run[name] = skipped.get("message") if skipped is not None else status
total = len(passed) + len(failed) + len(not_run)
red = []
for name, why in failed:
    red.append(f"FAILED       {name}: {why}")
for name, why in not_run.items():
    if may.get(name, ("",))[0] != "all":
        red.append(f"DID NOT RUN  {name}: {why}")
for name, left in part.items():
    if name not in may:
        red += [f"LEFT OUT     {name}: {x[:200]}" for x in dict.fromkeys(left)]
for name, (how, why) in may.items():
    if name in part or name in not_run:
        print(f"expected ({how}): {name}: {why}")
    else:
        print(f"note: {name} left nothing out here")
if empty:
    print(f"{len(empty)} passed, but are empty in FreeRDP itself (\"is not implemented!\"): {' '.join(empty)}")
print(f"{total} tests: {len(passed)} passed, {len(failed)} failed, {len(not_run)} did not run, {len(part)} left something out")
if not os.environ["BUILT_ALL"]:
    red.append("the build failed (build.log)")
if not total:
    red.append("no test at all (ctest.log)")
print("\n".join(red + ["RED" if red else "GREEN"]))
sys.exit(bool(red))
PY
