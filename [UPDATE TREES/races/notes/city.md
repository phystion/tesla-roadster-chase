# city agent notes (races local copy, 2026-11-06)

## What
The 7 GROUND race tracks, routes through the current city (SPEC 4.1 explicit data), pushed into races.rbxl:
`ReplicatedStorage/Shared/Race/Tracks/CityDowntown`, `CityRing`, `CityCoast`, `CityUptown`, `CityIndustry`, `CityPark`,
`CityViaduct` (push tool ok, read back, `pushed\` updated, tabs closed; `RaceTracks.all()` lists all 15 in rotation
order: odd = sky, even = city). Pure data: id, name, kind "Ground", order, laps, allowFly false, `length` (one lap along
the route line; TrackKit takes it instead of the checkpoint polyline), grid (8), checkpoints (cf, size, respawn,
style), features. Built at race time by the sky agent's TrackKit; nothing is placed in the map.

| order | id | name | laps | lap (studs) | race | est. race time stock / mid / maxed | district |
|---|---|---|---|---|---|---|---|
| 2 | CityDowntown | DOWNTOWN | 2 | 3,878 | 7,756 | 2.1 / 1.9 / 1.8 min | downtown grid, plaza |
| 4 | CityRing | RING | 2 | 9,274 | 18,548 | 2.4 / 1.9 / 1.7 min | the ring highway, clockwise |
| 6 | CityCoast | COAST | 2 | 8,648 | 17,296 | 2.6 / 2.3 / 2.0 min | beach, Marina, East Viaduct, Coast east side |
| 8 | CityUptown | UPTOWN | 2 | 7,673 | 15,346 | 2.7 / 2.4 / 2.2 min | Uptown streets, Skyway, Coast north, ring NE |
| 10 | CityIndustry | INDUSTRY | 2 | 6,303 | 12,606 | 2.5 / 2.2 / 2.1 min | rail service road, yard, ring NW, ravine, desert |
| 12 | CityPark | STUNT PARK | 2 | 4,179 | 8,358 | 1.6 / 1.5 / 1.4 min | the Stunt Park |
| 14 | CityViaduct | VIADUCT | 2 | 8,182 | 16,364 | 3.1 / 2.7 / 2.6 min | ring bridge, Western Viaduct run, west beach, suburbs |

(`length` values are the modules'; times from `tools\city_times.py`, a rough speed profile: corners at sqrt(70 x r),
street corners r <= 40, loop tops 55 studs/s, accel 38/50/60 + BOOST share, braking 90; stock top 120, mid 150, maxed
180 studs/s. Real drivers with BOOST and stunts will differ by tens of seconds.)

Per route (existing city features ridden / features added while the race runs / grid):
- **DOWNTOWN**: row 4 west, street A north, the west alley pipe (both walls), street B north, row 1, street C south, the
  east alley pipe, street D, the East boulevard, across the grass into the plaza loop, the plaza run-out kicker, the
  field back to D4. Existing: PlazaLoop (forced: loop-top gate), AlleyWest + AlleyEast pipes (the alley is the line,
  ring-style gates in them), the plaza kicker (forced: air gate). Added: float zone over the kicker's landing, hoops in
  both alleys, on street B, on row 1 and after the kicker, boost pads on row 4 and the loop run-up. Grid: the grass field
  south of the plaza, east of D4, facing west onto row 4.
- **RING**: clockwise round the ring: south wall, the south apron jump, SW corner, the bridge, NW corner, the overpass,
  the north apron jump, north wall, NE corner, east wall, SE corner. Existing: all four inner wall rides (optional,
  hoop on each wall's curve), both apron jumps (forced: air gates), the overpass, the bridge deck. Added: float zones over
  both jump gaps, hoops on the overpass crest and the bridge, boost pads at all four corner exits. Grid: the Stunt Park's
  south plaza east of the park boulevard, out south through the tree gap onto the ring.
- **COAST**: the beach loop (forced), both beach kicker pairs (forced, float zone + hoop over each gap), a jump back over
  the boardwalk rail and the highway barrier (ADDED Ramp on the sand, 32 studs clear of the lanes, + float zone), the
  Marina road, the ring's SE corner (outer carriageway), the East Viaduct, the Coast east side: the tunnel tube (hoop in
  it) and the east wall (hoop on it), the beach highway, down the x 1650 beach access. Boosts: loop run-up, Marina, East
  Viaduct. Grid: the flat sand east of the loop pad (offsets 95-107 from the highway line), facing the loop.
- **UPTOWN**: Uptown avenue 1, the cross street, Grand Avenue, Uptown North, the Skyway (up over the ring's NE corner and
  down to the Coast), the Coast north side with its north wall, the interchange loop (forced), back to RE_E, north up the
  ring's east straight (east wall, ridden northbound), NE corner, west along the north straight (north wall), the North
  road south to Uptown North. Added: hoops on the Coast north wall, the ring east and north walls, the Skyway and the
  North road; boosts on the Skyway and Grand Avenue. Grid: the grass north of Uptown North west of UA3, clear of the
  street trees.
- **INDUSTRY**: the rail service road north, into the yard through its z -900 gate, the yard loop (forced), round the
  north warehouse, the service road under the ring overpass, the rail yard road, onto the ring westbound over the
  overpass, NW corner, the west straight south past the west wall, the West road, the ravine jump (forced: air gate at
  Y 12 over the gap; float zone + hoop over it), the desert detour, the West road east. Added: float + hoop at the
  ravine, hoops on the overpass and the west wall, boosts on the service road, the ravine run-up and the detour. Grid:
  the yard's south-west strip between the power pole and the tank, out through the z -640 gate.
- **STUNT PARK**: the half-pipe run, south and west across the park, round to the mega ramp (forced: air gate; float
  zone + hoop over the gap), the wall-ride tube (a ring lining the bore), the 360 loop (forced), its run-out kicker
  (forced; float zone + hoop over the landing), up the corridor between the loop and the half-pipe. Added: hoops on both
  half-pipe walls, boosts on the north strip, the corridor and the south plaza. Grid: the park's north strip, facing east.
- **VIADUCT**: the Beach road north, the ring south straight west, SW corner, the bridge, the Coast's north-west run, the
  Western Viaduct run (slip road off, the viaduct loop (forced), skirt wall north, the causeway under the deck, the creek
  jump (forced by the creek: no slab across the gap; float zone under the deck), the causeway out, skirt wall south, slip
  road back on), the SW corner, the west beach highway, Pine, Oak, Birch, Maple. Added: hoops on both skirt walls, the
  bridge and Pine; boosts on the causeway (before the creek jump), the Coast north-west run and the west beach. Grid: the
  verge east of the Beach road, facing north.

## Design rules used
- Checkpoints after every turn and before / after every feature; gates set on wall stretches would miss a rider on the
  wall (lateral 33-55), so gates sit before / after them (clear of the barrier flares) and the walls carry hoops.
- **Forced stunts**: loops by a gate at the loop's top (cf on the top piece's inner face, UpVector pointing down into the
  loop, style Hoop: only a car riding the loop crosses it); jumps a car could drive round (kickers on plazas / sand /
  aprons, the ravine, the mega ramp) by an air gate whose box starts 4.5 over the ground (BoxBelow 4, cf 8.5 up: a car
  rolling past has its chassis at ~1.85-2.5 and doesn't count; one in the air does); the creek jump needs none (no slab
  across). Wall rides stay optional (hoops reward them) except the alley pipes and the Coast tunnel, which are the line.
- **Gate widths** fitted to the drivable corridor (`city_design.py`: the probe walks out each side until something solid,
  a bank / drop or no ground), each side capped at 45 (suburbs 30-34), never narrower than the road + 6; loop gates and
  flyover gates by hand (posts outside the deck barriers).
- **Respawns** (all explicit CFrames, on the ground, facing the next route point): 14 past the gate, except: a loop's
  entry gate respawns 50-140 studs back on the run-up (a car stopped in front of a loop can't make it), loop tops respawn
  on the exit runway, air gates after the landing, corner-joint / tree / pier spots moved to clean ground.
- Grids off the traffic lanes on flat ground, 2 x 4 (12 across, 17 back), the start/finish line 40-60 ahead.
- FLY is off (allowFly false); BOOST on. Hoop / float / boost are non-collidable (TrackKit); the only collidable added
  feature is COAST's beach exit Ramp, on the sand.

## Checks (code; numbers)
`tools\city_validate.lua` (edit mode, queries only; run on the src files and again on the pushed Studio copies):
**0 FAIL on all 7**. Per route: every checkpoint, respawn, grid slot and feature inside the EdgeWall's hull (closest:
COAST east-wall hoop 36 studs inside, VIADUCT 57, others 250-1,500); route line sampled every 4 studs between
consecutive checkpoints (822-2,083 samples per route): 0 holes, 0 water, 0 steps over 2.4 (max 0.2-1.6), no solid part
on the line (rays at 1.6 / 3.0 / 4.4 over the ground at -3 / 0 / +3 across), stunt spans skipped (loops, air gates, the
creek and beach-exit jumps); every gate faces along the route (16-23 per route); gates on a road cover its width; no
collidable feature on a traffic lane (COAST ramp 32 studs clear); grid: 8 slots level (spread 0.00-0.22), flat
(normal >= 0.96), clear by VehicleService's own spawn-guard rule (FOOT / low / path-ahead boxes, wedge test ported),
off the lanes (> half width + 4.5), nothing solid 48 studs ahead; respawns 17/17, 19/19, 22/22, 20/20, 24/24, 18/18,
24/24 on clear flat ground (same spawn-guard rule; the server's race teleport is exact, so this is the only guard);
hoops reachable (from the road: ring bottom at the road, car centre within r + 2 - 1; on a wall ride: a Stick surface
inside the ring; over a jump: next to a float zone); float zones all lift 0 (net 27 studs/s^2 down: a car always sinks
out, never hangs).
Warnings left (judged acceptable): flat lawns / plaza beyond a gate's 30-45 stud reach (a car far off the road could
pass beside: DOWNTOWN 2, UPTOWN 5, INDUSTRY 8, PARK 3, VIADUCT 14 + the narrow loop runways), 3 gate posts with a
barrier / slope next to them, the Skyway's joint wedges reading "steep" under a sample.
Previews with the real TrackKit (edit mode, `workspace.RacePreview_city`, deleted after): resolve passes the data
through unchanged (grid / checkpoints / respawns / sizes / styles diff 0.000); builds 11-20 ms; parts DOWNTOWN 255,
RING 244, COAST 233 (1 collidable: the ramp), UPTOWN 219, INDUSTRY 227, PARK 230, VIADUCT 240; 0 CastShadow, 0 CanTouch.
Screenshots `shots\city\`: `<Id>_top.png` (top view, the route line drawn orange for the shot only, north up) and one
close-up each: `CityDowntown_plaza`, `CityRing_apronjump`, `CityCoast_beach`, `CityUptown_interchange`,
`CityIndustry_ravine`, `CityPark_megaramp`, `CityViaduct_run` (gates, loop-top rings, floats, hoops visible). The edit
camera was put back exactly (CFrame, Focus, CameraType, FOV) after.

## Map facts found (the live map has them too)
- The coast highway has barriers on both sides along the whole beach; cars reach the sand only through the three
  accesses (x -1220, 285, 1650; the boardwalk rail has the same gaps). Hence COAST's added exit ramp + float.
- Downtown building A stands on the foot of the warehouse up-ramp (CityStunts.IndustrialStunts.RoofRamp, z -406..-438):
  the roof run is blocked from row 1; INDUSTRY doesn't use it.
- A Western Viaduct pier (6 x 28 x 6) stands on each causeway diagonal's centre line ((-2020, 852) and (-2020, 1252));
  VIADUCT's line passes east of both.
- A power pole stands inside the yard's z -640 gate ((-494, -650)); 23 studs of the 30-wide gap stay clear.
- **Since 2026-11-06 (main session, races.rbxl only, `tools\stuntspots.lua`, user-approved):** building A is out (in
  ServerStorage.StuntSpotsRemoved), both viaduct bents moved off the diagonals (z 852 -> 814, 1252 -> 1290), the pole
  moved to z -660 behind the barrier's end. No route used the old spots, so the track data is unchanged. The beach
  accesses are as they were (more openings were not approved). The live map still has all four.
- The Skyway crosses over the ring's NE corner at (1549, -760), ~22 up (no gate under it).

## Not checked (the user judges these in play)
Driving: loop entries at race speeds (the beach loop comes 55 studs after the access turn), jump distances and the float
zones' feel, the COAST exit ramp clearing the rail and the barrier (maths: >= 50 studs/s with the float), wall-ride
entries for the hoops, sand grip, the alley pipes at speed, the hairpin after the plaza kicker, the yard exit past the
pole. Race flow with traffic (racers ghost through it), streaming at the grids, the HUD markers / chevrons over loop-top
and air gates, how big the 80-90 wide arches look in narrow streets, gate posts against facades (3 warnings). The time
estimates are a model, not laps driven. No play test was run.

## For the other agents
- server: `length` is set on every city track (one lap along the route); city routes average well under
  `Pay.AvgSpeed` 100 studs/s (DOWNTOWN ~62, PARK ~90 at a mid car), so they pay a little less per minute raced than the
  highway ones. Race lengths 7.8k-18.5k studs: MaxTime 267-575 s (< 600). Loop-top and air gates are ordinary boxes
  (cf + size); crossing is forward along their LookVector (a loop top's look = back the way the loop entered).
- ui: a loop-top checkpoint's cf is ~73 up inside a loop (the marker will float there); air gates sit 8.5-18 over the
  ground.
- sky: data only uses Hoop / Float / Boost / Ramp; ring-style checkpoints (alleys, loop tops) rely on Pieces.gate's Hoop
  style (ring centred r + 2 along the gate's UpVector, so it hangs inside the loop).

## Tools (`tools\`)
`city_routes.py` (the 7 route specs), `city_core.py`, `city_design.py` (probe points -> modules, gate fitting,
`city_paths.json`), `city_probe.lua` (surfaces + corridors, posts to `city_recv.py` on 127.0.0.1:58773 into `city_work\`),
`city_validate.lua`, `city_times.py`, `city_gridfind.lua`, `city_preview.lua` (build / lines / clear / destroy in
`workspace.RacePreview_city`, between waypoints), `city_cam.lua` (edit camera set / exact restore), `city_shot.ps1`
(PrintWindow capture of the races window; a straight-down edit camera comes out rotated 180 degrees), `city_nodes.json`.

## tracks2 pass (2026-11-06 ~11:xx-12:2xZ, races-tracks; pushed, owner "tracks2")
User: "For the races -> no race should have no fly also for the ones in the actual map make it so they are placed properly
in map. Rings on ground should be bigger and take up entire road -> rings should give a boost, and boost vfx in general
needs to be imrpvoed same with sfx. use sfx "123796710194563" use sfx "138976303209671" layered too for each boost", then
"Make races 1 lap". Everything below is generated by `tools\city_design.py` from `tools\city_routes.py` and the probe.
- **Grids on the road** (`Route.grid_lanes`): two columns in the lanes just behind the start / finish line (front 14,
  rows 18 apart, the right column 9 further back). The start / finish moved where the road behind it was not straight or
  not a road: DOWNTOWN row 4 (250, 390) (was a grass field), COAST the Marina road (900, 1820) (the lap now starts on the
  Marina; was the sand east of the beach loop), STUNT PARK the park corridor (1277, 20) heading north (was the north
  strip, the grid off the route), VIADUCT the Beach road (-160, 1420). RING, UPTOWN, INDUSTRY keep their lines; their grids
  moved into the lanes (RING: the south straight's westbound lanes, was the Stunt Park plaza 67-119 studs off the line).
- **Gates centred on the road and spanning it**: the probe walks the road across each gate (asphalt / dirt, step by step:
  a banked corner is still the road, a kerb or barrier stops it) and centres the box on it. The DRAWN arch is fitted by
  `city_probe.lua` against every map part (`tools\tracks2_index.lua`: CanQuery false parts too): each pylon from the
  road's edge + 2 outward to + 9, then inward to - 3, standing on the ground under it (`arch.yl` / `yr`: a banked corner,
  a barrier top, a lower verge), the beam no higher than the clearance overhead - 3 and lowered until clear; a gate whose
  arch can't stand clear slides along the road up to 24 studs (`slide`: INDUSTRY yard north -6). On a lawn / plaza / sand
  the arch is centred on the gate at its spec width (`arch_cap` where narrower: INDUSTRY yard east 8, the PARK half-pipe
  19 = its floor, its box 100 wide = both walls). Hoop-style gates draw a ring of `arch.r` / `arch.cy` (the downtown alley
  gates r 7.6 at 9.6: the old r 9.4 cut the alley walls). Boxes: 60 tall (FeatureConfig.Gate.Height; a car flying low over
  the road counts), the drawn arch stays 24.
- **Jump gates** are "air": on the ground under the jump, box 60 + (road - ground) tall: they count a car on the road or in
  the air over it (skip_check: CityRing 2 / 13, CityCoast kicker 1 / 2, CityDowntown kicker, CityPark mega jump / loop
  kicker, CityIndustry ravine all pass now). `arch_none` where a big ring marks the jump (COAST kicker 1, INDUSTRY ravine,
  PARK mega jump). The overpass ramps got route points (RING both ramps, INDUSTRY both), so the route line follows them.
- **Rings** (user: bigger, the whole road): "road" rings meet the ground just past the road's edges (the probe: w = half
  width + margin, top 1.25 w (22..48), the margin searched 2, 4, 6, 8, 0, -2 ... until the ring touches nothing but the
  ground slab its foot stands in), the part under the surface not drawn (`floor`). Streets (35 wide): r 20 centred 4.4 up;
  highways (65): r 38 centred 8.3; the COAST tunnel: r 34 (under the 44.4 ceiling); UPTOWN Skyway r 22, North road r 35.
  "wall" rings are concentric with the wall ride's quarter pipe (fitted from rays, R 21.9, fit error < 0.1): r 19.8 (PARK
  half-pipe r 26), so a car anywhere in the pipe or low on the wall goes through. "air" rings: COAST kicker 1 r 13,
  INDUSTRY ravine r 19 (centre y 20), PARK mega jump r 27, the tube r 31, the alleys r 7.8 / 7.4 (Pieces.hoop's minimum is
  6 now). Every ring boosts (RaceFeatureController, +60 studs/s over 0.5 s).
- **Boost pads** tilted onto sloped surfaces (RING NW corner exit 8.7 deg on the overpass ramp); COAST loop run-up, the
  VIADUCT causeway (ended on the kicker) and the UPTOWN Skyway (on the climb's end) pads moved onto flat road.
- allowFly = true, laps = 1, closed = true on all 7 (a circuit: TrackKit draws one start / finish arch).
- **Checks (code):** `tools\tracks2_audit.lua` (builds the tracks, every drawn part against the map index) before (the
  old pushed data) / after: grid worst 119 / 20 studs off the route line (20 = the outer lane), gates off the road's centre
  12 / 0, gates with drawn parts in map parts 45 / 0, rings narrower than their road 10 / 0 (a 65-wide highway: 19 / 65
  studs counted), rings in map parts 23 / 0, pads off the surface 4 / 0. `city_validate.lua` 0 FAIL on all 7 (warnings:
  open ground beside gates on plazas / lawns, the Skyway crest's edge). `skip_check.lua` (server's) 198 / 198 skip tests,
  every gate driven except the 6 loop tops (the flat line can't reach them, unchanged). `tracks2_offroute.lua` (main's
  offroute_check with fresh modules) 0 false-off on 6,442 on-route points; 3 off points missed, all sky (unchanged).
- **Map pieces in the way (not changed: the map is not ours):** building_01's ground floor stands in the DOWNTOWN east
  alley's south half from x 155 to 322 (the alley is 13 wide there: the route line keeps to z 16); the INDUSTRY yard east
  strip is 16 wide between the yard and a bank.
- Shots (edit view): `shots\tracks2\` 01 RING grid + start arch, 02 DOWNTOWN grid on row 4, 03 a road ring over street B,
  04 the wall ring in the south pipe, 05 a gate on the banked SW corner, 06 the ravine ring, 07 the boost burst posed.
- Not checked: driving any of it (the user's), the HUD marker over 60-tall boxes (it sits at size.Y / 2 + 22: ui's),
  pylons standing on barrier tops (the look), the ring flash / FOV kick in play.
