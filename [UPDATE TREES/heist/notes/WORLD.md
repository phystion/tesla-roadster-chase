# WORLD log (heist copy; NOTHING here goes to the live game)

Agent: WORLD (3D). Owns `workspace.Map.Missions`, `Shared/Missions/Places`, `tools/build_world.lua`, `tools/world_*.lua`.
Studio: heist.rbxl (`instance:dce-2h3`). Never saved, never published.

## 2026-11-06
- Read DESIGN.md, the car code (DriveConfig.AChassis Fly / Jump / AirControl / BuildingRide, Arcade.step, Tune, Config.stats),
  PoliceRoof's roof test, VehicleService's sea / bounds nets, the map.
- **How FLY's MaxHeight measures the ground** (Arcade.step): `a.height` = a 400-stud ray straight down from the chassis
  centre with the car's own `rayParams` (Exclude: the car, workspace.Cars / LocalTraffic / LocalEffects / ChaseFx, every
  character, the camera; `RespectCanCollide = true`, `IgnoreWater = true`, no collision group) minus `Tune.Rig.ChassisY`
  1.85. So any CanCollide + CanQuery part counts as ground (our decks do), water does not (over the sea the ground is the
  seabed, y -20 at the harbour: the FLY ceiling over open water is ~y 49). Over 60 the jets hover (vy -> 0 at 3/s, so a
  car rising at 22 coasts ~7 more studs). The Follow pull drags a climbing car forward along its nose (~17.6 studs/s^2
  at 22 up): holding still over a pad while climbing needs the nose tilted back.
- **Wheels**: `workspace:Raycast(wheel, -up * (r + 1.6), rayParams)` -> needs CanCollide + CanQuery; collision group
  Default. Our decks: CanCollide, CanQuery, CanTouch off, Smooth, 3 thick (Sky Deck 4).
- **Stock car** (Config.stats({})): top 120, accel 38 (launch x1.84), FLY 4 s (recharge 4.5 s full, 0.6 s after let-go
  on the ground on PC, 0 on touch), BOOST 3 s, g 90 (Tune.GravComp), jump 30 up on every ground FLY press.
- PoliceRoof: our decks are "roofs" (non-terrain, non-Stick/Ramp, 14+ over the nearest road): in a chase, cops fly up
  onto them (landing box 9 x 16.5, else hover). Nothing to change; noted for the user.
- VehicleService: a car in water 1.5 s -> nearest road; above WorldMax.Y 960 -> back. All decks < 310.
- Places v1 pushed (spots chosen, zones, provisional course points), then v2 (built courses).
- Toolbox props vetted and loaded into `ServerStorage.ToolboxProps` (table in port/WORLD.md). Rejected: 90163835133204,
  96858166519920, 134534060970578, 132242420463750 (impostor group 158552482, "No scripts" with 2 scripts + audio),
  96267208083533 (new SEO account, 2 scripts), 2744582380 (29 scripts), 305446199 / 1346304967 / 1411438693 (scripts),
  111602276001299 (paid), 1353944370 (empty model), 16914779726 / 14369846495 (56k / 108k triangles).
- Builder: dry -> apply -> dry shows 255 unchanged (idempotent); later 265 items, 425 parts, ~25k tris (14.2k of them the
  fish stall), apply 0.13-0.17 s in edit mode.
- Prop turns fixed after looking (ClubDoor 90, VelvetRope stood up, ValetPodium / Workbench 180).
- Sim (tools/world_reach.lua) drove the layout: first pass the harbour gaps (50-56) took 81-84 % of the meter and
  S4 -> S5 98 %: pads moved closer, NOVA's access re-cut into four +30 steps, Sky Deck moved 17 north.
- Checks (tools/world_check.lua): tokens / rings / spots clear, deck tops seen by the wheels' ray, 15 / 15 spots reachable
  on foot (PathfindingService), 0 coplanar overlaps (fixed: showroom linings vs floor, ravine rail corners, glass vs door
  jambs), 0 parts on a road below 12 studs.

- Later the same day: the yard re-routed (warehouse 2's roof -> a crane-side landing on a 20-wide catwalk; the 8.4-wide
  container strip is a fly-over token, not a landing), the room walls moved INTO the building models (WallRide's facade
  test only sees the RideWall building), VelvetRope stood up (the source has a PrimaryPart: the builder now clears it
  before placing), 21 screenshots in shots/ (camera put back each time, the shared view lock respected: MISSION and MAP
  held it at times and I did other work meanwhile).

- Builder proofs: a pad nudged 2 studs "by hand" -> dry and apply both report "HAND-EDITED, kept 1" and leave it where it
  is; put back -> 31 / 31 unchanged. `undo` on spot_cornershop -> 10 parts removed, Body back to 40 x 21 x 30 at y 10.5
  (its WorldWas), window restored; `apply` -> rebuilt; full dry -> 271 / 271 unchanged.
- Final checks (world_check.lua): 48 course points + 15 spots + 4 zones clear (true geometry, GetPartsInPart); 35 driven
  surfaces x 49 rays: only expected misses (SKYE's desk on the Sky Deck, terrain over the ramp's buried foot); 15 / 15
  spots reachable on foot; 346 touching part pairs, 0 coplanar overlaps (props' own internals excluded); 0 of 2,155
  footprint samples on a road below 12 studs; people 15..554 studs from the nearest road edge.

- **THE BOSS + Home (coordinator, later 2026-11-06).** Places v3: `spot_boss` = feet (626, 300, -225) looking to
  (585, -215) (LookVector -0.97, 0, 0.24): on the Sky Deck 4 in from its east edge (x 630), 57.3 from SKYE (585, 300,
  -265), 36 east of the S6 pad's edge (x 590) / ~41 east of the S6 -> deck flight line (cars come down at x ~572-585
  heading -Z), facing the deck and the landing. `zone_home` = box (-81, 6.36, 520) size (122, 12, 150) = LotSurface
  (X -142 .. -20, Z 445 .. 595, top 0.36) read from the place, 12 tall.
  - **Why the east edge** (tools/world_boss_shots.lua: TalkController.planShots' real lenses + a 40 x 24 ray grid through
    each picture, 1400-stud range): the talk camera sits on the player's side at face height (close-up 6 studs out,
    22 degrees round), so the backdrop is the direction AWAY from the player. At 300 up the horizon runs behind the
    face and everything over it is sky; the city can only show in the band from ~5 below the horizon (the tallest
    tower tops: Uptown K 244 at 708 studs) to ~14.6 below (the panel's top edge). East of the deck, bearing 9..55 from
    the spot, stand Uptown K (1270, -495) / K (1040, -350) / K (816, -490) / H (1422, -346): with the player west of him
    (coming from the landing) the close-up looks at bearing ~37, right into them. Candidates (PC, arriving from the
    landing: buildings in the close-up / buildings in the over-the-shoulder shot / deck in the close-up): (620, -215),
    10 in from the edge, 3 / 3 / 11 %; (622, -225), 8 in, 9 / 23 / 14 %; (626, -225), 4 in, 13 / 25 / 5 % (chosen);
    (626, -232) 7 / 30 / 11 %; west edge (550, -215), Downtown behind, 6 / 8 / 4 %; north edge (605, -208) 0 / 0 / 26 %;
    SKYE today 0 / 0 % (her desk and sky).
  - **Dressing:** one Toolbox prop, `GlassPodium` = 4063003185 "Political Stand" (TimothyTEA1912, verified badge per
    get_asset_details, 0 scripts, 228 triangles; loaded into a quarantine folder first: 12 Parts and nothing else, then
    moved into ToolboxProps with AssetId / Creator / Tris). Frosted Ice column and reading plate, dark metal ribs,
    diamond-plate foot: the inventor's keynote lectern. x0.8 (1.6 x 3.3 x 1.6, reading plate centre 3.0 over the deck =
    mid-chest on the x1.3 cast), 2.5 in front of him, its front to the players (the plate slopes down toward him).
    Considered and not used: 13774338472 (true_muld, verified, 146 tris: a dark wood box lectern, classroom look),
    11643698643 (m_smi, verified, 132 tris: a traditional wood lectern), 11484601732 (13,189 tris). 305446199 was
    already rejected (scripts). No railing or backdrop wall added: the open edge IS the backdrop.
  - Also: `ServerStorage.ToolboxProps.FishCrates` got AssetId / Creator / Tris (1,472) attributes beside the
    coordinator's SourceAsset / SourceCreator, so the builder's triangle estimate counts it.
  - Built: dry (1 new) -> apply -> full dry 273 / 273 unchanged. Map.Missions 393 -> 405 parts; builder total 429 parts
    (+ the 24 room walls inside the buildings), ~12.6k triangles; CastShadow still 86 (the podium's parts are all small:
    none cast).
  - Checks: world_check: spot_boss body box clear, floor = the Sky Deck (feet 0.00 off it); zone_home has 7 parts in
    its lower 5 studs (5 LotLamp poles, the sign pylon, a speed sign pole) and a car fits on 492 / 500 spots (98 %, the
    zone test now passes a zone on existing ground at 90 %+); every other zone 100 %; 48 points clear; deck rays: only the
    two known misses (SKYE's desk, the ramp's buried foot); 16 / 16 spots reachable on foot (spot_boss from the
    landing, 13 waypoints round the podium); 346 touching pairs, 0 coplanar overlaps; 0 of 2,145 samples on a road
    below 12 (spot_boss is over a road but 300 up). TALK's talk_shots_check for spot_boss: 30 / 36 usable shots, 0
    pulled in by a wall, 0 solo, 0 lenses inside a part: the same as SKYE (medium is off on foot by TALK's design).
    world_boss_shots with the podium built: close-up from the landing sky 80 / buildings 12 / deck 6 / podium 1 %,
    over the shoulder buildings 25 %; from a car close 12 %, medium 12 %; phone aspect close 9-10 %, over the shoulder
    14-16 %. The podium never covers more than 8 % of a picture on him (mostly under the panel).
  - Shots: shots/world_spot_boss.png (the podium, a stand-in at the spot, the edge and Uptown below / behind),
    shots/world_spot_boss_arrival.png (over a stand-in player's shoulder from the landing side),
    shots/world_spot_boss_closeup_centre.png (the close-up lens, centre column). The heist viewport is a 296 x 752
    portrait pane now, so these are narrow; stand-ins are plain R15 models (no BOSS look in Cast yet), removed after,
    camera put back, the view lock released.
  - For GETAWAY (MISSION's 50 s): from spot_boss to zone_home's nearest edge (grown by Rules.Zone.Pad 2) 928 studs
    flat, 300 down; the deck's east edge is behind him, so the way off is west / south across the deck.

- **Round 3: doors and who stands outside (coordinator, later 2026-11-06).** User, from their play test: "for doors inside
  buildings make sure the bulding does not have object obscructing doors -> some doors do. typically keep people outside
  though -> i do like the coast location a lot"; then, after the coordinator's teleport list: "kenji still in ground ->
  hes outside though.margo put outside, marv put outside,Rose put outside - the garage literally makes you go to the
  garage when you go into it so getting to her would have been impossible. Sal keep inside, Theo keep inside".
  - **Doors (tools/world_doors.lua, new):** every part counts (a walk over workspace with an exact box test:
    GetPartsInPart / GetPartBoundsInBox skip CanQuery-off parts, glass, canopies and trims, and my first scans missed
    them), both sides of the PierCafe, FishMarket, CornerShop and Showroom doors, the TuningShop bay and the garage's
    entrance: nothing of ours or anyone else's in any doorway, 6 studs out or 6 in; nothing within 24 in front of the shop
    doors either; inside the rooms only our counters / desk (front edge 9.2 / 10.3 / 14.5 / 21.9 in, the person behind
    them), no kit part left inside the old solid bodies. Steps at the doors 0.2 .. 0.39, every walk 12 out -> 6 in works.
  - The one thing across an opening: the shop canopy (the building's own: 4 deep, 7.3 .. 7.9 over the floor, no collide)
    hung across the top 0.7 of the PierCafe and CornerShop doors (8 tall) and 1.1 .. 1.7 under the top of the Showroom's
    (9 tall). Fixed with our own lintels, no building part touched: the doors are 6 x 7, 6 x 7 and 8 x 7, the canopy
    0.3 over their tops (world_data `doorH`, the Showroom's lintel block). The FishMarket's door (no canopy) stays 8.
  - The buildings' own parts at the other openings, not moved: the bay's trims, its wrench sign 1.07 under the header and
    the GarageZone pad 4 .. 28 inside (a car on it opens the garage: ROSA inside could not be reached by car); the garage
    entrance's 3 x 3 column at its west end (x 205, 24 off its centre; the ramp is at x 228 .. 256) and its strip light.
  - **Candidates (tools/world_spot_check.lua, new: floor, room, road, a walk and a drive by PathfindingService, a drive
    over the GarageZone flagged, TALK's shot cases with the ones where you can't stand left out).** The inside spots by the
    same check: ROSA a car only by crossing the pad; THEO a car outside the door 23.1 from him (just in range), MARV 21.1,
    MARGO 46 and SAL 32 (out of range: on foot only), KENJI 18.6 after two ramps (314 studs from the road).
  - **Moved (Places v4, `inside = false`), the user's three:** ROSA feet (-220, 0.36, 500) looking to (-170, 515) on the
    TuningShop's apron, 12 out from the front wall, 18 north of the bay, 28 from the pad's nearest point (more than the
    car talk range 24: no car close enough to talk to her can be on it). MARV (2926, 0.35, 2223) looking to (2950, 2203)
    on the promenade at the market's east end, 6.6 out from the glass, facing the corner players come round. MARGO
    (-46, 0.3, -701) looking to (-20, -670) on the Venue plaza, 4 in from its edge, 21 in front of the door. Not chosen:
    ROSA (-222, 508) (20.5 from the pad); MARV by the door (2911 / 2908) (the market's corner hid a car from him, no car
    room in front); MARGO on the grass strip by the door (-48.5, -0.19, -716): flat, but a 1.5-deep ditch with a 1.54 step
    up to the plaza lies between (PathfindingService walked 249 studs round it).
  - **Dressing:** ROSA's tool chest went out with her: back to the front wall (0.1 off its window glass), 7 north of her
    (first level with her, behind her: TALK's 180-degree case then put the over-the-shoulder lens inside it); MARV's fish
    crates 4 to his left, 1 behind; the FishMarket's counter and the Showroom's desk stay in their rooms (absolute
    positions in world_data now). The TuningShop hall is back to how it was; THEO, SAL and KENJI untouched.
  - **Checks:** build dry (3 lintels, then 2 props) -> apply -> full dry 273 / 273 unchanged; world_check 48 points + 16
    spots + 5 zones 0 problems, 16 / 16 on foot, 341 touching pairs 0 coplanar, 0 of 2,145 samples on a road, deck rays
    the two known misses; world_doors 6 doors, nothing of ours or anyone's in the way. TALK's talk_shots_check:
    spot_tuning 30 / 36 usable, 0 pulled in, 0 solo, 0 lens in a part; spot_fishmarket 30 / 34, 4 pulled in by the
    market's corner, car60 solo (that case parks the car inside the market), 0 lens; spot_showroom 30 / 36, 0 / 0 / 0
    (the missing ones are the on-foot medium shots, off by TALK's design). world_spot_check, real cases only: ROSA 37 / 44,
    MARV 31 / 36, MARGO 34 / 40, no case without a shot, no lens in a part; walks 26 / 23 / 29 studs, drives 51 / 28 / 123
    (MARV's from behind the coast road's barrier), each ending 9.4 from the person.
  - Push: Places 9,983 bytes ok (read back); manifest regenerated (21 files); verify: Places matches; 14 / 21 overall, the
    other 7 are MAP's and TALK's own files mid-edit on disk (MapRoadNames not pushed yet; MapIcons, MapLayers, MapMarkers,
    Minimap, MinimapPOI, Cast differ); 162 scripts compile, hooks 4 / 4 and 8 / 8.
  - Not done: no screenshots (the user's play test was running on this Studio the whole time), no play.
  - For others: (1) the harbour has no road in: the coast road's 4.2-tall barrier runs unbroken past the market
    (x 2780 .. 3060), so a car reaches MARV by a FLY hop over it, as before. (2) MARGO is 61 behind the premiere stage
    (StageAnchor (-30, -640)); the intro's cruisers lift off at x -45 .. -24, z -678 .. -699, 8 .. 10 from her, and
    NpcController builds people within 260 of the camera, so she can show in the intro's last shot (in the showroom she
    was hidden): hide people in the intro (TALK) or put her further west on the plaza edge (x -70: 25 from the take-off
    points). (3) ROSA is 170 from the lobby showcase car (Home lot), inside that 260: she may show behind the title screen.

- **Two props off people's feet (TALK's feet check, via the coordinator, later 2026-11-06).** People now stand exactly on
  their floors and two props poked into feet. MARV's FishCrates: asked 0.65 toward (-0.81, -0.59), moved 0.78 straight
  away from him (his frame: 4.75 left, 1.2 behind, was 4 / 1): pivot (2922.04, 0.35, 2220.12), still facing his way
  (0.768, -0.640); no overlap with anything (CanQuery-off parts too), 0.23 off the market's glass. JUNO's Easel: asked
  0.25 toward (0.88, -0.48), moved 0.40 (her frame: 3.35 right, 2.2 ahead, was 3 / 2): pivot (39.85, 1.00, -76.20),
  canvas still to her; its low corners 2.36 from her spot, 1.55 from the nearest gazebo post, all on the gazebo floor
  (furthest corner 7.6 from its centre, radius 11). Dry run (exactly the 2) -> apply -> full dry 273 / 273 unchanged;
  world_check 0 problems, 16 / 16 on foot, 341 touching pairs 0 coplanar, 0 on a road; verify 19 / 20 (WorldMap is
  MAP's, mid-edit), 162 scripts compile, hooks 4 / 4 and 8 / 8. No script changed, nothing to push.

- **Round 4: the climb up to NOVA, SKYLINE, the cloud rings, checkpoint pads (coordinator, later 2026-11-06).** User:
  "for the platform after the scientist up is way too hard -> the rings too if you fall off it should teleport you back
  too". Coordinator's contract: checkpoint pads in Places (`Courses[id].pads`, `Climbs`), MISSION's FlyFloor (the FLY
  hover rule measures min(height over the ground, height over the checkpoint pad's top)); "natural play (B and C) must
  pass": every hop flown three ways with 3+ studs to spare (world_reach v3: A stopped, climb, tilt; B full throttle from
  the takeoff pad's far side, FLY 8 before the edge; C rolling up at 20).
  - **Places v5** (pushed twice, compare-and-swap, read back; 14,815 bytes): `pad(id, x, y, z, bearing, w, l, extra)` =
    `{ cf = the top's centre looking along the way on, size = (w across, 0, l along) }` (+ id / ground / roof / builtBy /
    after, which MissionService drops). world_data builds every deck from these pads now (`runPads`), so the numbers live
    in one place.
  - **climb_nova (meetnova)**: Start (ground, 1350, -0.19, 757.5, never a checkpoint) -> a 24-wide 12-deg ramp onto P1's
    back edge (foot 0.4 under the grass at x 1322.8: the first deck is driven onto, no jump: a FLY from open ground at P1
    meets its side unless it starts 26+ out) -> P1 .. P10, 88 x 44, tops 13.82 + 13.618 each, gaps 48, a hexagonal spiral
    on a 114-stud hexagon (P1 (1233, 757.5), P2 (1119, 757.5), P3 (1062, 658.7), P4 (1119, 560), P5 (1233, 560),
    P6 (1290, 658.7), then P7..P10 over P1..P4, 81.7 apart; P5 under N) -> N, NOVA's platform, grown west to 88 x 56
    (x 1189 .. 1277, top 150; NOVA's spot and N's east edge unchanged). Replaces A1..A4 (28 x 28, +30 each).
  - **course_skyline**: I's EAST wing (x 288 .. 328.25, z 182.25 .. 249.25, top 144.31: the roof is two wings across a
    13-wide gap, the old sim took one 90 x 68 roof at 144.5) -> S1 (120 x 44) .. S11 (88 x 44), tops 157.46 + 12.958 each,
    gaps 45-60, a hexagonal spiral (S1..S5 under S7..S11, 77.75 apart: the spawn guard's 70-stud cover ray and the FLY
    ceiling (+60 + ride + ~7 coast + the car) stay 1.8 / 3.6 under the piece above) -> the Sky Deck (unchanged). 11 tokens
    (was 12: goal 12 with the finish), one per piece, ~15 in toward the inside of its turn: a car through the centre or
    cutting the corner from any landing 6-22 in passes 6-9 from it (centre tokens would be missed by 20-25). Start moved
    onto the east wing (308, 144.31, 230) facing S1. Cars now land on the deck from the west heading east (the line from
    S11 passes ~22 north of THE BOSS; a B landing stops about 25 from him and about 30 from SKYE and her desk).
  - **course_cloudring**: ringRadius 14 -> 20; rings 86-99 apart, turns 3-46 deg: (1250, 170, 470), (1250, 184, 385),
    (1245, 194, 300) | (1225, 198, 215), (1150, 200, 170), (1065, 200, 150) | (985, 192, 185), (950, 170, 265),
    (945, 125, 350), (975, 75, 430). Never over the Loop (its bounding box x 1026.8 .. 1213.2, z 110 .. 420, top 128):
    rings 3-4 east of it (x 1225+), 4-6 north of its arch (z <= 215), 7-10 west (x <= 985). All under the FLY ceiling over
    the 150 checkpoints (211.85 + coast), so every ring is reachable from every pad; FLY never runs out (fullJets). Checkpoint
    pads N (as above), F1 (1260, 150, 265) 48 x 48 facing 320 and F2 (995, 150, 150) 48 x 48 facing 198, under the line
    after rings 3 and 6 (the old F1 / F2 were 36 x 36, F1 at 135). **MissionService arms a checkpoint only when it is
    stood on**, and nothing makes a player land on F1 / F2 (fuel is unlimited): a fall before that sends them back to N.
    The pads carry `after = 3 / 6` (rings passed before them) for MISSION if it wants to count them by rings instead.
  - **Margins** (world_reach v3, worst per course, A / B / C): climb_nova 4.4 (FLY left 1.51 s) / 4.3 / 5.8; skyline 4.2
    (1.25 s) / 4.7 / 6.0; every hop of both >= 4.2. Before (old pads, old rule): the old climb A ok (1.73-2.01 s left),
    B and C failed all 5 (hit the pads' sides, or came down at y 0); the old skyline A failed 4 of 7 (landed at 45 and ran
    off the far side), B and C failed all 7. The new pads under the OLD rule (no FlyFloor): A still ok, B fails 7 of the 10
    climb hops (P4 -> P5 on) and all 12 skyline hops, C 2.3-3.3: FlyFloor (the Arcade hook) is what makes B work.
  - **Checkpoint spots** (new `tools/world_pad_check.lua`: VehicleService's own blockedAt / covered, read from its source
    in this Studio and run on stand-ins, at MissionService's five tries per pad): all 26 pads 0 problems; every centre
    clear, open to the sky, the floor ray on the pad's top (+0.00); 5 / 5 tries clear except I's roof (its north try:
    the cornice cap ahead) and the Sky Deck (its north try: SKYE's desk), 4 / 5. Nearest person: N 38.1 (NOVA), the Sky
    Deck 27.0 (SKYE), the rest 90+. No dressing on any centre (the Sky Deck's desk and podium are on its edges).
  - **Build**: dry (new 90, updated 53, removed 24 = A1..A4, 0 hand-edited) -> apply -> the ramp -> full dry 340 / 340
    unchanged. Parts: climb_nova 61 (new group, Persistent), course_cloudring 18 (was 42), course_skyline 66 (was 36);
    total 495, ~13.4k tris.
  - **Checks**: world_check 47 points + 16 spots + 5 zones 0 problems (the 10 rings clear with room), deck rays: the new
    ramp 7 / 49 like the first-flight one (the grass over its foot), 16 / 16 on foot, 398 touching pairs 0 coplanar, 2,480
    samples 0 on a road; obstacle scans of every piece / deck volume (to top + 74) and every hop corridor (60 wide):
    nothing but I's own roof edge at the skyline's start; rings and their segments (50 x 50 boxes) 0 parts.
    world_spot_check: NOVA OK, 37 / 44 shots usable (the 7 missing = the on-foot medium shots, off by TALK's design),
    0 pulled in, 0 lens in a part, a walk across N 51, a drive from N's west edge to 9.4 from her; JUNO OK, 20 / 24, 0 / 0.
    talk_ground_check nova, juno: 0 FAIL, gap 0.00. verify: Places matches, 162 scripts compile; 13 / 22 overall (the
    other 9 are MISSION's / MAP's files mid-edit on disk).
  - **Not checked**: play (the user's); the Arcade FlyFloor hook itself (MISSION's); the respawn in a real run; how the
    spirals look; the other courses (FIRST FLIGHT, HARBOUR, YARD have no pads, so no FlyFloor: several of their B / C hops
    fail in world_reach v3 under the old rule, untouched).

- **SAL and THEO outside (Places v6, coordinator, later 2026-11-06).** User: "for the 2nd guy you talk to make him
  outside" (SAL), "put the guy at the pier outside too" (THEO). Same way as ROSA / MARV / MARGO in v4.
  - **SAL** feet (-196, -0.19, 1526.5) looking to (-175, 1552): the grass in front of the CornerShop (flat at -0.19 from
    the front wall out to z 1527.5, then a ditch down to -0.72 at Maple's edge, z 1532, where the road is 1.16 higher),
    3.3 out from the glass, 10 east of the door, 10 from the shop's east corner, facing the junction where Maple meets the
    Beach road (players come down the Beach road or along Maple). Nearest prop 20+ (the counter, inside), the speed sign
    27, nobody within 900. 5.5 from Maple's edge (traffic's near lane ~14.5 off). Not chosen: z 1527.5 (the ditch starts
    under the front of a 3-stud ring: flatness 0.38); x -212 facing Maple (as good, but faces away from the Beach road);
    x -200 facing Maple (2 solo cases).
  - **THEO** feet (600, 6.0, 2726) looking to (590, 2690): the pier head (top 6.0) in front of the cafe's west face, 12.3
    out from it, 11.2 south of its door, facing down the pier toward the deck players drive up. Nothing within 4; the big
    wheel's legs 36 off, the counter (inside) 26. Not chosen: (604, 2730) (one car case inside the cafe's wall).
  - **Dressing:** the two counters stay in the rooms (absolute positions in world_data now: the spots they stood behind
    until v6); neither had anything outside to move. Build dry 340 / 340 unchanged.
  - **Checks:** world_spot_check SAL OK 20 / 24 usable (from Maple; from the Beach road 23 / 26, 3 pulled in by the
    shop's corner, 1 solo), 0 lens in a part, walk 17, drive to 9.6 from him; THEO OK 37 / 44 (11 of 11 cases real),
    0 / 0 / 0, walk 62, drive 118 to 9.4 from him. talk_ground_check all 16: 0 FAIL (SAL on Terrain at -0.19, THEO on
    the PierHead at 6.00, gaps 0.00). world_check 0 problems, 16 / 16 on foot. Places 15,589 bytes pushed (compare-and-swap,
    read back); verify 19 / 22 (Places matches; MISSION's Config, MissionController, MissionChaseBar mid-edit on disk),
    164 scripts compile, hooks 18 / 18 and 8 / 8.

- **Round 6: checkpoint pads on FIRST FLIGHT, HARBOUR HOPS and CRUSHER, the climbs climb_boss / climb_iris (Places v7,
  coordinator, later 2026-11-06).** User: "Yes, ease them"; then "for the falling fading thing we did make sure quests in
  air that have it like that"; for SKYLINE's start "Drive up tower I". Working notes and survey: notes/world_r6.md.
  - **Places v7** (pushed three times, compare-and-swap, read back; 21,925 bytes). world_data builds every deck from
    these pads (runPads; `thick`, `style = "steel"` = DiamondPlate in steel). Each turn on a pad is 60-110 deg, so a
    run-up across a pad stays short and the landing runs along the next one.
  - **FIRST FLIGHT**: Start (ground, (-38, -0.19, 630)), then a 24-wide 12-deg ramp onto P1's back edge (driven). Then
    P1 .. P4, each 60 x 28, at tops 7 / 13 / 19 / 25, centred (-38, 700), (-4.9, 757.3), (-36.9, 812.7) and
    (-4.9, 868.1). They zigzag 6 up each, with gaps 22.0-22.5 and turns of 60 deg. All in the corridor south of the
    Home lot (decks x -68 .. +25, the corridor x -70 .. +30). 8 tokens: over the ramp, on the 4 decks, and 3 on the
    arcs between them at the landing deck's top + 10 (A / B / C pass within 1-7 of each).
  - **HARBOUR HOPS**: the jetty (ground), then H1 .. H5, each 88 x 44 (H5 88 x 28), on a hexagon round the lighthouse.
    Tops are 8.87 / 17.03 / 25.20 / 33.37 / 41.53 (8.2 up each), gaps 29-35. Then IRIS's deck (struct_lighthouse),
    grown from 40 x 44 to 60 x 44 (x 2970 .. 3030, i.e. 20 further east), top 49.7, gap 31 from H5. No deck is over
    the jetty: H1 is 27 west of it, H5 46 east. 10 tokens: one per deck and IRIS's deck (6), 4 on the arcs (A / B / C
    pass 6 / 5 / 0 from each).
  - **CRUSHER**: Start (ground, the yard floor west of W3, (-414, 0.4, -980)), then up W3's west wall (RideWall,
    driven) onto W3's roof pad (40 x 40, 23.2). The rest, with rise and gap from the pad before:
    - S, 80 x 36 steel at 30 (+6.8, gap 23.9);
    - the catwalk, 20 x 164 at 46.5 (+16.5, gap 47);
    - E3, 36 x 36 steel at 35, beside the container stack (-11.5, gap 27);
    - W2's west strip, 20 x 92 (-11.8, gap 26.5);
    - W1's west strip, 92 x 20 (0, gap 48 over the roof gap);
    - T3, 44 x 50 steel on the north tank (+0.2, gap 25.8).
    The W2 / W1 strips are roof pads at 23.2, clear of the kickers and chimneys. The crane landing (22 x 32) and the
    old roof pads are gone. Once armed, no token needs the yard floor (T1 is off the route, so the old T3 -> floor ->
    T1 trap is gone). 8 tokens, all on pads: W3, S, both catwalk ends, E3, W2, W1, T3. The containers token was over
    the stack at (-436, 32, -756), inside E3's deck corner (world_check); it is now on E3 at (-413, 38, -756).
  - **Climbs.**
    - climb_boss (meetboss): Plaza (ground, (404, 0.8, 200), 30 x 30, the plaza at the foot of tower I's east face),
      then SKYLINE's pads (Roof, S1 .. S11, the Sky Deck).
    - Tower I's east face (+X: plane x 330.6, z 180 .. 251, all of it the east wing) is the one a stock car drives up
      from the street. It has a 90-stud flat run-up: the plaza at 0.8 from x 420, sidewalk, the road at 0.4
      (x 345 .. 377), sidewalk. Its bands sit 1.0-1.3 behind the plane, and the cap's rim is 0.44 over the roof slab.
      One breakable street lamp stands at x 338 .. 340, z 211 .. 219.
    - Not the south face: it spans both wings and the 13-wide trench between them. Not the north face: only 44 studs
      to building B.
    - course_skyline `approach` = (404, 0.8, 200): MISSION's ping goes there first.
    - climb_iris (delivery): Shore (ground, (2990, -0.2, 2272), 24 x 20), then Jetty (roof, (2990, 0.7, 2470),
      24 x 90, over z 2425 .. 2515: it arms, and a sea fall puts the car back on it), then IRIS's deck (course_harbour's
      Deck).
  - **Margins** (world_reach v4; before = the old pads under the old rule (noFloor), after = v7 under FlyFloor). Worst
    margin A / B / C, then fails:
    - FIRST FLIGHT: before x / x / x (fails A 1, B 3, C 1: P4 -> P5 ran off, B stop room 0 on P1 -> P2 and P3 -> P4,
      the field -> P5 hop hit P5's side); after 6.0 / 5.2 / 6.0 on all 3 hops.
    - HARBOUR: before x / x / x (A 1, B 6, C 3: H7 -> deck failed all three, H8 -> deck and the jetty -> deck B / C
      hit its side, most margins 0-2); after 5.3 / 4.0 / 6.0 on all 6 hops.
    - CRUSHER: before x / x / x (A 3, B 4, C 5); after 6.0 / 4.1 / 5.6 on all 6 hops. FLY used is at most 74 % (A,
      S -> catwalk).
    - climb_iris, the jetty -> the deck straight up (+49, gap 7.7): A ok (6.0, 0.92 s FLY left), B / C hit the deck's
      side, as before.
  - **Build**: dry (new 24, updated 60, removed 36) -> apply -> dry 328 unchanged. Parts: course_firstflight 25 (31),
    course_harbour 30 (48, Persistent), course_yard 24 (12), struct_lighthouse 8 (8). Total 484 (495), Persistent 246
    (264).
  - **Checks**
    - world_pad_check: 0 problems. Every new pad's floor is +0.00 (the yard Start -0.04), open to the sky, 5 / 5 tries
      clear; climb_boss's Roof is 4 / 5 as before. Nearest person: IRIS 19.7 from the deck's centre, BIG RAY 57.1 from
      S.
    - world_check: 0 problems after the token move. Deck rays: the FIRST FLIGHT ramp's foot is buried under the grass,
      7 / 49, like climb_nova's. 0 coplanar overlaps, 0 decks on a road.
    - talk_ground_check rosa / iris / ray: 0 FAIL, gaps 0.00; IRIS stands at 49.70 on the wider deck.
    - ping_check: 457 / 0 (it doesn't read Places).
  - **Not checked**
    - Play (the user's) and how it looks.
    - The Start -> W3 wall ride for B / C: world_reach can't drive a RideWall; A's straight climb passes at 6.1.
    - climb_iris straight from the jetty is A only. The harbour decks are the easier way up, but they aren't climb_iris
      pads, so a fall from them goes back to the jetty.
    - The arc tokens, beyond the sim's straight lines.

## Reachability table (stock car, technique A: stopped near the edge, FLY, hold still while climbing, fly over, drop on)
| course | hop | rise | gap | FLY used | of 4 s |
|---|---|---|---|---|---|
| firstflight (v7) | ramp onto P1 (driven) -> P2 -> P3 -> P4 (60 x 28) | +6 each | 22-22.5 | A, B and C all ok, margins >= 5.2 under FlyFloor (round 6); A 1.13-1.14 s | 28-29 % |
| skyline (v5) | I's east wing (144.31) -> S1 -> ... S11 -> Sky Deck | +13.0 each | 45-60 | A, B and C all ok, margins >= 4.2 under FlyFloor (round 4) | |
| climb to NOVA (v5) | ramp onto P1 -> P2 ... P10 -> N (150) | +13.6 each | 48-49 | A, B and C all ok, margins >= 4.3 under FlyFloor (round 4) | |
| harbour (v7) | jetty -> H1 -> ... H5 (88 x 44) -> IRIS's deck (60 x 44) | +8.2 each | 29-35 | A, B and C all ok, margins >= 4.0 under FlyFloor (round 6); A 1.27-2.13 s | 32-53 % |
| harbour (delivery, climb_iris) | the jetty pad -> IRIS's deck straight up | +49 | 7.7 | A ok (6.0), 3.08 s; B / C hit the deck's side | 77 % |
| yard (v7) | yard floor -> W3 (wall ride, driven) -> S -> catwalk -> E3 -> W2 -> W1 -> T3 | +6.8 / +16.5 / -11.5 / -11.8 / 0 / +0.2 | 24-48 | A, B and C all ok, margins >= 4.1 under FlyFloor (round 6); A 0.80-2.96 s | 20-74 % |
Cloud ring (v5, round 4): FLY never runs out on that mission (fullJets) and FlyFloor holds the ceiling at 211.85 over
the 150 checkpoints, so the rings (170-200, then the dive to 75) need no refuel and no landing; ~900 studs of line from
N to the last ring (~10-15 s at 60-90 studs/s, an estimate from the distances, not simulated; the limit is 120 s).
(Since round 6 every course row is world_reach v3 / v4 under FlyFloor; the old FIRST FLIGHT / HARBOUR / YARD rows, from
before FlyFloor, are in the round-6 entry's "before" numbers.)
Technique B (driving off at speed with FLY + forward) makes the low courses but not the +22 / +30 sky steps from a
standing deck: those want a stop and a climb first (the Follow pull also drags a climbing car forward, ~17.6 studs/s^2).
"Ceiling spare" = how much higher the wheels could still go over the takeoff deck than the step needs (MaxHeight 60 +
ride 1.85 + ~7 coast).
