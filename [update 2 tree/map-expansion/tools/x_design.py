# Contract X (side roads), offline: THE DESIGN of the side roads and their places (x_gen.py turns it into the layout's
# data). Every number is world studs, +x east, +z south; a road is given as its joins and its control points in the
# plan (x_geom.fillet rounds each corner). Drawn over the ground's contours to keep to its valleys.
HALF = 14.0  # a side road's half width (28: RoadNetwork.DIRT_WIDTH, the narrowest road the game's road data names)
HW_HALF = 33.0
GATE_SLIP = 160.0  # straight and level from a highway's centre line (the exit and merge lanes reach 80 out)
GATE_DEAD = 90.0  # straight on from a town street's dead end (its deck tapers 36 -> 28 over the first piece)
GATE_TEE = 70.0  # the stem of a T: square to the through road, level
RADIUS = 420.0

# ---------------------------------------------------------------------------------------------------------------
# THE ROADS. join kinds:
#   ("slip", chain, [nodes], side)  an exit + a merge lane at a highway's node; candidate nodes in order (the layout's
#                                   _G.MX_RURAL_JOIN[road] = k takes the k-th); side "L" / "R" of the chain's way, "out"
#                                   = away from a ring's middle
#   ("dead", node)                  on from a town street's dead end, straight on
#   ("tee", road, (x, z))           a T on another side road (its node on a straight of that road's line, nearest this)
#   ("end", (x, z))                 a place's own short drive ends here
# ---------------------------------------------------------------------------------------------------------------
ROADS = []


def road(name, region, start, pts, end, radius=RADIUS, **kw):
    ROADS.append(dict(name=name, region=region, start=start, ctrl=[tuple(p) for p in pts], end=end, radius=radius, **kw))


# ===== THE MAINLAND, WEST: WESTMOOR (north of the Westway, up the north-west coast to the north cape) =====
# (2026-11-22, the follow-up on Studio's measures, reports/X_obstacles_from_studio.csv: the Westway's north side is
# taken by four road stunt pieces from x -7,464 to -3,100 but for one node, MXWW_23, and the North Spur's west side by
# two stunt bays but for one, MXNS_31; both only with 94-stud exit and merge lanes (the lanes' stretch then ends 150+
# along from the pieces). So Westmoor has two joins: MoorRoad leaves the Westway at MXWW_23 and runs up the coast and
# along the north to the cape's lighthouse (CapeLane's old line is its end); HeathRoad leaves MoorRoad in a T and
# joins the North Spur at MXNS_31 on its west side ("L": the spur runs north, so its west is its left).)
road("MoorRoad", "main", ("slip", "Westway", ["MXWW_23"], "R"),
     [(-6100, -700), (-7000, -1250), (-7200, -2000), (-6900, -2500), (-6300, -3450), (-5500, -4450), (-4600, -5450), (-3650, -6300), (-2700, -6950),
      (-1900, -6750), (-1450, -7300), (-1150, -8000), (-800, -8650)],
     ("end", (-600, -9050)), lanes=(94, 94))
road("HeathRoad", "main", ("tee", "MoorRoad", (-6527, -960)),
     [(-6100, -1550), (-4900, -1750), (-3950, -2350), (-3400, -3050), (-2700, -3700), (-1900, -4250), (-1500, -4950)],
     ("slip", "NorthSpur", ["MXNS_31"], "L"), lanes=(94, 94))
road("MidRoad", "main", ("tee", "HeathRoad", (-5300, -1690)),
     [(-5150, -2650), (-4650, -3550), (-3850, -4450), (-3000, -5250), (-2550, -6000)],
     ("tee", "MoorRoad", (-3200, -6608)))
road("QuarryLoop", "main", ("tee", "HeathRoad", (-2500, -3830)),
     [(-1900, -3500), (-1200, -3250), (-1300, -2860), (-2100, -2950)],
     ("tee", "HeathRoad", (-3150, -3320)))

# ===== THE MAINLAND, WEST, SOUTH OF THE WESTWAY: out of the west town =====
road("SaltLoop", "main", ("dead", "MXTW_m6200_400"),
     [(-5500, 420), (-4700, 650), (-3800, 850), (-3250, 1300), (-3500, 1850), (-4700, 1950), (-5600, 1700), (-6000, 1300)],
     ("dead", "MXTW_m6200_1000"))
road("CoveDrive", "main", ("dead", "MXTW_m7400_1000"),
     [(-7650, 1060)], ("end", (-7828, 1123)))  # (its last piece square to the shore: the harbour's pier straight out)

# ===== THE MAINLAND CENTRE (between the Mesa Road, the Eastway and the old map) =====
road("OrchardRoad", "main", ("slip", "BeltS", ["C2BS_63"], "out"),
     [(8450, -4000), (7700, -3500), (6700, -3250), (5600, -3550), (4500, -4150), (3400, -4250), (2550, -3900), (2300, -3250)],
     ("end", (2350, -2950)))
# (2026-11-22, the follow-up: no Eastway node is free on either side between the roadside stop at x 7,600 .. 8,363 and
# the stop at 10,950 .. 11,714 (two glide pieces fill the rest), so the old FieldRoad's Eastway end is gone: MillRoad
# carries on along FieldRoad's old line to the beltway's south side)
road("MillRoad", "main", ("tee", "OrchardRoad", (4900, -3800)),
     [(4850, -2800), (5200, -1700), (5900, -1000), (7000, -750), (7900, -850), (8800, -550), (9300, -800), (9550, -1500), (9300, -2450)],
     ("slip", "BeltS", ["C2BS_50"], "out"))

# ===== THE MAINLAND NORTH (north of the Mesa Road and Halo City) =====
road("NorthCoastRoad", "main", ("slip", "BeltN", ["C2BN_34"], "out"),
     [(10950, -6800), (10200, -7350), (8800, -7600), (7300, -7600), (5800, -7700), (4300, -7900), (2900, -7900), (2050, -8150), (1600, -8650), (1350, -8000), (1750, -7250)],
     ("tee", "UplandRoad", (2500, -6250)))
road("NorthPierLane", "main", ("tee", "NorthCoastRoad", (7700, -7600)),
     [(7712, -7775)], ("end", (7724, -7949)))  # (square to the shore: the harbour at its end)
road("UplandRoad", "main", ("slip", "BeltN", ["C2BN_18"], "out"),
     [(9000, -6300), (8100, -6150), (6900, -6050), (5600, -6250), (4300, -6550), (3200, -6350), (2500, -6250)],
     ("end", (2200, -6200)))

# ===== THE MAINLAND, EAST OF HALO CITY =====
road("CapeRoad", "main", ("slip", "BeltN", ["C2BN_66"], "out"),
     [(13600, -4800), (14000, -5600), (13500, -6600), (12300, -7150)],
     ("tee", "NorthCoastRoad", (11450, -7050)))
road("LighthouseRoad", "main", ("slip", "BeltS", ["C2BS_04"], "out"),
     [(13550, -4000), (13600, -3250), (12500, -2600), (12100, -1700), (11900, -700)],
     ("end", (11850, -300)))

# ===== THE MAINLAND SOUTH (south of the Midway and the Eastway) =====
road("BrookLoop", "main", ("dead", "MXTE_7300_800"),
     [(6700, 1000), (5600, 1050), (5100, 1500), (5400, 1950), (6400, 2000), (7000, 1750)],
     ("dead", "MXTE_7300_1600"))
# (2026-11-22, the follow-up: BayRoad and its pier lane are gone: the land between the Eastway and the south coast east
# of Halo Bridge North has no join left (glide_2 and the roadside stop stop_05 on the Eastway's south side, the stunt
# bay loop_02 over Halo Bridge North), and a side road may not cross either highway)

# ===== THE WEST LAND (round Neon Harbor) =====
road("HarbourLoop", "west", ("slip", "WRing", ["MXWR_11"], "out"),
     [(-12050, -4950), (-13500, -5000), (-15200, -4950), (-16600, -4300), (-16900, -2800), (-16850, -1000), (-16600, 700), (-15300, 1500), (-13700, 1550), (-12550, 1400)],
     ("slip", "WRing", ["MXWR_41"], "out"))
road("WestLink", "west", ("tee", "HarbourLoop", (-16880, -1500)),
     [(-16200, -1504)], ("slip", "WRing", ["MXWR_59"], "out"))
road("NetLane", "west", ("tee", "HarbourLoop", (-12060, -4250)),
     [(-11400, -4350)], ("end", (-10820, -4872)))
road("NorthCoveLane", "west", ("tee", "HarbourLoop", (-14300, -4990)),
     [(-14330, -5700)], ("end", (-14372, -6299)))
road("WestCoveLane", "west", ("tee", "HarbourLoop", (-16880, -2050)),
     [(-17500, -2060)], ("end", (-17800, -2060)))
road("SouthCoveLane", "west", ("tee", "HarbourLoop", (-14500, 1530)),
     [(-14520, 2150)], ("end", (-14475, 2788)))
road("SaltPanLane", "west", ("tee", "HarbourLoop", (-12560, 700)),
     [(-11600, 900), (-11100, 1600)], ("end", (-10950, 1900)))

# ===== THE EAST LAND (round Summit City) =====
road("PassRoad", "east", ("slip", "ERing", ["MXER_19"], "out"),
     [(18620, -2400), (19500, -2800), (21000, -2700), (22200, -1700), (22350, 0), (22400, 1500), (21600, 2900), (20000, 3550), (18000, 3700),
      (16100, 3450), (14650, 2500), (14550, 1400)],
     ("slip", "ERing", ["MXER_126"], "out"), radius=520)
road("EastLink", "east", ("slip", "ERing", ["MXER_30"], "out"),
     [(21000, -330)], ("tee", "PassRoad", (22300, -400)))
road("FirLane", "east", ("slip", "ERing", ["MXER_34"], "out"),
     [(20500, 900), (21300, 1100)], ("tee", "PassRoad", (22390, 1000)))

# ===== CORAL KEY (the island's two ends) =====
road("PalmLoop", "south", ("slip", "CRing", ["MXCR_60"], "out"),
     [(4000, 6300), (3200, 6650), (2400, 6950), (1800, 6350), (1450, 5600), (1700, 5050), (2350, 5550), (3300, 5350), (3950, 5550)],
     ("slip", "CRing", ["MXCR_62"], "out"))
road("ReefLoop", "south", ("slip", "CRing", ["MXCR_26"], "out"),
     [(10900, 5817), (11700, 5000), (12700, 5050), (13100, 5800), (12500, 7000), (11400, 7500), (10900, 6900)],
     ("slip", "CRing", ["MXCR_28"], "out"))
road("ReefPierLane", "south", ("tee", "ReefLoop", (12750, 6500)),
     [(12873, 6577)], ("end", (12996, 6654)))  # (square to the shore: the harbour at its end)

# ---------------------------------------------------------------------------------------------------------------
# THE PLACES, each beside one side road (never loose on open ground): its kind, the road, its rough middle (the side
# of the road it stands on is the side this point is on), its size along the road (w) and away from it (d), and how far
# its front edge stands from the deck's edge (gap). x_gen.py squares it to the road there. The style (materials,
# colours, what stands) is the region's: grass / desert (inside Jackpot City's desert) on the mainland, harbour (the
# west land), snow (the east land), beach (Coral Key).
#   kinds: farm, orchard, ranch (the desert's farm), hamlet (arr = row | green | crescent | cross), watertower, mast,
#   quarry, lookout, harbour (a pier into the sea at a road's end), drivein, scrapyard, lighthouse, sawmill, beachhuts,
#   lifeguard, boatyard
# ---------------------------------------------------------------------------------------------------------------
PLACES = []


def place(pid, kind, road_name, at, w, d, gap=36, **kw):
    PLACES.append(dict(id=pid, kind=kind, road=road_name, at=tuple(at), w=w, d=d, gap=gap, **kw))


# the mainland, west
place("MoorFarm", "farm", "MoorRoad", (-6980, -2150), 240, 200)
place("WestmoorGreen", "hamlet", "MoorRoad", (-6250, -3800), 220, 190, arr="green", houses=6)
place("CliffLookout", "lookout", "MoorRoad", (-5300, -5000), 70, 50, gap=60)
place("MoorMast", "mast", "MoorRoad", (-3650, -6750), 50, 50, gap=50)
place("CapeLight", "lighthouse", "MoorRoad", (-560, -9150), 60, 60, gap=30)
place("HeathFarm", "farm", "HeathRoad", (-5650, -1350), 240, 200)
place("HeathRow", "hamlet", "HeathRoad", (-3750, -2350), 300, 100, arr="row", houses=5)
place("DunePump", "watertower", "HeathRoad", (-2150, -4250), 40, 40, gap=40)
place("MidOrchard", "orchard", "MidRoad", (-4600, -3000), 220, 200)
place("MidHamlet", "hamlet", "MidRoad", (-3250, -5150), 240, 170, arr="crescent", houses=5)
place("OldQuarry", "quarry", "QuarryLoop", (-1650, -3150), 260, 200, gap=40)
place("SaltFarm", "farm", "SaltLoop", (-5150, 800), 240, 200)
place("SaltDriveIn", "drivein", "SaltLoop", (-4000, 1350), 200, 210, gap=40)
place("SaltRow", "hamlet", "SaltLoop", (-4500, 2150), 280, 100, arr="row", houses=5)
place("CoveHarbour", "harbour", "CoveDrive", (-7900, 1150), 110, 120, gap=10)
# the mainland, centre
place("OrchardFarm", "orchard", "OrchardRoad", (7100, -3050), 240, 200)
place("OrchardCross", "hamlet", "OrchardRoad", (5000, -4100), 240, 160, arr="crescent", houses=6)
place("DustRanch", "ranch", "OrchardRoad", (3300, -4550), 200, 170)
place("JunkYard", "scrapyard", "OrchardRoad", (2600, -2750), 150, 120, gap=30)
place("FieldFarm", "farm", "MillRoad", (9550, -950), 230, 200)
place("FieldTower", "watertower", "MillRoad", (9100, -1900), 40, 40, gap=40)
place("MillFarm", "farm", "MillRoad", (5550, -2100), 230, 200)
place("MillRow", "hamlet", "MillRoad", (6500, -550), 300, 100, arr="row", houses=6)
place("MillDriveIn", "drivein", "MillRoad", (7600, -1250), 200, 210, gap=40)
# the mainland, north
place("NorthPier", "harbour", "NorthPierLane", (7730, -8030), 110, 120, gap=10)
place("CoastGreen", "hamlet", "NorthCoastRoad", (5600, -7350), 220, 190, arr="green", houses=6)
place("CapeLookout", "lookout", "NorthCoastRoad", (1750, -8800), 70, 50, gap=50)
place("NorthMast", "mast", "NorthCoastRoad", (10000, -7650), 50, 50, gap=50)
place("NorthFarm", "farm", "NorthCoastRoad", (3800, -7600), 240, 200)
place("UplandFarm", "orchard", "UplandRoad", (7500, -5800), 240, 200)
place("UplandRow", "hamlet", "UplandRoad", (4800, -6150), 300, 100, arr="row", houses=5)
place("WindRanch", "ranch", "UplandRoad", (2050, -6180), 200, 170, gap=24)  # (at the road's end: its yard is the drive)
place("EastCapeLight", "lighthouse", "CapeRoad", (14250, -5600), 60, 60, gap=40)
place("CapeFarm", "farm", "CapeRoad", (12900, -6650), 240, 200)
place("BeaconLookout", "lookout", "LighthouseRoad", (11845, -200), 70, 50, gap=24)  # (at the road's end)
place("LighthouseRow", "hamlet", "LighthouseRoad", (12500, -1900), 260, 100, arr="row", houses=4)
# the mainland, south
place("BrookFarm", "farm", "BrookLoop", (5850, 1450), 240, 200)
place("BrookRow", "hamlet", "BrookLoop", (6300, 2150), 260, 100, arr="row", houses=4)
# the west land (harbour)
place("NetHarbour", "harbour", "NetLane", (-10770, -4920), 110, 120, gap=10)
place("SaltPans", "boatyard", "SaltPanLane", (-10900, 2000), 140, 110, gap=10)
place("NorthNets", "hamlet", "HarbourLoop", (-13100, -5350), 300, 100, arr="row", houses=5)
place("NorthCove", "harbour", "NorthCoveLane", (-14376, -6380), 110, 120, gap=10)
place("WestLight", "lighthouse", "WestCoveLane", (-17900, -2060), 60, 60, gap=10)
place("WestBoatyard", "boatyard", "HarbourLoop", (-17300, -3500), 150, 120, gap=40)
place("WestGreen", "hamlet", "HarbourLoop", (-17250, -700), 220, 190, arr="green", houses=6)
place("SouthWestFarm", "farm", "HarbourLoop", (-17000, 900), 220, 180)
place("SouthPier", "harbour", "SouthCoveLane", (-14470, 2870), 110, 120, gap=10)
place("HarbourMast", "mast", "HarbourLoop", (-13700, 1150), 50, 50, gap=50)
# the east land (snow)
place("PassCabins", "hamlet", "PassRoad", (19700, -3150), 260, 100, arr="row", houses=4)
place("RidgeMast", "mast", "PassRoad", (21000, -2350), 50, 50, gap=50)
place("SnowFarm", "farm", "PassRoad", (22650, -1500), 220, 180)
place("FirLodge", "lookout", "PassRoad", (22850, 1500), 70, 50, gap=50)
place("SnowCross", "hamlet", "PassRoad", (21250, 3150), 220, 190, arr="green", houses=5)
place("Sawmill", "sawmill", "PassRoad", (20000, 3950), 160, 120, gap=40)
place("PineCabins", "hamlet", "PassRoad", (17800, 4050), 260, 100, arr="row", houses=4)
place("SnowTower", "watertower", "PassRoad", (16200, 3850), 40, 40, gap=40)
place("FirFarm", "farm", "FirLane", (21000, 1400), 220, 180)
# Coral Key (beach)
place("PalmHuts", "beachhuts", "PalmLoop", (2500, 7250), 240, 60, gap=30)
place("PalmLifeguard", "lifeguard", "PalmLoop", (1300, 6700), 30, 30, gap=60)
place("PalmGrove", "orchard", "PalmLoop", (3200, 6200), 220, 180)
place("SurfShack", "hamlet", "PalmLoop", (1150, 5600), 200, 100, arr="row", houses=3)
place("ReefHuts", "beachhuts", "ReefLoop", (12700, 4750), 240, 60, gap=30)
place("ReefLight", "lighthouse", "ReefLoop", (13400, 5850), 60, 60, gap=40)
place("ReefPier", "harbour", "ReefPierLane", (13060, 6694), 110, 120, gap=10)
place("ReefYard", "boatyard", "ReefLoop", (11500, 7750), 150, 110, gap=30)
