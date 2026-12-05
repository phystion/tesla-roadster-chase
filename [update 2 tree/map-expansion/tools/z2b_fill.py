r"""tools/z2b_fill.py (contract Z2b, 2026-11-23): what stands in STARBURST's blocks (tools/z2b_blocks.py): the catalogue
buildings (57_fill.lua's Pack, as Studio holds it: tools/z2_out/place_j.json), each turned to its own street (its front on
the lot's edge along that street) or to its court; the L / U / pair groups round paved courts; the pavings (courts brick,
car parks asphalt with painted bays, the yard cobbles, the island granite; the gardens grass by terrain); the trees and
benches; JACKPOT CIRCUS's island furnished (the Lucky Star obelisk on a stepped plinth in a fountain basin, benches,
lamps, palms). Writes tools/z2b_data/z2b_district.json (with the roads) for tools/z2b_layout.py.
    python -I tools/z2b_fill.py
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
import z2b_blocks as B  # noqa: E402
import z2b_relief as RL  # noqa: E402
from z2b_geom import (add, sub, mul, dot, cross, length, dist, unit, lerp, rect, sat, in_poly, edge_dist, in_quad, seg_hit,  # noqa: E402
                      ear_clip, poly_area, dedupe)

CATJ = json.load(open(os.path.join(HERE, "z2_out", "place_j.json")))["catalogue"]
# THE CATALOGUE AT ITS PROPER SCALE (the coordinator's rule of 2026-11-23, measured in the place: Pack designs 119 .. 290
# across with a door of 10 .. 10.7 at x1, kit Prefabs 32 .. 109 across with a door of 11.3 .. 12.5; Downtown stands the
# Pack at about x0.65 and the Prefabs near x1): NO Pack design under x0.62, no Prefab under x0.9, no door under 6.2; a lot
# too small for a Pack design at x0.62 takes a small Prefab at full size or a part-built building of the district's own
# (doors 7.8, storeys 10.5), never a shrunk one
CAT = {c["name"]: {"kind": c["set"], "W": c["attrs"]["Width"], "D": c["attrs"]["Depth"], "H": c["attrs"]["Height"], "parts": c["parts"],
                   "lights": c["lights"]} for c in CATJ}
SMIN = {"Pack": 0.62, "Prefab": 0.9}
SMAX = {"Pack": 1.0, "Prefab": 1.0}
DOOR1 = {"Pack": 10.0, "Prefab": 11.3}  # (the smallest door at x1 of each set)
STOREY, DOORH = 10.5, 7.8  # (no longer used: every building that is not a catalogue design is the city kit's)
# THE CITY KIT (78_citykit.lua, contract H1; the coordinator, 2026-11-23: no building of plain parts): Kit.build({ name, w, d,
# storeys, style, look = "casino", seed }) round a footprint on the kit's 7.5 grid (each side 15 at least; 45 x 60 the
# largest of its variety), storeys of 15, a door of 7.5 at scale 1. Its parts until reports/H1.md publishes the table: 60 for
# two storeys up to 30 x 37.5, 90 for three up to 45 x 45 (the coordinator's estimate): 30 a storey here
KIT_STOREY, KIT_DOOR, KIT_CAP = 15.0, 7.5, 3.0
KIT_STYLES = ["A", "B", "C", "D"]


def kit_parts(storeys, w=30.0, d=37.5):
    """the coordinator's estimate until reports/H1.md: 60 for two storeys up to 30 x 37.5, 90 for three up to 45 x 45;
    a bigger two-storey footprint 75"""
    if storeys <= 2:
        return 60 if w * d <= 30 * 37.5 + 1e-6 else 75
    return 30 * storeys


def snap(v, lo=15.0, hi=60.0):
    return min(hi, max(lo, math.floor(v / 7.5 + 1e-9) * 7.5))
TALL = ["building_05", "building_08", "building_06", "building_07"]
MIDP = ["building_04", "building_01", "building_02", "building_12", "building_09", "building_03"]
BIG = ["building_10", "building_11", "building_06", "building_09", "building_12"]
SMALLP = ["M", "G", "A", "B"]  # (the small-footprint Prefabs: 108 .. 225 parts each: used sparingly)
rng = random.Random(72072)
BLD, GROUPS, TREES, BENCHES, BAYS, PAVINGS, NOTES = [], [], [], [], [], [], []
SETBACK = 2.0


# ------------------------------------------------------------------------------------------------------------- fitting
WALLQ = {}  # block id -> the walls' footprints (each 5 thick on the lot's edge)
for w in RL.WALLS:
    a, c = (w[1], w[2]), (w[3], w[4])
    d = unit(sub(c, a))
    nrm = (-d[1], d[0])
    h = RL.WALL_T / 2
    WALLQ.setdefault(w[0], []).append([add(a, mul(nrm, h)), add(c, mul(nrm, h)), add(c, mul(nrm, -h)), add(a, mul(nrm, -h))])
CUR = {"block": None}  # (the block fits() is asked about)


def clear_of_walls(r, gap=1.0):
    for q in WALLQ.get(CUR["block"], []):
        if sat(r, q, gap):
            return False
    return True


def fits(lot, r, margin=0.75):
    if not clear_of_walls(r):
        return False
    for p in r:
        if not in_poly(lot, p) or edge_dist(lot, p) < margin:
            return False
    for v in lot:
        if in_quad(r, v, 0.01):
            return False
    n = len(lot)
    for i in range(4):
        a, b = r[i], r[(i + 1) % 4]
        for j in range(n):
            if seg_hit(a, b, lot[j], lot[(j + 1) % n]) is not None:
                return False
    return True


def free(r, gap=6.0):
    for b in BLD:
        if sat(r, b["rect"], gap):
            return False
    return True


def depth_from(lot, p, f, cap=400):
    """how far into the lot from p, against f (the street's side), before the lot ends"""
    q = add(p, mul(f, -cap))
    best = cap
    n = len(lot)
    for j in range(n):
        h = seg_hit(p, q, lot[j], lot[(j + 1) % n])
        if h and h[0] * cap > 0.5:
            best = min(best, h[0] * cap)
    return best


USED = {}


def choose(models, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi):
    """a catalogue model and scale within its set's proper range: width in [w_lo, w_hi], depth in [d_lo, d_hi], height in
    [h_lo, h_hi]; of the models that fit, one of the least used so far, at the largest scale that fits"""
    opts = []
    for name in models:
        m = CAT[name]
        best = None
        for k in range(int(SMIN[m["kind"]] * 100 + 0.5), int(SMAX[m["kind"]] * 100 + 0.5) + 1):
            sc = k / 100
            w, d, h = m["W"] * sc, m["D"] * sc, m["H"] * sc
            if w_lo <= w <= w_hi and d_lo <= d <= d_hi and h_lo <= h <= h_hi:
                best = (name, sc, w, d, h)
        if best:
            opts.append(best)
    if not opts:
        return None
    low = min(USED.get(o[0], 0) for o in opts)
    pool = [o for o in opts if USED.get(o[0], 0) <= low + 1]
    return pool[rng.randrange(len(pool))]


def put(block, name, sc, c, f, w, d, h, why, group=None, storeys=None):
    u = (-f[1], f[0])
    r = rect(c[0], c[1], u[0], u[1], w / 2, d / 2)
    bid = "J2B_%03d" % (len(BLD) + 1)
    extra = {}
    if name == "KIT":
        kind, door, parts = "Kit", KIT_DOOR, kit_parts(storeys, w, d) + 1
        extra = {"style": KIT_STYLES[rng.randrange(4)], "seed": rng.randrange(1, 99999)}
    elif name == "BUILT":
        kind, door, parts = "Built", DOORH, 2 * storeys + 6
    else:
        kind = CAT[name]["kind"]
        door, parts = DOOR1[kind] * sc, CAT[name]["parts"] + 1
        USED[name] = USED.get(name, 0) + 1
    BLD.append({"id": bid, "model": name, "kind": kind, "scale": sc, "cx": c[0], "cz": c[1], "fx": f[0], "fz": f[1], "w": w, "d": d, "h": h,
                "block": block, "rect": r, "why": why, "group": group, "parts": parts, "door": door, "storeys": storeys,
                "base": round(RL.LEVEL[block] + RL.PAVE_TOP, 3), **extra})
    return bid


def take_back(ids):
    for bid in ids:
        gone = [x for x in BLD if x["id"] == bid][0]
        if gone["model"] not in ("BUILT", "KIT"):
            USED[gone["model"]] -= 1
        BLD.remove(gone)


def place_cat(b, models, c, f, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi, why, group=None, tries=6, gap=6.0):
    """a catalogue building centred at c, its front toward f"""
    CUR["block"] = b["id"]
    u = (-f[1], f[0])
    for _ in range(tries):
        ch = choose(models, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi)
        if not ch:
            return None
        name, sc, w, d, h = ch
        r = rect(c[0], c[1], u[0], u[1], w / 2, d / 2)
        if fits(b["lot"], r) and free(r, gap):
            return put(b["id"], name, sc, c, f, w, d, h, why, group)
        w_hi = w - 1
        if w_hi < w_lo:
            return None
    return None


def place_built(b, c, f, w, d, storeys, why, group=None, gap=6.0):
    """a building of the city kit (78_citykit.lua) centred at c, its front toward f: the footprint on the kit's 7.5 grid
    (the centre kept: the front stays on its line, the back comes in), storeys of 15"""
    CUR["block"] = b["id"]
    w, d2 = snap(w), snap(d)
    c = add(c, mul(f, (d2 - d) / 2))  # (the front where it was asked for)
    u = (-f[1], f[0])
    r = rect(c[0], c[1], u[0], u[1], w / 2, d2 / 2)
    storeys = max(1, min(4, storeys))
    if fits(b["lot"], r) and free(r, gap):
        return put(b["id"], "KIT", 1.0, c, f, w, d2, storeys * KIT_STOREY + KIT_CAP, why, group, storeys)
    return None


# ------------------------------------------------------------------------------------------------------------- frontages
def frontages(b):
    """the lot's edges grouped into runs along one street each: [(label, polyline, the kerb edges)]"""
    inner, dead, labels = b["inner"], b["deadEdges"], b["labels"]
    n = len(inner)
    edges = []
    for i in range(n):
        if dead[i]:
            continue
        a, c = inner[i], inner[(i + 1) % n]
        if dist(a, c) < 0.05:
            continue
        edges.append((labels[i], a, c, b["kerb"][i], b["kerb"][(i + 1) % n]))
    k = 0
    while k < len(edges) and edges[k][0] == edges[-1][0]:
        k += 1
    if k < len(edges):
        edges = edges[k:] + edges[:k]
    runs = []
    for lab, a, c, ka, kb in edges:
        if runs and runs[-1][0] == lab and dist(runs[-1][1][-1], a) < 0.05:
            runs[-1][1].append(c)
            runs[-1][2].append((ka, kb))
        else:
            runs.append([lab, [a, c], [(ka, kb)]])
    return runs


KY = {}  # (block, kerb point) -> the street's y there
for b in B.BLOCKS:
    for p, y in zip(b["kerb"], RL.KERB_Y[b["id"]]):
        KY[(b["id"], round(p[0], 3), round(p[1], 3))] = y


def band_y(b, run, q):
    """the sidewalk's street y at the point of the run's lot edge nearest q"""
    lab, pl, kerbs = run
    best = None
    for k in range(len(pl) - 1):
        a, c = pl[k], pl[k + 1]
        dv = sub(c, a)
        L2 = dot(dv, dv)
        t = 0.0 if L2 < 1e-12 else max(0.0, min(1.0, dot(sub(q, a), dv) / L2))
        d = dist(q, lerp(a, c, t))
        if best is None or d < best[0]:
            ka, kb = kerbs[k]
            ya = KY[(b["id"], round(ka[0], 3), round(ka[1], 3))]
            yb = KY[(b["id"], round(kb[0], 3), round(kb[1], 3))]
            best = (d, ya + (yb - ya) * t)
    return best[1]


def at_street_level(b, run, c, f, w, d):
    """a front at its street's level: the sidewalk within a step of the block's level at both ends and the middle"""
    u = (-f[1], f[0])
    front = add(c, mul(f, d / 2))
    lv = RL.LEVEL[b["id"]]
    for k in (-0.5, 0.0, 0.5):
        q = add(front, mul(u, w * k))
        if abs(band_y(b, run, q) - lv) > RL.STEP:
            return False
    return True


def outward(a, c, ka, kb):
    """the normal of a lot edge toward its street (toward the kerb edge it was offset from)"""
    d = unit(sub(c, a))
    nrm = (-d[1], d[0])
    mid, kmid = lerp(a, c, 0.5), lerp(ka, kb, 0.5)
    return nrm if dot(sub(kmid, mid), nrm) > 0 else (-nrm[0], -nrm[1])


def point_at(pl, s):
    acc = 0.0
    for i in range(len(pl) - 1):
        L = dist(pl[i], pl[i + 1])
        if acc + L >= s:
            return lerp(pl[i], pl[i + 1], (s - acc) / L if L > 0 else 0), i
        acc += L
    return pl[-1], len(pl) - 2


def run_len(pl):
    return sum(dist(pl[i], pl[i + 1]) for i in range(len(pl) - 1))


def fill_run(b, run, models, d_cap, h_lo, h_hi, gap=12.0, end_gap=8.0, built=(2, 3), built_max_w=45, prefabs=(), prefab_odds=0.0):
    """along one street: catalogue buildings at their proper scale where the lot has room (74 across and more); where it
    has less, now and then a small-footprint kit Prefab at full size (prefabs, at the odds prefab_odds), else a part-built
    one of the district's own; each front on the lot's edge, set back past the frontage's bow"""
    CUR["block"] = b["id"]
    lab, pl, kerbs = run
    L = run_len(pl)
    s = end_gap
    placed = 0

    def frame(s0, span):
        p0, i0 = point_at(pl, s0)
        p1, i1 = point_at(pl, s0 + span)
        pm, im = point_at(pl, s0 + span / 2)
        u = unit(sub(p1, p0))
        if length(u) < 0.5:
            return None
        f = outward(pl[im], pl[im + 1], kerbs[im][0], kerbs[im][1])
        f2 = (-u[1], u[0]) if dot((-u[1], u[0]), f) > 0 else (u[1], -u[0])
        fm = lerp(p0, p1, 0.5)
        bow = 0.0
        for k in range(i0, i1 + 2):
            if 0 <= k < len(pl):
                bow = max(bow, -dot(sub(pl[k], fm), f2))
        back = SETBACK + bow
        avail = depth_from(b["lot"], add(fm, mul(f2, -back)), f2) - 6
        return fm, f2, back, avail

    while s + 26 <= L - end_gap:
        span_max = L - end_gap - s
        done = False
        if models:
            for span in (min(200.0, span_max), min(150.0, span_max), min(110.0, span_max), min(80.0, span_max)):
                if span < 70:
                    continue
                fr = frame(s, span)
                if not fr or fr[3] < 40:
                    continue
                fm, f2, back, avail = fr
                for _ in range(3):
                    ch = choose(models, 40, span, 20, min(d_cap, avail), h_lo, h_hi)
                    if not ch:
                        break
                    name, sc, w, d, h = ch
                    # (the building's front centred on its own width, at the stretch's start)
                    fr2 = frame(s, w)
                    if not fr2:
                        break
                    fm2, f22, back2, avail2 = fr2
                    if d > avail2:
                        continue
                    c = add(fm2, mul(f22, -(back2 + d / 2)))
                    u2 = (-f22[1], f22[0])
                    r = rect(c[0], c[1], u2[0], u2[1], w / 2, d / 2)
                    if fits(b["lot"], r) and free(r) and at_street_level(b, run, c, f22, w, d):
                        put(b["id"], name, sc, c, f22, w, d, h, "fronts " + lab)
                        s += w + gap
                        placed += 1
                        done = True
                        break
                if done:
                    break
        if not done and prefabs and span_max >= 30 and rng.random() < prefab_odds:
            # (a small kit Prefab at full size: M 32 x 32 x 77, A 34 x 49 x 94, B 34 x 57 x 94, G 39 x 44 x 104)
            fr = frame(s, min(44.0, span_max))
            if fr and fr[3] >= 30:
                ch = choose(list(prefabs), 26, min(44.0, span_max), 26, fr[3], 60, 115)
                if ch:
                    name, sc, w, d, h = ch
                    fr2 = frame(s, w)
                    if fr2 and d <= fr2[3]:
                        fm2, f22, back2, avail2 = fr2
                        c = add(fm2, mul(f22, -(back2 + d / 2)))
                        u2 = (-f22[1], f22[0])
                        r = rect(c[0], c[1], u2[0], u2[1], w / 2, d / 2)
                        if fits(b["lot"], r) and free(r) and at_street_level(b, run, c, f22, w, d):
                            put(b["id"], name, sc, c, f22, w, d, h, "fronts " + lab)
                            s += w + max(gap, 24.0)  # (a slim tower: more paved room beside it)
                            placed += 1
                            done = True
        if not done and built:
            for w in (min(45.0, span_max), min(37.5, span_max), min(30.0, span_max)):
                if w < 15:
                    continue
                fr = frame(s, w)
                if not fr or fr[3] < 24:
                    continue
                fm, f2, back, avail = fr
                d = snap(min(37.5, avail))
                c = add(fm, mul(f2, -(back + d / 2)))
                st = rng.randint(built[0], built[1])
                if at_street_level(b, run, c, f2, snap(w), d) and place_built(b, c, f2, w, d, st, "fronts " + lab, gap=14.0):
                    s += w + gap
                    placed += 1
                    done = True
                    break
        if not done:
            s += 10
    return placed


# ------------------------------------------------------------------------------------------------------------- groups
def court_group(b, kind, c, a, court_w, court_d, head, wing, label):
    """an L, U or a pair round a paved court at c: the head across the court's end toward a (its front toward a: its
    street), the wings either side of the court along a, their fronts facing each other across it.
    head: (models, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi) catalogue at proper scale; wing: ("built", length, depth, storeys)
    or a catalogue spec as the head's"""
    CUR["block"] = b["id"]
    bb = (-a[1], a[0])
    gid = "G%d" % (len(GROUPS) + 1)
    ids = []
    if kind in ("U", "L"):
        got = None
        models, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi = head
        for d_try in (d_hi, (d_hi + d_lo) / 2, d_lo):
            ch = choose(models, w_lo, w_hi, d_lo, d_try, h_lo, h_hi)
            if not ch:
                continue
            name, sc, w, d, h = ch
            cA = add(c, mul(a, court_d / 2 + d / 2))
            uA = (-a[1], a[0])
            rA = rect(cA[0], cA[1], uA[0], uA[1], w / 2, d / 2)
            if fits(b["lot"], rA) and free(rA):
                got = put(b["id"], name, sc, cA, a, w, d, h, "%s: the head of %s's court" % (label, gid), gid)
                break
        if not got:
            # (no catalogue design fits the head: a part-built one as wide as the court and its wings)
            for hw, hd, hs in ((45.0, 37.5, 3), (37.5, 30.0, 3)):
                cA = add(c, mul(a, court_d / 2 + hd / 2))
                got = place_built(b, cA, a, hw, hd, hs, "%s: the head of %s's court" % (label, gid), gid)
                if got:
                    break
        if not got:
            return False
        ids.append(got)
    sides = {"U": (1, -1), "L": (1,), "pair": (1, -1)}[kind]
    for sg in sides:
        f = mul(bb, -sg)  # (the wing faces the court)
        got = None
        if wing[0] == "built":
            _, ln, dp, st = wing
            for ln_try in (ln, ln * 0.85, ln * 0.7):
                # (a wing ends 4 short of the head's face: a gap to walk through, never a slot to stick in)
                along = (court_d / 2 - ln_try / 2 - 4) if kind in ("U", "L") else 0.0
                cW = add(add(c, mul(bb, sg * (court_w / 2 + dp / 2))), mul(a, along))
                got = place_built(b, cW, f, ln_try, dp, st, "%s: a wing of %s's court" % (label, gid), gid, gap=3.5)
                if got:
                    break
        else:
            models, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi = wing
            ch = choose(models, w_lo, w_hi, d_lo, d_hi, h_lo, h_hi)
            if ch:
                name, sc, w, d, h = ch
                along = (court_d / 2 - w / 2 - 4) if kind in ("U", "L") else 0.0
                cW = add(add(c, mul(bb, sg * (court_w / 2 + d / 2))), mul(a, along))
                uW = (-f[1], f[0])
                rW = rect(cW[0], cW[1], uW[0], uW[1], w / 2, d / 2)
                if fits(b["lot"], rW) and free(rW, 3.5):
                    got = put(b["id"], name, sc, cW, f, w, d, h, "%s: a wing of %s's court" % (label, gid), gid)
        if got:
            ids.append(got)
    need = {"U": 3, "L": 2, "pair": 2}[kind]
    if len(ids) < need:
        take_back(ids)
        return False
    GROUPS.append({"id": gid, "kind": kind, "block": b["id"], "court": [round(c[0], 2), round(c[1], 2)], "axis": [round(a[0], 4), round(a[1], 4)],
                   "w": court_w, "d": court_d, "buildings": ids, "label": label})
    for k in (-1, 1):  # (two palms in the court)
        TREES.append([round(c[0] + bb[0] * k * court_w / 4, 2), round(c[1] + bb[1] * k * court_w / 4, 2), "Palm"])
    return True


def centroid(poly):
    a = poly_area(poly)
    cx = cz = 0.0
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        k = p[0] * q[1] - q[0] * p[1]
        cx += (p[0] + q[0]) * k
        cz += (p[1] + q[1]) * k
    return (cx / (6 * a), cz / (6 * a))


BY = {b["id"]: b for b in B.BLOCKS}
O = G.O


def radial(p):
    return unit(sub(p, O))


def pol(r, th):
    return G.polar(r, th)


def dirv(th):
    return (math.sin(math.radians(th)), -math.cos(math.radians(th)))


def mid_angle(m):
    a0, a1 = G.RAYS[m], G.RAYS[(m + 1) % 6] + (360 if m == 5 else 0)
    return (a0 + a1) / 2, a1 - a0


def try_group(b, kind, c, a, cw, cd, head, wing, reach=72.0, step=6.0):
    """the group round a court whose middle is as near c as the lot allows: courts' middles tried on a 6-stud grid out to
    reach from c, nearest first"""
    cands = []
    k = int(reach // step)
    for i in range(-k, k + 1):
        for j in range(-k, k + 1):
            p = add(c, (step * i, step * j))
            if in_poly(b["lot"], p) and edge_dist(b["lot"], p) > cd / 2 + 4:
                cands.append((dist(p, c), p))
    cands.sort()
    for shrink in (1.0, 0.85):
        for _, p in cands:
            if court_group(b, kind, p, a, cw * shrink, cd * shrink, head, wing, b["id"]):
                return True
    NOTES.append("no %s group fitted in %s" % (kind, b["id"]))
    return False


R_IN0 = G.R0 + G.W0 / 2 + 12  # (the inner wedges' lots: from the circus's sidewalk)
R_IN1 = G.R1 - G.W1 / 2 - 12  # (to the Crown Ring's)
R_MID0 = G.R1 + G.W1 / 2 + 12
R_MID1 = G.R2 - G.W2 / 2 - 12

# 1. THE INNER WEDGES: one tower each on the circus, its front on the circus (JACKPOT CIRCUS's ring of towers), a paved
# court (or the garden, or the car park) behind it
for m in range(6):
    b = BY["in%d" % m]
    CUR["block"] = b["id"]
    if b["id"] == RL.PIT["block"]:
        continue  # (THE PIT: the car park sunk under its streets)
    thm, span = mid_angle(m)
    a = mul(dirv(thm), -1)  # (toward the circus)
    done = False
    for back in (6, 14, 22, 30, 40, 52):
        for d_hi, dth in ((110, 0), (96, 0), (84, 0), (110, -4), (110, 4), (90, -6), (90, 6)):
            got = None
            # (every tall design in turn, the least used first, each at the largest scale its limits allow)
            for tm in sorted(TALL, key=lambda nm: USED.get(nm, 0)):
                ch = choose([tm], 60, 150, 60, d_hi, 100, 260)
                if not ch:
                    continue
                name, sc, w, d, h = ch
                c = pol(R_IN0 + back + d / 2, thm + dth)
                u = (-a[1], a[0])
                r = rect(c[0], c[1], u[0], u[1], w / 2, d / 2)
                if fits(b["lot"], r) and free(r):
                    got = put(b["id"], name, sc, c, a, w, d, h, "fronts Jackpot Circus")
                    break
            if got:
                done = True
                break
        if done:
            break
    if not done:
        NOTES.append("no tower fitted on the circus in in%d" % m)
    elif b["kind"] == "court":
        cc = pol((R_IN0 + R_IN1) / 2 + 50, thm)
        for k in (-1, 1):
            p = add(cc, mul((-a[1], a[0]), k * 18))
            TREES.append([round(p[0], 2), round(p[1], 2), "Palm"])

# 2. THE MIDDLE BLOCKS: a U / L / pair round a court whose head faces the rim (the head a catalogue design at its proper
# scale, the wings part-built), then rows on the Crown Ring and the rays where there is room
WING = ("built", 30.0, 22.5, 2)
MIDK = {0: "U", 3: "U", 4: "L", 2: "pair", 1: None, 5: None}
for m in range(6):
    b = BY["mid%d" % m]
    thm, span = mid_angle(m)
    a = dirv(thm)  # (toward the rim)
    kind = MIDK[m]
    if kind in ("U", "L"):
        # the head's front at the rim side of the lot: its centre 4 + its depth / 2 in; the court behind it
        c = pol(R_MID1 - 4 - 70 - 18, thm)
        try_group(b, kind, c, a, 50, 36, (MIDP, 100, 170, 60, 76, 40, 120), WING)
    elif kind == "pair":
        c = pol((R_MID0 + R_MID1) / 2, thm)
        try_group(b, "pair", c, dirv(thm), 56, 80, None, ("built", 45.0, 30.0, 3))

# 3. DIAMOND LANE'S HOOK: a U facing Spade Street; HEART LANE'S hook a garden; THE NORTH-WEST RESORT: a U round its pool
# court, its head toward the rim; THE NORTH-EAST BLOCK: an L in its north-east corner
b = BY["en"]
c0 = centroid(b["lot"])
try_group(b, "U", (c0[0] - 10, c0[1] + 6), (0.0, 1.0), 50, 50, (MIDP, 100, 160, 60, 90, 50, 110), ("built", 45.0, 30.0, 3))
b = BY["nw"]
try_group(b, "U", pol(G.R2 + 150, 302), mul(dirv(302), -1), 64, 56, (BIG + MIDP, 120, 200, 70, 110, 60, 140), ("built", 45.0, 30.0, 3))
b = BY["ne"]
try_group(b, "L", (1120, -5290), (0.0, -1.0), 50, 50, (MIDP + BIG, 110, 180, 60, 100, 50, 130), ("built", 45.0, 30.0, 3))

# THE FRONTAGES: every other lot edge along a street, most important streets first: catalogue designs at their proper
# scale where the lot has room (fewer, bigger buildings, paved courts between them), part-built ones where it has not
PRI = {"Jackpot Circus": 0, "The Strip": 1, "Golden Ring": 3, "Crown Ring": 2, "ray1": 4, "ray2": 4, "ray4": 4, "ray5": 4, "ray0": 1,
       "ray3": 1, "the wide street": 5, "street 0": 5, "AvEast": 5, "AvWest": 5, "Spade Street": 6, "Club Street": 6, "Diamond Lane": 7,
       "Heart Lane": 7, "Chip Lane": 7, "Token Lane": 7}
SEAMS = ("the wide street", "street 0", "AvEast", "AvWest")
LANES_ = ("Diamond Lane", "Heart Lane", "Chip Lane", "Token Lane")
for b in B.BLOCKS:
    if b["id"] == "island" or b["kind"] == "garden" or b["id"].startswith("in"):
        continue
    tier = "mid" if b["id"].startswith("mid") else "outer"
    runs = sorted(frontages(b), key=lambda r: PRI.get(r[0], 9))
    for run in runs:
        lab = run[0]
        if b["kind"] == "carpark" and lab == "Golden Ring":
            continue  # (the car parks keep their rim side open)
        if lab in LANES_:
            fill_run(b, run, [], 0, 0, 0, built=(2, 2), gap=40.0)
        elif lab in SEAMS:
            fill_run(b, run, BIG + MIDP, 130, 50, 150, gap=30, end_gap=10, built=None)  # (the seams: catalogue designs only, paved courts between: the budget)
        elif tier == "mid" and lab == "Crown Ring":
            fill_run(b, run, MIDP + TALL, 90, 50, 160, gap=24, built=(2, 2))
        elif tier == "mid":
            fill_run(b, run, MIDP, 70, 40, 120, gap=28, built=(2, 2))
        else:
            fill_run(b, run, MIDP + BIG, 90, 40, 130, gap=28, built=(2, 2))


# ------------------------------------------------------------------------------------------------------------- pavings
KINDP = {"court": "court", "carpark": "carpark", "yard": "yard", "square": "square"}
for b in B.BLOCKS:
    if b["kind"] == "garden":
        continue
    tris = ear_clip(b["lot"])
    PAVINGS.append({"block": b["id"], "kind": KINDP[b["kind"]], "tris": [[round(v, 2) for p in t for v in p] for t in tris]})


# ------------------------------------------------------------------------------------------------------------- car parks
def bays(b, axis):
    """rows of bays (10 x 20) back to back across aisles of 24, along `axis`, wherever they fit clear of the buildings"""
    lot = b["lot"]
    u = unit(axis)
    v = (-u[1], u[0])
    xs = [dot(p, u) for p in lot]
    ys = [dot(p, v) for p in lot]
    lines = set()
    kept = 0
    y = min(ys) + 8
    while y + 20 <= max(ys) - 8:
        for row_y in (y, y + 20):  # (two rows back to back)
            x = min(xs) + 8
            while x + 10 <= max(xs) - 8:
                c = add(mul(u, x + 5), mul(v, row_y + 10))
                r = rect(c[0], c[1], u[0], u[1], 5, 10)
                CUR["block"] = b["id"]
                if fits(lot, r, 3.0) and free(r, 5.0) and not sat(r, PIT_Q, 3.0):
                    kept += 1
                    a0 = add(mul(u, x), mul(v, row_y))
                    a1 = add(mul(u, x), mul(v, row_y + 20))
                    b0 = add(mul(u, x + 10), mul(v, row_y))
                    b1 = add(mul(u, x + 10), mul(v, row_y + 20))
                    for p, q in ((a0, a1), (b0, b1)):
                        lines.add((round(p[0], 2), round(p[1], 2), round(q[0], 2), round(q[1], 2)))
                x += 10
        y += 40 + 24
    for ln in sorted(lines):
        BAYS.append(list(ln))
    return kept


# THE PIT's ramp and its side walls (no bay there)
_th = RL.PIT_DIR
_nr = (-_th[1], _th[0])
_r0, _r1 = RL.PIT_PTS[0][0] + 3, RL.PIT_PTS[-1][0] - 3
_hw = RL.PIT["w"] / 2 + RL.PIT["side"]
PIT_Q = [add(G.O, add(mul(_th, rr), mul(_nr, k * _hw))) for rr, k in ((_r0, -1), (_r0, 1), (_r1, 1), (_r1, -1))]
nbays = {}
for b in B.BLOCKS:
    if b["kind"] == "carpark":
        c = centroid(b["lot"])
        axis = (-radial(c)[1], radial(c)[0])  # (rows along the rings' curve)
        if b["id"] in ("ne", "se", "sw"):
            axis = (1.0, 0.0)
        nbays[b["id"]] = bays(b, axis)


# ------------------------------------------------------------------------------------------------------------- trees
def clear_of_buildings(p, gap):
    sq = [(p[0] - gap, p[1] - gap), (p[0] + gap, p[1] - gap), (p[0] + gap, p[1] + gap), (p[0] - gap, p[1] + gap)]
    return free(sq, 0.0)


for b in B.BLOCKS:
    if b["kind"] in ("garden", "yard", "court") and b["id"] != "island":
        step = 34 if b["kind"] == "garden" else 56
        lot = b["lot"]
        xs, zs = [p[0] for p in lot], [p[1] for p in lot]
        x = min(xs) + step / 2
        while x < max(xs):
            z = min(zs) + step / 2
            while z < max(zs):
                p = (x + rng.uniform(-6, 6), z + rng.uniform(-6, 6))
                CUR["block"] = b["id"]
                if in_poly(lot, p) and edge_dist(lot, p) > 12 and clear_of_buildings(p, 10) and clear_of_walls([(p[0] - 4, p[1] - 4), (p[0] + 4, p[1] - 4), (p[0] + 4, p[1] + 4), (p[0] - 4, p[1] + 4)], 1.0):
                    kind = "Palm" if (b["kind"] != "garden" or rng.random() < 0.6) else ("Tree1" if rng.random() < 0.5 else "Tree3")
                    TREES.append([round(p[0], 2), round(p[1], 2), kind])
                z += step
            x += step
        if b["kind"] == "garden":
            # benches along the garden's paths: four, facing its middle
            c = centroid(lot)
            for k in range(4):
                ang = math.radians(45 + 90 * k)
                p = (c[0] + 30 * math.cos(ang), c[1] + 30 * math.sin(ang))
                if in_poly(lot, p) and edge_dist(lot, p) > 8 and clear_of_buildings(p, 6):
                    BENCHES.append({"x": round(p[0], 2), "z": round(p[1], 2), "fx": round(-math.cos(ang), 4), "fz": round(-math.sin(ang), 4), "where": b["id"]})

# (a court's palms where a later building came to stand: out)
TREES[:] = [t for t in TREES if clear_of_buildings((t[0], t[1]), 6)]

# ------------------------------------------------------------------------------------------------------------- the circus
isl = BY["island"]
rl = min(dist(p, O) for p in isl["lot"])
CIRCUS = {
    "centre": [O[0], O[1]], "lotR": round(rl, 2),
    "plinth": [[24, 2.4], [18, 2.4], [12.5, 2.4]],  # (radius, height) from the paving up
    "basin": {"rOut": 36, "rIn": 33.4, "h": 2.6, "n": 24},
    "shaft": [[10, 30], [9, 30], [8, 30], [7, 22]],  # (side, height)
    "star": {"r": 14, "inner": 6, "gap": 4},
    "benches": [], "lamps": [], "palms": [],
}
for k in range(10):
    ang = math.radians(18 + 36 * k)
    p = (O[0] + 48 * math.sin(ang), O[1] - 48 * math.cos(ang))
    CIRCUS["benches"].append({"x": round(p[0], 2), "z": round(p[1], 2), "fx": round(-math.sin(ang), 4), "fz": round(math.cos(ang), 4)})
for k in range(8):
    ang = math.radians(22.5 + 45 * k)
    p = (O[0] + 53 * math.sin(ang), O[1] - 53 * math.cos(ang))
    CIRCUS["lamps"].append({"x": round(p[0], 2), "z": round(p[1], 2), "ix": round(-math.sin(ang), 4), "iz": round(math.cos(ang), 4)})
for k in range(12):
    a_deg = 15 + 30 * k
    if (a_deg - (RL.MOUND["a0"] - 8)) % 360 <= (RL.MOUND["a2"] + 8) - (RL.MOUND["a0"] - 8):
        continue  # (THE MOUND's ramp and landing there)
    ang = math.radians(a_deg)
    p = (O[0] + 90.5 * math.sin(ang), O[1] - 90.5 * math.cos(ang))
    CIRCUS["palms"].append([round(p[0], 2), round(p[1], 2), "Palm"])
assert 90.5 + 6 < rl, "the island's palms reach its sidewalk"

if __name__ == "__main__":
    parts = sum(b["parts"] for b in BLD)
    print("buildings %d (%d catalogue parts + foundations), groups %d: %s" % (len(BLD), parts, len(GROUPS),
          ", ".join("%s %s in %s (%d)" % (g["id"], g["kind"], g["block"], len(g["buildings"])) for g in GROUPS)))
    for n in NOTES:
        print("NOTE", n)
    hs = sorted(b["h"] for b in BLD)
    print("heights %.0f .. %.0f (median %.0f)" % (hs[0], hs[-1], hs[len(hs) // 2]))
    from collections import Counter
    print("per block", dict(Counter(b["block"] for b in BLD)))
    print("models", dict(Counter(b["model"] for b in BLD)))
    print("trees %d, benches %d, bays %d lines (%s), pavings %d triangles" % (len(TREES), len(BENCHES), len(BAYS), nbays,
          sum(len(p["tris"]) for p in PAVINGS)))
    json.dump({"buildings": BLD, "groups": GROUPS, "trees": TREES, "benches": BENCHES, "bays": BAYS, "pavings": PAVINGS, "circus": CIRCUS,
               "notes": NOTES}, open(os.path.join(G.DATA, "z2b_fill.json"), "w"), indent=0)
