#!/bin/bash
# probe-usb-runner (CI only, as root, after the run): the guest's own traces, read from its disk
# once QEMU has ended (the "Stop Windows" step asked Windows to power off): whether the probe's
# scripts reached C: and ran, what they printed, and what Windows Setup logged (probe v5 found
# this way that no first-logon command ran and the account had no group).
#
#   guest-disk.sh <work dir> <out dir>       (the files land in <out>/disk)
#
# Read-only all the way: qemu-nbd --read-only, the NTFS partition mounted ro. Not copied: Panther's
# unattend files (the account). Never fails the job: a missing piece becomes a line in host.txt.
set -uo pipefail
WORK=$1
OUT=$2
HERE=$(cd "$(dirname "$0")" && pwd)
DISK=$OUT/disk
MNT=$WORK/mnt
mkdir -p "$DISK" "$MNT"
fact() { echo "$*" | tee -a "$OUT/host.txt"; }
[ -f "$WORK/win.qcow2" ] || { fact "disk: no win.qcow2"; exit 0; }

pid=$(cat "$WORK/qemu.pid" 2> /dev/null || true)
if [ -n "$pid" ]; then
    for _ in $(seq 1 36); do
        kill -0 "$pid" 2> /dev/null || break
        sleep 5
    done
    if kill -0 "$pid" 2> /dev/null; then
        python3 -I "$HERE/vm-helper.py" quit "$WORK/qmp.sock"
        sleep 3
        kill "$pid" 2> /dev/null || true
        sleep 2
        fact "disk: Windows did not power off within 3 minutes; QEMU ended (the volume may be dirty)"
    fi
fi

if ! modprobe nbd max_part=8 2> "$DISK/modprobe-nbd.txt"; then
    fact "disk: no nbd module ($(head -1 "$DISK/modprobe-nbd.txt"))"
    exit 0
fi
qemu-nbd --read-only --format=qcow2 --connect=/dev/nbd0 "$WORK/win.qcow2"
for _ in $(seq 1 20); do
    [ -b /dev/nbd0p2 ] && break
    sleep 0.5
done
lsblk -o NAME,SIZE,FSTYPE,LABEL /dev/nbd0 > "$DISK/lsblk.txt" 2>&1 || true
if mount -t ntfs3 -o ro /dev/nbd0p2 "$MNT" 2> "$DISK/mount.txt"; then
    fact "disk: C: mounted read-only (ntfs3)"
elif ntfs-3g -o ro /dev/nbd0p2 "$MNT" 2>> "$DISK/mount.txt"; then
    fact "disk: C: mounted read-only (ntfs-3g)"
else
    fact "disk: C: would not mount ($(tail -1 "$DISK/mount.txt"))"
    qemu-nbd --disconnect /dev/nbd0 > /dev/null
    exit 0
fi

# the probe's traces (autounattend.xml's specialize copy, SetupComplete.cmd, guest-setup.ps1, the
# report task's newest report and error),
# then Setup's own logs
for f in kit-specialize.txt Windows/Setup/Scripts/SetupComplete.cmd kit/setupcomplete.txt \
    kit/setup-transcript.txt kit/report.txt kit/report-error.txt \
    Windows/Panther/setupact.log Windows/Panther/setuperr.log \
    Windows/Panther/UnattendGC/setupact.log Windows/Panther/UnattendGC/setuperr.log; do
    src=$(find "$MNT" -maxdepth 4 -ipath "$MNT/$f" 2> /dev/null | head -1)
    if [ -n "$src" ]; then
        cp "$src" "$DISK/$(echo "$f" | tr '/' '_')"
        fact "disk: $f, $(stat -c %s "$src") bytes"
    else
        fact "disk: no $f"
    fi
done
umount "$MNT"
qemu-nbd --disconnect /dev/nbd0 > /dev/null
