# http-server.py <port> <directory>: python's own http.server on 127.0.0.1 with a longer waiting queue.
# python keeps 5 connections waiting, and each file is a connection of its own (HTTP/1.0). A page that
# reloads itself asks for some 25 files at once: beyond the queue Windows refuses them
# (ERR_CONNECTION_REFUSED), and the page stood still in kit run 51332440655.
import functools, http.server, sys

port, directory = int(sys.argv[1]), sys.argv[2]
http.server.ThreadingHTTPServer.request_queue_size = 128
http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(http.server.SimpleHTTPRequestHandler, directory=directory)).serve_forever()
