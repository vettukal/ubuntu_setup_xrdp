#!/usr/bin/env python3
"""Send a key to a window on :0 via XTEST (no xdotool needed).

Usage: sendkey.py <key> [window-id]
  key: return/enter, escape, space, w/a/s/d, up/down/left/right, or a raw keycode.
  window-id: optional hex/dec X window id to focus first (e.g. 0x8e00001).
"""
import ctypes
import sys
import time

X11 = ctypes.CDLL("libX11.so.6")
Xtst = ctypes.CDLL("libXtst.so.6")

X11.XOpenDisplay.restype = ctypes.c_void_p
X11.XOpenDisplay.argtypes = [ctypes.c_char_p]
X11.XSetInputFocus.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong]
X11.XFlush.argtypes = [ctypes.c_void_p]
X11.XCloseDisplay.argtypes = [ctypes.c_void_p]
Xtst.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]

KEYS = {
    "return": 36, "enter": 36, "escape": 9, "space": 65,
    "up": 111, "down": 116, "left": 113, "right": 114,
    "w": 25, "a": 38, "s": 39, "d": 40, "e": 26,
    "q": 24, "i": 31, "j": 44, "k": 45, "l": 46,
    "z": 52, "x": 53, "c": 54, "v": 55, "b": 56, "f": 41, "h": 43,
    "tab": 23, "shift": 50, "ctrl": 37, "alt": 64,
}


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2
    key = sys.argv[1].lower()
    wid = int(sys.argv[2], 0) if len(sys.argv) > 2 else 0
    # optional hold time in ms (default 60) and repeat count (default 1)
    hold_ms = int(sys.argv[3]) if len(sys.argv) > 3 else 60
    repeat = int(sys.argv[4]) if len(sys.argv) > 4 else 1

    keycode = KEYS.get(key)
    if keycode is None:
        try:
            keycode = int(key)
        except ValueError:
            print(f"unknown key {key!r}", file=sys.stderr)
            return 2

    dpy = X11.XOpenDisplay(b":0")
    if not dpy:
        print("cannot open display :0", file=sys.stderr)
        return 1
    try:
        if wid:
            # Raise + focus so the WM and the game treat it as foreground.
            X11.XRaiseWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
            X11.XRaiseWindow(dpy, wid)
            X11.XSetInputFocus(dpy, wid, 2, 0)  # RevertToParent=2, CurrentTime=0
            X11.XFlush(dpy)
            time.sleep(0.2)
        for _ in range(repeat):
            Xtst.XTestFakeKeyEvent(dpy, keycode, 1, 0)
            X11.XFlush(dpy)
            time.sleep(hold_ms / 1000.0)
            Xtst.XTestFakeKeyEvent(dpy, keycode, 0, 0)
            X11.XFlush(dpy)
            time.sleep(0.15)
    finally:
        X11.XCloseDisplay(dpy)
    print(f"sent {key} (keycode {keycode}) x{repeat} to window {hex(wid) if wid else 'focused'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
