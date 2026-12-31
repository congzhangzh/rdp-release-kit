#!/bin/bash
# The hub's film (groups.json desktop-hub): reach a computer by its ID, through a hub of your own.
#
#   test/demo-groups/hub.sh <out dir>          after bed.sh up with BED_PACKAGE=on (record.sh does both)
#
# Three computers, each a container of its own on a network of their own (192.0.2.0/24, no way out):
#   hub.example  runs the hub                              office   the bed: GNOME and the server, installed with
#   laptop       where one sits, and the recorded display           `uvx rdp-kit-server install`
# Everything is typed as the README of rdp-kit-server says, with the released packages from PyPI, each in a
# terminal of the computer it belongs to (its xterm shows on the laptop's display). The codes are copied with
# the mouse, and each is used up in the film. Checked: the computer got an ID, the laptop's app reached it by
# that ID, and the desktop was there (the hub's list, the server's log, the client's window).
# Out: hub.mp4, result.txt, the terminals' text (*.txt), the hub's register (devices.txt), MANIFEST (the server
# package's own, for the stamp under the film).
set -uo pipefail
KIT=$(cd "$(dirname "$0")/../.." && pwd)
HERE=$KIT/test/demo-groups
PODMAN=${PODMAN:-podman}
BED=${BED_NAME:-demo-bed}
OUT=${1:?usage: hub.sh <out dir>}
mkdir -p "$OUT"; OUT=$(realpath "$OUT")
HUB=$BED-hub LAPTOP=$BED-laptop NET=${HUB_NET:?the network of record.sh}
read -r -a RUN_OPTS <<< "${DESKTOP_RUN_OPTS:-}"
LINE="Typed where I sit, saved on office."
status=0
ok() { echo "PASS  $*" | tee -a "$OUT/result.txt"; }
no() { echo "FAIL  $*" | tee -a "$OUT/result.txt"; status=1; }
: > "$OUT/result.txt"
trap '$PODMAN rm -f -t 0 "$HUB" "$LAPTOP" > /dev/null 2>&1' EXIT

{ $PODMAN build -q -t kit-demo-groups-desktop "$HERE/desktop" &&
    $PODMAN build -q -t kit-demo-groups-hub "$HERE/hub"; } > "$OUT/image-build.log" 2>&1 ||
    { tail -20 "$OUT/image-build.log"; no "hub: the image"; exit 1; }
# the client's package, fetched before the film (the film's network leads nowhere)
"$HERE/hub/packages.sh" kit-demo-groups-hub "$OUT/uv" rdp-kit-client rdp-kit-server > "$OUT/packages.log" 2>&1 ||
    { tail -5 "$OUT/packages.log"; no "hub: the packages from PyPI"; exit 1; }
for c in "$HUB 192.0.2.10 hub" "$LAPTOP 192.0.2.30 laptop"; do
    read -r name ip host <<< "$c"
    $PODMAN rm -f -t 0 "$name" > /dev/null 2>&1
    $PODMAN run -d --name "$name" --hostname "$host" --network "$NET" --ip "$ip" --add-host hub.example:192.0.2.10 \
        --shm-size 1g --device /dev/fuse --cap-add SYS_ADMIN "${RUN_OPTS[@]}" kit-demo-groups-hub sleep infinity > /dev/null &&
        "$HERE/hub/cache-in.sh" "$OUT/uv" "$name" /home/demo/.uv && $PODMAN exec "$name" chown -R demo: /home/demo/.uv ||
        { no "hub: $name did not start"; exit 1; }
done
$PODMAN cp "$HERE/hub/laptop.sh" "$LAPTOP:/laptop.sh"

# the laptop's display, then one terminal of each computer on it
as() { $PODMAN exec "$1" su "$2" -s /bin/bash -c "cd; $3"; }
as "$LAPTOP" demo "bash /laptop.sh display" || { no "hub: no display"; exit 1; }
U='export UV_CACHE_DIR=$HOME/.uv UV_OFFLINE=1 LANG=C.UTF-8'
terminal() { # <container> <user> <title> <geometry> <background>
    $PODMAN exec -d "$1" su "$2" -s /bin/bash -c "cd; $U WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=/tmp/film PS1='\u@\h:\w\$ ' XDG_RUNTIME_DIR=/tmp/xdg-film DISPLAY=192.0.2.30:73; \
        install -d -m 700 \$XDG_RUNTIME_DIR; \
        exec xterm -T '$3' -geometry $4 -fa 'DejaVu Sans Mono' -fs 13 -bg '$5' -fg '#e8e8e8' -xrm 'XTerm*selectToClipboard: false' \
            -l -lf /tmp/terminal.txt -e bash --norc"
}
terminal "$HUB" demo "1  The computer that runs the hub" 173x13+0+0 '#1c2733'
terminal "$BED-server" tester "2  The computer to reach" 173x13+0+350 '#2a2233'
terminal "$LAPTOP" demo "3  Where you sit" 173x13+0+700 '#1d2b22'
as "$LAPTOP" demo "LINE='$LINE' timeout 240 bash /laptop.sh film" > "$OUT/laptop.log" 2>&1
rc=$?
# as a stream, so that the files are ours: a rootful podman's (GitHub's) copies belong to root
rm -rf "$OUT/film"; mkdir "$OUT/film"; $PODMAN exec "$LAPTOP" tar -C /tmp/film -cf - . | tar -C "$OUT/film" --no-same-owner -xf - || no "hub: the film can't be copied out"
for f in raw.mp4 desktop.png driver.txt; do mv "$OUT/film/$f" "$OUT/$f" > /dev/null 2>&1; done
for c in "$HUB hub" "$BED-server office" "$LAPTOP laptop"; do $PODMAN exec "${c% *}" cat /tmp/terminal.txt > "$OUT/terminal-${c#* }.txt" 2> /dev/null; done
as "$HUB" demo "$U; uvx rdp-kit-server hub list" > "$OUT/devices.txt" 2>&1
BED_NAME=$BED "$HERE/bed.sh" journal > "$OUT/server.txt" 2>&1
rm -rf "$OUT/uv"

[ $rc = 0 ] || no "hub: the film's steps ended with $rc: $(tail -1 "$OUT/laptop.log")"
if grep -qE '^ *[0-9]{3} [0-9]{3} [0-9]{3}.*office' "$OUT/devices.txt"; then ok "hub: office is in the hub's list: $(grep office "$OUT/devices.txt" | head -1 | tr -s ' ')"
else no "hub: office is not in the hub's list"; fi
if grep -q 'the hub says: ready\|ready' "$OUT/terminal-laptop.txt"; then ok "hub: the laptop reached it by its ID"
else no "hub: the laptop did not reach it"; fi
if BED_NAME=$BED "$HERE/bed.sh" as "cat ~/sample.txt" 2> /dev/null | grep -qF "$LINE"; then ok "hub: the line typed at the laptop is saved in office's file"
else no "hub: the line typed at the laptop is not in office's file"; fi
[ -s "$OUT/desktop.png" ] || no "hub: no picture of the desktop"
# what no film should show: an error in one of the terminals
bad=$(cat "$OUT"/terminal-*.txt | grep -aiE 'failed|error|too many|traceback|fuse:' | head -1 | tr -d '\r')
[ -z "$bad" ] || no "hub: a terminal shows an error: $bad"
[ $status = 0 ] && [ -s "$OUT/raw.mp4" ] || exit 1
ffmpeg -v error -y -i "$OUT/raw.mp4" -vf "scale=1280:720:flags=lanczos,format=yuv420p" -c:v libx264 -crf 28 -preset slow \
    -profile:v high -an -movflags +faststart "$OUT/hub.mp4" &&
    ffmpeg -v error -y -i "$OUT/desktop.png" -vf scale=1280:720:flags=lanczos -q:v 3 "$OUT/hub.jpg" && rm -f "$OUT/raw.mp4"
