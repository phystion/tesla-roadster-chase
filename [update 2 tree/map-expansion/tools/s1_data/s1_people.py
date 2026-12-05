# s1_people.py  (contract S1, phase 1): flat drawings of an R15 body for the plan picture (side view), the "!" and a
# cone of light. Local frame of a body: x forward (the way he faces), y up, feet at (0, 0); H = the body's height in
# picture px. Angles in degrees from "hanging straight down", forward positive. `at` = picture px of the feet; `rot`
# turns the whole body (degrees, counter-clockwise for a body facing right) about `pivot` (local, in H units).
import math

from PIL import ImageDraw

import s1_draw as D

SKIN = (236, 190, 150)
PLAYER = {"skin": SKIN, "shirt": (232, 98, 60), "pants": (52, 60, 84), "shoes": (40, 40, 46), "hair": (72, 50, 36)}
GUARD_C = {"skin": (208, 152, 114), "shirt": (150, 186, 226), "pants": (30, 32, 40), "shoes": (18, 18, 22), "hair": (30, 30, 34),
           "cap": (26, 28, 36), "badge": (236, 190, 60), "belt": (16, 16, 20)}
STAND = {"lean": 0, "head": 0, "hipF": 4, "kneeF": 0, "hipB": -4, "kneeB": 0, "shF": 4, "elF": 8, "shB": -4, "elB": 8}
WALK = {"lean": 3, "head": 0, "hipF": 22, "kneeF": 6, "hipB": -18, "kneeB": 22, "shF": -18, "elF": 16, "shB": 20, "elB": 12}
RUN = {"lean": 16, "head": -6, "hipF": 52, "kneeF": 58, "hipB": -34, "kneeB": 40, "shF": -46, "elF": 82, "shB": 52, "elB": 78}
TORCH_Y = (230, 184, 40)


def shade(c, k):
    return tuple(int(v * k) for v in c)


def person(cv, at, H, facing=1, pose=None, col=None, rot=0.0, pivot=(0.0, 0.0), cap=False, bag=0.0, torch=None, badge=False, d=None):
    pose = dict(STAND, **(pose or {}))
    col = col or PLAYER
    rr = math.radians(rot)
    cr, sr = math.cos(rr), math.sin(rr)
    px0, py0 = pivot[0] * H, pivot[1] * H

    def T(x, y):
        x, y = x - px0, y - py0
        xr, yr = x * cr - y * sr, x * sr + y * cr
        xr, yr = xr + px0, yr + py0
        return (at[0] + facing * xr, at[1] - yr)

    def seg(a, b, w, fill):
        pa, pb = T(*a), T(*b)
        cv.line([pa, pb], fill=fill, width=w, d=d)
        cv.circle(pa[0], pa[1], w / 2, fill=fill, d=d)
        cv.circle(pb[0], pb[1], w / 2, fill=fill, d=d)

    def limb(root, a1, l1, a2, l2):
        r1 = math.radians(a1)
        m = (root[0] + math.sin(r1) * l1, root[1] - math.cos(r1) * l1)
        r2 = math.radians(a2)
        e = (m[0] + math.sin(r2) * l2, m[1] - math.cos(r2) * l2)
        return m, e

    LEG, ARM = 0.235 * H, 0.17 * H
    hip = (0.0, 0.47 * H)
    lean = math.radians(pose["lean"])
    sh = (hip[0] + math.sin(lean) * 0.33 * H, hip[1] + math.cos(lean) * 0.33 * H)
    neck = (hip[0] + math.sin(lean) * 0.36 * H, hip[1] + math.cos(lean) * 0.36 * H)
    hd = math.radians(pose["lean"] + pose["head"])
    head = (neck[0] + math.sin(hd) * 0.10 * H, neck[1] + math.cos(hd) * 0.10 * H)
    wl, wa = 0.092 * H, 0.074 * H
    out = {}
    # the back arm, the back leg
    m, e = limb(sh, pose["shB"], ARM, pose["shB"] + pose["elB"], ARM)
    seg(sh, m, wa, shade(col["shirt"], 0.82))
    seg(m, e, wa, shade(col["skin"], 0.86))
    out["handB"] = T(*e)
    m, e = limb(hip, pose["hipB"], LEG, pose["hipB"] - pose["kneeB"], LEG)
    seg(hip, m, wl, shade(col["pants"], 0.8))
    seg(m, e, wl, shade(col["pants"], 0.8))
    seg(e, (e[0] + 0.05 * H, e[1]), wl * 0.9, col["shoes"])
    # the bag on the back (bag = 0 .. 1: how full)
    if bag > 0:
        bw = (0.10 + 0.10 * bag) * H
        bh = (0.16 + 0.14 * bag) * H
        cx = -0.09 * H - bw * 0.5 + math.sin(lean) * 0.2 * H
        cy = hip[1] + 0.17 * H
        pts = [T(cx - bw / 2, cy - bh / 2), T(cx + bw / 2, cy - bh / 2), T(cx + bw / 2, cy + bh / 2), T(cx - bw / 2, cy + bh / 2)]
        cv.poly(pts, fill=(104, 80, 48), outline=(56, 42, 24), width=1.2, d=d)
        out["bag"] = T(cx, cy)
    # the torso, the head
    seg(hip, sh, 0.175 * H, col["shirt"])
    seg((hip[0], hip[1] - 0.005 * H), (hip[0] + math.sin(lean) * 0.07 * H, hip[1] + math.cos(lean) * 0.07 * H), 0.176 * H, col["pants"])
    if "belt" in col:
        b0 = (hip[0] + math.sin(lean) * 0.085 * H, hip[1] + math.cos(lean) * 0.085 * H)
        nx, ny = math.cos(lean), -math.sin(lean)
        cv.line([T(b0[0] - nx * 0.088 * H, b0[1] - ny * 0.088 * H), T(b0[0] + nx * 0.088 * H, b0[1] + ny * 0.088 * H)], fill=col["belt"], width=0.022 * H, d=d)
    hc = T(*head)
    r = 0.098 * H
    cv.rrect(hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r, r * 0.42, fill=col["skin"], d=d)
    ex, ey = T(head[0] + 0.05 * H, head[1] + 0.012 * H)  # an eye, so the way he faces reads
    cv.circle(ex, ey, 0.014 * H, fill=(30, 30, 34), d=d)
    if cap:
        cv.line([T(head[0] - 0.085 * H, head[1] + 0.085 * H), T(head[0] + 0.085 * H, head[1] + 0.085 * H)], fill=col["cap"], width=0.07 * H, d=d)
        cv.line([T(head[0] + 0.03 * H, head[1] + 0.058 * H), T(head[0] + 0.165 * H, head[1] + 0.05 * H)], fill=col["cap"], width=0.026 * H, d=d)
    else:
        cv.line([T(head[0] - 0.08 * H, head[1] + 0.08 * H), T(head[0] + 0.06 * H, head[1] + 0.085 * H)], fill=col["hair"], width=0.06 * H, d=d)
    if badge:
        bc = T(sh[0] + 0.055 * H, sh[1] - 0.09 * H)
        cv.circle(bc[0], bc[1], 0.02 * H, fill=col["badge"], d=d)
    # the front leg, the front arm
    m, e = limb(hip, pose["hipF"], LEG, pose["hipF"] - pose["kneeF"], LEG)
    seg(hip, m, wl, col["pants"])
    seg(m, e, wl, col["pants"])
    seg(e, (e[0] + 0.05 * H, e[1]), wl * 0.9, col["shoes"])
    out["footF"] = T(*e)
    m, e = limb(sh, pose["shF"], ARM, pose["shF"] + pose["elF"], ARM)
    seg(sh, m, wa, col["shirt"])
    seg(m, e, wa, col["skin"])
    out["handF"] = T(*e)
    out["head"] = hc
    out["top"] = T(head[0], head[1] + 0.14 * H)
    out["shoulder"] = T(*sh)
    out["hip"] = T(*hip)
    if torch is not None:
        # the torch in the front hand, pointing `torch` degrees under level
        ta = math.radians(-torch)
        dirx, diry = math.cos(ta), math.sin(ta)
        b = (e[0] + dirx * 0.11 * H, e[1] + diry * 0.11 * H)
        seg(e, b, 0.036 * H, TORCH_Y)
        seg((b[0] - dirx * 0.012 * H, b[1] - diry * 0.012 * H), b, 0.056 * H, (60, 60, 66))
        out["torch"] = T(*b)
        out["torch_dir"] = (facing * (dirx * cr - diry * sr), -(dirx * sr + diry * cr))
    return out


def bang(cv, x, y, h, fill=D.RED, d=None):
    # an exclamation mark h px tall, its foot at (x, y)
    w = h * 0.2
    cv.poly([(x - w, y - h), (x + w, y - h), (x + w * 0.45, y - h * 0.34), (x - w * 0.45, y - h * 0.34)], fill=fill, d=d)
    cv.circle(x, y - h * 0.1, h * 0.1, fill=fill, d=d)


def beam(cv, apex, direction, length, half_deg, fill=D.LIGHT, alpha=120):
    # a cone of light (a see-through triangle) from `apex` along `direction` (a picture vector)
    lay = cv.layer()
    dl = ImageDraw.Draw(lay)
    a = math.atan2(direction[1], direction[0])
    h = math.radians(half_deg)
    p1 = (apex[0] + length * math.cos(a - h), apex[1] + length * math.sin(a - h))
    p2 = (apex[0] + length * math.cos(a + h), apex[1] + length * math.sin(a + h))
    cv.poly([apex, p1, p2], fill=fill + (alpha,), d=dl)
    cv.put(lay)
