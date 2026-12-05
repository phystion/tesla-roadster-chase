r"""Gate G1's input: the WHOLE planned road network as data (flat, y = 0), from plan_overview.py's numbers.
python -I g1_network.py [variant]  ->  g1_network.json   (read by g1_traffic.lua in Studio; nothing is built)
Variants: "full" (every trunk carries traffic), "south" (stage 1 only: the island, its ring, grid and two bridges)."""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import plan_overview as P  # noqa: E402  (draws nothing on import: main() is called at its end; see below)

variant = sys.argv[1] if len(sys.argv) > 1 else "full"
nodes = {}        # name -> (x, z)
chains = []       # {name, kind, lanes, width, speed, nodes: [names], traffic}
signals = []
attach = []       # {node: new name, chain: existing chain | None, name: existing node | None, x, z}


def key(x, z):
    return ("MX%d_%d" % (round(x), round(z))).replace("-", "m")


def add(x, z):
    k = key(x, z)
    nodes[k] = (round(x, 2), round(z, 2))
    return k


def fillet(verts, radius, max_line, max_chord):
    """Polyline through verts with rounded inner corners; a point at most max_line apart."""
    out = [verts[0]]

    def line(b):
        a = out[-1]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L < 0.5:
            return
        n = max(1, math.ceil(L / max_line))
        for k in range(1, n + 1):
            out.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))

    for i in range(1, len(verts)):
        v = verts[i]
        if i == len(verts) - 1:
            line(v)
            break
        p, nx = verts[i - 1], verts[i + 1]
        ax, az = v[0] - p[0], v[1] - p[1]
        al = math.hypot(ax, az)
        ax, az = ax / al, az / al
        wx, wz = nx[0] - v[0], nx[1] - v[1]
        wl = math.hypot(wx, wz)
        wx, wz = wx / wl, wz / wl
        th = math.acos(max(-1, min(1, ax * wx + az * wz)))
        if th < 0.02:
            line(v)
            continue
        R = min(radius, 0.45 * min(al, wl) / math.tan(th / 2))
        t = R * math.tan(th / 2)
        s = (v[0] - ax * t, v[1] - az * t)
        line(s)
        sign = 1 if ax * wz - az * wx >= 0 else -1
        cx, cz = s[0] - az * R * sign, s[1] + ax * R * sign
        rx, rz = s[0] - cx, s[1] - cz
        n = max(2, math.ceil(R * th / max_chord))
        for k in range(1, n + 1):
            a = sign * th * k / n
            out.append((cx + rx * math.cos(a) - rz * math.sin(a), cz + rx * math.sin(a) + rz * math.cos(a)))
    return out


TURN = 150
# (the Coast Bridge runs beside the old Coast highway's bend for its first 250 studs: its traffic turns round 450 out)
STUBS = {"COAST BRIDGE": (450, 150)}
HW = dict(kind="highway", lanes=6, width=66, speed=95)
AV = dict(kind="road", lanes=4, width=52, speed=70)
ST = dict(kind="road", lanes=2, width=36, speed=55)


def chain(name, pts, props, traffic=True):
    names = [add(x, z) for x, z in pts]
    dedup = [names[0]]
    for n in names[1:]:
        if n != dedup[-1]:
            dedup.append(n)
    chains.append(dict(name=name, nodes=dedup, traffic=traffic, **props))
    return dedup


def city(tag, box, r, ring_pts):
    """A ring expressway (closed) with vertices at ring_pts, a street grid inside, links from the grid to the ring."""
    x0, z0, x1, z1 = box
    inset = 320
    gx0, gz0, gx1, gz1 = x0 + inset, z0 + inset, x1 - inset, z1 - inset
    nx = max(2, round((gx1 - gx0) / P.BLOCK[0]))
    nz = max(2, round((gz1 - gz0) / P.BLOCK[1]))
    xs = [gx0 + (gx1 - gx0) * i / nx for i in range(nx + 1)]
    zs = [gz0 + (gz1 - gz0) * k / nz for k in range(nz + 1)]
    wide_x = {round(nx / 3), round(2 * nx / 3)}
    wide_z = {round(nz / 2)}
    # links: the two wide avenues run on to the ring north and south; the wide street west and east
    link = []
    for i in wide_x:
        link += [((xs[i], gz0), (xs[i], z0)), ((xs[i], gz1), (xs[i], z1))]
    for k in wide_z:
        link += [((gx0, zs[k]), (x0, zs[k])), ((gx1, zs[k]), (x1, zs[k]))]
    stops = list(ring_pts) + [b for _, b in link]
    for sx, sz in stops:  # a junction must lie on a straight side, clear of the rounded corners
        assert (abs(sx - x0) < 1 or abs(sx - x1) < 1) and z0 + r + 50 <= sz <= z1 - r - 50 or (abs(sz - z0) < 1 or abs(sz - z1) < 1) and x0 + r + 50 <= sx <= x1 - r - 50, (tag, sx, sz)
    # the ring, clockwise from its north-west corner; a vertex at every stop on a straight side
    def side(a, b):
        on = [s for s in stops if abs((s[0] - a[0]) * (b[1] - a[1]) - (s[1] - a[1]) * (b[0] - a[0])) < 1 and min(a[0], b[0]) - 1 <= s[0] <= max(a[0], b[0]) + 1 and min(a[1], b[1]) - 1 <= s[1] <= max(a[1], b[1]) + 1]
        on.sort(key=lambda s: math.hypot(s[0] - a[0], s[1] - a[1]))
        return on
    corners = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    pts = []
    for c in range(4):
        a, b = corners[c], corners[(c + 1) % 4]
        ux, uz = (b[0] - a[0]) / math.hypot(b[0] - a[0], b[1] - a[1]), (b[1] - a[1]) / math.hypot(b[0] - a[0], b[1] - a[1])
        s0 = (a[0] + ux * r, a[1] + uz * r)
        s1 = (b[0] - ux * r, b[1] - uz * r)
        run = [s0] + side(a, b) + [s1]
        for q, w in zip(run, run[1:]):
            seg = fillet([q, w], 1, 300, 60)
            pts += seg if not pts else seg[1:]
        # the corner arc into the next side
        nb = corners[(c + 2) % 4]
        vx, vz = (nb[0] - b[0]) / math.hypot(nb[0] - b[0], nb[1] - b[1]), (nb[1] - b[1]) / math.hypot(nb[0] - b[0], nb[1] - b[1])
        cx, cz = s1[0] + vx * r, s1[1] + vz * r
        for k in range(1, 6):
            a2 = (math.pi / 2) * k / 6
            pts.append((cx + (s1[0] - cx) * math.cos(a2) + (b[0] - s1[0]) * math.sin(a2), cz + (s1[1] - cz) * math.cos(a2) + (b[1] - s1[1]) * math.sin(a2)))
    pts.append(pts[0])
    chain(tag + "Ring", pts, HW)
    for i, x in enumerate(xs):
        chain("%sAv%d" % (tag, i), [(x, z) for z in zs], AV if i in wide_x else ST)
    for k, z in enumerate(zs):
        chain("%sSt%d" % (tag, k), [(x, z) for x in xs], AV if k in wide_z else ST)
    for n, (a, b) in enumerate(link):
        chain("%sLink%d" % (tag, n), [a, b], AV)
    for i, x in enumerate(xs):
        for k, z in enumerate(zs):
            if i in wide_x or k in wide_z:
                signals.append(key(x, z))
    return len(xs), len(zs)


CITY_STOPS = {
    "A": [(-12800, -1800), (-15000, -3600), (-15000, 0)],
    "B": [(28200, -2200), (30500, -4100), (30500, -300)],
    "C": [(6500, 6400), (8250, 6400), (5500, 7650), (11000, 7650)],
}
TRUNK_ATTACH = {
    "WESTWAY": dict(chain="Coast"), "EASTWAY": dict(name="C2JE"), "NORTH SPUR": dict(name="RN_N"),
    "COAST BRIDGE": dict(name="C150"), "HALO BRIDGE": dict(name="C2BS_33"),
}
want_city = {"full": "ABC", "south": "C"}[variant]
want_trunk = {"full": None, "south": {"COAST BRIDGE", "HALO BRIDGE"}}[variant]
for (label, box, r), tag in zip(P.CITIES, "ABC"):
    if tag in want_city:
        n = city(tag, box, r, CITY_STOPS[tag])
        print("city", tag, "grid lines", n)
for name, pts, bridges in P.TRUNKS:
    if want_trunk is not None and name not in want_trunk:
        continue
    line = fillet(pts, 600, 400, 80)
    # G1's rule: a trunk's traffic stops one short edge (TURN studs) before each end, so no traffic band crosses another
    def stub(q, turn):
        # the point `turn` studs along q becomes its second point (points before it are dropped; one within 60 after it too)
        left = turn
        for k in range(len(q) - 1):
            (ax, az), (bx, bz) = q[k], q[k + 1]
            L = math.hypot(bx - ax, bz - az)
            if L >= left:
                cut = (ax + (bx - ax) * left / L, az + (bz - az) * left / L)
                return [q[0], cut] + (q[k + 1:] if L - left > 60 else q[k + 2:])
            left -= L
        raise AssertionError((name, turn))
    t0, t1 = STUBS.get(name, (TURN, TURN))
    line = stub(line, t0)
    line = stub(line[::-1], t1)[::-1]
    cname = "".join(w.capitalize() for w in name.split())
    got = chain(cname, line, HW)
    if name in TRUNK_ATTACH:
        attach.append(dict(node=got[0], x=line[0][0], z=line[0][1], **TRUNK_ATTACH[name]))

total = 0.0
by = {}
for c in chains:
    L = sum(math.hypot(nodes[b][0] - nodes[a][0], nodes[b][1] - nodes[a][1]) for a, b in zip(c["nodes"], c["nodes"][1:]))
    total += L
    by[c["kind"]] = by.get(c["kind"], 0) + L
out = dict(variant=variant, nodes=nodes, chains=chains, signals=sorted(set(signals)), attach=attach)
json.dump(out, open(os.path.join(HERE, "g1_network.json"), "w"))
print(variant, "nodes", len(nodes), "chains", len(chains), "edges", sum(len(c["nodes"]) - 1 for c in chains), "signals", len(set(signals)), "studs", round(total), {k: round(v) for k, v in by.items()})
