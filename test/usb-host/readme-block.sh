#!/bin/bash
# The README's "USB on the Linux server" block, run as the README writes it (CI only, on a runner
# that is thrown away), then what it must have done (the product owner's condition: the block is
# shipped only once it has run as written).
#
#   test/usb-host/readme-block.sh [docs/install.md]      (as the server's user, not root: the block has its own sudo)
#
# The block is copied out of the README itself, the first ```sh block after the paragraph that
# starts "**USB on the Linux server", so a change there is tested here; only "<the user the server runs as>" is filled in
# (this runner's user). Then: vhci-hcd is loaded and loads at boot, its attach and detach files
# belong to the group freerdp-usb and that group may write them, and the user is in the group.
#
# When the files are not the group's (round 46260965726: they stayed root:root --w-------), the
# udev diagnostics follow (what udevadm test makes of the device, udevd's journal), then the
# README's by-hand fallback, when it has one (a caution line after the block with a `sudo chgrp ...`
# command; round 46267472389 passed by the rule, so none since), run as written and checked the same way. Last, as the server's user in the group (sg, not root): a
# virtual USB device (usbip-device.py) is plugged in through vhci-hcd's attach file and must
# appear, then unplugged through detach and must go: what the server does for a client's device.
#
# Every result is a line: PASS/FAIL (the exit status is 0 only when the block as written passed
# everything; a FAIL marked "fallback:" or "after the fallback" leaves it as it was), INFO (facts,
# no verdict). kit.yml puts them in the run's summary.
# shellcheck disable=SC2016  # the checks are strings, eval'ed by check()
set -Eeuo pipefail
README=${1:-docs/install.md}
HERE=$(cd "$(dirname "$0")" && pwd)
VHCI=/sys/devices/platform/vhci_hcd.0
block=$(awk '/^\*\*USB on the Linux server/ {found = 1} found && /^```sh$/ {inside = 1; next}
             inside && /^```$/ {exit} inside {print}' "$README")
[ -n "$block" ] || { echo "FAIL no \`\`\`sh block after \"USB on the Linux server\" in $README"; exit 1; }
# the caution line's by-hand command: the first `sudo chgrp freerdp-usb ...` after the block
fallback=$(awk '/^\*\*USB on the Linux server/ {found = 1} found && /^```sh$/ {inside = 1}
                inside && /`sudo chgrp freerdp-usb/ {print; exit}' "$README" |
           grep -o '`sudo chgrp freerdp-usb[^`]*`' | head -n 1 | tr -d '`' || true)
user=$(id -un)

echo "INFO systemd-udevd: $(systemctl is-active systemd-udevd 2>&1 || true); udevadm $(udevadm --version 2>&1 | head -n 1)"
echo "INFO virtualization: $(systemd-detect-virt 2>&1 || true); container: $(systemd-detect-virt --container 2>&1 || true)"
echo "== the block, as $README has it (the server's user: $user)"
echo "$block"
echo "== running it"
bash -Eeuo pipefail -c "${block//<the user the server runs as>/$user}"
sudo udevadm settle

fail=0
# check <what> <test, eval'ed> <shown on a FAIL> [fallback: a FAIL that leaves the exit status]
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1: $3"; [ -n "${4-}" ] || fail=1; fi; }
group_ok() { [ "$(stat -c %G "$VHCI/$1")" = freerdp-usb ] && [ "$(( 0$(stat -c %a "$VHCI/$1") & 020 ))" -ne 0 ]; }
check "vhci-hcd is loaded" '[ -d "$VHCI" ]' "no $VHCI"
check "vhci-hcd loads at boot" 'grep -q -x vhci-hcd /etc/modules-load.d/vhci-hcd.conf' \
    "$(cat /etc/modules-load.d/vhci-hcd.conf 2> /dev/null)"
by_rule=1
for f in attach detach; do
    if [ -d "$VHCI" ]; then group_ok "$f" || by_rule=0; else by_rule=0; fi
    check "$f belongs to freerdp-usb and the group may write it" 'group_ok "$f"' \
        "$(stat -c '%A %U:%G' "$VHCI/$f" 2>&1)"
done
check "$user is in freerdp-usb" 'id -nG "$user" | tr " " "\n" | grep -q -x freerdp-usb' "$(id -nG "$user")"
check "the rule is the README's" 'grep -q "KERNEL==\"vhci_hcd.0\"" /etc/udev/rules.d/70-freerdp-usb-host.rules' \
    "$(cat /etc/udev/rules.d/70-freerdp-usb-host.rules 2> /dev/null)"

if [ "$by_rule" = 0 ] && [ -d "$VHCI" ]; then
    echo "== the rule did not take effect: udev's view of the device"
    # shellcheck disable=SC2024  # the log is the user's, not root's
    sudo udevadm test "$VHCI" > udevadm-test.log 2>&1 || true
    tail -n 40 udevadm-test.log
    echo "INFO udevadm test: $(grep -c 70-freerdp-usb-host udevadm-test.log || true) line(s) name the rule file, $(grep -i run udevadm-test.log | grep -c chgrp || true) a RUN with chgrp"
    echo "== udevd's journal"
    sudo journalctl -u systemd-udevd -n 40 --no-pager 2>&1 || true
    if [ -n "$fallback" ]; then
        echo "== the README's by-hand fallback, as written: $fallback"
        bash -Eeuo pipefail -c "$fallback" || echo "FAIL fallback: the command itself failed (exit $?)"
        for f in attach detach; do
            check "fallback: $f belongs to freerdp-usb and the group may write it" 'group_ok "$f"' \
                "$(stat -c '%A %U:%G' "$VHCI/$f")" fallback
        done
    else
        echo "INFO the README has no \`sudo chgrp freerdp-usb ...\` fallback after the block"
    fi
fi

# a device plugged in and out by the server's user (in the group, not root), as the server does
if [ -d "$VHCI" ] && group_ok attach && group_ok detach; then
    if [ "$by_rule" = 1 ]; then how="by the rule"; mark=""; else how="after the fallback"; mark=fallback; fi
    log=$(mktemp)
    python3 "$HERE/usbip-device.py" serve "$log" &
    served=$!
    trap 'kill "$served" 2> /dev/null || true' EXIT
    for _ in $(seq 50); do (exec 3<> /dev/tcp/127.0.0.1/3240) 2> /dev/null && break; sleep 0.1; done
    present() {
        local d
        for d in /sys/bus/usb/devices/*; do
            [ "$(cat "$d/idVendor" 2> /dev/null)" = 1d6b ] && [ "$(cat "$d/idProduct" 2> /dev/null)" = 0104 ] &&
                realpath "$d" | grep -q vhci_hcd && return 0
        done
        return 1
    }
    out=$(sg freerdp-usb -c "python3 '$HERE/usbip-device.py' attach" 2>&1) || true
    echo "INFO attach as $user: $out"
    port=$(sed -n 's/.*on vhci-hcd port \([0-9]*\).*/\1/p' <<< "$out")
    for _ in $(seq 100); do present && break; sleep 0.1; done
    check "$how: as $user (group freerdp-usb, not root), attach plugs a device in: 1d6b:0104 appears" \
        present "$(ls /sys/bus/usb/devices | tr '\n' ' ')" $mark
    if [ -n "$port" ]; then
        out=$(sg freerdp-usb -c "python3 '$HERE/usbip-device.py' detach $port" 2>&1) || true
        echo "INFO detach as $user: $out"
        for _ in $(seq 100); do present || break; sleep 0.1; done
        check "$how: as $user, detach unplugs it: 1d6b:0104 is gone" '! present' "$out" $mark
    fi
    kill "$served" 2> /dev/null || true
    echo "INFO the device's log: $(wc -l < "$log") line(s)"
    rm -f "$log"
else
    echo "FAIL no attach as $user: the attach and detach files are not the group's"
    fail=1
fi
exit $fail
