#!/bin/bash
# probe-usb-host (CI only, one hosted Ubuntu runner, no Windows): USB phase 2, a client's USB device
# plugged into our Linux host. Everything runs on this runner:
#
#   usbip-device.py ──USB/IP──► vhci-hcd port A ──libusb──► the kit's client (/usb:id:1d6b:0104)
#        ══ RDP, MS-RDPEUSB ══► our freerdp-shadow-cli (FREERDP_SHADOW_USB) ──USB/IP──► vhci-hcd port B
#        ──► Linux's usbhid ──► /dev/hidrawN, read here
#
#   usb-host-e2e.sh <host pkg dir> <client sdl-freerdp> <out dir>
#
# Checks: device (lsusb lists the virtual device), seen (a second 1d6b:0104 on the host's side),
# used (its /dev/hidraw gives the device's "KIT" report: data through the client's urbdrc and
# libusb, RDP and the server's bridge), unplugged (the client goes, the second device goes), and
# refused (a device not in FREERDP_SHADOW_USB_ALLOW is not plugged in). The vhci-hcd permission
# is the README's admin step, here by chmod; the client runs as root (/dev/bus/usb is root's here).
set -Eeuo pipefail
HOST_PKG=$1
CLIENT=$2
OUT=$3
HERE=$(cd "$(dirname "$0")" && pwd)
VHCI=/sys/devices/platform/vhci_hcd.0
mkdir -p "$OUT"
: > "$OUT/checks.txt"
fact() { echo "$*" | tee -a "$OUT/host.txt"; }
check() { echo "$1 $2${3:+: $3}" | tee -a "$OUT/checks.txt"; }
count() { lsusb -d 1d6b:0104 2> /dev/null | wc -l; }

# vhci-hcd, and the admin's step: the server's user may plug devices in
sudo modprobe vhci-hcd
sudo chgrp "$(id -gn)" "$VHCI/attach" "$VHCI/detach"
sudo chmod g+w "$VHCI/attach" "$VHCI/detach"
fact "vhci: $(stat -c '%A %G %n' "$VHCI/attach" "$VHCI/detach" | tr '\n' ';')"

# the client's device, port A
python3 -I "$HERE/usbip-device.py" serve "$OUT/usbip-device.log" &
for _ in $(seq 1 20); do (exec 3<> /dev/tcp/127.0.0.1/3240) 2> /dev/null && break; sleep 0.5; done
sudo python3 -I "$HERE/usbip-device.py" attach | tee -a "$OUT/host.txt"
for _ in $(seq 1 20); do [ "$(count)" -ge 1 ] && break; sleep 0.5; done
if [ "$(count)" -ne 1 ]; then
    check FAIL device "lsusb never listed 1d6b:0104"
    exit 1
fi
check PASS device "$(lsusb -d 1d6b:0104)"
# the client's side of it, in sysfs: "used" reads only from a hidraw that is not under it
SIDE_A=""
for d in /sys/bus/usb/devices/*; do
    [ "$(cat "$d/idVendor" 2> /dev/null)" = 1d6b ] && [ "$(cat "$d/idProduct" 2> /dev/null)" = 0104 ] &&
        SIDE_A=$(readlink -f "$d")
done
fact "the client's device in sysfs: ${SIDE_A:-not found}"
# the client names that one device by its bus address, not by id: on one machine the host's copy
# is a 1d6b:0104 too, and /usb:id took it back in a loop (run 46246183385). Not run since.
ADDR=$(printf '%x:%x' "$(cat "$SIDE_A/busnum")" "$(cat "$SIDE_A/devnum")")

# two X servers: the host's desktop and the client's window
Xvfb :1 -noreset -screen 0 1280x800x24 > "$OUT/xvfb-host.log" 2>&1 &
Xvfb :99 -noreset -screen 0 1280x800x24 > "$OUT/xvfb-client.log" 2>&1 &
sleep 2

server() { # <allow list> <log name>
    FREERDP_SHADOW_USB=on FREERDP_SHADOW_USB_ALLOW="$1" DISPLAY=:1 WLOG_LEVEL=INFO \
        WLOG_FILTER="com.freerdp.server.shadow.usb:DEBUG,com.freerdp.channels.urbdrc.server:DEBUG" \
        "$HOST_PKG/bin/freerdp-shadow-cli" /bind-address:127.0.0.1 /port:3390 -auth /subsystem:x11 \
        > "$OUT/$2" 2>&1 &
    SPID=$!
    for _ in $(seq 1 30); do grep -q "Listening on" "$OUT/$2" 2> /dev/null && return 0; sleep 1; done
    fact "server: not listening ($2)"
    return 1
}
client() { # <log name>
    sudo DISPLAY=:99 "$CLIENT" /v:127.0.0.1:3390 /u:usb /p:usb /cert:ignore "/usb:addr:$ADDR" /sec:tls \
        /log-level:INFO "/log-filters:com.freerdp.channels.urbdrc.client:DEBUG" 2>&1 |
        tee "$OUT/$1" > /dev/null &
}
stop() { sudo pkill -x sdl-freerdp 2> /dev/null || true; kill "$SPID" 2> /dev/null || true; sleep 3; }

# 1. listed: seen, used, unplugged
server "1d6b:0104" server.log
client client.log
seen=""
for _ in $(seq 1 60); do
    [ "$(count)" -ge 2 ] && { seen=1; break; }
    sleep 1
done
fact "lsusb after the client: $(lsusb -d 1d6b:0104 | tr '\n' ';')"
if [ -n "$seen" ]; then
    check PASS seen "a second 1d6b:0104 on this host: the server plugged the client's device in"
else
    check FAIL seen "no second 1d6b:0104 within 60 s (server.log, client.log)"
fi

hidraw=""
for _ in $(seq 1 20); do
    [ -n "$seen" ] || break
    for d in /sys/class/hidraw/hidraw*; do
        grep -q -i 'HID_ID=0003:00001D6B:00000104' "$d/device/uevent" 2> /dev/null || continue
        case "$(readlink -f "$d/device")" in
            "$SIDE_A"/*) ;; # the client's own side: not the host's copy
            *) hidraw=/dev/$(basename "$d") ;;
        esac
    done
    [ -n "$hidraw" ] && break
    sleep 1
done
fact "hidraw: ${hidraw:-none} ($(find /sys/class/hidraw -mindepth 1 -maxdepth 1 -printf '%f ' 2> /dev/null))"
before=$(wc -l < "$OUT/usbip-device.log")
report=""
if [ -n "$hidraw" ]; then
    report=$(sudo timeout 10 python3 -I -c 'import os, sys; fd = os.open(sys.argv[1], os.O_RDONLY); print(os.read(fd, 8).hex())' "$hidraw" 2>&1 || true)
fi
sleep 2
fact "hidraw report: ${report:-none}; device log lines since: $(( $(wc -l < "$OUT/usbip-device.log") - before ))"
if [[ $report == 4b4954* ]]; then
    check PASS used "read 'KIT' from $hidraw: Linux's usbhid on the host, the data through RDP"
else
    check FAIL used "no KIT report from ${hidraw:-a hidraw}: ${report:-nothing}"
fi

stop
for _ in $(seq 1 15); do [ "$(count)" -le 1 ] && break; sleep 1; done
if [ "$(count)" -le 1 ]; then
    check PASS unplugged "the client went, the host's copy went ($(count) left)"
else
    check FAIL unplugged "still $(count) devices after the client went"
fi

# 2. not listed: refused
server "0000:0000" server-refused.log
client client-refused.log
sleep 20
if [ "$(count)" -le 1 ] && grep -q "refused: not in FREERDP_SHADOW_USB_ALLOW" "$OUT/server-refused.log"; then
    check PASS refused "not in the list: not plugged in, and the server says why"
else
    check FAIL refused "count $(count); $(grep -i -m1 'usb' "$OUT/server-refused.log" || echo 'no USB line')"
fi
stop

grep -q '^FAIL' "$OUT/checks.txt" && exit 1
exit 0
