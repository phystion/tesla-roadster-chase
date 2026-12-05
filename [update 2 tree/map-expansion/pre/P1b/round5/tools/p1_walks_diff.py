# P1 ROUND 4 (contract P1b, 2026-11-24, PEDS EVERYWHERE 2026-11-24): what changed between two generated PedWalks files:
# per city, the edge sides brought back / newly closed (offL / offR), corners and crossings closed / opened, xShift moved,
# bands moved, people.   python -I p1_walks_diff.py [old] [new]   (default: round 3's stage against the stage now)
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))


def parse(path):
    txt = open(path, encoding="utf-8").read()
    out = {}
    for blk in re.split(r"\n\t\t\{\n", txt)[1:]:
        name = re.search(r'name = "([^"]+)"', blk).group(1)
        g = {"count": int(re.search(r"count = (\d+)", blk).group(1)), "off": set(), "noCorner": set(), "noCross": set(), "xShift": {}, "bands": {}}
        m = re.search(r"noCorner = \{([^}]*)\}", blk)
        if m:
            g["noCorner"] = set(re.findall(r'"([^"]+)"', m.group(1)))
        m = re.search(r"noCross = \{([^}]*)\}", blk)
        if m:
            g["noCross"] = set(re.findall(r'"([^"]+)"', m.group(1)))
        m = re.search(r"xShift = \{([^}]*)\}", blk)
        if m:
            g["xShift"] = {k: float(v) for k, v in re.findall(r'\["([^"]+)"\] = (-?[0-9.]+)', m.group(1))}
        for ch, body in re.findall(r'\["([^"]+)"\] = \{ (l = [^\n]*|r = [^\n]*) \},', blk):
            for side in ("L", "R"):
                m = re.search(r"off%s = \{ ([^}]*) \}" % side, body)
                if m:
                    for i in m.group(1).split(","):
                        g["off"].add((ch, side, int(i)))
                m = re.search(r"b%s = \{ ([^}]*) \}" % side.lower(), body)
                if m:
                    g["bands"][(ch, side)] = m.group(1)
        out[name] = g
    return out


def main():
    a = sys.argv[1] if len(sys.argv) > 1 else os.path.join(MX, "fixes", "stage_peds", "round3", "src", "Shared", "PedWalks.lua")
    b = sys.argv[2] if len(sys.argv) > 2 else os.path.join(MX, "fixes", "stage_peds", "src", "Shared", "PedWalks.lua")
    A, B = parse(a), parse(b)
    tot = Counter()
    print("%-13s %6s %6s | %8s %8s | %7s %7s | %7s %7s | %6s %6s" % ("city", "people", "now", "sides+", "sides-", "corn+", "corn-", "cross+", "cross-", "xsh", "bands"))
    for c in A:
        ga, gb = A[c], B.get(c)
        back = len(ga["off"] - gb["off"])
        closed = len(gb["off"] - ga["off"])
        cb = len(ga["noCorner"] - gb["noCorner"])
        cc = len(gb["noCorner"] - ga["noCorner"])
        xb = len(ga["noCross"] - gb["noCross"])
        xc = len(gb["noCross"] - ga["noCross"])
        xs = sum(1 for k in set(ga["xShift"]) | set(gb["xShift"]) if ga["xShift"].get(k, 0) != gb["xShift"].get(k, 0))
        bm = sum(1 for k in set(ga["bands"]) | set(gb["bands"]) if ga["bands"].get(k) != gb["bands"].get(k))
        for k, v in (("back", back), ("closed", closed), ("cb", cb), ("cc", cc), ("xb", xb), ("xc", xc), ("xs", xs), ("bm", bm), ("pa", ga["count"]), ("pb", gb["count"])):
            tot[k] += v
        print("%-13s %6d %6d | %8d %8d | %7d %7d | %7d %7d | %6d %6d" % (c, ga["count"], gb["count"], back, closed, cb, cc, xb, xc, xs, bm))
    print("%-13s %6d %6d | %8d %8d | %7d %7d | %7d %7d | %6d %6d" % ("all", tot["pa"], tot["pb"], tot["back"], tot["closed"], tot["cb"], tot["cc"], tot["xb"], tot["xc"], tot["xs"], tot["bm"]))
    print("(sides+ = edge sides walked again, sides- = newly closed; corn / cross + = opened, - = closed; xsh = crossings whose xShift changed; bands = chain sides whose band moved)")


if __name__ == "__main__":
    main()
