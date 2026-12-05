# P1 (walking people in every city), 2026-11-24. PEDS EVERYWHERE 2026-11-24.
# Every street edge side in the cities: WALKED (an along move of the built corner graph runs on it), SIDEWALK BUT NOT
# WALKED (with the reason), or NO SIDEWALK. Reads p1_data: net.json, sides.json, chains.json, segments.json (the final
# graph's along pieces), proof_off.json, PedWalks (the staged one). Writes p1_data/status.json and prints the totals.
#   python -I p1_status.py
import json
import math
import os
import re
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import p1_geom

HERE = os.path.dirname(os.path.abspath(__file__))
MAXGRADE = 0.12  # PedConfig.Walks.MaxGrade
CAND_SHARE = 0.6  # p1_walks SHARE_MIN
EDGE_MIN = 0.9  # p1_walks EDGE_MIN


def main():
    net = p1_geom.load_net()
    nodes = net["nodes"]
    with open(os.path.join(HERE, "p1_data", "sides.json"), encoding="utf-8") as f:
        sides = json.load(f)
    with open(os.path.join(HERE, "p1_data", "chains.json"), encoding="utf-8") as f:
        chains = json.load(f)
    with open(os.path.join(HERE, "p1_data", "segments.json"), encoding="utf-8") as f:
        segs = json.load(f)
    with open(os.path.join(HERE, "p1_data", "proof_off.json"), encoding="utf-8") as f:
        proof = json.load(f)
    chainRow = {(r["chain"], r["side"]): r for r in chains}
    chainNodes = {c["name"]: c["nodes"] for c in net["chains"]}
    walkedTags = set()
    for s in segs:
        if s[0] == "along":
            walkedTags.add(s[7])
    posOf = {}
    for e in net["edges"]:
        nl = chainNodes.get(e["road"])
        if nl:
            for i in range(len(nl) - 1):
                if nl[i] == e["a"] and nl[i + 1] == e["b"]:
                    posOf[e["index"]] = i + 1
                    break
    out = []
    tot = defaultdict(Counter)
    for e in net["edges"]:
        rec = sides.get(str(e["index"]))
        if rec is None or e["kind"] == "highway":
            continue
        A, B = nodes[e["a"]], nodes[e["b"]]
        flat = math.hypot(B[0] - A[0], B[2] - A[2])
        grade = abs(B[1] - A[1]) / flat if flat > 1e-6 else 0
        pos = posOf.get(e["index"], 0)
        for side in ("L", "R"):
            sm = rec["sides"][side]
            non = [s for s in sm if not s[1]]
            hit = [s for s in non if s[2] is not None]
            share = (len(hit) / len(non)) if non else (1.0 if any(s[2] is not None for s in sm) else 0.0)
            cities = Counter(s[5] for s in sm if s[5])
            city = cities.most_common(1)[0][0] if cities else None
            tag = "%s|%s|%d" % (e["road"], side, pos)
            cr = chainRow.get((e["road"], side))
            if tag in walkedTags:
                st, why = "walked", ""
            elif share >= CAND_SHARE and city:
                st = "sidewalk"
                if cr is None or cr["share"] < CAND_SHARE or cr["kerb"] is None or not (0.2 <= cr["kerb"] <= 0.6):
                    why = "not at kerb level (a walk over / under the street) or the chain's sidewalk too broken"
                elif grade > MAXGRADE:
                    why = "steeper than 12 %"
                elif tag in proof.get("why", {}):
                    why = {"cov": "walking line leaves the sidewalk parts", "road": "walking line meets a carriageway", "height": "sidewalk top off the street's grade by > 1.5"}[proof["why"][tag]]
                elif share < EDGE_MIN:
                    why = "sidewalk covers < 90 % of the edge"
                else:
                    why = "no corner at an end (a highway junction's slip lanes, or a corner the proof took out)"
            else:
                st, why = "none", ""
                if not city:
                    continue
            out.append({"e": e["index"], "road": e["road"], "side": side, "pos": pos, "a": A, "b": B, "hw": e["width"] / 2, "st": st, "why": why, "city": city, "len": flat})
            tot[city or "?"][st if st != "sidewalk" else "sidewalk: " + why] += flat
    with open(os.path.join(HERE, "p1_data", "status.json"), "w", encoding="utf-8") as f:
        json.dump(out, f)
    for city in sorted(tot):
        print(city)
        for k, v in sorted(tot[city].items(), key=lambda kv: -kv[1]):
            print("   %-100s %8.0f" % (k, v))


if __name__ == "__main__":
    main()
