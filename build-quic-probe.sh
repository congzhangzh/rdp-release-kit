#!/usr/bin/env bash
# The QUIC probe's builds and tests (.github/workflows/quic-probe.yml): FreeRDP with -DWITH_QUIC=ON on
# ngtcp2 + the kit's OpenSSL, built and tested on each target. Probe only: no product is built and
# the products keep WITH_QUIC off. The work trees are the probe's own (KIT_CACHE/quic-probe-*).
#
#   ./build-quic-probe.sh linux [out]                     the Linux build image (this machine's arch)
#   ./build-quic-probe.sh windows <x86_64|aarch64> [out]  the Windows build image (TestCore.exe only)
#   ./build-quic-probe.sh macos [out]                     on this Mac (arm64)
#
# QUIC_FREERDP=<40 hex>: the FreeRDP commit to test (default: sources.lock's freerdp).
# NATIVE=1 (linux): on this machine, not in the image (a local check). PROBE_JOBS=<n>: parallel jobs.
set -euo pipefail

KIT=$(cd "$(dirname "$0")" && pwd)
TARGET=${1:?linux, windows or macos}
shift
ARCH=$(uname -m)
if [ "$TARGET" = windows ]; then
    ARCH=${1:?x86_64 or aarch64}
    shift
fi
[ "$TARGET" != macos ] || ARCH=arm64
OUT=$(mkdir -p "${1:-$KIT/dist}" && cd "${1:-$KIT/dist}" && pwd)
SOURCES=${SOURCES:-$HOME/.cache/rdp-release-kit/sources}
KIT_CACHE=${KIT_CACHE:-$HOME/.cache/rdp-release-kit}
mkdir -p "$SOURCES"
ENGINE=${ENGINE:-$(command -v docker || command -v podman || true)}
owner() { case "$ENGINE" in *docker) echo "$(id -u):$(id -g)" ;; esac; }

CCACHE=${CCACHE:-$KIT_CACHE/ccache/quic-probe-$TARGET-$ARCH}
CACHE=()
if [ "$CCACHE" != off ]; then
    mkdir -p "$CCACHE"
    CACHE=(-v "$CCACHE":/ccache -e CCACHE_DIR=/ccache)
fi
ENV=(-e QUIC_FREERDP="${QUIC_FREERDP:-}" -e PROBE_JOBS="${PROBE_JOBS:-}" -e OWNER="$(owner)")

case $TARGET in
    linux)
        WORK=$KIT_CACHE/quic-probe-linux-$ARCH
        mkdir -p "$WORK"
        if [ -n "${NATIVE:-}" ]; then
            [ "$CCACHE" = off ] || export CCACHE_DIR=$CCACHE
            WORK=$WORK exec "$KIT/build/build-quic-probe.sh" "$KIT" "$SOURCES" "$OUT" linux "$ARCH"
        fi
        IMAGE=rdp-release-kit-build
        "$ENGINE" build -q -t "$IMAGE" -f "$KIT/build/Dockerfile" "$KIT/build" > /dev/null
        ;;
    windows)
        WORK=$KIT_CACHE/quic-probe-win-$ARCH
        mkdir -p "$WORK"
        # shellcheck source=build/overrides.sh
        . "$KIT/build/overrides.sh"
        # shellcheck source=build/builder.sh
        . "$KIT/build/builder.sh"
        IMAGE=$(builder debian:13 windows)
        ;;
    macos)
        WORK=$KIT_CACHE/quic-probe-macos
        mkdir -p "$WORK"
        [ "$CCACHE" = off ] || export CCACHE_DIR=$CCACHE
        WORK=$WORK exec "$KIT/build/build-quic-probe.sh" "$KIT" "$SOURCES" "$OUT" macos arm64
        ;;
    *)
        echo "usage: $0 linux|windows <arch>|macos [out]" >&2
        exit 2
        ;;
esac

echo "### quic-probe $TARGET $ARCH"
# the single quotes are for the container's shell
# shellcheck disable=SC2016
"$ENGINE" run --rm -v "$KIT":/kit:ro -v "$SOURCES":/sources -v "$OUT":/out -v "$WORK":/work \
    "${CACHE[@]}" "${ENV[@]}" -e TARGET="$TARGET" -e ARCH="$ARCH" "$IMAGE" \
    bash -c '/kit/build/build-quic-probe.sh /kit /sources /out "$TARGET" "$ARCH"; rc=$?;
             [ -z "$OWNER" ] || chown -R "$OWNER" /out /work /sources ${CCACHE_DIR:-}
             exit $rc'
