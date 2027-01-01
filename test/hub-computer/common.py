"""What the tests with this computer as the hub share (host_windows.py, host_mac.py). One line a check: PASS, FAIL, INFO."""

import json
import os
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

ENV = {**os.environ, "PYTHONUTF8": "1", "NO_COLOR": "1"}
sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # a runner's own is not
failed = 0


def check(what, good, more=""):
    global failed
    failed += not good
    print(f"{'PASS' if good else 'FAIL'}  {what}{f'  ({more})' if more != '' else ''}", flush=True)
    return good


def info(what):
    print(f"INFO  {what}", flush=True)


def section(name):
    print(f"== {name}", flush=True)


def until(true, seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if true():
            return True
        time.sleep(0.5)
    return False


def sh(*command, seconds=300, cwd=None):
    done = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace", timeout=seconds, env=ENV, cwd=cwd,
                          stdin=subprocess.DEVNULL)
    return done.returncode, (done.stdout + done.stderr).strip()


def short(said, lines=4):
    return " / ".join(x.strip() for x in said.splitlines()[-lines:])[-800:]


def code_in(said):
    """the code an invite printed"""
    found = re.search(r"^[0-9a-f]{64,}$", said, re.M)
    return found[0] if found else ""


class Side:
    """side.py: the app, and nothing of the hub"""

    def __init__(self, command, **env):
        self.p = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, encoding="utf-8", errors="replace",
                                  env={**ENV, **env})
        first = self.p.stdout.readline().strip()
        if first != "READY":
            print("FAIL  the other side (the app) is up:", first, self.p.stdout.read(), flush=True)
            sys.exit(1)

    def __call__(self, *words):
        self.p.stdin.write(json.dumps(words) + "\n")
        self.p.stdin.flush()
        return json.loads(self.p.stdout.readline())

    def end(self):
        self.p.stdin.write('["end"]\n')
        self.p.stdin.close()


def run(main, last):
    def late():
        print("FAIL  25 minutes are over", flush=True)
        last()
        os._exit(1)

    global failed
    watch = threading.Timer(25 * 60, late)
    watch.daemon = True
    watch.start()
    try:
        main()
    except Exception as e:
        failed += 1
        print(f"FAIL  the test itself: {type(e).__name__}: {e}", flush=True)
    last()
    print(f"== {'all green' if not failed else f'{failed} FAILED'}", flush=True)
    sys.stdout.flush()
    os._exit(failed != 0)


def out_folder(path):
    out = Path(path).resolve()
    out.mkdir(parents=True, exist_ok=True)
    return out
