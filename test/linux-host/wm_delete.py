"""Close a window as a window manager's close button does (freerdp-comp-sdl-g4, 2026-12-03).

Sends the window a WM_PROTOCOLS ClientMessage carrying WM_DELETE_WINDOW (ICCCM, "Window Deletion"): the
application decides what closing means. xdotool's windowclose destroys the window instead
(XDestroyWindow), which no close button does. Python's ctypes and libX11 only (no compiler, no
python3-xlib in the image).

    DISPLAY=:99 python3 wm_delete.py <window id>
"""

import ctypes
import sys


class _ClientMessage(ctypes.Structure):
    _fields_ = [("type", ctypes.c_int), ("serial", ctypes.c_ulong), ("send_event", ctypes.c_int),
                ("display", ctypes.c_void_p), ("window", ctypes.c_ulong),
                ("message_type", ctypes.c_ulong), ("format", ctypes.c_int),
                ("l", ctypes.c_long * 5)]


class _XEvent(ctypes.Union):
    _fields_ = [("xclient", _ClientMessage), ("pad", ctypes.c_long * 24)]


CLIENT_MESSAGE = 33


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: wm_delete.py <window id>", file=sys.stderr)
        return 2
    x = ctypes.CDLL("libX11.so.6")
    x.XOpenDisplay.restype = ctypes.c_void_p
    x.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x.XInternAtom.restype = ctypes.c_ulong
    x.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
    x.XSendEvent.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_long,
                             ctypes.POINTER(_XEvent)]
    x.XFlush.argtypes = [ctypes.c_void_p]
    x.XCloseDisplay.argtypes = [ctypes.c_void_p]
    d = x.XOpenDisplay(None)
    if not d:
        print("wm_delete.py: no display", file=sys.stderr)
        return 1
    window = int(sys.argv[1], 0)
    ev = _XEvent()
    ev.xclient.type = CLIENT_MESSAGE
    ev.xclient.window = window
    ev.xclient.message_type = x.XInternAtom(d, b"WM_PROTOCOLS", 0)
    ev.xclient.format = 32
    ev.xclient.l[0] = x.XInternAtom(d, b"WM_DELETE_WINDOW", 0)
    ok = x.XSendEvent(d, window, 0, 0, ctypes.byref(ev))
    x.XFlush(d)
    x.XCloseDisplay(d)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
