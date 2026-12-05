r"""tools/z1c_fill.py (contract Z1c, 2026-11-23): BOWLINE's BUILDINGS at the game's scale, FEWER AND BIGGER, on its levelled
lots, and the blocks' furniture.

The rule (contract F4, the scale rule): Pack designs at x0.62 or more (their doors 6.2+), no kit Prefab (108 .. 225 parts
each: the budget), city-kit buildings (78_citykit.lua, look "harbor", on its 7.5 grid, storeys of 15, doors 7.5) where no
Pack design fits; no building of plain parts. A building stands on its terrace's ground (its level - 0.2), wholly inside
one terrace, 7 or more inside a retaining wall's lot face, clear of a bank's slope and of a thickened sidewalk, 4 or more
from any other building, and FRONTS a street only where that street is within a step of its lot along its whole front
(its door at its street's level): a building behind a wall or a bank faces its street from its terrace. Courts are rings
of buildings round a paved court; car parks 2 buildings at most, yards 4, gardens 2, the market 2 market halls; the square
and the pocket parks none.
Then: trees (gardens, pocket parks, the square, a few in each court), benches (the square, the gardens), the car parks'
and the market's bays.
Reads tools/z1c_data/z1c_blocks.json, tools/z1b_data/catalogue.json, tools/z1c_data/kit_table.json (tools/z1c_kit.luau on
kit_specs_table.json). Writes tools/z1c_data/z1c_fill.json and tools/z1c_data/kit_specs_real.json (every kit building's
own spec, for tools/z1c_kit.luau: its real parts and extent, checked by tools/z1c_check.py).
    python -I tools/z1c_fill.py
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import (add, sub, mul, dot, cross, length, unit, lerp, seg_dist, poly_area, sat, rect, inside, edge_dist, r2)  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1c_data")
B = json.load(open(os.path.join(DATA, "z1c_blocks.json")))
CAT = json.load(open(os.path.join(HERE, "z1b_data", "catalogue.json")))
KT = {(r["w"], r["d"], r["storeys"]): r for r in json.load(open(os.path.join(DATA, "kit_table.json")))}
rng = random.Random(1123 + 72)

BLOCKS = {b["id"]: b for b in B["blocks"]}
WALKS = B["walks"]
EDGES = B["edges"]
RAMP = B["ramp"]
C = B["consts"]

# the catalogue's Pack (no tower: building_05 290 tall and building_08 279 at x1 stay out of the low quarter)
PACK = {p["name"]: p for p in CAT["protos"] if p["pack"] and p["name"] not in ("building_05", "building_08")}
PACK_SCALES = (0.62, 0.66, 0.7, 0.75, 0.8)
MAX_PER = {"court": 9, "yard": 4, "carpark": 2, "garden": 2, "pocket": 0, "square": 0}
KIT_CAP = 75       # a kit building's part cap (Kit.cap is more: its sides and back go plain first, its front stays dressed)
SETBACK = 1.5      # a front this far behind its lot's edge
GAP = 4.0          # between two buildings
WALL_KEEP = C["wall_t"] + 1.0
KIT_PAD = 2.0      # round a kit building's own extent (eaves, awnings, fire escapes: another seed may turn them round)

# ------------------------------------------------------------------------------------------------- each block's constraints
def terrace_of(b, p):
    u = dot(p, b["axis"])
    for i, (a, c, L) in enumerate(b["terraces"]):
        if a <= u < c:
            return i
    return len(b["terraces"]) - 1


def fronts_of(b):
    """the stretches of the lot's edge at street level (no wall, bank or thickened sidewalk): (a, b, inward, y0, y1, piece)"""
    out = []
    treated = {}
    for e in EDGES[b["id"]]:
        treated.setdefault(e["piece"], []).append(e)
    for wi in b["pieces"]:
        wk = WALKS[wi]
        q = wk["q"]
        l0, l1, k0, k1 = q[3], q[2], q[0], q[1]
        L_ = length(sub(l1, l0))
        if L_ < 1:
            continue
        t = unit(sub(l1, l0))
        inward = unit(sub(lerp(l0, l1, 0.5), lerp(k0, k1, 0.5)))
        cuts = []
        for e in treated.get(wi, []):
            ua, ub = dot(sub(e["a"], l0), t), dot(sub(e["b"], l0), t)
            cuts.append((min(ua, ub), max(ua, ub)))
        cuts.sort()
        pos = 0.0
        tk = unit(sub(k1, k0)) if length(sub(k1, k0)) > 0.1 else t
        Lk = length(sub(k1, k0))

        def yat(p):
            s = dot(sub(p, k0), tk) / Lk if Lk > 0.1 else 0.5
            s = min(1.0, max(0.0, s))
            return wk["h0"] + (wk["h1"] - wk["h0"]) * s - 0.8
        # (the stretches at street level, and the treated ones between them: a building may stand behind a wall or a
        # bank on its terrace, set back past them)
        marks = []
        for e in treated.get(wi, []):
            ua, ub = dot(sub(e["a"], l0), t), dot(sub(e["b"], l0), t)
            m = WALL_KEEP if e["kind"] == "wall" else (e["w"] + 1.5 if e["kind"] == "bank" else 1.5)
            marks.append((min(ua, ub), max(ua, ub), m))
        marks.sort()
        for c0, c1, m in marks + [(L_, L_, None)]:
            if c0 - pos > 1:
                pa, pb = add(l0, mul(t, pos)), add(l0, mul(t, c0))
                out.append({"a": pa, "b": pb, "n": inward, "y0": yat(pa), "y1": yat(pb), "piece": wi, "len": c0 - pos, "behind": False, "set": SETBACK})
            if m is not None and c1 - c0 > 1:
                pa, pb = add(l0, mul(t, c0)), add(l0, mul(t, c1))
                out.append({"a": pa, "b": pb, "n": inward, "y0": yat(pa), "y1": yat(pb), "piece": wi, "len": c1 - c0, "behind": True, "set": m + 0.5})
            pos = max(pos, c1 if m is not None else c0)
    # consecutive stretches of one kind along one straight line merged (a long front for a big building)
    merged = []
    for f in out:
        if merged:
            g = merged[-1]
            dg, df = unit(sub(g["b"], g["a"])), unit(sub(f["b"], f["a"]))
            if g["behind"] == f["behind"] and length(sub(g["b"], f["a"])) < 0.5 and dot(dg, df) > math.cos(math.radians(4)):
                g["b"], g["y1"], g["len"] = f["b"], f["y1"], length(sub(f["b"], g["a"]))
                g["set"] = max(g["set"], f["set"])
                continue
        merged.append(dict(f))
    return merged


def keepouts(b):
    """segments a building keeps clear of, with how far"""
    ko = []
    for e in EDGES[b["id"]]:
        m = WALL_KEEP if e["kind"] == "wall" else (e["w"] + 1.5 if e["kind"] == "bank" else 1.5)
        ko.append((e["a"], e["b"], m))
    for cut in b["cuts"]:
        if cut["kind"] is None:
            continue
        m = (C["wall_t"] / 2 + 1.5) if cut["kind"] == "wall" else (cut["w"] / 2 + 1.5)
        t = b["axis"]
        n = (-t[1], t[0])
        p = mul(t, cut["u"])
        ko.append((add(p, mul(n, -3000)), add(p, mul(n, 3000)), m))
    if b["id"] == RAMP["block"]:
        s, d = RAMP["start"], RAMP["dir"]
        e = add(s, mul(d, RAMP["len"]))
        ko.append((s, e, RAMP["w"] / 2 + RAMP["side"] + 3))
    return ko


def ray_depth(poly, a, n):
    best = 1e9
    far = add(a, mul(n, 5000))
    for i in range(len(poly)):
        c, d = poly[i], poly[(i + 1) % len(poly)]
        r, s = sub(far, a), sub(d, c)
        den = cross(r, s)
        if abs(den) < 1e-12:
            continue
        t = cross(sub(c, a), s) / den
        u = cross(sub(c, a), r) / den
        if 1e-6 < t <= 1 and 0 <= u <= 1:
            best = min(best, t * 5000)
    return best


def samples_of(fp, step=2.0):
    out = []
    for i in range(4):
        a, c = fp[i], fp[(i + 1) % 4]
        L = length(sub(c, a))
        n = max(1, int(math.ceil(L / step)))
        for k in range(n):
            out.append(lerp(a, c, k / n))
    return out


PLACED = []
AVOID_PROPS = [False]  # (the optional tier: never on a tree or a bench, so a building "apply" leaves out leaves its lot as planned)


def fits(b, fp, ko):
    lot = b["lot"]
    if AVOID_PROPS[0]:
        for t in TREES + BENCHES:
            if inside(fp, t["p"]) or edge_dist(fp, t["p"]) < 6:
                return False
    pts = samples_of(fp)
    ts = set()
    for p in pts:
        if not inside(lot, p) or edge_dist(lot, p) < 1.0:
            return False
        ts.add(terrace_of(b, p))
        for a, c, m in ko:
            if seg_dist(p, a, c)[0] < m:
                return False
    if len(ts) != 1:
        return False
    for q in lot:
        if inside(fp, q):
            return False
    for a, c, m in ko:
        for q in (a, c):
            if inside(fp, q):
                return False
    for o in PLACED:
        if sat(o["box"], fp, GAP):
            return False
    return True


def foot(c, f, w, d):
    ux, uz = -f[1], f[0]
    return rect(c[0], c[1], ux, uz, w / 2, d / 2)


def candidates(b, maxw, maxd, front_len):
    """(kind, name / spec, scale, w, d, box offset) candidates, the Pack first (bigger first), then the kit's"""
    out = []
    for p in PACK.values():
        w0, d0 = p["attrs"]["Width"], p["attrs"]["Depth"]
        for s in PACK_SCALES:
            w, d = w0 * s, d0 * s
            if w <= maxw and d <= maxd:
                out.append({"kind": "Pack", "model": p["name"], "scale": s, "w": w, "d": d, "parts": p["parts"], "h": p["attrs"]["Height"] * s,
                            "score": 20000 + w * d * (1.15 if s <= 0.7 else 1.0) + rng.uniform(0, 1500)})
    for (w, d, st), r in KT.items():
        e = r["extent"]
        ew, ed = e[1] - e[0], e[3] - e[2]
        if ew + 2 * KIT_PAD <= maxw and ed + 2 * KIT_PAD <= maxd and st >= 3:
            out.append({"kind": "Kit", "spec": {"w": w, "d": d, "storeys": st}, "scale": 1, "w": ew + 2 * KIT_PAD, "d": ed + 2 * KIT_PAD,
                        "wall_w": w, "wall_d": d, "parts": KIT_CAP, "h": 15 * st + 3, "off": ((e[0] + e[1]) / 2, (e[2] + e[3]) / 2),
                        "score": 0.5 * w * d + rng.uniform(0, 600)})
    out.sort(key=lambda c: -c["score"])
    return out


# ------------------------------------------------------------------------------------------------- THE BUDGET (contract Z1c: Neon
# Harbor's busiest circle holds about 12,440 of the 12,500 parts within 1,024 with the flat Bowline standing): within 1,024
# of every point of tools/z1c_budget.py's grid, the revised district may hold no more parts than the flat one did, less
# MARGIN; the buildings get what the decks, lamps, sidewalks, walls, pavings and the ramp leave (trees and benches after
# them, each by the same test)
import z1c_budget as ZB  # noqa: E402
MARGIN = 120.0
R_ROADS = json.load(open(os.path.join(DATA, "z1c_roads.json")))
FLAT_PARTS, _ = ZB.flat_items()
NONB, _ = ZB.new_items(R_ROADS, B, {"buildings": [], "trees": [], "benches": []}, {})
BIN_FLAT, BIN_NONB = ZB.binned(FLAT_PARTS), ZB.binned(NONB)
ALLOW = {}
for gx, gz in ZB.GRID:
    ALLOW[(gx, gz)] = ZB.within(BIN_FLAT, gx, gz) - ZB.within(BIN_NONB, gx, gz) - MARGIN
USED = {g: 0.0 for g in ALLOW}
R2 = ZB.RADIUS * ZB.RADIUS


GXS = sorted(set(g[0] for g in ALLOW))
GZS = sorted(set(g[1] for g in ALLOW))


def near_grid(p):
    """the grid points within 1,024 of p"""
    out = []
    for gx in GXS:
        dx = gx - p[0]
        if dx * dx > R2:
            continue
        for gz in GZS:
            dz = gz - p[1]
            if dx * dx + dz * dz <= R2:
                out.append((gx, gz))
    return out


SLACK = [0.0]  # (the optional tier: what the place may have room for beyond the flat's own parts; apply decides)


def budget_ok(p, n):
    for g in near_grid(p):
        if USED[g] + n > ALLOW[g] + SLACK[0]:
            return False
    return True


def budget_take(p, n):
    for g in near_grid(p):
        USED[g] += n


def fronts_for(bid):
    b = BLOCKS[bid]
    kind = "market" if bid == RAMP["block"] else b["kind"]
    fronts = fronts_of(b)
    # the market's halls face its court (its edges are all walls): its walled edges stand as fronts there
    if kind == "market":
        fronts = []
        for e in EDGES[bid]:
            fronts.append({"a": e["a"], "b": e["b"], "n": e["n"], "y0": e["L"], "y1": e["L"], "piece": e["piece"], "len": length(sub(e["b"], e["a"])),
                           "behind": True, "set": WALL_KEEP + 0.5})
    # (the fronts at street level first, the longest first; then the stretches behind a wall or a bank)
    fronts.sort(key=lambda f: (f["behind"], -f["len"]))
    return kind, fronts


count_by = {bid: 0 for bid in BLOCKS}
refused = {"budget": 0}


def block_walker(bid, allowed):
    """a block's placements one at a time (a generator): along its fronts, at each place the first design that fits its lot
    and the budget; it yields after each building placed"""
    b = BLOCKS[bid]
    kind, fronts = fronts_for(bid)
    cap = 2 if kind == "market" else MAX_PER.get(kind, 0)
    if cap == 0:
        return
    ko = keepouts(b)
    for fr in fronts:
        if count_by[bid] >= cap:
            return
        a, c = fr["a"], fr["b"]
        t = unit(sub(c, a))
        L = fr["len"]
        inward = fr["n"]
        f = mul(inward, -1)
        setback = fr["set"]
        pos = 2.0
        last_model = None
        while pos < L - 24 and count_by[bid] < cap:
            mid = add(add(a, mul(t, pos + 15)), mul(inward, setback + 0.5))
            depth_room = ray_depth(b["lot"], mid, inward)
            maxd = min(110.0, depth_room * (0.45 if kind == "court" else 0.8))
            maxw = min(170.0, L - pos - 2)
            placed = False
            if maxd >= 28 and maxw >= 30:
                for cand in candidates(b, maxw, maxd, L):
                    if cand["kind"] not in allowed:
                        continue
                    if cand.get("model") and cand["model"] == last_model:
                        continue
                    if kind == "market" and cand["kind"] != "Kit":
                        continue
                    w, d = cand["w"], cand["d"]
                    ctr = add(add(a, mul(t, pos + w / 2)), mul(inward, setback + d / 2))
                    if not budget_ok(ctr, cand["parts"]):
                        refused["budget"] += 1
                        continue
                    fp = foot(ctr, f, w, d)
                    if not fits(b, fp, ko):
                        continue
                    bd = dict(cand)
                    bd.update({"id": "", "block": bid, "c": ctr, "f": f, "box": fp, "terrace": terrace_of(b, ctr),
                               "level": b["terraces"][terrace_of(b, ctr)][2], "fronts": not fr.get("behind"),
                               "street_y": (fr["y0"], fr["y1"]), "optional": SLACK[0] > 0})
                    if cand["kind"] == "Kit":
                        # (its walls' centre: the extent's box sits off the walls by the extent's own offset; x across, z
                        # toward the back = -f)
                        ox, oz = cand["off"]
                        ux, uz = -f[1], f[0]
                        bd["wc"] = sub(ctr, add(mul((ux, uz), ox), mul(f, -oz)))
                    PLACED.append(bd)
                    budget_take(ctr, cand["parts"])
                    count_by[bid] += 1
                    pos += w + rng.uniform(GAP + 1, GAP + 10)
                    last_model = cand.get("model")
                    placed = True
                    break
            if placed:
                yield True
            else:
                pos += 8.0


def place_pass(allowed):
    """round by round, every block one building (the budget shared fairly: a circle of 1,024 covers half the district)"""
    walkers = {bid: block_walker(bid, allowed) for bid in sorted(BLOCKS)}
    while walkers:
        for bid in list(walkers):
            try:
                next(walkers[bid])
            except StopIteration:
                del walkers[bid]


place_pass({"Pack"})

# ------------------------------------------------------------------------------------------------- trees, benches, bays
TREES, BENCHES, BAYS = [], [], []


def scatter(b, step, keep, kind, limit=999):
    lot = b["lot"]
    ko = keepouts(b)
    xs, zs = [p[0] for p in lot], [p[1] for p in lot]
    x = min(xs) + step / 2
    got = 0
    while x < max(xs):
        z = min(zs) + step / 2
        while z < max(zs):
            q = (x + rng.uniform(-step * 0.3, step * 0.3), z + rng.uniform(-step * 0.3, step * 0.3))
            ok = inside(lot, q) and edge_dist(lot, q) >= keep and all(seg_dist(q, a, c)[0] >= m + 3 for a, c, m in ko)
            ok = ok and not any(inside(o["box"], q) or edge_dist(o["box"], q) < 8 for o in PLACED)
            ok = ok and not any(inside(p["poly"], q) for p in B["pavings"] if p["block"] == b["id"])
            if ok and got < limit and budget_ok(q, 3):
                budget_take(q, 3)
                TREES.append({"p": q, "kind": kind, "block": b["id"], "level": b["terraces"][terrace_of(b, q)][2]})
                got += 1
            z += step
        x += step


for bid, b in BLOCKS.items():
    if b["kind"] in ("garden", "pocket"):
        scatter(b, 56, 9, "Tree1")
    elif b["kind"] == "square":
        scatter(b, 44, 10, "Tree3")
    elif b["kind"] in ("court", "yard") and bid != RAMP["block"]:
        scatter(b, 90, 14, "Tree3", limit=3)

# benches: the square's round its middle, two in each garden (facing its middle), each on its lot's ground
for bid, b in BLOCKS.items():
    if b["kind"] not in ("square", "garden"):
        continue
    c = b["c"]
    nb = 6 if b["kind"] == "square" else 2
    got = 0
    for k in range(24):
        if got >= nb:
            break
        ang = 2 * math.pi * k / 24 + 0.3
        p = add(c, (math.cos(ang) * 22, math.sin(ang) * 22))
        if not inside(b["lot"], p) or edge_dist(b["lot"], p) < 12:
            continue
        if any(inside(o["box"], p) or edge_dist(o["box"], p) < 6 for o in PLACED):
            continue
        if any(length(sub(t["p"], p)) < 6 for t in TREES):
            continue
        if not budget_ok(p, 3):
            continue
        budget_take(p, 3)
        BENCHES.append({"p": p, "face": unit(sub(c, p)), "block": bid, "level": b["terraces"][terrace_of(b, p)][2]})
        got += 1

# THE KIT's buildings now (the Pack's, the trees and the benches have their share of the budget first); a tree or a
# bench a kit building stands on goes (its parts back to the budget)
place_pass({"Kit"})
for lst in (TREES, BENCHES):
    keep = []
    for t in lst:
        if any(o["kind"] == "Kit" and (inside(o["box"], t["p"]) or edge_dist(o["box"], t["p"]) < 6) for o in PLACED):
            budget_take(t["p"], -3)
            continue
        keep.append(t)
    lst[:] = keep
# THE OPTIONAL TIER: more buildings where a circle's parts may rise up to OPTIONAL_SLACK over the flat Bowline's (the place
# decides: "apply" drops these first where its measured room is short)
OPTIONAL_SLACK = 900.0
SLACK[0] = OPTIONAL_SLACK
AVOID_PROPS[0] = True
place_pass({"Pack"})
place_pass({"Kit"})
SLACK[0] = 0.0
AVOID_PROPS[0] = False

# names and seeds in order: block, then along
PLACED.sort(key=lambda bd: (bd["block"], bd["c"][0], bd["c"][1]))
seen = {}
for bd in PLACED:
    seen[bd["block"]] = seen.get(bd["block"], 0) + 1
    bd["id"] = "Z1c_%s_%02d" % (bd["block"], seen[bd["block"]])
    if bd["kind"] == "Kit":
        bd["seed"] = 72000 + 17 * len(seen) * 100 + seen[bd["block"]]

# ------------------------------------------------------------------------------------------------- the real kit specs
KITS = []
for bd in PLACED:
    if bd["kind"] == "Kit":
        sp = bd["spec"]
        KITS.append({"name": bd["id"], "look": "harbor", "w": sp["w"], "d": sp["d"], "storeys": sp["storeys"], "seed": bd["seed"], "scale": 1, "maxParts": KIT_CAP})
import subprocess  # noqa: E402
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
BYID = {bd["id"]: bd for bd in PLACED}


def kit_fits(bd, r):
    """its real extent round its walls' centre inside the slot it was given"""
    e = r["extent"]
    f = bd["f"]
    ux, uz = -f[1], f[0]
    wc = bd["wc"]
    for lx in (e[0], e[1]):
        for lz in (e[2], e[3]):
            p = add(wc, add(mul((ux, uz), lx), mul(f, -lz)))
            if not inside(bd["box"], p) and edge_dist(bd["box"], p) > 0.05:
                return False
    return True


bad = []
for rnd in range(8):
    with open(os.path.join(DATA, "kit_specs_real.json"), "w") as fh:
        json.dump(KITS, fh)
    subprocess.run([LUNE, "run", os.path.join(HERE, "z1c_kit.luau"), os.path.join(DATA, "kit_specs_real.json"), os.path.join(DATA, "kit_real.json")],
                   check=True, capture_output=True)
    real = {r["name"]: r for r in json.load(open(os.path.join(DATA, "kit_real.json")))}
    bad = [k for k in KITS if not kit_fits(BYID[k["name"]], real[k["name"]])]
    if not bad:
        break
    for k in bad:
        k["seed"] += 101
        BYID[k["name"]]["seed"] = k["seed"]
print("kit plans: %d buildings, %d rounds of seeds, %d still over their slot (left out)" % (len(KITS), rnd + 1, len(bad)))
for k in bad:
    PLACED.remove(BYID[k["name"]])
    KITS.remove(k)
with open(os.path.join(DATA, "kit_specs_real.json"), "w") as fh:
    json.dump(KITS, fh)
subprocess.run([LUNE, "run", os.path.join(HERE, "z1c_kit.luau"), os.path.join(DATA, "kit_specs_real.json"), os.path.join(DATA, "kit_real.json")],
               check=True, capture_output=True)
real = {r["name"]: r for r in json.load(open(os.path.join(DATA, "kit_real.json")))}
for bd in PLACED:
    if bd["kind"] == "Kit":
        bd["parts"] = real[bd["id"]]["parts"]
        bd["maxParts"] = KIT_CAP


# bays: rows across each car park paving's longest side (10 wide, 22 deep, 7 between rows), clear of the buildings
for pv in B["pavings"]:
    if pv["kind"] not in ("carpark", "market"):
        continue
    poly = pv["poly"]
    sgn = 1 if poly_area(poly) > 0 else -1
    k = max(range(len(poly)), key=lambda i: length(sub(poly[(i + 1) % len(poly)], poly[i])))
    a, b2 = poly[k], poly[(k + 1) % len(poly)]
    t = unit(sub(b2, a))
    nrm = (-t[1] * sgn, t[0] * sgn)
    if not inside(poly, add(lerp(a, b2, 0.5), mul(nrm, 5))):
        nrm = mul(nrm, -1)
    for row in range(8):
        off = 18 + row * 51
        for col in range(80):
            p0 = add(add(a, mul(t, 14 + col * 10)), mul(nrm, off))
            p1 = add(p0, mul(nrm, 22))
            if not (inside(poly, p0) and inside(poly, p1) and edge_dist(poly, p0) > 5 and edge_dist(poly, p1) > 5):
                continue
            if any(inside(o["box"], p0) or inside(o["box"], p1) or edge_dist(o["box"], p0) < 3 or edge_dist(o["box"], p1) < 3 for o in PLACED):
                continue
            if pv["block"] == RAMP["block"]:
                s, d = RAMP["start"], RAMP["dir"]
                e = add(s, mul(d, RAMP["len"] + 4))
                if min(seg_dist(p0, s, e)[0], seg_dist(p1, s, e)[0]) < RAMP["w"] / 2 + RAMP["side"] + 3:
                    continue
            BAYS.append({"block": pv["block"], "a": p0, "b": p1, "top": pv["top"]})

# ------------------------------------------------------------------------------------------------- the summary
parts = sum(bd["parts"] for bd in PLACED)
kinds = {}
for bd in PLACED:
    k = bd["kind"] + (" " + bd["model"] if bd["kind"] == "Pack" else "")
    kinds[k] = kinds.get(k, 0) + 1
tight = min((ALLOW[g] - USED[g], g) for g in ALLOW)
res = {"buildings": PLACED, "trees": TREES, "benches": BENCHES, "bays": BAYS, "count_by": count_by, "margin": MARGIN,
       "tightest": [tight[0], tight[1][0], tight[1][1]], "refused_budget": refused["budget"]}
with open(os.path.join(DATA, "z1c_fill.json"), "w") as fh:
    json.dump(res, fh)
print("buildings %d (Pack %d, Kit %d), parts %d (Pack %d, Kit %d at the table's seed), fronting a street %d, behind a wall or bank %d" % (
    len(PLACED), sum(1 for b in PLACED if b["kind"] == "Pack"), sum(1 for b in PLACED if b["kind"] == "Kit"), parts,
    sum(b["parts"] for b in PLACED if b["kind"] == "Pack"), sum(b["parts"] for b in PLACED if b["kind"] == "Kit"),
    sum(1 for b in PLACED if b["fronts"]), sum(1 for b in PLACED if not b["fronts"])))
print("by kind:", dict(sorted(kinds.items())))
print("optional (the place decides): %d buildings, %d parts" % (sum(1 for b in PLACED if b.get("optional")), sum(b["parts"] for b in PLACED if b.get("optional"))))
print("per block:", count_by)
print("trees %d, benches %d, bays %d" % (len(TREES), len(BENCHES), len(BAYS)))
print("the budget: the tightest circle has %.0f parts to spare (margin %d kept) at (%d, %d); %d placements refused for the budget" % (tight[0], MARGIN, tight[1][0], tight[1][1], refused["budget"]))
print("scales: Pack %s" % sorted(set(b["scale"] for b in PLACED if b["kind"] == "Pack")))
