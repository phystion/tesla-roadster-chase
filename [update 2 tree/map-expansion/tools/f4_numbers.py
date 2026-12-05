# F4: the numbers for reports/F4.md: the catalogue at its least scale, what stands under the rule per folder and kind (the
# dump), Downtown's own scales, the offline plan's counts. python -I tools/f4_numbers.py
import json, os, sys, collections
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import f4_geom as G

B, PROTOS = G.load_dump()
print("THE CATALOGUE AT ITS LEAST SCALE (the dump's prototypes at x1)")
for p in PROTOS:
    g = p["group"]
    s = 0.62 if g == "Pack" else 0.9 if g == "Prefab" else 1.0 if p["n"] == "House" else None
    if s is None:
        continue
    print("  %-7s %-12s x1: %6.1f x %6.1f x %6.1f  door %-5s parts %-4s | at x%.2f: %5.1f x %5.1f x %5.1f" % (
        g, p["n"], p["sx"], p["sz"], p["sy"], p.get("door"), p.get("parts"), s, p["sx"] * s, p["sz"] * s, p["sy"] * s))
print()
print("UNDER THE RULE IN THE DUMP (Pack < 0.62, Prefab < 0.9, House < 1), by folder")
tot = collections.Counter()
for f in sorted(set(G.folder_of(b) for b in B)):
    c = collections.Counter()
    sc = collections.defaultdict(list)
    for b in B:
        if G.folder_of(b) != f:
            continue
        k = G.kind_of(b)
        if k and b["scale"] < G.LEAST[k] - 1e-6:
            c[k] += 1
            sc[k].append(b["scale"])
    if c:
        parts = ", ".join("%s %d (x%.2f .. %.2f)" % (k, v, min(sc[k]), max(sc[k])) for k, v in sorted(c.items()))
        print("  %-12s %s" % (f, parts))
        if f in G.FIX_FOLDERS:
            tot.update(c)
print("  on the new land (the folders F4 fixes):", dict(tot), "=", sum(tot.values()))
print()
P = json.load(open(os.path.join(HERE, "f4_data", "proof.json"), encoding="utf-8"))
print("THE OFFLINE PLAN")
for f, v in P["folders"].items():
    print("  %-11s judged %4d: right %4d, scaled %4d (in place %d, back %d, along %d), replaced %4d, out %d; building parts %d -> %d" % (
        f, v["judged"], v["right"], v["scaled"], v["inPlace"], v["back"], v["along"], v["replaced"], v["out"], v["partsBefore"], v["partsAfter"]))
print("  totals", P["totals"])
mods = collections.Counter()
for r in P["buildings"]:
    for m in r.get("modules") or []:
        mods[m["kind"]] += 1
print("  replacement buildings by kind:", dict(mods), sum(mods.values()))
