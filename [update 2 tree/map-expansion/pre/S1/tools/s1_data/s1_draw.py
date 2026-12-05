# s1_draw.py  (contract S1, phase 1): drawing helpers for the plan picture (Pillow only; everything is drawn at SS x
# and scaled down once at the end). Floor plans are drawn from s1_floors.FLOORS and the sim's results, to scale.
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402

SS = 2  # supersampling
FONTS = "C:/Windows/Fonts/"
_fc = {}


def font(px, bold=False, mono=False):
    key = (px, bold, mono)
    if key not in _fc:
        name = ("consolab.ttf" if bold else "consola.ttf") if mono else ("segoeuib.ttf" if bold else "segoeui.ttf")
        try:
            _fc[key] = ImageFont.truetype(FONTS + name, int(px * SS))
        except Exception:
            _fc[key] = ImageFont.truetype(FONTS + ("arialbd.ttf" if bold else "arial.ttf"), int(px * SS))
    return _fc[key]


# colours
INK = (34, 38, 46)
SOFT = (104, 110, 122)
PAPER = (250, 249, 245)
PANEL = (255, 255, 255)
LINE = (208, 206, 198)
WALL = (58, 62, 72)
FLOOR = (236, 232, 222)
LOT = (232, 238, 226)
WALK = (206, 206, 200)
ROAD = (120, 122, 128)
GLASS = (86, 178, 214)
GOLD = (236, 176, 34)
GOLD_EDGE = (150, 104, 10)
GUARD = (36, 92, 190)
LIGHT = (255, 214, 72)
THIEF = (22, 148, 82)
RED = (214, 52, 52)
TODAY = (150, 150, 150)
KIND = {
    "shelf": ((74, 82, 98), (40, 44, 54)),
    "wallshelf": ((96, 100, 112), (54, 58, 66)),
    "fridge": ((70, 112, 150), (36, 62, 90)),
    "slots": ((126, 60, 80), (70, 30, 44)),
    "cage": ((92, 78, 50), (52, 42, 24)),
    "pillar": ((60, 60, 66), (30, 30, 34)),
    "safe": ((84, 90, 100), (44, 48, 56)),
    "counter": ((198, 164, 120), (120, 92, 60)),
    "case": ((176, 214, 226), (84, 140, 160)),
    "low": ((206, 196, 170), (130, 120, 96)),
}


class Canvas:
    def __init__(self, w, h, bg=PAPER):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * SS, h * SS), bg + (255,))
        self.d = ImageDraw.Draw(self.im)

    def layer(self):
        return Image.new("RGBA", self.im.size, (0, 0, 0, 0))

    def put(self, layer):
        self.im = Image.alpha_composite(self.im, layer)
        self.d = ImageDraw.Draw(self.im)

    def save(self, path):
        out = self.im.resize((self.w, self.h), Image.LANCZOS).convert("RGB")
        out.save(path, optimize=True)
        return out.size

    # ---- primitives in picture px (floats), scaled by SS here
    def rect(self, x0, y0, x1, y1, fill=None, outline=None, width=1, d=None):
        d = d or self.d
        a = [min(x0, x1) * SS, min(y0, y1) * SS, max(x0, x1) * SS, max(y0, y1) * SS]
        d.rectangle(a, fill=fill, outline=outline, width=max(1, int(round(width * SS))))

    def rrect(self, x0, y0, x1, y1, r, fill=None, outline=None, width=1, d=None):
        d = d or self.d
        d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS, y1 * SS], radius=r * SS, fill=fill, outline=outline, width=max(1, int(round(width * SS))))

    def line(self, pts, fill=INK, width=1, d=None, joint="curve"):
        d = d or self.d
        d.line([(x * SS, y * SS) for (x, y) in pts], fill=fill, width=max(1, int(round(width * SS))), joint=joint)

    def dash(self, pts, fill=INK, width=1, on=6, off=4, d=None):
        # a dashed polyline (lengths in picture px)
        d = d or self.d
        acc, draw_on = 0.0, True
        left = on
        prev = pts[0]
        seg = [prev]
        for p in pts[1:]:
            x0, y0 = prev
            x1, y1 = p
            L = math.hypot(x1 - x0, y1 - y0)
            pos = 0.0
            while L - pos > 1e-9:
                step = min(left, L - pos)
                pos += step
                left -= step
                q = (x0 + (x1 - x0) * pos / L, y0 + (y1 - y0) * pos / L)
                seg.append(q)
                if left <= 1e-9:
                    if draw_on and len(seg) > 1:
                        self.line(seg, fill, width, d)
                    draw_on = not draw_on
                    left = on if draw_on else off
                    seg = [q]
            prev = p
        if draw_on and len(seg) > 1:
            self.line(seg, fill, width, d)

    def poly(self, pts, fill=None, outline=None, width=1, d=None):
        d = d or self.d
        d.polygon([(x * SS, y * SS) for (x, y) in pts], fill=fill, outline=outline, width=max(1, int(round(width * SS))) if outline else 0)

    def circle(self, x, y, r, fill=None, outline=None, width=1, d=None):
        d = d or self.d
        d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=fill, outline=outline, width=max(1, int(round(width * SS))))

    def text(self, x, y, s, px=12, fill=INK, bold=False, anchor="la", mono=False, d=None, stroke=0, stroke_fill=None):
        d = d or self.d
        d.text((x * SS, y * SS), s, font=font(px, bold, mono), fill=fill, anchor=anchor, stroke_width=int(stroke * SS), stroke_fill=stroke_fill)

    def text_w(self, s, px=12, bold=False, mono=False):
        return self.d.textlength(s, font=font(px, bold, mono)) / SS

    def arrow(self, x0, y0, x1, y1, fill=INK, width=1.5, head=7, d=None):
        self.line([(x0, y0), (x1, y1)], fill, width, d)
        self.head(x0, y0, x1, y1, fill, head, d)

    def head(self, x0, y0, x1, y1, fill=INK, head=7, d=None):
        a = math.atan2(y1 - y0, x1 - x0)
        p1 = (x1 - head * math.cos(a - 0.42), y1 - head * math.sin(a - 0.42))
        p2 = (x1 - head * math.cos(a + 0.42), y1 - head * math.sin(a + 0.42))
        self.poly([(x1, y1), p1, p2], fill=fill, d=d)


# ---------------------------------------------------------------------------------------------------------------
# A FLOOR PLAN, to scale: the lot, the sidewalk, today's footprint in grey, the new shop, its shelves and items,
# the guard's round with his light at two moments, the careful thief's way.
#   ox, oy = picture px of the frame's origin (u 0, d 0: the middle of the front on the sidewalk's inner edge)
#   k = px per stud; the street is at the bottom (d grows upward), u to the right
# ---------------------------------------------------------------------------------------------------------------
def floor_plan(cv, key, res, ox, oy, k, moments=None, thief="careful", show_lot=True, labels=True):
    fl = F.FLOORS[key]
    F.RULES["take_hold"] = F.RULES["take_all"] / len(fl["items"])
    grid = S.Grid(fl)
    patrol = S.Patrol(fl["route"], F.RULES["guard_walk"], F.RULES["turn_rate"], F.RULES["fillet"])

    def P(u, d):
        return (ox + u * k, oy - d * k)

    U, D = fl["U"], fl["D"]
    OU, OD = fl["outer"]["u"], fl["outer"]["d1"]
    lot = fl["lot"]
    # the street, the sidewalk, the lot
    if show_lot:
        x0, y0 = P(lot["u0"] - 6, -17)
        x1, y1 = P(lot["u1"] + 6, -10)
        cv.rect(x0, y0, x1, y1, fill=ROAD)
        x0, y0 = P(lot["u0"] - 6, -10)
        x1, y1 = P(lot["u1"] + 6, 0)
        cv.rect(x0, y0, x1, y1, fill=WALK)
        x0, y0 = P(lot["u0"], lot["d0"])
        x1, y1 = P(lot["u1"], lot["d1"])
        cv.rect(x0, y0, x1, y1, fill=LOT)
        pts = [P(lot["u0"], lot["d0"]), P(lot["u1"], lot["d0"]), P(lot["u1"], lot["d1"]), P(lot["u0"], lot["d1"]), P(lot["u0"], lot["d0"])]
        cv.dash(pts, fill=(120, 140, 110), width=1.2, on=7, off=5)
    # the new shop: apron, walls
    a0 = P(-OU - 0.4, 0.2)
    a1 = P(OU + 0.4, 3)
    cv.rect(a0[0], a0[1], a1[0], a1[1], fill=(196, 196, 192))
    o0 = P(-OU, 2)
    o1 = P(OU, OD)
    cv.rect(o0[0], o0[1], o1[0], o1[1], fill=WALL)
    i0 = P(-U, F.ROOM_D0)
    i1 = P(U, D)
    cv.rect(i0[0], i0[1], i1[0], i1[1], fill=FLOOR)
    # the front: glass where the kit's windows are (everything but the piers and the door)
    door = fl["door"]
    piers = fl.get("piers", [])
    g0 = P(-U, 2)
    g1 = P(U, F.ROOM_D0)
    cv.rect(g0[0], g0[1], g1[0], g1[1], fill=GLASS)
    for (pu0, pu1) in piers:
        q0, q1 = P(pu0, 2), P(pu1, F.ROOM_D0)
        cv.rect(q0[0], q0[1], q1[0], q1[1], fill=WALL)
    q0, q1 = P(door[0], 1.6), P(door[1], F.ROOM_D0 + 0.05)
    cv.rect(q0[0], q0[1], q1[0], q1[1], fill=FLOOR)
    # the door's leaf, open
    hinge = P(door[0], 2.6)
    tip = P(door[0] + 0.5, 2.6 + (door[1] - door[0]) * 0.92)
    cv.line([hinge, tip], fill=(60, 120, 150), width=1.6)
    # the light at two moments (under the shelves' drawing: a fan stops at a tall block)
    lay = cv.layer()
    dl = ImageDraw.Draw(lay)
    for (t, _lab) in (moments or []):
        gu, gd, h, _ = patrol.pose(t)
        fan = grid.fan(gu, gd, h, n=64)
        cv.poly([P(u, d) for (u, d) in fan], fill=LIGHT + (120,), d=dl)
    cv.put(lay)
    # the blocks
    for b in fl["blocks"]:
        fill, edge = KIND.get(b["kind"], KIND["shelf"])
        tall = b["h"] >= F.RULES["tall"]
        p0, p1 = P(b["u0"], b["d0"]), P(b["u1"], b["d1"])
        if tall:
            cv.rect(p0[0], p0[1], p1[0], p1[1], fill=fill, outline=edge, width=1)
        else:
            cv.rect(p0[0], p0[1], p1[0], p1[1], fill=fill, outline=edge, width=1)
            # low: a hatch, so it reads as "he sees over it"
            x0, x1 = min(p0[0], p1[0]), max(p0[0], p1[0])
            y0, y1 = min(p0[1], p1[1]), max(p0[1], p1[1])
            step = 5
            n = int((x1 - x0 + y1 - y0) / step) + 1
            for i in range(1, n):
                a = x0 + i * step
                xa, ya = a, y0
                xb, yb = a - (y1 - y0), y1
                if xa > x1:
                    ya += xa - x1
                    xa = x1
                if xb < x0:
                    yb -= x0 - xb
                    xb = x0
                if ya < yb:
                    cv.line([(xa, ya), (xb, yb)], fill=edge + (255,), width=0.5)
    # today's footprint, in grey
    td = fl["today"]
    pts = [P(-td["u"], td["d0"]), P(td["u"], td["d0"]), P(td["u"], td["d1"]), P(-td["u"], td["d1"]), P(-td["u"], td["d0"])]
    cv.dash(pts, fill=TODAY, width=1.6, on=5, off=4)
    # the guard's round
    n = 400
    pts = []
    for i in range(n + 1):
        gu, gd, h, _ = patrol.pose0(patrol.period * i / n)
        pts.append(P(gu, gd))
    cv.dash(pts, fill=GUARD, width=1.5, on=7, off=4)
    for frac in (0.06, 0.31, 0.56, 0.81):
        t = patrol.period * frac
        a = patrol.pose0(t)
        b = patrol.pose0(t + 0.25)
        if a[3] and b[3]:
            pa, pb = P(a[0], a[1]), P(b[0], b[1])
            cv.head(pa[0], pa[1], pb[0], pb[1], fill=GUARD, head=8)
    for w in fl["route"]:
        if w.get("look") is not None:
            c = P(w["u"], w["d"])
            cv.rect(c[0] - 3.2, c[1] - 3.2, c[0] + 3.2, c[1] + 3.2, fill=(255, 255, 255), outline=GUARD, width=1.4)
            for (look, _hold) in w["look"]:
                a = math.radians(look)
                cv.line([c, (c[0] + 9 * math.cos(a), c[1] - 9 * math.sin(a))], fill=GUARD, width=1.2)
    # the careful thief's way
    shown = res.get(thief, {}).get("shown") if res else None
    if shown:
        path = shown["path"]
        pts = []
        last = None
        for (n_, u, d, m, tk) in path:
            if last is None or (u, d) != last:
                pts.append((u, d))
                last = (u, d)
        # smooth the staircase a little (two passes of corner cutting), keep the ends
        for _ in range(2):
            if len(pts) > 2:
                q = [pts[0]]
                for i in range(len(pts) - 1):
                    a, b = pts[i], pts[i + 1]
                    q.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
                    q.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
                q.append(pts[-1])
                pts = q
        pp = [P(u, d) for (u, d) in pts]
        cv.line(pp, fill=(255, 255, 255), width=4.2)
        cv.line(pp, fill=THIEF, width=2.2)
        # arrows along it
        total = sum(math.hypot(pp[i + 1][0] - pp[i][0], pp[i + 1][1] - pp[i][1]) for i in range(len(pp) - 1))
        marks = [total * f for f in (0.08, 0.2, 0.33, 0.46, 0.59, 0.72, 0.85, 0.96)]
        acc = 0.0
        mi = 0
        for i in range(len(pp) - 1):
            L = math.hypot(pp[i + 1][0] - pp[i][0], pp[i + 1][1] - pp[i][1])
            while mi < len(marks) and acc + L >= marks[mi] and L > 0:
                f = (marks[mi] - acc) / L
                x = pp[i][0] + (pp[i + 1][0] - pp[i][0]) * f
                y = pp[i][1] + (pp[i + 1][1] - pp[i][1]) * f
                a = math.atan2(pp[i + 1][1] - pp[i][1], pp[i + 1][0] - pp[i][0])
                cv.head(x - 6 * math.cos(a), y - 6 * math.sin(a), x + 4 * math.cos(a), y + 4 * math.sin(a), fill=THIEF, head=9)
                mi += 1
            acc += L
        # where he stands and waits (2 s or more in one cell, not a take)
        dt = shown["dt"]
        run_c, run_n, run_take = None, 0, False
        waits = []
        for (n_, u, d, m, tk) in path + [(None, None, None, None, None)]:
            if (u, d) == run_c:
                run_n += 1
                run_take = run_take or (tk is not None and tk >= 0)
            else:
                if run_c is not None and run_n * dt >= 2.0 and not run_take:
                    waits.append((run_c, run_n * dt))
                run_c, run_n, run_take = (u, d), 1, (tk is not None and tk >= 0)
        for (c, secs) in waits:
            q = P(c[0], c[1])
            cv.circle(q[0], q[1], 5.6, fill=(255, 255, 255), outline=THIEF, width=2.0)
            if labels:
                cv.text(q[0] + 8.5, q[1] - 1, "%.0f s" % secs, px=13.5, fill=THIEF, bold=True, anchor="lm", stroke=2, stroke_fill=(255, 255, 255))
    # the items
    order = {}
    if shown:
        for j, (n_, i, u, d) in enumerate(shown["takes"]):
            order[i] = j + 1
    for i, it in enumerate(fl["items"]):
        c = P(it["u"], it["d"])
        r = 8.6
        cv.circle(c[0], c[1], r, fill=GOLD, outline=GOLD_EDGE, width=1.5)
        if labels:
            cv.text(c[0], c[1] - 0.8, str(order.get(i, i + 1)), px=12.5, fill=(60, 40, 0), bold=True, anchor="mm")
    # the guard at the two moments
    for (t, lab) in (moments or []):
        gu, gd, h, _ = patrol.pose(t)
        c = P(gu, gd)
        a = math.radians(h)
        cv.line([c, (c[0] + 13 * math.cos(a), c[1] - 13 * math.sin(a))], fill=GUARD, width=2.2)
        cv.circle(c[0], c[1], 6.6, fill=GUARD, outline=(255, 255, 255), width=1.6)
        if labels and lab:
            cv.text(c[0] - 15 * math.cos(a), c[1] + 15 * math.sin(a), lab, px=15, fill=GUARD, bold=True, anchor="mm", stroke=2.2, stroke_fill=(255, 255, 255))
    return grid, patrol, P
