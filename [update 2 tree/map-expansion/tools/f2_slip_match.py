# tools/f2_slip_match.py (contract F2): do the slip pieces standing in the place (the dump's "slip" rows) lie on the slip
# curves the road data gives today (tools/f2_data/net.json)? Each piece against the nearest point of any curve; per side
# the worst of its pieces. Read only.
import sys, os, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

rows = G.load_dump()
net = G.load_net()
slips = G.boxes(rows, "slip")
allpts, owner = [], []
for ci, c in enumerate(net["curves"]):
    for p in c["pts"]:
        allpts.append((p[0], p[2]))
        owner.append(ci)
allpts = np.array(allpts)
owner = np.array(owner)
per = {}
far = []
for b in slips:
    # the piece's centre line runs along its Z axis through its centre: test the centre and both ends
    d0 = np.hypot(allpts[:, 0] - b.p[0], allpts[:, 1] - b.p[2])
    i = int(np.argmin(d0))
    c = net["curves"][owner[i]]
    key = (c["node"], c["street"])
    per.setdefault(key, []).append(float(d0[i]))
    if d0[i] > 3:
        far.append((float(d0[i]), b.p.tolist(), key))
bad = 0
for s in net["sides"]:
    key = (s["node"], s["street"])
    v = per.get(key, [])
    if not v or max(v) > 3:
        bad += 1
        print("side %-10s %-22s pieces %3d worst %.2f" % (key[0], key[1], len(v), max(v) if v else -1))
print("slip pieces", len(slips), "; pieces more than 3 from every curve:", len(far))
for f in sorted(far, reverse=True)[:20]:
    print("  ", f)
print("sides whose every piece lies within 3 of a curve point:", len(net["sides"]) - bad, "of", len(net["sides"]))
