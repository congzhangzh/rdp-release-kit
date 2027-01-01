"""A command in a terminal of its own, as a person starts it: a pty, or on Windows a real console (ConPTY, pywinpty)."""

import os
import re
import select
import subprocess
import sys
import threading
import time

WINDOWS = sys.platform == "win32"
CODES = re.compile(r"\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b\[[0-9;?]*[ -/]*[@-~]|\r")


def plain(code):
    """What a control code means for the text: a new line, blanks, nothing."""
    if code[0].endswith("H"):
        return "\n"
    if code[0].endswith("C") and code[0].startswith("\x1b["):
        return " " * int(re.sub(r"\D", "", code[0]) or 1)
    return ""


class Terminal:
    def __init__(self, command, env):
        self.raw, self.code, self.lock, self.closing = "", None, threading.Lock(), threading.Event()
        if WINDOWS:
            import winpty
            self.p = winpty.PtyProcess.spawn(command, env=env, dimensions=(50, 220))
            self.pid = self.p.pid
        else:
            import fcntl
            import pty
            import struct
            import termios
            self.pid, self.fd = pty.fork()
            if self.pid == 0:
                fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 50, 220, 0, 0))
                os.execvpe(command[0], command, env)
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        while True:
            try:
                if WINDOWS:
                    got = self.p.read(65536)
                else:
                    # never a long wait: the kernel keeps the terminal open while somebody waits on it
                    if not select.select([self.fd], [], [], 0.1)[0]:
                        if self.closing.is_set():
                            os.close(self.fd)
                            return
                        continue
                    got = os.read(self.fd, 65536).decode("utf-8", "replace")
                    if not got:
                        return
            except (OSError, EOFError, ValueError):
                return
            with self.lock:
                self.raw += got

    @property
    def text(self):
        with self.lock:
            return CODES.sub(plain, self.raw)

    def ended(self):
        if self.code is None:
            if WINDOWS:
                if not self.p.isalive():
                    self.code = self.p.exitstatus
            else:
                pid, status = os.waitpid(self.pid, os.WNOHANG)
                if pid:
                    self.code = os.waitstatus_to_exitcode(status)
        return self.code is not None

    def until(self, pattern, seconds, after=0):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if re.search(pattern, self.text[after:]):
                return True
            if self.ended():
                time.sleep(0.3)
                return bool(re.search(pattern, self.text[after:]))
            time.sleep(0.05)
        return False

    def wait(self, seconds):
        end = time.monotonic() + seconds
        while not self.ended() and time.monotonic() < end:
            time.sleep(0.05)
        time.sleep(0.2)
        return self.code

    def type(self, text):
        if WINDOWS:
            self.p.write(text.replace("\n", "\r"))
        else:
            os.write(self.fd, text.encode())

    def close(self):
        """The person closes the terminal's window (Linux, macOS)."""
        self.closing.set()


HELPER = r"rdp_kit_client[\\/]client[\\/]freerdp-session-hub"
APP = r"rdp_kit_client[\\/].*sdl-freerdp"
COMMAND = r"python"


def processes(program, more=""):
    """The pids of what runs now: the program's path fits the first pattern, its arguments the second."""
    if WINDOWS:
        ask = "Get-CimInstance Win32_Process | ForEach-Object { \"$($_.ProcessId)`t$($_.ExecutablePath)`t$($_.CommandLine)\" }"
        text = subprocess.run(["powershell", "-NoProfile", "-Command", ask], capture_output=True, encoding="utf-8",
                              errors="replace").stdout
        rows = [r.split("\t", 2) for r in text.splitlines() if r.count("\t") >= 2]
    else:
        text = subprocess.run(["ps", "-axww", "-o", "pid=,command="], capture_output=True, text=True, errors="replace").stdout
        rows = [r.split(None, 2) for r in text.splitlines()]
        rows = [[*r, ""][:3] for r in rows if len(r) >= 2]
    return [int(pid) for pid, path, args in rows if re.search(program, path) and re.search(more, args)]


def kill(pid):
    if WINDOWS:
        subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)
    else:
        try:
            os.kill(pid, 9)
        except ProcessLookupError:
            pass
