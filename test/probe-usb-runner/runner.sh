#!/bin/bash
# probe-usb-runner (CI only, as root on a hosted runner that is thrown away): can a hosted
# Ubuntu runner carry the USB redirection test of the Linux client (freerdp-comp-usb-g1's
# phase 1: the kit's client redirecting a virtual USB device into Windows' own Remote Desktop)?
# Two things it needs, asked here before anything is built on them:
#  1. a virtual USB device: dummy_hcd + the configfs gadget (gadget.sh), or else USB/IP's
#     vhci-hcd; which modules the runner's kernel has, loaded one by one;
#  2. a Windows to connect to on the same runner: /dev/kvm, for Windows in QEMU (the Windows
#     runners can't take a USB device: no Linux kernel there, and our Windows client has no USB).
#
#   runner.sh <out dir>
#
# Facts in <out>/host.txt, PASS/FAIL/INFO lines in <out>/checks.txt, one line in <out>/result.txt.
# It fails only when the gadget can't be made, the one thing every later test needs.
set -Eeuo pipefail
OUT=$1
mkdir -p "$OUT"
HERE=$(cd "$(dirname "$0")" && pwd)
: > "$OUT/checks.txt"
fact() { echo "$*" | tee -a "$OUT/host.txt"; }
check() { echo "$1 $2${3:+: $3}" | tee -a "$OUT/checks.txt"; }

fact "kernel: $(uname -r) ($(uname -m)); cpus: $(nproc); $(free -h | awk '/^Mem:/ {print "memory: " $2 ", available " $7}')"
fact "disk /: $(df -h / | awk 'NR == 2 {print $4 " free of " $2}'); /mnt: $(df -h /mnt 2> /dev/null | awk 'NR == 2 {print $4 " free of " $2}')"
fact "cpu virtualization flags: $(grep -o -w -E 'vmx|svm' /proc/cpuinfo | sort -u | tr '\n' ' ')"

# 2. KVM: KVM_GET_API_VERSION (_IO(0xAE, 0x00)) on /dev/kvm answers 12 when KVM works
if [ -e /dev/kvm ]; then
    fact "/dev/kvm: $(stat -c '%A %U:%G' /dev/kvm)"
    api=$(python3 -I -c 'import fcntl, os; fd = os.open("/dev/kvm", os.O_RDWR); print(fcntl.ioctl(fd, 0xAE00))' 2>&1) || true
    check "$([ "$api" = 12 ] && echo PASS || echo FAIL)" "kvm" "KVM_GET_API_VERSION=$api"
else
    check FAIL kvm "no /dev/kvm"
fi

# 1. the modules: the runner's kernel's own, from linux-modules-extra when they are not in the base
mods=(dummy_hcd libcomposite usb_f_mass_storage raw_gadget vhci_hcd usbip_host)
missing=0
for m in "${mods[@]}"; do modinfo "$m" > /dev/null 2>&1 || missing=1; done
if [ $missing = 1 ]; then
    fact "linux-modules-extra-$(uname -r): installing"
    apt-get -q -y install "linux-modules-extra-$(uname -r)" > "$OUT/apt-modules-extra.log" 2>&1 ||
        fact "linux-modules-extra-$(uname -r): not installed (apt-modules-extra.log)"
fi
for m in "${mods[@]}"; do
    if ! modinfo "$m" > /dev/null 2>&1; then
        check INFO "module $m" "not in this kernel"
    elif modprobe "$m" 2> "$OUT/modprobe-$m.log"; then
        check INFO "module $m" "loaded ($(modinfo -F filename "$m"))"
    else
        check INFO "module $m" "found, not loaded: $(head -1 "$OUT/modprobe-$m.log")"
    fi
done

# the gadget: made, seen on the dummy bus, usb-storage bound to it, removed again
rc=0
if "$HERE/gadget.sh" up "$OUT/gadget" > "$OUT/gadget.log" 2>&1; then
    seen=""
    for _ in $(seq 1 20); do
        seen=$(lsusb -d 1d6b:0104 || true)
        [ -n "$seen" ] && break
        sleep 0.5
    done
    if [ -n "$seen" ]; then
        check PASS gadget "seen: $seen"
        lsusb -v -d 1d6b:0104 > "$OUT/lsusb-v.txt" 2>&1 || true
        sleep 2
        # which kernel driver holds its interface (usb-storage: what urbdrc must detach)
        for intf in /sys/bus/usb/devices/*:1.0; do
            [ "$(cat "$intf/../idVendor" 2> /dev/null):$(cat "$intf/../idProduct" 2> /dev/null)" = 1d6b:0104 ] || continue
            check INFO "gadget driver" "$(basename "$(readlink -f "$intf/driver" 2> /dev/null || echo none)") on $(basename "$intf")"
            fact "gadget node: /dev/bus/usb/$(printf %03d "$(cat "$intf/../busnum")")/$(printf %03d "$(cat "$intf/../devnum")")"
        done
    else
        check FAIL gadget "bound to the UDC, but lsusb never listed 1d6b:0104 (dmesg.txt)"
        rc=1
    fi
else
    check FAIL gadget "not made: $(tail -1 "$OUT/gadget.log")"
    rc=1
fi
"$HERE/gadget.sh" down >> "$OUT/gadget.log" 2>&1 || true
dmesg | tail -60 > "$OUT/dmesg.txt" || true

echo "probe-usb-runner: $(grep -c '^PASS' "$OUT/checks.txt") PASS, $(grep -c '^FAIL' "$OUT/checks.txt") FAIL; kvm $(grep '^[A-Z]* kvm' "$OUT/checks.txt" | cut -d' ' -f1), gadget $(grep '^[A-Z]* gadget:' "$OUT/checks.txt" | cut -d' ' -f1)" | tee "$OUT/result.txt"
exit $rc
