#!/bin/bash
# A virtual USB device on this machine, for USB redirection tests (CI only, as root): a USB
# mass-storage gadget (Linux's configfs gadget framework, libcomposite + usb_f_mass_storage)
# bound to dummy_hcd's virtual controller, so the kernel's own host side enumerates it on the
# dummy bus exactly as a plugged-in stick: lsusb lists it, usb-storage binds to it, libusb (and
# so FreeRDP's urbdrc) can open it. Nothing real is touched: the backing store is a file.
#
#   gadget.sh up <dir>     the device (VID:PID below, serial KIT-USB-1); <dir> keeps its disk image
#   gadget.sh down         unbinds and removes it
#
# VID:PID 1d6b:0104 is the Linux Foundation's "Multifunction Composite Gadget", the id Linux's
# own gadget documentation uses for configfs gadgets.
set -Eeuo pipefail
VID=0x1d6b
PID=0x0104
G=/sys/kernel/config/usb_gadget/kitusb

up() {
    local dir=$1 udc
    mkdir -p "$dir"
    modprobe dummy_hcd
    modprobe libcomposite
    modprobe usb_f_mass_storage
    mountpoint -q /sys/kernel/config || mount -t configfs none /sys/kernel/config
    # a 16 MiB disk of zeros: enough for Windows to see a disk; nothing to read on it
    truncate -s 16M "$dir/disk.img"
    mkdir -p "$G"
    echo "$VID" > "$G/idVendor"
    echo "$PID" > "$G/idProduct"
    echo 0x0200 > "$G/bcdUSB"
    mkdir -p "$G/strings/0x409"
    echo "KIT-USB-1" > "$G/strings/0x409/serialnumber"
    echo "rdp-release-kit" > "$G/strings/0x409/manufacturer"
    echo "Kit Test Stick" > "$G/strings/0x409/product"
    mkdir -p "$G/configs/c.1/strings/0x409"
    echo "mass storage" > "$G/configs/c.1/strings/0x409/configuration"
    echo 120 > "$G/configs/c.1/MaxPower"
    mkdir -p "$G/functions/mass_storage.0"
    echo 1 > "$G/functions/mass_storage.0/stall"
    echo 0 > "$G/functions/mass_storage.0/lun.0/cdrom"
    echo 0 > "$G/functions/mass_storage.0/lun.0/ro"
    echo 1 > "$G/functions/mass_storage.0/lun.0/removable"
    echo "$dir/disk.img" > "$G/functions/mass_storage.0/lun.0/file"
    ln -sf "$G/functions/mass_storage.0" "$G/configs/c.1/"
    # dummy_hcd's device side: dummy_udc.0
    udc=$(ls /sys/class/udc | head -1)
    [ -n "$udc" ] || { echo "gadget: no UDC (dummy_hcd loaded?)" >&2; exit 1; }
    echo "$udc" > "$G/UDC"
    echo "gadget: $VID:$PID on $udc"
}

down() {
    [ -d "$G" ] || return 0
    echo "" > "$G/UDC" 2> /dev/null || true
    rm -f "$G/configs/c.1/mass_storage.0"
    rmdir "$G/configs/c.1/strings/0x409" "$G/configs/c.1" "$G/functions/mass_storage.0" \
        "$G/strings/0x409" "$G" 2> /dev/null || true
}

case ${1:-} in
    up) up "${2:?gadget.sh up <dir>}" ;;
    down) down ;;
    *) echo "usage: gadget.sh up <dir> | down" >&2; exit 2 ;;
esac
