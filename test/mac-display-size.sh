#!/bin/bash
# The runner's display "without a size" (the product owner's row; the SDL client, the #14090 guard).
# Under load (probe-reactivation v2, run 46198558332) 121 of 240 clients stopped before connecting
# with "none of the 1 displays has a usable size", each one at least 2.5 s after the window that
# measures the display got its renderer: SDL's Cocoa_SyncWindow waits 2.5 s for the fullscreen
# transition, then SdlWindow::query() gave up. Two arms of the same client, one FreeRDP commit apart:
#   log  FreeRDP bc7a18be9: says why (the probe window did not settle, with the times) and logs what
#        SDL knows of the display when the guard fires (bounds, usable bounds, modes, content scale)
#   fix  FreeRDP ef4911536: the same, and measures the display itself when the window did not settle
# The load is v2's (LOAD=1: apps opening, a sound, a screen recording, one niced busy loop per core).
# Each client is asked to stop after 6 s and its log is read only once it has exited (v2's trap: a
# loaded client outlives SIGTERM by minutes, so its log was read too early).
# v4 (OVERLAP=k): v3 (run 46202615305) never missed the 2.5 s: its clients exited after 6 s, while
# v2's guard hits came with 10-16 earlier clients still alive. So the last k clients stay up while
# the next ones start, as in v2.
# CHECKS (arm fix): no client stops at the guard; with OVERLAP, the window did not settle at least
# once, the display was measured instead, and each such client connected and got frames; without
# it, at least 3/4 of the clients connect. Everything
# else is RECORDED: how often the window did not settle (0 means the load did not reproduce it), the
# display lines of the first guard hit, the measured times.
#   [LOAD=1] [OVERLAP=k] test/mac-display-size.sh <host dir (holds FreeRDP-Shadow.app)> <client dir (holds bin/sdl-freerdp)> <out dir> [N] [arm]
# Prints PASS/FAIL/RECORD lines; exits 0 only when every check passed. Bash 3.2 is enough here.
set -u
HOSTDIR=$1; CLIENTDIR=$2; OUT=$3; N=${4:-80}; ARM=${5:-fix}; LOAD=${LOAD:-0}; OVERLAP=${OVERLAP:-0}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
SERVER="$HOSTDIR/FreeRDP-Shadow.app/Contents/MacOS/freerdp-shadow-cli"
CLIENT="$CLIENTDIR/bin/sdl-freerdp"
# the plist's arguments, without its address and port (build/macos/org.freerdp.shadow.plist)
PLIST_ARGS="/sec:tls /gfx-av1 /gfx-av2 -gfx-avc444 /gfx-hevc:i420"
PORT=4497
fails=0
checks=0
check() {  # check <name> <0|1> [detail]
    checks=$((checks + 1))
    if [ "$2" = 1 ]; then echo "PASS  $1${3:+  ($3)}"; else echo "FAIL  $1${3:+  ($3)}"; fails=$((fails + 1)); fi
}
record() { echo "RECORD  $*"; }
listening() { nc -z 127.0.0.1 "$1" 2> /dev/null; }
count() { grep -c "$1" "$2" 2> /dev/null || true; }

export WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT"
# shellcheck disable=SC2086 # the plist's arguments are words
WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="server.wlog" "$SERVER" /bind-address:127.0.0.1 /port:$PORT \
    $PLIST_ARGS -auth > "$OUT/server.out" 2>&1 &
SRV=$!
for _ in $(seq 1 30); do listening $PORT && break; sleep 1; done
listening $PORT && ok=1 || ok=0
check "server ($PLIST_ARGS) listens on $PORT" $ok
[ $ok = 1 ] || { echo "$fails failed"; exit 1; }

LOADPIDS=""
LOADDIR=$(mktemp -d)   # the recordings: big, kept off the uploaded out dir
start_load() {
    : > "$OUT/load-motion.txt"; : > "$OUT/load-sound.txt"; : > "$OUT/load-record.txt"
    ( while :; do open -a Calculator; sleep 2; open -a "System Settings"; sleep 2
          osascript -e 'quit app "Calculator"'; sleep 1; osascript -e 'quit app "System Settings"'
          echo cycle >> "$OUT/load-motion.txt"; sleep 1; done ) > /dev/null 2>&1 &
    LOADPIDS="$LOADPIDS $!"
    ( while :; do if afplay /System/Library/Sounds/Submarine.aiff; then echo ok; else echo "rc $?"; sleep 1; fi
          done >> "$OUT/load-sound.txt" ) 2>> "$OUT/load-sound.txt" &
    LOADPIDS="$LOADPIDS $!"
    ( i=0; while :; do i=$((i + 1))
          if screencapture -x -V 60 "$LOADDIR/rec-$i.mov"; then echo "piece $i"; else echo "rc $? piece $i"; sleep 5; fi
          done >> "$OUT/load-record.txt" ) 2>> "$OUT/load-record.txt" &
    LOADPIDS="$LOADPIDS $!"
    ncpu=$(sysctl -n hw.ncpu 2> /dev/null || echo 2)
    for _ in $(seq 1 "$ncpu"); do nice -n 10 sh -c 'while :; do :; done' & LOADPIDS="$LOADPIDS $!"; done
    record "load on: motion, sound, screen recording, $ncpu niced busy loops"
}
stop_load() {
    [ -n "$LOADPIDS" ] || return 0
    # shellcheck disable=SC2086 # a list of pids
    kill $LOADPIDS 2> /dev/null; LOADPIDS=""
    killall afplay screencapture 2> /dev/null
    osascript -e 'quit app "Calculator"' -e 'quit app "System Settings"' > /dev/null 2>&1
    record "load ran: $(grep -c cycle "$OUT/load-motion.txt") motion cycles, $(grep -c '^ok' "$OUT/load-sound.txt") sounds played, $(grep -c '^piece' "$OUT/load-record.txt") recording pieces ($(ls "$LOADDIR" | wc -l | tr -d ' ') files)"
}
trap 'stop_load; kill $SRV 2> /dev/null' EXIT
[ "$LOAD" = 1 ] && start_load

# stop <pid>: SIGTERM, then up to 20 s for the exit, then SIGKILL; prints how it ended
stop() {
    kill "$1" 2> /dev/null
    for _ in $(seq 1 40); do kill -0 "$1" 2> /dev/null || { echo exited; return; }; sleep 0.5; done
    kill -9 "$1" 2> /dev/null; echo killed
}

connected=0; guard=0; unsettled=0; measured=0; fellback=0; fellback_connected=0; fellback_framed=0
framed=0; killed=0; first_guard=""; maxalive=0
# finish <i>: stop client i, then read its log (it has exited)
finish() {
    local name how log g u fb ms cs f
    name=$(printf "connect-%02d" "$1")
    how=$(stop "${PIDS[$1]}")
    [ "$how" = killed ] && killed=$((killed + 1))
    log="$OUT/$name.wlog"
    g=$(count "displays has a usable size" "$log")
    u=$(count "did not settle" "$log")
    fb=$(count "measuring the display" "$log")
    ms=$(grep -m1 -oE 'by a window in [0-9]+ ms' "$log" 2> /dev/null | grep -oE '[0-9]+' || true)
    cs=$(count "CONNECTION_STATE_" "$log")
    f=$(count "Got GFX RDPGFX_CODECID_" "$log")
    [ "${g:-0}" -gt 0 ] && { guard=$((guard + 1)); [ -n "$first_guard" ] || first_guard=$log; }
    [ "${u:-0}" -gt 0 ] && unsettled=$((unsettled + 1))
    [ -n "$ms" ] && measured=$((measured + 1))
    [ "${cs:-0}" -gt 0 ] && connected=$((connected + 1))
    [ "${f:-0}" -gt 0 ] && framed=$((framed + 1))
    if [ "${fb:-0}" -gt 0 ]; then
        fellback=$((fellback + 1))
        [ "${cs:-0}" -gt 0 ] && fellback_connected=$((fellback_connected + 1))
        [ "${f:-0}" -gt 0 ] && fellback_framed=$((fellback_framed + 1))
    fi
    record "$name: $how, guard ${g:-0}, not settled ${u:-0}, measured the display ${fb:-0}, window ${ms:--} ms, connected $([ "${cs:-0}" -gt 0 ] && echo 1 || echo 0), frames ${f:-0}"
}
PIDS=()
for i in $(seq 1 "$N"); do
    name=$(printf "connect-%02d" "$i")
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$name.wlog" "$CLIENT" /v:127.0.0.1:$PORT /u:probe /p:probe \
        /cert:ignore /sec:tls /size:1280x720 > "$OUT/$name.out" 2>&1 &
    PIDS[i]=$!
    sleep 6
    alive=0
    for j in $(seq $((i > OVERLAP ? i - OVERLAP : 1)) "$i"); do kill -0 "${PIDS[j]}" 2> /dev/null && alive=$((alive + 1)); done
    [ $alive -gt $maxalive ] && maxalive=$alive
    # OVERLAP=k: the last k clients stay up while the next starts (v2's pile-up); 0: each stops after 6 s
    [ "$i" -gt "$OVERLAP" ] && finish $((i - OVERLAP))
done
for i in $(seq $((N > OVERLAP ? N - OVERLAP + 1 : 1)) "$N"); do finish "$i"; done
stop_load
kill $SRV 2> /dev/null; sleep 2

record "arm $ARM, load $LOAD, overlap $OVERLAP (at most $maxalive clients alive): $N clients, guard $guard, window not settled $unsettled, measured the display $fellback ($fellback_connected of them connected, $fellback_framed framed), measured by a window $measured, connected $connected, framed $framed, killed after 20 s $killed"
if [ -n "$first_guard" ]; then
    record "first guard hit: $(basename "$first_guard")"
    grep -E "did not settle|no window to measure|has no usable size|displays has a usable size|display [0-9]+ ('|bounds|usable bounds|desktop mode|current mode)" "$first_guard" |
        sed -E 's/^.*\]: /RECORD    /'
fi
[ "$unsettled" -gt 0 ] || record "the window always settled: the load did not reproduce the row (inconclusive)"
if [ "$ARM" = fix ]; then
    [ "$guard" = 0 ] && ok=1 || ok=0
    check "no client stops at \"none of the displays has a usable size\"" $ok "$guard of $N"
    if [ "$OVERLAP" -gt 0 ]; then
        # v4: the pile-up must make the window miss its 2.5 s, and the fallback must carry those clients
        [ "$unsettled" -gt 0 ] && [ "$fellback" -gt 0 ] && ok=1 || ok=0
        check "the window did not settle and the display was measured instead" $ok "not settled $unsettled, measured the display $fellback"
        [ "$fellback" -gt 0 ] && [ "$fellback_connected" = "$fellback" ] && [ "$fellback_framed" = "$fellback" ] && ok=1 || ok=0
        check "every client that measured the display connected and got frames" $ok "connected $fellback_connected, framed $fellback_framed of $fellback"
    else
        [ "$connected" -ge $((N * 3 / 4)) ] && ok=1 || ok=0
        check "at least 3/4 of the $N clients connected" $ok "$connected"
    fi
fi
echo "$fails failed"
[ $fails = 0 ]
