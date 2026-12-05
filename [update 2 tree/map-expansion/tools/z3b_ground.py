r"""tools/z3b_ground.py (contract Zb / Z3b, revision of 2026-11-23 for contract G1, the relief rule): SEA FAN's GROUND.
The district's own ground on the voxel columns (4 studs) of its box, from tools/z3b_gen.py's street heights and
tools/z3b_blocks.py's pieces:
  - FIXED where something stands on it: under every deck its bed (the node height - 1.4, City 2's rule: bare and 1.2 under
    the plain's level beside the road); under every sidewalk 1.0 under its top (inside its slab); under every building
    its pad (its door's street level - 0.2); under the pool decks their hotel's pad; under the raised square's plaza and
    bandshell 12, under its paths their ramp; the lagoon's water (the flat district's basin); outside the district the
    ground as it is (the built layout's own W.height: tools/z3b_ground_dump.luau's file).
  - RELAXED everywhere else (lawns, verges, the lido, the lagoon's banks, the courts before they are paved): the smooth
    surface between what is fixed (Laplace's equation on the grid), so the land rises from the shore to the ridge with no
    step. Where a deck crosses the lagoon or the cutting (a bridge with a rail) nothing is fixed under it but a ceiling:
    the ground 0.2 under the deck's underside at most.
  - THE CUTTING: Lagoon Way's floor (its deck, its sidewalks and one more column each side) does not pull the land beside
    it: the land's equations have no link across the cutting's edge, and the retaining walls stand on that edge, from 2.2
    under the sidewalk to 3.2 over the land (a parapet), 6.5 thick so the terrain's 4-stud step lies inside them; under
    Pearl Lane's bridge they stop under its deck and walks (its abutments); lamps on their faces under the bridge.
  - THE PAVINGS (courts, yards, car parks) are the relaxed ground itself, paved (terrain Cobblestone, Asphalt): they slope
    with the land between the pads and the sidewalks and cost no part.
  - Every sidewalk is as thick as reaches 0.3 into the ground under it (2 at least): where its lot falls away from it, it
    is its own retaining wall (solid).
Writes z3b_ground.json next to the district's files.

    python -I tools/z3b_ground.py <out_dir> <south_built_dump.json> <ground_old.txt> <place_dump.json>
"""
import json
import math
import os
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z3b_geom import add, sub, mul, dot, length, unit, lerp, seg_dist, poly_area, deck, rect, angle_of  # noqa: E402

OUT = sys.argv[1]
S = json.load(open(sys.argv[2]))
GOLD = sys.argv[3]
Z = json.load(open(os.path.join(OUT, "z3b_district.json")))
B = json.load(open(os.path.join(OUT, "z3b_blocks.json")))
F = tuple(Z["F"])
LAG = Z["lagoon"]
CUT = B["cut"]
SURF, SEA, TOP = -0.2, -3.0, 0.4

# ------------------------------------------------------------------------------------------------- the grid
X0, X1, Z0, Z1 = 4752, 6488, 4852, 7248  # (72_district_C.lua's seamBox: the district's outline's box, 8 out, on the 4 grid)
NX, NZ = (X1 - X0) // 4, (Z1 - Z0) // 4
XS = X0 + 4 * np.arange(NX) + 2.0
ZS = Z0 + 4 * np.arange(NZ) + 2.0
GX, GZ = np.meshgrid(XS, ZS, indexing="ij")
N = NX * NZ
PX, PZ = GX.ravel(), GZ.ravel()


def idx(i, k):
    return i * NZ + k


H = np.zeros(N)
FIX = np.zeros(N, bool)
PRI = np.full(N, -1, int)
MAT = np.full(N, "G", dtype="<U1")
UB = np.full(N, np.inf)
CUTF = np.zeros(N, bool)
SRC = np.full(N, "", dtype="<U8")


def sub_cells(x0, x1, z0, z1):
    i0, i1 = max(0, int((x0 - X0 - 2) // 4)), min(NX - 1, int(math.ceil((x1 - X0 - 2) / 4)))
    k0, k1 = max(0, int((z0 - Z0 - 2) // 4)), min(NZ - 1, int(math.ceil((z1 - Z0 - 2) / 4)))
    if i1 < i0 or k1 < k0:
        return np.zeros(0, int)
    ii, kk = np.meshgrid(np.arange(i0, i1 + 1), np.arange(k0, k1 + 1), indexing="ij")
    return (ii * NZ + kk).ravel()


def pip(poly, cells):
    """the cells (flat indices) whose centres lie inside poly (even-odd)"""
    x, z = PX[cells], PZ[cells]
    ins = np.zeros(len(cells), bool)
    n = len(poly)
    for i in range(n):
        ax, az = poly[i]
        bx, bz = poly[(i + 1) % n]
        if az == bz:
            continue
        cond = (az > z) != (bz > z)
        xi = ax + (bx - ax) * (z - az) / (bz - az)
        ins ^= cond & (x < xi)
    return cells[ins]


def cells_in(poly):
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    return pip(poly, sub_cells(min(xs), max(xs), min(zs), max(zs)))


def setc(cells, vals, pri, mat=None, src=""):
    """fix cells at vals where pri is at least what fixed them before"""
    if len(cells) == 0:
        return
    vals = np.broadcast_to(np.asarray(vals, float), cells.shape)
    ok = pri >= PRI[cells]
    c = cells[ok]
    H[c] = vals[ok]
    FIX[c] = True
    PRI[c] = pri
    SRC[c] = src
    if mat:
        MAT[c] = mat


# ------------------------------------------------------------------------------------------------- the district's outline
seam = [(6478.0, 4860.0)]
for k in range(0, 13):
    a = math.radians(270 - 90 * k / 12)
    seam.append((5300.0 + 540 * math.cos(a), 5400.0 + 540 * math.sin(a)))
for k in range(0, 13):
    a = math.radians(180 - 90 * k / 12)
    seam.append((5300.0 + 540 * math.cos(a), 6700.0 + 540 * math.sin(a)))
seam.append((6478.0, 7240.0))
IN_D = np.zeros(N, bool)
IN_D[cells_in(seam)] = True

# outside: the built ground (as it stands; never written)
OLD = {}
OLDM = {}
with open(GOLD) as fh:
    head = fh.readline()
    for line in fh:
        f = line.split()
        OLD[(float(f[0]), float(f[1]))] = float(f[2])
        OLDM[(float(f[0]), float(f[1]))] = f[3]
old_h = np.array([OLD.get((PX[c], PZ[c]), SURF) for c in range(N)])
out_cells = np.nonzero(~IN_D)[0]
setc(out_cells, old_h[out_cells], 100, None, "out")
for c in out_cells:
    MAT[c] = {"P": "P", "G": "G", "S": "S", "D": "D"}.get(OLDM.get((PX[c], PZ[c]), "G"), "G")


# ------------------------------------------------------------------------------------------------- the lagoon
def lagoon_dist_v(x, z):
    dx, dz = F[0] - x, F[1] - z
    r = np.hypot(dx, dz)
    t = np.degrees(np.arctan2(dz, dx))
    d = np.abs(r - LAG["r"])
    a = np.radians(np.where(t > 0, LAG["span"], -LAG["span"]))
    ex, ez = F[0] - LAG["r"] * np.cos(a), F[1] - LAG["r"] * np.sin(a)
    de = np.hypot(x - ex, z - ez)
    return np.where(np.abs(t) <= LAG["span"], d, de)


LD = lagoon_dist_v(PX, PZ)
band = np.nonzero(IN_D & (LD < LAG["half"]))[0]
MAT[band] = "S"
# (the flat district's basin: the floor, the slope up to the water's edge at the sea's level, the sand bank up to the
# plain's -0.2 at its top; the land beyond rises from there)
d_ = LD[band]
lg = np.where(d_ >= LAG["water"], SURF + (SEA - SURF) * (LAG["half"] - d_) / (LAG["half"] - LAG["water"]),
              np.where(d_ >= LAG["floor"], SEA + (LAG["bed"] - SEA) * (LAG["water"] - d_) / (LAG["water"] - LAG["floor"]), LAG["bed"]))
setc(band, lg, 10, "S", "lagoon")
IN_BAND = IN_D & (LD < LAG["half"])

# by the slip lanes (the ring road's exits and merges): the ground as it is within 6 of any of their parts (72's "terrain"
# never writes there)
PLD = json.load(open(sys.argv[4]))
pnames = PLD["owners"]
for p in PLD["parts"]:
    if pnames[p[0]].startswith("Roads.SlipRoads"):
        R = p[6:15]
        sx, sy, sz = p[15], p[16], p[17]
        hx = abs(R[0]) * sx / 2 + abs(R[1]) * sy / 2 + abs(R[2]) * sz / 2
        hz = abs(R[6]) * sx / 2 + abs(R[7]) * sy / 2 + abs(R[8]) * sz / 2
        cs = sub_cells(p[3] - hx - 6, p[3] + hx + 6, p[5] - hz - 6, p[5] + hz + 6)
        cs = cs[(PX[cs] >= p[3] - hx - 6) & (PX[cs] <= p[3] + hx + 6) & (PZ[cs] >= p[5] - hz - 6) & (PZ[cs] <= p[5] + hz + 6) & IN_D[cs]]
        setc(cs, old_h[cs], 99, None, "slip")
        for c in cs:
            MAT[c] = {"P": "P", "G": "G", "S": "S", "D": "D"}.get(OLDM.get((PX[c], PZ[c]), "G"), "G")


# ------------------------------------------------------------------------------------------------- the cutting
def in_cut_band_v(x, z, extra=0.0):
    r = np.hypot(x - F[0], z - F[1])
    return (x < F[0]) & (r >= CUT["r0"]) & (r <= CUT["r1"]) & (np.abs(z - F[1]) < CUT["edge"] + CUT["wall"] + extra)


def in_cut_floor_v(x, z):
    """the cutting's floor: Lagoon Way's deck, its sidewalks and one column (2.5) beyond them, between the radii"""
    r = np.hypot(x - F[0], z - F[1])
    return (x < F[0]) & (r >= CUT["r0"]) & (r <= CUT["r1"]) & (np.abs(z - F[1]) < CUT["edge"] + 2.5)


# ------------------------------------------------------------------------------------------------- what stands: pads, pools, the square
for bd in B["buildings"]:
    # (its pad 3 past its walls: the ground under its edge, between the column middles, is the pad's)
    f = bd["f"]
    fp = rect(bd["c"][0], bd["c"][1], -f[1], f[0], bd["w"] / 2 + 3.0, bd["d"] / 2 + 3.0)
    setc(cells_in(fp), bd["y"], 50, "P", "pad")
for pl in B["pools"]:
    f = pl["f"]
    fp = rect(pl["c"][0], pl["c"][1], -f[1], f[0], pl["w"] / 2 + 1.0, pl["d"] / 2 + 1.0)
    setc(cells_in(fp), pl["y"], 50, "P", "pool")
SQ = B["square"]
SQY = SQ["y"]
c0 = SQ["c"]
disc = [(c0[0] + (SQ["plaza"] + 1) * math.cos(2 * math.pi * k / 48), c0[1] + (SQ["plaza"] + 1) * math.sin(2 * math.pi * k / 48)) for k in range(48)]
setc(cells_in(disc), SQY, 40, "P", "plaza")
bs = SQ["bandshell"]
setc(cells_in(rect(bs["c"][0], bs["c"][1], -bs["f"][1], bs["f"][0], bs["w"] / 2 + 2, bs["d"] / 2 + 2)), SQY, 40, "P", "plaza")
for pth in SQ["paths"]:
    a, b2 = pth["a"], pth["b"]
    t = unit(sub(b2, a))
    nrm = (-t[1], t[0])
    hw = pth["w"] / 2 + 1
    poly = [add(a, mul(nrm, hw)), add(b2, mul(nrm, hw)), add(b2, mul(nrm, -hw)), add(a, mul(nrm, -hw))]
    cs = cells_in(poly)
    L = length(sub(b2, a))
    u = np.clip(((PX[cs] - a[0]) * t[0] + (PZ[cs] - a[1]) * t[1]) / L, 0, 1)
    setc(cs, pth["ya"] + (pth["yb"] - pth["ya"]) * u, 40, "P", "path")


# ------------------------------------------------------------------------------------------------- sidewalks
def walk_top_v(w, x, z):
    """a sidewalk piece's top at plan points: h0 .. h1 along its kerb (z3b_blocks.py split_walk3's rule, within 0.05)"""
    k0, k1 = w["q"][0], w["q"][1]
    L = length(sub(k1, k0))
    if L < 0.1:
        return np.full(np.shape(x), w["h"][0])
    t = unit(sub(k1, k0))
    u = np.clip(((x - k0[0]) * t[0] + (z - k0[1]) * t[1]) / L, 0, 1)
    return w["h"][0] + (w["h"][1] - w["h"][0]) * u


for wi, w in enumerate(B["walks"]):
    cs = cells_in(w["q"])
    if len(cs) == 0:
        continue
    top = walk_top_v(w, PX[cs], PZ[cs])
    if w["bridge"]:
        UB[cs] = np.minimum(UB[cs], top - 2.2)
        continue
    keep = ~IN_BAND[cs]
    if w["street"] != "Axis":
        keep &= ~in_cut_band_v(PX[cs], PZ[cs])
    setc(cs[keep], top[keep] - 1.0, 60, "P", "walk")
    UB[cs[~keep]] = np.minimum(UB[cs[~keep]], top[~keep] - 2.2)
    if w["street"] == "Axis":
        cf = in_cut_floor_v(PX[cs], PZ[cs])
        CUTF[cs[cf]] = True

# ------------------------------------------------------------------------------------------------- decks: their beds
CH = {c["name"]: c for c in Z["chains"]}
STAND = {c["name"]: c for c in S["chains"]}
DECKS = []  # (quad, ya, yb, a, b, chain, s0, s1)
for ch in Z["chains"]:
    p3 = [(p[0], y, p[1]) for p, y in zip(ch["pts"], ch["ys"])]
    _, _, quads = deck(p3, ch["width"] if not ch.get("widths") else max(ch["widths"]), ch.get("trim0"), ch.get("trim1"), ch.get("lowStart", False))
    s = 0.0
    for i, q in enumerate(quads):
        a, b2 = ch["pts"][i], ch["pts"][i + 1]
        L = length(sub(b2, a))
        DECKS.append((q, ch["ys"][i], ch["ys"][i + 1], a, b2, ch["name"], s, s + L))
        s += L
for nm in ("CAv3", "CLink0", "CLink1", "CLink2", "CLink3", "CLink10", "CLink12", "CLink14"):
    c = STAND[nm]
    _, _, quads = deck([(p[0], 0.0, p[2]) for p in c["pts"]], c["width"], c.get("trim0"), c.get("trim1"), c.get("lowStart", False))
    for i, q in enumerate(quads):
        DECKS.append((q, 0.0, 0.0, (c["pts"][i][0], c["pts"][i][2]), (c["pts"][i + 1][0], c["pts"][i + 1][2]), nm, 0.0, 0.0))
spans = {c["name"]: c.get("spans") or [] for c in Z["chains"]}
for q, ya, yb, a, b2, nm, s0, s1 in DECKS:
    cs = cells_in(q)
    if len(cs) == 0:
        continue
    L = length(sub(b2, a))
    t = unit(sub(b2, a))
    u = np.clip(((PX[cs] - a[0]) * t[0] + (PZ[cs] - a[1]) * t[1]) / L, 0, 1) if L > 0 else np.zeros(len(cs))
    y = ya + (yb - ya) * u
    sa = s0 + u * L
    span = IN_BAND[cs].copy()
    for lo, hi, kind in spans.get(nm, []):
        span |= (sa >= lo - 2) & (sa <= hi + 2)
    if CH.get(nm, {}).get("street") == "Lane":
        span |= in_cut_band_v(PX[cs], PZ[cs], 2.0)
    setc(cs[~span], y[~span] - 1.4, 70, "D", "bed")
    UB[cs[span]] = np.minimum(UB[cs[span]], y[span] - 1.8)
    if CH.get(nm, {}).get("street") == "Axis":
        CUTF[cs[in_cut_floor_v(PX[cs], PZ[cs]) & ~span]] = True

# the cutting's extra column each side: the floor's level (the nearest axis sidewalk's ground) carried 2.5 past its edge
ext = np.nonzero(IN_D & in_cut_floor_v(PX, PZ) & ~FIX)[0]
for c in ext:
    # (the axis sidewalk cell nearest across: same x column, toward the middle line)
    i, k = divmod(c, NZ)
    step = 1 if PZ[c] < F[1] else -1
    kk = k
    while 0 <= kk < NZ and not (FIX[idx(i, kk)] and SRC[idx(i, kk)] == "walk"):
        kk += step
        if abs(kk - k) > 3:
            break
    if 0 <= kk < NZ and FIX[idx(i, kk)] and SRC[idx(i, kk)] == "walk":
        setc(np.array([c]), H[idx(i, kk)], 65, "D", "cutext")
        CUTF[c] = True


# ------------------------------------------------------------------------------------------------- the relaxation
def relax():
    free = np.nonzero(~FIX)[0]
    fid = np.full(N, -1, int)
    fid[free] = np.arange(len(free))
    rows, cols, vals = [], [], []
    diag = np.zeros(len(free))
    rhs = np.zeros(len(free))
    ii, kk = np.divmod(free, NZ)
    for di, dk in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        ni, nk = ii + di, kk + dk
        ok = (ni >= 0) & (ni < NX) & (nk >= 0) & (nk < NZ)
        nb = np.where(ok, ni * NZ + nk, 0)
        ok &= CUTF[nb] == CUTF[free]  # (no link across the cutting's edge)
        f_ok = ok & ~FIX[nb]
        x_ok = ok & FIX[nb]
        diag += ok
        rows.append(np.nonzero(f_ok)[0])
        cols.append(fid[nb[f_ok]])
        vals.append(-np.ones(f_ok.sum()))
        rhs += np.where(x_ok, H[nb], 0.0)
    diag = np.maximum(diag, 1e-6)
    r_ = np.concatenate(rows + [np.arange(len(free))])
    c_ = np.concatenate(cols + [np.arange(len(free))])
    v_ = np.concatenate(vals + [diag])
    A = coo_matrix((v_, (r_, c_)), shape=(len(free), len(free))).tocsr()
    sol = spsolve(A, rhs)
    H[free] = sol
    return len(free)


nfree = relax()
# ceilings: no ground over a bridge's underside (fixed at it where the relaxed land would rise into it); a floor: no land
# under -2.5 outside the lagoon (the sea's rule would put water on it); again until none
for it in range(6):
    over = np.nonzero(~FIX & (H > UB))[0]
    low = np.nonzero(~FIX & IN_D & ~IN_BAND & (H < -2.5))[0]
    if len(over) == 0 and len(low) == 0:
        break
    setc(over, UB[over], 30, None, "ceiling")
    setc(low, -2.5, 30, None, "ceiling")
    relax()
G1 = H.copy()


def ground_at(x, z, arr=None):
    """bilinear between the column middles"""
    a = H if arr is None else arr
    fx = (x - X0 - 2) / 4.0
    fz = (z - Z0 - 2) / 4.0
    i0 = int(math.floor(fx))
    k0 = int(math.floor(fz))
    i0 = max(0, min(NX - 2, i0))
    k0 = max(0, min(NZ - 2, k0))
    u, v = min(1.0, max(0.0, fx - i0)), min(1.0, max(0.0, fz - k0))
    h00, h10, h01, h11 = a[idx(i0, k0)], a[idx(i0 + 1, k0)], a[idx(i0, k0 + 1)], a[idx(i0 + 1, k0 + 1)]
    return float(h00 * (1 - u) * (1 - v) + h10 * u * (1 - v) + h01 * (1 - u) * v + h11 * u * v)


# ------------------------------------------------------------------------------------------------- the pavings' surfaces
def inside(poly, p):
    ins = False
    n = len(poly)
    for i in range(n):
        a, b2 = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b2[1] > p[1]):
            x = a[0] + (b2[0] - a[0]) * (p[1] - a[1]) / (b2[1] - a[1])
            if p[0] < x:
                ins = not ins
    return ins


def edge_dist(poly, p):
    return min(seg_dist(p, poly[i], poly[(i + 1) % len(poly)])[0] for i in range(len(poly)))


# THE PAVINGS (courts, yards, car parks) are the ground itself: paved terrain (Cobblestone, Asphalt) over the relaxed
# ground, so a court on the hillside slopes with it and costs no part (the flat district laid them as part triangles at
# 0.6); a sidewalk, a pad, a bed over a cell keep their own. The car parks' bays are painted on that ground (72's "apply"
# finds it by a ray; here its height for the checks and the pictures).
PAVE_MAT = {"court": "C", "yard": "C", "carpark": "A"}
for pv in B["pavings"]:
    cs = cells_in(pv["poly"])
    free_ = cs[~np.isin(SRC[cs], ["walk", "pad", "bed", "pool", "plaza", "path", "cutext"])]
    MAT[free_] = PAVE_MAT.get(pv["kind"], "C")
for bay in B["bays"]:
    bay["ya"] = round(ground_at(bay["a"][0], bay["a"][1]), 3)
    bay["yb"] = round(ground_at(bay["b"][0], bay["b"][1]), 3)
TINS = []

# ------------------------------------------------------------------------------------------------- THE CUTTING's walls and lamps
LANE = next(s for s in Z["streets"] if s["name"] == "Lane")
LANE_Y = max(LANE["ys"])
AX = next(s for s in Z["streets"] if s["name"] == "Axis")
LANE_W = LANE["width"]
WALLS, LAMPS = [], []


def axis_walk_top(x):
    """Lagoon Way's sidewalk top at x (its node height + 0.8; the axis runs along z = F's)"""
    best, by = 1e18, 0.0
    for i in range(len(AX["pts"]) - 1):
        a, b2 = AX["pts"][i], AX["pts"][i + 1]
        d, u = seg_dist((x, F[1]), a, b2)
        if d < best:
            best, by = d, AX["ys"][i] + (AX["ys"][i + 1] - AX["ys"][i]) * u
    return by + 0.8


for side in (-1, 1):
    zf = F[1] + side * CUT["edge"]  # the wall's face (the sidewalk's inner edge)
    zb = F[1] + side * (CUT["edge"] + CUT["wall"])  # its back
    zc = (zf + zb) / 2
    samples = []
    x = F[0] - CUT["r1"]
    while x <= F[0] - CUT["r0"]:
        land = ground_at(x, F[1] + side * (CUT["edge"] + CUT["wall"] + 3.0))
        wt = axis_walk_top(x)
        top = land + 3.2
        # under Pearl Lane's bridge: up to its deck's underside (or its walk's)
        # (the wall's reach under the lane: the lane's middle line where it crosses the wall's line, both faces)
        dl = min(abs(math.hypot(x - F[0], zz - F[1]) - Z["RL"]) for zz in (zf, zb))
        cap = 0
        if dl < LANE_W / 2 + 1.5:
            top, cap = min(top, LANE_Y + TOP - 2 - 0.05), 1
        elif dl < LANE_W / 2 + 8 + 1.5:
            top, cap = min(top, LANE_Y + 0.8 - 2 - 0.05), 2
        samples.append((x, land, wt, top, cap))
        x += 4.0
    # segments between neighbouring samples where the land stands over the sidewalk (and one sample past each end of a
    # run, so the wall reaches where the land meets the floor); a segment whose two ends reach differently under the lane
    # is level at the lower top; runs of up to 4 segments of one kind are one piece (its top straight end to end)
    need = [s[1] - s[2] > 0.3 for s in samples]
    segs = []
    for j in range(len(samples) - 1):
        if not (need[j] or need[j + 1]):
            continue
        sa, sb = samples[j], samples[j + 1]
        ta, tb = sa[3], sb[3]
        if sa[4] != sb[4]:
            ta = tb = min(ta, tb)
        segs.append({"j": j, "xa": sa[0], "xb": sb[0], "ta": ta, "tb": tb, "cap": max(sa[4], sb[4]) if sa[4] != sb[4] else sa[4],
                     "mixed": sa[4] != sb[4], "bot": min(sa[2], sb[2]) - 2.2, "land": (sa[1], sb[1]), "walk": (sa[2], sb[2])})
    k = 0
    while k < len(segs):
        grp = [segs[k]]
        while (not grp[0]["mixed"] and k + len(grp) < len(segs) and len(grp) < 4 and segs[k + len(grp)]["j"] == grp[-1]["j"] + 1
               and not segs[k + len(grp)]["mixed"] and segs[k + len(grp)]["cap"] == grp[0]["cap"]):
            grp.append(segs[k + len(grp)])
        a, b2 = grp[0], grp[-1]
        bot = min(g["bot"] for g in grp)
        WALLS.append({"side": side, "a": [a["xa"], a["ta"], zc], "b": [b2["xb"], b2["tb"], zc], "thick": CUT["wall"],
                      "height": max(a["ta"], b2["tb"]) - bot, "face": zf, "cap": a["cap"],
                      "land": [round(min(min(g["land"]) for g in grp), 2), round(max(max(g["land"]) for g in grp), 2)],
                      "walk": [round(min(min(g["walk"]) for g in grp), 2), round(max(max(g["walk"]) for g in grp), 2)]})
        k += len(grp)
    # the underpass lamps: on the wall's face under the bridge, 8 either side of the lane's middle, 14 over the floor
    xl = F[0] - math.sqrt(max(0.0, Z["RL"] ** 2 - (zf - F[1]) ** 2))
    for dx in (-8.0, 8.0):
        LAMPS.append({"p": [xl + dx, axis_walk_top(xl + dx) + 13.0, zf - side * 0.3], "face": [0.0, 0.0, -side]})

# ------------------------------------------------------------------------------------------------- every sidewalk's thickness
TH = []
thick_n, thick_max = 0, 0.0
for w in B["walks"]:
    if w["bridge"]:
        TH.append(2.0)
        continue
    q = w["q"]
    # (its inner edge, where its lot meets it: the ground there under its bottom shows a gap; its kerb side meets the deck)
    l1, l0 = q[2], q[3]
    pts_ = [lerp(l0, l1, u) for u in (0.0, 0.25, 0.5, 0.75, 1.0)]
    th = 2.0
    for p in pts_:
        top = float(walk_top_v(w, np.array(p[0]), np.array(p[1])))
        th = max(th, top - ground_at(p[0], p[1]) + 0.3)
    th = round(th, 2)
    TH.append(th)
    if th > 2.0:
        thick_n += 1
        thick_max = max(thick_max, th)

# ------------------------------------------------------------------------------------------------- steep banks are rock
# (between two pads at other levels close together, the relaxed ground is a bank steeper than 0.8 : 1: rock, not grass)
ROCKS = 0
for di, dk in ((1, 0), (0, 1), (-1, 0), (0, -1)):
    a_ = np.arange(N)
    i_, k_ = np.divmod(a_, NZ)
    ok = (i_ + di >= 0) & (i_ + di < NX) & (k_ + dk >= 0) & (k_ + dk < NZ)
    b_ = np.where(ok, (i_ + di) * NZ + (k_ + dk), 0)
    st_ = ok & IN_D & ~FIX & (CUTF[a_] == CUTF[b_]) & (np.abs(H[a_] - H[b_]) / 4.0 > 0.8) & ~IN_BAND
    ROCKS += int((st_ & (MAT != "R")).sum())
    MAT[st_] = "R"

# ------------------------------------------------------------------------------------------------- what to look at
# the steepest bare ground (lawn, sand: no part over it) between two neighbouring columns, the cutting's edge apart
bare = IN_D & np.isin(MAT, ["G", "S", "C", "A", "R"]) & ~FIX
steep = []
for di, dk in ((1, 0), (0, 1)):
    a_ = np.arange(N)
    i_, k_ = np.divmod(a_, NZ)
    ok = (i_ + di < NX) & (k_ + dk < NZ)
    b_ = np.where(ok, (i_ + di) * NZ + (k_ + dk), 0)
    ok &= (bare[a_] | bare[b_]) & (CUTF[a_] == CUTF[b_]) & IN_D[a_] & IN_D[b_]
    sl = np.where(ok, np.abs(H[a_] - H[b_]) / 4.0, 0.0)
    for c in np.argsort(-sl)[:8]:
        steep.append((float(sl[c]), float(PX[c]), float(PZ[c])))
steep.sort(reverse=True)
slopes = []
for di, dk in ((1, 0), (0, 1)):
    a_ = np.arange(N)
    i_, k_ = np.divmod(a_, NZ)
    ok = (i_ + di < NX) & (k_ + dk < NZ)
    b_ = np.where(ok, (i_ + di) * NZ + (k_ + dk), 0)
    ok &= bare[a_] & bare[b_]
    slopes.append(np.abs(H[a_] - H[b_])[ok] / 4.0)
slopes = np.concatenate(slopes)
res = {
    "box": [X0, X1, Z0, Z1], "nx": NX, "nz": NZ,
    "h": [round(float(v), 2) for v in H], "mat": "".join(MAT.tolist()), "in": "".join("1" if v else "0" for v in IN_D),
    "src": "".join({"": ".", "walk": "w", "pad": "p", "pool": "p", "bed": "b", "plaza": "q", "path": "q", "lagoon": "l", "cutext": "x",
                    "ceiling": "c", "out": "o", "slip": "s"}.get(s, "?") for s in SRC.tolist()),
    "cutf": "".join("1" if v else "0" for v in CUTF), "rocks": ROCKS,
    "tins": TINS, "bays": [[b["a"][0], b["ya"], b["a"][1], b["b"][0], b["yb"], b["b"][1]] for b in B["bays"]],
    "walls": WALLS, "lamps": LAMPS, "walk_th": TH,
    "stats": {"free": int(nfree), "fixed": int(FIX.sum()), "thick_walks": thick_n, "thick_max": thick_max,
              "bare_slope_p50": float(np.percentile(slopes, 50)), "bare_slope_p99": float(np.percentile(slopes, 99)),
              "bare_slope_max": float(slopes.max()), "steep": steep[:12],
              "h_min": float(H[IN_D].min()), "h_max": float(H[IN_D].max())},
}
with open(os.path.join(OUT, "z3b_ground.json"), "w") as fh:
    json.dump(res, fh)
st = res["stats"]
print("grid %d x %d = %d columns, %d in the district; fixed %d, relaxed %d" % (NX, NZ, N, int(IN_D.sum()), st["fixed"], st["free"]))
print("ground inside: %.2f .. %.2f" % (st["h_min"], st["h_max"]))
print("bare ground slopes: median %.1f %%, 99 %% %.1f %%, the steepest %.1f %%" % (100 * st["bare_slope_p50"], 100 * st["bare_slope_p99"], 100 * st["bare_slope_max"]))
for s in steep[:8]:
    c = idx(int((s[1] - X0 - 2) // 4), int((s[2] - Z0 - 2) // 4))
    i, k = divmod(c, NZ)
    near = []
    for di in (-2, -1, 0, 1, 2):
        for dk in (-2, -1, 0, 1, 2):
            if 0 <= i + di < NX and 0 <= k + dk < NZ:
                cc = idx(i + di, k + dk)
                near.append("%s%.1f" % (SRC[cc][:4] or "-", H[cc]))
    print("   %.0f %% at (%.0f, %.0f): %s" % (100 * s[0], s[1], s[2], " ".join(near)))
print("pavings: paved terrain (Cobblestone, Asphalt): %d columns; steep banks of rock: %d columns" % (int(np.isin(MAT, ["C", "A"]).sum()), int((MAT == "R").sum())))
print("cutting walls: %d pieces (%s); lamps %d" % (len(WALLS), ", ".join("side %d: %.0f .. %.0f, top %.1f .. %.1f" % (
    s, min(w["a"][0] for w in WALLS if w["side"] == s), max(w["b"][0] for w in WALLS if w["side"] == s), min(min(w["a"][1], w["b"][1]) for w in WALLS if w["side"] == s),
    max(max(w["a"][1], w["b"][1]) for w in WALLS if w["side"] == s)) for s in (-1, 1) if any(w["side"] == s for w in WALLS)), len(LAMPS)))
print("sidewalks thicker than 2 (their lot falls away): %d, the thickest %.2f" % (thick_n, thick_max))
for wi in sorted(range(len(TH)), key=lambda i: -TH[i])[:12]:
    w = B["walks"][wi]
    m = lerp(w["q"][2], w["q"][3], 0.5)
    print("   %.2f thick: %s's walk of %s at (%.0f, %.0f), top %.1f .. %.1f, the ground at its inner edge %.1f" % (
        TH[wi], w["street"], w["block"], m[0], m[1], w["h"][0], w["h"][1], ground_at(m[0], m[1])))
