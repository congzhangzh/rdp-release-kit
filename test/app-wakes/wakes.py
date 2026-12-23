#!/usr/bin/env python3
"""An app that stood still for 40 s (a laptop asleep) goes on: does it connect again by itself?

Runs as root inside the virtual machine of vm.sh, with the server and the app in it.

  wakes.py <app>:<how>:<rounds>:<stuck after s>:<limit s> ...

app:   the folder of an app's package (client, client-next)
how:   stick     a USB disk of QEMU's own is shared and written to; the app is stopped for 40 s
       nostick   the same without any USB device
       gone      as stick, and the disk itself leaves the computer at the waking and comes back a second
                 later (its port is switched off). It comes back at another address, so the app does not share it again
       quiet     no sleep: the disk is shared and written to, and the app closes its session
       busy      as quiet, while other USB devices leave and arrive (the kernel is asked to say so again
                 about an idle root hub; nothing is really unplugged)
       goneclose as quiet, and the disk itself leaves while the session closes
stuck after: the seconds without a new connection (quiet, busy: without an end) after which the stacks
       of all threads of the app are written down
limit: a round fails after it
"""
import glob, hashlib, json, os, re, signal, subprocess, sys, threading, time
from pathlib import Path

IN, OUT = Path("/lab/in"), Path("/lab/out")
VHCI = Path("/sys/devices/platform/vhci_hcd.0")
ID = ("46f4", "0001")  # QEMU's USB disk
CHUNK = 256 * 1024
SLEEP_S = 40
NET = "192.0.2"  # the server is .1, the app .2
MOMENTS = (0.0, 0.005, 0.02, 0.05, 0.1, 0.3, -0.3)  # when the disk leaves, in seconds after the waking (the closing)


def sh(cmd, **kw):
    return subprocess.run(cmd, shell=isinstance(cmd, str), capture_output=True, encoding="utf-8", errors="replace", **kw)


def read(path):
    try:
        return Path(path).read_text(encoding="utf-8", errors="replace").strip()
    except OSError:
        return ""


def wait(what, limit):
    end = time.time() + limit
    while time.time() < end:
        got = what()
        if got:
            return got
        time.sleep(0.02)
    return None


def commit(package):
    """The FreeRDP commit a package was built from, as its MANIFEST says"""
    m = re.search(r"^\s+freerdp\w*\s+\S+\s+([0-9a-f]{10})[0-9a-f]{30}\b", read(IN / package / "MANIFEST"), re.M)
    return m.group(1) if m else "?"


def the_stick():
    for d in glob.glob("/sys/bus/usb/devices/*/idVendor"):
        if "vhci" not in os.path.realpath(d) and (read(d), read(Path(d).with_name("idProduct"))) == ID:
            return Path(d).parent
    return None


def host_disk(but=None):
    """The server's copy of the disk, not the one that was there"""
    for b in glob.glob("/sys/class/block/sd*"):
        real = os.path.realpath(b)
        if "vhci_hcd" in real and real != but and not os.path.exists(f"{b}/partition") and int(read(f"{b}/size") or 0) > 0:
            return "/dev/" + os.path.basename(b)
    return None


def real_disk():
    """The disk itself, given back to the kernel when the app let it go"""
    end = time.time() + 30
    while time.time() < end:
        for b in glob.glob("/sys/class/block/sd*"):
            if "vhci_hcd" not in os.path.realpath(b) and not os.path.exists(f"{b}/partition") and int(read(f"{b}/size") or 0) > 0:
                return "/dev/" + os.path.basename(b)
        for d in glob.glob("/sys/bus/usb/devices/*:1.0"):
            up = Path(os.path.realpath(d)).parent
            if "vhci" not in str(up) and read(up / "idVendor") == ID[0] and not os.path.exists(f"{d}/driver"):
                try:
                    Path("/sys/bus/usb/drivers/usb-storage/bind").write_text(os.path.basename(d), encoding="utf-8")
                except OSError:
                    pass
        time.sleep(0.3)
    return None


def ports_free():
    return not [1 for p in (l.split() for l in read(VHCI / "status").splitlines()[1:]) if len(p) > 3 and p[2] != "004"]


class Writer(threading.Thread):
    """Files written and fsynced one after the other; only what fsync confirmed is in done"""

    def __init__(self, folder):
        super().__init__(daemon=True)
        self.folder, self.done, self.stop = folder, {}, False

    def run(self):
        n = 0
        while not self.stop:
            data = hashlib.sha256(str(n).encode()).digest() * (CHUNK // 32)
            try:
                with open(f"{self.folder}/f{n:05d}", "wb") as f:
                    f.write(data)
                    f.flush()
                    os.fsync(f.fileno())
            except OSError:
                return
            self.done[f"f{n:05d}"] = hashlib.sha256(data).hexdigest()
            n += 1


class Busy(threading.Thread):
    """An idle root hub leaves and arrives, in the kernel's messages only"""

    def __init__(self):
        super().__init__(daemon=True)
        self.stop, self.said = False, 0
        self.hub = next(h for h in glob.glob(str(VHCI / "usb[0-9]*")) if read(Path(h) / "speed") != "480")

    def run(self):
        while not self.stop:
            for word in ("remove", "add"):
                Path(self.hub, "uevent").write_text(word, encoding="utf-8")
                self.said += 1
                time.sleep(0.002)


class Leaves(threading.Thread):
    """The disk leaves the computer after some time and comes back a second later: its port is switched off and on"""

    def __init__(self, after):
        super().__init__(daemon=True)
        self.after, self.stick, self.at, self.gone, self.how, self.left = after, the_stick(), None, None, None, False

    def run(self):
        bus, port = self.stick.name.split("-")
        switch = Path(f"/sys/bus/usb/devices/{bus}-0:1.0/usb{bus}-port{port}/disable")
        controller = Path(os.path.realpath(f"/sys/bus/usb/devices/usb{bus}")).parent.name
        driver = Path("/sys/bus/pci/drivers/ehci-pci")
        gone = lambda: not self.stick.exists()
        time.sleep(self.after)
        self.at = time.time()
        try:
            switch.write_text("1", encoding="utf-8")
        except OSError as e:
            self.how = repr(e)
        self.left = bool(wait(gone, 3))
        if self.left:
            self.gone = time.time()
            self.how = "port"
            time.sleep(1)
            switch.write_text("0", encoding="utf-8")
            if wait(the_stick, 3):
                return
        # no such switch in this kernel, or the port keeps its power: the whole controller
        self.how = f"{self.how}, controller"
        (driver / "unbind").write_text(controller, encoding="utf-8")
        self.left = bool(wait(gone, 3)) or self.left
        self.gone = self.gone or time.time()
        time.sleep(1)
        (driver / "bind").write_text(controller, encoding="utf-8")
        self.how += "" if wait(the_stick, 10) else ", not back"


def bad_files(folder, files):
    bad = []
    for name, sha in files.items():
        try:
            if hashlib.sha256(Path(folder, name).read_bytes()).hexdigest() != sha:
                bad.append(name + " differs")
        except OSError as e:
            bad.append(f"{name} {e.strerror}")
    return bad


def stacks(pid, d, name):
    """Every thread of the app: what it waits for in the kernel, then gdb's stacks"""
    rows = []
    for t in sorted(glob.glob(f"/proc/{pid}/task/*"), key=lambda x: int(x.split("/")[-1])):
        rows.append(f"{t.split('/')[-1]} {read(t + '/comm')} | {read(t + '/wchan')} | {read(t + '/syscall')}")
    (d / f"{name}-threads.txt").write_text("\n".join(rows) + "\n", encoding="utf-8")
    try:
        r = sh(["gdb", "-nx", "-batch", "-p", str(pid), "-ex", "set pagination off", "-ex", "thread apply all bt 40"], timeout=240, env=dict(os.environ, HOME="/tmp", DEBUGINFOD_URLS=""))
        text = r.stdout + "\n--- stderr\n" + r.stderr
    except subprocess.TimeoutExpired:
        text = "gdb took more than 240 s"
    (d / f"{name}-stacks.txt").write_text(text, encoding="utf-8")
    # into the log of the job as well
    print(f"--- {d.name} {name}\n" + "\n".join(rows) + "\n" + "\n".join(l for l in text.splitlines() if re.match(r"#|Thread ", l)), flush=True)


def one(app, how, n, stuck_s, limit_s):
    name = f"{app}-{how}-{n}"
    d = OUT / name
    d.mkdir()
    stick, sleeps, leaves = how != "nostick", how in ("stick", "nostick", "gone"), how in ("gone", "goneclose")
    moment = MOMENTS[(n - 1) % len(MOMENTS)]
    facts = {"round": name, "app": commit(app), "server": commit("server")}
    disk = real_disk()
    if not disk or (stick and sh(f"mkfs.ext4 -q -F {disk}").returncode):
        return dict(facts, void=f"no disk to format ({disk})")
    sh("sync")
    env = dict(os.environ, DISPLAY=":1", HOME="/root", WLOG_LEVEL="INFO", FREERDP_SHADOW_USB="on", FREERDP_SHADOW_USB_ALLOW=":".join(ID))
    server = subprocess.Popen([str(IN / "server/bin/freerdp-shadow-cli"), "/port:3390", "-auth", "/subsystem:x11", "/quic"], env=env, stdout=open(d / "server.log", "wb"), stderr=subprocess.STDOUT)
    a = writer = busy = away = None
    try:
        if not wait(lambda: "istening" in read(d / "server.log"), 60):
            return dict(facts, void="the server did not listen")
        time.sleep(1)
        s = the_stick()
        usb = [f"/usb:addr:{int(read(s / 'busnum')):x}:{int(read(s / 'devnum')):x}"] if stick else []
        env = dict(os.environ, DISPLAY=":98", LD_LIBRARY_PATH=str(IN / app / "lib"), HOME="/tmp", SDL_AUDIODRIVER="dummy", SDL_RENDER_DRIVER="software",
                   ASAN_OPTIONS="detect_leaks=0:halt_on_error=1:verbosity=1")
        a = subprocess.Popen(["ip", "netns", "exec", "app1", str(IN / app / "bin/sdl-freerdp"), f"/v:{NET}.1:3390", "/u:root", "/p:none", "/cert:ignore", "/sec:tls", *usb,
                              "/transport:quic", "+auto-reconnect" if sleeps else "-auto-reconnect", "/log-level:INFO"], env=env, stdout=open(d / "app.log", "wb"), stderr=subprocess.STDOUT)
        log = lambda: read(d / "app.log")
        links = lambda: log().count("connected over QUIC")
        if not wait(lambda: links() >= 1, 60):
            return dict(facts, void="the app did not connect")
        before, old = {}, None
        if stick:
            first = wait(host_disk, 60)
            if not first or sh(f"mount {first} /mnt/old").returncode:
                return dict(facts, void=f"the disk did not get to the server ({first})")
            old = os.path.realpath("/sys/class/block/" + os.path.basename(first))
            writer = Writer("/mnt/old")
            writer.start()
            wait(lambda: len(writer.done) >= 6 + n % 5, 90)
            before = dict(list(writer.done.items()))
        else:
            time.sleep(5 + (n % 5) * 0.7)
        if not sleeps:
            if how == "busy":
                busy = Busy()
                busy.start()
                time.sleep(1)
            if leaves:
                away = Leaves(max(0, moment))
                away.start()
                time.sleep(max(0, -moment))
            t0 = time.time()
            a.terminate()
            ended = wait(lambda: a.poll() is not None, stuck_s)
            if not ended:
                stacks(a.pid, d, "stuck")
                ended = wait(lambda: a.poll() is not None, max(1, limit_s - (time.time() - t0)))
            ended_after = round(time.time() - t0, 3) if ended else None
            if away:
                away.join(30)
                if not away.left:
                    return dict(facts, void="the disk did not leave")
                facts.update(left_by=away.how, gone_at_s=round(away.gone - t0, 3))
            facts.update(ended_after_s=ended_after, messages=busy.said if busy else 0, left_at_s=round(away.at - t0, 3) if away and away.at else None, fails=[] if ended else ["the app did not end"])
            return facts
        a.send_signal(signal.SIGSTOP)
        time.sleep(SLEEP_S)
        if leaves:
            away = Leaves(max(0, moment))
            away.start()
            time.sleep(max(0, -moment))
        a.send_signal(signal.SIGCONT)
        again = time.time()
        back = wait(lambda: links() >= 2, stuck_s)
        if not back:
            stacks(a.pid, d, "stuck")
            back = wait(lambda: links() >= 2, max(1, limit_s - (time.time() - again)))
        facts["back_after_s"] = round(time.time() - again, 1) if back else None
        facts.update(noticed_the_sleep="away for longer than" in log(), saw_the_end="Network disconnect!" in log())
        fails = [] if back else ["the app did not connect again"]
        if away:
            away.join(30)
            facts.update(left_at_s=round(away.at - again, 3) if away.at else None, left_by=away.how)
            if not away.left:
                return dict(facts, void="the disk did not leave")
            facts["gone_at_s"] = round(away.gone - again, 3)
        if stick and back and not leaves:
            second = wait(lambda: host_disk(old), 45)
            writer.stop = True
            sh("umount -l /mnt/old")
            bad = ["not mounted"]
            if second and sh(f"mount {second} /mnt/new").returncode == 0:
                bad = bad_files("/mnt/new", before)
                sh("sync -f /mnt/new; umount /mnt/new")
            facts.update(files=len(before), bad_files=bad, disk_back=bool(second))
            if bad:
                fails.append("the files")
        facts["fails"] = fails
        return facts
    finally:
        if writer:
            writer.stop = True
        if busy:
            busy.stop = True
        if away:
            away.join(20)
        for p, called in ((a, "app"), (server, "server")):
            if p and p.poll() is None:
                p.terminate()
                try:
                    p.wait(15)
                except subprocess.TimeoutExpired:
                    facts[f"{called}_killed"] = True
                    if called == "app" and facts.get("fails") == []:
                        facts["fails"].append("the app had to be killed at the end")
                    p.kill()
                    p.wait()
        if a:
            facts["app_rc"] = a.returncode
        sh("umount -l /mnt/old /mnt/new")
        wait(ports_free, 20)
        time.sleep(1)


def main():
    for m in ("vhci-hcd", "ehci-pci", "usb-storage", "sd_mod", "ext4"):
        sh(["modprobe", m])
    os.makedirs("/mnt/old", exist_ok=True)
    os.makedirs("/mnt/new", exist_ok=True)
    sh(f"ip netns add app1; ip link add v1 type veth peer name c1; ip link set c1 netns app1; ip addr add {NET}.1/24 dev v1; ip link set v1 up;"
       f"ip netns exec app1 ip link set lo up; ip netns exec app1 ip addr add {NET}.2/24 dev c1; ip netns exec app1 ip link set c1 up")
    for x in (":1", ":98"):
        subprocess.Popen(["Xvfb", x, "-ac", "-noreset", "-screen", "0", "1024x768x24"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    wait(lambda: all(os.path.exists(f"/tmp/.X11-unix/X{x}") for x in (1, 98)), 60)
    sh("echo 28 > /proc/sys/vm/mmap_rnd_bits")  # GCC 11's address sanitizer needs the smaller random range
    results = []
    for arg in sys.argv[1:]:
        app, how, rounds, stuck_s, limit_s = arg.split(":")
        for n in range(1, int(rounds) + 1):
            t0 = time.time()
            try:
                r = one(app, how, n, int(stuck_s), int(limit_s))
            except Exception as e:  # a round that breaks is void, never a pass
                r = {"round": f"{app}-{how}-{n}", "void": repr(e)}
            # an app built with the address sanitizer says so at its start; what it finds is a failure
            said = read(OUT / f"{app}-{how}-{n}" / "app.log")
            r["asan"] = "AddressSanitizer Init done" in said
            if "ERROR: AddressSanitizer" in said:
                r.setdefault("fails", []).append("the address sanitizer: " + said.split("ERROR: AddressSanitizer", 1)[1].split("\n")[0][:120])
            r["took_s"] = round(time.time() - t0)
            results.append(r)
            print("FAIL" if r.get("fails") else "VOID" if "void" in r else "PASS", json.dumps(r), flush=True)
    (OUT / "result.json").write_text(json.dumps(results, indent=1), encoding="utf-8")


main()
