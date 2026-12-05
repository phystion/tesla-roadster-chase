# F4: the heights rule 1 gives (the offline plan, tools/f4_data/proof.json) against each style's own height limit
# (57_fill.lua's maxH: town 70, beach 125, summit 140, sky 120, harbor 520, strip 400). python -I tools/f4_heights.py
import json, os, collections
HERE = os.path.dirname(os.path.abspath(__file__))
P = json.load(open(os.path.join(HERE, "f4_data", "proof.json"), encoding="utf-8"))
MAXH = {"FillTW": 70, "FillTE": 70, "FillTN": 70, "Stopsmain": 70, "FillC": 125, "FillEW": 140, "FillEE": 140, "FillSK": 120, "FillNH": 520, "FillJ": 400,
        "StructNH": 140, "DistrictNH": 80}
over = collections.defaultdict(list)
for r in P["buildings"]:
    if r["what"] == "scaled":
        h = r["new"]["h"]
        if h > MAXH.get(r["f"], 1e9):
            over[r["f"]].append((r["n"], r["kind"], round(r["scale"], 2), round(r["h"]), round(h)))
for f in sorted(over):
    print(f, len(over[f]), over[f][:12])
