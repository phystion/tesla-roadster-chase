# m4_seed_table.py (contract M4, MAP NAMES 2026-11-24): made the ONE data table [update 2 tree/map-expansion/map_names.lua
# ONCE from m4_names.py's first output (m4_data/names.json). From then on map_names.lua is the table that is edited (a
# "CHANGES 2" renames there); this script REFUSES to run when map_names.lua exists, so it can never overwrite an edit.
# Run: python -I m4_seed_table.py <tools dir>
import json
import os
import sys

HERE = sys.argv[1]
OUT = os.path.normpath(os.path.join(HERE, "..", "map_names.lua"))
if os.path.exists(OUT):
    sys.exit("m4_seed_table: %s exists: edit it, never seed it again" % OUT)
D = json.load(open(os.path.join(HERE, "m4_data", "names.json"), encoding="utf-8"))
REG = [("south", "MX SOUTH", "Coral Key"), ("main", "MX MAIN", "Jackpot City, the three towns"), ("west", "MX WEST", "Neon Harbor"),
       ("east", "MX EAST", "Summit City"), ("sky", "MX SKY", "Cloud Nine"), ("rural", "MX RURAL", "the side roads and their places"),
       ("halo", "CITY2", "Halo City")]


def q(s):
    assert '"' not in s and "\\" not in s
    return '"' + s + '"'


L = []
w = L.append
w("--!nocheck")
w("-- map_names.lua (contract M4, MAP NAMES 2026-11-24): THE ONE TABLE of the map's new names and of every number that says")
w("-- when and how many show. Edit names, ranks, zooms HERE and nowhere else; then make the UI files again:")
w("--   offline: lune run tools/m4_emit.luau <root> <UI dir in> <UI dir out>  (the stage: fixes/stage_mapnames/src/Client/UI)")
w("--   Studio:  C.run(\"75b_map_names.lua\", \"dry\" | \"apply\" | \"undo\")  (every region; 75_map.lua and city2/75_map.lua")
w("--            write their own region's part from this table on each of their own runs)")
w("-- The text that goes into the scripts is written by map_names_text.lua (the same file offline and in Studio).")
w("-- Sources: `src` = the data file and line or field a name comes from; \"chain name\" = the road chain's own name in")
w("-- words; \"mine\" = invented by the M4 agent (reports/M4_names.md lists every one). Pure data: nothing happens on load.")
w("return {")
w("\t-- RANKS: a word is drawn on the world map from zoom k (HUD units a stud; the whole map is ~0.025 on a PC, ~0.015 on a")
w("\t-- phone; the map opens at ~0.54), at `size` x the map's word size; `mini` = also on the minimap; `order` = priority.")
w("\t-- A word without a rank (the main city's 13, the six city names) shows as it always has.")
w("\tranks = {")
for name, r in [("city", (1, 0, 1, True)), ("town", (2, 0.07, 1, True)), ("quarter", (3, 0.09, 1, True)), ("landmark", (4, 0.16, 0.92, False)),
                ("activity", (5, 0.22, 0.92, False)), ("place", (6, 0.3, 0.92, False))]:
    w("\t\t%s = { order = %d, k = %s, size = %s, mini = %s }," % (name, r[0], r[1], r[2], "true" if r[3] else "false"))
w("\t},")
w("\t-- street words written short on the map (whole words; NAMES keeps the full name)")
w('\tshort = { Avenue = "Ave", Street = "St", Road = "Rd", Drive = "Dr", Boulevard = "Blvd" },')
w("\t-- a NEW street name whose last word is one of these is placed after the other new names: dropped first when a view")
w("\t-- is full (then the shortest streets: within a class the longest go first)")
w('\tlastClass = { "Lane", "Court", "Row", "Steps", "Circle", "Spur", "Pier", "Link" },')
w("\t-- CAPS: the most street labels one map window may hold at zoom k (by device), = Downtown's worst window TODAY at that")
w("\t-- zoom. MEASURED by tools/m4_caps.luau on today's UI/MapRoadNames (it rewrites the lines between the markers).")
w("\t-- CAPS BEGIN")
w("\tcaps = { pc = {}, phone = {} },")
w("\t-- CAPS END")
w("\tregions = {")
for key, row, what in REG:
    w("\t\t-- %s" % what)
    w("\t\t%s = {" % key)
    w("\t\t\trow = %s," % q(row))
    w("\t\t\tmarks = %s, -- MapData: --[[M4%sB]] .. --[[M4%sE]]" % (q(key.upper()), key.upper(), key.upper()))
    w("\t\t\tstreets = {")
    groups = {}
    order = []
    for r in D["roads"]:
        if r["region"] != key:
            continue
        g = (r["name"], r["src"])
        if g not in groups:
            groups[g] = []
            order.append(g)
        groups[g].append(r["chain"])
    for g in order:
        w("\t\t\t\t{ name = %s, chains = { %s }, src = %s }," % (q(g[0]), ", ".join(q(c) for c in groups[g]), q(g[1])))
    w("\t\t\t},")
    w("\t\t\twords = {")
    for d in D["districts"]:
        if d["region"] != key:
            continue
        w("\t\t\t\t{ id = %s, label = %s, rank = %s, x = %d, z = %d, city = %s, src = %s }," % (q(d["id"]), q(d["label"]), q(d["rank"]), d["x"], d["z"],
                                                                                               q(d["city"]), q(d["src"].replace('"', "'"))))
    w("\t\t\t},")
    nn = [n for n in D["nonames"] if n["region"] == key]
    w("\t\t\tnonames = { %s }," % ", ".join("{ chain = %s, why = %s }" % (q(n["chain"]), q(n["why"])) for n in nn))
    w("\t\t},")
w("\t},")
w("\t-- THE HOOK for job Z5 (Halo City's east side, not laid yet: reports/Z5_design.md sections 1, 5). When its layout gives")
w("\t-- the chains, add a street row per name to regions.halo.streets; HALO GREEN as a landmark word.")
w("\tz5 = { %s }," % ", ".join(q(h["name"]) for h in D["z5hook"]))
w("}")
open(OUT, "w", encoding="ascii", newline="\n").write("\n".join(L) + "\n")
print("m4_seed_table: wrote %s" % OUT)
