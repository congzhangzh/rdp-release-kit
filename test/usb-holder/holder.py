#!/usr/bin/env python3
"""A client that comes back while the server still has its old session: is its USB disk ever plugged
in twice, how long does the old one take to go, and is what was written before the cut still there?

Runs as root inside the virtual machine of usb-holder.sh. The stick is QEMU's own USB disk on an EHCI
controller; the server plugs it into vhci-hcd, another controller, so neither waits for the other.

  holder.py <server>:<way>:<rounds> ...

server: the folder of a server package; "+sesman" behind it: started by its session manager for the
        ordinary user tester (group freerdp-usb), who logs in, as rdp-kit-server installs it. Without:
        the server alone, as root, which writes to vhci-hcd itself.
way:    gone-<tcp|quic>   the app closes its session properly in the middle of a write and is started
                          again at once
        dead-<tcp|quic>   the app's network vanishes without a word in the middle of a write; the app
                          ends by itself (the server hears nothing of it) and is started again at
                          once, from another network
        kill-<tcp|quic>   as dead, but the app is killed: information, no gate (the stick can be left
                          in the middle of a command, and the host's reset does not reach it)
        (the desktop stands still in every round: a moving one lets the server end a silent session sooner)
        sleep-quic        the app is stopped for 40 s in the middle of a write and goes on: it comes
                          back by itself (the app of the folder client-next, with the waking fix)
        ...-fat           a FAT stick: information, no gate
"""
import glob, hashlib, json, os, re, signal, subprocess, sys, threading, time
from pathlib import Path

IN, OUT = Path("/lab/in"), Path("/lab/out")
VHCI = Path("/sys/devices/platform/vhci_hcd.0")
ID = ("46f4", "0001")  # QEMU's USB disk
CHUNK = 256 * 1024
# the limits, set before the first run
UNPLUG_MAX_S = 1.0  # from the end of the old connection at the server to the kernel's disconnect
BACK_MAX_S = {"gone": 15.0, "dead": 45.0, "kill": 45.0, "sleep": 15.0}  # from the app's new start (or from its waking) to the disk at the host
SLEEP_S = 40
USER, PASSWORD = "tester", "usb-holder"
NETS = {1: "192.0.2", 2: "198.51.100"}  # the two networks the app comes from; the server is .1, the app .2


def sh(cmd, **kw):
    return subprocess.run(cmd, shell=isinstance(cmd, str), capture_output=True, encoding="utf-8", errors="replace", **kw)


def read(path):
    try:
        return Path(path).read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def the_stick():
    """The stick itself (not the host's copy below vhci-hcd): its sysfs folder"""
    for d in glob.glob("/sys/bus/usb/devices/*/idVendor"):
        if "vhci" not in os.path.realpath(d) and (read(d), read(Path(d).with_name("idProduct"))) == ID:
            return Path(d).parent
    return None


class Watch(threading.Thread):
    """vhci-hcd's ports, every few ms: when a port is in use, when it is free again"""

    def __init__(self):
        super().__init__(daemon=True)
        self.rows, self.stop, self.worst = [], False, 0.0

    def ports(self):
        # "hs  0000 006 003 00010005 000003 1-1": state 004 is free
        return tuple(p[1] for p in (l.split() for l in read(VHCI / "status").splitlines()[1:]) if len(p) > 3 and p[2] != "004")

    def run(self):
        last, before = None, time.time()
        while not self.stop:
            used, t = self.ports(), time.time()
            self.worst = max(self.worst, t - before)
            before = t
            if used != last:
                self.rows.append((t, used))
                last = used
            time.sleep(0.003)


class Kmsg(threading.Thread):
    """The kernel's own words, with its microseconds turned into the time of day"""

    def __init__(self):
        super().__init__(daemon=True)
        self.rows = []
        self.fd = os.open("/dev/kmsg", os.O_RDWR)
        os.lseek(self.fd, 0, os.SEEK_END)
        self.shift = None

    def run(self):
        t = time.time()
        os.write(self.fd, b"holder: clock")
        while True:
            try:
                head, _, text = os.read(self.fd, 8192).decode("utf-8", "replace").partition(";")
            except OSError:
                continue
            us = int(head.split(",")[2]) / 1e6
            if self.shift is None and "holder: clock" in text:
                self.shift = t - us
            if self.shift is not None:
                self.rows.append((us + self.shift, text.splitlines()[0]))


def host_disk(but=None):
    """The host's copy of the stick: a block device below vhci-hcd, not the one that was there"""
    for b in glob.glob("/sys/class/block/sd*"):
        real = os.path.realpath(b)
        if "vhci_hcd" in real and real != but and int(read(f"{b}/size") or 0) > 0:
            return "/dev/" + os.path.basename(b)
    return None


def real_disk():
    """The stick itself, given back to the kernel when the app let it go"""
    end = time.time() + 30
    while time.time() < end:
        for b in glob.glob("/sys/class/block/sd*"):
            if "vhci_hcd" not in os.path.realpath(b) and int(read(f"{b}/size") or 0) > 0:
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


def commit(package):
    """The FreeRDP commit a package was built from, as its MANIFEST says"""
    m = re.search(r"^\s+freerdp\w*\s+\S+\s+([0-9a-f]{10})[0-9a-f]{30}\b", read(IN / package / "MANIFEST"), re.M)
    return m.group(1) if m else "?"


def wait(what, limit):
    end = time.time() + limit
    while time.time() < end:
        got = what()
        if got:
            return got
        time.sleep(0.02)
    return None


class Writer(threading.Thread):
    """Files written and fsynced one after the other; only what fsync confirmed is in done"""

    def __init__(self, folder):
        super().__init__(daemon=True)
        self.folder, self.done, self.error, self.stop = folder, {}, None, False

    def run(self):
        n = 0
        while not self.stop:
            data = hashlib.sha256(str(n).encode()).digest() * (CHUNK // 32)
            try:
                with open(f"{self.folder}/f{n:05d}", "wb") as f:
                    f.write(data)
                    f.flush()
                    os.fsync(f.fileno())
            except OSError as e:
                self.error = f"{time.time():.3f} {e}"
                return
            self.done[f"f{n:05d}"] = (time.time(), hashlib.sha256(data).hexdigest())
            n = (n + 1) % 100000


def bad_files(folder, files):
    bad = []
    for name, sha in files.items():
        try:
            if hashlib.sha256(Path(folder, name).read_bytes()).hexdigest() != sha:
                bad.append(name + " differs")
        except OSError as e:
            bad.append(f"{name} {e.strerror}")
    return bad


def app(ns, display, server_ip, log, way, user=USER):
    d = the_stick()
    if not d:
        return None
    addr = f"{int(read(d / 'busnum')):x}:{int(read(d / 'devnum')):x}"
    how = "/transport:quic" if "quic" in way else "/transport:tcp"
    client = IN / ("client-next" if way.startswith("sleep") else "client")
    env = dict(os.environ, DISPLAY=display, LD_LIBRARY_PATH=str(client / "lib"), HOME="/tmp", SDL_AUDIODRIVER="dummy", SDL_RENDER_DRIVER="software")  # no GPU here: less work for the picture, so the new app is back sooner
    return subprocess.Popen(["ip", "netns", "exec", ns, str(client / "bin/sdl-freerdp"), f"/v:{server_ip}:3390", f"/u:{user}", f"/p:{PASSWORD}",
                             "/cert:ignore", "/sec:tls", f"/usb:addr:{addr}", how, "+auto-reconnect" if way.startswith("sleep") else "-auto-reconnect", "/log-level:INFO"],
                            env=env, stdout=open(log, "wb"), stderr=subprocess.STDOUT)


def server_time(log, words, after, day):
    """The time of the first line with one of the words after a moment, from the server's own stamps"""
    for line in read(log).splitlines():
        m = re.match(r"\[(\d\d):(\d\d):(\d\d):(\d{3})\]", line)
        if m and re.search(words, line):
            h, mi, s, ms = map(int, m.groups())
            t = day + h * 3600 + mi * 60 + s + ms / 1000
            if t >= after:
                return t
    return None


class Server:
    """The server under test: alone as root, or through the session manager for an ordinary user"""

    def __init__(self, name, log):
        self.log, self.sesman, self.since = log, name.endswith("+sesman"), time.time()
        bin = IN / name.split("+")[0] / "bin"
        usb = {"FREERDP_SHADOW_USB": "on", "FREERDP_SHADOW_USB_ALLOW": ":".join(ID)}
        if self.sesman:
            sh("systemctl reset-failed usb-holder-sesman")
            sets = [f"--setenv={k}={v}" for k, v in usb.items()]
            r = sh(["systemd-run", "--quiet", "--collect", "--unit=usb-holder-sesman", "--property=RuntimeDirectory=freerdp-sesman", *sets, str(bin / "freerdp-shadow-sesman"),
                    "--bind", ",".join(f"{net}.1" for net in NETS.values()), "--port", "3390", "--udp", "--quic", "--shadow", str(bin / "freerdp-shadow-cli"), "--", "/subsystem:x11"])
            print("session manager:", r.returncode, r.stderr.strip(), flush=True)
        else:
            self.p = subprocess.Popen([str(bin / "freerdp-shadow-cli"), "/port:3390", "-auth", "/subsystem:x11", "/quic"],
                                      env=dict(os.environ, DISPLAY=":1", HOME="/root", WLOG_LEVEL="INFO", **usb), stdout=open(log, "wb"), stderr=subprocess.STDOUT)

    def up(self):
        if self.sesman:
            return "listening" in self.words()
        return "istening" in read(self.log)

    def words(self):
        """The session manager's own words"""
        return sh(["journalctl", "-u", "usb-holder-sesman", "--since", f"@{int(self.since)}", "-o", "cat", "--no-pager"]).stdout

    def quic(self):
        """The first client may use QUIC: at once, or once the user's server serves it"""
        return not self.sesman or "serves QUIC" in self.words()

    def end(self):
        if self.sesman:
            sh(f"systemctl --machine={USER}@.host --user stop freerdp-sesman-shadow; systemctl stop usb-holder-sesman")
            Path(self.log).write_text(sh(["journalctl", "_SYSTEMD_USER_UNIT=freerdp-sesman-shadow.service", "--since", f"@{int(self.since)}", "-o", "cat", "--no-pager"]).stdout, encoding="utf-8")
            Path(self.log).with_name("sesman.log").write_text(self.words(), encoding="utf-8")
            return
        self.p.terminate()
        try:
            self.p.wait(15)
        except subprocess.TimeoutExpired:
            self.p.kill()
            self.p.wait()


def who_ended(log, at, day):
    """The server's own reason for the end of the old connection"""
    for line in read(log).splitlines():
        m = re.match(r"\[(\d\d):(\d\d):(\d\d):(\d{3})\].*the connection ended: (.*)", line)
        if m and at is not None and abs(day + int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3]) + int(m[4]) / 1000 - at) < 0.002:
            return m[5].strip()
    return None


def one(way, n, server_name):
    fat = way.endswith("-fat")
    user = USER if server_name.endswith("+sesman") else "root"  # a server alone takes QUIC only for its own user
    name = f"{server_name}-{way}-{n}"
    d = OUT / name
    d.mkdir()
    kind = way.split("-")[0]
    facts = {"round": name, "server": commit(server_name.split("+")[0]), "app": commit("client-next" if kind == "sleep" else "client")}
    disk = real_disk()
    if not disk or sh(f"mkfs.vfat -I {disk}" if fat else f"mkfs.ext4 -q -F {disk}").returncode:
        return dict(facts, void=f"no stick to format ({disk})")
    sh("sync")
    server = Server(server_name, d / "server.log")
    if not wait(server.up, 60):
        server.end()
        return dict(facts, void="the server did not listen")
    time.sleep(2)
    sh("ip netns exec app1 iptables -F")
    if not server.quic():  # the session manager starts the user's server at a first TCP login; QUIC after that
        opener = app("app1", ":98", f"{NETS[1]}.1", d / "app0.log", way.replace("quic", "tcp").replace("sleep", "dead"))
        served = wait(server.quic, 90)
        if opener:
            opener.terminate()
            opener.wait()
        time.sleep(3)
        if not served or not real_disk():
            server.end()
            return dict(facts, void="the user's server did not serve QUIC")
    a = app("app1", ":98", f"{NETS[1]}.1", d / "app1.log", way, user)
    first = a and wait(host_disk, 120)
    b = None
    os.makedirs("/mnt/old", exist_ok=True)
    os.makedirs("/mnt/new", exist_ok=True)
    if not first or sh(f"mount {first} /mnt/old").returncode:
        a and a.kill()
        server.end()
        time.sleep(3)
        return dict(facts, void=f"the stick did not get to the host ({first})")
    writer = Writer("/mnt/old")
    writer.start()
    wait(lambda: len(writer.done) >= 8, 120)
    day = time.time() // 86400 * 86400
    old_device = os.path.realpath("/sys/class/block/" + os.path.basename(first))
    watch.rows.append((time.time(), watch.ports()))
    files_before = {k: v[1] for k, v in list(writer.done.items())}
    cut = time.time()
    if kind in ("dead", "kill"):
        sh("ip netns exec app1 iptables -A OUTPUT -j DROP; ip netns exec app1 iptables -A INPUT -j DROP")
    if kind == "kill":
        a.kill()
    elif kind in ("dead", "gone"):
        a.send_signal(signal.SIGTERM)
        try:
            a.wait(20)
        except subprocess.TimeoutExpired:
            a.kill()
    else:
        a.send_signal(signal.SIGSTOP)
        time.sleep(SLEEP_S)
        a.send_signal(signal.SIGCONT)
    again = time.time()
    if kind == "sleep":
        b = a
    else:
        a.wait()
        again = time.time()
        facts["app_needed_to_end"] = round(again - cut, 2)
        b = app("app2", ":99", f"{NETS[2]}.1", d / "app2.log", way, user)

    second = b and wait(lambda: host_disk(old_device), 75)
    back = time.time()
    time.sleep(1.5)
    writer.stop = True
    sh("umount -l /mnt/old")
    bad_new = ["not mounted"]
    if second and sh(f"mount {second} /mnt/new").returncode == 0:
        bad_new = bad_files("/mnt/new", files_before)
        sh("sync; umount /mnt/new")
    end = time.time()
    if b:
        b.terminate()
        try:
            b.wait(15)
        except subprocess.TimeoutExpired:
            b.kill()
            b.wait()
    server.end()
    wait(lambda: not watch.ports(), 15)
    time.sleep(1)
    ended = server_time(d / "server.log", r"the connection ended", cut, day)
    told = server_time(d / "server.log", r"unplugged from port", cut, day)
    port = re.search(r"/usb\d+/(\d+-[\d.]+)/", old_device).group(1)
    kernel = next((t for t, x in kmsg.rows if t >= cut and f"usb {port}: USB disconnect" in x), None)
    shared = server_time(d / "server.log", rf"device \d+: {ID[0]}:{ID[1]} ", again, day)  # the new session shares the stick
    met = None if shared is None else told is None or shared < told
    rows = [r for r in watch.rows if cut - 1 <= r[0] <= end]
    twice = sum((rows[i + 1][0] if i + 1 < len(rows) else end) - r[0] for i, r in enumerate(rows) if len(r[1]) > 1)
    plug = next((t for t, u in rows if t > again and u and u != rows[0][1]), None)
    stick = real_disk()
    fsck = sh(f"fsck.fat -n {stick}" if fat else f"e2fsck -fn {stick}") if stick else None
    (d / "fsck.txt").write_text((fsck.stdout + fsck.stderr) if fsck else "no stick", encoding="utf-8")
    (d / "kernel.txt").write_text("\n".join(f"{t:.6f} {x}" for t, x in kmsg.rows if t >= cut - 5), encoding="utf-8")
    (d / "ports.txt").write_text("\n".join(f"{t:.6f} {' '.join(u) or '-'}" for t, u in rows), encoding="utf-8")
    facts.update(old_ended_by=who_ended(d / "server.log", ended, day), old_end_after_app_back=ended and round(ended - again, 2),
                 new_shares_stick_after_app_back=shared and round(shared - again, 2), new_met_old=met)
    facts.update(files=len(files_before), cut_to_old_end=ended and round(ended - cut, 3),
                 old_end_to_server_unplug=ended and told and round(told - ended, 4),
                 old_end_to_kernel_disconnect=ended and kernel and round(kernel - ended, 4),
                 ports_in_use_together_s=round(twice, 4), start_to_disk_again=second and round(back - again, 2),
                 plugged_after_kernel_disconnect=kernel and plug and round(plug - kernel, 4),
                 bad_files=bad_new, fsck=fsck.returncode if fsck else None, writer_error=writer.error,
                 over="QUIC" if "got QUIC" in read(d / ("app1.log" if kind == "sleep" else "app2.log")) else "TCP")
    if fat:
        facts["fsck_says"] = (fsck.stdout if fsck else "").strip().splitlines()[-4:]
    fails = []
    if twice > 0:
        fails.append("plugged in twice")
    if facts["old_end_to_kernel_disconnect"] is None or facts["old_end_to_kernel_disconnect"] > UNPLUG_MAX_S:
        fails.append("the old one went too late")
    if not second or facts["start_to_disk_again"] > BACK_MAX_S[kind]:
        fails.append("the disk did not come back in time")
    if bad_new:
        fails.append("data written before the cut is missing or changed")
    if facts["fsck"] != 0:
        fails.append("the file system has errors")
    facts["fails"] = fails
    facts["gate"] = not fat and kind != "kill"
    return facts


def main():
    global watch, kmsg
    for m in ("vhci-hcd", "ehci-pci", "usb-storage", "sd_mod", "ext4"):
        sh(["modprobe", m])
    for i in (1, 2):
        sh(f"ip netns add app{i}; ip link add v{i} type veth peer name c{i}; ip link set c{i} netns app{i}; ip addr add {NETS[i]}.1/24 dev v{i}; ip link set v{i} up;"
           f"ip netns exec app{i} ip link set lo up; ip netns exec app{i} ip addr add {NETS[i]}.2/24 dev c{i}; ip netns exec app{i} ip link set c{i} up")
    for x in (":1", ":98", ":99"):
        subprocess.Popen(["Xvfb", x, "-ac", "-noreset", "-screen", "0", "1024x768x24"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    wait(lambda: all(os.path.exists(f"/tmp/.X11-unix/X{x}") for x in (1, 98, 99)), 60)
    # the user's desktop for the session manager: it looks for a program called gnome-shell; the picture is the X server's
    wait(lambda: os.path.exists("/run/user/1000/bus"), 60)
    sh(f"cp /usr/bin/sleep /usr/local/bin/gnome-shell; systemctl --machine={USER}@.host --user set-environment DISPLAY=:1; "
       f"systemd-run --machine={USER}@.host --user --quiet --unit=desktop /usr/local/bin/gnome-shell infinity")
    watch, kmsg = Watch(), Kmsg()
    watch.start()
    kmsg.start()
    print("kernel", os.uname().release, "| limits: never two ports, kernel unplug <=", UNPLUG_MAX_S, "s, disk back <=", BACK_MAX_S, flush=True)
    results = []
    for arg in sys.argv[1:]:
        server_name, way, rounds = (arg.split(":") + ["1"])[:3]
        for n in range(1, int(rounds) + 1):
            try:
                r = one(way, n, server_name)
            except Exception as e:  # a round that breaks is void, never a pass
                r = {"round": f"{server_name}-{way}-{n}", "void": repr(e)}
            results.append(r)
            print("VOID" if "void" in r else "FAIL" if r["fails"] else "PASS", json.dumps(r), flush=True)
            if "void" not in r:
                print(f"     the old session: ended {r['cut_to_old_end']} s after the cut by \"{r['old_ended_by']}\", {r['old_end_after_app_back']} s after the app was back;",
                      "the new one met it" if r["new_met_old"] else "the guard was NOT NEEDED: the old one was gone before the new one shared the stick" if r["new_met_old"] is False
                      else "the new one never shared the stick", flush=True)
            sh("pkill -9 sdl-freerdp; pkill -9 -f bin/freerdp-shadow; umount -l /mnt/old /mnt/new")
            wait(lambda: not watch.ports(), 15)
    print(f"longest time between two looks at the ports: {watch.worst * 1000:.0f} ms")
    (OUT / "result.json").write_text(json.dumps(results, indent=1), encoding="utf-8")


main()
