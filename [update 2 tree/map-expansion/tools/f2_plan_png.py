# tools/f2_plan_png.py (contract F2): reports/F2_plan.png, top down, drawn from the data: three typical places BEFORE
# (as dumped) and AFTER (as the staged slip builder and 73_road_fixes.lua leave them, from tools/f2_data/proof.json and
# corners.json): a side road's mouth on a highway, a stunt bay's end against the highway's barrier, a boost pad pair on
# a side road. What stands in grey, what F2 lays in colour, what it takes away dashed; a scale bar in each panel.
#   python -I tools/f2_plan_png.py
import sys, os, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S

rows = S.rows
B = G.boxes(rows)
proof = json.load(open(os.path.join(G.DATA, "proof.json"), encoding="utf-8"))
corners = {s["key"]: s for s in json.load(open(os.path.join(G.DATA, "corners.json"), encoding="utf-8"))["sides"]}
interior_removed = [np.array(d["p"]) for d in proof["interior_removed"]]

PANEL = 560
SCALE = 2.6  # px a stud
FONT = ImageFont.load_default()
GREY_DECK, GREY_SLIP, GREY_BAR = (120, 120, 124), (92, 92, 98), (172, 172, 178)
GROUND = (56, 78, 52)
ORANGE, CYAN, WHITE, RED, YELLOW = (240, 150, 40), (70, 220, 255), (245, 245, 245), (235, 70, 70), (255, 220, 60)


def box_from(d):
    R = np.array(d["R"])
    row = dict(p=d["p"], s=d["s"], r=[R[0, 0], R[0, 1], R[0, 2], R[1, 0], R[1, 1], R[1, 2], R[2, 0], R[2, 1], R[2, 2]], k="new", n="x", f="x", g="x", c="Part", cc=1)
    return G.Box(row)


flares = [box_from(d) for d in proof["flares"]]


def panel(title, centre, rot, draw_fn, scale=SCALE):
    img = Image.new("RGB", (PANEL, PANEL), GROUND)
    d = ImageDraw.Draw(img)
    cx, cz = centre
    ca, sa = math.cos(rot), math.sin(rot)

    def px(x, z):
        dx, dz = x - cx, z - cz
        u = dx * ca - dz * sa
        v = dx * sa + dz * ca
        return (PANEL / 2 + u * scale, PANEL / 2 + v * scale)

    def near(b, r=PANEL / scale):
        # (a long piece whose middle lies outside the panel still crosses it)
        rr = r + float(max(b.s)) / 2
        return abs(b.p[0] - cx) < rr and abs(b.p[2] - cz) < rr

    def poly(pts, fill=None, outline=None, width=1):
        P = [px(x, z) for x, z in pts]
        if len(P) >= 3:
            d.polygon(P, fill=fill, outline=outline)
            if outline and width > 1:
                d.line(P + [P[0]], fill=outline, width=width)

    draw_fn(d, px, near, poly)
    d.rectangle([0, 0, PANEL, 22], fill=(20, 20, 24))
    d.text((8, 5), title, fill=WHITE, font=FONT)
    # scale bar: the longest of 20 / 10 / 5 / 2 / 1 studs that fits a third of the panel
    bar = next(s for s in (20, 10, 5, 2, 1) if s * scale <= PANEL * 0.35 or s == 1)
    d.line([(12, PANEL - 14), (12 + bar * scale, PANEL - 14)], fill=WHITE, width=3)
    d.text((16 + bar * scale, PANEL - 20), "%d stud%s" % (bar, "" if bar == 1 else "s"), fill=WHITE, font=FONT)
    return img


def dashed(d, P, color, n=6):
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]
        for k in range(n):
            if k % 2 == 0:
                t0, t1 = k / n, (k + 1) / n
                d.line([(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0), (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)], fill=color, width=2)


def base_layer(d, px, near, poly, show_barriers, removed_style):
    for b in B:
        if b.k == "deck" and near(b):
            poly(b.footprint(), fill=GREY_DECK)
    for b in B:
        if b.k == "bay" and b.n == "Apron" and near(b):
            poly(b.footprint(), fill=GREY_DECK)
    for b in B:
        if b.k == "slip" and near(b):
            poly(b.footprint(), fill=GREY_SLIP)
    if show_barriers:
        for b in B:
            if (b.k in ("barrier", "nose") or (b.k == "bay" and b.n == "Barrier")) and near(b):
                gone = b.k == "nose" or any(np.linalg.norm(b.p - q) < 0.05 for q in interior_removed)
                if gone and removed_style:
                    dashed(d, [px(x, z) for x, z in b.footprint()], RED)
                else:
                    poly(b.footprint(), fill=(RED if b.k == "nose" else GREY_BAR))


def mouth_panel(key, after):
    s = next(x for x in S.SIDES if x["node"] + "|" + x["street"] == key)
    J, al, rt, hw, rw = S.side_frame(s)
    rot = -math.atan2(rt[2], rt[0]) + math.pi / 2  # (the road pointing down the panel)
    c = J + rt * 50

    def fn(d, px, near, poly):
        # the road ribbons near J from the floor model (the dump lacks some decks): drawn under everything
        for ch in S.net["chains"]:
            names = ch["nodes"]
            for i in range(len(names) - 1):
                a, bb = S.N[names[i]], S.N[names[i + 1]]
                if min(np.linalg.norm(G.flat(a - J)), np.linalg.norm(G.flat(bb - J))) > 400:
                    continue
                w = ch["width"] / 2
                dr = G.unit(G.flat(bb - a))
                n = np.array([-dr[2], 0, dr[0]])
                q = [a + n * w, bb + n * w, bb - n * w, a - n * w]
                poly([(p[0], p[2]) for p in q], fill=GREY_DECK)
        base_layer(d, px, near, poly, True, after)
        if after:
            kept = set(proof.get("corners_kept", []))
            for cc in corners[key]["corners"]:
                if "poly" in cc and (key + "|" + cc["kind"]) in kept:
                    poly([(p[0], p[2]) for p in cc["poly"]], fill=ORANGE, outline=(150, 80, 10))
            for fb in flares:
                if near(fb):
                    poly(fb.footprint(), fill=CYAN)
            # the stop line: across the inbound half, 3.5 past the highway's edge
            out = G.unit(G.flat(S.N[s["street"]] - J))
            rin = G.unit(np.cross(-out, [0, 1, 0]))
            at = J + out * (hw + 3.5)
            a, b = at + rin * 1.6, at + rin * (rw - 1.2)
            d.line([px(a[0], a[2]), px(b[0], b[2])], fill=WHITE, width=max(2, int(1.2 * SCALE)))
    return panel(("AFTER: " if after else "BEFORE: ") + "side road %s meets %s (%s)" % (s["edge"]["road"], s["inEdge"]["road"], key), (c[0], c[2]), rot, fn)


def bay_panel(after):
    # the end of a stunt bay against the highway's barrier: the corner the ends step flares (the first in StuntBays)
    pick = next((e for e in proof["ends"] if e["kind"] == "corner" and e["f"] == "MesaRoad"), None)
    pick = pick or next((e for e in proof["ends"] if e["kind"] == "corner"), None)
    pick = pick or (proof["ends"][0] if proof["ends"] else None)
    at = np.array(pick["at"]) if pick else np.array([0, 0, 0])
    # (the flare of this end, as 73 "ends" lays it: emulated here from the dumped piece)
    target = None
    for b in B:
        if b.k == "barrier" and b.f == pick["f"]:
            for sgn in (-1, 1):
                E = b.p + b.back * (sgn * b.s[2] / 2)
                if np.linalg.norm(E - at) < 0.05:
                    target = (b, sgn)

    def fn(d, px, near, poly):
        base_layer(d, px, near, poly, True, False)
        # the highway's deck from the road data
        for ch in S.net["chains"]:
            names = ch["nodes"]
            for i in range(len(names) - 1):
                a, bb = S.N[names[i]], S.N[names[i + 1]]
                if min(np.linalg.norm(G.flat(a - at)), np.linalg.norm(G.flat(bb - at))) > 600:
                    continue
                w = ch["width"] / 2
                dr = G.unit(G.flat(bb - a))
                n = np.array([-dr[2], 0, dr[0]])
                q = [a + n * w, bb + n * w, bb - n * w, a - n * w]
                poly([(p[0], p[2]) for p in q], fill=None, outline=(150, 150, 150))
        if after and target:
            # (2026-11-23: the notch between the two square ends filled, as 73's cornerFill lays it; no end moved)
            import f2_proof_corners as PC  # noqa
            b, sgn = target
            E = b.p + b.back * (sgn * b.s[2] / 2)
            q = next((q for q in PC.near(E) if q is not b and PC.inside(q, E, 0.1)
                      and abs(float(PC.unit(PC.flat(b.back)) @ PC.unit(PC.flat(q.back)))) < math.cos(math.radians(20))), None)
            fill = PC.corner_fill(b, sgn, PC.ts_of(b), q) if q is not None else None
            if fill:
                poly([(v[0], v[2]) for v in fill[0]], fill=CYAN, outline=(20, 110, 140))
        d.ellipse([px(at[0], at[2])[0] - 4, px(at[0], at[2])[1] - 4, px(at[0], at[2])[0] + 4, px(at[0], at[2])[1] + 4], outline=YELLOW, width=2)
    bay = min((b for b in B if b.k == "bay"), key=lambda b: np.linalg.norm(G.flat(b.p - at)))
    if after:
        title = "AFTER: the notch at %s's end / bay %s's taper filled (2 wedges)" % (pick["f"], bay.f)
    else:
        title = "BEFORE: %s's barrier ends in bay %s's taper (%.0f, %.0f)" % (pick["f"], bay.f, at[0], at[2])
    return panel(title, (at[0], at[2]), 0.0, fn, scale=60.0)


def pad_panel(after):
    pl = next(p for p in proof["pads"] if len(p["olds"]) == 2)
    c = np.array(pl["c"])
    f = np.array(pl["f"])
    rot = -math.atan2(f[2], f[0])

    def fn(d, px, near, poly):
        for ch in S.net["chains"]:
            names = ch["nodes"]
            for i in range(len(names) - 1):
                a, bb = S.N[names[i]], S.N[names[i + 1]]
                if min(np.linalg.norm(G.flat(a - c)), np.linalg.norm(G.flat(bb - c))) > 300:
                    continue
                w = ch["width"] / 2
                dr = G.unit(G.flat(bb - a))
                n = np.array([-dr[2], 0, dr[0]])
                q = [a + n * w, bb + n * w, bb - n * w, a - n * w]
                poly([(p[0], p[2]) for p in q], fill=GREY_DECK)
        if not after:
            for b in B:
                if b.k == "pad" and np.linalg.norm(b.p - c) < 20:
                    poly(b.footprint(), fill=(40, 70, 80), outline=RED, width=2)
        else:
            for b in B:
                if b.k == "pad" and np.linalg.norm(b.p - c) < 20:
                    dashed(d, [px(x, z) for x, z in b.footprint()], RED)
            r = G.unit(np.cross(f, [0, 1, 0]))
            hx, hz = 10, 13
            q = [c + r * hx + f * hz, c - r * hx + f * hz, c - r * hx - f * hz, c + r * hx - f * hz]
            poly([(p[0], p[2]) for p in q], fill=(22, 52, 62), outline=CYAN, width=2)
            # Pieces.boost's six chevrons: tips at -len/2 + 3 + k (len - 6) / 3 along the arrow, tails 0.36 w out and 0.3 w back
            for k in range(3):
                tipz = -13 + 3 + k * (26 - 6) / 3
                tip = c + f * (-tipz)
                for sx in (-1, 1):
                    tail = c + r * (sx * 20 * 0.36) + f * (-(tipz + 20 * 0.3))
                    d.line([px(tail[0], tail[2]), px(tip[0], tip[2])], fill=CYAN, width=max(2, int(1.3 * 4.0)))
    road = pl["where"].split(" ")[0]
    title = ("AFTER (68_rural_places.lua's now; 73 leaves it): one pad on %s's middle" % road) if after else ("BEFORE: the pair of bare plates on %s (as dumped)" % road)
    return panel(title, (c[0], c[2]), rot, fn, scale=4.0)


def chevrons(d, px, c, f, r, w=20.0, l=26.0, scale=4.0):
    # Pieces.boost's six chevrons: tips at -len/2 + 3 + k (len - 6) / 3 along the arrow, tails 0.36 w out and 0.3 w back
    for k in range(3):
        tipz = -l / 2 + 3 + k * (l - 6) / 3
        tip = c + f * (-tipz)
        for sx in (-1, 1):
            tail = c + r * (sx * w * 0.36) + f * (-(tipz + w * 0.3))
            d.line([px(tail[0], tail[2]), px(tip[0], tip[2])], fill=CYAN, width=max(2, int(1.3 * scale)))


def hw_pad_panel(after):
    # a highway pad of 59_fun.lua (bare, at 16.5: the old six-lane middle) on the four-lane highway of today
    pl = next(p for p in proof["pads"] if p["where"].startswith("highway Eastway"))
    c = np.array(pl["c"])
    old = np.array(pl["olds"][0])
    f = np.array(pl["f"])
    r = G.unit(np.cross(f, [0, 1, 0]))
    rot = -math.atan2(f[2], f[0])
    # the highway's centre line: the nearest 66-wide chain segment
    best = None
    for ch in S.net["chains"]:
        if ch["width"] < 60:
            continue
        names = ch["nodes"]
        for i in range(len(names) - 1):
            a, bb = S.N[names[i]], S.N[names[i + 1]]
            ab = G.flat(bb - a)
            L2 = float(ab @ ab)
            if L2 < 1e-9:
                continue
            t = min(1.0, max(0.0, float(G.flat(c - a) @ ab) / L2))
            q = a + (bb - a) * t
            dd = float(np.linalg.norm(G.flat(c - q)))
            if best is None or dd < best[0]:
                best = (dd, q, G.unit(ab), ch["width"])
    _, q, dr, width = best
    n = np.array([-dr[2], 0, dr[0]])
    side = 1 if float(G.flat(c - q) @ n) > 0 else -1

    def fn(d, px, near, poly):
        L = 120
        def strip(o0, o1, fill):
            pts = [q - dr * L + n * o0, q + dr * L + n * o0, q + dr * L + n * o1, q - dr * L + n * o1]
            poly([(p[0], p[2]) for p in pts], fill=fill)
        strip(-width / 2, width / 2, GREY_DECK)
        strip(-1, 1, (200, 170, 40))  # the double yellow (the 2-stud centre)
        for s in (-1, 1):
            strip(s * 31 - 0.3 * s, s * 31 + 0.3 * s, WHITE)  # the edge line (lanes 1 .. 31)
            for k in range(-12, 12):  # the dashed line at 16
                a0 = q + dr * (k * 10) + n * (s * 16)
                a1 = q + dr * (k * 10 + 5) + n * (s * 16)
                d.line([px(a0[0], a0[2]), px(a1[0], a1[2])], fill=WHITE, width=2)
        hx, hz = 10, 13
        P = lambda cc: [cc + r * hx + f * hz, cc - r * hx + f * hz, cc - r * hx - f * hz, cc + r * hx - f * hz]
        if not after:
            poly([(p[0], p[2]) for p in P(old)], fill=(40, 70, 80), outline=RED, width=2)
        else:
            dashed(d, [px(p[0], p[2]) for p in P(old)], RED)
            poly([(p[0], p[2]) for p in P(c)], fill=(22, 52, 62), outline=CYAN, width=2)
            chevrons(d, px, c, f, r, scale=3.4)
        # lane middles 8.5 / 23.5 marked on the edge of the panel's side
        for m in (8.5, 23.5):
            a0 = q - dr * 60 + n * (side * m)
            d.ellipse([px(a0[0], a0[2])[0] - 3, px(a0[0], a0[2])[1] - 3, px(a0[0], a0[2])[0] + 3, px(a0[0], a0[2])[1] + 3], outline=YELLOW, width=2)
    title = ("AFTER: chevrons, centred on the dashed line at 16 (6 .. 26: both lanes)" if after
             else "BEFORE: 59_fun.lua's bare plate on Eastway at 16.5 (four lanes of 15 now)")
    return panel(title, (q[0] + n[0] * side * 12, q[2] + n[2] * side * 12), rot, fn, scale=3.4)


panels = [mouth_panel("MXWW_23|MXRU_01_001", False), mouth_panel("MXWW_23|MXRU_01_001", True),
          bay_panel(False), bay_panel(True), hw_pad_panel(False), hw_pad_panel(True), pad_panel(False), pad_panel(True)]
W, H = PANEL * 2 + 30, PANEL * 4 + 130
img = Image.new("RGB", (W, H), (14, 14, 18))
d = ImageDraw.Draw(img)
d.text((10, 8), "F2: road repairs at the highways (contract F2, 2026-11-23). Grey: what stands. Colour: what F2 lays. Red dashed: what it takes away (kept).", fill=WHITE, font=FONT)
d.text((10, 24), "Orange: corner paving (73 floors). Cyan: barrier ends (flares; row 2: the notch fill) and the game's own boost pad with its six chevrons. White: the stop line; lane lines. Yellow: the corner / lane middles.", fill=WHITE, font=FONT)
for i, p in enumerate(panels):
    x = 10 + (i % 2) * (PANEL + 10)
    y = 44 + (i // 2) * (PANEL + 20)
    img.paste(p, (x, y))
out = os.path.join(G.MX, "reports", "F2_plan.png")
img.save(out)
print("saved", out, img.size)
