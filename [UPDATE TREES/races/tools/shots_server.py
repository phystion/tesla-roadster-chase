"""Track-card screenshots (races local copy, 2026-11-06): a tiny capture server for the races.rbxl Studio window.

    python -I "[UPDATE TREES/races/tools/shots_server.py" <outdir> [port]

Studio (tools/shots_preview.lua, edit mode) sets the edit camera, waits, then POSTs here; the server grabs the races
Studio window with PrintWindow (PW_RENDERFULLCONTENT: works while the window is covered) and saves it, so camera
moves and captures stay in step without a tool call per picture.

  GET  /ping                      -> "ok"
  POST /grab   {"name": str, "full": bool?}
       saves <outdir>/<name>.png = the viewport crop (vp.json), or the whole window when full / no vp.json yet
       -> {"ok", "w", "h", "win": [w, h], "iconic"}
  POST /save   {"name": str, "text": str}  -> writes <outdir>/<name> (state backups from Studio)
  POST /calib  {"a": name, "b": name}       -> finds the viewport rect from two FULL grabs of different views
                                               (the pixels that differ), writes <outdir>/vp.json

Only reads the races window; never moves, resizes or focuses it. A minimized window is shown without activation and
pushed to the back for the grab, then minimized again (as tools/city_shot.ps1 does); the reply says so ("iconic").
"""
import ctypes
import json
import os
import sys
import time
from ctypes import wintypes
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np
from PIL import Image

try:
    ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception:
    try:
        ctypes.windll.user32.SetProcessDPIAware()
    except Exception:
        pass

user32 = ctypes.WinDLL("user32", use_last_error=True)
gdi32 = ctypes.WinDLL("gdi32", use_last_error=True)

HWND, HDC, HBITMAP, HGDIOBJ = wintypes.HWND, wintypes.HDC, wintypes.HBITMAP, wintypes.HGDIOBJ
EnumWindowsProc = ctypes.WINFUNCTYPE(wintypes.BOOL, HWND, wintypes.LPARAM)
user32.EnumWindows.argtypes = [EnumWindowsProc, wintypes.LPARAM]
user32.GetWindowTextLengthW.argtypes = [HWND]
user32.GetWindowTextW.argtypes = [HWND, wintypes.LPWSTR, ctypes.c_int]
user32.IsWindowVisible.argtypes = [HWND]
user32.IsIconic.argtypes = [HWND]
user32.GetWindowRect.argtypes = [HWND, ctypes.POINTER(wintypes.RECT)]
user32.GetDC.argtypes = [HWND]
user32.GetDC.restype = HDC
user32.ReleaseDC.argtypes = [HWND, HDC]
user32.PrintWindow.argtypes = [HWND, HDC, wintypes.UINT]
user32.ShowWindow.argtypes = [HWND, ctypes.c_int]
user32.SetWindowPos.argtypes = [HWND, HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.UINT]
gdi32.CreateCompatibleDC.argtypes = [HDC]
gdi32.CreateCompatibleDC.restype = HDC
gdi32.CreateCompatibleBitmap.argtypes = [HDC, ctypes.c_int, ctypes.c_int]
gdi32.CreateCompatibleBitmap.restype = HBITMAP
gdi32.SelectObject.argtypes = [HDC, HGDIOBJ]
gdi32.SelectObject.restype = HGDIOBJ
gdi32.DeleteObject.argtypes = [HGDIOBJ]
gdi32.DeleteDC.argtypes = [HDC]


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [
        ("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG), ("biHeight", wintypes.LONG),
        ("biPlanes", wintypes.WORD), ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
        ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", wintypes.LONG), ("biYPelsPerMeter", wintypes.LONG),
        ("biClrUsed", wintypes.DWORD), ("biClrImportant", wintypes.DWORD),
    ]


gdi32.GetDIBits.argtypes = [HDC, HBITMAP, wintypes.UINT, wintypes.UINT, ctypes.c_void_p,
                            ctypes.POINTER(BITMAPINFOHEADER), wintypes.UINT]

TITLE = "races.rbxl - Roblox Studio"


def find_window():
    found = []

    def cb(h, _l):
        if user32.IsWindowVisible(h):
            n = user32.GetWindowTextLengthW(h)
            buf = ctypes.create_unicode_buffer(n + 1)
            user32.GetWindowTextW(h, buf, n + 1)
            if TITLE in buf.value:
                found.append(h)
                return False
        return True

    user32.EnumWindows(EnumWindowsProc(cb), 0)
    return found[0] if found else None


def grab_window():
    h = find_window()
    if not h:
        raise RuntimeError("no races Studio window")
    iconic = bool(user32.IsIconic(h))
    if iconic:
        user32.ShowWindow(h, 4)  # SW_SHOWNOACTIVATE
        user32.SetWindowPos(h, HWND(1), 0, 0, 0, 0, 0x13)  # HWND_BOTTOM, no size / move / activate
        time.sleep(0.9)
    r = wintypes.RECT()
    user32.GetWindowRect(h, ctypes.byref(r))
    w, hh = r.right - r.left, r.bottom - r.top
    sdc = user32.GetDC(None)
    mdc = gdi32.CreateCompatibleDC(sdc)
    bmp = gdi32.CreateCompatibleBitmap(sdc, w, hh)
    old = gdi32.SelectObject(mdc, bmp)
    ok = user32.PrintWindow(h, mdc, 2)
    bi = BITMAPINFOHEADER()
    bi.biSize = ctypes.sizeof(BITMAPINFOHEADER)
    bi.biWidth, bi.biHeight, bi.biPlanes, bi.biBitCount, bi.biCompression = w, -hh, 1, 32, 0
    buf = ctypes.create_string_buffer(w * hh * 4)
    gdi32.GetDIBits(mdc, bmp, 0, hh, buf, ctypes.byref(bi), 0)
    gdi32.SelectObject(mdc, old)
    gdi32.DeleteObject(bmp)
    gdi32.DeleteDC(mdc)
    user32.ReleaseDC(None, sdc)
    if iconic:
        user32.ShowWindow(h, 7)  # SW_SHOWMINNOACTIVE
    if not ok:
        raise RuntimeError("PrintWindow failed")
    arr = np.frombuffer(buf.raw, dtype=np.uint8).reshape(hh, w, 4)[:, :, 2::-1].copy()
    return arr, iconic


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        sys.stdout.write("[%s] %s\n" % (time.strftime("%H:%M:%S"), fmt % args))
        sys.stdout.flush()

    def reply(self, obj, code=200):
        data = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path.startswith("/ping"):
            self.reply({"ok": True})
        elif self.path.startswith("/get/"):
            path = os.path.join(OUT, os.path.basename(self.path[5:].split("?")[0]))
            if not os.path.exists(path):
                self.reply({"ok": False, "err": "missing"}, 404)
                return
            with open(path, "rb") as fh:
                data = fh.read()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        else:
            self.reply({"ok": False, "err": "unknown"}, 404)

    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(n) or b"{}")
        try:
            if self.path.startswith("/grab"):
                self.reply(self.grab(body))
            elif self.path.startswith("/save"):
                path = os.path.join(OUT, os.path.basename(body["name"]))
                with open(path, "w", encoding="utf-8") as fh:
                    fh.write(body["text"])
                self.reply({"ok": True, "path": path})
            elif self.path.startswith("/calib"):
                self.reply(self.calib(body))
            else:
                self.reply({"ok": False, "err": "unknown"}, 404)
        except Exception as e:  # report to Studio instead of hanging it
            self.reply({"ok": False, "err": repr(e)}, 500)

    def grab(self, body):
        arr, iconic = grab_window()
        name = os.path.basename(body.get("name", "grab"))
        vp = None
        vpath = os.path.join(OUT, "vp.json")
        if not body.get("full") and os.path.exists(vpath):
            with open(vpath) as fh:
                vp = json.load(fh)
        img = arr
        if vp:
            x, y, w, h = vp["x"], vp["y"], vp["w"], vp["h"]
            if arr.shape[0] < y + h or arr.shape[1] < x + w:
                raise RuntimeError("window smaller than the viewport rect: %s" % (arr.shape,))
            img = arr[y:y + h, x:x + w]
        pil = Image.fromarray(img)
        if vp and body.get("crop"):  # a box inside the viewport (preview: the 16:9 band of a wide capture)
            cx, cy, cw, ch = body["crop"]
            pil = pil.resize((int(body.get("rw", 640)), int(body.get("rh", 360))), Image.LANCZOS,
                             box=(cx, cy, cx + cw, cy + ch))
        pil.save(os.path.join(OUT, name + ".png"))
        return {"ok": True, "w": int(img.shape[1]), "h": int(img.shape[0]),
                "win": [int(arr.shape[1]), int(arr.shape[0])], "iconic": iconic, "t": time.time()}

    def calib(self, body):
        a = np.asarray(Image.open(os.path.join(OUT, body["a"] + ".png")).convert("RGB")).astype(np.int16)
        b = np.asarray(Image.open(os.path.join(OUT, body["b"] + ".png")).convert("RGB")).astype(np.int16)
        diff = np.abs(a - b).max(axis=2) > 12
        ys, xs = np.nonzero(diff)
        if len(xs) == 0:
            raise RuntimeError("the two grabs are the same")
        rect = {"x": int(xs.min()), "y": int(ys.min()), "w": int(xs.max() - xs.min() + 1),
                "h": int(ys.max() - ys.min() + 1), "changed": int(diff.sum())}
        if body.get("w") and body.get("h"):  # the camera's ViewportSize: trust it, centre on the changed box
            rect["w_vp"], rect["h_vp"] = int(body["w"]), int(body["h"])
        with open(os.path.join(OUT, "vp_calib.json"), "w") as fh:
            json.dump(rect, fh)
        return {"ok": True, "rect": rect}


if __name__ == "__main__":
    OUT = os.path.abspath(sys.argv[1])
    os.makedirs(OUT, exist_ok=True)
    port = int(sys.argv[2]) if len(sys.argv) > 2 else 58792
    print("shots_server on 127.0.0.1:%d -> %s" % (port, OUT))
    sys.stdout.flush()
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
