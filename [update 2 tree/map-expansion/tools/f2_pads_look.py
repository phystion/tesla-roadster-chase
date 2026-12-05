# tools/f2_pads_look.py (contract F2): the pad rows of fixes/dump_junctions.json, one line each. Read-only.
import json, os, collections, math

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
rows = json.load(open(os.path.join(MX, "fixes", "dump_junctions.json"), encoding="utf-8"))
pads = [r for r in rows if r["k"] == "pad"]
c = collections.Counter((r["g"], r["f"], tuple(r["s"]), r["chev"], r.get("mx"), r["cc"]) for r in pads)
for k, n in sorted(c.items(), key=lambda kv: -kv[1]):
    print(n, k)
print()
for r in pads:
    R = r["r"]
    look = (-R[2], -R[5], -R[8])
    up = (R[1], R[4], R[7])
    print("%-62s p=(%9.1f %7.2f %9.1f) s=%s look=(%6.3f %6.3f %6.3f) up.y=%.3f chev=%d mx=%s" % (
        r["path"], r["p"][0], r["p"][1], r["p"][2], r["s"], look[0], look[1], look[2], up[1], r["chev"], r.get("mx")))
