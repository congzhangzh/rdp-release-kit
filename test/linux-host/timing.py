#!/usr/bin/env python3
"""Where a frame's time goes, from the shadow server's own lines at DEBUG under shadow.frames
(FreeRDP feature-shadow-capture-overlap): "capture timing: ..." from the subsystem (X11: grab,
compare, wait, copy; Mutter: buffers, copy, check, wait, store, all) and "encode timing: ..."
after each encode (wall, the thread's CPU time, its wait for a CPU, blocked, send, the process's
CPU time). Each field's median and 90th percentile, in ms; the capture's wait (for the clients to
take the frame before) is no capture time. And from the server's 5 s lines (/gfx-stats-period:5)
in the same time: the client's frame acknowledgements' delay (the periods' mean of averages, and
the largest), the frames held for them and the most in flight, so a frame rate the client's own
decode holds back (flow control) shows as such.
    timing.py <server log> [<from HH:MM:SS> <to HH:MM:SS>]
        -> "capture N: grab M/P90 ms, ...; encode N: wall M/P90 ms, ...; acks: delay avg A ms
            max B ms, held H, in flight max F of W (P periods)"
    ("no timing lines" when the server logs none)
"""
import re
import sys

STAMP = re.compile(r"\[(\d\d:\d\d:\d\d):\d\d\d\]")
FIELD = re.compile(r"([a-z][a-z ]*?) (-|[0-9.]+) ms")
PERIOD = re.compile(r" gfx [0-9.]+ s: captured .*?, held (\d+),.*?ack delay avg (\d+) ms max (\d+) ms"
                    r".*?in flight max (\d+) of (\d+)")


def pct(v, p):
    v = sorted(v)
    return v[min(len(v) - 1, int(round(p / 100.0 * (len(v) - 1))))]


def summary(rows):
    names = []
    for row in rows:
        for name in row:
            if name not in names:
                names.append(name)
    parts = []
    for name in names:
        v = [row[name] for row in rows if name in row]
        if v:
            parts.append(f"{name} {pct(v, 50):.1f}/{pct(v, 90):.1f}")
    return ", ".join(parts) + " ms"


def main():
    path = sys.argv[1]
    lo = sys.argv[2] if len(sys.argv) > 3 else None
    hi = sys.argv[3] if len(sys.argv) > 3 else None
    kinds = {"capture timing: ": [], "encode timing: ": []}
    periods = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            p = PERIOD.search(line)
            if p:
                m = STAMP.search(line)
                if not lo or (m and lo <= m.group(1) <= hi):
                    periods.append(tuple(int(x) for x in p.groups()))
                continue
            for kind, rows in kinds.items():
                at = line.find(kind)
                if at < 0:
                    continue
                m = STAMP.search(line)
                if lo and (not m or m.group(1) < lo or m.group(1) > hi):
                    continue
                row = {}
                for name, value in FIELD.findall(line[at + len(kind):]):
                    if value != "-":
                        row[name.strip()] = float(value)
                rows.append(row)
    out = []
    for kind, rows in kinds.items():
        if rows:
            out.append(f"{kind.split()[0]} {len(rows)}: {summary(rows)}")
    if periods:
        out.append(f"acks: delay avg {sum(p[1] for p in periods) / len(periods):.0f} ms "
                   f"max {max(p[2] for p in periods)} ms, held {sum(p[0] for p in periods)}, "
                   f"in flight max {max(p[3] for p in periods)} of {periods[-1][4]} "
                   f"({len(periods)} periods)")
    print("; ".join(out) if out else "no timing lines")


main()
