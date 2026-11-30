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
    -p StandardError=append:$OUT/server.log -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY=$WL \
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

# the image builds KWin and Mutter too, as the kit's host: a server given no /subsystem probes
# them in order, KWin's probe finds no KWin here, wlroots' finds sway
as "systemctl --user stop kit-shadow" 2> /dev/null
sleep 2
as "systemd-run --user --unit=kit-shadow-2 -p StandardOutput=append:$OUT/server-2.log \
    -p StandardError=append:$OUT/server-2.log -E WLOG_LEVEL=INFO -E WAYLAND_DISPLAY=$WL \
    /opt/sway-shadow/bin/freerdp-shadow-cli /port:3388" >> "$OUT/systemd-run.log" 2>&1
for _ in $(seq 30); do grep -q "sharing the output\|subsystem: " "$OUT/server-2.log" 2> /dev/null && break; sleep 1; done
sleep 2
check "with KWin and Mutter built too and no /subsystem, the server's probe picks wlroots" \
    'grep -q "subsystem KWin found no monitor" "$OUT/server-2.log" && grep -q "subsystem: wlroots" "$OUT/server-2.log"' \
    "$(grep -oE "subsystem[: ][^\"]{0,60}" "$OUT/server-2.log" | head -3 | tr '\n' ';')"

as "systemctl --user stop kit-foot kit-shadow-2 kit-sway" 2> /dev/null
finish
