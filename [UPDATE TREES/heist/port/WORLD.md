# WORLD porting record (heist copy) — DO NOT PORT

**DO NOT PORT ANY OF THIS TO THE LIVE GAME.** User, 2026-11-06, twice: "do NOT port to live game ever yet". This is only
a record for the day the user asks in their own words. Nothing here has been run anywhere but `[UPDATE TREES\heist.rbxl`.

## What it is
Everything 3D for the missions: talk-spot dressing (props, four walk-in rooms opened in solid shops), the high spots
(lighthouse landing deck, penthouse helipad, forest fire tower, the Sky Deck, NOVA's cloud-ring platform) and five sky
courses, all under `workspace.Map.Missions` (one Model per group), plus the data file `Shared/Missions/Places` that
everyone reads. Built by a re-runnable builder from data; no scripts run in the game.

## Files
| file | what |
|---|---|
| `src/ReplicatedStorage/Shared/Missions/Places.luau` | ModuleScript, data only: `Spots` (16: the 15 people + THE BOSS; v4: ROSA, MARV and MARGO stand outside, `inside = false`; v6: SAL and THEO too), `Courses` (5; v5: `pads` on course_skyline and course_cloudring; v7: `pads` on course_firstflight, course_harbour and course_yard too, and `approach` on course_skyline = where its ping goes first), `Climbs` (v5: climb_nova, armed during meetnova; v7: climb_boss (meetboss) and climb_iris (delivery)), `Zones` (5: + `zone_home`). Pushed with tools/push.lua. |
| `tools/build_world.lua` | builder: `({ mode = "dry" | "apply" | "undo", only = { groups } })`. Records `WorldId` / `WorldSig` on every instance, keeps hand edits, undo waypoints round apply / undo. |
| `tools/world_data.lua` | everything the builder makes, as data (decks, rooms, props, map changes, course pads for the sim). v5: the three sky runs' decks are built from Places' checkpoint pads (`runPads`), so it needs Places v5 (it stops with a message on an older one). |
| `tools/world_reach.lua` | reach sim: every course hop flown with the real FLY / jump / tilt numbers (stock car); v3: three techniques (A stopped, B full throttle, C rolling at 20) and the FlyFloor rule (opts.noFloor = the old rule); v4: a course's `tokens` (opts.courses) get the closest pass of every flight (`result.near`), for tokens on a hop's arc. |
| `tools/world_pad_check.lua` | read-only: every checkpoint pad in Places tried the way MissionService puts a car on it after a fall (its five spots), with VehicleService's own blockedAt / covered (read from the script's source, run on stand-ins), the floor under each, the nearest person, any of our props on it. |
| `tools/world_check.lua` | code checks: clearances, deck rays, foot paths, z-fighting, roads. |
| `tools/world_boss_shots.lua` | read-only: the talk camera's real lenses (TalkController.planShots) at a spot, then a ray grid through each picture sorted into sky / building / city / ground / water / deck / prop: what stands behind a person. |
| `tools/world_spot_check.lua` | read-only: a CANDIDATE spot before it goes into Places: floor and flatness, room round the person, road edge, a walk and a drive to them (PathfindingService; a drive that crosses the tuning shop's GarageZone pad is flagged), and TALK's shot cases (the real planShots) with the cases where you can't stand left out. |
| `tools/world_doors.lua` | read-only: every door of the buildings people stand in (or stood in), from both sides: doorway, 6 out, 6 in, anything hanging over the opening, the steps, a walk through. Every part counts (no-query too); the building's own parts are listed apart. |

## How to build it in a place (when the user asks)
1. Push `Shared/Missions/Places` (tools/push.lua).
2. Load the Toolbox props into `ServerStorage.ToolboxProps` (names below; `game:GetObjects("rbxassetid://id")`, strip
   scripts / sounds / values; each Model gets attributes `AssetId`, `Creator`, `Tris`). The heist place has them already.
3. `build_world.lua { mode = "dry" }`, read it, then `{ mode = "apply" }`. Run `world_check.lua` and `world_reach.lua`.
4. `{ mode = "undo" }` removes everything it built and puts the shop parts back exactly (WorldWas).

## Existing map parts it CHANGES (recorded in attribute `WorldWas`, restored by undo)
| part | change |
|---|---|
| `Map.Coast.Pier.PierCafe.Body` | bottom raised 9 (ground floor becomes THEO's room) |
| `Map.Coast.Pier.PierCafe.ShopWindow` | cut to the left of the 6-wide door (a new pane on the right) |
| `Map.Coast.Harbour.FishMarket.Body` | bottom raised 9.05 (MARV's room) |
| `Map.Coast.Harbour.FishMarket.Glass` (the 47 x 17 quay-side pane) | cut to the left of the door (new right pane + a pane over the door) |
| `Map.Suburbs.CornerShop.CornerShop.Body` | bottom raised 9 (SAL's room) |
| `Map.Suburbs.CornerShop.CornerShop.ShopWindow` | cut round the door |
| `Map.Venue.Showroom.Body` | cut to its west 55 (two new blocks fill the rest round MARGO's 40 x 40 x 12 room) |
| `Map.Venue.Showroom.ShopWindow` | cut round the 8-wide door |
New walls stand exactly in the old faces with the same material and colour, so each building looks the same from
outside except the door. **The room walls (and the Showroom's two new glass blocks + front / back walls) are parented
INSIDE the building's model** (item `parent` in world_data), not under Map.Missions: the wall ride's facade test
(AChassis/WallRide `solidFrom`) casts rays that see only the RideWall building, and with the walls outside it would have
read the ground floor as hollow and raised every quarter-pipe on these 4 buildings. Checked after the move: every
stored ride face of the 4 buildings is hit on 4-5 of 5 columns on every row 2 .. 19.5 (RowCover 0.5), i.e. solid from
the ground as before (the 5th column misses only where it passes through a door). They carry `WorldId` / `WorldSig`
like everything else, so the builder finds, updates and undoes them there. A map rebuild (build\map) would bring the
solid bodies back and drop these walls: re-run the builder after it.

## What is where (groups under `workspace.Map.Missions`)
| group | parts | streaming | what |
|---|---|---|---|
| spot_tuning | 29 | Default | ROSA's tool chest, since v4 outside: back to the TuningShop's front wall, 7 north of her on the apron (the hall inside is as it was) |
| spot_piercafe | 13 | Default | room walls (door 6 x 7 under the canopy), floor (wood), ceiling light, split window, cafe counter (stays in the room since v6; THEO on the pier head) |
| spot_fishmarket | 15 | Default | room walls, floor, light, split quay pane, cafe counter (stays in the room since v4) + fish crate stack (coordinator swap, was the 14k-tri fish stall; since v4 outside beside MARV) |
| spot_cornershop | 13 | Default | room walls (door 6 x 7 under the canopy), floor, light, split window, counter (stays in the room since v6; SAL on the grass in front) |
| spot_showroom | 52 | Default | 2 glass blocks + front / back walls (door 8 x 7 under the canopy), white linings, floor, light, split window, reception desk (stays in the room since v4; MARGO on the plaza) |
| spot_alley | 22 | Default | club entrance frame (x0.55) on the middle club's alley face + velvet rope |
| spot_parking | 6 | Default | valet podium on the garage top deck |
| spot_park | 10 | Default | easel in the gazebo |
| spot_yard | 1 | Default | work station (x0.38) south of the gantry |
| spot_stuntpark | 9 | Default | three cones |
| spot_ravine | 4 | Default | timber lookout deck + low rail on the ravine's south rim |
| struct_lighthouse | 8 | Default | v7: 60 x 44 landing deck at the gallery (top 49.7, x 2970 .. 3030: 20 further east than v6's 40 x 44, so HARBOUR's last hop lands on it) + 2 struts (moves with the lighthouse's streaming) |
| struct_penthouse | 7 | Default | helipad (28, cyan base, white ring, H) on Uptown K's roof (244.26) |
| struct_overlook | 14 | Persistent | fire tower on the forest mound south of the ravine, deck top 100 |
| struct_skydeck | 57 | Persistent | the SKY DECK 90 x 70, top 300, at (585, -238) + SKYE's desk + THE BOSS's glass podium (x0.8, 2.5 in front of his spot on the east edge) |
| course_firstflight | 25 | Default | v7: a 24-wide 12-deg ramp onto P1 + 4 decks (60 x 28, tops 7 / 13 / 19 / 25) zigzagging south of the Home lot |
| course_skyline | 66 | Persistent | v5: 11 floating pieces (88 x 44, S1 120 x 44, 13.0 up each) in a hexagonal spiral from Downtown I's east wing (144.31) to the Sky Deck |
| course_harbour | 30 | Persistent | v7: 5 decks (88 x 44, H5 88 x 28, tops 8.87 .. 41.53, 8.2 up each) on a hexagon round the lighthouse, never over the jetty |
| course_cloudring | 18 | Persistent | v5: NOVA's platform N (88 x 56, top 150) and checkpoint decks F1 / F2 (48 x 48, 150) under the ring line |
| climb_nova | 61 | Persistent | v5: a ramp onto P1 and 10 floating decks (88 x 44, 13.6 up each) in a hexagonal spiral up to N (replaces the 4 access pads) |
| course_yard | 24 | Default | v7: 4 steel decks: S (80 x 36, top 30) south of the gantry, the 20-wide catwalk on the gantry (46.5), E3 (36 x 36, 35) beside the container stack, T3 (44 x 50, 23.4) on the north tank (the v6 crane landing is gone; W3 / W2 / W1 are roof pads, nothing built) |
Total **484 parts** (v7, 2026-11-06; 460 under Map.Missions + 24 room walls inside the four buildings; 33 MeshParts, all in props), **~13.3k triangles** (v5 was 495 parts / ~13.4k: v7's three courses have 79 box parts, v5's 91; v4 was 429 parts / ~12.6k after the coordinator's fish stall swap and THE BOSS's podium; before that 431 parts / ~25.1k, 14.2k of them the stall), CastShadow on
86 (deck bodies so a player under one sees where it is, room walls so the buildings' shadows stay whole, showroom
blocks, tower legs, big prop parts; every small / flat visual part off), **4 PointLights** (the rooms, Shadows off),
0 SurfaceGuis, 0 Neon, CanTouch off on all, CanQuery off on every purely visual part (rims, edge lines, pad markings,
glass, ceiling panels). Edit-mode build: dry 0.10-0.12 s, apply 0.12-0.17 s.

**Streaming:** StreamingEnabled is on (target 1400, min 256). Free-floating sky pieces are `Persistent` (246 parts in v7, 264 in v5:
skyline, harbour, cloud ring, the climb to NOVA, the Sky Deck, the fire tower): they are where the player is heading, seen from far, few
parts. Anything sitting on an existing building (helipad, lighthouse deck, catwalk, rooms, props) streams by default
with the map, so it never floats alone where its building has streamed out.

## Who stands inside (Places v4 and v6, 2026-11-06, the user after visiting each person)
Nobody since v6 (the user: "for the 2nd guy you talk to make him outside", "put the guy at the pier outside too"):
SAL on the grass in front of the CornerShop (-196, -0.19, 1526.5) facing the Maple / Beach road junction, THEO on the
pier head in front of the PierCafe (600, 6.0, 2726) facing down the pier; both rooms stay furnished, nobody behind the
counters. v4: outside, on flat open ground by the front: ROSA (TuningShop apron,
12 out from the front wall, 18 north of the bay, 28 from the GarageZone pad: never inside, a car in the bay opens the
garage), MARV (the promenade at the FishMarket's east end), MARGO (the Venue plaza 21 in front of the Showroom), plus
everyone who was always outside. KENJI unchanged on the garage's open top deck. The FishMarket and Showroom rooms stay
as built (counter / desk inside, nobody behind them); the TuningShop hall is back as it was (the chest went out with
ROSA). The doors under a shop canopy (PierCafe, CornerShop, Showroom) are 7 tall since the doors pass, so the canopy's
edge (7.3 .. 7.9 over the floor) sits over the door, not across it.

## Toolbox props (`ServerStorage.ToolboxProps`), all verified creators, no scripts (checked after loading too)
| name | asset id | creator | triangles | used at |
|---|---|---|---|---|
| ToolChest | 5139314713 | Xorycs | 506 | ROSA |
| CafeCounter | 1292953376 | TonyyLewinsky | 48 | THEO, SAL, MARV |
| FishStall | 109603342542391 | YuvoNet | 14,242 | (loaded, unused since the coordinator's swap: too heavy) |
| FishCrates | 100881692181403 | ninyo0403 | 1,472 | MARV (one MeshPart: two crates of fish on a pallet, beside the counter) |
| ClubDoor | 118947789549554 | Piter_170509 | 252 | DEX |
| VelvetRope | 98939672055748 | Dahyun2143222 | 564 | DEX |
| ValetPodium | 2304963350 | DrJoseph_A | 116 | KENJI |
| ReceptionDesk | 71658875615003 | itreallydifficult | 468 | MARGO, SKYE |
| Easel | 5236133453 | cruelescent | 120 | JUNO |
| Workbench | 80401153482417 | planet26 | 1,386 | BIG RAY |
| TrafficCone | 8952512774 | TheDiamondjordan | 1,256 x3 | VIX |
| FrontDesk | 463576952 | EvilN0things | 70 | (loaded, unused) |
| GlassPodium | 4063003185 ("Political Stand") | TimothyTEA1912 | 228 | THE BOSS (x0.8: 1.6 x 3.3 x 1.6; frosted Ice column and reading plate, metal ribs, diamond-plate foot; 12 Parts, nothing else inside) |

## Checkpoint pads (Places v5, 2026-11-06: falling off a sky run sends you back)
The user: "for the platform after the scientist up is way too hard -> the rings too if you fall off it should teleport
you back too". Pads: `{ cf = the top's centre (Y = the top) looking along the way on, size = (w across, 0, l along) }`
(+ id / ground / roof / builtBy / after, which MissionService drops). MissionService (MISSION's) keeps the furthest
pad stood on as the checkpoint, sets FlyFloor = its top, and on a fall fades the screen and puts the car on it.
| run | pads (in order) |
|---|---|
| `Climbs.climb_nova` (meetnova) | Start (ground by the ramp's foot, never a checkpoint), P1 .. P10 (88 x 44, tops 13.82 .. 136.38), N |
| `Courses.course_skyline` | I's east wing (the roof, 40.25 x 67, 144.31), S1 (120 x 44) .. S11 (88 x 44, tops 157.46 .. 287.04), the Sky Deck |
| `Courses.course_cloudring` | N (88 x 56, 150), F1, F2 (48 x 48, 150; after rings 3 / 6) |
| `Courses.course_firstflight` (v7) | Start (ground, the grass at the ramp's foot), P1 .. P4 (60 x 28, tops 7 / 13 / 19 / 25) |
| `Courses.course_harbour` (v7) | Jetty (ground), H1 .. H5 (88 x 44, H5 88 x 28, tops 8.87 .. 41.53), Deck (IRIS's, 60 x 44, 49.7, built by struct_lighthouse) |
| `Courses.course_yard` (v7) | Start (ground, the yard floor west of W3), W3 (roof, 40 x 40, 23.2), S (80 x 36, 30), Catwalk (20 x 164, 46.5), E3 (36 x 36, 35), W2 (roof, 20 x 92), W1 (roof, 92 x 20), T3 (44 x 50, 23.4) |
| `Climbs.climb_boss` (v7, meetboss) | Plaza (ground, (404, 0.8, 200), the foot of tower I's east face), then SKYLINE's pads |
| `Climbs.climb_iris` (v7, delivery) | Shore (ground, (2990, -0.2, 2272)), Jetty (roof, (2990, 0.7, 2470), 24 x 90), IRIS's deck |
`ground` = the map surface a run starts from (never a checkpoint, never arms), `roof` = a map surface that is a real pad
(nothing built), `style` / `thick` = how world_data builds a deck (steel = DiamondPlate). The three v7 courses' tokens
are in any order (Rules.Fall.AnyOrder: the checkpoint is the last pad stood on).
Every pad's centre: VehicleService's own spawn guard clear, open to the sky, the floor ray on its top, 10+ from every
person (tools/world_pad_check.lua). Every hop of the climb and of SKYLINE: A, B and C with 4.2+ studs to spare under the
FlyFloor rule (tools/world_reach.lua); v7's three courses 4.0+ (FIRST FLIGHT 5.2+, HARBOUR 4.0+, CRUSHER 4.1+). Not
flown: CRUSHER's first stretch, the wall ride up W3 (driven; A's straight climb passes at 6.1); climb_iris's jetty ->
deck straight up is A only (B / C hit the deck's side). The Arcade FlyFloor hook and the respawn are MISSION's (its
port record).
**F1 / F2 count only once stood on, and on CLOUD RINGS nothing makes a player land (FLY never runs out).**

## Hooks into existing scripts
None. WORLD adds no scripts and changes no script. MISSION / TALK read `Places` at runtime.
