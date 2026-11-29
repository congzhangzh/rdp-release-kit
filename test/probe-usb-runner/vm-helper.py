#!/usr/bin/env python3
"""probe-usb-runner's helpers on the runner (CI only).

    vm-helper.py sink <dir>                 an HTTP sink on 127.0.0.1:8088: each POST /<name> from
                                            the guest is written to <dir>/<name>.txt (the newest)
                                            and appended to <dir>/<name>.log
    vm-helper.py screendump <qmp> <png>     a screenshot of the VM through QEMU's QMP socket, after
                                            a Ctrl key press that wakes a display Windows turned off
                                            (probe v2's screens were black from minute 30)
    vm-helper.py powerdown <qmp>            ACPI power button (Windows shuts down)
    vm-helper.py quit <qmp>                 QEMU ends at once (after a powerdown that did not end it)
"""

import http.server
import json
import os
import re
import socket
import sys
import time


def sink(out):
    os.makedirs(out, exist_ok=True)

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_POST(self):
            name = re.sub(r"[^a-z0-9-]", "", self.path.strip("/").lower()) or "post"
            body = self.rfile.read(int(self.headers.get("Content-Length", "0") or 0))
            text = body.decode("utf-8", errors="replace")
            with open(os.path.join(out, name + ".txt"), "w", encoding="utf-8") as f:
                f.write(text)
            with open(os.path.join(out, name + ".log"), "a", encoding="utf-8") as f:
                f.write(f"--- {time.strftime('%H:%M:%S')}\n{text}\n")
            self.send_response(204)
            self.end_headers()

        def log_message(self, *args):
            pass

    http.server.ThreadingHTTPServer(("127.0.0.1", 8088), Handler).serve_forever()


def qmp(path, command, arguments=None):
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(30)
        s.connect(path)
        f = s.makefile("rw", encoding="utf-8")
        f.readline()  # the greeting

        def call(cmd, args=None):
            msg = {"execute": cmd}
            if args:
                msg["arguments"] = args
            f.write(json.dumps(msg) + "\n")
            f.flush()
            while True:
                reply = json.loads(f.readline())
                if "return" in reply or "error" in reply:
                    return reply

        call("qmp_capabilities")
        return call(command, arguments)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "sink":
        sink(sys.argv[2])
    elif cmd == "screendump":
        qmp(sys.argv[2], "send-key", {"keys": [{"type": "qcode", "data": "ctrl"}]})
        time.sleep(2)
        reply = qmp(sys.argv[2], "screendump", {"filename": os.path.abspath(sys.argv[3]), "format": "png"})
        sys.exit(0 if "return" in reply else f"screendump: {reply}")
    elif cmd == "powerdown":
        qmp(sys.argv[2], "system_powerdown")
    elif cmd == "quit":
        try:
            qmp(sys.argv[2], "quit")
        except (OSError, ValueError):
            pass  # QEMU may close the socket before its reply
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
