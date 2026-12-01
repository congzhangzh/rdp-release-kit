#!/usr/bin/env bash
# The QUIC probe, inside a build image (Linux, Windows) or on the Mac: ngtcp2 (static, its OpenSSL
# backend crypto_ossl) on the kit's own OpenSSL, then a FreeRDP test tree with -DWITH_QUIC=ON, and
# its QUIC tests. Probe only (.github/workflows/quic-probe.yml): no product is built here, and the
# products' FreeRDP options are untouched (WITH_QUIC off).
#
#   build-quic-probe.sh <kit> <sources> <out> <linux|macos|windows> [arch]
#
# QUIC_FREERDP=<40 hex>: the FreeRDP commit (a WITH_QUIC one), else sources.lock's freerdp.
# WORK: the work tree (default /work, as in the images). PROBE_JOBS: parallel jobs (default nproc).
# Out: $OUT/quic-probe/<target>-<arch>.txt (RECORD/PASS/FAIL lines) and the logs; on Windows the
# test driver TestCore-windows-<arch>.exe, run on a Windows runner (it cannot run here).
set -Eeuo pipefail

KIT=$1
SOURCES=$2
OUT=$3
TARGET=$4
ARCH=${5:-$(uname -m)}
WORK=${WORK:-/work}

case $TARGET in
    linux | macos | windows) ;;
    *)
        echo "usage: $0 <kit> <sources> <out> <linux|macos|windows> [arch]" >&2
        exit 2
        ;;
esac

if [ "$TARGET" = macos ]; then
    # as build/build-macos-client.sh (a host's minimum: 13.0)
    MACOS_MIN=13.0
    export MACOSX_DEPLOYMENT_TARGET=$MACOS_MIN
    sha256sum() { shasum -a 256 "$@"; }
    command -v nproc > /dev/null || nproc() { sysctl -n hw.logicalcpu; }
    export CC=/usr/bin/clang CXX=/usr/bin/clang++
fi
if [ "$TARGET" = windows ] && [ -z "${KIT_TOOLS:-}" ]; then
    "$KIT/build/tools.sh" "$KIT" windows
fi

# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"
JOBS=${PROBE_JOBS:-$JOBS}

if [ "$TARGET" = macos ]; then
    # lib.sh's ERR trap calls it (BSD find has no -printf)
    # shellcheck disable=SC2329
    on_error() {
        local log
        if [ "$BASH_SUBSHELL" = 0 ]; then
            log=$(stat -f '%m %N' "$WORK"/log/*.log | sort -n | tail -1 | cut -d' ' -f2-)
            echo "failed, the end of $log:" >&2
            tail -30 "$log" >&2
        fi
    }
fi

# the probe's pins (ngtcp2), beside sources.lock's
while read -r name version url sha; do
    VERSION[$name]=$version
    URL[$name]=$url
    SHA[$name]=$sha
done < <(grep -v -E '^\s*(#|$)' "$KIT/test/quic-probe/sources.lock")

if [ -n "${QUIC_FREERDP:-}" ]; then
    if ! [[ $QUIC_FREERDP =~ ^[0-9a-f]{40}$ ]]; then
        echo "QUIC_FREERDP: a full commit (40 hex), not '$QUIC_FREERDP'" >&2
        exit 2
    fi
    # fetch() checks that the commit fetched is this one
    SHA[freerdp]=$QUIC_FREERDP
    VERSION[freerdp]=quic-probe-${QUIC_FREERDP:0:9}
fi

RES=$OUT/quic-probe
mkdir -p "$RES"
SUMMARY=$RES/$TARGET-$ARCH.txt
: > "$SUMMARY"
say() { echo "$*" | tee -a "$SUMMARY"; }
# the logs go with the results, whatever the end (a failed configure left only the summary in run
# 46679950798)
# shellcheck disable=SC2329 # the EXIT trap below calls it
save_logs() {
    mkdir -p "$RES/logs-$TARGET-$ARCH"
    cp "$WORK"/log/*.log "$RES/logs-$TARGET-$ARCH/" 2> /dev/null || true
}
trap save_logs EXIT
say "RECORD  target $TARGET $ARCH, FreeRDP ${SHA[freerdp]}, ngtcp2 ${VERSION[ngtcp2]}, OpenSSL ${VERSION[openssl]}"

# ---- the target's toolchain and OpenSSL, as the products build it ----
CROSSARGS=()
LDF=()
case $TARGET in
    linux)
        export PKG_CONFIG_PATH=$DEPS/lib/pkgconfig:$DEPS/lib64/pkgconfig
        export CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC"
        if ! built openssl; then
            src=$(unpack openssl)
            (cd "$src" && ./Configure no-shared no-tests no-docs no-apps --prefix="$DEPS" \
                 --libdir=lib --openssldir=/etc/ssl -fPIC && make -j"$JOBS" && make install_sw) \
                > "$WORK/log/openssl.log" 2>&1
            stamp openssl
        fi
        ;;
    macos)
        export PKG_CONFIG_LIBDIR=$DEPS/lib/pkgconfig
        unset PKG_CONFIG_PATH
        CROSSARGS=(-DCMAKE_OSX_ARCHITECTURES="$ARCH" -DCMAKE_APPLE_SILICON_PROCESSOR="$ARCH"
                   -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN"
                   -DCMAKE_IGNORE_PREFIX_PATH="/opt/homebrew;/usr/local;/opt/local"
                   -DPKG_CONFIG_EXECUTABLE="$(command -v pkg-config)")
        TOOLCHAIN_ID="$("$CC" --version | head -1) $ARCH macOS $MACOS_MIN"
        if ! built openssl; then
            src=$(unpack openssl)
            (cd "$src" && ./Configure "darwin64-$ARCH-cc" no-shared no-tests no-docs no-apps \
                 --prefix="$DEPS" --libdir=lib --openssldir=/etc/ssl && make -j"$JOBS" &&
                 make install_sw) > "$WORK/log/openssl.log" 2>&1
            stamp openssl
        fi
        ;;
    windows)
        TOOLCHAIN_ID="llvm-mingw ${VERSION[llvm_mingw]}"
        if ! built llvm_mingw; then
            unpack llvm_mingw > /dev/null
            stamp llvm_mingw
        fi
        ln -sfn "$WORK/src/llvm_mingw" /llvm-mingw
        # the cross toolchain finds no pkg-config of its own (build-windows-client.sh says so too):
        # name the image's, which sees the Windows libraries only (PKG_CONFIG_LIBDIR below)
        CROSSARGS=(-DCMAKE_TOOLCHAIN_FILE="$KIT/build/windows/llvm-mingw-$ARCH.cmake"
                   -DPKG_CONFIG_EXECUTABLE="$(command -v pkg-config)")
        export PKG_CONFIG_LIBDIR=$DEPS/lib/pkgconfig
        unset PKG_CONFIG_PATH
        LDF=(-DCMAKE_EXE_LINKER_FLAGS="-static -lws2_32 -lgdi32 -lcrypt32 -lbcrypt"
             -DZLIB_LIBRARY="$DEPS/lib/libzs.a" -DZLIB_INCLUDE_DIR="$DEPS/include")
        # FreeRDP needs zlib, which the cross toolchain has not: as build-windows-client.sh
        cmake_dep zlib "${CROSSARGS[@]}" -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=OFF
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
        ;;
esac
say "PASS  OpenSSL ${VERSION[openssl]} built for $TARGET $ARCH"

# ---- ngtcp2, static, with its OpenSSL backend (needs OpenSSL 3.5's SSL_set_quic_tls_cbs) ----
cmake_dep ngtcp2 "${CROSSARGS[@]}" -DENABLE_OPENSSL=ON -DENABLE_LIB_ONLY=ON \
    -DENABLE_STATIC_LIB=ON -DENABLE_SHARED_LIB=OFF -DBUILD_TESTING=OFF \
    -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON
for pc in libngtcp2 libngtcp2_crypto_ossl; do
    if [ ! -f "$DEPS/lib/pkgconfig/$pc.pc" ]; then
        say "FAIL  ngtcp2: no $pc.pc, its OpenSSL backend was not built (log/ngtcp2.log)"
        tail -40 "$WORK/log/ngtcp2.log" >&2
        exit 1
    fi
done
say "PASS  ngtcp2 ${VERSION[ngtcp2]} with crypto_ossl, static"

# ---- the FreeRDP test tree: libfreerdp with QUIC, the Sample server, TestCore ----
# Channels stay on, those with outside libraries off: client/common does not build without them
# (client.c uses rdpClientContext::railIpc, declared only with CHANNEL_RAIL_CLIENT; next89)
src=$(unpack freerdp)
TB=$WORK/build/freerdp-quic-tests
rm -rf "$TB"
SAMPLE=ON
TARGETS=(TestCore sfreerdp-server winpr-makecert)
if [ "$TARGET" = windows ]; then
    # TestConnect starts processes the POSIX way and is not built on Windows: TestQuic only
    SAMPLE=OFF
    TARGETS=(TestCore)
fi
cmake -G Ninja -S "$src" -B "$TB" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" "${CROSSARGS[@]}" \
    "${LDF[@]}" -DCMAKE_PREFIX_PATH="$DEPS" -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_TESTING=ON -DBUILD_TESTING_INTERNAL=ON -DWITH_QUIC=ON -DWITH_RDPEUDP=ON \
    -DWITH_LIBRESSL=OFF -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON \
    -DWITH_CLIENT_COMMON=ON -DWITH_CLIENT=OFF -DWITH_SERVER=ON -DWITH_SAMPLE=$SAMPLE \
    -DWITH_SHADOW=OFF -DWITH_PROXY=OFF -DWITH_PLATFORM_SERVER=OFF -DWITH_CHANNELS=ON \
    -DCHANNEL_URBDRC=OFF -DCHANNEL_RDPECAM=OFF -DCHANNEL_TSMF=OFF -DCHANNEL_PRINTER=OFF \
    -DCHANNEL_SMARTCARD=OFF -DCHANNEL_AUDIN=OFF \
    -DWITH_WINPR_TOOLS=ON -DCMAKE_DISABLE_FIND_PACKAGE_X11=ON -DWITH_X11=OFF -DWITH_WAYLAND=OFF \
    -DWITH_MACAUDIO=OFF -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF \
    -DWITH_PCSC=OFF -DWITH_PKCS11=OFF -DWITH_KRB5=OFF -DWITH_FUSE=OFF -DWITH_FFMPEG=OFF \
    -DWITH_SWSCALE=OFF -DWITH_OPENH264=OFF -DWITH_GFX_AV1=OFF -DWITH_GFX_AV2=OFF -DWITH_OPUS=OFF \
    -DWITH_JSON_DISABLED=ON -DWITH_SYSTEMD=OFF -DWITH_UNICODE_BUILTIN=ON -DWITH_INTERNAL_MD4=ON \
    -DWITH_INTERNAL_RC4=ON -DWITH_SSO_MIB=OFF -DWITH_MANPAGES=OFF -DUSE_UNWIND=OFF \
    > "$WORK/log/freerdp-quic-tests.log" 2>&1
grep -q -x -F "WITH_QUIC:BOOL=ON" "$TB/CMakeCache.txt" ||
    { say "FAIL  freerdp: no WITH_QUIC:BOOL=ON in its CMake cache"; exit 1; }
grep -q -e "Found OpenSSL: .*(found version \"${VERSION[openssl]}\")" "$WORK/log/freerdp-quic-tests.log" ||
    { say "FAIL  freerdp: not configured with the kit's OpenSSL ${VERSION[openssl]}"; exit 1; }
cmake --build "$TB" -j "$JOBS" --target "${TARGETS[@]}" >> "$WORK/log/freerdp-quic-tests.log" 2>&1
say "PASS  FreeRDP ${SHA[freerdp]:0:9} with WITH_QUIC built for $TARGET $ARCH"

if [ "$TARGET" = windows ]; then
    cp "$TB/Testing/TestCore.exe" "$RES/TestCore-windows-$ARCH.exe"
    say "RECORD  TestCore-windows-$ARCH.exe: $(stat -c %s "$RES/TestCore-windows-$ARCH.exe") bytes, run on a Windows runner"
    ccache_stats
    exit 0
fi

# ---- run them here (Linux, macOS) ----
fail=0
for t in TestQuic TestConnect; do
    if (cd "$TB" && WLOG_LEVEL=INFO "$TB/Testing/TestCore" "$t") > "$WORK/log/$t.log" 2>&1; then
        say "PASS  $t"
    else
        say "FAIL  $t (log/$t.log)"
        tail -40 "$WORK/log/$t.log" >&2
        fail=1
    fi
done
grep -h -E '^(closed port|loss )' "$WORK/log/TestQuic.log" | sed 's/^/RECORD  TestQuic: /' | tee -a "$SUMMARY"
n=$(grep -c 'testSuccess: Success' "$WORK/log/TestConnect.log" || true)
say "RECORD  TestConnect: $n of 2 sessions (TCP, QUIC only)"
grep -q 'QUIC connection to 127.0.0.1' "$WORK/log/TestConnect.log" ||
    { say "FAIL  TestConnect: no QUIC connection logged"; fail=1; }

ccache_stats
exit $fail
