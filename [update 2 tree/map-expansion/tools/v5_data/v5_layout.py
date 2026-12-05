# V5 design: the dive HUD's layout per device, in the HUD's own units (UIController._resize's rule), as the spec gives it.
# Run: python -I v5_layout.py  (prints the table; layout() is imported by the plan picture)
# ASSUMED (the builders read the real ones at run time: GuiService:GetGuiInset, the ScreenGui's AbsoluteSize / safe area, the
# TouchGui's JumpButton): Roblox's top bar 36 px on phones, 58 on tablets / PC, 0 on a TV; notch / home-bar insets as listed;
# a TV's title-safe margin 5 % a side (our own layout keeps to it).

DEVICES = [
    # name, W, H, insets (left, right, topbar, bottom), kind ("touch" | "keyboard" | "gamepad"), tv
    ("iPhone SE 667x375", 667, 375, (0, 0, 36, 0), "touch", False),
    ("iPhone 12-14 844x390", 844, 390, (47, 47, 36, 21), "touch", False),
    ("iPhone Pro Max 932x430", 932, 430, (59, 59, 36, 21), "touch", False),
    ("Android 640x360", 640, 360, (0, 0, 36, 0), "touch", False),
    ("iPad 1024x768", 1024, 768, (0, 0, 58, 0), "touch", False),
    ("iPad Pro 1366x1024", 1366, 1024, (0, 0, 58, 20), "touch", False),
    ("PC 1920x1080", 1920, 1080, (0, 0, 58, 0), "keyboard", False),
    ("TV 1920x1080", 1920, 1080, (96, 96, 54, 54), "gamepad", True),  # (title-safe 5 % as the insets)
]

def ui_scale(gw, gh, tv):
    phone = min(gw, gh) < 520
    dx, dy = (844, 390) if phone else (1280, 720)
    s = max(0.5, min(3.2, min(gw / dx, gh / dy)))
    if tv and not phone:
        s = min(3.2, s * 1.15)
    return s, phone

def layout(dev):
    name, W, H, (L, R, T, B), kind, tv = dev
    x0, x1, y0, y1 = L, W - R, T, H - B
    gw, gh = x1 - x0, y1 - y0
    if tv:  # the TV's UI scale is the whole screen's (the title-safe margins are ours)
        s, phone = ui_scale(W, H, True)
    else:
        s, phone = ui_scale(gw, gh, False)
    touch = kind == "touch"
    tablet = touch and not phone
    T15 = 1.5 if tablet else 1.0     # ui.tabletK: the HUD's touch things on tablets
    TB = 1.3 if tablet else 1.0      # the round touch buttons (BOOST / FLY) on tablets
    out = {"name": name, "W": W, "H": H, "safe": (x0, y0, x1, y1), "s": s, "phone": phone, "tablet": tablet, "kind": kind, "tv": tv}
    m = 12 if phone else 20
    # the cash bar (Hud.buildCash; the money HUD: never moved)
    compact = phone or touch
    tk = 1.12 if tablet else 1.0
    shrink = 0.85 if compact else 0.87
    cashH = (28 if phone else (36 if compact else 56)) * tk * shrink
    cashW = (150 if phone else (190 if compact else 320)) * tk * shrink
    bottom = max(4, m - 6) if compact else m
    out["cash"] = (x0 + m * s, y1 - (bottom + cashH) * s, x0 + (m + cashW) * s, y1 - bottom * s)
    # Roblox's jump button (TouchGui; small screens 70 px at (W-95, H-90), else 120 px at (W-170, H-210)), touch only
    if touch:
        small = min(W, H) <= 500
        js = 70 if small else 120
        jx, jy = (x1 - 95, y1 - 90) if small else (x1 - 170, y1 - 210)
        out["jump"] = (jx, jy, jx + js, jy + js)
    # THE READOUT (bottom centre): the speed pill's family: 34 / 40 units tall (x1.5 on tablets), text 22 / 26
    rh = (34 if phone else 40) * T15
    font = (22 if phone else 26) * T15
    rw = 10.5 * font + 28
    off = 6 if phone else 10
    if tv:
        off = max(off, 0)  # (the TV's insets already hold the title-safe margin)
    cx = (x0 + x1) / 2
    out["readout"] = (cx - rw * s / 2, y1 - (off + rh) * s, cx + rw * s / 2, y1 - off * s)
    out["readoutUnits"] = (rw, rh, font, off)
    # THE GLIDER BUTTON
    if touch:
        dmm = 84 * TB
        jx0, jy0, jx1, jy1 = out["jump"]
        bcx = (jx0 + jx1) / 2
        bb = jy0 - 12 * s
        out["glider"] = (bcx - dmm * s / 2, bb - dmm * s, bcx + dmm * s / 2, bb)
        out["gliderUnits"] = dmm
    else:
        dmm = 76
        bcx = cx + 200 * s
        bb = y1 - off * s
        out["glider"] = (bcx - dmm * s / 2, bb - dmm * s, bcx + dmm * s / 2, bb)
        out["gliderUnits"] = dmm
    # LAND IN TARGET (centre at 34 % of the safe height): 46 / 56 units tall, text 24 / 30
    ph = 46 if phone else 56
    pf = 24 if phone else 30
    pw = 40 + 14 * 0.66 * pf + 40
    pcy = y0 + 0.34 * gh
    out["prompt"] = (cx - pw * s / 2, pcy - ph * s / 2, cx + pw * s / 2, pcy + ph * s / 2)
    out["promptUnits"] = (pw, ph, pf)
    # the minimap (approx.: 124 units on phones, 170 else), top right
    mm = 124 if phone else 170
    mr = 4 if phone else m
    out["minimap"] = (x1 - (mr + mm) * s, y0 + 8 * s, x1 - mr * s, y0 + (8 + mm) * s)
    # the film's SKY DIVE (the film's gui: no insets; low in the middle over the bottom bar's edge) and SKIP (the safe area)
    dw, dh = (256, 60) if phone else (348, 78)
    bar = 0.128 * H
    dby = H - bar - 0.025 * H
    out["skydive"] = (W / 2 - dw * s / 2, dby - (dh + (5 if phone else 6)) * s, W / 2 + dw * s / 2, dby)
    sh = 34 if phone else 40
    out["skip"] = (x1 - (12 if phone else 18) * s - 2.6 * sh * s, y0 + (8 if phone else 12) * s, x1 - (12 if phone else 18) * s, y0 + ((8 if phone else 12) + sh) * s)
    return out

def clear(a, b, gap=0):
    return a[2] + gap <= b[0] or b[2] + gap <= a[0] or a[3] + gap <= b[1] or b[3] + gap <= a[1]

def main():
    print(f"{'device':26} {'s':>6} {'readout px (w x h)':>20} {'glider px':>10} {'prompt px':>16} checks")
    for dev in DEVICES:
        o = layout(dev)
        r, g, p = o["readout"], o["glider"], o["prompt"]
        x0, y0, x1, y1 = o["safe"]
        inside = all(x0 <= b[0] and b[2] <= x1 and y0 <= b[1] and b[3] <= y1 for b in (r, g, p))
        ok = [("inside", inside), ("readout/cash", clear(r, o["cash"], 4)), ("glider/minimap", clear(g, o["minimap"], 4)),
              ("glider/readout", clear(g, r, 4))]
        if "jump" in o:
            ok.append(("glider/jump", clear(g, o["jump"], 4)))
            ok.append(("readout/jump", clear(r, o["jump"], 4)))
        bad = [k for k, v in ok if not v]
        print(f"{o['name']:26} {o['s']:6.3f} {r[2]-r[0]:9.0f} x {r[3]-r[1]:5.0f}  {g[2]-g[0]:9.0f} {p[2]-p[0]:9.0f} x {p[3]-p[1]:4.0f}  {'ok' if not bad else 'FAIL ' + ','.join(bad)}")
    print("units: readout", layout(DEVICES[1])["readoutUnits"], "tablet", layout(DEVICES[4])["readoutUnits"])

if __name__ == "__main__":
    main()
