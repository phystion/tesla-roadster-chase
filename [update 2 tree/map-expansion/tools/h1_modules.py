"""tools/h1_modules.py (contract H1, 2026-11-23): THE KIT AS DUMPED -> the city kit's module table.

Reads fixes/kit_dump.json (ServerStorage.MapProps.Buildings.Prefab as the place holds it) and writes
  tools/h1_data/kit_modules.json   every module the kit uses: where it lives in the place ("from": design.folder), its
                                   parts (name, class, size, CFrame relative to the module's pivot, material, colour, kids),
                                   its run width / height / box, which parts are walls (the look recolours them), accents,
                                   fabrics; and the loose pieces (the rooftop unit, the window unit) from the designs
  tools/h1_data/kit_modules.lua    the same as the Lua table 78_citykit.lua carries between its MODULES markers (names,
                                   widths, heights, part counts, the reference part each clone is pivoted by: no asset id)
Every module's pivot convention, read from the eleven designs (reports/H1.md section 1): the face points along the
module's local +X, the module runs along local -Z from its pivot (0 .. -w), its foot at local y 0; a corner (c90o)
occupies local x -7.5 .. 0, z -7.5 .. 0, its two outer faces +X and -Z.

    python -I tools/h1_modules.py
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
OUT = os.path.join(HERE, "h1_data")
os.makedirs(OUT, exist_ok=True)

dump = json.load(open(os.path.join(MX, "fixes", "kit_dump.json")))
CAT = dump["catalogue"]

# the modules the kit lays, by its own role names (78_citykit.lua's ROLES read these)
USED = [
    # ground storey (15 tall: the wall to 12.5, the top trim 12.5 .. 15)
    "Bldg_A_Bot_7.5_Wall_a", "Bldg_A_Bot_15_Wall_a",
    "Bldg_A_Bot_15_Window_a", "Bldg_B_Bot_15_Window_a", "Bldg_C_Bot_15_Window_a", "Bldg_D_Bot_15_Window_a",
    "Bldg_A_Bot_15_Door_a", "Bldg_B_Bot_15_Door_a", "Bldg_C_Bot_15_Door_a",
    "Bldg_A_Bot_15_GarageDoor_a",
    "Bldg_A_Bot_c90o_Wall_a", "Bldg_A_Bot_c90o_Window_a", "Bldg_B_Bot_c90o_Window_a", "Bldg_C_Bot_c90o_Window_a",
    "Bldg_D_Bot_c90o_Window_a",
    # upper storeys, one storey (15)
    "Bldg_A_Top_7.5_WallShort_a", "Bldg_B_Top_7.5_WallShort_a", "Bldg_C_Top_7.5_WallShort_a", "Bldg_D_Top_7.5_WallShort_a",
    "Bldg_A_Top_30_WallShort_a", "Bldg_B_Top_30_WallShort_a", "Bldg_C_Top_30_WallShort_a", "Bldg_D_Top_30_WallShort_a",
    "Bldg_A_Top_c90o_WallShort_a", "Bldg_B_Top_c90oShort_a", "Bldg_C_Top_c90oShort_a", "Bldg_D_Top_c90oShort_a",
    # upper storeys, three at once (45)
    "Bldg_A_Top_7.5_Window_a", "Bldg_B_Top_7.5_Window_a", "Bldg_C_Top_7.5_Window_a",
    "Bldg_A_Top_30_Wall_a", "Bldg_B_Top_30_Wall_a", "Bldg_C_Top_30_Wall_a",
    "Bldg_A_Top_c90o_Window_a", "Bldg_B_Top_c90o_Window_a", "Bldg_C_Top_c90o_Window_a",
    # the plain wall (its one mesh, resized: a blank wall of any size)
    "Bldg_A_Top_7.5_Wall_a",
    # cornices / caps
    "Bldg_A_Cap_30_Straight_a", "Bldg_A_Cap_7.5_Straight_a", "Bldg_A_Cap_c90o_a",
    "Bldg_B_Cap_30_Straight_a", "Bldg_B_Cap_7.5_Straight_a", "Bldg_B_Cap_c90o_a",
    "Bldg_C_Cap_30_Straight_a", "Bldg_C_Cap_7.5_Straight_a", "Bldg_C_Cap_c90o_a",
    "Bldg_D_Cap_30_Straight_a", "Bldg_D_Cap_7.5_Straight_a", "Bldg_D_Cap_c90o_a",
    # door leaves
    "Bldg_Door_A", "Bldg_Door_B",
    # add-ons and dressing
    "Bldg_A_Addon_15_Awning_A", "Bldg_A_Addon_15_Awning_b", "Bldg_Addon_Balcony_A",
    "Bldg_Addon_FireEscape_Lower_a", "Bldg_Addon_FireEscape_Upper_a", "WindowPlanter_IvyB",
]
# loose single parts of the designs (their Addon folders)
LOOSE = {"Bldg_Addon_RooftopUnit_A": "C", "Bldg_Addon_WindowUnit_A": "M"}


def kind_of(name):
    if "_Bot_" in name:
        return "bot"
    if "_Cap_" in name:
        return "cap"
    if name.startswith("Bldg_Door_"):
        return "door"
    if "_Top_" in name:
        return "top"
    if "Planter" in name:
        return "dress"
    return "addon"


def role_of_part(mod, pname, p):
    n = pname.lower()
    kids = p.get("kids", [])
    if "SurfaceAppearance" in kids:
        return "kit"            # trims, glass, panes, caps, frames: kept as the kit has them
    if n.endswith("_wall") or "wall_c90" in n or n.startswith("bldg_top_wall"):
        return "wall"
    if n.endswith("_deco"):
        return "accent"         # B's facade frame (pilasters): the look's accent colour
    if "balcony_a_wall" in n:
        return "accent"
    if n.endswith("_fabric"):
        return "fabric"         # the awning's cloth
    return "kit"


def r(v, nd=3):
    return round(float(v), nd)


mods = {}
for name in USED:
    e = CAT[name]
    parts = e["parts"]
    assert parts, name + " has no parts in the dump"
    # the local box of the whole module from its parts (rotations are yaw multiples of 90 or 0 inside a module)
    lo = [1e9, 1e9, 1e9]
    hi = [-1e9, -1e9, -1e9]
    plist = []
    for p in parts:
        s, cf = p["s"], p["cf"]
        ry = round(cf[4]) % 180
        sx, sz = (s[2], s[0]) if ry == 90 else (s[0], s[2])
        half = (sx / 2, s[1] / 2, sz / 2)
        for i in range(3):
            lo[i] = min(lo[i], cf[i] - half[i])
            hi[i] = max(hi[i], cf[i] + half[i])
        plist.append({"n": p["n"], "c": p["c"], "s": [r(v) for v in s], "cf": [r(v) for v in cf], "mat": p["mat"],
                      "col": p["col"], "kids": p.get("kids", []), "coll": p.get("coll"), "tr": p.get("tr", 0),
                      "role": role_of_part(name, p["n"], p)})
    k = kind_of(name)
    corner = "c90o" in name
    # the run width: along local -Z from the pivot (a corner: 7.5); the wall part's extent where there is one
    walls = [q for q in plist if q["role"] == "wall"]
    if k in ("bot", "top", "cap") and not corner:
        ref = walls[0] if walls else plist[0]
        zmin = ref["cf"][2] - ref["s"][2] / 2
        w = r(-zmin, 2)
    elif corner:
        w = 7.5
    elif k == "door":
        w = 4.0                 # a door leaf: 4 wide (Door_A along its local x, Door_B along its local z)
    else:
        w = r(hi[2] - lo[2], 2)
    h = r(hi[1] - max(lo[1], 0) if k in ("bot", "top", "cap") else hi[1] - lo[1], 2)
    ref = plist[0]
    mods[name] = {
        "from": e["from"], "kind": k, "corner": corner, "w": w, "h": h, "parts": len(plist),
        "box": [r(v) for v in lo + hi], "ref": {"n": ref["n"], "cf": ref["cf"]},
        "walls": [q["n"] for q in plist if q["role"] == "wall"],
        "accent": [q["n"] for q in plist if q["role"] == "accent"],
        "fabric": [q["n"] for q in plist if q["role"] == "fabric"],
        "partsList": plist,
    }

# the loose pieces, from the designs that hold them
for name, des in LOOSE.items():
    d = next(x for x in dump["designs"] if x["name"] == des)
    lp = next(x for x in d["loose"] if x["n"] == name)
    mods[name] = {"from": des + "." + lp["folder"], "kind": "loose", "corner": False, "w": lp["s"][2], "h": lp["s"][1],
                  "parts": 1, "box": [-lp["s"][0] / 2, -lp["s"][1] / 2, -lp["s"][2] / 2, lp["s"][0] / 2, lp["s"][1] / 2, lp["s"][2] / 2],
                  "ref": {"n": name, "cf": [0, 0, 0, 0, 0, 0]}, "walls": [], "accent": [], "fabric": [],
                  "partsList": [{"n": name, "c": lp["c"], "s": lp["s"], "cf": [0, 0, 0, 0, 0, 0], "mat": lp["mat"], "col": lp["col"],
                                 "kids": [], "coll": True, "tr": 0, "role": "kit"}]}

json.dump({"modules": mods, "note": "from fixes/kit_dump.json by tools/h1_modules.py"}, open(os.path.join(OUT, "kit_modules.json"), "w"), indent=1)


# the Lua table
def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_num(v):
    if abs(v - round(v)) < 1e-9:
        return str(int(round(v)))
    return ("%.3f" % v).rstrip("0").rstrip(".")


lines = ["local MODULES = { -- (tools/h1_modules.py from fixes/kit_dump.json: do not edit by hand)"]
for name in USED + list(LOOSE.keys()):
    m = mods[name]
    ref = m["ref"]
    cf = ref["cf"]
    parts = [lua_str(n) for n in m["walls"]]
    acc = [lua_str(n) for n in m["accent"]]
    fab = [lua_str(n) for n in m["fabric"]]
    lines.append("\t[%s] = { from = %s, kind = %s, corner = %s, w = %s, h = %s, parts = %d, box = { %s }," % (
        lua_str(name), lua_str(m["from"]), lua_str(m["kind"]), "true" if m["corner"] else "false", lua_num(m["w"]), lua_num(m["h"]),
        m["parts"], ", ".join(lua_num(v) for v in m["box"])))
    lines.append("\t\tref = { %s, %s, %s, %s, %s }, walls = { %s }, accent = { %s }, fabric = { %s } }," % (
        lua_str(ref["n"]), lua_num(cf[0]), lua_num(cf[1]), lua_num(cf[2]), lua_num(cf[4]), ", ".join(parts), ", ".join(acc), ", ".join(fab)))
lines.append("}")
open(os.path.join(OUT, "kit_modules.lua"), "w").write("\n".join(lines) + "\n")

# a short table for the report
print("%-34s %-6s %-6s %6s %6s %5s  %s" % ("module", "kind", "corner", "w", "h", "parts", "walls/accent/fabric"))
for name in USED + list(LOOSE.keys()):
    m = mods[name]
    print("%-34s %-6s %-6s %6s %6s %5d  %s / %s / %s" % (name, m["kind"], m["corner"], m["w"], m["h"], m["parts"], len(m["walls"]), len(m["accent"]), len(m["fabric"])))
