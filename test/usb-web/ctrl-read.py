#!/usr/bin/env python3
"""One control transfer on a USB device node, through usbfs (CI only, root):

    ctrl-read.py /dev/bus/usb/BBB/DDD

GET_DESCRIPTOR of string 2 (langid 0x0409) with wLength 77, a length nothing else asks for, so
usbip-device.py's log line for it ("value=0x0302 index=0x0409 len=77") shows that this one request
reached the device. Prints the string (the device's product name). usbdevfs_ctrltransfer on 64-bit
Linux: 8 bytes of setup and timeout, then the data pointer: 24 bytes, USBDEVFS_CONTROL 0xC0185500.
"""
import ctypes
import fcntl
import os
import sys


class CtrlTransfer(ctypes.Structure):
    _fields_ = [("bRequestType", ctypes.c_uint8), ("bRequest", ctypes.c_uint8),
                ("wValue", ctypes.c_uint16), ("wIndex", ctypes.c_uint16),
                ("wLength", ctypes.c_uint16), ("timeout", ctypes.c_uint32),
                ("data", ctypes.c_void_p)]


USBDEVFS_CONTROL = 0xC0185500
LENGTH = 77


def main():
    assert ctypes.sizeof(CtrlTransfer) == 24, "64-bit Linux only"
    buf = ctypes.create_string_buffer(LENGTH)
    req = CtrlTransfer(0x80, 6, 0x0302, 0x0409, LENGTH, 10000, ctypes.cast(buf, ctypes.c_void_p))
    fd = os.open(sys.argv[1], os.O_RDWR)
    try:
        got = fcntl.ioctl(fd, USBDEVFS_CONTROL, req)
    finally:
        os.close(fd)
    print(buf.raw[2:got].decode("utf-16-le", errors="replace"))


if __name__ == "__main__":
    main()
