# s1_plan.py  (contract S1, phase 1, 2026-11-23): draws reports/S1_plan.png from s1_floors.py (the rules' numbers and
# the three floors) and s1_results.json (the sim's answers: run s1_sim.py first). Everything to scale.
#   python -I s1_plan.py [out.png]
import json
import math
import os
import sys

from PIL import ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s1_floors as F  # noqa: E402
import s1_draw as D  # noqa: E402
import s1_people as PP  # noqa: E402

R = F.RULES
RES = json.load(open(os.path.join(HERE, "s1_results.json")))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(HERE, "..", "..", "reports", "S1_plan.png"))

W, H = 3000, 2290
cv = D.Canvas(W, H)
INK, SOFT = D.INK, D.SOFT


def money(v):
    return "${:,}".format(int(v))


def pay(k, n):
    return int(math.floor(R["reward"] * R["full_bonus"] * k / n + 0.5))


def heading(x, y, letter, text, sub=None):
    cv.rrect(x, y, x + 46, y + 46, 10, fill=INK)
    cv.text(x + 23, y + 22, letter, px=27, fill=(255, 255, 255), bold=True, anchor="mm")
    cv.text(x + 60, y + 22, text, px=28, fill=INK, bold=True, anchor="lm")
    if sub:
        cv.text(x + 60 + cv.text_w(text, 28, True) + 18, y + 24, sub, px=19, fill=SOFT, anchor="lm")


def panel(x0, y0, x1, y1):
    cv.rrect(x0, y0, x1, y1, 14, fill=D.PANEL, outline=D.LINE, width=1.5)


def dim_v(x, y0, y1, label, side=1, colour=INK, px=18):
    # a vertical measure with ticks and a label beside it
    cv.line([(x, y0), (x, y1)], fill=colour, width=1.6)
    for y in (y0, y1):
        cv.line([(x - 6, y), (x + 6, y)], fill=colour, width=1.6)
    cv.text(x + side * 10, (y0 + y1) / 2, label, px=px, fill=colour, bold=True, anchor=("lm" if side > 0 else "rm"))


# ===================================================================================================================
# the title
# ===================================================================================================================
cv.text(40, 22, "S1  The stores become real shops: take things off the shelves, a guard with a torch, no lasers", px=40, bold=True)
cv.text(42, 78, "The plan to look at before anything is built (phase 1). Drawn to scale from the same numbers as S1_design.md.   "
        "U = the user's number;  every other number, name and floor plan is the S1 agent's proposal.", px=20, fill=SOFT)

# ===================================================================================================================
# (a) three floor plans on their lots
# ===================================================================================================================
AY = 124
heading(40, AY, "a", "Three of the nine shops, to scale on their lots", "street at the bottom; the door, the frame and the map mark stay where they are today")
K = 10.2
PLAN_TOP = AY + 118
D_TOP, D_BOT = 50.0, -13.0
plan_h = (D_TOP - D_BOT) * K
SHOW = [
    ("minimart", (-36.6, 33.4), [(0.30, "A"), (0.60, "B")]),
    ("chips", (-39.0, 39.0), [(0.165, "A"), (0.60, "B")]),
    ("jeweler", (-37.0, 37.0), [(0.30, "A"), (0.71, "B")]),
]
x = 40
panels = {}
for key, (ua, ub), moments in SHOW:
    fl = F.FLOORS[key]
    res = RES[key]
    w = (ub - ua) * K
    panel(x, PLAN_TOP - 62, x + w, PLAN_TOP + plan_h + 158)
    cv.text(x + 18, PLAN_TOP - 50, fl["name"], px=30, bold=True)
    cv.text(x + 18 + cv.text_w(fl["name"], 30, True) + 14, PLAN_TOP - 41, "%s  (%s)   lot %g x %g" % (
        fl["city"], fl["id"], fl["lot"]["u1"] - fl["lot"]["u0"], fl["lot"]["d1"] - fl["lot"]["d0"]), px=19, fill=SOFT)
    # the plan, clipped to its window
    ox, oy = x - ua * K, PLAN_TOP + D_TOP * K
    sub = D.Canvas(int(w), int(plan_h), bg=(244, 243, 238))
    per = res["period"]
    D.floor_plan(sub, key, res, ox - x, oy - PLAN_TOP, K, moments=[(per * f, lab) for (f, lab) in moments], thief="careful")
    cv.im.paste(sub.im, (int(x * D.SS), int(PLAN_TOP * D.SS)))
    cv.d = ImageDraw.Draw(cv.im)
    cv.rect(x, PLAN_TOP, x + w, PLAN_TOP + plan_h, outline=D.LINE, width=1.2)

    def P(u, d, ox=ox, oy=oy):
        return (ox + u * K, oy - d * K)

    # words on the plan
    lot = fl["lot"]
    if lot["d1"] > D_TOP or lot["u1"] > ub:
        cv.text(x + 12, PLAN_TOP + 9, ("the lot goes on: %g wide, to d %g" % (lot["u1"] - lot["u0"], lot["d1"])) if lot["u1"] > ub else ("the lot goes on to d %g" % lot["d1"]),
                px=16, fill=(96, 120, 86), anchor="la")
    else:
        q = P(lot["u1"], lot["d1"])
        cv.text(q[0] - 8, q[1] + 6, "lot", px=16, fill=(96, 120, 86), anchor="ra")
    q = P(ua + 1.2, -11.5)
    cv.text(q[0], q[1], "street", px=16, fill=(236, 236, 236), anchor="lm")
    q = P(ua + 1.2, -5)
    cv.text(q[0], q[1], "sidewalk", px=16, fill=(90, 90, 90), anchor="lm")
    td = fl["today"]
    q = P(td["u"], td["d0"])
    cv.text(q[0] - 4, q[1] + 3, "today's shop", px=15, fill=(96, 96, 96), bold=True, anchor="ra")
    q = P((fl["door"][0] + fl["door"][1]) / 2, -1.9)
    cv.text(q[0], q[1], "door", px=16, fill=INK, bold=True, anchor="mm")
    for b in fl["blocks"]:
        if b["kind"] == "counter" and b["name"] in ("Counter", "Ledge"):
            q = P((b["u0"] + b["u1"]) / 2, (b["d0"] + b["d1"]) / 2)
            cv.text(q[0], q[1], "till", px=15, fill=(70, 50, 30), bold=True, anchor="mm")
    # the scale bar
    sx, sy = x + w - 20 - 10 * K, PLAN_TOP + plan_h - 16
    cv.line([(sx, sy), (sx + 10 * K, sy)], fill=INK, width=3)
    for xx in (sx, sx + 10 * K):
        cv.line([(xx, sy - 6), (xx, sy + 6)], fill=INK, width=2)
    cv.text(sx + 5 * K, sy - 9, "10 studs", px=16, fill=INK, bold=True, anchor="md")
    # the facts under it
    n = res["N"]
    c, p = res["careful"], res["perfect"]
    caught = sum(1 for r in res["careless"] if r["result"] == "caught")
    ty = PLAN_TOP + plan_h + 14
    rows = [
        ("room", "%g x %g inside (today 26 x %g), ceiling %g (today 10)" % (2 * fl["U"], fl["D"] - F.ROOM_D0, fl["today"]["d1"] - 5.5 if key != "minimart" else 21.5, R["ceiling"])),
        ("items", "%d gold items, %.1f s to take each;  his round %.0f s" % (n, R["take_all"] / n, res["period"])),
        ("careful thief", "all %d unseen and out in %.0f s  (%.0f .. %.0f by when he walks in)" % (n, c["mean"], c["min"], c["max"])),
        ("others", "the quickest possible %.0f s;  careless: caught %d of 8" % (p["mean"], caught)),
    ]
    for i, (a, b) in enumerate(rows):
        cv.text(x + 18, ty + i * 34, a, px=19, fill=(D.THIEF if a == "careful thief" else SOFT), bold=True)
        cv.text(x + 158, ty + i * 34, b, px=19, fill=INK)
    panels[key] = (x, w)
    x += w + 26

# ---- how to read it + the rules in one look (the column on the right)
LX = x
LW = W - 40 - LX
panel(LX, PLAN_TOP - 62, LX + LW, PLAN_TOP + plan_h + 158)
ly = PLAN_TOP - 44
cv.text(LX + 20, ly, "How to read the plans", px=24, bold=True)
ly += 44


LEG = {"n": 0, "y0": 0}


def legend_row(draw_icon, text, sub=None):
    # two columns of five
    if LEG["n"] == 0:
        LEG["y0"] = ly
    col, row = LEG["n"] // 5, LEG["n"] % 5
    lx = LX + 22 + col * (LW - 30) / 2
    yy = LEG["y0"] + row * 54
    draw_icon(lx, yy + 13)
    cv.text(lx + 70, yy + 2, text, px=18.5, fill=INK, bold=True)
    if sub:
        cv.text(lx + 70, yy + 26, sub, px=15.5, fill=SOFT)
    LEG["n"] += 1


legend_row(lambda a, b: cv.rect(a, b - 11, a + 56, b + 11, fill=D.KIND["shelf"][0], outline=D.KIND["shelf"][1]), "tall: 6.5 or more", "hides you, stops his light")


def low_icon(a, b):
    cv.rect(a, b - 11, a + 56, b + 11, fill=D.KIND["case"][0], outline=D.KIND["case"][1])
    for i in range(1, 9):
        cv.line([(a + i * 7, b - 11), (a + i * 7 - 12, b + 11)], fill=D.KIND["case"][1], width=0.6)


legend_row(low_icon, "low: counters, cases", "he sees over them")
legend_row(lambda a, b: cv.rect(a, b - 6, a + 56, b + 6, fill=D.GLASS), "glass shop front", "you see in from the street")
legend_row(lambda a, b: (cv.circle(a + 28, b, 10, fill=D.GOLD, outline=D.GOLD_EDGE, width=1.6), cv.text(a + 28, b - 1, "3", px=13, bold=True, fill=(60, 40, 0), anchor="mm")), "an item to take", "in the thief's order")


def round_icon(a, b):
    cv.dash([(a, b), (a + 56, b)], fill=D.GUARD, width=2, on=9, off=5)
    cv.rect(a + 22, b - 5, a + 32, b + 5, fill=(255, 255, 255), outline=D.GUARD, width=1.6)


legend_row(round_icon, "the guard's round", "square: stops and looks")


def light_icon(a, b):
    lay = cv.layer()
    dl = ImageDraw.Draw(lay)
    cv.poly([(a + 4, b), (a + 58, b - 15), (a + 58, b + 15)], fill=D.LIGHT + (150,), d=dl)
    cv.put(lay)
    cv.circle(a + 6, b, 6.5, fill=D.GUARD, outline=(255, 255, 255), width=1.4)


legend_row(light_icon, "his torch, twice (A, B)", "%g long, %g degrees" % (R["sight_range"], 2 * R["sight_half_angle"]))


def thief_icon(a, b):
    cv.line([(a, b), (a + 56, b)], fill=D.THIEF, width=3)
    cv.head(a + 30, b, a + 44, b, fill=D.THIEF, head=11)


legend_row(thief_icon, "the careful thief's way", "never lit while carrying")
legend_row(lambda a, b: cv.circle(a + 28, b, 6.5, fill=(255, 255, 255), outline=D.THIEF, width=2.2), "he waits here", "the seconds beside it")
legend_row(lambda a, b: cv.dash([(a, b - 9), (a + 56, b - 9), (a + 56, b + 9), (a, b + 9), (a, b - 9)], fill=D.TODAY, width=2, on=6, off=4), "today's shop", "31 wide, ceiling 10")
legend_row(lambda a, b: (cv.rect(a, b - 10, a + 56, b + 10, fill=D.LOT), cv.dash([(a, b - 10), (a + 56, b - 10), (a + 56, b + 10), (a, b + 10), (a, b - 10)], fill=(120, 140, 110), width=1.4, on=7, off=5)), "the lot it stands on", "as measured 11-22")

ly = LEG["y0"] + 5 * 54
ly += 8
cv.line([(LX + 20, ly), (LX + LW - 20, ly)], fill=D.LINE, width=1.5)
ly += 14
cv.text(LX + 20, ly, "The rules in one look", px=24, bold=True)
ly += 40
RULE_ROWS = [
    ("pay", "all N items = 150 % of $5,000 = $7,500", "U"),
    ("", "fewer: the same share for each item", "U"),
    ("after", "the 2:00 getaway, the 10 min wait: as today", "U"),
    ("room", "ceiling %g clear (today 10); shelves %g" % (R["ceiling"], R["shelf"]), ""),
    ("take", "hold the prompt %g s / N  (8 items: %g s each)" % (R["take_all"], R["take_all"] / 8), ""),
    ("guard", "walks %g, runs %g, carries at %g  (you run 16)" % (R["guard_walk"], R["guard_run"], R["guard_carry"]), ""),
    ("sight", "a cone %g long, %g degrees, swinging %g" % (R["sight_range"], 2 * R["sight_half_angle"], R["sweep_amp"]), ""),
    ("", "+ %g all round him; tall things stop it" % R["near_radius"], ""),
    ("", "only someone CARRYING an item counts", "U"),
    ("notice", "%.1f s in his light, then \"!\" for %.1f s" % (R["notice"], R["alert"]), ""),
    ("catch", "within %g: over his shoulder, items back," % R["catch_reach"], "U"),
    ("", "set down outside; no fine, no wait", "U"),
    ("gives up", "%g s without seeing you, or you are out" % R["lost"], ""),
]
for (a, b, who) in RULE_ROWS:
    cv.text(LX + 20, ly, a, px=18, fill=SOFT, bold=True)
    cv.text(LX + 108, ly, b, px=18, fill=INK)
    if who:
        cv.rrect(LX + LW - 44, ly + 1, LX + LW - 18, ly + 24, 6, fill=(226, 240, 230), outline=(120, 170, 130))
        cv.text(LX + LW - 31, ly + 12, who, px=14, fill=(40, 110, 60), bold=True, anchor="mm")
    ly += 31

# ===================================================================================================================
# (b) the side view: the ceiling against a player and the guard
# ===================================================================================================================
BY = PLAN_TOP + plan_h + 186
BX0, BX1 = 40, 1330
heading(BX0, BY, "b", "From the side: the ceiling against a player and the guard", "Mini Mart, cut along the door and an aisle")
panel(BX0, BY + 58, BX1, BY + 58 + 560)
S2 = 23.0
gx = BX0 + 176  # picture x of d = 0 (the sidewalk's inner edge)
gy = BY + 58 + 500  # picture y of the shop's floor


def Q(d, y):
    return (gx + d * S2, gy - y * S2)


mm = F.FLOORS["minimart"]
DD = mm["D"]
# the ground: street, sidewalk (0.3 under the floor), the lot's ground under the shop
cv.rect(BX0 + 14, Q(0, -1.1)[1], Q(-10, 0)[0], BY + 58 + 546, fill=D.ROAD)
cv.rect(Q(-10, 0)[0], Q(0, -0.3)[1], Q(0, 0)[0], BY + 58 + 546, fill=D.WALK)
cv.rect(Q(0, 0)[0], Q(0, -0.3)[1], BX1 - 14, BY + 58 + 546, fill=(214, 212, 204))
cv.text(Q(-5, 0)[0], Q(0, -1.25)[1], "sidewalk", px=15, fill=(90, 90, 90), anchor="mm")
# the shop: apron and floor slab, the back wall, the roof, the front (kit 15 + fascia to 18.5)
TOP = R["ceiling"]
cv.rect(Q(0.2, 0)[0], Q(0, 0)[1], Q(DD + 1, 0)[0], Q(0, -0.3)[1] + 4, fill=(150, 150, 150))
cv.rect(Q(DD, 0)[0], Q(0, TOP)[1], Q(DD + 1, 0)[0], Q(0, 0)[1], fill=D.WALL)
cv.rect(Q(3, 0)[0], Q(0, TOP + 1.2)[1], Q(DD + 1.3, 0)[0], Q(0, TOP)[1], fill=D.WALL)
# the front: the doorway (7.5), glass over it to 12.5, the kit's top trim to 15, the sign fascia to 18.5
cv.rect(Q(2, 0)[0], Q(0, 15)[1], Q(4, 0)[0], Q(0, 12.5)[1], fill=(188, 180, 164))
cv.rect(Q(2.6, 0)[0], Q(0, 12.5)[1], Q(3.0, 0)[0], Q(0, 7.5)[1], fill=D.GLASS)
cv.rect(Q(2, 0)[0], Q(0, 7.9)[1], Q(4, 0)[0], Q(0, 7.5)[1], fill=(120, 124, 132))
cv.rect(Q(1.6, 0)[0], Q(0, 18.5)[1], Q(4, 0)[0], Q(0, 15)[1], fill=(206, 62, 54))
cv.rect(Q(3, 0)[0], Q(0, TOP + 1.2)[1], Q(4, 0)[0], Q(0, 15)[1], fill=D.WALL)
cv.text(Q(1.3, 0)[0], Q(0, 16.75)[1], "sign", px=15, fill=(206, 62, 54), bold=True, anchor="rm")
# the awning
cv.poly([Q(2, 12.3), Q(0.4, 10.9), Q(2, 10.9)], fill=(38, 150, 84))
# behind the cut: the gondola beside the aisle (lighter), the coolers at the back
for b in mm["blocks"]:
    if b["name"] in ("Gondola2a", "Gondola2b"):
        a0, a1 = Q(b["d0"], b["h"]), Q(b["d1"], 0)
        cv.rect(a0[0], a0[1], a1[0], a1[1], fill=(176, 180, 190), outline=(120, 124, 136), width=1.2)
        for hh in (2.2, 4.6):
            cv.line([Q(b["d0"], hh), Q(b["d1"], hh)], fill=(120, 124, 136), width=1.2)
            cv.rect(Q(b["d0"] + 0.4, hh + 1.5)[0], Q(0, hh + 1.5)[1], Q(b["d1"] - 0.4, 0)[0], Q(0, hh + 0.15)[1], fill=(218, 150, 110) if hh < 3 else (226, 200, 120))
    if b["name"] == "Coolers":
        a0, a1 = Q(b["d0"], b["h"]), Q(b["d1"], 0)
        cv.rect(a0[0], a0[1], a1[0], a1[1], fill=D.KIND["fridge"][0], outline=D.KIND["fridge"][1], width=1.2)
# today's ceiling
ty10 = Q(0, 10)[1]
cv.dash([(Q(4, 0)[0], ty10), (Q(DD, 0)[0], ty10)], fill=D.RED, width=2.2, on=12, off=8)
cv.text(Q(5.2, 0)[0], ty10 - 6, "today's ceiling: 10", px=18, fill=D.RED, bold=True, anchor="ld")
# the ceiling lamps (down cones)
for dl_ in (11.5, 28.5):
    c = Q(dl_, TOP)
    cv.rect(c[0] - 12, c[1], c[0] + 12, c[1] + 7, fill=(246, 240, 214))
# the guard in the aisle with his torch, a player in front of the shelf's end
GH = R["guard_tall"] * S2
PH = R["body_tall"] * S2
o = PP.person(cv, Q(28.6, 0), GH, -1, dict(PP.WALK, shF=42, elF=38), PP.GUARD_C, cap=True, badge=True, torch=14)
PP.beam(cv, o["torch"], o["torch_dir"], 11.0 * S2, 15)
o2 = PP.person(cv, Q(10.6, 0), PH, 1, PP.STAND, PP.PLAYER, bag=0.6)
# measures
dim_v(Q(DD + 2.6, 0)[0], Q(0, TOP)[1], Q(0, 0)[1], "", side=1)
cv.text(Q(DD + 2.9, 0)[0], Q(0, TOP / 2)[1] - 12, "ceiling", px=18, fill=INK, bold=True, anchor="lm")
cv.text(Q(DD + 2.9, 0)[0], Q(0, TOP / 2)[1] + 12, "%g clear" % TOP, px=18, fill=INK, bold=True, anchor="lm")
cv.dash([Q(DD + 1.3, TOP), Q(DD + 3.2, TOP)], fill=INK, width=1.2, on=4, off=3)
dim_v(Q(30.9, 0)[0], Q(0, R["guard_tall"])[1], Q(0, 0)[1], "guard %g" % R["guard_tall"], side=1, colour=D.GUARD)
dim_v(Q(8.2, 0)[0], Q(0, R["body_tall"])[1], Q(0, 0)[1], "player %g" % R["body_tall"], side=-1, colour=(190, 80, 40))
cv.text(Q(17, 0)[0], Q(0, R["shelf"])[1] - 6, "shelf %g" % R["shelf"], px=18, fill=(70, 74, 86), bold=True, anchor="md")
cv.text(Q(17, 0)[0], Q(0, R["shelf"])[1] - 28, "(beside the aisle)", px=15, fill=SOFT, anchor="md")
dim_v(Q(-2.0, 0)[0], Q(0, 18.5)[1], Q(0, 0)[1], "front 18.5", side=-1)
cv.text(Q(4.5, 0)[0], Q(0, 8.2)[1], "door 7.5", px=16, fill=(90, 96, 108), bold=True, anchor="ld")
cv.text(Q(36.3, 0)[0], Q(0, 8.3)[1], "coolers 9", px=15, fill=D.KIND["fridge"][1], bold=True, anchor="rm")
cv.text(BX0 + 22, BY + 58 + 14, "The kit's shop front stays (15 tall, door 7.5); a sign band takes it to 18.5. Inside %g clear: the camera has room over a 7.5 shelf." % TOP, px=18, fill=SOFT)

# ===================================================================================================================
# (c) the guard, front view
# ===================================================================================================================
CX0, CX1 = 1356, 1990
heading(CX0, BY, "c", "The guard")
panel(CX0, BY + 58, CX1, BY + 58 + 560)
S3 = 54.0
fx, fy = CX0 + 250, BY + 58 + 520  # his feet's middle
GC = PP.GUARD_C


def G(xs, ys):
    return (fx + xs * S3, fy - ys * S3)


# (a body 7.06 tall, in studs: legs to 3.3, torso to 5.6, head to 7.06 with the cap)
# the torch's light first (under him): from his right hand (the picture's left), down and out
hand = G(-1.95, 3.25)
lay = cv.layer()
dl = ImageDraw.Draw(lay)
cv.poly([G(-2.25, 2.95), G(-4.35, 0.02), G(-1.05, 0.02)], fill=D.LIGHT + (130,), d=dl)
cv.put(lay)
# legs and boots
for sgn in (-1, 1):
    cv.rrect(G(sgn * 0.52 - 0.42, 0)[0], G(0, 3.35)[1], G(sgn * 0.52 + 0.42, 0)[0], G(0, 0.42)[1], 12, fill=GC["pants"])
    cv.rrect(G(sgn * 0.56 - 0.5, 0)[0], G(0, 0.62)[1], G(sgn * 0.56 + 0.5, 0)[0], G(0, 0)[1], 10, fill=GC["shoes"])
# torso (the shirt), belt
cv.rrect(G(-1.0, 0)[0], G(0, 5.62)[1], G(1.0, 0)[0], G(0, 3.15)[1], 16, fill=GC["shirt"])
cv.rect(G(-1.0, 0)[0], G(0, 3.5)[1], G(1.0, 0)[0], G(0, 3.15)[1], fill=GC["belt"])
cv.rect(G(-0.16, 0)[0], G(0, 3.52)[1], G(0.16, 0)[0], G(0, 3.13)[1], fill=(200, 170, 70))
cv.line([G(0, 5.4), G(0, 3.5)], fill=PP.shade(GC["shirt"], 0.82), width=2.5)
# collar, badge (his left chest = the picture's right), shoulder marks
cv.poly([G(-0.34, 5.62), G(0, 5.2), G(0.34, 5.62)], fill=PP.shade(GC["shirt"], 0.86))
cv.poly([G(0.42, 5.0), G(0.74, 5.0), G(0.74, 4.72), G(0.58, 4.52), G(0.42, 4.72)], fill=GC["badge"], outline=(150, 110, 20), width=1.5)
for sgn in (-1, 1):
    cv.rect(G(sgn * 0.82 - 0.16, 0)[0], G(0, 5.6)[1], G(sgn * 0.82 + 0.16, 0)[0], G(0, 5.46)[1], fill=(30, 40, 70))
# his left arm (the picture's right), hanging: sleeve to the elbow, the forearm skin, the hand
cv.line([G(1.22, 5.35), G(1.36, 4.3)], fill=GC["shirt"], width=0.52 * S3)
cv.circle(G(1.22, 5.35)[0], G(1.22, 5.35)[1], 0.26 * S3, fill=GC["shirt"])
cv.line([G(1.36, 4.25), G(1.42, 3.3)], fill=GC["skin"], width=0.44 * S3)
cv.circle(G(1.42, 3.22)[0], G(1.42, 3.22)[1], 0.25 * S3, fill=GC["skin"])
# his right arm (the picture's left): out and forward with the torch
cv.line([G(-1.22, 5.35), G(-1.6, 4.35)], fill=GC["shirt"], width=0.52 * S3)
cv.circle(G(-1.22, 5.35)[0], G(-1.22, 5.35)[1], 0.26 * S3, fill=GC["shirt"])
cv.line([G(-1.62, 4.3), G(-1.9, 3.45)], fill=GC["skin"], width=0.44 * S3)
cv.circle(hand[0], hand[1], 0.25 * S3, fill=GC["skin"])
# the torch: a yellow body, a dark head, the lens
cv.line([G(-1.82, 3.5), G(-2.2, 3.02)], fill=PP.TORCH_Y, width=0.24 * S3)
cv.line([G(-2.16, 3.07), G(-2.34, 2.85)], fill=(54, 54, 60), width=0.38 * S3)
cv.circle(G(-2.36, 2.82)[0], G(-2.36, 2.82)[1], 0.13 * S3, fill=(255, 244, 190))
# neck, head, face, cap
cv.rect(G(-0.24, 0)[0], G(0, 5.82)[1], G(0.24, 0)[0], G(0, 5.55)[1], fill=PP.shade(GC["skin"], 0.9))
cv.rrect(G(-0.72, 0)[0], G(0, 6.98)[1], G(0.72, 0)[0], G(0, 5.72)[1], 20, fill=GC["skin"])
for sgn in (-1, 1):
    cv.circle(G(sgn * 0.27, 6.3)[0], G(0, 6.3)[1], 0.075 * S3, fill=(28, 28, 32))
    cv.line([G(sgn * 0.14, 6.52), G(sgn * 0.42, 6.56)], fill=(50, 36, 26), width=3.5)
cv.line([G(-0.2, 5.98), G(0.2, 5.98)], fill=(120, 70, 50), width=3)
cv.rrect(G(-0.8, 0)[0], G(0, 7.3)[1], G(0.8, 0)[0], G(0, 6.72)[1], 14, fill=GC["cap"])
cv.rrect(G(-0.9, 0)[0], G(0, 6.82)[1], G(0.9, 0)[0], G(0, 6.64)[1], 6, fill=(14, 15, 20))
cv.rect(G(-0.2, 0)[0], G(0, 7.14)[1], G(0.2, 0)[0], G(0, 6.9)[1], fill=GC["badge"])
cv.line([(CX0 + 16, fy), (CX1 - 16, fy)], fill=(170, 170, 166), width=2)
dim_v(CX0 + 30, G(0, R["guard_tall"])[1], fy, "", side=1, colour=D.GUARD)
cv.text(CX0 + 22, G(0, 7.06)[1] - 6, "%g tall" % R["guard_tall"], px=17, fill=D.GUARD, bold=True, anchor="ld")


def callout(tx, ty, lines, to, anchor="la"):
    for i, s in enumerate(lines):
        cv.text(tx, ty + i * 21, s, px=16.5, fill=INK, bold=(i == 0), anchor=anchor)
    ax = tx + (-6 if anchor == "la" else 6)
    cv.line([(ax, ty + 10), to], fill=(120, 124, 132), width=1.3)
    cv.circle(to[0], to[1], 3.2, fill=(120, 124, 132))


callout(CX0 + 392, BY + 58 + 18, ["a dark cap", "Roblox's own, free"], G(0.7, 7.05))
callout(CX0 + 392, BY + 58 + 86, ["light blue shirt,", "short sleeves", "(colours on the body:", "no shirt to load)"], G(0.95, 5.25))
callout(CX0 + 392, BY + 58 + 190, ["gold badge (1 part)"], G(0.75, 4.86))
callout(CX0 + 392, BY + 58 + 232, ["black belt, trousers,", "boots"], G(0.98, 3.32))
callout(CX0 + 52, BY + 58 + 176, ["the torch (3 parts)", "in his right hand:", "its light is what", "he sees"], G(-2.05, 3.3))
cv.text(CX0 + 20, BY + 58 + 16, "A dressed R15 person,", px=17, fill=SOFT)
cv.text(CX0 + 20, BY + 58 + 38, "built by code like the", px=17, fill=SOFT)
cv.text(CX0 + 20, BY + 58 + 60, "bank clerks; not the", px=17, fill=SOFT)
cv.text(CX0 + 20, BY + 58 + 82, "police (they are navy).", px=17, fill=SOFT)
cv.text(CX0 + 392, BY + 58 + 300, "a head taller than", px=16.5, fill=D.GUARD, bold=True)
cv.text(CX0 + 392, BY + 58 + 321, "a player (%g), as all" % R["body_tall"], px=16.5, fill=D.GUARD)
cv.text(CX0 + 392, BY + 58 + 342, "the game's people are", px=16.5, fill=D.GUARD)

# ===================================================================================================================
# (e) the pay table for N = 8
# ===================================================================================================================
EX0, EX1 = 2016, W - 40
heading(EX0, BY, "e", "Pay, for a shop of 8 items")
_tw = cv.text_w("Pay, for a shop of 8 items", 28, True)
cv.rrect(EX0 + 60 + _tw + 16, BY + 9, EX0 + 60 + _tw + 50, BY + 37, 7, fill=(226, 240, 230), outline=(120, 170, 130))
cv.text(EX0 + 60 + _tw + 33, BY + 22.5, "U", px=17, fill=(40, 110, 60), bold=True, anchor="mm")
panel(EX0, BY + 58, EX1, BY + 58 + 560)
N8 = 8
tx0 = EX0 + 26
ty0 = BY + 58 + 22
cols = [tx0, tx0 + 150, tx0 + 362, tx0 + 600]
cv.text(cols[0], ty0, "carried out", px=18, fill=SOFT, bold=True)
cv.text(cols[1], ty0, "share of $7,500", px=18, fill=SOFT, bold=True)
cv.text(cols[2] + 150, ty0, "pay", px=18, fill=SOFT, bold=True, anchor="ra")
cv.text(cols[3], ty0, "against today's $5,000", px=18, fill=SOFT, bold=True)
rowh = 47
barw = 250
for k in range(1, N8 + 1):
    yy = ty0 + 36 + (k - 1) * rowh
    amt = pay(k, N8)
    if k % 2 == 0:
        cv.rect(EX0 + 12, yy - 6, EX1 - 12, yy + rowh - 8, fill=(246, 245, 240))
    # the items as dots
    for j in range(N8):
        cxx = cols[0] + 8 + j * 15.5
        if j < k:
            cv.circle(cxx, yy + 16, 6, fill=D.GOLD, outline=D.GOLD_EDGE, width=1.2)
        else:
            cv.circle(cxx, yy + 16, 6, fill=None, outline=(200, 196, 186), width=1.2)
    cv.text(cols[1], yy + 2, "%d / 8" % k, px=21, bold=True)
    cv.text(cols[1] + 64, yy + 4, "= %.2f %%" % (100.0 * R["full_bonus"] * k / N8) if (100.0 * R["full_bonus"] * k / N8) % 1 else "= %.0f %%" % (100.0 * R["full_bonus"] * k / N8), px=18, fill=SOFT)
    cv.text(cols[2] + 150, yy, money(amt), px=24, bold=True, anchor="ra", fill=(D.THIEF if amt >= R["reward"] else INK))
    # a bar against today's flat 5,000
    bx = cols[3]
    full = barw * amt / (R["reward"] * R["full_bonus"])
    cv.rect(bx, yy + 6, bx + barw, yy + 26, fill=(236, 234, 226))
    cv.rect(bx, yy + 6, bx + full, yy + 26, fill=(D.THIEF if amt >= R["reward"] else (150, 190, 160)))
    xm = bx + barw * R["reward"] / (R["reward"] * R["full_bonus"])
    cv.line([(xm, yy + 1), (xm, yy + 31)], fill=D.RED, width=2)
cv.text(cols[3] + barw * 2 / 3, ty0 + 36 + N8 * rowh + 2, "today: $5,000", px=16, fill=D.RED, bold=True, anchor="ma")
fy_ = ty0 + 36 + N8 * rowh + 34
cv.text(tx0, fy_, "One item = $7,500 / N, whatever it is; rounded to the nearest dollar (a half goes up).", px=18, fill=INK)
cv.text(tx0, fy_ + 28, "6 of 8 already beats today's $5,000. Caught by the guard: nothing lost but the items in hand.", px=18, fill=INK)
cv.text(tx0, fy_ + 56, "Paid by the store's own quest when the 2:00 getaway is won, as today; nothing new is saved.", px=18, fill=SOFT)

# ===================================================================================================================
# (d) the catch, in five frames
# ===================================================================================================================
DY = BY + 58 + 560 + 26
heading(40, DY, "d", "The catch, in five frames", "what happens to someone he sees carrying; nobody else's items move")
FY0 = DY + 58
FW = (W - 80 - 4 * 18) / 5.0
FH = 400
SC = 21.0  # px per stud in the frames
CAPS = [
    ("1  SEEN", "In his light %.1f s while carrying: the \"!\" fills, stands %.1f s." % (R["notice"], R["alert"])),
    ("2  CHASED", "He runs %g, you run 16. Out of the door with what you hold = the getaway." % R["guard_run"]),
    ("3  PICKED UP", "Within %g studs: over his shoulder (%.1f s). You cannot move." % (R["catch_reach"], R["grab"])),
    ("4  ITEMS BACK", "Every item you took flies back to its place on the shelf."),
    ("5  PUT DOWN", "Outside the door. No fine, no wait: walk back in."),
]
for i in range(5):
    x0 = 40 + i * (FW + 18)
    panel(x0, FY0, x0 + FW, FY0 + FH + 92)
    fl_y = FY0 + FH - 34  # the floor line
    # the room: floor, back wall tone
    cv.rect(x0 + 2, FY0 + 2, x0 + FW - 2, fl_y, fill=(238, 235, 226))
    cv.rect(x0 + 2, fl_y, x0 + FW - 2, FY0 + FH, fill=(206, 200, 186))
    GHs, PHs = R["guard_tall"] * SC, R["body_tall"] * SC

    def shelf(xa, wide=4.2, items=(1, 1, 1), tall=R["shelf"]):
        # a shelf unit seen from the aisle, with gold items on it (1 = there, 0 = its place empty)
        ya = fl_y - tall * SC
        cv.rect(xa, ya, xa + wide * SC, fl_y, fill=(86, 94, 110), outline=(46, 50, 60), width=1.5)
        spots = []
        for r_, hh in enumerate((1.3, 3.5, 5.6)):
            yy = fl_y - hh * SC
            cv.rect(xa + 4, yy, xa + wide * SC - 4, yy + 5, fill=(190, 194, 200))
            cv.rect(xa + 8, yy - 1.4 * SC, xa + wide * SC * 0.52, yy, fill=((200, 96, 80), (224, 190, 96), (96, 150, 190))[r_])
            sx_ = xa + wide * SC * 0.76
            spots.append((sx_, yy - 0.5 * SC))
            if items[r_]:
                cv.rrect(sx_ - 0.42 * SC, yy - 0.95 * SC, sx_ + 0.42 * SC, yy, 4, fill=D.GOLD, outline=D.GOLD_EDGE, width=1.4)
            else:
                cv.dash([(sx_ - 0.42 * SC, yy - 0.95 * SC), (sx_ + 0.42 * SC, yy - 0.95 * SC), (sx_ + 0.42 * SC, yy), (sx_ - 0.42 * SC, yy), (sx_ - 0.42 * SC, yy - 0.95 * SC)],
                        fill=(210, 190, 120), width=1.4, on=4, off=3)
        return spots

    def doorway(xa):
        # the front wall with the open doorway, seen from inside; the street beyond
        cv.rect(xa, FY0 + 2, xa + 1.0 * SC, fl_y, fill=D.WALL)
        cv.rect(xa - 0.2, fl_y - 7.5 * SC, xa + 1.0 * SC + 0.2, fl_y, fill=(196, 222, 232))
        cv.rect(xa, fl_y - 7.9 * SC, xa + 1.0 * SC, fl_y - 7.5 * SC, fill=(120, 124, 132))

    if i == 0:
        shelf(x0 + FW - 4.6 * SC - 12, items=(0, 1, 0))
        g = PP.person(cv, (x0 + 5.2 * SC, fl_y), GHs, 1, dict(PP.STAND, shF=64, elF=22), PP.GUARD_C, cap=True, badge=True, torch=6)
        PP.beam(cv, g["torch"], g["torch_dir"], 12.5 * SC, 15, alpha=135)
        p = PP.person(cv, (x0 + FW - 8.6 * SC, fl_y), PHs, 1, dict(PP.STAND, head=0, shF=-20, elF=40), PP.PLAYER, bag=0.5)
        PP.bang(cv, g["top"][0], g["top"][1] - 8, 54)
        cv.text(p["top"][0], p["top"][1] - 34, "2 / 8", px=20, fill=(150, 104, 10), bold=True, anchor="md")
        cv.circle(p["top"][0] - 44, p["top"][1] - 46, 9, fill=D.GOLD, outline=D.GOLD_EDGE, width=1.4)
    elif i == 1:
        doorway(x0 + 14)
        g = PP.person(cv, (x0 + FW - 6.4 * SC, fl_y), GHs, -1, PP.RUN, PP.GUARD_C, cap=True, badge=True)
        p = PP.person(cv, (x0 + 8.2 * SC, fl_y), PHs, -1, PP.RUN, PP.PLAYER, bag=0.5)
        PP.bang(cv, g["top"][0], g["top"][1] - 8, 44)
        for dy in (0.9, 2.3, 3.7):
            xx = x0 + FW - 3.6 * SC
            cv.line([(xx, fl_y - dy * SC), (xx + 2.0 * SC, fl_y - dy * SC)], fill=(150, 160, 190), width=2.4)
            xx = x0 + 10.6 * SC
            cv.line([(xx, fl_y - dy * SC * 0.8), (xx + 1.4 * SC, fl_y - dy * SC * 0.8)], fill=(214, 170, 150), width=2.2)
        cv.text(x0 + 14 + 1.5 * SC, fl_y - 6.6 * SC, "the door", px=16, fill=SOFT, bold=True, anchor="lm")
    elif i == 2:
        shelf(x0 + FW - 4.6 * SC - 12, items=(0, 1, 0))
        g = PP.person(cv, (x0 + FW * 0.44, fl_y), GHs, -1, dict(PP.STAND, shF=96, elF=58), PP.GUARD_C, cap=True, badge=True)
        sx_, sy_ = g["shoulder"]
        PP.person(cv, (sx_ + 0.085 * GHs, sy_ - 0.03 * GHs + 0.47 * PHs), PHs, 1, {"lean": 0, "head": 10, "hipF": 84, "kneeF": 10, "hipB": 76, "kneeB": 6, "shF": 150, "elF": -12, "shB": 138, "elB": -8},
                  PP.PLAYER, rot=-116, pivot=(0, 0.47), bag=0.5)
    elif i == 3:
        spots = shelf(x0 + FW - 4.6 * SC - 12, items=(1, 1, 1))
        g = PP.person(cv, (x0 + FW * 0.36, fl_y), GHs, -1, dict(PP.WALK, shF=96, elF=58), PP.GUARD_C, cap=True, badge=True)
        sx_, sy_ = g["shoulder"]
        pl = PP.person(cv, (sx_ + 0.085 * GHs, sy_ - 0.03 * GHs + 0.47 * PHs), PHs, 1, {"lean": 0, "head": 10, "hipF": 84, "kneeF": 10, "hipB": 76, "kneeB": 6, "shF": 150, "elF": -12, "shB": 138, "elB": -8},
                       PP.PLAYER, rot=-116, pivot=(0, 0.47), bag=0.15)
        # the items' arcs from the bag to their places
        b0 = pl.get("bag", (sx_ + 40, sy_ - 20))
        for j, sp in enumerate((spots[0], spots[2])):
            pts = []
            for t in range(21):
                f = t / 20.0
                xx = b0[0] + (sp[0] - b0[0]) * f
                yy = b0[1] + (sp[1] - b0[1]) * f - math.sin(f * math.pi) * (70 + 30 * j)
                pts.append((xx, yy))
            cv.dash(pts, fill=D.GOLD_EDGE, width=2.2, on=8, off=6)
            cv.head(pts[-2][0], pts[-2][1], pts[-1][0], pts[-1][1], fill=D.GOLD_EDGE, head=12)
            mid = pts[9 + j * 3]
            cv.rrect(mid[0] - 8, mid[1] - 9, mid[0] + 8, mid[1] + 9, 4, fill=D.GOLD, outline=D.GOLD_EDGE, width=1.4)
        cv.circle(x0 + 32, FY0 + 30, 9, fill=None, outline=D.GOLD_EDGE, width=1.6)
        cv.text(x0 + 50, FY0 + 16, "0 / 8", px=22, fill=(150, 104, 10), bold=True)
    else:
        # outside: the shop's front on the right, the sidewalk
        cv.rect(x0 + 2, FY0 + 2, x0 + FW - 2, fl_y, fill=(222, 232, 238))
        cv.rect(x0 + 2, fl_y, x0 + FW - 2, FY0 + FH, fill=D.WALK)
        fxw = x0 + FW - 7.2 * SC
        cv.rect(fxw, FY0 + 2, x0 + FW - 2, fl_y, fill=(214, 204, 186))
        cv.rect(fxw, FY0 + 2, x0 + FW - 2, FY0 + 2 + 3.0 * SC, fill=(206, 62, 54))
        cv.rect(fxw + 1.0 * SC, fl_y - 7.5 * SC, fxw + 5.0 * SC, fl_y, fill=(60, 66, 78))
        cv.rect(fxw + 0.8 * SC, fl_y - 7.9 * SC, fxw + 5.2 * SC, fl_y - 7.5 * SC, fill=(120, 124, 132))
        g = PP.person(cv, (fxw + 3.0 * SC, fl_y), GHs, 1, dict(PP.WALK), PP.GUARD_C, cap=True, badge=True, torch=30)
        p = PP.person(cv, (x0 + 6.0 * SC, fl_y), PHs, -1, dict(PP.STAND, shF=16, shB=-14), PP.PLAYER)
        cv.text(p["top"][0], p["top"][1] - 16, "0 / 8", px=20, fill=(150, 104, 10), bold=True, anchor="md")
        cv.arrow(fxw - 0.4 * SC, fl_y - 9.0 * SC, fxw + 2.6 * SC, fl_y - 9.0 * SC, fill=D.GUARD, width=3, head=13)
        cv.text(fxw + 1.0 * SC, fl_y - 9.5 * SC, "back to his round", px=16, fill=D.GUARD, bold=True, anchor="md")
    cv.rect(x0 + 2, FY0 + FH, x0 + FW - 2, FY0 + FH + 1.5, fill=D.LINE)
    cv.text(x0 + 18, FY0 + FH + 12, CAPS[i][0], px=23, bold=True, fill=(D.RED if i < 3 else INK))
    # the caption, wrapped to the frame
    words = CAPS[i][1].split(" ")
    line, yy = "", FY0 + FH + 44
    for wd in words:
        if cv.text_w((line + " " + wd).strip(), 17.5) > FW - 36:
            cv.text(x0 + 18, yy, line, px=17.5, fill=INK)
            yy += 22
            line = wd
        else:
            line = (line + " " + wd).strip()
    cv.text(x0 + 18, yy, line, px=17.5, fill=INK)

print("saved", OUT, cv.save(OUT))
