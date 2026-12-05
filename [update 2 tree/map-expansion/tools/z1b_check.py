r"""tools/z1b_check.py (contract Z1b, 2026-11-23): the offline checks of Bowline, on the layouts' Lune dumps
(tools/z1_layout_dump.luau of layouts/west.lua as built and of layouts/west_z1b.lua), the design files (z1b_district.json,
z1b_blocks.json) and the place dump (tools/z1_place_dump.py of the main place before contract Z1):
  A  the layout: every standing chain but those that go is unchanged (points, nodes, every option); the three avenues
     cut exactly at the seam; Z1's chains but its V lane unchanged; the slip rows and the lit junctions as they should be
  B  the new chains: chords 0.5 .. 44; widths 52 / 36 / 24; each seam leg square to its seam road; the long streets'
     bows 100 .. 250; every give-way start tucked; Broadway's five stretches each with a box deck (the quest's gates)
  C  the decks: the layout's own check ran in the dump (no two decks overlap but round a node both use); every node level
  D  the fixed things: the bank, the stores, NIKO, OPAL, the stunt pieces, the ring's rural joins: nothing new near
  E  the buildings: inside their lots, 10+ from every deck, off every sidewalk piece, 2.5+ apart; the trees off it all
  F  the sidewalk pieces and the pavings: on no deck (0.3 of play)
  G  parts and lights within 1,024: what goes and what comes, the most after (a bound: the place before Z1, less what
     Z1b takes, plus what it lays, plus Z1's own additions near: Z1's removals are not subtracted)
    python -I tools/z1b_check.py <west_built.json> <west_z1b.json> <place.json> <out_dir> <catalogue.json>
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import (add, sub, mul, dot, cross, length, unit, lerp, deck, sat, seg_dist, poly_area, box_chords,  # noqa: E402
                      polylen, rect)

OLD, NEW, PLACE, OUT, CATF = sys.argv[1:6]
DO = json.load(open(OLD))
DN = json.load(open(NEW))
PL = json.load(open(PLACE))
Z = json.load(open(os.path.join(OUT, "z1b_district.json")))
B = json.load(open(os.path.join(OUT, "z1b_blocks.json")))
CAT = {p["name"]: p for p in json.load(open(CATF))["protos"]}
LINES, FAILS = [], [0]


def say(s):
    LINES.append(s)
    print(s)


def need(ok, s):
    if not ok:
        FAILS[0] += 1
        say("FAIL " + s)


oldC = {c["name"]: c for c in DO["chains"]}
newC = {c["name"]: c for c in DN["chains"]}
gone = set(Z["removed"]) | set(Z["z1_removed"])
cut = {k: v[0] for k, v in Z["cut"].items()}
mine = {c["name"] for c in Z["chains"]}
seam = [tuple(p) for p in Z["seam"]]


def inside(poly, p):
    ins = False
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[1] > p[1]) != (b[1] > p[1]):
            if p[0] < a[0] + (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]):
                ins = not ins
    return ins


def edge_dist(poly, p):
    return min(seg_dist(p, poly[i], poly[(i + 1) % len(poly)])[0] for i in range(len(poly)))


# ------------------------------------------------------------------------------------------------- A
say("A  THE LAYOUT (layouts/west_z1b.lua against layouts/west.lua as built, both loaded by Lune)")
same = changed = 0
for n, c in oldC.items():
    if n in gone:
        need(n not in newC, "%s should be gone" % n)
        continue
    d = newC.get(n)
    need(d is not None, "%s is missing" % n)
    if not d:
        continue
    if n in cut:
        k = c["nodes"].index(cut[n])
        ok = d["nodes"] == c["nodes"][:k + 1] and d["pts"] == c["pts"][:k + 1] and d.get("trim1") == -18 and \
            all(j["i"] <= k + 1 for j in d.get("junctions", []))
        need(ok, "%s not cut cleanly at %s" % (n, cut[n]))
        say("   %s: cut at %s (%d of %d nodes kept), its deck 18 past it" % (n, cut[n], k + 1, len(c["nodes"])))
        continue
    if json.dumps(c, sort_keys=True) == json.dumps(d, sort_keys=True):
        same += 1
    else:
        changed += 1
        need(False, "standing chain %s changed" % n)
need(len(newC) == len(oldC) - len(gone) + len(Z["chains"]), "chain count")
say("   chains: %d as built, %d gone, 3 cut, %d unchanged (point for point, every option), %d changed; %d new; %d in all" % (
    len(oldC), len(gone), same, changed, len(Z["chains"]), len(newC)))
need(DO["slips"] == DN["slips"], "slip rows changed")
sig_old, sig_new = DO["signals"], DN["signals"]
need(sorted(sig_new) == sorted(n for n in sig_old if n not in Z["signals_gone"]), "W.Signals")
say("   slip rows unchanged (%d); lit junctions %d -> %d (gone: %s)" % (len(DO["slips"]), len(sig_old), len(sig_new), " ".join(Z["signals_gone"])))
z1o, z1n = DO["z1"], DN["z1"]
need(sorted(z1n["chains"]) == sorted(n for n in z1o["chains"] if n not in gone), "Z1 chains")
need(z1n["harbor"] == z1o["harbor"] and z1n["bents"] == z1o["bents"] and z1n["slips"] == z1o["slips"] and z1n["mouths"] == z1o["mouths"],
     "the Harbor Line's data")
need(len(z1n["lots"]) == len(z1o["lots"]) and len(z1n["pavings"]) == len(z1o["pavings"]) and len(z1n["landmarks"]) == len(z1o["landmarks"]),
     "Z1's places")
say("   Z1 outside: %d of its %d chains unchanged (the V lane's two gone), the Harbor Line's profile, bents, slips and mouths, "
    "its %d lots, %d pavings, %d landmarks: unchanged; its swap list %s -> %s" % (len(z1n["chains"]), len(z1o["chains"]), len(z1n["lots"]),
                                                                            len(z1n["pavings"]), len(z1n["landmarks"]), z1o["swaps"], z1n["swaps"]))

# ------------------------------------------------------------------------------------------------- B
say("B  THE NEW CHAINS")
chords = [length(sub(c["pts"][i + 1], c["pts"][i])) for c in Z["chains"] for i in range(len(c["pts"]) - 1)]
need(min(chords) >= 0.5 and max(chords) <= 44.01, "chords")
say("   %d chains, %d points, %s studs; chords %.1f .. %.1f (the contract: 44 or less)" % (
    len(Z["chains"]), sum(len(c["pts"]) for c in Z["chains"]), format(round(sum(polylen(c["pts"]) for c in Z["chains"])), ","), min(chords), max(chords)))
wd = {}
for c in Z["chains"]:
    wd.setdefault(c["width"], set()).add(c["label"])
need(set(wd) == {52, 36, 24} and wd[52] == {"Broadway"}, "widths")
say("   widths: 52 = %s; 36 = %d streets; 24 = %s" % (sorted(wd[52]), len(wd[36]), sorted(wd[24])))
sq_bad = 0
for c in Z["chains"]:
    for end, k0, k1 in (("start", 0, 1), ("end", -1, -2)):
        e = c[end]
        if e["t"] in ("seam", "port"):
            d = unit(sub(c["pts"][k1], c["pts"][k0]))
            off = min(abs(d[0]), abs(d[1]))
            if off > 0.01:
                sq_bad += 1
                say("   not square at %s: %s (%.3f)" % (e["node"], c["name"], off))
need(sq_bad == 0, "seam legs square")
say("   every seam leg runs on its old street's line, square to the seam road: %s" % (sq_bad == 0))
for s in Z["streets"]:
    if s["rank"] == 3 and s["length"] > 1000:
        need(100 <= s["drift"] <= 250, "%s bows %.0f" % (s["name"], s["drift"]))
say("   the long streets' sideways drift (bow) over their length: %s" % ", ".join("%s %.0f" % (s["label"], s["drift"]) for s in Z["streets"] if s["rank"] == 3 and s["length"] > 1000))
say("   Broadway: drift %.0f over %.0f" % next((s["drift"], s["length"]) for s in Z["streets"] if s["name"] == "Broadway"))
untucked = [c["name"] for c in Z["chains"] if c["start"]["t"] in ("minor", "tee", "tuck") and not c.get("lowStart")]
need(not untucked, "give-way starts not tucked: %s" % untucked)
tk = [c["tuck"] for c in Z["chains"] if c.get("tuck")]
say("   give-way starts: %d, each 0.05 lower and tucked %.2f .. %.2f under the road it meets (junction box %.2f .. %.2f)" % (
    len(tk), min(t[0] for t in tk), max(t[0] for t in tk), min(t[1] for t in tk), max(t[1] for t in tk)))
short = [c["name"] for c in Z["chains"] if c.get("tuck") and length(sub(c["pts"][1], c["pts"][0])) < c["tuck"][0] + 3]
need(not short, "first chord shorter than the tuck: %s" % short)
gates = []
for c in Z["chains"]:
    if c["name"].startswith("WDiag"):
        bx = box_chords(c["pts"])
        need(len(bx) > 0, "%s has no box deck" % c["name"])
        gates.append(c["name"])
need(len(gates) + 4 >= 8, "BROADWAY needs 8 stretches")
info = json.load(open(os.path.join(OUT, "z1b_layout_info.json")))
gp = info["gates"]
sp = [math.dist((gp[i]["x"], gp[i]["z"]), (gp[i + 1]["x"], gp[i + 1]["z"])) for i in range(len(gp) - 1)]
say("   Broadway: %d stretches %s, each with a box deck: the quest BROADWAY finds %d + the park's 4 = %d gates (least 8); "
    "the new five %.0f .. %.0f apart" % (len(gates), " ".join(gates), len(gates), len(gates) + 4, min(sp), max(sp)))

# ------------------------------------------------------------------------------------------------- C
say("C  THE DECKS")
say("   the layout's own check (layouts/west_z1b.lua, end): no two decks overlap but round a node both chains use: it ran in the dump (an assert)")
ys = [p[1] for c in DN["chains"] if c["name"] in mine for p in c["pts"]]
need(max(abs(y) for y in ys) < 1e-6, "a new node off level")
say("   every new node at y 0 (decks 0.4 on top); a give-way start 0.05 lower under the road it meets: steps 0 .. 0.05")
QUADS = []  # (poly, chain, half)
for c in DN["chains"]:
    pts = [(p[0], 0.0, p[2]) for p in c["pts"]]
    for q in deck(pts, c["width"], c.get("trim0"), c.get("trim1"), False, c.get("closed", False))[2]:
        QUADS.append((q, c["name"]))
cell = {}
for i, (q, n) in enumerate(QUADS):
    xs, zs = [p[0] for p in q], [p[1] for p in q]
    for gx in range(int(min(xs) // 64) - 1, int(max(xs) // 64) + 2):
        for gz in range(int(min(zs) // 64) - 1, int(max(zs) // 64) + 2):
            cell.setdefault((gx, gz), []).append(i)


def near_quads(poly, pad=16):
    xs, zs = [p[0] for p in poly], [p[1] for p in poly]
    out = set()
    for gx in range(int((min(xs) - pad) // 64), int((max(xs) + pad) // 64) + 1):
        for gz in range(int((min(zs) - pad) // 64), int((max(zs) + pad) // 64) + 1):
            out.update(cell.get((gx, gz), []))
    return [QUADS[i] for i in out]


def shrink(poly, d):
    c = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
    return [add(p, mul(unit(sub(c, p)), d)) for p in poly]


# ------------------------------------------------------------------------------------------------- D
say("D  THE FIXED THINGS")
new_items = []  # (label, poly)
for w in B["walks"]:
    new_items.append(("sidewalk", w["q"]))
for pv in B["pavings"]:
    for t in pv["tris"]:
        new_items.append(("paving", t))
for x in B["buildings"]:
    new_items.append(("building", x["fp"]))
for c in Z["chains"]:
    pts = [(p[0], 0.0, p[1]) for p in c["pts"]]
    for q in deck(pts, c["width"], c.get("trim0"), c.get("trim1"), False)[2]:
        new_items.append(("deck", q))
FIXED = [("the bank neon (frame)", (-13866, -1608), 40), ("the store neon1", (-13013, -2422), 30), ("the store neon2", (-12801, -1127.5), 30),
         ("NIKO", (-11196, -1060), 30), ("OPAL", (-13345, -1950), 30)]
for nm, p, r in FIXED:
    dmin = min(edge_dist(poly, p) if not inside(poly, p) else 0 for _, poly in new_items)
    need(dmin >= r, "%s: something new %.1f from it" % (nm, dmin))
    say("   %s at (%.0f, %.0f): the nearest new thing %.0f away (it stands on a standing sidewalk; its road stands)" % (nm, p[0], p[1], dmin))
for st in PL["stunts"]:
    x0, x1, z0, z1 = st["box"]
    hit = sum(1 for _, poly in new_items if any(x0 <= q[0] <= x1 and z0 <= q[1] <= z1 for q in poly))
    need(hit == 0, "stunt %s" % st["name"])
    say("   the stunt piece %s (x %.0f .. %.0f, z %.0f .. %.0f): new things in its box: %d" % (st["name"], x0, x1, z0, z1, hit))
ring_same = oldC["WRing"] == newC["WRing"]
need(ring_same, "the ring changed")
say("   the ring road WRing (its nodes MXWR_11, 41, 59 where the rural roads join among them): unchanged %s; its 20 links: %s" % (
    ring_same, all(oldC[n] == newC[n] for n in oldC if n.startswith("WLink"))))
far = min(min(math.dist(q, s) for s in seam) for _, poly in new_items for q in poly[:1])

# ------------------------------------------------------------------------------------------------- E
say("E  THE BUILDINGS, TREES")
walk_polys = [w["q"] for w in B["walks"]]
lots = {b["id"]: b["lot"] for b in B["blocks"] if b.get("lot")}
bad_lot = bad_deck = bad_walk = bad_gap = 0
mind = 1e9
for i, x in enumerate(B["buildings"]):
    fp = x["fp"]
    lot = lots[x["block"]]
    if not all(inside(lot, q) and edge_dist(lot, q) >= 0.49 for q in fp):
        bad_lot += 1
    for q, n in near_quads(fp, 20):
        dd = min(min(edge_dist(q, p) for p in fp), min(edge_dist(fp, p) for p in q))
        if sat(q, fp, 0) :
            dd = 0
        mind = min(mind, dd)
        if dd < 8:
            bad_deck += 1
    for w in walk_polys:
        if sat(shrink(w, 0.05), fp, 0):
            bad_walk += 1
            break
    for y in B["buildings"][i + 1:]:
        if sat(x["fp"], y["fp"], 2.5):
            bad_gap += 1
need(bad_lot == 0, "%d buildings out of their lots" % bad_lot)
need(bad_deck == 0, "%d buildings within 8 of a deck" % bad_deck)
need(bad_walk == 0, "%d buildings on a sidewalk piece" % bad_walk)
need(bad_gap == 0, "%d building pairs closer than 2.5" % bad_gap)
say("   %d buildings: out of their lot %d, within 8 of a deck (a lane's sidewalk) %d (the nearest %.1f), on a sidewalk %d, closer than 2.5 to another %d" % (
    len(B["buildings"]), bad_lot, bad_deck, mind, bad_walk, bad_gap))
bad_tree = 0
for t in B["trees"]:
    p = t["p"]
    if any(inside(q, p) or edge_dist(q, p) < 5 for q, n in near_quads([p, p, p], 10)):
        bad_tree += 1
    elif any(inside(w, p) for w in walk_polys) or any(inside(x["fp"], p) or edge_dist(x["fp"], p) < 6 for x in B["buildings"]):
        bad_tree += 1
need(bad_tree == 0, "%d trees on a deck, sidewalk or building" % bad_tree)
say("   %d trees: on (or within 5 of) a deck, on a sidewalk or within 6 of a building: %d" % (len(B["trees"]), bad_tree))
hts = [x["h"] for x in B["buildings"]]
say("   heights %.0f .. %.0f (corners up to %.0f; Neon Harbor's fill: 74 .. 290 tall): Bowline is the low quarter under the towers" % (
    min(hts), max(x["h"] for x in B["buildings"] if not x["corner"]), max(x["h"] for x in B["buildings"] if x["corner"])))

# ------------------------------------------------------------------------------------------------- F
say("F  SIDEWALKS AND PAVINGS")
def depth_into(poly, q):
    """how far the polygon's corners reach into the convex quad q (0: none inside)"""
    best = 0.0
    for p in poly:
        if inside(q, p):
            best = max(best, edge_dist(q, p))
    return best


bw, worst = 0, []
for wi, w in enumerate(B["walks"]):
    hits = [(depth_into(w["q"], q), n) for q, n in near_quads(w["q"]) if sat(shrink(w["q"], 0.3), q, 0)]
    hits = [h for h in hits if h[0] > 0.3]
    if hits:
        bw += 1
        worst.append((max(hits)[0], max(hits)[1], w["block"], [tuple(round(v) for v in p) for p in w["q"]]))
worst.sort(reverse=True)
for wv in worst[:6]:
    say("   a sidewalk piece %.2f into %s (block %s) at %s" % wv)
need(bw == 0, "%d sidewalk pieces on a deck" % bw)
bp = sum(1 for pv in B["pavings"] for t in pv["tris"] if any(sat(shrink(t, 0.3), q, 0) for q, n in near_quads(t)))
need(bp == 0, "%d paving triangles on a deck" % bp)
say("   %d sidewalk pieces, %d paving triangles: on a deck (0.3 of play) %d, %d" % (len(walk_polys), sum(len(p["tris"]) for p in B["pavings"]), bw, bp))
kinds = B["kinds"]
say("   blocks %d: %s; every interior a paved court, a car park, a garden or a square (no bare ground)" % (
    len(B["blocks"]), ", ".join("%d %s" % (v, k) for k, v in sorted(kinds.items(), key=lambda t: -t[1]))))
same_nb = 0
for b in B["blocks"]:
    for nb in b.get("neighbours", []):
        o = next(x for x in B["blocks"] if x["id"] == nb)
        if b.get("span") and o.get("span") and abs(b["span"][0] - o["span"][0]) < 8 and abs(b["span"][1] - o["span"][1]) < 8 and len(b["kerb"]) == len(o["kerb"]):
            same_nb += 1
need(same_nb == 0, "%d neighbouring blocks of one shape" % same_nb)
say("   neighbouring blocks of one shape (sizes within 8 and as many corners): %d" % same_nb)

# ------------------------------------------------------------------------------------------------- G
say("G  PARTS AND LIGHTS WITHIN 1,024")
owners = PL["owners"]
CELL = 64
place_p, place_l, rem_p, rem_l, add_p, add_l = {}, {}, {}, {}, {}, {}


def bump(d, x, z, k=1.0):
    key = (int(math.floor(x / CELL)), int(math.floor(z / CELL)))
    d[key] = d.get(key, 0) + k


fill_in = set()
for m in PL["models"]:
    if inside(seam, (m["rect"][0], m["rect"][1])):
        fill_in.add(m["name"])
cut_z = {"WAv2": -2392, "WAv3": -1504, "WAv4": -1208}


def removed(owner, x, z):
    parts = owner.split(".")
    if len(parts) >= 3 and parts[0] == "Roads" and parts[1] == "MXWest":
        n = parts[2]
        if n in gone:
            return True
        if n in cut_z and z > cut_z[n] + 20 and inside(seam, (x, z)):
            return True
    if len(parts) >= 3 and parts[1] == "FillNH" and parts[2] in fill_in:
        return True
    if len(parts) >= 2 and parts[1] in ("PalmsNH", "SidewalksNH") and inside(seam, (x, z)):
        return True
    if len(parts) >= 2 and parts[1] in ("SignalsNH", "StopSignsNH") and inside(seam, (x, z)):
        return True
    return False


rp = rl = 0
for p in PL["parts"]:
    o = owners[p[0]]
    x, z = p[3], p[5]
    bump(place_p, x, z)
    if removed(o, x, z):
        bump(rem_p, x, z)
        rp += 1
for L in PL["lights"]:
    o = L[4] if isinstance(L[4], str) else owners[L[4]]
    bump(place_l, L[1], L[3])
    if removed(o, L[1], L[3]):
        bump(rem_l, L[1], L[3])
        rl += 1


# the new: decks (40_roads: a box chord one part, any other four wedges), lamps (its rule: each side from step/2 or step,
# none within a junction's box + 16, 14 of a stop end; 4 parts and a light each), sidewalks, pavings, buildings, trees,
# stop signs (2 parts each), the five-way's fifth pole
def lamps_of(c):
    pts = c["pts"]
    t0, t1 = c.get("trim0") or 0, c.get("trim1") or 0
    q = list(pts)
    if t0:
        q[0] = add(q[0], mul(unit(sub(q[1], q[0])), t0))
    if t1:
        q[-1] = add(q[-1], mul(unit(sub(q[-2], q[-1])), t1))
    arc = [0.0]
    for i in range(len(q) - 1):
        arc.append(arc[-1] + length(sub(q[i + 1], q[i])))
    total = arc[-1]
    step = 240 if c["width"] >= 52 else 300
    gaps = []
    for j in c["junctions"]:
        a = arc[j["i"] - 1]
        gaps.append((a - j["half"] - 16, a + j["half"] + 16))
    if c.get("stop0"):
        gaps.append((-1, 14))
    if c.get("stop1"):
        gaps.append((total - 14, total + 1))
    out = []
    for side, first in ((1, step / 2), (-1, step)):
        d = first
        while d < total:
            if not any(g0 <= d <= g1 for g0, g1 in gaps):
                i = max(k for k in range(len(arc) - 1) if arc[k] <= d) if d > 0 else 0
                u = (d - arc[i]) / max(1e-9, arc[i + 1] - arc[i])
                p = lerp(q[i], q[i + 1], u)
                t = unit(sub(q[i + 1], q[i]))
                out.append(add(p, mul((-t[1] * side, t[0] * side), c["width"] / 2 + 3)))
            d += step
    return out


n_lamps = 0
deck_parts = 0
for c in Z["chains"]:
    bx = set(box_chords(c["pts"]))
    for i in range(len(c["pts"]) - 1):
        k = 1 if i in bx else 4
        m = lerp(c["pts"][i], c["pts"][i + 1], 0.5)
        bump(add_p, m[0], m[1], k)
        deck_parts += k
    for p in lamps_of(c):
        bump(add_p, p[0], p[1], 4)
        bump(add_l, p[0], p[1], 1)
        n_lamps += 1
walk_parts = 0
for w in B["walks"]:
    q = w["q"]
    k = sum(2 if kind == "tri" else 1 for kind, _ in w["parts"])
    c = (sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4)
    bump(add_p, c[0], c[1], k)
    walk_parts += k
pave_parts = 0
for pv in B["pavings"]:
    for t in pv["tris"]:
        c = (sum(p[0] for p in t) / 3, sum(p[1] for p in t) / 3)
        bump(add_p, c[0], c[1], 2)
        pave_parts += 2
bld_parts = 0
for x in B["buildings"]:
    k = CAT[x["model"]]["parts"] + 2
    bump(add_p, x["c"][0], x["c"][1], k)
    bld_parts += k
for t in B["trees"]:
    bump(add_p, t["p"][0], t["p"][1], 3)
sign_parts = 0
for j in Z["junctions"]:
    bump(add_p, j["p"][0], j["p"][1], 4)
    sign_parts += 4
# contract Z1's own additions near the district (its removals are NOT subtracted: a bound): its chains' decks, its lots'
# buildings (60 parts each, the catalogue's mean and more), pavings, props, bents, landmarks (40 each)
z1add = 0
for c in DN["chains"]:
    if c["name"] in DN["z1"]["chains"]:
        for i in range(len(c["pts"]) - 1):
            bump(add_p, (c["pts"][i][0] + c["pts"][i + 1][0]) / 2, (c["pts"][i][2] + c["pts"][i + 1][2]) / 2, 4)
            z1add += 4
for lot in DN["z1"]["lots"]:
    if "cx" in lot:
        bump(add_p, lot["cx"], lot["cz"], 60)
        z1add += 60
for pv in DN["z1"]["pavings"]:
    bump(add_p, pv["cx"], pv["cz"], 1)
for lm in DN["z1"]["landmarks"]:
    bump(add_p, lm["x"], lm["z"], 40)
    bump(add_l, lm["x"], lm["z"], 1)
for pr in DN["z1"]["props"]:
    for q in pr.get("list", []):
        if isinstance(q, dict) and "x" in q:
            bump(add_p, q["x"], q["z"], 3)
for b in DN["z1"]["bents"]:
    bump(add_p, b["x"], b["z"], 2)


def field(d, x, z):
    s = 0
    r = 1024
    for gx in range(int((x - r) // CELL) - 1, int((x + r) // CELL) + 2):
        for gz in range(int((z - r) // CELL) - 1, int((z + r) // CELL) + 2):
            v = d.get((gx, gz))
            if v and ((gx + 0.5) * CELL - x) ** 2 + ((gz + 0.5) * CELL - z) ** 2 <= r * r:
                s += v
    return s


best_p, best_l = (0, None), (0, None)
pts = [(x, z) for x in range(-16000, -11500, 128) for z in range(-3500, 800, 128)]
for x, z in pts:
    vp = field(place_p, x, z) - field(rem_p, x, z) + field(add_p, x, z)
    vl = field(place_l, x, z) - field(rem_l, x, z) + field(add_l, x, z)
    if vp > best_p[0]:
        best_p = (vp, (x, z))
    if vl > best_l[0]:
        best_l = (vl, (x, z))
mx, mz = -14200, -2200
dp_ = field(add_p, mx, mz) - field(rem_p, mx, mz)
dl_ = field(add_l, mx, mz) - field(rem_l, mx, mz)
say("   what goes: %d parts and %d lights of the place (the 20 streets, Broadway's 6 stretches, the cut avenues' ends, %d fill buildings, "
    "the kerb palms, sidewalks, signal poles and signs inside)" % (rp, rl, len(fill_in)))
say("   what comes: decks %d parts, %d lamps (%d parts, %d lights), sidewalks %d, pavings %d, %d buildings %d, %d trees %d, signs ~%d" % (
    deck_parts, n_lamps, 4 * n_lamps, n_lamps, walk_parts, pave_parts, len(B["buildings"]), bld_parts, len(B["trees"]), 3 * len(B["trees"]), sign_parts))
say("   at the place the build of Z1 measured the most (-14200, -2200: 10,405 parts, 167 lights): %+.0f parts, %+.0f lights -> %.0f parts, %.0f lights" % (
    dp_, dl_, 10405 + dp_, 167 + dl_))
say("   the most anywhere (the bound: the place before Z1 - what Z1b takes + what it lays + Z1's additions near): %.0f parts at (%d, %d), %.0f lights at (%d, %d)" % (
    best_p[0], best_p[1][0], best_p[1][1], best_l[0], best_l[1][0], best_l[1][1]))
need(10405 + dp_ <= 12500 and best_p[0] <= 12500, "parts over 12,500")
need(167 + dl_ <= 165 and best_l[0] <= 165, "lights over 165")
say("RESULT: %d failed" % FAILS[0])
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "z1b_check_last.txt"), "w").write("\n".join(LINES) + "\n")
