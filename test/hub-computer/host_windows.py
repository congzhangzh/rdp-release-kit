"""This Windows computer IS the session hub: in a terminal first, then `rdp-kit-server hub install`. It is also the computer that is
reached; the app is on a Linux machine beside it (WSL). Only on a machine that is thrown away.

    host_windows.py <rdp-kit-server.exe of a venv> <out dir> <this computer's address, as the other machine reaches it> <the command that starts side.py ...>"""

import ctypes
import json
import os
import re
import socket
import subprocess
import sys
from pathlib import Path

from common import Side, check, code_in, info, out_folder, run, section, sh, short, until

TOOL, OUT, ADDRESS, *SIDE = sys.argv[1:]
OUT = out_folder(OUT)
PYTHON = str(Path(TOOL).parent / "python.exe")
FILES = Path(os.environ["ProgramFiles"])
OPT = FILES / "rdp-kit-session-hub"
DATA = OPT / "data"
PROGRAM = OPT / "freerdp-session-hub.exe"
SERVER = FILES / "rdp-kit-server" / "server" / "freerdp-session-hub.exe"
HELPER_LOG = FILES / "rdp-kit-server" / "hub" / "data" / "log.txt"
SERVICE = "rdp-kit-session-hub"
USER, PASSWORD = "kit", "Shadow-7" + os.urandom(6).hex()


def ps(script):
    return sh("pwsh", "-NoProfile", "-Command", script)[1]


def tool(*args, name=None):
    code, said = sh(TOOL, *args)
    with open(OUT / "commands.txt", "a", encoding="utf-8") as f:
        f.write(f"> {' '.join(args)}\nexit {code}\n{said}\n\n")
    return code, said


def inside(what):
    return sh(PYTHON, "-c", f"from rdp_kit_server import hub, hub_service, hub_windows; {what}")


def service():
    said = ps(f"Get-CimInstance Win32_Service -Filter \"Name='{SERVICE}'\" | Select-Object State, ProcessId, StartName, StartMode, PathName"
              " | ConvertTo-Json -Compress")
    return json.loads(said) if said.startswith("{") else {}


def runs():
    return service().get("State") == "Running"


def rights(path):
    return ps(f"(Get-Acl '{path}').Access | ForEach-Object {{ $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value"
              " + ' ' + $_.FileSystemRights + ' ' + $_.IsInherited }")


def ctrl_c(pid):
    """the key itself, in the terminal where that process runs: everything there gets it"""
    return sh(PYTHON, "-c", "import ctypes, time; k = ctypes.windll.kernel32; k.FreeConsole(); assert k.AttachConsole("
              f"{pid}); k.SetConsoleCtrlHandler(None, True); assert k.GenerateConsoleCtrlEvent(0, 0); time.sleep(1)")


def hubs():
    """processes of the program in the hub's own role"""
    return ps("@(Get-CimInstance Win32_Process -Filter \"Name='freerdp-session-hub.exe'\" | Where-Object { $_.CommandLine -match ' hub ' -and "
              "$_.CommandLine -notmatch ' computer ' }).Count")


def as_another(command):
    """what a normal user of this computer gets to see"""
    path = Path(r"C:\Users\Public\another.txt")
    path.unlink(missing_ok=True)
    (path.parent / "another.cmd").write_text(f"@echo off\n({command}) > {path} 2>&1\necho END >> {path}\n", "utf-8")
    said = ps(f"$c = [pscredential]::new(\"$env:COMPUTERNAME\\another\", (ConvertTo-SecureString '{PASSWORD}' -AsPlainText -Force)); "
              r"Start-Process -Credential $c -WorkingDirectory C:\ -FilePath C:\Windows\System32\cmd.exe -ArgumentList '/c C:\Users\Public\another.cmd'")
    text = lambda: path.read_text("utf-8", "replace") if path.exists() else ""
    until(lambda: "END" in text(), 20)
    return text() or said


def known():
    try:
        return HELPER_LOG.read_text("utf-8", "replace").count("the hub knows this device")
    except OSError:
        return 0


def rules():
    return ps(f"Get-NetFirewallRule -DisplayName {SERVICE} -ErrorAction SilentlyContinue | ForEach-Object {{ $f = $_ | Get-NetFirewallPortFilter; "
              "\"$($f.Protocol) $($f.LocalPort) $($_.Profile) $($_.Action)\" }").splitlines()


def main():
    side = Side(SIDE)
    section("the desktop server of this computer")
    secret = f"(ConvertTo-SecureString '{PASSWORD}' -AsPlainText -Force)"
    ps(f"if (Get-LocalUser {USER} -ErrorAction SilentlyContinue) {{ Set-LocalUser {USER} -Password {secret} }} else {{ New-LocalUser {USER} -Password {secret} }}")
    code, said = tool("install")
    if not check("install", code == 0, short(said)):
        return

    section("a hub in a terminal")
    check("status: none is installed", tool("hub", "status")[0] == 4)
    own = Path(inside("print(hub._register())")[1])
    ctypes.windll.kernel32.SetConsoleCtrlHandler(None, False)  # a program started by one that ignores Ctrl-C ignores it too
    with open(OUT / "terminal.txt", "wb") as f:
        terminal = subprocess.Popen([TOOL, "hub"], stdout=f, stderr=f, stdin=subprocess.DEVNULL,
                                    creationflags=subprocess.CREATE_NEW_CONSOLE)
    said = lambda: (OUT / "terminal.txt").read_text("utf-8", "replace")
    if not check("it runs, and the command waits with it", until(lambda: "hub: ready" in said(), 20) and terminal.poll() is None, short(said())):
        return
    me = inside("print(hub_windows.me())")[1].lstrip("*")
    for path in (own, own / "line.key"):
        who = rights(path)
        bad = [r for r in who.splitlines() if not r.startswith(("S-1-5-18 ", "S-1-5-32-544 ", me + " "))]
        check(f"{path.name}: for this person and administrators only, by its own rights", who and not bad, who.replace("\n", "; "))
    code, said2 = tool("hub", "invite", "computer")
    check("invite", code == 0 and code_in(said2), code)
    code, said2 = tool("hub", "join", ADDRESS, code_in(said2), "--name", "office")
    found = re.search(r"office \((\d{3} \d{3} \d{3})\)", said2)
    key = re.search(r"\b([0-9a-f]{64})\b", said2)
    if not check("this computer joins its own hub", code == 0 and found and key, short(said2)):
        return
    number, key = found[1], key[1]
    check("list names it", "office" in tool("hub", "list")[1])
    code, said2 = tool("hub", "install")
    check("install beside it: refused, in words", code == 2 and "runs in a terminal" in said2 and not service() and not OPT.exists(), short(said2))
    code, said2 = tool("hub")
    check("a second one: refused, in words", code == 2 and "runs already" in said2, short(said2))
    there = hubs()
    code, said2 = ctrl_c(terminal.pid)
    check("Ctrl-C in its terminal: the hub ends, and nothing of it is left running",
          there == "1" and until(lambda: hubs() == "0" and terminal.poll() is not None, 15),
          f"{there} before, {hubs()} after, exit {terminal.poll()} {short(said2)} {short(said(), 2)}")

    section("a port that somebody has")
    for kind, word in ((socket.SOCK_STREAM, "TCP"), (socket.SOCK_DGRAM, "UDP")):
        with socket.socket(socket.AF_INET, kind) as s:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)  # the one that would let us in beside it
            s.bind(("0.0.0.0", 3399))
            if kind == socket.SOCK_STREAM:
                s.listen()
            code, said2 = tool("hub", "install", "--port", "3399")
            check(f"{word}: refused, in words, and nothing is made", code == 2 and "in use" in said2 and not service() and not OPT.exists(), short(said2))
        if OPT.exists():  # what comes next needs a computer without one
            sh(PYTHON, "-m", "rdp_kit_server", "_hub", "service", "uninstall", "--drop")

    section("install")
    was = known()
    code, said2 = tool("hub", "install", "--address", ADDRESS)
    info(short(said2, 14))
    if not check("the hub is a service", code == 0 and runs(), short(said2)):
        return
    s = service()
    check("with an account of its own, and it starts with Windows", s["StartName"].lower() == rf"nt service\{SERVICE}" and s["StartMode"] == "Auto", s)
    for path in (DATA, DATA / "line.key", DATA / "devices"):
        who = rights(path)
        bad = [r for r in who.splitlines() if not re.match(r"S-1-5-(18|32-544|80-[\d-]+) ", r)]
        check(f"{path.name}: for the service and administrators only", who and not bad, who.replace("\n", "; "))
    who = rights(PROGRAM)
    check("its program: the service may run it, not change it",
          not re.search(r"S-1-5-(80-[\d-]{20,}|32-545|11) .*(Full|Modify|Write)", who), who.replace("\n", "; "))
    who = sh("icacls.exe", str(DATA))[1]
    info(who.replace("\n", "; "))
    info("another user: " + ps(f"New-LocalUser another -Password {secret} | Out-Null; Add-LocalGroupMember -SID S-1-5-32-545 -Member another; "
                               "(Get-LocalUser another).Enabled"))
    seen = as_another(f'whoami & dir /b "{OPT}" & dir /b "{DATA}" & type "{DATA}\\line.key" & type "{DATA}\\devices"')
    check("another person here sees the folder, and gets neither into it nor at the key",
          "another" in seen and re.search(r"^data\s*$", seen, re.M) and "line.crt" not in seen and "PRIVATE" not in seen
          and seen.count("denied") >= 2, seen.replace("\n", "; "))
    check("the computer that had joined is back without a new code", until(lambda: known() > was, 60))
    code, said2 = tool("hub", "status")
    check("status: on, and the computer is connected", code == 0 and re.search(r"office\b.*\bconnected", said2) and "not connected" not in said2, short(said2))
    check("and it says that nobody reaches the hub yet", "can't reach this hub yet" in said2, short(said2, 6))

    section("the firewall")
    check("no rule without a yes, and the exact command is shown", not rules() and "advfirewall" in (OUT / "commands.txt").read_text("utf-8"), rules())
    invited = code_in(tool("hub", "invite", "app")[1])
    check("without one nobody gets in from another machine", side("app", "join", ADDRESS, invited, "--name", "laptop")["code"] != 0)
    pid = service()["ProcessId"]
    code, said2 = tool("hub", "install", "--open-firewall")
    check("--open-firewall: one rule for UDP and one for TCP, private and domain only", code == 0 and len(rules()) == 2 and
          all(re.fullmatch(r"(UDP|TCP) 3395 (Domain, Private|Private, Domain) Allow", r) for r in rules()), rules())
    check("and what it says", "firewall now lets other devices in to port 3395" in said2, short(said2, 6))
    said2 = tool("hub", "status")[1]
    check("status no longer says that it is closed", "can't reach this hub yet" not in said2, short(said2, 6))
    check("and the hub did not start again for it", service()["ProcessId"] == pid)
    info("the networks here: " + ps("Get-NetConnectionProfile | ForEach-Object { \"$($_.InterfaceAlias) $($_.NetworkCategory)\" }").replace("\n", ", "))
    got = side("app", "join", ADDRESS, invited, "--name", "laptop")
    info(f"over WSL's network, which has no category, with the rule as it is: {'in' if got['code'] == 0 else 'kept out'}")
    ps(f"Set-NetFirewallRule -DisplayName {SERVICE} -Profile Any")  # from here on it stands for a private network
    if got["code"] != 0:
        got = side("app", "join", ADDRESS, code_in(tool("hub", "invite", "app")[1]), "--name", "laptop")
    if not check("with the rule the app joins from another machine", got["code"] == 0, short(got["said"])):
        return
    said2 = side("app", "list")["said"]
    check("and sees the computer: on", bool(re.search(number + r"\s+office\s+on", said2)), short(said2))

    def session(what, wanted="", who="office"):
        got = side("connect", who, USER, PASSWORD, key)
        good = bool(got["desktop"] and re.search(wanted, got.get("way", "")))
        check(what, good, got.get("way") if good else got)
        return good

    section("desktops through this hub")
    session("by name: a desktop")
    side("way", "hub")
    session("no direct line: a desktop through the hub", "through the hub, over UDP", number)
    side("disconnect")
    side("way", "tcp")
    session("no UDP at all: a desktop over TCP", "over TCP")
    side("disconnect")
    side("way", "open")

    section("restarts")
    was = known()
    sh("sc.exe", "stop", SERVICE)
    until(lambda: not runs(), 20)
    code, said2 = tool("hub", "status")
    check("stopped by hand: status says OFF and how to start it", code == 3 and "sc.exe start" in said2, short(said2))
    sh("sc.exe", "start", SERVICE)
    check("started: the computer comes back by itself", until(runs, 20) and until(lambda: known() > was, 90))
    before, was = service()["ProcessId"], known()
    sh("taskkill", "/F", "/PID", str(before))
    check("killed: Windows starts it again", until(lambda: runs() and service()["ProcessId"] not in (0, before), 40), f"{before} -> {service().get('ProcessId')}")
    check("and the computer comes back", until(lambda: known() > was, 90))
    session("a desktop again")
    side("disconnect")

    section("an update, and one that fails")
    good = SERVER.read_bytes()
    away = SERVER.with_suffix(".away")
    SERVER.rename(away)  # the computer's helper runs out of this file: it can't be written to
    SERVER.write_bytes(good + b"\0")
    before, was = service()["ProcessId"], known()
    code, said2 = inside("hub.service_follows('service')")
    check("a newer server: the hub runs its program", code == 0 and runs() and service()["ProcessId"] != before and PROGRAM.read_bytes() == SERVER.read_bytes(), short(said2))
    check("and the computer comes back", until(lambda: known() > was, 90))
    SERVER.write_bytes(b"MZ no program")
    code, said2 = inside("hub.service_follows('service')")
    check("one that can't run: the hub from before is back, in words", "stays at version" in said2 and runs() and PROGRAM.read_bytes() == good + b"\0", short(said2, 8))
    SERVER.unlink()
    away.rename(SERVER)
    code, said2 = inside("hub.service_follows('service')")
    check("and back to the first", runs() and PROGRAM.read_bytes() == good, short(said2))

    section("who goes, and who stays")
    code, said2 = tool("hub", "remove", "laptop")
    check("remove: the app is out", code == 0 and until(lambda: side("app", "list")["code"] != 0, 10), short(said2))
    (OUT / "hub.log").write_bytes((DATA / "log.txt").read_bytes())
    code, said2 = tool("hub", "uninstall")
    left = [p.name for p in OPT.iterdir()]
    check("uninstall: no service, no rule; key and list stay", code == 0 and not service() and not rules() and left == ["data"], f"{left} {rules()} {short(said2)}")
    check("status says so", tool("hub", "status")[0] == 4)
    was = known()
    code, said2 = tool("hub", "install")
    check("installed again: the computer needs no new code", code == 0 and until(lambda: known() > was, 90), short(said2))
    code, said2 = tool("uninstall")
    check("the desktop server's uninstall leaves the hub", code == 0 and runs() and not SERVER.exists(), short(said2))
    code, said2 = sh(PYTHON, "-m", "rdp_kit_server", "_hub", "service", "uninstall", "--drop")
    until(lambda: not service(), 10)
    check("nor its account", not ps(f"Get-LocalUser {SERVICE} -ErrorAction SilentlyContinue") and sh("sc.exe", "query", SERVICE)[0] == 1060)
    check("uninstall with key and list: nothing is left", code == 0 and not service() and not OPT.exists() and not rules(), f"{OPT.exists()} {rules()} {short(said2)}")
    side.end()


def last():
    try:
        (OUT / "hub.log").write_bytes((DATA / "log.txt").read_bytes())
    except OSError:
        pass


run(main, last)
