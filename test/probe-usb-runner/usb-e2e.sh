#!/bin/bash
# probe-usb-runner (CI only, as root, after windows-vm.sh): the client redirects a virtual USB
# device into Windows' own Remote Desktop.
#
#   KIT_USB_USER=<name> KIT_USB_PASS=<password> usb-e2e.sh <client> <out dir>
#
# <client>: an xfreerdp3 or sdl-freerdp with urbdrc (the probe takes Ubuntu's freerdp3-x11; the
# kit's own client once kit-usb-phase1 is in). Run as root here: /dev/bus/usb is root's on a
# runner (a user's desktop gets a per-device udev rule instead, the product owner's pick).
#  1. the device: usbip-device.py serves 1d6b:0104 on 127.0.0.1:3240, attach hands it to
#     vhci-hcd; PASS when lsusb lists it.
#  1b. the README's udev rule for this one device, run as the README writes it, then the two ways
#     to make it take effect: udevadm trigger for that device, and a replug (vhci-hcd detach and
#     attach). Facts, not a check: the tags udev gave the device, its ACL, the login sessions.
#     uaccess gives the ACL to the user of the seat's active local session, and a runner has none,
#     so an empty ACL here says nothing against the rule; the tags say whether it matched.
#  2. the session: the client connects to 127.0.0.1:13389 with /usb:id:1d6b:0104, urbdrc at DEBUG.
#  3. seen: guest-report.ps1 posts a present device whose id names VID_1D6B&PID_0104 (probe v10
#     passed this, with no driver: Status Error, no transfers). used (v11, the product owner's
#     condition for "preview"): Windows' own HID driver has it (a line "OK <class> <name> ...
#     VID_1D6B&PID_0104"), and data moved: a program inside Windows read the device's "KIT" report
#     (guest-report's "hid" line: 4B-49-54) and the device sent interrupt reports after the client
#     started (usbip-device.log). 4 minutes. The device's own log shows the requests that reached
#     it: after the redirect, Windows'.
# A FAIL in 3 with 1 and the channel up is a fact about this Windows (RemoteFX USB redirection
# on 26H2 is reported broken by users since 24H2, not by Microsoft): the result line says so.
set -Eeuo pipefail
CLIENT=$1
OUT=$2
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT"
touch "$OUT/checks.txt"
fact() { echo "$*" | tee -a "$OUT/host.txt"; }
check() { echo "$1 $2${3:+: $3}" | tee -a "$OUT/checks.txt"; }
: "${KIT_USB_USER:?}" "${KIT_USB_PASS:?}"

fact "client: $("$CLIENT" /version 2>&1 | head -1)"
"$CLIENT" /buildconfig > "$OUT/client-buildconfig.txt" 2>&1 || true
fact "client buildconfig: $(grep -o -i 'CHANNEL_URBDRC[^ ]*' "$OUT/client-buildconfig.txt" | tr '\n' ' ')"

# 1. the device
modprobe vhci-hcd
python3 -I "$HERE/usbip-device.py" serve "$OUT/usbip-device.log" &
echo $! > "$OUT/usbip-device.pid"
for _ in $(seq 1 20); do
    (exec 3<> /dev/tcp/127.0.0.1/3240) 2> /dev/null && break
    sleep 0.5
done
plug() {
    local out
    out=$(python3 -I "$HERE/usbip-device.py" attach)
    echo "$out" | tee -a "$OUT/host.txt"
    port=${out##* }
    seen=""
    for _ in $(seq 1 20); do
        seen=$(lsusb -d 1d6b:0104 || true)
        [ -n "$seen" ] && break
        sleep 0.5
    done
}
port=""
plug
if [ -z "$seen" ]; then
    check FAIL device "vhci-hcd took the socket, lsusb never listed 1d6b:0104"
    dmesg | tail -40 > "$OUT/dmesg.txt" || true
    exit 1
fi
check PASS device "$seen"
lsusb -v -d 1d6b:0104 > "$OUT/lsusb-v.txt" 2>&1 || true

# 1b. the README's udev rule
sysdev() {
    local d
    for d in /sys/bus/usb/devices/*; do
        [ "$(cat "$d/idVendor" 2> /dev/null)" = 1d6b ] && [ "$(cat "$d/idProduct" 2> /dev/null)" = 0104 ] &&
            { echo "$d"; return 0; }
    done
    return 0  # none: an empty answer, not an error (set -e)
}
udev_facts() {
    local sys
    sys=$(sysdev)
    [ -n "$sys" ] || { fact "udev, $1: no device"; return; }
    fact "udev, $1: $(udevadm info -q property "$sys" | grep -E '^(TAGS|CURRENT_TAGS|ID_SEAT)=' | tr '\n' ' ')ACL users: $(getfacl -p -c "/dev/$(udevadm info -q name "$sys")" 2> /dev/null | grep -E '^user:[^:]+:' | tr '\n' ' ')"
}
udev_facts "before the rule"
# the README's line, <vid> and <pid> filled in
echo 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="1d6b", ATTR{idProduct}=="0104", TAG+="uaccess"' | sudo tee /etc/udev/rules.d/70-freerdp-usb-1d6b-0104.rules && sudo udevadm control --reload
udevadm settle
udev_facts "after the rule and the reload"
sudo udevadm trigger --attr-match=idVendor=1d6b --attr-match=idProduct=0104 && udevadm settle
udev_facts "after udevadm trigger --attr-match=idVendor=1d6b --attr-match=idProduct=0104"
python3 -I "$HERE/usbip-device.py" detach "$port" | tee -a "$OUT/host.txt"
for _ in $(seq 1 20); do
    [ -z "$(lsusb -d 1d6b:0104 || true)" ] && break
    sleep 0.5
done
plug
udevadm settle
if [ -n "$seen" ]; then
    udev_facts "after a replug"
else
    check FAIL device "not back after the replug"
    exit 1
fi
fact "udev: login sessions: $(loginctl list-sessions --no-legend 2>&1 | tr -s ' ' | tr '\n' ';')"
before=$(wc -l < "$OUT/usbip-device.log")

# 2. the session (the guest's own sign-in session is taken over: one session on Windows 11)
xvfb-run -a "$CLIENT" /v:127.0.0.1:13389 /u:"$KIT_USB_USER" /p:"$KIT_USB_PASS" /cert:ignore \
    /size:1280x800 /usb:id:1d6b:0104 /log-level:INFO \
    "/log-filters:com.freerdp.channels.urbdrc.client:DEBUG,com.freerdp.channels.drdynvc.client:DEBUG" \
    > "$OUT/client.log" 2>&1 &
client_pid=$!
fact "client: started"

# 3. the device inside Windows: seen, then used
found="" driver="" hidread=""
for _ in $(seq 1 48); do
    sleep 5
    kill -0 $client_pid 2> /dev/null || { fact "client: exited ($(grep -a '\[ERROR\]' "$OUT/client.log" | head -1 || tail -1 "$OUT/client.log"))"; break; }
    pnp="$OUT/guest/pnp.txt"
    [ -s "$pnp" ] || continue
    found=$(grep -a -i 'VID_1D6B&PID_0104' "$pnp" | head -4 | tr -s ' ' | tr '\n' ';' || true)
    driver=$(grep -a -i -E '^OK +[A-Za-z]+ .*VID_1D6B&PID_0104' "$pnp" | head -2 | tr -s ' ' | tr '\n' ';' || true)
    hidread=$(grep -a -m1 '^hid: ' "$pnp" || true)
    [[ -n $driver && $hidread == *"read 00-4B-49-54"* ]] && break
done
sleep 5  # the device's requests after the redirect
after=$(wc -l < "$OUT/usbip-device.log")
fact "device: $((after - before)) log lines after the client started; interrupt reports: $(tail -n +"$((before + 1))" "$OUT/usbip-device.log" | grep -a -c 'interrupt in #' || true) logged ($(grep -a 'interrupt in #' "$OUT/usbip-device.log" | tail -1 | cut -d' ' -f2-))"
fact "guest: ${hidread:-no hid line}"
grep -c -i "urbdrc" "$OUT/client.log" > /dev/null &&
    fact "client: urbdrc lines $(grep -c -i urbdrc "$OUT/client.log"); dynamic channels: $(grep -o -i 'URBDRC[A-Z_]*' "$OUT/client.log" | sort -u | tr '\n' ' ')"
if [ -n "$found" ]; then
    check PASS windows "a present device in Windows: $found"
else
    check FAIL windows "no VID_1D6B&PID_0104 in Windows' devices within 4 minutes (guest/pnp.txt). A Windows fact if the device and urbdrc's channel were up: RemoteFX USB redirection on Windows 11 26H2 is untested"
fi
if [ -n "$driver" ]; then
    check PASS driver "Windows' own driver has it: $driver"
else
    check FAIL driver "no VID_1D6B&PID_0104 with Status OK and a class (guest/pnp.txt)"
fi
reports=$(tail -n +"$((before + 1))" "$OUT/usbip-device.log" | grep -a -c 'interrupt in #' || true)
if [[ $hidread == *"read 00-4B-49-54"* && $hidread == *"get 00-4B-49-54"* && $reports -gt 0 ]]; then
    check PASS data "read inside Windows through hid.dll: ${hidread#hid: }; the device sent interrupt reports after the client started"
else
    check FAIL data "no KIT report read inside Windows, or no interrupt report after the client started: ${hidread:-no hid line}; $reports interrupt lines"
fi
kill $client_pid 2> /dev/null || true
grep -q '^FAIL' "$OUT/checks.txt" && exit 1
exit 0
