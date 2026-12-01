#!/bin/bash
# The KWin shadow subsystem's checks, inside its test bed (test/kwin-host/Dockerfile), as root,
# systemd PID 1. Mounted by test/kwin-host.sh: /client.tar.xz (the kit's Linux client), /out
# (logs, screenshots), /t (this folder). A headless Plasma runs as the user tester (a unit of
# the user's systemd), the server in it (another unit), the client as root on an Xvfb of its own.
#
# Checked: KWin 6.8 casts for a program that is not sandboxed (no permission setting), the server
# picks the KWin subsystem (/subsystem:KWin) and shares KWin's output, a login gets AV1 frames, and
# keys typed in the client reach a terminal in the Plasma session (fake_input).
# check() evaluates its condition itself: single quotes, variables read only there
# shellcheck disable=SC2016
set -u
OUT=/out
PW=kit-test-pw
RUN=/run/user/1000
chmod 777 "$OUT"
pass=0
fail=0
check() {  # check <name> <condition> [detail]
    if eval "$2"; then
        echo "PASS  $1${3:+  ($3)}"; pass=$((pass + 1))
    else
        echo "FAIL  $1${3:+  ($3)}"; fail=$((fail + 1))
    fi
}
record() { echo "RECORD  $*"; }
finish() {
    # what the session did, also when a check stopped the run early
    journalctl --no-pager > "$OUT/journal.log" 2>&1
    journalctl --no-pager _UID=1000 > "$OUT/journal-tester.log" 2>&1
    ls -la "$RUN" > "$OUT/run-user.txt" 2>&1
    ps -u tester -o pid,ppid,etime,cmd > "$OUT/ps-tester.txt" 2>&1
    echo "== $pass passed, $fail failed"
    [ "$fail" = 0 ]
    exit $?
}
echo "tester:$PW" | chpasswd

# KWin renders with /dev/udmabuf as tester: a session without a seat gets no device access from
# logind (a rootful podman made this node for the container alone)
[ ! -e /dev/udmabuf ] || chmod 666 /dev/udmabuf
record "kwin: $(kwin_wayland --version 2>&1 | head -1); udmabuf: $(ls -l /dev/udmabuf 2>&1)"

# systemd as PID 1 first (the system bus, logind), then the user's systemd and its session bus
for _ in $(seq 60); do
    systemctl is-system-running 2> /dev/null | grep -q -E 'running|degraded' && break
    sleep 1
done
record "systemd: $(systemctl is-system-running 2>&1)"
loginctl enable-linger tester
for _ in $(seq 60); do [ -S "$RUN/bus" ] && break; sleep 1; done
check "the user's systemd and session bus" '[ -S "$RUN/bus" ]'
[ -S "$RUN/bus" ] || finish
as() {
    su tester -s /bin/bash -c "export XDG_RUNTIME_DIR=$RUN DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN/bus \
        WAYLAND_DISPLAY=${WL:-wayland-0} HOME=/home/tester; cd; $*"
}

# Plasma: KWin on its virtual backend at 1280x800, then the shell
as "systemd-run --user --unit=kit-plasma -p StandardOutput=append:$OUT/plasma.log \
    -p StandardError=append:$OUT/plasma.log /bin/sh /t/start-plasma.sh" > "$OUT/systemd-run.log" 2>&1
# the server needs KWin only (its cast and its input); the shell is the desktop on top. KWin's
# socket: the first wayland-<n> in the runtime folder
WL=
for _ in $(seq 60); do
    for s in "$RUN"/wayland-[0-9]; do [ -S "$s" ] && WL=${s##*/} && break; done
    [ -n "$WL" ] && break
    sleep 1
done
check "KWin on its virtual backend: its Wayland socket" '[ -n "$WL" ]' \
    "${WL:-none}; $(pgrep -u tester -l -x kwin_wayland | tr '\n' ' ')"
[ -n "$WL" ] || finish
for _ in $(seq 180); do pgrep -u tester -x plasmashell > /dev/null && break; sleep 1; done
check "a headless Plasma: plasmashell runs" 'pgrep -u tester -x plasmashell > /dev/null' \
    "$(pgrep -u tester -l -x 'kwin_wayland|ksmserver|plasmashell|startplasma-wayland' | tr '\n' ' ')"
sleep 5
as "wayland-info" > "$OUT/wayland-info.txt" 2>&1
record "KWin's globals: $(grep -oE "'(zkde_screencast_unstable_v1|org_kde_kwin_fake_input)'.*version: [0-9]+" \
    "$OUT/wayland-info.txt" | tr '\n' ' ')"

# the server, in the session: the KWin subsystem by name, its log in the out folder
as "systemd-run --user --unit=kit-shadow -p StandardOutput=append:$OUT/server.log \
    -p StandardError=append:$OUT/server.log -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY=$WL -E FREERDP_SHADOW_HEADLESS=1 \
    /opt/kwin-shadow/bin/freerdp-shadow-cli /port:3388 /subsystem:KWin" >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 30); do grep -qiE ":0D3C [0:]+ 0A" /proc/net/tcp /proc/net/tcp6 && break; sleep 1; done
check "the server picks KWin and shares its output" \
    'grep -q "sharing KWin.s output: [0-9]*x[0-9]*" "$OUT/server.log"' \
    "$(grep -oE "sharing KWin.s output: [^\"]*" "$OUT/server.log" | head -1)"
check "the server takes input through fake_input (KWin 6.8 trusts it unasked)" \
    'grep -q "input through fake_input" "$OUT/server.log"' \
    "$(grep -oE "the compositor offers [^\"]*" "$OUT/server.log" | head -1)"
grep -qiE ":0D3C [0:]+ 0A" /proc/net/tcp /proc/net/tcp6 || { record "the server does not listen"; finish; }

# the kit's client, on its own X server
tar -xJf /client.tar.xz -C /opt
CLIENT=$(ls /opt/sdl3-freerdp-*/bin/sdl-freerdp)
Xvfb :99 -noreset -screen 0 1600x1000x24 > "$OUT/xvfb-client.log" 2>&1 &
sleep 2
WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="session.wlog" DISPLAY=:99 \
    "$CLIENT" /v:127.0.0.1:3388 /u:tester /p:"$PW" /cert:ignore /sec:tls /size:1280x800 /dynamic-resolution \
    > "$OUT/session.out" 2>&1 &
CPID=$!
frames() { grep -c "Got GFX RDPGFX_CODECID_AV1\b" "$OUT/session.wlog" 2> /dev/null || true; }
for _ in $(seq 30); do [ "$(frames)" -ge 1 ] && break; sleep 1; done
check "a PAM login of tester gets frames in AV1" 'kill -0 $CPID && [ "$(frames)" -ge 1 ]' "$(frames) frame(s)"
DISPLAY=:99 import -window root "$OUT/client-1-connected.png" 2> /dev/null

# keys: a terminal of its own, a click into it, a line typed
as "systemd-run --user --unit=kit-foot -E WAYLAND_DISPLAY=$WL foot --maximized" >> "$OUT/systemd-run.log" 2>&1
sleep 5
WID=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
DISPLAY=:99 xdotool mousemove --window "$WID" 640 400 click 1
sleep 1
before=$(frames)
DISPLAY=:99 xdotool type --delay 80 'echo kwin-typed-$((6*7)) > /tmp/typed.txt'
DISPLAY=:99 xdotool key Return
sleep 2
DISPLAY=:99 xdotool type --delay 40 'for i in $(seq 60); do echo line $i; sleep 0.05; done'
DISPLAY=:99 xdotool key Return
sleep 5
DISPLAY=:99 import -window root "$OUT/client-2-typed.png" 2> /dev/null
check "keys reach Plasma (typed into foot)" 'grep -qx kwin-typed-42 /tmp/typed.txt' \
    "$(cat /tmp/typed.txt 2> /dev/null || echo 'no /tmp/typed.txt')"
check "the picture follows the session: at least 20 more AV1 frames while it scrolls" \
    '[ $(( $(frames) - before )) -ge 20 ] && kill -0 $CPID' "$(( $(frames) - before )) more"
# K2: KWin's output takes the client's size at connect (it starts at its own), and follows a
# client's window resize on the same connection, the encoder going on at the new size
# the stream's last size (the frames' size): "<w> <h>"
stream_size() { grep -oE "stream: [0-9]+x[0-9]+" "$OUT/server.log" | tail -1 | sed 's/stream: //; s/x/ /'; }
# near <w> <h> <want w> <want h>: within 8 pixels each way (KWin's custom modes come in CVT steps)
near() { [ "${1:-0}" -ge $(($3 - 8)) ] && [ "${1:-0}" -le $(($3 + 8)) ] && [ "${2:-0}" -ge $(($4 - 8)) ] && [ "${2:-0}" -le $(($4 + 8)) ]; }
# (KWin's output may already have the client's size: then nothing is switched)
check "KWin's output, and the stream, at the client's size (1280x800) at connect" \
    '[ "$(stream_size)" = "1280 800" ]' \
    "stream $(stream_size); $(grep -oE "KWin.s output (for a [0-9x]+ client )?is [0-9x]+" "$OUT/server.log" | tail -1)"
n=$(frames)
DISPLAY=:99 xdotool windowsize "$WID" 1100 700
for _ in $(seq 20); do read -r w h <<< "$(stream_size)"; near "$w" "$h" 1100 700 && break; sleep 1; done
# a script of its own: systemd would expand a $ on the unit's command line
printf 'for i in $(seq 80); do echo resized $i; sleep 0.05; done\n' > /tmp/scroll.sh
chmod 755 /tmp/scroll.sh
as "systemd-run --user --unit=kit-scroll -E WAYLAND_DISPLAY=$WL foot -e sh /tmp/scroll.sh" >> "$OUT/systemd-run.log" 2>&1
sleep 8
DISPLAY=:99 import -window root "$OUT/client-3-resized.png" 2> /dev/null
check "a client's window resize reaches KWin's output, same connection, frames go on" \
    'grep -q "the client asks for .*1100x700" "$OUT/server.log" && read -r w h <<< "$(stream_size)" && near "$w" "$h" 1100 700 && kill -0 $CPID && [ "$(frames)" -gt "$n" ]' \
    "stream $(stream_size); $(grep -oE "(KWin.s output (to|is)|waiting for a|KWin applied)[^\"]{0,80}" "$OUT/server.log" | tail -3 | tr '\n' ';') $n -> $(frames) frames"
record "the server's subsystem line: $(grep -oE "(subsystem|KWin)[^\"]{0,120}" "$OUT/server.log" | head -3 | tr '\n' ';')"

# recorded (the PO's question): an odd height, 1103x701: KWin's custom modes (CVT) narrow the
# width to a multiple of 8; the height?
DISPLAY=:99 xdotool windowsize "$WID" 1103 701
for _ in $(seq 20); do [ "$(stream_size)" != "$w $h" ] && break; sleep 1; done
sleep 2
record "k2: a 1103x701 window gets a stream of $(stream_size | tr ' ' x) ($(grep -oE "KWin applied the output configuration \(its modes: [^)]*\)" "$OUT/server.log" | tail -1))"
kill $CPID 2> /dev/null
sleep 3

# K2b: a client with two screens (a headless sway's outputs, as test/linux-host's monitors check):
# KWin's own output for the primary, one KWin makes for the other, each at its place
rt=/tmp/sway-rt
mkdir -p "$rt" && chmod 700 "$rt" && : > /tmp/sway.conf
XDG_RUNTIME_DIR=$rt WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_LIBINPUT_NO_DEVICES=1 \
    WLR_RENDERER=pixman sway -c /tmp/sway.conf > "$OUT/sway.log" 2>&1 &
sock=
for _ in $(seq 20); do sock=$(find "$rt" -maxdepth 1 -name 'sway-ipc.*.sock' | head -1); [ -n "$sock" ] && break; sleep 1; done
swl=
for s in "$rt"/wayland-[0-9]; do [ -S "$s" ] && swl=${s##*/} && break; done
check "two screens: a headless sway for the client's screens" '[ -n "$sock" ] && [ -n "$swl" ]' "${swl:-no socket}"
if [ -n "$sock" ] && [ -n "$swl" ]; then
    SWAYSOCK=$sock swaymsg "output HEADLESS-1 mode --custom 1280x800" >> "$OUT/swaymsg.log" 2>&1
    SWAYSOCK=$sock swaymsg create_output >> "$OUT/swaymsg.log" 2>&1
    sleep 1
    # not a multiple of 8: does KWin make an output of the size asked for (the PO's question)?
    SWAYSOCK=$sock swaymsg "output HEADLESS-2 mode --custom 1030x770" >> "$OUT/swaymsg.log" 2>&1
    sleep 1
    before=$(wc -l < "$OUT/server.log")
    SDL_VIDEO_DRIVER=wayland WAYLAND_DISPLAY=$swl XDG_RUNTIME_DIR=$rt \
        WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="multimon.wlog" \
        "$CLIENT" /v:127.0.0.1:3388 /u:tester /p:"$PW" /cert:ignore /sec:tls /multimon /dynamic-resolution \
        > "$OUT/multimon.out" 2>&1 &
    CPID=$!
    for _ in $(seq 40); do grep -q "Reset Graphics [0-9]*x[0-9]*, 2 monitor" "$OUT/multimon.wlog" 2> /dev/null && break; sleep 1; done
    sleep 5
    new() { tail -n +"$((before + 1))" "$OUT/server.log"; }
    mframes() { grep -c "Got GFX RDPGFX_CODECID_AV1\b" "$OUT/multimon.wlog" 2> /dev/null || true; }
    # the second output's stream size: "<w> <h>" (used in the check's condition)
    # shellcheck disable=SC2329
    second() { new | grep -oE "stream of output 1 at [0-9]+,[0-9]+: [0-9]+x[0-9]+" | tail -1 | sed 's/.*: //; s/x/ /'; }
    check "two screens: an output of KWin for the second monitor, its stream at its place" \
        'new | grep -q "an output of KWin for monitor 1: freerdp-[0-9]*, 1030x770" && read -r sw sh <<< "$(second)" && near "$sw" "$sh" 1030 770' \
        "$(new | grep -oE "(the client asks for [0-9]+ monitor|an output of KWin for monitor 1[^\"]{0,60}|stream of output [0-9] at [^\"]{0,40})" | tr '\n' ';')"
    check "two screens: KWin takes the client's layout (places and order)" \
        'new | grep -q "KWin has the client.s layout: 2 outputs"' \
        "$(new | grep -oE "(the client.s layout to KWin|KWin has the client.s layout|KWin did not take)[^\"]{0,40}" | tail -2 | tr '\n' ';')"
    check "two screens: the client's Reset Graphics lists its two monitors, frames come" \
        'grep -q "Reset Graphics [0-9]*x[0-9]*, 2 monitor" "$OUT/multimon.wlog" && [ "$(mframes)" -ge 1 ] && kill -0 $CPID' \
        "$(grep -oE "Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor" "$OUT/multimon.wlog" 2> /dev/null | tail -1); $(mframes) AV1 frames"
    record "k2b: the second monitor's output (made at its exact size?): $(new | grep -oE "stream of output 1 at [^\"]{0,40}" | tail -1)"
    kill $CPID 2> /dev/null
    pkill -x sway 2> /dev/null
fi

# K3: the clipboard both ways, through ext_data_control_v1 (KWin 6.8 offers it to every program
# that is not sandboxed): clip-tool is a program of the session, xclip the client's side
CT=/opt/kwin-shadow/bin/clip-tool
check "clipboard: the server takes KWin's clipboard (ext_data_control_v1)" \
    'grep -q "clipboard through ext_data_control_v1" "$OUT/server.log"'
as "systemd-run --user --unit=kit-clip-copy -p StandardOutput=append:$OUT/clip-tool.log \
    -p StandardError=append:$OUT/clip-tool.log $CT copy kwin-clip-to-client-$((6*7))" >> "$OUT/systemd-run.log" 2>&1
sleep 2
WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="clip.wlog" DISPLAY=:99 \
    "$CLIENT" /v:127.0.0.1:3388 /u:tester /p:"$PW" /cert:ignore /sec:tls /size:1024x768 +clipboard \
    > "$OUT/clip.out" 2>&1 &
CPID=$!
for _ in $(seq 30); do grep -q "ServerFormatList" "$OUT/clip.wlog" 2> /dev/null && break; sleep 1; done
check "clipboard: a client that connects gets the session's clipboard formats" \
    'grep -q "ServerFormatList" "$OUT/clip.wlog"' \
    "$(grep -oE "ServerFormatList[^\"]{0,40}" "$OUT/clip.wlog" 2> /dev/null | tail -1)"
got=
for _ in $(seq 5); do
    got=$(DISPLAY=:99 timeout 10 xclip -o -selection clipboard 2> /dev/null)
    [ "$got" = kwin-clip-to-client-42 ] && break
    sleep 2
done
check "clipboard: text copied in the session pastes in the client" \
    '[ "$got" = kwin-clip-to-client-42 ]' "${got:-nothing}"
printf 'client-to-kwin-%s' $((7*9)) | DISPLAY=:99 xclip -i -selection clipboard
pasted=
for _ in $(seq 10); do
    pasted=$(as "timeout 15 $CT paste" 2> /dev/null)
    [ "$pasted" = client-to-kwin-63 ] && break
    sleep 2
done
check "clipboard: text copied in the client pastes in the session" \
    '[ "$pasted" = client-to-kwin-63 ]' "${pasted:-nothing}"
record "k3: the session's offer of the client's copy: $(as "$CT types" 2> /dev/null | tr '\n' ' ')"
# K5, the PO's question: what Plasma's clipboard history (Klipper, in plasmashell) keeps of a
# client's copy, which also offers the server's marker type: the text, no empty or odd entry
sleep 2
kl=$(as "busctl --user call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardHistoryMenu" 2>&1)
record "k5: Klipper's history after the client's copy: $kl"
check "clipboard: Plasma's history (Klipper) keeps the client's copy as its text, no empty or marker entry" \
    'echo "$kl" | grep -q "\"client-to-kwin-63\"" && ! echo "$kl" | grep -qE "\"\"|freerdp-shadow-clipboard"' \
    "$(echo "$kl" | head -c 160)"
kill $CPID 2> /dev/null
pkill -x xclip 2> /dev/null

# K5: files through the clipboard (client to session), sound, shared drives, with one client.
# Sound: the session plays a tone (1 kHz, 4 s) into WirePlumber's Dummy Output, whose monitor
# the server records; drives: the client's folder at ~/RemoteDrives/share (FUSE 3, tester's)
TONE=/tmp/tone.raw
PERIOD=$(awk 'BEGIN { for (i = 0; i < 48; i++) { v = int(8191 * sin(2 * 3.14159265 * i / 48)); if (v < 0) v += 65536
    b = sprintf("\\x%02x\\x%02x", v % 256, int(v / 256)); s = s b b } print s }')
# shellcheck disable=SC2059
for _ in $(seq 4000); do printf "$PERIOD"; done > "$TONE"
chmod 644 "$TONE"
# shellcheck disable=SC2329 # passed on with declare -f
play_tone() { pw-cat --playback --raw --rate 48000 --channels 2 --format s16 "$TONE"; }
tone_waves() { grep -oE ' Wave: .*size: [0-9]+' "$OUT/$1.wlog" 2> /dev/null | awk '$NF >= 100' | wc -l; }
DIR=/tmp/drive-share
MNT=/home/tester/RemoteDrives/share
drive_mounted() { grep -qE " $MNT [^ ]+ (.* )?- fuse" /proc/self/mountinfo; }
rm -rf "$DIR" && mkdir -p "$DIR"
head -c 3000000 /dev/urandom > "$DIR/known.bin"
# shellcheck disable=SC2034 # want, back_mnt, back_client: read in the checks' strings
want=$(sha256sum < "$DIR/known.bin" | cut -d' ' -f1)
printf 'kwin-file-%s\n' $((8*8)) > /tmp/clip-file.txt
# The server records the default sink's monitor. With no sound card the session's only sink is
# the Dummy Output (auto_null), which appears only once pipewire-pulse runs: GNOME starts it,
# the headless Plasma here had not (try 46527709539: no sink, no sound). The server then makes
# its own, "FreeRDP speaker" (node freerdp-speaker). pw-cli, not pactl: pactl would start
# pipewire-pulse
# the session's Audio/Sink nodes by name: each "id N," block of pw-cli, its name and class in any order
sinks() {
    as "pw-cli ls Node" 2> /dev/null | awk '
        /^[[:space:]]*id [0-9]+,/ { if (c == "Audio/Sink") print n; n = ""; c = "" }
        /node\.name = / { n = $0; sub(/.*= "/, "", n); sub(/"$/, "", n) }
        /media\.class = / { c = $0; sub(/.*= "/, "", c); sub(/"$/, "", c) }
        END { if (c == "Audio/Sink") print n }' | tr '\n' ' '
}
record "sound: the session's sinks: $(sinks)"
check "sound: a session with no sound output gets the server's own, FreeRDP speaker" \
    'grep -q "the server made its own, \"FreeRDP speaker\"" "$OUT/server.log" && sinks | grep -q freerdp-speaker' \
    "$(sinks)"
WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="k5.wlog" DISPLAY=:99 \
    "$CLIENT" /v:127.0.0.1:3388 /u:tester /p:"$PW" /cert:ignore /sec:tls /size:1024x768 +clipboard \
    /sound:sys:fake /drive:share,"$DIR" > "$OUT/k5.out" 2>&1 &
CPID=$!
for _ in $(seq 30); do drive_mounted && grep -q "ServerFormatList" "$OUT/k5.wlog" 2> /dev/null && break; sleep 1; done
sleep 3
# files: the client copies a file (text/uri-list on its X server), the session pastes it
printf 'file:///tmp/clip-file.txt\r\n' | DISPLAY=:99 xclip -i -selection clipboard -t text/uri-list
uris=
for _ in $(seq 10); do
    uris=$(as "timeout 30 $CT paste text/uri-list" 2> /dev/null | tr -d '\r')
    [ -n "$uris" ] && break
    sleep 2
done
pasted_file=$(echo "$uris" | head -1 | sed 's|^file://||; s|%20| |g')
got_file=$( [ -n "$pasted_file" ] && as "cat '$pasted_file'" 2> /dev/null)
check "clipboard: a file the client copies pastes in the session (text/uri-list), the same bytes" \
    '[ "$got_file" = kwin-file-64 ]' "${uris:-nothing} -> ${got_file:-nothing}"
record "k5: the session's offer of the client's file copy: $(as "$CT types" 2> /dev/null | tr '\n' ' ')"
pkill -x xclip 2> /dev/null
# sound
as "$(declare -f play_tone); TONE=$TONE play_tone" > "$OUT/pw-cat.log" 2>&1
sleep 3
check "sound: the server records what the session's sink plays" \
    'grep -q "sound: capturing what the default sink plays" "$OUT/server.log"'
check "sound: the tone reaches the client in Opus, as it plays (4 s, 80 waves)" \
    'grep -q "Opening device with format WAVE_FORMAT_OPUS" "$OUT/k5.wlog" && [ "$(tone_waves k5)" -ge 60 ]' \
    "$(tone_waves k5) waves with sound"
# drives
check "drive: the server mounts the client's folder at ~/RemoteDrives/share" 'drive_mounted' \
    "$(grep -m1 -oE "drive [0-9]+ '[^']*' (is at|could not)[^\"]*" "$OUT/server.log")"
got=$(as "sha256sum < ~/RemoteDrives/share/known.bin" 2> "$OUT/drive-read.err" | cut -d' ' -f1)
check "drive: the client's file reads the same there (3 MB, sha256)" '[ -n "$got" ] && [ "$got" = "$want" ]' \
    "$(head -c 200 "$OUT/drive-read.err")"
# shellcheck disable=SC2034
back_mnt=$(as "head -c 1000000 /dev/urandom > ~/RemoteDrives/share/back.bin && sha256sum < ~/RemoteDrives/share/back.bin" \
    2> "$OUT/drive-write.err" | cut -d' ' -f1)
# shellcheck disable=SC2034
back_client=$(sha256sum < "$DIR/back.bin" 2> /dev/null | cut -d' ' -f1)
check "drive: a file written there reaches the client, the same bytes (1 MB)" \
    '[ -n "$back_mnt" ] && [ "$back_mnt" = "$back_client" ]' "$(head -c 200 "$OUT/drive-write.err")"
kill $CPID 2> /dev/null
for _ in $(seq 20); do { drive_mounted || [ -e "$MNT" ]; } || break; sleep 1; done
check "drive: after the client goes no mount is left, nor its folder" '! drive_mounted && [ ! -e "$MNT" ]'

# the server's own sink goes with the server, and a server that finds a sink makes none
as "systemctl --user stop kit-shadow" >> "$OUT/systemd-run.log" 2>&1
sleep 3
check "sound: the server's own sink goes with the server" '! sinks | grep -q freerdp-speaker' "$(sinks)"
as "pactl load-module module-null-sink sink_name=kit-null-sink" >> "$OUT/pactl.log" 2>&1
sleep 2
as "systemd-run --user --unit=kit-shadow-2 -p StandardOutput=append:$OUT/server-2.log \
    -p StandardError=append:$OUT/server-2.log -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY=$WL -E FREERDP_SHADOW_HEADLESS=1 \
    /opt/kwin-shadow/bin/freerdp-shadow-cli /port:3388 /subsystem:KWin" >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 30); do grep -q "sharing KWin" "$OUT/server-2.log" 2> /dev/null && break; sleep 1; done
sleep 3
check "sound: a session that has a sink gets no FreeRDP speaker" \
    'grep -q "sharing KWin" "$OUT/server-2.log" && ! grep -q "made its own" "$OUT/server-2.log" && ! sinks | grep -q freerdp-speaker' \
    "$(sinks)"
as "systemctl --user stop kit-shadow-2" 2> /dev/null

# R1: a Plasma the user started (this bed's, not the session manager's) is shared through the
# session manager as it is, mirrored: its monitors as they are, a client's resize changes nothing
# (the session manager starts its shadow server without FREERDP_SHADOW_HEADLESS)
systemd-run --unit=kit-sesman-own -p StandardOutput=append:"$OUT/sesman-own.log" \
    -p StandardError=append:"$OUT/sesman-own.log" /opt/kwin-shadow/sbin/freerdp-shadow-sesman --bind 127.0.0.1 --port 3392 \
    -- /log-level:INFO >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 20); do grep -q "listening on" "$OUT/sesman-own.log" 2> /dev/null && break; sleep 1; done
ownshadow() { journalctl _SYSTEMD_USER_UNIT=freerdp-sesman-shadow.service _UID=1000 -o cat --no-pager 2> /dev/null; }
WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="own.wlog" DISPLAY=:99 \
    "$CLIENT" /v:127.0.0.1:3392 /u:tester /p:"$PW" /cert:ignore /sec:tls /size:1280x800 /dynamic-resolution \
    > "$OUT/own.out" 2>&1 &
CPID=$!
oframes() { grep -c "Got GFX RDPGFX_CODECID_AV1\b" "$OUT/own.wlog" 2> /dev/null || true; }
for _ in $(seq 60); do [ "$(oframes)" -ge 1 ] && break; sleep 1; done
check "own Plasma: the session manager shares the user's own Plasma, mirrored" \
    'grep -q "tester runs a KDE Plasma of their own: sharing it mirrored" "$OUT/sesman-own.log" && ownshadow | grep -q "its outputs as the user.s (mirrored)" && [ "$(oframes)" -ge 1 ]' \
    "$(ownshadow | grep -oE "(sharing [^\"]{0,40}|its outputs as the user.s \(mirrored\)|its size follows the client)" | head -2 | tr '\n' ';') $(oframes) frame(s)"
WID=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
# only what the server says after the resize: its first capture's own size line comes before
seen=$(ownshadow | wc -l)
ownnew() { ownshadow | tail -n +"$((seen + 1))"; }
DISPLAY=:99 xdotool windowsize "$WID" 1100 700
sleep 8
check "own Plasma: a client's window resize leaves the user's monitors as they are" \
    '! ownnew | grep -q "KWin applied the output configuration" && kill -0 $CPID' \
    "$(ownnew | grep -oE "(the client asks for[^\"]{0,40}|KWin applied the output configuration[^\"]{0,30}|ignor[^\"]{0,60})" | tail -3 | tr '\n' ';')"
kill $CPID 2> /dev/null
systemctl stop kit-sesman-own 2> /dev/null
as "systemctl --user stop freerdp-sesman-shadow" 2> /dev/null
sleep 2

as "systemctl --user stop kit-clip-copy kit-foot kit-shadow kit-plasma" 2> /dev/null

# K4: the session manager starts the desktop each user chose. Its default (--headless-desktop)
# is gnome; kdeuser's ~/.config/freerdp/sesman/desktop says plasma, oddone's an unknown word
# (and oddone is not in the group: refused, no GNOME here)
SESMAN=/opt/kwin-shadow/sbin/freerdp-shadow-sesman
groupadd rdp-desktops
useradd -m -s /bin/bash -G rdp-desktops kdeuser && echo "kdeuser:$PW" | chpasswd
useradd -m -s /bin/bash oddone && echo "oddone:$PW" | chpasswd
useradd -m -s /bin/bash fifouser
mkdir -p /home/fifouser/.config/freerdp/sesman && mkfifo /home/fifouser/.config/freerdp/sesman/desktop \
    && chown -R fifouser: /home/fifouser/.config
for u in kdeuser:plasma oddone:fluxbox; do
    d=/home/${u%%:*}/.config/freerdp/sesman
    mkdir -p "$d" && echo "${u#*:}" > "$d/desktop" && chown -R "${u%%:*}:" "/home/${u%%:*}/.config"
done
systemd-run --unit=kit-sesman -p StandardOutput=append:"$OUT/sesman.log" -p StandardError=append:"$OUT/sesman.log" \
    "$SESMAN" --bind 127.0.0.1 --port 3390 --headless-group rdp-desktops --headless-desktop gnome \
    --headless-size 1280x800 -- /log-level:INFO >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 20); do grep -q "listening on" "$OUT/sesman.log" 2> /dev/null && break; sleep 1; done
check "sesman: listens, headless GNOME by default for its group" \
    'grep -q "listening on 127.0.0.1:3390, headless GNOME for group rdp-desktops" "$OUT/sesman.log"'
kshadow() { journalctl _SYSTEMD_USER_UNIT=freerdp-sesman-shadow.service _UID="$(id -u kdeuser)" -o cat --no-pager 2> /dev/null; }
sconnect() {
    WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$1.wlog" DISPLAY=:99 \
        "$CLIENT" /v:127.0.0.1:3390 /u:"$2" /p:"$PW" /cert:ignore /sec:tls /size:1280x800 \
        > "$OUT/$1.out" 2>&1 &
    CPID=$!
}
sframes() { grep -c "Got GFX RDPGFX_CODECID_AV1\b" "$OUT/$1.wlog" 2> /dev/null || true; }
sconnect sesman-plasma kdeuser
for _ in $(seq 150); do [ "$(sframes sesman-plasma)" -ge 1 ] && break; kill -0 $CPID 2> /dev/null || break; sleep 1; done
check "sesman: kdeuser's file says plasma: a headless KDE Plasma comes up" \
    'grep -q "kdeuser has no KDE Plasma session: starting a headless one" "$OUT/sesman.log" && grep -q "headless KDE Plasma of kdeuser is up" "$OUT/sesman.log"' \
    "$(grep -oE "headless KDE Plasma of kdeuser is up.*" "$OUT/sesman.log" | tail -1)"
check "sesman: kdeuser is handed to the shadow server of their KDE Plasma session" \
    'grep -q "kdeuser -> the shadow server of their KDE Plasma session" "$OUT/sesman.log"'
# the image builds Mutter too, as the kit's host: with two subsystems and no /subsystem (sesman
# gives none) the server probes them in order, and KWin's probe must find KWin here (in GNOME
# or X11 it finds none: test/linux-host.sh's "Mutter by default" and "/subsystem picks X11")
check "sesman: with Mutter built too and no /subsystem, the server's probe picks KWin" \
    'kshadow | grep -q "subsystem: KWin"' "$(kshadow | grep -oE "subsystem[: ][^\"]{0,60}" | head -3 | tr '\n' ';')"
check "sesman: that shadow server picks KWin" 'kshadow | grep -q "sharing KWin"' \
    "$(kshadow | grep -oE "sharing KWin.{0,80}" | tail -1)"
check "sesman: kdeuser logs in (PAM) and gets frames in AV1" '[ "$(sframes sesman-plasma)" -ge 1 ]' \
    "$(sframes sesman-plasma) frame(s)"
DISPLAY=:99 import -window root "$OUT/client-4-sesman-plasma.png" 2> /dev/null
kill $CPID 2> /dev/null
sleep 3
sconnect sesman-plasma-again kdeuser
for _ in $(seq 60); do [ "$(sframes sesman-plasma-again)" -ge 1 ] && break; sleep 1; done
check "sesman: the next connection finds the same Plasma (none started again), frames come" \
    '[ "$(grep -c "starting a headless one" "$OUT/sesman.log")" = 1 ] && [ "$(sframes sesman-plasma-again)" -ge 1 ]' \
    "$(grep -c "starting a headless one" "$OUT/sesman.log") start(s), $(sframes sesman-plasma-again) frame(s)"
# R2 probe: does KDE's lock screen tell logind it is locked (LockedHint), and does it follow
# logind's lock and unlock? kdeuser's Plasma runs in a logind session of its own (the session
# manager's unit logs in through PAM), as a Plasma started by a display manager does
KSID=$(loginctl list-sessions --no-legend 2> /dev/null | awk '$3 == "kdeuser" { print $1; exit }')
lhint() { loginctl show-session "$KSID" -p LockedHint --value 2> /dev/null; }
record "kdeuser's logind session: ${KSID:-none}: $(loginctl show-session "$KSID" -p Type -p Class -p Seat -p Remote -p Active 2> /dev/null | tr '\n' ' ')"
L0=$(lhint)
loginctl lock-session "$KSID" 2>> "$OUT/loginctl.log"
for _ in $(seq 20); do [ "$(lhint)" = yes ] && break; sleep 1; done
L1=$(lhint)
sleep 3
LOCKER=$(pgrep -u kdeuser -a 'kscreenlocker|ksmserver' 2> /dev/null | cut -c1-60 | tr '\n' ';')
DISPLAY=:99 import -window root "$OUT/client-4-sesman-locked.png" 2> /dev/null
loginctl unlock-session "$KSID" 2>> "$OUT/loginctl.log"
for _ in $(seq 20); do [ "$(lhint)" = no ] && break; sleep 1; done
L2=$(lhint)
sleep 3
DISPLAY=:99 import -window root "$OUT/client-4-sesman-unlocked.png" 2> /dev/null
check "R2 probe: KDE's lock screen follows logind and sets LockedHint (before no, locked yes, unlocked no)" \
    '[ "$L0" = no ] && [ "$L1" = yes ] && [ "$L2" = no ]' \
    "session ${KSID:-none}: before ${L0:-?}, after lock-session ${L1:-?}, after unlock-session ${L2:-?}; ${LOCKER:-no locker process}"
# R2: kdeuser's Plasma shared as a session of their own (a server started without
# FREERDP_SHADOW_HEADLESS, as their own user unit does): locked when the first client came, it is
# locked again when the last leaves; not locked, it is left as it is
KUID=$(id -u kdeuser)
KWL=""
for sock in /run/user/"$KUID"/wayland-?; do [ -S "$sock" ] && KWL=${sock##*/} && break; done
SCPID=$CPID  # the session manager's client, still connected
systemd-run --user -M kdeuser@.host --unit=kit-mirror -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY="$KWL" \
    /opt/kwin-shadow/bin/freerdp-shadow-cli /port:3393 /subsystem:KWin >> "$OUT/systemd-run.log" 2>&1
mlog() { journalctl _SYSTEMD_USER_UNIT=kit-mirror.service _UID="$KUID" -o cat --no-pager 2> /dev/null; }
for _ in $(seq 30); do mlog | grep -q "sharing KWin" && break; sleep 1; done
mconnect() {
    WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$1.wlog" DISPLAY=:99 \
        "$CLIENT" /v:127.0.0.1:3393 /u:kdeuser /p:"$PW" /cert:ignore /sec:tls /size:1280x800 \
        > "$OUT/$1.out" 2>&1 &
    CPID=$!
    for _ in $(seq 60); do [ "$(sframes "$1")" -ge 1 ] && break; kill -0 $CPID 2> /dev/null || break; sleep 1; done
}
mleave() { kill $CPID 2> /dev/null; wait $CPID 2> /dev/null; sleep 4; }
waithint() { for _ in $(seq 20); do [ "$(lhint)" = "$1" ] && break; sleep 1; done; }
record "kdeuser's mirrored server: $(mlog | grep -oE "sharing KWin's output: [^,]*,[^,]*, input [^,]*, [^,]*" | head -1)"
# A: not locked at connect: left as it is
mconnect relock-a
check "relock: a session not locked when the client came is left unlocked when it leaves" \
    'mlog | grep -q "was not locked when the first client came" && { mleave; [ "$(lhint)" = no ]; }' \
    "$(sframes relock-a) frame(s), LockedHint after: $(lhint)"
# B: locked at connect, unlocked on the lock screen by the remote user, then the client leaves
loginctl lock-session "$KSID" 2>> "$OUT/loginctl.log"
waithint yes
mconnect relock-b
DISPLAY=:99 import -window root "$OUT/client-relock-b-locked.png" 2> /dev/null
loginctl unlock-session "$KSID" 2>> "$OUT/loginctl.log"
waithint no
B1=$(lhint)
mleave
waithint yes
check "relock: locked when the client came, unlocked during it: locked again when it leaves" \
    'mlog | grep -q "was locked when the first client came" && [ "$B1" = no ] && [ "$(lhint)" = yes ] && mlog | grep -q "the user.s session is locked again"' \
    "$(sframes relock-b) frame(s), during: $B1, after: $(lhint)"
# C: locked at connect, unlocked, then locked again by its user: not locked twice
loginctl unlock-session "$KSID" 2>> "$OUT/loginctl.log"
waithint no
loginctl lock-session "$KSID" 2>> "$OUT/loginctl.log"
waithint yes
mconnect relock-c
loginctl unlock-session "$KSID" 2>> "$OUT/loginctl.log"
waithint no
loginctl lock-session "$KSID" 2>> "$OUT/loginctl.log"
waithint yes
mleave
check "relock: locked again by its user before the client left: not locked a second time" \
    'mlog | grep -q "the user.s session is locked already" && [ "$(mlog | grep -c "the user.s session is locked again")" = 1 ] && [ "$(lhint)" = yes ]' \
    "$(mlog | grep -oE "the last client left: [^(]*" | tr '\n' ';')"
loginctl unlock-session "$KSID" 2>> "$OUT/loginctl.log"
systemctl --user -M kdeuser@.host stop kit-mirror 2> /dev/null
CPID=$SCPID
kill $CPID 2> /dev/null
sleep 2
sconnect sesman-odd oddone
for _ in $(seq 20); do grep -q "oddone has no" "$OUT/sesman.log" && break; sleep 1; done
kill $CPID 2> /dev/null
check "sesman: an unknown word in the file: one log line, then the default (gnome; refused here)" \
    'grep -qF "oddone/.config/freerdp/sesman/desktop says \"fluxbox\", which isn'"'"'t gnome, plasma or sway: starting gnome" "$OUT/sesman.log" && grep -q "oddone has no GNOME session: refused" "$OUT/sesman.log"'
# a FIFO as the file (it would block a reader): not a regular file, so no choice: the default
# at once (refused here), the connection does not hang
t0=$(date +%s)
sconnect sesman-fifo fifouser
for _ in $(seq 15); do grep -q "fifouser has no" "$OUT/sesman.log" && break; sleep 1; done
t1=$(date +%s)
kill $CPID 2> /dev/null
check "sesman: a FIFO as the file: the default (refused here) within 10 s, no hang" \
    'grep -q "fifouser has no GNOME session: refused" "$OUT/sesman.log" && [ $((t1 - t0)) -le 10 ]' \
    "$((t1 - t0)) s"
systemctl stop kit-sesman "freerdp-sesman-plasma-kdeuser" 2> /dev/null
finish
