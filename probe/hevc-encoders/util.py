#!/usr/bin/env python3
"""Helpers of the HEVC encoder probe (Python 3 standard library; numpy is used when present).

  util.py header                               the results.tsv header line
  util.py measure --stats F --log L -- cmd...  run cmd, write wall_s / peak_rss_kb / cpu_s / rc to F
  util.py compare --ref R --dec D --res WxH --fmt yuv444p10le --pattern P.json
                                               frame 0: PSNR per plane + the 1-px chroma check
  util.py table results.tsv [--md FILE]        aligned table to stdout, Markdown appended to FILE
  util.py sysinfo                              CPU model, logical CPUs, memory, OS

Peak RSS: POSIX uses os.wait4() on the child (the same rusage GNU time -v and BSD time -l print;
ru_maxrss is KiB on Linux, bytes on macOS). Windows polls the child's PeakWorkingSetSize every
50 ms (GetProcessMemoryInfo), so a peak reached in the last 50 ms may be missed.
"""
import json
import math
import os
import platform
import subprocess
import sys
import time
from array import array

COLUMNS = ["os", "arch", "encoder", "preset", "threads", "res", "mode", "fps", "peak_rss_kb",
           "profile_idc", "chroma_format_idc", "bit_depth", "psnr_y", "psnr_u", "psnr_v",
           "chroma_sharp", "status"]

FORMATS = {"yuv420p": (8, 2), "yuv420p10le": (10, 2), "yuv444p": (8, 1), "yuv444p10le": (10, 1)}


def opt(args, name, default=None):
    if name in args:
        return args[args.index(name) + 1]
    return default


# ---------------------------------------------------------------- measure
def _measure_posix(cmd, log):
    t0 = time.perf_counter()
    p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)
    _, status, ru = os.wait4(p.pid, 0)
    wall = time.perf_counter() - t0
    rc = os.waitstatus_to_exitcode(status)
    p.returncode = rc  # reaped here; keep subprocess from waiting again
    rss = ru.ru_maxrss // 1024 if sys.platform == "darwin" else ru.ru_maxrss
    return wall, rss, ru.ru_utime + ru.ru_stime, rc


def _measure_windows(cmd, log):
    import ctypes
    import threading
    from ctypes import wintypes

    class PMC(ctypes.Structure):
        _fields_ = [("cb", wintypes.DWORD), ("PageFaultCount", wintypes.DWORD),
                    ("PeakWorkingSetSize", ctypes.c_size_t), ("WorkingSetSize", ctypes.c_size_t),
                    ("QuotaPeakPagedPoolUsage", ctypes.c_size_t), ("QuotaPagedPoolUsage", ctypes.c_size_t),
                    ("QuotaPeakNonPagedPoolUsage", ctypes.c_size_t), ("QuotaNonPagedPoolUsage", ctypes.c_size_t),
                    ("PagefileUsage", ctypes.c_size_t), ("PeakPagefileUsage", ctypes.c_size_t)]

    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    k32.K32GetProcessMemoryInfo.argtypes = [wintypes.HANDLE, ctypes.POINTER(PMC), wintypes.DWORD]
    k32.K32GetProcessMemoryInfo.restype = wintypes.BOOL
    k32.GetProcessTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
    k32.GetProcessTimes.restype = wintypes.BOOL
    peak = [0]

    def sample(h):
        pmc = PMC()
        pmc.cb = ctypes.sizeof(PMC)
        if k32.K32GetProcessMemoryInfo(h, ctypes.byref(pmc), pmc.cb):
            peak[0] = max(peak[0], pmc.PeakWorkingSetSize)

    t0 = time.perf_counter()
    p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)
    h = wintypes.HANDLE(int(p._handle))
    done = threading.Event()

    def poll():
        while not done.wait(0.05):
            sample(h)

    th = threading.Thread(target=poll, daemon=True)
    th.start()
    rc = p.wait()
    wall = time.perf_counter() - t0
    done.set()
    th.join()
    sample(h)
    ft = [wintypes.FILETIME() for _ in range(4)]
    cpu = float("nan")
    if k32.GetProcessTimes(h, *[ctypes.byref(f) for f in ft]):
        def f2s(f):
            return ((f.dwHighDateTime << 32) | f.dwLowDateTime) / 1e7
        cpu = f2s(ft[2]) + f2s(ft[3])
    return wall, (peak[0] // 1024) if peak[0] else -1, cpu, rc


def cmd_measure(args):
    if "--" not in args:
        sys.exit("measure: need -- before the command")
    i = args.index("--")
    stats, logp, cmd = opt(args[:i], "--stats"), opt(args[:i], "--log"), args[i + 1:]
    with open(logp, "ab") as log:
        log.write(("$ " + " ".join(cmd) + "\n").encode("utf-8"))
        log.flush()
        try:
            if os.name == "nt":
                wall, rss, cpu, rc = _measure_windows(cmd, log)
            else:
                wall, rss, cpu, rc = _measure_posix(cmd, log)
        except OSError as e:
            log.write(("measure: %s\n" % e).encode("utf-8"))
            wall, rss, cpu, rc = float("nan"), -1, float("nan"), 127
    with open(stats, "w", encoding="utf-8") as fh:
        fh.write("wall_s=%.4f\npeak_rss_kb=%d\ncpu_s=%.3f\nrc=%d\n" % (wall, rss, cpu, rc))


# ---------------------------------------------------------------- compare
def read_frame0(path, w, h, fmt):
    bits, k = FORMATS[fmt]
    bps = 1 if bits == 8 else 2
    sizes = [w * h, (w // k) * (h // k), (w // k) * (h // k)]
    with open(path, "rb") as fh:
        data = fh.read(sum(sizes) * bps)
    if len(data) < sum(sizes) * bps:
        raise ValueError("%s: %d bytes, need %d for one frame" % (path, len(data), sum(sizes) * bps))
    planes, o = [], 0
    for s in sizes:
        a = array("B" if bps == 1 else "H")
        a.frombytes(data[o:o + s * bps])
        if bps == 2 and sys.byteorder != "little":
            a.byteswap()
        planes.append(a)
        o += s * bps
    return planes


def psnr(a, b, peak):
    try:
        import numpy as np
        x = np.frombuffer(a, dtype=np.uint8 if a.typecode == "B" else np.uint16).astype(np.float64)
        y = np.frombuffer(b, dtype=np.uint8 if b.typecode == "B" else np.uint16).astype(np.float64)
        mse = float(np.mean((x - y) ** 2))
    except ImportError:
        mse = sum((p - q) * (p - q) for p, q in zip(a, b)) / len(a)
    return float("inf") if mse == 0 else 10.0 * math.log10(peak * peak / mse)


def chroma_check(ref, dec, w, k, geo, bits):
    """Mean |C(line) - C(neighbour)| along both probe lines, decoded vs truth (the 4:4:4 source)."""
    cw = w // k
    pr = geo["probe"]
    tl, tb = geo["truth"][str(bits)]["line"], geo["truth"][str(bits)]["background"]
    pairs = [((pr["hline"]["y"], x), (pr["hline"]["neighbour_y"], x)) for x in range(pr["hline"]["x0"], pr["hline"]["x1"])]
    pairs += [((y, pr["vline"]["x"]), (y, pr["vline"]["neighbour_x"])) for y in range(pr["vline"]["y0"], pr["vline"]["y1"])]

    def at(plane, y, x):
        return plane[(y // k) * cw + (x // k)]

    ratios, detail = [], []
    for pi, name in ((1, "Cb"), (2, "Cr")):
        truth = abs(tl[pi] - tb[pi])
        d_in = sum(abs(at(ref[pi], *a) - at(ref[pi], *b)) for a, b in pairs) / len(pairs)
        d_dec = sum(abs(at(dec[pi], *a) - at(dec[pi], *b)) for a, b in pairs) / len(pairs)
        r = d_dec / truth if truth else float("nan")
        ratios.append(r)
        detail.append("%s truth=%d input=%.1f decoded=%.1f ratio=%.2f" % (name, truth, d_in, d_dec, r))
    worst = min(ratios)
    return ("PASS" if worst > 0.5 else "FAIL") + "(%.2f)" % worst, "; ".join(detail)


def cmd_compare(args):
    w, h = (int(v) for v in opt(args, "--res").lower().split("x"))
    fmt = opt(args, "--fmt")
    with open(opt(args, "--pattern"), encoding="utf-8") as fh:
        geo = json.load(fh)
    bits, k = FORMATS[fmt]
    try:
        ref = read_frame0(opt(args, "--ref"), w, h, fmt)
        dec = read_frame0(opt(args, "--dec"), w, h, fmt)
    except (OSError, ValueError) as e:
        print("compare: %s" % e, file=sys.stderr)
        print("-\t-\t-\t-")
        return
    peak = (1 << bits) - 1
    ps = ["%.2f" % psnr(r, d, peak) for r, d in zip(ref, dec)]
    sharp, detail = chroma_check(ref, dec, w, k, geo, bits)
    print("compare %s %s: psnr y/u/v %s; chroma %s; %s" % (opt(args, "--dec"), fmt, "/".join(ps), sharp, detail), file=sys.stderr)
    print("\t".join(ps + [sharp]))


# ---------------------------------------------------------------- table
def cmd_table(args):
    path = args[0]
    md = opt(args, "--md")
    with open(path, encoding="utf-8") as fh:
        rows = [ln.rstrip("\n").split("\t") for ln in fh if ln.strip()]
    if not rows:
        print("(no rows)")
        return
    n = max(len(r) for r in rows)
    rows = [r + [""] * (n - len(r)) for r in rows]
    width = [max(len(r[i]) for r in rows) for i in range(n)]
    for r in rows:
        print("  ".join(c.ljust(width[i]) for i, c in enumerate(r)).rstrip())
    if md:
        with open(md, "a", encoding="utf-8") as fh:
            fh.write("| " + " | ".join(rows[0]) + " |\n")
            fh.write("|" + "---|" * n + "\n")
            for r in rows[1:]:
                fh.write("| " + " | ".join(c.replace("|", "/") for c in r) + " |\n")
            fh.write("\n")


# ---------------------------------------------------------------- sysinfo
def cmd_sysinfo(_args):
    cpu, mem = "unknown", "unknown"
    if sys.platform.startswith("linux"):
        try:
            with open("/proc/cpuinfo", encoding="utf-8", errors="replace") as fh:
                for ln in fh:
                    if ln.lower().startswith(("model name", "hardware")):
                        cpu = ln.split(":", 1)[1].strip()
                        break
            if cpu == "unknown":
                out = subprocess.run(["lscpu"], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
                for ln in out.splitlines():
                    if ln.startswith(("Model name:", "Vendor ID:")):
                        cpu = ln.split(":", 1)[1].strip()
            with open("/proc/meminfo", encoding="utf-8") as fh:
                mem = fh.readline().split(":", 1)[1].strip()
        except OSError:
            pass
    elif sys.platform == "darwin":
        def sysctl(k):
            return subprocess.run(["sysctl", "-n", k], capture_output=True, text=True, encoding="utf-8", errors="replace").stdout.strip()
        cpu = sysctl("machdep.cpu.brand_string") or "unknown"
        m = sysctl("hw.memsize")
        mem = "%d MiB" % (int(m) >> 20) if m.isdigit() else "unknown"
    elif os.name == "nt":
        try:
            import winreg
            with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"HARDWARE\DESCRIPTION\System\CentralProcessor\0") as key:
                cpu = winreg.QueryValueEx(key, "ProcessorNameString")[0].strip()
        except OSError:
            pass
    print("cpu=%s" % cpu)
    print("logical_cpus=%s" % os.cpu_count())
    print("memory=%s" % mem)
    print("platform=%s" % platform.platform())
    print("machine=%s" % platform.machine())
    print("python=%s" % sys.version.split()[0])


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "header":
        print("\t".join(COLUMNS))
    elif cmd == "measure":
        cmd_measure(args)
    elif cmd == "compare":
        cmd_compare(args)
    elif cmd == "table":
        cmd_table(args)
    elif cmd == "sysinfo":
        cmd_sysinfo(args)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
