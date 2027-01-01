"""The other side of test/hub-computer: a hub, and the app as a person uses it, on a Linux machine of their own (or
beside the computer, on a Mac: HUB_PROGRAM and APP_PROGRAM name the two programs).

    side.py <folder> <address of the hub> <port>

It reads a request a line (JSON, a list: the word and what it needs) and answers each with one line (JSON). The first
line it prints is "READY"."""

import json
import os
import re
import signal
import socket
import subprocess
import sys
import time

from terminal import APP, HELPER, Terminal, kill, processes

DIR, ADDRESS, PORT = sys.argv[1:]
MAC = sys.platform == "darwin"
HUB = os.environ.get("HUB_PROGRAM") or f"{DIR}/bin/freerdp-session-hub"
HOME = f"{DIR}/home"
STATS = f"{HOME}/s"
ENV = {**os.environ, "HOME": HOME, "XDG_CONFIG_HOME": f"{HOME}/.config", "SDL_AUDIO_DRIVER": "dummy", "SDL_VIDEO_DRIVER": "dummy" if MAC else "x11",
       "NO_COLOR": "1", "TERM": "xterm" if MAC else "dumb"}
ENV.pop("WAYLAND_DISPLAY", None)
RUN = [os.environ.get("APP_PROGRAM") or f"{DIR}/venv/bin/rdp-kit-client", "hub"]
ASKED = r"\[y/N\]"
ELSEWHERE = bool(os.environ.get("HUB_ELSEWHERE"))  # the hub is on the other computer: host_windows.py, host_mac.py
server = session = None


def do(*args):
    done = subprocess.run([HUB, *args], capture_output=True, text=True, timeout=30, stdin=subprocess.DEVNULL)
    if done.returncode:
        raise RuntimeError(f"{args[0]}: exit {done.returncode}: {done.stderr.strip()}")
    return done.stdout


def app(*args):
    return Terminal([*RUN, *args], ENV)


def tail(t, lines=6):
    return " / ".join(x.strip() for x in t.text.strip().splitlines()[-lines:])[-700:]


def start_hub():
    global server
    with open(f"{DIR}/hub.log", "ab") as log:
        was = log.tell()
        server = subprocess.Popen([HUB, "hub", f"{DIR}/hub", ADDRESS, PORT], stdout=log, stderr=log, stdin=subprocess.DEVNULL)
    for _ in range(200):
        with open(f"{DIR}/hub.log", encoding="utf-8", errors="replace") as log:
            log.seek(was)
            if "hub: ready" in log.read():
                return "ok"
        time.sleep(0.05)
    return "the hub is not ready"


def stop_hub():
    server.terminate()
    server.wait(10)
    return "ok"


def way(name):
    """Which ways lead to the computer: open; hub (only the hub's port, no direct line); tcp (that, and no UDP at all)."""
    for chain, device, near in (("INPUT", "-i", "--dport"), ("OUTPUT", "-o", "--sport")):
        rules = [["-F", chain]]
        if name == "tcp":
            rules += [["-A", chain, device, at, "-p", "udp", "-j", "DROP"] for at in ("eth0", "lo")]
        if ELSEWHERE:
            near = {"--dport": "--sport", "--sport": "--dport"}[near]
        if name in ("hub", "tcp"):
            for kind in ("udp", "tcp"):
                rules += [["-A", chain, device, "eth0", "-p", kind, near, PORT, "-j", "ACCEPT"],
                          ["-A", chain, device, "eth0", "-p", kind, "-j", "DROP"]]
        for rule in rules:
            subprocess.run(["iptables", *rule], check=True)
    return "ok"


def pictures(t, seconds=45):
    """The server knows that the app showed pictures: the app's own numbers."""
    end, buffer, last, link = time.monotonic() + seconds, b"", {}, None
    while time.monotonic() < end and not t.ended():
        try:
            if link is None:
                link = socket.socket(socket.AF_UNIX)
                link.settimeout(2)
                link.connect(STATS)
            got = link.recv(65536)
        except OSError:
            got = b""
        if not got:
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
            last = {k: n.get(k, 0) for k in ("RDPGFX_SURFACES", "SERVER_GFX_ACKS", "SERVER_GFX_FRAME_ID_ACKED_LAST")}
            if last["RDPGFX_SURFACES"] and max(last["SERVER_GFX_ACKS"], last["SERVER_GFX_FRAME_ID_ACKED_LAST"]):
                link.close()
                return True
    return False


def connect(who, user, password, key):
    """A session: whether there is a desktop, the way there, whether the key was asked about, and was the right one."""
    global session
    disconnect()
    session = t = app("connect", *who.split(), f"/u:{user}", f"/p:{password}", "/cert:ignore", "/size:1280x720", "+clipboard",
                      "/sdl-stats-ipc:" + STATS, *(["/sec:tls"] if MAC else []))  # there the server has no login in this test
    asked = False
    if t.until(ASKED + r"|connected (directly|through)", 60) and re.search(ASKED, t.text):
        asked = True
        if key not in t.text:
            t.type("n\n")
            return {"desktop": False, "said": "another key: " + tail(t)}
        t.type("y\n")
    good = pictures(t)
    found = re.search(r"connected (directly, over \w+|through the hub, over \w+)", t.text)
    return {"desktop": good, "way": found[1] if found else "", "asked": asked, "said": tail(t)}


def disconnect():
    global session
    if session:
        for program in (APP, HELPER):
            for pid in processes(program):
                kill(pid)
        session.wait(15)
        session = None
    return "ok"


def run(*args):
    t = app(*args)
    t.wait(60)
    return {"code": t.code, "said": t.text.strip()[-1500:]}


def copied(text):
    """This text is in the clipboard of the app's screen now."""
    subprocess.run(["xclip", "-selection", "clipboard", "-in"], input=text, text=True, check=True, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL)
    return "ok"


def clipboard():
    done = subprocess.run(["timeout", "5", "xclip", "-selection", "clipboard", "-out"], capture_output=True, text=True)
    return done.stdout or done.stderr.strip()[:200]


WORDS = {"invite": lambda kind: do("invite", f"{DIR}/hub", kind).strip(), "devices": lambda: do("devices", f"{DIR}/hub").splitlines(),
         "remove": lambda name: do("remove", f"{DIR}/hub", name) and "ok" or "ok", "start-hub": start_hub, "stop-hub": stop_hub,
         "way": way, "connect": connect, "disconnect": disconnect, "app": run, "copied": copied, "clipboard": clipboard,
         "alive": lambda: bool(session and not session.ended()), "said": lambda: session.text[-3000:] if session else ""}


def main():
    os.umask(0o077)
    for folder in (f"{DIR}/hub", HOME):
        os.makedirs(folder, exist_ok=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    if not ELSEWHERE:
        do("key", f"{DIR}/hub")
    if not ELSEWHERE and start_hub() != "ok":
        print("the hub does not start", flush=True)
        sys.exit(1)
    print("READY", flush=True)
    try:
        for line in sys.stdin:
            word, *more = json.loads(line)
            if word == "end":
                break
            try:
                answer = WORDS[word](*more)
            except Exception as e:  # the one who asks writes it down; this side goes on
                answer = f"failed: {type(e).__name__}: {e}"
            print(json.dumps(answer), flush=True)
    finally:
        if not MAC:
            way("open")
        disconnect()
        if server:
            stop_hub()


main()
