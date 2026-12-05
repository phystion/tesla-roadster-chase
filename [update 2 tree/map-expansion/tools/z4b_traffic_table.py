"""tools/z4b_traffic_table.py (contract Z4b, 2026-11-23): the planner's odds from tools/z4b_traffic.luau's result files
(tools/z4b_data/traffic_<variant>_<slot>.txt), one row per variant: seeds, every tour (0 dropped and 0 forced), every
tour within 3 attempts, cars (least .. most, mean), tours, CPU, the seeds that dropped a tour and where.

    python -I tools/z4b_traffic_table.py [variant ...]"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
LINE = re.compile(r"(\w+) seed (\d+): (\d+) cars, (\d+) tours \((\d+) empty\), (\d+) dropped, (\d+) forced, attempt (\d+), ([\d.]+) s")
NAMES = {
    "today": "today's network (src as it stands, 2026-11-22 23:36: four 15-wide highway lanes)",
    "F": "Highstep, Streets 3 (layouts/east_z4b.lua: Foot Road and both terraces)",
    "B": "variant B, Streets 2 (Foot Road and the Lower Terrace)",
    "C": "variant C, Streets 1 (Foot Road alone)",
    "src": "(superseded) today's network on src before 23:36",
    "A": "(superseded) Highstep with lights at the Grand Stair's crossings, src before 23:36",
    "A0": "(superseded) Highstep, Streets 3, src before / during 23:36",
}


def rows_of(variant):
    rows, drops = {}, {}
    for f in sorted(glob.glob(os.path.join(HERE, "z4b_data", f"traffic_{variant}_*.txt"))):
        cur = None
        for line in open(f):
            m = LINE.match(line)
            if m:
                seed = int(m.group(2))
                rows[seed] = dict(cars=int(m.group(3)), tours=int(m.group(4)), dropped=int(m.group(6)), forced=int(m.group(7)), attempt=int(m.group(8)), cpu=float(m.group(9)))
                cur = seed
                drops[seed] = []
            elif line.strip().startswith("DROP") and cur is not None:
                drops[cur].append(line.strip())
    return rows, drops


def main():
    variants = sys.argv[1:] or ["today", "F", "B", "C", "src", "A", "A0"]
    print("| network | seeds | every tour | every tour within 3 attempts | cars (least .. most, mean) | mean CPU s | seeds that dropped a tour |")
    print("|---|---|---|---|---|---|---|")
    for v in variants:
        rows, drops = rows_of(v)
        if not rows:
            continue
        every = [s for s, r in rows.items() if r["dropped"] == 0 and r["forced"] == 0]
        w3 = [s for s in every if rows[s]["attempt"] <= 3]
        cars = [r["cars"] for r in rows.values()]
        cpu = sum(r["cpu"] for r in rows.values()) / len(rows)
        bad = sorted(s for s in rows if s not in every)
        print(f"| {NAMES.get(v, v)} | {len(rows)} | {len(every)} | {len(w3)} | {min(cars):,} .. {max(cars):,}, {sum(cars) / len(cars):,.0f} | {cpu:.0f} | "
              f"{', '.join(str(s) for s in bad) or 'none'} |")
    print()
    for v in variants:
        rows, drops = rows_of(v)
        for s in sorted(drops):
            for d in drops[s]:
                print(f"- {v} seed {s}: {d}")


if __name__ == "__main__":
    main()
