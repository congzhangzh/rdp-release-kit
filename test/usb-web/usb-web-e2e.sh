#!/bin/bash
# web-usb-e2e (CI only, one hosted Ubuntu runner; from the probe-web-usb experiment): browser USB
# end to end. The kit's JSPI web client (urbdrc with libusb's WebUSB backend) and freerdp-web's
# "Share a USB device (preview)" in Chrome lend a USB device to our Linux host, all on this runner:
#
#   usbip-device.py (KIT_USB_VENDOR=1) ──USB/IP──► vhci-hcd port A ──usbfs──► Chrome's WebUSB
#     (granted by policy, no chooser) ──► libusb's Emscripten backend ──► urbdrc (WASM)
#     ══ RDP over websockify, MS-RDPEUSB ══► our freerdp-shadow-cli (FREERDP_SHADOW_USB)
#     ──USB/IP──► vhci-hcd port B ──► the runner's kernel enumerates the host's copy
#
#   usb-web-e2e.sh <host pkg dir> <web dir> <driver.mjs> <out dir>
#
# Checks: device (lsusb lists the virtual device), seen (a second 1d6b:0104: the host plugged
# the device the browser lent it in), used (one GET_DESCRIPTOR sent to the host's copy, with a
# length nothing else asks for (ctrl-read.py), reached usbip-device.py and came back: the whole
# chain, both ways), unplugged (the tab closes, the host's copy goes). The device is vendor
# class (0xff): WebUSB keeps HID from pages, and Linux binds no driver to it on either side.
set -Eeuo pipefail
HOST_PKG=$1
WEB=$2
DRIVER=$3
OUT=$4
HERE=$(cd "$(dirname "$0")" && pwd)
DEVICE_PY=$HERE/../usb-host/usbip-device.py
VHCI=/sys/devices/platform/vhci_hcd.0
PAGE_PORT=8199 WS_PORT=13390 RDP_PORT=3390
mkdir -p "$OUT"
: > "$OUT/checks.txt"
fact() { echo "$(date +%T.%3N) $*" | tee -a "$OUT/host.txt"; }
check() { echo "$1 $2${3:+: $3}" | tee -a "$OUT/checks.txt"; }
count() { lsusb -d 1d6b:0104 2> /dev/null | wc -l; }
# the device's log line for ctrl-read.py's one request (its wLength 77 is asked by nothing else)
marked() { grep -c "value=0x0302 index=0x0409 len=77 " "$OUT/usbip-device.log" 2> /dev/null || true; }
PIDS=()
USBMON=""
cleanup() {
    : > "$OUT/close"
    sleep 2
    for p in "${PIDS[@]}"; do kill "$p" 2> /dev/null || true; done
    [ -z "$USBMON" ] || sudo kill "$USBMON" 2> /dev/null || true
    # the kernel's side of every USB request (timeouts, resets, "can't set config"): run 46331581427
    # kept none, so its one "USB request failed with 0000054f" could not be placed
    sudo dmesg -T > "$OUT/dmesg.txt" 2>&1 || true
    # One runner, one vhci-hcd: the browser's device and the host's copy share its bandwidth_mutex, which
    # the host kernel holds across the copy's SET_CONFIGURATION (5 s timeout) while the answer needs the
    # browser's SET_INTERFACE under the same mutex (run 46904227928). So the copy can't be configured
    # here; that is this rig's limit, not a fault, and nothing above checks it. Two machines don't share it.
    if grep -q "can't set config #1, error -110" "$OUT/dmesg.txt" 2> /dev/null; then
        check KNOWN configured "the host's copy was not configured: the one-runner rig's lock cycle (both copies on vhci_hcd.0), not a fault; a configured copy needs two machines or a second vhci controller"
    fi
    sudo rm -f /etc/opt/chrome/policies/managed/kit-webusb.json
}
trap cleanup EXIT

# vhci-hcd, and the admin's step (README: the server's user may plug devices in)
sudo modprobe vhci-hcd
# usbmon: every URB on every bus (submit S, complete C, error E, with µs times and status), so a
# request the kernel gives up on (its 5 s control timeout, then an UNLINK the host turns into a
# CANCEL_REQUEST for the browser's urbdrc) shows which one it was
sudo modprobe usbmon 2> /dev/null || true
sudo mount -t debugfs none /sys/kernel/debug 2> /dev/null || true
if [ -e /sys/kernel/debug/usb/usbmon/0u ]; then
    sudo sh -c 'exec cat /sys/kernel/debug/usb/usbmon/0u > "$1"' sh "$OUT/usbmon.txt" &
    USBMON=$!
fi
sudo chgrp "$(id -gn)" "$VHCI/attach" "$VHCI/detach"
sudo chmod g+w "$VHCI/attach" "$VHCI/detach"

# the device the browser lends, port A: vendor class
KIT_USB_VENDOR=1 python3 -I "$DEVICE_PY" serve "$OUT/usbip-device.log" &
PIDS+=($!)
for _ in $(seq 1 20); do (exec 3<> /dev/tcp/127.0.0.1/3240) 2> /dev/null && break; sleep 0.5; done
sudo python3 -I "$DEVICE_PY" attach | tee -a "$OUT/host.txt"
for _ in $(seq 1 20); do [ "$(count)" -ge 1 ] && break; sleep 0.5; done
if [ "$(count)" -ne 1 ]; then
    check FAIL device "lsusb never listed 1d6b:0104"
    exit 1
fi
check PASS device "$(lsusb -d 1d6b:0104)"
NODE=""
for d in /sys/bus/usb/devices/*; do
    [ "$(cat "$d/idVendor" 2> /dev/null)" = 1d6b ] && [ "$(cat "$d/idProduct" 2> /dev/null)" = 0104 ] &&
        NODE=$(printf '/dev/bus/usb/%03d/%03d' "$(cat "$d/busnum")" "$(cat "$d/devnum")")
done
# the browser's user opens it (on a desktop: the README's udev rule, uaccess)
sudo chmod a+rw "$NODE"
fact "the browser's device: $NODE ($(stat -c '%A' "$NODE")), interface class $(cat /sys/bus/usb/devices/*/bInterfaceClass 2> /dev/null | sort -u | tr '\n' ' ')"

# Chrome's policy: this page may use the device without the chooser (this CI rig only)
sudo mkdir -p /etc/opt/chrome/policies/managed
echo '{"WebUsbAllowDevicesForUrls": [{"devices": [{"vendor_id": 7531, "product_id": 260}],
  "urls": ["http://127.0.0.1:'"$PAGE_PORT"'"]}]}' | sudo tee /etc/opt/chrome/policies/managed/kit-webusb.json > /dev/null

# the host: its desktop, the server with USB on, the gateway, the page
Xvfb :1 -noreset -screen 0 1280x800x24 > "$OUT/xvfb-host.log" 2>&1 &
PIDS+=($!)
Xvfb :98 -noreset -screen 0 1280x800x24 > "$OUT/xvfb-browser.log" 2>&1 &
PIDS+=($!)
sleep 2
FREERDP_SHADOW_USB=on FREERDP_SHADOW_USB_ALLOW=1d6b:0104 DISPLAY=:1 WLOG_LEVEL=INFO \
    WLOG_FILTER="com.freerdp.server.shadow.usb:DEBUG,com.freerdp.channels.urbdrc.server:DEBUG" \
    "$HOST_PKG/bin/freerdp-shadow-cli" /bind-address:127.0.0.1 "/port:$RDP_PORT" -auth /subsystem:x11 \
    > "$OUT/server.log" 2>&1 &
PIDS+=($!)
for _ in $(seq 1 30); do grep -q "Listening on" "$OUT/server.log" 2> /dev/null && break; sleep 1; done
grep -q "Listening on" "$OUT/server.log" || { check FAIL server "not listening (server.log)"; exit 1; }
websockify "127.0.0.1:$WS_PORT" "127.0.0.1:$RDP_PORT" > "$OUT/websockify.log" 2>&1 &
PIDS+=($!)
python3 -I "$HERE/../coi-http.py" "$PAGE_PORT" "$WEB" > "$OUT/http.log" 2>&1 &
PIDS+=($!)
sleep 1

# the browser: headed on Xvfb (the experiment does not count on headless Chrome's USB)
rm -f "$OUT/close"
# ?extra= (app.js: the form's Extra options, for testing): urbdrc's own DEBUG lines in console.txt
LOGF="/log-filters:com.freerdp.channels.urbdrc.client:DEBUG"
DISPLAY=:98 node "$DRIVER" "http://127.0.0.1:$PAGE_PORT/index.html?extra=$LOGF" "127.0.0.1:$WS_PORT" usb usb "$OUT" \
    > "$OUT/driver.log" 2>&1 &
DRIVER_PID=$!
PIDS+=("$DRIVER_PID")
seen=""
for _ in $(seq 1 120); do
    [ "$(count)" -ge 2 ] && { seen=1; break; }
    kill -0 "$DRIVER_PID" 2> /dev/null || break
    sleep 1
done
fact "lsusb after the browser: $(lsusb -d 1d6b:0104 | tr '\n' ';')"
if [ -n "$seen" ]; then
    check PASS seen "a second 1d6b:0104: the host plugged in the device the browser lent it"
else
    check FAIL seen "no second 1d6b:0104 within 120 s (driver.log, console.txt, server.log)"
fi
sleep 3
# the host's copy: the 1d6b:0104 that is not the browser's own
COPY=""
for d in /sys/bus/usb/devices/*; do
    [ "$(cat "$d/idVendor" 2> /dev/null)" = 1d6b ] && [ "$(cat "$d/idProduct" 2> /dev/null)" = 0104 ] || continue
    n=$(printf '/dev/bus/usb/%03d/%03d' "$(cat "$d/busnum")" "$(cat "$d/devnum")")
    [ "$n" = "$NODE" ] || COPY=$n
done
fact "the host's copy: ${COPY:-none}"
before=$(marked)
fact "ctrl-read starts (usbmon: $( [ -n "$USBMON" ] && echo on || echo off))"
name=""
[ -z "$COPY" ] || name=$(sudo timeout 20 python3 -I "$HERE/ctrl-read.py" "$COPY" 2>&1 || true)
sleep 1
after=$(marked)
fact "ctrl-read on the copy: '${name}'; marked requests at the device: ${before:-0} → ${after:-0}"
if [ "$name" = "Kit Test Device" ] && [ "${after:-0}" -gt "${before:-0}" ]; then
    check PASS used "a GET_DESCRIPTOR sent to the host's copy reached the device and came back ('$name'): vhci, the host, RDP, urbdrc (WASM), libusb's WebUSB, Chrome"
else
    check FAIL used "the host's copy: '${name:-no answer}', marked requests ${before:-0} → ${after:-0}"
fi

# the tab closes: the host's copy goes
: > "$OUT/close"
for _ in $(seq 1 30); do kill -0 "$DRIVER_PID" 2> /dev/null || break; sleep 1; done
for _ in $(seq 1 20); do [ "$(count)" -le 1 ] && break; sleep 1; done
if [ -n "$seen" ] && [ "$(count)" -le 1 ]; then
    check PASS unplugged "the tab closed, the host's copy went"
else
    check FAIL unplugged "$(count) devices after the tab closed"
fi

grep -q '^FAIL' "$OUT/checks.txt" && exit 1
exit 0
