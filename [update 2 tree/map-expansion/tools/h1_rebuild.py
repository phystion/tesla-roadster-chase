"""tools/h1_rebuild.py (contract H1): THE REBUILD'S OWN CHECKS and the plan picture reports/H1_plan.png, on
tools/h1_data/rebuild_plan.json (72_district_E.lua's "rebuildplan", run by tools/h1_rebuild.luau on the real layout).

Its own geometry (not the builder's): every kit building's footprint and whole extent (eaves, verges, balconies) as
polygons, against each other and against the district's things as the layout has them (tools/z4b_data/z4b_blocks.json:
sidewalk pieces, terrace walls and piers, pavings, pines, props with fences as panels, the square's landmarks, the
catalogue buildings, BRAM's spot), the lots each covers (every part-built lot in exactly one building), its ground's
spread. Decks are the planner's own test (the layout's W.roadGap): not repeated here.
    python -I tools/h1_rebuild.py
"""
import collections
import json
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
PLAN = json.load(open(os.path.join(HERE, "h1_data", "rebuild_plan.json")))
Z = json.load(open(os.path.join(HERE, "z4b_data", "z4b_blocks.json")))
LY = json.load(open(os.path.join(HERE, "z4b_data", "east_z4b.json")))
out = []


def say(s):
    out.append(s)
    print(s)


def near(P, Q, gap):
    for poly in (P, Q):
        n = len(poly)
        for i in range(n):
            a, b = poly[i], poly[(i + 1) % n]
            ax, az = b[1] - a[1], a[0] - b[0]
            L = math.hypot(ax, az)
            if L < 1e-9:
                continue
            ax, az = ax / L, az / L
            p = [x * ax + z * az for x, z in P]
            q = [x * ax + z * az for x, z in Q]
            if max(p) + gap <= min(q) or max(q) + gap <= min(p):
                return False
    return True


def rect(cx, cz, ux, uz, hu, hn):
    nx, nz = -uz, ux
    return [(cx - ux * hu - nx * hn, cz - uz * hu - nz * hn), (cx + ux * hu - nx * hn, cz + uz * hu - nz * hn), (cx + ux * hu + nx * hn, cz + uz * hu + nz * hn),
            (cx - ux * hu + nx * hn, cz - uz * hu + nz * hn)]


B = PLAN["buildings"]
foot = [[tuple(p) for p in b["foot4"]] for b in B]
env = [[tuple(p) for p in b["env4"]] for b in B]
# the district's things
things = collections.defaultdict(list)
for w in Z["walks"]:
    q = [tuple(p) for p in w["poly"]]
    if len(q) <= 4:
        things["walk"].append(q)
    else:
        for i in range(1, len(q) - 1):
            things["walk"].append([q[0], q[i], q[i + 1]])
for wl in Z["walls"]:
    a, b2, t = wl["a"], wl["b"], wl["t"]
    dx, dz = b2[0] - a[0], b2[1] - a[1]
    L = math.hypot(dx, dz)
    if L > 0.2:
        nx, nz = -dz / L * t / 2, dx / L * t / 2
        things["wall"].append([(a[0] + nx, a[1] + nz), (b2[0] + nx, b2[1] + nz), (b2[0] - nx, b2[1] - nz), (a[0] - nx, a[1] - nz)])
for pr in Z["piers"]:
    tx, tz = pr["t"]
    if abs(tx) + abs(tz) < 0.01:
        tx, tz = 1, 0
    L = math.hypot(tx, tz)
    things["wall"].append(rect(pr["p"][0], pr["p"][1], tx / L, tz / L, pr["s"] / 2, pr["s"] / 2))
for pv in Z["pavings"]:
    if pv.get("box"):
        bx = pv["box"]
        things["pave"].append(rect(bx["c"][0], bx["c"][1], bx["u"][0], bx["u"][1], bx["hw"], bx["hd"]))
    else:
        for t in pv["tris"]:
            things["pave"].append([tuple(p) for p in t])
for t in Z["trees"]:
    things["pine"].append(rect(t["x"], t["z"], 1, 0, 0.5, 0.5))
for p in Z["props"]:
    if p["kind"] == "fence":
        a, b2 = p["a"], p["b"]
        dx, dz = b2[0] - a[0], b2[1] - a[1]
        L = math.hypot(dx, dz)
        if L > 0.2:
            nx, nz = -dz / L * 0.3, dx / L * 0.3
            things["prop"].append([(a[0] + nx, a[1] + nz), (b2[0] + nx, b2[1] + nz), (b2[0] - nx, b2[1] - nz), (a[0] - nx, a[1] - nz)])
    else:
        r = 5.5 if p["kind"] == "stall" else 2.8 if p["kind"] == "bench" else 1.6
        things["prop"].append(rect(p["x"], p["z"], 1, 0, r, r))
for s in Z["structs"]:
    r = s["s"] / 2 + 2 if s["kind"] == "belltower" else s["r"] + 1
    things["struct"].append(rect(s["x"], s["z"], 1, 0, r, r))
for b in Z["buildings"]:
    if b["kind"] == "pack":
        L = math.hypot(b["fx"], b["fz"])
        fx, fz = b["fx"] / L, b["fz"] / L
        things["pack"].append(rect(b["cx"], b["cz"], -fz, fx, b["w"] / 2, b["d"] / 2))


def bb(poly):
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    return min(xs), max(xs), min(zs), max(zs)


def hits(poly, kind, gap):
    b0 = bb(poly)
    n = 0
    for q in things[kind]:
        b1 = bb(q)
        if b1[1] + gap < b0[0] or b1[0] - gap > b0[1] or b1[3] + gap < b0[2] or b1[2] - gap > b0[3]:
            continue
        if near(poly, q, gap):
            n += 1
    return n


# A: the extents of two kit buildings never meet
pairs = 0
bbs = [bb(e) for e in env]
for i in range(len(env)):
    for j in range(i + 1, len(env)):
        a, c = bbs[i], bbs[j]
        if a[1] < c[0] or c[1] < a[0] or a[3] < c[2] or c[3] < a[2]:
            continue
        if near(env[i], env[j], 0.0):
            pairs += 1
            if pairs <= 4:
                say("A  %s and %s: their extents meet" % (B[i]["name"], B[j]["name"]))
say("A  kit buildings whose extents (eaves, verges, balconies) meet another's: %d pairs" % pairs)
# B: each extent off the sidewalks, terrace walls / piers, the square's landmarks, the catalogue buildings; each
# footprint off the pavings, props, pines
cnt = collections.Counter()
for i, b in enumerate(B):
    for kind, gap, poly in (("walk", 0.0, env[i]), ("wall", 0.0, env[i]), ("struct", 0.0, env[i]), ("pack", 0.0, env[i]), ("pave", 0.0, foot[i]),
                            ("prop", 0.0, foot[i]), ("pine", 4.0, foot[i]), ("pine", 2.0, env[i])):
        n = hits(poly, kind, gap)
        if n:
            cnt[kind] += 1
            if cnt[kind] <= 3:
                say("B  %s: %s %s within %.1f" % (b["name"], "its extent" if poly is env[i] else "its footprint", kind, gap))
say("B  extents over a sidewalk %d, a terrace wall or pier %d, a landmark %d, a catalogue building %d; footprints on a paving %d, a prop %d; pines too near %d" % (
    cnt["walk"], cnt["wall"], cnt["struct"], cnt["pack"], cnt["pave"], cnt["prop"], cnt["pine"]))
# C: every part-built lot in exactly one building
own = [b for b in Z["buildings"] if b["kind"] != "pack"]
seen = collections.Counter(i for b in B for i in b["ids"])
dup = [k for k, v in seen.items() if v > 1]
miss = [b["id"] for b in own if b["id"] not in seen and not any(b["id"] in k for k in PLAN["kept"])]
say("C  lots %d: in a kit building %d, kept as they were %d, in two buildings %d, in none %d" % (len(own), len(seen), sum(len(k) for k in PLAN["kept"]), len(dup), len(miss)))
# D: the ground under each footprint level within 0.9; BRAM 25 clear
lev = max(b["level"] for b in B)
bram = (15784, 400)
bramMin = min(min(math.hypot(p[0] - bram[0], p[1] - bram[1]) for p in e) for e in env)
say("D  the ground under the walls: the most spread %.2f (0.9 allowed); BRAM's spot to the nearest extent corner %.1f (25 wanted)" % (lev, bramMin))
# the counts
by = collections.Counter(len(b["ids"]) for b in B)
say("BEFORE: %d part-built buildings (344 chalets, the hall, the inn, 3 barns) + 35 catalogue + the bell tower; AFTER: %d city-kit buildings (%d of one lot, %d of two, %d of three) + 35 catalogue + the bell tower" % (
    len(own), len(B), by[1], by[2], by[3]))
sizes = collections.Counter("%gx%g" % (b["w"], b["d"]) for b in B)
say("parts: the kit buildings %d (%d .. %d, mean %.1f), the part-built ones they replace %d; pass %s" % (PLAN["partsNew"], min(b["parts"] for b in B), max(b["parts"] for b in B),
                                                                                             PLAN["partsNew"] / len(B), PLAN["partsOld"], PLAN.get("pass", "?")))
bad = pairs + sum(cnt.values()) + len(dup) + len(miss) + (1 if lev > 0.9 else 0) + (1 if bramMin < 25 else 0)
say("RESULT: %d things to look at" % bad)
open(os.path.join(HERE, "h1_data", "rebuild_check_last.txt"), "w").write("\n".join(out) + "\n")

# ---------------------------------------------------------------------------------------------------------------------
# THE PICTURE: Highstep from above, today's part-built buildings in grey, the kit buildings in colour by how many lots
# each took (one, two, three), their extents outlined; streets, sidewalks, terrace walls, pavings, pines, the catalogue
# buildings; a scale bar
# ---------------------------------------------------------------------------------------------------------------------
x0, x1 = 15700, 17360
z0, z1 = -1680, 1990
S = 0.62  # px per stud
PAD = 40
W = int((x1 - x0) * S) * 2 + PAD * 3
H = int((z1 - z0) * S) + PAD * 2 + 70
img = Image.new("RGB", (W, H), (236, 238, 234))
dr = ImageDraw.Draw(img)
try:
    F = ImageFont.truetype("arial.ttf", 15)
    FB = ImageFont.truetype("arialbd.ttf", 20)
except Exception:
    F = FB = ImageFont.load_default()


def P(ox, x, z):
    return (ox + (x - x0) * S, PAD + 60 + (z - z0) * S)


def poly(ox, pts, fill=None, outline=None, width=1):
    q = [P(ox, p[0], p[1]) for p in pts]
    dr.polygon(q, fill=fill, outline=outline)
    if outline and width > 1:
        dr.line(q + [q[0]], fill=outline, width=width)


inZ = Z["z4b"] if "z4b" in Z else None
for panel, ox in (("today", PAD), ("after", PAD * 2 + int((x1 - x0) * S))):
    # streets
    for c in LY["chains"]:
        pts = [(p[0], p[2]) for p in c["pts"]]
        if not any(x0 - 50 < p[0] < x1 + 50 and z0 - 50 < p[1] < z1 + 50 for p in pts):
            continue
        w = max(1, int((c.get("width") or 30) * S))
        dr.line([P(ox, p[0], p[1]) for p in pts], fill=(96, 98, 104), width=w)
    for q in things["walk"]:
        poly(ox, q, fill=(206, 204, 196))
    for q in things["pave"]:
        poly(ox, q, fill=(214, 200, 176))
    for q in things["wall"]:
        poly(ox, q, fill=(120, 112, 104))
    for q in things["pack"]:
        poly(ox, q, fill=(150, 146, 150), outline=(110, 106, 110))
    for q in things["struct"]:
        poly(ox, q, fill=(160, 120, 90))
    for t in Z["trees"]:
        c = P(ox, t["x"], t["z"])
        dr.ellipse([c[0] - 2, c[1] - 2, c[0] + 2, c[1] + 2], fill=(60, 110, 70))
    if panel == "today":
        for b in own:
            L = math.hypot(b["fx"], b["fz"])
            fx, fz = b["fx"] / L, b["fz"] / L
            poly(ox, rect(b["cx"], b["cz"], -fz, fx, b["w"] / 2, b["d"] / 2), fill=(176, 170, 162), outline=(120, 112, 104))
        dr.text((ox, PAD), "TODAY: %d part-built buildings (10 .. 16 parts each, %d in all) + 35 catalogue (dark grey)" % (len(own), PLAN["partsOld"]), font=F, fill=(20, 20, 24))
    else:
        COL = {1: (70, 130, 200), 2: (220, 120, 40), 3: (180, 50, 60)}
        for i, b in enumerate(B):
            poly(ox, env[i], outline=(80, 80, 86))
            poly(ox, foot[i], fill=COL[len(b["ids"])], outline=(30, 30, 34))
        dr.text((ox, PAD), "AFTER \"rebuild\": %d city-kit buildings (%d parts): blue one lot, orange two, red three; thin outline = eaves / balconies" % (len(B), PLAN["partsNew"]),
                font=F, fill=(20, 20, 24))
dr.text((PAD, 10), "HIGHSTEP (Summit City) from above: its part-built buildings swapped for the city kit's alpine buildings (72_district_E.lua \"rebuild\", contract H1)", font=FB, fill=(20, 20, 24))
y = H - 24
dr.line([(PAD, y), (PAD + 200 * S, y)], fill=(20, 20, 20), width=3)
dr.text((PAD + 200 * S + 6, y - 9), "200 studs", font=F, fill=(20, 20, 20))
img.save(os.path.join(MX, "reports", "H1_plan.png"))
print("wrote reports/H1_plan.png", img.size)
