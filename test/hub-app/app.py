"""The session hub from where the app is, as a person uses it: `uvx rdp-kit-client hub ...` typed in a terminal, against a
hub and a computer with a real desktop on the same machine (side.py; on a Windows runner in WSL 2).

    app.py <wheel> <out dir> <address of the hub> <port> <the command that starts side.py ...>

One line a check (PASS, FAIL, INFO), its logs in <out dir>. What a person sees and does is checked by its words: a desktop
is there when the server has said that the app confirmed its pictures (the app's /sdl-stats-ipc)."""

import json
import os
import re
import socket
import subprocess
import sys
import threading
import time
from pathlib import Path

from terminal import APP, COMMAND, HELPER, WINDOWS, Terminal, kill, processes

WHEEL, OUT, ADDRESS, PORT, *SIDE = sys.argv[1:]
OUT = Path(OUT).resolve()
OUT.mkdir(parents=True, exist_ok=True)
HOME = OUT / "home"
HOME.mkdir(mode=0o700, exist_ok=True)
MAC = sys.platform == "darwin"
STATS = "hub-app-test" if WINDOWS else str(HOME / "s")
ENV = {**os.environ, "PYTHONUTF8": "1", "SDL_AUDIO_DRIVER": "dummy", "NO_COLOR": "1", "UV_NO_PROGRESS": "1"}
if WINDOWS:
    ENV["APPDATA"] = str(HOME)
else:
    ENV |= {"HOME": str(HOME), "XDG_CONFIG_HOME": str(HOME / ".config"), "SDL_VIDEO_DRIVER": "dummy", "TERM": "dumb",
            "UV_CACHE_DIR": os.environ.get("UV_CACHE_DIR") or os.path.expanduser("~/.cache/uv")}
    if MAC:  # the desktop server lets the screen's owner in without a password, on 127.0.0.1 only
        ENV["TERM"] = "xterm"
FOLDER = (HOME / "Library/Application Support" if MAC else HOME if WINDOWS else HOME / ".config") / "rdp-kit-client/hub"
RUN = ["uvx", "--from", WHEEL, "rdp-kit-client", "hub"]
MORE = ["/u:tester", "/p:test", "/cert:ignore", "/sec:tls", "/size:1024x768", "/sdl-stats-ipc:" + STATS]
ASKED = r"\[y/N\]"
failed = 0


def check(what, good, more=""):
    global failed
    failed += not good
    print(f"{'PASS' if good else 'FAIL'}  {what}{f'  ({more})' if more != '' else ''}", flush=True)
    return good


def info(what):
    print(f"INFO  {what}", flush=True)


def until(true, seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if true():
            return True
        time.sleep(0.2)
    return False


def tail(t, lines=4):
    return " / ".join(x.strip() for x in t.text.strip().splitlines()[-lines:])[-500:]


def spread(times):
    return "seconds: " + " ".join(f"{t:.1f}" for t in times)


class Side:
    def __init__(self):
        self.p = subprocess.Popen(SIDE, stdin=subprocess.PIPE, stdout=subprocess.PIPE, encoding="utf-8", errors="replace")
        words = self.p.stdout.readline().split()
        if words[:1] != ["READY"]:
            print("FAIL  the other side (hub, computer, desktop) is up:", " ".join(words), self.p.stdout.read(), flush=True)
            sys.exit(1)
        self.number, self.key = words[1:]

    def __call__(self, *words):
        self.p.stdin.write(" ".join(words) + "\n")
        self.p.stdin.flush()
        return self.p.stdout.readline().strip()


def hub(*args):
    return Terminal([*RUN, *args], ENV)


def pictures(t, seconds=40):
    """(does the server know that the app showed pictures, the last numbers)"""
    end, buffer, last, link = time.monotonic() + seconds, b"", {}, None
    while time.monotonic() < end and not t.ended():
        try:
            if link is None:
                if WINDOWS:
                    link = open(r"\\.\pipe" + "\\" + STATS, "rb", buffering=0)
                    read = lambda: link.read(65536)
                else:
                    link = socket.socket(socket.AF_UNIX)
                    link.settimeout(2)
                    link.connect(STATS)
                    read = lambda: link.recv(65536)
            got = read()
        except OSError:
            got = b""
        if not got:
            if link:
                link.close()
            link = None
            time.sleep(0.2)
            continue
        buffer += got
        *lines, buffer = buffer.split(b"\n")
        for line in lines:
            try:
                n = json.loads(line).get("counters", {})
            except ValueError:
                continue
            last = {k: n.get(k, 0) for k in ("RDPGFX_SURFACES", "SERVER_GFX_SENT", "SERVER_GFX_ACKS",
                                              "SERVER_GFX_FRAME_ID_ACKED_LAST", "NETWORK_BYTES_RECEIVED")}
            if last["RDPGFX_SURFACES"] and max(last["SERVER_GFX_ACKS"], last["SERVER_GFX_FRAME_ID_ACKED_LAST"]):
                link.close()
                return True, last
    return False, last


def nothing_left(seconds=8, app=True):
    """(is it all gone, after how long, what is left)"""
    began = time.monotonic()
    left = []

    def gone():
        left[:] = [f"helper {p}" for p in processes(HELPER)] + ([f"app {p}" for p in processes(APP)] if app else [])
        return not left

    return until(gone, seconds), time.monotonic() - began, ", ".join(left)


def clean():
    for program in (APP, HELPER):
        for pid in processes(program):
            kill(pid)


def connected(what, *who):
    """A session with a desktop, the key known already."""
    t = hub("connect", *(who or ("office",)), *MORE)
    good, numbers = pictures(t)
    if not check(what, good, numbers if good else f"{numbers} {tail(t, 8)}"):
        clean()
        t.wait(10)
        return None
    return t


def section(name):
    print(f"== {name}", flush=True)


def knock(port):
    """What a program sees that calls the port: in, refused, dropped (in and out at once), silent."""
    began = time.monotonic()
    s = socket.socket()
    s.settimeout(4)
    try:
        s.connect(("127.0.0.1", port))
        s.settimeout(1)
        try:
            how = "in" if s.recv(1) else "dropped"
        except TimeoutError:
            how = "in"
        except OSError:
            how = "dropped"
    except ConnectionRefusedError:
        how = "refused"
    except TimeoutError:
        how = "silent"
    except OSError as e:
        how = f"error {e.errno}"
    finally:
        s.close()
    return how, time.monotonic() - began


def main():
    side = Side()
    section("join, list, connect")
    t = hub("join", f"{ADDRESS}:{PORT}", side("invite"), "--name", "laptop")
    t.wait(240)  # uvx makes its environment first
    if not check("join with a code", t.code == 0 and "joined as laptop" in t.text, f"exit {t.code}: {tail(t)}"):
        return
    if MAC:
        info("an address for this device at the desktop: " + side("address", re.search(r"key (\w{64})", t.text)[1]))
    if WINDOWS:
        rights = subprocess.run(["icacls", str(FOLDER / "line.key")], capture_output=True, text=True, errors="replace").stdout
        others = [w for w in ("Everyone", "BUILTIN\\Users", "Authenticated Users") if w in rights]
        check("the key file: no right for other people of this computer", rights and not others, others)
    else:
        check("the key file is its owner's only", (FOLDER / "line.key").stat().st_mode & 0o777 == 0o600)
    t = hub("list")
    t.wait(30)
    spaced = f"{side.number[:3]} {side.number[3:6]} {side.number[6:]}"
    check("list shows the computer, on", bool(re.search(spaced + r"\s+office\s+on", t.text)), tail(t))
    with open(OUT / "list.txt", "wb") as f:
        subprocess.run([*RUN, "list"], env=ENV, stdout=f, stderr=f, stdin=subprocess.DEVNULL, timeout=60)
    text = (OUT / "list.txt").read_text("utf-8", "replace")
    check("list sent to a file: it is in the file", "office" in text, text.strip()[-200:])

    t = hub("connect", "office", *MORE)
    asked = t.until(ASKED, 40)
    check("the first connection asks about the key, and shows the computer's", asked and side.key in t.text, tail(t))
    check("the app has not started yet", not processes(APP))
    t.type("n\n")
    t.wait(20)
    gone, _, left = nothing_left()
    check("No: not connected, nothing left", t.code not in (None, 0) and "Not connected" in t.text and gone, f"exit {t.code} {left}")
    t = hub("connect", "office", *MORE)
    t.until(ASKED, 40)
    t.type("y\n")
    good, numbers = pictures(t)
    check("Yes, by name: a desktop", good, numbers if good else f"{numbers} {tail(t, 8)}")
    way = re.search(r"connected (directly, over \w+|through the hub, over \w+)", t.text)
    info(f"the way: {way[1] if way else tail(t)}")
    (OUT / "terminal-first.txt").write_text(t.text, "utf-8")
    for pid in processes(APP):
        kill(pid)
    t.wait(20)
    gone, after, left = nothing_left()
    check("the app ended: the command and its helper too", t.code is not None and gone, left or f"{after:.1f} s")

    section("by ID, the hub restarts, the computer goes")
    t = connected("by ID: a desktop, and the key is not asked again", *spaced.split())
    if t:
        check("no question", not re.search(ASKED, t.text))
        was = len(t.text)
        side("stop-hub")
        time.sleep(1)
        side("start-hub")
        back = t.until(r"the hub says: ready", 45, was)
        check("the hub restarted: the helper comes back, the app lives", back and processes(APP), tail(t, 2))
        port = 10000 + int(side.number) % 20000
        info(f"the port while the computer is there: {knock(port)[0]}")
        side("stop-computer")
        closed = until(lambda: knock(port)[0] != "in", 40)
        seen = [knock(port) for _ in range(8)]
        ways = {how for how, _ in seen}
        want = {"silent"} if MAC else {"refused"}
        check(f"the computer is gone: the port is closed, 8 calls: {'/'.join(sorted(want))}", closed and ways == want,
              f"{', '.join(how for how, _ in seen)}; {spread([s for _, s in seen])}")
        with socket.socket() as other:
            if not WINDOWS:
                other.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            try:
                other.bind(("127.0.0.1", port))
                other.listen(1)
                mine = True
            except OSError:
                mine = False
        check("no other program can take the closed port", not mine)
        side("start-computer")
        check("the computer is back: the port takes calls again", until(lambda: knock(port)[0] == "in", 45))
        clean()
        t.wait(20)

    section("Ctrl+C")
    t = hub("connect", "office", *MORE)
    times = []
    for delay in (0.5, 2, 4):  # before the helper, while it calls, about when the app starts
        if t is None:
            t = hub("connect", "office", *MORE)
        time.sleep(delay)
        t.type("\x03")
        t.wait(25)
        gone, _, left = nothing_left()
        check(f"Ctrl+C {delay} s after the start: ended, nothing left", t.code is not None and gone, f"exit {t.code} {left}")
        clean()
        if t.code is None:
            info(tail(t))
        t = None
    for n in range(4):
        t = connected(f"Ctrl+C in a session, {n + 1} of 4: a desktop")
        if not t:
            continue
        began = time.monotonic()
        t.type("\x03")
        t.wait(25)
        gone, _, left = nothing_left()
        times.append(time.monotonic() - began)
        check(f"Ctrl+C in a session, {n + 1} of 4: ended, nothing left", t.code is not None and gone, f"exit {t.code} {left} {tail(t, 2)}")
        clean()
    info(f"Ctrl+C, {spread(times)}")

    section("killed the hard way")
    times = []
    for n in range(5):
        t = connected(f"killed, {n + 1} of 5: a desktop")
        if not t:
            continue
        mine = processes(COMMAND, r"hub[\"']?\s+[\"']?connect")
        for pid in mine:
            kill(pid)
        gone, after, left = nothing_left(app=False)
        times.append(after)
        check(f"killed, {n + 1} of 5: no helper left", mine and gone, left or f"{len(mine)} killed, {after:.1f} s")
        ended = until(lambda: not processes(APP), 3)
        info(f"the app without its helper: {'ended too' if ended else 'its window is still there'}")
        clean()
        t.wait(10)
    info(f"killed, {spread(times)}")
    if not WINDOWS:
        t = connected("the terminal's window closed: a desktop")
        if t:
            t.close()
            gone, after, left = nothing_left()
            check("the terminal's window closed: nothing left", gone, left or f"{after:.1f} s")
            clean()

    section("removed")
    t = connected("removed in a session: a desktop")
    if t:
        side("remove", "laptop")
        check("said at once", t.until("no longer knows this device", 20), tail(t, 2))
        clean()
        t.wait(20)
    t = hub("list")
    t.wait(30)
    check("and by list", t.code not in (None, 0) and "no longer knows this device" in t.text, tail(t, 2))
    gone, _, left = nothing_left()
    check("nothing of ours runs at the end", gone, left)
    side.p.stdin.write("end\n")
    side.p.stdin.close()


try:
    watch = threading.Timer(25 * 60, lambda: (print("FAIL  25 minutes are over", flush=True), clean(), os._exit(1)))
    watch.daemon = True
    watch.start()
    main()
finally:
    clean()
print(f"== {'all green' if not failed else f'{failed} FAILED'}", flush=True)
sys.stdout.flush()
os._exit(failed != 0)
