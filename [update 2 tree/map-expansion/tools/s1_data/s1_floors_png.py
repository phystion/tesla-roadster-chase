# s1_floors_png.py  (contract S1, phase 2): reports/S1_floors.png: THE NINE SHOPS AS FITTED TO THE PROPS, to scale, one
# plan each, from the same data the game and the builder get (s1_floors.FLOORS) and the sim's results (s1_results.json):
# the room, today's footprint in grey, every cloned prop's box (tall dark, low hatched), the N things (gold), the guard's
# round with his light at one moment, the careful thief's way with his waits, and the numbers under each.
#   python -I -B s1_floors_png.py
import json
import os
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s1_floors as F  # noqa: E402
import s1_draw as D  # noqa: E402

RES = json.load(open(os.path.join(HERE, "s1_results.json")))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "reports", "S1_floors.png"))
ORDER = ["minimart", "pawn", "chips", "surf", "fish", "electronics", "ski", "jeweler", "aviator"]
IDEA = {
    "minimart": "THE AISLES", "pawn": "THE BACK ROOM", "chips": "THE WHEEL", "surf": "THE ISLANDS", "fish": "THE STALLS",
    "electronics": "THE COMB", "ski": "THE RACK", "jeweler": "THE SHOWROOM", "aviator": "THE SLALOM",
}
K = 9.0  # px per stud
CW, CH = 640, 640  # a cell
W, H = 3 * CW + 40, 3 * CH + 150

cv = D.Canvas(W, H)
cv.text(20, 14, "S1 phase 2: the nine shops, fitted to the cloned props (to scale; the street is at the bottom of each plan)", px=22, bold=True)
cv.text(20, 44, "Every dark or hatched box is a cloned model's own box (ServerStorage.ToolboxProps...), drawn with its modules; the same boxes stop a body, and the tall ones his sight.", px=14, fill=D.SOFT)
# legend
lx, ly = 20, 72
items = [
    ("tall prop (7+): hides you, stops his sight", D.KIND["shelf"][0], False), ("low prop: he sees over it", D.KIND["counter"][0], True),
    ("a piece of the shell (cage, partition)", D.KIND["cage"][0], False),
]
for (lab, col, hatch) in items:
    cv.rect(lx, ly, lx + 22, ly + 14, fill=col, outline=D.INK, width=1)
    cv.text(lx + 28, ly + 7, lab, px=13, anchor="lm")
    lx += 38 + cv.text_w(lab, 13)
cv.circle(lx + 8, ly + 7, 7, fill=D.GOLD, outline=D.GOLD_EDGE, width=1.4)
cv.text(lx + 20, ly + 7, "a thing to take (numbered in the careful thief's order)", px=13, anchor="lm")
lx += 34 + cv.text_w("a thing to take (numbered in the careful thief's order)", 13)
cv.dash([(lx, ly + 7), (lx + 30, ly + 7)], fill=D.GUARD, width=1.6)
cv.text(lx + 36, ly + 7, "his round (a square = a stop and where he looks)", px=13, anchor="lm")
lx += 50 + cv.text_w("his round (a square = a stop and where he looks)", 13)
cv.line([(lx, ly + 7), (lx + 30, ly + 7)], fill=D.THIEF, width=2.4)
cv.text(lx + 36, ly + 7, "the careful thief (ring = a wait)", px=13, anchor="lm")
lx += 50 + cv.text_w("the careful thief (ring = a wait)", 13)
cv.dash([(lx, ly + 7), (lx + 30, ly + 7)], fill=D.TODAY, width=1.6, on=5, off=4)
cv.text(lx + 36, ly + 7, "today's store", px=13, anchor="lm")

for idx, key in enumerate(ORDER):
    fl = F.FLOORS[key]
    res = RES[key]
    col, row = idx % 3, idx // 3
    x0, y0 = 20 + col * CW, 104 + row * CH
    cv.rrect(x0, y0, x0 + CW - 14, y0 + CH - 12, 8, fill=D.PANEL, outline=D.LINE, width=1)
    cv.text(x0 + 14, y0 + 10, "%s  (%s)" % (fl["name"], fl["id"]), px=19, bold=True)
    cv.text(x0 + CW - 28, y0 + 13, IDEA[key], px=14, fill=D.SOFT, bold=True, anchor="ra")
    # the plan, centred in the cell
    span_d = fl["outer"]["d1"] + 4.5
    ox = x0 + (CW - 14) / 2
    oy = y0 + 46 + (fl["outer"]["d1"] + 1) * K + (456 - span_d * K) / 2
    moment = res["period"] * 0.31
    grid, patrol, P = D.floor_plan(cv, key, res, ox, oy, K, moments=[(moment, "")], thief="careful", show_lot=False, labels=True)
    # the props' own boxes: the modules inside each block
    for p in fl["props"]:
        w, h, dep = F.psize(p["prop"])
        along_u = p["face"] in ("N", "S")
        hu, hd = (w / 2, dep / 2) if along_u else (dep / 2, w / 2)
        a, b = P(p["u"] - hu, p["d"] - hd), P(p["u"] + hu, p["d"] + hd)
        cv.rect(a[0], a[1], b[0], b[1], outline=(255, 255, 255, 150), width=0.8)
        # a tick on the side its front looks
        fu, fd = F.FACES[p["face"]]
        c = P(p["u"] + fu * hu * 0.999 if not along_u else p["u"], p["d"] + fd * hd * 0.999 if along_u else p["d"])
        c2 = P(p["u"] + (fu * (hu + 0.7) if not along_u else 0), p["d"] + (fd * (hd + 0.7) if along_u else 0))
        cv.line([c, c2], fill=(255, 255, 255), width=1.6)
    # the numbers
    props = Counter(p["prop"] for p in fl["props"])
    parts = sum(F.PROPS[p["prop"]]["parts"] for p in fl["props"])
    caught = sum(1 for c in res["careless"] if c["result"] == "caught")
    tx, ty = x0 + 14, y0 + CH - 124
    cv.text(tx, ty, "room %g x %g, ceiling 16.5   |   N %d, hold %.1f s each   |   his round %.1f s, %.0f studs" % (
        2 * fl["U"], fl["D"] - F.ROOM_D0, fl["N"], res["take_hold"], res["period"], res["route_length"]), px=13.5)
    cv.text(tx, ty + 21, "careful thief, all %d unseen and out: %.1f s (%.1f .. %.1f)   |   quickest there is: %.1f s" % (
        fl["N"], res["careful"]["mean"], res["careful"]["min"], res["careful"]["max"], res["perfect"]["mean"]), px=13.5, bold=True, fill=D.THIEF)
    cv.text(tx, ty + 42, "careless thief: caught in %d of 8 starts   |   lit at some moment: %.0f %% of the floor" % (caught, 100 * res["lit_share"]), px=13.5)
    line = ", ".join("%d %s" % (n, name) for name, n in props.most_common())
    cv.text(tx, ty + 63, "props: " + line, px=12.5, fill=D.SOFT)
    cv.text(tx, ty + 82, "= %d cloned models, %d parts; %d invisible boxes" % (len(fl["props"]), parts, sum(1 for b in fl["blocks"] if not b.get("shell"))), px=12.5, fill=D.SOFT)

size = cv.save(OUT)
print("written", OUT, size)
