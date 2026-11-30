#!/bin/bash
# The Linux host's checks, inside its test bed (test/linux-host/Dockerfile), as root:
#
#   inside.sh gnome     GNOME Shell headless (systemd is PID 1), the server as the
#                       user unit the package ships, installed as its README says
#   inside.sh xorg      Xfce on Xvfb (no systemd), the server with the unit's
#                       arguments and /subsystem:x11
#
# Mounted by test/linux-host.sh: /host.tar.xz (the host), /client.tar.xz (the kit's
# Linux client), /out (logs, screenshots). The client runs as root on an Xvfb of its
# own; the desktop and the server as the user tester, whose password is set here.
# check() evaluates its condition itself: single quotes, variables read only there
# shellcheck disable=SC2016,SC2034
set -u
MODE=$1
OUT=/out
PW=kit-test-pw
T_HOME=/home/tester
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
echo "tester:$PW" | chpasswd
useradd -m other 2> /dev/null; echo "other:other-pw" | chpasswd

# runs a command as tester: in the user manager's session (gnome), or with the
# Xfce display (xorg)
as() {
    if [ "$MODE" = gnome ]; then
        su tester -s /bin/bash -c "export XDG_RUNTIME_DIR=$RUN DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN/bus \
            WAYLAND_DISPLAY=wayland-0 HOME=$T_HOME; cd; $*"
    else
        su tester -s /bin/bash -c "export DISPLAY=:1 HOME=$T_HOME XDG_RUNTIME_DIR=/tmp/runtime-tester; cd; $*"
    fi
}

# the kit's client, on its own X server: -noreset, or it resets when its last
# client leaves and refuses the next one for a moment
tar -xJf /client.tar.xz -C /opt
CLIENT=$(ls /opt/sdl3-freerdp-*/bin/sdl-freerdp)
Xvfb :99 -noreset -screen 0 1600x1000x24 > "$OUT/xvfb-client.log" 2>&1 &
# the host, installed as its README says (as tester)
install_host() {
    as "tar -xJf /host.tar.xz -C /tmp && mkdir -p ~/.local/opt ~/.config/systemd/user \
        && mv /tmp/freerdp-host-*-linux-* ~/.local/opt/freerdp-host \
        && cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/" \
        > "$OUT/install.log" 2>&1
    SERVER=$T_HOME/.local/opt/freerdp-host/bin/freerdp-shadow-cli
    cp "$T_HOME/.local/opt/freerdp-host/MANIFEST" "$OUT/MANIFEST"
}
# listening sockets on port 3388 (0D3C), the kit's shadow port, or the hex port given, from /proc/net/tcp,
# whose addresses are hex: 0100007F is 127.0.0.1, 00000000 any address
listeners() { awk -v port=":${1:-0D3C}\$" '$4 == "0A" && $2 ~ port { print $2 }' /proc/net/tcp /proc/net/tcp6; }
# udp_sockets <pid>: the UDP sockets that process holds (local address:port, hex), from its
# descriptors' socket inodes and /proc/net/udp{,6}: the host is built without UDP (phase 1),
# so none
udp_sockets() {
    local i
    for i in $(ls -l "/proc/$1/fd" 2> /dev/null | sed -n 's/.*socket:\[\([0-9]*\)\]$/\1/p'); do
        awk -v i="$i" '$10 == i { print $2 }' /proc/net/udp /proc/net/udp6
    done
}
# connect <name> [client options...]: a client in the background, its log in
# /out/<name>.wlog (DEBUG: it names the codec of each frame)
connect() {
    local name=$1
    shift
    WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$name.wlog" DISPLAY="${DISPLAY_:-:99}" \
        "$CLIENT" /v:127.0.0.1:"${PORT_:-3388}" /u:"${USER_:-tester}" /p:"${PASS_:-$PW}" /cert:ignore /sec:tls \
        /size:"${SIZE_:-1280x800}" "$@" > "$OUT/$name.out" 2>&1 &
    CPID=$!
}
# ends <seconds>: waits that long at most for the client to end by itself, then stops it;
# RC_ is its exit code (143 when it had to be stopped)
RC_=0
ends() {
    local _
    for _ in $(seq "$1"); do kill -0 $CPID 2> /dev/null || break; sleep 1; done
    kill $CPID 2> /dev/null
    wait $CPID 2> /dev/null
    RC_=$?
}
# refused_said <name>: the client said why the server refused the login (B1): it ended by
# itself with exit code 144 (refused while connecting) or 9 (during the session), and its log
# has the product owner's sentence
refused_said() {
    { [ "$RC_" = 144 ] || [ "$RC_" = 9 ]; } &&
        grep -q -F "The server refused the login." "$OUT/$1.wlog" 2> /dev/null
}
# frames <name> <codec>: how many frames the client got in that codec
# frames <session> <AV1|AV2|…>: the frames of that codec in the client's log. Since FreeRDP's
# AV2 as merged (#13925, aa9940f24) AV2 comes under the AV1 codec ID and the confirmed caps
# version tells them apart: FRDP_2 = AV2, FRDP_1 = AV1 (kit run 42827825178 counted 0 AV2)
frames() {
    local id=$2
    if grep -q "RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_FRDP_2" "$OUT/$1.wlog" 2> /dev/null; then
        case $id in AV2) id=AV1 ;; AV1) echo 0; return ;; esac
    fi
    grep -c "Got GFX RDPGFX_CODECID_$id\b" "$OUT/$1.wlog" 2> /dev/null || true
}
codecs() {
    grep -ohE "Got GFX RDPGFX_CODECID_[A-Z0-9_]+|RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_[A-Z0-9_]+" \
        "$OUT/$1.wlog" 2> /dev/null | sed 's/RecvCapsConfirmPdu: version: //' | sort | uniq -c | tr '\n' ' '
}
# i420 <command printing the server's log>: an AV1 4:2:0 session (AV1 profile 0). The client
# asks for it (/gfx:AV1:i420: FRDP_1 with AV1_I444_DISABLED), the server confirms 4:4:4 off and
# encodes I420, which its encoder's own numbers name: "AV1 WxH I420: N frames in …" (codec.av1
# at DEBUG through WLOG_FILTER; every other session here is 4:4:4 or AV2). Something on the
# screen must change meanwhile.
i420() {
    local log=$1
    connect av1-i420 /gfx:AV2:off,AV1:i420
    sleep 20
    n=$(frames av1-i420 AV1)
    check "av1-i420: the session holds" 'kill -0 $CPID'
    check "av1-i420: at least 30 frames in AV1" '[ "${n:-0}" -ge 30 ]' "$(codecs av1-i420)"
    check "av1-i420: the server confirms 4:4:4 off (AV1_I444_DISABLED)" \
        'grep -q "RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_FRDP_1 .*AV1_I444_DISABLED" "$OUT/av1-i420.wlog"'
    kill $CPID 2> /dev/null; sleep 2
    check "av1-i420: the server encodes AV1 4:2:0 (its log: AV1 WxH I420)" \
        '$log | grep -qE "AV1 [0-9]+x[0-9]+ I420: [0-9]+ frames"' \
        "$($log | grep -ohE 'AV1 [0-9]+x[0-9]+ I420: [0-9]+ frames in [^,]*' | tail -1)"
}
# multimon_one <command printing the server's log>: ONE monitor picked, as rdp-kit-client passes it
# (/multimon /monitors:<id>). Before FreeRDP release-20261129.5 the client sent
# TS_UD_CS_MONITOR_EX without TS_UD_CS_MONITOR and the server refused the MCS Connect Initial
# ("(TS_UD_CS_MONITOR_EX)::monitorCount 1 != expected 0", the client's
# ERRCONNECT_CONNECT_TRANSPORT_FAILED): the owner's login on 2026-11-29. Since .5 the client
# sends neither block for one monitor (91a092be1), and the server skips a lone extended block
# with a warning (9e462a857), for clients already installed: the RECORD shows whether it came.
multimon_one() {
    local log=$1
    local id
    id=$(DISPLAY=:99 "$CLIENT" /list:monitor 2> /dev/null | grep -m1 -oE '\[[0-9]+\]' | tr -d '[]')
    connect multimon-one /gfx:AV2:off /multimon /monitors:"${id:-1}"
    sleep 15
    n=$(frames multimon-one AV1)
    check "multimon-one: /multimon /monitors:${id:-?} (one monitor picked), the session holds" 'kill -0 $CPID' \
        "$(grep -m1 -oE 'ERRCONNECT_[A-Z_]+' "$OUT/multimon-one.wlog" 2> /dev/null)"
    check "multimon-one: at least 20 frames in AV1" '[ "${n:-0}" -ge 20 ]' "$(codecs multimon-one)"
    kill $CPID 2> /dev/null; sleep 2
    check "multimon-one: the server took the client's monitor data (no monitorCount mismatch)" \
        '! $log | grep -qE "TS_UD_CS_MONITOR_EX\)::monitorCount [0-9]+ != expected"'
    record "multimon-one: lone TS_UD_CS_MONITOR_EX skipped by the server: $($log | grep -c 'TS_UD_CS_MONITOR_EX without TS_UD_CS_MONITOR: ignored') (0 with the .5 client)"
}
# modes_one_screen: /multimon and /span on the runner's one screen (1600x1000, Xvfb :99). Both log
# in and get frames, and the client's decision about the server's monitor list (its log: "server
# layout: Reset Graphics WxH, N monitor(s)", then the decision) is the right one:
# - /multimon follows a list that is not its own (here the desktop's own 1280x800 monitor:
#   letterboxed on the screen, as designed), and keeps its windows for its own list ("same as
#   sent", e.g. sesman's virtual monitor at the client's size);
# - /span asks for one desktop (no monitor data), and never follows: "no follow (/span)", the
#   client's FreeRDP 05d0cb311 (before it, with two screens, the whole desktop went onto one
#   and the other stayed black: Boss Cong, 2026-11-30). Two screens need TestSDLServerLayout's
#   matrix: CI has one.
modes_one_screen() {
    local n mode line reset want
    for mode in multimon span; do
        connect "mode-$mode" /gfx:AV2:off "/$mode"
        sleep 15
        n=$(frames "mode-$mode" AV1)
        check "/$mode on one screen: the session holds, at least 20 frames in AV1" \
            'kill -0 $CPID && [ "${n:-0}" -ge 20 ]' "$(codecs "mode-$mode")"
        reset=$(grep -oE 'server layout: Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor' "$OUT/mode-$mode.wlog" 2> /dev/null | tail -1)
        line=$(grep -oE 'server layout: (no )?follow \([^)]*\)' "$OUT/mode-$mode.wlog" 2> /dev/null | tail -1)
        if [ "$mode" = multimon ]; then
            if [ "$reset" = "server layout: Reset Graphics 1600x1000, 1 monitor" ]; then
                want="server layout: no follow (same as sent)"
            else
                want="server layout: follow (the server's 1 monitors)"
            fi
        else
            want="server layout: no follow (/span)"
        fi
        check "/$mode on one screen: the client's decision fits the server's list" \
            '[ -n "$reset" ] && [ "$line" = "$want" ]' "${reset#server layout: }; ${line:-no decision line}"
        kill $CPID 2> /dev/null
        sleep 2
    done
}

# unlock_login <command printing the server's log>: a locked GNOME desktop on its own screen (the
# user unit shares the desktop's own monitor) is unlocked by an RDP login with the user's own
# password, and locked again when that client, the last one, leaves (FreeRDP feature-shadow-
# unlock-g4; Boss Cong, 2026-11-30: "yes, RDP login unlocks it"); before it a real screen stayed
# locked. When the test bed's GNOME does not lock, it records why and checks nothing.
screensaver() { as "busctl --user call org.gnome.ScreenSaver /org/gnome/ScreenSaver org.gnome.ScreenSaver $*" 2> /dev/null; }
unlock_login() {
    local log=$1 _
    screensaver SetActive b true > /dev/null
    for _ in $(seq 10); do [ "$(screensaver GetActive)" = "b true" ] && break; sleep 1; done
    if [ "$(screensaver GetActive)" != "b true" ]; then
        record "unlock: the test bed's GNOME does not lock (GetActive: $(screensaver GetActive))"
        return
    fi
    connect unlock /gfx:AV2:off
    for _ in $(seq 20); do [ "$(screensaver GetActive)" = "b false" ] && break; sleep 1; done
    check "unlock: a locked desktop on its own screen, an RDP login with the user's password unlocks it" \
        '[ "$(screensaver GetActive)" = "b false" ] && $log | grep -q "the login unlocked the session"' \
        "$(screensaver GetActive); $($log | grep -oE 'the (login unlocked the session|screen stays as it is[^"]*)' | tail -1)"
    kill $CPID 2> /dev/null
    for _ in $(seq 15); do [ "$(screensaver GetActive)" = "b true" ] && break; sleep 1; done
    check "unlock: the client leaves (the last one): the desktop is locked again" \
        '[ "$(screensaver GetActive)" = "b true" ] && $log | grep -q "the session is locked again"' \
        "$(screensaver GetActive); $($log | grep -oE 'the last client left[^"]*' | tail -1)"
    # unlocked for the checks after this one
    screensaver SetActive b false > /dev/null
    sleep 2
}

# monitors_sway <command printing the server's log>: a client with several screens against a
# headless GNOME's virtual monitors (FreeRDP release-20261130.5). The client runs on a headless
# sway, whose outputs are its screens (swaymsg makes and removes them; sway lays them out left to
# right). Checked, as seen green in kit run 46390047381: three screens of mixed sizes, a virtual
# monitor of each size, three in the client's list, GNOME takes them; and as seen green in run
# 46401918547 (FreeRDP release-20261130.7, the client's 63610a218): a client's scale
# (/scale-desktop:200 at 2560x1600, GNOME's scale 2.00), and on x86_64 a screen removed and one
# plugged in again while connected. On aarch64 those two stay recorded: there the client's SDL
# event loop logged nothing after connect (no display event reached it, run 46401918547), so they
# are not this server's to fail. The client logs SDL's own debug lines (SDL_LOGGING). Without sway
# it records why and checks nothing.
monitors_sway() {
    local log=$1 rt=/tmp/sway-rt sock wl before gone kept layouts _
    # x86_64: checked; aarch64: recorded (its client's SDL event loop saw no display event)
    hotplug() { if [ "$(uname -m)" = x86_64 ]; then check "$@"; else record "$1 (aarch64: recorded only): $(eval "$2" && echo yes || echo no); $3"; fi; }
    command -v sway > /dev/null || { record "monitors: no sway in the test bed"; return; }
    mkdir -p "$rt" && chmod 700 "$rt" && : > /tmp/sway.conf
    XDG_RUNTIME_DIR=$rt WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_LIBINPUT_NO_DEVICES=1 \
        WLR_RENDERER=pixman sway -c /tmp/sway.conf > "$OUT/sway.log" 2>&1 &
    for _ in $(seq 20); do sock=$(ls "$rt"/sway-ipc.*.sock 2> /dev/null | head -1); [ -n "$sock" ] && break; sleep 1; done
    wl=
    for _ in "$rt"/wayland-*; do case $_ in *.lock | *"*") ;; *) wl=${_##*/}; break ;; esac; done
    check "monitors: a headless sway for the client's screens" '[ -n "$sock" ] && [ -n "$wl" ]' "${wl:-no socket}"
    [ -n "$sock" ] && [ -n "$wl" ] || return
    sw() { SWAYSOCK=$sock swaymsg "$@" >> "$OUT/swaymsg.log" 2>&1; }
    screens() { SWAYSOCK=$sock swaymsg -t get_outputs 2> /dev/null | grep -oE '"name": "HEADLESS-[0-9]+"' | wc -l; }
    # one string each: swaymsg takes a --custom of its own arguments for its own option
    sw "output HEADLESS-1 mode --custom 2560x1600"
    sw create_output
    sw create_output
    for _ in $(seq 10); do [ "$(screens)" -ge 3 ] && break; sleep 1; done
    sw "output HEADLESS-2 mode --custom 2560x1440"
    sw "output HEADLESS-3 mode --custom 1280x1024"
    sleep 1
    export SDL_VIDEO_DRIVER=wayland WAYLAND_DISPLAY=$wl XDG_RUNTIME_DIR=$rt SDL_LOGGING=app=debug,video=debug
    USER_=other PASS_=other-pw connect monitors /gfx:AV2:off /multimon /dynamic-resolution
    unset SDL_VIDEO_DRIVER WAYLAND_DISPLAY XDG_RUNTIME_DIR SDL_LOGGING
    for _ in $(seq 40); do grep -q 'Reset Graphics [0-9]*x[0-9]*, 3 monitor' "$OUT/monitors.wlog" 2> /dev/null && break; sleep 1; done
    sleep 5
    check "monitors: three screens of mixed sizes: a virtual monitor of each size, the client's list has three" \
        '$log | grep -q "stream of output [0-9]* at [0-9,]*: 2560x1600" && $log | grep -q "stream of output [0-9]* at [0-9,]*: 2560x1440" && $log | grep -q "stream of output [0-9]* at [0-9,]*: 1280x1024" && grep -q "Reset Graphics [0-9]*x[0-9]*, 3 monitor" "$OUT/monitors.wlog"' \
        "$(grep -oE 'Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor' "$OUT/monitors.wlog" 2> /dev/null | tail -1); $(screens) screens"
    check "monitors: GNOME takes the client's layout (ApplyMonitorsConfig)" \
        '[ "$($log | grep -c "GNOME.s monitor Meta-[0-9]* is output")" -ge 3 ]' \
        "$($log | grep -oE "ApplyMonitorsConfig[^\"]*failed: .*" | tail -1)"
    # recorded only: the middle screen goes (sway moves the right one next to the first)
    before=$($log | wc -l)
    sw "output HEADLESS-2 unplug"
    for _ in $(seq 30); do $log | tail -n +"$((before + 1))" | grep -q "the client's layout: 2 monitor" && break; sleep 1; done
    sleep 3
    gone=$($log | tail -n +"$((before + 1))" | grep -c "its virtual monitor is gone")
    kept=$($log | tail -n +"$((before + 1))" | grep -c "kept for the client's monitor")
    layouts=$($log | tail -n +"$((before + 1))" | grep -c "the client asks for")
    hotplug "monitors: the middle screen removed while connected: one layout from the client, its virtual monitor goes, the others keep theirs" \
        '[ "$layouts" -ge 1 ] && [ "$gone" = 1 ] && [ "$kept" -ge 1 ] && kill -0 $CPID' \
        "$layouts layout(s) from the client, $gone virtual monitor(s) gone, $kept kept"
    # recorded only: plugged in again
    before=$($log | wc -l)
    sw create_output
    sleep 1
    sw "output $(SWAYSOCK=$sock swaymsg -t get_outputs 2> /dev/null | grep -oE 'HEADLESS-[0-9]+' | sort -t- -k2 -n | tail -1) mode --custom 1920x1080"
    for _ in $(seq 30); do $log | tail -n +"$((before + 1))" | grep -q "a virtual monitor of 1920x1080" && break; sleep 1; done
    sleep 5
    layouts=$($log | tail -n +"$((before + 1))" | grep -c "the client asks for")
    hotplug "monitors: a screen plugged in again: a layout from the client, a new virtual monitor, three in the client's list" \
        '[ "$layouts" -ge 1 ] && $log | tail -n +"$((before + 1))" | grep -q "a virtual monitor of 1920x1080" && [ "$(grep -oE "Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor" "$OUT/monitors.wlog" | tail -1 | grep -oE "[0-9]+ monitor")" = "3 monitor" ] && kill -0 $CPID' \
        "$layouts layout(s) from the client; $(grep -oE 'Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor' "$OUT/monitors.wlog" 2> /dev/null | tail -1)"
    record "monitors: the client's SDL display events: $(grep -ciE 'display with id [0-9]+ was (connected|disconnected)|A new display' "$OUT/monitors.wlog" 2> /dev/null) line(s)"
    kill $CPID 2> /dev/null; sleep 3
    pkill -x sway 2> /dev/null
    # recorded only: a client's scale, GNOME's monitor at 2 (2560x1600: 2 is among GNOME's scales;
    # at 1280x800 its nearest was 1.67, run 46390047381)
    before=$($log | wc -l)
    USER_=other PASS_=other-pw connect scale /gfx:AV2:off /size:2560x1600 /scale-desktop:200
    for _ in $(seq 30); do $log | tail -n +"$((before + 1))" | grep -q "GNOME's layout: the client's scales\|scales refused" && break; sleep 1; done
    sleep 5
    check "monitors: a client's scale 200 at 2560x1600: GNOME's monitor at scale 2.00" \
        '$log | tail -n +"$((before + 1))" | grep -q "GNOME.s monitor Meta-[0-9]* is output [0-9]*: 2560x1600 .* scale 2.00" && kill -0 $CPID' \
        "$($log | tail -n +"$((before + 1))" | grep -oE "GNOME's (layout|monitor)[^\"]*" | tail -2 | tr '\n' ';')"
    kill $CPID 2> /dev/null; sleep 3
}

# fullscreen_close <command printing the server's log>: a full-screen window that animates is
# closed while a client is connected; once things settle, the client's picture must be GNOME's
# (its own screenshot), not the window's last frame. FreeRDP's publisher thread (fix-shadow-mutter-
# publisher): before it the PipeWire loop waited for each encode, and PipeWire replaced GNOME's one
# picture of the closed window with a cursor-only buffer (story #459, 2026-11-21: 3 of 4 closes
# kept the last frame, 8.7 dB). A/B in one binary, alternating: A = FREERDP_SHADOW_MUTTER_PUBLISHER=off
# (as release .8), recorded; B = the publisher thread, checked. PSNR of the client's window
# against GNOME's screenshot, ImageMagick's compare.
fullscreen_close() {
    local log=$1 mode n wid db bad=0 runs=0 _
    for n in 1 2 3; do
        for mode in off on; do
            as "systemctl --user set-environment FREERDP_SHADOW_MUTTER_PUBLISHER=$mode && systemctl --user restart freerdp-shadow.service" >> "$OUT/units.log" 2>&1
            for _ in $(seq 20); do [ -n "$(listeners)" ] && break; sleep 1; done
            sleep 2
            connect "fsclose-$mode-$n" /gfx:AV2:off
            sleep 8
            as "systemd-run --user --unit=fs-anim --setenv=GSK_RENDERER=cairo python3 /t/fullscreen-anim.py 1280 800" >> "$OUT/units.log" 2>&1
            sleep 15
            as "systemctl --user stop fs-anim" >> "$OUT/units.log" 2>&1
            sleep 12
            rm -f /tmp/fsclose-server.png
            as "gdbus call --session --dest org.gnome.Shell.Screenshot --object-path /org/gnome/Shell/Screenshot --method org.gnome.Shell.Screenshot.Screenshot false false /tmp/fsclose-server.png" > /dev/null 2>&1
            cp /tmp/fsclose-server.png "$OUT/fsclose-$mode-$n-server.png" 2> /dev/null
            wid=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
            DISPLAY=:99 import -window "${wid:-root}" "$OUT/fsclose-$mode-$n-client.png" 2> /dev/null
            db=$(compare -metric PSNR "$OUT/fsclose-$mode-$n-server.png" "$OUT/fsclose-$mode-$n-client.png" null: 2>&1 | grep -oE '^[0-9.]+|^inf' | head -1)
            record "fullscreen-close: publisher $mode, run $n: ${db:-?} dB ($($log | grep -oE 'frames published [a-zA-Z ]+' | tail -1))"
            if [ "$mode" = on ]; then
                runs=$((runs + 1))
                case $db in inf) ;; [0-9]*) awk -v d="$db" 'BEGIN { exit !(d < 25) }' && bad=$((bad + 1)) ;; *) bad=$((bad + 1)) ;; esac
            fi
            kill $CPID 2> /dev/null; sleep 2
        done
    done
    as "systemctl --user unset-environment FREERDP_SHADOW_MUTTER_PUBLISHER && systemctl --user restart freerdp-shadow.service" >> "$OUT/units.log" 2>&1
    for _ in $(seq 20); do [ -n "$(listeners)" ] && break; sleep 1; done
    sleep 2
    check "fullscreen-close: with the publisher thread the client shows GNOME's picture after a full-screen window closed (3 of 3 >= 25 dB)" \
        '[ "$runs" = 3 ] && [ "$bad" = 0 ]' "$bad of $runs below 25 dB"
}

# fullscreen_close_headless: #459 in the conditions it was found in (2026-11-21): the server's own
# virtual monitor of a headless GNOME behind sesman (RecordVirtual), a 2560x1440 client, a
# full-screen window that animates closed while it is connected. A/B in one binary, alternating
# three times (sesman passes FREERDP_SHADOW_MUTTER_PUBLISHER on to the server it starts): off (as
# release .8) and the publisher thread, both recorded: the client's picture after the close
# against its picture of the desktop before the window opened (PSNR; the bug's runs: 8.7 dB, good
# ones about 41). Kit run 46418137854 on GNOME's own monitor (the user unit) did not reproduce it.
fullscreen_close_headless() {
    local mode n before wid db
    Xvfb :98 -noreset -screen 0 2560x1440x24 > "$OUT/xvfb-client-1440.log" 2>&1 &
    local xpid=$!
    sleep 2
    for n in 1 2 3; do
        for mode in off on; do
            printf '[Service]\nEnvironment=FREERDP_SHADOW_MUTTER_PUBLISHER=%s\n' "$mode" \
                > /etc/systemd/system/freerdp-shadow-sesman.service.d/publisher.conf
            systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
            as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
            for _ in $(seq 30); do [ -n "$(listeners)" ] && break; sleep 1; done
            before=$(other_shadow | wc -l)
            DISPLAY_=:98 SIZE_=2560x1440 USER_=other PASS_=other-pw connect "fsclose-headless-$mode-$n" /gfx:AV2:off
            for _ in $(seq 60); do other_shadow | tail -n +"$((before + 1))" | grep -q "is activated" && break; sleep 1; done
            sleep 8
            wid=$(DISPLAY=:98 xdotool search --pid $CPID 2> /dev/null | tail -1)
            DISPLAY=:98 import -window "${wid:-root}" "$OUT/fsclose-headless-$mode-$n-before.png" 2> /dev/null
            as_other "systemd-run --user --unit=fs-anim --setenv=GSK_RENDERER=cairo python3 /t/fullscreen-anim.py 2560 1440" >> "$OUT/units.log" 2>&1
            sleep 15
            as_other "systemctl --user stop fs-anim" >> "$OUT/units.log" 2>&1
            sleep 12
            DISPLAY=:98 import -window "${wid:-root}" "$OUT/fsclose-headless-$mode-$n-after.png" 2> /dev/null
            db=$(compare -metric PSNR "$OUT/fsclose-headless-$mode-$n-before.png" "$OUT/fsclose-headless-$mode-$n-after.png" null: 2>&1 | grep -oE '^[0-9.]+|^inf' | head -1)
            record "fullscreen-close headless (RecordVirtual 2560x1440): publisher $mode, run $n: ${db:-?} dB ($(other_shadow | tail -n +"$((before + 1))" | grep -oE 'frames published [a-zA-Z ]+' | tail -1); $(other_shadow | tail -n +"$((before + 1))" | grep -oE 'AV1 2560x1440 [^:]*: [0-9]+ frames in [0-9.]+ s \([0-9.]+ fps\), encode avg [0-9.]+ ms' | tail -1))"
            kill $CPID 2> /dev/null; sleep 2
        done
    done
    rm -f /etc/systemd/system/freerdp-shadow-sesman.service.d/publisher.conf
    systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
    kill $xpid 2> /dev/null
}

# soak <seconds>: his daily load in a sesman session, backlog item 1's done-means (10 min of video,
# typing and scrolling: no crackle, no ghost that lasts), measured on the headless GNOME: an
# animated window (the video), the tone over and over (its sound), a terminal typed into and
# scrolled; then the numbers, recorded: the server's gfx periods (captured, sent, held), the
# client's frames and its longest gaps between two, the sound's waves against the time, and the
# server's sound delay lines. The only check: the session holds. Item 0's AV2 blur is not in it
# (AV1 here, the kit's default client offer).
soak() {
    local secs=${1:-600} start end wid before frames waves gaps _
    # sesman passes FREERDP_SHADOW_* on to the servers it starts: the periodic counters
    mkdir -p /etc/systemd/system/freerdp-shadow-sesman.service.d
    printf '[Service]\nEnvironment=FREERDP_SHADOW_GFX_STATS_PERIOD=5 FREERDP_SHADOW_SOUND_DELAY_LOG=10\n' \
        > /etc/systemd/system/freerdp-shadow-sesman.service.d/soak.conf
    systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
    for _ in $(seq 30); do [ -n "$(listeners)" ] && break; sleep 1; done
    before=$(other_shadow | wc -l)
    USER_=other PASS_=other-pw connect soak /gfx:AV2:off /sound:sys:fake /dynamic-resolution
    for _ in $(seq 60); do other_shadow | tail -n +"$((before + 1))" | grep -q "is activated" && break; sleep 1; done
    sleep 5
    as_other "systemd-run --user --unit=soak-video --setenv=GSK_RENDERER=cairo python3 /t/fullscreen-anim.py 960 540 window" >> "$OUT/units.log" 2>&1
    as_other "systemd-run --user --unit=soak-sound bash -c '$(declare -f play_tone); TONE=$TONE; while :; do play_tone; done'" >> "$OUT/units.log" 2>&1
    sleep 2
    as_other "nohup foot sh -c 'seq 1 100000; exec bash' > /tmp/foot-soak.log 2>&1 &"
    sleep 3
    wid=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
    start=$SECONDS
    end=$((start + secs))
    while [ $SECONDS -lt $end ] && kill -0 $CPID 2> /dev/null; do
        DISPLAY=:99 xdotool mousemove --window "$wid" 900 500 2> /dev/null
        DISPLAY=:99 xdotool type --delay 60 "echo soak $((SECONDS - start)) s" 2> /dev/null
        DISPLAY=:99 xdotool key Return 2> /dev/null
        DISPLAY=:99 xdotool click --repeat 15 --delay 40 4 2> /dev/null
        DISPLAY=:99 xdotool click --repeat 15 --delay 40 5 2> /dev/null
        sleep 4
    done
    check "soak: the sesman session holds $secs s of video, sound, typing and scrolling" 'kill -0 $CPID' \
        "$((SECONDS - start)) s"
    kill $CPID 2> /dev/null; sleep 3
    as_other "systemctl --user stop soak-video soak-sound; pkill -x foot" >> "$OUT/units.log" 2>&1
    other_shadow | tail -n +"$((before + 1))" > "$OUT/soak-server.log"
    frames=$(frames soak AV1)
    waves=$(tone_waves soak)
    # the longest gaps between two frames the client got (its log's clock, ms)
    gaps=$(grep 'Got GFX RDPGFX_CODECID_AV1' "$OUT/soak.wlog" 2> /dev/null | sed -E 's/^\[([0-9]+):([0-9]+):([0-9]+):([0-9]+)\].*/\1 \2 \3 \4/' |
        awk '{ t = (($1 * 60 + $2) * 60 + $3) * 1000 + $4; if (p) { g = t - p; if (g < 0) g += 86400000; if (g > m) m = g; if (g > 500) n5++; if (g > 1000) n1++ } p = t }
             END { printf "longest %d ms, %d over 500 ms, %d over 1 s", m, n5, n1 }')
    {
        echo "soak $secs s, $(date -u +%FT%TZ)"
        echo "client: $frames AV1 frames ($(awk -v f="$frames" -v s="$secs" 'BEGIN { printf "%.1f", f / s }')/s), gaps: $gaps"
        echo "client: $waves waves with sound (the tone: $((secs * 20)) at 50 ms a wave)"
        echo "server gfx periods (captured, sent, held, merged):"
        grep -oE 'gfx [0-9.]+ s: captured [0-9]+ \([^)]*\), sent [0-9]+ \([^)]*\), held [0-9]+, merged [0-9]+' "$OUT/soak-server.log" |
            awk '{ c += $5; s += $8; h += $11; m += $13; n++ } END { printf "  %d periods: captured %d, sent %d, held %d, merged %d\n", n, c, s, h, m }'
        echo "server sound delay (each line ~10 s):"
        grep -oE 'sound delay: .*' "$OUT/soak-server.log" | sed 's/^/  /' | tail -60
    } > "$OUT/soak-numbers.txt"
    record "soak: $(sed -n 2,4p "$OUT/soak-numbers.txt" | tr '\n' ';')"
    record "soak: sound delay, the worst line: $(grep -oE 'max [0-9]+' "$OUT/soak-server.log" | sort -k2 -n | tail -1)"
    rm -f /etc/systemd/system/freerdp-shadow-sesman.service.d/soak.conf
    systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
}

# drive_share <command printing the server's log>: a folder the client shares (/drive:share,<dir>)
# at ~/RemoteDrives/share of the server's user, a FUSE mount of the server (FreeRDP's
# WITH_SHADOW_DRIVE, feature-shadow-drive): the client's file reads the same there, a file
# written there reaches the client, the folder is the user's alone, and the mount goes with the
# client. The mount is tester's (no allow_other): only tester reads it, root not even. Needs
# /dev/fuse in the container (test/linux-host.sh: --device /dev/fuse --cap-add SYS_ADMIN)
drive_share() {
    local log=$1 dir=/tmp/drive-share mnt=$T_HOME/RemoteDrives/share want got back_mnt back_client _
    # mountinfo: <id> <parent> <dev> <root> <mount point> <options> [<optional>...] - <type> ...;
    # a container's mounts often have no optional field (run 46361107466: " - fuse" right after)
    drive_mounted() { grep -qE " $mnt [^ ]+ (.* )?- fuse" /proc/self/mountinfo; }
    check "drive: /dev/fuse and fusermount3 in the test bed" '[ -c /dev/fuse ] && command -v fusermount3 > /dev/null' \
        "$(fusermount3 -V 2>&1 | head -1)"
    rm -rf "$dir"
    mkdir -p "$dir"
    head -c 3000000 /dev/urandom > "$dir/known.bin"
    want=$(sha256sum < "$dir/known.bin" | cut -d' ' -f1)
    connect drive /gfx:AV2:off /drive:share,"$dir"
    for _ in $(seq 30); do drive_mounted && break; sleep 1; done
    check "drive: the server mounts the client's folder at ~/RemoteDrives/share" 'drive_mounted' \
        "$($log | grep -m1 -oE "drive [0-9]+ '[^']*' (is at|could not)[^\"]*" )"
    got=$(as "sha256sum < ~/RemoteDrives/share/known.bin" 2> "$OUT/drive-read.err" | cut -d' ' -f1)
    check "drive: the client's file reads the same there (3 MB, sha256)" '[ -n "$got" ] && [ "$got" = "$want" ]' \
        "$(head -c 200 "$OUT/drive-read.err")"
    back_mnt=$(as "head -c 1000000 /dev/urandom > ~/RemoteDrives/share/back.bin && sha256sum < ~/RemoteDrives/share/back.bin" \
        2> "$OUT/drive-write.err" | cut -d' ' -f1)
    back_client=$(sha256sum < "$dir/back.bin" 2> /dev/null | cut -d' ' -f1)
    check "drive: a file written there reaches the client, the same bytes (1 MB)" \
        '[ -n "$back_mnt" ] && [ "$back_mnt" = "$back_client" ]' "$(head -c 200 "$OUT/drive-write.err")"
    check "drive: ~/RemoteDrives is the user's alone (0700)" \
        '[ "$(stat -c "%U %a" "$T_HOME/RemoteDrives" 2> /dev/null)" = "tester 700" ]' \
        "$(stat -c "%U %a" "$T_HOME/RemoteDrives" 2> /dev/null)"
    grep " $mnt " /proc/self/mountinfo > "$OUT/drive-mountinfo.txt"
    kill $CPID 2> /dev/null
    # until the server has unmounted and removed the folder (while mounted, root can't even stat
    # it: the mount is tester's alone)
    for _ in $(seq 20); do { drive_mounted || [ -e "$mnt" ]; } || break; sleep 1; done
    check "drive: after the client goes no mount is left, nor its folder" '! drive_mounted && [ ! -e "$mnt" ]'
    record "drive: the server's lines: $($log | grep -oE "drive [0-9]+ '[^']*' [a-z ]+[^ ]*" | sort | uniq -c | tr '\n' ';')"
    sleep 2
}

# cpu <pid> <seconds>: the process's CPU use over that time, in % of one core
cpu() {
    local t0 t1
    t0=$(awk '{ print $14 + $15 }' "/proc/$1/stat")
    sleep "$2"
    t1=$(awk '{ print $14 + $15 }' "/proc/$1/stat")
    echo $(((t1 - t0) * 100 / $2 / $(getconf CLK_TCK)))
}
# a window whose content changes 20 times a second: Mutter sends a full frame only
# once the screen changes (an idle GNOME records cursor frames and skips the full
# one as "too early"), and X11's capture sends what changed
CLOCK='while :; do date +%T.%N; sleep 0.05; done'
# a tone for the sound checks, for pw-cat --raw: 1 kHz at -12 dBFS, 48 kHz, 2
# channels, 16 bits, 4 s (one period of 48 frames, 4000 times)
TONE=/tmp/tone.raw
PERIOD=$(awk 'BEGIN { for (i = 0; i < 48; i++) { v = int(8191 * sin(2 * 3.14159265 * i / 48)); if (v < 0) v += 65536
    b = sprintf("\\x%02x\\x%02x", v % 256, int(v / 256)); s = s b b } print s }')
# shellcheck disable=SC2059
for _ in $(seq 4000); do printf "$PERIOD"; done > "$TONE"
chmod 644 "$TONE"
play_tone() { pw-cat --playback --raw --rate 48000 --channels 2 --format s16 "$TONE"; }
# tone_waves <name>: the waves that carry sound: in Opus a wave of silence is a few
# bytes, of the tone a few hundred (one wave every 50 ms)
tone_waves() { grep -oE ' Wave: .*size: [0-9]+' "$OUT/$1.wlog" 2> /dev/null | awk '$NF >= 100' | wc -l; }

if [ "$MODE" = gnome ]; then
    for _ in $(seq 60); do
        systemctl is-system-running 2> /dev/null | grep -q -E 'running|degraded' && break
        sleep 1
    done
    # tester's user manager without a login: the session bus, PipeWire, WirePlumber
    loginctl enable-linger tester
    for _ in $(seq 60); do [ -S $RUN/bus ] && break; sleep 1; done
    has_name() {
        as "gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
            --method org.freedesktop.DBus.NameHasOwner $1" 2> /dev/null | grep -q true
    }
    as "systemctl --user start pipewire.socket pipewire.service wireplumber.service" > "$OUT/units.log" 2>&1
    # --unsafe-mode: org.gnome.Shell.Eval, with which the test stops the sharing as
    # the indicator's Stop does
    as "systemd-run --user --unit=gnome-shell-test --setenv=XDG_SESSION_TYPE=wayland \
        gnome-shell --headless --unsafe-mode --virtual-monitor 1280x800" >> "$OUT/units.log" 2>&1
    for _ in $(seq 90); do has_name org.gnome.Mutter.RemoteDesktop && break; sleep 1; done
    # the shell's start-up holds the first DisplayConfig call for ~20 s: wait until
    # it answers at once
    for _ in $(seq 60); do
        t0=$(date +%s%N)
        as "gdbus call --session --dest org.gnome.Mutter.DisplayConfig --object-path /org/gnome/Mutter/DisplayConfig \
            --method org.gnome.Mutter.DisplayConfig.GetCurrentState" > /dev/null 2>&1
        t1=$(date +%s%N)
        [ $(((t1 - t0) / 1000000)) -lt 1000 ] && break
    done
    echo "== $(gnome-shell --version), answers DisplayConfig in $(((t1 - t0) / 1000000)) ms"
    check "GNOME Shell is up (org.gnome.Mutter.RemoteDesktop)" 'has_name org.gnome.Mutter.RemoteDesktop'

    install_host
    # codec.av1 at DEBUG for the 4:2:0 check (i420), everything else as the unit says (INFO)
    as "systemctl --user set-environment WLOG_FILTER=com.freerdp.codec.av1:DEBUG" >> "$OUT/install.log" 2>&1
    as "systemctl --user daemon-reload && systemctl --user enable --now freerdp-shadow.service" \
        >> "$OUT/install.log" 2>&1
    # the server's lines as its user reads them: the unit's own journal
    # (WLOG_APPENDER=journald), journalctl --user -u freerdp-shadow
    journal() { as "journalctl --user -u freerdp-shadow -o cat --no-pager" 2> /dev/null; }
    for _ in $(seq 60); do journal | grep -q "Listening on" && break; sleep 1; done
    unit() { as "systemctl --user show freerdp-shadow.service -p $1 --value"; }
    SPID=$(unit MainPID)
    check "the unit runs the server" '[ "$(unit ActiveState)" = active ] && [ "${SPID:-0}" -gt 0 ]' "pid $SPID"
    check "it listens on 127.0.0.1:3388 only" '[ "$(listeners)" = "0100007F:0D3C" ]' "$(listeners | tr '\n' ' ')"
    check "it holds no UDP socket (no UDP server side)" '[ -d /proc/$SPID ] && [ -z "$(udp_sockets $SPID)" ]' \
        "$(udp_sockets "$SPID" | tr '\n' ' ')"
    check "default subsystem: Mutter" 'journal | grep -q "subsystem: Mutter"'
    as "WLOG_LEVEL=INFO $SERVER /subsystem" > "$OUT/subsystem-list.txt" 2>&1
    check "/subsystem lists Mutter first, picked" \
        'grep -E "(\*| ) [A-Za-z0-9]+: [0-9]+ monitor" "$OUT/subsystem-list.txt" | head -1 | grep -q "\* Mutter: [1-9]"' \
        "$(grep -ohE '[* ] [A-Za-z0-9]+: [0-9]+ monitor' "$OUT/subsystem-list.txt" | tr '\n' ',')"

    # AV1: the kit's client offers AV2 and AV1, and the server takes AV2 first: AV2 off
    connect av1 /gfx:AV2:off
    sleep 10
    check "av1: the client is logged in (PAM, the session's owner)" 'journal | grep -q "is activated"'
    check "input through libei (Mutter's ConnectToEIS)" 'journal | grep -q "input through libei"'
    # idle: a client, nothing on the screen moving
    IDLE=$(cpu "$SPID" 5)
    check "idle CPU of the server with one client < 20 %" '[ "$IDLE" -lt 20 ]' "$IDLE %"
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    sleep 20
    DISPLAY=:99 import -window root "$OUT/av1.png" 2> /dev/null
    n=$(frames av1 AV1)
    check "av1: the session holds" 'kill -0 $CPID'
    check "av1: at least 30 frames in AV1 with the screen changing" '[ "${n:-0}" -ge 30 ]' "$(codecs av1)"
    check "av1: the client shows more than one colour" \
        '[ "$(convert "$OUT/av1.png" -format "%k" info: 2> /dev/null)" -gt 1 ]'
    # keys: a terminal of its own, a click into it, a line typed
    as "pkill -x foot"
    as "nohup foot > /tmp/foot.log 2>&1 &"
    sleep 3
    WID=$(DISPLAY=:99 xdotool search --pid $CPID | tail -1)
    DISPLAY=:99 xdotool mousemove --window "$WID" 640 400 click 1
    sleep 1
    # and once more, as a user on GNOME 51 must: the session starts in the overview, and
    # gnome-shell 51.0 gives the key focus back to the hidden overview when it is left, so
    # the first window gets no keys until it is clicked again (GNOME/gnome-shell#9441, fix
    # MR !4486; not FreeRDP: freerdp-server-g3's repro, kit runs 42975835360 and PR #29)
    DISPLAY=:99 xdotool mousemove --window "$WID" 640 400 click 1
    sleep 1
    DISPLAY=:99 xdotool type --delay 80 'echo kit-typed-$((6*7)) > /tmp/typed.txt'
    DISPLAY=:99 xdotool key Return
    sleep 2
    check "keys reach GNOME (typed into foot)" 'grep -qx kit-typed-42 /tmp/typed.txt'
    as "pkill -x foot"
    kill $CPID 2> /dev/null; sleep 2

    # AV2: asked for by name (a client that names no codec prefers HEVC, then AV1, since
    # FreeRDP 20261128.5). libavm, AV2's reference encoder: a
    # few frames a second on a runner's cores, so fewer
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    connect av2 /gfx:AV2
    sleep 25
    n=$(frames av2 AV2)
    check "av2: the session holds" 'kill -0 $CPID'
    check "av2: at least 10 frames in AV2" '[ "${n:-0}" -ge 10 ]' "$(codecs av2)"
    kill $CPID 2> /dev/null; sleep 2
    as "pkill -x foot"

    # AV1 4:2:0, the clock changing
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    i420 journal
    # one monitor picked (rdp-kit-client: /multimon /monitors:<id>)
    multimon_one journal
    # /multimon and /span: both work, neither follows the server onto one screen
    modes_one_screen
    # a folder the client shares, at ~/RemoteDrives/share
    drive_share journal
    # a locked desktop: the login unlocks it
    unlock_login journal
    as "pkill -x foot"
    # a full-screen window closed: the client keeps GNOME's picture, not its last frame (A/B);
    # a still desktop, so GNOME's screenshot and the client's picture can be compared
    fullscreen_close journal

    # sound: what the session plays (the tone, 4 s) reaches the client in Opus, as it
    # plays. No sound card here: the sink is WirePlumber's Dummy Output, whose
    # monitor the server records, as it would a sound card's
    connect sound /gfx:AV2:off /sound:sys:fake
    sleep 10
    as "$(declare -f play_tone); TONE=$TONE play_tone" > "$OUT/pw-cat.log" 2>&1
    sleep 3
    kill $CPID 2> /dev/null; sleep 2
    check "clipboard: the session's clipboard channel opens (Monitor Ready reaches the client)" \
        'grep -q MonitorReady "$OUT/sound.wlog"'
    check "sound: the server records what the session's sink plays" \
        'journal | grep -q "sound: capturing what the default sink plays"'
    check "sound: the tone reaches the client in Opus, as it plays (4 s, 80 waves)" \
        'grep -q "Opening device with format WAVE_FORMAT_OPUS" "$OUT/sound.wlog" && [ "$(tone_waves sound)" -ge 60 ]' \
        "$(tone_waves sound) waves with sound"

    # sound that plays before anyone connects: the stream the first client makes must
    # join a sink already playing, not stay silent with its links in init
    as "$(declare -f play_tone); TONE=$TONE; for _ in 1 2 3 4; do play_tone; done" > "$OUT/pw-cat-first.log" 2>&1 &
    TPID=$!
    sleep 2
    connect sound-first /gfx:AV2:off /sound:sys:fake
    wait $TPID || true
    kill $CPID 2> /dev/null; sleep 2
    check "sound: a tone already playing reaches the first client" \
        '[ "$(tone_waves sound-first)" -ge 60 ]' "$(tone_waves sound-first) waves with sound"

    # another account: refused, the screen is tester's
    USER_=other PASS_=other-pw connect other
    ends 20; sleep 1
    check "another account is refused, and sees nothing" \
        "journal | grep -q \"login as 'other' refused\" && [ \"\$(frames other AV1)\$(frames other AV2)\" = 00 ]"
    check "another account: the client says the login was refused (exit 9 or 144, the sentence)" \
        'refused_said other' "exit $RC_"

    # the sharing stopped in GNOME (the indicator's Stop): the server ends with 0 and
    # Restart=on-failure leaves it stopped
    check "the server still runs before the stop" '[ "$(unit ActiveState)" = active ]'
    connect stop
    sleep 8
    as "gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell --method org.gnome.Shell.Eval \
        'global.backend.get_remote_access_controller().inhibit_remote_access()'" > "$OUT/eval.log" 2>&1
    # longer than RestartSec=5: a restart would show
    sleep 12
    kill $CPID 2> /dev/null
    STATE="$(unit ActiveState) $(unit Result) exit=$(unit ExecMainStatus) restarts=$(unit NRestarts)"
    check "stop: the server says why" 'journal | grep -q "stopped the sharing"'
    check "stop: the unit ended with 0 and stayed stopped" '[ "$STATE" = "inactive success exit=0 restarts=0" ]' "$STATE"
    as "gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell --method org.gnome.Shell.Eval \
        'global.backend.get_remote_access_controller().uninhibit_remote_access()'" >> "$OUT/eval.log" 2>&1

    # from WinPR's journald appender: its stream (_TRANSPORT=stdout; syslog's lines
    # say syslog), the identifier the unit gives it, and each line's own level
    # (INFO = priority 6, WARN = 4; the console appender's lines would all be 6)
    jlevel() { as "journalctl --user -t freerdp-shadow-cli _TRANSPORT=stdout -p $1..$1 -o cat --no-pager" 2> /dev/null; }
    check "journald appender: an INFO line at priority info, as freerdp-shadow-cli" 'jlevel info | grep -q "subsystem: Mutter"'
    check "journald appender: a WARN line at priority warning" 'jlevel warning | grep -q "stopped the sharing"'

    # the session manager (a root system unit on 127.0.0.1:3388, the user unit's port too:
    # the README says install one or the other, so the user unit goes first), installed
    # as the archive's README says: a connection that names tester goes to tester's
    # GNOME, through a shadow server it starts in tester's user manager
    as "systemctl --user disable --now freerdp-shadow.service" >> "$OUT/install.log" 2>&1
    { rm -rf /opt/freerdp-host && tar -xJf /host.tar.xz -C /opt && mv /opt/freerdp-host-*-linux-* /opt/freerdp-host \
        && chown -R root:root /opt/freerdp-host \
        && cp /opt/freerdp-host/freerdp-shadow-sesman.service /etc/systemd/system/ \
        && systemctl daemon-reload && systemctl enable --now freerdp-shadow-sesman.service; } >> "$OUT/install.log" 2>&1
    sesman() { journalctl -u freerdp-shadow-sesman -o cat --no-pager 2> /dev/null; }
    sesman_shadow() { as "journalctl --user -u freerdp-sesman-shadow -o cat --no-pager" 2> /dev/null; }
    for _ in $(seq 30); do sesman | grep -q "listening on" && break; sleep 1; done
    check "sesman: the system unit runs, on 127.0.0.1:3388 only (0D3C)" \
        '[ "$(systemctl show freerdp-shadow-sesman -p ActiveState --value)" = active ] && [ "$(listeners)" = "0100007F:0D3C" ]' \
        "$(listeners | tr '\n' ' ')"
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    # the first connection waits for the shadow server to start
    connect sesman /gfx:AV2:off
    sleep 25
    n=$(frames sesman AV1)
    check "sesman: tester is handed to the shadow server of tester's GNOME" \
        'sesman | grep -q "tester -> the shadow server of their GNOME session"'
    check "sesman: the client is logged in (PAM, the session's owner)" 'sesman_shadow | grep -q "is activated"'
    check "sesman: at least 20 frames in AV1 with the screen changing" '[ "${n:-0}" -ge 20 ]' "$(codecs sesman)"
    check "sesman: the session's clipboard channel opens (Monitor Ready reaches the client)" \
        'grep -q MonitorReady "$OUT/sesman.wlog"'
    kill $CPID 2> /dev/null; sleep 2
    as "pkill -x foot"
    # a wrong password: the client is told why and ends, it does not reconnect with it
    PASS_=wrong-pw connect sesman-badpw /gfx:AV2:off /auto-reconnect
    for _ in $(seq 40); do kill -0 $CPID 2> /dev/null || break; sleep 1; done
    check "sesman: a wrong password ends the client within 40 s, no reconnecting" \
        '! kill -0 $CPID 2> /dev/null && sesman_shadow | grep -q "client authentication failure"' \
        "$(grep -c -i 'reconnect' "$OUT/sesman-badpw.wlog" 2> /dev/null) lines on reconnecting"
    ends 1; sleep 2
    check "sesman: a wrong password: the client says the login was refused (exit 9 or 144, the sentence)" \
        'refused_said sesman-badpw' "exit $RC_"
    # an update, as a package makes one: a new file renamed over the running server.
    # The next connection gets a new server, in the same GNOME
    shadow_pid() { as "systemctl --user show -p MainPID --value freerdp-sesman-shadow.service" 2> /dev/null; }
    shell_pid() { pgrep -u tester -o -x gnome-shell; }
    connect sesman-before /gfx:AV2:off
    sleep 8
    kill $CPID 2> /dev/null; sleep 2
    OLD_SHADOW=$(shadow_pid)
    OLD_SHELL=$(shell_pid)
    cp -p /opt/freerdp-host/bin/freerdp-shadow-cli /opt/freerdp-host/bin/freerdp-shadow-cli.new
    mv -f /opt/freerdp-host/bin/freerdp-shadow-cli.new /opt/freerdp-host/bin/freerdp-shadow-cli
    connect sesman-update /gfx:AV2:off
    sleep 12
    NEW_SHADOW=$(shadow_pid)
    check "sesman: after an update the next connection gets a new server, in the same GNOME" \
        '[ "$OLD_SHADOW" -gt 0 ] && [ "${NEW_SHADOW:-0}" -gt 0 ] && [ "$NEW_SHADOW" != "$OLD_SHADOW" ] && [ "$(shell_pid)" = "$OLD_SHELL" ] && kill -0 $CPID' \
        "server $OLD_SHADOW -> $NEW_SHADOW, shell $OLD_SHELL -> $(shell_pid)"
    kill $CPID 2> /dev/null; sleep 2
    # other has an account but no GNOME session: refused before any login
    USER_=other PASS_=other-pw connect sesman-other
    ends 20; sleep 1
    record "sesman: no GNOME session: the client's exit $RC_, the refused-login sentence $(grep -c -F 'The server refused the login.' "$OUT/sesman-other.wlog" 2> /dev/null) time(s) (sesman refuses before any login: not ERRINFO 0x9)"
    check "sesman: a user with no GNOME session is refused, and sees nothing" \
        'sesman | grep -q "other has no GNOME session: refused" && [ "$(frames sesman-other AV1)$(frames sesman-other AV2)" = 00 ]'

    # headless: other, now in the unit's group freerdp-headless, gets a GNOME of
    # its own. tester's GNOME stops first: a rootless podman counts every
    # container's inotify instances against one host user (128), too few for two
    groupadd -f freerdp-headless && usermod -aG freerdp-headless other
    as "systemctl --user stop freerdp-sesman-shadow.service gnome-shell-test.service" >> "$OUT/units.log" 2>&1
    OTHER_UID=$(id -u other)
    other_shadow() { journalctl _UID="$OTHER_UID" _SYSTEMD_USER_UNIT=freerdp-sesman-shadow.service -o cat --no-pager 2> /dev/null; }
    as_other() { su other -s /bin/bash -c "export XDG_RUNTIME_DIR=/run/user/$OTHER_UID \
        DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$OTHER_UID/bus WAYLAND_DISPLAY=wayland-0; cd; $*"; }
    # the image has no gnome-software: an entry of its name that leaves a mark stands in
    # for it, and a second one proves that autostart ran at all
    autostart() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=sh -c "touch /tmp/%s"\n' "$1" "$2" > "/etc/xdg/autostart/$1.desktop"; }
    autostart org.gnome.Software software-ran
    autostart other-system other-system-ran
    # GNOME's session target wants gnome-software.service: the same stand-in by that path
    printf '[Service]\nType=oneshot\nExecStart=/usr/bin/touch /tmp/software-unit-ran\n' > /usr/lib/systemd/user/gnome-software.service
    USER_=other PASS_=other-pw connect sesman-headless /gfx:AV2:off /sound:sys:fake /dynamic-resolution
    # a whole GNOME session takes longer to start than the shell alone
    for _ in $(seq 150); do other_shadow | grep -q "is activated" && break; sleep 1; done
    # the same clock window, in other's GNOME: it opens on the virtual monitor, the
    # only one there, so the frames count what changes, not only the first picture
    as_other "nohup foot sh -c '$CLOCK' > /tmp/foot-clock-other.log 2>&1 &"
    sleep 25
    check "sesman headless: a whole GNOME session, with its settings daemons" \
        '[ "$(pgrep -u other -c "^gsd-")" -ge 5 ]' \
        "$(pgrep -u other -c '^gsd-') gsd-* running"
    for _ in $(seq 30); do [ -e /tmp/other-system-ran ] && break; sleep 1; done
    sleep 5
    check "sesman headless: GNOME Software stays out of the autostart, the other entries run" \
        '[ -e /tmp/other-system-ran ] && [ ! -e /tmp/software-ran ]' "$(ls /tmp/*-ran 2> /dev/null | tr '\n' ' ')"
    check "sesman headless: gnome-software.service is masked, so the session target does not start it" \
        '[ "$(as_other "systemctl --user show -p LoadState --value gnome-software.service")" = masked ] && [ ! -e /tmp/software-unit-ran ]' \
        "$(as_other "systemctl --user show -p LoadState --value gnome-software.service" 2>&1) $(ls /tmp/software-unit-ran 2> /dev/null)"
    check "sesman headless: other (in freerdp-headless) gets a headless GNOME" \
        'sesman | grep -q "other has no GNOME session: starting a headless one" && sesman | grep -q "headless GNOME of other is up"'
    check "sesman headless: logged in, on the shadow server's own virtual monitor" \
        'other_shadow | grep -q "is activated" && other_shadow | grep -q "sharing a virtual monitor of its own"'
    check "sesman headless: at least 20 frames in AV1 with the screen changing" \
        '[ "$(frames sesman-headless AV1)" -ge 20 ]' "$(codecs sesman-headless)"
    # sound in the headless GNOME too: the session manager starts other's PipeWire
    as_other "$(declare -f play_tone); TONE=$TONE play_tone" > "$OUT/pw-cat-other.log" 2>&1
    sleep 3
    check "sesman headless: the tone played there reaches the client in Opus" \
        'grep -q "Opening device with format WAVE_FORMAT_OPUS" "$OUT/sesman-headless.wlog" && [ "$(tone_waves sesman-headless)" -ge 60 ]' \
        "$(tone_waves sesman-headless) waves with sound"
    # the client resizes its window: the session's virtual monitor follows, on the same
    # connection, and the encoder goes on at the new size
    n=$(frames sesman-headless AV1)
    WID=$(DISPLAY=:99 xdotool search --pid $CPID | tail -1)
    DISPLAY=:99 xdotool windowsize "$WID" 1100 700
    for _ in $(seq 15); do other_shadow | grep -q "stream: 1100x700" && break; sleep 1; done
    sleep 8
    check "sesman headless: a client's window resize reaches the session, same connection, frames go on" \
        'other_shadow | grep -q "stream: 1100x700" && kill -0 $CPID && [ "$(frames sesman-headless AV1)" -gt "$n" ]' \
        "$n -> $(frames sesman-headless AV1) AV1 frames"
    kill $CPID 2> /dev/null; sleep 3
    # several screens, and (recorded) removed and plugged while connected, a client's scale
    monitors_sway other_shadow
    # a still desktop for the next two: the clock window goes
    pkill -u other -x foot
    # #459 in its own conditions (RecordVirtual, 2560x1440): a full-screen window closed, A/B
    mkdir -p /etc/systemd/system/freerdp-shadow-sesman.service.d
    fullscreen_close_headless
    # backlog item 1: 10 minutes of video, sound, typing and scrolling, measured
    soak 600
    check "sesman headless: the GNOME keeps running after the client leaves" \
        'systemctl is-active --quiet freerdp-sesman-gnome-other.service'
    sesman > "$OUT/sesman.log"
    sesman_shadow > "$OUT/sesman-shadow.log"
    other_shadow > "$OUT/sesman-shadow-other.log"
    journalctl -u freerdp-sesman-gnome-other -o cat --no-pager > "$OUT/sesman-gnome-other.log" 2>&1

    journal > "$OUT/server.log"
    echo "INFO  the server's lines in the unit's journal (journalctl --user -u): $(wc -l < "$OUT/server.log"), by identifier (-t freerdp-shadow-cli): $(journalctl -t freerdp-shadow-cli -o cat --no-pager 2> /dev/null | wc -l)"
    journalctl --user-unit=gnome-shell-test.service -o cat --no-pager > "$OUT/gnome-shell.log" 2>&1
    journalctl -b --no-pager > "$OUT/journal.log" 2>&1
else
    # Xfce on its own X server, with its own session bus
    mkdir -p /tmp/runtime-tester && chown tester /tmp/runtime-tester && chmod 700 /tmp/runtime-tester
    Xvfb :1 -noreset -screen 0 1280x800x24 > "$OUT/xvfb-desktop.log" 2>&1 &
    sleep 2
    as "nohup dbus-run-session -- xfce4-session > /tmp/xfce.log 2>&1 &"
    sleep 8
    check "Xfce runs" 'pgrep -u tester -x xfwm4 > /dev/null'
    install_host
    # the unit's arguments, as systemd would start it (%h is the home), then
    # /subsystem:x11; its log to a file, there is no journal here
    ARGS=$(sed -n 's/^ExecStart=//p' "$T_HOME/.config/systemd/user/freerdp-shadow.service" | sed "s|%h|$T_HOME|g")
    as "WLOG_LEVEL=INFO $SERVER /subsystem" > "$OUT/subsystem-list.txt" 2>&1
    check "/subsystem picks X11 outside GNOME" \
        'grep -q "\* X11: [1-9]" "$OUT/subsystem-list.txt" && grep -q "  Mutter: 0" "$OUT/subsystem-list.txt"' \
        "$(grep -ohE '[* ] [A-Za-z0-9]+: [0-9]+ monitor' "$OUT/subsystem-list.txt" | tr '\n' ',')"
    as "WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=server.log WLOG_FILTER=com.freerdp.codec.av1:DEBUG nohup $ARGS /subsystem:x11 > $OUT/server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/server.log" 2> /dev/null && break; sleep 1; done
    SPID=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address" | head -1)
    check "it listens on 127.0.0.1:3388 only" '[ "$(listeners)" = "0100007F:0D3C" ]' "$(listeners | tr '\n' ' ')"
    check "it holds no UDP socket (no UDP server side)" '[ -d /proc/$SPID ] && [ -z "$(udp_sockets $SPID)" ]' \
        "$(udp_sockets "$SPID" | tr '\n' ' ')"
    check "/subsystem:x11: subsystem X11" 'grep -q "subsystem: X11" "$OUT/server.log"'
    as "nohup xterm -geometry 60x20+100+100 -e sh -c '$CLOCK' > /tmp/xterm.log 2>&1 &"
    connect av1 /gfx:AV2:off
    sleep 20
    DISPLAY=:99 import -window root "$OUT/av1.png" 2> /dev/null
    n=$(frames av1 AV1)
    check "av1: the client is logged in (PAM, the session's owner)" 'grep -q "is activated" "$OUT/server.log"'
    check "av1: the session holds" 'kill -0 $CPID'
    check "av1: at least 30 frames in AV1 with the screen changing" '[ "${n:-0}" -ge 30 ]' "$(codecs av1)"
    check "av1: the client shows more than one colour" \
        '[ "$(convert "$OUT/av1.png" -format "%k" info: 2> /dev/null)" -gt 1 ]'
    echo "INFO  the server's CPU with one client and a changing xterm: $(cpu "$SPID" 5) %"
    kill $CPID 2> /dev/null; sleep 2
    # UDP asked for (/multitransport:udp) from a server without UDP: the session stays on TCP,
    # no crash, no hang (the light check of UDP phase 1; real UDP needs Windows' own server)
    connect udp /gfx:AV2:off /multitransport:udp
    sleep 15
    n=$(frames udp AV1)
    check "udp: /multitransport:udp to a server without UDP, the session holds on TCP" 'kill -0 $CPID'
    check "udp: at least 20 frames in AV1" '[ "${n:-0}" -ge 20 ]' "$(codecs udp)"
    kill $CPID 2> /dev/null; sleep 2
    check "udp: the server still runs" 'kill -0 $SPID'
    # AV1 4:2:0, the xterm's clock changing
    i420 "cat $OUT/server.log"
    multimon_one "cat $OUT/server.log"
    modes_one_screen
    drive_share "cat $OUT/server.log"
    # (the X11 subsystem checks the login after the activation: what counts is
    # the refusal, and that no frame reached the client)
    before=$(wc -l < "$OUT/server.log")
    USER_=other PASS_=other-pw connect other
    ends 20; sleep 1
    check "another account is refused, and sees nothing" \
        'tail -n +$((before + 1)) "$OUT/server.log" | grep -q "client authentication failure" && [ "$(frames other AV1)" = 0 ]'
    check "another account: the client says the login was refused (exit 9 or 144, the sentence)" \
        'refused_said other' "exit $RC_"
    cp /tmp/xfce.log "$OUT/" 2> /dev/null
fi

chmod -R a+rX "$OUT"
echo "passed $pass, failed $fail"
[ $fail = 0 ]
