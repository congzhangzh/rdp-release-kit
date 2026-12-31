#!/bin/bash
# The demo groups' web entries (demo-groups.v5: How it connects 4-6, Devices 3-4, Clipboard 3-4, Codecs
# and stats 3-4), one entry per call, against the one server of test/demo-groups/bed.sh (BED_NAME):
#
#   web-demo.sh <entry> <page dir> <out dir>
#
# entries: connect-ws (the page over WebSocket, websockify in front of the server's 3388), connect-iwa (the
# page installed as an Isolated Web App: its own TCP to 3388), connect-wt (WebTransport, QUIC, to 3388),
# camera, usb (CI only: DEMO_DEVICES=on), clip-text, clip-files, stats, codecs; soul (a bed with BED_DESKTOP=soul), sesman-soul (and BED_SESMAN=on).
#
# The client is a computer of its own: a container (web-client.Containerfile, image demo-web-client) in
# the server's network namespace, so the page reaches the server at 127.0.0.1:3388 as on the server
# itself, and nothing is published on this machine's ports. There the page is served on 127.0.0.1:8199
# by a plain static server (no COOP/COEP, as GitHub Pages: the page's own service worker isolates it),
# and web-demo.mjs drives headless Chromium (as the container's root: rootless, that is this user, who owns
# <out dir>). What the driver must read on the server (the remote
# clipboard, a pasted file) it asks for through <out dir>/rpc: this script runs each request as the
# desktop's user (bed.sh as), or "@scene" as bed.sh scene, and writes the answer beside it.
#
# Out: <out dir>/<entry>.mp4 (the clip at 1080p; record-demos encodes the site's 720p), <entry>-*.png
# (the screenshots that prove it), checks.txt (PASS/FAIL), page.log, chrome.log. Exit 0 only when every
# check passed: an entry that fell back, or a form that cannot run here, fails and publishes nothing.
# WEB_RUN_OPTS=<options> adds options to the client's container (CI: --security-opt apparmor=unconfined,
# as bed.sh's SERVER_RUN_OPTS).
set -uo pipefail
ENTRY=${1:?usage: web-demo.sh <entry> <page dir> <out dir>}
PAGE=$(realpath "${2:?}")
OUT=${3:?}
HERE=$(cd "$(dirname "$0")" && pwd)
BED=${BED:-$HERE/bed.sh}
PODMAN=${PODMAN:-podman}
SERVER=${BED_NAME:-demo-bed}-server
# the client image, tagged by its Containerfile: a changed file builds a new one, never reuses a stale image
IMAGE=${CLIENT_IMAGE:-demo-web-client:$(sha256sum "$HERE/web-client.Containerfile" | cut -c1-12)}
mkdir -p "$OUT"; OUT=$(realpath "$OUT")
rm -rf "$OUT/rpc"; mkdir -p "$OUT/rpc"
$PODMAN container exists "$SERVER" || { echo "web-demo.sh: no server $SERVER (bed.sh up first)" >&2; exit 2; }
$PODMAN image exists "$IMAGE" ||
    $PODMAN build -q -t "$IMAGE" -f "$HERE/web-client.Containerfile" "$HERE" > /dev/null ||
    { echo "web-demo.sh: the client image did not build" >&2; exit 2; }
# the server's WebTransport certificate hashes (the whole list the page pins), from the server itself
$PODMAN exec "$SERVER" cat /home/tester/.config/freerdp/shadow/webtransport/hashes.json > "$OUT/webtransport-hashes.json" 2> /dev/null || true
read -r -a opts <<< "${WEB_RUN_OPTS:-}"
# usb: the runner's test device node(s) (CLIENT_DEVICES, record.sh plugs it in), and Chromium's policy that lets
# the page use it without the chooser (in this client container only; 7531:260 = 1d6b:0104, usbip-device.py's)
[ -z "${CLIENT_DEVICES:-}" ] || for d in $CLIENT_DEVICES; do opts+=(--device "$d"); done
if [ "$ENTRY" = usb ]; then
    mkdir -p "$OUT/policy"
    echo '{"WebUsbAllowDevicesForUrls": [{"devices": [{"vendor_id": 7531, "product_id": 260}], "urls": ["http://127.0.0.1:8199"]}]}' \
        > "$OUT/policy/kit-webusb.json"
    opts+=(-v "$OUT/policy":/etc/chromium/policies/managed:ro)
fi
NAME=${SERVER%-server}-web-client
$PODMAN rm -f "$NAME" > /dev/null 2>&1
$PODMAN run -d --name "$NAME" --network "container:$SERVER" --user 0 --shm-size=1g "${opts[@]}" \
    -e ENTRY="$ENTRY" -e DEMO_KIT="${DEMO_KIT:-}" -e DEMO_EXTRA="${DEMO_EXTRA:-}" -e DEMO_PARTS="${DEMO_PARTS:-}" \
    -e DEMO_AV1_DECODER="${DEMO_AV1_DECODER:-}" -e DEMO_DEVICES="${DEMO_DEVICES:-off}" \
    -v "$PAGE":/page:ro -v "$HERE":/drv:ro -v "$OUT":/out "$IMAGE" bash -c '
        python3 -m http.server 8199 --bind 127.0.0.1 -d /page > /out/page-server.log 2>&1 &
        [[ $ENTRY != connect-ws && $ENTRY != sesman-soul ]] || websockify 127.0.0.1:3390 127.0.0.1:3388 > /out/websockify.log 2>&1 &
        [ "$ENTRY" != connect-iwa ] || python3 -m http.server 8080 --bind 127.0.0.1 -d /page > /out/iwa-server.log 2>&1 &
        # usb: a headed Chromium on its own X server; :74, clear of the server'"'"'s Xwayland (:0, :1) in this namespace
        if [ "$ENTRY" = usb ]; then Xvfb :74 -nolisten tcp -screen 0 1920x1080x24 > /out/xvfb.log 2>&1 & export DISPLAY=:74; fi
        sleep 1
        node /drv/web-demo.mjs "$ENTRY" /out "/out/$ENTRY.mp4"' > /dev/null || { echo "web-demo.sh: the client did not start" >&2; exit 2; }
# the server-side requests, until the client is done
while $PODMAN container inspect -f '{{.State.Running}}' "$NAME" 2> /dev/null | grep -q true; do
    for req in "$OUT"/rpc/*.req; do
        [ -e "$req" ] || continue
        res=${req%.req}.res
        cmd=$(cat "$req")
        # "@<bed.sh command>" (e.g. @scene), else a command as the desktop's user
        if [[ $cmd == @* ]]; then BED_NAME=${SERVER%-server} PODMAN=$PODMAN "$BED" ${cmd#@} > "$res.tmp" 2>&1
        else BED_NAME=${SERVER%-server} PODMAN=$PODMAN "$BED" as "$cmd" > "$res.tmp" 2>&1; fi
        echo "exit $?" >> "$res.tmp"
        rm -f "$req"; mv "$res.tmp" "$res"
    done
    sleep 0.3
done
status=$($PODMAN container inspect -f '{{.State.ExitCode}}' "$NAME")
$PODMAN logs "$NAME" > "$OUT/driver.log" 2>&1
$PODMAN rm -f "$NAME" > /dev/null
cat "$OUT/checks.txt" 2> /dev/null
exit "$status"
