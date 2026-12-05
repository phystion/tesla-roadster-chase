# m4_z5_rows.py (contract M4, MAP NAMES round 3, 2026-11-24): puts Halo City's new district (job Z5,
# tools/z5_data/names.json) into THE ONE TABLE map_names.lua, region "halo", ONCE: its streets (their names are also
# written into UI/MapRoadNames' NAMES by 75_map.lua from layouts/main_z5.lua's ZH.names: the table keeps them so every
# name of the new land stands in one place) and its words by M4's ranks ("small place" -> "place"); the no-name rows
# of the chains Z5 took away go (they are no longer in the road data); the Z5 hook comment says it is done.
# Refuses to run twice (a "Z5" row already there). Run: python -I m4_z5_rows.py <map-expansion dir>
import json
import os
import sys

MX = sys.argv[1]
P = os.path.join(MX, "map_names.lua")
s = open(P, encoding="ascii").read()
assert "H_DoubleHelix" not in s, "map_names.lua already holds the Z5 rows"
Z = json.load(open(os.path.join(MX, "tools", "z5_data", "names.json"), encoding="utf-8"))
SRC = "data: tools/z5_data/names.json (Z5; NAMES holds it too: 75_map from layouts/main_z5.lua ZH.names)"
groups, order = {}, []
for st in Z["streets"]:
    if st["name"] not in groups:
        groups[st["name"]] = []
        order.append(st["name"])
    groups[st["name"]].append(st["chain"])
rows = "".join('\t\t\t\t{ name = "%s", chains = { %s }, src = "%s" },\n' % (n, ", ".join('"%s"' % c for c in groups[n]), SRC) for n in order)
a = s.find("\t\t\t},\n\t\t\twords = {\n\t\t\t\t{ id = \"H_Spire\"")
assert a > 0
s = s[:a] + rows + s[a:]
RANK = {"quarter": "quarter", "landmark": "landmark", "small place": "place"}
words = ""
for p in Z["places"]:
    pid = "H_" + "".join(w.capitalize() for w in p["name"].replace("THE ", "THE_").replace("_", " ").split())
    words += '\t\t\t\t{ id = "%s", label = "%s", rank = "%s", x = %d, z = %d, city = "Halo City", src = "data: tools/z5_data/names.json (%s)" },\n' % (
        pid, p["name"], RANK[p["rank"]], round(p["x"]), round(p["z"]), p["note"].replace('"', "'"))
b = s.find("\t\t\t\t{ id = \"H_Spire\"")
s = s[:b] + words + s[b:]
c = s.find("\t\t\tnonames = { { chain = \"Av9800N\"")
assert c > 0
e = s.find("\n", c)
s = s[:c] + "\t\t\tnonames = {  }, -- (round 3: Av9800N / S, St0E, St1152E, AeroEast are gone from the road data: Z5)" + s[e:]
old_hook = s[s.find("\t-- THE HOOK for job Z5"):s.find("\tz5 = {")]
s = s.replace(old_hook, "\t-- Job Z5's district is in (round 3): its streets and words stand in regions.halo above. The list below is a record.\n")
open(P, "w", encoding="ascii", newline="\n").write(s)
print("m4_z5_rows: %d streets (%d chains), %d words into regions.halo" % (len(order), len(Z["streets"]), len(Z["places"])))
