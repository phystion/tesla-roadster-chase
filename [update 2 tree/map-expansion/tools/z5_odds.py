# tools/z5_odds.py (contract Z5, phase 2): the planner's odds over the seeds run by z5_traffic_all.sh (tools/z5_data/traffic/).
# Writes tools/z5_data/z5_odds_last.txt.  python -I z5_odds.py
import glob
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(HERE, "z5_data", "traffic")
PAT = re.compile(r"^(\S+) seed (\d+): (\d+) cars, (\d+) tours, (\d+) dropped, (\d+) forced, attempt (\d+), ([\d.]+) s")
rows = {}
for p in glob.glob(os.path.join(DIR, "*.txt")):
    line = open(p, encoding="utf-8").read().strip()
    m = PAT.match(line)
    if not m:
        continue
    tag = m.group(1)
    rows.setdefault(tag, []).append({"seed": int(m.group(2)), "cars": int(m.group(3)), "tours": int(m.group(4)), "dropped": int(m.group(5)),
                                     "forced": int(m.group(6)), "attempt": int(m.group(7)), "cpu": float(m.group(8)), "line": line})
out = []
names = {"today": "today's network (src)", "setA": "set A (both boulevards: the design's)", "setB": "DOUBLE HELIX, set B (Cyan Way only; DELIVERED)",
         "setC": "fallback C (no new boulevard)"}
out.append("| network | seeds | every tour | on attempt 1 | within 3 attempts | attempts (mean) | forced turns | cars (least .. most, mean) | tours (mean) | CPU s (mean) |")
out.append("|---|---|---|---|---|---|---|---|---|---|")
for tag in ("today", "setB", "setA", "setC"):
    r = sorted(rows.get(tag, []), key=lambda x: x["seed"])
    if not r:
        continue
    n = len(r)
    allt = sum(1 for x in r if x["dropped"] == 0)
    a1 = sum(1 for x in r if x["attempt"] == 1 and x["dropped"] == 0)
    a3 = sum(1 for x in r if x["attempt"] <= 3 and x["dropped"] == 0)
    out.append("| %s | %d | %d | %d | %d | %.2f | %d | %d .. %d, %.0f | %.1f | %.1f |" % (
        names[tag], n, allt, a1, a3, sum(x["attempt"] for x in r) / n, sum(x["forced"] for x in r), min(x["cars"] for x in r),
        max(x["cars"] for x in r), sum(x["cars"] for x in r) / n, sum(x["tours"] for x in r) / n, sum(x["cpu"] for x in r) / n))
out.append("")
for tag in ("today", "setA", "setB", "setC"):
    for x in sorted(rows.get(tag, []), key=lambda x: x["seed"]):
        if x["dropped"] > 0:
            out.append("  dropped: " + x["line"][:400])
# the seed the game uses
for tag in ("today", "setA", "setB", "setC"):
    for x in rows.get(tag, []):
        if x["seed"] == 20261020:
            out.append("  the config's seed 20261020, %s: %s" % (tag, x["line"][:300]))
text = "\n".join(out)
print(text)
open(os.path.join(HERE, "z5_data", "z5_odds_last.txt"), "w", encoding="utf-8").write(text + "\n")
