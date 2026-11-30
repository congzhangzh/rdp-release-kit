#!/bin/bash
# FreeRDP's wlroots shadow subsystem (W1 sway, S1) against a headless sway, with the kit's own
# Linux client, in a throwaway container:
#
#   test/sway-host.sh <client archive> [out dir]
#
# The server is built in the test bed's image (test/sway-host/Dockerfile, Arch) from FreeRDP at
# SWAY_FREERDP=<commit> (fetched from the freerdp_linux_host row's repository), or the
# freerdp_linux_host pin of sources.lock. Nothing of it is shipped: it lives in the image.
# The checks (test/sway-host/inside.sh): a headless sway comes up (wlroots' headless backend,
# pixman: no GPU), the server picks the wlroots subsystem by name and shares its output
# (ext-image-copy-capture) with input through the virtual pointer and keyboard, a PAM login gets
# AV1 frames, typed keys reach a terminal in the session, and frames follow while it scrolls.
#
# Logs and screenshots go to dist/test/sway-host/ by default. PODMAN=<command> runs
# another podman (CI: a rootful one), RUN_OPTS=<options> adds options to the container.
set -uo pipefail

KIT=$(cd "$(dirname "$0")/.." && pwd)
CLIENT_ARCHIVE=${1:?usage: $0 <client archive> [out dir]}
OUT=${2:-$KIT/dist/test/sway-host}
[ -f "$CLIENT_ARCHIVE" ] || { echo "no archive: '$CLIENT_ARCHIVE'" >&2; exit 2; }
CLIENT_ARCHIVE=$(realpath "$CLIENT_ARCHIVE")
rm -rf "$OUT"
mkdir -p "$OUT"
OUT=$(realpath "$OUT")
PODMAN=${PODMAN:-podman}
read -r -a RUN_OPTS <<< "${RUN_OPTS:-}"
# the shared drives' check: the server's user mounts a FUSE file system (/dev/fuse, and the
# mount() of CAP_SYS_ADMIN for the image's set-uid fusermount3), as test/linux-host.sh
FUSE=()
[ -c /dev/fuse ] && FUSE=(--device /dev/fuse)
IMAGE=kit-sway-host-test
NAME=kit-sway-host-$$

read -r _ _ url sha < <(awk '$1 == "freerdp_linux_host"' "$KIT/sources.lock")
[[ $url == git+* ]] || { echo "sources.lock: freerdp_linux_host is not a git pin" >&2; exit 2; }
sha=${SWAY_FREERDP:-$sha}
ctx=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-$HOME/tmp}}/sway-host.XXXXXX")
trap 'rm -rf "$ctx"; $PODMAN rm -f "$NAME" > /dev/null 2>&1' EXIT
cp "$KIT/test/sway-host/Dockerfile" "$KIT/test/sway-host/clip-tool.c" "$ctx/"
if ! { git -C "$ctx" init -q src &&
    git -C "$ctx/src" fetch -q --depth 1 "${url#git+}" "$sha" &&
    [ "$(git -C "$ctx/src" rev-parse FETCH_HEAD)" = "$sha" ] &&
    git -C "$ctx/src" archive --prefix=freerdp/ -o "$ctx/freerdp.tar" FETCH_HEAD; }; then
    echo "freerdp $sha: fetch failed" >&2
    exit 1
fi
rm -rf "$ctx/src"
echo "== test bed (test/sway-host/Dockerfile, Arch, sway): freerdp ${sha:0:9}${SWAY_FREERDP:+ (SWAY_FREERDP)}"
$PODMAN build -q -t "$IMAGE" "$ctx" > "$OUT/image-build.log" 2>&1 ||
    { tail -40 "$OUT/image-build.log"; exit 1; }

echo "== client $(basename "$CLIENT_ARCHIVE")"
# the user's systemd (linger) runs sway and the server: systemd as PID 1; room for a session
# (see test/wasm-session.sh)
$PODMAN run -d --name "$NAME" --hostname sway-host-test --systemd=always --cap-add SYS_ADMIN,SYS_NICE \
    --pids-limit 4096 --shm-size=1g "${FUSE[@]}" "${RUN_OPTS[@]}" \
    -v "$CLIENT_ARCHIVE":/client.tar.xz:ro -v "$OUT":/out -v "$KIT/test/sway-host":/t:ro \
    "$IMAGE" > /dev/null || exit 1
$PODMAN exec "$NAME" bash /t/inside.sh
status=$?
echo "(logs and screenshots in $OUT)"
exit $status
