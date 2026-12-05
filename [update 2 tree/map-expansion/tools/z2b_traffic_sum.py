r"""tools/z2b_traffic_sum.py (contract Z2b, 2026-11-23): the planner's runs (tools/z2b_traffic.luau's files in
tools/z2b_out) summed per network: seeds, every tour scheduled, within 3 attempts, cars, tours, the drops' places.
    python -I tools/z2b_traffic_sum.py   -> tools/z2b_traffic_last.txt
"""
import glob
import os
import re
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "z2b_out")
# (the runs in z2b_out itself: all on src's RoadNetwork.lua as it stands since 2026-11-23 01:34 EST (Highstep's MX EAST read
# back) and Traffic.lua of 2026-11-22 23:36 (the highways' four lanes of 15); the flat design's runs of before that in
# z2b_out/flat_runs, and the first tries (the rim with traffic) in z2b_out/old_src_runs)
OLD = os.path.join(OUT, "old_src_runs")
FLAT = os.path.join(OUT, "flat_runs")
NETS = [
    ("today (src RoadNetwork)", OUT, "traffic_src_*.txt"),
    ("Starburst FLAT, set A (the design before the relief)", OUT, "traffic_flatA_*.txt"),
    ("Starburst WITH ITS RELIEF, set A (delivered)", OUT, "traffic_A_*.txt"),
    ("Starburst with its relief, set B", OUT, "traffic_B*.txt"),
    ("Starburst with its relief, set C", OUT, "traffic_C*.txt"),
    ("(earlier, src of 2026-11-22 23:36) today", FLAT, "traffic_src_*.txt"),
    ("(earlier, src of 2026-11-22 23:36) Starburst flat, set A", FLAT, "traffic_A_*.txt"),
    ("(older runs, the src of their time) first try: the rim itself with traffic, its south crossing lit", OLD, "traffic_rimA_lit_*.txt"),
    ("(older runs, the src of their time) first try: the same, unlit", OLD, "traffic_rimA_unlit_*.txt"),
]
pat = re.compile(r"seed (\d+): (\d+) cars, (\d+) tours \((\d+) empty\), (\d+) dropped, (\d+) forced, attempt (\d+), ([\d.]+) s")
lines = []
for label, where, g in NETS:
    rows, drops = {}, Counter()
    for f in sorted(glob.glob(os.path.join(where, g))):
        for ln in open(f):
            m = pat.search(ln)
            if m:
                rows[int(m.group(1))] = tuple(float(x) for x in m.groups()[1:])
            elif "DROP" in ln:
                for place in re.findall(r"(?:turn|closing) at ([A-Za-z0-9_]+)", ln):
                    drops[place] += 1
    if not rows:
        continue
    n = len(rows)
    allok = sum(1 for r in rows.values() if r[3] == 0)
    w3 = sum(1 for r in rows.values() if r[3] == 0 and r[5] <= 3)
    forced = sum(r[4] for r in rows.values())
    cars = [r[0] for r in rows.values()]
    tours = [r[1] for r in rows.values()]
    cpu = [r[6] for r in rows.values()]
    lines.append("%s: seeds %d (%s); every tour scheduled %d of %d; within 3 attempts %d; forced turns %d; cars %d .. %d (mean %.0f); tours %d .. %d; CPU %.0f .. %.0f s (several runs at once)"
                 % (label, n, ",".join(str(k) for k in sorted(rows)), allok, n, w3, forced, min(cars), max(cars), sum(cars) / n, min(tours), max(tours),
                    min(cpu), max(cpu)))
    if drops:
        lines.append("    the drops' places (turns tried): " + ", ".join("%s %d" % kv for kv in drops.most_common(8)))
open(os.path.join(HERE, "z2b_traffic_last.txt"), "w", newline="\n").write("\n".join(lines) + "\n")
print("\n".join(lines))
