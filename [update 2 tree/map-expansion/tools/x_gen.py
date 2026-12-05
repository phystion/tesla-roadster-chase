# Contract X (side roads), offline: the generator. Turns the design (x_design.py: ROADS, PLACES) into nodes with
# levels, checks it, measures the coverage, draws the plan, and writes the layout's data block.
#   python -I x_gen.py <dump folder> [--heights heights.json] [--write] [--png out.png]
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import x_geom as G
import x_coverage as XC
import x_design as D

G_MAX = 0.07  # the steepest grade a side road takes (the contract: 8 % at most)
TEE_FLAT = 44.0  # studs each way of a T along its through road that lie level (the stem's mouth: 14 each side + 30)
G_STEP = 0.022  # the most a grade changes from one deck piece to the next
SMOOTH = 200.0  # studs: the window the ground is averaged over before the grade limits


class World:
    def __init__(self, folder):
        self.world, self.land, self.height, self.region = XC.load(folder)
        self.nodes = {k: (v[0], v[1], v[2]) for k, v in self.world["roads"]["nodes"].items()}
        self.chains = {}
        self.adj = {}
        for e in self.world["roads"]["edges"]:
            a, b, name = e[0], e[1], e[5]
            ch = self.chains.setdefault(name, [])
            if not ch:
                ch.append(a)
            if ch[-1] != a:
                ch.append(a)  # (a chain's edges come in order: a new start = a broken chain; keep going)
            ch.append(b)
            self.adj.setdefault(a, []).append(b)
            self.adj.setdefault(b, []).append(a)
        self.edges = self.world["roads"]["edges"]

    def ground(self, x, z):
        fx = (x - XC.X0) / XC.STEP
        fz = (z - XC.Z0) / XC.STEP
        i0 = int(math.floor(fx)); k0 = int(math.floor(fz))
        i0 = max(0, min(XC.NX - 2, i0)); k0 = max(0, min(XC.NZ - 2, k0))
        u = fx - i0; v = fz - k0
        h = self.height
        return float((h[k0, i0] * (1 - u) + h[k0, i0 + 1] * u) * (1 - v) + (h[k0 + 1, i0] * (1 - u) + h[k0 + 1, i0 + 1] * u) * v)

    def landd(self, x, z):
        fx = (x - XC.X0) / XC.STEP
        fz = (z - XC.Z0) / XC.STEP
        i0 = max(0, min(XC.NX - 2, int(math.floor(fx)))); k0 = max(0, min(XC.NZ - 2, int(math.floor(fz))))
        u = fx - i0; v = fz - k0
        h = self.land
        return float((h[k0, i0] * (1 - u) + h[k0, i0 + 1] * u) * (1 - v) + (h[k0 + 1, i0] * (1 - u) + h[k0 + 1, i0 + 1] * u) * v)


def chain_dir(W, chain, node):
    lst = W.chains[chain]
    i = lst.index(node)
    assert 0 < i < len(lst) - 1, "%s is an end of %s" % (node, chain)
    a, b = W.nodes[lst[i - 1]], W.nodes[lst[i + 1]]
    u = G.unit((b[0] - a[0], b[2] - a[2]))
    return u, lst, i


def slip_frame(W, chain, node, side):
    """the node's plan point, the outward normal on the road's side, the highway's own checks"""
    u, lst, i = chain_dir(W, chain, node)
    p = W.nodes[node]
    right = (-u[1], u[0])
    if side == "R":
        n = right
    elif side == "L":
        n = (-right[0], -right[1])
    else:  # "out": away from the chain's middle (a ring)
        cx = sum(W.nodes[k][0] for k in lst) / len(lst)
        cz = sum(W.nodes[k][2] for k in lst) / len(lst)
        n = right if G.dot(right, (p[0] - cx, p[2] - cz)) > 0 else (-right[0], -right[1])
    # the junction rule: a straight 140 + 50 each way (the lanes' room and clear of bends), level
    notes = []
    for j in (i - 1, i + 1):
        q = W.nodes[lst[j]]
        if math.hypot(q[0] - p[0], q[2] - p[2]) < 139.5:
            notes.append("edge %s-%s %.0f < 140" % (node, lst[j], math.hypot(q[0] - p[0], q[2] - p[2])))
    s = 0.0
    k = i
    while k > 0 and s < 190:
        a, b = W.nodes[lst[k - 1]], W.nodes[lst[k]]
        d = G.unit((b[0] - a[0], b[2] - a[2]))
        if abs(d[0] * u[1] - d[1] * u[0]) > 0.005 or abs(a[1] - p[1]) > 0.05:
            notes.append("not straight / level %.0f before" % s)
            break
        s += math.hypot(b[0] - a[0], b[2] - a[2])
        k -= 1
    s = 0.0
    k = i
    while k < len(lst) - 1 and s < 190:
        a, b = W.nodes[lst[k]], W.nodes[lst[k + 1]]
        d = G.unit((b[0] - a[0], b[2] - a[2]))
        if abs(d[0] * u[1] - d[1] * u[0]) > 0.005 or abs(b[1] - p[1]) > 0.05:
            notes.append("not straight / level %.0f after" % s)
            break
        s += math.hypot(b[0] - a[0], b[2] - a[2])
        k += 1
    return (p[0], p[2]), p[1], n, notes


def dead_frame(W, node):
    nb = W.adj[node]
    assert len(nb) == 1, "%s is not a dead end (%d neighbours)" % (node, len(nb))
    p, q = W.nodes[node], W.nodes[nb[0]]
    d = G.unit((p[0] - q[0], p[2] - q[2]))
    return (p[0], p[2]), p[1], d


def gate_point(e, nxt, radius):
    """the end of a join's straight stub: its own length, then as far again as the rounding of the corner after it
    takes (so the stub is straight for its whole length)"""
    if e["n"] is None:
        return None
    L = e["gate"]
    for _ in range(4):
        g = G.add(e["p"], G.mul(e["n"], L))
        leg = G.sub(nxt, g)
        if G.length(leg) < 1:
            return g
        th = math.acos(max(-1.0, min(1.0, G.dot(e["n"], G.unit(leg)))))
        if th < 0.01:
            return g
        R = min(radius, 0.45 * min(L, G.length(leg)) / math.tan(th / 2))
        need = e["gate"] + R * math.tan(th / 2)
        if abs(need - L) < 0.5:
            return g
        L = need
    return G.add(e["p"], G.mul(e["n"], L))


def tee_point(tgt, approx, ref, clear=60.0):
    """the T's node on the through road's line: the nearest point of a straight of it, `clear` or more from any
    corner; the normal toward `ref` (this road's first / last control point); how far it slid along the line"""
    line = tgt["line"]
    pl = [(q[0], q[1]) for q in line]
    S = G.arclen(pl)
    dist, i, u, q = G.project(pl, approx)
    s0 = S[i] + (S[i + 1] - S[i]) * u
    # the corners' places along the line (arc points and kinks)
    corners = [S[k] for k, p in enumerate(line) if p[2] == "a"] + [S[0] - 1e9, S[-1] + 1e9]
    corners.sort()
    best = None
    for k in range(len(corners) - 1):
        lo, hi = corners[k] + clear, corners[k + 1] - clear
        lo = max(lo, clear)
        hi = min(hi, S[-1] - clear)
        if hi < lo:
            continue
        # (between two corners every point is on one straight: no arc point in between)
        s = min(max(s0, lo), hi)
        if best is None or abs(s - s0) < abs(best - s0):
            best = s
    assert best is not None, "no straight on " + tgt["spec"]["name"]
    for k in range(len(S) - 1):
        if S[k] <= best <= S[k + 1]:
            uu = (best - S[k]) / max(1e-9, S[k + 1] - S[k])
            q = (pl[k][0] + (pl[k + 1][0] - pl[k][0]) * uu, pl[k][1] + (pl[k + 1][1] - pl[k][1]) * uu)
            t = G.unit((pl[k + 1][0] - pl[k][0], pl[k + 1][1] - pl[k][1]))
            break
    nn = (-t[1], t[0])
    if G.dot(nn, (ref[0] - q[0], ref[1] - q[1])) < 0:
        nn = (-nn[0], -nn[1])
    return q, nn, abs(best - s0)


def build(W, heights=None):
    """every road's line, nodes and levels; returns a dict name -> road"""
    out = {}
    by = {r["name"]: r for r in D.ROADS}
    tees = {}  # target road -> list of T points (pins)
    # pass 1 (lines without pins), pass 2 (the targets of T's with their T points as nodes)
    for pass_no in (1, 2, 3):
        for r in D.ROADS:
            res = dict(spec=r, notes=[])
            verts = []
            ends = []
            for which, j in (("start", r["start"]), ("end", r["end"])):
                kind = j[0]
                if kind == "slip":
                    # (the candidate the layout takes: the first, or the one `--join Road.start=k` names)
                    k = r.get("join_" + which, 1)
                    assert 1 <= k <= len(j[2]), "%s %s: no candidate %d" % (r["name"], which, k)
                    node = j[2][k - 1]
                    p, y, n, notes = slip_frame(W, j[1], node, j[3])
                    res["notes"] += ["%s %s: %s" % (which, node, s) for s in notes]
                    e = dict(kind="slip", node=node, chain=j[1], p=p, y=y, n=n, gate=D.GATE_SLIP, cands=j[2], side=j[3])
                elif kind == "dead":
                    p, y, n = dead_frame(W, j[1])
                    e = dict(kind="dead", node=j[1], p=p, y=y, n=n, gate=D.GATE_DEAD)
                elif kind == "tee":
                    tgt = out.get(j[1])
                    if tgt is None:
                        e = dict(kind="tee", target=j[1], p=j[2], y=0.0, n=None, gate=D.GATE_TEE)
                    else:
                        q, nn, shift = tee_point(tgt, j[2], r["ctrl"][0] if which == "start" else r["ctrl"][-1])
                        if shift > 1:
                            res["notes"].append("%s T on %s slid %.0f along it to a straight" % (which, j[1], shift))
                        e = dict(kind="tee", target=j[1], p=q, y=None, n=nn, gate=D.GATE_TEE)
                        if pass_no == 2:
                            tees.setdefault(j[1], []).append(q)
                elif kind == "end":
                    e = dict(kind="end", p=j[1], y=None, n=None, gate=0)
                ends.append(e)
            s, e = ends
            # each gate pushed out until the corner after it is rounded wholly beyond its straight
            sg = gate_point(s, r["ctrl"][0], r["radius"])
            eg = gate_point(e, r["ctrl"][-1], r["radius"])
            verts.append(s["p"])
            if sg:
                verts.append(sg)
            verts += r["ctrl"]
            if eg:
                verts.append(eg)
            verts.append(e["p"])
            pins = tees.get(r["name"], []) if pass_no == 3 else []
            # (a node TEE_FLAT each way of each T along this road's straight there: the deck pieces over the T's mouth
            # lie level between them)
            extra = []
            if pins:
                prev = [(q[0], q[1]) for q in out[r["name"]]["line"]]
                for q in pins:
                    dist, i, u, qq = G.project(prev, q)
                    tt = G.unit((prev[i + 1][0] - prev[i][0], prev[i + 1][1] - prev[i][1]))
                    for sgn in (-1, 1):
                        extra.append((q[0] + tt[0] * sgn * TEE_FLAT, q[1] + tt[1] * sgn * TEE_FLAT))
            line, arcs = G.fillet(verts, r["radius"], pins=pins + extra)
            keep = list(pins) + extra + [s["p"], e["p"]]
            line = G.clean(line, keep)
            # a slip join's first deck piece (the road data's edge from the highway's node) 104 or longer: RoadNetwork caps
            # the slip lanes' reach on it to 0.8 x its length - 2, and the lanes reach 80 (two pieces of the stub merged
            # into one while that keeps it 280 or shorter)
            for which in ("start", "end"):
                if (s if which == "start" else e)["kind"] != "slip":
                    continue
                pts = line if which == "start" else line[::-1]
                while len(pts) > 3 and pts[1][2] == "s" and math.hypot(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]) < 104:
                    a, b, c = pts[0], pts[1], pts[2]
                    u, v = G.unit((b[0] - a[0], b[1] - a[1])), G.unit((c[0] - b[0], c[1] - b[1]))
                    if abs(u[0] * v[1] - u[1] * v[0]) > 1e-4 or math.hypot(c[0] - a[0], c[1] - a[1]) > 280 or any(math.hypot(b[0] - q[0], b[1] - q[1]) < 0.01 for q in keep):
                        break
                    pts = [a] + pts[2:]
                line = pts if which == "start" else pts[::-1]
            res["start"], res["end"] = s, e
            res["line"] = line
            res["arcs"] = arcs
            res["pins"] = pins
            out[r["name"]] = res
    # levels: a through road before the roads that meet it in a T (their stems take its level there)
    order, seen = [], set()

    def visit(name):
        if name in seen:
            return
        seen.add(name)
        for e in (out[name]["start"], out[name]["end"]):
            if e["kind"] == "tee":
                visit(e["target"])
        order.append(name)
    for name in out:
        visit(name)
    for name in order:
        out[name]["levels"] = profile(W, out[name], out, heights)
    return out


def profile(W, res, roads, heights):
    line = res["line"]
    S = G.arclen([(p[0], p[1]) for p in line])
    total = S[-1]
    n = max(2, int(math.ceil(total / 8.0)) + 1)
    ss = np.linspace(0, total, n)
    xs = np.interp(ss, S, [p[0] for p in line])
    zs = np.interp(ss, S, [p[1] for p in line])
    res["on_heights"] = False
    if heights and res["spec"]["name"] in heights:
        g = np.array(heights[res["spec"]["name"]], dtype=float)
        if len(g) != n:
            res["notes"].append("heights file: %d samples, %d wanted: the dump's ground used" % (len(g), n))
            g = np.array([W.ground(x, z) for x, z in zip(xs, zs)])
        else:
            res["on_heights"] = True
    else:
        g = np.array([W.ground(x, z) for x, z in zip(xs, zs)])
    # the target: the ground averaged over SMOOTH, the road's own deck 0.6 over it (the plain's rule: deck top 0.4 at
    # node y 0 over ground -0.2)
    k = max(1, int(SMOOTH / 8.0))
    ker = np.ones(2 * k + 1) / (2 * k + 1)
    gp = np.pad(g, k, mode="edge")
    t = np.convolve(gp, ker, mode="valid") + 0.2  # node y = ground + 0.2 (deck top +0.6 over the ground)
    fixed = {}  # sample index -> y
    for which, e in (("start", res["start"]), ("end", res["end"])):
        if e["kind"] in ("slip", "dead"):
            y0 = e["y"]
        elif e["kind"] == "tee":
            tgt = roads.get(e["target"])
            y0 = None
            if tgt and "levels" in tgt:
                tl = tgt["line"]
                TS = G.arclen([(p[0], p[1]) for p in tl])
                dist, i, u, q = G.project([(p[0], p[1]) for p in tl], e["p"])
                y0 = tgt["levels"][i] * (1 - u) + tgt["levels"][i + 1] * u
            if y0 is None:
                y0 = W.ground(e["p"][0], e["p"][1]) + 0.2
        else:
            y0 = None
        if y0 is None:
            continue
        flat = e["gate"] + 40
        if which == "start":
            for i in range(n):
                if ss[i] <= flat:
                    fixed[i] = y0
        else:
            for i in range(n):
                if ss[i] >= total - flat:
                    fixed[i] = y0
    # a T on this road (another road's stem meets it): level over TEE_FLAT each way, so the stem's square end meets a
    # deck edge that is level along the mouth
    windows = []
    for q in res["pins"]:
        dist, i, u, qq = G.project([(p[0], p[1]) for p in line], q)
        sT = S[i] + (S[i + 1] - S[i]) * u
        windows.append([k for k in range(n) if abs(ss[k] - sT) <= TEE_FLAT + 10])

    def level_windows(y):
        for win in windows:
            if win:
                m = float(np.mean(y[win]))
                y[win] = m
    y = t.copy()
    for it in range(60):
        for i, v in fixed.items():
            y[i] = v
        level_windows(y)
        for i in range(1, n):
            ds = ss[i] - ss[i - 1]
            y[i] = min(max(y[i], y[i - 1] - G_MAX * ds), y[i - 1] + G_MAX * ds)
        for i in range(n - 2, -1, -1):
            ds = ss[i + 1] - ss[i]
            y[i] = min(max(y[i], y[i + 1] - G_MAX * ds), y[i + 1] + G_MAX * ds)
        # a little smoothing of the grade changes, not of the fixed stretches
        y2 = y.copy()
        y2[1:-1] = 0.25 * y[:-2] + 0.5 * y[1:-1] + 0.25 * y[2:]
        y = y2
    for i, v in fixed.items():
        y[i] = v
    level_windows(y)
    for i in range(1, n):
        ds = ss[i] - ss[i - 1]
        y[i] = min(max(y[i], y[i - 1] - G_MAX * ds), y[i - 1] + G_MAX * ds)
    # (the levels as the layout writes them: to the hundredth, as RoadNetwork's node lines hold them)
    y = np.round(y, 2)
    res["dense"] = dict(s=ss, x=xs, z=zs, g=g, y=y)
    # the nodes' levels
    return [float(np.interp(S[i], ss, y)) for i in range(len(line))]


def deck_parts(line):
    """how many deck parts city2/40_roads.lua lays for a line (lib.lua's L.quad: a box between two sections that are
    both square to the piece, else two triangles = four wedges)"""
    n = len(line)
    dirs = []
    for i in range(n - 1):
        dirs.append(G.unit((line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1])))
    def mitred(i):
        if i == 0 or i == n - 1:
            return False
        a, b = dirs[i - 1], dirs[i]
        return abs(a[0] * b[1] - a[1] * b[0]) > 1e-4 or G.dot(a, b) < 0
    parts = 0
    for i in range(n - 1):
        parts += 4 if (mitred(i) or mitred(i + 1)) else 1
    return parts


# KEEP CLEAR (the contract's list; the boxes from the layouts, grown): x0, x1, z0, z1, name
KEEP = [
    (-2800 - 320, 4000 + 320, -2400 - 320, 3600, "the old map's terrain box and its seam"),
    (-300 - 250, 1300 + 250, -7400 - 250, -4200 + 250, "Jackpot City's box (the Z2 rework) + 250"),
    (-15300 - 33 - 250, -10900 + 33 + 250, -3600 - 33 - 250, 0 + 33 + 250, "Neon Harbor's ring road + 250 (the Z1 rework)"),
    (-10900, -9700, -3400, -200, "Neon Harbor's docks' apron (Z1)"),
    (-7400 - 120, -6200 + 120, 200 - 120, 1000 + 120, "the west town + 120"),
    (7300 - 120, 8500 + 120, 800 - 120, 1600 + 120, "the east town + 120"),
    (700 - 150, 1900 + 150, -3500 - 150, -2700 + 150, "the north town + 150"),
    (6500 - 500, 6500 + 500, -4000 - 500, -4000 + 500, "the farm (Map.MXLand.Farm at (6500, -4000))"),
]
# the city ring roads and Halo City's beltway: a side road keeps RING_CLEAR or more from their line but where it joins
RINGS = ["WRing", "ERing", "CRing", "BeltN", "BeltS"]
RING_CLEAR = 200.0
# the road stunt pieces (reports/S.md: the stand-in's places; the place's own may differ: the builder's "dry" checks
# what stands)
STUNTS = [(4221, -5480), (-700, -7253), (-3352, -258), (8214, -4544), (360, -1814), (-5115, -343), (-97, -3845), (-2524, -110),
          (-6203, 0), (3561, -5480), (-261, -8251), (9603, 576), (8940, 7300), (8914, 4800), (7993, 7300), (6960, 7300), (6013, 7300),
          (-13314, 0), (-13386, -3600), (2749, -5386)]

# WHAT STANDS, AS STUDIO MEASURED IT (2026-11-22, the coordinator: reports/X_obstacles_from_studio.csv: kind, name, centre,
# its bounding box's size along its own x / z, yaw): the stunt bays, the road stunt pieces, the roadside stops, the
# windmills, the banks and stores. Each is kept clear as a box grown by the coordinator's margins: a bay or a stop by 40
# all round, a road stunt piece by 150 along the highway (its long side) each end and 60 across, a windmill by 30, a bank
# or a store by 40. A join keeps its lanes 150+ along the highway from any of them on its side and its node 150+ from
# any across the highway (join_rule).
OBST_CSV = os.path.join(os.path.dirname(HERE), "reports", "X_obstacles_from_studio.csv")


def load_obstacles(path=OBST_CSV):
    import csv
    out = []
    if not os.path.exists(path):
        return out
    for row in csv.DictReader(open(path)):
        cx, cz = float(row["centre_x"]), float(row["centre_z"])
        sx, sz, yaw = float(row["box_size_x"]), float(row["box_size_z"]), math.radians(float(row["yaw_deg"]))
        ax = (math.cos(yaw), -math.sin(yaw))  # (Roblox: CFrame.Angles(0, yaw, 0) turns its x axis here)
        az = (math.sin(yaw), math.cos(yaw))
        kind = row["kind"]
        # the long side first: (along, half along, across, half across)
        if sz >= sx:
            u, hu, v, hv = az, sz / 2, ax, sx / 2
        else:
            u, hu, v, hv = ax, sx / 2, az, sz / 2
        if kind.startswith("RoadStunts"):
            gu, gv = 150, 60
        elif kind.startswith("Windmill"):
            gu = gv = 30
        else:
            gu = gv = 40
        corners = [(cx + u[0] * hu * i + v[0] * hv * k, cz + u[1] * hu * i + v[1] * hv * k) for i, k in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        out.append(dict(kind=kind, name=row["name"], c=(cx, cz), u=u, v=v, hu=hu, hv=hv, gu=gu, gv=gv, corners=corners))
    return out


OBST = load_obstacles()


def obstacle_at(x, z, extra=0.0):
    """the obstacle whose grown box (+ extra all round) holds (x, z), or None"""
    for o in OBST:
        rx, rz = x - o["c"][0], z - o["c"][1]
        if abs(rx * o["u"][0] + rz * o["u"][1]) <= o["hu"] + o["gu"] + extra and abs(rx * o["v"][0] + rz * o["v"][1]) <= o["hv"] + o["gv"] + extra:
            return o
    return None


def join_rule(W, chain, node, n, exit_len, merge_len, reach):
    """the coordinator's join rule at a highway node: obstacles reaching into the join's side (the deck's edge out to 150)
    150+ along the highway from its lanes' stretch (exit + reach before the node, merge + reach after: the longer both
    ways); obstacles only across the highway 150+ along from the node. Returns the problems."""
    lst = W.chains[chain]
    i = lst.index(node)
    p = W.nodes[node]
    a, b = W.nodes[lst[i - 1]], W.nodes[lst[i + 1]]
    u = G.unit((b[0] - a[0], b[2] - a[2]))
    side = 1 if G.dot((-u[1], u[0]), n) > 0 else -1
    lane = max(exit_len, merge_len) + reach
    out = []
    for o in OBST:
        al = [G.dot((q[0] - p[0], q[1] - p[2]), u) for q in o["corners"]]
        ac = [side * G.dot((q[0] - p[0], q[1] - p[2]), (-u[1], u[0])) for q in o["corners"]]
        if min(ac) > 33 + 150 or max(ac) < -(33 + 150):
            continue
        same = max(ac) > 0
        gap = max(min(al) - lane, -lane - max(al)) if same else max(min(al), -max(al))
        if gap < 150:
            out.append("%s %s %.0f along from the %s (150 wanted, %s side)" % (o["kind"], o["name"], gap, "lanes" if same else "node", "its" if same else "the other"))
    return out


def check(W, roads):
    """the layout's rules, offline: every problem as a line"""
    probs = []
    joins = {}  # road -> the standing nodes it joins (a segment of a standing road ending there is its junction)
    for name, r in roads.items():
        js = set()
        for e in (r["start"], r["end"]):
            if e["kind"] in ("slip", "dead"):
                js.add(e["node"])
        joins[name] = js
    # standing roads' segments (the road data), with their end nodes
    std = []
    for e in W.edges:
        a, b = W.nodes[e[0]], W.nodes[e[1]]
        std.append(((a[0], a[2]), (b[0], b[2]), e[3] / 2.0, e[0], e[1], e[5], (a[1] + b[1]) / 2))
    # grid buckets for speed
    from collections import defaultdict
    buck = defaultdict(list)
    for k, s in enumerate(std):
        x0, x1 = min(s[0][0], s[1][0]) - 200, max(s[0][0], s[1][0]) + 200
        z0, z1 = min(s[0][1], s[1][1]) - 200, max(s[0][1], s[1][1]) + 200
        for gx in range(int(x0 // 512), int(x1 // 512) + 1):
            for gz in range(int(z0 // 512), int(z1 // 512) + 1):
                buck[(gx, gz)].append(k)
    # the piers under the standing raised decks over land (city2/40_roads.lua: every pierStep along a chain with piers,
    # 3 x 3 each side of the line at 18 for a highway, 0 for a street; only where the ground is 4+ under the deck)
    piers = []
    for reg in W.world["regions"].values():
        for ch in reg["chains"]:
            if not ch.get("piers"):
                continue
            step = ch.get("pierStep") or 72
            pts = ch["pts"]
            arc = 0.0
            k0 = 1
            for i in range(len(pts) - 1):
                a, b = pts[i], pts[i + 1]
                L = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2)
                while k0 * step < arc + L:
                    u = (k0 * step - arc) / L
                    x, y, z = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u
                    if W.landd(x, z) < 0 and y - W.ground(x, z) > 4:
                        t = G.unit((b[0] - a[0], b[2] - a[2]))
                        for sx in ((-18, 18) if ch["kind"] == "highway" else (0,)):
                            piers.append((x - t[1] * sx, z + t[0] * sx, ch["name"]))
                    k0 += 1
                arc += L
    ringlines = {nm: [(W.nodes[n][0], W.nodes[n][2]) for n in W.chains[nm]] for nm in RINGS if nm in W.chains}
    for name, r in roads.items():
        line = [(p[0], p[1]) for p in r["line"]]
        lv = r["levels"]
        for i in range(len(line) - 1):
            p0, p1 = line[i], line[i + 1]
            cand = set()
            for gx in range(int(min(p0[0], p1[0]) // 512), int(max(p0[0], p1[0]) // 512) + 1):
                for gz in range(int(min(p0[1], p1[1]) // 512), int(max(p0[1], p1[1]) // 512) + 1):
                    cand.update(buck.get((gx, gz), []))
            # (its own junction: only its piece that starts at the joined node, against the joined road's pieces that
            # meet that node; every other piece keeps clear of every standing deck, the joined road's too: a road
            # that crossed its own highway near the join was let through here before 2026-11-22's follow-up)
            here = set()
            if i == 0 and r["start"]["kind"] in ("slip", "dead"):
                here.add(r["start"]["node"])
            if i == len(line) - 2 and r["end"]["kind"] in ("slip", "dead"):
                here.add(r["end"]["node"])
            for k in cand:
                s = std[k]
                if s[3] in here or s[4] in here:
                    continue
                if s[6] > (lv[i] + lv[i + 1]) / 2 + 30:
                    continue  # (a deck high over this road: its piers are checked below)
                d = G.seg_seg(p0, p1, s[0], s[1])
                need = D.HALF + s[2] + 6
                if d < need:
                    probs.append("%s comes within %.0f of %s (%s-%s) near (%.0f, %.0f): needs %.0f" % (name, d, s[5], s[3], s[4], p0[0], p0[1], need))
                    break
        for (px, pz, pn) in piers:
            for i in range(len(line) - 1):
                if abs(line[i][0] - px) > 300 or abs(line[i][1] - pz) > 300:
                    continue
                d = G.seg_dist(line[i][0], line[i][1], line[i + 1][0], line[i + 1][1], px, pz)
                if d < D.HALF + 3 + 10:
                    probs.append("%s within %.0f of a pier of %s at (%.0f, %.0f)" % (name, d, pn, px, pz))
                    break
        # the rings: RING_CLEAR from their line but within 500 of its own join to it
        own = [W.nodes[e["node"]] for e in (r["start"], r["end"]) if e["kind"] == "slip"]
        for rn, rl in ringlines.items():
            for i, p in enumerate(line):
                if any(math.hypot(p[0] - q[0], p[1] - q[2]) < 500 for q in own):
                    continue
                d = min(G.seg_dist(rl[k][0], rl[k][1], rl[k + 1][0], rl[k + 1][1], p[0], p[1]) for k in range(len(rl) - 1))
                if d < RING_CLEAR:
                    probs.append("%s node %d (%.0f, %.0f) is %.0f from %s (%.0f wanted)" % (name, i, p[0], p[1], d, rn, RING_CLEAR))
                    break
        # keep-clear boxes: every node (but within 400 of its own join's node)
        joinp = [W.nodes[e["node"]] for e in (r["start"], r["end"]) if e["kind"] in ("slip", "dead")]
        for i, p in enumerate(line):
            if any(math.hypot(p[0] - q[0], p[1] - q[2]) < 400 for q in joinp):
                continue
            for (x0, x1, z0, z1, what) in KEEP:
                if x0 <= p[0] <= x1 and z0 <= p[1] <= z1:
                    probs.append("%s node %d (%.0f, %.0f) in %s" % (name, i, p[0], p[1], what))
                    break
        # what stands (Studio's measures, grown): no deck within them, sampled every 4 studs along the line
        if OBST:
            hit = {}
            for i in range(len(line) - 1):
                L = math.hypot(line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1])
                for k in range(int(L // 4) + 1):
                    x = line[i][0] + (line[i + 1][0] - line[i][0]) * min(1.0, 4 * k / max(L, 1e-9))
                    z = line[i][1] + (line[i + 1][1] - line[i][1]) * min(1.0, 4 * k / max(L, 1e-9))
                    o = obstacle_at(x, z, D.HALF)
                    if o and o["name"] + o["kind"] not in hit:
                        hit[o["name"] + o["kind"]] = (x, z)
                        probs.append("%s comes into %s %s's keep-clear box at (%.0f, %.0f)" % (name, o["kind"], o["name"], x, z))
        else:
            for (sx, sz) in STUNTS:
                for i in range(len(line) - 1):
                    d = G.seg_dist(line[i][0], line[i][1], line[i + 1][0], line[i + 1][1], sx, sz)
                    if d < 350:
                        probs.append("%s within %.0f of the stunt piece at (%d, %d)" % (name, d, sx, sz))
                        break
        # the coordinator's join rule at each highway join
        for which, e in (("start", r["start"]), ("end", r["end"])):
            if e["kind"] == "slip":
                ex, mg = r["spec"].get("lanes", (110, 110))
                for msg in join_rule(W, e["chain"], e["node"], e["n"], ex, mg, 80):
                    probs.append("%s %s join %s: %s" % (name, which, e["node"], msg))
        # the shore: every node 120 or more inland (the beach and the sea floor's slope begin there)
        for i, p in enumerate(line):
            ld = W.landd(p[0], p[1])
            if ld > -120 and not (r["start"]["kind"] in ("slip", "dead") and i < 3) and not (r["end"]["kind"] in ("slip", "dead") and i > len(line) - 4):
                probs.append("%s node %d (%.0f, %.0f) is %.0f from the shore (land %s)" % (name, i, p[0], p[1], -ld, "yes" if ld < 0 else "NO"))
                break
    # my roads against each other: no two closer than their half widths + 6 but at their own T's
    names = list(roads)
    for a in range(len(names)):
        for b in range(a + 1, len(names)):
            ra, rb = roads[names[a]], roads[names[b]]
            la = [(p[0], p[1]) for p in ra["line"]]
            lb = [(p[0], p[1]) for p in rb["line"]]
            # (where one meets the other in a T: only the stem's piece that ends at the T node against the through road's
            # two pieces that meet that node; anything else of the two keeps clear)
            meet = set()  # (i, k) pairs of pieces allowed to touch
            for (r1, l1, r2, l2, swap) in ((ra, la, rb, lb, False), (rb, lb, ra, la, True)):
                for which, e in (("start", r1["start"]), ("end", r1["end"])):
                    if e["kind"] == "tee" and e.get("target") == r2["spec"]["name"]:
                        si = 0 if which == "start" else len(l1) - 2
                        hits = [k for k, q in enumerate(l2) if math.hypot(q[0] - e["p"][0], q[1] - e["p"][1]) < 0.5]
                        for kk in hits:
                            for tk in (kk - 1, kk):
                                if 0 <= tk < len(l2) - 1:
                                    meet.add((tk, si) if swap else (si, tk))
            for i in range(len(la) - 1):
                for k in range(len(lb) - 1):
                    if max(abs(la[i][0] - lb[k][0]), abs(la[i][1] - lb[k][1])) > 600:
                        continue
                    d = G.seg_seg(la[i], la[i + 1], lb[k], lb[k + 1])
                    if d < 2 * D.HALF + 6 and (i, k) not in meet:
                        probs.append("%s and %s come within %.0f near (%.0f, %.0f)" % (names[a], names[b], d, la[i][0], la[i][1]))
    # T points on a straight of the through road, 50 or more from an arc's ends
    for name, r in roads.items():
        for e in (r["start"], r["end"]):
            if e["kind"] == "tee":
                tgt = roads[e["target"]]
                line = tgt["line"]
                for i, p in enumerate(line):
                    if math.hypot(p[0] - e["p"][0], p[1] - e["p"][1]) < 0.5:
                        S = G.arclen([(q[0], q[1]) for q in line])
                        for k, q in enumerate(line):
                            if q[2] == "a" and abs(S[k] - S[i]) < 50:
                                probs.append("%s's T on %s at (%.0f, %.0f) is %.0f from a bend" % (name, e["target"], e["p"][0], e["p"][1], abs(S[k] - S[i])))
                                break
                        break
                else:
                    probs.append("%s's T on %s is not a node of it" % (name, e["target"]))
    # grades
    for name, r in roads.items():
        line, lv = r["line"], r["levels"]
        for i in range(len(line) - 1):
            run = math.hypot(line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1])
            if run > 0.1 and abs(lv[i + 1] - lv[i]) / run > 0.08 + 1e-6:
                probs.append("%s steeper than 8 %% at node %d (%.1f %%)" % (name, i, 100 * abs(lv[i + 1] - lv[i]) / run))
                break
            if run < 12:
                probs.append("%s has a deck piece %.1f long at node %d" % (name, run, i))
    return probs


# the mainland's desert (layouts/main.lua DESERT): its places wear the desert's look
DESERT = [(-2600, -3300), (-3300, -6300), (-1500, -8000), (2000, -8000), (3900, -6500), (3600, -3500), (1500, -3100)]


def in_poly(poly, x, z):
    inside = False
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[1] > z) != (b[1] > z) and x < a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]):
            inside = not inside
    return inside


def style_of(region, x, z):
    if region == "west":
        return "harbour"
    if region == "east":
        return "snow"
    if region == "south":
        return "beach"
    return "desert" if in_poly(DESERT, x, z) else "grass"


def place_frames(W, roads):
    """each place squared to its road: { id, kind, style, road, front (x, z), n (away from the road), t (along it),
    centre, w, d, corners, yaw } and its problems"""
    out, probs = [], []
    for P in D.PLACES:
        r = roads[P["road"]]
        line = [(p[0], p[1]) for p in r["line"]]
        dist, i, u, q = G.project(line, P["at"])
        a, b = line[i], line[i + 1]
        t = G.unit((b[0] - a[0], b[1] - a[1]))
        rel = (P["at"][0] - q[0], P["at"][1] - q[1])
        S = G.arclen(line)
        sq = S[i] + (S[i + 1] - S[i]) * u
        at_end = r["end"]["kind"] == "end" and sq > S[-1] - 30
        if at_end:
            q = line[-1]
            t = G.unit((line[-1][0] - line[-2][0], line[-1][1] - line[-2][1]))
            sq = S[-1]
        # the road's level where the place meets it (its yard's ground: this + W.SURF)
        roadY = float(np.interp(sq, r["dense"]["s"], r["dense"]["y"]))
        if at_end:
            n = t  # (beyond the road's end: the place faces back along it)
            t2 = (-n[1], n[0])
            front = G.add(q, G.mul(n, P["gap"]))
        else:
            nn = (-t[1], t[0])
            n = nn if G.dot(rel, nn) >= 0 else (-nn[0], -nn[1])
            t2 = (-n[1], n[0])  # (the place's own "along": n turned a quarter, as 68_rural_places.lua turns it)
            front = G.add(q, G.mul(n, D.HALF + P["gap"]))
        centre = G.add(front, G.mul(n, P["d"] / 2))
        hw, hd = P["w"] / 2, P["d"] / 2
        corners = [G.add(G.add(centre, G.mul(t2, sx * hw)), G.mul(n, sz * hd)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        yaw = math.atan2(-n[0], -n[1])  # (the place looks at the road: LookVector = -n)
        st = P.get("style") or style_of(D_REGION[P["road"]], centre[0], centre[1])
        pl = dict(id=P["id"], kind=P["kind"], style=st, road=P["road"], front=front, n=n, t=t2, centre=centre, w=P["w"], d=P["d"],
                  corners=corners, at_end=at_end, opts={k: v for k, v in P.items() if k not in ("id", "kind", "road", "at", "w", "d", "style")},
                  ground=None, roadY=roadY, s=sq)
        # a harbour's pier: from the middle of its back edge on out, past the shore into water 6+ deep (the sea floor
        # falls to -4.6 36 off the shore and to the floor -22 by 150 off it: 90 past the shore is about -9)
        if P["kind"] == "harbour":
            # toward the sea: the way the shore distance grows fastest from the footprint's middle (rays every 15
            # degrees, 160 out), squared to the place's own axes (its pier runs square to one of its edges)
            best = None
            for k in range(24):
                a = k * math.pi / 12
                v = (math.cos(a), math.sin(a))
                ld = W.landd(centre[0] + v[0] * 160, centre[1] + v[1] * 160)
                if best is None or ld > best[0]:
                    best = (ld, v)
            v = best[1]
            axes = [(n, P["d"] / 2), ((-n[0], -n[1]), P["d"] / 2), (t2, P["w"] / 2), ((-t2[0], -t2[1]), P["w"] / 2)]
            ax, half = max(axes, key=lambda q: G.dot(q[0], v))
            assert G.dot(ax, (-n[0], -n[1])) < 0.99, P["id"] + ": its sea lies behind its road"
            start = G.add(centre, G.mul(ax, half))
            L = 0.0
            while W.landd(start[0] + ax[0] * L, start[1] + ax[1] * L) < 90 and L < 400:
                L += 5
            pl["opts"]["pier"] = max(P.get("pier", 0), L)
            pl["pier_dir"] = ax
            pl["pier_start"] = start
            pl["pier_end"] = G.add(start, G.mul(ax, pl["opts"]["pier"]))
            # (the pier's way in the place's own frame: 1 = n (its back edge), 2 = +t, 3 = -t)
            pl["opts"]["pierSide"] = 1 if G.dot(ax, n) > 0.99 else (2 if G.dot(ax, t2) > 0.99 else 3)
        out.append(pl)
    return out


D_REGION = {r["name"]: r["region"] for r in D.ROADS}


def place_checks(W, roads, places):
    probs = []
    # every road segment, mine and standing, as (a, b, half, name)
    segs = []
    for e in W.edges:
        A, B = W.nodes[e[0]], W.nodes[e[1]]
        if (A[1] + B[1]) / 2 > 30 + max(W.ground(A[0], A[2]), W.ground(B[0], B[2])):
            continue  # (a deck high over the land: the sky city)
        segs.append(((A[0], A[2]), (B[0], B[2]), e[3] / 2.0, e[5]))
    for name, r in roads.items():
        line = r["line"]
        for i in range(len(line) - 1):
            segs.append(((line[i][0], line[i][1]), (line[i + 1][0], line[i + 1][1]), D.HALF, name))
    for pl in places:
        cs = pl["corners"]
        # sample the footprint's edges and inside
        pts = []
        for k in range(4):
            a, b = cs[k], cs[(k + 1) % 4]
            for f in range(0, 11):
                pts.append((a[0] + (b[0] - a[0]) * f / 10, a[1] + (b[1] - a[1]) * f / 10))
        pts.append(pl["centre"])
        worst = 1e9
        who = None
        for (A, B, h, nm) in segs:
            if abs(A[0] - pl["centre"][0]) > 900 or abs(A[1] - pl["centre"][1]) > 900:
                continue
            for p in pts:
                d = G.seg_dist(A[0], A[1], B[0], B[1], p[0], p[1]) - h
                if d < worst:
                    worst, who = d, nm
            # a road through the footprint
            for k in range(4):
                if G.seg_seg(A, B, cs[k], cs[(k + 1) % 4]) < 0.01 and nm != pl["road"]:
                    probs.append("%s: %s crosses its footprint" % (pl["id"], nm))
        need = 8.0 if True else 0
        if worst < need and who != pl["road"]:
            probs.append("%s: its footprint is %.0f from %s's deck" % (pl["id"], worst, who))
        if who == pl["road"] and worst < D.HALF and not pl["at_end"]:
            probs.append("%s: on its own road's deck (%.0f)" % (pl["id"], worst))
        # on land (a harbour's pier reaches out beyond its back edge: its footprint must be land)
        for p in pts:
            ld = W.landd(p[0], p[1])
            if ld > -15:
                probs.append("%s: its footprint reaches the shore at (%.0f, %.0f) (%.0f)" % (pl["id"], p[0], p[1], ld))
                break
        for (x0, x1, z0, z1, what) in KEEP:
            if any(x0 <= p[0] <= x1 and z0 <= p[1] <= z1 for p in pts):
                probs.append("%s: in %s" % (pl["id"], what))
        if OBST:
            # (inside the footprint too: its edges every tenth and a grid of its inside)
            inner = [G.add(G.add(pl["centre"], G.mul(pl["t"], pl["w"] * (a / 4.0 - 0.5))), G.mul(pl["n"], pl["d"] * (b / 4.0 - 0.5))) for a in range(5) for b in range(5)]
            for p in pts + inner:
                o = obstacle_at(p[0], p[1])
                if o:
                    probs.append("%s: in %s %s's keep-clear box" % (pl["id"], o["kind"], o["name"]))
                    break
        else:
            for (sx, sz) in STUNTS:
                if math.hypot(sx - pl["centre"][0], sz - pl["centre"][1]) < 450:
                    probs.append("%s: within 450 of the stunt piece at (%d, %d)" % (pl["id"], sx, sz))
        for sid, p in W.world["places"].get("spots", {}).items():
            if math.hypot(p[0] - pl["centre"][0], p[2] - pl["centre"][1]) < max(pl["w"], pl["d"]) / 2 + 60:
                probs.append("%s: near the quest spot %s" % (pl["id"], sid))
        # a harbour's pier: off its back edge into water 90 off the shore, 300 long at most, crossing no road
        if pl["kind"] == "harbour":
            back = pl["pier_start"]
            L = pl["opts"]["pier"]
            if L > 300:
                probs.append("%s: its pier would be %.0f long (the shore is far behind it)" % (pl["id"], L))
            if W.landd(pl["pier_end"][0], pl["pier_end"][1]) < 60:
                probs.append("%s: its pier ends on land or in shallows (%.0f off the shore)" % (pl["id"], W.landd(pl["pier_end"][0], pl["pier_end"][1])))
            for (A, B, h, nm) in segs:
                if abs(A[0] - back[0]) > 900 or abs(A[1] - back[1]) > 900:
                    continue
                if G.seg_seg(A, B, back, pl["pier_end"]) < h + 12:
                    probs.append("%s: its pier comes within 12 of %s" % (pl["id"], nm))
                    break
    for i in range(len(places)):
        for k in range(i + 1, len(places)):
            a, b = places[i], places[k]
            if math.hypot(a["centre"][0] - b["centre"][0], a["centre"][1] - b["centre"][1]) < (max(a["w"], a["d"]) + max(b["w"], b["d"])) / 2 + 30:
                probs.append("%s and %s overlap or touch" % (a["id"], b["id"]))
    return probs


def segments(roads):
    segs = []
    for name, r in roads.items():
        line = r["line"]
        for i in range(len(line) - 1):
            segs.append((line[i][0], line[i][1], line[i + 1][0], line[i + 1][1], D.HALF))
    return segs


if __name__ == "__main__":
    folder = sys.argv[1]
    W = World(folder)
    heights = None
    if "--heights" in sys.argv:
        heights = json.load(open(sys.argv[sys.argv.index("--heights") + 1]))
    roads = build(W, heights)
    total, parts = 0.0, 0
    for name, r in roads.items():
        L = G.arclen([(p[0], p[1]) for p in r["line"]])[-1]
        total += L
        pp = deck_parts(r["line"])
        parts += pp
        cut = r["dense"]["y"] - 0.2 - r["dense"]["g"]
        print("%-16s %6.0f studs %3d nodes %4d deck parts  cut %5.1f fill %5.1f  %s" % (name, L, len(r["line"]), pp, -cut.min() if cut.min() < 0 else 0, cut.max() if cut.max() > 0 else 0,
              "; ".join(r["notes"])))
    print("TOTAL %.0f studs, %d deck parts" % (total, parts))
    for p in check(W, roads):
        print("PROBLEM:", p)
    places = place_frames(W, roads)
    for p in place_checks(W, roads, places):
        print("PLACE PROBLEM:", p)
    segs = np.array(segments(roads), dtype=float)
    d0 = np.load(os.path.join(folder, "dist_before.npy"))
    d1 = XC.dist_field(segs, base=d0)
    d1 = XC.box_field([pl["corners"] for pl in places], d1)
    st, cov, exc, bad = XC.coverage(d1, W.land, W.height, W.region)
    print(json.dumps(st))
    np.save(os.path.join(folder, "dist_after.npy"), d1)
    with open(os.path.join(folder, "rural_segs.json"), "w") as f:
        json.dump({"segments": segs.tolist(), "footprints": [pl["corners"] for pl in places]}, f)
