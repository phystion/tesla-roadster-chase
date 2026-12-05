# H1: read fixes/kit_dump.json and print every catalogue module and every design in a compact form
# (python -I tools/h1_kit_read.py > tools/h1_data/kit_read.txt)
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
d = json.load(open(os.path.join(MX, "fixes", "kit_dump.json")))


def f(v):
    if isinstance(v, (int, float)):
        s = ("%.3f" % v).rstrip("0").rstrip(".")
        return s if s not in ("-0", "") else "0"
    return str(v)


def fl(vs):
    return "(" + ", ".join(f(v) for v in vs) + ")"


cat = d["catalogue"]
print("NOTE:", d.get("note"))
print("=" * 100)
print("CATALOGUE: %d entries" % len(cat))
for name in sorted(cat):
    e = cat[name]
    if not isinstance(e, dict):
        print(name, "->", str(e)[:200])
        continue
    keys = [k for k in e.keys() if k not in ("parts",)]
    print("-" * 100)
    print(name, " ".join("%s=%s" % (k, fl(e[k]) if isinstance(e[k], list) else e[k]) for k in keys))
    for p in e.get("parts", []):
        nm = p.get("n", "")
        short = nm.replace(name, "~")
        print("   %-34s %-14s s=%-22s cf=%-40s %-12s col=%-16s kids=%s coll=%s tr=%s mesh=%s" % (
            short[:34], p.get("c"), fl(p.get("s", [])), fl(p.get("cf", [])), p.get("mat"), fl(p.get("col", [])),
            ",".join(p.get("kids", [])), p.get("coll"), p.get("tr"), p.get("mesh", "")))
print("=" * 100)
for dz in d["designs"]:
    print("DESIGN %s scale=%s size=%s" % (dz["name"], dz.get("scale"), fl(dz.get("size", []))))
    for fol, rows in dz.get("folders", {}).items():
        print("  [%s] %d modules" % (fol, len(rows)))
        # sorted by height, then by position, for reading
        for r in sorted(rows, key=lambda r: (r["cf"][1], r["m"], r["cf"][0], r["cf"][2])):
            print("    %-36s at %s" % (r["m"], fl(r["cf"])))
    for r in dz.get("loose", []):
        print("  LOOSE " + " ".join("%s=%s" % (kk, fl(vv) if isinstance(vv, list) else vv) for kk, vv in r.items()))
    print("-" * 100)
