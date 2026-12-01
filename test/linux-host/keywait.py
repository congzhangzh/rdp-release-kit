#!/usr/bin/env python3
"""Typing against encoding (test/linux-host/inside.sh, typing_check): from the server's own lines
(shadow.input's key at DEBUG, shadow.frames' "frame sent" at DEBUG), the client's log (Got GFX) and
the typer's times (HH:MM:SS.mmm), how many keys the server took within 2 ms after a frame went out
(before FreeRDP's input thread: 57 to 60 of 60 with a video playing; with it 0 to 5), and the time
from a typed key to the client's next frame after the server took it.
    keywait.py <server log> <client wlog> <typer file>   -> "behind N of M, key -> client P50 A ms, P95 B ms"
"""
import re
import sys

STAMP = re.compile(r"\[(\d\d):(\d\d):(\d\d):(\d\d\d)\]")


def secs(h, m, s, ms):
    return int(h) * 3600 + int(m) * 60 + int(s) + int(ms) / 1000.0


def stamped(path, needle):
    out = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if needle(line):
                m = STAMP.search(line)
                if m:
                    out.append((secs(*m.groups()), line))
    return out


def pct(v, p):
    v = sorted(v)
    return v[min(len(v) - 1, int(round(p / 100.0 * (len(v) - 1))))] if v else -1.0


def main():
    server, client, typer = sys.argv[1:4]
    keys = [t for t, line in stamped(server, lambda x: "[use] flags=0x" in x)
            if not int(re.search(r"flags=0x([0-9a-fA-F]+)", line).group(1), 16) & 0x8000]
    frames = [t for t, _ in stamped(server, lambda x: "frame sent" in x)]
    got = [t for t, _ in stamped(client, lambda x: "Got GFX" in x)]
    typed = []
    with open(typer, encoding="utf-8") as f:
        for line in f:
            m = re.search(r"(\d\d):(\d\d):(\d\d)\.(\d\d\d)", line)
            if m:
                typed.append(secs(*m.groups()))
    behind = 0
    for k in keys:
        last = max((f for f in frames if f <= k), default=None)
        if last is not None and k - last <= 0.002:
            behind += 1
    lat = []
    for t in typed:
        k = next((x for x in keys if x >= t - 0.005), None)
        f = next((x for x in frames if k is not None and x >= k), None)
        g = next((x for x in got if f is not None and x >= f - 0.002), None)
        if g is not None:
            lat.append((g - t) * 1000.0)
    print(f"behind {behind} of {len(keys)}, key -> client P50 {pct(lat, 50):.0f} ms, P95 {pct(lat, 95):.0f} ms "
          f"({len(lat)} keys followed)")


main()
