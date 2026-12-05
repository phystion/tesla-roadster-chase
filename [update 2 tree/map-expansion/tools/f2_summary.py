# tools/f2_summary.py (contract F2): a first look at fixes/dump_junctions.json: rows per kind, folder, parent, name,
# class, the sizes seen. Read-only. Run: python -I tools/f2_summary.py
import json, os, collections, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
rows = json.load(open(os.path.join(MX, "fixes", "dump_junctions.json"), encoding="utf-8"))
print("rows", len(rows))
keys = collections.Counter()
for r in rows:
    for k in r:
        keys[k] += 1
print("keys", dict(keys))
byk = collections.Counter(r["k"] for r in rows)
print("kinds", dict(byk))
for k in sorted(byk):
    sub = [r for r in rows if r["k"] == k]
    print("\n== kind", k, len(sub))
    c = collections.Counter((r.get("f"), r.get("g"), r.get("n"), r.get("c")) for r in sub)
    for (f, g, n, cl), cnt in c.most_common(60):
        print("  %5d  f=%s g=%s n=%s c=%s" % (cnt, f, g, n, cl))
    sz = collections.Counter(tuple(round(v, 1) for v in r["s"]) for r in sub)
    print("  sizes:", sz.most_common(12))
    extra = collections.Counter()
    for r in sub:
        for kk in r:
            if kk not in ("p", "c", "r", "g", "f", "k", "cc", "s", "n"):
                extra[kk] += 1
    print("  extra keys:", dict(extra))
    for r in sub[:3]:
        print("  e.g.", json.dumps(r)[:600])
