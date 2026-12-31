#!/bin/bash
# Records one entry of the demo groups (test/demo-groups/groups.json) on a server of its own:
#
#   test/demo-groups/record.sh <entry> <host archive> <page dir> [out dir]
#
# <entry>: web-<x> (test/demo-groups/web-demo.sh <x>) or desktop-<y> (test/demo-groups/desktop.sh, the Linux
# client archive in CLIENT_ARCHIVE=<sdl3-freerdp-*-linux-x86_64.tar.xz>);
# <host archive>: freerdp-host-*-linux-x86_64.tar.xz, the server (bed.sh); <page dir>: FreeRDP Web, unpacked
# (freerdp-web-*.zip). Out (default dist/demo-groups/<entry>): <entry>.mp4 and <entry>.jpg as the site's videos
# (720p, H.264 CRF 28; the poster is the entry's proof picture), demo.json (this entry's piece: its group,
# title, caption, what it was recorded with, its checks), checks.txt, the run's logs and pictures in run/, the
# server's in bed/. Exit 0 only when every check of the entry passed: nothing is written as a video otherwise.
#
# The camera and USB entries need the server's devices (DEMO_DEVICES=on: the runner's v4l2loopback and
# vhci-hcd), which are the kernel's, shared with whatever runs on the machine: they run on a CI runner only
# ($GITHUB_ACTIONS), never on a developer's machine. PODMAN=<command> (CI: a rootful podman) for both
# containers.
set -uo pipefail
ENTRY=${1:?usage: record.sh <entry> <host archive> <page dir> [out dir]}
HERE=$(cd "$(dirname "$0")" && pwd)
KIT=$(cd "$HERE/../.." && pwd)
HOST=$(realpath "${2:?the host archive}")
PAGE=$(realpath "${3:?the page dir}")
OUT=${4:-$KIT/dist/demo-groups/$ENTRY}
rm -rf "$OUT"; mkdir -p "$OUT"; OUT=$(realpath "$OUT")
export BED_NAME=dg-$ENTRY
# the desktop: GNOME, or our own Soul for its entries
[ "${ENTRY##*-}" != soul ] || export BED_DESKTOP=soul
# ...started by the session manager at the first login
[[ $ENTRY != *-sesman-* ]] || export BED_SESMAN=on
# a demo ("entries") or a test ("tests": checked, never published)
python3 -c 'import json, sys; g = json.load(open(sys.argv[1], encoding="utf-8")); sys.exit(sys.argv[2] not in g["entries"] and sys.argv[2] not in g.get("tests", {}))' \
    "$HERE/groups.json" "$ENTRY" || { echo "record.sh: $ENTRY is not in groups.json" >&2; exit 2; }

# the devices, CI only
PIDS=()
cleanup() {
    for p in "${PIDS[@]}"; do kill "$p" 2> /dev/null || true; done
    "$HERE/bed.sh" down "$OUT/bed" > /dev/null 2>&1 || true
    [ -z "${HUB_NET:-}" ] || ${PODMAN:-podman} network rm -f "$HUB_NET" > /dev/null 2>&1 || true
}
trap cleanup EXIT
if [ "$ENTRY" = desktop-hub ]; then
    # three computers on a network of their own that leads nowhere; the server is rdp-kit-server from PyPI
    export HUB_NET=$BED_NAME-net BED_PACKAGE=on BED_HOSTNAME=office
    ${PODMAN:-podman} network create --internal --disable-dns --subnet 192.0.2.0/24 "$HUB_NET" > /dev/null ||
        { echo "FAIL  the hub's network" | tee "$OUT/checks.txt"; exit 1; }
    export SERVER_RUN_OPTS="${SERVER_RUN_OPTS:-} --network $HUB_NET --ip 192.0.2.20 --add-host hub.example:192.0.2.10"
fi
case $ENTRY in
*-camera | *-usb | *-usb-*)
    [ "${GITHUB_ACTIONS:-}" = true ] ||
        { echo "record.sh: $ENTRY needs the machine's camera and USB devices: a CI runner only" >&2; exit 2; }
    export DEMO_DEVICES=on ;;
esac
case $ENTRY in
*-camera)
    # v4l2loopback: /dev/video41 "FreeRDP Camera", the server's camera (test/linux-camera/module.sh); its
    # v4l2-ctl is v4l-utils, not on the runner (the camera jobs install it in test/linux-camera/runner-setup.sh)
    command -v v4l2-ctl > /dev/null || { sudo apt-get update -q && sudo apt-get install -y -q --no-install-recommends v4l-utils; } \
        > "$OUT/apt-v4l-utils.log" 2>&1 || { echo "FAIL  v4l-utils (apt: $OUT/apt-v4l-utils.log)" | tee "$OUT/checks.txt"; exit 1; }
    "$KIT/test/linux-camera/module.sh" kernel "$OUT/module" || { echo "FAIL  v4l2loopback" | tee "$OUT/checks.txt"; exit 1; } ;;
*-usb | *-usb-*)
    # vhci-hcd before the bed: the server plugs its copy of the client's device in there, and bed.sh up lets the
    # server's user write its attach file only if it exists by then (desktop-usb had none)
    sudo modprobe vhci-hcd || { echo "FAIL  vhci-hcd" | tee "$OUT/checks.txt"; exit 1; } ;;&
web-usb)
    # the test device the browser lends: usbip-device.py's vendor-class 1d6b:0104 on vhci-hcd (as test/usb-web)
    KIT_USB_VENDOR=1 python3 -I "$KIT/test/usb-host/usbip-device.py" serve "$OUT/usbip-device.log" &
    PIDS+=($!)
    for _ in $(seq 1 20); do (exec 3<> /dev/tcp/127.0.0.1/3240) 2> /dev/null && break; sleep 0.5; done
    sudo python3 -I "$KIT/test/usb-host/usbip-device.py" attach > "$OUT/usb-attach.log" 2>&1
    node=""
    for _ in $(seq 1 20); do
        for d in /sys/bus/usb/devices/*; do
            [ "$(cat "$d/idVendor" 2> /dev/null)" = 1d6b ] && [ "$(cat "$d/idProduct" 2> /dev/null)" = 0104 ] &&
                node=$(printf '/dev/bus/usb/%03d/%03d' "$(cat "$d/busnum")" "$(cat "$d/devnum")")
        done
        [ -n "$node" ] && break; sleep 0.5
    done
    [ -n "$node" ] || { echo "FAIL  the test USB device (lsusb never listed 1d6b:0104)" | tee "$OUT/checks.txt"; exit 1; }
    sudo chmod a+rw "$node"
    export CLIENT_DEVICES=$node ;;
esac

echo "== $ENTRY: the server"
"$HERE/bed.sh" up "$HOST" "$OUT/bed" > "$OUT/bed-up.log" 2>&1 || { tail -20 "$OUT/bed-up.log"; echo "FAIL  the server" | tee "$OUT/checks.txt"; exit 1; }
grep -E "^== bed" "$OUT/bed-up.log"
echo "== $ENTRY: the visit"
NAME=${ENTRY#*-}
case $ENTRY in
web-*) timeout --kill-after=30 20m "$HERE/web-demo.sh" "$NAME" "$PAGE" "$OUT/run" ;;
desktop-hub) { "$HERE/bed.sh" scene && timeout --kill-after=30 20m "$HERE/hub.sh" "$OUT/run"; } ;;
desktop-*) timeout --kill-after=30 20m "$HERE/desktop.sh" "$(realpath "${CLIENT_ARCHIVE:?CLIENT_ARCHIVE: the Linux client}")" "$OUT/run" "$NAME" ;;
esac > "$OUT/visit.log" 2>&1
status=$?
"$HERE/bed.sh" down "$OUT/bed" > "$OUT/bed-down.log" 2>&1
# the checks: web-demo.sh's run/checks.txt, desktop.sh's run/result.txt (every line of its entry, a failed
# scene too, which never reaches run/<entry>/result.txt)
cat "$OUT/run/checks.txt" "$OUT/run/result.txt" > "$OUT/checks.txt" 2> /dev/null
cat "$OUT/checks.txt"
# a test: its checks decide and nothing is published. "expect": "fail" with its "signature" (a regex on the checks):
# that failure is the known one (XFAIL: passes, the bug is still there); passing is news (XPASS: fails, so that
# someone drops "expect" now that the fix is in); any other failure fails
if python3 -c 'import json, sys; sys.exit(sys.argv[2] not in json.load(open(sys.argv[1], encoding="utf-8")).get("tests", {}))' \
    "$HERE/groups.json" "$ENTRY"; then
    { read -r expect; read -r signature; } < <(python3 -c 'import json, sys
t = json.load(open(sys.argv[1], encoding="utf-8"))["tests"][sys.argv[2]]
print(t.get("expect", "")); print(t.get("signature", ""))' "$HERE/groups.json" "$ENTRY")
    failed=0
    { [ "$status" -ne 0 ] || grep -q '^FAIL' "$OUT/checks.txt"; } && failed=1
    if [ "$expect" = fail ]; then
        [ $failed = 0 ] && { echo "XPASS  $ENTRY: it passes, the fix is in: drop \"expect\" in groups.json tests" | tee -a "$OUT/checks.txt"; exit 1; }
        [ -n "$signature" ] && grep -qE -- "$signature" "$OUT/checks.txt" &&
            { echo "XFAIL  $ENTRY: the known failure ($signature)" | tee -a "$OUT/checks.txt"; exit 0; }
        tail -20 "$OUT/visit.log"
        echo "FAIL  $ENTRY: not the known failure ($signature)" | tee -a "$OUT/checks.txt"
        exit 1
    fi
    [ $failed = 0 ] && { echo "PASS  $ENTRY: the test" | tee -a "$OUT/checks.txt"; exit 0; }
    tail -20 "$OUT/visit.log"
    echo "FAIL  $ENTRY: the test" | tee -a "$OUT/checks.txt"
    exit 1
fi
raw=$OUT/run/$NAME.mp4
if [ "$status" -ne 0 ] || [ ! -s "$raw" ] || grep -q '^FAIL' "$OUT/checks.txt"; then
    tail -20 "$OUT/visit.log"
    echo "FAIL  the $ENTRY demo: not published (exit $status)"
    exit 1
fi

# as the site's videos (record-demos.sh): 720p, H.264 CRF 28, no sound; desktop.sh writes it so already (copied,
# not encoded twice), web-demo.sh's 1080p capture is encoded here; the poster is the proof picture
case $ENTRY in
desktop-*) cp "$raw" "$OUT/$ENTRY.mp4" ;;
*) ffmpeg -v error -y -i "$raw" -vf "scale=1280:720:flags=lanczos,format=yuv420p" -c:v libx264 -crf 28 -preset slow \
    -profile:v high -an -movflags +faststart "$OUT/$ENTRY.mp4" || exit 1 ;;
esac
# desktop.sh's own picture, else the entry's proof picture (groups.json "poster")
[ ! -s "$OUT/run/$NAME.jpg" ] || cp "$OUT/run/$NAME.jpg" "$OUT/$ENTRY.jpg"
poster=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["entries"][sys.argv[2]].get("poster", ""))' \
    "$HERE/groups.json" "$ENTRY")
if [ -s "$OUT/$ENTRY.jpg" ]; then
    :
elif [ -n "$poster" ] && [ -s "$OUT/run/$poster" ]; then
    ffmpeg -v error -y -i "$OUT/run/$poster" -vf scale=1280:720:flags=lanczos -q:v 4 "$OUT/$ENTRY.jpg"
else
    len=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$raw")
    ffmpeg -v error -y -ss "$(awk -v d="$len" 'BEGIN { printf "%.1f", d * 0.7 }')" -i "$raw" -frames:v 1 \
        -vf scale=1280:720:flags=lanczos -q:v 4 "$OUT/$ENTRY.jpg"
fi
# this entry's piece of demo.json: what it was recorded with, read from the inputs themselves
python3 - "$HERE/groups.json" "$ENTRY" "$OUT" "$PAGE/MANIFEST" "$OUT/bed/MANIFEST" "${KIT_COMMIT:-$(git -C "$KIT" rev-parse HEAD)}" << 'EOF'
import datetime, json, re, sys
groups_file, entry, out, page_manifest, host_manifest, kit = sys.argv[1:7]
g = json.load(open(groups_file, encoding="utf-8"))
e = g["entries"][entry]
def first(path, rx):
    try:
        m = re.search(rx, open(path, encoding="utf-8", errors="replace").read(), re.M)
        return m.group(1) if m else ""
    except OSError:
        return ""
# date, version: what the page shows under the video; the host's name in its MANIFEST may end with a comma
recorded = {"date": f"{datetime.datetime.now(datetime.timezone.utc):%Y-%m-%d}", "version": first(page_manifest, r"^\s+freerdp\s+(\d{8}\.\d+)"),
            "kit": kit, "page": first(page_manifest, r"^page: freerdp-web (\S+)"),
            "freerdp": first(page_manifest, r"^\s+freerdp\s+(\S+)"), "host": first(host_manifest, r"(\S*20\d{6}\.\d+[^\s,;]*)")}
if entry == "desktop-hub":   # server and app are the packages from PyPI, not this round's files
    recorded["version"] = recorded["freerdp"] = first(host_manifest, r"(20\d{6}\.\d+)")
    del recorded["page"]
checks = [l.rstrip("\n") for l in open(f"{out}/checks.txt", encoding="utf-8") if l.startswith(("PASS", "NOTE"))]
piece = {"recorded": {"kit": kit}, "videos": [{"title": e["title"], "src": f"demo/{entry}.mp4", "poster": f"demo/{entry}.jpg",
         "caption": e["caption"], "recorded": recorded, "checks": checks}]}
json.dump(piece, open(f"{out}/demo.json", "w", encoding="utf-8"), indent=2, ensure_ascii=False)
print(f"== {entry}: {e['title']}")
EOF
echo "PASS  the $ENTRY demo: $OUT/$ENTRY.mp4"
