#!/usr/bin/env python3
"""A virtual USB device for the USB redirection tests (CI only, never shipped).

A USB/IP server (the protocol of Linux's drivers/usb/usbip, version 1.1.1) bound to 127.0.0.1
that offers one device, busid 1-1: VID:PID 1d6b:0104 (the Linux Foundation's "Multifunction
Composite Gadget" id), high speed, one configuration with one HID interface on a vendor-defined
usage page (0xFF00: no keys, no pointer, nothing Windows takes as input) and one interrupt IN
endpoint that sends an 8-byte report ("KIT" and a counter) every 100 ms. Windows' in-box HID
driver binds to it, so data moves through the redirection: probe v10's vendor-specific interface
(class 0xff) was seen by Windows with no driver (Status Error) and no URB ever reached it. Linux's
usbhid binds to it on the runner; FreeRDP's urbdrc detaches that, as it would on a user's desktop.
Every control URB is logged, and the interrupt reports by count: once the client redirects the
device, those come from Windows, through urbdrc, libusb and usbfs.

    usbip-device.py serve <log>        serve on 127.0.0.1:3240 until killed
    usbip-device.py attach             import 1-1 and give the socket to vhci-hcd (root)
    usbip-device.py detach <port>      unplug it from that vhci-hcd port (root); attach plugs it
                                       in again (the README's udev rule takes effect on a replug)
    usbip-device.py selftest           the protocol against a client in this process (no kernel)

attach does what usbip(8) attach does, without the tool: OP_REQ_IMPORT on a socket, then
"<port> <sockfd> <devid> <speed>" written to vhci-hcd's sysfs attach file, which takes the
socket over (the kernel keeps its own reference after this process exits).
"""

import os
import socket
import socketserver
import struct
import sys
import threading
import time

HOST, PORT = "127.0.0.1", 3240
BUSID = b"1-1"
BUSNUM, DEVNUM = 1, 2
SPEED_HIGH = 3  # enum usb_device_speed
VID, PID, BCD_DEVICE = 0x1D6B, 0x0104, 0x0100
VERSION = 0x0111
OP_REQ_DEVLIST, OP_REP_DEVLIST = 0x8005, 0x0005
OP_REQ_IMPORT, OP_REP_IMPORT = 0x8003, 0x0003
CMD_SUBMIT, CMD_UNLINK, RET_SUBMIT, RET_UNLINK = 1, 2, 3, 4
EPIPE = -32  # a stall
ECONNRESET = -104  # an unlinked URB
DIR_OUT, DIR_IN = 0, 1
EP_IN = 1  # the interrupt IN endpoint, 0x81
REPORT_SIZE = 8
REPORT_PERIOD = 0.1  # seconds between two interrupt reports

DEVICE = struct.pack("<BBHBBBBHHHBBBB", 18, 1, 0x0200, 0, 0, 0, 64, VID, PID, BCD_DEVICE, 1, 2, 3, 1)
# a vendor-defined HID collection: 8 input bytes of usage 0xFF00:1, nothing else
REPORT = bytes([0x06, 0x00, 0xFF, 0x09, 0x01, 0xA1, 0x01, 0x15, 0x00, 0x26, 0xFF, 0x00,
                0x75, 0x08, 0x95, REPORT_SIZE, 0x09, 0x01, 0x81, 0x02, 0xC0])
HID = struct.pack("<BBHBBBH", 9, 0x21, 0x0111, 0, 1, 0x22, len(REPORT))
# bInterval 7 at high speed: 2^(7-1) microframes, 8 ms between polls
ENDPOINT = struct.pack("<BBBBHB", 7, 5, 0x80 | EP_IN, 3, REPORT_SIZE, 7)
INTERFACE = struct.pack("<BBBBBBBBB", 9, 4, 0, 0, 1, 3, 0, 0, 0) + HID + ENDPOINT
# KIT_USB_VENDOR=1: the same device with a vendor-specific interface (class 0xff, no HID), for the
# browser test (test/usb-web): WebUSB keeps HID interfaces from pages, and Linux binds no driver
# to it, so only the redirection reads it. Its control answers and reports are the same
VENDOR = os.environ.get("KIT_USB_VENDOR") == "1"
if VENDOR:
    INTERFACE = struct.pack("<BBBBBBBBB", 9, 4, 0, 0, 1, 0xFF, 0, 0, 0) + ENDPOINT
CONFIG = struct.pack("<BBHBBBBB", 9, 2, 9 + len(INTERFACE), 1, 1, 0, 0x80, 50) + INTERFACE
QUALIFIER = struct.pack("<BBHBBBBBB", 10, 6, 0x0200, 0, 0, 0, 64, 1, 0)
STRINGS = {1: "rdp-release-kit", 2: "Kit Test Device", 3: "KIT-USB-1"}


def string_descriptor(index):
    if index == 0:
        return struct.pack("<BBH", 4, 3, 0x0409)
    if index not in STRINGS:
        return None
    text = STRINGS[index].encode("utf-16-le")
    return struct.pack("<BB", 2 + len(text), 3) + text


def usb_device_struct():
    """struct usbip_usb_device: what DEVLIST and IMPORT describe the device with (312 bytes)."""
    path = b"/sys/devices/kit/usbip-device/1-1".ljust(256, b"\0")
    return path + BUSID.ljust(32, b"\0") + struct.pack(
        ">IIIHHHBBBBBB", BUSNUM, DEVNUM, SPEED_HIGH, VID, PID, BCD_DEVICE, 0, 0, 0, 1, 1, 1)


def recv_exact(sock, n):
    data = b""
    while len(data) < n:
        chunk = sock.recv(n - len(data))
        if not chunk:
            raise EOFError
        data += chunk
    return data


class Device:
    """The control endpoint's answers: standard requests only; everything else stalls."""

    def __init__(self, log):
        self.log = log
        self.configuration = 0
        self.reports = 0

    def report(self):
        self.reports += 1
        return b"KIT" + struct.pack("<I", self.reports) + b"\0"

    def control(self, setup, out_data):
        rtype, request, value, index, length = struct.unpack("<BBHHH", setup)
        dtype, dindex = value >> 8, value & 0xFF
        reply, status = b"", 0
        if rtype == 0x80 and request == 6:  # GET_DESCRIPTOR
            reply = {1: DEVICE, 2: CONFIG, 6: QUALIFIER}.get(dtype)
            if dtype == 3:
                reply = string_descriptor(dindex)
            if reply is None:
                reply, status = b"", EPIPE
        elif rtype == 0x81 and request == 6 and not VENDOR:  # the interface's: HID's own
            reply = {0x21: HID, 0x22: REPORT}.get(dtype)
            if reply is None:
                reply, status = b"", EPIPE
        elif rtype == 0x21 and request in (0x09, 0x0A, 0x0B):  # SET_REPORT, SET_IDLE, SET_PROTOCOL
            pass
        elif rtype == 0xA1 and request == 0x01:  # GET_REPORT
            reply = self.report()
        elif rtype == 0xA1 and request in (0x02, 0x03):  # GET_IDLE, GET_PROTOCOL
            reply = b"\0" if request == 0x02 else b"\1"
        elif rtype == 0x00 and request == 9:  # SET_CONFIGURATION
            self.configuration = value
        elif rtype == 0x80 and request == 8:  # GET_CONFIGURATION
            reply = bytes([self.configuration])
        elif rtype in (0x80, 0x81, 0x82) and request == 0:  # GET_STATUS
            reply = b"\0\0"
        elif rtype == 0x81 and request == 10:  # GET_INTERFACE
            reply = b"\0"
        elif rtype in (0x00, 0x01, 0x02) and request in (1, 3, 11):  # features, SET_INTERFACE
            pass
        else:
            status = EPIPE
        reply = reply[:length]
        self.log(f"control rtype=0x{rtype:02x} req={request} value=0x{value:04x} index=0x{index:04x} "
                 f"len={length} out={len(out_data)} -> status={status} in={len(reply)}")
        return status, reply


class Handler(socketserver.BaseRequestHandler):
    def handle(self):
        log = self.server.log
        sock = self.request
        try:
            version, code, _ = struct.unpack(">HHI", recv_exact(sock, 8))
            if code == OP_REQ_DEVLIST:
                log("OP_REQ_DEVLIST")
                sock.sendall(struct.pack(">HHII", VERSION, OP_REP_DEVLIST, 0, 1) + usb_device_struct()
                             + struct.pack(">BBBB", 3, 0, 0, 0))
                return
            if code != OP_REQ_IMPORT:
                log(f"unknown op 0x{code:04x} (version 0x{version:04x})")
                return
            busid = recv_exact(sock, 32).rstrip(b"\0")
            if busid != BUSID:
                log(f"OP_REQ_IMPORT {busid!r}: no such device")
                sock.sendall(struct.pack(">HHI", VERSION, OP_REP_IMPORT, 1))
                return
            log("OP_REQ_IMPORT 1-1: imported")
            sock.sendall(struct.pack(">HHI", VERSION, OP_REP_IMPORT, 0) + usb_device_struct())
            device = Device(log)
            lock = threading.Lock()
            pending = []  # interrupt IN URBs waiting for a report: (seqnum, length)
            done = threading.Event()

            def send(data):
                with lock:
                    sock.sendall(data)

            def ret_submit(seqnum, status, reply, actual=None):
                send(struct.pack(">IIIIIiiiii", RET_SUBMIT, seqnum, 0, 0, 0, status,
                                 len(reply) if actual is None else actual, 0, 0, 0) + b"\0" * 8 + reply)

            def reporter():
                while not done.wait(REPORT_PERIOD):
                    with lock:
                        urb = pending.pop(0) if pending else None
                    if urb is None:
                        continue
                    data = device.report()[:max(urb[1], 0)]
                    try:
                        ret_submit(urb[0], 0, data)
                    except OSError:
                        return
                    if device.reports <= 5 or device.reports % 100 == 0:
                        log(f"interrupt in #{device.reports}: {len(data)} bytes")

            threading.Thread(target=reporter, daemon=True).start()
            while True:
                command, seqnum, devid, direction, ep = struct.unpack(">IIIII", recv_exact(sock, 20))
                if command == CMD_SUBMIT:
                    _, length, _, _, _ = struct.unpack(">IiiiI", recv_exact(sock, 20))
                    setup = recv_exact(sock, 8)
                    out_data = recv_exact(sock, length) if direction == DIR_OUT and length > 0 else b""
                    if ep == EP_IN and direction == DIR_IN:
                        with lock:
                            pending.append((seqnum, length))
                        continue
                    if ep == 0:
                        status, reply = device.control(setup, out_data)
                    else:
                        log(f"ep {ep} dir {direction}: no such endpoint, stall")
                        status, reply = EPIPE, b""
                    if direction == DIR_IN:
                        ret_submit(seqnum, status, reply[:max(length, 0)])
                    else:
                        ret_submit(seqnum, status, b"", len(out_data) if status == 0 else 0)
                elif command == CMD_UNLINK:
                    (victim,) = struct.unpack(">I", recv_exact(sock, 4))
                    recv_exact(sock, 24)
                    with lock:
                        waiting = [urb for urb in pending if urb[0] == victim]
                        for urb in waiting:
                            pending.remove(urb)
                    # a waiting interrupt URB is unlinked (-ECONNRESET, no RET_SUBMIT for it); any
                    # other was answered already (status 0)
                    log(f"CMD_UNLINK seqnum {victim}: {'unlinked' if waiting else 'already completed'}")
                    send(struct.pack(">IIIIIi", RET_UNLINK, seqnum, 0, 0, 0,
                                     ECONNRESET if waiting else 0) + b"\0" * 24)
                else:
                    log(f"unknown command {command}, closing")
                    return
        except EOFError:
            log("connection closed")
        finally:
            if "done" in locals():
                done.set()


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True

    def __init__(self, address, log):
        super().__init__(address, Handler)
        self.log = log


def make_log(path):
    lock = threading.Lock()
    out = open(path, "a", encoding="utf-8") if path else sys.stdout

    def log(line):
        with lock:
            out.write(f"{time.strftime('%H:%M:%S')} {line}\n")
            out.flush()
    return log


def import_socket(port=PORT):
    sock = socket.create_connection((HOST, port))
    sock.sendall(struct.pack(">HHI", VERSION, OP_REQ_IMPORT, 0) + BUSID.ljust(32, b"\0"))
    _, code, status = struct.unpack(">HHI", recv_exact(sock, 8))
    if code != OP_REP_IMPORT or status != 0:
        raise RuntimeError(f"import refused: code 0x{code:04x} status {status}")
    recv_exact(sock, 312)
    return sock


def attach():
    vhci = "/sys/devices/platform/vhci_hcd.0"
    sock = import_socket()
    port = None
    with open(f"{vhci}/status", encoding="utf-8") as status:
        for line in status:
            fields = line.split()
            # "hs  0000 004 000 00000000 000000 0-0": a high-speed port, state 4 (VDEV_ST_NULL: free)
            if len(fields) >= 3 and fields[0] == "hs" and fields[2] == "004":
                port = int(fields[1])
                break
    if port is None:
        raise RuntimeError("vhci-hcd has no free high-speed port")
    with open(f"{vhci}/attach", "w", encoding="utf-8") as f:
        f.write(f"{port} {sock.fileno()} {(BUSNUM << 16) | DEVNUM} {SPEED_HIGH}")
    print(f"attached 1d6b:0104 on vhci-hcd port {port}")


def detach(port):
    with open("/sys/devices/platform/vhci_hcd.0/detach", "w", encoding="utf-8") as f:
        f.write(str(int(port)))
    print(f"detached vhci-hcd port {port}")


def selftest():
    lines = []
    server = Server((HOST, 0), lines.append)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    port = server.server_address[1]
    with socket.create_connection((HOST, port)) as s:
        s.sendall(struct.pack(">HHI", VERSION, OP_REQ_DEVLIST, 0))
        _, code, status, n = struct.unpack(">HHII", recv_exact(s, 12))
        dev = recv_exact(s, 312)
        assert (code, status, n) == (OP_REP_DEVLIST, 0, 1), (code, status, n)
        assert dev[256:259] == BUSID and struct.unpack(">HH", dev[300:304]) == (VID, PID)
        assert recv_exact(s, 4)[0] == 3
    sock = import_socket(port)
    seq = [0]

    def submit(direction, setup, length, out=b"", ep=0):
        seq[0] += 1
        sock.sendall(struct.pack(">IIIIIIiiiI", CMD_SUBMIT, seq[0], (BUSNUM << 16) | DEVNUM, direction, ep,
                                 0, length, 0, 0, 0) + setup + out)
        hdr = struct.unpack(">IIIIIiiiii", recv_exact(sock, 40))
        recv_exact(sock, 8)
        assert hdr[0] == RET_SUBMIT and hdr[1] == seq[0], hdr
        status, actual = hdr[5], hdr[6]
        data = recv_exact(sock, actual) if direction == DIR_IN else b""
        return status, data

    assert submit(DIR_IN, struct.pack("<BBHHH", 0x80, 6, 0x0100, 0, 64), 64) == (0, DEVICE)
    assert submit(DIR_IN, struct.pack("<BBHHH", 0x80, 6, 0x0200, 0, 9), 9) == (0, CONFIG[:9])
    assert submit(DIR_IN, struct.pack("<BBHHH", 0x80, 6, 0x0200, 0, 255), 255) == (0, CONFIG)
    assert submit(DIR_IN, struct.pack("<BBHHH", 0x80, 6, 0x0302, 0x0409, 255), 255)[1][2:].decode("utf-16-le") \
        == "Kit Test Device"
    assert submit(DIR_IN, struct.pack("<BBHHH", 0x80, 6, 0x03EE, 0, 18), 18) == (EPIPE, b"")
    assert submit(DIR_OUT, struct.pack("<BBHHH", 0x00, 9, 1, 0, 0), 0) == (0, b"")
    assert submit(DIR_IN, struct.pack("<BBHHH", 0x80, 8, 0, 0, 1), 1) == (0, b"\x01")
    assert submit(DIR_IN, struct.pack("<BBHHH", 0xC0, 0x42, 0, 0, 4), 4) == (EPIPE, b"")
    if VENDOR:  # class 0xff, no HID descriptor: the interface's GET_DESCRIPTOR stalls
        assert CONFIG[14] == 0xFF and len(CONFIG) == struct.unpack("<H", CONFIG[2:4])[0] == 25
        assert submit(DIR_IN, struct.pack("<BBHHH", 0x81, 6, 0x2200, 0, 255), 255) == (EPIPE, b"")
    else:
        assert CONFIG[14] == 3 and len(CONFIG) == struct.unpack("<H", CONFIG[2:4])[0] == 34
        assert submit(DIR_IN, struct.pack("<BBHHH", 0x81, 6, 0x2200, 0, 255), 255) == (0, REPORT)
        assert submit(DIR_IN, struct.pack("<BBHHH", 0x81, 6, 0x2100, 0, 9), 9) == (0, HID)
    assert submit(DIR_OUT, struct.pack("<BBHHH", 0x21, 0x0A, 0, 0, 0), 0) == (0, b"")
    status, data = submit(DIR_IN, b"\0" * 8, REPORT_SIZE, ep=EP_IN)  # answered by the next report
    assert status == 0 and data[:3] == b"KIT" and len(data) == REPORT_SIZE, (status, data)
    # an interrupt URB that waits, then unlinked: -ECONNRESET, and no RET_SUBMIT for it
    seq[0] += 1
    sock.sendall(struct.pack(">IIIIIIiiiI", CMD_SUBMIT, seq[0], (BUSNUM << 16) | DEVNUM, DIR_IN, EP_IN,
                             0, REPORT_SIZE, 0, 0, 0) + b"\0" * 8)
    sock.sendall(struct.pack(">IIIIII", CMD_UNLINK, 99, 0, 0, 0, seq[0]) + b"\0" * 24)
    hdr = struct.unpack(">IIIIIi", recv_exact(sock, 24))
    recv_exact(sock, 24)
    if hdr[0] == RET_SUBMIT:  # the report came first (a 100 ms race): then the unlink finds nothing
        recv_exact(sock, 16 + REPORT_SIZE)
        hdr = struct.unpack(">IIIIIi", recv_exact(sock, 24))
        recv_exact(sock, 24)
        assert hdr[0] == RET_UNLINK and hdr[1] == 99 and hdr[5] == 0, hdr
    else:
        assert hdr[0] == RET_UNLINK and hdr[1] == 99 and hdr[5] == ECONNRESET, hdr
    sock.close()
    server.shutdown()
    print(f"selftest: PASS ({len(lines)} log lines)")


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "serve":
        Server((HOST, PORT), make_log(sys.argv[2] if len(sys.argv) > 2 else None)).serve_forever()
    elif cmd == "attach":
        attach()
    elif cmd == "detach" and len(sys.argv) > 2:
        detach(sys.argv[2])
    elif cmd == "selftest":
        selftest()
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
