#!/usr/bin/env python3
"""Scrolling text at a known pace, for the speed sessions' screen (test/linux-host/inside.sh,
hevc_screen): <lines> lines of `ls -lR /usr/share` (its first 20000, cycled) every 1/<rate> s,
written to the terminal it runs in. Its own CPU is a fraction of a percent; the terminal draws
only what comes.
    scroll.py <lines> <rate>
"""
import subprocess
import sys
import time


def main():
    lines = int(sys.argv[1])
    rate = float(sys.argv[2])
    # the first 20000 lines of the listing, read as they come (the whole tree takes seconds)
    text = []
    with subprocess.Popen(["ls", "-lR", "/usr/share"], stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, text=True, encoding="utf-8",
                          errors="replace") as ls:
        for line in ls.stdout:
            text.append(line.rstrip("\n"))
            if len(text) >= 20000:
                break
        ls.kill()
    text = text or ["-"]
    at = 0
    due = time.monotonic()
    out = sys.stdout
    while True:
        chunk = [text[(at + k) % len(text)] for k in range(lines)]
        at = (at + lines) % len(text)
        out.write("\n".join(chunk) + "\n")
        out.flush()
        due += 1.0 / rate
        wait = due - time.monotonic()
        if wait > 0:
            time.sleep(wait)
        else:
            due = time.monotonic()


main()
