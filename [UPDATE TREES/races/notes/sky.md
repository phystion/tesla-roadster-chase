# sky agent notes (races local copy, 2026-11-06)

## TrackKit READY

Pushed into races.rbxl (push tool ok, read back, `pushed\` updated; final dry run: all 16 files "already new", all
compile from their Studio sources): `ReplicatedStorage/Shared/Race/TrackKit` (+ children `Geo`, `Spine`, `Catch`,
`Pieces`), `Race/FeatureConfig`, `Race/RaceTracks`, `Race/Tracks/Sky*` (all 8),
`StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController`.

### API

```lua
local Race = ReplicatedStorage.Shared.Race
local TrackKit = require(Race.TrackKit)
local RaceTracks = require(Race.RaceTracks)

RaceTracks.all()      -- every track module under Race/Tracks, sorted by order (a broken module is skipped + warned)
RaceTracks.get(id)    -- track table or nil

local R = TrackKit.resolve(track)   -- pure data, no instances, cached by id, same on server and clients
-- R.id, R.name, R.kind ("Sky" | "Ground"), R.order, R.laps, R.allowFly
-- R.grid   = { CFrame x8 }  on the road surface, LookVector = race direction (2 wide, staggered)
-- R.cps    = { { cf, size, respawn, style } }  ONE lap in order; the LAST is the start/finish line (circuit) or
--            the finish (sprint). cf = road surface centre, LookVector = travel.
--            THE BOX STANDS ON cf: local X within +-size.X/2, local Y from -4 up to size.Y, local Z within
--            +-size.Z/2. Sky gates are (road + 6) x 46 x 10, ground default (36 + 6) x 26 x 10.
--            respawn = CFrame ON the road surface 14 studs past the gate (lift the car by its ride height).
--            style "Gate" (arch over the road) | "Hoop" (ring).
-- R.catch  = { { cf, size } }  sky catch boxes: pad top - 6 up to pad top + 22 (car inside = back to its last cp)
-- R.killY  = number?  sky: lowest pad top - 40 (backstop: below it = back to the last cp)
-- R.length = studs of one lap (circuit) / start line to finish (sprint)
-- R.bounds = { min, max }   R.focus = the grid's middle (for RequestStreamAroundAsync)
-- R.features = every placed feature resolved to world data (catch pads included, as Platform catch = true)

TrackKit.inGate(cp, pos) -> bool              -- pos inside cp's box (the convention above)
TrackKit.crossedGate(cp, from, to) -> bool    -- moved forward through cp's plane inside its rectangle between
                                              -- two samples, or ended inside the box. USE THIS on the server:
                                              -- at 240 studs/s a car skips a 10-deep box between 4-10 Hz samples
TrackKit.inCatch(R, pos) -> bool              -- inside any catch box
TrackKit.build(track, parent) -> Model        -- server; road (sky), features, gates, arches, grid marks, pads.
                                              -- Named the track id, tag "RaceTrack", attributes TrackId, Parts,
                                              -- ResolveMs, BuildMs. Built out of the world, parented once at the end.
TrackKit.destroy(model)                       -- = model:Destroy()
TrackKit.internal(track), TrackKit.padsFor(track), TrackKit.clearCache(id?)   -- tools only
```

Measured (native, the pushed modules, races Studio edit mode): resolve 0.4-1.1 ms per sky track (the catch pads are
baked into the track data), build 23-51 ms for 567-1,376 parts including parenting (table below).

### Placed features (track.features, world CFrames; sky tracks also get them from their road chain)

| kind | fields | notes |
|---|---|---|
| `Hoop` | `cf, r` | ring standing at cf (LookVector = through), inner radius r (>= 10, default 14). Trigger part `HoopZone` tag `RaceHoop`, attribute `Radius`. Speed kick (FeatureConfig.Hoop). |
| `Float` | `cf, size, lift?` | cf = BOX CENTRE (LookVector = travel). Trigger `FloatZone` tag `RaceFloat`, attribute `Lift` (studs/s^2 up). Gravity x FeatureConfig.Float.Gravity inside. |
| `Boost` | `cf, size?` | cf ON the surface, LookVector = push; size default (12, 0.12, 26). Plate `BoostPad` tag `RaceBoost`. |
| `Loop` | `cf, r?, w?, shift?, side?, seg?` | the city loop: entry at cf on the surface (level), R 36, W 28, exit lane shifted 34 to cf's right (side 1) or left (side -1). Stick + LoopSegment + GuideAxis. Put road (Road features or the map's own) up to cf and from the exit on. |
| `Wall` | `cf, len, side, R?, H?, o0?, gap?` | the city highway wall ride: cf = road centre at the start, LookVector along the wall, side 1 = right; the quarter pipe starts o0 (default 20) from cf's line, R 22, H 34, staircase taper. gap = { u0, u1 } studs along with the two lowest bands left out. Stick, WallRide. |
| `Ramp` | `cf, len, w, h, lip?` | kicker wedge, tag Ramp: cf = centre of the LOW edge on the surface, LookVector = up the slope. lip = red lens strip (default on). |
| `Road` | `a, b, w?, bank?` | slab from a to b (surface points), w default 36, bank degrees (+ raises the right), edge lines. |
| `Platform` | `cf, size, catch?` | cf = centre of the TOP face, size = (X, thickness, Z). catch = true: a catch pad (outline + flag) and a catch box in R.catch. |

All parts: Anchored, CanTouch off, Smooth, CastShadow off; visual parts CanCollide/CanQuery off; no Neon.

### Example GROUND track (city agent: explicit world data)

```lua
-- ReplicatedStorage/Shared/Race/Tracks/CityExample
return {
	id = "CityExample", name = "DOWNTOWN", kind = "Ground", order = 2, laps = 2, allowFly = false,
	grid = { CFrame.lookAt(Vector3.new(0, 1.2, 0), Vector3.new(0, 1.2, -10)), --[[ ... 8 slots ]] },
	checkpoints = {
		{ cf = CFrame.lookAt(Vector3.new(100, 0.4, -200), Vector3.new(200, 0.4, -200)) },           -- defaults
		{ cf = CFrame.lookAt(Vector3.new(300, 0.4, -200), Vector3.new(300, 0.4, 0)), size = Vector3.new(50, 26, 10) },
		{ cf = CFrame.lookAt(Vector3.new(0, 0.4, 20), Vector3.new(0, 0.4, -10)) },                   -- last = start/finish
	},
	features = {
		{ kind = "Hoop", cf = CFrame.lookAt(Vector3.new(150, 20, -200), Vector3.new(160, 20, -200)), r = 14 },
		{ kind = "Boost", cf = CFrame.lookAt(Vector3.new(220, 0.45, -200), Vector3.new(230, 0.45, -200)) },
		{ kind = "Float", cf = CFrame.lookAt(Vector3.new(300, 30, -100), Vector3.new(300, 30, 0)), size = Vector3.new(50, 60, 120), lift = 10 },
		{ kind = "Ramp", cf = CFrame.lookAt(Vector3.new(300, 0.4, 0), Vector3.new(300, 0.4, 10)), len = 40, w = 28, h = 8 },
	},
	length = 2400, -- optional (else the checkpoint polyline)
}
```

### Example SKY track (chain format, TrackKit/Spine header has the full list)

```lua
road = {
	start = CFrame.lookAt(Vector3.new(-180, 520, 260), Vector3.new(0, 520, 260)), -- the start/finish line
	width = 40,
	chain = {
		{ "S", 260, boosts = { { u = 0.2 } }, hoops = { { u = 0.72 } } },  -- straight
		{ "T", -90, 110, bank = 10, rail = "out" },                            -- turn (deg, + right), radius
		{ "Gap", 64, kick = { 32, 5 }, land = { 48, 5 } },                     -- jump
		{ "S", 60, w = 28 }, { "Loop", side = -1 }, { "S", 60, w = 40 },        -- taper, loop, taper back
		{ "Wall", 300, side = 1, gap = { 0.4, 0.6 } },                          -- wall ride (floor gap)
		{ "Close", radius = 110, bank = 8 },                                    -- Dubins back onto the grid straight
	},
}
```

## The 8 sky tracks

Every track: floating asphalt (DP Asphalt) 3 studs thick, white edge lines, a dashed centre line on straights, low
DP Barrier walls where a corner's outside (or a spiral, both sides) needs one, checkpoint arches, a checkered start /
finish arch with four start lamps (`StartLight1..4`, dark lenses with a disabled PointLight: whoever runs the start
lights can light them), grid "U" marks, catch pads (cool blue-grey concrete, cyan LED outline on pads 60+ wide, a cyan
checkpoint flag on pads of 6,400+ sq studs). No Neon, CastShadow off everywhere, CanTouch off, visual parts
CanCollide / CanQuery off, every SurfaceGui with a MaxDistance (the scan below found no part breaking a rule).
Top view of all 8 over the map: `shots\sky\sky_tracks_top_view.png`; one edit-mode picture each: `shots\sky\<id>.jpg`.

| order | id / name | over | kind | lap x laps = race | road height | features | parts | build |
|---|---|---|---|---|---|---|---|---|
| 1 | SkyLoop CLOUD LOOP | Downtown | circuit | 2,702 x 3 = 8,106 | 506-578 (loop top 592) | wide (40) and forgiving: 3 banked corners (10 deg) with outside barriers, esses, 1 loop (taper 40 -> 28 -> 40), 1 ski jump, 1 boost pad, 1 hoop | 874 | 41 ms |
| 3 | SkyHalo HALO | Stunt Park | oval circuit | 2,785 x 3 = 8,355 | 452-460 | wide (44), 2 hairpins R 230 banked 20 deg with barriers, a 90-stud float gap with 3 hoops to float through, 3 boost pads | 692 | 34 ms |
| 5 | SkySpiral SPIRAL | Uptown | circuit | 4,348 x 2 = 8,696 | 480 -> 630 -> 480 | up a two-turn helix (+150), a hoop run, 2 ski jumps (a hoop in the second gap), then down a 1 1/4-turn helix (-78) to the start's height (both helices walled), 4 hoops, 3 boost pads | 1,400 | 45 ms |
| 7 | SkyForge FORGE | Industrial / north ring | circuit | 2,758 x 3 = 8,274 | 560 | 2 wall rides (city highway profile, 440 long) on the straights' outsides, the second with an 88-stud stretch of NO road floor (ride the wall across), a narrow (30) kink chicane with barriers, banked hairpins | 567 | 23 ms |
| 9 | SkySwitchback SWITCHBACK | Suburbs | circuit | 3,808 x 2 = 7,617 | 600-675 | narrow (28) mountain pass: 3 climbing lanes + 2 tight hairpins (R 70), a run west, 2 ski jumps down the west side, 2 hoops, 2 boost pads | 1,097 | 46 ms |
| 11 | SkyCoaster COASTER | the Coast | long circuit | 4,251 x 2 = 8,502 | 414-440 (loop top 512) | out along the sea side over long banked sweepers and the loop, a banked hairpin, back along the land side over 2 ski jumps (a hoop over the second) and a gentle sweeper, a climbing hairpin onto the line; 3 hoops, 4 boost pads | 1,220 | 48 ms |
| 13 | SkyLeap LEAP | west hills | circuit | 3,250 x 3 = 9,751 | 650-684 | road islands: 5 jumps (4 ski jumps + a 100-stud float gap with 2 hoops), 4 hoops, climbs between islands, 2 boost pads, banked corners | 873 | 40 ms |
| 15 | SkyStratos STRATOS | east forest | circuit | 4,006 x 2 = 8,013 | 656-832 (start 760) | the finale: a double loop, a wall ride (280), a walled spiral down (one turn, -100), a 90-stud float gap with 2 hoops, the long climb back with 2 boost pads, banked corners | 1,376 | 51 ms |

Parts by group (Road / Lines / Barriers / Features / Gates / Start / Catch): SkyLoop 318/158/50/142/40/34/132, SkyHalo
252/126/66/69/35/34/110, SkySpiral 684/128/284/77/60/34/133, SkyForge 229/72/82/26/35/34/89, SkySwitchback
424/302/88/44/45/34/160, SkyCoaster 464/233/67/191/45/34/186, SkyLeap 284/234/52/83/50/34/136, SkyStratos
421/178/134/301/55/34/253. Lights 6-8 per track (start arch + lamps), SurfaceGuis 6-12 (dashes, checker).
Race time (NOT measured, an estimate at ~100 studs/s average for a stock car, ~30 % less maxed): 75-100 s each.
SPIRAL and COASTER were 1-lap sprints (~35-40 s) until the coordinator's call on 2026-11-06 ("make SPIRAL and COASTER
last about as long as your circuits ... the countdown, grid and results alone take ~15 s"): both are 2-lap circuits
now, SPIRAL ~95 s (its helices are slow: ~90 average), COASTER ~80 s (wide and fast: ~105 average). Spine still
supports sprints (laps 1 + an open road) for any later track.
Rotation (`order`): sky = odd 1..15 as the SPEC says; RaceTracks.all() sorts by it (city tracks fill the even slots).

## Change 2026-11-06: SPIRAL and COASTER are 2-lap circuits

- SPIRAL (order 5): start / finish on the south straight (920, 480, -300) heading east; up the two-turn helix (R 90,
  +150) to 630, a hoop run, north over ski jump 1, west over ski jump 2 (hoop), down a 1 1/4-turn helix (R 90, -78)
  to 480, south down the west side (boost, hoop) and a 90-degree close onto the grid straight. 4,348 a lap, 13
  checkpoints (every 224-420). Moved 60 east of the first draft to keep 40 studs clear of FORGE.
- COASTER (order 11): start / finish on the sea-side road (-300, 440, 2640) heading east; sweepers 20 / -40 / 20 at
  R 500, taper, the loop (exit lane shifted to the land side), a 180-degree banked hairpin (R 150), back west along
  the land side (z 2306) over 2 ski jumps and a 10 / -20 / 10 sweeper at R 600, and the close: a 180-degree hairpin
  (R 167) climbing the 26 studs the jumps took. 4,251 a lap, 10 checkpoints.
- Re-checked: resolve OK (close 0.0000 / 0.0021 studs), jumps clear from 90 studs/s and land at 36-46, catch pads
  re-baked (100.00 % of in-range falls caught on both; 80 / 83 % of the faster / wider ones), seam scan 0.0075 /
  0.0098 studs with 0 holes, no overlaps (SPIRAL 40 from FORGE, COASTER 160+ from SWITCHBACK), inside the world;
  native build 45 / 48 ms, 1,400 / 1,220 parts. Pushed (ok, copied to pushed\, tabs closed); new pictures
  shots\sky\SkySpiral.jpg / SkyCoaster.jpg and the top view.

## Feature effects (Controllers/RaceFeatureController)

One VectorForce `#RaceForce` on the car's `#Weight` (next to Arcade's ArcadeForce, on its ArcadeAttach), made by the
owning client (it simulates the car), written only on change, removed when the car changes or goes. Hoop = the chassis
crossing a ring's plane inside Radius + 2; Boost = the chassis over a pad (up to 7 above it); Float = inside the box.
Pushes: +45 (hoop) / +50 (pad) studs/s along travel / the arrow, spread over 0.45 / 0.5 s, only while the car is under
TopSpeed x 1.5. Float: gravity x 0.3, plus the zone's Lift (30 on every float gap: net +3 studs/s^2, so a car floats
nearly level), never rising faster than 30 studs/s, eased in / out over 0.2 s. A whoosh (PSE "Whoosh By Fast Airy"
9126229255, already in the game; measured in Studio: 1.02 s, peak 0.52, RMS -16.8 dB; Volume 0.9 = the own car's FLY
ignition volume) through RoadsterSfx. Works for anyone driving into a feature, racer or not. No Arcade change needed.

Code check (`tools\sky_feature_sim.lua`: the real module from src, a fake os.clock, a stand-in car whose motion is
integrated from the controller's own force; real Pieces features in RacePreview_sky, deleted after):

| case | result |
|---|---|
| hoop, stock (top 120) at 120 | 120 -> 166.7, max change 1.67 studs/s a frame (Arcade's crash sound starts at 22) |
| hoop at 170 | 170 -> 180 (stops at the 1.5 x top cap) |
| hoop, maxed (180) at 240 | 240 -> 271.7 (cap 270 + one frame); VehicleService's limit for that car 422 |
| pad, stock at 100 / maxed at 243 | 100 -> 151.7 / 243 -> 271.3 |
| car Frozen (held on the grid) | no force |
| falling 1.4 s, no zone / in a float zone (lift 0) | lowest vy -126 / -49.9 |
| float zone with lift 40 | vy -17.6 -> +4.5 (rises, capped) |

## Code checks (all on the shipped geometry; tools in `tools\sky_*`)

- **resolve() contract** (`sky_check.lua` "resolve", every track): 8 grid slots on the road surface; every checkpoint and
  respawn on the road (matched by route distance; lateral within width/2 - 3, vertical < 0.3, on a road quad), in order,
  boxes (road + 6) x 46 x 10, the last one = the start / finish line (all 8 are circuits); order odd 1..15, ids Sky*, allowFly;
  killY under every pad; no catch box reaches the road (3 lanes over every station); bounds hold every station; baked
  pads equal a fresh TrackKit/Catch.compute (stale check); circuits close to 0.0000-0.0002 studs / 0.0000 deg.
  Result: all 8 OK. Checkpoints every 122-513 studs (every turn of 50+ degrees, after every loop / jump / wall ride).
- **Joint steps** (`sky_steps.lua`, built natively from the pushed modules): rays at the middle of every 0.5-stud cell
  along 5 lanes of every road quad (holes), and point pairs 0.05 either side of every seam: quad-to-quad joints at 5
  lanes, inside every quad 81 crossings (box / wedge seams of turn and taper trapezoids, both directions) plus the
  twisted quads' diagonal, and all 61 piece joints of every loop at 5 lanes (into and out of the loop included). 41-75k
  rays a track. Largest difference across any seam: 0.0053-0.0103 studs (limit 0.02); 0 over 0.02; 0 holes (one
  edge-on ray in an early SkyLoop run: 441 rays on a 0.03 grid round it all hit).
  Found and fixed on the way: a 3.6-stud closing arc carrying an 8-degree bank (twisted 8 degrees and back in 3.6
  studs: 0.07 steps, a 2.7-stud crease) -> banks now scale with turn length (none under 30 studs, full from 120);
  STRATOS's two loops intersected (each reaches 36 past / behind its entry, runway 70) -> runway 110.
- **Loops / walls in city dimensions**: loops = citystunts loop() (R 36, W 28, exit shift 34, 60 pieces square to the
  loop, GuideAxis, Stick, LoopSegment), rails per two pieces; walls = citystunts bank() with the highway profile HWY
  (o0 = road edge, R 22, H 34, 7 bands, staircase step 8, thick 3, Stick, WallRide); FORGE's floor gap leaves out the
  two lowest bands over the gap only.
- **Jumps** (`sky_check.lua` "jumps": the car as a point with gravity 90, losing speed to gravity up the kicker, flown
  to the landing surface = the built road (and wedge); float zones modelled with the controller's own rule): ski jumps
  (gap 40 / 44, drop 6 / 8, kicker 30 x 2, landing hill 200-350 long dropping 6) clear from 90 studs/s (75 % of a stock
  car's top) and fall below 80; speed into the road 36-46 studs/s at every speed 90..243 (Arcade's wreck threshold is
  60; over ImpactMin 22 a landing probably plays the impact sound). Float gaps (90 / 100, kicker 30 x 2): clear from 60,
  land at 13-42 (HALO, STRATOS) / 13-47 (LEAP) up to 243.
  How: a 64-stud level gap with a 32 x 5 kicker needed 137 studs/s; a drop at the gap makes slow landings hard (12 studs
  of fall = 46 studs/s down); a brute-force search over kicker / drop / wedge / landing hill found that only short gaps
  (40-48) onto long gentle landing hills stay near 40 at every speed, so longer gaps got float zones instead.
- **Catch pads** (`TrackKit/Catch`, `sky_check.lua` "pads"): pads come from the falls they must catch (off either edge
  at 30-190 studs/s and 0-20 degrees off the road, a FLY hop at the edge up to 110, off loops, off / over wall rides,
  short of every jump, through FORGE's floor gap), flown with gravity 90 to a pad level 60-80 under the lowest road
  within 380, in 40-stud cells, levels in steps of 20, merged into 25-73 rectangles a track (SPIRAL 39, COASTER 52). Verified against finer
  falls (every 7 studs, speeds 25..190 in 25s, angles 0..20 in 5s): 99.99-100.00 % caught on every track (1-3 strays in
  38-58k); faster / wider flights (210-245 studs/s, up to 40 degrees: a maxed car at full boost launching off a corner)
  74-88 % caught, the rest fall to killY (lowest pad - 40) and get the same respawn. Padding those too merged the pads
  into one slab under the whole circuit (the first preview), and the roads must read as floating.
- **No overlaps, inside the world** (`sky_overlap.py` on resolve's data): every pair of tracks 30+ studs apart
  (footprints = pads + roads + 25 for walls / arches); every track inside Map WorldMin / WorldMax (the box VehicleService
  sends cars back from: x -2300..3600, z -1550..2950, y up to 960), loops / arches under 935.
- **Movement sanity**: pushes stop at TopSpeed x 1.5; VehicleService's limit is TopSpeed x 1.35 x 1.45 + 70 (stock 305 /
  maxed 422 studs/s), so a feature alone can't trip "moved implausibly" (FeatureConfig.sanityLimit = that formula, read
  from DriveConfig).

## NOT checked (the user judges these in play)

- Nothing was play-tested: how the A-Chassis feels on these roads (twisted-quad creases are 1.5-4 degrees, the joints
  flush), banked hairpins at speed, the narrow SWITCHBACK lanes, the loops' entry speeds (same geometry as the city's,
  fed by 40-100 studs of straight at W 28 after the taper).
- FORGE's floorless wall ride: whether a car can really ride the wall across 88 studs (Arcade's wall guide aims 10
  degrees downhill; the pipe's two lowest bands are missing over the gap). Falling there lands on a pad.
- Landing impacts as Arcade measures them (per-frame velocity change through the springs): modelled as the speed into
  the surface; probably an impact sound, not a wreck.
- The feature controller in a real client (only the sim above), its whoosh level in the mix, the float motes' look.
- Streaming: tracks are 400-800 up; the server agent requests streaming round R.focus. Not tried.
- Night look (trims are SmoothPlastic; only the start arches carry lights).
- Mobile frame time with a built track (567-1,376 parts while a race runs).
- Race durations (estimates above), the catch respawn flow (server agent), HUD markers (hud / ui agents).

## Notes for the other agents

- Server: `TrackKit.crossedGate(cp, from, to)` and your RaceReferee.crosses agree on the box (from 4 under cf to size.Y
  over it). Catch boxes span pad top - 6 .. pad top + 22; RaceReferee.onBox's CatchTop 12 makes that + 34, still 26+
  studs under every road (pads sit 60-80 under the lowest road within 380). killY = lowest pad - 40.
- RaceFeatureController uses DriveController.getCar() / .sim() (the ui agent's src keeps both) and the car's #Weight
  ArcadeAttach. Tags RaceHoop / RaceBoost / RaceFloat exist only on track parts TrackKit builds.
- If a sky track's road changes: run `tools\sky_bake.lua` then `tools\sky_bake.py` (re-bakes road.pads); sky_check
  "resolve" flags stale pads.

## tracks2 pass (2026-11-06 ~11:xx-12:2xZ, races-tracks; pushed, owner "tracks2")
- **No catch pads** (user: "under the race why is there a random floor thats so weird", "Remove them", then "still see the
  platforms on ground under neath the sky maps", which was their play test on the old code): TrackKit.build builds no
  Catch folder; TrackKit.resolve gives `R.catch` empty on the sky tracks; `R.killY` = the lowest road station -
  FeatureConfig.SkyKillBelow 100 (the backstop: RaceReferee's off-route rule sends a car 8 under the road back at once).
  TrackKit/Catch.lua, TrackKit.padsFor and the tracks' baked `road.pads` stay (tools only). A Platform feature with
  `catch` still makes its box (none of the 15 tracks has one). Checked (`tools\tracks2_sky_floor.lua`, all 8 built): the
  old pushed code built 335 flat floors under the roads (CatchPad slabs 40 to 1480 wide, their PadEdge strips, FlagPole,
  Flag); the new code 0 flat floors, 0 catch boxes; nothing else of the race models sits under the roads (the parts the
  scan lists under a nearby station are road edges on banked turns, loop rails, boost pads on a spiral's lower level,
  rings over gaps).
- **1 lap** (user: "Make races 1 lap"): laps = 1 and `road.closed = true` on all 8 (the spine stays a circuit: Spine.build's
  closed came from laps > 1). TrackKit: `R.closed`; a circuit gets ONE start / finish arch at the last checkpoint whatever
  the laps (a 1-lap circuit used to get a finish arch there plus a start arch at the start line: two arches in one spot).
  sky_check resolve: all 8 OK (laps 1, close error <= 0.002, the same lengths and checkpoints as before).
- Every race allows FLY (allowFly defaults true).
- **Boost effects** (`Controllers\RaceFeatureController`, `FeatureConfig.Effects`): the user's two sounds layered on every
  ring / pad boost (123796710194563 at 1.9, 138976303209671 at 2.6, through RoadsterSfx; A-weighted, the pair's loudest
  window -13.5 dBA, between the old whoosh 9126229255 at 0.9: -12.3, and the car's FLY ignite: -15.2); a ring at pitch
  1.0, a pad 0.94. A 7-degree FOV kick (in 0.07 s, out 0.55 s, a render step after CameraController, never stacked, max
  112), 18 speed lines and a cyan edge glow on a ScreenGui under the HUD (made once, pooled), a short cyan trail off the
  car's rear corners (Trails on attachments of its own: ExhaustFxController untouched), the ring / pad flashing bright.
  Pushes: +60 studs/s over 0.5 s (2 studs/s a frame at 60 fps), capped at TopSpeed x 1.85: stock 222 / maxed 333 / Aurora
  353 against VehicleService's limit 305 / 422 / 444. `sky_feature_sim.lua` (now loading FeatureConfig from src): hoops and
  pads +62 up to the cap, max dv a frame 2.0, floats as before; no Sounds left in the place.
