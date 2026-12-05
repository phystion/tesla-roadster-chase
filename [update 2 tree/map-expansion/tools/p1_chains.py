# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# Step 2 of the sidewalk-width tool: tools/p1_data/sides.json per CHAIN side (L = left looking along the chain's node
# order = Peds' left(u) on its edges a -> b). A chain side's sidewalk: covered share of its samples (junction mouths left
# out), the kerb offset (run start - half width) and the width (run end - run start) as medians, the kerb top over the
# road, its city. Writes tools/p1_data/chains.json; prints a table.  python -I p1_chains.py [--all]
import json
import math
import os
import statistics
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    net = p1_geom.load_net()
    with open(os.path.join(HERE, "p1_data", "sides.json"), encoding="utf-8") as f:
        sides = json.load(f)
    chainOf = {}
    for c in net["chains"]:
        chainOf[c["name"]] = c
    agg = defaultdict(lambda: {"n": 0, "cov": 0, "inner": [], "width": [], "kerb": [], "city": Counter(), "len": 0.0, "edges": []})
    for ei, rec in sides.items():
        road = rec["road"]
        for side, samples in rec["sides"].items():
            a = agg[(road, side)]
            a["len"] += rec["len"]
            hit = 0
            tot = 0
            for s, mouthy, inner, outer, kerb, city in samples:
                if mouthy:
                    continue
                tot += 1
                a["n"] += 1
                if inner is not None:
                    hit += 1
                    a["cov"] += 1
                    a["inner"].append(inner - rec["hw"])
                    a["width"].append(outer - inner)
                    if kerb is not None:
                        a["kerb"].append(kerb)
                    if city:
                        a["city"][city] += 1
            a["edges"].append((int(ei), tot, hit))
    rows = []
    for (road, side), a in agg.items():
        if a["cov"] == 0:
            continue
        share = a["cov"] / max(a["n"], 1)
        rows.append({
            "chain": road, "side": side, "share": round(share, 3), "n": a["n"], "len": round(a["len"], 1),
            "inner": round(statistics.median(a["inner"]), 2), "width": round(statistics.median(a["width"]), 2),
            "wlo": round(min(a["width"]), 2), "whi": round(max(a["width"]), 2),
            "kerb": round(statistics.median(a["kerb"]), 2) if a["kerb"] else None,
            "kerblo": round(min(a["kerb"]), 2) if a["kerb"] else None, "kerbhi": round(max(a["kerb"]), 2) if a["kerb"] else None,
            "city": a["city"].most_common(1)[0][0] if a["city"] else None,
            "kind": chainOf.get(road, {}).get("kind"), "cwidth": chainOf.get(road, {}).get("width"),
            "edges": sorted(a["edges"]),
        })
    rows.sort(key=lambda r: (r["city"] or "", r["chain"], r["side"]))
    with open(os.path.join(HERE, "p1_data", "chains.json"), "w", encoding="utf-8") as f:
        json.dump(rows, f, indent=0)
    show_all = "--all" in sys.argv
    byCity = defaultdict(lambda: [0, 0.0, 0.0])
    for r in rows:
        if show_all or r["share"] >= 0.5:
            print("%-14s %-14s %s share %.2f n %4d len %7.0f inner %6.2f width %5.2f [%5.2f %5.2f] kerb %s [%s %s] %s w%s" % (
                r["city"], r["chain"], r["side"], r["share"], r["n"], r["len"], r["inner"], r["width"], r["wlo"], r["whi"], r["kerb"], r["kerblo"], r["kerbhi"], r["kind"], r["cwidth"]))
        b = byCity[r["city"]]
        b[0] += 1
        b[1] += r["len"]
        b[2] += r["len"] * r["share"]
    for c, b in sorted(byCity.items(), key=lambda kv: str(kv[0])):
        print("CITY %-14s sides %3d  side length %8.0f  covered %8.0f" % (c, b[0], b[1], b[2]))


if __name__ == "__main__":
    main()
