#!/usr/bin/env python3
"""A full-screen GTK 4 window that redraws moving colour bands on every frame-clock tick, until it
is stopped (test/linux-host/inside.sh, fullscreen_close). From freerdp-comp-shadow-g4's
content.v2.py (2026-11-20), the bed where a closed full-screen window left its last frame on the
client: when it closes, GNOME records one picture of the desktop, then cursor-only buffers.
    fullscreen-anim.py <width> <height> [window]   (window: a window of that size, as a video plays)"""
import sys
import time

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Graphene", "1.0")
from gi.repository import Gdk, Graphene, Gtk  # noqa: E402


class Bands(Gtk.Widget):
    def __init__(self, w, h):
        super().__init__()
        self.set_size_request(w, h)

    drawn = 0
    since = time.monotonic()

    def do_snapshot(self, snap):
        w, h = self.get_width(), self.get_height()
        t = time.monotonic()
        # its own frame rate, every 5 s on stdout (the soak trace reads it)
        Bands.drawn += 1
        if t - Bands.since >= 5.0:
            print(f"anim {time.time():.1f}: {Bands.drawn} frames drawn in {t - Bands.since:.1f} s", flush=True)
            Bands.drawn, Bands.since = 0, t
        for i in range(0, w, 16):
            v = ((i + int(t * 400)) % 256) / 255.0
            c = Gdk.RGBA()
            c.red, c.green, c.blue, c.alpha = v, 1.0 - v, (v * 3) % 1.0, 1.0
            snap.append_color(c, Graphene.Rect().init(i, 0, 16, h))


def on_activate(app):
    win = Gtk.ApplicationWindow(application=app, title="fullscreen anim")
    area = Bands(int(sys.argv[1]), int(sys.argv[2]))
    area.add_tick_callback(lambda widget, clock: widget.queue_draw() or True)
    win.set_child(area)
    if not (len(sys.argv) > 3 and sys.argv[3] == "window"):
        win.fullscreen()
    win.present()


app = Gtk.Application(application_id="org.freerdp.kittest.fullscreen")
app.connect("activate", on_activate)
app.run([sys.argv[0]])
