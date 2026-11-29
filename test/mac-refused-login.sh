#!/bin/bash
# B1 on the Mac (the product owner's own case: "on a Mac, use the short name of the account whose
# screen is shared"). The in-session server with authentication on, as its plist starts it (no
# -auth), refuses another account than the screen's owner BEFORE PAM, at once (mac_shadow.c: "this
# screen belongs to"), so no password is needed here (a runner account's can't be set). Before
# FreeRDP 0ee0783ff such a refusal reached the client as a reset connection (exit 147, kit run
# 46217121715 on GNOME); now the client must read why: exit 9 (or 144) and the refused-login
# sentence in its log. Three tries, as a race would show in some of them.
#   test/mac-refused-login.sh <host dir (holds FreeRDP-Shadow.app)> <client dir (holds bin/sdl-freerdp)> <out dir>
# Prints PASS/FAIL/RECORD lines; exits 0 only when every check passed. Bash 3.2 is enough here.
set -u
HOSTDIR=$1; CLIENTDIR=$2; OUT=$3
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
SERVER="$HOSTDIR/FreeRDP-Shadow.app/Contents/MacOS/freerdp-shadow-cli"
CLIENT="$CLIENTDIR/bin/sdl-freerdp"
PORT=4490
SENTENCE="The server refused the login."
fails=0
check() {  # check <name> <0|1> [detail]
    if [ "$2" = 1 ]; then echo "PASS  $1${3:+  ($3)}"; else echo "FAIL  $1${3:+  ($3)}"; fails=$((fails + 1)); fi
}
record() { echo "RECORD  $*"; }
listening() { nc -z 127.0.0.1 "$1" 2> /dev/null; }

export WLOG_LEVEL=DEBUG WLOG_APPENDER=FILE WLOG_FILEAPPENDER_OUTPUT_FILE_PATH="$OUT"
# the plist's arguments (build/macos/io.github.congzhangzh.freerdp-shadow.plist) on a test port, authentication on
WLOG_FILEAPPENDER_OUTPUT_FILE_NAME=server.wlog "$SERVER" /bind-address:127.0.0.1 /port:$PORT \
    /sec:tls /gfx-av1 /gfx-av2 -gfx-avc444 > "$OUT/server.out" 2>&1 &
SRV=$!
trap 'kill $SRV 2> /dev/null' EXIT
for _ in $(seq 1 30); do listening $PORT && break; sleep 1; done
listening $PORT && ok=1 || ok=0
check "the host listens on 127.0.0.1:$PORT, authentication on" $ok
[ $ok = 1 ] || { echo "$fails failed"; exit 1; }
record "the screen's owner: $(id -un)"

for try in 1 2 3; do
    name=other-$try
    WLOG_FILEAPPENDER_OUTPUT_FILE_NAME="$name.wlog" "$CLIENT" /v:127.0.0.1:$PORT /u:other /p:other-pw \
        /cert:ignore /sec:tls /size:1280x720 > "$OUT/$name.out" 2>&1 &
    c=$!
    for _ in $(seq 1 30); do kill -0 $c 2> /dev/null || break; sleep 1; done
    kill $c 2> /dev/null
    wait $c 2> /dev/null
    rc=$?
    { [ $rc = 9 ] || [ $rc = 144 ]; } && grep -q -F "$SENTENCE" "$OUT/$name.wlog" 2> /dev/null && ok=1 || ok=0
    check "try $try: another account is refused, and the client says why (exit 9 or 144, the sentence)" $ok \
        "exit $rc"
done
grep -q "login as 'other' refused: this screen belongs to" "$OUT/server.wlog" 2> /dev/null && ok=1 || ok=0
check "the server refused 'other' before PAM (this screen belongs to …)" $ok
record "the server's linger: $(grep -c -E 'refused client: (it closed|still connected)' "$OUT/server.wlog" 2> /dev/null) line(s): $(grep -m1 -o -E 'refused client: [^(]*' "$OUT/server.wlog" 2> /dev/null)"
echo "$fails failed"
[ $fails = 0 ]
