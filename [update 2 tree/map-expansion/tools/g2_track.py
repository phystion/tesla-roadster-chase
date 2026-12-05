# Contract G2: the mini racetracks (offline). A track is a centre line of segments in its place's frame (lines and arcs,
# a height profile and banking by keypoints), laid as a deck of triangles (a box where a stretch is plain), solid skirts
# under every raised edge (none over a strand that passes under), girders where a strand passes under it, arches at the
# start / finish and the checkpoints, the time board, a pit garage (the city kit), lamps and crashable tyre stacks.
import math
from g2_geom import (add, sub, mul, dot, cross, norm, unit, lerp, Y, box, wedge, cyl, quad, tri, box_between)
from g2_kit import (apron, ground_box, lamp, lamp_world, tyre_stack, cone, sign_board, ribbon, skirt, axes_frame, RIDE, start_pad)
from g2_kinds import cfr, zone


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def keyed(keys, s, L, closed=True):
    # a value from keypoints [(s, v)] eased between them (smoothstep), wrapping on a closed track
    if not keys:
        return 0.0
    ks = sorted(keys)
    if s <= ks[0][0]:
        if closed:
            sp, vp = ks[-1][0] - L, ks[-1][1]
            s0, v0 = ks[0]
            return vp + (v0 - vp) * smooth((s - sp) / max(1e-6, s0 - sp))
        return ks[0][1]
    for i in range(len(ks) - 1):
        s0, v0 = ks[i]
        s1, v1 = ks[i + 1]
        if s0 <= s <= s1:
            return v0 + (v1 - v0) * smooth((s - s0) / max(1e-6, s1 - s0))
    if closed:
        s0, v0 = ks[-1]
        s1, v1 = ks[0][0] + L, ks[0][1]
        return v0 + (v1 - v0) * smooth((s - s0) / max(1e-6, s1 - s0))
    return ks[-1][1]


def centreline(spec, step=11.0):
    # [(a, b, heading)] every <= step studs along the segments; returns the points and the arc lengths
    a, b, th = spec["start"]
    th = math.radians(th)
    pts = [(a, b, th)]
    for seg in spec["segs"]:
        if seg[0] == "line":
            L = seg[1]
            n = max(1, int(math.ceil(L / step)))
            for i in range(n):
                a += math.cos(th) * L / n
                b += math.sin(th) * L / n
                pts.append((a, b, th))
        else:
            R, deg = seg[1], seg[2]
            ang = math.radians(deg)
            n = max(2, int(math.ceil(abs(ang) * R / step)))
            sgn = 1.0 if ang > 0 else -1.0
            # the centre: to the left of the heading for a left (positive) turn
            ca, cb = a - math.sin(th) * R * sgn, b + math.cos(th) * R * sgn
            for i in range(n):
                th2 = th + ang * (i + 1) / n
                pa = ca + math.sin(th2) * R * sgn
                pb = cb - math.cos(th2) * R * sgn
                pts.append((pa, pb, th2))
            a, b, th = pts[-1][0], pts[-1][1], th + ang
    arcs = [0.0]
    for i in range(1, len(pts)):
        arcs.append(arcs[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    return pts, arcs


def make_track(P, spec):
    F, L = P.F, P.L
    pts, arcs = centreline(spec)
    Ltot = arcs[-1]
    closed = spec.get("closed", True)
    gap = math.hypot(pts[-1][0] - pts[0][0], pts[-1][1] - pts[0][1])
    assert (not closed) or gap < 1.0, "%s: the centre line does not close (%.2f)" % (P.id, gap)
    if closed:
        pts[-1] = pts[0]
    half = spec["width"] / 2
    T = 1.2
    st = []  # stations: (centre world, right world, half, h, bank)
    for i, (a, b, th) in enumerate(pts):
        s = arcs[i]
        h = keyed(spec.get("height", []), s, Ltot, closed)
        bank = math.radians(keyed(spec.get("bank", []), s, Ltot, closed))
        fwd = F.dirw(math.cos(th), math.sin(th))
        right0 = cross(fwd, Y)  # to the right of travel, level
        # banking: the right edge up for a left turn (positive bank), the inside edge stays on the line's level
        right = add(mul(right0, math.cos(bank)), mul(Y, math.sin(bank)))
        c = F.at(a, b, h)
        st.append((c, unit(right), half, h, bank, fwd, s))
    # the deck: quads between stations (a box where the four corners make a plain rectangle)
    for i in range(len(st) - 1):
        c0, r0, w0 = st[i][0], st[i][1], st[i][2]
        c1, r1, w1 = st[i + 1][0], st[i + 1][1], st[i + 1][2]
        L0, R0 = sub(c0, mul(r0, w0)), add(c0, mul(r0, w0))
        L1, R1 = sub(c1, mul(r1, w1)), add(c1, mul(r1, w1))
        P.add(quad("Deck", L0, R0, R1, L1, T, L["dirt"] if spec.get("dirt") else L["deck"], spec.get("mat", "Asphalt")), "Deck")
    # what passes under each station (a crossing): another station within the deck's width, 6+ lower
    under = set()
    for i in range(len(st)):
        ci = st[i][0]
        for j in range(len(st)):
            if abs(i - j) < 4:
                continue
            cj = st[j][0]
            if math.hypot(ci[0] - cj[0], ci[2] - cj[2]) < half + st[j][2] + 4 and ci[1] - cj[1] > 6:
                under.add(i)
    # skirts under the raised edges (solid to the ground); over a crossing: two girders and the abutments' faces instead
    for i in range(len(st) - 1):
        for side in (-1, 1):
            e0 = add(st[i][0], mul(st[i][1], side * st[i][2]))
            e1 = add(st[i + 1][0], mul(st[i + 1][1], side * st[i + 1][2]))
            g0 = F.world.ground(e0[0], e0[2])
            if (e0[1] - T) - g0 < 0.55 and (e1[1] - T) - F.world.ground(e1[0], e1[2]) < 0.55:
                continue
            if i in under or (i + 1) in under:
                continue
            skirt(P, "Skirt", (e0[0], e0[1] - T, e0[2]), (e1[0], e1[1] - T, e1[2]), 1.0, L["body"], "Concrete", "Body")
    # under the bridge: girders along both edges, and an end wall where each run of crossing stations meets its skirts
    runs = []
    cur = []
    for i in range(len(st)):
        if i in under:
            cur.append(i)
        elif cur:
            runs.append(cur)
            cur = []
    if cur:
        runs.append(cur)
    for run in runs:
        i0, i1 = max(0, run[0] - 1), min(len(st) - 1, run[-1] + 1)
        for side in (-1, 1):
            for i in range(i0, i1):
                e0 = add(st[i][0], mul(st[i][1], side * (st[i][2] - 1.2)))
                e1 = add(st[i + 1][0], mul(st[i + 1][1], side * (st[i + 1][2] - 1.2)))
                P.add(box_between("Girder", (e0[0], e0[1] - T, e0[2]), (e1[0], e1[1] - T, e1[2]), 2.0, 2.4, Y, L["dark"], "Metal", over=0.3), "Body")
        for ie in (i0, i1):
            c, r, w = st[ie][0], st[ie][1], st[ie][2]
            gy = F.world.ground(c[0], c[2])
            top = c[1] - T - 0.05
            if top - gy > 1.0:
                fwd = st[ie][5]
                P.add(box("Abutment", (c[0], (top + gy - 1.0) / 2, c[2]), (r, Y, cross(r, Y)), (2 * w, top - gy + 1.0, 2.0), L["body"], "Concrete"), "Body")
    # the arches: start / finish and checkpoints (pylons on the ground outside the deck, a beam, a lit strip)
    cps = []
    def arch(idx, name, finish=False):
        c, r, w, h, bank, fwd, s = st[idx]
        lv = (r[0], 0.0, r[2])
        lv = unit(lv)
        span = w + 3.0
        top_h = 17.0
        tops = []
        for side in (-1, 1):
            foot = add(c, mul(lv, side * span))
            gy = F.world.ground(foot[0], foot[2])
            hgt = (c[1] + top_h) - (gy - 1.0)
            P.add(box("Pylon", (foot[0], gy - 1.0 + hgt / 2, foot[2]), (lv, Y, cross(lv, Y)), (2.2, hgt, 2.2), L["dark"], "Metal"), "Gates")
            P.add(box("Plinth", (foot[0], gy + 0.6, foot[2]), (lv, Y, cross(lv, Y)), (3.6, 2.4, 3.6), L["body"], "Concrete", sh=0), "Gates")
            tops.append((foot[0], c[1] + top_h, foot[2]))
        P.add(box_between("Beam", tops[0], tops[1], 2.2, 2.6, Y, L["dark"], "Metal", over=1.0), "Gates")
        lo0, lo1 = add(tops[0], (0.0, -2.7, 0.0)), add(tops[1], (0.0, -2.7, 0.0))
        P.add(box_between("GateLight", lo0, lo1, 1.0, 0.3, Y, L["accent"] if not finish else (240, 240, 240), "Neon", over=-1.2, sh=0), "Gates")
        if finish:
            # a chequered band on the beam's face: 8 tiles
            for k in range(8):
                q0 = lerp(tops[0], tops[1], (k + 0.08) / 8)
                q1 = lerp(tops[0], tops[1], (k + 0.92) / 8)
                off = mul(fwd, -1.2)
                P.add(box_between("Chequer", add(q0, off), add(q1, off), 0.3, 1.6, Y, (20, 20, 22) if k % 2 == 0 else (235, 235, 235), "SmoothPlastic", top=False, sh=0), "Gates")
        cpc = add(c, (0.0, 0.0, 0.0))
        cps.append({"box": cfr(cpc, fwd), "size": [2 * w + 8, 40, 10], "name": name})
    for k, s_cp in enumerate(spec["checkpoints"]):
        idx = min(range(len(st)), key=lambda i: abs(st[i][6] - s_cp))
        arch(idx, "CP%d" % (k + 1))
    arch(0, "Finish", True)
    # the paddock: an apron off the road to the start, the pit garage, the board, lamps
    ap = spec.get("apron", (-20, 20, 40))
    apron(P, ap[0], ap[1], ap[2], L["deck"])
    if spec.get("paddock"):
        pa = spec["paddock"]
        ground_box(P, "Paddock", pa[0], pa[1], pa[2], pa[3], -0.04, L["deck"], "Asphalt", "Paving")
        P.print_rect("paddock", pa[0], pa[1], pa[2], pa[3])
    if spec.get("garage"):
        ga = spec["garage"]
        foot = F.at(ga[0], ga[1], -0.04)
        front = F.dirw(ga[2], ga[3])
        P.kits.append({"name": "PitGarage", "at": list(foot), "front": list(front), "w": 30, "d": 22.5, "storeys": 1, "style": "B",
                       "look": spec.get("look", "town"), "roof": "flat", "doors": 1, "garage": True, "seed": spec.get("seed", 7)})
        P.print_world("garage", [F.xz(ga[0] + x, ga[1] + y) for x, y in ((-16, -12), (16, -12), (16, 12), (-16, 12))])
    bpos = spec.get("board", (30, 30))
    sign_board(P, "Board", F.at(bpos[0], bpos[1], 0), F.dirw(0, -1), 18, 10, P.name, L["dark"], board=True)
    for lp in spec.get("lamps", []):
        lamp(P, lp[0], lp[1], (lp[2], lp[3]))
    # tyre stacks on the outside of the turns (crashable), a few cones at the start
    for k, (a_, b_) in enumerate(spec.get("tyres", [])):
        tyre_stack(P, a_, b_)
    # the footprint: the deck's outline sampled (for the conflict checks and the picture)
    for i in range(0, len(st) - 1, 2):
        c0, r0, w0 = st[i][0], st[i][1], st[i][2]
        c1, r1, w1 = st[min(i + 2, len(st) - 1)][0], st[min(i + 2, len(st) - 1)][1], st[min(i + 2, len(st) - 1)][2]
        poly = [sub(c0, mul(r0, w0 + 3)), add(c0, mul(r0, w0 + 3)), add(c1, mul(r1, w1 + 3)), sub(c1, mul(r1, w1 + 3))]
        P.print_world("deck", [(q[0], q[2]) for q in poly])
    route = [[round(c[0][0], 1), round(c[0][1], 1), round(c[0][2], 1)] for c in st[::2]]
    P.row.update({
        "cps": cps, "laps": 1, "length": round(Ltot, 1), "route": route, "routeHalf": half + 16, "closed": closed,
        "start": cps[-1]["box"], "maxTime": round(Ltot / 30 + 30), "board": "Board",
    })
    P.notes.append("lap %.0f studs, %d deck stations, %d crossing stations, highest %.1f" % (Ltot, len(st), len(under), max(x[3] for x in st)))
    # ACTIVITIES 2 2026-11-23 (contract G2b): the START pad (stop on it = armed for this place): against the
    # paddock's side, off the way from the road to the track
    sp = spec["startpad"]
    start_pad(P, sp[0], sp[1], face=(sp[2], sp[3]))
    P.track_stations = st
    return st
