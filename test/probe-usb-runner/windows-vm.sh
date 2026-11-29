#!/bin/bash
# probe-usb-runner (CI only, as root on a hosted x64 runner that is thrown away): Windows 11
# Enterprise Evaluation installed unattended in QEMU/KVM, Remote Desktop on, forwarded to
# 127.0.0.1:13389, for the client's USB redirection test (usb-e2e.sh).
# Licence: Microsoft's evaluation licence (90-day evaluation use only); the ISO is downloaded
# from Microsoft on every run and never redistributed, published or uploaded.
#
#   KIT_USB_USER=<name> KIT_USB_PASS=<password> windows-vm.sh <work dir> <out dir>
#
# The ISO is pinned by the SHA-256 Microsoft publishes for it (KB 5130867, "Enterprise Eval x64
# Eval EN-US DVD9": https://support.microsoft.com/servicing/os/windows/docs/2026/09/verify-the-
# authenticity-of-a-windows-11-enterprise-evaluation-iso-file), checked before use. URL: where
# the Evaluation Center's en-US 64-bit link (https://go.microsoft.com/fwlink/?LinkId=2382600
# &clcid=0x409&culture=en-us&country=us) pointed on 2026-11-28; 8,225,329,152 bytes.
# Not cached (the repository's Actions cache is at its 10 GiB limit): downloaded each run, timed.
# Ends when the guest's guest-setup.ps1 posts "ready", or its report task posts the devices (the
# install, OOBE, the first sign-in: 22 minutes in probe v2), with a screenshot every 2 minutes
# until then (<out>/screens), or after 50 minutes; then waits (10 minutes at most) until the
# report task says the account is in its three groups, then (20 minutes at most) until OOBE is done. The guest's serial port is <out>/serial.log
# (guest-setup.ps1 writes its facts there too); guest-disk.sh reads the guest's own traces from
# its disk after the run.
set -Eeuo pipefail
WORK=$1
OUT=$2
HERE=$(cd "$(dirname "$0")" && pwd)
ISO_URL=https://software-static.download.prss.microsoft.com/dbazure/26300.9457.260913-1737.26h2_ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso
ISO_SHA256=bc3f24086ebadc94489066b5ad78089e2cf5c3491e90e790bb81a2b199c10e38
mkdir -p "$WORK" "$OUT/screens" "$OUT/guest"
fact() { echo "$*" | tee -a "$OUT/host.txt"; }
: "${KIT_USB_USER:?}" "${KIT_USB_PASS:?}"

# the ISO: downloaded (or the one a cache step left), checked, timed
t0=$(date +%s)
if [ ! -f "$WORK/win.iso" ]; then
    curl -fsSL --retry 5 --retry-delay 10 -o "$WORK/win.iso.part" "$ISO_URL"
    mv "$WORK/win.iso.part" "$WORK/win.iso"
    fact "iso: downloaded $(stat -c %s "$WORK/win.iso") bytes in $(( $(date +%s) - t0 )) s"
else
    fact "iso: from the cache, $(stat -c %s "$WORK/win.iso") bytes"
fi
t1=$(date +%s)
echo "$ISO_SHA256  $WORK/win.iso" | sha256sum -c --quiet - ||
    { fact "iso: SHA-256 does not match KB 5130867's"; exit 1; }
fact "iso: SHA-256 matches KB 5130867 (checked in $(( $(date +%s) - t1 )) s)"

# the unattend CD: autounattend.xml with the account filled in, kit-specialize.cmd, SetupComplete.cmd
# and the guest's two scripts (the account's name filled in; never its password). Windows Setup
# refuses a RunSynchronous Path over 259 characters and stops (probe v6): checked here first.
rm -rf "$WORK/cd"
mkdir -p "$WORK/cd"
python3 -I - "$HERE" "$WORK/cd" <<'EOF'
import os, sys
from xml.sax.saxutils import escape
src, dst = sys.argv[1], sys.argv[2]
user, password = os.environ["KIT_USB_USER"], os.environ["KIT_USB_PASS"]
def fill(name, text):
    with open(os.path.join(dst, name), "w", encoding="utf-8", newline="") as f:
        f.write(text)
text = open(os.path.join(src, "autounattend.xml"), encoding="utf-8").read()
fill("autounattend.xml", text.replace("@USER@", escape(user)).replace("@PASSWORD@", escape(password)))
import xml.etree.ElementTree as ET
ns = {"u": "urn:schemas-microsoft-com:unattend"}
# a local account named like the computer: a lookup of the name finds the computer, and every group
# add fails (probe v8: KITUSB and kitusb, "member not found", 0x8007056b in Shell-Setup too)
for name in ET.parse(os.path.join(dst, "autounattend.xml")).iterfind(".//u:ComputerName", ns):
    if name.text.strip().lower() == user.lower():
        sys.exit(f"autounattend.xml: the account's name is the computer's ({name.text.strip()})")
for path in ET.parse(os.path.join(dst, "autounattend.xml")).iterfind(".//u:RunSynchronousCommand/u:Path", ns):
    if len(path.text) > 259:
        sys.exit(f"autounattend.xml: a RunSynchronous Path of {len(path.text)} characters (Setup takes 259): {path.text[:60]}")
for name in ("guest-setup.ps1", "guest-report.ps1"):
    text = open(os.path.join(src, name), encoding="utf-8").read()
    fill(name, text.replace("@USER@", user.replace("'", "''")))
EOF
cp "$HERE/kit-specialize.cmd" "$HERE/SetupComplete.cmd" "$WORK/cd/"
genisoimage -quiet -J -r -V KITUSB -o "$WORK/unattend.iso" "$WORK/cd"
rm -rf "$WORK/cd"  # the password stays only inside unattend.iso, on this runner

qemu-img create -q -f qcow2 "$WORK/win.qcow2" 64G
# the guest's reports (guest-setup.ps1, guest-report.ps1) land in <out>/guest
python3 -I "$HERE/vm-helper.py" sink "$OUT/guest" > "$OUT/sink.log" 2>&1 &
echo $! > "$WORK/sink.pid"
# the disk boots first; while it is empty SeaBIOS goes on to the Windows CD
qemu-system-x86_64 -name kitusb -machine q35,accel=kvm -cpu host -smp 4 -m 8192 \
    -device ahci,id=ahci0 \
    -drive file="$WORK/win.qcow2",if=none,id=disk0,format=qcow2,cache=unsafe \
    -device ide-hd,drive=disk0,bus=ahci0.0,bootindex=1 \
    -drive file="$WORK/win.iso",if=none,id=cd0,media=cdrom,readonly=on \
    -device ide-cd,drive=cd0,bus=ahci0.1,bootindex=2 \
    -drive file="$WORK/unattend.iso",if=none,id=cd1,media=cdrom,readonly=on \
    -device ide-cd,drive=cd1,bus=ahci0.2 \
    -netdev user,id=net0,hostfwd=tcp:127.0.0.1:13389-:3389 -device e1000e,netdev=net0 \
    -serial file:"$OUT/serial.log" -display none -qmp unix:"$WORK/qmp.sock",server=on,wait=off \
    -daemonize -pidfile "$WORK/qemu.pid" 2> "$OUT/qemu.log"
fact "qemu: $(qemu-system-x86_64 --version | head -1), started"
t2=$(date +%s)
n=0
while [ ! -s "$OUT/guest/ready.txt" ] && [ ! -s "$OUT/guest/pnp.txt" ]; do
    if ! kill -0 "$(cat "$WORK/qemu.pid")" 2> /dev/null; then
        fact "qemu: exited before the guest was ready (qemu.log)"
        exit 1
    fi
    if [ $(( $(date +%s) - t2 )) -ge 3000 ]; then
        python3 -I "$HERE/vm-helper.py" screendump "$WORK/qmp.sock" "$OUT/screens/timeout.png" || true
        fact "guest: not ready after 50 minutes (screens/, serial.log, disk/)"
        exit 1
    fi
    if [ $(( ($(date +%s) - t2) / 120 )) -ge $n ]; then
        python3 -I "$HERE/vm-helper.py" screendump "$WORK/qmp.sock" "$OUT/screens/$(printf %03d $n).png" || true
        n=$((n + 1))
    fi
    sleep 10
done
python3 -I "$HERE/vm-helper.py" screendump "$WORK/qmp.sock" "$OUT/screens/ready.png" || true
fact "guest: ready $(( $(date +%s) - t2 )) s after QEMU started"
if [ -s "$OUT/guest/ready.txt" ]; then
    sed 's/^/guest: /' "$OUT/guest/ready.txt" | tee -a "$OUT/host.txt"
else
    fact "guest: no ready post, but the report task posts (guest/pnp.txt)"
fi

# the account: guest-report.ps1 (a SYSTEM task, every 5 s) puts it in Users, Administrators and
# Remote Desktop Users, and says so in its report's "account" line; a sign-in over RDP waits for
# that (probe v7, run 46225644497: the client came 13 s after "ready", before the task's first
# report, and NLA's early user authorization said access denied, 0x5)
t3=$(date +%s)
acct=""
while :; do
    acct=$(grep -a -m1 '^account ' "$OUT/guest/pnp.txt" 2> /dev/null || true)
    groups=", ${acct#*: },"
    if [[ $groups == *", Users,"* && $groups == *", Administrators,"* && $groups == *", Remote Desktop Users,"* ]]; then
        fact "guest: $acct ($(( $(date +%s) - t3 )) s after ready)"
        break
    fi
    if [ $(( $(date +%s) - t3 )) -ge 600 ]; then
        python3 -I "$HERE/vm-helper.py" screendump "$WORK/qmp.sock" "$OUT/screens/account.png" || true
        fact "guest: the account not in its groups 10 minutes after ready: ${acct:-no report from the task (guest/pnp.txt)}"
        exit 1
    fi
    sleep 5
done

# the first sign-in: SetupComplete.cmd runs while Windows' OOBE still holds the console as
# defaultuser0 (it fetches updates); an RDP sign-in then got LOGON_MSG_BUMP_OPTIONS and was logged
# off 33 s later, before Windows opened URBDRC (probe v9, run 46229717495). The client waits until
# the report's "setup" line says OOBE is done and defaultuser0 has left the console (20 minutes).
t4=$(date +%s)
while :; do
    state=$(grep -a -m1 '^setup: ' "$OUT/guest/pnp.txt" 2> /dev/null || true)
    if [[ $state == *"OOBEInProgress=0 SystemSetupInProgress=0;"* && $state != *defaultuser0* ]]; then
        python3 -I "$HERE/vm-helper.py" screendump "$WORK/qmp.sock" "$OUT/screens/setup-done.png" || true
        fact "guest: $state ($(( $(date +%s) - t4 )) s after the account)"
        break
    fi
    if [ $(( $(date +%s) - t4 )) -ge 1200 ]; then
        python3 -I "$HERE/vm-helper.py" screendump "$WORK/qmp.sock" "$OUT/screens/setup.png" || true
        fact "guest: OOBE not done 20 minutes after the account: ${state:-no setup line (guest/pnp.txt)}"
        exit 1
    fi
    sleep 5
done
