#!/bin/bash
# The desktop client's entries of the demo groups (demo-groups.v5), recorded against the bed
# (test/demo-groups/bed.sh up must have run, with the same BED_NAME):
#
#   test/demo-groups/desktop.sh <client archive> <out dir> <entry>...
#
# entries: tcp udp quic (How it connects 1-3), camera usb (Devices 1-2; DEMO_DEVICES=on beds
# only, CI), clip-text clip-files (Clipboard 1-2), stats codecs (Codecs and stats 1-2). Each runs
# in a client container of its own (test/demo-groups/desktop/Dockerfile) that joins the bed's
# network namespace; inside.sh drives it and checks what the client reports. An entry that fails
# its check leaves no video, only its logs and a FAIL line: nothing goes out under a wrong label.
# Out, per entry: <entry>.mp4 (720p, H.264 CRF 28, as the site's videos), <entry>.jpg (the proof
# screenshot: the overlay naming the transport or the form), <entry>/ (raw screenshots, the
# client's logs and numbers, result.txt), and result.txt with every entry's lines.
# DESKTOP_RUN_OPTS=<options> adds options to the client's container (CI: --security-opt
# apparmor=unconfined, as bed.sh's SERVER_RUN_OPTS: the clipboard's FUSE mount needs it under
# Ubuntu's rootful podman profile).
set -uo pipefail
KIT=$(cd "$(dirname "$0")/../.." && pwd)
HERE=$KIT/test/demo-groups
PODMAN=${PODMAN:-podman}
BED=${BED_NAME:-demo-bed}-server
CLIENT=$(realpath "${1:?usage: desktop.sh <client archive> <out dir> <entry>...}") || exit 2
OUT=${2:?}
shift 2
mkdir -p "$OUT"
OUT=$(realpath "$OUT")
$PODMAN container exists "$BED" || { echo "desktop.sh: no bed $BED (bed.sh up first)" >&2; exit 2; }
$PODMAN build -q -t kit-demo-groups-desktop "$HERE/desktop" > "$OUT/image-build.log" 2>&1 ||
    { tail -20 "$OUT/image-build.log"; exit 1; }
bed() { BED_NAME=${BED%-server} "$HERE/bed.sh" as "$@"; }

bedjs() { BED_NAME=${BED%-server} "$HERE/bed.sh" eval "$1" 2> /dev/null; }
# the texts the clipboard entries carry (test/demo-groups/desktop/inside.sh has the same)
LAPTOP_TEXT="Hello from the laptop: copied here, pasted on the remote desktop."
SERVER_NOTE="A note on the remote desktop: copied in Files there, pasted on the laptop, opened here."
LAPTOP_NOTE="A note written on the laptop: copied here, pasted in Files on the remote desktop, opened there."

# prepare <entry>: the same moving content (bed.sh scene, started afresh), no window of the last
# entry; the clipboard entries get Files below the video and the text, on an empty Pictures
# (clip-text) or on Documents with the remote's note (clip-files)
prepare() {
    bed "pkill -x nautilus; pkill -x loupe; rm -rf ~/Pictures ~/Documents; mkdir -p ~/Pictures ~/Documents" \
        > /dev/null 2>&1
    BED_NAME=${BED%-server} "$HERE/bed.sh" scene > /dev/null || return 1
    local dir=
    case $1 in
        clip-text) dir=Pictures ;;
        clip-files) dir=Documents; bed "printf '%s\n' '$SERVER_NOTE' > ~/Documents/server-note.txt" ;;
    esac
    if [ -n "$dir" ]; then
        bed "systemctl --user reset-failed demo-files 2> /dev/null; \
            systemd-run --user --unit=demo-files nautilus --new-window ~/$dir" > /dev/null 2>&1
        sleep 4
        bedjs "global.get_window_actors().forEach(a => { const w = a.meta_window; \
            if (w.get_title() === '$dir') w.move_resize_frame(true, 30, 580, 1540, 300); }); 'placed'" > /dev/null
        sleep 1
    fi
    # the desktop, not the overview
    for _ in 1 2 3 4 5; do
        bedjs "Main.overview.hide(); Main.overview.visible" | grep -q "'false'" && return 0
        sleep 1
    done
}
USB_NOTE="A note on the laptop's USB stick, read on the remote desktop."
# usb_stick on|off: the laptop's USB stick on the runner (CI only: vhci-hcd, the host kernel's), a USB
# mass-storage device in userspace (usbip-stick.py: 0525:a4a5, a FAT image labelled LAPTOP holding USB_NOTE)
# plugged into this machine's vhci-hcd. Not the kernel's g_mass_storage: the runner kernel has no dummy_hcd,
# and on usbip-vudc the gadget stopped answering once redirected (kit run 48981937261). Its log, every
# control request and SCSI command: <out>/usb/stick-device.log; the steps: <out>/usb/stick.log
usb_stick() {
    local log=$OUT/usb/stick.log img=$OUT/usb/stick.img d
    if [ "$1" = off ]; then
        [ -s "$OUT/usb/vhci-port" ] && sudo env GITHUB_ACTIONS="${GITHUB_ACTIONS:-}" python3 -I "$HERE/usbip-stick.py" detach "$(cat "$OUT/usb/vhci-port")" >> "$log" 2>&1
        [ -s "$OUT/usb/stick.pid" ] && sudo kill "$(cat "$OUT/usb/stick.pid")" >> "$log" 2>&1
        [ -s "$OUT/usb/usbmon.pid" ] && sudo kill "$(cat "$OUT/usb/usbmon.pid")" >> "$log" 2>&1
        return 0
    fi
    : > "$log"
    { command -v mkfs.vfat > /dev/null && command -v mcopy > /dev/null; } ||
        { sudo apt-get update -q && sudo apt-get install -y -q dosfstools mtools; } >> "$log" 2>&1 || return 1
    rm -f "$img" "$OUT/usb/vhci-port"
    { truncate -s 64M "$img" && mkfs.vfat -n LAPTOP "$img" && printf '%s\n' "$USB_NOTE" > "$OUT/usb/usb-note.txt" &&
        mcopy -i "$img" "$OUT/usb/usb-note.txt" ::/; } >> "$log" 2>&1 || { echo "the stick's image failed" >> "$log"; return 1; }
    sudo modprobe vhci-hcd >> "$log" 2>&1 || return 1
    # every URB on every bus, the stick's (1-1) and the remote's copies of it, with their times in µs: when a
    # request was submitted and when it completed (kit run 48983152023: each of the client's requests reached
    # the stick 5 s late)
    { sudo modprobe usbmon && sudo bash -c 'cat /sys/kernel/debug/usb/usbmon/0u > "$1" & echo $! > "$2"' _ \
        "$OUT/usb/usbmon.txt" "$OUT/usb/usbmon.pid"; } >> "$log" 2>&1 || echo "no usbmon" >> "$log"
    # root (vhci-hcd's attach file), in the background for the whole entry; its pid for usb_stick off
    # (sudo drops the environment: GITHUB_ACTIONS passed on, the script runs on a CI runner only)
    sudo env GITHUB_ACTIONS="${GITHUB_ACTIONS:-}" bash -c 'echo $$ > "$1"; exec python3 -I "$2" run "$3" "$4" "$5"' _ "$OUT/usb/stick.pid" "$HERE/usbip-stick.py" \
        "$img" "$OUT/usb/stick-device.log" "$OUT/usb/vhci-port" >> "$log" 2>&1 &
    for _ in $(seq 40); do
        for d in /sys/bus/usb/devices/*; do
            [ "$(cat "$d/idVendor" 2> /dev/null):$(cat "$d/idProduct" 2> /dev/null)" = 0525:a4a5 ] || continue
            printf '/dev/bus/usb/%03d/%03d\n' "$(cat "$d/busnum")" "$(cat "$d/devnum")" > "$OUT/usb/stick-node"
            echo "0525:a4a5 at $d (vhci-hcd port $(cat "$OUT/usb/vhci-port" 2> /dev/null)), $(cat "$OUT/usb/stick-node")" >> "$log"
            return 0
        done
        sleep 0.5
    done
    { echo "0525:a4a5 never listed"; tail -5 "$OUT/usb/stick-device.log"; sudo dmesg | tail -20; } >> "$log" 2>&1
    return 1
}
# server_step <entry> <dir>: once the client is connected (inside.sh's client-ready), the remote's
# part of a device entry; server-ready lets the client go on
server_step() {
    local entry=$1 d=$2
    for _ in $(seq 120); do [ -e "$d/client-ready" ] && break; sleep 0.5; done
    [ -e "$d/client-ready" ] || return 0
    case $entry in
        camera)
            # Snapshot, opened once the client's camera is the remote's FreeRDP Camera and PipeWire has it
            # (bed.sh camera)
            sleep 2
            BED_NAME=${BED%-server} "$HERE/bed.sh" camera > "$d/camera-server.log" 2>&1
            bed "systemctl --user reset-failed demo-snapshot 2> /dev/null; systemd-run --user --unit=demo-snapshot snapshot" \
                > /dev/null 2>&1
            sleep 6
            bedjs "global.get_window_actors().forEach(a => { const w = a.meta_window; \
                if (w.get_wm_class() && w.get_wm_class().toLowerCase().includes('snapshot')) w.move_resize_frame(true, 330, 100, 940, 700); }); 'placed'" \
                > /dev/null
            ;;
        usb)
            # GNOME mounts the stick and opens it in Files by itself (automount-open); if its automount does
            # not (a headless shell has no seat), the user mounts it with udisksctl, as Files would, and opens it
            local m= by=GNOME dev
            for _ in $(seq 40); do
                m=$(bed "ls -d /run/media/tester/LAPTOP 2> /dev/null")
                [ -n "$m" ] && break
                sleep 0.5
            done
            if [ -z "$m" ]; then
                by=udisksctl
                dev=$(bed "lsblk -rno PATH,LABEL | awk '\$2 == \"LAPTOP\" { print \$1 }' | tail -1" 2> /dev/null)
                { echo "== no automount; the stick: ${dev:-none}"; bed "lsblk -o PATH,LABEL,TRAN,SIZE"
                  [ -n "$dev" ] && bed "udevadm info -q path $dev; udisksctl mount -b $dev && systemd-run --user --unit=demo-files-usb nautilus /run/media/tester/LAPTOP"
                } > "$d/usb-server.log" 2>&1
                for _ in $(seq 20); do
                    m=$(bed "ls -d /run/media/tester/LAPTOP 2> /dev/null")
                    [ -n "$m" ] && break
                    sleep 0.5
                done
            fi
            echo "mount: ${m:-none} (by $by)" > "$d/server-wait"
            sleep 3
            bedjs "global.get_window_actors().forEach(a => { const w = a.meta_window; \
                if (w.get_title() === 'LAPTOP') w.move_resize_frame(true, 330, 150, 940, 560); }); 'placed'" > /dev/null
            ;;
    esac
    touch "$d/server-ready"
}
# server_check <entry> <result file>: what arrived on the remote desktop, read there
server_check() {
    local r=$2
    ok() { echo "PASS  $1" >> "$r"; }
    no() { echo "FAIL  $1" >> "$r"; }
    case $1 in
        clip-text)
            if bed "grep -q -F '$LAPTOP_TEXT' ~/sample.txt"; then ok "clip-text: the laptop's text is in Text Editor's file"
            else no "clip-text: the laptop's text is not in Text Editor's file"; fi
            # the first 24 bytes of the pasted picture: the PNG signature, then IHDR's width, height
            local hex size=none
            hex=$(bed "for f in ~/Pictures/*.png; do head -c 24 \"\$f\" | od -An -tx1; break; done" 2> /dev/null | tr -d ' \n')
            [ "${hex:0:16}" = 89504e470d0a1a0a ] && size=$((16#${hex:32:8}))x$((16#${hex:40:8}))
            if [ "$size" = "${PICTURE_W}x270" ]; then ok "clip-text: the laptop's picture, ${PICTURE_W}x270, is a PNG in Files on the remote"
            else no "clip-text: the laptop's picture (${PICTURE_W}x270) is not in Files on the remote (found: $size)"; fi
            ;;
        camera)
            # the client's picture reaches the FreeRDP Camera (the server writes it) and Snapshot
            # reads it (through PipeWire): both have the device open
            local users
            users=$($PODMAN exec "$BED" bash -c 'for p in /proc/[0-9]*; do ls -l $p/fd 2> /dev/null | grep -q /dev/video41 && cat $p/comm; done' \
                2> /dev/null | sort -u | tr '\n' ' ')
            if [[ $users == *freerdp-shadow* ]] && [ "$(wc -w <<< "$users")" -ge 2 ]; then
                ok "camera: the laptop's camera is the remote's FreeRDP Camera, read by Snapshot ($users)"
            else no "camera: the remote's FreeRDP Camera is not written and read (open by: ${users:-nobody})"; fi
            bed "systemctl --user stop demo-snapshot" > /dev/null 2>&1
            ;;
        usb)
            if [ "$(bed "cat /run/media/tester/LAPTOP/usb-note.txt" 2> /dev/null)" = "$USB_NOTE" ]; then
                ok "usb: the laptop's USB stick is mounted on the remote, its file read"
            else no "usb: the laptop's USB stick is not mounted on the remote ($(cat "$OUT/usb/server-wait" 2> /dev/null))"; fi
            if [ -n "$(bedjs "global.get_window_actors().filter(a => a.meta_window.get_title() === 'LAPTOP').length" | grep -o "'[1-9]")" ]; then
                ok "usb: Files opened it"
            else no "usb: Files did not open the stick"; fi
            # without a password: no polkit authentication was asked for (GNOME's dialog)
            if $PODMAN exec "$BED" journalctl -b --no-pager -o cat 2> /dev/null | grep -q -i -E 'polkit.*(authentication|auth_admin)|Authentication is required'; then
                no "usb: a password was asked for"
            else ok "usb: no password asked"; fi
            bed "udisksctl unmount -b \$(findmnt -n -o SOURCE /run/media/tester/LAPTOP) 2> /dev/null" > /dev/null 2>&1
            ;;
        clip-files)
            if [ "$(bed "cat ~/Documents/laptop-note.txt" 2> /dev/null)" = "$LAPTOP_NOTE" ]; then
                ok "clip-files: the laptop's file is in Files on the remote with its content"
            else no "clip-files: the laptop's file did not arrive in Files on the remote"; fi
            ;;
    esac
}

status=0
: > "$OUT/result.txt"
for entry in "$@"; do
    echo "== desktop: $entry"
    # this run's picture width, 481-511: a picture left from an earlier run never passes
    PICTURE_W=$((481 + RANDOM % 31))
    prepare "$entry" || { echo "FAIL  $entry: the bed's scene did not start" | tee -a "$OUT/result.txt"; status=1; continue; }
    d=$OUT/$entry
    rm -rf "$d"
    mkdir -p "$d"
    # the devices: CI only (a v4l2loopback camera, a kernel USB gadget: the host's own kernel)
    devopts=()
    case $entry in
        camera|usb)
            if [ "${GITHUB_ACTIONS:-}" != true ]; then
                echo "FAIL  $entry: CI only (its device is the host kernel's, shared with this computer's desktop)" |
                    tee -a "$OUT/result.txt"
                status=1
                continue
            fi
            ;;
    esac
    case $entry in
        camera) devopts=(--device /dev/video40) ;;
        usb)
            usb_stick on || { echo "FAIL  usb: no USB stick on this runner (g_mass_storage; $(tail -3 "$OUT/usb/stick.log" | tr '\n' ' '))" | tee -a "$OUT/result.txt"; usb_stick off; status=1; continue; }
            # the laptop's stick only, its own node: the remote's copy of it is a USB device of this same kernel
            # (vhci-hcd), 0525:a4a5 too, and a client that saw it redirected it as well, a loop (kit run 48984407366:
            # urbdrc's hotplug added the remote's 1-2 as a second stick, its opening held the client's select
            # configuration 5 s, the remote's set config timed out, then its second copy 1-3 the same, every 5 s)
            devopts=(--device "$(cat "$OUT/usb/stick-node")")
            ;;
    esac
    $PODMAN run --rm --name "${BED%-server}-desktop-$entry" --network container:"$BED" \
        --hostname laptop -e PICTURE_W="$PICTURE_W" --device /dev/fuse --cap-add SYS_ADMIN "${devopts[@]}" ${DESKTOP_RUN_OPTS:-} \
        -v "$CLIENT":/client.tar.xz:ro -v "$HERE/desktop/inside.sh":/inside.sh:ro -v "$d":/out \
        kit-demo-groups-desktop bash /inside.sh "$entry" > "$d/run.log" 2>&1 &
    pid=$!
    case $entry in camera|usb) server_step "$entry" "$d" ;; esac
    wait $pid
    rc=$?
    server_check "$entry" "$d/result.txt"
    # the runner's kernel log for the device entries (USB/IP, usb-storage, v4l2loopback): CI only
    case $entry in camera|usb) sudo dmesg -T 2> /dev/null | tail -150 > "$d/dmesg.txt" ;; esac
    [ "$entry" = usb ] && usb_stick off
    cat "$d/result.txt" >> "$OUT/result.txt" 2> /dev/null
    if [ $rc != 0 ] || ! [ -s "$d/raw.mp4" ] || grep -q '^FAIL' "$d/result.txt"; then
        echo "FAIL  $entry: no video (rc $rc)" | tee -a "$OUT/result.txt"
        status=1
        continue
    fi
    ffmpeg -v error -y -i "$d/raw.mp4" -vf "scale=1280:720:flags=lanczos,format=yuv420p" -c:v libx264 -crf 28 \
        -preset slow -profile:v high -an -movflags +faststart "$OUT/$entry.mp4"
    # the poster and the proof: the screenshot with the overlay (codecs: the first form's)
    png=$(ls "$d"/*.png 2> /dev/null | head -1)
    ffmpeg -v error -y -i "$png" -vf scale=1280:720:flags=lanczos -q:v 3 "$OUT/$entry.jpg"
    rm -f "$d/raw.mp4"
    grep '^PASS' "$d/result.txt"
done
exit $status
