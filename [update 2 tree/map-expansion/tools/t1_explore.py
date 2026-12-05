# Contract T1 (plan only): a look at the dump (tools/t1_data/world.json): every chain of every region with its kind, width,
# traffic, heights and box; filter by region and by a box.  Read only.
#   python -I tools/t1_explore.py [region] [x0 z0 x1 z1]
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
reg = sys.argv[1] if len(sys.argv) > 1 else None
box = [float(v) for v in sys.argv[2:6]] if len(sys.argv) >= 6 else None
for r, R in W["regions"].items():
    if reg and r != reg:
        continue
    print("== %s: %d chains, bounds %s" % (r, len(R["chains"]), R.get("Bounds")))
    for ch in R["chains"]:
        pts = ch["pts"]
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]; zs = [p[2] for p in pts]
        if box and (max(xs) < box[0] or min(xs) > box[2] or max(zs) < box[1] or min(zs) > box[3]):
            continue
        L = sum(((pts[i + 1][0] - pts[i][0]) ** 2 + (pts[i + 1][2] - pts[i][2]) ** 2) ** 0.5 for i in range(len(pts) - 1))
        flags = "".join(f for f, k in (("R", "raised"), ("P", "piers"), ("F", "flyover"), ("C", "closed")) if ch.get(k))
        print("  %-22s %-7s w%-4s %s y %6.1f..%6.1f  x %7.0f..%7.0f z %7.0f..%7.0f  len %6.0f %s %s" % (
            ch["name"], ch["kind"], ch["width"], "T" if ch["traffic"] else "-", min(ys), max(ys), min(xs), max(xs), min(zs), max(zs), L,
            flags, ch.get("district") or ""))
