#!/bin/bash
# Builds the portable SDL3 FreeRDP client for this machine's architecture
# in the build container (podman or docker):
#
#   ./build.sh [output dir, default ./dist]
#
# Sources are downloaded once into ~/.cache/rdp-release-kit/sources;
# compiled objects are kept by ccache in ~/.cache/rdp-release-kit/ccache.
# HOST=1 builds the Linux host instead (freerdp-host-<version>-linux-<arch>.tar.xz:
# FreeRDP's shadow server for GNOME and X11 desktops, build/build-sdl3-client.sh),
# in the same image with the host's headers on top (build/linux/host.Dockerfile).
# SRC_<name>=<dir> builds a source from a local checkout (see
# build/overrides.sh; not for releases).
set -euo pipefail

KIT=$(cd "$(dirname "$0")" && pwd)
OUT=$(mkdir -p "${1:-$KIT/dist}" && cd "${1:-$KIT/dist}" && pwd)
SOURCES=${SOURCES:-$HOME/.cache/rdp-release-kit/sources}
mkdir -p "$SOURCES"
# docker first: the builds are tested with it (podman: see README)
ENGINE=${ENGINE:-$(command -v docker || command -v podman)}
IMAGE=rdp-release-kit-build
# who the files the container writes should belong to: docker runs it as
# root, rootless podman already as this user (a chown would map the uid
# through the user namespace and lock this user out)
owner() { case "$ENGINE" in *docker) echo "$(id -u):$(id -g)" ;; esac; }
# the build tree stays on the host: logs survive a failure, and a rebuild
# can reuse it
WORK=${WORK:-$HOME/.cache/rdp-release-kit/work-$(uname -m)${HOST:+-host}}
mkdir -p "$WORK"
# the compiler cache, shared by every run on this machine; CCACHE=off
# builds without it
CCACHE=${CCACHE:-$HOME/.cache/rdp-release-kit/ccache/linux-$(uname -m)}
CACHE=()
if [ "$CCACHE" != off ]; then
    mkdir -p "$CCACHE"
    CACHE=(-v "$CCACHE":/ccache -e CCACHE_DIR=/ccache)
fi

# SRC_<name>=<dir> or sources.local: a local source (development only)
# shellcheck source=build/overrides.sh
. "$KIT/build/overrides.sh"
overrides "$WORK"
# LTO=off: FreeRDP without link-time optimisation, for a local FreeRDP only
if [ -n "${LTO:-}" ]; then
    if [ "$LTO" != off ] || [[ $OVERRIDDEN != *" freerdp "* ]]; then
        echo "LTO=off is for a local FreeRDP only (SRC_freerdp=<dir>)" >&2
        exit 1
    fi
    OVERRIDE+=(-e LTO=off)
fi

"$ENGINE" build -q -t "$IMAGE" -f "$KIT/build/Dockerfile" "$KIT/build" > /dev/null
if [ -n "${HOST:-}" ]; then
    "$ENGINE" build -q -t "$IMAGE-host" --build-arg BASE="$IMAGE" \
        -f "$KIT/build/linux/host.Dockerfile" "$KIT/build/linux" > /dev/null
    IMAGE=$IMAGE-host
fi
# the single quotes are for the container's shell
# shellcheck disable=SC2016
"$ENGINE" run --rm -e GITHUB_SHA="${GITHUB_SHA:-$(git -C "$KIT" rev-parse HEAD 2> /dev/null)}" -v "$KIT":/kit:ro -v "$SOURCES":/sources -v "$OUT":/out -v "$WORK":/work \
    "${CACHE[@]}" "${OVERRIDE[@]}" -e OWNER="$(owner)" -e HOST="${HOST:-}" -e GPL_HOST="${GPL_HOST:-}" \
    -e QUIC="${QUIC:-}" -e QUIC_FREERDP="${QUIC_FREERDP:-}" "$IMAGE" \
    bash -c '/kit/build/build-sdl3-client.sh /kit /sources /out; rc=$?;
             [ -z "$OWNER" ] || chown -R "$OWNER" /out /work ${CCACHE_DIR:-}; exit $rc'
# the "-gpl" host (GPL_HOST=1, x265 linked): its corresponding source as release assets beside it
if [ -n "${GPL_HOST:-}" ]; then
    SOURCES=$SOURCES "$KIT/build/gpl-sources.sh" --host-gpl "$OUT/gpl-source" \
        "${GITHUB_SHA:-$(git -C "$KIT" rev-parse HEAD)}"
fi
