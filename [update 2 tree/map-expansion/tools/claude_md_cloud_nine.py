"""CLAUDE.md + HANDOVER.md + NOTES.md: CLOUD NINE, the sky city, phase 1 (2026-11-22 10:58-11:2xZ). Run once."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
TEXT = (
    "CLOUD NINE, THE SKY CITY, STANDS (PHASE 1: THE PLACE) (2026-11-22 10:58-11:2xZ, window `instance:c4r-f2c`, one "
    "lock take; code by two OPUS subagents, `contracts\\U1_sky_frame.md` (high effort) and `U2_sky_rock.md` (max: 3D "
    "design), reports `reports\\U1.md` / `U2.md`; NOT published). THE USER (11-21): \"lets have one of the cities in "
    "the sky or part of the city in the sky\"; \"Its own floating city\"; on the picture `sky_city_plan.png` (11-22) "
    "they chose \"420 up\", \"One rising turn round it\", \"A floating rock island\", the name \"CLOUD NINE\", and for "
    "the junction on the old Coast highway \"Exit and merge lanes\". Region \"sky\" (`layouts\\sky.lua`: root MXSky, "
    "grid tag SK, district CloudNine). WHAT STANDS: `Map.Roads.MXSky` (21 chains, 1,078 parts): the SKY ROAD leaves "
    "the Coast highway's south side at node C133 (2020, 0, 2225) by an exit and a merge lane (46 long: the road "
    "module's cap on the Coast's 60-stud edges; 57 slip sides in all), level over the beach and the sea on piers "
    "along x 2,000 with a 36-wide spur at z 3,300 to the landing islet, a left bend of radius 400, then ONE CLOCKWISE "
    "TURN of radius 760 round the city (the city on the car's right) climbing 8.65 % to y 420, a level right turn of "
    "radius 86 through the rim's north notch, landing at (2000, 4300); from C133 to the streets 6,766 studs = 56 s "
    "at the stock 120 studs/s. The city: a 52-wide ring boulevard inside the rim, avenues x 1,760 / 2,000 / 2,240, "
    "streets z 4,560 / 4,820 (12 blocks), 15 light poles at 4 junctions, 8 stop signs, 346 sidewalk parts, `FillSK` = "
    "47 buildings (6,103 parts; style \"sky\": pale stone, gold-ochre trim, at most 120 tall), a 60 x 60 lot kept for "
    "the parachute shop (x 2,046 .. 2,106, z 4,660 .. 4,720). `Map.MXLand.SkyRock` (`30_skyrock.lua`, 293 parts + 39 "
    "clouds): the top slab (an oval 1,240 x 1,000 at y 419.8, 82 parts), a stone parapet round the rim (50 pieces; "
    "open at the north notch and the runway's mouth), the rock under it (93 big blocks and wedges in five strata of "
    "Slate and Basalt down to a point at y 160), THE JUMP RUNWAY off the south rim from (2000, 5100) to (2000, "
    "5400) at y 420.4 with no wall across its end, THE LANDING ISLET at sea level (centre (2260, 3300), radius 110, "
    "a red and white target), 16 lit strips under the rim, 18 cables from the turn up to the rock, 39 copies of "
    "`ServerStorage.MXKit.Cloud` (the user's Creator Store 71885479) scaled 91 .. 230 across, not solid. THE OLD "
    "BEACH: 45 boardwalk pieces (330 studs), the umbrellas at (1968, 2333) and (2003, 2332), a bench and 2 Coast "
    "barrier pieces are in `ServerStorage.MXRemoved.SkyBeds` (`10_clear` \"undo\" puts them back); the hut, the palm "
    "and the other umbrellas stay. SCRIPTS (read back to `src\\`; before: "
    "`backups\\2026-11-21-map-expansion-stage1\\pre_sky\\`): `Shared/RoadNetwork` 235,256 bytes (block MX SKY: 150 "
    "nodes, 21 chains, every one `traffic = false`: NO AI CARS on the sky road or in the city), `UI/MapData` 76,582, "
    "`UI/MinimapPOI` 25,502 (CLOUD NINE), `UI/MapRoadNames` 17,528 (Sky Road). Builders changed for a deck with no "
    "terrain under it (marked `contract U1`; the four regions that stand come out the same, proved offline): "
    "`10_clear` (`W.BedProps`), `45_signals`, `50_sidewalks` (a ring street's mitred sidewalks), `57_fill` (ground "
    "from `W.height`, the style, buildings along a ring), `80_ridewalls` (+ FillSK). CHECKS IN THE PLACE: the "
    "planner 2,565 cars, 88 tours, 0 dropped (as before); the rock builder's own checks all ok (slab level at 200 "
    "points, no gap at 2,400 rays, no faces in one plane, the rim unbroken, nothing in the road's tube, the runway "
    "flush with the ring's deck at 420.4, the islet joined to the spur, the shell closed); every building clear of "
    "sidewalks, roads and the rim by rays over its footprint (a first check by part boxes wrongly removed 26: the "
    "ring's sidewalks are wedges; the fill was laid again); `90_check` road: 0 off level, the only blocked car boxes "
    "the slip nose at C133; all 24 chain ends reached from Downtown; terrain over a road: the same 39 old points; "
    "breakables 11,274 units; ride walls 2,028 buildings; Studio = disk 295 / 295; within 1,024 of the city's middle "
    "7,810 parts / 83 lights (Downtown 13,146 / 171); Workspace 190,693 parts. NOT DONE (PHASE 2, its own plan): the "
    "parachute shop, bailing out in the air, the free fall on foot through rings, the parachute, the landing and its "
    "mission; quests, a bank or stores up there; AI traffic. NEVER run `60_world` \"traffic\" or `70_border` for "
    "region sky; a sky `75_map` \"undo\" needs the east's \"apply\" after it. NOT SEEN BY ANYONE (Studio's viewport "
    "would not draw: no stills; offline renders of the rock in `stills\\sky_offline\\`) and nothing driven: the last "
    "turn's radius 86 at y 420, the 46-stud exit and merge lanes, the clouds' real look and cost on phones, police and "
    "the helicopter at that height.")

P = os.path.join(ROOT, "CLAUDE.md")
d = open(P, "rb").read()
assert b"CLOUD NINE, THE SKY CITY, STANDS" not in d
ANCHOR = b" (The numbers further down this bullet are the first build"
assert d.count(ANCHOR) == 1
d = d.replace(ANCHOR, b" " + TEXT.encode("ascii") + ANCHOR)
open(P, "wb").write(d)

H = os.path.join(HERE, "HANDOVER.md")
h = open(H, "rb").read().decode("utf-8")
OLDH = "- **11-22 08:1xZ: "
assert h.count(OLDH) == 1
open(H, "wb").write(h.replace(OLDH, "- **11-22 11:2xZ: " + TEXT + "**\n" + OLDH).encode("utf-8"))

N = os.path.join(HERE, "NOTES.md")
n = open(N, "rb").read().decode("utf-8")
open(N, "wb").write((n + "\n## CLOUD NINE STANDS (2026-11-22 10:58-11:2xZ)\n" + TEXT + "\n").encode("utf-8"))
print("written", len(d))
