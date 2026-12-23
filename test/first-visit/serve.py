# serve.py <site> <port file>: python's own http.server (HTTP/1.0, no COOP/COEP), as in
# test/windows-host.ps1, that also keeps the visit's lines: GET /__log gives and empties them.
import functools, http.server, json, os, sys, threading, time

site, portfile = sys.argv[1:3]
lines, lock, t0 = [], threading.Lock(), [time.time()]


def say(*a):
    with lock:
        lines.append([round(time.time() - t0[0], 3), *a])


class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        if self.path == "/__log":
            with lock:
                body = json.dumps(lines).encode("utf-8")
                lines.clear()
                t0[0] = time.time()
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        name = self.path + (" (worker)" if self.headers.get("Service-Worker") == "script" else "")
        say("GET", name)
        try:
            super().do_GET()
            say("done", name)
        except OSError as e:
            say("aborted", name, type(e).__name__)


# python keeps 5 connections waiting; Windows refuses the next one (ERR_CONNECTION_REFUSED in the page),
# Linux lets it try again. QUEUE sets another length.
http.server.ThreadingHTTPServer.request_queue_size = int(os.environ.get("QUEUE", "5"))
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(H, directory=site))
s.daemon_threads = True
with open(portfile + ".new", "w", encoding="utf-8") as f:
    f.write(str(s.server_address[1]))
os.replace(portfile + ".new", portfile)
s.serve_forever()
