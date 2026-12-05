# tools/f2_look_heights.py (contract F2): heights round one slip join: the highway's and the road's deck tops, the slip
# pieces' tops, the nose and barrier pieces near it, in the join's own frame (s along the highway's driving direction on
# that side, t out toward the road). Read only.
#   python -I tools/f2_look_heights.py <side index | node>
import sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

rows = G.load_dump()
net = G.load_net()
key = sys.argv[1]
side = None
for i, s in enumerate(net["sides"]):
    if (key.isdigit() and i + 1 == int(key)) or s["node"] == key:
        side = s
        break
J = np.array(side["J"])
nodes = net["nodes"]
e = side["inEdge"]
other = e["b"] if e["a"] == side["node"] else e["a"]
along = G.unit(G.flat(J - np.array(nodes[other])))
out = G.unit(G.flat(np.array(side["S"]) - J))
right = np.cross(along, [0, 1, 0])
right = right / np.linalg.norm(right)
if right @ out < 0:
    right = -right
print("side", side["node"], side["street"], "road", side["edge"]["road"], side["edge"]["width"], "hw", side["inEdge"]["road"], side["inEdge"]["width"], "J", J, "along", along.round(3), "right", right.round(3))


def st(q):
    d = np.asarray(q) - J
    return float(d @ along), float(d @ right), float(q[1])


for b in G.boxes(rows):
    s, t, y = st(b.p)
    if abs(s) < 140 and -40 < t < 140:
        if b.k in ("deck", "nose", "barrier"):
            a0, a1 = b.ends()
            print("%-8s %-22s %-10s s=%7.1f t=%7.1f top=%.3f bottom=%.3f size=%s ends s/t: (%.1f,%.1f) (%.1f,%.1f)" % (
                b.k, b.f, b.c, s, t, b.top_y(), b.bottom_y(), b.s.round(2).tolist(), *st(a0)[:2], *st(a1)[:2]))
slipt = []
for b in G.boxes(rows, "slip"):
    s, t, y = st(b.p)
    if abs(s) < 140 and -40 < t < 140:
        slipt.append((s, t, b.top_y(), b.s[1]))
slipt.sort()
for v in slipt:
    print("slip s=%7.1f t=%7.1f top=%.3f thick=%.2f" % v)
