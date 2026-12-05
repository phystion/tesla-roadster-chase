# tools/z5_fixed.py (contract Z5, phase 2): THE FIXED THINGS that are points (offline proof, src read only): every
# position written in Shared/Missions/Places.lua, Shared/Missions/Config.lua, Shared/Activities.lua and Shared/BankHeist.lua
# (Vector3.new(x, y, z) and { x, y, z } triples), each tested against DOUBLE HELIX: inside the district's edge, within 60
# of it, or on / beside one of its decks (within half the deck + 14). Also the beltway's inner side: every point of the
# district's build (decks, sidewalks, walls, buildings, trees, benches, THE RING) at least 33 + 2 from the beltway's
# centre line (its deck's half width 33 and its barrier). Writes tools/z5_data/z5_fixed_last.txt.
#   python -I z5_fixed.py
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z5_geo as G   # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
DATA = os.path.join(HERE, "z5_data")
g = json.load(open(os.path.join(DATA, "gen.json"), encoding="utf-8"))
OUT = [tuple(p) for p in g["outline"]]
BELT = [tuple(p) for p in g["belt"]]
FILES = ["src/Shared/Missions/Places.lua", "src/Shared/Missions/Config.lua", "src/Shared/Activities.lua", "src/Shared/BankHeist.lua"]
NUM = r"(-?\d+(?:\.\d+)?)"
PAT = [re.compile(r"Vector3\.new\(\s*" + NUM + r"\s*,\s*" + NUM + r"\s*,\s*" + NUM + r"\s*\)"),
       re.compile(r"\bV3?\(\s*" + NUM + r"\s*,\s*" + NUM + r"\s*,\s*" + NUM + r"\s*[,)]"),
       re.compile(r"\bat\(\s*" + NUM + r"\s*,\s*" + NUM + r"\s*,\s*" + NUM + r"\s*[,)]"),
       re.compile(r"\{\s*" + NUM + r"\s*,\s*" + NUM + r"\s*,\s*" + NUM + r"\s*\}")]


def dist_poly(p, poly):
    return min(G.seg_dist(p, a, b)[0] for a, b in zip(poly, poly[1:] + poly[:1]))


decks = []
for c in g["chains"]:
    pts = [(p[0], p[2]) for p in c["p"]]
    for a, b in zip(pts, pts[1:]):
        decks.append((a, b, c["w"] / 2 + 14, c["n"]))
lines = []
near = 0
for f in FILES:
    path = os.path.join(ROOT, f)
    if not os.path.exists(path):
        lines.append("%s: not there" % f)
        continue
    text = open(path, encoding="utf-8").read()
    n = 0
    for ln, row in enumerate(text.split("\n"), 1):
        for pat in PAT:
            for m in pat.finditer(row):
                x, y, z = float(m.group(1)), float(m.group(2)), float(m.group(3))
                if abs(x) < 1 and abs(z) < 1:
                    continue
                n += 1
                p = (x, z)
                ins = G.inside(OUT, p)
                d = dist_poly(p, OUT)
                on = [nm for a, b, r, nm in decks if G.seg_dist(p, a, b)[0] <= r]
                if ins or d <= 60 or on:
                    near += 1
                    lines.append("  %s:%d (%.0f, %.0f, %.0f): %s, %.0f from the edge%s" % (f, ln, x, y, z, "INSIDE" if ins else "outside", d,
                                                                                 ("; beside " + ", ".join(sorted(set(on)))) if on else ""))
    lines.append("%s: %d positions" % (f, n))
lines.insert(0, "points of the quests, activities, banks and stores within 60 of DOUBLE HELIX or on its streets: %d" % near)
# the beltway's inner side
worst = (1e9, None)
things = []
for w in g["walks"]:
    for p in w["poly"]:
        things.append((tuple(p), "sidewalk"))
for w in g["walls"]:
    things.append((tuple(w["a"]), "wall"))
    things.append((tuple(w["b"]), "wall"))
for b in g["buildings"]:
    hw, hd = b["w"] / 2, b["d"] / 2
    fx, fz = b["fx"], b["fz"]
    ux, uz = -fz, fx
    for sx, sz in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        things.append(((b["x"] + ux * hw * sx + fx * hd * sz, b["z"] + uz * hw * sx + fz * hd * sz), "building " + b["id"]))
for t in g["trees"]:
    things.append(((t["x"], t["z"]), "tree"))
for c in g["chains"]:
    for p in c["p"]:
        if c["n"] != "HelixAeroE":
            things.append(((p[0], p[2]), "deck node of " + c["n"]))
for p, what in things:
    d = min(G.seg_dist(p, a, b)[0] for a, b in zip(BELT, BELT[1:]))
    if d < worst[0]:
        worst = (d, what, p)
lines.append("the nearest thing of the district's build to the beltway's centre line (AeroEast's own end at C2JE aside): %.1f (%s at (%.0f, %.0f)); the beltway's deck half width 33 + barrier 2 = 35" % (
    worst[0], worst[1], worst[2][0], worst[2][1]))
text = "\n".join(lines)
print(text)
open(os.path.join(DATA, "z5_fixed_last.txt"), "w", encoding="utf-8").write(text + "\n")
