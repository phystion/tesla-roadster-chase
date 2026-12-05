# Z5 (Halo City), phase 1: the district "DOUBLE HELIX" as numbers (a PLAN: no layout, no builder).
# Two boulevards wind round each other along an arc on the east side of the core, crossing over and under each other
# four times; AeroEast (the standing main boulevard) crosses both at grade in the middle and keeps its line and level.
# Reads tools/z5_data/net.json (today's road data) and buildings.json (today's footprints).
# Writes tools/z5_data/design.json (for z5_plan.py) and prints the numbers the design note quotes.
# Run: python -I z5_design.py
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
net = json.load(open(os.path.join(HERE, "net.json"), encoding="utf-8"))
bld = json.load(open(os.path.join(HERE, "buildings.json"), encoding="utf-8"))
NODES = net["nodes"]
CH = {c["name"]: c for c in net["chains"]}

# ------------------------------------------------------------------ the frame
OX, OZ = 10948.0, -4544.0          # the core's middle (the Spire)
RA = 1340.0                        # the helix's own middle line: an arc round the Spire
FORK = RA * math.asin(1126.0 / RA)  # the two forks stand on the Outer Avenue's old line (z -5670 and z -3418)
KN = {"SF": -FORK, "S2": -875.0, "S1": -330.0, "N1": 310.0, "N2": 850.0, "NF": FORK}  # along that arc, studs north of AeroEast
PHI0 = math.radians(63.0)          # each side of a lens is one round arc that leaves the middle line at 63 degrees
AMP = 0.5 * math.tan(PHI0 / 2)     # so a lens is 0.61 x its length wide (centre lines) and its arcs have radius 0.56 x its length
UP, DOWN = 15.0, -9.0              # the two levels at a crossing: 24 apart = 22 clear under a 2-thick deck
RUNG_H = 3.0                       # the two rungs and the lens courts they cross
W_BLVD, W_ST, W_LANE, WALK = 52.0, 36.0, 24.0, 14.0
NODE_SLOPE = AMP * 2 * math.tan(PHI0) * math.sin(PHI0) / (1 - math.cos(PHI0))  # du/ds where two lenses meet


def polar(r, s):
    th = s / RA
    return (OX + r * math.cos(th), OZ - r * math.sin(th))


LENS = [("SS", "SF", "S2", +1), ("S", "S2", "S1", -1), ("CEN", "S1", "N1", +1), ("N", "N1", "N2", -1), ("NN", "N2", "NF", +1)]


def arc_profile(t):
    x = (2 * t - 1) * math.sin(PHI0)
    return (math.sqrt(max(0.0, 1 - x * x)) - math.cos(PHI0)) / (1 - math.cos(PHI0))


def min_radius(pts):
    best = 1e9
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        ab, bc, ca = math.dist(a, b), math.dist(b, c), math.dist(c, a)
        ar = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])) / 2
        if ar > 1e-9:
            best = min(best, ab * bc * ca / (4 * ar))
    return best


SU = []  # (station, Cyan's offset from the middle line); Magenta's offset is the opposite
for nm, a, b, sign in LENS:
    s0, s1 = KN[a], KN[b]
    L = s1 - s0
    n = int(L / 4)
    pts_ = [(s0 + L * i / n, sign * AMP * L * arc_profile(i / n)) for i in range(n + 1)]
    SU.extend(pts_ if not SU else pts_[1:])


def strand(sign):
    pts = [polar(RA + sign * u, s) for s, u in SU]
    arc = [0.0]
    for i in range(1, len(pts)):
        arc.append(arc[-1] + math.dist(pts[i - 1], pts[i]))
    return {"pts": pts, "s": [s for s, _ in SU], "arc": arc, "u": [sign * u for _, u in SU]}


CY, MG = strand(+1), strand(-1)


def idx_at(st, s):
    ss = st["s"]
    lo, hi = 0, len(ss) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if ss[mid] <= s:
            lo = mid
        else:
            hi = mid
    return lo, (s - ss[lo]) / max(1e-9, ss[lo + 1] - ss[lo])


def arc_at(st, s):
    i, f = idx_at(st, s)
    return st["arc"][i] + (st["arc"][i + 1] - st["arc"][i]) * f


def point_at_arc(st, a):
    arc = st["arc"]
    lo, hi = 0, len(arc) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if arc[mid] <= a:
            lo = mid
        else:
            hi = mid
    f = (a - arc[lo]) / max(1e-9, arc[hi] - arc[lo])
    p, q = st["pts"][lo], st["pts"][hi]
    t = (q[0] - p[0], q[1] - p[1])
    n = math.hypot(*t)
    return (p[0] + t[0] * f, p[1] + t[1] * f), (t[0] / n, t[1] / n)


def at_station(st, s):
    return point_at_arc(st, arc_at(st, s))[0]


def plen(p):
    return sum(math.dist(a, b) for a, b in zip(p, p[1:]))


def bezier(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def arc3(p0, pm, p1, n=32):
    """the round arc from p0 to p1 through pm"""
    ax, az = p0
    bx, bz = pm
    cx, cz = p1
    d = 2 * (ax * (bz - cz) + bx * (cz - az) + cx * (az - bz))
    ux = ((ax * ax + az * az) * (bz - cz) + (bx * bx + bz * bz) * (cz - az) + (cx * cx + cz * cz) * (az - bz)) / d
    uz = ((ax * ax + az * az) * (cx - bx) + (bx * bx + bz * bz) * (ax - cx) + (cx * cx + cz * cz) * (bx - ax)) / d
    r = math.hypot(ax - ux, az - uz)
    a0, am, a1 = (math.atan2(p[1] - uz, p[0] - ux) for p in (p0, pm, p1))

    def unwrap(a, ref):
        while a - ref > math.pi:
            a -= 2 * math.pi
        while a - ref < -math.pi:
            a += 2 * math.pi
        return a
    am = unwrap(am, a0)
    a1 = unwrap(a1, am)
    if (am - a0) * (a1 - am) < 0:   # the short way does not pass pm: go the other way round
        a1 += 2 * math.pi if am > a0 else -2 * math.pi
    return [(ux + r * math.cos(a0 + (a1 - a0) * i / n), uz + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)], r


# ------------------------------------------------------------------ AeroEast, the gates, the rungs, the lanes
G_N, G_S = (11478.0, -5670.0), (11478.0, -3418.0)     # the two standing junctions the gates start at (C2G9430_m550 / _1702)
NFp, SFp = polar(RA, KN["NF"]), polar(RA, KN["SF"])


def tangent_axis(s, northward):
    th = s / RA
    t = (-math.sin(th), -math.cos(th))  # northward along the middle line, in (x, z)
    return t if northward else (-t[0], -t[1])


GATE_N = [G_N, NFp]   # the Outer Avenue's own first stretch east of each junction: it stays where it is
GATE_S = [G_S, SFp]
AERO = [(11568.0, OZ), (12898.0, OZ)]
X_MG, X_CY = at_station(MG, 0.0)[0], at_station(CY, 0.0)[0]

RUNG_S = {"N": (KN["N1"] + KN["N2"]) / 2, "S": (KN["S1"] + KN["S2"]) / 2}
RUNGS = {}
for k, s in RUNG_S.items():
    a, b = at_station(CY, s), at_station(MG, s)
    RUNGS[k] = {"pts": [a, b], "len": math.dist(a, b), "h": RUNG_H, "s": s}

DOCK_S = KN["N2"] + 165.0     # where the Dock Lane lands on Cyan Way
GARDEN_S = KN["S2"] - 160.0   # where the Garden Lane lands on Magenta Way


def gate_point(g, f):
    i = int(f * (len(g) - 1))
    return g[i]


LANE_DEF = {
    # name: (start point, bow point, end point, start height key, end height key, what it bows round)
    "Lab Lane": ((X_MG - 190.0, OZ), polar(RA - 372.0, KN["N1"]), at_station(CY, RUNG_S["N"]), "AeroEast", "rung N", "N1, on the Spire's side"),
    "Cape Lane": ((X_CY + 150.0, OZ), polar(RA + 345.0, KN["S1"]), at_station(MG, RUNG_S["S"]), "AeroEast", "rung S", "S1, on the beltway's side"),
    "Dock Lane": (at_station(MG, RUNG_S["N"]), polar(RA + 325.0, KN["N2"]), at_station(CY, DOCK_S), "rung N", "landing", "N2, on the beltway's side"),
    "Garden Lane": (at_station(CY, RUNG_S["S"]), polar(RA - 335.0, KN["S2"]), at_station(MG, GARDEN_S), "rung S", "landing", "S2, on the Spire's side"),
}

# ------------------------------------------------------------------ heights along the two boulevards
MAIN = {
    "CY": [("fork S", KN["SF"], 0, 30), ("S2", KN["S2"], UP, 50), ("rung S", RUNG_S["S"], RUNG_H, 33), ("S1", KN["S1"], DOWN, 50),
           ("AeroEast", 0.0, 0, 43), ("N1", KN["N1"], UP, 50), ("rung N", RUNG_S["N"], RUNG_H, 33), ("N2", KN["N2"], DOWN, 50),
           ("Dock Lane", DOCK_S, None, 23), ("fork N", KN["NF"], 0, 30)],
    "MG": [("fork S", KN["SF"], 0, 30), ("Garden Lane", GARDEN_S, None, 23), ("S2", KN["S2"], DOWN, 50), ("rung S", RUNG_S["S"], RUNG_H, 33), ("S1", KN["S1"], UP, 50),
           ("AeroEast", 0.0, 0, 43), ("N1", KN["N1"], DOWN, 50), ("rung N", RUNG_S["N"], RUNG_H, 33), ("N2", KN["N2"], UP, 50),
           ("fork N", KN["NF"], 0, 30)],
}
VC = 0.25      # per cent of grade change a stud on a vertical curve (Bowline's rule)


def profile(key):
    st = CY if key == "CY" else MG
    rows = []
    for name, s, h, half in MAIN[key]:
        a = arc_at(st, s)
        lo, hi = a - half, a + half
        if name == "fork S":
            lo, hi = a, a + 2 * half
        if name == "fork N":
            lo, hi = a - 2 * half, a
        rows.append({"name": name, "s": s, "h": h, "a0": lo, "a1": hi})
    for i, r in enumerate(rows):    # a landing with no height of its own: where a straight ramp between its neighbours stands
        if r["h"] is None:
            p, q = rows[i - 1], rows[i + 1]
            f = ((r["a0"] + r["a1"]) / 2 - p["a1"]) / (q["a0"] - p["a1"])
            r["h"] = round(p["h"] + (q["h"] - p["h"]) * f, 1)
    for r in rows:
        r["h"] = float(r["h"])
    ramps = []
    for p, q in zip(rows, rows[1:]):
        run = q["a0"] - p["a1"]
        rise = q["h"] - p["h"]
        avg = abs(rise) / run * 100
        disc = run * run - 4 * abs(rise) * 100 / VC   # a straight grade g between two vertical curves, each g / VC long
        g = (run - math.sqrt(disc)) / 2 * VC if disc >= 0 else float("nan")
        ramps.append({"from": p["name"], "to": q["name"], "run": run, "rise": rise, "avg": avg, "max": g})
    return rows, ramps


PROF = {k: profile(k) for k in ("CY", "MG")}


def height_at(key, a):
    rows, ramps = PROF[key]
    if a <= rows[0]["a1"]:
        return rows[0]["h"]
    for p, q, r in zip(rows, rows[1:], ramps):
        if a <= p["a1"]:
            return p["h"]
        if a < q["a0"]:
            g = r["max"] / 100.0
            lv = r["max"] / VC
            x = a - p["a1"]
            run = r["run"]
            sign = 1 if r["rise"] >= 0 else -1
            if x < lv:
                d = g * x * x / (2 * lv)
            elif x > run - lv:
                y = run - x
                d = abs(r["rise"]) - g * y * y / (2 * lv)
            else:
                d = g * lv / 2 + g * (x - lv)
            return p["h"] + sign * d
    return rows[-1]["h"]


def named_h(key, name):
    return [r for r in PROF[key][0] if r["name"] == name][0]["h"]


LANES = {}
for name, (p0, pm, p1, k0, k1, round_) in LANE_DEF.items():
    pts, r = arc3(p0, pm, p1)
    h0 = 0.0 if k0 == "AeroEast" else RUNG_H
    h1 = RUNG_H if k1.startswith("rung") else (named_h("CY", "Dock Lane") if name == "Dock Lane" else named_h("MG", "Garden Lane"))
    LANES[name] = {"pts": pts, "len": plen(pts), "h0": h0, "h1": h1, "radius": r, "round": round_, "bow": pm}

# ------------------------------------------------------------------ the outline (what is the district)
BELT = [tuple(NODES[n][i] for i in (0, 2)) for n in CH["BeltN"]["nodes"]] + [tuple(NODES[n][i] for i in (0, 2)) for n in CH["BeltS"]["nodes"]][1:]
KEEP = 150.0  # the row of standing buildings kept along each seam street
WEST_X = 11478.0 + KEEP
west = [(WEST_X, -5422.0), (11463.0, -5136.0), (11718.0, -4988.6), (11718.0, -4099.4), (11463.0, -3952.0), (WEST_X, -3666.0)]
east = [p for p in BELT if p[0] >= WEST_X]
OUTLINE = [(WEST_X, -6170.0)] + east + [(WEST_X, -3070.0)] + list(reversed(west))


def inside(poly, x, z):
    c = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z) and x < x1 + (x2 - x1) * (z - z1) / (z2 - z1):
            c = not c
    return c


def area(poly):
    return abs(sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))) / 2


def dseg(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    L2 = dx * dx + dz * dz
    t = 0 if L2 == 0 else max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / L2))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dz * t)


def dpoly(p, line):
    return min(dseg(p, a, b) for a, b in zip(line, line[1:]))


def thin(pts, step):
    out = [pts[0]]
    acc = 0.0
    for a, b in zip(pts, pts[1:]):
        acc += math.dist(a, b)
        if acc >= step:
            out.append(b)
            acc = 0.0
    if out[-1] != pts[-1]:
        out.append(pts[-1])
    return out


# ------------------------------------------------------------------ what stands inside today
def old_corners(r):
    a = math.radians(r["rot"])
    ux, uz = math.cos(a), math.sin(a)
    return [(r["x"] + ux * i * r["w"] / 2 - uz * j * r["d"] / 2, r["z"] + uz * i * r["w"] / 2 + ux * j * r["d"] / 2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


# a standing building goes when its middle or any corner lies inside the outline (two big ones straddle its west edge at the forks)
goes_b = [r for r in bld["rows"] if r["folder"] == "Outer" and (inside(OUTLINE, r["x"], r["z"]) or any(inside(OUTLINE, c[0], c[1]) for c in old_corners(r)))]
BOX = [(11258, -6170), (12898, -6170), (12898, -3070), (11258, -3070)]
kept_row = [r for r in bld["rows"] if r["folder"] in ("Outer", "Shore") and not inside(OUTLINE, r["x"], r["z"]) and inside(BOX, r["x"], r["z"])
            and math.hypot(r["x"] - OX, r["z"] - OZ) > 640 and (r["x"] - OX) > 0.5 * abs(r["z"] - OZ)]
SIZE = bld["size"]


def parts_of(r):
    ds = r.get("designs") or [r.get("design")]
    return sum(SIZE[d][4] for d in ds) / len(ds)


goes_chain = {}
for name in ("OuterN", "OuterS", "Av9800N", "Av9800S", "St0E", "St1152E", "AeroEast"):
    pts = [(NODES[n][0], NODES[n][2]) for n in CH[name]["nodes"]]
    goes_chain[name] = sum(math.dist(a, b) for a, b in zip(pts, pts[1:]) if (a[0] + b[0]) / 2 >= 11478.0 - 1e-6)

# ------------------------------------------------------------------ buildings as planned (indicative footprints at true size)
PACK = {"building_05": 0.66, "building_08": 0.66, "building_07": 0.70, "building_06": 0.62, "building_04": 0.66,
        "building_01": 0.70, "building_03": 0.66, "building_02": 0.66, "building_12": 0.62}


def pack(design):
    sc = PACK[design]
    w, d, h, door, parts = SIZE[design]
    return {"kind": "pack", "design": design, "scale": sc, "w": w * sc, "d": d * sc, "h": h * sc, "parts": parts, "door": (door * sc if door else None)}


def kit(w, d, storeys):
    per = 2 * (w + d)
    return {"kind": "kit", "w": w, "d": d, "h": 15 * storeys + 3, "storeys": storeys, "parts": round(24 + 0.22 * per * (1 + 0.45 * (storeys - 1)))}


STREETS = [("Cyan Way", thin(CY["pts"], 12), W_BLVD, "blvd"), ("Magenta Way", thin(MG["pts"], 12), W_BLVD, "blvd"),
           ("AeroEast", AERO, W_BLVD, "spine"), ("North Gate", GATE_N, 40.0, "street"), ("South Gate", GATE_S, 40.0, "street")]
for k, r in RUNGS.items():
    STREETS.append(("Rung " + k, r["pts"], W_ST, "street"))
for k, r in LANES.items():
    STREETS.append((k, r["pts"], W_LANE, "lane"))


def rect_pts(r):
    ux, uz = r["ux"], r["uz"]
    vx, vz = -uz, ux
    hw, hd = r["w"] / 2, r["d"] / 2
    return [(r["x"] + ux * a * hw + vx * b * hd, r["z"] + uz * a * hw + vz * b * hd) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def rect_probe(r):
    c = rect_pts(r)
    return list(c) + [((c[i][0] + c[(i + 1) % 4][0]) / 2, (c[i][1] + c[(i + 1) % 4][1]) / 2) for i in range(4)] + [(r["x"], r["z"])]


def sat(r1, r2, gap):
    c1, c2 = rect_pts(r1), rect_pts(r2)
    for ax in ((r1["ux"], r1["uz"]), (-r1["uz"], r1["ux"]), (r2["ux"], r2["uz"]), (-r2["uz"], r2["ux"])):
        a = [p[0] * ax[0] + p[1] * ax[1] for p in c1]
        b = [p[0] * ax[0] + p[1] * ax[1] for p in c2]
        if max(a) + gap < min(b) or max(b) + gap < min(a):
            return False
    return True


LOTS = [  # the three lots (a proposal): the front's middle on the sidewalk's inner edge, the way the front faces, width, depth
    {"id": "bank", "name": "HALO CITY BANK", "x": round(X_MG + 100), "z": OZ - 26 - WALK, "front": (0, 1), "w": 50.0, "d": 80.0},
    {"id": "shop1", "name": "ROBOT WORKS", "x": round(X_CY - 100), "z": OZ + 26 + WALK, "front": (0, -1), "w": 50.0, "d": 50.0},
    {"id": "shop2", "name": "BALLOON OUTFITTER", "x": 11800.0, "z": OZ + 26 + WALK, "front": (0, -1), "w": 50.0, "d": 50.0},
]
for L in LOTS:
    fx, fz = L["front"]
    L["rect"] = {"x": L["x"] - fx * L["d"] / 2, "z": L["z"] - fz * L["d"] / 2, "ux": 1.0, "uz": 0.0, "w": L["w"], "d": L["d"], "kind": "lot"}

RING = ((X_MG + X_CY) / 2, OZ)   # the landmark: an upright ring over AeroEast in the middle of the green
GREEN_HALF = 125.0               # the furnished green: AeroEast's two sides between the boulevards, this far north and south

# where a boulevard stands high on its bank (over +9) or deep in its cutting (under -3) no building fronts it:
# its corridor grows 2.2 a stud beyond that (elsewhere the lots are stepped to their street, as Bowline's are)
BANKS = []
for key, st in (("CY", CY), ("MG", MG)):
    i = 0
    while i < len(st["pts"]):
        h = height_at(key, st["arc"][i])
        base_ = W_BLVD / 2 + WALK
        if h > 9.0:
            BANKS.append((st["pts"][i], base_ + 16 + 2.2 * (h - 9.0)))
        elif h > 3.0:
            BANKS.append((st["pts"][i], base_ + 8))
        elif h < -6.0:
            BANKS.append((st["pts"][i], base_ + 12 + 2.2 * (-6.0 - h)))
        elif h < -3.0:
            BANKS.append((st["pts"][i], base_ + 10))
        i += 3

placed = []
courts = []
why = {}
# the standing buildings that stay (the rows along the seam streets): nothing new within 14 of one
GOES_KEY = {(r["x"], r["z"]) for r in goes_b}
STANDING = []
for r_ in bld["rows"]:
    if (r_["x"], r_["z"]) in GOES_KEY or r_["x"] < 11250:
        continue
    a_ = math.radians(r_["rot"])
    STANDING.append({"x": r_["x"], "z": r_["z"], "ux": math.cos(a_), "uz": math.sin(a_), "w": r_["w"], "d": r_["d"]})


def ok(r, own=None, gap=12.0, skip=()):
    probe = rect_probe(r)
    for p in probe:
        if not inside(OUTLINE, p[0], p[1]):
            return "outline"
        if dpoly(p, BELT) < 33 + 16:
            return "beltway"
        if math.dist(p, RING) < 80:
            return "ring"
        if abs(p[1] - OZ) < GREEN_HALF and X_MG + 40 < p[0] < X_CY - 40:
            return "green"
    for name, pts, w, cls in STREETS:
        m = w / 2 + (WALK if cls != "lane" else 8) + (3 if name != own else -1)
        for p in probe:
            if dpoly(p, pts) < m:
                return "street"
    for o in placed:
        if o in skip:
            continue
        if sat(r, o, gap):
            return "building"
    for c in courts:
        if c in skip:
            continue
        if sat(r, c, 6):
            return "court"
    for L in LOTS:
        if sat(r, L["rect"], 10):
            return "lot"
    for o in STANDING:
        if abs(o["x"] - r["x"]) < 260 and abs(o["z"] - r["z"]) < 260 and sat(r, o, 14):
            return "standing"
    for c, need in BANKS:
        for p in probe:
            if math.dist(p, c) < need:
                return "bank"
    return None


def court_group(name, centre, out):
    """three kit buildings in a U round a paved court that opens toward `out` (a unit vector)"""
    ox, oz = out
    ux, uz = -oz, ox          # along the court's open side
    cw, cd = 62.0, 56.0
    court = {"x": centre[0], "z": centre[1], "ux": ux, "uz": uz, "w": cw, "d": cd, "kind": "court", "name": name}
    back = dict(kit(60, 37.5, 5))
    back.update({"x": centre[0] - ox * (cd / 2 + 4 + 37.5 / 2), "z": centre[1] - oz * (cd / 2 + 4 + 37.5 / 2), "ux": ux, "uz": uz, "street": name, "group": name})
    sides = []
    for sgn, st in ((+1, 4), (-1, 3)):
        b = dict(kit(37.5, 52.5, st))
        b.update({"x": centre[0] + ux * sgn * (cw / 2 + 4 + 37.5 / 2), "z": centre[1] + uz * sgn * (cw / 2 + 4 + 37.5 / 2), "ux": ux, "uz": uz, "street": name, "group": name})
        sides.append(b)
    grp = [back] + sides
    for b in grp:
        bad = ok(b, own=None, skip=grp)
        if bad:
            return bad
    bad = ok(court, own=None)
    if bad and bad != "street":
        return bad
    courts.append(court)
    placed.extend(grp)
    return None


def radial(s):
    th = s / RA
    return (math.cos(th), -math.sin(th))   # away from the Spire


def row(name, pts, width, side, items, start=60.0, end=60.0, gap=22.0, setback=8.0, walk=WALK, limit=99):
    """buildings along one side of a street, fronts to it"""
    arc = [0.0]
    for a, b in zip(pts, pts[1:]):
        arc.append(arc[-1] + math.dist(a, b))
    total = arc[-1]

    def at(a):
        for i in range(1, len(arc)):
            if a <= arc[i] or i == len(arc) - 1:
                f = (a - arc[i - 1]) / max(1e-9, arc[i] - arc[i - 1])
                p, q = pts[i - 1], pts[i]
                t = (q[0] - p[0], q[1] - p[1])
                L = math.hypot(*t)
                return (p[0] + t[0] * f, p[1] + t[1] * f), (t[0] / L, t[1] / L)
    pos, k, n = start, 0, 0
    while pos < total - end and n < limit:
        done = False
        for tries in range(len(items)):
            it = dict(items[(k + tries) % len(items)])
            if pos + it["w"] > total - end:
                continue
            c, t = at(pos + it["w"] / 2)
            nrm = (-t[1] * side, t[0] * side)
            off = width / 2 + walk + setback + it["d"] / 2
            r = dict(it)
            r.update({"x": c[0] + nrm[0] * off, "z": c[1] + nrm[1] * off, "ux": t[0], "uz": t[1], "street": name})
            bad = ok(r, own=name)
            if bad is None:
                placed.append(r)
                pos += it["w"] + gap
                n += 1
                k += tries + 1
                done = True
                break
            why[bad] = why.get(bad, 0) + 1
        if not done:
            pos += 12
    return n


T = pack
towers = [T("building_05"), T("building_08"), T("building_04"), T("building_07"), T("building_06"), T("building_01")]
mids = [T("building_03"), T("building_01"), T("building_02"), T("building_12"), T("building_07"), T("building_04")]
kits = [kit(45, 45, 5), kit(37.5, 45, 4), kit(52.5, 45, 6), kit(45, 37.5, 4), kit(60, 45, 5)]
kits_low = [kit(37.5, 37.5, 3), kit(45, 37.5, 4), kit(30, 37.5, 3), kit(52.5, 37.5, 4)]
small = [T("building_02"), T("building_03"), T("building_01")]

count = {}
# six groups round a court: one inside each lane's bow, one on each rung's lens court
r_in, r_out = (lambda s: (-radial(s)[0], -radial(s)[1])), radial
court_tries = {
    "Lab Court": [(polar(RA - d, KN["N1"]), r_in(KN["N1"])) for d in (235, 220, 250, 205)],
    "Cape Court": [(polar(RA + d, KN["S1"]), r_out(KN["S1"])) for d in (240, 225, 255, 210)],
    "Dock Court": [(polar(RA + d, KN["N2"] + ds), r_out(KN["N2"])) for d in (246, 232, 258, 220) for ds in (0, 25, -25)],
    "Garden Court": [(polar(RA - d, KN["S2"] + ds), r_in(KN["S2"])) for d in (240, 226, 254, 212) for ds in (0, 25, -25)],
    "North Rung Court": [(polar(RA, RUNG_S["N"] + d), tangent_axis(RUNG_S["N"], False)) for d in (92, 100, 108, 84)],
    "South Rung Court": [(polar(RA, RUNG_S["S"] - d), tangent_axis(RUNG_S["S"], True)) for d in (92, 100, 108, 84)],
}
court_fail = {}
for nm, tries in court_tries.items():
    for c, o in tries:
        bad = court_group(nm, c, o)
        if bad is None:
            break
        court_fail[nm] = bad
    else:
        continue
    court_fail.pop(nm, None)
count["groups round a court"] = len(courts)

count["AeroEast"] = row("AeroEast", AERO, W_BLVD, +1, towers, start=160, end=70) + row("AeroEast", AERO, W_BLVD, -1, towers[3:] + towers[:3], start=160, end=70)
for nm, st in (("Cyan Way", CY), ("Magenta Way", MG)):
    for side in (+1, -1):
        count[nm + (" a" if side > 0 else " b")] = row(nm, thin(st["pts"], 12), W_BLVD, side, towers + mids, start=70, end=70, gap=26, setback=14)
for k, r in RUNGS.items():
    count["Rung " + k] = row("Rung " + k, r["pts"], W_ST, +1, small + kits, start=48, end=48, gap=14, walk=12, setback=5) + row("Rung " + k, r["pts"], W_ST, -1, small[1:] + small[:1] + kits, start=48, end=48, gap=14, walk=12, setback=5)
for k, r in LANES.items():
    count[k] = row(k, r["pts"], W_LANE, +1, small + kits_low, start=60, end=60, gap=18, walk=8, setback=8, limit=4) + row(k, r["pts"], W_LANE, -1, small[1:] + small[:1] + kits_low, start=60, end=60, gap=18, walk=8, setback=8, limit=4)

n_pack = sum(1 for r in placed if r["kind"] == "pack")
n_kit = sum(1 for r in placed if r["kind"] == "kit")
parts_pack = sum(r["parts"] for r in placed if r["kind"] == "pack")
parts_kit = sum(r["parts"] for r in placed if r["kind"] == "kit")

# ------------------------------------------------------------------ the street list
street_rows = []


def add_row(name, cls, width, length, lo, hi, graded, curved, note):
    street_rows.append({"name": name, "cls": cls, "width": width, "len": length, "lo": lo, "hi": hi, "graded": graded, "curved": curved, "note": note})


for key, nm, st in (("CY", "Cyan Way", CY), ("MG", "Magenta Way", MG)):
    rows, ramps = PROF[key]
    total = st["arc"][-1]
    level = sum(r["a1"] - r["a0"] for r in rows)
    add_row(nm, "boulevard", W_BLVD, total, DOWN, UP, total - level, total, "steepest %.1f %%; tightest bend radius %.0f" % (max(r["max"] for r in ramps), min_radius(thin(st["pts"], 16))))
add_row("AeroEast (stays: same line, same level)", "boulevard", W_BLVD, plen(AERO), 0, 0, 0, 0, "level")
add_row("North Gate (the Outer Avenue's first stretch: stays)", "street", 40.0, plen(GATE_N), 0, 0, 0, 0, "level; from the standing junction to the north fork")
add_row("South Gate (the Outer Avenue's first stretch: stays)", "street", 40.0, plen(GATE_S), 0, 0, 0, 0, "level; from the standing junction to the south fork")
for k, r in RUNGS.items():
    add_row("Rung " + k, "street", W_ST, r["len"], RUNG_H, RUNG_H, 0, 0, "level at +3 across its lens court")
for k, r in LANES.items():
    # from its start's level down (or up) to the ground in its middle and on to its end's level
    g = max(abs(r["h0"]), abs(r["h1"])) / max(1.0, r["len"] / 2 - 40) * 100
    add_row(k, "lane", W_LANE, r["len"], min(r["h0"], r["h1"], 0), max(r["h0"], r["h1"], 0), r["len"] - 80, r["len"], "round %s; bend radius %.0f; at most %.1f %%" % (r["round"], r["radius"], g))

tot = sum(r["len"] for r in street_rows)
on_grade = sum(r["graded"] for r in street_rows)
on_either = sum(max(r["graded"], r["curved"]) for r in street_rows)

out = {
    "O": (OX, OZ), "RA": RA, "KN": KN, "nodes": {k: polar(RA, s) for k, s in KN.items()},
    "CY": CY, "MG": MG, "PROF": {k: {"rows": PROF[k][0], "ramps": PROF[k][1]} for k in PROF},
    "hsamples": {k: [(a, height_at(k, a)) for a in [i * 4.0 for i in range(int((CY if k == "CY" else MG)["arc"][-1] / 4) + 1)]] for k in PROF},
    "GATE_N": GATE_N, "GATE_S": GATE_S, "AERO": AERO, "RUNGS": RUNGS, "LANES": LANES, "OUTLINE": OUTLINE, "BELT": BELT,
    "LOTS": LOTS, "RING": RING, "GREEN_HALF": GREEN_HALF, "X_MG": X_MG, "X_CY": X_CY, "placed": placed, "courts": courts,
    "goes_b": goes_b, "kept_row": kept_row, "streets": street_rows, "UP": UP, "DOWN": DOWN, "RUNG_H": RUNG_H,
    "tot": tot, "on_grade": on_grade, "on_either": on_either, "n_pack": n_pack, "n_kit": n_kit, "parts_pack": parts_pack, "parts_kit": parts_kit,
    "goes_chain": goes_chain,
}
json.dump(out, open(os.path.join(HERE, "design.json"), "w", encoding="utf-8"))

if __name__ == "__main__":
    # no standing building that stays may stand in a new street's way
    for o in STANDING:
        c4 = rect_pts(o)
        pr = c4 + [((c4[i][0] + c4[(i + 1) % 4][0]) / 2, (c4[i][1] + c4[(i + 1) % 4][1]) / 2) for i in range(4)]
        for name, pts, w, cls in STREETS:
            if name in ("AeroEast", "North Gate", "South Gate"):
                continue
            dmin = min(dpoly(q, pts) for q in pr)
            if dmin < w / 2 + WALK + 12:
                print("!! a standing building that stays at (%.0f, %.0f) is %.0f from %s's centre line" % (o["x"], o["z"], dmin, name))
    straddle = [r for r in goes_b if not inside(OUTLINE, r["x"], r["z"])]
    print("standing buildings that straddle the outline (they go too):", [(round(r["x"]), round(r["z"]), r["w"], r["d"]) for r in straddle])
    print("the middle line: an arc of radius %.0f round (%.0f, %.0f); crossings and forks:" % (RA, OX, OZ))
    for k, s in KN.items():
        p = polar(RA, s)
        print("   %s  station %6.0f  at (%.0f, %.0f)" % (k, s, p[0], p[1]))
    for name, a, b, sign in LENS:
        seg = [u for s, u in SU if KN[a] <= s <= KN[b]]
        print("   lens %-3s long %.0f, wide %.0f (centre lines)" % (name, KN[b] - KN[a], 2 * max(abs(u) for u in seg)))
    print("where two lenses meet each boulevard runs %.1f degrees off the middle line" % math.degrees(math.atan(NODE_SLOPE)))
    print("where the boulevards cross AeroEast: Cyan x %.0f, Magenta x %.0f; the ring at x %.0f" % (X_CY, X_MG, RING[0]))
    for key, nm, st in (("CY", "Cyan Way", CY), ("MG", "Magenta Way", MG)):
        rows, ramps = PROF[key]
        print("%s: %.0f studs; tightest bend radius %.0f" % (nm, st["arc"][-1], min_radius(thin(st["pts"], 16))))
        for r in rows:
            p, _ = point_at_arc(st, (r["a0"] + r["a1"]) / 2)
            print("   level %-10s %+5.1f  %4.0f long  at (%.0f, %.0f)" % (r["name"], r["h"], r["a1"] - r["a0"], p[0], p[1]))
        for r in ramps:
            print("   ramp  %-10s -> %-10s run %5.0f rise %+5.1f  mean %.1f %%  steepest %.1f %%" % (r["from"], r["to"], r["run"], r["rise"], r["avg"], r["max"]))
    for k in ("S2", "S1", "N1", "N2"):
        _, t1 = point_at_arc(CY, arc_at(CY, KN[k]))
        _, t2 = point_at_arc(MG, arc_at(MG, KN[k]))
        ang = math.degrees(math.acos(max(-1, min(1, abs(t1[0] * t2[0] + t1[1] * t2[1])))))
        print("   crossing %s: the two cross at %.0f degrees; a deck 80 wide (road + walks) spans %.0f along the upper one" % (k, ang, 80 / math.sin(math.radians(ang))))
    for nm, st in (("Cyan", CY), ("Magenta", MG)):
        print("   %s: nearest the beltway's centre line %.0f, nearest the Spire %.0f, nearest the outline's west side x %.0f" % (nm, min(dpoly(p, BELT) for p in st["pts"][::4]), min(math.hypot(p[0] - OX, p[1] - OZ) for p in st["pts"]), min(p[0] for p in st["pts"])))
    print("gates: north %.0f, south %.0f; forks at (%.0f, %.0f) and (%.0f, %.0f)" % (plen(GATE_N), plen(GATE_S), NFp[0], NFp[1], SFp[0], SFp[1]))
    for k, r in RUNGS.items():
        print("   rung %-2s %.0f long at %+.0f, from (%.0f, %.0f) to (%.0f, %.0f)" % (k, r["len"], r["h"], r["pts"][0][0], r["pts"][0][1], r["pts"][1][0], r["pts"][1][1]))
    for k, r in LANES.items():
        print("   %-12s round %s: %.0f long, ends %+.1f / %+.1f, radius %.0f, from (%.0f, %.0f) by (%.0f, %.0f) to (%.0f, %.0f)" % (k, r["round"], r["len"], r["h0"], r["h1"], r["radius"], r["pts"][0][0], r["pts"][0][1], r["bow"][0], r["bow"][1], r["pts"][-1][0], r["pts"][-1][1]))
    print("STREETS: %.0f studs in all; on a grade %.0f (%.1f %%); on a grade or a curve %.0f (%.1f %%)" % (tot, on_grade, on_grade / tot * 100, on_either, on_either / tot * 100))
    for r in street_rows:
        print("   %-42s %-9s %2.0f wide %6.0f long  %+5.1f .. %+5.1f  %s" % (r["name"], r["cls"], r["width"], r["len"], r["lo"], r["hi"], r["note"]))
    print("OUTLINE: area %.2f M square studs" % (area(OUTLINE) / 1e6))
    print("standing Outer buildings inside (they go): %d, about %.0f parts; kept in the rows along the seam streets: %d" % (len(goes_b), sum(parts_of(r) for r in goes_b), len(kept_row)))
    under = [r for r in goes_b if r["scale_hi"] < 0.62]
    either = [r for r in goes_b if r["scale_lo"] < 0.62 <= r["scale_hi"]]
    print("   of those that go: surely under x0.62 %d, either %d" % (len(under), len(either)))
    ku = [r for r in kept_row if (r.get("scale") or r.get("scale_hi") or 1) < 0.62]
    print("   of the kept rows: under x0.62 %d of %d" % (len(ku), len(kept_row)))
    print("standing streets east of x 11478: " + ", ".join("%s %.0f" % (k, v) for k, v in goes_chain.items()))
    print("PLANNED buildings: %d from the catalogue's Pack (%d parts), %d from the city kit (%d parts); court groups %d (failed: %s)" % (n_pack, parts_pack, n_kit, parts_kit, len(courts), court_fail))
    print("   by street:", count)
    print("   refused, by reason:", why)
    hist = {}
    for r in placed:
        k = r.get("design", "kit %gx%g/%d" % (r["w"], r["d"], r.get("storeys", 0)))
        hist[k] = hist.get(k, 0) + 1
    print("   by design:", dict(sorted(hist.items())))
    for L in LOTS:
        print("   lot %-6s %-18s front middle (%.0f, %.0f) facing %s, %g x %g" % (L["id"], L["name"], L["x"], L["z"], "south" if L["front"][1] > 0 else "north", L["w"], L["d"]))
