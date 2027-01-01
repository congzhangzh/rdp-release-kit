"""This Mac IS the session hub: in a terminal first, then `rdp-kit-server hub install`. The computer that is reached and the app are on the
same Mac, as in mac.py, which says what a runner can't do. Only on a GitHub runner, which is thrown away.

    host_mac.py <rdp-kit-server of a venv> <rdp-kit-client of a venv> <out dir> <address of this Mac>"""

import os
import plistlib
import re
import signal
import socket
import subprocess
import sys
import time
from pathlib import Path

from common import ENV, Side, check, code_in, info, out_folder, run, section, sh, short, until

TOOL, APP, OUT, ADDRESS = sys.argv[1:]
OUT = out_folder(OUT)
PYTHON = str(Path(TOOL).parent / "python")
SIDE = Path("/tmp/hh")  # short: the app's own socket is in it
OPT = Path("/Library/Application Support/rdp-kit-session-hub")
DATA = OPT / "data"
PROGRAM = OPT / "freerdp-session-hub"
LABEL = "io.github.congzhangzh.rdp-kit-session-hub"
PLIST = Path(f"/Library/LaunchDaemons/{LABEL}.plist")
ACCOUNT = "_rdpkitsessionhub"
SERVER = Path("/Applications/FreeRDP-Shadow.app/Contents/MacOS")
BUNDLED = SERVER / "freerdp-session-hub"
HELPER_LOG = "/Library/Application Support/rdp-kit-server/hub/log.txt"
DAEMON = Path("/Library/LaunchDaemons/io.github.congzhangzh.freerdp-shadow.daemon.plist")
FIREWALL = "/usr/libexec/ApplicationFirewall/socketfilterfw"
started = []


def tool(*args):
    code, said = sh(TOOL, *args)
    with open(OUT / "commands.txt", "a", encoding="utf-8") as f:
        f.write(f"> {' '.join(args)}\nexit {code}\n{said}\n\n")
    return code, said


def inside(what, *sudo):
    return sh(*sudo, PYTHON, "-c", f"from rdp_kit_server import hub, hub_service, hub_macos; {what}")


def hubs():
    """(process, its user, its command) of every process in the hub's own role"""
    lines = [(line.split(None, 2) + ["", ""])[:3] for line in sh("ps", "-axww", "-o", "pid=,user=,command=")[1].splitlines()]
    return [x for x in lines if re.search(r"/freerdp-session-hub .*\bhub /", x[2]) and not x[2].startswith("sudo")]


def pid():
    return next((p for p, _, command in hubs() if command.startswith(str(PROGRAM))), "")


def log():
    return sh("sudo", "cat", str(OPT / "log.txt"))[1]


def known():
    return sh("sudo", "cat", HELPER_LOG)[1].count("the hub knows this device")


def accounts():
    return [f"{kind}/{n}" for kind in ("Users", "Groups") for n in sh("dscl", ".", "-list", f"/{kind}")[1].split() if n == ACCOUNT]


def allowed():
    """in the firewall's own list; --getappblocked says "permitted" of a program that isn't there too"""
    return bool(re.match(r"\s*\(\s*allow", sh("sudo", FIREWALL, "--listapps")[1].partition(str(PROGRAM))[2], re.IGNORECASE))


def firewall_says(when):
    """macOS' own words, for the one who reads this"""
    for who in ([], ["sudo"]):
        code, said = sh(*who, FIREWALL, "--listapps")
        where = said.find(str(PROGRAM))
        info(f"{when}, the list{' for root' if who else ''}: exit {code}, {len(said.splitlines())} lines, "
             f"{'ours: ' + repr(said[where - 6:where + len(str(PROGRAM)) + 60]) if where >= 0 else 'not ours: ' + repr(said[:160])}")
    info(f"{when}, --getappblocked: {sh(FIREWALL, '--getappblocked', str(PROGRAM))}")


def desktop():
    """no password, and the picture's agent under this script's right to record the screen: mac.py"""
    plist = plistlib.loads(DAEMON.read_bytes())
    plist["ProgramArguments"].append("-auth")
    (OUT / "daemon.plist").write_bytes(plistlib.dumps(plist))
    sh("sudo", "launchctl", "bootout", "system/" + plist["Label"])
    time.sleep(3)
    sh("sudo", "install", "-o", "root", "-g", "wheel", "-m", "644", str(OUT / "daemon.plist"), str(DAEMON))
    info(f"the server with -auth: {sh('sudo', 'launchctl', 'bootstrap', 'system', str(DAEMON))}")
    sh("sudo", "launchctl", "bootout", f"gui/{os.getuid()}/io.github.congzhangzh.freerdp-shadow.agent")
    with open(OUT / "agent.log", "ab") as f:
        started.append(subprocess.Popen([str(SERVER / "freerdp-shadow-agent"), "io.github.congzhangzh.freerdp-shadow"],
                                        stdout=f, stderr=f, stdin=subprocess.DEVNULL, env={**ENV, "WLOG_LEVEL": "INFO"}))
    time.sleep(4)


def main():
    section("the desktop server of this Mac")
    code, said = tool("install")
    if not check("install", code == 0, short(said)):
        return
    desktop()
    SIDE.mkdir(mode=0o700, exist_ok=True)
    here = str(Path(__file__).resolve().parent / "side.py")
    side = Side([sys.executable, "-B", here, str(SIDE), ADDRESS, "3395"], APP_PROGRAM=APP, HUB_ELSEWHERE="1")

    section("a hub in a terminal")
    check("status: none is installed", tool("hub", "status")[0] == 4)
    with open(OUT / "terminal.txt", "wb") as f:
        terminal = subprocess.Popen([TOOL, "hub"], stdout=f, stderr=f, stdin=subprocess.DEVNULL, env=ENV)
    said = lambda: (OUT / "terminal.txt").read_text("utf-8", "replace")
    if not check("it runs", until(lambda: "hub: ready" in said(), 20) and terminal.poll() is None, short(said())):
        return
    code, said2 = tool("hub", "invite", "computer")
    code, said2 = tool("hub", "join", ADDRESS, code_in(said2), "--name", "office")
    found = re.search(r"office \((\d{3} \d{3} \d{3})\)", said2)
    key = re.search(r"\b([0-9a-f]{64})\b", said2)
    if not check("this Mac joins its own hub", code == 0 and found and key, short(said2)):
        return
    number, key = found[1], key[1]
    code, said2 = tool("hub", "install")
    check("install beside it: refused, in words", code == 2 and "runs in a terminal" in said2 and not OPT.exists() and not accounts(), short(said2))
    terminal.send_signal(signal.SIGINT)
    check("Ctrl-C: the hub ends, and nothing of it is left running", until(lambda: terminal.poll() is not None and not hubs(), 15), hubs())

    section("a port that somebody has")
    for kind, word in ((socket.SOCK_STREAM, "TCP"), (socket.SOCK_DGRAM, "UDP")):
        with socket.socket(socket.AF_INET, kind) as s:
            s.bind(("0.0.0.0", 3399))
            if kind == socket.SOCK_STREAM:
                s.listen()
            code, said2 = tool("hub", "install", "--port", "3399")
            check(f"{word}: refused, in words, and nothing is made", code == 2 and "in use" in said2 and not OPT.exists() and not accounts(), short(said2))
        if OPT.exists():  # what comes next needs a computer without one
            sh("sudo", PYTHON, "-m", "rdp_kit_server", "_hub", "service", "uninstall", "--drop")

    section("install")
    was = known()
    code, said2 = tool("hub", "install", "--address", ADDRESS)
    info(short(said2, 14))
    if not check("the hub is a LaunchDaemon", code == 0 and pid(), f"{short(said2)} {short(log())}"):
        return
    user = [u for _, u, command in hubs() if command.startswith(str(PROGRAM))]
    check("with an account of its own, not root", user and user[0].startswith("_rdpkit"), user)
    about = sh("dscl", ".", "-read", f"/Users/{ACCOUNT}")[1]
    check("the account: hidden, no shell, no home; and a group", accounts() == [f"Users/{ACCOUNT}", f"Groups/{ACCOUNT}"] and all(
        re.search(w, about) for w in (r"IsHidden: 1", r"UserShell: /usr/bin/false", r"NFSHomeDirectory: /var/empty")), " ".join(about.split())[-400:])
    rights = sh("sudo", "stat", "-f", "%Sp %Su %Sg %N", str(DATA), str(DATA / "line.key"), str(DATA / "devices"))[1]
    check("its folder, key and list are its own only", len(re.findall(rf"^[d-]rw[x-]------ {ACCOUNT} ", rights, re.M)) == 3, rights)
    rights = sh("stat", "-f", "%Sp %Su %Sg %N", str(OPT), str(PROGRAM))[1]
    check("its program is root's, and only root changes it", len(re.findall(r"^[d-]rwx.-..-. root ", rights, re.M)) == 2, rights)
    seen = sh("sudo", "-u", "nobody", "/bin/sh", "-c", f"ls '{OPT}'; ls '{DATA}'; cat '{DATA}/line.key'", cwd="/")[1]
    check("another person here sees the folder, and gets neither into it nor at the key",
          re.search(r"^data$", seen, re.M) and seen.count("Permission denied") == 2 and "PRIVATE" not in seen, seen.replace("\n", "; "))
    code, said2 = sh("codesign", "--verify", "--strict", "--verbose=2", str(PROGRAM))
    info(f"the signature of the copy outside the app: exit {code}: {short(said2)}")
    check("this Mac is back in the hub without a new code", until(lambda: known() > was, 60))
    code, said2 = sh("sudo", TOOL, "hub", "status")
    check("status: on, and the computer is connected", code == 0 and re.search(r"office\b.*\bconnected", said2) and "not connected" not in said2, short(said2))

    section("the firewall")
    before = sh("sudo", FIREWALL, "--getglobalstate")[1]
    info(f"before: {before}")
    sh("sudo", FIREWALL, "--setglobalstate", "on")
    firewall_says("on, nothing opened")
    code, said2 = tool("hub", "status")
    check("on, and nothing opened: status says so", "nothing was opened in it" in said2 and not allowed(), short(said2, 6))
    was = pid()
    code, said2 = tool("hub", "install", "--open-firewall")
    check("--open-firewall: the hub's program is let in, and it says so", code == 0 and allowed() and "now lets other devices in" in said2, short(said2, 6))
    firewall_says("opened")
    check("and the hub did not start again for it", pid() == was)
    check("status no longer says it", "nothing was opened in it" not in tool("hub", "status")[1])

    section("a desktop through this hub")
    code, said2 = side("app", "join", ADDRESS, code_in(sh("sudo", TOOL, "hub", "invite", "app")[1]), "--name", "laptop").values()
    check("the app joins", code == 0, short(said2))

    def session(what, who="office"):
        got = side("connect", who, "tester", "test", key)
        return check(what, got["desktop"], got.get("way") if got["desktop"] else got)

    session("by name: a desktop")
    session("by ID: a desktop", number)
    side("disconnect")

    section("restarts")
    was, before = known(), pid()
    sh("sudo", "kill", "-9", before)
    check("killed: macOS starts it again", until(lambda: pid() not in ("", before), 40), f"{before} -> {pid()}")
    check("and the computer comes back", until(lambda: known() > was, 90))
    sh("sudo", "launchctl", "bootout", f"system/{LABEL}")
    until(lambda: not pid(), 20)
    code, said2 = tool("hub", "status")
    fix = re.search(r"To start it: (.*?); its log", said2)
    check("stopped by hand: status says OFF and how to start it", code == 3 and fix, short(said2))
    was = known()
    sh("bash", "-c", fix[1] if fix else "false")
    check("that starts it, and the computer comes back", until(pid, 20) and until(lambda: known() > was, 90))
    session("a desktop again")
    side("disconnect")

    section("an update, and one that fails")
    follow = lambda: inside("hub.service_follows('daemon')", "sudo")
    sh("sudo", "cp", "-p", str(BUNDLED), str(SIDE / "good"))
    sh("sudo", "cp", str(BUNDLED), str(SIDE / "newer"))
    sh("sudo", "codesign", "--force", "-s", "-", "-i", "test.newer", str(SIDE / "newer"))  # another file, and it runs
    # a new file each time: this Mac's helper runs out of the old one, and macOS ends a program whose file is written to
    sh("sudo", "sh", "-c", f"rm '{BUNDLED}'; cp '{SIDE}/newer' '{BUNDLED}'")
    was, before = known(), pid()
    same = lambda a, b: sh("sudo", "cmp", str(a), str(b))[0] == 0
    check("(the newer one is another file)", not same(SIDE / "newer", SIDE / "good"))
    code, said2 = follow()
    check("a newer server: the hub runs its program", code == 0 and pid() not in ("", before) and same(PROGRAM, SIDE / "newer"), short(said2))
    check("and the computer comes back", until(lambda: known() > was, 90))
    sh("sudo", "sh", "-c", f"rm '{BUNDLED}'; printf 'no program' > '{BUNDLED}'; chmod 755 '{BUNDLED}'")
    code, said2 = follow()
    check("one that can't run: the hub from before is back, in words", "stays at version" in said2 and pid() and same(PROGRAM, SIDE / "newer"), short(said2, 8))
    sh("sudo", "sh", "-c", f"rm '{BUNDLED}'; cp -p '{SIDE}/good' '{BUNDLED}'")
    code, said2 = follow()
    check("and back to the first", pid() and same(PROGRAM, SIDE / "good"), short(said2))
    check("still let in by the firewall", allowed())

    section("who goes, and who stays")
    code, said2 = sh("sudo", TOOL, "hub", "remove", "laptop")
    check("remove: the app is out", code == 0 and until(lambda: side("app", "list")["code"] != 0, 10), short(said2))
    (OUT / "hub.log").write_text(log(), "utf-8")
    left = lambda: [str(p) for p in (PLIST,) if p.exists()] + accounts() + [x[2] for x in hubs()] + (["the firewall"] if allowed() else [])
    code, said2 = tool("hub", "uninstall")
    time.sleep(1)
    files = sh("sudo", "ls", "-ln", str(DATA))[1]
    check("uninstall: no daemon, no account, no group, no rule", code == 0 and not left() and os.listdir(OPT) == ["data"], f"{left()} {os.listdir(OPT)} {short(said2)}")
    check("key and list stay, root's", all(re.search(rf"^-rw------- +1 0 .* {n}$", files, re.M) for n in ("line.key", "line.crt", "devices")), files)
    firewall_says("after uninstall")
    was = known()
    code, said2 = tool("hub", "install")
    check("installed again, not opened: it says so", code == 0 and "nothing was opened in it" in said2, short(said2, 12))
    info(f"and the firewall keeps even this Mac itself out: {not until(lambda: known() > was, 45)}")
    was = known()
    code, said2 = tool("hub", "install", "--open-firewall")
    check("opened: the computer is back, and needs no new code", code == 0 and until(lambda: known() > was, 90), short(said2))
    code, said2 = tool("uninstall")
    check("the desktop server's uninstall leaves the hub", code == 0 and pid() and not BUNDLED.exists(), short(said2))
    code, said2 = sh("sudo", PYTHON, "-m", "rdp_kit_server", "_hub", "service", "uninstall", "--drop")
    time.sleep(1)
    check("uninstall with key and list: nothing is left", code == 0 and not left() and not OPT.exists(), f"{left()} {OPT.exists()} {short(said2)}")
    sh("sudo", FIREWALL, "--setglobalstate", "off")
    side.end()


def last():
    if OPT.exists():
        (OUT / "hub.log").write_text(log(), "utf-8")
    for p in started:
        p.kill()


run(main, last)
