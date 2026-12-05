# s4_floors.py  (contract S4b, phase 2, 2026-11-25): HALO CITY'S TWO SHOPS, as S1's own floor data (s1_floors.Shop), RE-FITTED
# TO THE PROPS THAT PASSED THE COORDINATOR'S SCAN. Importing this module adds two floors to s1_floors.FLOORS ("robots",
# "balloons") and four props to s1_floors.PROPS / CLIENT_PROPS; nothing of S1's files is written or changed.
#
# The floors are phase 1's (tools/s4_data/s4_shops.py, shown to the user in reports/S4_plan.png) with only what the scan
# changed (contract S4b, "The props"):
#   * ROBOT WORKS' front-left bench: the Desk02 stand-in -> `ToolCabinet` (80401153482417, a rolling tool cabinet with a
#     pegboard back; stored 14.74 x 16.55 x 8.42, the board at +Z = its back, so its front is -Z as the floors' convention
#     has it) at x0.33 = 4.864 x 5.462 x 2.779: under S1's 6.5 "tall", so the guard sees over it, as he did over the
#     stand-in. Its block shrinks from 7.5 x 3.84 to 4.864 x 2.779 (the same corner, u -18.5, d 6.0).
#   * BALLOON OUTFITTER's six baskets: the Desk02 stand-ins -> `BalloonBasket` = the `Base` union of `HotAirBalloon`
#     (14934782599: the balloon's own wicker basket, 9 x 4 x 9 as stored). A union may be resized on each axis: each is
#     laid at EXACTLY the stand-in's box (7.5 along d, 3.72 tall, 3.84 across u; the builder's PROPS row `resize`), so the
#     six blocks, the field and every number the sims gave in phase 1 stay as they were (the contract's "stretch one
#     axis": a long gondola basket, as a big balloon's partitioned basket is).
#   * THE THINGS TO TAKE: `ToyRobot` (16578283105) for 4 of ROBOT WORKS' 7 robots (7,956 triangles a copy: the scan's "at
#     most 4 shown at once"), the other 3 a drawing that exists (`gadget` -> the phone drawing); `HotAirBalloon` whole (3
#     parts, 1,458 triangles) for BALLOON OUTFITTER's 7. Both client templates (the builder's mode "assets").
# Everything else (rooms, rows, items' spots, the guard's rounds, the lamps' spots) is phase 1's, line for line.
# WHOSE: the floors are the S4 designer's (phase 1); the props' fit and the robot / gadget split are the S4b builder's.
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(MX, "tools", "s1_data"))
import s1_floors as F  # noqa: E402

STANDING = list(F.FLOORS.keys())  # the nine, before these two are added
OURS = ["robots", "balloons"]

# the props the scan passed (the coordinator's table in contracts/S4b_halo_build.md), in S1's PROPS form: where it is under
# ServerStorage, its box AS STORED (x, y, z), the scale it is fitted at, its parts. `resize` = the size each axis is SET
# to (a union laid at a box of its own: scale 1, the size here is that box).
NEW_PROPS = {
    "ToolCabinet": {"path": ("ToolboxProps", "StoreIntake", "ToolCabinet"), "size": (14.74, 16.55, 8.42), "scale": 0.33, "parts": 1, "yaw": 0, "lift": 0},
    "BalloonBasket": {"path": ("ToolboxProps", "StoreIntake", "HotAirBalloon", "Base"), "size": (7.5, 3.72, 3.84), "scale": 1.0, "parts": 1, "yaw": 0, "lift": 0,
                      "resize": (7.5, 3.72, 3.84), "stored": (9.0, 4.0, 9.0)},
    # the client's templates (mode "assets" copies them to ReplicatedStorage.RoadsterAssets.StoreProps)
    "ToyRobot": {"path": ("ToolboxProps", "StoreIntake", "ToyRobot"), "size": (33.78, 50.0, 15.43), "scale": 1.0, "parts": 1, "yaw": 0, "lift": 0, "client": True},
    "HotAirBalloon": {"path": ("ToolboxProps", "StoreIntake", "HotAirBalloon"), "size": (15.51, 30.30, 15.42), "scale": 1.0, "parts": 3, "yaw": 0, "lift": 0, "client": True},
}
for _k, _v in NEW_PROPS.items():
    assert _k not in F.PROPS, _k
    F.PROPS[_k] = _v
NEW_CLIENT = ["ToyRobot", "HotAirBalloon"]
for _k in NEW_CLIENT:
    if _k not in F.CLIENT_PROPS:
        F.CLIENT_PROPS.append(_k)

R = F.RULES
wp, LOOK, Shop = F.wp, F.LOOK, F.Shop
LOT = {"u0": -25.0, "u1": 25.0, "d0": 0.0, "d1": 50.0}  # the Z5 lots: 50 x 50, the front on the sidewalk's inner edge

# ---- A. ROBOT WORKS (halo1, the Double Helix's shop-1 lot): THE CLEAN ROOM. A room inside the room: four shelf walls
# facing in, a doorway at two opposite corners; a corridor runs all round it between it and the wall shelves.
s = Shop("robots", "halo1", "ROBOT WORKS", "Halo City", "robots and their parts", 20.5, 42.0, "M", "robots", "phone")
cS = s.row("CleanS", "Shelf", -8.97, 16.0, 3, "u", "N")
cN = s.row("CleanN", "Shelf", -8.97, 30.62, 3, "u", "S")
cW = s.row("CleanW", "Shelf", -12.35, 19.38, 1, "d", "E")
cE = s.row("CleanE", "Shelf", 8.97, 24.64, 1, "d", "W")
wl = s.row("WallShelfL", "Shelf", -20.5, 20.68, 3, "d", "E")
wr = s.row("WallShelfR", "Shelf", 17.12, 24.06, 3, "d", "W")
bk = s.row("BackShelves", "Shelf", -20.5, 38.62, 6, "u", "S")
desk = s.one("Counter", "Desk02", 10.5, 5.6, "N", "counter")
bench = s.one("Bench", "ToolCabinet", -18.5, 6.0, "N", "low")  # S4b: the tool cabinet (was a Desk02 stand-in)
s.on("robot", cN, 1)          # inside the clean room: three toy robots
s.on("robot", cS, 0)
s.on("robot", cE, 0)
s.on("robot kit", wl, 1)      # the corridor: two kits and a robot
s.on("robot kit", wr, 1)
s.on("robot", bk, 1)
s.on("robot kit", bk, 3)
s.on("till", desk, top=True)
s.route(wp(-14.74, 12.4), wp(-14.74, 27.99, look=LOOK(0, 0.8)), wp(-14.74, 36.31), wp(14.74, 36.31), wp(14.74, 22.0, look=LOOK(180, 0.8)),
        wp(14.74, 12.4))
s.done(22.5, dict(LOT), 0.0, (14.25, 7.5), [(-10.25, 11.0), (10.25, 11.0), (0.0, 36.0)])

# ---- B. BALLOON OUTFITTER (halo2, HALO GREEN's south half): THE BASKET FIELD. Low balloon baskets fill the middle (he sees
# over them, but each ends his straight charge); gear racks line the walls.
s = Shop("balloons", "halo2", "BALLOON OUTFITTER", "Halo City", "hot-air balloon gear", 20.5, 42.0, "R", "balloons", "compass")
bL = s.row("RackL", "Shelf", -20.5, 13.5, 3, "d", "E")
bR = s.row("RackR", "Shelf", 17.12, 13.5, 3, "d", "W")
bB = s.row("RackBack", "Shelf", -11.96, 38.62, 4, "u", "S")
baskets = []
for nm, u0, d0 in (("Basket1", -12.5, 14.0), ("Basket2", -1.92, 14.0), ("Basket3", 8.66, 14.0),
                   ("Basket4", -12.5, 26.0), ("Basket5", -1.92, 26.0), ("Basket6", 8.66, 26.0)):
    baskets.append(s.one(nm, "BalloonBasket", u0, d0, "E", "basket", turned=True))  # S4b: the balloon's own basket
desk = s.one("Counter", "Desk02", -18.5, 5.5, "N", "counter")
s.on("balloon", bL, 1)
s.on("balloon", bR, 1)
s.on("balloon", bB, 0)
s.on("balloon", bB, 3)
s.on("balloon", baskets[0], top=True)
s.on("balloon", baskets[4], top=True)
s.on("balloon", baskets[2], top=True)
s.on("till", desk, top=True)
s.route(wp(14.81, 11.2), wp(-14.81, 11.2, look=LOOK(90, 0.8)), wp(-14.81, 36.06), wp(14.81, 36.06), wp(14.81, 23.75, look=LOOK(180, 0.8)))
s.done(22.5, dict(LOT), 0.0, (-14.75, 7.4), [(-10.25, 12.0), (10.25, 12.0), (0.0, 34.0)])

# the builder's rows (store_floors.lua `stores`): the frames, the ground band of the lots (terrain -0.22 everywhere on both,
# the coordinator's measure: as Summit City's snow, the summit stores' band and deeper undersides), no fill building
# (`lot`: none), the lots' own things moved by the halo branch (`haloLot`), the room lamps client-made (`clientLamps`)
SITES = {
    "halo1": {"city": "Halo City", "at": (12384, 1.1, -4504), "front": (0, 0, -1), "ground": (-0.4, -0.05), "foot": -0.5, "haloLot": True, "clientLamps": True},
    "halo2": {"city": "Halo City", "at": (12230, 1.1, -4504), "front": (0, 0, -1), "ground": (-0.4, -0.05), "foot": -0.5, "haloLot": True, "clientLamps": True},
}
# what is drawn for an item's label (s1_emit.KIND's form) and the new Kinds rows of Shared/StoreShops
KIND = {"robot": "robot", "robot kit": "gadget", "balloon": "balloon"}
KINDS = [
    ("robot", '{ prop = "ToyRobot", fit = 1.8, draw = "phone" }'),     # 1.8 tall (its widest side is its height)
    ("gadget", '{ draw = "phone" }'),                                  # (the 4-robot cap: a drawing that exists)
    ("balloon", '{ prop = "HotAirBalloon", fit = 2, draw = "compass" }'),  # 2 tall
]
# the shops' client lamps: the builder's lamps (store_floors.lua's numbers: range 24, brightness 1.2 / 1.0, the cone's angle)
# turned up by tools/s1_brighten.lua's factor (x 2.6, at most 3.2), as every other shop's are in the place since 2026-11-24
BRIGHTEN, BRIGHTEN_MAX = 2.6, 3.2
