#!/bin/bash
# The move of the macOS host's id, org.freerdp.shadow -> io.github.congzhangzh.freerdp-shadow, on a
# GitHub macOS runner (an ephemeral machine: sudo, and nothing of a user's at stake):
#
#   test/mac-migration.sh <old kit ref> <new host package dir> <out dir>
#
# <old kit ref>: a kit tag from before the move (its build/macos/ scripts and plists: git show), e.g.
#   20261129.1; <new host package dir>: this round's unpacked freerdp-host-*-macos-arm64.
# 1. the OLD layout as that ref installs it (this round's program, re-signed ad hoc as the old id):
#    the daemon mode on port 3392 (old install-daemon.sh --port 3392), and the user's own old
#    no-root LaunchAgent org.freerdp.shadow on 3390;
# 2. the NEW install-daemon.sh with no --port: it keeps 3392 (the old daemon's port) and says so,
#    the new daemon is what listens there, the old daemon/agent jobs and their two plists are
#    gone; the user's own old no-root LaunchAgent is kept, plist and job (the RM, 2026-11-29);
# 3. the NEW install-daemon.sh --port 3390: refused, naming the old no-root label; the daemon on
#    3392 untouched;
# 4. the NEW uninstall-daemon.sh --app --logs (the app's own copy): the daemon mode is gone, the
#    app kept (the user's old no-root LaunchAgent runs it); then the user removes theirs and
#    --app again: nothing of either id left, also 15 s later.
# The servers get -auth (the runner account has no password to type). Bash 3.2 is enough.
# shellcheck disable=SC2024
set -u
OLDREF=$1
NEW=$(cd "$2" && pwd)
OUT=$3
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
KIT=$(cd "$(dirname "$0")/.." && pwd)
APP=/Applications/FreeRDP-Shadow.app
PB=/usr/libexec/PlistBuddy
LEGACY=org.freerdp.shadow
ID=$("$PB" -c "Print :CFBundleIdentifier" "$NEW/FreeRDP-Shadow.app/Contents/Info.plist")
ME=$(id -u)
OLDPORT=3392
USERPORT=3390
fails=0
check() { if [ "$2" = 1 ]; then echo "PASS  $1${3:+  ($3)}"; else echo "FAIL  $1${3:+  ($3)}"; fails=$((fails + 1)); fi; }
listeners() { sudo lsof -nP -iTCP:"$1" -sTCP:LISTEN 2> /dev/null | tail -n +2; }
count() { listeners "$1" | grep -c .; }
wait_listen() { for _ in $(seq 1 "$2"); do [ "$(count "$1")" -ge 1 ] && return 0; sleep 1; done; return 1; }
plists_of() {  # the plists of <label prefix> where launchd looks
    ls /Library/LaunchDaemons/"$1"*.plist /Library/LaunchAgents/"$1"*.plist \
        "$HOME"/Library/LaunchAgents/"$1"*.plist 2> /dev/null
}
loaded() { sudo launchctl print "$1" > /dev/null 2>&1; }
job_pid() { sudo launchctl print "$1" 2> /dev/null | awk '$1 == "pid" {print $3; exit}'; }
USER_PLIST=$HOME/Library/LaunchAgents/$LEGACY.plist
echo "new id: $ID; old id: $LEGACY (from the kit's $OLDREF)"
[ "$ID" != "$LEGACY" ] && ok=1 || ok=0
check "this round's app has the new id" $ok "$ID"

# --- 1. the old layout ------------------------------------------------------------------------
OLD=$OUT/old-package
rm -rf "$OLD"
mkdir -p "$OLD"
ditto "$NEW/FreeRDP-Shadow.app" "$OLD/FreeRDP-Shadow.app"
rm -rf "$OLD/FreeRDP-Shadow.app/Contents/_CodeSignature"
"$PB" -c "Set :CFBundleIdentifier $LEGACY" "$OLD/FreeRDP-Shadow.app/Contents/Info.plist"
codesign --force --sign - --identifier "$LEGACY.agent" "$OLD/FreeRDP-Shadow.app/Contents/MacOS/freerdp-shadow-agent"
codesign --force --sign - --identifier "$LEGACY" "$OLD/FreeRDP-Shadow.app"
for f in "$LEGACY.plist" "$LEGACY.daemon.plist" "$LEGACY.agent.plist" install-daemon.sh uninstall-daemon.sh; do
    git -C "$KIT" show "$OLDREF:build/macos/$f" > "$OLD/$f" ||
        { echo "FAIL  the kit's $OLDREF has no build/macos/$f"; exit 1; }
done
chmod 755 "$OLD"/*.sh
sudo bash "$OLD/install-daemon.sh" --port $OLDPORT -- -auth > "$OUT/old-install.log" 2>&1 && ok=1 || ok=0
check "the OLD install-daemon.sh ($OLDREF) --port $OLDPORT" $ok "$(grep -m1 '^Installed' "$OUT/old-install.log")"
loaded "system/$LEGACY.daemon" && ok=1 || ok=0
check "the old daemon $LEGACY.daemon is loaded" $ok
loaded "gui/$ME/$LEGACY.agent" && ok=1 || ok=0
check "the old agent $LEGACY.agent is loaded (gui/$ME)" $ok
wait_listen $OLDPORT 60 && ok=1 || ok=0
check "the old daemon listens on $OLDPORT" $ok "$(listeners $OLDPORT | awk '{print $1, $2}' | head -1)"
# the user's own old no-root LaunchAgent, on another port (the old installer refuses it on its port)
mkdir -p "$HOME/Library/LaunchAgents"
cp "$OLD/$LEGACY.plist" "$USER_PLIST"
i=0
while arg=$("$PB" -c "Print :ProgramArguments:$i" "$USER_PLIST" 2> /dev/null); do
    case $arg in /port:*) "$PB" -c "Set :ProgramArguments:$i /port:$USERPORT" "$USER_PLIST" ;; esac
    i=$((i + 1))
done
"$PB" -c "Add :ProgramArguments:$i string -auth" "$USER_PLIST"
launchctl bootstrap "gui/$ME" "$USER_PLIST" 2> "$OUT/old-user-agent.log" && ok=1 || ok=0
check "the user's old no-root LaunchAgent $LEGACY is loaded (gui/$ME, port $USERPORT)" $ok
plists_of "$LEGACY" | tee "$OUT/old-plists.txt"

# --- 2. the new install over it, no --port ----------------------------------------------------
sudo bash "$NEW/install-daemon.sh" -- -auth > "$OUT/new-install.log" 2>&1 && ok=1 || ok=0
check "the NEW install-daemon.sh over the old layout" $ok "$(grep -m1 '^Installed' "$OUT/new-install.log")"
grep -q "^== port $OLDPORT, as in /Library/LaunchDaemons/$LEGACY.daemon.plist" "$OUT/new-install.log" && ok=1 || ok=0
check "it kept the old daemon's port $OLDPORT and said so" $ok "$(grep -m1 '^== port' "$OUT/new-install.log")"
grep -q "^== removed /Library/LaunchDaemons/$LEGACY.daemon.plist (the old id)" "$OUT/new-install.log" &&
    grep -q "^== removed /Library/LaunchAgents/$LEGACY.agent.plist (the old id)" "$OUT/new-install.log" && ok=1 || ok=0
check "it said it removed the old daemon's and agent's plists" $ok
wait_listen $OLDPORT 60
n=$(count $OLDPORT)
[ "$n" = 1 ] && ok=1 || ok=0
check "exactly one process listens on $OLDPORT" $ok "$n: $(listeners $OLDPORT | awk '{print $1, $2}' | tr '\n' ';')"
pid=$(listeners $OLDPORT | awk 'NR == 1 {print $2}')
daemon_pid=$(job_pid "system/$ID.daemon")
[ -n "$pid" ] && [ "$pid" = "$daemon_pid" ] && ok=1 || ok=0
check "it is the new daemon $ID.daemon" $ok "listener $pid, daemon $daemon_pid"
[ "$("$PB" -c "Print :EnvironmentVariables:FREERDP_SHADOW_MAC_AGENT_SERVICE" "/Library/LaunchDaemons/$ID.daemon.plist" 2> /dev/null)" = "$ID" ] &&
    ok=1 || ok=0
check "the new daemon's Mach service is $ID" $ok
loaded "gui/$ME/$ID.agent" && ok=1 || ok=0
check "the new agent $ID.agent is loaded (gui/$ME)" $ok
gone=1
for job in "system/$LEGACY.daemon" "gui/$ME/$LEGACY.agent"; do
    if loaded "$job"; then gone=0; echo "      still loaded: $job"; fi
done
check "the old daemon and agent jobs are gone" $gone
left=""
for f in "/Library/LaunchDaemons/$LEGACY.daemon.plist" "/Library/LaunchAgents/$LEGACY.agent.plist"; do
    [ ! -e "$f" ] || left="$left $f"
done
[ -z "$left" ] && ok=1 || ok=0
check "the old daemon's and agent's plists are gone" $ok "$left"
[ -f "$USER_PLIST" ] && ok=1 || ok=0
check "the user's own $USER_PLIST is kept" $ok
loaded "gui/$ME/$LEGACY" && ok=1 || ok=0
check "the user's own no-root job gui/$ME/$LEGACY still runs" $ok

# --- 3. the new install on the user's port: refused, the daemon untouched ----------------------
sudo bash "$NEW/install-daemon.sh" --port $USERPORT -- -auth > "$OUT/refused.log" 2>&1 && ok=0 || ok=1
grep -q "the LaunchAgent $LEGACY " "$OUT/refused.log" || ok=0
check "install-daemon.sh --port $USERPORT is refused, naming the old no-root label" $ok "$(tail -1 "$OUT/refused.log")"
[ "$(job_pid "system/$ID.daemon")" = "$daemon_pid" ] && [ "$(count $OLDPORT)" = 1 ] && ok=1 || ok=0
check "the daemon on $OLDPORT is untouched by the refusal" $ok

# --- 4. uninstall: the app kept while the user's job runs it, then nothing of either --------------
sudo bash "$APP/Contents/Resources/uninstall-daemon.sh" --app --logs > "$OUT/uninstall.log" 2>&1 && ok=1 || ok=0
check "uninstall-daemon.sh --app --logs (the app's own copy)" $ok "$(tail -1 "$OUT/uninstall.log")"
grep -q "^== kept $APP: .*($LEGACY)" "$OUT/uninstall.log" && [ -d "$APP" ] && ok=1 || ok=0
check "the app is kept: the user's old no-root LaunchAgent runs it" $ok "$(grep -m1 '^== kept' "$OUT/uninstall.log")"
[ -f "$USER_PLIST" ] && ok=1 || ok=0
check "the user's own plist is still kept after uninstall" $ok
# the user swaps theirs out (README.txt), then removes the app
launchctl bootout "gui/$ME/$LEGACY" 2> /dev/null
rm -f "$USER_PLIST"
sudo bash "$NEW/uninstall-daemon.sh" --app > "$OUT/uninstall2.log" 2>&1 && ok=1 || ok=0
check "uninstall-daemon.sh --app again (the archive's copy)" $ok "$(tail -1 "$OUT/uninstall2.log")"
sleep 5
nothing() {
    left=""
    [ "$(count $OLDPORT)" = 0 ] || left="$left port-$OLDPORT"
    [ "$(count $USERPORT)" = 0 ] || left="$left port-$USERPORT"
    left="$left $(plists_of "$LEGACY" | tr '\n' ' ') $(plists_of "$ID" | tr '\n' ' ')"
    pgrep -f "^$APP/Contents/MacOS/" > /dev/null 2>&1 && left="$left process"
    for job in "system/$ID.daemon" "gui/$ME/$ID.agent" "system/$LEGACY.daemon" "gui/$ME/$LEGACY.agent" "gui/$ME/$LEGACY"; do
        loaded "$job" && left="$left $job"
    done
    [ -e "$APP" ] && left="$left app"
    left=$(echo $left)
    [ -z "$left" ]
}
nothing && ok=1 || ok=0
check "after uninstall nothing of the old or the new id is left" $ok "$left"
sleep 15
nothing && ok=1 || ok=0
check "15 s later still nothing (nothing restarts)" $ok "$left"
echo "mac-migration: $fails failure(s)"
exit $((fails > 0))
