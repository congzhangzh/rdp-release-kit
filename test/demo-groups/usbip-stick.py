#!/usr/bin/env python3
"""The demo groups' "laptop USB stick": a USB mass-storage device in userspace, on this machine's own USB
through USB/IP (CI only, never shipped).

    sudo python3 -I usbip-stick.py run <image> <log> <port file>   plug it into a free high-speed port of
                                     vhci-hcd and serve it until killed; the port goes to <port file>
    sudo python3 -I usbip-stick.py detach <port>                   unplug it
    python3 -I usbip-stick.py selftest <image>                     the device against a host in this process

Why not the kernel's gadget: GitHub's runner kernel (Azure) has no dummy_hcd, and g_mass_storage on
usbip-vudc stopped answering once the client redirected it (kit run 48981937261: the redirect's SET_INTERFACE
went unanswered, then every request timed out, "usb 1-2: can't set config #1, error -110"), while the kit's
userspace USB/IP device (test/usb-host/usbip-device.py, HID) passes the same redirect. This is that device's
pattern with mass storage: VID:PID 0525:a4a5 (the client's /usb:id and the server's allow list), one
interface of class 8 (mass storage), subclass 6 (SCSI), protocol 0x50 (bulk-only transport), bulk IN 0x81 and
bulk OUT 0x02, and the SCSI commands Linux's usb-storage and sd send, on <image> (a FAT file system). Every
control request and every SCSI command is logged.

vhci-hcd takes the socket of a connected TCP pair on 127.0.0.1 ("<port> <sockfd> <devid> <speed>" written
to its attach file, as usbip(8) attach does); this process serves the other end.
"""
import os
import socket
import struct
import sys
import threading
import time

VHCI = "/sys/devices/platform/vhci_hcd.0"
SPEED_HIGH = 3
DEVID = (1 << 16) | 3
VID, PID, BCD_DEVICE = 0x0525, 0xA4A5, 0x0100
CMD_SUBMIT, CMD_UNLINK, RET_SUBMIT, RET_UNLINK = 1, 2, 3, 4
EPIPE, ECONNRESET = -32, -104
DIR_OUT, DIR_IN = 0, 1
EP_IN, EP_OUT = 1, 2
BLOCK = 512

DEVICE = struct.pack("<BBHBBBBHHHBBBB", 18, 1, 0x0200, 0, 0, 0, 64, VID, PID, BCD_DEVICE, 1, 2, 3, 1)
INTERFACE = (struct.pack("<BBBBBBBBB", 9, 4, 0, 0, 2, 8, 6, 0x50, 0)
             + struct.pack("<BBBBHB", 7, 5, 0x80 | EP_IN, 2, 512, 0)
             + struct.pack("<BBBBHB", 7, 5, EP_OUT, 2, 512, 0))
CONFIG = struct.pack("<BBHBBBBB", 9, 2, 9 + len(INTERFACE), 1, 1, 0, 0x80, 50) + INTERFACE
QUALIFIER = struct.pack("<BBHBBBBBB", 10, 6, 0x0200, 0, 0, 0, 64, 1, 0)
STRINGS = {1: "rdp-release-kit", 2: "Kit USB Stick", 3: "KITSTICK0001"}

CBW_SIG, CSW_SIG = 0x43425355, 0x53425355
# sense keys / additional sense codes
NO_SENSE, ILLEGAL_REQUEST = (0, 0, 0), (5, 0x20, 0)  # (key, ASC, ASCQ); 0x20: invalid command
LBA_OUT_OF_RANGE = (5, 0x21, 0)


def string_descriptor(index):
    if index == 0:
        return struct.pack("<BBH", 4, 3, 0x0409)
    if index not in STRINGS:
        return None
    text = STRINGS[index].encode("utf-16-le")
    return struct.pack("<BB", 2 + len(text), 3) + text


class Stick:
    """The device's state: control answers, and bulk-only transport over a SCSI disk on <image>."""

    def __init__(self, image, log):
        self.fd = os.open(image, os.O_RDWR)
        self.blocks = os.fstat(self.fd).st_size // BLOCK
        self.log = log
        self.configuration = 0
        self.sense = NO_SENSE
        self.inbox = []        # what bulk IN sends next: data phases and CSWs, one message each
        self.write = None      # a WRITE(10) waiting for its data: [tag, lba, expected, received bytes]
        self.absorb = None     # OUT data of a failed command to swallow: [tag, expected, received, status]

    # ---- endpoint 0 -----------------------------------------------------------------------------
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
        elif rtype == 0x00 and request == 9:  # SET_CONFIGURATION
            self.configuration = value
        elif rtype == 0x80 and request == 8:  # GET_CONFIGURATION
            reply = bytes([self.configuration])
        elif rtype in (0x80, 0x81, 0x82) and request == 0:  # GET_STATUS
            reply = b"\0\0"
        elif rtype == 0x81 and request == 10:  # GET_INTERFACE
            reply = b"\0"
        elif rtype in (0x00, 0x01, 0x02) and request in (1, 3, 11):  # CLEAR/SET_FEATURE, SET_INTERFACE
            pass
        elif rtype == 0xA1 and request == 0xFE:  # GET_MAX_LUN: one LUN
            reply = b"\0"
        elif rtype == 0x21 and request == 0xFF:  # bulk-only mass storage reset
            self.inbox, self.write, self.absorb = [], None, None
        else:
            status = EPIPE
        reply = reply[:length]
        self.log(f"control rtype=0x{rtype:02x} req=0x{request:02x} value=0x{value:04x} index=0x{index:04x} "
                 f"len={length} -> status={status} in={len(reply)}")
        return status, reply

    # ---- bulk OUT: a CBW, or a WRITE's data -------------------------------------------------------
    def bulk_out(self, data):
        if self.write is not None:
            tag, lba, expected, got = self.write
            got += data
            if len(got) < expected:
                self.write[3] = got
                return
            os.pwrite(self.fd, got[:expected], lba * BLOCK)
            self.write = None
            self.csw(tag, 0, 0)
            return
        if self.absorb is not None:
            self.absorb[2] += len(data)
            if self.absorb[2] >= self.absorb[1]:
                tag, expected = self.absorb[:2]
                self.absorb = None
                self.csw(tag, expected, 1)
            return
        if len(data) != 31 or struct.unpack_from("<I", data)[0] != CBW_SIG:
            self.log(f"bulk out: {len(data)} bytes, not a CBW: ignored")
            return
        _, tag, length, flags, _lun, cblen = struct.unpack_from("<IIIBBB", data)
        cb = data[15:15 + cblen]
        self.scsi(tag, length, bool(flags & 0x80), cb)

    def csw(self, tag, residue, status):
        self.inbox.append(struct.pack("<IIIB", CSW_SIG, tag, residue, status))

    def fail(self, tag, length, data_in, sense):
        self.sense = sense
        if data_in or length == 0:
            if data_in and length:
                self.inbox.append(b"")  # an empty data phase: a short packet, then the CSW
            self.csw(tag, length, 1)
        else:
            self.absorb = [tag, length, 0, 1]

    def scsi(self, tag, length, data_in, cb):
        op = cb[0] if cb else -1
        name = {0x00: "TEST UNIT READY", 0x03: "REQUEST SENSE", 0x12: "INQUIRY", 0x1A: "MODE SENSE(6)",
                0x5A: "MODE SENSE(10)", 0x1B: "START STOP UNIT", 0x1E: "PREVENT ALLOW", 0x23: "READ FORMAT CAPACITIES",
                0x25: "READ CAPACITY(10)", 0x9E: "SERVICE ACTION IN(16)", 0x28: "READ(10)", 0x2A: "WRITE(10)",
                0x2F: "VERIFY(10)", 0x35: "SYNCHRONIZE CACHE"}.get(op, f"0x{op:02x}")
        reply = None
        if op in (0x00, 0x1B, 0x1E, 0x2F, 0x35):
            reply = b""
        elif op == 0x03:
            key, asc, ascq = self.sense
            reply = struct.pack(">BBBIBIBBBBBB", 0x70, 0, key, 0, 10, 0, asc, ascq, 0, 0, 0, 0)[:18]
            self.sense = NO_SENSE
        elif op == 0x12:
            if cb[1] & 1:  # a vital product data page: only the list of pages (none but itself)
                reply = bytes([0, 0, 0, 1, 0]) if cb[2] == 0 else None
            else:
                reply = (bytes([0, 0x80, 2, 2, 31, 0, 0, 0]) + b"KIT     " + b"USB Stick       " + b"1.0 ")
        elif op == 0x1A:
            reply = bytes([3, 0, 0, 0])
        elif op == 0x5A:
            reply = bytes([0, 6, 0, 0, 0, 0, 0, 0])
        elif op == 0x23:
            reply = struct.pack(">BBBBIBBH", 0, 0, 0, 8, self.blocks, 2, 0, BLOCK)
        elif op == 0x25:
            reply = struct.pack(">II", self.blocks - 1, BLOCK)
        elif op == 0x9E and (cb[1] & 0x1F) == 0x10:
            reply = struct.pack(">QI", self.blocks - 1, BLOCK) + b"\0" * 20
        elif op == 0x28:
            lba, count = struct.unpack_from(">I", cb, 2)[0], struct.unpack_from(">H", cb, 7)[0]
            if lba + count > self.blocks:
                self.log(f"scsi {name} lba={lba} blocks={count}: out of range")
                return self.fail(tag, length, data_in, LBA_OUT_OF_RANGE)
            reply = os.pread(self.fd, count * BLOCK, lba * BLOCK)
        elif op == 0x2A:
            lba, count = struct.unpack_from(">I", cb, 2)[0], struct.unpack_from(">H", cb, 7)[0]
            self.log(f"scsi {name} lba={lba} blocks={count}")
            if lba + count > self.blocks:
                return self.fail(tag, length, data_in, LBA_OUT_OF_RANGE)
            if count == 0:
                return self.csw(tag, 0, 0)
            self.write = [tag, lba, count * BLOCK, b""]
            return
        if reply is None:
            self.log(f"scsi {name} {cb.hex()}: not supported, CHECK CONDITION")
            return self.fail(tag, length, data_in, ILLEGAL_REQUEST)
        if op != 0x28:
            self.log(f"scsi {name}: {len(reply)} bytes")
        reply = reply[:length]
        if length:
            self.inbox.append(reply)
        self.csw(tag, length - len(reply), 0)


def serve(sock, stick, log):
    """USB/IP's device side on one socket: control and bulk OUT at once, bulk IN from the inbox."""
    pending = []  # bulk IN URBs waiting for a message: (seqnum, length)

    def ret_submit(seqnum, status, reply, actual=None):
        sock.sendall(struct.pack(">IIIIIiiiii", RET_SUBMIT, seqnum, 0, 0, 0, status,
                                 len(reply) if actual is None else actual, 0, 0, 0) + b"\0" * 8 + reply)

    def drain():
        while pending and stick.inbox:
            seqnum, length = pending.pop(0)
            message = stick.inbox.pop(0)
            if len(message) > length:  # the rest goes in the next IN URB
                stick.inbox.insert(0, message[length:])
                message = message[:length]
            ret_submit(seqnum, 0, message)

    reads = 0
    try:
        while True:
            head = recv_exact(sock, 20)
            command, seqnum, _devid, direction, ep = struct.unpack(">IIIII", head)
            if command == CMD_SUBMIT:
                _, length, _, _, _ = struct.unpack(">IiiiI", recv_exact(sock, 20))
                setup = recv_exact(sock, 8)
                out_data = recv_exact(sock, length) if direction == DIR_OUT and length > 0 else b""
                if ep == 0:
                    status, reply = stick.control(setup, out_data)
                    if direction == DIR_IN:
                        ret_submit(seqnum, status, reply[:max(length, 0)])
                    else:
                        ret_submit(seqnum, status, b"", len(out_data) if status == 0 else 0)
                elif ep == EP_OUT and direction == DIR_OUT:
                    stick.bulk_out(out_data)
                    ret_submit(seqnum, 0, b"", len(out_data))
                elif ep == EP_IN and direction == DIR_IN:
                    pending.append((seqnum, length))
                    reads += 1
                else:
                    log(f"ep {ep} dir {direction}: no such endpoint, stall")
                    ret_submit(seqnum, EPIPE, b"", 0)
                drain()
            elif command == CMD_UNLINK:
                (victim,) = struct.unpack(">I", recv_exact(sock, 4))
                recv_exact(sock, 24)
                waiting = [urb for urb in pending if urb[0] == victim]
                for urb in waiting:
                    pending.remove(urb)
                log(f"CMD_UNLINK seqnum {victim}: {'unlinked' if waiting else 'already completed'}")
                sock.sendall(struct.pack(">IIIIIi", RET_UNLINK, seqnum, 0, 0, 0,
                                         ECONNRESET if waiting else 0) + b"\0" * 24)
            else:
                log(f"unknown command {command}, closing")
                return
    except EOFError:
        log(f"connection closed ({reads} bulk IN URBs served)")


def recv_exact(sock, n):
    data = b""
    while len(data) < n:
        chunk = sock.recv(n - len(data))
        if not chunk:
            raise EOFError
        data += chunk
    return data


def make_log(path):
    lock = threading.Lock()
    out = open(path, "a", encoding="utf-8") if path else sys.stdout

    def log(line):
        with lock:
            now = time.time()
            out.write(f"{time.strftime('%H:%M:%S', time.gmtime(now))}.{int(now * 1000) % 1000:03d} {line}\n")
            out.flush()
    return log


def free_hs_port():
    with open(f"{VHCI}/status", encoding="utf-8") as status:
        for line in status:
            fields = line.split()
            # "hs  0000 004 000 00000000 000000 0-0": a high-speed port, state 4 (VDEV_ST_NULL: free)
            if len(fields) >= 3 and fields[0] == "hs" and fields[2] == "004":
                return int(fields[1])
    raise RuntimeError("vhci-hcd has no free high-speed port")


def run(image, log_path, port_file):
    log = make_log(log_path)
    stick = Stick(image, log)
    server = socket.create_server(("127.0.0.1", 0))
    host_side = socket.create_connection(server.getsockname())
    device_side, _ = server.accept()
    server.close()
    port = free_hs_port()
    with open(f"{VHCI}/attach", "w", encoding="utf-8") as f:
        f.write(f"{port} {host_side.fileno()} {DEVID} {SPEED_HIGH}")
    host_side.close()  # the kernel holds its own reference
    with open(port_file, "w", encoding="utf-8") as f:
        f.write(f"{port}\n")
    log(f"attached 0525:a4a5 ({stick.blocks} blocks of {BLOCK}) on vhci-hcd port {port}")
    serve(device_side, stick, log)


def detach(port):
    with open(f"{VHCI}/detach", "w", encoding="utf-8") as f:
        f.write(str(int(port)))
    print(f"detached vhci-hcd port {port}")


def selftest(image):
    """A host in this process: enumeration, then usb-storage's first commands, a read and a write-read."""
    lines = []
    stick = Stick(image, lines.append)
    a, b = socket.socketpair()
    threading.Thread(target=serve, args=(b, stick, lines.append), daemon=True).start()
    seq = [0]

    def submit(direction, ep, length, setup=b"\0" * 8, out=b""):
        seq[0] += 1
        a.sendall(struct.pack(">IIIII", CMD_SUBMIT, seq[0], DEVID, direction, ep)
                  + struct.pack(">IiiiI", 0, length, 0, 0, 0) + setup + out)
        hdr = struct.unpack(">IIIIIiiiii", recv_exact(a, 40))
        recv_exact(a, 8)
        data = recv_exact(a, hdr[6]) if direction == DIR_IN and hdr[6] > 0 else b""
        assert hdr[0] == RET_SUBMIT and hdr[1] == seq[0], hdr
        return hdr[5], data

    def ctrl(rtype, req, value, index, length):
        return submit(DIR_IN if rtype & 0x80 else DIR_OUT, 0, length if rtype & 0x80 else 0,
                      struct.pack("<BBHHH", rtype, req, value, index, length))

    def command(tag, cb, length, data_in=True, out=b""):
        cbw = struct.pack("<IIIBBB", CBW_SIG, tag, length, 0x80 if data_in else 0, 0, len(cb)) + cb.ljust(16, b"\0")
        assert submit(DIR_OUT, EP_OUT, 31, out=cbw)[0] == 0
        data = b""
        if length and data_in:
            data = submit(DIR_IN, EP_IN, length)[1]
        elif length:
            assert submit(DIR_OUT, EP_OUT, len(out), out=out)[0] == 0
        status, csw = submit(DIR_IN, EP_IN, 13)
        sig, ctag, residue, cstatus = struct.unpack("<IIIB", csw)
        assert (sig, ctag) == (CSW_SIG, tag), (hex(sig), ctag)
        return data, residue, cstatus

    assert ctrl(0x80, 6, 0x0100, 0, 18) == (0, DEVICE)
    assert ctrl(0x80, 6, 0x0200, 0, 255)[1] == CONFIG
    assert ctrl(0x00, 9, 1, 0, 0)[0] == 0
    assert ctrl(0x01, 11, 0, 0, 0)[0] == 0          # the redirect's SET_INTERFACE: answered at once
    assert ctrl(0xA1, 0xFE, 0, 0, 1) == (0, b"\0")
    inq, residue, st = command(1, bytes([0x12, 0, 0, 0, 36, 0]), 36)
    assert st == 0 and inq[8:16] == b"KIT     " and residue == 0, (inq, residue, st)
    assert command(2, bytes([0x00] * 6), 0)[2] == 0
    cap, _, st = command(3, bytes([0x25] + [0] * 9), 8)
    assert st == 0 and struct.unpack(">II", cap) == (stick.blocks - 1, BLOCK)
    _, residue, st = command(4, bytes([0x4D] + [0] * 9), 64)  # LOG SENSE: unsupported
    assert st == 1 and residue == 64
    sense, _, st = command(5, bytes([0x03, 0, 0, 0, 18, 0]), 18)
    assert st == 0 and sense[2] == 5 and sense[12] == 0x20, sense.hex()
    first = os.pread(stick.fd, BLOCK * 2, 0)
    data, _, st = command(6, bytes([0x28, 0, 0, 0, 0, 0, 0, 0, 2, 0]), BLOCK * 2)
    assert st == 0 and data == first
    last = stick.blocks - 1
    keep = os.pread(stick.fd, BLOCK, last * BLOCK)
    mark = (b"kit usbip-stick selftest " * 40)[:BLOCK]
    _, _, st = command(7, bytes([0x2A, 0]) + struct.pack(">I", last) + bytes([0, 0, 1, 0]), BLOCK, False, mark)
    assert st == 0 and os.pread(stick.fd, BLOCK, last * BLOCK) == mark
    data, _, st = command(8, bytes([0x28, 0]) + struct.pack(">I", last) + bytes([0, 0, 1, 0]), BLOCK)
    assert st == 0 and data == mark
    os.pwrite(stick.fd, keep, last * BLOCK)
    a.close()
    print("\n".join(lines[:40]))
    print(f"selftest: PASS ({stick.blocks} blocks)")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    # run and detach plug into this machine's own USB: on a developer's machine its desktop sees the stick
    # (2026-12-12 a run here reached the owner's GNOME, which tried to mount LAPTOP): a CI runner only
    if cmd in ("run", "detach") and os.environ.get("GITHUB_ACTIONS") != "true":
        print("usbip-stick.py: run and detach plug into this machine's USB: a CI runner only ($GITHUB_ACTIONS)",
              file=sys.stderr)
        sys.exit(2)
    if cmd == "run" and len(sys.argv) == 5:
        run(*sys.argv[2:5])
    elif cmd == "detach" and len(sys.argv) == 3:
        detach(sys.argv[2])
    elif cmd == "selftest" and len(sys.argv) == 3:
        selftest(sys.argv[2])
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
