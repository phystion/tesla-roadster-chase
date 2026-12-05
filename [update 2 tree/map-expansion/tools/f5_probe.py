# f5_probe.py (F5): print a unit's solid columns along a line (sanity check of f5_geom).
# python -I f5_probe.py <unit> <ox> <oz> <dx> <dz> <s0> <s1> [step]
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import f5_geom as g

u = g.load_units()
name = sys.argv[1]
ox, oz, dx, dz, s0, s1 = map(float, sys.argv[2:8])
step = float(sys.argv[8]) if len(sys.argv) > 8 else 5
line = g.Line(ox, oz, dx, dz)
sol = g.solids_of(u, [name])
prof = g.Profile(sol, line, s0, s1, 0.5, (0.0,))
s = s0
while s <= s1 + 1e-6:
    i = prof.idx(s)
    iv = sorted(set((round(a, 2), round(b, 2), so.name) for (a, b, so) in prof.cols[i])) if i is not None else []
    print(f"s {s:8.1f}  ", "; ".join(f"{n} {a}..{b}" for (a, b, n) in iv))
    s += step
