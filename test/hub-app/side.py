"""The other side of test/hub-app: a hub, a computer behind it and its desktop, all on this machine.

    side.py <freerdp-session-hub> <folder> <address of the hub> <port> <port of the desktop> <the desktop's command ...>

It reads a word a line and answers each with one line: invite, stop-hub, start-hub, stop-computer, start-computer,
remove <name>, address <key> (macOS), devices, end. The first line it prints is READY <the computer's ID> <its key>. Its programs end with it.
Logs: <folder>/*.log. Standard library only; Linux (in WSL 2 on a Windows runner) and macOS."""

import os
import re
import signal
import subprocess
import sys
import time

HUB, DIR, ADDRESS, PORT, DESKTOP, *SERVER = sys.argv[1:]
RUNNING = {}


def do(*args):
    done = subprocess.run([HUB, *args], capture_output=True, text=True, timeout=30, stdin=subprocess.DEVNULL)
    if done.returncode:
        raise RuntimeError(f"{args[0]}: exit {done.returncode}: {done.stderr.strip()}")
    return done.stdout


def start(name, *command):
    with open(f"{DIR}/{name}.log", "ab") as log:
        RUNNING[name] = subprocess.Popen(command, stdout=log, stderr=log, stdin=subprocess.DEVNULL)


def stop(name):
    p = RUNNING.pop(name, None)
    if p:
        p.terminate()
        try:
            p.wait(5)
        except subprocess.TimeoutExpired:
            p.kill()
            p.wait()


def said(name, words, seconds=20, after=0):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        with open(f"{DIR}/{name}.log", encoding="utf-8", errors="replace") as log:
            log.seek(after)
            if words in log.read():
                return True
        time.sleep(0.05)
    return False


def size(name):
    try:
        return os.path.getsize(f"{DIR}/{name}.log")
    except OSError:
        return 0


def hub():
    was = size("hub")
    start("hub", HUB, "hub", f"{DIR}/hub", ADDRESS, PORT)
    return "ok" if said("hub", "hub: ready", after=was) else "the hub is not ready"


def computer():
    was = size("computer")
    start("computer", HUB, "computer", f"{DIR}/computer", ADDRESS, PORT, "127.0.0.1", DESKTOP)
    return "ok" if said("computer", "the hub knows this device", after=was) else "the computer is not on the hub"


def answer(word, *more):
    if word == "invite":
        return do("invite", f"{DIR}/hub", "app").strip()
    if word == "devices":
        return " | ".join(do("devices", f"{DIR}/hub").splitlines())
    if word == "remove":
        do("remove", f"{DIR}/hub", *more)
        return "ok"
    if word == "address":  # the computer's helper gives each device an address of its own in 127/8, which macOS lacks
        number = int(more[0][:4], 16)
        at = f"127.77.{number >> 8}.{1 + (number & 0xff) % 254}"
        return "ok" if subprocess.run(["sudo", "-n", "ifconfig", "lo0", "alias", at], check=False).returncode == 0 else "no " + at
    if word in ("stop-hub", "stop-computer"):
        stop(word[5:])
        return "ok"
    if word in ("start-hub", "start-computer"):
        return hub() if word == "start-hub" else computer()
    return f"unknown: {word}"


def main():
    os.umask(0o077)
    for name in ("hub", "computer"):
        os.makedirs(f"{DIR}/{name}", exist_ok=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        do("key", f"{DIR}/hub")
        if hub() != "ok":
            raise RuntimeError("the hub does not start")
        joined = do("join", f"{DIR}/computer", ADDRESS, PORT, "computer", "office", do("invite", f"{DIR}/hub", "computer").strip())
        start("desktop", *SERVER)
        time.sleep(3)
        if RUNNING["desktop"].poll() is not None:
            raise RuntimeError(f"the desktop ended: {RUNNING['desktop'].returncode}")
        if computer() != "ok":
            raise RuntimeError("the computer is not on the hub")
        print("READY", re.search(r"\((\d{3} \d{3} \d{3})\)", joined)[1].replace(" ", ""),
              re.search(r"^key (\w{64})$", joined, re.M)[1], flush=True)
        for line in sys.stdin:
            words = line.split()
            if not words:
                continue
            if words[0] == "end":
                break
            try:
                print(answer(*words), flush=True)
            except (RuntimeError, subprocess.TimeoutExpired, OSError) as e:
                print(f"failed: {e}", flush=True)
    except RuntimeError as e:
        print(f"FAILED {e}", flush=True)
        for name in ("hub", "computer", "desktop"):
            if size(name):
                with open(f"{DIR}/{name}.log", encoding="utf-8", errors="replace") as log:
                    print(f"{name}: " + " / ".join(log.read().splitlines()[-8:]), flush=True)
        sys.exit(1)
    finally:
        for name in list(RUNNING):
            stop(name)


main()
