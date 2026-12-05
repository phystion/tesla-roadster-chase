import sys
sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Solo\tools")
import numpy as np, carlib as C
p = C.yoke_part((0.0, 0.0, 0.0), 0.0)
print("YOKE box", p.co.min(0).round(3).tolist(), p.co.max(0).round(3).tolist())
for k in range(3):
    m = p.mi == k
    if m.any():
        P = p.co[np.unique(p.tv[m])]
        print("YOKE mat", k, P.min(0).round(3).tolist(), P.max(0).round(3).tolist())
