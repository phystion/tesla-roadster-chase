"""The 7 GROUND race routes through the current city (city agent, races local copy 2026-11-06).

Each route: checkpoints (cp) and path points (via) in lap order, XZ in studs; Y comes from the probe
(the real surface in races.rbxl). Heading convention: yaw 0 = north (-Z), 90 = west, 180 = south,
-90 = east. A cp's yaw defaults to the direction it is entered from (previous path point -> cp).

Widths: city street 36 + sidewalks -> gates 52; boulevards 52 (+14 sidewalks) -> 70; highways 66 ->
76 (posts just outside the barriers); dirt 28 -> 40; alleys 20 (pipe walls) -> 22.

tracks2 (2026-11-06): every grid ON THE ROAD behind its start / finish line (Route.grid_lanes; the start / finish
lines of DOWNTOWN, COAST, STUNT PARK and VIADUCT moved to a straight bit of road with room behind them); jump gates
are "air" gates (on the ground under the jump, a tall box: a car on the road or in the air above it counts), with
arch_none where a big ring marks the jump; rings: ring = "road" (spans the road: city_design / city_probe size it),
"air" (r, h or y given) or "wall" (inside a wall ride's quarter pipe, side = +1 when the pipe is on the race's
right, -1 on its left); the overpass ramps got path points (the route line follows the ramp up and down).
"""
import math

from city_core import Route, yaw_of

RINGR = 420.0
C_NE, C_SE, C_SW, C_NW = (1130.0, -730.0), (1130.0, 630.0), (-830.0, 630.0), (-830.0, -730.0)

# The city's loops (build/map/citystunts.lua, stunts.lua; checked against Map.StuntGates):
# entry point on the surface, travel direction at the entry, sideways shift of the exit, radius.
LOOPS = {
    "PlazaLoop": {"entry": (520.0, 250.0), "look": (0.0, 1.0), "shift": (-34.0, 0.0), "R": 36.0, "w": 28.0, "entryY": 0.8},
    "InterchangeLoop": {"entry": (1990.0, -185.0), "look": (-1.0, 0.0), "shift": (0.0, -34.0), "R": 36.0, "w": 28.0, "entryY": 0.4},
    "ViaductLoop": {"entry": (-2100.0, 360.0), "look": (0.0, 1.0), "shift": (-34.0, 0.0), "R": 36.0, "w": 28.0, "entryY": 0.4},
    "IndustrialLoop": {"entry": (-380.0, -900.0), "look": (1.0, 0.0), "shift": (0.0, 32.0), "R": 36.0, "w": 26.0, "entryY": 0.38},
    "ParkLoop": {"entry": (1080.0, 250.0), "look": (0.0, 1.0), "shift": (80.0, 0.0), "R": 55.0, "w": 66.0, "entryY": 0.4},
    "BeachLoop": {"entry": (1582.0, 2321.5), "look": (-0.998, -0.063), "shift": (-2.1, 33.9), "R": 36.0, "w": 28.0, "entryY": 0.3},
    # BeachLoop: entry from the Loop_1 / Loop_3 gates (26 before / after the loop), see beach_loop()
}


def ring_pt(corner, phi_deg):
    """Point on a ring corner arc for clockwise travel, phi 0..90 from the straight before it."""
    p = math.radians(phi_deg)
    R = RINGR
    if corner == "NE":
        c = C_NE
        return (c[0] + R * math.sin(p), c[1] - R * math.cos(p)), yaw_of(math.cos(p), math.sin(p))
    if corner == "SE":
        c = C_SE
        return (c[0] + R * math.cos(p), c[1] + R * math.sin(p)), yaw_of(-math.sin(p), math.cos(p))
    if corner == "SW":
        c = C_SW
        return (c[0] - R * math.sin(p), c[1] + R * math.cos(p)), yaw_of(-math.cos(p), -math.sin(p))
    if corner == "NW":
        c = C_NW
        return (c[0] - R * math.cos(p), c[1] - R * math.sin(p)), yaw_of(math.sin(p), -math.cos(p))
    raise ValueError(corner)


def ring_arc(route, corner, phis, reverse=False, cp_at=(), w=76, **kw):
    for phi in phis:
        (x, z), yaw = ring_pt(corner, phi)
        if reverse:
            yaw = yaw + 180.0
        if phi in cp_at:
            route.cp(x, z, w, yaw=yaw, **kw)
        else:
            route.via(x, z)


def coast_z(x):
    X0, X1, Z, AMP = -1700.0, 3000.0, 2150.0, 80.0
    u = min(1.0, max(0.0, (x - X0) / (X1 - X0)))
    return Z + AMP * (1 - math.cos(u * 4 * math.pi)) / 2


def coast_yaw_west(x):
    return yaw_of(-4.0, coast_z(x - 2) - coast_z(x + 2))


def coast_yaw_east(x):
    return yaw_of(4.0, coast_z(x + 2) - coast_z(x - 2))


def loop_cps(route, name, w=None, before=26.0, after=50.0, rs_back=110.0, **kw):
    """Three checkpoints for a loop: entry runway, the top (inside the loop, up = toward its centre),
    exit runway. The top one can only be crossed by riding the loop. A respawn at the entry gate puts
    the car rs_back studs before the loop (a run-up), facing it."""
    L = LOOPS[name]
    ex, ez = L["entry"]
    lx, lz = L["look"]
    sx, sz = L["shift"]
    w = w or (L["w"] + 6)
    yaw = yaw_of(lx, lz)
    route.cp(ex - lx * before, ez - lz * before, w, yaw=yaw, name=name + " in", fit=False, slide=False,
             rs=(ex - lx * rs_back, ez - lz * rs_back, yaw), **kw)
    route.cp(ex + sx / 2, ez + sz / 2, w, name=name + " top", loop_top=name, h=26, style="Hoop")
    route.cp(ex + sx + lx * after, ez + sz + lz * after, w, yaw=yaw, name=name + " out", fit=False, slide=False, **kw)


ROUTES = []

# ----------------------------------------------------------------------------------------------------
# 1. DOWNTOWN: the downtown grid, both alley pipes, the plaza loop and its run-out kicker. 1 lap.
#    Start / finish on row 4 west of D4 (tracks2: was on the grass field south of the plaza); the grid in
#    row 4's two lanes behind it.
# ----------------------------------------------------------------------------------------------------
R = Route("CityDowntown", "DOWNTOWN", order=2, laps=1,
          note="downtown grid: alley pipes west and east, the plaza loop, the run-out kicker")
R.grid_lanes((-9, 9))
R.cp(-60, 390, 52, yaw=90, name="row 4")
R.via(-420, 390)
R.cp(-420, 345, 52, yaw=0, name="A north")
R.via(-420, 20)
R.cp(-386, 20, 22, yaw=-90, name="alley W in", style="Hoop", hoop_r=7.6, hoop_cy=9.6)
R.cp(-196, 20, 22, yaw=-90, name="alley W out", style="Hoop", hoop_r=7.6, hoop_cy=9.6)
R.via(-160, 20)
R.cp(-160, -30, 52, yaw=0, name="B north")
R.via(-160, -360)
R.cp(-118, -360, 52, yaw=-90, name="row 1")
R.via(100, -360)
R.cp(100, -318, 52, yaw=180, name="C south")
# (the east alley's south half is building_01's ground floor from x 245 to 322: the line keeps to z 16, clear of it)
R.via(100, 16)
R.cp(134, 16, 22, yaw=-90, name="alley E in", style="Hoop", hoop_r=7.6, hoop_cy=9.6, rs=(100, 16, -90))  # on C street facing the alley (the alley floor is too narrow for a spawn box)
R.cp(334, 16, 22, yaw=-90, name="alley E out", style="Hoop", hoop_r=7.6, hoop_cy=9.6, rs=(352, 17, -90))
R.via(360, 16)
R.cp(360, -35, 52, yaw=0, name="D north")
R.via(360, -110)
R.cp(415, -110, 70, yaw=-90, name="boulevard")
R.via(484, -110)
R.cp(487, -20, 36, yaw=180, name="run-up")
loop_cps(R, "PlazaLoop", rs_back=140.0)
R.cp(486, 401, 40, yaw=180, name="kicker air", air=True)
R.via(486, 455)
R.via(370, 390)
R.cp(250, 390, 52, yaw=90, name="start / finish")
R.feat("Boost", x=180, z=390, yaw=90, size=(14, 0.12, 26), note="row 4")
R.feat("Hoop", x=-290, z=20, yaw=-90, ring="air", r=7.8, h=9.8, note="west alley")
R.feat("Hoop", x=230, z=17, yaw=-90, ring="air", r=7.4, h=9.6, note="east alley")
R.feat("Hoop", x=-160, z=-200, yaw=0, ring="road", note="street B")
R.feat("Hoop", x=-10, z=-360, yaw=-90, ring="road", note="row 1")
R.feat("Boost", x=495, z=110, yaw=yaw_of(520 - 487, 224 + 20), size=(14, 0.12, 26), note="loop run-up")
R.feat("Float", x=486, z=440, yaw=180, size=(46, 30, 84), y0=3, lift=0, note="kicker landing")
R.feat("Hoop", x=486, z=470, yaw=180, ring="road", hwMin=20, hwCap=22, note="after the kicker")
ROUTES.append(R)

# ----------------------------------------------------------------------------------------------------
# 2. RING: the ring highway clockwise: four inner wall rides (a ring in each pipe), both apron jumps (forced:
#    the gate stands in the gap, its box reaching up over the jump; float zones over both), the overpass,
#    the bridge. 1 lap. Grid on the south straight's westbound lanes behind the line (tracks2: was on the
#    Stunt Park's south plaza).
# ----------------------------------------------------------------------------------------------------
R = Route("CityRing", "RING", order=4, laps=1,
          note="the ring highway clockwise: four wall rides, both apron jumps, the overpass and the bridge")
R.grid_lanes((5.5, 16.5))
R.cp(650, 1050, 76, yaw=90, name="south wall in")
R.via(175, 1008)
R.cp(60, 1003, 30, yaw=90, name="south jump", air=True, rs=(-60, 1040, 90))
R.cp(-120, 1050, 76, yaw=90, name="south jump out")
ring_arc(R, "SW", [0, 22.5, 45, 67.5], cp_at=(45,), name="SW corner")
R.cp(-1250, 560, 76, yaw=0, name="west straight")
R.cp(-1250, 330, 76, yaw=0, name="bridge in")
R.cp(-1250, -30, 76, yaw=0, name="bridge out")
R.cp(-1250, -745, 76, yaw=-2, name="west wall out", rs=(-1250, -705, 0))
ring_arc(R, "NW", [22.5, 45, 67.5], cp_at=(45,), name="NW corner")
R.cp(-790, -1150, 76, yaw=-90, name="overpass in", rs=(-745, -1150, -90))
R.via(-700, -1150)
R.via(-620, -1150)
R.cp(-530, -1150, 76, yaw=-90, name="overpass top", yhint=24.4)
R.via(-440, -1150)
R.via(-330, -1150)
R.cp(230, -1150, 76, yaw=-90, name="north jump in")
R.via(370, -1108)
R.cp(480, -1103, 30, yaw=-90, name="north jump", air=True, rs=(620, -1140, -90))
R.cp(1145, -1150, 76, yaw=-92, name="north wall out", rs=(1100, -1150, -90))
ring_arc(R, "NE", [22.5, 45, 67.5], cp_at=(45,), name="NE corner")
R.cp(1550, -195, 76, yaw=180, name="east wall out")
R.cp(1550, 380, 76, yaw=180, name="east straight")
ring_arc(R, "SE", [0, 22.5, 45, 67.5], cp_at=(45,), name="SE corner")
R.cp(830, 1050, 76, yaw=90, name="start / finish")
R.feat("Hoop", x=380, z=1050 - 44, yaw=90, ring="wall", side=1, note="south wall")
R.feat("Hoop", x=-1250 + 44, z=-470, yaw=0, ring="wall", side=1, note="west wall")
R.feat("Hoop", x=845, z=-1150 + 44, yaw=-90, ring="wall", side=1, note="north wall")
R.feat("Hoop", x=1550 - 44, z=-475, yaw=180, ring="wall", side=1, note="east wall")
R.feat("Float", x=60, z=1003, yaw=90, size=(30, 30, 58), y0=6, lift=0, note="south jump gap")
R.feat("Float", x=480, z=-1103, yaw=-90, size=(30, 30, 58), y0=6, lift=0, note="north jump gap")
R.feat("Hoop", x=-530, z=-1150, yaw=-90, ring="road", yhint=24.4, note="overpass top")
R.feat("Hoop", x=-1250, z=150, yaw=0, ring="road", note="bridge")
R.feat("Boost", x=-1250, z=480, yaw=0, size=(16, 0.12, 30), note="SW corner exit")
R.feat("Boost", x=-700, z=-1150, yaw=-90, size=(16, 0.12, 30), note="NW corner exit")
R.feat("Boost", x=1550, z=-650, yaw=180, size=(16, 0.12, 30), note="NE corner exit")
R.feat("Boost", x=1010, z=1050, yaw=90, size=(16, 0.12, 30), note="SE corner exit")
ROUTES.append(R)


# ----------------------------------------------------------------------------------------------------
# 3. COAST: the Marina road (start / finish, tracks2: was on the sand east of the beach loop, off the roads),
#    the ring SE corner, the East Viaduct, the Coast east side (the tunnel tube, the east wall), the beach
#    highway, down the x 1650 beach access to the beach (the loop pad, both kicker pairs with float zones), a
#    jump back over the boardwalk and the highway barrier (an added Ramp on the sand + a float zone) and back
#    to the Marina. 1 lap. (The coast highway has barriers both sides along the beach: the beach is reached
#    only through the accesses at x -1220, 285 and 1650.)
# ----------------------------------------------------------------------------------------------------
def cz(x, off=0.0):
    return coast_z(x) + off


R = Route("CityCoast", "COAST", order=6, laps=1,
          note="the coast: Marina road, East Viaduct, the tunnel tube, the east wall, beach loop, kicker jumps, a jump back over the boardwalk")
R.grid_lanes((-9, 9))
R.cp(900, 1600, 52, yaw=0, name="marina north")
R.via(900, 1080)
R.cp(965, 1050, 76, yaw=-90, name="ring south")
ring_arc(R, "SE", [90, 67.5, 45, 22.5], reverse=True, cp_at=(45,), name="SE corner")
R.cp(1550, 560, 76, yaw=0, name="ring east")
R.via(1550, 215)
R.cp(1640, 200, 44, yaw=-90, name="viaduct", yhint=1.4, fit=False)
for nm in ["EV10", "EV20", "EV30"]:
    R.via(None, None, node=nm)
R.cp(2620, 197, 44, yaw=-90, name="viaduct top", yhint=24.4, fit=False)
for nm in ["EV45", "EV50", "EV55"]:
    R.via(None, None, node=nm)
R.via(3290, 330)
R.cp(3300, 420, 76, yaw=180, name="coast east")
R.cp(3300, 580, 76, yaw=180, name="tunnel in")
R.cp(3300, 1120, 76, yaw=180, name="tunnel out")
R.cp(3300, 1815, 76, yaw=180, name="east wall out")
R.via(3000 + 300 * math.sin(math.radians(67.5)), 1850 + 300 * math.cos(math.radians(67.5)))
R.cp(3000 + 300 * math.sin(math.radians(45)), 1850 + 300 * math.cos(math.radians(45)), 76, yaw=135, name="coast SE corner")
R.via(3000 + 300 * math.sin(math.radians(22.5)), 1850 + 300 * math.cos(math.radians(22.5)))
R.cp(2620, cz(2620), 76, yaw=coast_yaw_west(2620), name="harbour")
R.cp(1745, cz(1745, 8), 76, yaw=coast_yaw_west(1745), name="beach access")
R.via(1651, cz(1651, 28))
R.via(1651, cz(1651, 66))
R.via(1648, cz(1648, 90))
R.cp(1582 + 0.998 * 42, 2321.5 + 0.063 * 42, 34, yaw=yaw_of(-0.998, -0.063), name="BeachLoop in", fit=False, slide=False, rs=(1692, cz(1692, 100), coast_yaw_west(1692)))
R.cp(1581, 2338.4, 34, name="BeachLoop top", loop_top="BeachLoop", h=26, style="Hoop")
R.cp(1580 - 0.998 * 48, 2355.4 - 0.063 * 48, 34, yaw=yaw_of(-0.998, -0.063), name="BeachLoop out", slide=False)
R.cp(1405, 2353, 30, yaw=yaw_of(-0.996, -0.085), name="kicker 1", air=True, arch_none=True, rs=(1330, 2346))
R.cp(1224, 2335, 30, yaw=yaw_of(-0.995, -0.105), name="kicker 2", air=True, rs=(1122, cz(1122, 130)))
R.via(1090, cz(1090, 138))
R.cp(1050, cz(1050, 112), 34, yaw=0, name="exit ramp", rs=(1050, cz(1050, 124), 0))
R.via(1050, cz(1050, 60), feature=True)
R.via(1040, cz(1040, 12), feature=True)
R.cp(985, cz(985, -4), 76, yaw=coast_yaw_west(985), name="beach exit")
R.via(900, cz(900))
R.cp(900, 2080, 52, yaw=0, name="marina")
R.cp(900, 1820, 52, yaw=0, name="start / finish")
R.feat("Float", x=1405, z=2353, yaw=yaw_of(-0.996, -0.085), size=(30, 30, 60), y0=4, lift=0, note="kicker 1 gap")
R.feat("Float", x=1224, z=2335, yaw=yaw_of(-0.995, -0.105), size=(30, 30, 60), y0=4, lift=0, note="kicker 2 gap")
R.feat("Hoop", x=1405, z=2353, yaw=yaw_of(-0.996, -0.085), ring="air", r=13, h=14, note="kicker 1 gap")
R.feat("Ramp", x=1050, z=cz(1050, 100), yaw=0, len=34, w=22, h=9, note="beach exit jump over the boardwalk and the barrier")
R.feat("Float", x=1050, z=cz(1050, 50), yaw=0, size=(40, 32, 34), y0=2, lift=0, note="over the boardwalk and the barrier")
R.feat("Boost", x=1636, z=2319.5, yaw=yaw_of(1623.9 - 1648, 2324.1 - cz(1648, 90)), size=(14, 0.12, 22), note="loop run-up")
R.feat("Boost", x=900, z=1700, yaw=0, size=(14, 0.12, 26), note="Marina")
R.feat("Boost", x=2000, z=197, yaw=-90, size=(14, 0.12, 26), yhint=24.4, note="East Viaduct")
R.feat("Hoop", x=3300, z=850, yaw=180, ring="road", hwCap=31.5, note="tunnel")
R.feat("Hoop", x=3344, z=1530, yaw=180, ring="wall", side=-1, note="east wall")
ROUTES.append(R)

# ----------------------------------------------------------------------------------------------------
# 4. UPTOWN: Uptown streets among the towers, the Skyway flyover, the Coast north wall and the
#    interchange loop, the ring east wall and north wall (ridden the other way). 1 lap.
#    Grid in Uptown North street's eastbound lanes behind the line (tracks2: was on the grass north of it).
# ----------------------------------------------------------------------------------------------------
R = Route("CityUptown", "UPTOWN", order=8, laps=1,
          note="Uptown streets, the Skyway, the Coast north wall and interchange loop, the ring east and north walls")
R.grid_lanes((6.5, 19.5))
R.via(640, -760)
R.cp(640, -700, 50, yaw=180, name="avenue 1")
R.via(640, -420)
R.cp(700, -420, 50, yaw=-90, name="cross street")
R.via(900, -420)
R.cp(900, -480, 70, yaw=0, name="grand avenue")
R.via(900, -760)
R.cp(960, -760, 70, yaw=-90, name="uptown north")
R.via(1240, -760)
R.cp(1340, -760, 44, yaw=-90, name="skyway", yhint=4.4, fit=False)
for nm in ["SK60", "SK55", "SK50", "SK45"]:
    R.via(None, None, node=nm)
R.cp(2040, -720, 44, yaw=yaw_of(2069 - 2011, -715 + 725), name="skyway top", yhint=24.4, fit=False)
for nm in ["SK35", "SK25", "SK18", "SK12"]:
    R.via(None, None, node=nm)
R.cp(2903, -307, 44, yaw=yaw_of(2917 - 2886, -281 + 332), name="skyway down", yhint=8.4, fit=False)
for nm in ["SK05", "SK03", "SK02"]:
    R.via(None, None, node=nm)
R.via(2960, -110)
R.cp(2860, -110, 76, yaw=90, name="coast north")
R.cp(2205, -110, 76, yaw=90, name="north wall out")
R.via(2120, -165)
loop_cps(R, "InterchangeLoop", before=26.0, after=40.0, rs_back=90.0)
R.cp(1800, -160, 34, yaw=yaw_of(1764 - 1890, -140 + 219), name="loop slip")
R.via(1700, -110)
R.via(1550, -110)
R.cp(1550, -180, 76, yaw=0, name="ring east")
R.cp(1545.7, -790, 76, yaw=8.2, name="east wall out", rs=(1550, -700, 0))
ring_arc(R, "NE", [67.5, 45, 22.5], reverse=True, cp_at=(45,), name="NE corner")
R.cp(1145, -1150, 76, yaw=92, name="north straight", rs=(1095, -1150, 90))
R.via(360, -1150)
R.cp(360, -1090, 70, yaw=180, name="north road")
R.via(360, -760)
R.cp(420, -760, 70, yaw=-90, name="uptown north west")
R.cp(600, -760, 70, yaw=-90, name="start / finish")
R.feat("Hoop", x=2490, z=-154, yaw=90, ring="wall", side=1, note="coast north wall")
R.feat("Hoop", x=1506, z=-475, yaw=0, ring="wall", side=-1, note="ring east wall")
R.feat("Hoop", x=845, z=-1106, yaw=90, ring="wall", side=-1, note="ring north wall")
R.feat("Boost", x=1614, z=-760, yaw=-90, size=(14, 0.12, 26), yhint=24.4, note="Skyway (on the flat top, past the climb)")
R.feat("Hoop", x=2300, z=-660, yaw=yaw_of(2272 - 2329, -668 + 652), ring="road", yhint=24.4, note="Skyway")
R.feat("Boost", x=900, z=-600, yaw=0, size=(14, 0.12, 26), note="Grand Avenue")
R.feat("Hoop", x=360, z=-900, yaw=180, ring="road", note="North road")
ROUTES.append(R)

# ----------------------------------------------------------------------------------------------------
# 5. INDUSTRY: the rail service road, the industrial yard loop, under the ring overpass, over it, the
#    ring west wall, the ravine jump (forced, float zone) and the desert detour. 1 lap.
#    Grid on the service road's two lanes behind the line (tracks2: was in the yard west strip).
# ----------------------------------------------------------------------------------------------------
R = Route("CityIndustry", "INDUSTRY", order=10, laps=1,
          note="rail service road, the yard loop, the ring overpass and west wall, the ravine jump, the desert detour")
R.grid_lanes((-7, 7))
R.via(-520, -900)
R.cp(-470, -900, 30, yaw=-90, name="yard gate")
loop_cps(R, "IndustrialLoop", before=26.0, after=46.0)
R.via(-300, -880)
R.cp(-288, -950, 36, yaw=0, name="yard east", fit=False, arch_cap=8)  # a 16-wide strip between the yard and a bank
R.via(-290, -1062)
R.cp(-330, -1064, 40, yaw=90, name="yard north", rs=(-420, -1060, 90))
R.via(-520, -1064)
R.cp(-520, -1080, 40, yaw=0, name="service road")
R.via(-520, -1290)
R.cp(-460, -1290, 40, yaw=-90, name="rail yard")
R.via(-100, -1290)
R.cp(-100, -1240, 40, yaw=180, name="service south")
R.via(-100, -1150)
R.cp(-160, -1150, 76, yaw=90, name="ring north", rs=(-185, -1150, 90))
R.via(-300, -1150)
R.via(-400, -1150)
R.cp(-530, -1150, 76, yaw=90, name="overpass top", yhint=24.4)
R.via(-660, -1150)  # down the overpass's west ramp (the route line follows it)
R.via(-740, -1150)
ring_arc(R, "NW", [90, 67.5, 45, 22.5], reverse=True, cp_at=(45,), name="NW corner")
R.cp(-1250, -745, 76, yaw=178, name="west wall in", rs=(-1250, -700, 180))
R.cp(-1250, -195, 76, yaw=180, name="west wall out")
R.via(-1250, -110)
R.cp(-1190, -110, 52, yaw=-90, name="west road")
R.via(-1060, -110)
R.cp(-1060, -55, 40, yaw=180, name="ravine road")
R.cp(-1060, 145, 34, yaw=180, name="ravine jump", air=True, arch_none=True, rs=(-1060, 300))
R.cp(-1060, 285, 40, yaw=180, name="ravine landing")
R.via(-1060, 450)
R.cp(-1000, 450, 40, yaw=-90, name="detour")
R.via(-850, 450)
R.cp(-850, 390, 40, yaw=0, name="detour north")
R.cp(-850, 0, 40, yaw=0, name="detour mid")
R.via(-850, -110)
R.cp(-790, -110, 52, yaw=-90, name="west road east")
R.via(-520, -110)
R.cp(-520, -170, 40, yaw=0, name="service road north")
R.cp(-520, -700, 40, yaw=0, name="start / finish")
R.feat("Float", x=-1060, z=145, yaw=180, size=(36, 34, 100), y=10.0, lift=0, note="ravine")
R.feat("Hoop", x=-1060, z=150, yaw=180, ring="air", r=19, y=20.0, note="ravine")
R.feat("Hoop", x=-1206, z=-470, yaw=180, ring="wall", side=-1, note="ring west wall")
R.feat("Boost", x=-520, z=-450, yaw=0, size=(14, 0.12, 26), note="service road")
R.feat("Boost", x=-1060, z=-15, yaw=180, size=(14, 0.12, 26), note="ravine run-up")
R.feat("Hoop", x=-530, z=-1150, yaw=90, ring="road", yhint=24.4, note="overpass")
R.feat("Boost", x=-850, z=200, yaw=0, size=(14, 0.12, 26), note="detour")
ROUTES.append(R)

# ----------------------------------------------------------------------------------------------------
# 6. STUNT PARK: the park 360 loop and run-out kicker, the half-pipe run, the wall-ride tube, the mega
#    ramp (forced, float zone). 1 lap. Start / finish in the park corridor heading north (tracks2: was on
#    the park north strip, its grid off the route), the grid in the corridor behind it.
# ----------------------------------------------------------------------------------------------------
R = Route("CityPark", "STUNT PARK", order=12, laps=1,
          note="the Stunt Park: the half-pipe, the mega ramp, the wall-ride tube, the 360 loop and its kicker")
R.grid_lanes((-6, 6))
R.via(1278, -25)
R.via(1330, -25)
R.cp(1360, 15, 100, yaw=180, name="half-pipe in", fit=False, arch_cap=19)  # the box spans both walls, the arch the floor
R.cp(1360, 590, 100, yaw=180, name="half-pipe out", fit=False, arch_cap=19)
R.via(1300, 625)
R.cp(1180, 622, 34, yaw=90, name="park south")
R.via(1060, 650)
R.cp(900, 720, 60, yaw=yaw_of(-160, 70), name="boulevard")
R.via(850, 780)
R.cp(850, 930, 50, yaw=180, name="south plaza")
R.via(830, 972)
R.via(790, 982)
R.cp(760, 945, 50, yaw=0, name="mega ramp in", rs=(760, 965, 0))
R.cp(760, 805, 50, yaw=0, name="mega jump", air=True, arch_none=True, rs=(760, 650, 0))
R.cp(760, 650, 50, yaw=0, name="mega landing")
R.cp(740, 505, 66, yaw=0, name="tube in", h=66, style="Hoop")
R.cp(740, 155, 66, yaw=0, name="tube out", h=66, style="Hoop")
R.via(760, 95)
R.cp(900, 88, 60, yaw=-90, name="boulevard north")
R.via(1040, 92)
loop_cps(R, "ParkLoop", before=60.0, after=80.0)
R.cp(1160, 486, 46, yaw=180, name="loop kicker", air=True, rs=(1160, 560, 0))
R.via(1175, 560)
R.via(1225, 580)
R.cp(1270, 480, 60, yaw=0, name="corridor")
R.cp(1275, 250, 50, yaw=0, name="corridor mid")
R.cp(1277, 20, 50, yaw=0, name="start / finish")
R.feat("Float", x=760, z=805, yaw=0, size=(52, 40, 76), y=14.0, lift=0, note="mega ramp gap")
R.feat("Float", x=1160, z=525, yaw=180, size=(46, 30, 74), y0=3, lift=0, note="loop kicker landing")
R.feat("Hoop", x=760, z=805, yaw=0, ring="air", r=27, y=36.0, note="mega ramp gap")
R.feat("Hoop", x=1330, z=200, yaw=180, ring="wall", side=1, note="half-pipe west wall")
R.feat("Hoop", x=1390, z=400, yaw=180, ring="wall", side=-1, note="half-pipe east wall")
R.feat("Hoop", x=740, z=330, yaw=0, ring="air", r=31, h=0, y=34.4, note="tube (lines the bore)")
R.feat("Hoop", x=1160, z=530, yaw=180, ring="road", hwCap=23, note="loop kicker")
R.feat("Boost", x=1275, z=360, yaw=0, size=(14, 0.12, 26), note="corridor")
R.feat("Boost", x=1000, z=680, yaw=yaw_of(-160, 70), size=(14, 0.12, 26), note="park south")
ROUTES.append(R)

# ----------------------------------------------------------------------------------------------------
# 7. VIADUCT: the Beach road, the ring SW corner and bridge, the Coast north-west run, the Western
#    Viaduct run (loop, two skirt wall rides, the creek jump under the deck), the west beach and the
#    suburb streets. 1 lap. Grid on the Beach road's two lanes behind the line (tracks2: was on the verge).
# ----------------------------------------------------------------------------------------------------
R = Route("CityViaduct", "VIADUCT", order=14, laps=1,
          note="the ring bridge, the Western Viaduct run (loop, skirt walls, creek jump), the west beach, the suburbs")
R.grid_lanes((-9, 9))
R.via(-160, 1050)
R.cp(-220, 1050, 76, yaw=90, name="ring south")
ring_arc(R, "SW", [0, 22.5, 45, 67.5], cp_at=(45,), name="SW corner")
R.cp(-1250, 560, 76, yaw=0, name="west straight")
R.cp(-1250, 330, 76, yaw=0, name="bridge in")
R.cp(-1250, -30, 76, yaw=0, name="bridge out")
R.via(-1250, -110)
R.cp(-1330, -110, 76, yaw=90, name="coast north-west")
R.via(-1700, -110)
p = math.radians(22.5)
R.via(-1700 - 300 * math.sin(p), 190 - 300 * math.cos(p))
R.cp(-1700 - 300 * math.sin(math.radians(45)), 190 - 300 * math.cos(math.radians(45)), 76, yaw=135, name="coast NW corner")
p = math.radians(67.5)
R.via(-1700 - 300 * math.sin(p), 190 - 300 * math.cos(p))
R.via(-2000, 190)
R.via(-2040, 205)
R.cp(-2070, 252, 34, yaw=yaw_of(-60, 95), name="viaduct run")
loop_cps(R, "ViaductLoop", before=26.0, after=50.0, rs_back=50.0)
R.via(-2134, 430)
R.via(-2075, 530)
R.cp(-2088, 545, 60, yaw=180, name="skirt wall north", fit=False)
R.via(-2075, 780)
R.cp(-2055, 807, 30, yaw=yaw_of(75, 100), name="causeway", fit=False)
R.via(-2008, 848)
R.via(-2000, 880)
R.via(-2000, 934, gap=True)
R.via(-2000, 978, gap=True)
R.cp(-2000, 1090, 30, yaw=180, name="creek landing", fit=False)
R.via(-2000, 1225)
R.via(-2005, 1250)
R.cp(-2045, 1290, 30, yaw=yaw_of(-40, 40), name="causeway out", fit=False)
R.via(-2075, 1325)
R.cp(-2088, 1340, 60, yaw=180, name="skirt wall south", fit=False)
R.via(-2075, 1575)
R.cp(-2050, 1720, 50, yaw=yaw_of(35, 220), name="back on", fit=False)
R.via(-2040, 1795)
R.via(-2000, 1850)
R.cp(-1700 - 300 * math.cos(math.radians(45)), 1850 + 300 * math.sin(math.radians(45)), 76, yaw=-135, name="coast SW corner")
R.via(-1700, 2150)
R.cp(-1300, cz(-1300), 76, yaw=coast_yaw_east(-1300), name="west beach")
R.via(-900, cz(-900))
R.cp(-900, 2140, 56, yaw=0, name="pine", fit_cap=34)
R.via(-900, 1800)
R.cp(-840, 1800, 50, yaw=-90, name="oak", fit_cap=30)
R.via(-650, 1800)
R.cp(-650, 1740, 56, yaw=0, name="birch", fit_cap=34)
R.via(-650, 1550)
R.cp(-590, 1550, 56, yaw=-90, name="maple", fit_cap=34)
R.via(-160, 1550)
R.cp(-160, 1420, 52, yaw=0, name="start / finish")
R.feat("Hoop", x=-2049, z=655, yaw=180, ring="wall", side=-1, note="skirt wall north")
R.feat("Hoop", x=-2049, z=1450, yaw=180, ring="wall", side=-1, note="skirt wall south")
R.feat("Float", x=-2000, z=956, yaw=180, size=(30, 18, 64), y=7.0, lift=0, note="creek jump (under the viaduct deck)")
R.feat("Boost", x=-2000, z=888, yaw=180, size=(14, 0.12, 20), note="causeway, before the creek jump (ends before the kicker)")
R.feat("Boost", x=-1500, z=-110, yaw=90, size=(16, 0.12, 30), note="coast north-west")
R.feat("Boost", x=-1500, z=cz(-1500), yaw=coast_yaw_east(-1500), size=(16, 0.12, 30), note="west beach")
R.feat("Hoop", x=-1250, z=150, yaw=0, ring="road", note="bridge")
R.feat("Hoop", x=-900, z=1950, yaw=0, ring="road", note="Pine")
ROUTES.append(R)
