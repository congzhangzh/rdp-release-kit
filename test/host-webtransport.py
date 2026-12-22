#!/usr/bin/env python3
"""A browser straight to the host, no gateway: WebTransport to the shadow server on this computer.

  host-webtransport.py <freerdp-shadow-cli> <out dir> [<port> [<chrome>]]

Starts the server on 127.0.0.1 with /quic and /quic-web for one page, takes the certificate hashes it writes
(hashes.json), and lets headless Chrome open https://127.0.0.1:<port>/rdp from two pages:
 - the page named in /quic-web: the session opens, RDP's first request (X.224) goes in, the server's answer comes back;
 - a page of another origin: refused.
Then the server stops (SIGTERM; Windows has none). Prints PASS and FAIL lines, exits with the number of FAIL lines."""
import http.server
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time

WINDOWS = os.name == "nt"
PAGE = """<!doctype html><script>
const hashes = %s;
const bytes = h => new Uint8Array(h.match(/../g).map(x => parseInt(x, 16)));
(async () => {
  const r = {};
  try {
    const t0 = performance.now();
    const wt = new WebTransport("https://127.0.0.1:%d/rdp",
      {serverCertificateHashes: hashes.map(h => ({algorithm: "sha-256", value: bytes(h)}))});
    await wt.ready;
    r.ready_ms = Math.round(performance.now() - t0);
    const s = await wt.createBidirectionalStream();
    await s.writable.getWriter().write(new Uint8Array([3, 0, 0, 19, 14, 0xe0, 0, 0, 0, 0, 0, 1, 0, 8, 0, 1, 0, 0, 0]));
    const late = new Promise((_, no) => setTimeout(() => no(new Error("no answer in 8 s")), 8000));
    const got = await Promise.race([s.readable.getReader().read(), late]);
    r.answer = Array.from(got.value).map(x => x.toString(16).padStart(2, "0")).join(" ");
    wt.close();
  } catch (e) { r.error = String(e); }
  await fetch("/done", {method: "POST", body: JSON.stringify(r)});
})();
</script>"""
fails = 0


def check(name, ok, detail=""):
    global fails
    fails += 0 if ok else 1
    print(("PASS" if ok else "FAIL") + "  webtransport: " + name + (f"  ({detail})" if detail else ""), flush=True)


def page_server(port):
    """a page server on http://localhost (a secure context for WebTransport); -> (its origin, what its page said)"""
    said = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            body = (PAGE % (json.dumps(page_server.hashes), port)).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self):
            said.update(json.loads(self.rfile.read(int(self.headers["Content-Length"])).decode("utf-8")))
            self.send_response(204)
            self.end_headers()

    web = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=web.serve_forever, daemon=True).start()
    return f"http://localhost:{web.server_port}", said


page_server.hashes = []


def browse(chrome, origin, said, out):
    """headless Chrome with a profile of its own on the page, at most 25 s"""
    profile = tempfile.mkdtemp(dir=out)
    with open(os.path.join(out, "chrome.log"), "ab") as log:
        run = subprocess.Popen([chrome, "--headless=new", "--no-first-run", "--no-default-browser-check", "--use-mock-keychain",
                                "--user-data-dir=" + profile, origin + "/"], stdout=log, stderr=log)
        end = time.time() + 25
        while not said and time.time() < end and run.poll() is None:
            time.sleep(0.1)
        run.terminate()
        try:
            run.wait(10)
        except subprocess.TimeoutExpired:
            run.kill()
            run.wait(10)
    shutil.rmtree(profile, ignore_errors=True)


def find_hashes(roots):
    for root in roots:
        for folder, _dirs, files in os.walk(root):
            if "hashes.json" in files and os.path.basename(folder) == "webtransport":
                return os.path.join(folder, "hashes.json")
    return None


def read_hashes(roots):
    found = find_hashes(roots)
    try:
        with open(found or "", encoding="utf-8") as f:
            return re.findall(r"\b[0-9a-f]{64}\b", f.read())
    except OSError:  # not there yet, or just being replaced
        return []


def listening(port):
    try:
        socket.create_connection(("127.0.0.1", port), 1).close()
        return True
    except OSError:
        return False


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 64
    server, out = sys.argv[1], os.path.abspath(sys.argv[2])
    port = int(sys.argv[3]) if len(sys.argv) > 3 else 4497
    chrome = sys.argv[4] if len(sys.argv) > 4 else os.environ.get("CHROME") or (
        os.path.join(os.environ.get("ProgramFiles", ""), "Google", "Chrome", "Application", "chrome.exe") if WINDOWS
        else "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
    home = os.path.join(out, "home")
    os.makedirs(home, exist_ok=True)
    allowed, said = page_server(port)
    other, refused = page_server(port)
    env = dict(os.environ, HOME=home)
    env.pop("XDG_CONFIG_HOME", None)
    # Windows' folder is the account's, whatever the environment says: the server keeps a list that is there
    roots = [home] + ([os.path.join(os.environ["APPDATA"], "freerdp")] if WINDOWS else [])
    with open(os.path.join(out, "server.log"), "wb") as log:
        run = subprocess.Popen([server, f"/port:{port}", "/bind-address:127.0.0.1", "/quic", "/quic-web:" + allowed, "-auth",
                                "/sec:tls"], env=env, stdout=log, stderr=log)
        try:
            end = time.time() + 30
            while run.poll() is None and time.time() < end and not listening(port):
                time.sleep(0.2)
            # the port answers a moment before the list is written (the certificates are made first)
            t = time.time()
            while True:
                page_server.hashes[:] = read_hashes(roots)
                if page_server.hashes or run.poll() is not None or time.time() - t > 15:
                    break
                time.sleep(0.1)
            check("the server runs with /quic /quic-web and has its certificate hashes",
                  run.poll() is None and len(page_server.hashes) > 0,
                  f"{len(page_server.hashes)} hashes, {time.time() - t:.1f} s after its port answered")
            if not page_server.hashes:
                with open(os.path.join(out, "server.log"), encoding="utf-8", errors="replace") as f:
                    for line in [x.strip() for x in f if "WebTransport" in x or "webtransport" in x][-5:]:
                        print("INFO  webtransport: the server said: " + line, flush=True)
            if page_server.hashes and run.poll() is None:
                browse(chrome, allowed, said, out)
                # X.224 Connection Confirm: TPKT 03 00, code d0 (whatever security it chose)
                answer = said.get("answer", "").split()
                check("the page of /quic-web gets RDP's first answer", answer[:2] == ["03", "00"] and answer[5:6] == ["d0"],
                      json.dumps(said) if said else "the page said nothing in 25 s")
                browse(chrome, other, refused, out)
                check("a page of another origin is refused", "error" in refused and "answer" not in refused,
                      json.dumps(refused) if refused else "the page said nothing in 25 s")
                check("the server still runs", run.poll() is None)
        finally:
            if run.poll() is None:
                t = time.time()
                run.send_signal(signal.SIGTERM)
                try:
                    run.wait(8)
                except subprocess.TimeoutExpired:
                    run.kill()
                    run.wait(8)
                if not WINDOWS:
                    check("the server stops cleanly on SIGTERM", run.returncode == 0,
                          f"exit code {run.returncode}, {time.time() - t:.1f} s")
    return fails


if __name__ == "__main__":
    sys.exit(main())
