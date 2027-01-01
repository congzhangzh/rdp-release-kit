"""This Windows computer behind a session hub, as a person makes it so: `rdp-kit-server install`, `hub join`, and then the
app on another machine reaches its desktop by ID. Only on a machine that is thrown away.

    computer.py <rdp-kit-server.exe of a venv> <out dir> <address of the hub> <port> <the command that starts side.py ...>

One line a check (PASS, FAIL, INFO). "A desktop" means: the server has said that the app showed its pictures."""

import json
import os
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

TOOL, OUT, ADDRESS, PORT, *SIDE = sys.argv[1:]
OUT = Path(OUT).resolve()
OUT.mkdir(parents=True, exist_ok=True)
FILES = Path(os.environ["ProgramFiles"]) / "rdp-kit-server"
HUB = FILES / "hub"
DATA = HUB / "data"
SERVICE = "rdp-kit-hub"
USER, PASSWORD = "kit", "Shadow-7" + os.urandom(6).hex()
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


def sh(*command, seconds=120, text=None):
    done = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace", timeout=seconds, env=ENV, input=text,
                          **({} if text is not None else {"stdin": subprocess.DEVNULL}))
    return done.returncode, (done.stdout + done.stderr).strip()


def ps(script):
    return sh("pwsh", "-NoProfile", "-Command", script)[1]


def tool(*args, name=None):
    code, said = sh(TOOL, *args, seconds=300)
    (OUT / f"{name or '-'.join(args[:2])}.txt").write_text(f"exit {code}\n{said}\n", "utf-8")
    return code, said


def short(said, lines=4):
    return " / ".join(x.strip() for x in said.splitlines()[-lines:])[-600:]


class Side:
    def __init__(self):
        self.p = subprocess.Popen(SIDE, stdin=subprocess.PIPE, stdout=subprocess.PIPE, encoding="utf-8", errors="replace")
        first = self.p.stdout.readline().strip()
        if first != "READY":
            print("FAIL  the other side (hub, app) is up:", first, self.p.stdout.read(), flush=True)
            sys.exit(1)

    def __call__(self, *words):
        self.p.stdin.write(json.dumps(words) + "\n")
        self.p.stdin.flush()
        return json.loads(self.p.stdout.readline())


def service():
    """state, process, account, start of the helper's service; {} when there is none"""
    said = ps(f"Get-CimInstance Win32_Service -Filter \"Name='{SERVICE}'\" | Select-Object State, ProcessId, StartName, StartMode, PathName"
              " | ConvertTo-Json -Compress")
    return json.loads(said) if said.startswith("{") else {}


def runs():
    return service().get("State") == "Running"


def helpers():
    return ps("@(Get-Process freerdp-session-hub -ErrorAction SilentlyContinue).Count")


def hub_line():
    """what the doctor says about the hub"""
    said = json.loads(sh(TOOL, "doctor", "--json")[1])
    return [(c["status"], c["text"]) for c in said["checks"] if c["text"].startswith("hub") or c["id"].startswith("hub")]


def known():
    """how often the helper has reached the hub since its log began"""
    try:
        return (DATA / "log.txt").read_text("utf-8", "replace").count("the hub knows this device")
    except OSError:
        return 0


def rights(path):
    """who may do what there, by number; the names are another language's elsewhere"""
    return ps(f"(Get-Acl '{path}').Access | ForEach-Object {{ $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value"
              " + ' ' + $_.FileSystemRights + ' ' + $_.IsInherited }")


def main():
    side = Side()
    section("the server, and a hub that says no")
    ps(f"New-LocalUser -Name {USER} -Password (ConvertTo-SecureString '{PASSWORD}' -AsPlainText -Force) -PasswordNeverExpires")
    code, said = tool("install")
    if not check("install: the desktop server runs", code == 0, short(said)):
        return
    check("the helper came with it", (FILES / "server" / "freerdp-session-hub.exe").is_file())
    wrong = side("invite", "computer")
    wrong = ("0" if wrong[0] != "0" else "1") + wrong[1:]
    code, said = tool("hub", "join", f"{ADDRESS}:{PORT}", wrong, name="join-wrong")
    check("a wrong code: refused, in words", code not in (0, None), short(said))
    check("and nothing is left: no service, no folder", not service() and not HUB.exists())

    section("join")
    code, said = tool("hub", "join", f"{ADDRESS}:{PORT}", side("invite", "computer"), "--name", "office")
    found = re.search(r"office \((\d{3} \d{3} \d{3})\)", said)
    key = re.search(r"\b([0-9a-f]{64})\b", said)
    if not check("join: in the hub, its ID and key are shown", code == 0 and found and key, short(said, 8)):
        return
    number, key = found[1], key[1]
    s = service()
    check("the service runs, with an account of its own, and starts with Windows",
          s.get("State") == "Running" and s["StartName"].lower() == rf"nt service\{SERVICE}" and s["StartMode"] == "Auto", s)
    for path in (DATA, DATA / "line.key"):
        who = rights(path)
        bad = [r for r in who.splitlines() if not re.match(r"S-1-5-(18|32-544|80-[\d-]+) ", r)]
        check(f"{path.name}: for the service and administrators only", who and not bad, who.replace("\n", "; "))
    who = rights(HUB / "freerdp-session-hub.exe")
    check("its program: the service may run it, not change it",
          not re.search(r"S-1-5-(80-[\d-]{20,}|32-545|11) .*(Full|Modify|Write)", who), who.replace("\n", "; "))
    check("the doctor: joined, and the helper runs", until(lambda: [x for x, _ in hub_line()] == ["ok"], 30), hub_line())
    code, said = side("app", "join", f"{ADDRESS}:{PORT}", side("invite", "app"), "--name", "laptop").values()
    check("the app joins on its own computer", code == 0, short(said))
    said = side("app", "list")["said"]
    check("it lists this computer: on", bool(re.search(number + r"\s+office\s+on", said)), short(said))

    def session(what, who="office", wanted=r"", first=False):
        got = side("connect", who, USER, PASSWORD, key)
        good = got["desktop"] and re.search(wanted, got.get("way", ""))
        check(what, good, got.get("way") if good else got)
        if first:
            check("the first time it asks about the key, and shows the one that join showed", got.get("asked"))
        return bool(got["desktop"])

    section("a desktop by name and by ID")
    if session("by name: a desktop", first=True):
        calls = ps("Get-NetTCPConnection -LocalPort 3388 -State Established -ErrorAction SilentlyContinue | ForEach-Object { $_.RemoteAddress }")
        check("the server sees an address of the device's own, never 127.0.0.1",
              calls and all(a.startswith("127.77.") for a in calls.split()), calls.replace("\n", " "))
        ps("Set-Clipboard -Value 'from Windows: äé 你好'")
        check("copied here, pasted there", until(lambda: side("clipboard") == "from Windows: äé 你好", 20), side("clipboard"))
        side("copied", "from the app: öß こんにちは")
        here = lambda: ps("[Console]::OutputEncoding = [Text.Encoding]::UTF8; Get-Clipboard -Raw")
        check("copied there, pasted here", until(lambda: here() == "from the app: öß こんにちは", 20), here())
    session("by ID: a desktop, directly over UDP, with no firewall rule", number, "directly, over UDP")

    section("the other ways")
    side("way", "hub")
    session("no direct line: a desktop through the hub", "office", "through the hub, over UDP")
    side("disconnect")
    was = known()
    side("way", "tcp")
    check("no UDP at all: the computer is on the hub again over TCP", until(lambda: known() > was, 120))
    session("and a desktop over TCP", "office", "over TCP")
    side("disconnect")
    side("way", "open")

    section("restarts")
    if session("a desktop"):
        was = known()
        side("stop-hub")
        time.sleep(2)
        check("the hub stopped and started", side("start-hub") == "ok")
        check("this computer comes back by itself", until(lambda: known() > was, 90))
        session("a desktop again")
    side("disconnect")
    before, was = service()["ProcessId"], known()
    sh("taskkill", "/F", "/PID", str(before))
    good = until(lambda: runs() and service()["ProcessId"] not in (0, before), 40)
    check("the helper killed: Windows starts it again", good, f"{before} -> {service().get('ProcessId')}")
    # not by the hub's list: to the hub the killed one is there until it has been silent for a while, and the new one waits
    began = time.monotonic()
    check("and it is on the hub", until(lambda: known() > was, 60), f"{time.monotonic() - began:.0f} s later")
    session("a desktop after that")
    side("disconnect")
    sh("sc.exe", "stop", SERVICE)
    until(lambda: not runs(), 20)
    line = hub_line()
    check("stopped by hand: the doctor says so, and how to start it", line and line[0][0] != "ok", line)
    time.sleep(8)
    check("and it stays stopped", not runs())
    sh("sc.exe", "start", SERVICE)

    section("an update, and back")
    before = service().get("ProcessId")
    python = str(Path(TOOL).parent / "python.exe")
    code, said = sh(python, "-c", "from rdp_kit_server import hub; hub.follow('service')")
    check("the server was updated: the helper's service restarts with the new program",
          code == 0 and until(runs, 20) and service()["ProcessId"] != before, short(said) or service())
    program = FILES / "server" / "freerdp-session-hub.exe"
    program.rename(program.with_suffix(".away"))
    code, said = sh(python, "-c", "from rdp_kit_server import hub; hub.follow('service')")
    check("a version without the hub: the helper stops, in words", code == 0 and not runs() and said, short(said))
    program.with_suffix(".away").rename(program)
    sh(python, "-c", "from rdp_kit_server import hub; hub.follow('service')")
    check("and with the next version it is back", until(runs, 20) and until(lambda: re.search(r"office\s+on", side("app", "list")["said"]), 60))
    session("a desktop after the update")
    side("disconnect")

    section("removed, and back with a new code")
    side("remove", "office")
    gone = lambda: any("no longer knows" in text for _, text in hub_line())
    check("the hub removed this computer: the doctor says so", until(gone, 60), hub_line())
    code, said = tool("hub", "leave")
    check("leave: no service, the key stays", code == 0 and not service() and (DATA / "line.key").is_file(), short(said))
    code, said = tool("hub", "join", f"{ADDRESS}:{PORT}", side("invite", "computer"), "--name", "office", name="join-again")
    check("joined again: the same ID, the same key", code == 0 and number in said and key in said, short(said))
    session("a desktop, and the app does not ask about the key")

    section("uninstall")
    side("disconnect")
    code, said = tool("uninstall")
    time.sleep(2)
    left = [str(p) for p in (FILES, Path(os.environ["ProgramData"]) / "rdp-kit-server") if p.exists()]
    check("uninstall: no service, no folder, no helper left", code == 0 and not service() and not left and helpers() == "0",
          f"exit {code}; {left}; {helpers()} helpers; {short(said)}")
    rules = ps("@(Get-NetFirewallApplicationFilter | Where-Object { $_.Program -like '*freerdp-session-hub*' }).Count")
    check("and no firewall rule was made for the helper", rules == "0", rules)


def log():
    try:
        (OUT / "helper-log.txt").write_bytes((DATA / "log.txt").read_bytes())
    except OSError:
        pass


def late():
    print("FAIL  25 minutes are over", flush=True)
    log()
    os._exit(1)


watch = threading.Timer(25 * 60, late)
watch.daemon = True
watch.start()
try:
    main()
except Exception as e:
    failed += 1
    print(f"FAIL  the test itself: {type(e).__name__}: {e}", flush=True)
log()
print(f"== {'all green' if not failed else f'{failed} FAILED'}", flush=True)
sys.stdout.flush()
os._exit(failed != 0)
