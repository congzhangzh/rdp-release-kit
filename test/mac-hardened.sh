#!/bin/bash
# B5a's probe (.github/workflows/probe-mac-hardened.yml; no secret): the macOS client and host
# under the hardened runtime BEFORE any Developer ID is used. Both archives are signed again by
# build/macos/sign.sh, the release's own signing path (kit.yml's mac-sign), but ad hoc:
#
#   test/mac-hardened.sh <client archive (.tar.xz)> <host archive (.zip)> <out dir>
#
# Two trees:
#  release  both archives, signed with the release's map (build/macos/entitlements.map)
#  lv       the client again, with the probe's map (test/mac-hardened/entitlements.map): its Python
#           also gets disable-library-validation, which only ad hoc code needs (no Team ID)
# CHECK lines decide the exit code, RECORD lines are evidence only:
#  CHECK   sign.sh signs and verifies both trees (the runtime flag on every code)
#  CHECK   FreeRDP.app carries the camera and microphone entitlements
#  CHECK   test/mac-client-shim.sh on the release tree (the shim, --version, /help, /buildconfig
#          with the camera channel, exec, SIGTERM)
#  RECORD  the release tree's Python, ad hoc (library validation is expected to refuse it here)
#  CHECK   the lv tree's Python: Tk, rdp_kit_client, keyring import (build/launcher.sh)
#  RECORD  the lv tree's Python: a ctypes callback (libffi's executable memory), a Tk window, a
#          keyring round trip in the login keychain
#  CHECK   test/mac-host.sh on the release tree: AV1 and AV2 sessions with frames, the client order
#  CHECK   test/mac-daemon.sh on the release tree: the daemon mode through launchd
# B5a.1, "RDP Kit Client.app" (build/launcher.sh add_launcher_app), which the release has not got
# yet: added to both trees the way the build adds it, before signing. Then:
#  CHECK   it is signed with the runtime, its id, the camera and microphone entitlements
#  CHECK   lv tree: `open` starts it; the launcher runs from inside the bundle, Python with
#          -m rdp_kit_client under it, the "archive folder" line names the folder; the same
#          after the whole folder moved
#  RECORD  a window owned by that Python (CGWindowListCopyWindowInfo)
#  CHECK   the launcher's processes, with its main executable in a folder whose python3 is a
#          script that starts a child in a session of its own (as rdp-kit-client starts a
#          client): Python's exit code passes through; SIGTERM to the launcher ends it with 143
#          and leaves neither the script nor its child; a folder with no Python is exit 1
# What only a Developer ID run can show (mac-sign): library validation with a Team ID, the
# notarization of every Mach-O, Gatekeeper on a quarantined download, a stapled ticket.
# Bash 3.2 (macOS's own) is enough.
set -u
CLIENT_ARCHIVE=$1; HOST_ARCHIVE=$2; OUT=$3
KIT=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
W=$OUT/work
fails=0
check() {  # check <name> <0|1> [detail]
    if [ "$2" = 1 ]; then echo "PASS  $1${3:+  ($3)}"; else echo "FAIL  $1${3:+  ($3)}"; fails=$((fails + 1)); fi
}
record() { echo "RECORD  $*"; }
# with_timeout <s> <command...>: a start that hangs must not hang the probe. exec { $ARGV[0] }:
# never through a shell (a lone path with spaces, "RDP Kit Client.app", was split; run 46214026343)
with_timeout() { perl -e 'alarm shift; exec { $ARGV[0] } @ARGV or die "exec: $!"' "$@"; }
# shellcheck source=build/launcher.sh
. "$KIT/build/launcher.sh"

{ sw_vers; uname -m; } > "$OUT/system.txt" 2>&1
rm -rf "$W"
mkdir -p "$W/release" "$W/lv"
tar -C "$W/release" -xf "$CLIENT_ARCHIVE"
ditto -x -k "$HOST_ARCHIVE" "$W/release"
tar -C "$W/lv" -xf "$CLIENT_ARCHIVE"
xattr -cr "$W"
CLIENT=$(ls -d "$W"/release/sdl3-freerdp-*/)
HOST=$(ls -d "$W"/release/freerdp-host-*/)
LVCLIENT=$(ls -d "$W"/lv/sdl3-freerdp-*/)

# B5a.1: RDP Kit Client.app, added as the build adds it (the rdp_kit_client version from MANIFEST)
KCVER=$(awk '$1 == "rdp_kit_client" { print $2; exit }' "$CLIENT/MANIFEST" 2> /dev/null)
ok=1
for c in "$CLIENT" "$LVCLIENT"; do
    (add_launcher_app "${c%/}" "$(uname -m)" "${KCVER:-probe}") >> "$OUT/app-build.log" 2>&1 || ok=0
done
check "RDP Kit Client.app built into both trees (add_launcher_app, rdp_kit_client ${KCVER:-?})" "$ok" \
    "$(tail -1 "$OUT/app-build.log")"

SIGN_REPORT=$OUT/sign-release.tsv "$KIT/build/macos/sign.sh" - "$KIT/build/macos" "$W/release" \
    > "$OUT/sign-release.log" 2>&1 && ok=1 || ok=0
check "sign.sh, ad hoc, the release's map: every code signed and verified with the runtime" "$ok" \
    "$(tail -1 "$OUT/sign-release.log")"
SIGN_REPORT=$OUT/sign-lv.tsv "$KIT/build/macos/sign.sh" - "$KIT/test/mac-hardened" "$W/lv" \
    > "$OUT/sign-lv.log" 2>&1 && ok=1 || ok=0
check "sign.sh, ad hoc, the probe's map" "$ok" "$(tail -1 "$OUT/sign-lv.log")"
record "codes signed: $(wc -l < "$OUT/sign-release.tsv" | tr -d ' ') (release tree), see sign-release.tsv"

codesign -d --entitlements - --xml "$CLIENT/FreeRDP.app" > "$OUT/client-entitlements.plist" 2> /dev/null
grep -q com.apple.security.device.camera "$OUT/client-entitlements.plist" &&
    grep -q com.apple.security.device.audio-input "$OUT/client-entitlements.plist" && ok=1 || ok=0
check "FreeRDP.app: the camera and microphone entitlements" "$ok"
codesign -d -v "$HOST/FreeRDP-Shadow.app/Contents/MacOS/freerdp-shadow-agent" > "$OUT/agent-sig.txt" 2>&1
grep -q '^Identifier=.*\.agent$' "$OUT/agent-sig.txt" && ok=1 || ok=0
check "freerdp-shadow-agent keeps its own identifier" "$ok" "$(grep '^Identifier=' "$OUT/agent-sig.txt")"

APP="${CLIENT%/}/RDP Kit Client.app"
codesign -d -v "$APP" > "$OUT/app-sig.txt" 2>&1
codesign -d --entitlements - --xml "$APP" > "$OUT/app-entitlements.plist" 2> /dev/null
grep -q '^Identifier=io.github.congzhangzh.rdp-kit-client$' "$OUT/app-sig.txt" &&
    grep -q 'flags=.*runtime' "$OUT/app-sig.txt" &&
    grep -q com.apple.security.device.camera "$OUT/app-entitlements.plist" &&
    grep -q com.apple.security.device.audio-input "$OUT/app-entitlements.plist" && ok=1 || ok=0
check "RDP Kit Client.app: its id, the hardened runtime, the camera and microphone entitlements" "$ok" \
    "$(grep -E '^(Identifier|CodeDirectory)' "$OUT/app-sig.txt" | tr '\n' ' ')"

"$KIT/test/mac-client-shim.sh" "$CLIENT" "$OUT/shim" > "$OUT/shim.txt" 2>&1 && ok=1 || ok=0
grep -E '^(PASS|FAIL|INFO) ' "$OUT/shim.txt"
check "test/mac-client-shim.sh under the hardened runtime" "$ok"

# the Python: how it links, then ad hoc with the release's map (expected: refused by library
# validation), then the lv tree
PY=$(cd "$CLIENT/python/bin" && pwd -P)/$(readlink "$CLIENT/python/bin/python3" || echo python3)
otool -L "$PY" > "$OUT/python-otool.txt" 2>&1
record "the Python links: $(tail -n +2 "$OUT/python-otool.txt" | awk '{print $1}' | tr '\n' ' ')"
(check_launcher "$CLIENT") > "$OUT/python-release.txt" 2>&1 && r=imports || r=refused
record "release map, ad hoc: the Python $r ($(grep -m1 -i -E 'team id|not valid for use|library load|Error' "$OUT/python-release.txt" || echo ok))"
(check_launcher "$LVCLIENT") > "$OUT/python-lv.txt" 2>&1 && ok=1 || ok=0
cat "$OUT/python-lv.txt"
check "lv tree: the Python under the hardened runtime imports Tk, rdp_kit_client and keyring" "$ok"

LVPY=$LVCLIENT/python/bin/python3
with_timeout 30 "$LVPY" -s -c '
import ctypes
f = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int)(lambda x: x + 1)
assert f(41) == 42
print("ctypes callback ok")' > "$OUT/python-ctypes.txt" 2>&1 && r=works || r=FAILS
record "lv tree: a ctypes callback (libffi closure) $r: $(tail -1 "$OUT/python-ctypes.txt")"
with_timeout 30 "$LVPY" -s -c '
import tkinter
root = tkinter.Tk()
root.after(1000, root.destroy)
root.mainloop()
print("Tk window ok")' > "$OUT/python-tk.txt" 2>&1 && r=opens || r=FAILS
record "lv tree: a Tk window $r: $(tail -1 "$OUT/python-tk.txt")"
SVC="rdp-kit-probe-${GITHUB_RUN_ID:-local}"
PYTHONPATH=$LVCLIENT/lib/rdp-kit-client with_timeout 60 "$LVPY" -s - "$SVC" > "$OUT/python-keyring.txt" 2>&1 << 'PY' && r=works || r=FAILS
import sys, keyring
svc = sys.argv[1]
keyring.set_password(svc, "probe", "secret-of-the-probe")
assert keyring.get_password(svc, "probe") == "secret-of-the-probe"
keyring.delete_password(svc, "probe")
print("keyring round trip ok,", type(keyring.get_keyring()).__module__)
PY
record "lv tree: keyring set/get/delete in the login keychain $r: $(tail -1 "$OUT/python-keyring.txt")"

# B5a.1: RDP Kit Client.app opened as Finder opens it, in the lv tree (its Python may load ad hoc
# libraries; the release tree's ad hoc Python is refused by library validation, as above)
# app_open <client dir> <label>: open the app; the launcher inside the bundle, Python under it
app_open() {
    local c=${1%/} label=$2 app launcher="" py="" t real
    app="$c/RDP Kit Client.app"
    real=$(cd "$c" && pwd -P)
    open -n -g --env RDP_KIT_CLIENT_APP_NO_ALERT=1 --stderr "$OUT/app-$label.err" "$app" \
        > "$OUT/app-$label.open" 2>&1
    for t in $(seq 1 60); do
        launcher=$(pgrep -f "$real/RDP Kit Client.app/Contents/MacOS/rdp-kit-client" | head -1)
        [ -z "$launcher" ] || py=$(pgrep -P "$launcher" -f "rdp_kit_client" | head -1)
        [ -n "$py" ] && break
        sleep 0.5
    done
    ps -o pid,ppid,command -p "${launcher:-1}" -p "${py:-1}" > "$OUT/app-$label.ps" 2>&1
    [ -n "$launcher" ] && [ -n "$py" ] && ok=1 || ok=0
    check "$label: open starts the launcher inside the bundle and Python -m rdp_kit_client under it" "$ok" \
        "launcher ${launcher:-none}, python ${py:-none}, $((t / 2)) s"
    grep -q -F "archive folder $real" "$OUT/app-$label.err" && ok=1 || ok=0
    check "$label: the launcher logs its archive folder" "$ok" "$(grep -m1 'archive folder' "$OUT/app-$label.err")"
    if [ -n "$py" ]; then
        sleep 3
        cat > "$OUT/work/windows.swift" << 'SWIFT'
import CoreGraphics
let pid = Int(CommandLine.arguments[1])!
let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
let mine = list.filter { ($0[kCGWindowOwnerPID as String] as? Int) == pid }
print("\(mine.count) window(s) owned by \(pid): \(mine.map { ($0[kCGWindowOwnerName as String] as? String) ?? "?" })")
SWIFT
        with_timeout 120 swift "$OUT/work/windows.swift" "$py" > "$OUT/app-$label.windows" 2>&1
        record "$label: $(tail -1 "$OUT/app-$label.windows")"
    fi
    # end it: SIGTERM to the launcher, which ends Python (the process checks below show how)
    [ -z "$launcher" ] || kill "$launcher" 2> /dev/null
    for t in $(seq 1 40); do
        { [ -n "$launcher" ] && kill -0 "$launcher" 2> /dev/null; } || { [ -n "$py" ] && kill -0 "$py" 2> /dev/null; } || break
        sleep 0.25
    done
    { [ -n "$launcher" ] && kill -0 "$launcher" 2> /dev/null; } || { [ -n "$py" ] && kill -0 "$py" 2> /dev/null; } &&
        ok=0 || ok=1
    check "$label: SIGTERM to the launcher ends it and its Python" "$ok"
}
app_open "$LVCLIENT" app
mkdir -p "$W/moved/to a folder"
mv "${LVCLIENT%/}" "$W/moved/to a folder/"
app_open "$W/moved/to a folder/$(basename "$LVCLIENT")" app-moved

# the launcher's processes, with a script for Python (a copy of the signed app, in a folder of its own)
F=$W/fake
mkdir -p "$F/python/bin" "$F/lib/rdp-kit-client" "$F/bin"
ditto "${CLIENT%/}/RDP Kit Client.app" "$F/RDP Kit Client.app"
cat > "$F/python/bin/python3" << 'SH'
#!/bin/sh
# stands in for the archive's Python: FAKE_EXIT ends at once with that code; otherwise one process
# that starts a child in a session of its own and stays its parent (as rdp-kit-client starts a
# client), both pids in $FAKE_PIDS, then waits
[ -z "${FAKE_EXIT:-}" ] || exit "$FAKE_EXIT"
exec /usr/bin/python3 -c '
import os, subprocess, time
p = subprocess.Popen(["/bin/sleep", "300"], start_new_session=True)
with open(os.environ["FAKE_PIDS"], "a", encoding="utf-8") as f:
    f.write(f"{os.getpid()}\n{p.pid}\n")
time.sleep(300)'
SH
chmod +x "$F/python/bin/python3"
MAIN="$F/RDP Kit Client.app/Contents/MacOS/rdp-kit-client"
FAKE_EXIT=7 RDP_KIT_CLIENT_APP_NO_ALERT=1 with_timeout 30 "$MAIN" > "$OUT/app-exit.err" 2>&1
rc=$?
[ $rc = 7 ] && ok=1 || ok=0
check "the launcher exits with Python's exit code" "$ok" "7 wanted, $rc"
: > "$OUT/fake-pids"
FAKE_PIDS=$OUT/fake-pids RDP_KIT_CLIENT_APP_NO_ALERT=1 "$MAIN" > "$OUT/app-term.err" 2>&1 &
L=$!
for t in $(seq 1 40); do [ "$(wc -l < "$OUT/fake-pids")" -ge 2 ] && break; sleep 0.25; done
pids=$(tr '\n' ' ' < "$OUT/fake-pids")
kill -TERM $L
wait $L
rc=$?
sleep 1
left=""
for p in $pids; do kill -0 "$p" 2> /dev/null && left="$left $p"; done
[ $rc = 143 ] && [ -n "$pids" ] && [ -z "$left" ] && ok=1 || ok=0
check "SIGTERM to the launcher: exit 143, Python and the child in its own session are gone" "$ok" \
    "rc $rc, pids $pids, left:${left:- none}"
# shellcheck disable=SC2086 # a list of pids
[ -z "$left" ] || kill -9 $left 2> /dev/null
mkdir -p "$W/alone"
ditto "$F/RDP Kit Client.app" "$W/alone/RDP Kit Client.app"
RDP_KIT_CLIENT_APP_NO_ALERT=1 with_timeout 30 "$W/alone/RDP Kit Client.app/Contents/MacOS/rdp-kit-client" \
    > "$OUT/app-alone.err" 2>&1
rc=$?
[ $rc = 1 ] && grep -q "not in its archive folder" "$OUT/app-alone.err" && ok=1 || ok=0
check "the app alone (no python beside it): exit 1, says why" "$ok" "rc $rc: $(tail -1 "$OUT/app-alone.err")"

# the host under the hardened runtime, with the client (both signed with the release's map)
"$KIT/test/mac-host.sh" "$HOST" "$CLIENT" "$OUT/mac-host" > "$OUT/mac-host.txt" 2>&1 && ok=1 || ok=0
grep -E '^(PASS|FAIL|RECORD) ' "$OUT/mac-host.txt"
check "test/mac-host.sh under the hardened runtime" "$ok"
"$KIT/test/mac-daemon.sh" "$HOST" "$CLIENT" "$OUT/mac-daemon" > "$OUT/mac-daemon.txt" 2>&1 && ok=1 || ok=0
grep -E '^(PASS|FAIL|INFO) ' "$OUT/mac-daemon.txt"
check "test/mac-daemon.sh under the hardened runtime" "$ok"

echo "$fails failed"
[ $fails = 0 ]
