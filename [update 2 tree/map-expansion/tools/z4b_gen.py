"""tools/z4b_gen.py (contract Z4b, 2026-11-23): THE ROADS AND THE GROUND of Highstep, Summit City's terraced district.
Reads tools/z4b_design.py; writes <out>/z4b_roads.json (every chain with its points, heights, nodes and options; the
junctions; the risers, their gaps and the fade for the layout's ground) that tools/z4b_blocks.py builds on and
tools/z4b_layout.py writes into layouts/east_z4b.lua.

    python -I tools/z4b_gen.py <layout dump of layouts/east.lua (tools/z4b_layout_dump.luau)> <out dir>

THE STREETS OVER THE RIDGE (EOver1 .. 3) are laid again WHOLE (city2/40_roads.lua lays a chain at once): east of the
crest they keep every node, and the arc length of their new west half from the deck's trimmed start to the crest node
is tuned to the built one's (the level stretch at the upper terrace is grown until the two agree to 1e-6), so every
deck piece, lamp and lane dash east of the crest is laid exactly where it stands (tools/z4b_roadlay.luau proves it on
the layout in Roblox's 32-bit arithmetic)."""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import z4b_design as D  # noqa: E402
from z4b_geom import (add, sub, mul, unit, length, lerp, smooth, cumlen, point_at, resample)  # noqa: E402

P = D.PREFIX


def ridge_rise(x, z):
    """layouts/east.lua's ridge(x, z) (its height over the plain)"""
    R = D.RIDGE
    out = math.sqrt(((x - R["x"]) / R["flank"]) ** 2 + (max(R["z0"] - z, 0, z - R["z1"]) / R["ends"]) ** 2)
    return R["h"] * (1 - smooth(out))


# ---------------------------------------------------------------------------------------------------------------------
# a profile (east.lua's profileAt): the mean over EASE of the straight-line form through the knots
# ---------------------------------------------------------------------------------------------------------------------
def profile_at(knots, s, ease):
    def line_at(t):
        if t <= knots[0][0]:
            return knots[0][1]
        for j in range(1, len(knots)):
            if t <= knots[j][0]:
                a, b = knots[j - 1], knots[j]
                return a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0])
        return knots[-1][1]
    if ease <= 0:
        return line_at(s)
    cuts = [s - ease / 2]
    for k in knots:
        if s - ease / 2 < k[0] < s + ease / 2:
            cuts.append(k[0])
    cuts.append(s + ease / 2)
    tot = 0.0
    for j in range(1, len(cuts)):
        tot += (line_at(cuts[j - 1]) + line_at(cuts[j])) / 2 * (cuts[j] - cuts[j - 1])
    return tot / ease


# ---------------------------------------------------------------------------------------------------------------------
# the contour streets' lines (x as a function of z)
# ---------------------------------------------------------------------------------------------------------------------
def bow(z, za, zb, amp):
    """a sin^2 bulge of `amp` to the west between straight stubs at za and zb"""
    a, b = za + D.STUB, zb - D.STUB
    if z <= a or z >= b:
        return 0.0
    return -amp * math.sin(math.pi * (z - a) / (b - a)) ** 2


def drift(z, za, zb, xa, xb):
    a, b = za + D.STUB, zb - D.STUB
    if z <= a:
        return xa
    if z >= b:
        return xb
    return xa + (xb - xa) * smooth((z - a) / (b - a))


O1, O2, O3 = D.OVER_Z


def foot_x(z):
    B = D.BOW[0]
    if z <= O1:
        return D.FOOT_W + bow(z, D.STREETS_Z[0] - D.STUB + 40, O1, B["N"])
    if z <= O2:
        return D.FOOT_W + bow(z, O1, O2, B["NS"])
    if z <= O3:
        return D.FOOT_W + bow(z, O2, O3, B["SS"])
    return D.FOOT_W + bow(z, O3, D.STREETS_Z[-1] + D.STUB - 40, B["S"])


def terrace_x(k, z):
    """terrace k (1 or 2) between its two bends"""
    C = D.CROSS[k]
    B = D.BOW[k]
    if z <= O1:
        x = C[O1]
        if k == 2:
            x = drift(z, D.END_Z["N"], O1, D.T2_END_X["N"], C[O1]) if z >= D.END_Z["N"] else D.T2_END_X["N"]
        return x
    if z <= O2:
        return drift(z, O1, O2, C[O1], C[O2]) + bow(z, O1, O2, B["NS"])
    if z <= O3:
        return drift(z, O2, O3, C[O2], C[O3]) + bow(z, O2, O3, B["SS"])
    x = C[O3]
    if k == 2:
        x = drift(z, O3, D.END_Z["S"], C[O3], D.T2_END_X["S"]) if z <= D.END_Z["S"] else D.T2_END_X["S"]
    return x


def riser_x(k, z):
    """the centre line of riser k (1 .. 3) at z (the terrace walls)"""
    if k == 1:
        return terrace_x(1, z) - D.RISER_DOWN
    if k == 2:
        return terrace_x(2, z) - D.RISER_DOWN
    return terrace_x(2, z) + D.RISER3_UP


def sample_line(fx, z0, z1, step, fixed):
    """points (x, z) of x = fx(z) from z0 to z1 (z0 > z1 allowed): every `fixed` z, and between them chords of at most
    `step` (measured along z: the bows are gentle)"""
    sgn = 1 if z1 > z0 else -1
    stops = sorted(set([z0, z1] + [f for f in fixed if min(z0, z1) < f < max(z0, z1)]), key=lambda v: v * sgn)
    pts = [(fx(z0), z0)]
    for a, b in zip(stops, stops[1:]):
        n = max(1, math.ceil(abs(b - a) / step - 1e-9))
        for m in range(1, n + 1):
            z = a + (b - a) * m / n
            pts.append((fx(z), z))
    return pts


# ---------------------------------------------------------------------------------------------------------------------
# the streets over the ridge: their west half's points and heights, the level stretch at the upper terrace tuned
# ---------------------------------------------------------------------------------------------------------------------
def over_stations(z, extra):
    """x stations and heights of an over street's west half (16,200 .. 17,300 incl.), the upper terrace's level half
    width = LEVEL_HALF + extra"""
    E, Lh = D.EASE, D.LEVEL_HALF
    X1, X2 = D.CROSS[1][z], D.CROSS[2][z]
    L1, L2 = Lh, Lh + extra
    knots = [(16230 + E / 2, 0), (X1 - L1 - E / 2, 30), (X1 + L1 + E / 2, 30), (X2 - L2 - E / 2, 60), (X2 + L2 + E / 2, 60), (17270 - E / 2, 90)]
    # the stations: the foot, 16,230, every easing zone in thirds, the level stretches' ends and the crossings, the
    # straight ramps cut into at most 26 (STEP.street: a sloped piece's terrain cap dip stays small)
    xs = {16200.0, 16230.0, 17270.0, 17300.0, X1 - L1, X1, X1 + L1, X2 - L2, X2, X2 + L2}
    zones = []
    for kx, _ in knots:
        a, b = kx - E / 2, kx + E / 2
        zones.append((a, b))
        for j in range(4):
            xs.add(a + E * j / 3)
    xs = sorted(xs)
    # ramps: between consecutive easing zones' ends on the straight part
    ramps = [(zones[0][1], zones[1][0]), (zones[2][1], zones[3][0]), (zones[4][1], zones[5][0])]
    for a, b in ramps:
        n = max(1, math.ceil((b - a) / 26 - 1e-9))
        for m in range(1, n):
            xs.append(a + (b - a) * m / n)
    xs = sorted(set(round(v, 6) for v in xs))
    pts = []
    for x in xs:
        y = 0.0 if x <= 16230 + 1e-9 else (90.0 if x >= 17270 - 1e-9 else profile_at(knots, x, E))
        pts.append((x, y))
    return pts, knots


def arc_to_crest(pts, z, trim0):
    """the deck's arc from the trimmed start to the crest node (the road layer's measure: 3D, TOP added)"""
    q = [(x, y + D.TOP, z) for x, y in pts]
    a = q[0]
    b = q[1]
    d = math.dist(a, b)
    q[0] = tuple(a[i] + (b[i] - a[i]) / d * trim0 for i in range(3))
    s = 0.0
    for i in range(1, len(q)):
        s += math.dist(q[i - 1], q[i])
        if abs(q[i][0] - 17300) < 1e-6:
            return s
    raise ValueError("no crest node")


def tune(z, target, trim0=18):
    lo, hi = 0.0, 40.0
    f_lo = arc_to_crest(over_stations(z, lo)[0], z, trim0) - target
    f_hi = arc_to_crest(over_stations(z, hi)[0], z, trim0) - target
    if f_lo > 0:
        raise ValueError(f"over street z {z}: even with no extra level stretch the arc is {f_lo:.5f} too long")
    if f_hi < 0:
        raise ValueError(f"over street z {z}: the level stretch cannot grow enough ({f_hi:.5f})")
    for _ in range(80):
        mid = (lo + hi) / 2
        f = arc_to_crest(over_stations(z, mid)[0], z, trim0) - target
        if f < 0:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def node_name_place(prefix, x, z):
    def n(v):
        assert abs(v - round(v)) < 1e-6
        v = int(round(v))
        return f"m{-v}" if v < 0 else f"{v}"
    return f"{prefix}{n(x)}_{n(z)}"



# ---------------------------------------------------------------------------------------------------------------------
# THE NETWORK
# ---------------------------------------------------------------------------------------------------------------------
from z4b_paths import Turtle, fillet, profile_at as pf_at, heights as pf_heights, split_mid_straight  # noqa: E402

# where the district's own streets meet the foot street and the terraces (z of each junction)
APEX_N = (O1 + O2) / 2      # -392.5: the lower town's Mill Row and the Goat Steps meet the foot here
APEX_S = (O2 + O3) / 2      # 792.5: Tannery Row and the Bell Steps
LEG4_Z, LEG7_Z = -150.0, 1060.0
LANE_T = {"a": (-850.0, 50.0), "b": (350.0, 1250.0)}   # the lanes' two T's on their terrace (north span, south span)
LANE_OFF = 95.0
SQUARE_Z = (640.0, 930.0)    # the lane on the lower terrace bulges round Bell Square between these
SQUARE_OFF = 178.0


def foot_normal_east(z):
    """the foot street's unit normal toward the hill (east) at z"""
    e = 0.5
    t = unit((foot_x(z + e) - foot_x(z - e), 2 * e))
    return (t[1], -t[0]) if t[1] > 0 else (-t[1], t[0])


def contour_normal_east(fx, z):
    e = 0.5
    t = unit((fx(z + e) - fx(z - e), 2 * e))
    n = (t[1], -t[0])
    return n if n[0] > 0 else (-n[0], -n[1])


def contour_pts(fx, za, zb, stations, step=38.0):
    """(x, z) points of x = fx(z) from za to zb (either way), a node at each station (z), chords of at most `step` along z"""
    pts = sample_line(fx, za, zb, step, stations)
    idx = {}
    for s in stations:
        for i, p in enumerate(pts):
            if abs(p[1] - s) < 1e-6:
                idx[s] = i
    return pts, idx


def level_chain(name, pts, y, nodes, cls, **opts):
    ch = dict(name=name, kind="road", width=cls["width"], lanes=cls["lanes"], speed=cls["speed"],
              pts=[(p[0], y, p[1]) for p in pts], nodes=nodes, district="SummitCity")
    ch.update({k: v for k, v in opts.items() if v is not None})
    return ch


def names_for(pts, fixed, prefix):
    """node names: `fixed` = { index: name }, the others prefix_nn in order"""
    out, k = [], 0
    for i in range(len(pts)):
        if i in fixed:
            out.append(fixed[i])
        else:
            k += 1
            out.append(f"{prefix}_{k:02d}")
    return out


def main():
    dump = json.load(open(sys.argv[1]))
    out_dir = sys.argv[2]
    built = {c["name"]: c for c in dump["chains"]}
    TARGET = float(sys.argv[3]) if len(sys.argv) > 3 else 1086.41089
    roads, junctions, notes = [], [], []

    def J(name, x, y, z, kind, through, legs):
        junctions.append({"name": name, "x": x, "y": y, "z": z, "kind": kind, "through": through, "legs": legs})

    # ---- 1. THE STREETS OVER THE RIDGE: laid again whole (their west half new, the east half as built) ------------------
    over_names = {O1: "EOver1", O2: "EOver2", O3: "EOver3"}
    over_west = {}
    for z in D.OVER_Z:
        old = built[over_names[z]]
        j = D.OVER_Z.index(z) + 1
        crest_name = node_name_place("MXE_R_", 17300, z)
        crest_i = old["nodes"].index(crest_name)
        extra = tune(z, TARGET)
        pts, knots = over_stations(z, extra)
        arc = arc_to_crest(pts, z, 18)
        nodes, k = [], 0
        for x, y in pts:
            if abs(x - 16200) < 1e-6:
                nodes.append(node_name_place("MXE_W_", 16200, z))
            elif abs(x - 16230) < 1e-6:
                nodes.append(node_name_place("MXE_R_", 16230, z))
            elif abs(x - 17270) < 1e-6:
                nodes.append(node_name_place("MXE_R_", 17270, z))
            elif abs(x - 17300) < 1e-6:
                nodes.append(crest_name)
            elif abs(x - D.CROSS[1][z]) < 1e-6:
                nodes.append(f"{P}X1{j}")
            elif abs(x - D.CROSS[2][z]) < 1e-6:
                nodes.append(f"{P}X2{j}")
            else:
                k += 1
                nodes.append(f"{P}O{j}_{k:02d}")
        over_west[z] = dict(name=over_names[z], west=[(x, y, z) for x, y in pts], westNodes=nodes, crest=crest_name, crestBuilt=crest_i + 1,
                            extra=extra, levelHalf2=D.LEVEL_HALF + extra, knots=knots, arc=arc,
                            junctionsWest=[{"node": f"{P}X1{j}", "half": 18}, {"node": f"{P}X2{j}", "half": 18}])
        notes.append(f"{over_names[z]}: the upper terrace's level stretch grown by {extra:.6f}; arc to the crest {arc:.6f} (built {TARGET}); "
                     f"west half {len(nodes)} nodes (built {crest_i + 1})")
        for kk in (1, 2):
            J(f"{P}X{kk}{j}", D.CROSS[kk][z], D.LEVELS[kk], z, "cross", over_names[z], [])
        # where the street stands at each riser's mid-height (the riser's gap is a slope centred there)
        over_west[z]["mid"] = {}
        for r in (1, 2, 3):
            want = (D.LEVELS[r - 1] + D.LEVELS[r]) / 2
            for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
                if ya <= want <= yb and yb > ya:
                    over_west[z]["mid"][r] = xa + (xb - xa) * (want - ya) / (yb - ya)
                    break

    # ---- 2. THE FOOT (Foot Road): the foot avenue laid again, bowing west between the streets over the ridge ------------
    fstations = [-1380.0, O1, APEX_N, LEG4_Z, O2, APEX_S, LEG7_Z, O3, 1780.0]
    fpts, fidx = contour_pts(foot_x, -1380.0, 1780.0, fstations)
    fixed = {fidx[-1380.0]: "MXE_W_16200_m1380", fidx[O1]: "MXE_W_16200_m985", fidx[O2]: "MXE_W_16200_200", fidx[O3]: "MXE_W_16200_1385",
             fidx[1780.0]: "MXE_W_16200_1780", fidx[APEX_N]: f"{P}JF1", fidx[LEG4_Z]: f"{P}JF2", fidx[APEX_S]: f"{P}JF3", fidx[LEG7_Z]: f"{P}JF4"}
    fnodes = names_for(fpts, fixed, f"{P}F")
    foot = level_chain("Z4Foot", fpts, 0.0, fnodes, D.STREET, trim0=-18, trim1=-18, lampStep=240, traffic=True, label="Foot Road",
                       junctions=[{"i": fidx[O1] + 1, "half": 18}, {"i": fidx[APEX_N] + 1, "half": 18}, {"i": fidx[LEG4_Z] + 1, "half": 18},
                                  {"i": fidx[O2] + 1, "half": 26}, {"i": fidx[APEX_S] + 1, "half": 18}, {"i": fidx[LEG7_Z] + 1, "half": 18},
                                  {"i": fidx[O3] + 1, "half": 18}])
    roads.append(foot)
    J(f"{P}JF1", foot_x(APEX_N), 0, APEX_N, "cross", "Z4Foot", ["Z4LegMill", "Z4LinkNa"])
    J(f"{P}JF2", foot_x(LEG4_Z), 0, LEG4_Z, "tee", "Z4Foot", ["Z4LegDairy"])
    J(f"{P}JF3", foot_x(APEX_S), 0, APEX_S, "cross", "Z4Foot", ["Z4LegTannery", "Z4LinkSa"])
    J(f"{P}JF4", foot_x(LEG7_Z), 0, LEG7_Z, "tee", "Z4Foot", ["Z4LegBrewery"])

    # ---- 3. THE TERRACES between the streets over the ridge -----------------------------------------------------------
    def tx(k):
        return lambda z: terrace_x(k, z)
    terr = {}
    for k in (1, 2):
        y = D.LEVELS[k]
        for span, (za, zb) in (("a", (O1, O2)), ("b", (O2, O3))):
            st = [za, zb] + list(LANE_T[span])
            if k == 1:
                st.append(APEX_N if span == "a" else APEX_S)
            pts, idx = contour_pts(tx(k), za, zb, st)
            j0, j1 = D.OVER_Z.index(za) + 1, D.OVER_Z.index(zb) + 1
            fixed = {idx[za]: f"{P}X{k}{j0}", idx[zb]: f"{P}X{k}{j1}", idx[LANE_T[span][0]]: f"{P}JL{k}{span}1", idx[LANE_T[span][1]]: f"{P}JL{k}{span}2"}
            js = [{"i": idx[LANE_T[span][0]] + 1, "half": 12}, {"i": idx[LANE_T[span][1]] + 1, "half": 12}]
            if k == 1:
                ap = APEX_N if span == "a" else APEX_S
                fixed[idx[ap]] = f"{P}JT{span}"
                js.append({"i": idx[ap] + 1, "half": 14})
            nodes = names_for(pts, fixed, f"{P}T{k}{span}")
            name = f"Z4T{k}{span}"
            ch = level_chain(name, pts, float(y), nodes, D.TERRACE, trim0=26 if za == O2 else 18, trim1=26 if zb == O2 else 18, stop0=True, stop1=True,
                             lampStep=300, traffic=True, label="Lower Terrace" if k == 1 else "Upper Terrace", junctions=js)
            roads.append(ch)
            terr[(k, span)] = ch
            for s in (0, 1):
                J(f"{P}JL{k}{span}{s + 1}", terrace_x(k, LANE_T[span][s]), y, LANE_T[span][s], "tee", name, [f"Z4Lane{k}{span}{'ns'[s]}"])
            if k == 1:
                ap = APEX_N if span == "a" else APEX_S
                J(f"{P}JT{span}", terrace_x(1, ap), y, ap, "tee", name, [f"Z4Link{'N' if span == 'a' else 'S'}b"])

    # ---- 4. THE BENDS: each terrace runs on past the outer streets over the ridge and the two meet in a climbing U-turn --
    def loop(name, label, zstart, zend_end, south):
        # T1 from its crossing at zstart outward to the bend, the semicircle, T2 back to its crossing
        sgn = 1 if south else -1
        zb = D.END_Z["S" if south else "N"]
        p1, _ = contour_pts(tx(1), zstart, zb, [zstart, zb])
        x1, x2 = terrace_x(1, zb), terrace_x(2, zb)
        r = (x2 - x1) / 2
        t = Turtle(x1, zb, math.pi / 2 if south else -math.pi / 2)
        t.bend(r, -math.pi if south else math.pi, chord=22.0)
        arcp = t.pts[1:]
        p2, _ = contour_pts(tx(2), zb, zstart, [zb, zstart])
        pts = p1 + arcp + p2[1:]
        # the heights: level 30 to the bend, eased up to 60 over the bend, level 60 after
        S = cumlen(pts)
        sb0, sb1 = S[len(p1) - 1], S[len(p1) - 1 + len(arcp)]
        knots = [(0.0, 30.0), (sb0, 30.0), (sb1, 60.0), (S[-1], 60.0)]
        ys = [pf_at(knots, s, 40.0) for s in S]
        j = D.OVER_Z.index(zstart) + 1
        fixed = {0: f"{P}X1{j}", len(pts) - 1: f"{P}X2{j}"}
        nodes = names_for(pts, fixed, f"{P}B{'S' if south else 'N'}")
        ch = dict(name=name, kind="road", width=D.TERRACE["width"], lanes=2, speed=D.TERRACE["speed"], pts=[(p[0], ys[i], p[1]) for i, p in enumerate(pts)],
                  nodes=nodes, trim0=18, trim1=18, stop0=True, stop1=True, lampStep=300, traffic=False, district="SummitCity", label=label,
                  bend={"r": r, "centre": ((x1 + x2) / 2, zb), "s0": sb0, "s1": sb1, "grade": 30 / (sb1 - sb0)})
        roads.append(ch)
        return ch
    loopN = loop("Z4BendN", "North Bend", O1, None, False)
    loopS = loop("Z4BendS", "South Bend", O3, None, True)

    # ---- 5. THE SWITCHBACK LINKS from the foot up to the lower terrace (a Z: a hairpin between two legs) ---------------
    def link(name, label, zj, legs_south, first=40.0):
        # (first: the stub off Foot Road before the first bend; the Bell Steps' is 70, so their first leg climbs 50+ off the
        # foot's east sidewalk where Foot Road bows back east (at 40 its bench reached the sidewalk: tools/z4b_check.py C))
        xa = foot_x(zj)
        xb = terrace_x(1, zj)
        R = 45.0
        t = Turtle(xa, zj, 0.0)
        t.straight(first, 40.0)
        turn = math.pi / 2 if legs_south else -math.pi / 2
        t.bend(R, turn, 16.0)
        leg_len = 130.0
        i_leg1 = len(t.pts) - 1
        t.straight(leg_len, 34.0)
        t.bend(R, -2 * turn, 16.0)
        i_leg2 = len(t.pts) - 1
        t.straight(leg_len, 34.0)
        i_leg2e = len(t.pts) - 1
        t.bend(R, turn, 16.0)
        # on east to the terrace's centre line
        rest = xb - t.x
        assert rest > 40, f"{name}: no room for the last stub ({rest:.1f})"
        t.straight(rest, 40.0)
        pts = t.pts
        assert abs(pts[-1][1] - zj) < 1e-6 and abs(pts[-1][0] - xb) < 1e-6
        # split in the middle of the second leg (a straight): two chains, each starting under its street's deck; a level
        # landing round the meeting node (its two neighbours 10 away), so each chain arrives level there
        pts, mid = split_mid_straight(pts, i_leg2 + 1, i_leg2e - 1)
        a, b, c = pts[mid - 1], pts[mid], pts[mid + 1]
        u = unit(sub(c, b))
        pts = pts[:mid] + [sub(b, mul(u, 10.0)), b, add(b, mul(u, 10.0))] + pts[mid + 1:]
        mid += 1
        S = cumlen(pts)
        sm = S[mid]
        ym = 30.0 * (sm - 60.0) / (S[-1] - 120.0)
        knots = [(0.0, 0.0), (60.0, 0.0), (sm - 30.0, ym), (sm + 30.0, ym), (S[-1] - 60.0, 30.0), (S[-1], 30.0)]
        ys = [pf_at(knots, s_, 40.0) for s_ in S]
        assert abs(ys[mid - 1] - ys[mid]) < 1e-9 and abs(ys[mid + 1] - ys[mid]) < 1e-9, name + ": the landing is not level"
        a_pts = pts[:mid + 1]
        b_pts = list(reversed(pts[mid:]))
        a_ys = ys[:mid + 1]
        b_ys = list(reversed(ys[mid:]))
        tag = name[-1]
        jfoot = f"{P}JF1" if zj == APEX_N else f"{P}JF3"
        jter = f"{P}JTa" if zj == APEX_N else f"{P}JTb"
        midn = f"{P}K{tag}_M"
        a_nodes = [jfoot] + [f"{P}K{tag}a_{i:02d}" for i in range(1, len(a_pts) - 1)] + [midn]
        b_nodes = [jter] + [f"{P}K{tag}b_{i:02d}" for i in range(1, len(b_pts) - 1)] + [midn]
        grade = max(abs(ys[i + 1] - ys[i]) / max(1e-9, length(sub(pts[i + 1], pts[i]))) for i in range(len(pts) - 1))
        for nm, pp, yy, nd, tuck in ((name + "a", a_pts, a_ys, a_nodes, 15.0), (name + "b", b_pts, b_ys, b_nodes, 15.0)):
            roads.append(dict(name=nm, kind="road", width=D.LINK["width"], lanes=2, speed=D.LINK["speed"], pts=[(p[0], yy[i], p[1]) for i, p in enumerate(pp)],
                              nodes=nd, trim0=tuck, lowStart=True, lampStep=300, traffic=False, district="SummitCity", label=label, link=True, maxGrade=grade))
        return pts, ys
    linkN = link("Z4LinkN", "Goat Steps", APEX_N, True)
    linkS = link("Z4LinkS", "Bell Steps", APEX_S, False, first=70.0)

    # ---- 6. THE LANES on the terraces' uphill side: a loop off its terrace, between chalet rows ------------------------
    def lane(k, span):
        za, zb = LANE_T[span]
        fx = tx(k)
        y = float(D.LEVELS[k])

        def lane_x(z):
            """the lane's line: its terrace's line LANE_OFF east of it, but the lower terrace's south lane runs straight
            across the span's middle (Bell Square: the lens between the terrace's bow and the straight lane)"""
            n = contour_normal_east(fx, z)
            p = add((fx(z), z), mul(n, LANE_OFF))
            if k == 1 and span == "b":
                xs = terrace_x(1, O2 + D.STUB) + LANE_OFF
                a0, a1, b1, b0 = 420.0, 560.0, 1030.0, 1170.0
                u = 0.0
                if a0 < z < b0:
                    u = 1.0 if a1 <= z <= b1 else (smooth((z - a0) / (a1 - a0)) if z < a1 else smooth((b0 - z) / (b0 - b1)))
                p = (p[0] * (1 - u) + xs * u, p[1])
            return p
        pa = (fx(za), za)
        pb = (fx(zb), zb)
        na, nb = contour_normal_east(fx, za), contour_normal_east(fx, zb)
        if k == 1 and span == "b":
            # Bell Square's lane: out from the terrace, straight down the span, back in (the square is the lens between
            # the terrace's bow and this lane)
            xs = terrace_x(1, O2 + D.STUB) + LANE_OFF
            verts = [pa, (xs, za + (xs - pa[0]) * na[1] / max(na[0], 1e-6)), (xs, zb + (xs - pb[0]) * nb[1] / max(nb[0], 1e-6)), pb]
        else:
            verts = [pa, add(pa, mul(na, LANE_OFF))]
            zs = sample_line(lambda z: 0, za + 60, zb - 60, 36.0, [])
            for _, z in zs:
                verts.append(lane_x(z))
            verts += [add(pb, mul(nb, LANE_OFF)), pb]
        pts = fillet(verts, 40.0, 38.0, 14.0, min_turn=0.3)
        pts, mid = split_mid_straight(pts, len(pts) // 2 - 6, len(pts) // 2 + 6)
        a_pts = pts[:mid + 1]
        b_pts = list(reversed(pts[mid:]))
        nm = f"Z4Lane{k}{span}"
        midn = f"{P}L{k}{span}_M"
        a_nodes = [f"{P}JL{k}{span}1"] + [f"{P}L{k}{span}n_{i:02d}" for i in range(1, len(a_pts) - 1)] + [midn]
        b_nodes = [f"{P}JL{k}{span}2"] + [f"{P}L{k}{span}s_{i:02d}" for i in range(1, len(b_pts) - 1)] + [midn]
        lab = {(1, "a"): "Sledge Lane", (1, "b"): "Lantern Lane", (2, "a"): "Larch Lane", (2, "b"): "Woodpile Lane"}[(k, span)]
        for suf, pp, nd in (("n", a_pts, a_nodes), ("s", b_pts, b_nodes)):
            roads.append(level_chain(nm + suf, pp, y, nd, D.LANE, trim0=15.0, lowStart=True, lampStep=360, traffic=False, label=lab))
        return pts
    lanes = {}
    for k in (1, 2):
        for span in ("a", "b"):
            lanes[(k, span)] = lane(k, span)

    # ---- 7. THE LOWER TOWN's streets: the grid's streets go on east from avenue 2 and bend into the foot ---------------
    def leg(name, label, zfoot, zav, jname, tag):
        xa = foot_x(zfoot)
        n = foot_normal_east(zfoot)
        w = (-n[0], -n[1])  # west, square to the foot street there
        p0 = (xa, zfoot)
        p1 = add(p0, mul(w, 44.0))
        q1 = (D.AV2 + 44.0, zav)
        q0 = (D.AV2, zav)
        # the S between p1 and q1: z by a smoothstep of x
        steps = max(2, math.ceil(abs(p1[0] - q1[0]) / 30.0))
        mids = []
        for m in range(1, steps):
            u = m / steps
            x = p1[0] + (q1[0] - p1[0]) * u
            z = p1[1] + (q1[1] - p1[1]) * smooth(u)
            mids.append((x, z))
        pts = [p0, p1] + mids + [q1, q0]
        avn = node_name_place("MXE_W_", D.AV2, zav)
        nodes = [jname] + [f"{P}G{tag}_{i:02d}" for i in range(1, len(pts) - 1)] + [avn]
        roads.append(level_chain(name, pts, 0.0, nodes, D.LEG, trim0=15.0, lowStart=True, trim1=18.0, stop1=True, lampStep=300, traffic=False, label=label))
    leg("Z4LegMill", "Mill Row", APEX_N, -590.0, f"{P}JF1", "M")
    leg("Z4LegDairy", "Dairy Row", LEG4_Z, -195.0, f"{P}JF2", "D")
    leg("Z4LegTannery", "Tannery Row", APEX_S, 595.0, f"{P}JF3", "T")
    leg("Z4LegBrewery", "Brewery Row", LEG7_Z, 990.0, f"{P}JF4", "B")

    # every node name stands at ONE place (the network's writer keeps a name's first place only)
    where = {}
    for ch in roads + [dict(name=o["name"], pts=o["west"], nodes=o["westNodes"]) for o in over_west.values()]:
        for p, n in zip(ch["pts"], ch["nodes"]):
            if n in where:
                assert math.dist(where[n], p) < 0.01, f"node {n} at two places ({ch['name']}): {where[n]} / {p}"
            where[n] = p
    for c in built.values():
        if c["name"] in ("EWAv3", "EWSt3_2", "EWSt4_2", "EWSt6_2", "EWSt7_2", "EOver1", "EOver2", "EOver3"):
            continue
        for p, n in zip(c["pts"], c["nodes"]):
            if n in where:
                assert math.dist(where[n], p) < 0.01, f"node {n}: the district puts it elsewhere than {c['name']} has it"

    # ---- 8. THE GROUND: the risers' lines, their gaps (where a road climbs through), the fade at the ends -----------------
    # each riser a polyline with a vertex every 64 of z (the walls' joints), sampled every 8 for the layout (its linear
    # interpolation then gives the polyline itself: the ground's step lies inside the wall on every straight)
    vz = list(range(-1472, 1857, 64))
    verts = {r: [(round(riser_x(r, z), 3), z) for z in vz] for r in (1, 2, 3)}
    zs = list(range(-1472, 1857, 8))

    def on_poly(vv, z):
        k = min(len(vv) - 2, max(0, (z - vz[0]) // 64))
        (xa, za), (xb, zb) = vv[k], vv[k + 1]
        return xa + (xb - xa) * (z - za) / (zb - za)
    risers = {r: [round(on_poly(verts[r], z), 3) for z in zs] for r in (1, 2, 3)}
    gaps = {1: [], 2: [], 3: []}
    for r in (1, 2, 3):
        gaps[r].append({"z0": -99999, "z1": D.FADE["N"][0], "cx": None, "w": 400, "why": "the north bend"})
        gaps[r].append({"z0": D.FADE["S"][0], "z1": 99999, "cx": None, "w": 400, "why": "the south bend"})
    for z in D.OVER_Z:
        for r in (1, 2, 3):
            gaps[r].append({"z0": z - D.GAP_HALF, "z1": z + D.GAP_HALF, "cx": round(over_west[z]["mid"][r], 3), "w": D.GAP_WIDE, "why": over_names[z]})
    for lk, (pts, ys) in (("Z4LinkN", linkN), ("Z4LinkS", linkS)):
        zz = [p[1] for p in pts]
        xm = [p[0] for p, y in zip(pts, ys) if 8 <= y <= 22]
        gaps[1].append({"z0": min(zz) - 60, "z1": max(zz) + 60, "cx": round(sum(xm) / len(xm), 3), "w": 230, "why": lk})
    ground = {"z0": zs[0], "dz": 8, "risers": risers, "verts": {r: verts[r] for r in (1, 2, 3)}, "gaps": gaps, "fade": D.FADE, "levels": D.LEVELS, "sharp": D.STEP_SHARP, "ease": D.GAP_EASE,
              "thick": D.RISER_THICK, "poly": D.POLY}
    res = {"roads": roads, "junctions": junctions, "over": over_west, "ground": ground, "notes": notes,
           "signals": [f"{P}X12", f"{P}X22"],
           "gone": ["EWAv3", "EWSt3_2", "EWSt4_2", "EWSt6_2", "EWSt7_2"],
           "relaid": ["EOver1", "EOver2", "EOver3"]}
    json.dump(res, open(os.path.join(out_dir, "z4b_roads.json"), "w"), indent=0)
    for n in notes:
        print(n)
    tot = 0.0
    for ch in roads:
        L = 0.0
        for a, b in zip(ch["pts"], ch["pts"][1:]):
            L += math.dist(a, b)
        tot += L if not ch["name"].startswith("EOver") else 0
        print(f"  {ch['name']}: {len(ch['pts'])} points, {L:.0f} studs" + (f", steepest {ch.get('maxGrade', 0) * 100:.1f} %" if ch.get("link") else "")
              + (f", bend grade {ch['bend']['grade'] * 100:.1f} %" if ch.get("bend") else ""))
    print(f"new road (not counting the streets over the ridge): {tot:.0f} studs in {len(roads)} chains; junctions {len(junctions)}")


if __name__ == "__main__":
    main()
