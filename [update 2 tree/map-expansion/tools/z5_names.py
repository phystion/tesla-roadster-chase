# tools/z5_names.py (contract Z5, phase 2): DOUBLE HELIX's names for the map job (contract M4_map_names_everywhere.md:
# "Halo City's new streets: tools\z5_data\names.json"). From tools/z5_data/gen.json (the district as built). Every name
# here is the Z5 design's (reports/Z5_design.md) except "Aero East", this phase's display name for AeroEast's four new
# pieces (today's AeroEast has no name on the map: if the map job names today's AeroEast, the four pieces take ITS name).
#   python -I z5_names.py
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "z5_data")
g = json.load(open(os.path.join(DATA, "gen.json"), encoding="utf-8"))
RANK = {"blvd": "boulevard", "aero": "boulevard", "rung": "street", "lane": "lane"}
streets = []
for c in g["chains"]:
    p = c["p"]
    mid = p[len(p) // 2]
    streets.append({"chain": c["n"], "name": c["lab"], "rank": RANK[c["cls"]], "width": c["w"], "traffic_sets": c["tr"],
                    "mid": [round(mid[0], 1), round(mid[2], 1)],
                    **({"same_as_chain": "AeroEast", "note": "AeroEast's line, in four pieces: show the name the map gives today's AeroEast (it has none today); 'Aero East' if none"} if c["cls"] == "aero" else {})})
ring = g["ring"]
green = g["green"]
places = [
    {"name": "DOUBLE HELIX", "rank": "quarter", "x": round(ring["x"], 1), "z": round(ring["z"] - 420, 1),
     "note": "Halo City's east side, the re-laid district (as BOWLINE / STARBURST / SEA FAN / HIGHSTEP)"},
    {"name": "HALO GREEN", "rank": "landmark", "x": round((green["x0"] + green["x1"]) / 2, 1), "z": round((green["zn"] + green["zs"]) / 2, 1),
     "note": "the square between the two lit crossings: the plaza, its fountain (a small double helix), the lawns"},
    {"name": "THE RING", "rank": "landmark", "x": round(ring["x"], 1), "z": round(ring["z"], 1),
     "note": "an upright ring 110 across astride Aero East in HALO GREEN"},
]
for b in g["bridges"]:
    places.append({"name": b["name"], "rank": "small place", "x": round(b["x"][0], 1), "z": round(b["x"][1], 1),
                   "note": "%s over %s, %.0f clear" % (b["upper_chain"], b["lower_chain"], b["clear"])})
data = {
    "contract": "Z5 (Halo City, DOUBLE HELIX), phase 2, 2026-11-24",
    "how": "W.Map.roads gets { chain, name } for every street below from the layout's Z5 block (layouts/main_z5.lua, ZH.names): "
           "75_map.lua 'apply' for main writes them into UI/MapRoadNames' NAMES. The places are not written anywhere yet: yours to place.",
    "streets": streets,
    "places": places,
    "gone": {"chains": g["goneChains"], "note": "City 2 chains taken out of the road data (and of the map's roads): AeroEast's line goes on as HelixAeroW / C1 / C2 / E"},
    "shortened": {"OuterN": "now ends at C2G9430_m550 (the Outer Avenue's east part is Cyan Way)", "OuterS": "now starts at C2G9430_1702"},
    "not_named": {"lots": [l["name"] for l in g["lots"]], "note": "the bank's and two shops' lots are plain squares for a later job: NO name or sign on the map until they are built"},
}
json.dump(data, open(os.path.join(DATA, "names.json"), "w", encoding="utf-8"), indent=1)
print("names.json: %d streets (%s), %d places" % (len(streets), ", ".join(sorted({s["name"] for s in streets})), len(places)))
