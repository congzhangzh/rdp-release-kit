#!/usr/bin/env python3
"""Typing against encoding (test/linux-host/inside.sh, typing_check): from the server's own lines
(shadow.input's key at DEBUG, shadow.frames' "frame sent" at DEBUG), the client's log (Got GFX) and
the typer's times (HH:MM:SS.mmm), how many keys the server took within 2 ms after a frame went out
(before FreeRDP's input thread: 57 to 60 of 60 with a video playing; with it 0 to 5), and the time
from a typed key to the client's next frame after the server took it.
And the hold itself: how many keys the server read INSIDE an encode, between shadow.frames'
"encode begins" and "encode ends" (FreeRDP next89), counted by the lines' order in the log, not
their millisecond stamps. Without FreeRDP's input thread the client thread reads the connection
only between its encodes: none can be inside. With it about the encode duty's share are, when the
keys come at random times (x86_64, run 46666648305: 18 of 26 at 69 %); when the client sends its
keys with its frame acknowledgements and the server waits for those, almost none (arm64: 1 of 28
at 52 %, each key ~5 ms before the next encode, after ~100 ms idle).
    keywait.py <server log> <client wlog> <typer file>
        -> "behind N of M, key -> client P50 A ms, P95 B ms (K keys followed); inside I of M (E encodes, duty D %)"
    ("inside - of M (no encode lines)" when the server logs no "encode begins")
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
    inside, encodes = keys_inside(server)
    print(f"behind {behind} of {len(keys)}, key -> client P50 {pct(lat, 50):.0f} ms, P95 {pct(lat, 95):.0f} ms "
          f"({len(lat)} keys followed); "
          + (f"inside {inside} of {len(keys)} ({encodes} encodes, duty {encode_duty(server, keys):.0f} %)"
             if encodes else f"inside - of {len(keys)} (no encode lines)"))


def encode_duty(path, keys):
    """the share of the typing window (first key - 1 s to last key + 1 s) spent inside encodes, in
    percent: keys that came at random times would be inside about this often"""
    if not keys:
        return 0.0
    lo, hi = keys[0] - 1.0, keys[-1] + 1.0
    busy = 0.0
    begin = None
    for t, line in stamped(path, lambda x: "encode begins" in x or "encode ends" in x):
        if "encode begins" in line:
            begin = t
        elif begin is not None:
            busy += max(0.0, min(t, hi) - max(begin, lo))
            begin = None
    return 100.0 * busy / (hi - lo)


def keys_inside(path):
    """the key presses read between an "encode begins" and its "encode ends", by line order"""
    inside = 0
    encodes = 0
    encoding = False
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if "encode begins" in line:
                encoding = True
                encodes += 1
            elif "encode ends" in line:
                encoding = False
            elif encoding and "[use] flags=0x" in line:
                m = re.search(r"flags=0x([0-9a-fA-F]+)", line)
                if m and not int(m.group(1), 16) & 0x8000:
                    inside += 1
    return inside, encodes


main()
