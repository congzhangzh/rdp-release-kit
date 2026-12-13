#!/bin/bash
# One desktop-client entry of the demo groups, inside the client's computer
# (test/demo-groups/desktop/Dockerfile), which shares the bed's network: the server is
# 127.0.0.1:3388. Run by test/demo-groups/desktop.sh:
#
#   inside.sh <entry>     tcp | udp | quic | stats | codecs | clip-text | clip-files | camera | usb
#
# The kit's Linux client is /client.tar.xz. A display of 1920x1080 (Xvfb :73: the bed's GNOME
# holds the low numbers, and X's abstract sockets are shared with it), Openbox, a terminal at
# the bottom where the client's command is typed, recorded to /out/raw.mp4. The client sends
# its overlay's numbers to a socket (/sdl-stats-ipc), read here: each entry's check reads what
# the client itself reports (its transport, the server's codec and chroma, its own pictures of
# that codec), and a mismatch FAILS the entry (no silent fallback, no caption alone). The
# overlay is shown with its hotkey (right Shift + I) at the moment the screenshot is taken.
# Out: /out/raw.mp4, /out/<entry>.png (the proof screenshot; codecs: one per form),
# /out/stats-<part>.jsonl, /out/client-<part>.log, /out/result.txt (PASS/FAIL lines).
set -uo pipefail
ENTRY=${1:?usage: inside.sh <entry>}
export DISPLAY=:73 LANG=C.UTF-8 XDG_RUNTIME_DIR=/tmp/xdg
install -d -m 700 "$XDG_RUNTIME_DIR"
OUT=/out
SOCK=/tmp/stats.sock
PW=kit-test-pw
fails=0
pass() { echo "PASS  $*" | tee -a "$OUT/result.txt"; }
fail() { echo "FAIL  $*" | tee -a "$OUT/result.txt"; fails=$((fails + 1)); }
: > "$OUT/result.txt"

tar -xJf /client.tar.xz -C /opt
CLIENT_DIR=$(dirname "$(ls /opt/sdl3-freerdp-*/bin/sdl-freerdp)")
export PATH=$CLIENT_DIR:$PATH

# the clipboard entries: a wider display (16:9 still), the session 1:1 at the left, the client
# computer's own windows (its terminal, a picture viewer) at the right
case $ENTRY in clip-*) SIZE=2240x1260 ;; *) SIZE=1920x1080 ;; esac
Xvfb :73 -screen 0 ${SIZE}x24 -nolisten tcp > "$OUT/xvfb.log" 2>&1 &
for _ in $(seq 50); do xdotool getdisplaygeometry > /dev/null 2>&1 && break; sleep 0.1; done
# Openbox's own Print binding (scrot) would take the key before the session: Print goes to
# GNOME, as with a desktop that leaves it to the window in front
mkdir -p ~/.config/openbox
sed '/<keybind key="[^"]*Print">/,/<\/keybind>/d' /etc/xdg/openbox/rc.xml > ~/.config/openbox/rc.xml
openbox > /dev/null 2>&1 &
sleep 1
xsetroot -solid '#203040'
pulseaudio --start --exit-idle-time=-1 > /dev/null 2>&1 || true
cd /root || exit 1
# the client's log goes to a file (WLOG, one per process, renamed after each part), so the
# terminal shows only the command
export WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=/tmp/wlog \
    WLOG_FILTER=com.freerdp.client.sdl.cliprdr:DEBUG,com.freerdp.channels.cliprdr.client:DEBUG
mkdir -p /tmp/wlog
# a device entry's channel at DEBUG: set before the terminal starts (the client takes the terminal's
# environment; an export in camera() or usb() never reached it)
case $ENTRY in
    camera) WLOG_FILTER="$WLOG_FILTER,com.freerdp.channels.rdpecam-device.client:DEBUG,com.freerdp.channels.rdpecam.client:DEBUG" ;;
    usb|usb-unopenable) WLOG_FILTER="$WLOG_FILTER,com.freerdp.channels.urbdrc.client:DEBUG" ;;
esac
case $ENTRY in
    clip-*) TERM_GEOMETRY=86x70+1630+0 ;;
    *) TERM_GEOMETRY=210x6+0+972 ;;
esac
xterm -T Terminal -geometry $TERM_GEOMETRY -fa 'DejaVu Sans Mono' -fs 11 -bg '#1d1f21' -fg '#e0e0e0' \
    -e bash --norc > /dev/null 2>&1 &
for _ in $(seq 50); do xdotool search --name '^Terminal$' > /dev/null 2>&1 && break; sleep 0.1; done
sleep 1
ffmpeg -hide_banner -loglevel error -y -f x11grab -draw_mouse 1 -framerate 30 -video_size $SIZE -i :73 \
    -c:v libx264 -preset veryfast -crf 16 -pix_fmt yuv420p "$OUT/raw.mp4" &
REC=$!
sleep 1.5

term() { xdotool search --name '^Terminal$' windowactivate --sync > /dev/null 2>&1; sleep 0.4; }
typed() { term; xdotool type --delay 22 "$1"; sleep 0.3; xdotool key Return; }
# connect <part> <options...>: the client's command, typed; its log and its numbers kept
connect() {
    local part=$1
    shift
    PART=$part
    rm -f "$SOCK"
    # the pointer away from the corners (the session's top left is GNOME's hot corner)
    xdotool mousemove 960 540
    rm -f /tmp/wlog/*
    # in the background (&): the clipboard entries type the laptop's own commands into this
    # terminal while the client runs (in the foreground they went to the client's input)
    typed "sdl-freerdp /v:127.0.0.1:3388 /u:tester /p:$PW /cert:tofu /size:1600x900 /sdl-stats-ipc:$SOCK $* &"
    for _ in $(seq 60); do [ -S "$SOCK" ] && break; sleep 0.5; done
    (socat -u UNIX-CONNECT:"$SOCK" - > "$OUT/stats-$part.jsonl" 2> /dev/null &)
    # the first picture: a frame decoded
    for _ in $(seq 60); do
        [ "$(last '.counters.RDPGFX_FRAMES_DECODED // 0')" -gt 0 ] 2> /dev/null && return 0
        sleep 0.5
    done
    cp /tmp/wlog/*.log "$OUT/client-$part.log" 2> /dev/null   # (a client that died keeps its log)
    fail "$part: no picture in 30 s ($(cat /tmp/wlog/*.log 2> /dev/null | grep -E 'ERROR' | tail -3 | tr '\n' ' '))"
    return 1
}
# last <jq expression>: of the newest line the client sent
last() { tail -1 "$OUT/stats-$PART.jsonl" 2> /dev/null | jq -r "$1" 2> /dev/null; }
overlay() { xdotool key --clearmodifiers Shift_R+i; sleep 1.2; }
shot() { ffmpeg -hide_banner -loglevel error -y -f x11grab -video_size $SIZE -i :73 -frames:v 1 "$OUT/$1.png"; }
disconnect() {
    pkill -INT -x sdl-freerdp
    for _ in $(seq 20); do pgrep -x sdl-freerdp > /dev/null || break; sleep 0.25; done
    pkill -KILL -x sdl-freerdp 2> /dev/null
    cat /tmp/wlog/*.log > "$OUT/client-$PART.log" 2> /dev/null
    sleep 1
}
finish() {
    kill -INT $REC
    wait $REC 2> /dev/null
    chmod -R a+rwX "$OUT"
    [ "$fails" = 0 ] || exit 1
    exit 0
}

# a way to connect: <part> <the transport the client must report, a regex> <options...>
transport() {
    local part=$1 want=$2
    shift 2
    connect "$part" "$@" || finish
    sleep 8
    overlay
    shot "$part"
    local got
    got=$(last '.strings.TRANSPORT // ""')
    if [[ $got =~ $want ]]; then pass "$part: the client reports transport \"$got\""; else
        fail "$part: the client reports transport \"$got\", not /$want/"; fi
    sleep 5
    overlay
    sleep 2
    disconnect
}

# one codec form: <codec> <chroma 420|444>; the server's codec and chroma and the client's own
# pictures of it, in software on both sides (no GPU here)
form() {
    local codec=$1 chroma=$2 part="codec-$1-$2" id caps
    connect "$part" "/gfx:$codec:i$chroma" +gfx-codec-strict || return
    sleep 3
    overlay
    sleep 3
    shot "$part"
    sleep 2
    overlay
    sleep 6
    case $codec-$chroma in HEVC-420) id=HEVC420 ;; HEVC-444) id=HEVC444 ;; *) id=AV1 ;; esac
    case $codec in AV1) caps=65536 ;; AV2) caps=131072 ;; *) caps=any ;; esac
    local scodec schroma enc pics
    scodec=$(last '.strings.SERVER_ENCODER_CODEC // ""')
    schroma=$(last '.counters.SERVER_ENCODER_CHROMA // 0')
    enc=$(last '.strings.SERVER_ENCODER // ""')
    pics=$(last ".counters.RDPGFX_CODECID_${id}_PICTURES // 0")
    if [ "$scodec" = "$codec" ] && [ "$schroma" = "$chroma" ] && [ "${pics:-0}" -ge 10 ] &&
        { [ $caps = any ] || [ "$(last '.counters.GFX_CAPS_VERSION')" = $caps ]; }; then
        pass "$part: the server encodes $scodec $schroma with $enc; the client decoded $pics pictures of it"
    else
        fail "$part: asked $codec $chroma, the server reports \"$scodec\" $schroma ($enc), the client decoded ${pics:-0} pictures as $id"
    fi
    disconnect
}

# --- the clipboard entries: the session 1:1 in the top left of a 2240x1260 display, the client
# computer's terminal and picture viewer on the right. The bed's windows (bed.sh
# scene, desktop.sh): Text Editor at 930,60 (640x495), Files at 30,580 (1540x300), in the
# server's 1600x900. A click is pressed and released as a hand does (xdotool's own click,
# press and release in the same instant, reaches the server as two clicks).
SCALE_NUM=1 SCALE_DEN=1
origin() {
    SDLWIN=$(xdotool search --name '^FreeRDP' | head -1)
    OX=$(xwininfo -id "$SDLWIN" | sed -n 's/.*Absolute upper-left X: *//p')
    OY=$(xwininfo -id "$SDLWIN" | sed -n 's/.*Absolute upper-left Y: *//p')
}
# at <x> <y>: the pointer to that point of the server's screen, the session's window in front
# with the keyboard (after the terminal had it: a click alone left the keys and the clipboard's
# news with the terminal under Openbox here)
at() {
    if [ "$(xdotool getwindowfocus 2> /dev/null)" != "$SDLWIN" ]; then
        xdotool windowactivate --sync "$SDLWIN" 2> /dev/null
        sleep 0.8
    fi
    xdotool mousemove $((OX + $1 * SCALE_NUM / SCALE_DEN)) $((OY + $2 * SCALE_NUM / SCALE_DEN))
    sleep 0.4
}
press() { xdotool mousedown 1; sleep 0.12; xdotool mouseup 1; sleep 0.5; }
twice() { xdotool mousedown 1; sleep 0.06; xdotool mouseup 1; sleep 0.08; xdotool mousedown 1; sleep 0.06; xdotool mouseup 1; sleep 0.6; }
# keys <chord>...: each chord as a hand plays it, the modifiers held a moment before the key
# and let go after it (xdotool's own ctrl+c, all at one instant, reached GNOME without its copy)
keys() {
    local chord part mods=() k m
    for chord in "$@"; do
        echo "$(date +%T.%N | cut -c1-12) keys $chord to \"$(xdotool getwindowfocus getwindowname 2> /dev/null)\"" >> "$OUT/driver.log"
        IFS=+ read -r -a part <<< "$chord"
        k=${part[-1]}
        mods=()
        for m in "${part[@]:0:${#part[@]}-1}"; do
            case $m in ctrl) mods+=(Control_L) ;; shift) mods+=(Shift_L) ;; alt) mods+=(Alt_L) ;; *) mods+=("$m") ;; esac
        done
        for m in "${mods[@]}"; do xdotool keydown "$m"; sleep 0.08; done
        xdotool keydown "$k"; sleep 0.06; xdotool keyup "$k"; sleep 0.08
        for m in "${mods[@]}"; do xdotool keyup "$m"; sleep 0.05; done
        sleep 0.15
    done
    sleep 0.3
}
clip_connect() {
    connect "$1" || finish
    # the window to the top left (Openbox centres it; the client's /window-position is not
    # taken by this SDL client)
    xdotool search --name '^FreeRDP' windowmove --sync 0 0 2> /dev/null
    sleep 0.5
    origin
    sleep 3
}
LAPTOP_TEXT="Hello from the laptop: copied here, pasted on the remote desktop."
SERVER_LINE="The same desktop in every part: this text, and the video beside it."
SERVER_NOTE="A note on the remote desktop: copied in Files there, pasted on the laptop, opened here."
LAPTOP_NOTE="A note written on the laptop: copied here, pasted in Files on the remote desktop, opened there."

clip_text() {
    # its width is this run's (PICTURE_W, from desktop.sh): what the remote pastes must be it,
    # not a picture an earlier run left on a clipboard. testsrc2 makes only even widths (an odd one came out a pixel
    # narrower: kit run 49077834161 asked 503, made a 502-wide PNG, sent a 502-wide DIB, "found: 502x270"; every
    # earlier pass had an even width): the next even width, in RGB, cropped to the exact one (proven for 481-511)
    local w=${PICTURE_W:-480}
    ffmpeg -loglevel error -y -f lavfi -i "testsrc2=s=$(( (w + 1) / 2 * 2 ))x270" -vf "format=rgb24,crop=$w:270:0:0,drawtext=text='a picture on the laptop':fontsize=28:fontcolor=white:box=1:boxcolor=black@0.6:x=(w-tw)/2:y=h-50" \
        -frames:v 1 /root/laptop-picture.png
    clip_connect clip-text
    # 1. text, laptop -> remote: copied in the terminal, pasted in Text Editor (saved: checked there)
    typed "echo '$LAPTOP_TEXT' | xclip -selection clipboard"
    sleep 1
    at 1250 450; press
    keys ctrl+End Return ctrl+v
    sleep 1.5
    keys ctrl+s
    sleep 1
    # 2. a picture, laptop -> remote: shown, copied, pasted in Files, opened there
    typed "feh -g ${PICTURE_W:-480}x270+1660+930 -x laptop-picture.png & xclip -selection clipboard -t image/png -i laptop-picture.png"
    sleep 2
    at 1300 840; press
    keys ctrl+v
    sleep 2.5
    at 401 700; twice
    sleep 3
    shot clip-text-1
    keys ctrl+w
    pkill -x feh
    # 3. text, remote -> laptop: a line selected in Text Editor, copied, printed in the terminal
    at 1250 450; press
    keys ctrl+Home shift+End ctrl+c
    sleep 1
    typed "xclip -selection clipboard -o; echo"
    sleep 1.5
    local got
    got=$(xclip -selection clipboard -o 2> /dev/null)
    if [ "$got" = "$SERVER_LINE" ]; then pass "clip-text: the remote's line reached the laptop's clipboard"
    else fail "clip-text: the laptop's clipboard holds \"$got\", not the remote's line"; fi
    # 4. a picture, remote -> laptop: GNOME's screenshot (Print, Enter) goes to its clipboard;
    # the laptop takes it as PNG and shows it
    at 800 300; press
    keys Print
    sleep 2
    keys Return
    sleep 2.5
    typed "xclip -selection clipboard -o -t image/png > from-remote.png; feh -g 560x315+1650+930 -. from-remote.png &"
    sleep 3.5
    shot clip-text-2
    if [ "$(head -c 8 /root/from-remote.png | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a ] &&
        [ "$(stat -c %s /root/from-remote.png)" -gt 10000 ]; then
        pass "clip-text: the remote's screenshot reached the laptop as a PNG ($(stat -c %s /root/from-remote.png) bytes)"
    else
        fail "clip-text: no PNG from the remote's screenshot on the laptop ($(xclip -selection clipboard -o -t TARGETS 2> /dev/null | tr '\n' ' '))"
    fi
    sleep 2
    pkill -x feh
    disconnect
}

clip_files() {
    printf '%s\n' "$LAPTOP_NOTE" > /root/laptop-note.txt
    clip_connect clip-files
    # 1. a file, remote -> laptop: selected and copied in Files, pasted here (the client's
    # clipboard folder), opened. Clicked twice, apart: after the first, Files had the file
    # selected but its Ctrl+C copied nothing (GNOME 51, Files freshly opened; seen 3 times)
    at 401 700; press
    sleep 1
    press
    keys ctrl+c
    sleep 1.5
    typed "f=\$(xclip -selection clipboard -o -t text/uri-list | sed 's|^file://||; s|\\r||'); cp \"\$f\" . && cat server-note.txt"
    sleep 2.5
    if [ "$(cat /root/server-note.txt 2> /dev/null)" = "$SERVER_NOTE" ]; then
        pass "clip-files: the remote's file reached the laptop with its content"
    else
        fail "clip-files: the remote's file did not reach the laptop ($(xclip -selection clipboard -o -t TARGETS 2> /dev/null | tr '\n' ' '))"
    fi
    # 2. a file, laptop -> remote: copied here (as a file manager does, a file:// URI), pasted in
    # Files, opened in Text Editor there (its name sorts first: the first place)
    typed "cat laptop-note.txt; echo \"file://\$PWD/laptop-note.txt\" | xclip -selection clipboard -t text/uri-list"
    sleep 1.5
    at 1300 840; press
    keys ctrl+v
    sleep 2.5
    at 401 700; twice
    sleep 3
    shot clip-files
    sleep 2
    disconnect
}

# --- the devices (CI only: desktop.sh runs them on a runner, where the devices are the kernel's).
# server_step <name>: tell desktop.sh the client is connected, wait for its step on the remote
server_step() {
    echo connected > "$OUT/client-ready"
    for _ in $(seq 120); do [ -e "$OUT/server-ready" ] && return 0; sleep 0.5; done
    fail "$1: the remote's side did not get ready ($(cat "$OUT/server-wait" 2> /dev/null))"
    return 1
}
camera() {
    # the laptop's camera: the runner's v4l2loopback "Test Source" (/dev/video40), fed here with a
    # test picture; the client announces it, the server's "FreeRDP Camera" shows it to Snapshot
    [ -c /dev/video40 ] || { fail "camera: no /dev/video40, the runner's Test Source (CI only)"; finish; }
    ffmpeg -loglevel error -re -f lavfi -i "testsrc2=s=640x480:r=30" -pix_fmt yuyv422 -f v4l2 /dev/video40 \
        > "$OUT/camera-feed.log" 2>&1 &
    local feed=$!
    sleep 2
    connect camera /dvc:rdpecam || finish
    server_step camera || { disconnect; finish; }
    sleep 8
    shot camera
    sleep 4
    disconnect
    kill "$feed" 2> /dev/null   # (by its pid: the recording is an ffmpeg too)
}
usb() {
    # the laptop's USB stick (on the runner: g_mass_storage on dummy_hcd, 0525:a4a5), redirected:
    # the remote plugs it in (vhci-hcd), GNOME mounts it and opens it in Files, no password
    # by its address (bus:device, hex), not /usb:id: here the remote's copy of the stick is a USB device of
    # this same kernel, 0525:a4a5 too, and /usb:id adds every device with that id as it appears (kit run
    # 48984407366: a loop); this container has no node for that copy, and the client, failing to open it,
    # aborted (run 48985200296). Between two computers, as people use it, /usb:id meets only their stick
    local node bus dev
    node=$(cat "$OUT/stick-node" 2> /dev/null)
    bus=$((10#$(basename "$(dirname "$node")"))) dev=$((10#$(basename "$node")))
    connect usb "/usb:addr:$(printf '%x:%x' "$bus" "$dev")" || finish
    server_step usb || { disconnect; finish; }
    sleep 6
    shot usb
    sleep 3
    disconnect
}
# a test, not a demo (groups.json "tests"): a matching USB device the client cannot open. The remote's copy of the
# stick (vhci-hcd, 0525:a4a5 too) appears to this client as a second device with the stick's id, one it has no node
# for (this container holds only the stick's): /usb:id adds it and its open fails. The client must log that and
# live on, the session too (FreeRDP 4443235c88; before it, udev_free after the failed open aborted the client, kit
# run 48985200296)
usb_unopenable() {
    local seen= f0 f1
    connect usb-unopenable /usb:id:0525:a4a5
    for _ in $(seq 40); do
        grep -q 'libusb_open \[b=' /tmp/wlog/*.log 2> /dev/null && { seen=1; break; }
        pgrep -x sdl-freerdp > /dev/null || break
        sleep 0.5
    done
    if [ -n "$seen" ]; then pass "usb-unopenable: the client tried the device it cannot open, and logged it"
    else fail "usb-unopenable: no failed open logged (the case did not happen)"; fi
    f0=$(last '.counters.RDPGFX_FRAMES_DECODED // 0')
    sleep 10
    if pgrep -x sdl-freerdp > /dev/null; then pass "usb-unopenable: the client lives on"
    else
        fail "usb-unopenable: the client is gone ($(grep -h -m1 -E 'signal|backtrace|abort' /tmp/wlog/*.log 2> /dev/null | cut -c1-200))"
        cat /tmp/wlog/*.log > "$OUT/client-usb-unopenable.log" 2> /dev/null
    fi
    f1=$(last '.counters.RDPGFX_FRAMES_DECODED // 0')
    if [ "${f1:-0}" -gt "${f0:-0}" ] 2> /dev/null; then pass "usb-unopenable: the picture goes on ($f0 → $f1 frames in 10 s)"
    else fail "usb-unopenable: the picture stopped (${f0:-0} → ${f1:-0} frames in 10 s)"; fi
    # the stick itself, on the remote (desktop.sh's server step: mounted, its file read, Files)
    server_step usb-unopenable || { disconnect; finish; }
    sleep 3
    shot usb-unopenable
    disconnect
}

case $ENTRY in
    camera) camera ;;
    usb) usb ;;
    usb-unopenable) usb_unopenable ;;
    tcp) transport tcp '^TCP$' ;;
    # TCP + UDP: the RDP-UDP tunnel carries the dynamic channels (the picture among them)
    udp) transport udp 'RDP-UDP|UDP' /multitransport:udp-preferred ;;
    quic) transport quic '^QUIC \(UDP ' /quic ;;
    stats)
        connect stats +sdl-info || finish
        sleep 14
        shot stats
        got=$(last '[.strings.TRANSPORT, .strings.SERVER_ENCODER_CODEC, .strings.SERVER_ENCODER] | join(" | ")')
        if [ -n "$(last '.strings.TRANSPORT // empty')" ] && [ -n "$(last '.strings.SERVER_ENCODER_CODEC // empty')" ]; then
            pass "stats: the overlay shows $got"
        else
            fail "stats: the overlay lacks the transport or the codec ($got)"
        fi
        sleep 4
        disconnect
        ;;
    codecs)
        for f in HEVC:420 HEVC:444 AV1:420 AV1:444 AV2:420 AV2:444; do form "${f%:*}" "${f#*:}"; done
        ;;
    clip-text) clip_text ;;
    clip-files) clip_files ;;
    *) fail "$ENTRY: not an entry this script records"; finish ;;
esac
finish
