# tools/f2_density.py (contract F2): where F2 adds parts and how many within 1,024 studs (flat) of the densest point:
# the corner paving (two wedges a triangle, at each triangle's middle), the flares (one part each), the pads (seven
# parts each), the ends' pieces (about two each). From tools/f2_data/corners.json and proof.json. Read only.
import sys, os, json, math, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G

corners = json.load(open(os.path.join(G.DATA, "corners.json"), encoding="utf-8"))["sides"]
proof = json.load(open(os.path.join(G.DATA, "proof.json"), encoding="utf-8"))
pts = []  # (x, z, parts)
for s in corners:
    for c in s["corners"]:
        if "poly" in c:
            P = c["poly"]
            apex = P[-1]
            for k in range(len(P) - 2):
                x = (apex[0] + P[k][0] + P[k + 1][0]) / 3
                z = (apex[2] + P[k][2] + P[k + 1][2]) / 3
                pts.append((x, z, 2))
for f in proof["flares"]:
    pts.append((f["p"][0], f["p"][2], 1))
for p in proof["pads"]:
    if len(p["olds"]) == 2:
        continue  # (a side road's pair: 68_rural_places.lua has laid these as game pads since; 73 leaves them)
    pts.append((p["c"][0], p["c"][2], 6 if p["where"].startswith("loop entry") else 7))
for e in proof["ends"]:
    pts.append((e["at"][0], e["at"][2], 2))
A = np.array(pts)
best = (0, None)
xs = np.arange(A[:, 0].min() - 512, A[:, 0].max() + 512, 128)
zs = np.arange(A[:, 1].min() - 512, A[:, 1].max() + 512, 128)
for x in xs:
    for z in zs:
        m = (A[:, 0] - x) ** 2 + (A[:, 1] - z) ** 2 <= 1024 ** 2
        n = int(A[m, 2].sum())
        if n > best[0]:
            best = (n, (x, z))
print("F2's parts in all: %d; the most within 1,024 of one point: %d, round (%.0f, %.0f)" % (int(A[:, 2].sum()), best[0], best[1][0], best[1][1]))
# per city middle (the reports' densest spots)
for name, (x, z) in {"Neon Harbor (west ring)": (-13100, -1800), "Coral Key (ring)": (7450, 6033), "Summit City (ring)": (17300, 200),
                     "Jackpot City": (400, -5800), "Halo City (beltway)": (10948, -4600), "Downtown": (0, 0)}.items():
    m = (A[:, 0] - x) ** 2 + (A[:, 1] - z) ** 2 <= 1024 ** 2
    print("  within 1,024 of %s (%.0f, %.0f): %d parts" % (name, x, z, int(A[m, 2].sum())))
