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
# with_timeout <s> <command...>: a start that hangs must not hang the probe
with_timeout() { perl -e 'alarm shift; exec @ARGV or die "exec: $!"' "$@"; }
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

# the host under the hardened runtime, with the client (both signed with the release's map)
"$KIT/test/mac-host.sh" "$HOST" "$CLIENT" "$OUT/mac-host" > "$OUT/mac-host.txt" 2>&1 && ok=1 || ok=0
grep -E '^(PASS|FAIL|RECORD) ' "$OUT/mac-host.txt"
check "test/mac-host.sh under the hardened runtime" "$ok"
"$KIT/test/mac-daemon.sh" "$HOST" "$CLIENT" "$OUT/mac-daemon" > "$OUT/mac-daemon.txt" 2>&1 && ok=1 || ok=0
grep -E '^(PASS|FAIL|INFO) ' "$OUT/mac-daemon.txt"
check "test/mac-daemon.sh under the hardened runtime" "$ok"

echo "$fails failed"
[ $fails = 0 ]
