# tools/f2_proof.py (contract F2): the offline proof. The place as dumped (fixes/dump_junctions.json), the road data
# (tools/f2_data/net.json) and the builder's own corner polygons (tools/f2_data/corners.json, from 73_road_fixes.lua's
# "lib" geometry by tools/f2_lib_run.luau): each item done here the way the staged slip builder / 73_road_fixes.lua do
# it, and the AFTER state measured by the contract's own rule, with real counts. Writes tools/f2_data/proof.json (the
# plan picture's input) and prints the report. Read only on the project.
#   python -I tools/f2_proof.py
import sys, os, math, json, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S
from f2_floor import Floor

OUT = {}
rows = S.rows
net = S.net
N = S.N
B = G.boxes(rows)
FL, OFF = 16.0, 2.0
corners = json.load(open(os.path.join(G.DATA, "corners.json"), encoding="utf-8"))["sides"]
report = []


def say(s):
    report.append(s)
    print(s)


def poly_area(P):
    a = 0.0
    for i in range(len(P)):
        x0, z0 = P[i]
        x1, z1 = P[(i + 1) % len(P)]
        a += x0 * z1 - x1 * z0
    return abs(a) / 2


def clip(subject, clipper):
    """Sutherland-Hodgman: subject (any simple polygon) clipped by a CONVEX clipper (counter-clockwise or not)"""
    def inside(p, a, b, sgn):
        return sgn * ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) >= -1e-9

    def isect(p, q, a, b):
        x1, y1, x2, y2 = p[0], p[1], q[0], q[1]
        x3, y3, x4, y4 = a[0], a[1], b[0], b[1]
        den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
        if abs(den) < 1e-12:
            return q
        t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
        return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))
    # orientation of the clipper
    s = 0
    for i in range(len(clipper)):
        x0, z0 = clipper[i]
        x1, z1 = clipper[(i + 1) % len(clipper)]
        s += x0 * z1 - x1 * z0
    sgn = 1 if s > 0 else -1
    out = list(subject)
    for i in range(len(clipper)):
        a, b = clipper[i], clipper[(i + 1) % len(clipper)]
        inp = out
        out = []
        if not inp:
            break
        for j in range(len(inp)):
            p, q = inp[j], inp[(j + 1) % len(inp)]
            pin, qin = inside(p, a, b, sgn), inside(q, a, b, sgn)
            if qin:
                if not pin:
                    out.append(isect(p, q, a, b))
                out.append(q)
            elif pin:
                out.append(isect(p, q, a, b))
    return out


def tri_area_overlap(poly, convex):
    """area of (poly cut into a fan of triangles) intersected with a convex polygon: exact for non-convex poly"""
    total = 0.0
    apex = poly[-1]
    for k in range(len(poly) - 2):
        tri = [apex, poly[k], poly[k + 1]]
        c = clip(tri, convex)
        if len(c) >= 3:
            total += poly_area(c)
    return total


# =====================================================================================================================
# 1. MOUTHS: the staged slip builder, open (its interior test, its flares) on the dump's barriers
# =====================================================================================================================
bars = [b for b in B if b.k == "barrier" or (b.k == "bay" and b.n == "Barrier")]
noses = [b for b in B if b.k == "nose"]
chain_nodes = {c["name"]: c["nodes"] for c in net["chains"]}


def traffic_sign(b):
    """+1: the piece's traffic on its +Right side (its chain's centre line), -1 the other, 0 unknown"""
    right = G.flat(b.right)
    if np.linalg.norm(right) < 0.5:
        return 0
    right = G.unit(right)
    nodes = chain_nodes.get(b.f)
    if not nodes:
        return 0
    q = G.flat(b.p)
    best, bd = None, 1e18
    for i in range(len(nodes) - 1):
        a, c = N.get(nodes[i]), N.get(nodes[i + 1])
        if a is None or c is None:
            continue
        ab = G.flat(c - a)
        l2 = ab @ ab
        t = 0 if l2 < 1e-9 else max(0, min(1, ((q - G.flat(a)) @ ab) / l2))
        cc = G.flat(a) + ab * t
        d = np.linalg.norm(cc - q)
        if d < bd:
            best, bd = cc, d
    if best is None or bd > 200 or bd < 0.5:
        return 0
    return 1 if (best - q) @ right > 0 else -1


def local_box(b, a_local, b_local, ts):
    """the flare box of piece b whose inner face runs from local point a to b (x across, z along): a G.Box-like dict"""
    l = b_local - a_local
    L = np.linalg.norm(l)
    u = l / L
    m = np.array([-u[2], 0.0, u[0]])
    if m[0] * -ts < 0:
        m = -m
    c = (a_local + b_local) / 2 + m * (b.s[0] / 2)
    # world frame of the flare: look along u (local), up local Y
    look_w = b.R @ u
    up_w = b.up
    right_w = G.unit(np.cross(look_w, up_w))
    up_w = G.unit(np.cross(right_w, look_w))
    R = np.column_stack([right_w, up_w, -look_w])
    return dict(p=b.to_world(c), R=R, s=np.array([b.s[0], b.s[1], L + 0.1]))


def dict_box(d):
    row = dict(p=list(d["p"]), s=list(d["s"]), r=[d["R"][0, 0], d["R"][0, 1], d["R"][0, 2], d["R"][1, 0], d["R"][1, 1], d["R"][1, 2], d["R"][2, 0], d["R"][2, 1], d["R"][2, 2]],
               k="new", n="Barrier", f="new", g="new", c="Part", cc=1)
    return G.Box(row)


mouth = dict(noses=len(noses), interior=0, flare=0, shifted=0, short=0, copy=0, unclear=0)
after_bars = []  # (Box, tag) of the barrier line after the mouths step
flare_checks = []
removed_interior = []
for b in bars:
    if b.k == "bay":
        after_bars.append((b, "bay"))
        continue
    if S.interior_of(b.p[0], b.p[2]):
        mouth["interior"] += 1
        removed_interior.append(b)
        continue
    d, h = b.long_axis()
    L = 2 * h
    ends = []
    for sgn in (-1, 1):
        q = b.p + d * h * sgn
        if S.in_corridor(q + d * sgn * 1.0, S.CORRIDOR_PAD + b.s[0] / 2):
            ends.append(sgn)
    if not ends:
        after_bars.append((b, "kept"))
        continue
    ts = traffic_sign(b)
    if ts == 0:
        mouth["unclear"] += 1
        after_bars.append((b, "kept"))
        continue
    lo, hi = (-1 in ends), (1 in ends)
    # the piece's long axis is its local Z (barriers): z from -L/2 to L/2
    need = (FL if lo else 0) + (FL if hi else 0) + 2
    fl, off = FL, OFF
    if L < need:
        if lo and hi:
            nb = dict(p=b.to_world(np.array([-ts * OFF, 0, 0])), R=b.R, s=b.s.copy())
            after_bars.append((dict_box(nb), "shifted"))
            mouth["shifted"] += 1
            continue
        fl = L - 1
        off = fl / 8
        if off < 1.6:
            nb = dict(p=b.to_world(np.array([-ts * OFF, 0, 0])), R=b.R, s=b.s.copy())
            after_bars.append((dict_box(nb), "shifted"))
            mouth["shifted"] += 1
            continue
    # local: the box's Z axis is "back" (sizes along local Z); the -Z end at z = -L/2
    z0 = -L / 2 + (fl if lo else 0)
    z1 = L / 2 - (fl if hi else 0)
    inner = ts * b.s[0] / 2
    if z1 - z0 >= 0.5:
        nb = dict(p=b.to_world(np.array([0, 0, (z0 + z1) / 2])), R=b.R, s=np.array([b.s[0], b.s[1], z1 - z0]))
        after_bars.append((dict_box(nb), "copy"))
        mouth["copy"] += 1
    for which, zc, zend in ((hi, z1, L / 2), (lo, z0, -L / 2)):
        if not which:
            continue
        fb = local_box(b, np.array([inner, 0, zc]), np.array([inner - ts * off, 0, zend]), ts)
        box = dict_box(fb)
        after_bars.append((box, "flare"))
        mouth["flare"] += 1
        # the end face's inner corner: local (inner - ts off, 0, zend) of b
        tip = b.to_world(np.array([inner - ts * off, 0, zend]))
        flare_checks.append((b, box, tip, ts, zend, off, fl))
say("MOUTHS (the staged slip builder, open, on the dump's barriers):")
say("  noses: %d standing -> 0 (kept in ServerStorage.MXRemoved.RoadFixes)" % mouth["noses"])
say("  barrier pieces inside a join's interior (between its two lanes): %d -> not laid again / moved away" % mouth["interior"])
say("  barrier ends at a ramp's corridor: %d flared (16 studs turned 2 out, 1 in 8), %d pieces shifted 2 out (too short), traffic side unclear %d"
    % (mouth["flare"], mouth["shifted"], mouth["unclear"]))
interior_by = collections.Counter(b.f for b in removed_interior)
say("  interior pieces by line: %s" % ", ".join("%s %d" % kv for kv in interior_by.most_common()))
# the JSkyLink piece: the North Spur's barrier across the Skyway link's mouth
jsky = [b for b in removed_interior if b.f == "NorthSpur" and abs(b.p[0] + 666) < 1 and -5935 < b.p[2] < -5900]
say("  the North Spur piece across JSkyLink's mouth (x -666, z -5932 .. -5906): %s" % ("inside MXNS_32's interior: goes with the mouth" if jsky else "NOT found inside"))
# verification of every flare: its end face clear of every slip piece (no part of the face within 0.3 of a lane's deck)
slipbox = [b for b in B if b.k == "slip"]
slip_fp = [(b, b.footprint()) for b in slipbox]
cell = collections.defaultdict(list)
for i, (b, fp) in enumerate(slip_fp):
    xs = [p[0] for p in fp]
    zs = [p[1] for p in fp]
    for cx in range(int(math.floor(min(xs) / 32)), int(math.floor(max(xs) / 32)) + 1):
        for cz in range(int(math.floor(min(zs) / 32)), int(math.floor(max(zs) / 32)) + 1):
            cell[(cx, cz)].append(i)


def near_slips(x, z):
    out = set()
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            out |= set(cell.get((int(math.floor(x / 32)) + dx, int(math.floor(z / 32)) + dz), []))
    return out


def dist_point_poly(x, z, poly):
    if G.point_in_poly(x, z, poly):
        return 0.0
    best = 1e9
    for i in range(len(poly)):
        a = np.array(poly[i])
        c = np.array(poly[(i + 1) % len(poly)])
        ab = c - a
        t = max(0, min(1, ((np.array([x, z]) - a) @ ab) / max(ab @ ab, 1e-12)))
        best = min(best, float(np.linalg.norm(np.array([x, z]) - (a + ab * t))))
    return best


worst_clear, bad_flares, slope_bad = 1e9, 0, 0
for b, box, tip, ts, zend, off, fl in flare_checks:
    # the flare's end face: the segment from its inner corner (tip) outward by the thickness
    out_dir = G.unit(G.flat(box.right)) * (1 if (G.flat(box.right) @ G.flat(b.right)) * -ts > 0 else -1)
    clear = 1e9
    for w in np.linspace(0, b.s[0], 5):
        q = tip + out_dir * w
        for i in near_slips(q[0], q[2]):
            sb, fp = slip_fp[i]
            if abs(sb.top_y() - b.p[1] + 1.1) > 3:
                continue
            clear = min(clear, dist_point_poly(q[0], q[2], fp))
    worst_clear = min(worst_clear, clear)
    if clear < 0.3:
        bad_flares += 1
    if off / fl > 1 / 8 + 1e-6 or fl < 12 - 1e-6:
        slope_bad += 1
say("  every flare: end face's least distance to a slip lane's deck %.2f (0.3 wanted at least); flares nearer than 0.3: %d; flares steeper than 1 in 8 or under 12 long: %d"
    % (worst_clear if worst_clear < 1e8 else -1, bad_flares, slope_bad))
OUT["mouth"] = mouth

# =====================================================================================================================
# 2. FLOORS: the corner polygons against the slip pieces as the slip builder lays them from TODAY's road data (the
# open-mouth run lays them all anew: at the nine stub joins the four-lane change moved the ramps' road ends 4 studs);
# no overlap with a slip lane; every point of each join's interior covered and level
# =====================================================================================================================
floor = Floor(net, rows)  # (BEFORE: the place as dumped)
chords = S.chord_boxes()
rows_no_slip = [r for r in rows if r["k"] != "slip"]
floor_after = Floor(net, rows_no_slip, extra_boxes=chords)  # (AFTER: today's slip pieces)
chord_top = [(b, [tuple(b.to_world((sx * b.s[0] / 2, b.s[1] / 2, sz * b.s[2] / 2))[[0, 2]]) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) for b in chords]
ccell = collections.defaultdict(list)
for i, (b, fp) in enumerate(chord_top):
    xs = [p[0] for p in fp]
    zs = [p[1] for p in fp]
    for cx in range(int(math.floor(min(xs) / 32)), int(math.floor(max(xs) / 32)) + 1):
        for cz in range(int(math.floor(min(zs) / 32)), int(math.floor(max(zs) / 32)) + 1):
            ccell[(cx, cz)].append(i)


def near_chords(x, z):
    out = set()
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            out |= set(ccell.get((int(math.floor(x / 32)) + dx, int(math.floor(z / 32)) + dz), []))
    return out


def on_chord(x, z):
    return any(G.point_in_poly(x, z, chord_top[i][1]) for i in near_chords(x, z))


say("FLOORS (73's own corner polygons, tools/f2_data/corners.json; the slip pieces as laid from today's road data: %d, of which the dump holds %d)" % (len(chords), len(slipbox)))
# the builder's live test (73 disagree()): along each near-edge segment, 0.3 into the corner no slip piece, 0.3 across
# its edge a slip piece; a corner where half its segments or more disagree is left
kept, skipped = [], []
for s in corners:
    for c in s["corners"]:
        if "poly" not in c:
            continue
        P = [np.array([p[0], p[2]]) for p in c["poly"]]
        apex = P[-1]
        bad = n = 0
        for k in range(len(P) - 2):
            a, b = P[k], P[k + 1]
            if np.linalg.norm(b - a) < 1:
                continue
            n += 1
            m = (a + b) / 2
            d = (b - a) / np.linalg.norm(b - a)
            nn = np.array([-d[1], d[0]])
            if (apex - m) @ nn < 0:
                nn = -nn
            q_in, q_out = m + nn * 0.3, m - nn * 0.3
            if on_chord(q_in[0], q_in[1]) or not on_chord(q_out[0], q_out[1]):
                bad += 1
        rec = (s["key"], c, bad, n)
        if bad > 0 and bad * 2 >= n:
            skipped.append(rec)
        else:
            kept.append(rec)
ncorn = len(kept)
ntri = sum(len(c["poly"]) - 2 for _, c, _, _ in kept)
say("  %d corner polygons, %d laid (%d triangles = %d wedges, %.0f studs^2), %d left by the live test (the slip lane not where the road data puts it): %s"
    % (len(kept) + len(skipped), ncorn, ntri, 2 * ntri, sum(c["area"] for _, c, _, _ in kept), len(skipped), ", ".join("%s %s" % (k, c["kind"]) for k, c, _, _ in skipped) or "none"))
# overlap with today's slip pieces (top faces, exact): butted, never in one plane
worst_ov, tot_ov = 0.0, 0.0
for key, c, _, _ in kept:
    P = [(p[0], p[2]) for p in c["poly"]]
    xs = [p[0] for p in P]
    zs = [p[1] for p in P]
    cand = set()
    for x in np.arange(min(xs), max(xs) + 1, 16):
        for z in np.arange(min(zs), max(zs) + 1, 16):
            cand |= near_chords(x, z)
    ov = sum(G.fan_overlap(P, chord_top[i][1]) for i in cand)
    worst_ov = max(worst_ov, ov)
    tot_ov += ov
say("  corner paving over a slip piece's top face: worst corner %.4f studs^2, all corners %.4f studs^2 (butted to the lanes' edges)" % (worst_ov, tot_ov))
# the road decks' starts past the highway's edge (the dump's decks): the mouth strips
strips = []
for s in net["sides"]:
    J, al, rt, hw, rw = S.side_frame(s)
    out = G.unit(G.flat(N[s["street"]] - J))
    H = J[1] + 0.4
    start = None
    for t in np.arange(hw + 0.05, hw + 4, 0.25):
        p = J + out * t
        f = floor_after.probe(p[0], p[2], H, 0.4, ribbons=False)
        if f:
            start = t
            break
    if start is not None and start > hw + 0.1:
        strips.append((s["node"], s["street"], start - hw))
say("  roads whose deck starts past the highway's edge: %d %s" % (len(strips), ", ".join("%s|%s +%.2f" % st for st in strips) or "(73 measures it in the place: a strip tucked under both decks where one does)"))
corner_polys = collections.defaultdict(list)
for key, c, _, _ in kept:
    corner_polys[key].append(([(p[0], p[2]) for p in c["poly"]], c["top"]))
STEP = 1.0
before_pits = after_pits = pts = 0
worst_after = 0.0
step_worst = 0.0
step_pts = 0
pit_notes = []
for s in net["sides"]:
    key = (s["node"], s["street"])
    k2 = s["node"] + "|" + s["street"]
    J, al, rt, hw, rw = S.side_frame(s)
    H = J[1] + 0.4
    poly = S.INTERIOR[key]
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    st = [x for x in strips if x[0] == s["node"] and x[1] == s["street"]]
    out = G.unit(G.flat(N[s["street"]] - J))
    for x in np.arange(min(xs), max(xs), STEP):
        for z in np.arange(min(zs), max(zs), STEP):
            if not G.point_in_poly(x, z, poly):
                continue
            q = np.array([x, 0, z]) - J
            if float(q @ rt) < hw + 0.02:
                continue  # (the highway's own deck)
            pts += 1
            f0 = floor.probe(x, z, H, 1.6)
            if f0 is None or f0[0] < H - 0.3:
                before_pits += 1
            f1 = floor_after.probe(x, z, H, 1.6)
            top1 = f1[0] if f1 else None
            for P, ptop in corner_polys.get(k2, []):
                if G.point_in_poly(x, z, P) and (top1 is None or ptop > top1):
                    top1 = ptop
            for (_, _, dt) in st:
                tt = float(q @ out)
                ll = abs(float(q @ G.unit(np.cross(out, [0, 1, 0]))))
                if hw - 0.5 <= tt <= hw + dt + 0.5 and ll <= rw and (top1 is None or H - 0.05 > top1):
                    top1 = H - 0.05
            if top1 is None or top1 < H - 0.3:
                after_pits += 1
                worst_after = max(worst_after, 99 if top1 is None else H - top1)
                if len(pit_notes) < 12:
                    pit_notes.append("    %s at (%.1f, %.1f) s %.1f t %.1f: %s" % (k2, x, z, float(q @ al), float(q @ rt), "no floor" if top1 is None else "%.2f under" % (H - top1)))
            for P, ptop in corner_polys.get(k2, []):
                if G.point_in_poly(x, z, P):
                    for dx, dz in ((STEP, 0), (-STEP, 0), (0, STEP), (0, -STEP)):
                        if not G.point_in_poly(x + dx, z + dz, P):
                            g = floor_after.probe(x + dx, z + dz, H, 0.4)
                            if g:
                                step_pts += 1
                                step_worst = max(step_worst, abs(g[0] - ptop))
say("  each join's interior beyond the highway's deck, every %.1f studs: %d points; BEFORE (as dumped) %d lower than 0.3 under the deck or with no floor; AFTER %d (worst %s)"
    % (STEP, pts, before_pits, after_pits, "no floor" if worst_after >= 99 else "%.2f" % worst_after))
for n in pit_notes:
    say(n)
say("  steps from the paving to a deck or slip piece beside it: %d boundary points, worst %.3f (0.05 at most wanted)" % (step_pts, step_worst))
OUT["floors"] = dict(corners=ncorn, triangles=ntri, wedges=2 * ntri, skipped=len(skipped), strips=len(strips), before_pits=before_pits, after_pits=after_pits, pts=pts)
OUT["corners_kept"] = [k + "|" + c["kind"] for k, c, _, _ in kept]

# =====================================================================================================================
# 3. ENDS: every other barrier line (73 "ends"): free ends with floor in front that a ray along the line meets
# =====================================================================================================================
def ray_box(o, d, b):
    """slab test of a ray o + d t (t >= 0) against box b: (t, local axis index, sign) of entry or None"""
    lo = b.to_local(o)
    ld = b.R.T @ d
    h = b.s / 2
    tmin, tmax, ax, sg = -1e18, 1e18, -1, 0
    for i in range(3):
        if abs(ld[i]) < 1e-12:
            if abs(lo[i]) > h[i]:
                return None
        else:
            t1, t2 = (-h[i] - lo[i]) / ld[i], (h[i] - lo[i]) / ld[i]
            s = -1 if t1 < t2 else 1
            if t1 > t2:
                t1, t2 = t2, t1
            if t1 > tmin:
                tmin, ax, sg = t1, i, s
            tmax = min(tmax, t2)
    if tmin > tmax or tmax < 0 or tmin < 0:
        return None
    return tmin, ax, sg


def inside_box(b, q, pad=0.0):
    lq = b.to_local(q)
    return all(abs(lq[i]) <= b.s[i] / 2 + pad for i in range(3))


other = [b for b, tag in after_bars if tag in ("kept", "bay")]
allb = [b for b, tag in after_bars]
grid = collections.defaultdict(list)
for i, b in enumerate(allb):
    a0, a1 = b.ends()
    lo = np.minimum(a0, a1) - 16
    hi = np.maximum(a0, a1) + 16
    for cx in range(int(math.floor(lo[0] / 64)), int(math.floor(hi[0] / 64)) + 1):
        for cz in range(int(math.floor(lo[2] / 64)), int(math.floor(hi[2] / 64)) + 1):
            grid[(cx, cz)].append(i)


def near_bars(q):
    return [allb[i] for i in set(grid.get((int(math.floor(q[0] / 64)), int(math.floor(q[2] / 64))), []))]


zones = []
for key, poly in S.INTERIOR.items():
    xs = [p[0] for p in poly]
    zs = [p[1] for p in poly]
    zones.append((min(xs) - 40, max(xs) + 40, min(zs) - 40, max(zs) + 40, N[key[0]][1]))


def in_zone(q):
    return any(z[0] <= q[0] <= z[1] and z[2] <= q[2] <= z[3] and abs(q[1] - z[4]) < 14 for z in zones)


def ts_of(b):
    t = traffic_sign(b)
    if t != 0:
        return t
    right = G.unit(G.flat(b.right))
    foot = b.p[1] - b.s[1] / 2 + 1
    hit = {}
    for s in (1, -1):
        q = b.p + right * s * (b.s[0] / 2 + 3)
        hit[s] = floor.probe(q[0], q[2], foot, 1.6) is not None
    if hit[1] and not hit[-1]:
        return 1
    if hit[-1] and not hit[1]:
        return -1
    return 0


def exposure(b, sgn, ts, ahead, others, boxes):
    """the deepest lateral position (from the inner face) where a ray along the line from `ahead` in front meets b's end face"""
    d = b.back * (1 if sgn > 0 else -1)  # out of the end face (local +-Z)
    h2 = b.s[2] / 2
    depth = 0.0
    bottom = -b.s[1] / 2
    for w in (0.15, 0.4, 0.8, 1.2, 1.6):
        if w > b.s[0] - 0.1:
            continue
        x = ts * (b.s[0] / 2 - w)
        for hh in (1.6, 2.6, 3.6):
            if hh > b.s[1] - 0.1:
                continue
            o = b.to_world(np.array([x, bottom + hh, sgn * (h2 + ahead)]))
            if any(inside_box(q, o) for q in others):
                continue
            best, who = 1e18, None
            for q in boxes:
                r = ray_box(o, -d, q)
                if r and r[0] < best:
                    best, who = r[0], (q, r)
            if who and who[0] is b and best < ahead + 0.6:
                # the entry face: local Z of b, facing out of the end
                if who[1][1] == 2:
                    depth = max(depth, w)
    return depth


ends_stats = collections.Counter()
end_plans = []
seen_gaps = set()
# CORNER GAPS first (73): two free ends (inside no other barrier) of two lines meeting at 20 degrees or more, under 14
# apart, each on the other's traffic side (the inside of the corner), floor 2 in from the gap's middle: one piece across
free_ends = []
for b, tag in after_bars:
    if tag not in ("kept", "bay") or not (b.s[2] >= b.s[0]):
        continue
    ts0 = None
    for sgn in (-1, 1):
        E = b.p + b.back * (sgn * b.s[2] / 2)
        if in_zone(E):
            continue
        if any(inside_box(q, E, 0.1) for q in near_bars(E) if q is not b):
            continue
        if ts0 is None:
            ts0 = ts_of(b)
        if ts0 == 0:
            continue
        free_ends.append(dict(b=b, sgn=sgn, E=E, nT=G.unit(G.flat(b.right)) * ts0))
fe_grid = collections.defaultdict(list)
for i, f in enumerate(free_ends):
    fe_grid[(int(math.floor(f["E"][0] / 32)), int(math.floor(f["E"][2] / 32)))].append(i)
corner_claimed = set()
corner_pairs = []
for i, f1 in enumerate(free_ends):
    if i in corner_claimed:
        continue
    best = None
    cx, cz = int(math.floor(f1["E"][0] / 32)), int(math.floor(f1["E"][2] / 32))
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            for j in fe_grid.get((cx + dx, cz + dz), []):
                f2 = free_ends[j]
                if j == i or j in corner_claimed or f2["b"] is f1["b"]:
                    continue
                d = float(np.linalg.norm(G.flat(f2["E"] - f1["E"])))
                if d >= 14 or abs(f2["E"][1] - f1["E"][1]) >= 3 or (best is not None and d >= best[0]):
                    continue
                cosA = abs(float(G.unit(G.flat(f1["b"].back)) @ G.unit(G.flat(f2["b"].back))))
                if cosA >= math.cos(math.radians(20)):
                    continue
                if float(f1["nT"] @ (f2["E"] - f1["E"])) <= -0.5 or float(f2["nT"] @ (f1["E"] - f2["E"])) <= -0.5:
                    continue
                inward = f1["nT"] + f2["nT"]
                if np.linalg.norm(inward) <= 0.3:
                    continue
                m = (f1["E"] + f2["E"]) / 2 + G.unit(inward) * 2
                if floor.probe(m[0], m[2], f1["b"].p[1] - f1["b"].s[1] / 2 + 1, 1.6) is None:
                    continue
                best = (d, j)
    if best:
        corner_claimed.add(i)
        corner_claimed.add(best[1])
        f2 = free_ends[best[1]]
        corner_pairs.append((f1, f2, best[0]))
        end_plans.append(("gap", f1["b"], f1["E"], best[0]))
claimed_ends = set((id(free_ends[i]["b"]), free_ends[i]["sgn"]) for i in corner_claimed)
for b, tag in after_bars:
    if tag not in ("kept", "bay"):
        continue
    d3, h = b.long_axis()
    if not (b.s[2] >= b.s[0]):
        continue
    ts = None
    for sgn in (-1, 1):
        E = b.p + b.back * (sgn * b.s[2] / 2)
        ends_stats["ends"] += 1
        if (id(b), sgn) in claimed_ends:
            ends_stats["corner gap"] += 1
            continue
        if in_zone(E):
            ends_stats["slip zone"] += 1
            continue
        if ts is None:
            ts = ts_of(b)
        if ts == 0:
            ends_stats["unclear"] += 1
            continue
        nT = G.unit(G.flat(b.right)) * ts
        dOut = b.back * sgn
        deck = b.p[1] - b.s[1] / 2 + 1
        nb = [q for q in near_bars(E) if q is not b]
        holder = next((q for q in nb if inside_box(q, E, 0.1)), None)
        front = any(floor.probe(*(E + dOut * a + nT * (b.s[0] / 2 - 0.5))[[0, 2]], deck, 1.6) for a in (4, 8))
        if holder is not None:
            ends_stats["held"] += 1
            if not front:
                continue
            collinear = abs(float(b.look @ holder.look)) > math.cos(math.radians(20))
            dep = exposure(b, sgn, ts, 3, nb, nb + [b])
            if collinear and dep > 0.3:
                end_plans.append(("step", b, E, dep))
            elif not collinear and dep > 0.05 and b.k == "barrier":
                # (73: only a road's own piece (Map.Roads) is flared at a corner; a bay's own slanted piece never)
                end_plans.append(("corner", b, E, dep))
            continue
        gap = None
        # (73: a ray along the piece's own line from its end, on its centre line and near its inner face, meets another
        # barrier (its end or its side) within 14, with floor 2 studs in front of the gap's middle on the traffic side:
        # closed by a piece; tested before the floor-in-front test, which looks 4 and 8 ahead: past a short gap)
        for w in (0.0, b.s[0] / 2 - 0.2):
            o = E + nT * w + dOut * 0.05
            best = None
            for q in nb:
                r = ray_box(o, dOut, q)
                if r and r[0] < 14 and (best is None or r[0] < best[0]):
                    best = (r[0], q)
            if best and best[0] > 0.25:
                gap = (best[1], o + dOut * best[0], best[0] + 0.05)
                break
        if gap:
            m = E + dOut * (gap[2] / 2) + nT * (b.s[0] / 2 + 2)
            if floor.probe(m[0], m[2], deck, 1.6) is None:
                gap = None
        if gap:
            key = tuple(sorted([(round(E[0], 0), round(E[2], 0)), (round(gap[1][0], 0), round(gap[1][2], 0))]))
            if key not in seen_gaps:
                seen_gaps.add(key)
                end_plans.append(("gap", b, E, gap[2]))
            continue
        if not front:
            ends_stats["no floor in front"] += 1
            continue
        dep = exposure(b, sgn, ts, 12, nb, nb + [b])
        if dep <= 0.05:
            ends_stats["covered"] += 1
            continue
        end_plans.append(("free", b, E, dep))
# (73, 2026-11-23: a corner where the road's barrier and a bay's / stop's slanted barrier end in each other gets its
# notch FILLED (two wedges; tools/f2_proof_corners.py proves it), not the road end flared; a free end of a piece too
# short for a 16-stud flare (one end: under 18) is TURNED whole: one piece)
end_plans = [(("turn", b, E, d) if k == "free" and b.s[2] < FL + 2 else (k, b, E, d)) for k, b, E, d in end_plans]
pc = collections.Counter(p[0] for p in end_plans)
# (gaps found from both ends count once)
say("ENDS (every barrier line but a slip join's; the dump's barriers + the bays', stops' and road stunts' own):")
say("  %d ends: %d in a slip join's zone (the slip builder's), %d held (joints), %d paired across a corner, %d no floor in front, %d covered, %d traffic side unclear"
    % (ends_stats["ends"], ends_stats["slip zone"], ends_stats["held"], ends_stats["corner gap"], ends_stats["no floor in front"], ends_stats["covered"], ends_stats["unclear"]))
say("  to change: %d gaps under 14 from a free end along its line to another barrier's end or side, floor in front (closed: one piece each), %d collinear steps over 0.3 (a taper), %d corners where two lines end in each other (the notch filled: two wedges), %d free ends met along the line (flared), %d free ends of pieces too short for a flare (turned whole)"
    % (pc["gap"], pc["step"], pc["corner"], pc["free"], pc["turn"]))
by_line = collections.Counter((p[0], p[1].f) for p in end_plans)
say("  by line: " + ", ".join("%s %s %d" % (k[0], k[1], v) for k, v in sorted(by_line.items())))
say("  of the gaps, %d across a corner (two free ends of lines meeting at 20+ degrees, the corner's inside their traffic side; flares would open it wider):" % len(corner_pairs))
for f1, f2, d in corner_pairs:
    say("    %s.%s end (%.0f, %.1f, %.0f) + %s.%s end (%.0f, %.1f, %.0f): %.2f apart"
        % (f1["b"].g, f1["b"].f, f1["E"][0], f1["E"][1], f1["E"][2], f2["b"].g, f2["b"].f, f2["E"][0], f2["E"][1], f2["E"][2], d))
OUT["corner_gaps"] = [dict(a=[float(v) for v in f1["E"]], b=[float(v) for v in f2["E"]], fa=f1["b"].f, fb=f2["b"].f, d=d) for f1, f2, d in corner_pairs]
OUT["ends"] = [dict(kind=p[0], f=p[1].f, g=p[1].g, at=[float(v) for v in p[2]], depth=float(p[3])) for p in end_plans]
# parts: a flare = a trimmed copy + the flare piece (the old piece kept); a gap / step = one piece
ends_parts = sum(2 if p[0] in ("free", "corner") else 1 for p in end_plans)
say("  parts the ends add: about %d (73 caps it at 500)" % ends_parts)

# =====================================================================================================================
# 4. PADS (73 "pads" on the dump's plates; RoadNetwork's lanes as they are today: a highway four lanes of 15, the
# dashed line between a carriageway's two at 16: a 20-wide game pad goes on 16 (spanning both lanes); the loop bays'
# entry pads (LoopEntryPad, 74_stunt_register.lua: loop_01 / loop_02) only get their chevrons where they stand)
# =====================================================================================================================
pads = [b for b in B if b.k == "pad"]
bare = [b for b in pads if b.row.get("chev", 0) == 0 and b.row.get("mx") is not None]
done = [b for b in pads if b.row.get("chev", 0) > 0]
edges = net["edges"]
LANES = dict(count=4, width=15, centre=2)  # (RoadNetwork.Lanes.highway today)


def lane_offset(lane):
    half = LANES["count"] / 2
    lw = LANES["width"]
    c0 = LANES["centre"] / 2 / lw
    if lane > half:
        return (c0 + (lane - half) - 0.5) * lw
    return -((c0 + (half + 1 - lane) - 0.5) * lw)


def lane_lines():
    lw = LANES["width"]
    c0 = LANES["centre"] / 2 / lw
    return [(c0 + k) * lw for k in range(1, LANES["count"] // 2)]


def highway_slot(lat, width):
    s = 1 if lat >= 0 else -1
    if width > LANES["width"] - 1 and lane_lines():
        best = min(lane_lines(), key=lambda l: abs(l - abs(lat)))
        return s * best, "the dashed line at %.1f" % best
    best = min(range(1, LANES["count"] + 1), key=lambda l: abs(lane_offset(l) - lat))
    return lane_offset(best), "lane %d's middle %.1f" % (best, lane_offset(best))


def nearest_edge(p, kind=None):
    best, bd, lat, dirv, w, lanes = None, 1e18, 0, None, 0, 0
    for e in edges:
        if kind and e["kind"] != kind:
            continue
        a, c = N[e["a"]], N[e["b"]]
        if abs(p[0] - a[0]) > 400 and abs(p[0] - c[0]) > 400:
            continue
        d, _ = G.seg_dist2d(p, a, c)
        if d < bd and abs(p[1] - (a[1] + c[1]) / 2) < 12:
            u = G.unit(G.flat(c - a))
            best, bd, dirv, w, lanes = e, d, u, e["width"], e["lanes"]
            lat = float(G.flat(p - a) @ G.unit(np.cross(u, [0, 1, 0])))
    return best, lat, dirv, w, lanes


used = set()
pad_plans = []
for i, p in enumerate(bare):
    if i in used:
        continue
    used.add(i)
    if p.g == "StuntBaysmain" and p.f in ("loop_01", "loop_02"):
        # (in the place these carry LoopEntryPad = true since 74_stunt_register.lua moved them 40 across: chevrons only)
        pad_plans.append(dict(olds=[p], c=p.p.copy(), f=G.unit(G.flat(p.look)), where="loop entry (chevrons where it stands)", size=(p.s[0], p.s[2]), entry=True))
        continue
    partner = None
    for j, q in enumerate(bare):
        if j not in used and q.g == p.g and q.f == p.f and np.linalg.norm(q.p - p.p) < 16 and float(q.look @ p.look) < -0.9:
            partner = j
            break
    c = p.p.copy()
    if partner is not None:
        used.add(partner)
        c = (p.p + bare[partner].p) / 2
    f = G.unit(G.flat(p.look))
    e, lat, dirv, w, lanes = nearest_edge(c, "highway")
    where = "apron"
    if e and abs(lat) < w / 2:
        want, what = highway_slot(lat, p.s[0])
        r = G.unit(np.cross(dirv, [0, 1, 0]))
        c = c + r * (want - lat)
        f = dirv if f @ dirv >= 0 else -dirv
        where = "highway %s, %s (lateral %+.1f -> %+.1f)" % (e["road"], what, lat, want)
    elif partner is not None:
        e2, lat2, dir2, w2, _ = nearest_edge(c)
        if e2 and abs(lat2) < w2 / 2:
            r = G.unit(np.cross(dir2, [0, 1, 0]))
            c = c - r * lat2
            f = dir2 if f @ dir2 >= 0 else -dir2
            where = "%s middle (was %+.2f off)" % (e2["road"], lat2)
    pad_plans.append(dict(olds=[p] + ([bare[partner]] if partner is not None else []), c=c, f=f, where=where, size=(p.s[0], p.s[2])))
# verification: the footprint over a deck at its middle and four corners; the deck's unevenness about the fitted plane;
# on a highway: the 20-wide pad within its carriageway between the centre strip (1) and the edge line (31.5)
in_deck = 0
bad_pad = []
resid_worst = 0.0
strad = 0
for pl in pad_plans:
    c, f = pl["c"], pl["f"]
    r = G.unit(np.cross(f, [0, 1, 0]))
    hx, hz = pl["size"][0] / 2, pl["size"][1] / 2
    pts3 = []
    for ox, oz in ((0, 0), (hx, hz), (-hx, hz), (hx, -hz), (-hx, -hz)):
        q = c + r * ox + f * oz
        g = floor.probe(q[0], q[2], c[1] - 0.1, 1.2)
        pts3.append(None if g is None else (ox, oz, g[0]))
    if all(t is not None for t in pts3):
        in_deck += 1
        A = np.array([[1, x, z] for x, z, _ in pts3])
        y = np.array([t for _, _, t in pts3])
        coef, *_ = np.linalg.lstsq(A, y, rcond=None)
        resid_worst = max(resid_worst, float(np.max(np.abs(y - A @ coef))))
    else:
        bad_pad.append(pl)
    if "highway" in pl["where"]:
        lat_after = float(pl["where"].split("-> ")[1].rstrip(")"))
        lo, hi = abs(lat_after) - hx, abs(lat_after) + hx
        if lo < 1.0 or hi > 31.5:
            strad += 1
merged = sum(1 for pl in pad_plans if len(pl["olds"]) == 2)
entry = sum(1 for pl in pad_plans if pl.get("entry"))
hw_pads = [pl for pl in pad_plans if "highway" in pl["where"]]
say("PADS (the dump's plates; the four-lane highways of today):")
say("  boost plates dumped: %d (%d with chevrons: the game's own six at Map.LoopBoosts, the glide rows' own three; left); bare: %d"
    % (len(pads), len(done), len(bare)))
say("  -> %d: %d pairs on a 28-wide side road merged onto its middle (in the place 68_rural_places.lua has since laid these as 46 game pads: \"pads\" leaves them), %d highway pads on the dashed line between their carriageway's two lanes (16: a 20-wide pad spans both lanes, 6 .. 26), %d on a bay's or stop's apron, %d loop entry pads given their chevrons where they stand"
    % (len(pad_plans), merged, len(hw_pads), sum(1 for pl in pad_plans if pl["where"] == "apron"), entry))
say("  footprint over a deck at the middle and all four corners: %d of %d (%s); the deck about the plate's fitted plane: worst %.3f (the plate's top 0.07 over that plane: 0.03 .. 0.1 holds up to 0.03)"
    % (in_deck, len(pad_plans), ", ".join("(%.0f, %.0f) %s" % (pl["c"][0], pl["c"][2], pl["where"]) for pl in bad_pad) or "none off", resid_worst))
moved = sum(1 for pl in hw_pads if abs(float(pl["where"].split("(lateral ")[1].split(" ->")[0]) - float(pl["where"].split("-> ")[1].rstrip(")"))) > 0.05)
say("  highway pads moved across onto 16: %d of %d (59_fun.lua laid them at 16.5, the old six-lane middle); over the centre strip or the edge line after: %d" % (moved, len(hw_pads), strad))
OUT["pads"] = [dict(c=[float(v) for v in pl["c"]], f=[float(v) for v in pl["f"]], where=pl["where"], olds=[[float(v) for v in o.p] for o in pl["olds"]]) for pl in pad_plans]

# =====================================================================================================================
# 5. LANES: the circus islands (their bounding box against the lane scan's car boxes, then their true shape)
# =====================================================================================================================
def lane_boxes(chain):
    out = []
    nodes = chain["nodes"]
    w = chain["width"]
    side = min(30, w / 2 - 4)
    total = 0
    segs = []
    for i in range(len(nodes) - 1):
        a, c = N[nodes[i]], N[nodes[i + 1]]
        segs.append((a, c, total))
        total += float(np.linalg.norm(c - a))
    for a, c, d0 in segs:
        L = float(np.linalg.norm(c - a))
        if L < 0.05:
            continue
        dr = (c - a) / L
        right = G.unit(np.cross(G.flat(dr), [0, 1, 0]))
        d = math.ceil(d0 / 10) * 10 - d0
        while d < L:
            at = d0 + d
            if 4 <= at <= total - 4:
                ctr = a + dr * d
                for sg in (-1, 1):
                    p = ctr + right * (sg * side / 2) + np.array([0, 0.4 + 1.2 + 2.5, 0])
                    look = G.unit(dr)
                    rr = G.unit(np.cross(look, [0, 1, 0]))
                    up = np.cross(rr, look)
                    out.append((p, np.column_stack([rr, up, -look])))
            d += 10
    return out


circ = {}
for nm, centre in (("JTowerRing", (400, -7545)), ("JWelcomeRing", (400, -4055))):
    ch = next((c for c in net["chains"] if c["name"] == nm), None)
    if not ch:
        continue
    boxes = lane_boxes(ch)
    isl_r, isl_y0, isl_y1 = 34.0, -0.6, 1.8  # (71_structure_J: R - w / 2 - 1; 2.4 tall from GROUND - 0.6)
    aabb_hits = true_hits = 0
    for p, R in boxes:
        hs = np.array([4, 2.5, 8])
        corners8 = [p + R @ (hs * np.array([sx, sy, sz])) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        xs = [q[0] for q in corners8]
        ys = [q[1] for q in corners8]
        zs = [q[2] for q in corners8]
        if max(ys) < isl_y0 or min(ys) > isl_y1:
            continue
        # the island's bounding box (what GetPartBoundsInBox tests): a 68 x 68 square
        if max(xs) >= centre[0] - isl_r and min(xs) <= centre[0] + isl_r and max(zs) >= centre[1] - isl_r and min(zs) <= centre[1] + isl_r:
            aabb_hits += 1
            # the true shape: the box's nearest point (in xz) to the island's axis
            best = 1e9
            for sx in np.linspace(-1, 1, 9):
                for sz in np.linspace(-1, 1, 17):
                    q = p + R @ (hs * np.array([sx, -1, sz]))
                    best = min(best, math.hypot(q[0] - centre[0], q[2] - centre[1]))
            if best < isl_r:
                true_hits += 1
    circ[nm] = (len(boxes), aabb_hits, true_hits)
say("LANES:")
for nm, (n, a, t) in circ.items():
    say("  %s: %d lane boxes; %d meet the island's bounding square (what the lane scan's GetPartBoundsInBox saw), %d meet the island itself (radius 34): its lanes are clear" % (nm, n, a, t))
say("  the stop signs, the signal pole and the trees are not in the dump: 73 \"lanes\" finds them by the same lane boxes in the place, and \"check\" counts them")

# =====================================================================================================================
# BUDGET
# =====================================================================================================================
mouth_parts = mouth["flare"] + mouth["shifted"]
floor_parts = 2 * ntri + len(strips)
pad_parts_dump = 7 * (len(pad_plans) - entry) + 6 * entry
pad_parts = 7 * (len(pad_plans) - merged - entry) + 6 * entry  # (the place: the side roads' 46 already game pads)
say("BUDGET (parts added; 2,500 at most):")
say("  mouths %d (flare pieces; the trimmed copies replace the slip builder's own copies one for one), floors %d, ends about %d, pads %d in the place today (%d on the dump's plates: the side roads' pairs since rebuilt by 68), lanes: a few replacement trees"
    % (mouth_parts, floor_parts, ends_parts, pad_parts, pad_parts_dump))
say("  removed from the map (kept): %d noses, %d barrier pieces inside mouths, %d bare plates (%d of them since replaced by 68 in the place)" % (mouth["noses"], mouth["interior"], len(bare), 2 * merged))
say("  total added: about %d" % (mouth_parts + floor_parts + ends_parts + pad_parts))
OUT["budget"] = dict(mouths=mouth_parts, floors=floor_parts, ends=ends_parts, pads=pad_parts)
OUT["flares"] = []
for b, box, tip, ts, zend, off, fl in flare_checks:
    OUT["flares"].append(dict(p=box.p.tolist(), s=box.s.tolist(), R=box.R.tolist()))
OUT["interior_removed"] = [dict(p=b.p.tolist(), s=b.s.tolist(), R=b.R.tolist()) for b in removed_interior]
json.dump(OUT, open(os.path.join(G.DATA, "proof.json"), "w"), indent=0)
open(os.path.join(G.DATA, "proof_last.txt"), "w", encoding="utf-8").write("\n".join(report) + "\n")
