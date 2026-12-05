# s1_floors.py  (contract S1, phase 1, 2026-11-23): THE RULES' NUMBERS and the floors the plan picture shows, as data.
# One source for s1_sim.py (the guard, the sight, the scripted thieves), s1_plan.py (the picture) and the design note
# (reports/S1_design.md states the same numbers). Phase 2 turns FLOORS into Shared/BankHeist.Store.Shops rows and
# store_floors.lua rows (the builder's), and RULES into BankHeist.Guard / BankHeist.Rules.store.
#
# THE FRAME (every store's, unchanged): u across the shop, to the right of someone facing the door from the street;
# d into the shop from the sidewalk's inner edge; heights over the shop's floor. Angles in degrees: 0 = +u, 90 = +d.
# WHOSE: every number in this file is the S1 agent's unless a line says otherwise.

ROOM_D0 = 4.0  # the front wall's inner face (the kit's wall plane is d 2, the wall behind it d 3 .. 4: as today)

RULES = {
    # the user's (2026-11-21 / 11-23): a store pays Reward, all N items pay FullBonus x Reward, fewer the same share each
    "reward": 5000, "full_bonus": 1.5, "escape": 120, "cooldown": 600,
    # the body (Shared/BankHeist.Body, today's) and a player's walk (Roblox's 16; the heist walker's)
    "body_radius": 0.9, "body_tall": 5.3, "player_speed": 16.0,
    # THE ROOM
    "ceiling": 16.5,  # clear height over the floor (the contract: at least 16; today 10)
    "tall": 6.5,  # a block this tall or taller hides a body and stops his sight (shelves are 7.5; counters 3.25 do not)
    "shelf": 7.5,
    # TAKING
    "take_reach": 4.0,  # studs from the item's spot the prompt shows within (the server allows take_server)
    "take_server": 6.5,
    "take_all": 24.0,  # s of holding for ALL of a store's items: one item's hold = take_all / N (N 8: 3 s)
    "take_hold": 3.0,  # (set per floor by the sim: take_all / N)
    "take_gap_share": 0.8,  # the server refuses a take sooner than this share of the hold after the last one
    # THE GUARD
    "guard_tall": 7.06,  # the game's people (Robloxian 2.0 x 1.3)
    "guard_walk": 6.0,  # studs/s on his round (the game's pedestrians walk 7)
    "guard_run": 21.0,  # studs/s in a chase (a player runs 16)
    "guard_carry": 12.0,  # studs/s with a player over his shoulder
    "turn_rate": 150.0,  # degrees/s at a stop
    "fillet": 2.0,  # studs: the corners of his round are rounded this much
    "sight_range": 26.0,  # studs: the torch's cone
    "sight_half_angle": 32.0,  # degrees either side of where the torch points (a 64 degree cone)
    "sweep_amp": 20.0,  # degrees: the torch swings this far either side of his way as he walks...
    "sweep_period": 3.2,  # ...there and back in this many seconds (never at a stop)
    "near_radius": 5.0,  # studs: all round him, with a clear line (nobody tails him at arm's length)
    "notice": 0.6,  # s in his sight (while carrying) before the "!"
    "notice_drain": 1.2,  # s for a full meter to empty once out of sight
    "alert": 0.5,  # s the "!" stands before he runs
    "chase_sight": 45.0,  # studs: in a chase a clear line is enough, whichever way he faces
    "lost": 3.0,  # s without a clear line before he gives up
    "catch_reach": 3.5,  # studs (flat) to grab
    "catch_up": 9.0,  # studs: a body up to this far over his feet is still caught (no shelf top is safe)
    "high_feet": 4.5,  # studs: feet this far over the floor (on a shelf, at the top of a jump) are seen over shelves
    "grab": 0.6,  # s to lift the player onto his shoulder
    "put_down": 0.5,  # s to set them down outside the door
    "put_down_d": -2.0,  # where: on the sidewalk, this d in front of the door (the shop's box starts at d 2)
    "server_near": 120.0,  # studs from a store's frame: the server steps its guard only with a player this near
    "draw_behind": 0.12,  # s: clients draw a chasing guard this far behind the server (the fast-NPC note)
    "front_top": 18.5,  # the shop front's top over the floor (the kit's 15 + the sign band)
    "light_range": 12.0,  # studs: the one real SpotLight in his hand, at most (the lit fan is drawn, not a light)
    "fan_beams": 14,  # the lit fan: this many flat beams, each cut where his sight is cut
    # the scripted thieves (s1_sim.thief): name -> (s, studs) kept clear of the light. "perfect" = the quickest there
    # is (a tick and a stud to spare); "careful" = someone who wants a second and a half and two studs to spare
    "thieves": {"perfect": (0.14, 1), "careful": (1.5, 2)},
    "thief_max_s": 150.0, "phases": 8,
}


def blk(name, u0, u1, d0, d1, h=7.5, kind="shelf", **kw):
    b = {"name": name, "u0": u0, "u1": u1, "d0": d0, "d1": d1, "h": h, "kind": kind}
    b.update(kw)
    return b


def item(name, u, d, n):
    return {"name": name, "u": u, "d": d, "n": n}


def wp(u, d, look=None):
    w = {"u": u, "d": d}
    if look is not None:
        w["look"] = look
    return w


# ===================================================================================================================
# PHASE 2 (2026-11-23, the contract's CHANGE: "USE EXISTING ASSETS"): the shops are FURNISHED WITH CLONES of the vetted
# props in ServerStorage.ToolboxProps.StoreIntake (and three already in the place). A floor is laid out in whole props;
# its blocks (what stops a body and, when tall, his sight) are the props' own boxes at their scale.
# ===================================================================================================================
# PROPS: name -> where it is under ServerStorage, its box as stored (x, y, z: from the contract's table), the scale it
# is cloned at, its part count. yaw / lift are the builder's two corrections (degrees about up; studs): the planning
# session sets them after the first still (which way each model faces is not measured). CONVENTION here: a prop's
# width runs along its local X, its FRONT is its local -Z (what was seen of `Shelf`: its goods face -Z).
PROPS = {
    "Shelf": {"path": ("ToolboxProps", "StoreIntake", "Shelf"), "size": (4.6, 5.8, 2.6), "scale": 1.3, "parts": 1, "yaw": 0, "lift": 0},
    "Desk02": {"path": ("ToolboxProps", "StoreIntake", "Desk02"), "size": (12.5, 6.2, 6.4), "scale": 0.6, "parts": 1, "yaw": 0, "lift": 0},
    "DisplayCase": {"path": ("ToolboxProps", "StoreIntake", "DisplayCase"), "size": (12.8, 4.2, 4.4), "scale": 1.0, "parts": 10, "yaw": 0, "lift": 0},
    "ChipsShelf": {"path": ("ToolboxProps", "StoreIntake", "ChipsShelf"), "size": (273.4, 132.5, 59.0), "scale": 0.03, "parts": 1, "yaw": 0, "lift": 0},
    "RegisterMesh": {"path": ("ToolboxProps", "StoreIntake", "RegisterMesh"), "size": (1.7, 1.4, 1.7), "scale": 1.6, "parts": 1, "yaw": 90, "lift": 0},
    "SlotMachineA": {"path": ("ToolboxProps", "StoreIntake", "SlotMachineA"), "size": (2.5, 6.5, 2.8), "scale": 1.16, "parts": 21, "yaw": 0, "lift": 0},
    "SkiRackA": {"path": ("ToolboxProps", "StoreIntake", "SkiRackA"), "size": (15.3, 7.4, 12.3), "scale": 1.0, "parts": 22, "yaw": 0, "lift": 0},
    "CurvedTV": {"path": ("ToolboxProps", "StoreIntake", "CurvedTV"), "size": (18.7, 9.7, 8.2), "scale": 0.75, "parts": 6, "yaw": 0, "lift": 0},
    "CafeCounter": {"path": ("ToolboxProps", "CafeCounter"), "size": (16.2, 2.9, 5.3), "scale": 1.1, "parts": 4, "yaw": 0, "lift": 0},
    "FishCrates": {"path": ("ToolboxProps", "FishCrates"), "size": (5.3, 4.3, 3.9), "scale": 1.6, "parts": 1, "yaw": 0, "lift": 0},
    "Fridge": {"path": ("MXKitIntake", "MXExport_House", "Fridge"), "size": (2.3, 6.0, 3.3), "scale": 1.25, "parts": 5, "yaw": 0, "lift": 0},
    # the client's templates (the builder's mode "assets" copies them to ReplicatedStorage.RoadsterAssets.StoreProps)
    "Flashlight2": {"path": ("ToolboxProps", "StoreIntake", "Flashlight2"), "size": (0.5, 0.5, 2.2), "scale": 1.0, "parts": 1, "yaw": 0, "lift": 0, "client": True},
    "SupermarketShelfA": {"path": ("ToolboxProps", "StoreIntake", "SupermarketShelfA"), "size": (2.7, 1.3, 0.6), "scale": 1.0, "parts": 1, "yaw": 0, "lift": 0, "client": True},
}
CLIENT_PROPS = ["Flashlight2", "SupermarketShelfA", "RegisterMesh"]


def psize(name):
    p = PROPS[name]
    s = p["scale"]
    return (round(p["size"][0] * s, 3), round(p["size"][1] * s, 3), round(p["size"][2] * s, 3))  # width, height, depth


FACES = {"N": (0, 1), "S": (0, -1), "E": (1, 0), "W": (-1, 0)}


class Shop:
    def __init__(self, key, sid, name, city, trade, U, D, kit, style, gold):
        self.f = {"key": key, "id": sid, "name": name, "city": city, "trade": trade, "U": U, "D": D, "kit": kit, "style": style, "gold": gold,
                  "door": (-6.25, -2.25) if kit == "M" else (1.25, 5.25),
                  "blocks": [], "props": [], "items": [], "route": [], "rows": {}}

    # n props side by side from the corner (u0, d0), running along "u" or "d", their fronts looking `face`
    def row(self, name, prop, u0, d0, n, along, face, kind="shelf", block=True):
        w, h, dep = psize(prop)
        f = self.f
        cs = []
        if along == "u":
            assert face in ("N", "S"), name
            u1, d1 = u0 + n * w, d0 + dep
            cs = [(u0 + (i + 0.5) * w, d0 + dep / 2) for i in range(n)]
        else:
            assert face in ("E", "W"), name
            u1, d1 = u0 + dep, d0 + n * w
            cs = [(u0 + dep / 2, d0 + (i + 0.5) * w) for i in range(n)]
        for (cu, cd) in cs:
            f["props"].append({"prop": prop, "u": round(cu, 3), "d": round(cd, 3), "face": face, "y": 0.0, "of": name})
        rec = {"name": name, "u0": u0, "u1": u1, "d0": d0, "d1": d1, "face": face, "along": along, "centres": cs, "h": h, "prop": prop}
        f["rows"][name] = rec
        if block:
            f["blocks"].append(blk(name, round(u0, 3), round(u1, 3), round(d0, 3), round(d1, 3), h=h, kind=kind, prop=prop))
        return rec

    # two rows back to back: ONE block
    def gondola(self, name, u0, d0, n, along, prop="Shelf"):
        w, h, dep = psize(prop)
        if along == "d":
            a = self.row(name + "_w", prop, u0, d0, n, "d", "W", block=False)
            b = self.row(name + "_e", prop, u0 + dep, d0, n, "d", "E", block=False)
            self.f["blocks"].append(blk(name, round(u0, 3), round(u0 + 2 * dep, 3), round(d0, 3), round(d0 + n * w, 3), h=h, kind="shelf", prop=prop))
        else:
            a = self.row(name + "_s", prop, u0, d0, n, "u", "S", block=False)
            b = self.row(name + "_n", prop, u0, d0 + dep, n, "u", "N", block=False)
            self.f["blocks"].append(blk(name, round(u0, 3), round(u0 + n * w, 3), round(d0, 3), round(d0 + 2 * dep, 3), h=h, kind="shelf", prop=prop))
        return a, b

    # one prop by its footprint's corner; turned = its width runs along d
    def one(self, name, prop, u0, d0, face, kind, turned=False, y=0.0, block=True):
        w, h, dep = psize(prop)
        if turned:
            assert face in ("E", "W"), name
            u1, d1 = u0 + dep, d0 + w
        else:
            assert face in ("N", "S"), name
            u1, d1 = u0 + w, d0 + dep
        self.f["props"].append({"prop": prop, "u": round((u0 + u1) / 2, 3), "d": round((d0 + d1) / 2, 3), "face": face, "y": y, "of": name})
        rec = {"name": name, "u0": u0, "u1": u1, "d0": d0, "d1": d1, "face": face, "h": h + y, "prop": prop,
               "centres": [((u0 + u1) / 2, (d0 + d1) / 2)], "along": "d" if turned else "u"}
        self.f["rows"][name] = rec
        if block:
            self.f["blocks"].append(blk(name, round(u0, 3), round(u1, 3), round(d0, 3), round(d1, 3), h=h + y, kind=kind, prop=prop))
        return rec

    # a piece of the shell that stands on the floor (a pillar, a partition, the cage): the builder lays it as a part
    def shell(self, name, u0, u1, d0, d1, h, kind):
        self.f["blocks"].append(blk(name, u0, u1, d0, d1, h=h, kind=kind, shell=True))

    # an item on the front of module k of a row (its normal = the way the row faces), or on a low prop's top
    def on(self, label, rec, k=0, top=False, du=0.0, dd=0.0):
        cu, cd = rec["centres"][k]
        if top:
            self.f["items"].append({"name": label, "u": round(cu + du, 3), "d": round(cd + dd, 3), "n": (0, 0), "y": round(rec["h"] + 0.5, 2), "of": rec["name"]})
            return
        nu, nd = FACES[rec["face"]]
        if rec["face"] == "S":
            u, d = cu, rec["d0"]
        elif rec["face"] == "N":
            u, d = cu, rec["d1"]
        elif rec["face"] == "E":
            u, d = rec["u1"], cd
        else:
            u, d = rec["u0"], cd
        self.f["items"].append({"name": label, "u": round(u, 3), "d": round(d, 3), "n": (nu, nd), "y": 4.3, "of": rec["name"]})

    def route(self, *pts):
        self.f["route"] = list(pts)

    def done(self, outer_u, lot, today_d1, till, lamps):
        f = self.f
        f["outer"] = {"u": outer_u, "d1": f["D"] + 1.0}
        f["lot"] = lot
        f["today"] = {"u": 15.6, "d0": 0.15, "d1": today_d1}
        f["till"] = till
        f["lamps"] = lamps
        # the front's pieces, left to right: W = a 15 window piece (see-through), D = the 15 door piece, P = a 7.5 piece
        if outer_u == 22.5:
            f["front"] = ["W", "D", "W"] if f["kit"] == "M" else ["W", "P", "D", "P"]
        else:
            assert outer_u == 30.0 and f["kit"] == "M"
            f["front"] = ["P", "W", "D", "W", "P"]
        # the piers the plan picture draws (everything of the front that is not glass or the door)
        piers, at = [], -outer_u
        for pc in f["front"]:
            wd = 7.5 if pc == "P" else 15.0
            if pc == "W":
                piers.append((at, at + 2.06))
                piers.append((at + 12.94, at + wd))
            elif pc == "P":
                piers.append((at, at + wd))
            else:
                piers.append((at, f["door"][0]))
                piers.append((f["door"][1], at + wd))
            at += wd
        f["piers"] = [(max(a, -f["U"]), min(b, f["U"])) for (a, b) in piers if min(b, f["U"]) - max(a, -f["U"]) > 0.05]
        assert abs(at - outer_u) < 1e-6
        f["N"] = len(f["items"])
        FLOORS[f["key"]] = f
        return f


FLOORS = {}
LOOK = lambda deg, hold: [(deg, hold)]  # noqa: E731

# ---- 1. MINI MART (downtown1): THE AISLES. Two gondolas front to back, three aisles; shelves along both side walls and
# the whole back wall; the counter by the door.
s = Shop("minimart", "downtown1", "MINI MART", "Downtown", "groceries", 20.5, 38.0, "M", "minimart", "cashbag")
back = s.row("BackShelves", "Shelf", -17.94, 34.62, 6, "u", "S")
left = s.row("WallShelfL", "Shelf", -20.5, 14.0, 2, "d", "E")
right = s.row("WallShelfR", "Shelf", 17.12, 14.0, 2, "d", "W")
g1w, g1e = s.gondola("Gondola1", -10.26, 13.5, 2, "d")
g2w, g2e = s.gondola("Gondola2", 3.5, 13.5, 2, "d")
desk = s.one("Counter", "Desk02", 10.45, 5.7, "N", "counter")
rack = s.one("Rack", "ChipsShelf", -18.5, 6.0, "N", "low")
s.on("goods", back, 1)
s.on("goods", back, 4)
s.on("goods", left, 1)
s.on("goods", right, 0)
s.on("cash bag", g1w, 0)
s.on("goods", g1e, 1)
s.on("goods", g2w, 1)
s.on("cash bag", g2e, 0)
s.route(wp(-13.69, 11.5, look=LOOK(0, 0.8)), wp(-13.69, 30.0), wp(0.0, 30.0), wp(0.0, 11.5, look=LOOK(-90, 1.0)), wp(13.69, 11.5),
        wp(13.69, 30.0, look=LOOK(180, 0.8)), wp(-13.69, 30.0))
s.done(22.5, {"u0": -32.6, "u1": 29.4, "d0": 0.0, "d1": 43.0}, 27.0, (14.2, 7.6), [(0.0, 10.5), (-10.25, 27.0), (10.25, 27.0)])

# ---- 2. PAWN SHOP (jackpot1): THE BACK ROOM. A showroom and a store room joined by one archway; glass cases along
# the showroom's side walls, a tall shelf island in each room.
s = Shop("pawn", "jackpot1", "PAWN SHOP", "Jackpot City", "second-hand valuables", 20.5, 42.0, "R", "pawn", "goldbar")
s.shell("PartitionL", -20.5, -4.0, 24.0, 25.0, 16.5, "wall")
s.shell("PartitionR", 4.0, 20.5, 24.0, 25.0, 16.5, "wall")
caseL = s.one("CaseL", "DisplayCase", -20.5, 11.0, "E", "case", turned=True)
caseR = s.one("CaseR", "DisplayCase", 16.1, 11.0, "W", "case", turned=True)
isl_s, isl_n = s.gondola("Island", -2.99, 11.6, 1, "u")
desk = s.one("Counter", "Desk02", -18.5, 5.7, "N", "counter")
backs = s.row("BackShelves", "Shelf", -14.95, 38.62, 5, "u", "S")
store = s.row("StoreShelf", "Shelf", -5.98, 30.0, 2, "u", "S")
s.on("ring box", caseL, top=True, dd=-3.0)
s.on("ring box", caseR, top=True, dd=3.0)
s.on("gold bars", isl_n, 0)
s.on("gold bars", isl_s, 0)
s.on("chips", backs, 0)
s.on("pearl", backs, 4)
s.on("till", store, 0)
s.route(wp(-8.3, 8.6), wp(-8.3, 21.2, look=LOOK(180, 0.8)), wp(0.0, 21.2), wp(0.0, 27.5), wp(-12.0, 27.5), wp(-12.0, 36.0), wp(12.0, 36.0, look=LOOK(-90, 0.6)),
        wp(12.0, 27.5), wp(0.0, 27.5), wp(0.0, 21.2), wp(8.3, 21.2, look=LOOK(0, 0.8)), wp(8.3, 8.6))
s.done(22.5, {"u0": -39.5, "u1": 39.5, "d0": 6.0, "d1": 60.0}, 31.5, (-14.75, 7.6), [(-10.25, 12.0), (10.25, 12.0), (-10.25, 33.5), (10.25, 33.5)])

# ---- 3. CHIP EXCHANGE (jackpot2): THE WHEEL. One room round the cashier's cage in its middle; single shelf banks
# stand out from both side walls and make bays; prize shelves along the back; one slot machine.
s = Shop("chips", "jackpot2", "CHIP EXCHANGE", "Jackpot City", "chips, prizes", 28.0, 45.0, "M", "chips", "lucky7")
s.shell("Cage", -7.0, 7.0, 19.0, 30.0, 9.0, "cage")
ledge = s.one("Ledge", "Desk02", -3.75, 15.16, "S", "counter")
banks = []
for nm, u0, d0 in (("BankL1", -28.0, 13.0), ("BankL2", -28.0, 23.0), ("BankL3", -28.0, 33.0), ("BankR1", 22.02, 10.0), ("BankR2", 22.02, 20.0), ("BankR3", 22.02, 30.0)):
    banks.append(s.row(nm, "Shelf", u0, d0, 1, "u", "N"))
prizes = s.row("Prizes", "Shelf", -17.94, 41.62, 6, "u", "S")
slot = s.one("Slot", "SlotMachineA", -21.6, 41.75, "S", "slots")
rackL = s.one("RackL", "ChipsShelf", -21.0, 7.0, "N", "low")
rackR = s.one("RackR", "ChipsShelf", 12.8, 7.0, "N", "low")
for b in (banks[0], banks[1], banks[2], banks[4], banks[5]):
    s.on("chips", b, 0)
s.on("gold 7", prizes, 1)
s.on("gold 7", prizes, 4)
s.on("till", ledge, top=True)
s.on("cash bag", rackL, top=True)
s.on("cash bag", rackR, top=True)
s.route(wp(-14.5, 12.0), wp(-14.5, 19.7, look=LOOK(180, 0.8)), wp(-14.5, 35.8), wp(14.5, 35.8), wp(14.5, 26.7, look=LOOK(0, 0.8)), wp(14.5, 12.0))
s.done(30.0, {"u0": -44.5, "u1": 44.5, "d0": 6.0, "d1": 95.0}, 31.5, (0.0, 17.1), [(-14.0, 13.0), (14.0, 13.0), (-14.0, 35.0), (14.0, 35.0)])

# ---- 4. SURF SHOP (coral1): THE ISLANDS. Five tall shelf islands set like the five of a die: every sight line between
# them is slanted; a long low counter along the back.
s = Shop("surf", "coral1", "SURF SHOP", "Coral Key", "surf gear", 20.5, 38.0, "M", "surf", "surfboard")
isl = []
for nm, u0, d0 in (("Island1", -14.0, 10.5), ("Island2", 8.02, 10.5), ("Island3", -2.99, 15.5), ("Island4", -14.0, 21.5), ("Island5", 8.02, 21.5)):
    isl.append(s.gondola(nm, u0, d0, 1, "u"))
bar = s.one("Counter", "CafeCounter", -8.91, 32.17, "S", "counter")
wl = s.row("WallShelfL", "Shelf", -20.5, 27.5, 1, "d", "E")
wr = s.row("WallShelfR", "Shelf", 17.12, 27.5, 1, "d", "W")
s.on("board", isl[0][0], 0)
s.on("board", isl[1][1], 0)
s.on("board", isl[2][0], 0)
s.on("pearl", isl[3][1], 0)
s.on("board", isl[4][0], 0)
s.on("pearl", bar, top=True, dd=-1.9)
s.route(wp(0.0, 8.0, look=LOOK(90, 1.0)), wp(-17.25, 8.0), wp(-17.25, 19.38), wp(-5.5, 19.38), wp(-5.5, 30.2, look=LOOK(170, 0.6)), wp(5.5, 30.2), wp(5.5, 19.38),
        wp(17.25, 19.38, look=LOOK(90, 0.6)), wp(17.25, 8.0))
s.done(22.5, {"u0": -42.5, "u1": 42.5, "d0": 6.0, "d1": 68.0}, 31.5, (0.0, 34.0), [(-10.25, 12.0), (10.25, 12.0), (-10.25, 29.0), (10.25, 29.0)])

# ---- 5. FISH MARKET (neon1): THE STALLS. Two long low ice counters with a service lane behind each, a crate tower
# in the middle of the hall and one in each back corner, coolers at the back wall.
s = Shop("fish", "neon1", "FISH MARKET", "Neon Harbor", "fish", 20.5, 42.0, "M", "fish", "fish")
iceL = s.one("IceL", "CafeCounter", -13.5, 13.0, "E", "counter", turned=True)
iceR = s.one("IceR", "CafeCounter", 7.67, 13.0, "W", "counter", turned=True)
tower = s.one("Tower", "FishCrates", -3.12, 17.76, "W", "crates", turned=True)
towerL = s.one("TowerL", "FishCrates", -20.5, 35.76, "S", "crates")
towerR = s.one("TowerR", "FishCrates", 12.02, 35.76, "S", "crates")
cool = s.row("Coolers", "Fridge", -5.75, 37.875, 4, "u", "S", kind="fridge")
desk = s.one("Counter", "Desk02", 10.5, 5.2, "N", "counter")
s.on("fish", iceL, top=True, du=1.6, dd=-5.0)
s.on("pearl", iceL, top=True, du=1.6, dd=4.5)
s.on("fish", iceR, top=True, du=-1.6, dd=-5.0)
s.on("pearl", iceR, top=True, du=-1.6, dd=4.5)
s.on("fish", tower, 0)
s.on("fish", cool, 1)
s.on("fish", cool, 2)
s.on("fish", towerR, 0)
s.route(wp(-17.0, 11.0), wp(-17.0, 33.3), wp(-5.4, 33.3, look=LOOK(90, 0.6)), wp(-5.4, 11.0), wp(5.4, 11.0), wp(5.4, 33.3), wp(17.0, 33.3, look=LOOK(180, 0.8)),
        wp(17.0, 11.0))
s.done(22.5, {"u0": -41.0, "u1": 41.0, "d0": 6.0, "d1": 62.0}, 37.5, (14.2, 7.1), [(-10.25, 13.0), (10.25, 13.0), (-10.25, 33.0), (10.25, 33.0)])

# ---- 6. ELECTRONICS (neon2): THE COMB. Three tall shelf walls stand out from the left wall as the teeth of a comb:
# dead-end bays off one wide aisle; a screen wall on the right, phones under glass at the front.
s = Shop("electronics", "neon2", "ELECTRONICS", "Neon Harbor", "electronics", 20.5, 42.0, "R", "electronics", "phone")
teeth = [s.row(nm, "Shelf", -20.5, d0, 2, "u", "N") for nm, d0 in (("Tooth1", 13.5), ("Tooth2", 21.5), ("Tooth3", 29.5))]
tv = s.one("ScreenWall", "CurvedTV", 14.35, 16.0, "W", "screens", turned=True)
backs = s.row("BackShelves", "Shelf", -11.96, 38.62, 4, "u", "S")
case = s.one("PhoneCase", "DisplayCase", -18.0, 5.0, "N", "case")
desk = s.one("Counter", "Desk02", 9.0, 5.5, "N", "counter")
s.on("phone", teeth[0], 0)
s.on("phone", teeth[0], 1)
s.on("phone", teeth[1], 0)
s.on("phone", teeth[2], 0)
s.on("phone", teeth[2], 1)
s.on("phone", backs, 0)
s.on("phone", backs, 3)
s.on("phone", tv, 0)
s.on("phone", case, top=True, dd=1.2)
s.route(wp(-3.0, 11.5), wp(-3.0, 19.2, look=LOOK(180, 1.5)), wp(-3.0, 27.2, look=LOOK(180, 1.5)), wp(-3.0, 35.7, look=LOOK(180, 1.5)), wp(9.0, 35.7), wp(9.0, 11.5),
        wp(-14.0, 11.5, look=LOOK(-90, 0.8)))
s.done(22.5, {"u0": -44.5, "u1": 44.5, "d0": 6.0, "d1": 95.0}, 33.5, (12.75, 7.4), [(-10.25, 12.0), (10.25, 12.0), (-10.25, 33.5), (10.25, 33.5)])

# ---- 7. SKI RENTAL (summit1): THE RACK. One big ski rack in the middle of the room, shelves along three walls: the
# guard walks round the rack.
s = Shop("ski", "summit1", "SKI RENTAL", "Summit City", "ski gear", 20.5, 38.0, "R", "ski", "skis")
skirack = s.one("SkiRack", "SkiRackA", -7.65, 16.0, "S", "rack")
left = s.row("WallShelfL", "Shelf", -20.5, 14.0, 2, "d", "E")
right = s.row("WallShelfR", "Shelf", 17.12, 14.0, 2, "d", "W")
back = s.row("BackShelves", "Shelf", -11.96, 34.62, 4, "u", "S")
desk = s.one("Counter", "Desk02", -18.5, 5.5, "N", "counter")
s.f["items"].append({"name": "skis", "u": -7.65, "d": 22.15, "n": (-1, 0), "y": 4.3, "of": "SkiRack"})
s.f["items"].append({"name": "skis", "u": 7.65, "d": 22.15, "n": (1, 0), "y": 4.3, "of": "SkiRack"})
s.on("skis", left, 1)
s.on("snowflake", right, 0)
s.on("skis", back, 0)
s.on("snowflake", back, 3)
s.route(wp(-12.4, 12.8, look=LOOK(0, 0.8)), wp(-12.4, 31.46), wp(12.4, 31.46, look=LOOK(180, 0.8)), wp(12.4, 12.8))
s.done(22.5, {"u0": -31.5, "u1": 31.5, "d0": 6.0, "d1": 69.0}, 27.5, (-14.75, 7.4), [(-10.25, 12.0), (10.25, 12.0), (-10.25, 29.0), (10.25, 29.0)])

# ---- 8. JEWELER (summit2): THE SHOWROOM. Low glass cases in a U (nobody hides behind them), the staff lanes behind
# them, one tall showcase in the middle as the only cover.
s = Shop("jeweler", "summit2", "JEWELER", "Summit City", "jewellery", 20.5, 36.0, "M", "jeweler", "ringbox")
caseL = s.one("CaseL", "DisplayCase", -15.0, 12.0, "E", "case", turned=True)
caseR = s.one("CaseR", "DisplayCase", 10.6, 12.0, "W", "case", turned=True)
caseB = s.one("CaseB", "DisplayCase", -6.4, 27.6, "S", "case")
show_s, show_n = s.gondola("Showcase", -2.99, 14.5, 1, "u")
desk = s.one("Counter", "Desk02", 13.0, 4.5, "N", "counter")
s.on("ring box", caseL, top=True, dd=-3.0)
s.on("pearl", caseL, top=True, dd=3.0)
s.on("diamond", caseB, top=True, du=-3.4)
s.on("ring box", caseB, top=True, du=3.4)
s.on("pearl", caseR, top=True, dd=3.0)
s.on("diamond", caseR, top=True, dd=-3.0)
s.route(wp(-6.8, 9.5), wp(-6.8, 24.43), wp(6.8, 24.43, look=LOOK(90, 0.8)), wp(6.8, 10.17), wp(17.75, 10.17), wp(17.75, 34.0), wp(-17.75, 34.0),
        wp(-17.75, 9.5, look=LOOK(0, 0.8)))
s.done(22.5, {"u0": -33.0, "u1": 33.0, "d0": 6.0, "d1": 72.0}, 33.5, (16.75, 6.4), [(-10.25, 12.0), (10.25, 12.0), (-10.25, 28.0), (10.25, 28.0)])

# ---- 9. AVIATOR SUPPLY (cloud1): THE SLALOM. Three long shelf walls across the room, each with its way round at
# another end: the guard walks them like a slalom, the two back ones round both ends.
s = Shop("aviator", "cloud1", "AVIATOR SUPPLY", "Cloud Nine", "pilot gear", 20.5, 38.0, "R", "aviator", "compass")
w1 = s.row("Wall1", "Shelf", -20.5, 13.0, 5, "u", "S")
w2 = s.row("Wall2", "Shelf", -14.95, 21.0, 5, "u", "S")
w3 = s.row("Wall3", "Shelf", -14.95, 29.0, 5, "u", "S")
desk = s.one("Counter", "Desk02", -18.5, 5.5, "N", "counter")
s.on("compass", w1, 1)
s.on("compass", w1, 3)
s.on("compass", w2, 0)
s.on("compass", w2, 2)
s.on("compass", w2, 4)
s.on("compass", w3, 1)
s.on("compass", w3, 3)
s.on("compass", desk, top=True)
s.route(wp(14.95, 9.5), wp(-6.0, 9.5, look=LOOK(180, 0.8)), wp(14.95, 9.5), wp(14.95, 18.69), wp(-17.72, 18.69), wp(-17.72, 26.69), wp(17.72, 26.69), wp(17.72, 35.19),
        wp(-17.72, 35.19, look=LOOK(0, 0.8)), wp(-17.72, 26.69), wp(-17.72, 18.69), wp(14.95, 18.69))
s.done(22.5, {"u0": -25.0, "u1": 25.0, "d0": 0.0, "d1": 43.0}, 33.5, (-14.75, 7.4), [(-10.25, 12.0), (10.25, 12.0), (-10.25, 29.0), (10.25, 29.0)])
