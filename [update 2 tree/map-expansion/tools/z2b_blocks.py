r"""tools/z2b_blocks.py (contract Z2b, 2026-11-23): STARBURST's blocks from its roads (tools/z2b_gen.py): each block's kerb
(the decks' edges, walked round from road to road, every corner where two edges meet), its sidewalk ring (14 along the
Strip and the wide street, 12 along the streets and rings, 8 along the lanes), the pieces of that ring (one per kerb edge:
the kerb edge and the inner edge, mitred: every corner closed), its lot (inside the ring).
    import z2b_blocks; z2b_blocks.BLOCKS
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
from z2b_geom import (add, sub, mul, dot, cross, length, dist, unit, lerp, deck_edge, first_hit, portion, inset_collapse, simple,  # noqa: E402
                      dedupe, poly_area, in_poly)

WALK = {52: 14, 40: 12, 36: 12, 24: 8}


def E(name, side):
    return deck_edge(G.BYNAME[name], side)


def rev(pl):
    return list(reversed(pl))


def cat(*pls):
    out = []
    for pl in pls:
        for p in pl:
            if not out or dist(p, out[-1]) > 1e-6:
                out.append(p)
    return out


def W(name):
    return WALK[G.BYNAME[name]["width"]]


def lane_outline(name, court):
    """a lane that ends in a turning court: its left side out, the court's rim round its far side, its right side back"""
    ch = G.BYNAME[name]
    L, R = E(name, -1), E(name, 1)
    c = tuple(court["at"])
    r = court["r"]
    # where each side enters the court's circle
    def enter(pl):
        for i in range(len(pl) - 1):
            a, b = pl[i], pl[i + 1]
            if dist(a, c) > r >= dist(b, c):
                lo, hi = 0.0, 1.0
                for _ in range(60):
                    mid = (lo + hi) / 2
                    if dist(lerp(a, b, mid), c) > r:
                        lo = mid
                    else:
                        hi = mid
                return i, lerp(a, b, lo)
        raise AssertionError(name + ": a side never reaches its court")
    iL, pL = enter(L)
    iR, pR = enter(R)
    aL = math.atan2(pL[1] - c[1], pL[0] - c[0])
    aR = math.atan2(pR[1] - c[1], pR[0] - c[0])
    # round the far side: from the left side's angle to the right side's, the long way (away from the lane)
    d = unit(sub(c, (ch["pts"][0][0], ch["pts"][0][2])))
    back = math.atan2(-d[1], -d[0])  # (toward the lane)
    def norm(a):
        while a < 0:
            a += 2 * math.pi
        while a >= 2 * math.pi:
            a -= 2 * math.pi
        return a
    span1 = norm(aR - aL)  # going "up" in angle from left to right
    # pick the direction whose sweep does not pass the lane's own direction
    mid_up = norm(aL + span1 / 2)
    if abs(math.atan2(math.sin(mid_up - back), math.cos(mid_up - back))) < math.pi / 2:
        sweep = -(2 * math.pi - span1)
    else:
        sweep = span1
    n = max(4, int(abs(sweep) / (2 * math.pi) * 24 + 0.999))
    arc = [(c[0] + r * math.cos(aL + sweep * k / n), c[1] + r * math.sin(aL + sweep * k / n)) for k in range(1, n)]
    return cat(L[: iL + 1], [pL], arc, [pR], rev(R[: iR + 1]))


RAYCH = {0: "JStarN", 3: "JStarS"}


def cw_side(m):
    """ray m's clockwise-facing side, outward from the circus to the rim (the Strip: on to its far end)"""
    if m == 0:
        return cat(E("JStarN", 1), E("JStrip", 1)), 14
    if m == 3:
        return E("JStarS", 1), 14
    a, b = G.rayA[m]["name"], G.rayB[m]["name"]
    return cat(E(a, 1), rev(E(b, -1))), 12


def ccw_side(m):
    if m == 0:
        return cat(E("JStarN", -1), E("JStrip", -1)), 14
    if m == 3:
        return E("JStarS", -1), 14
    a, b = G.rayA[m]["name"], G.rayB[m]["name"]
    return cat(E(a, -1), rev(E(b, 1))), 12


def crown(m, side):
    """the Crown Ring's stretch m (ray m to ray m+1), clockwise; side 'in' (toward the circus) or 'out'"""
    a, b = G.ina[m]["name"], G.inb[m]["name"]
    if side == "in":
        return cat(E(a, 1), rev(E(b, -1)))
    return cat(E(a, -1), rev(E(b, 1)))


def rim(half, side):
    """the Golden Ring's east (0 -> 180) or west (180 -> 360) half, clockwise"""
    if half == "E":
        fw, bw = ("JStarOutEa", "JStarOutEmid"), "JStarOutEb"
    else:
        fw, bw = ("JStarOutWb", "JStarOutWmid"), "JStarOutWa"
    if side == "in":
        return cat(*[E(n, 1) for n in fw], rev(E(bw, -1)))
    return cat(*[E(n, -1) for n in fw], rev(E(bw, 1)))


def hint_polar(r, th):
    return G.polar(r, th)


BLOCKS = []


def block(bid, sides, kind, note=""):
    """sides: [(polyline in walking order, walk width, road label, hint where it meets the next)]"""
    n = len(sides)
    corners = []
    for i in range(n):
        pl1, _, lab1, hint = sides[i]
        pl2 = sides[(i + 1) % n][0]
        h = first_hit(pl1, pl2, hint, ext1=(2.0, 2.0), ext2=(2.0, 2.0), reach=45.0)
        assert h, "%s: %s does not meet the next side near (%.0f, %.0f)" % (bid, lab1, hint[0], hint[1])
        corners.append(h)
    kerb, widths, labels = [], [], []
    for i in range(n):
        pl, w, lab, _ = sides[i]
        start = corners[i - 1]  # (point, piece in the previous side, piece in this side)
        end = corners[i]
        part = portion(pl, start[2], start[0], end[1], end[0])
        for k in range(len(part) - 1):
            kerb.append(part[k])
            widths.append(w)
            labels.append(lab)
    # (drop kerb edges shorter than 0.05: their widths go with them)
    K, Wd, Lb = [], [], []
    for i in range(len(kerb)):
        if dist(kerb[i], kerb[(i + 1) % len(kerb)]) > 0.05:
            K.append(kerb[i])
            Wd.append(widths[i])
            Lb.append(labels[i])
    kerb, widths, labels = K, Wd, Lb
    assert simple(kerb), bid + ": its kerb crosses itself"
    return finish(bid, kind, note, kerb, widths, labels)


def finish(bid, kind, note, kerb, widths, labels):
    inner, dead = inset_collapse(kerb, widths)
    lot = dedupe(inner, 0.01)
    assert simple(lot), bid + ": its lot crosses itself"
    walks = []
    for i in range(len(kerb)):
        j = (i + 1) % len(kerb)
        walks.append([kerb[i], kerb[j], inner[i]] if dead[i] else [kerb[i], kerb[j], inner[j], inner[i]])
    BLOCKS.append({"id": bid, "kind": kind, "note": note, "kerb": kerb, "widths": widths, "labels": labels, "lot": lot, "walks": walks,
                   "inner": inner, "deadEdges": dead, "dead": sum(dead),
                   "area": abs(poly_area(kerb)), "lotArea": abs(poly_area(lot))})
    return BLOCKS[-1]


R0o, R1i, R1o, R2i, R2o = G.R0 + G.W0 / 2, G.R1 - G.W1 / 2, G.R1 + G.W1 / 2, G.R2 - G.W2 / 2, G.R2 + G.W2 / 2
RAYW = {0: 26, 3: 26, 1: 18, 2: 18, 4: 18, 5: 18}
CIRC_OUT = rev(E("JStarCircus", -1))  # the circus's outer side, counter-clockwise from the north

# THE ISLAND: inside the circus
isl = E("JStarCircus", 1)[:-1]
finish("island", "square", "Jackpot Circus's island", isl, [12] * len(isl), ["Jackpot Circus"] * len(isl))

# THE INNER WEDGES: between two avenues, from the circus to the Crown Ring
INNER_KIND = {0: "court", 1: "garden", 2: "court", 3: "court", 4: "carpark", 5: "court"}
for m in range(6):
    m1 = (m + 1) % 6
    th0, th1 = G.RAYS[m], G.RAYS[m1] + (360 if m1 == 0 else 0)
    a, wa = cw_side(m)
    b, wb = ccw_side(m1)
    block("in%d" % m, [
        (a, wa, "ray%d" % m, hint_polar(R1i, th0 + math.degrees(RAYW[m] / R1i))),
        (crown(m, "in"), 12, "Crown Ring", hint_polar(R1i, th1 - math.degrees(RAYW[m1] / R1i))),
        (rev(b), wb, "ray%d" % m1, hint_polar(R0o, th1 - math.degrees(RAYW[m1] / R0o))),
        (CIRC_OUT, 12, "Jackpot Circus", hint_polar(R0o, th0 + math.degrees(RAYW[m] / R0o))),
    ], INNER_KIND[m])

# THE MIDDLE TRAPEZOIDS: between two avenues, from the Crown Ring to the rim
MID_KIND = {0: "court", 1: "carpark", 2: "yard", 3: "court", 4: "court", 5: "garden"}
for m in range(6):
    m1 = (m + 1) % 6
    th0, th1 = G.RAYS[m], G.RAYS[m1] + (360 if m1 == 0 else 0)
    a, wa = cw_side(m)
    b, wb = ccw_side(m1)
    rim_in = rim("E", "in") if th1 <= 180 else rim("W", "in")
    block("mid%d" % m, [
        (a, wa, "ray%d" % m, hint_polar(R2i, th0 + math.degrees(RAYW[m] / R2i))),
        (rim_in, 12, "Golden Ring", hint_polar(R2i, th1 - math.degrees(RAYW[m1] / R2i))),
        (rev(b), wb, "ray%d" % m1, hint_polar(R1o, th1 - math.degrees(RAYW[m1] / R1o))),
        (rev(crown(m, "out")), 12, "Crown Ring", hint_polar(R1o, th0 + math.degrees(RAYW[m] / R1o))),
    ], MID_KIND[m])

# THE OUTER BLOCKS: round the rim to the seams
RIM_E_OUT, RIM_W_OUT = rim("E", "out"), rim("W", "out")
n_a, n_b = "JStarHookNa", "JStarHookNb"
s_a, s_b = "JStarHookSa", "JStarHookSb"
X = G.NODE[G.XE]
a0, _ = cw_side(0)
block("ne", [
    (a0, 14, "The Strip", (426, -5454)),
    (E("JSt2_1", 1), 14, "the wide street", (1282, -5454)),
    (rev(E("JAvEast", -1)), 12, "AvEast", (1282, -4858)),
    (rev(E("JStarFeedE", -1)), 12, "Spade Street", (X[0] + 12, -4858)),
    (cat(E(n_b, 1), rev(E(n_a, -1))), 8, "Diamond Lane", hint_polar(R2o, G.RAYS[1] - math.degrees(12 / R2o))),
    (rev(RIM_E_OUT), 12, "Golden Ring", (426, G.O[1] - math.sqrt(R2o ** 2 - 26 ** 2))),
], "carpark", "north of the rim, east of the Strip, round Diamond Lane")
block("en", [
    (rev(RIM_E_OUT), 12, "Golden Ring", hint_polar(R2o, G.RAYS[1] + math.degrees(12 / R2o))),
    (cat(E(n_a, 1), rev(E(n_b, -1))), 8, "Diamond Lane", (X[0] - 12, -4858)),
    (rev(E("JStarFeedE", -1)), 12, "Spade Street", (G.O[0] + math.sqrt(R2o ** 2 - 18 ** 2), -4858)),
], "court", "inside Diamond Lane's hook")
block("es", [
    (RIM_E_OUT, 12, "Golden Ring", hint_polar(R2o, G.RAYS[2] - math.degrees(12 / R2o))),
    (cat(E(s_a, -1), rev(E(s_b, 1))), 8, "Heart Lane", (X[0] - 12, -4822)),
    (rev(E("JStarFeedE", 1)), 12, "Spade Street", (G.O[0] + math.sqrt(R2o ** 2 - 18 ** 2), -4822)),
], "garden", "inside Heart Lane's hook")
s0, _ = ccw_side(3)
block("se", [
    (s0, 14, "The Strip", (426, -4218)),
    (E("JSt0_1", -1), 12, "street 0", (1282, -4218)),
    (E("JAvEast", -1), 12, "AvEast", (1282, -4822)),
    (rev(E("JStarFeedE", 1)), 12, "Spade Street", (X[0] + 12, -4822)),
    (cat(E(s_b, -1), rev(E(s_a, 1))), 8, "Heart Lane", hint_polar(R2o, G.RAYS[2] + math.degrees(12 / R2o))),
    (RIM_E_OUT, 12, "Golden Ring", (426, G.O[1] + math.sqrt(R2o ** 2 - 26 ** 2))),
], "carpark", "south of the rim, east of the Strip, round Heart Lane")
n0, _ = ccw_side(0)
LNW, LSW = G.lanes["NW"], G.lanes["SW"]
block("nw", [
    (n0, 14, "The Strip", (374, -5454)),
    (rev(E("JSt2_0", 1)), 14, "the wide street", (-282, -5454)),
    (rev(E("JAvWest", 1)), 12, "AvWest", (-282, -4858)),
    (rev(E("JStarFeedW", 1)), 12, "Club Street", (G.O[0] - math.sqrt(R2o ** 2 - 18 ** 2), -4858)),
    (RIM_W_OUT, 12, "Golden Ring", hint_polar(R2o, G.RAYS[5] - math.degrees(12 / R2o))),
    (lane_outline(LNW["name"], LNW["court"]), 8, "Chip Lane", hint_polar(R2o, G.RAYS[5] + math.degrees(12 / R2o))),
    (RIM_W_OUT, 12, "Golden Ring", (374, G.O[1] - math.sqrt(R2o ** 2 - 26 ** 2))),
], "court", "north-west of the rim, round Chip Lane")
sw0, _ = cw_side(3)
block("sw", [
    (RIM_W_OUT, 12, "Golden Ring", hint_polar(R2o, G.RAYS[4] - math.degrees(12 / R2o))),
    (lane_outline(LSW["name"], LSW["court"]), 8, "Token Lane", hint_polar(R2o, G.RAYS[4] + math.degrees(12 / R2o))),
    (RIM_W_OUT, 12, "Golden Ring", (G.O[0] - math.sqrt(R2o ** 2 - 18 ** 2), -4822)),
    (E("JStarFeedW", -1), 12, "Club Street", (-282, -4822)),
    (rev(E("JAvWest", 1)), 12, "AvWest", (-282, -4218)),
    (E("JSt0_0", -1), 12, "street 0", (374, -4218)),
    (rev(sw0), 14, "The Strip", (374, G.O[1] + math.sqrt(R2o ** 2 - 26 ** 2))),
], "carpark", "south-west of the rim, round Token Lane")

if __name__ == "__main__":
    tot = 0
    for b in BLOCKS:
        tot += len(b["walks"])
        print("%-7s %-8s kerb %3d edges (%d collapsed), area %8.0f, lot %8.0f  %s" % (b["id"], b["kind"], len(b["kerb"]), b["dead"], b["area"], b["lotArea"], b["note"]))
    print("%d blocks, %d sidewalk pieces (kerb edges)" % (len(BLOCKS), tot))
