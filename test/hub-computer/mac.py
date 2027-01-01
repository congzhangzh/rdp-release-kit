"""This Mac behind a session hub, as a person makes it so: `rdp-kit-server install`, `hub join`, and then the app reaches
its desktop by ID. Only on a GitHub runner, which is thrown away. The hub and the app run on the same Mac.

    mac.py <rdp-kit-server of a venv> <rdp-kit-client of a venv> <out dir> <address of the hub> <port>

Two things a runner can't do, so they are done by hand here: its account has no known password (the server gets -auth),
and only what this script starts may record the screen (the server's agent is started from here, test/mac-daemon.sh)."""

import json
import os
import plistlib
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

TOOL, APP, OUT, ADDRESS, PORT = sys.argv[1:]
OUT = Path(OUT).resolve()
OUT.mkdir(parents=True, exist_ok=True)
SIDE = Path("/tmp/hc")  # short: the app's own socket is in it
BASE = Path("/Library/Application Support/rdp-kit-server")
DATA = BASE / "hub/data"
LABEL = "io.github.congzhangzh.rdp-kit-hub"
SERVER = Path("/Applications/FreeRDP-Shadow.app/Contents/MacOS")
DAEMON = Path("/Library/LaunchDaemons/io.github.congzhangzh.freerdp-shadow.daemon.plist")
ACCOUNT = "_rdpkithub"
ENV = {**os.environ, "PYTHONUTF8": "1", "NO_COLOR": "1"}
EIGHT = {f"127.77.0.{n}" for n in range(1, 9)}
sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # a runner's own is not
failed = 0
started = []


def check(what, good, more=""):
    global failed
    failed += not good
    print(f"{'PASS' if good else 'FAIL'}  {what}{f'  ({more})' if more != '' else ''}", flush=True)
    return good


def section(name):
    print(f"== {name}", flush=True)


def until(true, seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if true():
            return True
        time.sleep(0.5)
    return False


def sh(*command, seconds=180):
    done = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace", timeout=seconds, env=ENV,
                          stdin=subprocess.DEVNULL)
    return done.returncode, (done.stdout + done.stderr).strip()


def tool(*args, name=None):
    code, said = sh(TOOL, *args, seconds=400)
    (OUT / f"{name or '-'.join(args[:2])}.txt").write_text(f"exit {code}\n{said}\n", "utf-8")
    return code, said


def short(said, lines=4):
    return " / ".join(x.strip() for x in said.splitlines()[-lines:])[-700:]


class Side:
    def __init__(self):
        here = Path(__file__).resolve().parent
        self.p = subprocess.Popen([sys.executable, "-B", str(here / "side.py"), str(SIDE), ADDRESS, PORT], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, encoding="utf-8",
                                  env={**ENV, "APP_PROGRAM": APP, "HUB_PROGRAM": str(SIDE / "hub-program")})
        first = self.p.stdout.readline().strip()
        if first != "READY":
            print("FAIL  the other side (hub, app) is up:", first, flush=True)
            sys.exit(1)

    def __call__(self, *words):
        self.p.stdin.write(json.dumps(words) + "\n")
        self.p.stdin.flush()
        return json.loads(self.p.stdout.readline())


def helper():
    """(process, its user) of the helper, or ("", "")"""
    for line in sh("ps", "-axww", "-o", "pid=,user=,command=")[1].splitlines():
        pid, user, command = (line.split(None, 2) + ["", ""])[:3]
        if command.startswith(str(SERVER / "freerdp-session-hub")) and " computer " in command:
            return pid, user
    return "", ""


def addresses():
    return set(re.findall(r"inet (127\.77\.\S+)", sh("ifconfig", "lo0")[1]))


def hub_line():
    """what the doctor says about the hub; as root, who may read the helper's log"""
    said = json.loads(subprocess.run(["sudo", TOOL, "doctor", "--json"], capture_output=True, text=True, env=ENV).stdout)
    return [(c["status"], c["text"]) for c in said["checks"] if c["id"] == "hub"]


def log():
    return sh("sudo", "cat", str(DATA.parent / "log.txt"))[1]


def known():
    return log().count("the hub knows this device")


def follow():
    return sh("sudo", str(Path(TOOL).parent / "python"), "-c", "from rdp_kit_server import hub; hub.follow('daemon')")


def what_is_left():
    left = [str(p) for p in (BASE, SERVER.parent.parent) if p.exists()]
    left += [p.name for p in Path("/Library/LaunchDaemons").glob("io.github.congzhangzh.*")]
    left += sorted(addresses()) + [f"process {p}" for p in helper() if p]
    for kind in ("Users", "Groups"):
        left += [f"{kind}/{n}" for n in sh("dscl", ".", "-list", f"/{kind}")[1].split() if n == ACCOUNT]
    return left


def desktop():
    """no password, and the picture's agent under this script's right to record the screen"""
    plist = plistlib.loads(DAEMON.read_bytes())
    if "-auth" not in plist["ProgramArguments"]:
        plist["ProgramArguments"].append("-auth")
        (OUT / "daemon.plist").write_bytes(plistlib.dumps(plist))
        sh("sudo", "launchctl", "bootout", "system/" + plist["Label"])
        time.sleep(3)
        sh("sudo", "install", "-o", "root", "-g", "wheel", "-m", "644", str(OUT / "daemon.plist"), str(DAEMON))
        print("INFO  the server with -auth:", sh("sudo", "launchctl", "bootstrap", "system", str(DAEMON)), flush=True)
    sh("sudo", "launchctl", "bootout", f"gui/{os.getuid()}/io.github.congzhangzh.freerdp-shadow.agent")
    with open(OUT / "agent.log", "ab") as f:
        started.append(subprocess.Popen([str(SERVER / "freerdp-shadow-agent"), "io.github.congzhangzh.freerdp-shadow"],
                                        stdout=f, stderr=f, stdin=subprocess.DEVNULL, env={**ENV, "WLOG_LEVEL": "INFO"}))
    time.sleep(4)


def main():
    section("the server, and a hub that says no")
    code, said = tool("install")
    if not check("install: the desktop server runs", code == 0, short(said)):
        return
    if not check("the helper came with it", (SERVER / "freerdp-session-hub").is_file()):
        return
    SIDE.mkdir(mode=0o700, exist_ok=True)
    sh("cp", str(SERVER / "freerdp-session-hub"), str(SIDE / "hub-program"))
    side = Side()
    desktop()
    wrong = side("invite", "computer")
    wrong = ("0" if wrong[0] != "0" else "1") + wrong[1:]
    code, said = tool("hub", "join", f"{ADDRESS}:{PORT}", wrong, name="join-wrong")
    check("a wrong code: refused, in words", code not in (0, None), short(said))
    left = [x for x in what_is_left() if not x.startswith(("/", "io.github.congzhangzh.freerdp-shadow"))]
    check("and nothing is left: no daemon, no account, no address", not left and not DATA.parent.exists(), left)

    section("join")
    code, said = tool("hub", "join", f"{ADDRESS}:{PORT}", side("invite", "computer"), "--name", "office")
    found = re.search(r"office \((\d{3} \d{3} \d{3})\)", said)
    key = re.search(r"\b([0-9a-f]{64})\b", said)
    if not check("join: in the hub, its ID and key are shown", code == 0 and found and key, short(said, 8)):
        print(log()[-2000:])
        return
    number, key = found[1], key[1]
    pid, user = helper()
    check("the helper runs with an account of its own, not as root", pid and user.startswith("_rdpkit"), (pid, user))
    about = sh("dscl", ".", "-read", f"/Users/{ACCOUNT}")[1]
    check("the account: hidden, no shell, no home", all(re.search(w, about) for w in (
        r"IsHidden: 1", r"UserShell: /usr/bin/false", r"NFSHomeDirectory: /var/empty")), " ".join(about.split())[-500:])
    rights = sh("sudo", "stat", "-f", "%Sp %Su %Sg %N", str(DATA), str(DATA / "line.key"))[1]
    check("its folder and key are its own only", len(re.findall(rf"^[d-]rw[x-]------ {ACCOUNT} ", rights, re.M)) == 2, rights)
    check("this Mac has the eight addresses", addresses() == EIGHT, sorted(addresses()))
    check("the doctor: joined, and the helper runs", until(lambda: [x for x, _ in hub_line()] == ["ok"], 30), hub_line())
    code, said = side("app", "join", f"{ADDRESS}:{PORT}", side("invite", "app"), "--name", "laptop").values()
    check("the app joins", code == 0, short(said))
    on = lambda: re.search(number + r"\s+office\s+on", side("app", "list")["said"])
    check("it lists this computer: on", until(on, 20))

    def session(what, who="office", first=False):
        got = side("connect", who, "tester", "test", key)
        check(what, got["desktop"], got.get("way") if got["desktop"] else got)
        if first:
            check("the first time it asks about the key, and shows the one that join showed", got.get("asked"))
        return bool(got["desktop"])

    section("a desktop by name and by ID")
    if session("by name: a desktop", first=True):
        calls = re.findall(r"(127\.\S+)\.\d+\s+127\.0\.0\.1\.3388\s+ESTABLISHED", sh("netstat", "-an", "-p", "tcp")[1])
        check("the server sees an address of the device's own, never 127.0.0.1", calls and set(calls) <= EIGHT, calls)
    session("by ID: a desktop", number)
    side("disconnect")

    section("restarts")
    if session("a desktop"):
        was = known()
        side("stop-hub")
        time.sleep(2)
        check("the hub stopped and started", side("start-hub") == "ok")
        check("this computer comes back by itself", until(lambda: known() > was, 90))
        session("a desktop again")
    side("disconnect")
    before, was = helper()[0], known()
    sh("sudo", "kill", "-9", before)
    check("the helper killed: macOS starts it again", until(lambda: helper()[0] not in ("", before), 40), f"{before} -> {helper()[0]}")
    check("and it is on the hub", until(lambda: known() > was, 60))
    for address in sorted(EIGHT):
        sh("sudo", "ifconfig", "lo0", "-alias", address)
    got = side("connect", "office", "tester", "test", key)
    check("without its addresses: nobody gets in, and the log says why",
          not got["desktop"] and "this computer has no address 127.77.0." in log(), short(log(), 3))
    side("disconnect")
    sh("sudo", "launchctl", "kickstart", f"system/{LABEL}.addresses")
    check("they come back as after a start of the Mac", until(lambda: addresses() == EIGHT, 10), sorted(addresses()))
    session("a desktop after that")
    side("disconnect")
    sh("sudo", "launchctl", "bootout", f"system/{LABEL}")
    until(lambda: not helper()[0], 20)
    fix = json.loads(sh(TOOL, "doctor", "--json")[1])["checks"]
    fix = [c for c in fix if c["id"] == "hub"][0]
    check("stopped by hand: the doctor says so", fix["status"] != "ok", fix)
    sh("bash", "-c", fix["fix"])
    check("and what it says to do starts it again", until(lambda: helper()[0], 20))

    section("an update, and back")
    before, was = helper()[0], known()
    code, said = follow()
    check("the server was updated: the helper restarts", code == 0 and helper()[0] not in ("", before), short(said))
    check("still the eight addresses", addresses() == EIGHT)
    program, away = str(SERVER / "freerdp-session-hub"), "/tmp/hc/away"
    sh("sudo", "mv", program, away)
    code, said = follow()
    check("a version without the hub: the helper stops, in words", code == 0 and not helper()[0] and said, short(said))
    sh("sudo", "mv", away, program)
    was = known()
    follow()
    check("and with the next version it is back", until(lambda: helper()[0] and known() > was, 60))
    session("a desktop after the update")
    side("disconnect")

    section("removed, and back with a new code")
    side("remove", "office")
    gone = lambda: any("no longer knows" in text for _, text in hub_line())
    check("the hub removed this computer: the doctor says so", until(gone, 60), hub_line())
    code, said = tool("hub", "leave")
    left = [x for x in what_is_left() if not x.startswith(("/", "io.github.congzhangzh.freerdp-shadow"))]
    files = sh("sudo", "ls", "-ln", str(DATA))[1]
    check("leave: no daemon, no account, no address", code == 0 and not left, f"{left} {short(said)}")
    check("and the key stays, root's", len(re.findall(r"^-rw------- +1 0 .*line\.(?:key|crt)$", files, re.M)) == 2 and files.count("\n") == 2, files)
    code, said = tool("hub", "join", f"{ADDRESS}:{PORT}", side("invite", "computer"), "--name", "office", name="join-again")
    check("joined again: the same ID, the same key", code == 0 and number in said and key in said, short(said))
    session("a desktop, and the app does not ask about the key")

    section("uninstall")
    side("disconnect")
    (OUT / "helper-log.txt").write_text(log(), "utf-8")
    code, said = tool("uninstall")
    time.sleep(2)
    check("uninstall: nothing left", code == 0 and not what_is_left(), f"exit {code}; {what_is_left()}; {short(said)}")
    side.p.stdin.write('["end"]\n')
    side.p.stdin.close()


def late():
    print("FAIL  25 minutes are over", flush=True)
    os._exit(1)


watch = threading.Timer(25 * 60, late)
watch.daemon = True
watch.start()
try:
    main()
except Exception as e:
    failed += 1
    print(f"FAIL  the test itself: {type(e).__name__}: {e}", flush=True)
if DATA.parent.exists():
    (OUT / "helper-log.txt").write_text(log(), "utf-8")
for p in started:
    p.kill()
print(f"== {'all green' if not failed else f'{failed} FAILED'}", flush=True)
sys.stdout.flush()
os._exit(failed != 0)
