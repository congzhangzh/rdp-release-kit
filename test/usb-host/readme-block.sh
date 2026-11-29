#!/bin/bash
# The README's "USB on the Linux server" block, run as the README writes it (CI only, on a runner
# that is thrown away), then what it must have done (the product owner's condition: the block is
# shipped only once it has run as written).
#
#   test/usb-host/readme-block.sh [README.md]      (as the server's user, not root: the block has its own sudo)
#
# The block is copied out of the README itself, the first ```sh block after the paragraph that
# starts "**USB on the Linux server", so a change there is tested here; only "<the user the server runs as>" is filled in
# (this runner's user). Then: vhci-hcd is loaded and loads at boot, its attach and detach files
# belong to the group freerdp-usb and that group may write them, and the user is in the group.
# shellcheck disable=SC2016  # the checks are strings, eval'ed by check()
set -Eeuo pipefail
README=${1:-README.md}
VHCI=/sys/devices/platform/vhci_hcd.0
block=$(awk '/^\*\*USB on the Linux server/ {found = 1} found && /^```sh$/ {inside = 1; next}
             inside && /^```$/ {exit} inside {print}' "$README")
[ -n "$block" ] || { echo "FAIL no \`\`\`sh block after \"USB on the Linux server\" in $README"; exit 1; }
user=$(id -un)
echo "== the block, as $README has it (the server's user: $user)"
echo "$block"
echo "== running it"
bash -Eeuo pipefail -c "${block//<the user the server runs as>/$user}"
sudo udevadm settle

fail=0
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1: $3"; fail=1; fi; }
check "vhci-hcd is loaded" '[ -d "$VHCI" ]' "no $VHCI"
check "vhci-hcd loads at boot" 'grep -q -x vhci-hcd /etc/modules-load.d/vhci-hcd.conf' \
    "$(cat /etc/modules-load.d/vhci-hcd.conf 2> /dev/null)"
for f in attach detach; do
    check "$f belongs to freerdp-usb and the group may write it" \
        '[ "$(stat -c %G "$VHCI/$f")" = freerdp-usb ] && [ "$(( 0$(stat -c %a "$VHCI/$f") & 020 ))" -ne 0 ]' \
        "$(stat -c '%A %U:%G' "$VHCI/$f")"
done
check "$user is in freerdp-usb" 'id -nG "$user" | tr " " "\n" | grep -q -x freerdp-usb' "$(id -nG "$user")"
check "the rule is the README's" 'grep -q "KERNEL==\"vhci_hcd.0\"" /etc/udev/rules.d/70-freerdp-usb-host.rules' \
    "$(cat /etc/udev/rules.d/70-freerdp-usb-host.rules 2> /dev/null)"
exit $fail
