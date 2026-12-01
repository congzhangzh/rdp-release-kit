#!/usr/bin/env python3
"""A competing bulk TCP flow for the QUIC/TCP fairness cell (test/linux-host/inside.sh, quic_compare):
a sink that says the rate it RECEIVED (the sender's own count would include its send buffer), and
a sender that sends as fast as its congestion controller lets it for <seconds>. The sender's socket
gets the controller given (TCP_CONGESTION), whatever the namespace's default is, so the competitor
stays CUBIC while the session under test is BBR or CUBIC.

    bulk.py sink <port>          -> "bulk received: <Mbit/s> Mbit/s over <s> s (<cc of the sender>)"
    bulk.py send <port> <seconds> <congestion control>
"""
import socket
import sys
import time


def sink(port):
    srv = socket.socket()
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", port))
    srv.listen(1)
    conn, _ = srv.accept()
    cc = conn.recv(16).split(b"\n")[0].decode(errors="replace")
    got = 0
    first = last = None
    while True:
        data = conn.recv(1 << 20)
        if not data:
            break
        now = time.monotonic()
        first = first or now
        last = now
        got += len(data)
    secs = (last - first) if first and last and last > first else 0
    rate = got * 8 / secs / 1e6 if secs else 0.0
    print(f"bulk received: {rate:.1f} Mbit/s over {secs:.1f} s ({cc})", flush=True)


def send(port, seconds, cc):
    s = socket.socket()
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_CONGESTION, cc.encode())
    s.connect(("127.0.0.1", port))
    got = s.getsockopt(socket.IPPROTO_TCP, socket.TCP_CONGESTION, 16).split(b"\0")[0].decode()
    s.sendall((got + "\n").ljust(16).encode())
    chunk = b"x" * 65536
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        s.send(chunk)
    s.close()


if __name__ == "__main__":
    if sys.argv[1] == "sink":
        sink(int(sys.argv[2]))
    else:
        send(int(sys.argv[2]), int(sys.argv[3]), sys.argv[4])
