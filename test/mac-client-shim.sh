#!/bin/bash
# bin/sdl-freerdp is a shell script that execs FreeRDP.app's client (build/macos/client-shim.sh):
# old command lines must behave as before. On the macOS runner (kit.yml's macos job; from the
# probe probe-camera-mac's check-shim.sh):
#
#   mac-client-shim.sh <client package dir (unpacked sdl3-freerdp-*-macos-arm64)> <out dir>
#
# - --version, /help and /buildconfig: the same exit code and the same stdout through the shim as
#   from the app's binary itself (run by the very path the shim execs, so argv[0] is the same)
# - a bad option: the client's own non-zero exit code comes through
# - exec, not a child: the pid the caller started is the client's (what rdp-kit-client kills)
# - through a symlink to the shim (a PATH folder): the same as above
# - the process that macOS holds responsible (TCC asks for its permission): the client itself
#   through the shim (FreeRDP.app/Contents/MacOS/freerdp-disclaim), whoever started it; without
#   the helper (FREERDP_NO_DISCLAIM=1) the starter's, as before (INFO: the control)
# Bash 3.2 is enough.
set -u
PKG=$(cd "$1" && pwd); OUT=$2
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
SHIM=$PKG/bin/sdl-freerdp
REAL=$PKG/bin/../FreeRDP.app/Contents/MacOS/sdl-freerdp
fails=0
check() { if [ "$2" = 1 ]; then echo "PASS  $1${3:+  ($3)}"; else echo "FAIL  $1${3:+  ($3)}"; fails=$((fails + 1)); fi; }

file "$SHIM" | tee "$OUT/shim-file.txt"
head -c 2 "$SHIM" | grep -q '#!' && ok=1 || ok=0
check "bin/sdl-freerdp is a script (the shim), the client is in FreeRDP.app" "$ok"

same() {  # same <name> <shim> <args...>: exit code and stdout of the shim and of the binary
    local name=$1 shim=$2; shift 2
    "$shim" "$@" > "$OUT/$name.shim.out" 2> "$OUT/$name.shim.err"; local rs=$?
    "$REAL" "$@" > "$OUT/$name.real.out" 2> "$OUT/$name.real.err"; local rr=$?
    [ "$rs" = "$rr" ] && cmp -s "$OUT/$name.shim.out" "$OUT/$name.real.out" && ok=1 || ok=0
    check "$name: exit $rs (binary $rr), stdout $(wc -c < "$OUT/$name.shim.out" | tr -d ' ') bytes, the same" "$ok"
    LAST_RC=$rs
}
same version "$SHIM" --version
check "--version exits 0" "$([ "$LAST_RC" = 0 ] && echo 1 || echo 0)"
same help "$SHIM" /help
check "/help exits 0" "$([ "$LAST_RC" = 0 ] && echo 1 || echo 0)"
same buildconfig "$SHIM" /buildconfig
# FreeRDP 20261128.2's /buildconfig lists the channels (CHANNEL_*), as rdp-kit-client reads them
tr ' ' '\n' < "$OUT/buildconfig.shim.out" | grep -q -x "CHANNEL_RDPECAM_CLIENT=ON" && ok=1 || ok=0
check "the client's build has the camera channel (/buildconfig: CHANNEL_RDPECAM_CLIENT=ON)" "$ok"
# UDP built in, TCP unless asked for (/multitransport:udp), as RDP Kit Client reads it
tr ' ' '\n' < "$OUT/buildconfig.shim.out" | grep -q -x "WITH_RDPEUDP=ON" &&
    tr ' ' '\n' < "$OUT/buildconfig.shim.out" | grep -q -x "WITH_RDPEUDP_DEFAULT=OFF" && ok=1 || ok=0
check "UDP built in, not the default (/buildconfig: WITH_RDPEUDP=ON, WITH_RDPEUDP_DEFAULT=OFF)" "$ok"
same badoption "$SHIM" /no-such-option-at-all
check "a bad option exits non-zero through the shim" "$([ "$LAST_RC" != 0 ] && echo 1 || echo 0)"

# exec: the pid started is the client's own (192.0.2.1 is TEST-NET-1: the connect hangs)
"$SHIM" /v:192.0.2.1 /cert:ignore /timeout:30000 > "$OUT/exec.out" 2>&1 &
pid=$!
sleep 3
comm=$(ps -o comm= -p "$pid" 2> /dev/null)
case $comm in *FreeRDP.app/Contents/MacOS/sdl-freerdp | sdl-freerdp) ok=1 ;; *) ok=0 ;; esac
check "exec: pid $pid is the client itself, not a shell" "$ok" "$comm"
# the log is this user's file, on purpose
# shellcheck disable=SC2024
sudo launchctl procinfo "$pid" > "$OUT/procinfo.txt" 2>&1 || true
responsible() { sed -n 's/^responsible pid = \([0-9]*\).*/\1/p' "$1" | head -1; }
rpid=$(responsible "$OUT/procinfo.txt")
[ "$rpid" = "$pid" ] && ok=1 || ok=0
check "TCC: the client is its own responsible process (FreeRDP.app's camera prompt)" "$ok" \
    "$(grep -i -m2 'responsible p' "$OUT/procinfo.txt" | tr -s ' \t\n' ' ')"
kill -TERM "$pid" 2> /dev/null
for _ in 1 2 3 4 5; do kill -0 "$pid" 2> /dev/null || break; sleep 1; done
kill -0 "$pid" 2> /dev/null && ok=0 || ok=1
check "a SIGTERM to that pid ends the client (what rdp-kit-client sends)" "$ok"
kill -KILL "$pid" 2> /dev/null; wait "$pid" 2> /dev/null

# the control: FREERDP_NO_DISCLAIM=1 runs the client as before the helper (the starter answers)
FREERDP_NO_DISCLAIM=1 "$SHIM" /v:192.0.2.1 /cert:ignore /timeout:30000 > "$OUT/exec-nodisclaim.out" 2>&1 &
pid=$!
sleep 3
# shellcheck disable=SC2024
sudo launchctl procinfo "$pid" > "$OUT/procinfo-nodisclaim.txt" 2>&1 || true
echo "INFO  control, FREERDP_NO_DISCLAIM=1: pid $pid, responsible pid $(responsible "$OUT/procinfo-nodisclaim.txt")" \
    "($(grep -i -m1 'responsible path' "$OUT/procinfo-nodisclaim.txt" | tr -s ' \t\n' ' '))"
kill -KILL "$pid" 2> /dev/null; wait "$pid" 2> /dev/null

# through a symlink, as a PATH folder may hold it
mkdir -p "$OUT/path-dir"
ln -sf "$SHIM" "$OUT/path-dir/sdl-freerdp"
same symlink-version "$OUT/path-dir/sdl-freerdp" --version
echo "shim: $fails failure(s)"
exit $((fails > 0))
