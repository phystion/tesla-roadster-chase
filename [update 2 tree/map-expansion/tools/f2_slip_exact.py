# tools/f2_slip_exact.py (contract F2, a look): every dumped slip piece against the chord box the road data gives today
# (sliproads.lua's piecesOf: centre, length, width, top): how far apart. Read only.
import sys, os, math, collections
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f2_geom as G
import f2_slip as S

slips = [b for b in G.boxes(S.rows) if b.k == "slip"]
boxes = []
for c in S.CURVES:
    for pc in S.pieces_of(c):
        a, b, d = pc["a"], pc["b"], pc["d"]
        look3 = G.unit(b - a)
        L = float(np.linalg.norm(b - a))
        mid = (a + b) / 2 + look3 * ((pc["e1"] - pc["e0"]) / 2)
        boxes.append(dict(mid=mid, L=L + pc["e0"] + pc["e1"], top=pc["top"], key=(c["node"], c["street"], c["kind"])))
M = np.array([[x["mid"][0], x["mid"][2]] for x in boxes])
worst = []
for s in slips:
    # the dumped piece's top face centre: its centre + up * half thickness
    topc = s.p + s.up * (s.s[1] / 2)
    dd = np.hypot(M[:, 0] - topc[0], M[:, 1] - topc[2])
    i = int(np.argmin(dd))
    bx = boxes[i]
    worst.append((float(dd[i]), abs(s.s[2] - bx["L"]), abs(topc[1] - bx["top"]), bx["key"], s.p.round(2).tolist()))
worst.sort(reverse=True)
print("dumped slip pieces:", len(slips), " chord boxes today:", len(boxes))
for w in worst[:15]:
    print("  centre off %.3f, length off %.3f, top off %.3f  %s  at %s" % w)
cnt = collections.Counter()
for w in worst:
    cnt["centre within 0.05" if w[0] < 0.05 else "centre 0.05-0.5" if w[0] < 0.5 else "centre > 0.5"] += 1
print(dict(cnt))
bykey = collections.Counter(w[3] for w in worst if w[0] > 0.05)
print("curves with a piece off by more than 0.05:", len(bykey), list(bykey.items())[:20])
