#!/usr/bin/env python3
"""Plug a USB gadget into this machine's own USB through USB/IP, for kernels without dummy_hcd.

    sudo python3 -I vudc-loop.py attach     the gadget on usbip-vudc.0 (g_mass_storage bound to it) plugged into
                                            a free high-speed port of vhci-hcd; prints the port
    sudo python3 -I vudc-loop.py detach <port>

The demo groups' "laptop USB stick" is the kernel's g_mass_storage on a USB device controller. On a developer's
kernel that controller is dummy_hcd (a controller and a host port in one). GitHub's ubuntu-24.04 runner runs
Ubuntu's Azure kernel, which has no dummy_hcd ("# CONFIG_USB_DUMMY_HCD is not set" in 7.0.0-1020-azure) but has
usbip-vudc (CONFIG_USBIP_VUDC=m): a device controller whose far side is a USB/IP socket. vhci-hcd is the host side
of USB/IP. Joining the two by a TCP connection on 127.0.0.1 is what usbip(8) does across two machines, here
within one: the stick appears on this machine's USB as any other (lsusb, libusb, usb-storage).

The two ends of one TCP connection go to the kernel by file descriptor: one to vudc's usbip_sockfd, the other in
"<port> <sockfd> <devid> <speed>" to vhci-hcd's attach (the format test/usb-host/usbip-device.py writes). The
kernel keeps its own reference to each socket: this process may exit.
"""
import socket
import sys

VUDC = "/sys/devices/platform/usbip-vudc.0"
VHCI = "/sys/devices/platform/vhci_hcd.0"
SPEED_HIGH = 3  # enum usb_device_speed: vudc's gadget runs at high speed
DEVID = (1 << 16) | 1  # busnum 1, devnum 1: vudc serves one device and does not look at it


def free_hs_port():
    with open(f"{VHCI}/status", encoding="utf-8") as status:
        for line in status:
            fields = line.split()
            # "hs  0000 004 000 00000000 000000 0-0": a high-speed port, state 4 (VDEV_ST_NULL: free)
            if len(fields) >= 3 and fields[0] == "hs" and fields[2] == "004":
                return int(fields[1])
    raise RuntimeError("vhci-hcd has no free high-speed port")


def attach():
    with open(f"{VUDC}/usbip_status", encoding="utf-8") as f:
        print(f"usbip-vudc.0 usbip_status: {f.read().strip()} (1: available, a gadget bound)")
    server = socket.create_server(("127.0.0.1", 0))
    device_side = socket.create_connection(server.getsockname())
    host_side, _ = server.accept()
    server.close()
    with open(f"{VUDC}/usbip_sockfd", "w", encoding="utf-8") as f:
        f.write(str(host_side.fileno()))
    port = free_hs_port()
    with open(f"{VHCI}/attach", "w", encoding="utf-8") as f:
        f.write(f"{port} {device_side.fileno()} {DEVID} {SPEED_HIGH}")
    print(port)


def detach(port):
    with open(f"{VHCI}/detach", "w", encoding="utf-8") as f:
        f.write(str(int(port)))
    try:
        with open(f"{VUDC}/usbip_sockfd", "w", encoding="utf-8") as f:
            f.write("-1")
    except OSError as e:  # vudc already saw the connection go
        print(f"usbip_sockfd -1: {e}", file=sys.stderr)


if __name__ == "__main__":
    if sys.argv[1:2] == ["attach"]:
        attach()
    elif sys.argv[1:2] == ["detach"] and len(sys.argv) == 3:
        detach(sys.argv[2])
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
