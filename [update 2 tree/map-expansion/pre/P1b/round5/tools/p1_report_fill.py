# P1 (2026-11-24, PEDS EVERYWHERE 2026-11-24): puts the measured numbers into reports/P1.md from the tools' own output
# files (p1_data/slices_last.txt, sim_2400.txt, wanted_hunk.diff). python -I p1_report_fill.py
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
P = os.path.join(MX, "reports", "P1.md")
D = os.path.join(HERE, "p1_data")

s = open(P, encoding="utf-8").read()
sl = open(os.path.join(D, "slices_last.txt"), encoding="utf-8").read()
sim = open(os.path.join(D, "sim_2400.txt"), encoding="utf-8").read()
hunk = open(os.path.join(D, "wanted_hunk.diff"), encoding="utf-8").read().rstrip("\n")

# the WantedService hunk, whole
a = s.index("```diff\n") + len("```diff\n")
b = s.index("```", a)
s = s[:a] + hunk + "\n" + s[b:]

rows = ["| City | 2 ms slices | at 60 fps | at 30 fps | CPU | longest slice | slices over 2 ms | longest stretch without a yield (where) |", "|---|---|---|---|---|---|---|---|"]
for m in re.finditer(r"^  (\S.*?)\s+(\d+) slices =\s+([\d.]+) s at 60 fps,\s+([\d.]+) s at 30 fps; ([\d.]+) s CPU; longest slice ([\d.]+) ms; slices over 2 ms (\d+); longest stretch without a yield ([\d.]+) ms \((.*?)\)", sl, re.M):
    rows.append("| %s | %s | %s s | %s s | %s s | %s ms | %s | %s ms (%s) |" % m.groups())
g0 = re.search(r"group 0 .*?: (\d+) slices, ([\d.]+) s CPU, longest slice ([\d.]+) ms", sl)
rows.append("| *Downtown + Uptown at start (10 ms slices, as today)* | %s | | | %s s | %s ms | | |" % g0.groups())
s = s.replace("SLICES_TABLE", "\n".join(rows))
m = re.search(r"ALL CITIES: longest slice ([\d.]+) ms; longest stretch without a yield ([\d.]+) ms", sl)
s = s.replace("LONGEST_SLICE", m.group(1)).replace("LONGEST_STRETCH", m.group(2))
fp = [float(x) for x in re.findall(r"the slowest Peds.near ([\d.]+) ms", sl)]
s = s.replace("FIRST_PICK", "%.2f" % max(fp))
nh = re.search(r"Neon Harbor\s+(\d+) slices =\s+([\d.]+) s at 60 fps,\s+([\d.]+) s at 30 fps", sl)
s = s.replace("SLICES_NH", nh.group(1)).replace("NH60", nh.group(2)).replace("NH30", nh.group(3))
sv = re.search(r"server: require Peds \+ PedConfig \+ PedWalks ([\d.]+) ms \(once\); Peds.groupOf ([\d.]+) us", sl)
s = s.replace("SERVER_REQUIRE", sv.group(1)).replace("SERVER_GROUPOF", sv.group(2))
ms = re.search(r"SIM \[0, 2400\) s at 0.1 s, (\d+) peds: (\d+) ped steps; crossing moments (\d+), overlaps (\d+); sidewalk moments (\d+), overlaps (\d+); smallest gap to a car's centre while crossing ([\d.]+)", sim)
ml = re.search(r"lights: (\d+) crossings at lights checked, (\d+) wrong; laps (\d+), overrun (\d+) \(([\d.]+) %\), stuck (\d+); jumps (\d+) \((\d+) not at an overrun\)", sim)
fails = len(re.findall(r"^  FAIL", sim, re.M))
line = ("every one of the %s peds, 2,400 s at 0.1 s (%s ped steps): **%s crossing moments, %s overlaps; %s sidewalk moments, %s overlaps**; "
        "the nearest car centre while crossing %s studs; **%s crossings at lights, %s wrong**; laps %s, overrun %s (%s %%), stuck %s; jumps %s, %s not at an overrun; FAIL lines %d") % (
    ms.group(1), f"{int(ms.group(2)):,}", f"{int(ms.group(3)):,}", ms.group(4), f"{int(ms.group(5)):,}", ms.group(6), ms.group(7), f"{int(ml.group(1)):,}", ml.group(2), f"{int(ml.group(3)):,}", ml.group(4), ml.group(5), ml.group(6), ml.group(7), ml.group(8), fails)
s = s.replace("SIM_LINE", line)
open(P, "w", encoding="utf-8", newline="\n").write(s)
left = re.findall(r"\b[A-Z_]{6,}\b", s)
print("filled", P, "placeholders left:", sorted(set(x for x in left if x in ("SLICES_TABLE", "LONGEST_SLICE", "LONGEST_STRETCH", "FIRST_PICK", "SLICES_NH", "SERVER_REQUIRE", "SERVER_GROUPOF", "SIM_LINE", "WANTED_DIFF_REST"))))
