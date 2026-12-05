r"""tools/z1c_check.py (contract Z1c, 2026-11-23): the design's own checks, offline, on what the layout holds.
Reads the layout as Lune loaded it (tools/z1c_data/west_z1c_dump.json: tools/z1_layout_dump.luau) and as built this morning
(west_built_dump.json), the layout's own ground at every column (tools/z1c_data/ground_dump.txt: tools/z1c_ground_dump.luau),
and the design data (z1c_roads.json, z1c_blocks.json, z1c_fill.json, kit_real.json). Writes tools/z1c_check_last.txt.
  1. STREETS (the layout's chains): grades by width (boulevard 6 %, streets 8 %, lanes 10 %), the grade's change at every
     joint (2.75 % at most: the vertical curves), every junction a level plateau, every seam leg level for 60, Broadway's
     points as built (its line and level: the quest BROADWAY's gates), the bridge's clearance.
  2. THE GROUND: the layout's (Lua) against tools/z1c_ground.py's (Python) at every column; no voxel column at or over a new
     deck's top (a 4x4 cell over any deck: its height under the top - 0.3), none over a sidewalk's top.
  3. LOTS AGAINST THEIR STREETS: along every lot edge every 3 studs, a lot more than 1 off its street has a treatment there
     (a paved bank: the lot 1 .. 3.5 higher; the sidewalk thickened: the lot 1 .. 3 lower; else a wall).
  4. WALLS: each piece's top over its higher side, its foot under its lower side (the two grounds a little off its faces).
  5. BUILDINGS: in their lot, on one terrace, on level ground (their base = the ground under every corner), clear of each
     other, the scale rule (Pack x0.62+, door 6.2+; the kit's x1, door 7.5); TREES and BENCHES on their ground.
  6. THE BUDGET (tools/z1c_budget.py's model) and the lights; counts by kind and scale for the report.
    python -I tools/z1c_check.py
"""
import json
import math
import os
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1c_lib import add, sub, mul, dot, cross, length, unit, lerp, seg_dist, inside, edge_dist, sat, deck, poly_area  # noqa: E402
from z1c_ground import Ground, walk_top  # noqa: E402
import z1c_budget as BU  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z1c_data")
R = json.load(open(os.path.join(DATA, "z1c_roads.json")))
B = json.load(open(os.path.join(DATA, "z1c_blocks.json")))
F = json.load(open(os.path.join(DATA, "z1c_fill.json")))
KREAL = {r["name"]: r for r in json.load(open(os.path.join(DATA, "kit_real.json")))}
DUMP = json.load(open(os.path.join(DATA, "west_z1c_dump.json")))
BUILT = json.load(open(os.path.join(DATA, "west_built_dump.json")))
OUT = []
PROBLEMS = []


def say(s):
    OUT.append(s)
    print(s)


def problem(s):
    PROBLEMS.append(s)
    if len(PROBLEMS) <= 60:
        say("PROBLEM " + s)


G = Ground(R, B)
ZCH = {c["name"]: c for c in R["chains"]}
DCH = {c["name"]: c for c in DUMP["chains"]}
GRADE = {52: 0.06, 36: 0.08, 24: 0.10}

# ------------------------------------------------------------------------------------------------- 1. streets
say("== 1. STREETS (the layout's chains as Lune loaded them)")
steep = {}
joint_max, joint_at = 0.0, ""
plateau_bad = 0
seam_bad = 0
for name, c in ZCH.items():
    d = DCH.get(name)
    if d is None:
        problem("chain %s is not in the layout" % name)
        continue
    P = [(p[0], p[1], p[2]) for p in d["pts"]]
    if len(P) != len(c["pts"]) or any(abs(P[i][k] - c["pts"][i][k]) > 0.011 for i in range(len(P)) for k in range(3)):
        problem("chain %s: the layout's points differ from the design's" % name)
    gs = []
    for i in range(len(P) - 1):
        L = math.hypot(P[i + 1][0] - P[i][0], P[i + 1][2] - P[i][2])
        g = (P[i + 1][1] - P[i][1]) / L if L > 1e-6 else 0
        gs.append((g, L))
        if abs(g) > GRADE[c["width"]] + 1e-4:
            problem("%s: chord %d at %.2f %% (the rule %.0f %%)" % (name, i, 100 * abs(g), 100 * GRADE[c["width"]]))
        steep[name] = max(steep.get(name, 0), abs(g))
    for i in range(1, len(gs)):
        dg = abs(gs[i][0] - gs[i - 1][0])
        if dg > joint_max:
            joint_max, joint_at = dg, "%s at %s" % (name, d["nodes"][i])
        # (the rule: 3 % in 12 studs; the design keeps 2.75 a joint on chords of 11; the layout's 2-decimal heights may add 0.1)
        if dg > 0.03 + 1e-4:
            problem("%s: the grade changes %.2f %% at %s" % (name, 100 * dg, d["nodes"][i]))
    # junction plateaus: level within `half` of each junction mark
    S = [0.0]
    for g, L in gs:
        S.append(S[-1] + L)
    for j in c["junctions"]:
        i0, half = j["i"] - 1, j["half"]  # (the marks are 40_roads' own: 1-based)
        if j.get("node") and d["nodes"][i0] != j["node"]:
            problem("%s: its junction mark %d is not at %s" % (name, j["i"], j["node"]))
        y0 = P[i0][1]
        for k in range(len(P)):
            if abs(S[k] - S[i0]) <= half - 1e-6 and abs(P[k][1] - y0) > 0.011:
                plateau_bad += 1
                problem("%s: not level within %.1f of its junction at %s (%s at %.2f, the junction %.2f)" % (name, half, d["nodes"][i0], d["nodes"][k], P[k][1], y0))
                break
    # seam legs: a chain ending at a standing node is level at 0 for 60 from it
    for end in (0, len(P) - 1):
        if not d["nodes"][end].startswith("MXWT_"):
            for k in range(len(P)):
                if abs(S[k] - S[end]) <= 60 and abs(P[k][1]) > 0.011:
                    seam_bad += 1
                    problem("%s: its seam leg at %s not level at 0 within 60 (%s at %.2f)" % (name, d["nodes"][end], d["nodes"][k], P[k][1]))
                    break
say("chains %d; the steepest: %s; the grade's change at a joint at most %.2f %% (%s); junction plateaus not level: %d; seam legs not level: %d" % (
    len(ZCH), ", ".join("%s %.2f %%" % (n, 100 * g) for n, g in sorted(steep.items(), key=lambda t: -t[1])[:4]), 100 * joint_max, joint_at, plateau_bad, seam_bad))
# Broadway as built
bdiff = 0
for name in ("WDiagT1", "WDiagT2", "WDiagT3", "WDiagT4", "WDiagT5"):
    a = next(c for c in BUILT["chains"] if c["name"] == name)
    b = DCH[name]
    if a["nodes"] != b["nodes"] or any(abs(a["pts"][i][k] - b["pts"][i][k]) > 1e-6 for i in range(len(a["pts"])) for k in range(3)):
        bdiff += 1
        problem("Broadway's %s differs from the built layout's" % name)
say("Broadway (WDiagT1..5): points and nodes as built: %s (its line and level: the gates of BROADWAY stand where they stand)" % ("yes" if bdiff == 0 else "NO"))
# the bridge
br = R["bridge"]
tc = DCH["TC1e"]
wd = DCH["WDiagT3"]
cr = None
for i in range(len(tc["pts"]) - 1):
    a, b = tc["pts"][i], tc["pts"][i + 1]
    for k in range(len(wd["pts"]) - 1):
        c_, d_ = wd["pts"][k], wd["pts"][k + 1]
        r_, s_ = (b[0] - a[0], b[2] - a[2]), (d_[0] - c_[0], d_[2] - c_[2])
        den = cross(r_, s_)
        if abs(den) < 1e-12:
            continue
        t = cross((c_[0] - a[0], c_[2] - a[2]), s_) / den
        u = cross((c_[0] - a[0], c_[2] - a[2]), r_) / den
        if 0 <= t <= 1 and 0 <= u <= 1:
            cr = (a[1] + (b[1] - a[1]) * t, c_[1] + (d_[1] - c_[1]) * u)
clear = (cr[0] + 0.4 - 2.0) - (cr[1] + 0.4) if cr else -1
if clear < 18:
    problem("the bridge's clearance %.2f" % clear)
say("THE CHANDLER BRIDGE: TC1e at %.2f over WDiagT3 at %.2f: %.2f clear under its deck (2 thick) over Broadway's deck, %.2f over its walks" % (cr[0], cr[1], clear, clear - 0.4))

# ------------------------------------------------------------------------------------------------- 2. the ground
say("== 2. THE GROUND")
# (the Python mirror on the data as the layout writes it: coordinates and heights to 0.01, normals to 0.001, the
# blocks' axes to 1e-9; so both rules read the same numbers)
def _r(v, n=2):
    return round(v, n) if isinstance(v, float) and abs(v) < 1e8 else v


def _rp(p, n=2):
    return [_r(p[0], n), _r(p[1], n)] + ([_r(p[2], n)] if len(p) > 2 else [])


R_r = json.loads(json.dumps(R))
for c in R_r["chains"]:
    c["pts"] = [_rp(p) for p in c["pts"]]
    for k in ("trim0", "trim1"):
        if c.get(k) is not None:
            c[k] = _r(c[k])
    if c.get("widths"):
        c["widths"] = [_r(v) for v in c["widths"]]
B_r = json.loads(json.dumps(B))
for b in B_r["blocks"]:
    b["lot"] = [_rp(p) for p in b["lot"]]
    b["axis"] = [_r(b["axis"][0], 9), _r(b["axis"][1], 9)]
    b["terraces"] = [[_r(a), _r(c_), _r(L)] for a, c_, L in b["terraces"]]
    for cut in b["cuts"]:
        for k in ("u", "lo", "hi", "w"):
            cut[k] = _r(cut[k])
for w in B_r["walks"]:
    w["q"] = [_rp(p) for p in w["q"]]
    w["h0"], w["h1"] = _r(w["h0"]), _r(w["h1"])
for lst in B_r["edges"].values():
    for e in lst:
        e["a"], e["b"] = _rp(e["a"]), _rp(e["b"])
        e["y0"], e["y1"], e["w"] = _r(e["y0"]), _r(e["y1"]), _r(e["w"])
for a in B_r["abutments"]:
    a["a"], a["b"], a["n"] = _rp(a["a"]), _rp(a["b"]), _rp(a["n"], 3)
    a["thick"], a["bottom"] = _r(a["thick"]), _r(a["bottom"])
rr = B_r["ramp"]
rr["start"], rr["dir"] = _rp(rr["start"]), _rp(rr["dir"], 3)
rr["w"], rr["side"], rr["len"] = _r(rr["w"]), _r(rr["side"]), _r(rr["len"])
rr["profile"] = [[_r(u), _r(y)] for u, y in rr["profile"]]
for k, v in B_r["corner"].items():
    B_r["corner"][k] = [v[0], _rp(v[1]), _rp(v[2])]
G_r = Ground(R_r, B_r)
cols = []
with open(os.path.join(DATA, "ground_dump.txt")) as fh:
    head = fh.readline()
    for line in fh:
        x, z, h, m, own = line.split()
        cols.append((float(x), float(z), float(h), m, int(own)))
both, off, worst, worst_at, py_only, lua_only = 0, 0, 0.0, None, 0, 0
for x, z, h, m, own in cols:
    g = G_r.at(x, z)
    if own and g is not None:
        both += 1
        dd = abs(g[0] - h)
        if dd > worst:
            worst, worst_at = dd, (x, z, h, g[0])
        if dd > 0.05:
            off += 1
            if off <= 5:
                problem("the ground at (%.0f, %.0f): Lua %.3f, Python %.3f" % (x, z, h, g[0]))
    elif own and g is None:
        lua_only += 1
    elif not own and g is not None:
        py_only += 1
say("columns inside the seams: %d; both rules answer at %d: %d differ by more than 0.05 (the most %.3f%s); only the Lua answers %d, only the Python %d"
    " (the Lua's W.roadGap guard: a standing street's own deck there)" % (len(cols), both, off, worst, (" at (%.0f, %.0f)" % worst_at[:2]) if worst_at else "", lua_only, py_only))
# no voxel cell at or over a deck's top; none over a sidewalk's top
DECKQ = []
for ch in R["chains"]:
    p3 = [(p[0], p[1], p[2]) for p in ch["pts"]]
    _, secs, _ = deck(p3, 1.0, ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))
    ws = ch.get("widths") or [ch["width"]] * len(p3)
    for i in range(len(secs) - 1):
        hw = max(ws[i], ws[i + 1]) / 2
        a, b = secs[i], secs[i + 1]

        def sp(s, o):
            return (s[0][0] + s[1][0] * o * s[2], s[0][1] + s[1][1] * o * s[2])
        DECKQ.append({"q": [sp(a, -hw), sp(a, hw), sp(b, hw), sp(b, -hw)], "c0": a[0], "c1": b[0], "y0": ch["pts"][i][1], "y1": ch["pts"][i + 1][1], "chain": ch["name"]})
WALKQ = [w for w in B["walks"] if not w.get("bridge")]
grid = defaultdict(list)


def gadd(item, pts):
    xs, zs = [p[0] for p in pts], [p[1] for p in pts]
    for gx in range(int(math.floor(min(xs) / 64)), int(math.floor(max(xs) / 64)) + 1):
        for gz in range(int(math.floor(min(zs) / 64)), int(math.floor(max(zs) / 64)) + 1):
            grid[(gx, gz)].append(item)


for dq in DECKQ:
    gadd(("d", dq), dq["q"])
for w in WALKQ:
    gadd(("w", w), w["q"])
into_deck, over_walk, judged = 0, 0, 0
least_gap = 99.0
for x, z, h, m, own in cols:
    cell = [(x - 2, z - 2), (x + 2, z - 2), (x + 2, z + 2), (x - 2, z + 2)]
    for kind, it in grid.get((int(math.floor(x / 64)), int(math.floor(z / 64))), []):
        if not sat(cell, it["q"], 0):
            continue
        if kind == "d":
            a, b = it["c0"], it["c1"]
            dd = sub(b, a)
            s = max(0.0, min(1.0, dot(sub((x, z), a), dd) / dot(dd, dd))) if dot(dd, dd) > 1e-9 else 0
            top = it["y0"] + (it["y1"] - it["y0"]) * s + 0.4
            # (a deck far over this ground: the bridge over Broadway's own)
            if top - h > 8:
                continue
            judged += 1
            least_gap = min(least_gap, top - h)
            if h > top - 0.3:
                into_deck += 1
                if into_deck <= 5:
                    problem("a voxel cell at (%.0f, %.0f) reaches %.2f, %s's top there %.2f" % (x, z, h, it["chain"], top))
        else:
            q = it["q"]
            # (the sidewalk's surface as walkPiece3 lays it, the lowest of it over this cell: a 5 x 5 grid of the cell)
            tops = [walk_top(q, it["h0"], it["h1"], (x + 1.0 * a_, z + 1.0 * b_)) for a_ in (-2, -1, 0, 1, 2) for b_ in (-2, -1, 0, 1, 2)
                    if inside(q, (x + 1.0 * a_, z + 1.0 * b_))]
            if not tops:
                continue
            top = min(tops)
            if top - h > 8:
                continue
            if h > top - 0.05:
                over_walk += 1
                if over_walk <= 5:
                    problem("a voxel cell at (%.0f, %.0f) reaches %.2f over a sidewalk's top %.2f (%s)" % (x, z, h, top, it["block"]))
say("voxel cells over a new deck's plan: %d judged, %d at or within 0.3 of its top (the least gap %.2f); cells over a sidewalk's top: %d" % (judged, into_deck, least_gap, over_walk))

# sidewalk continuity: where two pieces of a ring share a corner, both their surfaces there (as walkPiece3 lays them)
pairs, steps, worst_step = 0, 0, 0.0
bridge_corners = [0]
for bid, b in {bb["id"]: bb for bb in B["blocks"]}.items():
    ps = [B["walks"][i] for i in b["pieces"]]
    for i in range(len(ps)):
        wa, wb = ps[i], ps[(i + 1) % len(ps)]
        for pa in wa["q"]:
            for pb in wb["q"]:
                if length(sub(pa, pb)) < 0.05:
                    pairs += 1
                    ha = walk_top(wa["q"], wa["h0"], wa["h1"], pa)
                    hb = walk_top(wb["q"], wb["h0"], wb["h1"], pb)
                    if abs(ha - hb) >= 18:
                        bridge_corners[0] += 1  # (a corner block at the bridge: Broadway's walk under, Chandler's over)
                        continue
                    worst_step = max(worst_step, abs(ha - hb))
                    if abs(ha - hb) > 0.2:
                        steps += 1
                        if steps <= 5:
                            problem("%s: a step of %.2f in the sidewalk at (%.0f, %.0f)" % (bid, abs(ha - hb), pa[0], pa[1]))
say("sidewalk pieces' shared corners: %d; a step over 0.2 between two pieces: %d (the most %.2f: where two streets' sidewalks meet at a corner, each at its own street's height); at the bridge's four corners Broadway's walk"
    " meets Chandler's 24 over it: %d shared corners" % (pairs, steps, worst_step, bridge_corners[0]))

# ------------------------------------------------------------------------------------------------- 3. lots against streets
say("== 3. LOTS AGAINST THEIR STREETS")
BLK = {b["id"]: b for b in B["blocks"]}


def terrace_level(b, p):
    u = dot(p, b["axis"])
    for a, c, L in b["terraces"]:
        if a <= u < c:
            return L
    return b["terraces"][-1][2]


rp = B["ramp"]
samples, uncovered, wrong = 0, 0, 0
kinds_len = Counter()
for bid, b in BLK.items():
    edges = B["edges"].get(bid, [])
    for wi in b["pieces"]:
        wk = B["walks"][wi]
        if wk.get("bridge") or wk.get("under"):
            continue
        k0, k1, l1, l0 = wk["q"]
        L_ = length(sub(l1, l0))
        if L_ < 0.5:
            continue
        n = max(1, int(math.ceil(L_ / 3.0)))
        Lk = length(sub(k1, k0))
        t = unit(sub(k1, k0)) if Lk > 0.1 else unit(sub(l1, l0))
        for i in range(n):
            p = lerp(l0, l1, (i + 0.5) / n)
            s = min(1.0, max(0.0, dot(sub(p, k0), t) / Lk)) if Lk > 0.1 else 0.5
            y = wk["h0"] + (wk["h1"] - wk["h0"]) * s - 0.8
            Lv = terrace_level(b, p)
            dlt = Lv - y
            samples += 1
            if abs(dlt) <= 1.0 + 0.02:
                continue
            if bid == rp["block"] and length(sub(p, rp["start"])) <= rp["w"] / 2 + rp["side"] + 0.5:
                continue
            near = [e for e in edges if seg_dist(p, e["a"], e["b"])[0] < 0.6]
            if not near:
                uncovered += 1
                if uncovered <= 8:
                    problem("%s: the lot %.2f off its street at (%.0f, %.0f) with no wall, bank or thickened sidewalk" % (bid, dlt, p[0], p[1]))
                continue
            # (at a terrace's cut two edges meet: the one of this sample's terrace)
            own = [e for e in near if abs(e["L"] - Lv) < 1e-6]
            e = (own or near)[0]
            if not own:
                continue
            kinds_len[e["kind"]] += L_ / n
            if e["kind"] == "bank" and not (0 < dlt <= 3.5 + 0.05):
                wrong += 1
                problem("%s: a bank where the lot is %.2f off at (%.0f, %.0f)" % (bid, dlt, p[0], p[1]))
            if e["kind"] == "thick" and not (-3.0 - 0.05 <= dlt < 0):
                wrong += 1
                problem("%s: a thickened sidewalk where the lot is %.2f off at (%.0f, %.0f)" % (bid, dlt, p[0], p[1]))
say("lot edge samples %d (every 3 studs); off their street by more than 1 with nothing there: %d; with the wrong treatment: %d; studs by treatment: %s" % (
    samples, uncovered, wrong, ", ".join("%s %d" % (k, v) for k, v in sorted(kinds_len.items()))))

# ------------------------------------------------------------------------------------------------- 4. walls
say("== 4. WALLS")
bad_top, bad_foot, tallest = 0, 0, 0.0
by_side = Counter()
wlen = 0.0
for w in B["walls"]:
    a, b2, nn = w["a"], w["b"], w["n"]
    mid = lerp(a, b2, 0.5)
    by_side[w["side"]] += 1
    wlen += length(sub(b2, a))
    tallest = max(tallest, max(w["top0"], w["top1"]) - w["bottom"])
    if w.get("centred"):
        pa = add(mid, mul(nn, w["thick"] / 2 + 3.5))
        pb = add(mid, mul(nn, -(w["thick"] / 2 + 3.5)))
        ga, gb = G.at(*pa), G.at(*pb)
        sides = [g[0] for g in (ga, gb) if g]
        hi_surf = max(sides) + 0.2 if sides else None
        lo_g = min(sides) if sides else None
    else:
        pl = add(mid, mul(nn, w["thick"] + 0.5))  # in the lot, just past the wall
        if abs(terrace_level(BLK[w["block"]], pl) - w["lot"]) > 1e-6:
            continue  # (past a terrace's cut: the cut's own wall stands there)
        gl = G.at(*pl)
        # the street's side: the sidewalk piece the wall stands behind, its top at the wall's middle
        if w.get("piece") is not None:
            wk = B["walks"][w["piece"]]
            k0, k1 = wk["q"][0], wk["q"][1]
            tt = sub(k1, k0)
            Lk = length(tt)
            s = max(0.0, min(1.0, dot(sub(mid, k0), tt) / (Lk * Lk))) if Lk > 0.1 else 0.5
            walk_top = wk["h0"] + (wk["h1"] - wk["h0"]) * s
        else:
            gs_ = G.at(*add(mid, mul(nn, -2.0)))
            walk_top = (gs_[0] + 1.0) if gs_ else -99
        hi_surf = max((gl[0] + 0.2) if gl else -99, walk_top)
        lo_g = min(gl[0] if gl else 99, walk_top - 1.0)
    top = (w["top0"] + w["top1"]) / 2
    if hi_surf is not None and top < hi_surf + 0.5 - 1e-6:
        bad_top += 1
        if bad_top <= 5:
            problem("a wall of %s at (%.0f, %.0f): its top %.2f, the higher side's surface %.2f" % (w["block"], mid[0], mid[1], top, hi_surf))
    if lo_g is not None and w["bottom"] > lo_g - 0.5 + 1e-6:
        bad_foot += 1
        if bad_foot <= 5:
            problem("a wall of %s at (%.0f, %.0f): its foot %.2f, the lower side's ground %.2f" % (w["block"], mid[0], mid[1], w["bottom"], lo_g))
say("wall pieces %d (%s), %.0f studs, the tallest %.1f; a top not 0.5 over its higher side: %d; a foot not 0.5 under its lower side: %d; the bridge's abutments %d" % (
    len(B["walls"]), ", ".join("%s %d" % kv for kv in sorted(by_side.items())), wlen, tallest, bad_top, bad_foot, len(B["abutments"])))

# ------------------------------------------------------------------------------------------------- 5. buildings, trees, benches
say("== 5. BUILDINGS, TREES, BENCHES")


def footprint(bd):
    if bd["kind"] == "Pack":
        return bd["box"]
    r = KREAL[bd["id"]]
    e = r["extent"]
    f = bd["f"]
    ux, uz = -f[1], f[0]
    wc = bd["wc"]
    cx, cz = (e[0] + e[1]) / 2, (e[2] + e[3]) / 2
    ctr = add(wc, add(mul((ux, uz), cx), mul(f, -cz)))
    hw, hd = (e[1] - e[0]) / 2, (e[3] - e[2]) / 2
    return [add(ctr, add(mul((ux, uz), hw * a), mul(f, hd * b))) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


FP = {bd["id"]: footprint(bd) for bd in F["buildings"]}
out_lot, two_ter, not_level, overlap, under = 0, 0, 0, 0, 0
eased_corner = [0]
for bd in F["buildings"]:
    b = BLK[bd["block"]]
    fp = FP[bd["id"]]
    base = bd["level"] - 0.2
    ter = set()
    for p in fp + [lerp(fp[0], fp[2], 0.5)]:
        if not inside(b["lot"], p):
            out_lot += 1
            problem("%s: a corner outside its lot" % bd["id"])
            break
        ter.add(terrace_level(b, p))
    if len(ter) > 1:
        two_ter += 1
        problem("%s: on two terraces %s" % (bd["id"], sorted(ter)))
    worst_d = 0.0
    for i in range(4):
        for t in (0.0, 0.5):
            p = lerp(fp[i], fp[(i + 1) % 4], t)
            g = G.at(*p)
            if g:
                worst_d = max(worst_d, abs(g[0] - base))
    if worst_d > 0.2:
        not_level += 1
        problem("%s: the ground under its outline is up to %.2f off its base %.2f" % (bd["id"], worst_d, base))
    elif worst_d > 0.05:
        eased_corner[0] += 1
    if bd["kind"] == "Pack":
        if bd["scale"] < 0.62 - 1e-6 or 10 * bd["scale"] < 6.2 - 1e-6:
            under += 1
            problem("%s: Pack at x%.2f" % (bd["id"], bd["scale"]))
    else:
        if abs(bd["scale"] - 1) > 0.1 or KREAL[bd["id"]]["door"] < 6.2:
            under += 1
            problem("%s: the kit at x%s, door %.2f" % (bd["id"], bd["scale"], KREAL[bd["id"]]["door"]))
ids = list(FP)
for i in range(len(ids)):
    for j in range(i + 1, len(ids)):
        if sat(FP[ids[i]], FP[ids[j]], 0.0):
            overlap += 1
            problem("%s and %s overlap" % (ids[i], ids[j]))
tr_off = 0
for t in F["trees"] + F["benches"]:
    g = G.at(*t["p"])
    want = t["level"] - 0.2
    if g is None or abs(g[0] - want) > 0.05:
        tr_off += 1
        if tr_off <= 5:
            problem("a %s at (%.0f, %.0f): its ground %.2f, the layout says %.2f" % (t.get("kind", "bench"), t["p"][0], t["p"][1], g[0] if g else -99, want))
say("buildings %d: outside their lot %d, on two terraces %d, on uneven ground (0.2+) %d (an outline's edge 0.05 .. 0.2 under its base by a sidewalk's lot edge: %d),"
    " overlapping %d, under the scale rule %d; trees %d and benches %d off their ground: %d" % (
        len(F["buildings"]), out_lot, two_ter, not_level, eased_corner[0], overlap, under, len(F["trees"]), len(F["benches"]), tr_off))
# doors: a building's front faces its street; at its street's level where its lot meets the street within 1 (no wall
# or bank between), else on its terrace over or under the street behind the wall or bank
at_level, off_level, offs = 0, 0, []
for bd in F["buildings"]:
    sy = bd.get("street_y")
    if not sy:
        continue
    dlt = bd["level"] - (sy[0] + sy[1]) / 2
    if bd["fronts"] and abs(dlt) <= 1.0 + 0.05:
        at_level += 1
    else:
        off_level += 1
        offs.append(dlt)
say("doors: %d at their street's level (their lot within 1 of it); %d on a terrace behind a wall or a bank, %s" % (
    at_level, off_level, ("%.1f .. %.1f off their street (over it: %d, under it: %d)" % (min(offs), max(offs), sum(1 for d in offs if d > 0), sum(1 for d in offs if d < 0))) if offs else "none"))
# counts by kind and scale (the report's table)
packs = [bd for bd in F["buildings"] if bd["kind"] == "Pack"]
kits = [bd for bd in F["buildings"] if bd["kind"] == "Kit"]
by_model = Counter(bd["model"] for bd in packs)
by_scale = Counter("x%.2f" % bd["scale"] for bd in packs)
by_storeys = Counter(bd["spec"]["storeys"] for bd in kits)
say("Pack %d (%d optional): by design %s; by scale %s; their parts %d" % (len(packs), sum(1 for b in packs if b.get("optional")),
    ", ".join("%s %d" % kv for kv in sorted(by_model.items())), ", ".join("%s %d" % kv for kv in sorted(by_scale.items())), sum(b["parts"] for b in packs)))
say("the kit's %d (%d optional): by storeys %s; footprints (walls) %s; doors %s; their parts %d (at their seeds, cap 75)" % (
    len(kits), sum(1 for b in kits if b.get("optional")), ", ".join("%d storeys %d" % kv for kv in sorted(by_storeys.items())),
    ", ".join("%gx%g" % kv for kv in sorted(Counter((b["spec"]["w"], b["spec"]["d"]) for b in kits))),
    ", ".join(sorted(set("%.1f" % KREAL[b["id"]]["door"] for b in kits))), sum(KREAL[b["id"]]["parts"] for b in kits)))
OLD = json.load(open(os.path.join(HERE, "z1b_data", "z1b_blocks.json")))
osc = [b["scale"] for b in OLD["buildings"]]
say("the flat Bowline's: %d buildings (all the catalogue's), x%.2f .. %.2f, %d under x0.62; %d parts" % (len(OLD["buildings"]), min(osc), max(osc),
    sum(1 for s in osc if s < 0.62 - 1e-6), sum(b["parts"] for b in OLD["buildings"])))
by_block = Counter(bd["block"] for bd in F["buildings"])
say("by block kind: %s" % ", ".join("%s %d blocks / %d buildings" % (k, sum(1 for b in BLK.values() if b["kind"] == k), sum(by_block[b["id"]] for b in BLK.values() if b["kind"] == k))
                                    for k in sorted(set(b["kind"] for b in BLK.values()))))

# ------------------------------------------------------------------------------------------------- 6. budget, lights
say("== 6. THE BUDGET (tools/z1c_budget.py's model: the flat Bowline's parts against the revision's, within 1,024 of a 128 grid)")
op, ol = BU.flat_items()
np_, nl = BU.new_items(R, B, F, KREAL)
dm = BU.delta_map(op, np_)
w = max(dm, key=lambda r: r[3] - r[2])
F2 = dict(F)
F2["buildings"] = [b for b in F["buildings"] if not b.get("optional")]
nf, _ = BU.new_items(R, B, F2, KREAL)
dmf = BU.delta_map(op, nf)
wf = max(dmf, key=lambda r: r[3] - r[2])
say("parts: flat %d, revised %d (the firm tier %d); the most the revision adds in a circle: %+d (all), %+d (the firm tier); lamps (lights) %d -> %d" % (
    sum(n for _, n, _ in op), sum(n for _, n, _ in np_), sum(n for _, n, _ in nf), w[3] - w[2], wf[3] - wf[2], len(ol), len(nl)))
if wf[3] - wf[2] > 0:
    problem("the firm tier adds %d parts in a circle" % (wf[3] - wf[2]))
if len(nl) > len(ol):
    problem("more lamps than the flat's")
say("RESULT: %d problems" % len(PROBLEMS))
with open(os.path.join(HERE, "z1c_check_last.txt"), "w", encoding="utf-8") as fh:
    fh.write("\n".join(OUT) + "\n")
