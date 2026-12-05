# f5_try.py (F5): one launch candidate on a bay, printed per entry speed (debugging f5_design's search)
# python -I f5_try.py <bay> <V> <U> <T> [plate_s]
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g
import f5_design_lib as L

bay = sys.argv[1]
V, Uu, T = float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
ps = float(sys.argv[5]) if len(sys.argv) > 5 else -10.0
ll = float(sys.argv[6]) if len(sys.argv) > 6 else None
prof, info = L.bay_profile(bay, long_landing=ll)
for v in (30, 60, 100, 160, 200, 240, 280, 310, 340):
    r = g.fly(prof, ps, 0.62 + 0.05, float(v), 0.0, launch=(V, Uu, T))
    vn, ang = g.impact(prof, r)
    apex = max(b for (a, b) in r["path"])
    print(f"in {v:3d}: {r['how']} on {r['part'].name if r['part'] else None} at s {r['s']:6.1f} y {r['y']:5.1f}, into {vn:5.1f}, apex {apex:5.1f}   (landing {info})")
