#!/bin/bash
# The wlroots shadow subsystem's checks, inside its test bed (test/sway-host/Dockerfile), as root,
# systemd PID 1. Mounted by test/sway-host.sh: /client.tar.xz (the kit's Linux client), /out
# (logs, screenshots), /t (this folder). A headless sway runs as the user tester (a unit of the
# user's systemd), the server in it (another unit), the client as root on an Xvfb of its own.
#
# Checked (S1): sway offers ext-image-copy-capture and the virtual pointer and keyboard to a
# program of the session, the server picks the wlroots subsystem (/subsystem:wlroots) and shares
# sway's output, a login gets AV1 frames, and keys typed in the client reach a terminal in sway.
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

record "sway: $(sway --version 2>&1 | head -1)"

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

# sway on wlroots' headless backend at 1280x800: the pixman renderer (no GPU, no device), no input
# devices (the server's virtual pointer and keyboard are its only ones)
mkdir -p /home/tester/.config/sway
printf 'output HEADLESS-1 resolution 1280x800 position 0,0\ndefault_border none\n' \
    > /home/tester/.config/sway/config
chown -R tester: /home/tester/.config
as "systemd-run --user --unit=kit-sway -p StandardOutput=append:$OUT/sway.log \
    -p StandardError=append:$OUT/sway.log -E WLR_BACKENDS=headless -E WLR_RENDERER=pixman \
    -E WLR_LIBINPUT_NO_DEVICES=1 -E WLR_HEADLESS_OUTPUTS=1 sway" >> "$OUT/systemd-run.log" 2>&1
WL=
for _ in $(seq 30); do
    for s in "$RUN"/wayland-[0-9]; do [ -S "$s" ] && WL=${s##*/} && break; done
    [ -n "$WL" ] && break
    sleep 1
done
check "sway on wlroots' headless backend: its Wayland socket" '[ -n "$WL" ]' "${WL:-no socket}"
[ -n "$WL" ] || finish
as "wayland-info" > "$OUT/wayland-info.txt" 2>&1
globals() {
    grep -oE "'(ext_image_copy_capture_manager_v1|ext_output_image_capture_source_manager_v1|zwlr_virtual_pointer_manager_v1|zwp_virtual_keyboard_manager_v1|ext_data_control_manager_v1|zwlr_output_manager_v1)'.*version: *[0-9]+" \
        "$OUT/wayland-info.txt" | tr -s ' ' | tr '\n' ';'
}
record "sway's globals: $(globals)"
check "sway offers ext-image-copy-capture and the virtual pointer and keyboard" \
    'globals | grep -q ext_image_copy_capture_manager_v1 && globals | grep -q zwlr_virtual_pointer_manager_v1 && globals | grep -q zwp_virtual_keyboard_manager_v1'

# the server, in the session: the wlroots subsystem by name, its log in the out folder
as "systemd-run --user --unit=kit-shadow -p StandardOutput=append:$OUT/server.log \
    -p StandardError=append:$OUT/server.log -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY=$WL -E FREERDP_SHADOW_HEADLESS=1 \
    /opt/sway-shadow/bin/freerdp-shadow-cli /port:3388 /subsystem:wlroots" >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 30); do grep -qiE ":0D3C [0:]+ 0A" /proc/net/tcp /proc/net/tcp6 && break; sleep 1; done
check "the server picks wlroots and shares sway's output" \
    'grep -q "sharing the output" "$OUT/server.log"' \
    "$(grep -oE "sharing the output.{0,160}" "$OUT/server.log" | head -1)"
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
DISPLAY=:99 xdotool type --delay 80 'echo sway-typed-$((6*7)) > /tmp/typed.txt'
DISPLAY=:99 xdotool key Return
sleep 2
DISPLAY=:99 xdotool type --delay 40 'for i in $(seq 60); do echo line $i; sleep 0.05; done'
DISPLAY=:99 xdotool key Return
sleep 5
DISPLAY=:99 import -window root "$OUT/client-2-typed.png" 2> /dev/null
check "keys reach sway (typed into foot)" 'grep -qx sway-typed-42 /tmp/typed.txt' \
    "$(cat /tmp/typed.txt 2> /dev/null || echo 'no /tmp/typed.txt')"
check "the picture follows the session: at least 20 more AV1 frames while it scrolls" \
    '[ $(( $(frames) - before )) -ge 20 ] && kill -0 $CPID' "$(( $(frames) - before )) more"

# S2: the output follows the client's window (zwlr output management, custom modes): a resize on
# the same connection, frames going on at the new size; an odd size recorded (the PO's question:
# does sway round it?)
printf 'for i in $(seq 80); do echo resized $i; sleep 0.05; done\n' > /tmp/scroll.sh
chmod 755 /tmp/scroll.sh
DISPLAY=:99 xdotool windowsize "$WID" 1100 700
for _ in $(seq 20); do grep -q "the output is now 1100x700" "$OUT/server.log" && break; sleep 1; done
before=$(frames)
as "systemd-run --user --unit=kit-scroll -E WAYLAND_DISPLAY=$WL foot -e sh /tmp/scroll.sh" >> "$OUT/systemd-run.log" 2>&1
sleep 6
DISPLAY=:99 import -window root "$OUT/client-3-resized.png" 2> /dev/null
check "a client's window resize reaches sway's output, same connection, frames go on" \
    'grep -q "the output is now 1100x700" "$OUT/server.log" && [ $(( $(frames) - before )) -ge 10 ] && kill -0 $CPID' \
    "$(grep -oE "(the client asks for[^\"]{0,60}|the output is now [0-9x]+)" "$OUT/server.log" | tail -3 | tr '\n' ';') $(( $(frames) - before )) frames"
DISPLAY=:99 xdotool windowsize "$WID" 1103 701
sleep 6
record "s2: a 1103x701 window: $(grep -oE "the output is now [0-9x]+" "$OUT/server.log" | tail -1)"
kill $CPID 2> /dev/null
sleep 3

# S2: a client with two screens (a second headless sway, for the client's own display): sway's
# output for the primary, one the server makes through sway's IPC (create_output) for the other,
# each at its place. 1030x770: not a multiple of 8
rt=/tmp/sway-rt
mkdir -p "$rt" && chmod 700 "$rt" && : > /tmp/sway-client.conf
XDG_RUNTIME_DIR=$rt WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_LIBINPUT_NO_DEVICES=1 \
    WLR_RENDERER=pixman sway -c /tmp/sway-client.conf > "$OUT/sway-client.log" 2>&1 &
CSWAY=$!
sock=
for _ in $(seq 20); do sock=$(find "$rt" -maxdepth 1 -name 'sway-ipc.*.sock' | head -1); [ -n "$sock" ] && break; sleep 1; done
swl=
for s in "$rt"/wayland-[0-9]; do [ -S "$s" ] && swl=${s##*/} && break; done
check "two screens: a headless sway for the client's screens" '[ -n "$sock" ] && [ -n "$swl" ]' "${swl:-no socket}"
if [ -n "$sock" ] && [ -n "$swl" ]; then
    SWAYSOCK=$sock swaymsg "output HEADLESS-1 mode --custom 1280x800" >> "$OUT/swaymsg.log" 2>&1
    SWAYSOCK=$sock swaymsg create_output >> "$OUT/swaymsg.log" 2>&1
    sleep 1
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
    check "two screens: the server makes sway an output for the second monitor, at its place" \
        'new | grep -qE "an output for monitor 1: [^,]+, 1030x770 at 1280,0"' \
        "$(new | grep -oE "(the client asks for [0-9]+ monitor[^\"]{0,40}|an output for monitor [0-9][^\"]{0,50})" | tr '\n' ';')"
    check "two screens: the client's Reset Graphics lists its two monitors, frames come" \
        'grep -q "Reset Graphics [0-9]*x[0-9]*, 2 monitor" "$OUT/multimon.wlog" && [ "$(mframes)" -ge 1 ] && kill -0 $CPID' \
        "$(grep -oE "Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor" "$OUT/multimon.wlog" 2> /dev/null | tail -1); $(mframes) AV1 frames"
    record "s2: sway's outputs with two monitors: $(as "SWAYSOCK=\$(ls $RUN/sway-ipc.*.sock | head -1) swaymsg -t get_outputs -r" 2> /dev/null | grep -oE '"(name|width|height|x|y)": ("[^"]*"|[0-9]+)' | tr '\n' ' ' | head -c 400)"
    kill $CPID 2> /dev/null
    sleep 3
    check "two screens: the extra output goes with the client" \
        '! as "SWAYSOCK=\$(ls $RUN/sway-ipc.*.sock | head -1) swaymsg -t get_outputs -r" 2> /dev/null | grep -q "HEADLESS-2\|HEADLESS-3"' \
        "$(as "SWAYSOCK=\$(ls $RUN/sway-ipc.*.sock | head -1) swaymsg -t get_outputs -r" 2> /dev/null | grep -oE '"name": "[^"]*"' | tr '\n' ' ')"
    kill "$CSWAY" 2> /dev/null
fi

# S2: the keymap follows the client's layout: a French (AZERTY) client types "qwerty" on the keys
# where a US keyboard has them, and sway's terminal gets "azerty". Keyboard layout only, no input
# method
as "systemctl --user stop kit-foot kit-scroll" 2> /dev/null
rm -f /tmp/fr.txt
as "systemd-run --user --unit=kit-fr -E WAYLAND_DISPLAY=$WL foot sh -c 'cat > /tmp/fr.txt'" >> "$OUT/systemd-run.log" 2>&1
sleep 3
WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="azerty.wlog" DISPLAY=:99 \
    "$CLIENT" /v:127.0.0.1:3388 /u:tester /p:"$PW" /cert:ignore /sec:tls /size:1280x800 /kbd:layout:0x40C \
    > "$OUT/azerty.out" 2>&1 &
CPID=$!
for _ in $(seq 30); do [ "$(grep -c "Got GFX RDPGFX_CODECID_AV1\b" "$OUT/azerty.wlog" 2> /dev/null || true)" -ge 1 ] && break; sleep 1; done
sleep 2
WID=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
DISPLAY=:99 xdotool mousemove --window "$WID" 640 400
DISPLAY=:99 xdotool type --delay 120 'qwerty'
DISPLAY=:99 xdotool key Return
sleep 2
check "keymap: a French (AZERTY) client's keys type its letters in sway (qwerty keys -> azerty)" \
    'grep -qx azerty /tmp/fr.txt' \
    "$(head -c 40 /tmp/fr.txt 2> /dev/null); $(grep -oE "keymap: [^\"]{0,60}" "$OUT/server.log" | tail -1)"
kill $CPID 2> /dev/null
as "systemctl --user stop kit-fr" 2> /dev/null

# S3: the clipboard both ways, through ext_data_control_v1 (sway offers it to every program): clip-tool is a program of the session, xclip the client's side
CT=/opt/sway-shadow/bin/clip-tool
check "clipboard: the server takes sway's clipboard (ext_data_control_v1)" \
    'grep -q "clipboard through ext_data_control_v1" "$OUT/server.log"'
# a unit of tester's systemd gets the manager's environment, which sway (unlike Plasma) leaves
# without WAYLAND_DISPLAY: given here (S3 try 1: "clip-tool: no Wayland display")
as "systemd-run --user --unit=kit-clip-copy -E WAYLAND_DISPLAY=$WL -p StandardOutput=append:$OUT/clip-tool.log \
    -p StandardError=append:$OUT/clip-tool.log $CT copy sway-clip-to-client-$((6*7))" >> "$OUT/systemd-run.log" 2>&1
sleep 2
WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="clip.wlog" DISPLAY=:99 \
    "$CLIENT" /v:127.0.0.1:3388 /u:tester /p:"$PW" /cert:ignore /sec:tls /size:1024x768 +clipboard \
    > "$OUT/clip.out" 2>&1 &
CPID=$!
# a format list with formats, not its response (try 1 passed on "ServerFormatListResponse")
formats() { grep -qE "ServerFormatList( \[filtered\])?: numFormats: [1-9]" "$OUT/clip.wlog" 2> /dev/null; }
for _ in $(seq 30); do formats && break; sleep 1; done
check "clipboard: a client that connects gets the session's clipboard formats" \
    'formats' \
    "$(grep -oE "ServerFormatList[^\"]{0,40}" "$OUT/clip.wlog" 2> /dev/null | tail -1)"
got=
for _ in $(seq 5); do
    got=$(DISPLAY=:99 timeout 10 xclip -o -selection clipboard 2> /dev/null)
    [ "$got" = sway-clip-to-client-42 ] && break
    sleep 2
done
check "clipboard: text copied in the session pastes in the client" \
    '[ "$got" = sway-clip-to-client-42 ]' "${got:-nothing}"
printf 'client-to-sway-%s' $((7*9)) | DISPLAY=:99 xclip -i -selection clipboard
pasted=
for _ in $(seq 10); do
    pasted=$(as "timeout 15 $CT paste" 2> /dev/null)
    [ "$pasted" = client-to-sway-63 ] && break
    sleep 2
done
check "clipboard: text copied in the client pastes in the session" \
    '[ "$pasted" = client-to-sway-63 ]' "${pasted:-nothing}"
record "s3: the session's offer of the client's copy: $(as "$CT types" 2> /dev/null | tr '\n' ' ')"
kill $CPID 2> /dev/null
pkill -x xclip 2> /dev/null

# S3: files through the clipboard (client to session), sound, shared drives, with one client.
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
printf 'sway-file-%s\n' $((8*8)) > /tmp/clip-file.txt
# The server records the default sink's monitor. A headless sway has no sound card and nothing
# started pipewire-pulse: no sink, so the server makes its own, "FreeRDP speaker" (node
# freerdp-speaker). pw-cli, not pactl: pactl would start pipewire-pulse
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
    '[ "$got_file" = sway-file-64 ]' "${uris:-nothing} -> ${got_file:-nothing}"
record "s3: the session's offer of the client's file copy: $(as "$CT types" 2> /dev/null | tr '\n' ' ')"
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

# R1: a sway the user started (this bed's, not the session manager's) is shared through the
# session manager as it is, mirrored: its monitors as they are, a client's resize changes nothing
# (the session manager starts its shadow server without FREERDP_SHADOW_HEADLESS)
systemd-run --unit=kit-sesman-own -p StandardOutput=append:"$OUT/sesman-own.log" \
    -p StandardError=append:"$OUT/sesman-own.log" /opt/sway-shadow/sbin/freerdp-shadow-sesman --bind 127.0.0.1 --port 3392 \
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
check "own sway: the session manager shares the user's own sway, mirrored" \
    'grep -q "tester runs a sway of their own: sharing it mirrored" "$OUT/sesman-own.log" && ownshadow | grep -q "its outputs as the user.s (mirrored)" && [ "$(oframes)" -ge 1 ]' \
    "$(ownshadow | grep -oE "(sharing [^\"]{0,40}|its outputs as the user.s \(mirrored\)|its size follows the client)" | head -2 | tr '\n' ';') $(oframes) frame(s)"
WID=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
# only what the server says after the resize: its first capture's own size line comes before
seen=$(ownshadow | wc -l)
ownnew() { ownshadow | tail -n +"$((seen + 1))"; }
DISPLAY=:99 xdotool windowsize "$WID" 1100 700
sleep 8
check "own sway: a client's window resize leaves the user's monitors as they are" \
    '! ownnew | grep -q "the output is now" && kill -0 $CPID' \
    "$(ownnew | grep -oE "(the client asks for[^\"]{0,40}|the output is now[^\"]{0,30}|ignor[^\"]{0,60})" | tail -3 | tr '\n' ';')"
# R3: a locked own sway: the client sees swaylock (solid red, no indicator) and the password
# typed through the client unlocks it (swaylock checks it with PAM)
redpart() { convert "$1" -fuzz 10% -fill white -opaque "#ff0000" -fill black +opaque white -format "%[fx:mean]" info: 2> /dev/null || echo 0; }
as "systemd-run --user --unit=kit-swaylock -E WAYLAND_DISPLAY=$WL swaylock -c ff0000 -u" >> "$OUT/systemd-run.log" 2>&1
sleep 5
DISPLAY=:99 import -window root "$OUT/client-own-sway-locked.png" 2> /dev/null
RED1=$(redpart "$OUT/client-own-sway-locked.png")
DISPLAY=:99 xdotool mousemove --window "$WID" 300 300 windowfocus "$WID" 2> /dev/null
DISPLAY=:99 xdotool type --delay 120 "$PW"
DISPLAY=:99 xdotool key Return
for _ in $(seq 20); do pgrep -u tester -x swaylock > /dev/null || break; sleep 1; done
sleep 4
DISPLAY=:99 import -window root "$OUT/client-own-sway-unlocked.png" 2> /dev/null
RED2=$(redpart "$OUT/client-own-sway-unlocked.png")
check "own sway: locked, the client sees swaylock; the password typed there unlocks it" \
    'awk -v a="$RED1" -v b="$RED2" "BEGIN { exit !(a > 0.2 && b < 0.02) }" && ! pgrep -u tester -x swaylock > /dev/null' \
    "red part of the client's screen: locked $RED1, unlocked $RED2; swaylock $(pgrep -u tester -x swaylock > /dev/null && echo still runs || echo gone)"
as "systemctl --user stop kit-swaylock" 2> /dev/null
kill $CPID 2> /dev/null
systemctl stop kit-sesman-own 2> /dev/null
as "systemctl --user stop freerdp-sesman-shadow" 2> /dev/null
sleep 2

# S4: the session manager starts the desktop each user chose. Its default (--headless-desktop)
# is gnome; swayuser's ~/.config/freerdp/sesman/desktop says sway, oddone's an unknown word
# (and oddone is not in the group: refused, no GNOME here)
SESMAN=/opt/sway-shadow/sbin/freerdp-shadow-sesman
groupadd rdp-desktops
useradd -m -s /bin/bash -G rdp-desktops swayuser && echo "swayuser:$PW" | chpasswd
useradd -m -s /bin/bash oddone && echo "oddone:$PW" | chpasswd
useradd -m -s /bin/bash fifouser
mkdir -p /home/fifouser/.config/freerdp/sesman && mkfifo /home/fifouser/.config/freerdp/sesman/desktop \
    && chown -R fifouser: /home/fifouser/.config
for u in swayuser:sway oddone:fluxbox; do
    d=/home/${u%%:*}/.config/freerdp/sesman
    mkdir -p "$d" && echo "${u#*:}" > "$d/desktop" && chown -R "${u%%:*}:" "/home/${u%%:*}/.config"
done
systemd-run --unit=kit-sesman -p StandardOutput=append:"$OUT/sesman.log" -p StandardError=append:"$OUT/sesman.log" \
    "$SESMAN" --bind 127.0.0.1 --port 3390 --headless-group rdp-desktops --headless-desktop gnome \
    --headless-size 1280x800 -- /log-level:INFO >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 20); do grep -q "listening on" "$OUT/sesman.log" 2> /dev/null && break; sleep 1; done
check "sesman: listens, headless GNOME by default for its group" \
    'grep -q "listening on 127.0.0.1:3390, headless GNOME for group rdp-desktops" "$OUT/sesman.log"'
kshadow() { journalctl _SYSTEMD_USER_UNIT=freerdp-sesman-shadow.service _UID="$(id -u swayuser)" -o cat --no-pager 2> /dev/null; }
sconnect() {
    WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$1.wlog" DISPLAY=:99 \
        "$CLIENT" /v:127.0.0.1:3390 /u:"$2" /p:"$PW" /cert:ignore /sec:tls /size:1280x800 \
        > "$OUT/$1.out" 2>&1 &
    CPID=$!
}
sframes() { grep -c "Got GFX RDPGFX_CODECID_AV1\b" "$OUT/$1.wlog" 2> /dev/null || true; }
sconnect sesman-sway swayuser
for _ in $(seq 150); do [ "$(sframes sesman-sway)" -ge 1 ] && break; kill -0 $CPID 2> /dev/null || break; sleep 1; done
check "sesman: swayuser's file says sway: a headless sway comes up" \
    'grep -q "swayuser has no sway session: starting a headless one" "$OUT/sesman.log" && grep -q "headless sway of swayuser is up" "$OUT/sesman.log"' \
    "$(grep -oE "headless sway of swayuser is up.*" "$OUT/sesman.log" | tail -1)"
check "sesman: swayuser is handed to the shadow server of their sway session" \
    'grep -q "swayuser -> the shadow server of their sway session" "$OUT/sesman.log"'
check "sesman: that shadow server's probe picks wlroots and shares sway" 'kshadow | grep -q "subsystem: wlroots" && kshadow | grep -q "sharing the output"' \
    "$(kshadow | grep -oE "(subsystem: wlroots|sharing the output.{0,80})" | tail -2 | tr '\n' ';')"
check "sesman: swayuser logs in (PAM) and gets frames in AV1" '[ "$(sframes sesman-sway)" -ge 1 ]' \
    "$(sframes sesman-sway) frame(s)"
DISPLAY=:99 import -window root "$OUT/client-4-sesman-sway.png" 2> /dev/null
kill $CPID 2> /dev/null
sleep 3
sconnect sesman-sway-again swayuser
for _ in $(seq 60); do [ "$(sframes sesman-sway-again)" -ge 1 ] && break; sleep 1; done
check "sesman: the next connection finds the same sway (none started again), frames come" \
    '[ "$(grep -c "starting a headless one" "$OUT/sesman.log")" = 1 ] && [ "$(sframes sesman-sway-again)" -ge 1 ]' \
    "$(grep -c "starting a headless one" "$OUT/sesman.log") start(s), $(sframes sesman-sway-again) frame(s)"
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
systemctl stop kit-sesman "freerdp-sesman-sway-swayuser" 2> /dev/null

# --headless-desktop sway, refused at start until S4: a session manager given it listens
systemd-run --unit=kit-sesman-sway -p StandardOutput=append:"$OUT/sesman-sway.log" -p StandardError=append:"$OUT/sesman-sway.log" \
    "$SESMAN" --bind 127.0.0.1 --port 3391 --headless-group rdp-desktops --headless-desktop sway >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 20); do grep -q "listening on" "$OUT/sesman-sway.log" 2> /dev/null && break; sleep 1; done
check "sesman: --headless-desktop sway is taken (headless sway for its group)" \
    'grep -q "listening on 127.0.0.1:3391, headless sway for group rdp-desktops" "$OUT/sesman-sway.log"' \
    "$(head -c 160 "$OUT/sesman-sway.log")"
systemctl stop kit-sesman-sway 2> /dev/null

# the image builds KWin and Mutter too, as the kit's host: a server given no /subsystem probes
# them in order, KWin's probe finds no KWin here, wlroots' finds sway
as "systemctl --user stop kit-shadow" 2> /dev/null
sleep 2
as "systemd-run --user --unit=kit-shadow-2 -p StandardOutput=append:$OUT/server-2.log \
    -p StandardError=append:$OUT/server-2.log -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY=$WL -E FREERDP_SHADOW_HEADLESS=1 \
    /opt/sway-shadow/bin/freerdp-shadow-cli /port:3388" >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 30); do grep -q "sharing the output\|subsystem: " "$OUT/server-2.log" 2> /dev/null && break; sleep 1; done
sleep 2
check "with KWin and Mutter built too and no /subsystem, the server's probe picks wlroots" \
    'grep -q "subsystem KWin found no monitor" "$OUT/server-2.log" && grep -q "subsystem: wlroots" "$OUT/server-2.log"' \
    "$(grep -oE "subsystem[: ][^\"]{0,60}" "$OUT/server-2.log" | head -3 | tr '\n' ';')"

as "systemctl --user stop kit-clip-copy kit-foot kit-shadow-2 kit-sway" 2> /dev/null
finish
