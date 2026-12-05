# P1 ROUND 4 (contract P1b, 2026-11-24, PEDS EVERYWHERE 2026-11-24): the city peds' walking lines by TRUE shapes.
# Round 3 judged a tree by its "Trunk" mesh box (a kerb pine's is 12 .. 17 across); the planning session measured every
# trunk's real solid (stage_readback/P1_trunks*.lua). This brings back what ONLY a tree's box had closed, and keeps every
# other closure of round 3 (its survey's paving / kit-building blockers are no longer in any table: P1_survey.lua now holds
# the second survey's 51 rows).
#   python -I p1_round4.py prep       after `p1_bands.py --keep p1_data/round3/bands.json`: proof_off.json = round 3's
#                                     proof legs (less the sides whose band moved: the proof judges those again), and NO
#                                     corner / crossing closures (for the classification run)
#   python -I p1_round4.py classify   after p1_walks.py + `p1_peds.luau segments` + `p1_proof.py --pieces` twice
#                                     (p1_data/pieces_true.json, pieces_box.json --box): round 3's closed corners and
#                                     crossings stay closed unless they fail ONLY with the trunk boxes; writes them into
#                                     proof_off.json
#   python -I p1_round4.py report     the before / after tables (round 3 against now; the first push's counts)
import json
import os
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, "p1_data")
R3 = os.path.join(D, "round3")


def rj(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def wj(p, v):
    with open(p, "w", encoding="utf-8") as f:
        json.dump(v, f, indent=0)


def prep():
    po3 = rj(os.path.join(R3, "proof_off.json"))
    rb = rj(os.path.join(D, "rebanded.json"))
    moved = set(rb["moved"])
    legs = {k: v for k, v in po3["legs"].items() if k not in moved}
    why = {k: v for k, v in po3["why"].items() if (k.split("|")[0] + "|" + k.split("|")[1]) not in moved}
    dropped = sum(len(v) for k, v in po3["legs"].items() if k in moved)
    wj(os.path.join(D, "proof_off.json"), {"legs": legs, "noCorner": {}, "noCross": {}, "why": why})
    print("prep: round 3's proof legs kept %d on %d sides; dropped %d on the %d sides whose band moved (judged again)" % (
        sum(len(v) for v in legs.values()), len(legs), dropped, len(moved)))


def classify():
    po3 = rj(os.path.join(R3, "proof_off.json"))
    pt = rj(os.path.join(D, "pieces_true.json"))
    pb = rj(os.path.join(D, "pieces_box.json"))
    po = rj(os.path.join(D, "proof_off.json"))
    out = {"noCorner": {}, "noCross": {}}
    cnt = Counter()
    reopened = {"noCorner": [], "noCross": []}
    for kind in ("noCorner", "noCross"):
        for gid, tags in po3[kind].items():
            ft, fb = set(pt[kind].get(gid, [])), set(pb[kind].get(gid, []))
            for t in tags:
                if t in ft:
                    cnt[kind + " fails with true trunks"] += 1
                    out[kind].setdefault(gid, []).append(t)
                elif t in fb:
                    cnt[kind + " only a trunk box: REOPENED"] += 1
                    reopened[kind].append(gid + "|" + t + " " + ",".join(pb["why"].get(gid + "|" + t, [])))
                else:
                    cnt[kind + " passes both: kept closed (round 3's survey blockers / an earlier line)"] += 1
                    out[kind].setdefault(gid, []).append(t)
    po["noCorner"] = {k: sorted(v) for k, v in out["noCorner"].items()}
    po["noCross"] = {k: sorted(v) for k, v in out["noCross"].items()}
    wj(os.path.join(D, "proof_off.json"), po)
    wj(os.path.join(D, "round4_reopened.json"), reopened)
    for k, v in sorted(cnt.items()):
        print("  %-80s %d" % (k, v))


FIRST = {"Neon Harbor": 511, "Coral Key": 428, "Summit City": 393, "Jackpot City": 213, "North Town": 74, "Cloud Nine": 59, "East Town": 59, "West Town": 52}
R3COUNT = {"Neon Harbor": 477, "Coral Key": 346, "Summit City": 123, "Jackpot City": 191, "North Town": 64, "Cloud Nine": 57, "East Town": 55, "West Town": 52}


def report():
    import re
    txt = open(os.path.join(HERE, "..", "fixes", "stage_peds", "src", "Shared", "PedWalks.lua"), encoding="utf-8").read()
    now = {m.group(1): int(m.group(2)) for m in re.finditer(r'name = "([^"]+)",\s*id = \d+,\s*seed = \d+,\s*count = (\d+)', txt)}
    print("%-13s %6s %6s %6s" % ("city", "first", "r3", "now"))
    for c in FIRST:
        print("%-13s %6d %6d %6d" % (c, FIRST[c], R3COUNT[c], now.get(c, 0)))
    print("%-13s %6d %6d %6d" % ("all", sum(FIRST.values()), sum(R3COUNT.values()), sum(now.values())))
    b3, b4 = rj(os.path.join(R3, "bands.json")), rj(os.path.join(D, "bands.json"))
    off3 = sum(len(v["off"]) for v in b3.values())
    off4 = sum(len(v["off"]) for v in b4.values())
    print("band edge sides off: round 3 %d, now %d" % (off3, off4))
    po3, po4 = rj(os.path.join(R3, "proof_off.json")), rj(os.path.join(D, "proof_off.json"))
    for k in ("legs", "noCorner", "noCross"):
        print("proof %s: round 3 %d, now %d" % (k, sum(len(v) for v in po3[k].values()), sum(len(v) for v in po4[k].values())))


if __name__ == "__main__":
    {"prep": prep, "classify": classify, "report": report}[sys.argv[1]]()
