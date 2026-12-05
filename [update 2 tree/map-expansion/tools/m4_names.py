# (PHASE 1 SEED ONLY: since phase 2 the names live in [update 2 tree/map-expansion/map_names.lua, THE ONE TABLE; this script only
# made the first names.json that tools/m4_seed_table.py turned into it. Do not use it to change a name.)
# m4_names.py (contract M4, MAP NAMES 2026-11-24): THE ONE TABLE OF NEW MAP NAMES, with where each comes from.
#   roads      every road chain of Shared/RoadNetwork that has no name on the map today gets one, per region (the
#              generator's block), or stands on the stated NO-NAME list
#   districts  the words on the map (city parts, towns, landmarks, small places), each with its RANK and its anchor
# Sources, in this order: DATA (a name written in a layout / report / data file: the file and the field or line is
# kept as `src`), else the CHAIN'S OWN NAME split into words (src "chain name"), else MINE (src "mine": invented by the
# M4 agent, each listed in reports/M4_names.md).
# In:  m4_data/chains_today.json (m4_chains.luau on today's src), m4_data/layouts.json (m4_layouts.luau)
# Out: m4_data/names.json  (read by m4_emit.py, m4_picture.py and the report)
# Run: python -I m4_names.py <tools dir>
import json
import os
import re
import sys

HERE = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
CH = json.load(open(os.path.join(HERE, "m4_data", "chains_today.json"), encoding="utf-8"))
LY = json.load(open(os.path.join(HERE, "m4_data", "layouts.json"), encoding="utf-8"))

BLOCK_REGION = {"MX SOUTH": "south", "MX MAIN": "main", "MX WEST": "west", "MX EAST": "east", "MX SKY": "sky", "MX RURAL": "rural",
                "CITY2": "halo", "TUNNELS": "main"}
REGION_ROW = {"south": "MX SOUTH", "main": "MX MAIN", "west": "MX WEST", "east": "MX EAST", "sky": "MX SKY", "rural": "MX RURAL", "halo": "CITY2"}

roads = []      # { region, chain, name, src }
nonames = []    # { region, chain, why }
districts = []  # { id, label, rank, x, z, region, src, city }


def road(region, chain, name, src):
    roads.append({"region": region, "chain": chain, "name": name, "src": src})


def words(chain):
    """LighthouseRoad -> Lighthouse Road (the chain's own name as words)"""
    return re.sub(r"(?<=[a-z])(?=[A-Z])", " ", chain)


# ---------------------------------------------------------------------------------------------------------------------
# GRIDS: one name per grid line (avenue / street index from the chain's own coordinates), so a street keeps its name
# across the avenues it crosses, and a link from the grid to its ring keeps the name of the line it continues.
# ---------------------------------------------------------------------------------------------------------------------
def nearest(v, x0, step, n):
    i = round((v - x0) / step)
    return i if 0 <= i < n and abs(v - (x0 + i * step)) < abs(step) * 0.2 else None


GRIDS = {
    # Coral Key: avenues x 5020 + 486 i (0 .. 10), streets z 5120 + 465 j (0 .. 4) (layouts/south.lua's grid, W.Grids C)
    "south": {
        "src": "mine (shells for avenues, the shore for streets)",
        "av": (5020, 486, ["Conch Avenue", "Cowrie Avenue", "Scallop Avenue", "Nautilus Avenue", "Whelk Avenue", "Abalone Avenue",
                           "Limpet Avenue", "Murex Avenue", "Coquina Avenue", "Triton Avenue", "Volute Avenue"]),
        "st": (5120, 465, ["Surf Street", "Shoal Street", "Tide Street", "Breaker Street", "Driftwood Street"]),
        "match": r"^C(Av|St|Link)",
    },
    # Neon Harbor: avenues x -14980 + 537 i (WAv1 = i 0), streets z -3280 + 296 j (WSt1 = j 0) (layouts/west.lua, W.Grids NH)
    "west": {
        "src": "mine (lettered avenues; harbour trades for streets)",
        "av": (-14980, 537, ["Avenue A", "Avenue B", "Avenue C", "Avenue D", "Avenue E", "Avenue F", "Avenue G", "Avenue H"]),
        "st": (-3280, 296, ["Canal Street", "Ferry Street", "Barge Street", "Keel Street", "Ballast Street", "Cargo Street", "Tug Street",
                            "Hull Street", "Cutter Street", "Buoy Street", "Gull Street"]),
        "match": r"^W(Av|St|Link)",
    },
    # Summit City: two grids (W x 15320 / 15760, E x 18400 / 18840 / 19280), one street set z -1380 + 395 j across both
    "east": {
        "src": "mine (ice and stone for avenues, rocks for streets)",
        "av": (15320, 440, ["Moraine Avenue", "Glacier Avenue"]),
        "av2": (18400, 440, ["Cirque Avenue", "Alpine Avenue", "Tundra Avenue"]),
        "st": (-1380, 395, ["Granite Street", "Flint Street", "Slate Street", "Quartz Street", "Marble Street", "Basalt Street",
                            "Shale Street", "Garnet Street", "Cobalt Street"]),
        "match": r"^E[EW](Av|St|Link)",
    },
    # Jackpot City: AvWest x -300, AvEast x 1300; streets z -4200 - 640 j (j 0 .. 5)
    "main": {
        "src": "mine (the tables and the till: the Starburst's cards are data)",
        "av": (-300, 1600, ["Roulette Avenue", "Blackjack Avenue"]),
        "st": (-4200, -640, ["Fortune Street", "Lucky Street", "Silver Street", "Bonus Street", "Penny Street", "Dollar Street"]),
        "match": r"^J(Av|St|Link)",
    },
    # Cloud Nine: avenues x 1760 / 2000 / 2240, streets z 4560 / 4820
    "sky": {
        "src": "mine (clouds and winds)",
        "av": (1760, 240, ["Cirrus Avenue", "Stratus Avenue", "Nimbus Avenue"]),
        "st": (4560, 260, ["Zephyr Street", "Breeze Street"]),
        "match": r"^SK(Av|St)",
    },
}

# the three towns (no name anywhere in the data: "the towns have none yet", layouts/main.lua 4090): names mine
TOWNS = {
    "TW": {"town": "WILLOW BEND", "id": "TownWillowBend", "main": "High Street", "axis": "z", "x0": 200, "step": 200,
           "st": ["Alder Street", "Hazel Street", "Rowan Street", "Juniper Street", "Holly Street"], "at": (-6800, 600)},
    "TE": {"town": "HAYFIELD", "id": "TownHayfield", "main": "Market Street", "axis": "z", "x0": 800, "step": 200,
           "st": ["Barley Street", "Clover Street", "Meadow Street", "Harvest Street", "Thistle Street"], "at": (7900, 1200)},
    "TN": {"town": "SAGE FLATS", "id": "TownSageFlats", "main": "Front Street", "axis": "x", "x0": 700, "step": 200,
           "st": ["Cactus Street", "Yucca Street", "Adobe Street", "Coyote Street", "Agave Street", "Canyon Street", "Mesquite Street"],
           "at": (1300, -3100)},
}

# fixed names by chain (DATA where a file names the street, else the chain's words, else mine)
FIXED = {
    # Jackpot City: reports/Z2.md lines 20-23 (Old Town's "Main", MARKET LANE, THE CRESCENT, TOWER CIRCLE, WELCOME
    # CIRCLE, the Strip run on as each circle's spoke) and 33 (THE SKYWAY: layouts/main.lua Z2 "sky")
    "JOldMain": ("Main Street", "data: reports/Z2.md 19 (Old Town's Main)"),
    "JOldMarket": ("Market Lane", "data: reports/Z2.md 20 (MARKET LANE)"),
    "JCrescent": ("The Crescent", "data: reports/Z2.md 20 (THE CRESCENT)"),
    "JTowerRing": ("Tower Circle", "data: reports/Z2.md 21 (TOWER CIRCLE)"),
    "JWelcomeRing": ("Welcome Circle", "data: reports/Z2.md 21 (WELCOME CIRCLE)"),
    "JTowerSpoke": ("The Strip", "data: reports/Z2.md 22 (the Strip run on as each one's spoke)"),
    "JWelcomeSpoke": ("The Strip", "data: reports/Z2.md 22 (the Strip run on as each one's spoke)"),
    "JSkyway": ("The Skyway", "data: reports/Z2.md / layouts/main.lua Z2.sky (THE SKYWAY)"),
    "JSkyFoot": ("The Skyway", "data: the Skyway's ramp (layouts/main.lua Z2.pads JSkyFoot)"),
    "JSkyLeg": ("The Skyway", "data: the Skyway's ramp"),
    "JSkyLink": ("The Skyway", "data: the Skyway's ramp"),
    "JOldNW1": ("Saddle Street", "mine (an Old Town side street)"),
    "JOldSE1": ("Spur Street", "mine (an Old Town side street)"),
    "JOldSE2": ("Lasso Street", "mine (an Old Town side street)"),
    "JCourtE4": ("Motel Court", "mine (the court of the DESERT STAR MOTEL, reports/Z2.md 33)"),
    # Neon Harbor
    "WDiag6E": ("Broadway", "data: reports/Z1.md (Broadway = the diagonal)"),
    "WDiag7E": ("Broadway", "data: reports/Z1.md (Broadway = the diagonal)"),
    "WDiag7W": ("Broadway", "data: reports/Z1.md (Broadway = the diagonal)"),
    "WDiag8W": ("Broadway", "data: reports/Z1.md (Broadway = the diagonal)"),
    "WDock1": ("Dock Road", "data: reports/Z1.md 71 (dock road 1)"),
    "WDock2": ("Dock Road", "data: reports/Z1.md (the dock roads)"),
    "WDock3": ("Dock Road", "data: reports/Z1.md (the dock roads)"),
    "WRing": ("Neon Ring", "mine (the city's ring highway; as Coral Loop / Summit Loop)"),
    # Summit City
    "ECrestN": ("Crest Road", "chain name"),
    "ECrestS": ("Crest Road", "chain name"),
    "ESwitchback": ("The Switchback", "chain name"),
    # the north town's two edge streets
    "TNEdgeNorth": ("North Edge Road", "chain name"),
    "TNEdgeSouth": ("South Edge Road", "chain name"),
    # Cloud Nine
    "SkyRing": ("Cloud Ring", "mine (Cloud Nine's ring street)"),
    "SkyIsletSpur": ("Islet Spur", "chain name"),
    # Halo City (city2/layout.lua's own words where it has them)
    "AeroEast": ("Aero Boulevard", "chain name (AeroEast / AeroWest: one boulevard through the core)"),
    "AeroWest": ("Aero Boulevard", "chain name"),
    "BeltN": ("Halo Beltway", "data: reports/Z5_design.md 63 (the beltway)"),
    "BeltS": ("Halo Beltway", "data: reports/Z5_design.md 63 (the beltway)"),
    "OuterN": ("Outer Avenue", "data: reports/Z5_design.md 45 (the Outer Avenue)"),
    "OuterS": ("Outer Avenue", "data: reports/Z5_design.md 45 (the Outer Avenue)"),
    "Av8000N": ("Lumen Avenue", "mine"),
    "Av8000S": ("Lumen Avenue", "mine"),
    "St0W": ("Arc Street", "mine"),
    "St1152W": ("Beam Street", "mine"),
    "Spoke0": ("Vega Way", "mine (the six spokes from the Spire: stars)"),
    "Spoke1": ("Rigel Way", "mine"),
    "Spoke2": ("Altair Way", "mine"),
    "Spoke3": ("Deneb Way", "mine"),
    "Spoke4": ("Lyra Way", "mine"),
    "Spoke5": ("Orion Way", "mine"),
    "Radial1": ("Comet Boulevard", "mine (the four radial boulevards, reports/Z5_design.md 28)"),
    "Radial2": ("Meteor Boulevard", "mine"),
    "Radial4": ("Quasar Boulevard", "mine"),
    "Radial5": ("Pulsar Boulevard", "mine"),
    "Link1": ("Halo Link", "mine (the four links to the beltway)"),
    "Link2": ("Halo Link", "mine"),
    "Link4": ("Halo Link", "mine"),
    "Link5": ("Halo Link", "mine"),
    "Midway": ("Midway", "chain name"),
    "Bayline": ("Bayline", "chain name"),
    "SummitRoad": ("Summit Road", "chain name"),
}
for k in range(6):
    FIXED["SpireRing%d" % k] = ("Spire Ring", "data: city2/layout.lua 217 (the Spire ring)")
    FIXED["Orbit%d" % k] = ("The Orbit", "data: city2/layout.lua 217 (Orbit)")
    FIXED["ShoreDrive%d" % k] = ("Shore Drive", "data: city2/layout.lua 217 (Shore Drive)")
    FIXED["Halo%d" % k] = ("The Halo", "data: city2/layout.lua 309 (the raised HALO)")
for k in (0, 2, 4):
    FIXED["Skyway%d" % k] = ("Halo Skyway", "data + mine: city2/layout.lua 311 (Skyway j); 'Halo' added so it is not Downtown's Skyway")

# Halo City: what job Z5 takes away (reports/Z5_design.md section 3): no name now, a hook for the new streets
Z5_GOES = {"Av9800N", "Av9800S", "St0E", "St1152E"}
Z5_HOOK = [  # (name, what) from reports/Z5_design.md sections 1 and 5: their chains do not exist yet
    ("Cyan Way", "boulevard"), ("Magenta Way", "boulevard"), ("North Rung", "street"), ("South Rung", "street"),
    ("Lab Lane", "lane"), ("Cape Lane", "lane"), ("Dock Lane", "lane"), ("Garden Lane", "lane"),
]


def grid_name(region, c):
    g = GRIDS[region]
    m = re.match(g["match"], c["road"])
    if not m:
        return None
    b = c["box"]
    ns = (b[3] - b[1]) > (b[2] - b[0])  # runs north-south: an avenue's line (x fixed)
    if ns:
        x = (b[0] + b[2]) / 2
        for key in ("av", "av2"):
            if key in g:
                x0, step, names = g[key]
                i = nearest(x, x0, step, len(names))
                if i is not None:
                    return names[i]
    else:
        z = (b[1] + b[3]) / 2
        x0, step, names = g["st"]
        i = nearest(z, x0, step, len(names))
        if i is not None:
            return names[i]
    return None


def town_name(c):
    m = re.match(r"^(T[WEN])(Main|St(\d+)_\d)$", c["road"])
    if not m:
        return None
    t = TOWNS[m.group(1)]
    if m.group(2) == "Main":
        return t["main"]
    return t["st"][int(m.group(3))]


for c in CH:
    if c.get("name"):
        continue
    region = BLOCK_REGION.get(c["block"])
    ch = c["road"]
    if region is None:
        nonames.append({"region": c["block"], "chain": ch, "why": "outside the regions (old map)"})
        continue
    if ch in FIXED:
        n, src = FIXED[ch]
        road(region, ch, n, src)
        continue
    if region == "halo" and ch in Z5_GOES:
        nonames.append({"region": "halo", "chain": ch, "why": "job Z5 takes it away (reports/Z5_design.md 3)"})
        continue
    if region == "rural":
        road(region, ch, words(ch), "data: the chain's name (layouts/rural.lua), title case")
        continue
    t = town_name(c)
    if t:
        road(region, ch, t, "mine (the town's scheme)")
        continue
    if region in GRIDS:
        n = grid_name(region, c)
        if n:
            road(region, ch, n, GRIDS[region]["src"] + "; by its grid line")
            continue
    nonames.append({"region": region, "chain": ch, "why": "NOT MATCHED (a fault: look)"})

# ---------------------------------------------------------------------------------------------------------------------
# DISTRICTS (words). Ranks: city > town > quarter > landmark > activity > place.
# ---------------------------------------------------------------------------------------------------------------------
def dist(id_, label, rank, x, z, region, src, city):
    districts.append({"id": id_, "label": label, "rank": rank, "x": round(x), "z": round(z), "region": region, "src": src, "city": city})


W = LY["west"]
# Neon Harbor's quarters: layouts/west.lua W.Z1.districts (names), anchored at the middle of each one's lots (W.Z1.lots)
sums = {}
for lot in W["Z1"]["lots"].values():
    dname = lot.get("district")
    if dname:
        s = sums.setdefault(dname, [0, 0, 0])
        s[0] += lot["cx"]
        s[1] += lot["cz"]
        s[2] += 1
for dd in W["Z1"]["districts"].values():
    s = sums.get(dd["name"])
    if s:
        dist("NH_" + dd["name"], dd["name"].upper(), "quarter", s[0] / s[2], s[1] / s[2], "west",
             "data: layouts/west.lua W.Z1.districts (%s); anchor = the middle of its %d lots (W.Z1.lots)" % (dd["name"], s[2]), "Neon Harbor")
sp = W["Z1c"]["spots"]
bx = sum(v["2"][0] for v in sp.values()) / len(sp)
bz = sum(v["2"][2] for v in sp.values()) / len(sp)
dist("NH_Bowline", "BOWLINE", "quarter", bx, bz, "west", "data: reports/Z1b.md / Z1c.md (BOWLINE); anchor = the middle of W.Z1c.spots", "Neon Harbor")
LM = {"ClockTower": "CLOCK TOWER", "MarketArch": "MARKET ARCH", "Mast": "THE MAST", "HarborLight": "HARBOR LIGHT"}
for lm in W["Z1"]["landmarks"].values():
    if lm["id"] in LM:
        dist("NH_" + lm["id"], LM[lm["id"]], "landmark", lm["x"], lm["z"], "west", "data: layouts/west.lua W.Z1.landmarks %s" % lm["id"], "Neon Harbor")
cap = W["Z1c"]["capstan"]
dist("NH_Quarterdeck", "QUARTERDECK", "landmark", cap["x"], cap["z"], "west", "data: reports/Z1c.md 15 (THE QUARTERDECK); anchor W.Z1c.capstan", "Neon Harbor")
br = W["Z1c"]["bridge"]
dist("NH_ChandlerBridge", "CHANDLER BRIDGE", "landmark", br["x"], br["z"], "west", "data: reports/Z1c.md 12 (THE CHANDLER BRIDGE); anchor W.Z1c.bridge", "Neon Harbor")

M = LY["main"]
ot = M["Z2"]["oldTown"]
ox = (ot["corner"][0] + ot["J1"][0] + ot["J2"][0] + ot["E"][0]) / 4
oz = (ot["corner"][2] + ot["J1"][2] + ot["J2"][2] + ot["E"][2]) / 4
dist("J_OldTown", "OLD TOWN", "quarter", ox, oz, "main", "data: reports/Z2.md 31 (OLD TOWN); anchor = W.Z2.oldTown's corner, J1, J2, E", "Jackpot City")
dist("J_ResortRow", "RESORT ROW", "quarter", 400, -6300, "main", "data: reports/Z2.md 32 (RESORT ROW, along the Strip's middle blocks); anchor mine", "Jackpot City")
dist("J_DesertEdge", "DESERT EDGE", "quarter", 1150, -6700, "main", "data: reports/Z2.md 33 (DESERT EDGE, the east blocks behind the Skyway); anchor mine", "Jackpot City")
c2b = M["Z2b"]["centre"]
dist("J_Starburst", "STARBURST", "quarter", c2b[0], c2b[2] + 330, "main", "data: reports/Z2b.md (Starburst); anchor W.Z2b.centre, 330 south of the circus", "Jackpot City")
for circ in M["Z2"]["circles"].values():
    if circ["key"] == "Tower":
        dist("J_Needle", "THE NEEDLE", "landmark", circ["centre"][0], circ["centre"][2], "main", "data: reports/Z2.md 31 (THE NEEDLE on Tower Circle); anchor W.Z2.circles Tower", "Jackpot City")
    if circ["key"] == "Welcome":
        dist("J_WelcomeSign", "WELCOME SIGN", "landmark", circ["centre"][0], circ["centre"][2], "main", "data: reports/Z2.md 34 (THE WELCOME SIGN on Welcome Circle); anchor W.Z2.circles Welcome", "Jackpot City")
dist("J_LuckyStar", "LUCKY STAR", "landmark", c2b[0], c2b[2], "main", "data: reports/Z2b.md 34 (the Lucky Star on THE MOUND); anchor W.Z2b.centre", "Jackpot City")
dist("J_Arrow", "THE ARROW", "landmark", 916, -6408, "main", "data: 71_structure_J.lua 889 (THE ARROW by the motel, round JCourtE4's pad (916, -6408))", "Jackpot City")

S = LY["south"]
sp = {v["1"]: v["2"] for v in S["Z3b"]["spots"].values()}
dist("C_SeaFan", "SEA FAN", "quarter", 5700, 5600, "south", "data: reports/Z3b.md (the district SEA FAN); anchor mine, inside the fan north of the lagoon", "Coral Key")
q = sp["Sea Fan Square"]
dist("C_SeaFanSquare", "SEA FAN SQ", "landmark", q[0], q[2], "south", "data: layouts/south.lua W.Z3b.spots 'Sea Fan Square' (SEA FAN SQUARE, shortened)", "Coral Key")
q = sp["the lagoon's middle"]
dist("C_Lagoon", "THE LAGOON", "landmark", q[0], q[2], "south", "data: layouts/south.lua W.Z3b.spots 'the lagoon's middle' (THE LAGOON)", "Coral Key")

E = LY["east"]
sp = {v["1"]: v["2"] for v in E["Z4b"]["spots"].values()}
q = sp["Highstep's middle (Z4b)"]
dist("S_Highstep", "HIGHSTEP", "quarter", q[0], q[2], "east", "data: layouts/east.lua W.Z4b.spots \"Highstep's middle\"", "Summit City")
q = sp["Bell Square (Z4b)"]
dist("S_BellSquare", "BELL SQUARE", "landmark", q[0], q[2], "east", "data: layouts/east.lua W.Z4b.spots 'Bell Square'", "Summit City")

# Halo City (city2/layout.lua; the city moved by (+2048, -5120): the Spire's middle as reports/Z5_design.md 71 has it;
# the balloon field and the charge plaza did not move: W.Field / W.Charge as the layout puts them)
dist("H_Spire", "THE SPIRE", "landmark", 10948, -4544, "halo", "data: reports/Z5_design.md 72 (the Spire at (10948, -4544))", "Halo City")
dist("H_BalloonField", "BALLOON FIELD", "landmark", 4445, 441, "halo", "data: city2/layout.lua 207 W.Field (the balloon field)", "Halo City (its old site)")
dist("H_ChargePlaza", "CHARGE PLAZA", "landmark", 4445, 715, "halo", "data: city2/layout.lua 206 W.Charge (the charge plaza)", "Halo City (its old site)")

# the towns
for tag, t in TOWNS.items():
    dist(t["id"], t["town"], "town", t["at"][0], t["at"][1], "main", "mine (name); anchor = the town's grid box middle (layouts/main.lua TOWN)", "town")

# the side roads' bigger places (layouts/rural.lua W.Places: id and kind are data; the words are the id split)
KEEP_KINDS = {"harbour", "lighthouse", "quarry", "drivein", "scrapyard", "sawmill", "boatyard"}
for p in LY["rural"]["places"]:
    if p["kind"] in KEEP_KINDS:
        f = p["front"]
        fx, fz = (f["1"], f["3"]) if isinstance(f, dict) else (f[0], f[2])
        lab = words(p["id"]).upper().replace("DRIVE IN", "DRIVE-IN")
        dist("R_" + p["id"], lab, "place", fx, fz, "rural", "data: layouts/rural.lua W.Places %s (kind %s), the id as words" % (p["id"], p["kind"]), "rural")

# long names: at most 13 letters on the map (the main city's longest is SOCCER FIELD, 12)
for d in districts:
    if len(d["label"]) > 13:
        d["long"] = d["label"]
        d["label"] = d["label"].replace("THE ", "")
        if len(d["label"]) > 13:
            d["label"] = d["label"].replace("BRIDGE", "BR.").replace("EAST ", "E. ")

out = {"roads": roads, "nonames": nonames, "districts": districts, "z5hook": [{"name": n, "kind": k} for n, k in Z5_HOOK],
       "regionRow": REGION_ROW}
json.dump(out, open(os.path.join(HERE, "m4_data", "names.json"), "w", encoding="utf-8"), indent=1)
by = {}
for r in roads:
    by.setdefault(r["region"], set()).add(r["name"])
print("m4_names: %d chains named (%s), %d on the no-name list, %d words" % (len(roads), ", ".join("%s %d names" % (k, len(v)) for k, v in by.items()),
                                                                           len(nonames), len(districts)))
for n in nonames:
    print("  no name:", n)
