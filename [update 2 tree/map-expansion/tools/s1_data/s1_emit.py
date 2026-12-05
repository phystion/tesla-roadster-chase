# s1_emit.py  (contract S1, phase 2, 2026-11-23): ONE SOURCE, THREE READERS. Writes, from s1_floors.FLOORS / PROPS / RULES:
#   fixes/stage_stores3/src/Shared/StoreShops.lua   the game's data (the nine floors: room, door, blocks, items, round)
#   fixes/stage_stores3/build/store_floors.lua      the builder's data (the same floors + props, lamps, lots, the shell)
#   (STORES 3 2026-11-24, contract S2: was stage_stores2, which stays as pushed; the floors are unchanged, so the
#   builder's file is byte for byte stage_stores2's. New in StoreShops: Take.FirstShare, Take.Word, StoreShops.holdFor)
#   tools/s1_data/s1_fingerprint.json               what the Lune check holds Shared/StoreGuard to (the sim's own numbers)
# so the floor the sim proved is the floor the server judges on and the builder builds. Never edit the two .lua files
# by hand: change s1_shops_src.py / s1_floors.py, run s1_fit.py and s1_sim.py, then this.
#   python -I -B s1_emit.py
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s1_floors as F  # noqa: E402
import s1_sim as S  # noqa: E402

R = F.RULES
MX = os.path.normpath(os.path.join(HERE, "..", ".."))
# STORES 3 2026-11-24 (contract S2): emitted into the stores-3 stage (the stores-2 stage stays as it was pushed)
STAGE = "stage_stores3"
OUT_SHOPS = os.path.join(MX, "fixes", STAGE, "src", "Shared", "StoreShops.lua")
OUT_FLOORS = os.path.join(MX, "fixes", STAGE, "build", "store_floors.lua")
# STORES 3 2026-11-24 (contract S2): the user, after playing a shop: "make it so the e, or thing we use says \"Steal\" on
# it too" and "the e timer should be a little faster initially and then instant for all the others". FIRST_SHARE 0.75 is
# the planning session's number for "a little faster" (data: the user may change it).
TAKE_WORD = "Steal"
FIRST_SHARE = 0.75
# STORES 5 2026-11-25 (the user, after playing: "make it so the e bar you fill quickly you have to fill it to pick up
# gracery item its not that instant"): a LATER take is a short bar fill, not a press. 0.4 s and the server share 0.5
# are the planning session's numbers (data: the user may change them).
LATER_HOLD = 0.4
LATER_GAP_SHARE = 0.5
OUT_FP = os.path.join(HERE, "s1_fingerprint.json")

# what is DRAWN for an item's label: a drawing of Controllers/BankHeistController's ITEMS (they exist), or a clone of a
# prop (ReplicatedStorage.RoadsterAssets.StoreProps.<prop>, put there by the builder's mode "assets") on a gold tray
KIND = {
    "goods": "goods", "cash bag": "cashbag", "ring box": "ringbox", "gold bars": "goldbar", "chips": "chips", "pearl": "pearl",
    "till": "till", "gold 7": "lucky7", "board": "surfboard", "fish": "fish", "phone": "phone", "skis": "skis",
    "snowflake": "snowflake", "diamond": "diamond", "compass": "compass",
}
ITEM_HALF = 0.9  # an item's foot is this far under its spot (Controllers/StoreShelfController draws at StoreShops.Take.Size)

# the builder's rows: where each store stands (the frames, lots and ground bands are today's: build_stores.lua S.stores
# and store_floors.lua F.stores of 2026-11-22; nothing moves)
SITES = {
    "downtown1": {"city": "Downtown", "at": (-132, 1.1, 292), "front": (-1, 0, 0)},
    "jackpot1": {"city": "Jackpot City", "at": (729.5, 1.1, -6090), "front": (0, 0, -1), "lot": ("FillJ", "J_100")},
    "jackpot2": {"city": "Jackpot City", "at": (952.5, 1.1, -6790), "front": (0, 0, 1), "lot": ("FillJ", "J_069")},
    "coral1": {"city": "Coral Key", "at": (7528.5, 1.1, 5615), "front": (0, 0, -1), "lot": ("FillC", "C_273")},
    "neon1": {"city": "Neon Harbor", "at": (-13013, 1.1, -2422), "front": (0, 0, 1), "lot": ("FillNH", "NH_208")},
    "neon2": {"city": "Neon Harbor", "at": (-12801, 1.1, -1127.5), "front": (-1, 0, 0), "lot": ("FillNH", "NH_256")},
    "summit1": {"city": "Summit City", "at": (15350, 1.1, 522.5), "front": (-1, 0, 0), "lot": ("FillEW", "EW_044"), "ground": (-0.4, -0.05), "foot": -0.5},
    "summit2": {"city": "Summit City", "at": (18430, 1.1, 509), "front": (-1, 0, 0), "lot": ("FillEE", "EE_045"), "ground": (-0.4, -0.05), "foot": -0.5},
    "cloud1": {"city": "Cloud Nine", "at": (1960, 421.1, 4690), "front": (1, 0, 0), "lot": ("FillSK", "*"), "ground": (-0.25, -0.15), "groundIn": ("MXLand", "SkyRock")},
}
# pieces of the shell that stand over the floor and are not blocks (nothing a body or his sight meets)
OVER = {
    "pawn": [{"name": "ArchHead", "u0": -4.0, "u1": 4.0, "d0": 24.0, "d1": 25.0, "y0": 9.0, "y1": R["ceiling"]}],
}
LAMP_RANGE, LAMP_BRIGHT = 24, (1.2, 1.0, 1.0, 1.0)


def num(x):
    if isinstance(x, bool):
        return "true" if x else "false"
    if isinstance(x, int):
        return str(x)
    r = round(float(x), 3)
    if r == int(r):
        return str(int(r))
    return ("%.3f" % r).rstrip("0").rstrip(".")


def lamp_angle(fl, lu, ld):
    lamp_h = R["ceiling"] - 0.2 + 1.1
    near = min(fl["outer"]["u"] - abs(lu), ld - 2.0, fl["outer"]["d1"] - ld)
    return int(math.floor(2 * math.degrees(math.atan(0.9 * near / lamp_h))))


def item_rows(fl):
    by = {b["name"]: b for b in fl["blocks"]}
    rows = []
    for it in fl["items"]:
        nu, nd = it["n"]
        if nu == 0 and nd == 0:
            blk = by.get(it["of"]) or by.get(it["of"].rsplit("_", 1)[0])
            y = blk["h"] + ITEM_HALF + 0.05
        else:
            y = it["y"]
        rows.append({"kind": KIND[it["name"]], "label": it["name"], "u": it["u"], "y": round(y, 2), "d": it["d"], "nu": nu, "nd": nd, "of": it["of"]})
    return rows


def lua_route(fl, ind):
    out = []
    for w in fl["route"]:
        look = ""
        if w.get("look") is not None:
            look = ", look = { " + ", ".join("{ %s, %s }" % (num(a), num(h)) for (a, h) in w["look"]) + " }"
        out.append("%s{ u = %s, d = %s%s }," % (ind, num(w["u"]), num(w["d"]), look))
    return "\n".join(out)


def emit_shops():
    L = []
    A = L.append
    A("--!strict")
    A("--[[")
    A("\tStoreShops: THE NINE SHOPS' FLOORS, as data (STORES 2, 2026-11-23, contract S1). GENERATED by")
    A("\t[update 2 tree/map-expansion/tools/s1_data/s1_emit.py from s1_floors.FLOORS: NEVER EDIT BY HAND (change the floor there,")
    A("\trun s1_fit.py and s1_sim.py, then s1_emit.py: the builder's store_floors.lua is written by the same run, so the room")
    A("\tthe server judges on is the room that is built and the room the scripted thieves were timed in).")
    A("")
    A("\tUser (2026-11-23, after playing the Downtown store): \"as for the store itself, make them like actual stores, no need")
    A("\tfor lazers, and then the ceilings are too low anyways for them making it so hard. Make it so that players caln pick")
    A("\tthings off shelves up to x amount of items, theres a security guard walking around with a light in hand\"; and, shown")
    A("\tthe plan: \"remember to make it use roblox assets in studio or toolbox when you can\" (the furniture is cloned props:")
    A("\ta floor is laid out in whole props and its blocks are the props' own boxes).")
    A("")
    A("\tA shop, in its own frame (Shared/BankHeist's frame of the store: u across the shop, to the right of someone facing")
    A("\tthe door from the street; d into it from the sidewalk's inner edge; heights over its floor; angles 0 = +u, 90 = +d):")
    A("\t  key, id      its name here and the id of its Shared/BankHeist.Places row (`shop = key` there)")
    A("\t  U, d0, D     the room: u -U .. U, d d0 .. D (the walls' inner faces); Room.Ceiling over the floor")
    A("\t  door         the doorway in the front wall: u0 .. u1")
    A("\t  till         where the wait's m:ss stands (over the counter)")
    A("\t  blocks       what stands on the floor: { name, u0, u1, d0, d1, h }: every one stops a body; one StoreGuard.Rules.Tall")
    A("\t               or taller hides a body and stops the guard's sight (a prop's own box, or a piece of the shell)")
    A("\t  items        the N things a player can take: { kind, u, y, d, nu, nd }: its spot, and (nu, nd) the way its shelf faces")
    A("\t               (0, 0 = it stands on a low thing's top: taken from any side); kind = what is drawn (Kinds)")
    A("\t  route        the guard's round: { u, d, look = { { heading, hold s }, ... } } (Shared/StoreGuard)")
    A("\tWHOSE: every floor, number and name is the S1 agent's (shown to the user as reports/S1_plan.png and, refitted to the")
    A("\tprops, in reports/S1.md); N = 8 was the user's example (\"lets say its 8 items\"), 6 .. 10 by store the planning session's.")
    A("]]")
    A("")
    A("local StoreShops = {}")
    A("")
    A("-- THE ROOM every shop shares (the builder's store_floors.lua `shell` has the same numbers)")
    A("StoreShops.Room = {")
    A("\td0 = %s, -- the front wall's inner face (the kit's wall plane is d 2)" % num(F.ROOM_D0))
    A("\tCeiling = %s, -- clear height over the floor (the contract: at least 16; it was 10)" % num(R["ceiling"]))
    A("\tWall = 2, Back = 1, -- the side walls' and the back wall's thickness")
    A("\tRoof = 1.2, -- the roof slab")
    A("\tFace = 2, -- d of the shop front's outer face: one step out of the door is out of the shop")
    A("}")
    A("")
    A("-- TAKING (Services/BankHeistService judges; Controllers/StoreShelfController asks)")
    A("StoreShops.Take = {")
    A("\tAll = %s, -- s of holding for ALL of a shop's items: one item's hold = All / N (N 8: 3 s)" % num(R["take_all"]))
    A("\tReach = %s, -- studs (flat) from an item's spot its prompt shows within" % num(R["take_reach"]))
    A("\tServerReach = %s, -- what the server allows (a body's place lags)" % num(R["take_server"]))
    A("\tGapShare = %s, -- the server refuses a visit's FIRST take without having stood within its reach of that item for" % num(R["take_gap_share"]))
    A("\t-- this share of the first hold (STORES 3 2026-11-24: a later take needs only one 0.2 s sample within reach)")
    A("\tFirstShare = %s, -- STORES 3 2026-11-24: the first take of a visit holds this share of All / N; every later take" % num(FIRST_SHARE))
    A("\t-- holds Take.LaterHold (the user: \"a little faster initially\"; 0.75 = the planning session's)")
    A("\tLaterHold = %s, -- STORES 5 2026-11-25: s of holding for every LATER take of a visit: a quick bar fill, not a press" % num(LATER_HOLD))
    A("\t-- (the user: \"the e bar you fill quickly you have to fill it ... its not that instant\"; was 0 = instant)")
    A("\tLaterGapShare = %s, -- STORES 5 2026-11-25: the server refuses a LATER take without having seen the body within its" % num(LATER_GAP_SHARE))
    A("\t-- reach of that item for this share of LaterHold (low: its own sampler runs every 0.2 s)")
    A("\tWord = \"%s\", -- STORES 3 2026-11-24: the take prompt's ActionText, the one place the word lives (the user: 'says Steal on it too')" % TAKE_WORD)
    A("\tWalkUp = false, -- true = no prompt: standing in reach for the hold takes the item (the bank's walk-up take; the")
    A("\t-- contract: \"Keep the walk-up take one flag away\"). The server's rules are the same either way.")
    A("\tSize = 0.9, -- how big an item is drawn (a store's podium item was 1.2); its foot is this far under its spot")
    A("\tOut = 0.6, -- an item on a shelf's face stands this far out of it, on a ledge")
    A("}")
    A("")
    A("-- WHAT IS DRAWN for an item's kind: `draw` = a drawing of Controllers/BankHeistController's ITEMS (today's podium items:")
    A("-- they exist), or `prop` = a clone of ReplicatedStorage.RoadsterAssets.StoreProps.<prop> (the builder's mode \"assets\"")
    A("-- copies it there from ServerStorage.ToolboxProps.StoreIntake) `fit` studs across on a gold tray; a shop whose client")
    A("-- has no such template draws `draw` instead.")
    A("StoreShops.Kinds = {")
    A("\tgoods = { prop = \"SupermarketShelfA\", fit = 1.5, draw = \"cashbag\" },")
    A("\ttill = { prop = \"RegisterMesh\", fit = 1.4, draw = \"goldbar\" },")
    for k in ("cashbag", "ringbox", "goldbar", "chips", "pearl", "lucky7", "surfboard", "fish", "phone", "skis", "snowflake", "diamond", "compass"):
        A("\t%s = { draw = \"%s\" }," % (k, k))
    A("} :: { [string]: any }")
    A("")
    A("StoreShops.Shops = {")
    for key, fl in F.FLOORS.items():
        A("\t-- %s (%s, %s): %s" % (fl["name"], fl["id"], fl["city"], fl["trade"]))
        A("\t%s = {" % key)
        A("\t\tkey = \"%s\", id = \"%s\", name = \"%s\", gold = \"%s\"," % (key, fl["id"], fl["name"], fl["gold"]))
        A("\t\tU = %s, d0 = %s, D = %s, N = %d," % (num(fl["U"]), num(F.ROOM_D0), num(fl["D"]), fl["N"]))
        A("\t\tdoor = { u0 = %s, u1 = %s }," % (num(fl["door"][0]), num(fl["door"][1])))
        A("\t\ttill = { u = %s, d = %s }," % (num(fl["till"][0]), num(fl["till"][1])))
        A("\t\tblocks = {")
        for b in fl["blocks"]:
            A("\t\t\t{ name = \"%s\", u0 = %s, u1 = %s, d0 = %s, d1 = %s, h = %s }," % (b["name"], num(b["u0"]), num(b["u1"]), num(b["d0"]), num(b["d1"]), num(b["h"])))
        A("\t\t},")
        A("\t\titems = {")
        for it in item_rows(fl):
            A("\t\t\t{ kind = \"%s\", u = %s, y = %s, d = %s, nu = %d, nd = %d }, -- %s" % (it["kind"], num(it["u"]), num(it["y"]), num(it["d"]), it["nu"], it["nd"], it["of"]))
        A("\t\t},")
        A("\t\troute = {")
        A(lua_route(fl, "\t\t\t"))
        A("\t\t},")
        A("\t},")
    A("} :: { [string]: any }")
    A("")
    A("-- what the engine's tables need of a shop (Shared/BankHeist.add fills a store's row from these):")
    A("--   Bounds   the building: leaving it with something taken starts the getaway (d Face = the shop front's outer face;")
    A("--            y under the roof's top, so nobody on the roof is \"inside\")")
    A("--   Lamp     the alarm's red lamp: the room's middle, reaching no further than the nearest outer wall face")
    A("--   Till     where the wait's time stands; Start = just inside the door")
    A("local RM = StoreShops.Room")
    A("StoreShops.ById = {} :: { [string]: any }")
    A("for _, shop in StoreShops.Shops do")
    A("\tlocal outer = shop.U + RM.Wall")
    A("\tshop.Bounds = { u0 = -outer - 0.5, u1 = outer + 0.5, d0 = RM.Face, d1 = shop.D + RM.Back + 0.5, y0 = -4, y1 = RM.Ceiling + RM.Roof - 0.2 }")
    A("\tshop.Hall = { u0 = -shop.U, u1 = shop.U, d0 = shop.d0 + 1, d1 = shop.D }")
    A("\tshop.Start = { u = (shop.door.u0 + shop.door.u1) / 2, d = shop.d0 + 1.5, face = 0 }")
    A("\tlocal mid = (shop.d0 + shop.D) / 2")
    A("\tshop.Lamp = { u = 0, y = 9, d = mid, Range = math.min(outer - 0.5, mid - RM.Face - 0.5, shop.D + RM.Back - mid - 0.5, 22) }")
    A("\tshop.Till = { u = shop.till.u, y = 5.6, d = shop.till.d }")
    A("\tStoreShops.ById[shop.id] = shop")
    A("end")
    A("")
    A("-- one item's hold (s) in a shop (the base: the first take of a visit holds FirstShare of it; StoreShops.holdFor)")
    A("function StoreShops.hold(shop: any): number")
    A("\treturn StoreShops.Take.All / shop.N")
    A("end")
    A("")
    A("-- STORES 3 2026-11-24: the hold (s) of the next take for someone holding `mask` of this shop (a bit per item, as")
    A("-- the player attribute StoreTaken): nothing held (0 or nil: the first take of a visit, and again after the guard has")
    A("-- had everything put back) = Take.FirstShare x the hold; anything held = Take.LaterHold (STORES 5 2026-11-25: a")
    A("-- quick bar fill; was 0 = a press took it at once).")
    A("-- The client's prompts and the server's floor both read this.")
    A("function StoreShops.holdFor(shop: any, mask: number?): number")
    A("\tif mask == nil or mask == 0 then")
    A("\t\treturn StoreShops.Take.FirstShare * StoreShops.hold(shop)")
    A("\tend")
    A("\treturn StoreShops.Take.LaterHold")
    A("end")
    A("")
    A("return StoreShops")
    os.makedirs(os.path.dirname(OUT_SHOPS), exist_ok=True)
    open(OUT_SHOPS, "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
    return len(L)


def lua_tuple(t):
    return "{ " + ", ".join(("\"%s\"" % x) if isinstance(x, str) else num(x) for x in t) + " }"


def emit_floors():
    L = []
    A = L.append
    A("-- store_floors.lua (STORES 2, 2026-11-23, contract S1): THE NINE SHOPS, as the builder's data. GENERATED by")
    A("-- [update 2 tree/map-expansion/tools/s1_data/s1_emit.py from s1_floors.FLOORS (never edit by hand: the game's")
    A("-- Shared/StoreShops is written by the same run from the same floors). Pure numbers and names: no Roblox type in it.")
    A("-- Read by build_stores.lua (this folder's) through the relay. It REPLACES the v10 file of the same name")
    A("-- (backups/2026-11-20-garage-bank/store_floors.lua: lanes, lasers' walls, plinths: the laser stores), which stays where")
    A("-- it is for the old builder and the old checks.")
    A("--")
    A("-- THE FRAME (every store's, unchanged): u to the right of someone facing the door from the street, d into the shop from")
    A("-- the sidewalk's inner edge, heights over the shop's floor. A prop's `face` = the way its front looks: N = +d (into the")
    A("-- shop), S = -d (toward the street), E = +u, W = -u.")
    A("--   shell     the room every shop shares (walls, roof, the front's bands, the budget)")
    A("--   props     name -> { size as stored (x, y, z), scale the floors were fitted for, parts }: build_stores.lua's own")
    A("--             PROPS table (path, scale, yaw, lift) places them; a scale there that is not this one is reported")
    A("--   floors    key -> { U, D, outer, order, front (pieces left to right: W = a 15 window piece made see-through, D =")
    A("--             the 15 door piece, P = a 7.5 piece), door, blocks { name, u0, u1, d0, d1, h, shell, tone }, props { prop,")
    A("--             u, d (its box's middle), face, y (its foot over the floor), of (its block) }, over (shell pieces that")
    A("--             are no block), lamps { u, d, angle, range, bright, cool }, till }")
    A("--   stores    the rows: id, name, city, at (the frame's place), front (the unit vector out of the door), parent, style,")
    A("--             floor, lot / ground / foot / groundIn (as the v10 rows had them)")
    A("-- WHOSE: every floor and number is the S1 agent's; the frames, lots and ground bands are the v9 / v10 rows' (measured")
    A("-- by the map session and the planning session; reports/S1_measured_in_studio.txt holds today's).")
    A("local F = {}")
    A("")
    A("F.shell = {")
    A("\tface = 2, -- d of the shop front's outer face (the kit's wall plane)")
    A("\twall = { d0 = 2, d1 = 4 }, -- the front wall (the kit's wall plane and the wall behind it, as one)")
    A("\tapron = { over = 0.4, d0 = 0.2 }, -- the one step up from the sidewalk, under the whole front")
    A("\troom = { d0 = %s, top = %s }, -- the room's front face and its ceiling over the floor" % (num(F.ROOM_D0), num(R["ceiling"])))
    A("\tside = 2, back = 1,")
    A("\troof = { over = 0.3, thick = 1.2 },")
    A("\tkitTop = 12.5, -- the kit's pieces: wall to here, the top trim above it to 15")
    A("\tkitTall = 15,")
    A("\tfrontTop = %s, -- the sign band's top over the floor" % num(R["front_top"]))
    A("\tdoorD = 2.5, doorTop = 7.5,")
    A("\tsign = { u = 9, y0 = 15.35, y1 = 18.15, thick = 0.3 },")
    A("\tawning = { u = 7.5, y0 = 10.9, y1 = 12.3, d0 = 0.5 },")
    A("\tlamp = 0.2, -- a ceiling lamp hangs this far under the ceiling")
    A("\tbudget = { parts = 150, shadows = 12, lights = 4, doors = 1 }, -- (the contract's point 8)")
    A("}")
    A("-- where the store-front piece's door is, by order: u0 .. u1")
    A("F.doors = { M = { -6.25, -2.25 }, R = { 1.25, 5.25 } }")
    A("")
    A("F.props = {")
    for name, p in F.PROPS.items():
        A("\t%s = { size = { %s, %s, %s }, scale = %s, parts = %d }," % (name, num(p["size"][0]), num(p["size"][1]), num(p["size"][2]), num(p["scale"]), p["parts"]))
    A("}")
    A("F.clientProps = { %s } -- the builder's mode \"assets\" copies these to ReplicatedStorage.RoadsterAssets.StoreProps" % ", ".join("\"%s\"" % n for n in F.CLIENT_PROPS))
    A("")
    A("F.floors = {}")
    for key, fl in F.FLOORS.items():
        A("")
        A("-- %s (%s): %s. Room %s x %s, N %d." % (fl["name"], fl["id"], fl["trade"], num(2 * fl["U"]), num(fl["D"] - F.ROOM_D0), fl["N"]))
        A("F.floors.%s = {" % key)
        A("\tU = %s, D = %s, outer = %s, order = \"%s\", front = { %s }," % (num(fl["U"]), num(fl["D"]), num(fl["outer"]["u"]), fl["kit"], ", ".join("\"%s\"" % p for p in fl["front"])))
        A("\tdoor = { %s, %s }, till = { %s, %s }, N = %d," % (num(fl["door"][0]), num(fl["door"][1]), num(fl["till"][0]), num(fl["till"][1]), fl["N"]))
        A("\tblocks = {")
        for b in fl["blocks"]:
            extra = ""
            if b.get("shell"):
                extra = ", shell = true, tone = \"%s\"" % ("wall" if b["kind"] in ("wall", "pillar") else "shelf")
            A("\t\t{ name = \"%s\", u0 = %s, u1 = %s, d0 = %s, d1 = %s, h = %s%s }," % (b["name"], num(b["u0"]), num(b["u1"]), num(b["d0"]), num(b["d1"]), num(b["h"]), extra))
        A("\t},")
        A("\tprops = {")
        by = {b["name"]: b for b in fl["blocks"]}
        for p in fl["props"]:
            of = p["of"] if p["of"] in by else p["of"].rsplit("_", 1)[0]
            A("\t\t{ prop = \"%s\", u = %s, d = %s, face = \"%s\", y = %s, of = \"%s\" }," % (p["prop"], num(p["u"]), num(p["d"]), p["face"], num(p["y"]), of))
        A("\t},")
        if key in OVER:
            A("\tover = {")
            for o in OVER[key]:
                A("\t\t{ name = \"%s\", u0 = %s, u1 = %s, d0 = %s, d1 = %s, y0 = %s, y1 = %s, tone = \"wall\" }," % (o["name"], num(o["u0"]), num(o["u1"]), num(o["d0"]), num(o["d1"]), num(o["y0"]), num(o["y1"])))
            A("\t},")
        A("\tlamps = {")
        for i, (lu, ld) in enumerate(fl["lamps"]):
            A("\t\t{ u = %s, d = %s, angle = %d, range = %d, bright = %s%s }," % (num(lu), num(ld), lamp_angle(fl, lu, ld), LAMP_RANGE, num(LAMP_BRIGHT[i]), "" if i == 0 else ", cool = true"))
        A("\t},")
        A("}")
    A("")
    A("F.stores = {")
    for key, fl in F.FLOORS.items():
        s = SITES[fl["id"]]
        extra = ""
        if "lot" in s:
            extra += ", lot = %s" % lua_tuple(s["lot"])
        if "ground" in s:
            extra += ", ground = %s" % lua_tuple(s["ground"])
        if "foot" in s:
            extra += ", foot = %s" % num(s["foot"])
        if "groundIn" in s:
            extra += ", groundIn = %s" % lua_tuple(s["groundIn"])
        A("\t{ id = \"%s\", name = \"%s\", city = \"%s\", at = %s, front = %s, parent = { \"Stores\", \"%s\" }, style = \"%s\", floor = \"%s\"%s }," % (
            fl["id"], fl["name"], s["city"], lua_tuple(s["at"]), lua_tuple(s["front"]), fl["id"], fl["style"], key, extra))
    A("}")
    A("")
    A("-- the box a shop fills, in its frame (what the builder's site look tests): u to both sides, d, world y over the datum")
    A("-- (the datum's 0 = the floor - 1.1)")
    A("function F.footprint(floor)")
    A("\treturn { { u = floor.outer + F.shell.apron.over + 0.2, d0 = 0.15, d1 = floor.D + F.shell.back + F.shell.roof.over + 0.2, y0 = 0.05, y1 = 1.1 + F.shell.frontTop + 0.2 } }")
    A("end")
    A("")
    A("return F")
    os.makedirs(os.path.dirname(OUT_FLOORS), exist_ok=True)
    open(OUT_FLOORS, "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
    return len(L)


def fingerprint():
    # what Shared/StoreGuard must give on each floor: the grid's free cells, the round's period and length, his pose
    # at 24 moments, the lit cells at 12 moments, 60 sight spot checks (seen / unseen with what the sim says)
    out = {}
    res = json.load(open(os.path.join(HERE, "s1_results.json")))
    for key, fl in F.FLOORS.items():
        R["take_hold"] = R["take_all"] / len(fl["items"])
        grid = S.Grid(fl)
        patrol = S.Patrol(fl["route"], R["guard_walk"], R["turn_rate"], R["fillet"])
        poses, lit, spots = [], [], []
        for k in range(24):
            t = patrol.period * k / 24 + 0.37
            gu, gd, h, walking = patrol.pose(t)
            poses.append([round(t, 4), round(float(gu), 4), round(float(gd), 4), round(float(S.wrap(h)), 3), bool(walking)])
        for k in range(12):
            t = patrol.period * k / 12 + 0.11
            gu, gd, h, _ = patrol.pose(t)
            v = grid.seen(gu, gd, h, grid.cu, grid.cd) & grid.free
            lit.append([round(t, 4), int(v.sum())])
        rng = np.random.default_rng(20261123)
        free_idx = np.argwhere(grid.free)
        for k in range(60):
            t = float(rng.uniform(0, patrol.period))
            c = tuple(free_idx[rng.integers(len(free_idx))])
            gu, gd, h, _ = patrol.pose(t)
            pu, pd = grid.pos(c)
            see = bool(grid.seen(gu, gd, h, np.array(pu), np.array(pd)))
            los = bool(grid.los((gu, gd), np.array(pu), np.array(pd)))
            spots.append([round(t, 4), pu, pd, see, los])
        share, ever, gap = S.coverage(grid, patrol)
        takes = []
        for i, t in enumerate(grid.take):
            takes.append([int(t.sum()), int((t & ~ever).sum())])
        rr = res[key]
        out[key] = {
            "id": fl["id"], "N": fl["N"], "free": int(grid.free.sum()), "W": grid.W, "H": grid.H,
            "period": round(patrol.period, 4), "length": round(patrol.length, 3),
            "poses": poses, "lit": lit, "spots": spots,
            "ever_share": round(share, 4), "never_cells": int((grid.free & ~ever).sum()), "takes": takes,
            "door": [grid.pos(grid.door)[0], grid.pos(grid.door)[1]],
            "tour": rr["tour"], "hold": rr["take_hold"],
            "careful": {"mean": rr["careful"]["mean"], "min": rr["careful"]["min"], "max": rr["careful"]["max"], "runs": rr["careful"]["runs"]},
            "perfect": {"mean": rr["perfect"]["mean"], "min": rr["perfect"]["min"], "max": rr["perfect"]["max"]},
        }
    json.dump(out, open(OUT_FP, "w"))
    return out


if __name__ == "__main__":
    n1 = emit_shops()
    n2 = emit_floors()
    fp = fingerprint()
    print("written %s (%d lines)" % (OUT_SHOPS, n1))
    print("written %s (%d lines)" % (OUT_FLOORS, n2))
    print("written %s (%d floors)" % (OUT_FP, len(fp)))
