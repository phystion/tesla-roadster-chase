r"""tools/z1c_budget.py (contract Z1c, 2026-11-23): the PARTS AND LIGHTS model of Bowline flat (as built this morning) and
Bowline revised, part by part where each stands, and what the revision changes within 1,024 studs of every point of a
128-stud grid over the district and 1,024 round it (the budget's own measure: 12,500 parts and 165 lights within 1,024).
  * decks as city2/40_roads.lua lays them: a box chord 1 part, any other 2 triangles (4 wedges), a widening 2 x 2 more;
    its street lamps by its own rule (every lampStep on alternating sides, none in a junction's box + 16, by a stop line,
    in a lamp gap): 3 parts and 1 light each;
  * sidewalks, pavings, walls, abutments, parapets, the ramp: the pieces the builder lays (their part counts by shape);
  * buildings: the catalogue's own part counts (Pack), the kit's Kit.plan (tools/z1c_kit.luau) for the kit's;
  * trees 3 parts, benches 3, stop signs 2 (the district's own junctions' stop approaches: about the flat's).
The flat side is the flat design's own data (tools/z1b_data/z1b_district.json, z1b_blocks.json); its lights are its 64
street lamps (its buildings had theirs taken out). Used by tools/z1c_fill.py (fitting) and tools/z1c_check.py (the report).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import add, sub, mul, dot, length, unit, lerp, box_chords, arcs  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1c_data")
CELL = 64.0
RADIUS = 1024.0


def chord_parts(pts2, widths):
    boxes = set(box_chords(pts2))
    out = []
    for i in range(len(pts2) - 1):
        if length(sub(pts2[i + 1], pts2[i])) < 0.05:
            continue
        n = 1 if i in boxes else 4
        if widths and abs(widths[i] - widths[i + 1]) > 0.01:
            n += 8
        out.append((lerp(pts2[i], pts2[i + 1], 0.5), n))
    return out


def lamps(ch):
    """40_roads' street lamps along a chain: their places (3 parts, 1 light each)"""
    P = [(p[0], p[-1]) for p in ch["pts"]] if len(ch["pts"][0]) == 3 else [tuple(p) for p in ch["pts"]]
    pts = [list(p) for p in P]
    n = len(pts)
    if ch.get("trim0"):
        d = unit(sub(pts[1], pts[0]))
        pts[0] = list(add(pts[0], mul(d, ch["trim0"])))
    if ch.get("trim1"):
        d = unit(sub(pts[n - 2], pts[n - 1]))
        pts[n - 1] = list(add(pts[n - 1], mul(d, ch["trim1"])))
    S = arcs([tuple(p) for p in pts])
    total = S[-1]
    gaps = {1: [list(g) for g in ch.get("lampGaps", [])], -1: [list(g) for g in ch.get("lampGaps", [])]}
    for j in ch.get("junctions", []):
        i = j["i"] - 1
        if 0 <= i < n:
            at = S[i]
            for s in (1, -1):
                gaps[s].append([at - j["half"] - 16, at + j["half"] + 16])
    if ch.get("stop0"):
        for s in (1, -1):
            gaps[s].append([-1, 14])
    if ch.get("stop1"):
        for s in (1, -1):
            gaps[s].append([total - 14, total + 1])
    step = ch.get("lampStep") or (240 if ch["width"] >= 52 else 300)
    nxt = {1: step / 2, -1: step}
    out = []
    for i in range(n - 1):
        A0, A1 = S[i], S[i + 1]
        for side in (1, -1):
            while nxt[side] < A1:
                dd = nxt[side]
                if dd >= A0 and not any(g[0] <= dd <= g[1] for g in gaps[side]):
                    u = (dd - A0) / (A1 - A0) if A1 > A0 else 0
                    c = lerp(pts[i], pts[i + 1], u)
                    t = unit(sub(pts[i + 1], pts[i]))
                    r = (-t[1], t[0])
                    out.append(add(c, mul(r, side * (ch["width"] / 2 + 3))))
                nxt[side] += step
    return out


def walk_parts(w):
    """a sidewalk piece's parts as the builder lays it (walkPiece3): a box + up to two right wedges where its lot side runs
    parallel to its kerb, else two triangles (4 wedges)"""
    q = w["q"]
    k0, k1, l1, l0 = q
    Lk = length(sub(k1, k0))
    if Lk < 0.1:
        return 2
    t = unit(sub(k1, k0))
    nrm = (-t[1], t[0])
    if dot(sub(l0, k0), nrm) < 0:
        nrm = (t[1], -t[0])
    w0, w1 = dot(sub(l0, k0), nrm), dot(sub(l1, k0), nrm)
    if abs(w0 - w1) > 0.05 or w0 < 0.5:
        return 4
    u0, u1 = dot(sub(l0, k0), t), dot(sub(l1, k0), t)
    # (a climbing piece whose inner side's ends are 0.5+ along from its kerb's: two triangles, as walkPiece3 lays it)
    if abs(w["h1"] - w["h0"]) >= 0.01 and (abs(u0) > 0.5 or abs(u1 - Lk) > 0.5):
        return 4
    n = 1
    if abs(u0) > 0.05:
        n += 1
    if abs(u1 - Lk) > 0.05:
        n += 1
    return n


def flat_items():
    Z = json.load(open(os.path.join(HERE, "z1b_data", "z1b_district.json")))
    O = json.load(open(os.path.join(HERE, "z1b_data", "z1b_blocks.json")))
    built = json.load(open(os.path.join(DATA, "west_built_dump.json")))
    BY = {c["name"]: c for c in built["chains"]}
    parts, lights = [], []
    for c in Z["chains"]:
        b = BY[c["name"]]
        pts2 = [(p[0], p[2]) for p in b["pts"]]
        for p, n in chord_parts(pts2, b.get("widths")):
            parts.append((p, n, "deck"))
        for p in lamps({"pts": b["pts"], "width": b["width"], "trim0": b.get("trim0"), "trim1": b.get("trim1"), "junctions": b.get("junctions", []),
                        "stop0": b.get("stop0"), "stop1": b.get("stop1"), "lampStep": b.get("lampStep"), "lampGaps": b.get("lampGaps", [])}):
            parts.append((p, 3, "lamp"))
            lights.append(p)
    for w in O["walks"]:
        n = sum(1 if kind in ("box", "rtri") else 2 for kind, _ in w["parts"])
        q = w["q"]
        parts.append((lerp(q[0], q[2], 0.5), n, "walk"))
    for pv in O["pavings"]:
        for t in pv["tris"]:
            parts.append((((t[0][0] + t[1][0] + t[2][0]) / 3, (t[0][1] + t[1][1] + t[2][1]) / 3), 2, "paving"))
    for bd in O["buildings"]:
        parts.append((tuple(bd["c"]), bd["parts"], "building"))
    for t in O["trees"]:
        parts.append((tuple(t["p"]), 3, "tree"))
    return parts, lights


def new_items(R, B, F, kreal):
    parts, lights = [], []
    for c in R["chains"]:
        pts2 = [(p[0], p[2]) for p in c["pts"]]
        for p, n in chord_parts(pts2, c.get("widths")):
            parts.append((p, n, "deck"))
        for p in lamps(c):
            parts.append((p, 3, "lamp"))
            lights.append(p)
    for w in B["walks"]:
        q = w["q"]
        parts.append((lerp(q[0], q[2], 0.5), walk_parts(w) if not w.get("bridge") else 1, "walk"))
    for w in B["walls"]:
        n = 1 if abs(w["top0"] - w["top1"]) < 0.05 else 2
        parts.append((lerp(w["a"], w["b"], 0.5), n, "wall"))
    for a in B["abutments"]:
        parts.append((lerp(a["a"], a["b"], 0.5), 1, "wall"))
    for pp in B["parapets"]:
        parts.append((lerp(pp["a"], pp["b"], 0.5), 1, "wall"))
    rp = B["ramp"]
    parts.append((add(rp["start"], mul(rp["dir"], rp["len"] / 2)), 3 * (len(rp["profile"]) - 1), "ramp"))
    for pv in B["pavings"]:
        for t in pv["tris"]:
            parts.append((((t[0][0] + t[1][0] + t[2][0]) / 3, (t[0][1] + t[1][1] + t[2][1]) / 3), 2, "paving"))
    for bd in F["buildings"]:
        n = bd["parts"]
        if bd["kind"] == "Kit" and bd["id"] in kreal:
            n = kreal[bd["id"]]["parts"]
        parts.append((tuple(bd["c"]), n, "building"))
    for t in F["trees"]:
        parts.append((tuple(t["p"]), 3, "tree"))
    for bn in F["benches"]:
        parts.append((tuple(bn["p"]), 3, "bench"))
    return parts, lights


def binned(items):
    bins = {}
    for p, n, _ in items:
        k = (int(math.floor(p[0] / CELL)), int(math.floor(p[1] / CELL)))
        bins[k] = bins.get(k, 0) + n
    return bins


def within(bins, x, z):
    tot = 0
    for (gx, gz), n in bins.items():
        cx, cz = (gx + 0.5) * CELL, (gz + 0.5) * CELL
        if (cx - x) ** 2 + (cz - z) ** 2 <= RADIUS * RADIUS:
            tot += n
    return tot


GRID = [(x, z) for x in range(-16000, -11700, 128) for z in range(-3400, 700, 128)]


def delta_map(old_parts, new_parts):
    bo, bn = binned(old_parts), binned(new_parts)
    out = []
    for x, z in GRID:
        out.append((x, z, within(bo, x, z), within(bn, x, z)))
    return out


if __name__ == "__main__":
    R = json.load(open(os.path.join(DATA, "z1c_roads.json")))
    B = json.load(open(os.path.join(DATA, "z1c_blocks.json")))
    F = json.load(open(os.path.join(DATA, "z1c_fill.json")))
    kr = os.path.join(DATA, "kit_real.json")
    KREAL = {r["name"]: r for r in json.load(open(kr))} if os.path.exists(kr) else {}
    op, ol = flat_items()
    np_, nl = new_items(R, B, F, KREAL)

    def tot(items):
        d = {}
        for _, n, k in items:
            d[k] = d.get(k, 0) + n
        return d
    to, tn = tot(op), tot(np_)
    print("flat: %d parts %s, %d lights" % (sum(to.values()), to, len(ol)))
    print("revised: %d parts %s, %d lights" % (sum(tn.values()), tn, len(nl)))
    dm = delta_map(op, np_)
    worst = max(dm, key=lambda r: r[3] - r[2])
    print("the most the revision adds within 1,024 of any grid point: %+d at (%d, %d) (flat %d -> %d)" % (worst[3] - worst[2], worst[0], worst[1], worst[2], worst[3]))
    best = min(dm, key=lambda r: r[3] - r[2])
    print("the most it takes away: %+d at (%d, %d)" % (best[3] - best[2], best[0], best[1]))
    lo = [(p, 1, "l") for p in ol]
    ln = [(p, 1, "l") for p in nl]
    dl = delta_map(lo, ln)
    wl = max(dl, key=lambda r: r[3] - r[2])
    print("lights: the most added within 1,024: %+d at (%d, %d)" % (wl[3] - wl[2], wl[0], wl[1]))
    # the firm tier alone (the optional buildings left out: what "apply" lays wherever the place is short of room)
    F2 = dict(F)
    F2["buildings"] = [b for b in F["buildings"] if not b.get("optional")]
    nf, _ = new_items(R, B, F2, KREAL)
    tf = tot(nf)
    dmf = delta_map(op, nf)
    wf = max(dmf, key=lambda r: r[3] - r[2])
    print("firm tier (%d buildings, the optional %d left out): %d parts; the most it adds within 1,024: %+d at (%d, %d) (flat %d -> %d)" % (
        len(F2["buildings"]), len(F["buildings"]) - len(F2["buildings"]), sum(tf.values()), wf[3] - wf[2], wf[0], wf[1], wf[2], wf[3]))
    if len(sys.argv) > 1 and sys.argv[1] == "map":
        with open(os.path.join(DATA, "z1c_budget_map.json"), "w") as fh:
            json.dump({"all": dm, "firm": dmf, "lights": dl}, fh)
