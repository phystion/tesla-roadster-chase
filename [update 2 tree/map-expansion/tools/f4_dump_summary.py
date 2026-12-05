# F4: first look at fixes/dump_building_scale.json (read-only summary).
# python -I tools/f4_dump_summary.py
import json, os, collections, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
D = json.load(open(os.path.join(MX, "fixes", "dump_building_scale.json"), encoding="utf-8"))
B = D["buildings"]
P = {p["n"]: p for p in D["prototypes"]}

print("rows", len(B), "prototypes", len(D["prototypes"]))
keys = collections.Counter()
for b in B:
    for k in b:
        keys[k] += 1
print("keys", dict(keys))

by_f = collections.defaultdict(list)
for b in B:
    by_f[b["f"]].append(b)

print()
print("%-16s %5s %5s %5s %5s %6s %6s %s" % ("folder", "n", "Pack", "Pref", "nil", "door<6.2", "nodoor", "styles"))
for f in sorted(by_f):
    L = by_f[f]
    c = collections.Counter(b.get("kind") for b in L)
    low = sum(1 for b in L if b.get("door") is not None and b["door"] < 6.2)
    nod = sum(1 for b in L if b.get("door") is None)
    st = collections.Counter(b.get("style") for b in L)
    print("%-16s %5d %5d %5d %5d %6d %6d %s" % (f, len(L), c.get("Pack", 0), c.get("Prefab", 0), c.get(None, 0), low, nod, dict(st)))

print()
print("design field values:", collections.Counter(b.get("design") for b in B).most_common(40))
print()
print("child names:", collections.Counter(b.get("child") for b in B).most_common(60))
print()
print("names by kind nil:", collections.Counter((b["f"], b["n"][:12]) for b in B if b.get("kind") is None).most_common(80))
