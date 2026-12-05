"""tools/h1_budget.py (contract H1): the part budget of every building tools/h1_proof.luau built, by what the parts are:
the ground storey's modules, the upper storeys' modules, caps, door leaves, the roof, the cores, the add-ons; with the
building's cap (Kit.cap) and the lean step it took. Writes tools/h1_data/budget_last.txt (the report's table).
    python -I tools/h1_budget.py
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "h1_data", "proof_build.json")))
MODS = D["modules"]
rows = []
hdr = "%-18s %-7s %-9s %3s %-8s %-8s %5s %5s %5s %5s %5s %5s %5s %5s | %5s %5s %4s" % (
    "building", "look", "w x d", "st", "plan", "roof", "grnd", "upper", "caps", "door", "roof", "cores", "addon", "other", "parts", "cap", "lean")
rows.append(hdr)
for B in D["buildings"]:
    c = {"g": 0, "u": 0, "cap": 0, "door": 0, "roof": 0, "core": 0, "addon": 0, "other": 0}
    for m in B["mods"]:
        n = MODS[m["m"]]["parts"]
        band = m.get("band")
        if band == "g":
            c["g"] += n
        elif band == "u":
            c["u"] += n
        elif band == "cap":
            c["cap"] += n
        elif band == "door":
            c["door"] += n
        elif band == "roof":
            c["roof"] += n
        else:
            c["addon"] += n
    for p in B["pieces"]:
        r = p.get("role")
        if r == "core" or r == "column":
            c["core"] += 1
        elif r in ("roofsolid", "roof", "hut") or p["name"] in ("Chimney", "ChimneyCap", "Fascia", "RidgeCap", "Vent", "Skylight", "TankStand", "WaterTank",
                                                                 "RoofSign", "RoofSignPosts", "HutDoor", "Planter"):
            c["roof"] += 1
        elif p["name"] == "DoorFrame":
            c["door"] += 1
        else:
            c["addon"] += 1
    s, pl = B["spec"], B["plan"]
    tot = sum(c.values())
    assert tot == B["nParts"], (s["name"], tot, B["nParts"])
    rows.append("%-18s %-7s %-9s %3d %-8s %-8s %5d %5d %5d %5d %5d %5d %5d %5d | %5d %5d %4d" % (
        s["name"], s["look"], "%gx%g" % (s["w"], s["d"]), s["storeys"], pl["kind"], pl["roof"], c["g"], c["u"], c["cap"], c["door"], c["roof"], c["core"],
        c["addon"], c["other"], tot, pl.get("cap", 0), pl.get("lean", 0)))
txt = "\n".join(rows)
print(txt)
open(os.path.join(HERE, "h1_data", "budget_last.txt"), "w").write(txt + "\n")
