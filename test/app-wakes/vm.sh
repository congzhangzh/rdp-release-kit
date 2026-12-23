#!/bin/bash
# vm.sh <out dir> <seconds> <client package dir> <name>=<host package dir> [...] -- <app>:<how>:<rounds>:<stuck after s>:<limit s> ...     CLIENT_NEXT=<client package dir>: a second app, client-next
# One run of the virtual machine: the server, the app and the USB disk inside, nothing of this computer's USB touched. Needs podman or docker; KVM when there is one.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); OUT=$(realpath -m "$1"); LIMIT=$2; CLIENT=$(realpath "$3"); shift 3
E=${ENGINE:-$(command -v podman || command -v docker)}; IMG=${IMG:-localhost/app-wakes-vm:v1}; MB=${VM_MB:-900}; W=$(mktemp -d "${TMPDIR:-$HOME/tmp}/app-wakes.XXXXXX"); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/in" "$OUT"; cp -rL "$CLIENT" "$W/in/client"; [ -z "${CLIENT_NEXT:-}" ] || cp -rL "$CLIENT_NEXT" "$W/in/client-next"
while [ "$1" != -- ]; do mkdir -p "$W/in/${1%%=*}"; cp -rL "${1#*=}/bin" "${1#*=}/MANIFEST" "$W/in/${1%%=*}/"; shift; done; shift
cp "$HERE/wakes.py" "$W/in/"; echo "$*" > "$W/in/args"
tar -C "$W/in" -cf "$W/in.tar" .; truncate -s %1M "$W/in.tar"; rm -rf "$W/in"; truncate -s 300M "$W/out.img"; truncate -s 256M "$W/stick.img"
"$E" image inspect "$IMG" > /dev/null 2>&1 || "$E" build -q -t "$IMG" -f "$HERE/Containerfile" "$HERE"
D=${DISK:-$W/disk}; mkdir -p "$D"
if [ ! -s "$D/root.ext4" ]; then
  c=$("$E" create "$IMG" true); "$E" export "$c" > "$D/root.tar"; "$E" rm "$c" > /dev/null
  "$E" run --rm --network=none -v "$D":/d "$IMG" sh -c 'cp /vmlinuz.vm /initrd.vm /d/ && truncate -s 4G /d/root.tmp && mke2fs -q -t ext4 -d /d/root.tar /d/root.tmp && mv /d/root.tmp /d/root.ext4 && rm /d/root.tar && chmod 666 /d/root.ext4'
fi
KVM=(-accel "tcg,thread=multi" -cpu max); DEV=(); [ -w /dev/kvm ] && { KVM=(-accel kvm -cpu host); DEV=(--device /dev/kvm); }
"$E" run --rm --network=none --memory="$((MB + 300))m" --cpus="${VM_CPUS:-2}" "${DEV[@]}" -v "$D":/v:ro -v "$W":/w "$IMG" timeout "$LIMIT" qemu-system-x86_64 "${KVM[@]}" -smp 2 -m "$MB" -nographic -no-reboot -nic none \
  -kernel /v/vmlinuz.vm -initrd /v/initrd.vm -append "console=ttyS0 quiet root=/dev/vda rw init=/labinit panic=-1" -device usb-ehci,id=e -drive if=none,id=stick,file=/w/stick.img,format=raw,cache=writethrough -device usb-storage,bus=e.0,drive=stick \
  -drive file=/v/root.ext4,format=raw,if=virtio,snapshot=on -drive file=/w/in.tar,format=raw,if=virtio,readonly=on -drive file=/w/out.img,format=raw,if=virtio < /dev/null > "$OUT/serial.txt" 2>&1 || echo "qemu ended with $?"
tar -C "$OUT" -xf "$W/out.img" 2> /dev/null || echo "no results on the disk"; cat "$OUT/console.txt" 2> /dev/null || tail -30 "$OUT/serial.txt"
grep -q '^wakes.py ended with 0$' "$OUT/console.txt" 2> /dev/null
