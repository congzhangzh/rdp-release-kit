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
# soak <seconds>: a daily load in a sesman session (backlog item 1's done-means: 10 min of video,
# typing and scrolling: no crackle, no ghost that lasts), measured on the headless GNOME: a window
# animating (the video), the tone over and over (its sound), a terminal scrolling, keys typed.
# g8's soak (kit-soak-g7), with the load made visible: on x86_64 its 960x540 video went under the
# terminal opened after it, GNOME had nothing to paint 9 frames in 10, and the soak measured 6 fps
# of its own content (trace run 46585791086). Now the terminal comes first and a 640x360 video
# last, beside it (GNOME places a new window where it fits), and the client's picture is kept at
# 30 s and at the end. Recorded: the server's gfx periods, the client's frames and longest gaps,
# the sound's waves and delay. The only check: the session holds.
soak() {
    local secs=${1:-600} start end wid before frames waves gaps shot30=0 _
    printf '[Service]\nEnvironment=FREERDP_SHADOW_GFX_STATS_PERIOD=5 FREERDP_SHADOW_SOUND_DELAY_LOG=10\n' \
        > /etc/systemd/system/freerdp-shadow-sesman.service.d/soak.conf
    systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
    for _ in $(seq 30); do [ -n "$(listeners)" ] && break; sleep 1; done
    before=$(other_shadow | wc -l)
    USER_=other PASS_=other-pw connect soak /gfx:AV2:off /sound:sys:fake /dynamic-resolution
    for _ in $(seq 60); do other_shadow | tail -n +"$((before + 1))" | grep -q "is activated" && break; sleep 1; done
    sleep 5
    as_other "nohup foot sh -c '$CLOCK' > /tmp/foot-soak.log 2>&1 &"
    sleep 3
    as_other "systemd-run --user --unit=soak-video --setenv=GSK_RENDERER=cairo python3 /t/fullscreen-anim.py 640 360 window" >> "$OUT/units.log" 2>&1
    as_other "systemd-run --user --unit=soak-sound bash -c '$(declare -f play_tone); TONE=$TONE; while :; do play_tone; done'" >> "$OUT/units.log" 2>&1
    sleep 3
    wid=$(DISPLAY=:99 xdotool search --pid $CPID 2> /dev/null | tail -1)
    start=$SECONDS
    end=$((start + secs))
    while [ $SECONDS -lt $end ] && kill -0 $CPID 2> /dev/null; do
        if [ "$shot30" = 0 ] && [ $((SECONDS - start)) -ge 30 ]; then
            DISPLAY=:99 import -window "${wid:-root}" "$OUT/soak-30s.png" 2> /dev/null
            shot30=1
        fi
        DISPLAY=:99 xdotool mousemove --window "$wid" 900 500 2> /dev/null
        DISPLAY=:99 xdotool type --delay 60 "echo soak $((SECONDS - start)) s" 2> /dev/null
        DISPLAY=:99 xdotool key Return 2> /dev/null
        DISPLAY=:99 xdotool click --repeat 15 --delay 40 4 2> /dev/null
        DISPLAY=:99 xdotool click --repeat 15 --delay 40 5 2> /dev/null
        sleep 4
    done
    DISPLAY=:99 import -window "${wid:-root}" "$OUT/soak-end.png" 2> /dev/null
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
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
}

listeners() { awk -v port=":${1:-0D3C}\$" '$4 == "0A" && $2 ~ port { print $2 }' /proc/net/tcp /proc/net/tcp6; }
# udp_sockets <pid>: the UDP sockets that process holds (local address:port, hex), from its
# descriptors' socket inodes and /proc/net/udp{,6}: the host has UDP built in, but its unit
# offers none until `rdp-kit-server install --udp` adds /multitransport, so none before that.
# The descriptors are read as the process's own user: root here lacks CAP_SYS_PTRACE (podman's
# default set), and another user's /proc/<pid>/fd needs it, so root saw nothing at all (kit
# round 46475755686: every "no UDP socket" check had passed on that). "unreadable" when they
# still can't be read, so that no check passes on an empty answer
udp_sockets() {
    local i owner fds
    owner=$(stat -c %U "/proc/$1" 2> /dev/null) || { echo "no process $1"; return 0; }
    if [ "$owner" = root ]; then
        fds=$(ls -l "/proc/$1/fd" 2>&1)
    else
        fds=$(su -s /bin/sh "$owner" -c "ls -l /proc/$1/fd" 2>&1)
    fi
    case $fds in total*) ;; *) echo "unreadable"; return 0 ;; esac
    for i in $(sed -n 's/.*socket:\[\([0-9]*\)\]$/\1/p' <<< "$fds"); do
        awk -v i="$i" '$10 == i { print $2 }' /proc/net/udp /proc/net/udp6
    done
}
# udp_session <command printing the server's log>: RDP's UDP (MS-RDPEMT's reliable tunnel, UDP
# phase 2) against the server $SPID, started with /multitransport as `rdp-kit-server install
# --udp` writes it. Something on the screen must change meanwhile. Three clients in turn:
# - one that keeps to TCP (/multitransport:tcp-only, what the kit's client does unless its box
#   is ticked): it announces no Soft-Sync, which the server's tunnel needs (the flags are
#   merged, gcc.c), so no tunnel is offered and no UDP socket opened; the session holds on TCP;
# - one that asks for UDP: the tunnel comes up on the TCP connection's own address and port,
#   Soft-Sync moves the dynamic channels (the picture) onto it, and frames keep coming;
# - the same, with UDP to and from the port dropped in the middle (tc on lo: NET_ADMIN in the
#   container): Soft-Sync has no way back to TCP, so the connection ends, and the client
#   (+auto-reconnect) comes back by itself on TCP; the desktop goes on.
udp_session() {
    local log=$1 before n n1 n2 since_drop acts tcp_only
    since() { eval "$log" | tail -n +$((before + 1)); }
    before=$(eval "$log" | wc -l)
    connect udp-tcp-only /gfx:AV2:off /multitransport:tcp-only
    sleep 15
    n=$(frames udp-tcp-only AV1)
    check "udp offered, a client that keeps to TCP: no tunnel, no UDP socket, the session holds" \
        'kill -0 $CPID && ! since | grep -q -E "proposing a reliable UDP tunnel|Soft-Sync Request" && [ -z "$(udp_sockets $SPID)" ]' \
        "$(udp_sockets "$SPID" | tr '\n' ' ')"
    check "udp offered, a client that keeps to TCP: at least 20 frames in AV1" '[ "${n:-0}" -ge 20 ]' \
        "$(codecs udp-tcp-only)"
    kill $CPID 2> /dev/null; sleep 2

    before=$(eval "$log" | wc -l)
    connect udp-on /gfx:AV2:off /multitransport:udp +auto-reconnect
    sleep 15
    n1=$(frames udp-on AV1)
    sleep 10
    n2=$(frames udp-on AV1)
    check "udp: the server proposes a reliable UDP tunnel and the client accepts it" \
        'since | grep -q "proposing a reliable UDP tunnel" && since | grep -q "client accepted the reliable UDP tunnel"'
    check "udp: Soft-Sync moves the dynamic channels onto the tunnel, the client writes on it" \
        'since | grep -q -E "Soft-Sync Request: [1-9][0-9]* dynamic channel" &&
            since | grep -q "Soft-Sync Response: the client writes on the reliable UDP tunnel"' \
        "$(since | grep -o -E 'Soft-Sync Request: [0-9]+' | tail -1)"
    check "udp: the server's UDP socket is on the connection's own address (127.0.0.1:3388)" \
        'udp_sockets $SPID | grep -q -x "0100007F:0D3C"' "$(udp_sockets "$SPID" | tr '\n' ' ')"
    check "udp: the session holds" 'kill -0 $CPID'
    check "udp: at least 20 frames in AV1, and more than 5 in the last 10 s (the picture on UDP)" \
        '[ "${n1:-0}" -ge 20 ] && [ $((n2 - n1)) -gt 5 ]' "$n1 then $n2; $(codecs udp-on)"

    # UDP to and from the port dropped, TCP untouched
    before=$(eval "$log" | wc -l)
    acts=$(grep -c "is activated" <<< "$(eval "$log")")
    if tc qdisc add dev lo root handle 1: prio 2> "$OUT/tc.log" &&
        tc filter add dev lo parent 1: protocol ip prio 1 u32 match ip protocol 17 0xff \
            match ip dport 3388 0xffff action drop 2>> "$OUT/tc.log" &&
        tc filter add dev lo parent 1: protocol ip prio 2 u32 match ip protocol 17 0xff \
            match ip sport 3388 0xffff action drop 2>> "$OUT/tc.log"; then
        since_drop=1
    else
        since_drop=0
    fi
    check "udp lost: UDP on port 3388 dropped (tc on lo)" '[ "$since_drop" = 1 ]' "$(tr '\n' ' ' < "$OUT/tc.log")"
    sleep 45
    n1=$(frames udp-on AV1)
    sleep 10
    n2=$(frames udp-on AV1)
    check "udp lost: the connection the tunnel carried ends" \
        'since | grep -q "UDP tunnel carrying channels failed" || grep -q "the UDP tunnel broke down" "$OUT/udp-on.wlog"'
    check "udp lost: the client came back by itself (a second login), and holds" \
        'kill -0 $CPID && [ "$(grep -c "is activated" <<< "$(eval "$log")")" -gt "$acts" ]'
    check "udp lost: frames keep coming after the reconnect (more than 5 in 10 s)" '[ $((n2 - n1)) -gt 5 ]' \
        "$n1 then $n2"
    record "udp lost: ended by $(udp_ended_by "$log" "$OUT/udp-on.wlog")"
    tc qdisc del dev lo root 2> /dev/null
    kill $CPID 2> /dev/null; sleep 2
    check "udp: the server still runs" 'kill -0 $SPID'
}
# udp_loss <command printing the server's log>: the picture on a lossy link. Port 3388 (TCP and
# UDP, both ways) on lo loses 2 % and waits 20 ms each way (tc netem, NET_ADMIN), a clock
# changes the screen, and the server's periods line (/gfx-stats-period:5) tells each frame's
# send-to-acknowledgement delay. Over UDP the frames wait in front of the tunnel when its queue
# holds more than a round trip (FreeRDP's T2a-1), so the worst delay of a period stays bounded:
# a check. The same over TCP is a record beside it, not a race.
udp_loss() {
    local log=$1 before line max way
    since() { eval "$log" | tail -n +$((before + 1)); }
    if ! { tc qdisc add dev lo root handle 1: prio &&
        tc qdisc add dev lo parent 1:3 handle 30: netem loss 2% delay 20ms &&
        tc filter add dev lo parent 1: protocol ip prio 1 u32 match ip dport 3388 0xffff flowid 1:3 &&
        tc filter add dev lo parent 1: protocol ip prio 2 u32 match ip sport 3388 0xffff flowid 1:3; } \
        2> "$OUT/tc-loss.log"; then
        check "loss: 2 % loss and 20 ms on port 3388 (tc netem on lo)" false "$(tr '\n' ' ' < "$OUT/tc-loss.log")"
        tc qdisc del dev lo root 2> /dev/null
        return
    fi
    for way in udp tcp-only; do
        before=$(eval "$log" | wc -l)
        connect "loss-$way" /gfx:AV2:off "/multitransport:$way"
        sleep 32
        # the last whole period's line
        line=$(since | grep -o "gfx [0-9.]* s: captured .*" | tail -1)
        max=$(sed -n 's/.*ack delay avg [0-9]* ms max \([0-9]*\) ms.*/\1/p' <<< "$line")
        record "loss $way: ${line:-no periods line}"
        if [ "$way" = udp ]; then
            check "loss udp: the session is on the tunnel (Soft-Sync), and holds" \
                'kill -0 $CPID && since | grep -q "Soft-Sync Response: the client writes on the reliable UDP tunnel"'
            check "loss udp: frames go on, the worst acknowledgement of the last period within 1500 ms" \
                '[ -n "$max" ] && [ "$max" -le 1500 ] && [ "$(frames loss-udp AV1)" -ge 20 ]' \
                "max ${max:-?} ms, $(frames loss-udp AV1) frames"
        fi
        kill $CPID 2> /dev/null; sleep 2
    done
    tc qdisc del dev lo root 2> /dev/null
    check "loss: the server still runs" 'kill -0 $SPID'
}
# quic_compare (mode quic): FreeRDP's RDP over QUIC (UDP 3387) against TCP (3390), one shadow
# server offering both (the unit's arguments, /quic:3387), the kit's client built with QUIC=1, on an
# Xvfb of its own. Under 0, 1 and 3 % loss with 20 ms delay (tc netem on lo, both ports, both ways,
# made new for each session so its drop count is that session's), a TCP and a QUIC session each:
# - 20 s of a full-screen animation (fullscreen-anim.py, 1280x800, a video's load): the client's AV1
#   frames/s, kbit/s from the loopback's bytes (UDP and TCP alike), the server's worst frame
#   acknowledgement (its gfx periods' "ack delay max") and its "frozen moments": the frames whose
#   acknowledgement took over 150 ms (shadow.frames' "frame N acknowledged after M ms", FreeRDP
#   d990478f2);
# - then 60 keys into a still xterm, so the client's next frame after the server took a key is its
#   echo (keywait.py: key -> screen P50/P95);
# - netem's dropped and sent packets for the session (tc -s).
# One RECORD per session, with its log names, also in out/quic-compare.txt; the QUIC sessions must
# say "QUIC connection" (no TCP fallback).
# QUIC_CC (linux-host.sh: cubic or bbr) is both transports' congestion control: TCP's is this
# namespace's sysctl (checked here), QUIC's the server's /quic-cc (the picture's sender; FreeRDP
# feature-quic-cc) and the client's FREERDP_QUIC_CC (its own sending only); each RECORD names it.
# Every QUIC session checks that both ends name it: the server "congestion control BBRv3 (/quic-cc)",
# the client "BBRv3 here (FREERDP_QUIC_CC), the server sends with BBRv3 (its choice)". One more QUIC
# session checks the client's own level: /quic-cc:<the other one> must be what the server sends with
# ("the client named it" / "as asked").
# Then a fairness cell at 1 % loss behind a shared 20 Mbit/s (netem rate): each way's session with a
# competing CUBIC bulk download (bulk.py) through the same link: the session's frames/s and worst ack,
# the download's received rate (what a BBR session leaves a CUBIC neighbour).
# The loopback first gets a real path's packet size: MTU 1500 and no large segments (gso_max_size
# 1500, one segment), so TCP crosses netem in packets like QUIC's ~1.4 KB datagrams, not in up to
# 64 KiB GSO segments (table v2, run 46733287682: TCP 3-4x fewer, bigger packets, the same % not the
# same loss). This is the container's own network namespace (linux-host.sh: podman gives it one),
# never the runner's.
# quic_cc_named <session> <server log line before it> <server's words> <client's words> [<server
# log>]: both ends of a QUIC session named its congestion control (FreeRDP feature-quic-cc: "QUIC
# connection: congestion control <server's words>" on the server, "congestion control <client's
# words>" on the client)
quic_cc_named() {
    local name=$1 before=$2 sw=$3 cw=$4 slog=${5:-quic-server.log}
    check "$name: the server names its congestion control: $sw" \
        'tail -n +$((before + 1)) "$OUT/$slog" | grep -qF "QUIC connection: congestion control $sw"' \
        "$(tail -n +$((before + 1)) "$OUT/$slog" | grep -o 'QUIC connection: congestion control.*' | head -1)"
    check "$name: the client names both ends: $cw" 'grep -qF "congestion control $cw" "$OUT/$name.wlog"' \
        "$(grep -o 'congestion control [A-Za-z]* here.*' "$OUT/$name.wlog" | head -1)"
}
quic_compare() {
    local loss way name qx qargs before kb0 kb1 f0 f1 kbps fps keys qpid ok ack drops t0 t1 frozen cc tcpcc bulk bpid
    cc=${QUIC_CC:-cubic}
    export FREERDP_QUIC_CC=$cc
    tcpcc=$(cat /proc/sys/net/ipv4/tcp_congestion_control)
    local ccname othercc othername
    # ngtcp2 1.24.0 and later name its BBR BBRv3 (FreeRDP 0098bbb4b)
    case $cc in bbr) ccname=BBRv3 othercc=cubic othername=CUBIC ;; *) ccname=CUBIC othercc=bbr othername=BBRv3 ;; esac
    check "quic: both transports on $cc (TCP: this namespace's sysctl; QUIC: the server's /quic-cc)" \
        '[ "$tcpcc" = "$cc" ]' "net.ipv4.tcp_congestion_control = $tcpcc; available: $(cat /proc/sys/net/ipv4/tcp_available_congestion_control)"
    echo "RECORD  quic-compare cc $cc: TCP $tcpcc (sysctl), QUIC $cc (the server's /quic-cc)" | tee -a "$OUT/quic-compare.txt"
    ip link set dev lo mtu 1500 2> "$OUT/lo-link.log"
    ip link set dev lo gso_max_size 1500 gso_max_segs 1 2>> "$OUT/lo-link.log"
    ip -d link show dev lo > "$OUT/lo-link.txt" 2>&1
    check "quic: the loopback has a real path's packet size (MTU 1500, GSO 1500 bytes, 1 segment)" \
        'grep -q " mtu 1500 " "$OUT/lo-link.txt" && grep -q "gso_max_size 1500 gso_max_segs 1 " "$OUT/lo-link.txt"' \
        "$(grep -o 'mtu [0-9]*\|gso_max_size [0-9]*\|gso_max_segs [0-9]*' "$OUT/lo-link.txt" | head -3 | tr '\n' ' ') $(tr '\n' ' ' < "$OUT/lo-link.log")"
    Xvfb :96 -noreset -screen 0 1280x800x24 > "$OUT/xvfb-quic.log" 2>&1 &
    qx=$!
    sleep 2
    # the typing target over the whole screen; no window manager: the keys go where the pointer is
    as "DISPLAY=:96 nohup xterm -geometry 200x60+0+0 > /dev/null 2>&1 &"
    qargs=${ARGS/\/port:3388/\/port:3390}
    # QUIC_FAIR=transfer: the server also offers RDP's UDP (MS-RDPEMT), for the transfer cells
    local mt=""
    case ${QUIC_FAIR:-} in transfer | transfer-loss) mt=/multitransport ;; esac
    as "WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=quic-server.log \
        WLOG_FILTER=com.freerdp.server.shadow.input:DEBUG,com.freerdp.server.shadow.frames:DEBUG \
        DISPLAY=:96 nohup $qargs /quic:3387 /quic-cc:$cc $mt /gfx-stats-period:5 /subsystem:x11 > $OUT/quic-server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "listening for RDP over QUIC" "$OUT/quic-server.log" 2> /dev/null && break; sleep 1; done
    qpid=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address:127.0.0.1 /port:3390" | head -1)
    check "quic: one server offers TCP 3390 and RDP over QUIC on UDP 3387" \
        'grep -q "listening for RDP over QUIC on UDP 127.0.0.1:3387" "$OUT/quic-server.log"' \
        "$(grep -m1 -o 'listening for RDP over QUIC.*' "$OUT/quic-server.log" 2> /dev/null)"
    # QUIC_FAIR=full or shallow: only a worst-case fairness cell below (the loss rows are table v4's)
    local losses="0 1 3"
    case ${QUIC_FAIR:-} in full | shallow | transfer | transfer-loss) losses="" ;; esac
    for loss in $losses; do
        for way in tcp quic; do
            name=q$loss-$way
            tc qdisc del dev lo root 2> /dev/null
            if ! { tc qdisc add dev lo root handle 1: prio &&
                tc qdisc add dev lo parent 1:3 handle 30: netem loss "$loss%" delay 20ms &&
                tc filter add dev lo parent 1: protocol ip prio 1 u32 match ip dport 3390 0xffff flowid 1:3 &&
                tc filter add dev lo parent 1: protocol ip prio 2 u32 match ip sport 3390 0xffff flowid 1:3 &&
                tc filter add dev lo parent 1: protocol ip prio 3 u32 match ip dport 3387 0xffff flowid 1:3 &&
                tc filter add dev lo parent 1: protocol ip prio 4 u32 match ip sport 3387 0xffff flowid 1:3; } \
                2> "$OUT/tc-$name.log"; then
                check "$name: $loss % loss and 20 ms on TCP 3390 and UDP 3387 (tc netem on lo)" false \
                    "$(tr '\n' ' ' < "$OUT/tc-$name.log")"
                continue
            fi
            before=$(wc -l < "$OUT/quic-server.log")
            if [ $way = quic ]; then
                PORT_=3390 connect "$name" /gfx:AV2:off /multitransport:tcp-only /quic:3387
            else
                PORT_=3390 connect "$name" /gfx:AV2:off /multitransport:tcp-only
            fi
            for _ in $(seq 40); do tail -n +$((before + 1)) "$OUT/quic-server.log" | grep -q "is activated" && break; sleep 1; done
            if [ $way = quic ]; then
                check "$name: the client is on QUIC (no TCP fallback)" \
                    'grep -q "QUIC connection to 127.0.0.1:3387" "$OUT/$name.wlog"'
                quic_cc_named "$name" "$before" "$ccname (/quic-cc)" "$ccname here (FREERDP_QUIC_CC), the server sends with $ccname (its choice)"
            fi
            # 20 s of a video's load: the animation over the whole screen
            as "DISPLAY=:96 GDK_BACKEND=x11 GSK_RENDERER=cairo nohup dbus-run-session -- \
                python3 /t/fullscreen-anim.py 1280 800 window > $OUT/$name-anim.log 2>&1 &"
            sleep 5
            t0=$(wc -l < "$OUT/quic-server.log")
            kb0=$(cat /sys/class/net/lo/statistics/tx_bytes)
            f0=$(frames "$name" AV1)
            sleep 20
            kb1=$(cat /sys/class/net/lo/statistics/tx_bytes)
            f1=$(frames "$name" AV1)
            t1=$(wc -l < "$OUT/quic-server.log")
            # the acknowledgements of those 20 s: how many took over 150 ms, of how many
            frozen=$(sed -n "$((t0 + 1)),${t1}p" "$OUT/quic-server.log" | grep -o 'acknowledged after [0-9]* ms' |
                awk '{ n++; if ($3 > 150) f++ } END { printf "%d of %d acks over 150 ms", f, n }')
            # the server's worst frame acknowledgement in the periods of those 20 s
            ack=$(tail -n +$((t0 + 1)) "$OUT/quic-server.log" | grep -o 'ack delay avg [0-9]* ms max [0-9]* ms' |
                awk '{ if ($7 > m) m = $7; s += $4; n++ } END { if (n) printf "%d ms (avg %d)", m, s / n; else print "none" }')
            # [.]: not the pattern itself, which the shell running pkill has in its command line
            as "pkill -f 'fullscreen-anim[.]py 1280 800'" 2> /dev/null
            kbps=$(( (kb1 - kb0) * 8 / 20000 ))
            fps=$(awk -v a="$f0" -v b="$f1" 'BEGIN { printf "%.1f", (b - a) / 20 }')
            # 60 keys into the still xterm, every 300 ms, on the client's display
            sleep 3
            rm -f "$OUT/$name-typer.txt"
            for n in $(seq 60); do
                echo "type $(date +%T.%3N)" >> "$OUT/$name-typer.txt"
                DISPLAY=:99 xdotool key "$(printf '%s' abcdefghijklmnopqrst | cut -c"$(( (n - 1) % 20 + 1 ))")" 2> /dev/null
                sleep 0.3
            done
            sleep 2
            tail -n +$((before + 1)) "$OUT/quic-server.log" > "$OUT/$name-server.log"
            keys=$(python3 /t/keywait.py "$OUT/$name-server.log" "$OUT/$name.wlog" "$OUT/$name-typer.txt" 2>&1 |
                grep -o "key -> client P50 [0-9.-]* ms, P95 [0-9.-]* ms ([0-9]* keys followed)")
            # netem's count for this session alone (its qdisc is new): dropped of sent + dropped
            tc -s qdisc show dev lo > "$OUT/tc-$name-stats.txt" 2>&1
            drops=$(awk '/qdisc netem 30:/ { n = 1 } n && /Sent/ { gsub(/[(),]/, " "); for (i = 1; i <= NF; i++) { if ($i == "pkt") p = $(i - 1); if ($i == "dropped") d = $(i + 1) } print d " dropped of " p + d " packets"; exit }' "$OUT/tc-$name-stats.txt")
            kill -0 $CPID 2> /dev/null && ok=held || ok=ENDED
            record "quic-compare loss $loss% $way cc $cc: $fps frames/s (AV1, full-screen animation), $kbps kbit/s (lo), worst frame ack ${ack:-none}, frozen ${frozen:-?}, ${keys:-key -> client: none}, netem ${drops:-?}, session $ok; logs $name.wlog $name-server.log $name-typer.txt tc-$name-stats.txt" |
                tee -a "$OUT/quic-compare.txt"
            check "$name: the session holds and gets frames" '[ $ok = held ] && [ "$f1" -gt "$f0" ]' "$f0 then $f1 frames"
            kill $CPID 2> /dev/null; sleep 2
        done
    done
    # the client's own level: it names the other congestion control, the server must send with it
    if [ -z "${QUIC_FAIR:-}" ]; then
        tc qdisc del dev lo root 2> /dev/null
        before=$(wc -l < "$OUT/quic-server.log")
        PORT_=3390 connect qcc-named /gfx:AV2:off /multitransport:tcp-only /quic:3387 /quic-cc:$othercc
        for _ in $(seq 40); do tail -n +$((before + 1)) "$OUT/quic-server.log" | grep -q "is activated" && break; sleep 1; done
        quic_cc_named qcc-named "$before" "$othername (the client named it)" "$othername here (/quic-cc), the server sends with $othername (as asked)"
        kill $CPID 2> /dev/null; sleep 2
    fi
    case ${QUIC_FAIR:-} in full | shallow) ;; transfer) quic_transfer 20 qx ;;
        transfer-loss) quic_transfer 20 qxl1 1 && quic_transfer 20 qxl3 3 ;; *) quic_fair 1 20 qf1 ;; esac
    # the worst case for a neighbour (QUIC_FAIR=full): no loss, a full 8 Mbit/s bottleneck, netem's
    # deep default queue (1000 packets, ~1.5 s); QUIC_FAIR=shallow: the same with a queue of 30
    # packets (~1 bandwidth-delay product at 8 Mbit/s and 40 ms), where BBR v1 is known to crowd
    # CUBIC out
    if [ "${QUIC_FAIR:-}" = full ] || [ "${QUIC_FAIR:-}" = both ]; then
        quic_fair 0 8 qff0
    fi
    if [ "${QUIC_FAIR:-}" = shallow ]; then
        quic_fair 0 8 qfs0 30
    fi
    # as shipped: no /quic-cc and no FREERDP_QUIC_CC on either end, so the default is what is checked
    # (BBRv3, FreeRDP ee89897b4); the server restarts without them (su keeps this shell's environment)
    if [ -z "${QUIC_FAIR:-}" ]; then
        tc qdisc del dev lo root 2> /dev/null
        kill $qpid 2> /dev/null
        sleep 2
        as "env -u FREERDP_QUIC_CC WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
            WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=quic-server-default.log \
            DISPLAY=:96 nohup $qargs /quic:3387 /gfx-stats-period:5 /subsystem:x11 > $OUT/quic-server-default.out 2>&1 &"
        for _ in $(seq 30); do grep -q "listening for RDP over QUIC" "$OUT/quic-server-default.log" 2> /dev/null && break; sleep 1; done
        qpid=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address:127.0.0.1 /port:3390" | head -1)
        check "qcc-default: the server ships with BBRv3 (the default)" \
            'grep -qF "congestion control BBRv3 (the default) unless a client names one" "$OUT/quic-server-default.log"' \
            "$(grep -o 'congestion control.*unless a client names one' "$OUT/quic-server-default.log" | head -1)"
        local saved=$FREERDP_QUIC_CC
        unset FREERDP_QUIC_CC
        PORT_=3390 connect qcc-default /gfx:AV2:off /multitransport:tcp-only /quic:3387
        export FREERDP_QUIC_CC=$saved
        for _ in $(seq 40); do grep -q "is activated" "$OUT/quic-server-default.log" && break; sleep 1; done
        quic_cc_named qcc-default 0 "BBRv3 (the default)" "BBRv3 here (the default), the server sends with BBRv3 (its choice)" quic-server-default.log
        kill $CPID 2> /dev/null; sleep 2
    fi
    tc qdisc del dev lo root 2> /dev/null
    check "quic: the server still runs" '[ -n "$qpid" ] && kill -0 $qpid'
    kill $qx 2> /dev/null
}
# quic_fair <loss %> <rate Mbit/s> <name prefix> [<queue limit, packets>]: our session (TCP and QUIC,
# on QUIC_CC) beside a
# competing CUBIC bulk download (bulk.py, port 3395) through one netem with that loss, 20 ms each way
# and that rate shared: the session's frames/s, worst ack and rate (lo's bytes less the download's),
# the download's received rate and its share of the link. At 0 % loss and a full link this is the
# worst case for the neighbour: what a BBR session leaves a CUBIC flow (BBR as a default or not).
quic_fair() {
    local loss=$1 rate=$2 prefix=$3 limit=${4:-} way name before f0 f1 fps ack bulk bpid ok kb0 kb1 bmbit smbit share
    local nlimit=() qstat
    for way in tcp quic; do
        name=$prefix-$way
        nlimit=()
        [ -z "$limit" ] || nlimit=(limit "$limit")
        tc qdisc del dev lo root 2> /dev/null
        if ! { tc qdisc add dev lo root handle 1: prio &&
            tc qdisc add dev lo parent 1:3 handle 30: netem loss "$loss%" delay 20ms rate "${rate}mbit" "${nlimit[@]}" &&
            tc filter add dev lo parent 1: protocol ip prio 1 u32 match ip dport 3390 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 2 u32 match ip sport 3390 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 3 u32 match ip dport 3387 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 4 u32 match ip sport 3387 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 5 u32 match ip dport 3395 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 6 u32 match ip sport 3395 0xffff flowid 1:3; } \
            2> "$OUT/tc-$name.log"; then
            check "$name: $loss % loss, 20 ms and $rate Mbit/s shared (tc netem on lo)" false "$(tr '\n' ' ' < "$OUT/tc-$name.log")"
            continue
        fi
        before=$(wc -l < "$OUT/quic-server.log")
        if [ $way = quic ]; then
            PORT_=3390 connect "$name" /gfx:AV2:off /multitransport:tcp-only /quic:3387
        else
            PORT_=3390 connect "$name" /gfx:AV2:off /multitransport:tcp-only
        fi
        for _ in $(seq 40); do tail -n +$((before + 1)) "$OUT/quic-server.log" | grep -q "is activated" && break; sleep 1; done
        as "DISPLAY=:96 GDK_BACKEND=x11 GSK_RENDERER=cairo nohup dbus-run-session -- \
            python3 /t/fullscreen-anim.py 1280 800 window > $OUT/$name-anim.log 2>&1 &"
        sleep 5
        python3 /t/bulk.py sink 3395 > "$OUT/$name-bulk.txt" 2>&1 &
        bpid=$!
        sleep 0.5
        t0=$(wc -l < "$OUT/quic-server.log")
        f0=$(frames "$name" AV1)
        kb0=$(cat /sys/class/net/lo/statistics/tx_bytes)
        python3 /t/bulk.py send 3395 20 cubic 2>> "$OUT/$name-bulk.txt"
        kb1=$(cat /sys/class/net/lo/statistics/tx_bytes)
        # the shared queue's own count for the cell (its qdisc is new): limit, dropped of sent, backlog
        tc -s qdisc show dev lo > "$OUT/tc-$name-stats.txt" 2>&1
        qstat=$(awk '/qdisc netem 30:/ { n = 1; for (i = 1; i <= NF; i++) if ($i == "limit") l = $(i + 1) }
            n && /Sent/ { gsub(/[(),]/, " "); for (i = 1; i <= NF; i++) { if ($i == "pkt") p = $(i - 1); if ($i == "dropped") d = $(i + 1) } }
            n && /backlog/ { b = $2 " " $3; print "queue limit " l ", " d " dropped of " p + d " packets, backlog " b; exit }' "$OUT/tc-$name-stats.txt")
        f1=$(frames "$name" AV1)
        wait $bpid 2> /dev/null
        ack=$(tail -n +$((t0 + 1)) "$OUT/quic-server.log" | grep -o 'ack delay avg [0-9]* ms max [0-9]* ms' |
            awk '{ if ($7 > m) m = $7; s += $4; n++ } END { if (n) printf "%d ms (avg %d)", m, s / n; else print "none" }')
        as "pkill -f 'fullscreen-anim[.]py 1280 800'" 2> /dev/null
        fps=$(awk -v a="$f0" -v b="$f1" 'BEGIN { printf "%.1f", (b - a) / 20 }')
        bulk=$(grep -o "bulk received: [0-9.]* Mbit/s over [0-9.]* s ([a-z]*)" "$OUT/$name-bulk.txt")
        bmbit=$(sed -n 's/bulk received: \([0-9.]*\) Mbit.*/\1/p' <<< "$bulk")
        # the session's rate: the loopback's bytes over the 20 s less the download's (both ways: ACKs too)
        smbit=$(awk -v a="$kb0" -v b="$kb1" -v d="${bmbit:-0}" 'BEGIN { s = (b - a) * 8 / 20 / 1e6 - d; if (s < 0) s = 0; printf "%.1f", s }')
        share=$(awk -v d="${bmbit:-0}" -v r="$rate" 'BEGIN { printf "%.0f", 100 * d / r }')
        kill -0 $CPID 2> /dev/null && ok=held || ok=ENDED
        record "quic-fair loss $loss% rate ${rate}mbit $way cc ${QUIC_CC:-cubic}: session $fps frames/s, worst frame ack ${ack:-none}, session ~$smbit Mbit/s; competing ${bulk:-bulk: none}, download share $share % of $rate Mbit/s; netem ${qstat:-?}; session $ok; logs $name.wlog $name-bulk.txt tc-$name-stats.txt" |
            tee -a "$OUT/quic-compare.txt"
        check "$name: the session holds beside a bulk download" '[ $ok = held ] && [ "$f1" -gt "$f0" ]' "$f0 then $f1 frames"
        kill $CPID 2> /dev/null; sleep 2
    done
}
# quic_transfer <rate Mbit/s> <name prefix> [<loss %>]: does a big file transfer stall the picture?
# Our session (the animation) behind <rate> Mbit/s, 20 ms each way, <loss> (default none: under
# loss TCP's head-of-line blocking holds the picture behind a lost drive packet), netem's default queue,
# with the client sharing a folder (/drive:share): on TCP, on RDP's UDP (/multitransport:udp: the
# dynamic channels, the picture among them, move to the UDP tunnel; the drive, a static channel,
# stays on TCP) and on QUIC (Q1: everything on stream 0). Three windows each: idle (20 s); push,
# the server's user copies 200 MB of random bytes into ~/RemoteDrives/share, i.e. to the client,
# the picture's direction (30 s); pull, it copies 200 MB from there (30 s). Each window: frames/s,
# the worst and average frame ack, and the MB the copy moved. ⚠ one netem on lo carries both
# directions (a pull shares the rate with the picture, unlike most real links)
quic_transfer() {
    local rate=$1 prefix=$2 loss=${3:-0} way name before dir=/tmp/xfer-share mnt=$T_HOME/RemoteDrives/share f0 t0 ok udp cpy
    local -a flags
    rm -rf "$dir"
    mkdir -p "$dir"
    head -c 200000000 /dev/urandom > "$dir/pull.bin"
    as "head -c 200000000 /dev/urandom > ~/push-src.bin"
    xfer_mounted() { grep -qE " $mnt [^ ]+ (.* )?- fuse" /proc/self/mountinfo; }
    # xfer_window <name> <phase> <seconds> <file whose growth is the copy's progress, or ->
    xfer_window() {
        local s0=0 s1=0 f1 fps ack mb
        t0=$(wc -l < "$OUT/quic-server.log")
        f0=$(frames "$1" AV1)
        [ "$4" = - ] || s0=$(stat -c %s "$4" 2> /dev/null || echo 0)
        sleep "$3"
        f1=$(frames "$1" AV1)
        [ "$4" = - ] || s1=$(stat -c %s "$4" 2> /dev/null || echo 0)
        ack=$(tail -n +$((t0 + 1)) "$OUT/quic-server.log" | grep -o 'ack delay avg [0-9]* ms max [0-9]* ms' |
            awk '{ if ($7 > m) m = $7; s += $4; n++ } END { if (n) printf "%d ms (avg %d)", m, s / n; else print "none" }')
        fps=$(awk -v a="$f0" -v b="$f1" -v t="$3" 'BEGIN { printf "%.1f", (b - a) / t }')
        mb=$(awk -v a="$s0" -v b="$s1" -v t="$3" 'BEGIN { printf "%.1f MB in %d s (%.1f Mbit/s)", (b - a) / 1e6, t, (b - a) * 8 / t / 1e6 }')
        kill -0 $CPID 2> /dev/null && ok=held || ok=ENDED
        record "quic-xfer loss ${loss}% rate ${rate}mbit $way $2: session $fps frames/s, worst frame ack ${ack:-none}; copy ${mb}; picture on UDP: $udp; session $ok; logs $1.wlog" |
            tee -a "$OUT/quic-compare.txt"
    }
    for way in tcp udp quic; do
        name=$prefix-$way
        tc qdisc del dev lo root 2> /dev/null
        if ! { tc qdisc add dev lo root handle 1: prio &&
            tc qdisc add dev lo parent 1:3 handle 30: netem loss "$loss%" delay 20ms rate "${rate}mbit" &&
            tc filter add dev lo parent 1: protocol ip prio 1 u32 match ip dport 3390 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 2 u32 match ip sport 3390 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 3 u32 match ip dport 3387 0xffff flowid 1:3 &&
            tc filter add dev lo parent 1: protocol ip prio 4 u32 match ip sport 3387 0xffff flowid 1:3; } \
            2> "$OUT/tc-$name.log"; then
            check "$name: $loss % loss, 20 ms and $rate Mbit/s on TCP/UDP 3390 and UDP 3387 (tc netem on lo)" false "$(tr '\n' ' ' < "$OUT/tc-$name.log")"
            continue
        fi
        case $way in
            tcp) flags=(/multitransport:tcp-only) ;;
            udp) flags=(/multitransport:udp) ;;
            quic) flags=(/multitransport:tcp-only /quic:3387) ;;
        esac
        before=$(wc -l < "$OUT/quic-server.log")
        PORT_=3390 connect "$name" /gfx:AV2:off "${flags[@]}" /drive:share,"$dir"
        for _ in $(seq 40); do tail -n +$((before + 1)) "$OUT/quic-server.log" | grep -q "is activated" && break; sleep 1; done
        for _ in $(seq 30); do xfer_mounted && break; sleep 1; done
        check "$name: the server mounts the client's folder" 'xfer_mounted'
        as "DISPLAY=:96 GDK_BACKEND=x11 GSK_RENDERER=cairo nohup dbus-run-session -- \
            python3 /t/fullscreen-anim.py 1280 800 window > $OUT/$name-anim.log 2>&1 &"
        sleep 10
        udp=no
        tail -n +$((before + 1)) "$OUT/quic-server.log" | grep -q "Soft-Sync Response" && udp=yes
        [ $way != udp ] || check "$name: the picture moved to RDP's UDP tunnel (Soft-Sync)" '[ $udp = yes ]'
        xfer_window "$name" idle 20 -
        cpy=$(as "nohup cp ~/push-src.bin ~/RemoteDrives/share/push.bin > /dev/null 2>&1 & echo \$!")
        sleep 2
        xfer_window "$name" push 30 "$dir/push.bin"
        kill "$cpy" 2> /dev/null
        sleep 5
        cpy=$(as "nohup cp ~/RemoteDrives/share/pull.bin ~/pull.bin > /dev/null 2>&1 & echo \$!")
        sleep 2
        xfer_window "$name" pull 30 "$T_HOME/pull.bin"
        kill "$cpy" 2> /dev/null
        as "pkill -f 'fullscreen-anim[.]py 1280 800'" 2> /dev/null
        check "$name: the session holds through both copies" '[ $ok = held ]'
        kill $CPID 2> /dev/null; sleep 3
        rm -f "$dir/push.bin" "$T_HOME/pull.bin"
    done
    rm -rf "$dir" "$T_HOME/push-src.bin"
}
# udp_ended_by <server log command> <client log>: who noticed the dead UDP path and ended the
# connection, and what the client did on its reconnect (a record): the server when its
# retransmits gave up ("UDP tunnel carrying channels failed"), the client when its tunnel broke
# down first; the client's tunnel silence before TCP ended; TCP only on the reconnect, and how
# often it declined UDP after
udp_ended_by() {
    local by=""
    eval "$1" | grep -q "UDP tunnel carrying channels failed" && by="the server"
    grep -q "the UDP tunnel broke down" "$2" && by="${by:+$by and }the client"
    printf '%s; the client'"'"'s tunnel silent: %s; reconnect over TCP only: %s; UDP declined after: %s' \
        "${by:-nobody said}" \
        "$(grep -o -E 'heard nothing for [0-9]+ ms' "$2" | tail -1 | grep -o -E '[0-9]+ ms' || echo -)" \
        "$(grep -q 'reconnecting over TCP only' "$2" && echo yes || echo no)" \
        "$(grep -c 'declining UDP, switching transport disabled' "$2")"
}
# connect <name> [client options...]: a client in the background, its log in
# /out/<name>.wlog (DEBUG: it names the codec of each frame)
connect() {
    local name=$1
    shift
    WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT" \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$name.wlog" DISPLAY="${DISPLAY_:-:99}" \
        ${PIN_CLIENT:+taskset -c "$PIN_CLIENT"} "$CLIENT" /v:"${HOST_:-127.0.0.1}":"${PORT_:-3388}" /u:"${USER_:-tester}" /p:"${PASS_:-$PW}" /cert:ignore /sec:tls \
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
# hevc_screen <display> <size>: an Xvfb of that size with text scrolling over the whole screen
# (a busy terminal: what a bit rate is quoted for), for the HEVC sessions' own servers. The text
# comes at a set pace, 4 lines every 1/30 s (test/linux-host/scroll.py), so every frame sent
# differs over the whole screen as before, while the terminal no longer draws as fast as it can:
# that took a CPU of the runner's four from the server it measures (run 46741626525: the encode
# waited 15-36 ms a frame for a CPU)
# hevc_screen <display> <size> flash: instead, the whole screen flashes between two colours about 30
# times a second (xterm's reverse video, the screen cleared): a known change rate, cheap to encode,
# so a session's frame rate there measures the capture, conversion and pacing, not the content
declare -A HEVC_SIZE HEVC_CONTENT HEVC_TERM
hevc_screen() {
    HEVC_SIZE[$1]=$2
    Xvfb "$1" -noreset -screen 0 "${2}x24" > "$OUT/xvfb-hevc-${1#:}.log" 2>&1 &
    sleep 2
    if [ "${3:-}" = flash ]; then
        HEVC_CONTENT[$1]="full-screen flash ~30/s"
        printf '%s\n' 'clear; while :; do printf "\033[?5h"; sleep 0.033; printf "\033[?5l"; sleep 0.033; done' \
            > "$OUT/hevc-flash.sh"
        as "DISPLAY=$1 nohup xterm -geometry 400x120+0+0 -e sh $OUT/hevc-flash.sh > /dev/null 2>&1 &"
        sleep 1
        HEVC_TERM[$1]=$(pgrep -n -x xterm)
        return 0
    fi
    HEVC_CONTENT[$1]="scrolling text, 4 lines every 1/30 s"
    as "DISPLAY=$1 nohup xterm -geometry 400x120+0+0 -e python3 /t/scroll.py 4 30 > /dev/null 2>&1 &"
    sleep 1
    HEVC_TERM[$1]=$(pgrep -n -x xterm)
}
# content_cpu <display> <seconds>: the CPU the screen's content takes over that time, in % of one
# CPU: its terminal, what runs in it (with the children it has waited for), and its Xvfb
content_cpu() {
    local disp=$1 term=${HEVC_TERM[$1]:-} pids p t0=0 t1=0
    pids="$term $(pgrep -P "${term:-0}" | tr '\n' ' ') $(pgrep -f "^Xvfb $disp " | tr '\n' ' ')"
    for p in $pids; do t0=$((t0 + $(awk '{ print $14 + $15 + $16 + $17 }' "/proc/$p/stat" 2> /dev/null || echo 0))); done
    sleep "$2"
    for p in $pids; do t1=$((t1 + $(awk '{ print $14 + $15 + $16 + $17 }' "/proc/$p/stat" 2> /dev/null || echo 0))); done
    echo $(((t1 - t0) * 100 / $2 / $(getconf CLK_TCK)))
}
# hevc_sent: the bytes the server on 3390 has sent on its client's connection (TCP, the RDP
# overhead included: a little above the HEVC stream)
hevc_sent() {
    ss -tinH state established '( sport = :3390 )' 2> /dev/null | grep -oE 'bytes_sent:[0-9]+' | head -1 | cut -d: -f2
}
# hevc <name> <display> <i420|i444> <8|10> [client options...]: HEVC from the host's software
# encoder (Kvazaar) in one of its four modes: a server of its own on 127.0.0.1:3390 on that
# display (/gfx-hevc:<chroma>, /codec:hevc:bit-depth:8 for 8), the client asks HEVC only. The
# client confirms 11.5 with HEVC_I444 (4:4:4) or 11.x with HEVC_ENABLE (4:2:0); every frame is
# the HEVC codec of the mode, none another codec; the client names its decoder with the mode and
# depth, the server Kvazaar with the depth it sent; the bit rate over 20 s goes to the summary.
# HEVC_DEPTH_SENT: the depth the server must send (8 when the client hides FRDP_3).
hevc() {
    local name=$1 disp=$2 chroma=$3 depth=$4 sent=${HEVC_DEPTH_SENT:-$4}
    shift 4
    local codec=HEVC420 mode="" opt=""
    [ "$chroma" = i444 ] && codec=HEVC444 && mode=" 4:4:4"
    [ "$depth" = 8 ] && opt=/codec:hevc:bit-depth:8
    local tag=""
    [ "$sent" = 10 ] && tag=" 10-bit"
    as "DISPLAY=$disp WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=$name-server.log WLOG_FILTER=com.freerdp.server.shadow.frames:DEBUG \
        nohup ${PIN_SERVER:+taskset -c $PIN_SERVER} $SERVER /bind-address:127.0.0.1 \
        /port:3390 /sec:tls /subsystem:x11 /gfx-stats-period:5 /gfx-hevc:$chroma $opt > $OUT/$name-server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/$name-server.log" 2> /dev/null && break; sleep 1; done
    local hspid
    hspid=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address:127.0.0.1 /port:3390" | head -1)
    # HEVC_GFX: more /gfx: options in the same list. A second /gfx on the command line replaces
    # the first (the client keeps one value per switch): next87 round 46556170419 lost
    # AV2:off,AV1:off,HEVC:i444 that way and got its default order, HEVC 4:2:0
    PORT_=3390 connect "$name" "/gfx:AV2:off,AV1:off,HEVC:$chroma${HEVC_GFX:+,$HEVC_GFX}" "$@"
    sleep 10
    perf "$name" "$hspid" "$disp" "Got GFX RDPGFX_CODECID_HEVC" "QP 22 constant quality"
    local n others
    n=$(frames "$name" "$codec")
    others=$(grep -ohE "Got GFX RDPGFX_CODECID_[A-Z0-9_]+" "$OUT/$name.wlog" 2> /dev/null | grep -v -x "Got GFX RDPGFX_CODECID_$codec" | sort | uniq -c | tr '\n' ' ')
    check "$name: the session holds" 'kill -0 $CPID'
    if [ "$chroma" = i444 ]; then
        check "$name: 11.5 confirmed with HEVC 4:4:4 (HEVC_I444)" \
            'grep -q "RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_115 .*HEVC_I444" "$OUT/$name.wlog"'
    else
        check "$name: 11.x confirmed with HEVC (HEVC_ENABLE)" \
            'grep -qE "RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_11[235] .*HEVC_ENABLE" "$OUT/$name.wlog"'
    fi
    check "$name: at least 30 frames in $codec" '[ "${n:-0}" -ge 30 ]' "$(codecs "$name")"
    check "$name: no frame in another codec (negotiated HEVC stays HEVC)" '[ -z "$others" ]' "$others"
    check "$name: the client decodes HEVC$mode$tag (its decoder line)" \
        'grep -q -F "HEVC$mode$tag decoder: libavcodec (software)" "$OUT/$name.wlog"' \
        "$(grep -ohE 'HEVC[^:]* decoder: [^)]*\)' "$OUT/$name.wlog" | head -1)"
    check "$name: the server encodes HEVC$mode $sent-bit with Kvazaar" \
        'grep -q -F "HEVC$mode $sent-bit encoder: Kvazaar (software)" "$OUT/$name-server.log"' \
        "$(grep -ohE 'HEVC[^:]* encoder: [^)]*\)' "$OUT/$name-server.log" | head -1)"
    kill $CPID 2> /dev/null; sleep 2
    kill "$hspid" 2> /dev/null; sleep 2
}
# strict_server <name> <display> <server options...>: a shadow server on 3390 for the strict sessions;
# STRICT_PID is its pid (SPID is the main server's)
strict_server() {
    local name=$1 disp=$2
    shift 2
    as "DISPLAY=$disp WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=$name-server.log nohup $SERVER /bind-address:127.0.0.1 \
        /port:3390 /sec:tls /subsystem:x11 $* > $OUT/$name-server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/$name-server.log" 2> /dev/null && break; sleep 1; done
    STRICT_PID=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address:127.0.0.1 /port:3390" | head -1)
}
# codec_strict: Boss's asks (2026-12-01, 2026-12-02): the bit depth in /gfx (HEVC:i444:8, :10), and a
# codec named with /gfx is kept or the session ends ("once specified, no fallback"; no switch for it,
# -gfx-codec-strict is ignored with a warning): FREERDP_ERROR_CONNECT_GFX_CODEC_STRICT, the SDL
# client's exit code 162, with the PO's sentences
# abilities_told (2a, shadow-g11, 2026-12-02): the server opens each encoder it has in a thread of
# its own at start (codec x chroma x bit depth, never on a client's path) and tells a client with
# /astats the list (ASTATS_PDU_ABILITIES); the client logs "server can: ..." once per list. A server
# older than the probe (no "abilities probed" line) is recorded, not failed
abilities_told() {
    strict_server abilities :2 /gfx-hevc:i444
    PORT_=3390 connect abilities /astats /gfx:HEVC:i444
    sleep 12
    local probed can line
    probed=$(grep -ohE "abilities probed in [0-9]+ ms, [0-9]+ entries" "$OUT/abilities-server.log" 2> /dev/null | head -1)
    if [ -z "$probed" ]; then
        record "abilities: the server has no probe line (older than 2a), nothing to check"
    else
        can=$(grep -c "server can: " "$OUT/abilities.wlog" 2> /dev/null)
        line=$(grep -ohE "server can: .*" "$OUT/abilities.wlog" 2> /dev/null | head -1)
        record "abilities: $probed"
        check "abilities: the server lists HEVC 4:4:4 10-bit from Kvazaar, offered" \
            'grep "abilities probed" "$OUT/abilities-server.log" | grep -q -F "HEVC 4:4:4 10-bit: Kvazaar (software)"' \
            "$(grep -ohE 'abilities probed.*' "$OUT/abilities-server.log" | head -1)"
        check "abilities: the client logs the server's list once" '[ "$can" = 1 ]' "$can lines"
        check "abilities: the client's list has HEVC 4:4:4 10-bit from Kvazaar" \
            'printf "%s" "$line" | grep -q -F "HEVC 4:4:4 10-bit: Kvazaar (software)"' "$line"
        check "abilities: the session holds" 'kill -0 $CPID'
    fi
    kill $CPID 2> /dev/null; sleep 2
    kill "$STRICT_PID" 2> /dev/null; sleep 2
}
# screens_told (4a, shadow-g11, 2026-12-02): the server tells a client with /astats all its screens
# (ASTATS_PDU_SCREENS), shared or not; the client logs "server screens: ..." once per list. Two
# screens: an Xvfb of its own with two screens joined by Xinerama (Xvfb places both at 0,0); the
# server shares the first (the default), so the second is listed, not shared. Recorded when the
# server is older (no ASTATS_PDU_SCREENS: no line)
screens_told() {
    Xvfb :7 -noreset -screen 0 1280x800x24 -screen 1 1024x768x24 +xinerama > "$OUT/xvfb-screens.log" 2>&1 &
    local xpid=$! line can
    sleep 2
    strict_server screens :7
    PORT_=3390 connect screens /astats
    sleep 12
    can=$(grep -c "server screens: " "$OUT/screens.wlog" 2> /dev/null)
    line=$(grep -ohE "server screens: .*" "$OUT/screens.wlog" 2> /dev/null | head -1)
    if ! grep -q "server can: " "$OUT/screens.wlog" 2> /dev/null; then
        record "screens: the server tells no abilities (older than 2a), nothing to check"
    elif [ "$can" = 0 ]; then
        record "screens: the server tells abilities but no screens (2a without 4a)"
    else
        check "screens: the client logs the server's screens once" '[ "$can" = 1 ]' "$can lines"
        check "screens: both screens, the first primary and shared, the second listed only" \
            '[ "$line" = "server screens: 1: 1280x800 at 0,0 (primary, shared); 2: 1024x768 at 0,0" ]' "$line"
        check "screens: the session holds" 'kill -0 $CPID'
    fi
    kill $CPID 2> /dev/null; sleep 2
    # 4b: the client picks screen 2 of 2 (/server-screens:2, numbered from 1), no reconnect
    if [ "$can" -ge 1 ] 2> /dev/null && "$CLIENT" /help 2>&1 | grep -q "server-screens"; then
        screens_pick
    elif [ "$can" -ge 1 ] 2> /dev/null; then
        record "screens-pick: the client has no /server-screens (older than 4b), nothing to pick"
    fi
    kill "$STRICT_PID" 2> /dev/null; sleep 2
    kill "$xpid" 2> /dev/null
}
# gnome_pick (4b, shadow-g11, 2026-12-02): GNOME's own monitors (not the virtual ones a sesman session
# makes), two of them (headless: 1280x800, 1024x768 at 1280,0), the shadow on Mutter recording the
# primary by its connector; the SDL client with /server-screens:2 picks the second: the server records
# Meta-1 instead in the running session, the client gets a Reset Graphics to 1024x768, PICKED done and
# the list with screen 2 shared. Stops tester's GNOME and the sesman shadow first (the headless part
# that follows stops them anyway); an older server or client is recorded
gnome_pick() {
    if ! "$CLIENT" /help 2>&1 | grep -q "server-screens"; then
        record "gnome-pick: the client has no /server-screens (older than 4b), nothing to pick"
        return
    fi
    as "systemctl --user stop freerdp-sesman-shadow.service gnome-shell-test.service" >> "$OUT/units.log" 2>&1
    as "systemd-run --user --unit=gnome-shell-pick --setenv=XDG_SESSION_TYPE=wayland \
        gnome-shell --headless --unsafe-mode --virtual-monitor 1280x800 --virtual-monitor 1024x768" >> "$OUT/units.log" 2>&1
    for _ in $(seq 90); do has_name org.gnome.Mutter.RemoteDesktop && break; sleep 1; done
    for _ in $(seq 60); do
        t0=$(date +%s%N)
        as "gdbus call --session --dest org.gnome.Mutter.DisplayConfig --object-path /org/gnome/Mutter/DisplayConfig \
            --method org.gnome.Mutter.DisplayConfig.GetCurrentState" > /dev/null 2>&1
        t1=$(date +%s%N)
        [ $(((t1 - t0) / 1000000)) -lt 1000 ] && break
    done
    as "systemd-run --user --unit=gnome-pick-shadow --setenv=WLOG_LEVEL=INFO --setenv=WLOG_APPENDER=FILE \
        --setenv=WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT --setenv=WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=gnome-pick-server.log \
        $SERVER /subsystem:Mutter /bind-address:127.0.0.1 /port:3390 /sec:tls" >> "$OUT/units.log" 2>&1
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/gnome-pick-server.log" 2> /dev/null && break; sleep 1; done
    PORT_=3390 connect gnome-pick /astats /server-screens:2
    sleep 25
    local line
    line=$(grep -ohE "server screens: .*" "$OUT/gnome-pick.wlog" 2> /dev/null | tail -1)
    if ! grep -q "server pick " "$OUT/gnome-pick.wlog" 2> /dev/null; then
        record "gnome-pick: the server answers no pick (older than 4b); its list: $line"
    else
        check "gnome-pick: the server records the second monitor instead" \
            'grep -qE "recording Meta-1 instead|a client picked Meta-1: recording it instead" "$OUT/gnome-pick-server.log"'
        check "gnome-pick: the client is told done" 'grep -q "server pick 1: done" "$OUT/gnome-pick.wlog"'
        check "gnome-pick: the picture is that monitor's size (Reset Graphics 1024x768)" \
            'grep -q "RecvResetGraphicsPdu: width: 1024 height: 768" "$OUT/gnome-pick.wlog"'
        check "gnome-pick: the new list flags screen 2 shared, at 1280,0" \
            '[ "$line" = "server screens: 1: 1280x800 at 0,0 (primary); 2: 1024x768 at 1280,0 (shared)" ]' "$line"
        check "gnome-pick: the same session holds" 'kill -0 $CPID'
        # M1: the pick ends with its client; a plain client gets Meta-0 again
        kill $CPID 2> /dev/null; sleep 4
        PORT_=3390 connect gnome-pick-after /astats
        sleep 15
        line=$(grep -ohE "server screens: .*" "$OUT/gnome-pick-after.wlog" 2> /dev/null | head -1)
        check "gnome-pick: the pick ended with its client" \
            'grep -q "the last client left: back to the screens shared at start" "$OUT/gnome-pick-server.log"'
        check "gnome-pick: a plain client after it sees the first monitor (1280x800)" \
            'grep -q "RecvResetGraphicsPdu: width: 1280 height: 800" "$OUT/gnome-pick-after.wlog" && ! grep -q "RecvResetGraphicsPdu: width: 1024 height: 768" "$OUT/gnome-pick-after.wlog"'
        check "gnome-pick: its list flags screen 1 shared" \
            '[ "$line" = "server screens: 1: 1280x800 at 0,0 (primary, shared); 2: 1024x768 at 1280,0" ]' "$line"
    fi
    kill $CPID 2> /dev/null; sleep 2
    as "systemctl --user stop gnome-pick-shadow.service gnome-shell-pick.service" >> "$OUT/units.log" 2>&1
}
# gnome_some (4c, shadow-g11, 2026-12-02): as gnome_pick with three of GNOME's own monitors (1280x800,
# 1024x768 at 1280,0, 1024x768 at 2304,0); the SDL client with /server-screens:1,3 picks the first and the
# third: the server records Meta-2 too (a stream each) in the running session, the picture is their box
# (3328x800) with each screen its own surface at its place (the third's at 2304,0; the second, between
# them, is covered by none), PICKED done and the list flags screens 1 and 3 shared. A server older than
# 4c answers 4 (not live): recorded. A client that knows ",windows" (its /help names 1,3,windows; sdl-g4
# 4c) asks /server-screens:1,3,windows and makes a window for each of the two: after its last "server
# layout: windows (" line two "window N <- monitor" lines, the second at the third screen's place, and
# "window 1 is screen 3" (lines from sdl-g4's real run, f388ac085)
gnome_some() {
    if ! "$CLIENT" /help 2>&1 | grep -q "server-screens"; then
        record "gnome-some: the client has no /server-screens (older than 4b), nothing to pick"
        return
    fi
    as "systemctl --user stop freerdp-sesman-shadow.service gnome-shell-test.service gnome-shell-pick.service" >> "$OUT/units.log" 2>&1
    as "systemd-run --user --unit=gnome-shell-some --setenv=XDG_SESSION_TYPE=wayland \
        gnome-shell --headless --unsafe-mode --virtual-monitor 1280x800 --virtual-monitor 1024x768 \
        --virtual-monitor 1024x768" >> "$OUT/units.log" 2>&1
    for _ in $(seq 90); do has_name org.gnome.Mutter.RemoteDesktop && break; sleep 1; done
    for _ in $(seq 60); do
        t0=$(date +%s%N)
        as "gdbus call --session --dest org.gnome.Mutter.DisplayConfig --object-path /org/gnome/Mutter/DisplayConfig \
            --method org.gnome.Mutter.DisplayConfig.GetCurrentState" > /dev/null 2>&1
        t1=$(date +%s%N)
        [ $(((t1 - t0) / 1000000)) -lt 1000 ] && break
    done
    as "systemd-run --user --unit=gnome-some-shadow --setenv=WLOG_LEVEL=INFO --setenv=WLOG_APPENDER=FILE \
        --setenv=WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT --setenv=WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=gnome-some-server.log \
        $SERVER /subsystem:Mutter /bind-address:127.0.0.1 /port:3390 /sec:tls" >> "$OUT/units.log" 2>&1
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/gnome-some-server.log" 2> /dev/null && break; sleep 1; done
    local pick=1,3
    "$CLIENT" /help 2>&1 | tr -d ' \n' | grep -q "1,3,windows" && pick=1,3,windows
    PORT_=3390 connect gnome-some /astats /server-screens:$pick
    sleep 25
    local line
    line=$(grep -ohE "server screens: .*" "$OUT/gnome-some.wlog" 2> /dev/null | tail -1)
    if ! grep -q "server pick " "$OUT/gnome-some.wlog" 2> /dev/null; then
        record "gnome-some: the server answers no pick (older than 4b); its list: $line"
    elif grep -q "server pick 1: this server can't change its screens live" "$OUT/gnome-some.wlog"; then
        record "gnome-some: the server takes one screen only (older than 4c); its list: $line"
    else
        check "gnome-some: the server records the third monitor too" \
            'grep -qE "recording Meta-2 too|a client picked Meta-2: recording it too" "$OUT/gnome-some-server.log"'
        check "gnome-some: the server shares screens 1 and 3" \
            'grep -q "a client picked the screens shared: screens 1, 3" "$OUT/gnome-some-server.log"'
        check "gnome-some: the third monitor's stream runs at its place" \
            'grep -q "stream of output 1 at 2304,0: 1024x768" "$OUT/gnome-some-server.log"'
        check "gnome-some: the client is told done" 'grep -q "server pick 1: done" "$OUT/gnome-some.wlog"'
        check "gnome-some: the picture is the box of the two (Reset Graphics 3328x800, 2 monitors)" \
            'grep -q "RecvResetGraphicsPdu: width: 3328 height: 800 count: 2" "$OUT/gnome-some.wlog"'
        check "gnome-some: the third screen is its own surface at 2304,0" \
            'grep -q "outputOriginX: 2304 outputOriginY: 0" "$OUT/gnome-some.wlog"'
        check "gnome-some: the new list flags screens 1 and 3 shared" \
            '[ "$line" = "server screens: 1: 1280x800 at 0,0 (primary, shared); 2: 1024x768 at 1280,0; 3: 1024x768 at 2304,0 (shared)" ]' "$line"
        if [ "$pick" = 1,3,windows ]; then
            local windows
            windows=$(awk '/server layout: windows \(/ { n = 0; next } /server layout: window [0-9]+ <- monitor/ { n++ } END { print n + 0 }' "$OUT/gnome-some.wlog")
            check "gnome-some: a window for each of the two screens" '[ "$windows" = 2 ]' "$windows window(s)"
            check "gnome-some: the second window shows the third screen's place" \
                'grep -q "server layout: window 1 <- monitor 1 2304,0 1024x768," "$OUT/gnome-some.wlog"'
            check "gnome-some: the second window is screen 3" \
                'grep -q "server layout: window 1 is screen 3" "$OUT/gnome-some.wlog"'
        else
            record "gnome-some: the client has no ,windows (older than sdl-g4's 4c): one window"
        fi
        check "gnome-some: the same session holds" 'kill -0 $CPID'
    fi
    kill $CPID 2> /dev/null; sleep 2
    as "systemctl --user stop gnome-some-shadow.service gnome-shell-some.service" >> "$OUT/units.log" 2>&1
}
# screens_pick (4b, shadow-g11, 2026-12-02): on screens_told's server (Xvfb :7, two screens, the first
# shared): a pick while another client is connected is refused (the picture is the server's, every
# client sees it), then a lone client's pick of screen 2 makes the picture that screen's size by a Reset
# Graphics, the server answers "done" and the list flags screen 2 shared. A server older than 4b ignores
# the pick: recorded
screens_pick() {
    local first line
    PORT_=3390 connect pick-first /astats
    first=$CPID
    sleep 8
    PORT_=3390 connect pick-other /astats /server-screens:2
    sleep 10
    if ! grep -q "server pick " "$OUT/pick-other.wlog" 2> /dev/null; then
        record "screens-pick: the server answers no pick (older than 4b)"
        kill $CPID $first 2> /dev/null; sleep 2
        return
    fi
    check "screens-pick: refused while another client is connected" \
        'grep -q "server pick 1: another session shares this picture" "$OUT/pick-other.wlog"'
    check "screens-pick: the first client still sees screen 1 (1280x800)" \
        '! grep -q "a client picked the screens shared" "$OUT/screens-server.log"'
    kill $CPID $first 2> /dev/null; sleep 3
    PORT_=3390 connect pick /astats /server-screens:2
    sleep 15
    line=$(grep -ohE "server screens: .*" "$OUT/pick.wlog" 2> /dev/null | tail -1)
    check "screens-pick: the server took the pick of screen 2" \
        'grep -q "a client picked the screens shared: screen 2" "$OUT/screens-server.log"'
    check "screens-pick: the client is told done" 'grep -q "server pick 1: done" "$OUT/pick.wlog"'
    check "screens-pick: the picture is screen 2's size (Reset Graphics 1024x768)" \
        'grep -q "RecvResetGraphicsPdu: width: 1024 height: 768" "$OUT/pick.wlog"'
    check "screens-pick: the new list flags screen 2 shared" \
        '[ "$line" = "server screens: 1: 1280x800 at 0,0 (primary); 2: 1024x768 at 0,0 (shared)" ]' "$line"
    check "screens-pick: the same session holds (the new size came by Reset Graphics)" 'kill -0 $CPID'
    kill $CPID 2> /dev/null; sleep 3
    # M1 (PO check of 20261203.1): the pick ends with its client; a plain client sees screen 1 again
    PORT_=3390 connect pick-after /astats
    sleep 10
    line=$(grep -ohE "server screens: .*" "$OUT/pick-after.wlog" 2> /dev/null | head -1)
    check "screens-pick: the pick ended with its client (the server shares screen 1 again)" \
        'grep -q "the last client left: back to the screens shared at start" "$OUT/screens-server.log"'
    check "screens-pick: a plain client after it sees screen 1 (1280x800)" \
        'grep -q "RecvResetGraphicsPdu: width: 1280 height: 800" "$OUT/pick-after.wlog" && ! grep -q "RecvResetGraphicsPdu: width: 1024 height: 768" "$OUT/pick-after.wlog"'
    check "screens-pick: its list flags screen 1 shared" \
        '[ "$line" = "server screens: 1: 1280x800 at 0,0 (primary, shared); 2: 1024x768 at 0,0" ]' "$line"
    kill $CPID 2> /dev/null; sleep 2
}
codec_strict() {
    # a server with HEVC 4:2:0 only, a client asking for 4:4:4: not started
    strict_server strict-trip :2 /gfx-hevc:i420
    PORT_=3390 connect strict-trip /gfx:HEVC:i444
    ends 30
    check "strict-trip: the client ends by itself with exit code 162 (strict codec)" '[ "$RC_" = 162 ]' "exit $RC_"
    check "strict-trip: it says the server can't send HEVC 4:4:4" \
        'grep -q "This server can.t send HEVC 4:4:4 (it offers .*HEVC 4:2:0" "$OUT/strict-trip.wlog"'
    # the old off switch turns no fallback back on: the same end, and a warning
    PORT_=3390 connect strict-off /gfx:HEVC:i444 -gfx-codec-strict
    ends 30
    check "strict-off: -gfx-codec-strict changes nothing, exit code 162 again" '[ "$RC_" = 162 ]' "exit $RC_"
    check "strict-off: it says the switch is gone" \
        'grep -q -F -- "-gfx-codec-strict is gone: leave the codec out to let the server choose" "$OUT/strict-off.wlog"'
    kill "$STRICT_PID" 2> /dev/null; sleep 2
    # the codec it can send: the session holds
    strict_server strict-hold :2 /gfx-hevc:i420
    PORT_=3390 connect strict-hold /gfx:HEVC:i420
    sleep 20
    check "strict-hold: HEVC 4:2:0 asked and sent, the session holds" 'kill -0 $CPID'
    check "strict-hold: nothing tripped" \
        '! grep -qE "so the (session|client) (ended|did not start)" "$OUT/strict-hold.wlog"'
    kill $CPID 2> /dev/null; sleep 2
    kill "$STRICT_PID" 2> /dev/null; sleep 2
    # HEVC:i444:8: the client names 8-bit in FRDP_3 (DEPTH_NAMED, no HEVC_10BIT; FreeRDP 20261202.9 sends FRDP_3
    # whenever HEVC is on, with its naming marker), the server (10-bit by default) sends 8-bit
    strict_server depth8 :2 /gfx-hevc:i444
    PORT_=3390 connect depth8 /gfx:HEVC:i444:8
    sleep 15
    check "depth8: the client names 8-bit in FRDP_3 (HEVC:i444:8: DEPTH_NAMED, no HEVC_10BIT)" \
        'grep "Sending RDPGFX_CAPVERSION_FRDP_3" "$OUT/depth8.wlog" | grep -q "HEVC_DEPTH_NAMED" &&
         ! grep "Sending RDPGFX_CAPVERSION_FRDP_3" "$OUT/depth8.wlog" | grep -q "HEVC_10BIT"'
    check "depth8: the server sends 4:4:4 8-bit" \
        'grep -q -F "HEVC 4:4:4 8-bit encoder: Kvazaar (software)" "$OUT/depth8-server.log"'
    kill $CPID 2> /dev/null; sleep 2
    kill "$STRICT_PID" 2> /dev/null; sleep 2
    # 10-bit asked, a server set to 8-bit: the decoder tells, the session ends
    strict_server depth-trip :2 /gfx-hevc:i444 /codec:hevc:bit-depth:8
    PORT_=3390 connect depth-trip /gfx:HEVC:i444:10
    ends 30
    check "depth-trip: the client ends by itself with exit code 162 (strict codec)" '[ "$RC_" = 162 ]' "exit $RC_"
    check "depth-trip: it says the server allows at most 8-bit HEVC" \
        'grep -q "The server allows at most 8-bit HEVC, but you asked for 10-bit (HEVC:i444:10)" "$OUT/depth-trip.wlog"'
    kill "$STRICT_PID" 2> /dev/null; sleep 2
}
# gfx_control <name> <display> <server options> <client /gfx>: the same measure for another codec on the
# same screen, a record only: the control for the HEVC numbers (an AV1 session in the same test ran at
# 19.5 fps, next87)
gfx_control() {
    local name=$1 disp=$2 sopt=$3 gfx=$4
    as "DISPLAY=$disp WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=$name-server.log WLOG_FILTER=com.freerdp.server.shadow.frames:DEBUG \
        nohup ${PIN_SERVER:+taskset -c $PIN_SERVER} $SERVER /bind-address:127.0.0.1 \
        /port:3390 /sec:tls /subsystem:x11 /gfx-stats-period:5 $sopt > $OUT/$name-server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/$name-server.log" 2> /dev/null && break; sleep 1; done
    local hspid
    hspid=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address:127.0.0.1 /port:3390" | head -1)
    PORT_=3390 connect "$name" "$gfx"
    sleep 10
    perf "$name" "$hspid" "$disp" "Got GFX RDPGFX_CODECID_" "the server's defaults, frames of any codec"
    echo "INFO  $name: its frames by codec: $(codecs "$name")"
    kill $CPID 2> /dev/null; sleep 2
    kill "$hspid" 2> /dev/null; sleep 2
}
# hevc_open_chroma: plain /gfx-hevc (no chroma named on the server) decides by Boss's levels (FreeRDP
# dbg-hevc-open-hw-first, acb3cad69): the client's named form > the server's switches > the build >
# for an open chroma, 4:4:4 whenever an encoder makes it, hardware first choosing only that
# encoder. This host has no HEVC encoder in hardware
# (Kvazaar does both chromas), so the open choice is 4:4:4 from Kvazaar; the server says it once at
# its start, and for each client which level decided ("(FRDP_3)": the client said it in its
# FRDP_3 set, with the naming marker)
hevc_open_chroma() {
    strict_server open-chroma :2 /gfx-hevc
    check "open-chroma: the server's start line: 4:4:4 from Kvazaar, no HEVC encoder in hardware" \
        'grep -q -F "HEVC open chroma: 4:4:4, runtime choice, Kvazaar software (no hardware HEVC encoder)" "$OUT/open-chroma-server.log"' \
        "$(grep -o -m1 'HEVC open chroma: .*' "$OUT/open-chroma-server.log" 2> /dev/null)"
    local s name gfx want
    for s in "open-chroma-open|HEVC|HEVC chroma 4:4:4, runtime choice, the client left it open (FRDP_3)" \
        "open-chroma-i444|HEVC:i444|HEVC chroma 4:4:4, the client named it (FRDP_3)" \
        "open-chroma-i420|HEVC:i420|HEVC chroma 4:2:0, the client offers 4:2:0 only"; do
        name=${s%%|*}; gfx=${s#*|}; want=${gfx#*|}; gfx=${gfx%%|*}
        local before
        before=$(wc -l < "$OUT/open-chroma-server.log")
        PORT_=3390 connect "$name" "/gfx:AV2:off,AV1:off,$gfx"
        sleep 15
        check "$name: /gfx:$gfx, the session holds" 'kill -0 $CPID'
        check "$name: the server says \"$want\"" \
            'tail -n +$((before + 1)) "$OUT/open-chroma-server.log" | grep -q -F "$want"' \
            "$(tail -n +$((before + 1)) "$OUT/open-chroma-server.log" | grep -o -m1 'HEVC chroma .*')"
        kill $CPID 2> /dev/null; sleep 2
    done
    check "open-chroma-open: the client sends FRDP_3 with the naming marker" \
        'grep -q "Sending RDPGFX_CAPVERSION_FRDP_3 .*flags={HEVC_NAMING[|}]" "$OUT/open-chroma-open.wlog"' \
        "$(grep -o -m1 'Sending RDPGFX_CAPVERSION_FRDP_3.*' "$OUT/open-chroma-open.wlog" 2> /dev/null)"
    kill "$STRICT_PID" 2> /dev/null; sleep 2
}
# hevc_modes: the four modes at 1920x1080, the 8-bit fallback for a client without FRDP_3, and
# 4:4:4 10-bit and 4:2:0 10-bit at 2560x1440 (the bit rate a QP 22 default gives there)
hevc_modes() {
    hevc_screen :2 1920x1080
    hevc_screen :3 2560x1440
    sleep 3
    hevc hevc-420-8 :2 i420 8
    hevc hevc-420-10 :2 i420 10
    hevc hevc-444-8 :2 i444 8
    check "hevc-444-8: the server says it sends 8-bit to everyone" \
        'grep -q -F "HEVC: 8-bit for every client (hevc:bit-depth:8)" "$OUT/hevc-444-8-server.log"'
    hevc hevc-444-10 :2 i444 10
    # a client that hides FRDP_3 (/gfx:...,mask:131072, its bit 17 with AV1, AV2 and HEVC built in) gets
    # 8-bit HEVC from a server set for 10, and the server says why
    HEVC_GFX=mask:131072 HEVC_DEPTH_SENT=8 hevc hevc-444-noflag :2 i444 10
    check "hevc-444-noflag: the server says the client can't decode 10-bit" \
        'grep -q "HEVC: .* can.t decode 10-bit, sending 8-bit" "$OUT/hevc-444-noflag-server.log"'
    check "hevc-444-noflag: the client offers no FRDP_3 (the mask in its /gfx list)" \
        '! grep -q "Sending RDPGFX_CAPVERSION_FRDP_3" "$OUT/hevc-444-noflag.wlog"'
    hevc hevc-1440-444-10 :3 i444 10
    hevc hevc-1440-420-10 :3 i420 10
    # where the time goes (the speed plan's S1): the same HEVC sessions on a screen with a known change
    # rate, and AV1 on both screens as controls; records only
    hevc_screen :4 1920x1080 flash
    sleep 3
    hevc hevc-444-10-flash :4 i444 10
    hevc hevc-420-8-flash :4 i420 8
    gfx_control av1-text :2 "/gfx-av1 /gfx-av2:off" "/gfx:AV2:off,AV1"
    gfx_control av1-flash :4 "/gfx-av1 /gfx-av2:off" "/gfx:AV2:off,AV1"
    hevc_pinned
}
# hevc_pinned: the 1080p text sessions again with the client and its X server on a CPU of their
# own and the server side (the shadow server, its Xvfb, the scrolling terminal) on the others: the
# frame rate a user with the client on another machine gets, when the runner's CPUs are what the
# shared sessions above fight over (probe kit-capture-timing-probe; records only)
hevc_pinned() {
    local n all pins server_pids client_pids
    n=$(nproc)
    if [ "$n" -lt 3 ]; then
        echo "INFO  pinned sessions: $n CPUs, too few to split"
        return 0
    fi
    all=0-$((n - 1))
    PIN_CLIENT=$((n - 1))
    PIN_SERVER=0-$((n - 2))
    server_pids="$(pgrep -u tester) $(pgrep -f '^Xvfb :[234] ')"
    client_pids=$(pgrep -f '^Xvfb :99 ')
    pins() {
        local p
        for p in $1; do taskset -a -cp "$2" "$p" > /dev/null 2>&1 || true; done
    }
    pins "$server_pids" "$PIN_SERVER"
    pins "$client_pids" "$PIN_CLIENT"
    hevc hevc-420-8-pinned :2 i420 8
    hevc hevc-420-10-pinned :2 i420 10
    hevc hevc-444-10-pinned :2 i444 10
    gfx_control av1-text-pinned :2 "/gfx-av1 /gfx-av2:off" "/gfx:AV2:off,AV1"
    pins "$server_pids $(pgrep -u tester)" "$all"
    pins "$client_pids" "$all"
    unset PIN_CLIENT PIN_SERVER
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

# monitors_outlive <command printing the server's log> <client's WAYLAND_DISPLAY> <its runtime dir>:
# the windows stay on their monitors when a client comes back (FreeRDP fix-shadow-mutter-last-layout,
# before it every new server began on one 1920x1080 monitor, ~5 s before the client's
# layout, and GNOME moved every window onto it and back). The same multi-screen client as
# monitors_sway (its sway still running):
# - reconnects 5 times to the same server: no virtual monitor goes and none is made;
# - then the user's server is stopped (as an update makes the session manager do) and the client
#   connects again: the new server begins with the last client's layout, and once the client is
#   in, no virtual monitor goes and none is made (they were all there before it).
# Then the remembered layout is removed, so the checks after this one begin as before.
monitors_outlive() {
    local log=$1 wl=$2 rt=$3 before i since gone made kept init
    # from the client's activation on (a new server makes its remembered monitors before that)
    after_client() { $log | tail -n +"$((before + 1))" | awk '/is activated/ { f = 1 } f'; }
    again() {
        export SDL_VIDEO_DRIVER=wayland WAYLAND_DISPLAY=$wl XDG_RUNTIME_DIR=$rt
        USER_=other PASS_=other-pw connect "$1" /gfx:AV2:off /multimon /dynamic-resolution
        unset SDL_VIDEO_DRIVER WAYLAND_DISPLAY XDG_RUNTIME_DIR
        for _ in $(seq 40); do grep -q 'Reset Graphics [0-9]*x[0-9]*, [0-9]* monitor' "$OUT/$1.wlog" 2> /dev/null && break; sleep 1; done
        sleep 5
    }
    # not counted: the server takes the client's screens as they are now (on aarch64 the hotplug
    # above may have left it another layout)
    again monitors-again-0
    kill $CPID 2> /dev/null; wait $CPID 2> /dev/null; sleep 2
    before=$($log | wc -l)
    for i in 1 2 3 4 5; do
        again "monitors-again-$i"
        kill $CPID 2> /dev/null; wait $CPID 2> /dev/null; sleep 2
    done
    since=$($log | tail -n +"$((before + 1))")
    gone=$(grep -c "its virtual monitor is gone" <<< "$since")
    made=$(grep -c "output [0-9]*: a virtual monitor of" <<< "$since")
    kept=$(grep -c "kept for the client's monitor" <<< "$since")
    check "monitors: 5 reconnects of the same client to the same server: no virtual monitor goes, none is made" \
        '[ "$gone" = 0 ] && [ "$made" = 0 ] && [ "$kept" -ge 5 ]' \
        "$gone gone, $made made, $kept kept; $(grep -oE 'Reset Graphics [0-9]+x[0-9]+, [0-9]+ monitor' "$OUT/monitors-again-5.wlog" 2> /dev/null | tail -1)"
    # a new server, as after an update (sesman stops a replaced one and starts it again)
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
    sleep 2
    before=$($log | wc -l)
    again monitors-restart
    init=$($log | tail -n +"$((before + 1))" | grep -m1 "virtual monitor of its own")
    since=$(after_client)
    gone=$(grep -c "its virtual monitor is gone" <<< "$since")
    made=$(grep -c "output [0-9]*: a virtual monitor of" <<< "$since")
    check "monitors: a server started again begins with the last client's layout; the client finds every monitor there (none goes, none is made)" \
        'grep -q "the last client.s layout" <<< "$init" && [ -n "$since" ] && [ "$gone" = 0 ] && [ "$made" = 0 ] && kill -0 $CPID' \
        "${init##*: }; after the client: $gone gone, $made made; $($log | tail -n +"$((before + 1))" | grep -m1 -oE "the last client's layout: [0-9]+ monitor\(s\)")"
    record "monitors: GNOME's scale lines after the restart: $($log | tail -n +"$((before + 1))" | grep -oE "the client asks for scale [^\"]*" | head -2 | tr '\n' ';')"
    kill $CPID 2> /dev/null; wait $CPID 2> /dev/null; sleep 2
    rm -f "/run/user/$OTHER_UID/freerdp-shadow-mutter-layout"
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
    # every event SDL queues (SDL_EVENT_LOGGING) and every one the client's loop takes (sdl_run
    # at TRACE): the backlog of update events ahead of a display event, recorded below (the
    # hotplug trace, 46540389913: 36 ahead, 3.6 s; the SDL client now keeps one pending)
    export SDL_EVENT_LOGGING=1 WLOG_FILTER=com.freerdp.client.SDL:TRACE
    USER_=other PASS_=other-pw connect monitors /gfx:AV2:off /multimon /dynamic-resolution
    unset SDL_VIDEO_DRIVER WAYLAND_DISPLAY XDG_RUNTIME_DIR SDL_LOGGING SDL_EVENT_LOGGING WLOG_FILTER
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
    # the most update events ever waiting in SDL's queue (queued minus taken): 1 when the client
    # coalesces them, dozens when it does not (and then display and input events wait behind)
    record "monitors: the client's largest backlog of update events: $(awk '
        /SDL EVENT: SDL_EVENT_USER\+1 / { q++ } /got event SDL_EVENT_USER_UPDATE/ { q-- }
        { if (q > max) max = q } END { print max + 0 }' "$OUT/monitors.wlog" 2> /dev/null)"
    kill $CPID 2> /dev/null; wait $CPID 2> /dev/null; sleep 3
    monitors_outlive "$log" "$wl" "$rt"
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
# thread_ticks <pid>: "tid name ticks" per thread (utime + stime); a name's spaces become _
thread_ticks() {
    local f
    for f in /proc/"$1"/task/*/stat; do
        awk '{ o = index($0, "("); c = 0
               for (i = length($0); i > 0; i--) if (substr($0, i, 1) == ")") { c = i; break }
               n = substr($0, o + 1, c - o - 1); gsub(/ /, "_", n)
               split(substr($0, c + 2), a, " "); print $1, n, a[12] + a[13] }' "$f" 2> /dev/null
    done
}
# thread_cpu <pid> <seconds>: the process's four busiest threads over that time, "name(tid) N%"
thread_cpu() {
    local t
    t=$(mktemp)
    thread_ticks "$1" > "$t"
    sleep "$2"
    thread_ticks "$1" | awk -v hz="$(getconf CLK_TCK)" -v s="$2" 'NR == FNR { b[$1] = $3; next }
        { d = $3 - b[$1]; if (d > 0) printf "%d %s(%s)\n", d * 100 / hz / s, $2, $1 }' "$t" - |
        sort -rn | head -4 | awk '{ printf "%s%s %d%%", (NR > 1 ? ", " : ""), $2, $1 }'
    rm -f "$t"
}
# gfx_window <server log> <from HH:MM:SS> <to>: its /gfx-stats-period lines in that time, averaged
gfx_window() {
    awk -v a="$2" -v b="$3" '/ gfx [0-9.]+ s: captured / {
        t = substr($1, 2, 8); if (t < a || t > b) next
        if (match($0, /captured [0-9]+ \([0-9.]+\/s\)/)) { v = substr($0, RSTART, RLENGTH); gsub(/.*\(|\/s\)/, "", v); c += v }
        if (match($0, /sent [0-9]+ \([0-9.]+\/s\)/)) { v = substr($0, RSTART, RLENGTH); gsub(/.*\(|\/s\)/, "", v); se += v }
        if (match($0, /encode avg [0-9.]+ ms/)) { v = substr($0, RSTART, RLENGTH); gsub(/encode avg | ms/, "", v); e += v; ne++ }
        n++ }
        END { if (!n) { printf "no server gfx stats in the window"; exit }
              printf "server captured %.1f/s, sent %.1f/s", c / n, se / n
              if (ne) printf ", encode avg %.1f ms", e / ne
              printf " (%d periods)", n }' "$1"
}
# perf <name> <server pid> <display> <frame line regex> <label>: the next 20 s of a session: the bit rate,
# the client's frames, the server's gfx stats, its CPU and busiest threads; one INFO line (the speed
# plan's S1: where a session's time goes, next87)
perf() {
    local name=$1 pid=$2 disp=$3 re=$4 label=$5 b0 b1 t0 t1 fps c thr gfx cc
    b0=$(hevc_sent)
    t0=$(date +%H:%M:%S)
    sleep 20
    b1=$(hevc_sent)
    t1=$(date +%H:%M:%S)
    if [ -z "$b0" ] || [ -z "$b1" ]; then
        echo "INFO  $name: no byte count from ss"
        return 0
    fi
    # the client's frame lines with a time in the window (its log and this script share the
    # container's clock; a run across midnight counts none)
    fps=$(awk -v a="$t0" -v b="$t1" -v re="$re" '$0 ~ re { t = substr($1, 2, 8); if (t >= a && t <= b) n++ }
        END { printf "%.1f", n / 20 }' "$OUT/$name.wlog")
    c=$(cpu "$pid" 5)
    thr=$(thread_cpu "$pid" 5)
    cc=$(content_cpu "$disp" 5)
    gfx=$(gfx_window "$OUT/$name-server.log" "$t0" "$t1")
    echo "INFO  $name: $(( (b1 - b0) * 8 / 20000 )) kbit/s at $fps frames/s over 20 s (${HEVC_SIZE[$disp]:-?}, $label, ${HEVC_CONTENT[$disp]:-scrolling text}), server CPU $c %; $gfx; busiest threads: ${thr:-?}" | tee -a "$OUT/hevc-bitrate.txt"
    # where each frame's time went in the same 20 s: the server's capture and encode timing lines
    # (shadow.frames at DEBUG, FreeRDP feature-shadow-capture-overlap), median/P90 ms; a separate
    # line, so the one above keeps its words
    echo "INFO  $name timing${PIN_CLIENT:+ (client on CPU $PIN_CLIENT, server on $PIN_SERVER)}: $(python3 /t/timing.py "$OUT/$name-server.log" "$t0" "$t1" 2>&1); the content's CPU ${cc:-?} %" |
        tee -a "$OUT/hevc-timing.txt"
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

# hevc_wayland: Boss's rule, Wayland first (2026-11-30), for the codec named with /gfx
# (2026-12-02, "once specified, no fallback"): codec_strict's cases on GNOME's own Wayland
# session (Mutter), not only on Xvfb. The unit as shipped has no HEVC (it is opt-in): it
# stops for these, a server of the test's own with /gfx-hevc runs on 3390 in the session,
# and the unit starts again after
wl_server() {  # wl_server <name> <server options...>: WL_PID is its pid
    local name=$1
    shift
    as "WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=$name-server.log nohup $SERVER /bind-address:127.0.0.1 \
        /port:3390 /sec:tls $* > $OUT/$name-server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/$name-server.log" 2> /dev/null && break; sleep 1; done
    WL_PID=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address:127.0.0.1 /port:3390" | head -1)
}
hevc_wayland() {
    as "systemctl --user stop freerdp-shadow.service" >> "$OUT/units.log" 2>&1
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    local depth
    for depth in 10 8; do
        wl_server wl-hevc444-$depth /gfx-hevc:i444
        check "wl-hevc444-$depth: the server is GNOME's (subsystem Mutter)" \
            'grep -q "subsystem: Mutter" "$OUT/wl-hevc444-$depth-server.log"'
        PORT_=3390 connect wl-hevc444-$depth /gfx:HEVC:i444:$depth
        sleep 20
        check "wl-hevc444-$depth: HEVC 4:4:4 $depth-bit asked, the session holds" 'kill -0 $CPID'
        check "wl-hevc444-$depth: at least 30 frames in HEVC 4:4:4 (HEVC444)" '[ "$(frames wl-hevc444-$depth HEVC444)" -ge 30 ]' \
            "$(codecs wl-hevc444-$depth)"
        check "wl-hevc444-$depth: the server encodes HEVC 4:4:4 $depth-bit" \
            'grep -q -F "HEVC 4:4:4 $depth-bit encoder:" "$OUT/wl-hevc444-$depth-server.log"' \
            "$(grep -ohE 'HEVC[^:]* encoder: [^)]*\)' "$OUT/wl-hevc444-$depth-server.log" | head -1)"
        kill $CPID 2> /dev/null; sleep 2
        kill "$WL_PID" 2> /dev/null; sleep 2
    done
    # what the server can't send: the client ends with the reason, never another codec
    wl_server wl-strict-trip /gfx-hevc:i420
    PORT_=3390 connect wl-strict-trip /gfx:HEVC:i444
    ends 30
    check "wl-strict-trip: 4:4:4 asked of a 4:2:0 server, the client ends with exit code 162" '[ "$RC_" = 162 ]' "exit $RC_"
    check "wl-strict-trip: it says the server can't send HEVC 4:4:4" \
        'grep -q "This server can.t send HEVC 4:4:4 (it offers .*HEVC 4:2:0" "$OUT/wl-strict-trip.wlog"'
    kill "$WL_PID" 2> /dev/null; sleep 2
    wl_server wl-depth-trip /gfx-hevc:i444 /codec:hevc:bit-depth:8
    PORT_=3390 connect wl-depth-trip /gfx:HEVC:i444:10
    ends 30
    check "wl-depth-trip: 10-bit asked of an 8-bit server, the client ends with exit code 162" '[ "$RC_" = 162 ]' "exit $RC_"
    check "wl-depth-trip: it says the server allows at most 8-bit HEVC" \
        'grep -q "The server allows at most 8-bit HEVC, but you asked for 10-bit (HEVC:i444:10)" "$OUT/wl-depth-trip.wlog"'
    kill "$WL_PID" 2> /dev/null; sleep 2
    as "pkill -x foot"
    as "systemctl --user start freerdp-shadow.service" >> "$OUT/units.log" 2>&1
    for _ in $(seq 30); do [ "$(unit ActiveState)" = active ] && break; sleep 1; done
    SPID=$(unit MainPID)
    check "the unit runs again after the HEVC sessions" '[ "$(unit ActiveState)" = active ]'
}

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
    check "it holds no UDP socket (the unit as shipped offers no UDP)" '[ -d /proc/$SPID ] && [ -z "$(udp_sockets $SPID)" ]' \
        "$(udp_sockets "$SPID" | tr '\n' ' ')"
    check "default subsystem: Mutter" 'journal | grep -q "subsystem: Mutter"'
    as "WLOG_LEVEL=INFO $SERVER /subsystem" > "$OUT/subsystem-list.txt" 2>&1
    # the picked one is starred; the server picks the first that finds a monitor, so whatever is
    # listed before it found none (KWin, built in the host since K5, comes first)
    check "/subsystem picks Mutter" \
        'grep -q "\* Mutter: [1-9]" "$OUT/subsystem-list.txt"' \
        "$(grep -ohE '[* ] [A-Za-z0-9]+: [0-9]+ monitor' "$OUT/subsystem-list.txt" | tr '\n' ',')"

    # AV1: the kit's client offers AV2 and AV1, and the server takes AV2 first: AV2 off
    # /astats: the server's screens and abilities on Mutter, recorded (4a, 2a)
    connect av1 /gfx:AV2:off /astats
    sleep 10
    record "av1 (Mutter): $(grep -ohE 'server screens: .*' "$OUT/av1.wlog" 2> /dev/null | head -1)"
    record "av1 (Mutter): $(grep -ohE 'server can: .{0,300}' "$OUT/av1.wlog" 2> /dev/null | head -1)"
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

    # HEVC as /gfx names it, on Wayland (hevc_wayland)
    hevc_wayland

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
    # GNOME has a sink (its Dummy Output here): the server makes no sink of its own, which it
    # does only for a session with none (test/kwin-host.sh checks that side)
    check "sound: a session that has a sink gets no FreeRDP speaker" \
        '! journal | grep -q "the server made its own" && ! as "pw-cli ls Node" 2> /dev/null | grep -q freerdp-speaker'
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

    # RDP's UDP: the unit's ExecStart gets /multitransport, as `rdp-kit-server install --udp`
    # writes it; what follows (another account, the stop) then runs on a server that offers UDP.
    # (a restart by hand: NRestarts, which the stop's check reads, counts only Restart=)
    listening=$(journal | grep -c "Listening on")
    as "sed -i '/^ExecStart=/ s|\$| /multitransport|' ~/.config/systemd/user/freerdp-shadow.service \
        && systemctl --user daemon-reload && systemctl --user restart freerdp-shadow.service" \
        >> "$OUT/install.log" 2>&1
    for _ in $(seq 60); do [ "$(journal | grep -c "Listening on")" -gt "$listening" ] && break; sleep 1; done
    SPID=$(unit MainPID)
    check "udp: the unit with /multitransport runs the server" \
        '[ "$(unit ActiveState)" = active ] && unit ExecStart | grep -q -- "/multitransport"' "pid $SPID"
    check "udp: no UDP socket before a client connects" '[ -d /proc/$SPID ] && [ -z "$(udp_sockets $SPID)" ]' \
        "$(udp_sockets "$SPID" | tr '\n' ' ')"
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    udp_session journal
    as "pkill -x foot"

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

    # RDP's UDP through the session manager (--udp): it owns 127.0.0.1:3388/udp as root and relays
    # each tunnel to the user's shadow server, which it starts with /multitransport (tester's
    # running one goes first, so that the next connection starts it so). The shadow server holds
    # no UDP port itself: only its end of a socket pair, which is no inet socket
    # with it, TCP's congestion control for the clients' connections (--tcp-congestion, FreeRDP
    # next90): bbr, so that the root path is checked live (the session manager sets it on the
    # client's socket before its privilege drop); only when this session manager lists the option
    tcpcc=""
    if /opt/freerdp-host/bin/freerdp-shadow-sesman --help 2>&1 | grep -q -- "--tcp-congestion"; then
        tcpcc="--tcp-congestion bbr "
    fi
    sed -i "s|bin/freerdp-shadow-sesman --bind|bin/freerdp-shadow-sesman ${tcpcc}--udp --bind|" \
        /etc/systemd/system/freerdp-shadow-sesman.service
    as "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
    { systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service; } >> "$OUT/install.log" 2>&1
    for _ in $(seq 30); do sesman | grep -q "relayed to each user's shadow server" && break; sleep 1; done
    SESMAN_PID=$(systemctl show freerdp-shadow-sesman -p MainPID --value)
    check "sesman udp: --udp, it owns 127.0.0.1:3388/udp (as root)" \
        'sesman | grep -q "UDP on 127.0.0.1:3388, relayed to each user" && udp_sockets "$SESMAN_PID" | grep -q -x "0100007F:0D3C"' \
        "$(udp_sockets "$SESMAN_PID" | tr '\n' ' ')"
    as "nohup foot sh -c '$CLOCK' > /tmp/foot-clock.log 2>&1 &"
    before=$(sesman | wc -l); sbefore=$(sesman_shadow | wc -l)
    since_s() { sesman | tail -n +$((before + 1)); }
    since_sh() { sesman_shadow | tail -n +$((sbefore + 1)); }
    connect sesman-udp /gfx:AV2:off /multitransport:udp +auto-reconnect
    sleep 25
    if [ -n "$tcpcc" ]; then
        # the session manager's end of the client's connection (it owns 127.0.0.1:3388 as root)
        ss -tni state established "( sport = :3388 )" > "$OUT/sesman-tcpcc-ss.txt" 2>&1
        check "sesman tcp: the session manager put the client's connection on BBR (--tcp-congestion bbr, as root)" \
            'since_s | grep -q "TCP congestion control bbr (asked for bbr)"' \
            "$(since_s | grep -o 'TCP congestion control [a-z0-9]* (asked for [a-z0-9]*)' | tail -1)"
        check "sesman tcp: ss -ti on its end of the client's connection says bbr" \
            'grep -q -w "bbr" "$OUT/sesman-tcpcc-ss.txt"' \
            "$(grep -o -w 'bbr\|cubic\|reno' "$OUT/sesman-tcpcc-ss.txt" | sort | uniq -c | tr '\n' ' ')"
    else
        echo "SKIP  sesman tcp: this session manager has no --tcp-congestion (FreeRDP before next90)"
    fi
    n1=$(frames sesman-udp AV1)
    sleep 10
    n2=$(frames sesman-udp AV1)
    check "sesman udp: the shadow server was started with /multitransport" \
        'grep -q -- "/multitransport" /proc/$(shadow_pid)/cmdline 2> /dev/null' "pid $(shadow_pid)"
    check "sesman udp: the session manager relays the connection's UDP, the shadow server says so" \
        'since_s | grep -q "relaying its UDP" && since_sh | grep -q "UDP relayed by the session manager"'
    check "sesman udp: the tunnel is accepted, Soft-Sync moves the dynamic channels onto it" \
        'since_sh | grep -q "client accepted the reliable UDP tunnel" && since_sh | grep -q -E "Soft-Sync Request: [1-9][0-9]* dynamic channel" && since_sh | grep -q "Soft-Sync Response: the client writes on the reliable UDP tunnel"' \
        "$(since_sh | grep -o -E 'Soft-Sync Request: [0-9]+' | tail -1)"
    check "sesman udp: the user's shadow server holds no UDP port of its own" \
        '[ -n "$(shadow_pid)" ] && [ -z "$(udp_sockets "$(shadow_pid)")" ]' "$(udp_sockets "$(shadow_pid)" | tr '\n' ' ')"
    check "sesman udp: the session holds, at least 20 frames in AV1 and more than 5 in the last 10 s" \
        'kill -0 $CPID && [ "${n1:-0}" -ge 20 ] && [ $((n2 - n1)) -gt 5 ]' "$n1 then $n2; $(codecs sesman-udp)"
    # the UDP path dropped in the middle (tc on lo): the connection ends, the client comes back by
    # itself through the session manager on TCP, and the picture goes on
    acts=$(sesman_shadow | grep -c "is activated")
    tc qdisc add dev lo root handle 1: prio 2> "$OUT/tc-sesman.log" &&
        tc filter add dev lo parent 1: protocol ip prio 1 u32 match ip protocol 17 0xff \
            match ip dport 3388 0xffff action drop 2>> "$OUT/tc-sesman.log" &&
        tc filter add dev lo parent 1: protocol ip prio 2 u32 match ip protocol 17 0xff \
            match ip sport 3388 0xffff action drop 2>> "$OUT/tc-sesman.log" && dropped=1 || dropped=0
    check "sesman udp lost: UDP on port 3388 dropped (tc on lo)" '[ "$dropped" = 1 ]' "$(tr '\n' ' ' < "$OUT/tc-sesman.log")"
    sleep 45
    n1=$(frames sesman-udp AV1)
    sleep 10
    n2=$(frames sesman-udp AV1)
    check "sesman udp lost: the client came back by itself (a second login) and the frames go on" \
        'kill -0 $CPID && [ "$(sesman_shadow | grep -c "is activated")" -gt "$acts" ] && [ $((n2 - n1)) -gt 5 ]' \
        "$n1 then $n2"
    record "sesman udp lost: ended by $(udp_ended_by sesman_shadow "$OUT/sesman-udp.wlog")"
    tc qdisc del dev lo root 2> /dev/null
    kill $CPID 2> /dev/null; sleep 2
    # a client that keeps to TCP (the kit's client unticked) through the same session manager
    connect sesman-udp-tcp /gfx:AV2:off
    sleep 15
    n=$(frames sesman-udp-tcp AV1)
    check "sesman udp: a client that keeps to TCP holds, at least 20 frames in AV1" \
        'kill -0 $CPID && [ "${n:-0}" -ge 20 ]' "$(codecs sesman-udp-tcp)"
    kill $CPID 2> /dev/null; sleep 2
    as "pkill -x foot"
    check "sesman udp: the session manager still runs" '[ "$(systemctl show freerdp-shadow-sesman -p ActiveState --value)" = active ]'

    gnome_pick
    gnome_some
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
    pkill -u other -x foot
    check "sesman headless: the GNOME keeps running after the client leaves" \
        'systemctl is-active --quiet freerdp-sesman-gnome-other.service'
    # UDP into the headless session too (the session manager has --udp from its UDP checks
    # above, and started other's shadow server after that, so with /multitransport)
    as_other "nohup foot sh -c '$CLOCK' > /tmp/foot-clock-other.log 2>&1 &"
    hbefore=$(other_shadow | wc -l)
    USER_=other PASS_=other-pw connect sesman-headless-udp /gfx:AV2:off /multitransport:udp
    sleep 25
    hsince() { other_shadow | tail -n +$((hbefore + 1)); }
    check "sesman headless udp: the session manager relays its UDP, the tunnel is accepted, Soft-Sync moves the channels" \
        'hsince | grep -q "UDP relayed by the session manager" && hsince | grep -q "client accepted the reliable UDP tunnel" && hsince | grep -q -E "Soft-Sync Request: [1-9][0-9]* dynamic channel"' \
        "$(hsince | grep -o -E 'Soft-Sync Request: [0-9]+' | tail -1)"
    check "sesman headless udp: the session holds, at least 20 frames in AV1 with the screen changing" \
        'kill -0 $CPID && [ "$(frames sesman-headless-udp AV1)" -ge 20 ]' "$(codecs sesman-headless-udp)"
    kill $CPID 2> /dev/null; sleep 2
    pkill -u other -x foot
    # two addresses (FreeRDP release-20261202.15: --bind takes a list): the session manager listens
    # on 127.0.0.1 and 127.0.0.2, TCP and RDP's UDP on each; a client over the second gets its UDP
    # tunnel relayed as over the first. Then back to the one address for what follows.
    if /opt/freerdp-host/bin/freerdp-shadow-sesman --help 2>&1 | grep -q -- "--missing-address"; then
        sed -i "s|--bind 127.0.0.1 |--bind 127.0.0.1,127.0.0.2 |" /etc/systemd/system/freerdp-shadow-sesman.service
        mbefore=$(sesman | wc -l)
        { systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service; } >> "$OUT/install.log" 2>&1
        for _ in $(seq 30); do sesman | tail -n +$((mbefore + 1)) | grep -q "relayed to each user's shadow server" && break; sleep 1; done
        SESMAN_PID=$(systemctl show freerdp-shadow-sesman -p MainPID --value)
        check "sesman two addresses: listening on 127.0.0.1:3388 and 127.0.0.2:3388, TCP and UDP (as root)" \
            'sesman | tail -n +$((mbefore + 1)) | grep -q "listening on 127.0.0.1:3388 and 127.0.0.2:3388" && sesman | tail -n +$((mbefore + 1)) | grep -q "UDP on 127.0.0.1:3388 and 127.0.0.2:3388, relayed" && udp_sockets "$SESMAN_PID" | grep -q -x "0100007F:0D3C" && udp_sockets "$SESMAN_PID" | grep -q -x "0200007F:0D3C"' \
            "$(sesman | tail -n +$((mbefore + 1)) | grep -E "listening on|UDP on" | tr '\n' ' ') sockets $(udp_sockets "$SESMAN_PID" | tr '\n' ' ')"
        as_other "nohup foot sh -c '$CLOCK' > /tmp/foot-clock-other.log 2>&1 &"
        hbefore=$(other_shadow | wc -l)
        HOST_=127.0.0.2 USER_=other PASS_=other-pw connect sesman-bind2-udp /gfx:AV2:off /multitransport:udp
        sleep 25
        check "sesman two addresses: a client over 127.0.0.2 gets its UDP relayed, the tunnel is accepted, at least 20 AV1 frames" \
            'hsince | grep -q "UDP relayed by the session manager" && hsince | grep -q "client accepted the reliable UDP tunnel" && kill -0 $CPID && [ "$(frames sesman-bind2-udp AV1)" -ge 20 ]' \
            "$(codecs sesman-bind2-udp)"
        kill $CPID 2> /dev/null; sleep 2
        pkill -u other -x foot
        sed -i "s|--bind 127.0.0.1,127.0.0.2 |--bind 127.0.0.1 |" /etc/systemd/system/freerdp-shadow-sesman.service
        { systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service; } >> "$OUT/install.log" 2>&1
        for _ in $(seq 30); do [ -n "$(listeners)" ] && break; sleep 1; done
    else
        record "sesman two addresses: this session manager takes one --bind address (before release-20261202.15)"
    fi
    # #459: a full-screen window that closes while a client is connected; the client must end on
    # the desktop, not the window's last frame. Where it was found: the session manager's headless
    # GNOME (RecordVirtual) at 2560x1440. Mutter sends one picture of the desktop, then pointer
    # buffers; FreeRDP lost that picture when it came during an encode (kit trace runs 46573420194:
    # 3 of 10 closes right, 46578905158 with the fix: 10 of 10). The animation's coloured stripes
    # (mean brightness about 0.49) against the desktop (about 0.29).
    fsclose_kind() {
        convert "$1" -colorspace gray -format '%[fx:mean]' info: 2> /dev/null |
            awk '{ print ($1 < 0.05) ? "black" : ($1 < 0.38) ? "desktop" : "stripes" }'
    }
    Xvfb :98 -noreset -screen 0 2560x1440x24 > "$OUT/xvfb-client-1440.log" 2>&1 &
    fsxpid=$!
    sleep 2
    fsclose=""
    for n in 1 2 3; do
        hbefore=$(other_shadow | wc -l)
        DISPLAY_=:98 SIZE_=2560x1440 USER_=other PASS_=other-pw connect "fsclose-$n" /gfx:AV2:off
        for _ in $(seq 60); do hsince | grep -q "is activated" && break; sleep 1; done
        sleep 8
        as_other "systemd-run --user --unit=fs-anim --setenv=GSK_RENDERER=cairo python3 /t/fullscreen-anim.py 2560 1440" >> "$OUT/units.log" 2>&1
        sleep 15
        as_other "systemctl --user stop fs-anim" >> "$OUT/units.log" 2>&1
        sleep 8
        fswid=$(DISPLAY=:98 xdotool search --pid $CPID 2> /dev/null | tail -1)
        DISPLAY=:98 import -window "${fswid:-root}" "$OUT/fsclose-$n-client.png" 2> /dev/null
        fsclose="$fsclose$(fsclose_kind "$OUT/fsclose-$n-client.png") "
        kill $CPID 2> /dev/null; sleep 2
    done
    kill $fsxpid 2> /dev/null
    check "sesman headless: a full-screen window closed, the client ends on the desktop (3 of 3, #459)" \
        '[ "$fsclose" = "desktop desktop desktop " ]' \
        "${fsclose}; asked Mutter for a whole frame $(other_shadow | grep -c "asking Mutter for a whole frame") time(s)"
    # the soak, on request (SOAK_SECS from test/linux-host.sh)
    if [ "${SOAK_SECS:-0}" -gt 0 ]; then
        mkdir -p /etc/systemd/system/freerdp-shadow-sesman.service.d
        soak "$SOAK_SECS"
    fi
    # typing with a video playing: the server must read the keys while it encodes (FreeRDP's input
    # thread, next88). 20 keys every 300 ms into a terminal beside a 960x540 video, AV1 at
    # 1920x1080; from the server's own lines at DEBUG (shadow.input: each key, shadow.frames: each
    # frame sent) the keys taken within 2 ms after a frame went out: before the input thread 57 to
    # 60 of 60, with it 0 to 5 (kit trace run 46593478053). Runner-independent; the time from the
    # typed key to the client's next frame is recorded for the trend.
    mkdir -p /etc/systemd/system/freerdp-shadow-sesman.service.d
    printf '[Service]\nExecStart=\nExecStart=%s\n' \
        "$(systemctl show -p ExecStart --value freerdp-shadow-sesman.service | sed -E 's/.*argv\[\]=([^;]*);.*/\1/') /log-level:INFO /log-filters:com.freerdp.server.shadow.input:DEBUG,com.freerdp.server.shadow.frames:DEBUG" \
        > /etc/systemd/system/freerdp-shadow-sesman.service.d/typing.conf
    systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
    for _ in $(seq 30); do [ -n "$(listeners)" ] && break; sleep 1; done
    Xvfb :98 -noreset -screen 0 1920x1080x24 > "$OUT/xvfb-client-typing.log" 2>&1 &
    typxpid=$!
    sleep 2
    hbefore=$(other_shadow | wc -l)
    DISPLAY_=:98 SIZE_=1920x1080 USER_=other PASS_=other-pw connect typing /gfx:AV2:off
    for _ in $(seq 60); do hsince | grep -q "is activated" && break; sleep 1; done
    sleep 4
    as_other "systemd-run --user --unit=typing-video --setenv=GSK_RENDERER=cairo python3 /t/fullscreen-anim.py 960 540 window" >> "$OUT/units.log" 2>&1
    sleep 2
    as_other "nohup foot > /tmp/foot-typing.log 2>&1 &"
    sleep 4
    rm -f "$OUT/typing-typer.txt"
    for n in $(seq 20); do
        echo "type $(date +%T.%3N)" >> "$OUT/typing-typer.txt"
        DISPLAY=:98 xdotool key "$(printf '%s' abcdefghijklmnopqrst | cut -c"$n")" 2> /dev/null
        sleep 0.3
    done
    sleep 2
    hsince > "$OUT/typing-server.log"
    kill $CPID 2> /dev/null; sleep 1
    as_other "systemctl --user stop typing-video; pkill -x foot" >> "$OUT/units.log" 2>&1
    kill $typxpid 2> /dev/null
    typing=$(python3 /t/keywait.py "$OUT/typing-server.log" "$OUT/typing.wlog" "$OUT/typing-typer.txt" 2>&1)
    typbehind=$(echo "$typing" | sed -nE 's/^behind ([0-9]+) of ([0-9]+).*/\1/p')
    typkeys=$(echo "$typing" | sed -nE 's/^behind ([0-9]+) of ([0-9]+).*/\2/p')
    # Only recorded: "behind" (keys taken within 2 ms after "frame sent") also counts the client's
    # own pumping. The SDL client sends a waiting key when a frame wakes its event loop, so keys
    # arrive right after the server's sends with no hold on the server (next88's round 46604507891:
    # 10 of 20 at 0-2 ms, chance about 11 %). The hold itself is checked: keys the server read
    # between "encode begins" and "encode ends" (FreeRDP next89, shadow.frames). Without FreeRDP's
    # input thread the client thread reads the connection only between its encodes, so none is
    # inside; with it about the encode duty's share is (run 46666648305, x86_64: 18 of 26 at 69 %,
    # 18.0 by chance; sd ~2.4, so at least 5 is ~5 sd below). Checked on x86_64; recorded on
    # aarch64, where the server waits for the client's frame acknowledgements and the SDL client
    # sends its key with one: each key came ~5 ms before the next encode, after ~100 ms idle (1 of 28
    # at 52 %), so none inside is no hold there.
    typinside=$(echo "$typing" | sed -nE 's/.*; inside ([0-9]+) of [0-9]+ \([0-9]+ encodes, duty [0-9]+ %\).*/\1/p')
    check "sesman headless: typing beside a playing video, the keys reach the server (at least 18 of 20)" \
        '[ "${typkeys:-0}" -ge 18 ]' "$typing"
    # The hold is a yes or no: without the input thread the thread that encodes is the one that
    # reads keys, so no key can be logged between "encode begins" and "encode ends"; one inside
    # shows it. How many more depends on when the client sends its keys, and the SDL client sends
    # a waiting key when a frame arrives, so with fewer frames more keys fall between encodes:
    # next92's round 46839151397 had 2 of 29 inside (Mutter 481 captures, 270 encodes, duty 57 %)
    # against next91's 20 of 26 (855, 462, 71 %) on the same server code, a busier runner. The
    # count, the encodes and the duty are recorded for the trend; the bar of 5 is gone.
    if [ "$(uname -m)" = x86_64 ]; then
        check "sesman headless: typing beside a playing video, the server reads keys while it encodes (at least 1 inside an encode)" \
            '[ "${typinside:-0}" -ge 1 ]' "$(echo "$typing" | grep -oE 'inside .*')"
    else
        record "typing beside a playing video, keys inside an encode (aarch64: recorded only, the client's keys come with its frame acknowledgements): $(echo "$typing" | grep -oE 'inside .*')"
    fi
    record "typing beside a playing video (AV1 1920x1080): $typing"
    record "typing beside a playing video, where a frame's time went (Mutter, median/P90): $(python3 /t/timing.py "$OUT/typing-server.log" 2>&1)"
    rm -f /etc/systemd/system/freerdp-shadow-sesman.service.d/typing.conf
    systemctl daemon-reload && systemctl restart freerdp-shadow-sesman.service
    as_other "systemctl --user stop freerdp-sesman-shadow.service" >> "$OUT/units.log" 2>&1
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
    # mode quic (a probe: host and client built with QUIC=1): only RDP over QUIC against TCP
    if [ "$MODE" = quic ]; then
        quic_compare
        chmod -R a+rX "$OUT"
        echo "passed $pass, failed $fail"
        [ $fail = 0 ]
        exit
    fi
    as "WLOG_LEVEL=INFO $SERVER /subsystem" > "$OUT/subsystem-list.txt" 2>&1
    check "/subsystem picks X11 outside GNOME" \
        'grep -q "\* X11: [1-9]" "$OUT/subsystem-list.txt" && grep -q "  Mutter: 0" "$OUT/subsystem-list.txt"' \
        "$(grep -ohE '[* ] [A-Za-z0-9]+: [0-9]+ monitor' "$OUT/subsystem-list.txt" | tr '\n' ',')"
    as "WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=server.log WLOG_FILTER=com.freerdp.codec.av1:DEBUG nohup $ARGS /subsystem:x11 > $OUT/server.out 2>&1 &"
    for _ in $(seq 30); do grep -q "Listening on" "$OUT/server.log" 2> /dev/null && break; sleep 1; done
    SPID=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address" | head -1)
    check "it listens on 127.0.0.1:3388 only" '[ "$(listeners)" = "0100007F:0D3C" ]' "$(listeners | tr '\n' ' ')"
    check "it holds no UDP socket (the unit as shipped offers no UDP)" '[ -d /proc/$SPID ] && [ -z "$(udp_sockets $SPID)" ]' \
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
    # UDP asked for (/multitransport:udp) from a server that offers none (the unit as shipped,
    # no /multitransport): the session stays on TCP, no crash, no hang, no UDP socket
    connect udp /gfx:AV2:off /multitransport:udp
    sleep 15
    n=$(frames udp AV1)
    check "udp: /multitransport:udp to a server that offers no UDP, the session holds on TCP" 'kill -0 $CPID'
    check "udp: at least 20 frames in AV1" '[ "${n:-0}" -ge 20 ]' "$(codecs udp)"
    check "udp: a server that offers no UDP opens no UDP socket" '[ -z "$(udp_sockets $SPID)" ]' \
        "$(udp_sockets "$SPID" | tr '\n' ' ')"
    kill $CPID 2> /dev/null; sleep 2
    check "udp: the server still runs" 'kill -0 $SPID'
    # the same server with /multitransport (`rdp-kit-server install --udp`); everything after this
    # runs on a server that offers UDP. Its log goes on in the same file (WLog appends).
    kill $SPID 2> /dev/null
    for _ in $(seq 10); do kill -0 $SPID 2> /dev/null || break; sleep 1; done
    listening=$(grep -c "Listening on" "$OUT/server.log")
    as "WLOG_LEVEL=INFO WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH=$OUT \
        WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=server.log WLOG_FILTER=com.freerdp.codec.av1:DEBUG nohup $ARGS /multitransport /gfx-stats-period:5 /subsystem:x11 >> $OUT/server.out 2>&1 &"
    for _ in $(seq 30); do [ "$(grep -c "Listening on" "$OUT/server.log")" -gt "$listening" ] && break; sleep 1; done
    SPID=$(pgrep -u tester -f "freerdp-shadow-cli /bind-address" | head -1)
    check "udp: the server with /multitransport runs, no UDP socket before a client connects" \
        '[ -d /proc/$SPID ] && grep -q -- "/multitransport" /proc/$SPID/cmdline && [ -z "$(udp_sockets $SPID)" ]' \
        "pid $SPID"
    udp_session "cat $OUT/server.log"
    udp_loss "cat $OUT/server.log"
    # AV1 4:2:0, the xterm's clock changing
    i420 "cat $OUT/server.log"
    # HEVC in its four modes from the host's software encoder (Kvazaar), on servers of their own
    hevc_modes
    codec_strict
    abilities_told
    screens_told
    hevc_open_chroma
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
