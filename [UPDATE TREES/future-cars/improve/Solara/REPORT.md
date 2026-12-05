# Solara, round 10: the wedge prow (the front redone after round 9 failed in Roblox): report

(Written by the Fable subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

Round 9's report is kept as `renders\rounds\round9\REPORT_round9.md`, its files as `export_round9_prow\`, and its model as `renders\rounds\round9\model_round9.py`.

## The front in four sentences
- The front is one flat wedge across the whole car: one plane from the leading edge (1.20 high at the point, z -8.60) up to the tops of the front wheels (2.78 at z -5.97). It holds the leading edge's two arms and both fenders' tops, then rolls level over the wheels and climbs on to round 8's fender tops at the windscreen pillars' feet.
- The bonnet is an arrow sunk into that wedge. It starts with no width and no depth at the point, has a hard keel (one straight line from the point to round 8's cowl) with two flat halves falling from it, and a flat inner slope of about 45 degrees each side. Its corner stands beside each wheel's front before it runs straight back into the windscreen base's corners.
- The leading edge is a V in plan and from ahead: it climbs from 1.20 at the point to 1.80 at the nose face's corners. Under it sit a thin body-colour lip, one unbroken light blade (amber in the middle, white head lamps at its two ends, one slot, no gap), a dark raked nose face and a dark splitter.
- The sill line climbs each cheek to the blade's end, so the dark underbody sweeps up into the nose and the body colour comes to a point at the lamp. From z -3.17 back the car is round 8 exactly.

## Round 9's four faults, and what was done about each
1. **Lumpy, not sharp.**
   - Reproduced first. `tools\honest.py` rebuilds every exported OBJ vertex for vertex with its own `vn` (no welding, no auto-smooth) under one hard sun and a flat sky. Round 9 drawn that way shows the soft patches of the Roblox stills (`renders\round10\extra\r9_*.png`).
   - Measured on the files: round 9's top faces ahead of z -6.3 have no area shaded flat, with corner normals up to 27.7 degrees off their faces. Round 10's have 95 % of their area within 0.2 degrees; the rest lies just behind the arrow's corner, at most 2.9.
   - Every designed crease is a hard edge on the files (proof below).
2. **Two fender towers.** The fenders' tops are the wedge itself, flat out to the car's sides, falling in one straight line (side view) to the leading edge. There are no box fronts and no upright inner walls.
3. **Two styles.** The front's hard lines are the body's own carried on (the crest into the pillar's foot and the beltline, the sill line, the windscreen base's corners), plus the keel and the arrow. The wedge rolls smoothly, with no fold across it, into round 8's fender tops.
4. **The light line in three pieces.** It is one slot cut by one cutter. The amber and the white are two materials on the same slot's faces and meet on a shared edge.

## Triangles (as exported)
| Mesh | Triangles | File |
|---|---|---|
| Paint | 4,341 | new |
| Trim | 3,682 | new |
| Accent | 563 | new |
| HeadLamp | 84 | new |
| TailLamp | 146 | round 8's uploaded file, byte for byte |
| Glass | 204 | round 8's uploaded file, byte for byte |
| Interior | 1,464 | round 8's uploaded file, byte for byte |
| **Total** | **10,484** | budget 12,000; NOW 10,958; largest mesh 4,341 of 10,000 |

The OBJ form, roles and names are as before (`v x y z 1 1 1`, one `vn` per vertex, `f a/a/a`, `# center` / `# size` lines).

New `# center` / `# size` lines:
| Mesh | center | size |
|---|---|---|
| Paint | (0, 2.17324, -0.125) | (6.82326, 2.44498, 16.95) |
| Trim | (0, 2.309965, -0.140485) | (6.82326, 3.99993, 16.91839) |
| Accent | (0, 1.61857, -0.125) | (6.28, 1.72286, 16.95) |
| HeadLamp | (0, 1.5345, -7.82014) | (3.86, 0.329, 0.45972) |

## The three unchanged meshes (sha256; `export\` equals `export_round8_uploaded\`)
- TailLamp.obj `59f7eab2bf234a6b2372e654d1e939909a96c064f827ee7665ed6a344555098c`
- Glass.obj `f35631b443689c1380dfcccabe0391353823fa5dcd41cec9eb74a81e16a72a7f`
- Interior.obj `73a9ebc6f4dbb54399dbb6cd8b035ad724801621af644e3e36975b79eea0a29b`

How they got there:
- TailLamp and Glass came out of the build with the same triangles as round 8's.
- Interior came out as the same surface with 25 / 17 triangles split along other diagonals (as in round 9), so round 8's file is kept.
- The build fails if any of the three hashes differs.

The new files:
- Paint `009417bd355411e35baa1e7a4361283a7b06dbcc5f65e48789dcda56d4440a51`
- Trim `004ce6f86af9b4122903eda947e4fc22915e4ffbd822d7d453122b21b1a41af9`
- Accent `be21b3291c639cc4defee2e6548f7f944e38d631fecf3a03622d8680ac352588`
- HeadLamp `731609a484ab6a5b1f86f9d40c7ad9aa4003f49cc66c81cde5dc78c3a6a434fa`

Two full runs gave the same four files. Also checked: `model.py -- --front NOW --export-to …` still writes all seven of round 8's uploaded files byte for byte, and `--front A` writes round 9's Paint, Trim, Accent and HeadLamp byte for byte. Nothing shared was disturbed.

## The creases, proved on the exported OBJs
Run with `python -I tools\check_normals.py export`; the output is kept as `export\normals_proof.txt` / `.json`, and the creases' own lines as `export\creases.json`.

How an edge is read:
- Positions are welded at 1e-4 across all the role meshes. An edge with two triangles on it has, at each end, the normal each triangle uses there.
- HARD: the two normals differ at both ends by more than 2 degrees. In this OBJ form that means the vertices are split.
- FADING: they differ at one end only (a crease dying into a smooth surface).
- SMOOTH: the same normal at both ends.
- Lengths are both sides of the car together, in studs.

| Designed crease | Length | Found as two-sided edges | Hard | Fading | Smooth | Normals apart (min / median / max, degrees) | Between |
|---|---|---|---|---|---|---|---|
| keel | 4.57 | 4.57 | 4.32 | 0.26 | 0.00 | 7.2 / 17.7 / 17.7 | Paint, Paint |
| arrow's edges | 11.93 | 11.93 | 11.93 | 0 | 0.00 | 50.6 / 56.9 / 72.9 | Paint, Paint |
| fender tops' inner edges | 13.43 | 13.43 | 13.43 | 0 | 0.00 | 38.9 / 46.3 / 59.6 | Paint, Paint |
| inner slopes' fold at the arrow's corner | 2.85 | 2.85 | 2.85 | 0 | 0.00 | 21.5 / 26.1 / 33.8 | Paint, Paint |
| shoulders' top edges (cheek and fender side) | 10.72 | 10.72 | 10.72 | 0 | 0.00 | 57.0 / 66.7 / 79.0 | Paint, Paint |
| crest (round 8's own; whole car) | 30.03 | 30.03 | 29.51 | 0.52 | 0.00 | 3.0 / 11.9 / 40.2 | Paint, Paint |
| sill line (whole car) | 33.37 | 19.81 | 19.81 | 0 | 0.00 | 21.6 / 36.4 / 51.7 | Paint, Trim |
| floor's edge (whole car) | 32.31 | 22.10 | 22.10 | 0 | 0.00 | 31.2 / 38.0 / 71.1 | Trim, Trim |
| nose face's outline (leading edge and the face's sides) | 10.97 | 7.49 | 7.49 | 0 | 0.00 | 2.4 / 13.2 / 62.6 | Paint, Paint; Trim, Trim |
| prow stem (the nose face's centre line) | 0.84 | 0.56 | 0.56 | 0 | 0.00 | 48.3 / 53.1 / 64.5 | Paint, Paint; Trim, Trim |

- **No normal is averaged across a crease:** the Smooth column is 0.00 for every one.
- **Where "Found" is under "Length":** the line is cut away or covered there. The wheel arches take about 13 studs of the sill line and 10 of the floor's edge. The light blade's slot and the splitter take parts of the nose face's outline and stem.
- **The two Fading stretches are designed:**
  - the keel's last 0.26, where it dies into round 8's cowl (z -4.15);
  - the crest's first 0.26 a side, where it rises out of the flat wedge over the wheel (z -6.0 to -5.8). Ahead of that the crest lies in the wedge and is no crease.
- **No accidental hard edge:** between two paint faces ahead of z -3.17, edges that are hard but not on that list: 0.
- **No smooth-shaded fold:** folds of more than 25 degrees shaded smooth there: 0 (round 9: 20 edges, 3.7 studs; NOW: 28 edges, 7.3 studs).
- **How flat the flat faces are shaded** (`tools\flatness.py`):
  - Top faces ahead of z -6.3: 95.3 % of their area has corner normals within 0.2 degrees of the face, all within 2.9 (round 9: 0 %, up to 27.7; NOW: 0 %, up to 33.1).
  - The body-colour lip: all within 0.7.
  - Behind the arrow's corner the sheets curve (the roll over the wheel, the turn into round 8): corner normals up to 8.4 degrees off there, as on the rest of the car.
- **No flipped face:**
  - Faces whose corner normals point against them: 0 of 10,484.
  - Every two-sided edge is run in opposite directions by its two faces except 18, all inside Glass.obj (round 8's own file, not mine to change).
  - Signed volume of the car without the glass: +137.9.

## Full-lock clearance
Method (the model's own): the tyre solid against every body surface sampled every 0.03, at 17 steering angles from -32 to +32 degrees.

| | Round 10 | NOW by the same method (rebuilt and measured in this session) |
|---|---|---|
| Front wheel, at rest | 0.188 | 0.188 |
| Front wheel, least over the whole steering sweep | 0.185 | 0.185 |
| Rise before a front tyre touches | 0.26 | 0.26 |
| Rear wheel | 0.141 | not re-measured |

- The swept wheel cutter is round 8's, unchanged.
- Rays straight down over the front fenders that meet the wheel well before paint: 0 of 6,088.
- Pictures with the wheels at full lock either way: `renders\round10\extra\r10steerL_steer.png`, `r10steerR_steer.png`.

## Road share from the driver's seat (the method round 9 used: `fp_view`)
| | Road | Road rays of 2,592 | Fenders | Bonnet | Cabin | Upper half: header / pillars and rails / clear |
|---|---|---|---|---|---|---|
| NOW (rebuilt in this session) | 0.098 | 254 | 0.031 | 0.038 | 0.833 | 0.000 / 0.119 / 0.881 |
| Round 9 | 0.104 | 269 | 0.029 | 0.034 | 0.833 | 0.000 / 0.118 / 0.882 |
| **Round 10** | **0.098** | **255** | 0.029 | 0.040 | 0.833 | 0.000 / 0.116 / 0.884 |

The aim (0.098 or more) is met by one ray.

What it cost:
- Of the 254 road rays on the uploaded car, 224 are through the left side window and are fixed. Only 30 are over the bonnet, in the top two of the lower view's 27 rows (8 to 11 degrees down).
- The wedge plane stands above those sight lines between z -7.0 and the wheels. Wherever the driver must see past it, the low arrow has to be there instead.

Measured on the way:
| Variant | Road rays | Road share | Note |
|---|---|---|---|
| Slim straight-sided arrow from the point to the wheels' tops | 240 to 246 | 0.093 to 0.095 | the cleanest drawing |
| Arrow's corner at the wheels' fronts (x 2.10 at z -6.40), keel on one straight low line | 255 | 0.098 | as built |
| Wide channel with steep walls | 255 | 0.098 | two rails with a valley again |

So the arrow has a corner beside each wheel, and the fender tops stand 0.99 over the keel at the front axle (NOW 1.02). That difference could not be made "a few tenths" without going to about 0.093 or under. It is drawn instead: a hard arrow, slopes of about 45 degrees, the fender tops flat in the wedge. For the straight arrow at 0.095, change two knots in `R10_P` ("inner" and "arrow": the corner's z from -6.40 to about -5.5).

## The game row: what changes against `Solara` (ready to paste)
```lua
size = Vector3.new(6.823, 4.31, 16.95),
hit = { 3.14, 7.73 },
glow = { halfX = 3.46, front = -8.55, back = 8.35, corner = 0.5, sillX = 2.26, sillY = 0.38, endY = 0.26, noseW = 2.0, tailW = 4.29, tailZ = 7.95,
	sideZ0 = -3.19, sideZ1 = 3.37, trailX = 2.83, trailZ = 5.55 },
```
| Field | `Solara` row | Round 10 | Why |
|---|---|---|---|
| size (W, H, L) | 6.824, 4.31, 16.77 | 6.823, 4.31, 16.95 | the point stands at z -8.60 (was -8.35, with the splitter at -8.42); width by the same rule |
| hit (half width, half length) | 3.14, 7.65 | 3.14, 7.73 | the same rule (0.4605 x width, 0.45625 x length); keeping 7.65 is also defensible, the box then ends 0.95 short of the point instead of 0.87 |
| glow.front | -8.3 | -8.55 | where the plan becomes 0.1 wide (the point itself is at -8.60) |
| glow.endY | 0.32 | 0.26 | the nose's underside at the strip (the splitter's bottom, 0.31) less 0.05 |
| glow.noseW | 4.72 | 2.0 | the plan's width at the nose strip (z = front + 0.75), less 0.2: a pointed nose |

Unchanged:
- wheels: FL / FR (-/+2.83, 1.35, -4.90), radius 1.35, steering; RL / RR (-/+2.83, 1.35, 5.00), radius 1.35
- arch 1.59, jets, thrusters
- eye (-1.30, 3.45, 1.05), eyePassenger
- the rest of glow: halfX 3.46, back 8.35, corner 0.5, sillX 2.26, sillY 0.38, tailW 4.29, tailZ 7.95, sideZ0 -3.19, sideZ1 3.37, trailX 2.83, trailZ 5.55
- accent (255, 128, 24), trim (30, 31, 35)
- wing (0, 2.68, 7.00) width 4.6; yoke (-1.30, 2.60, -0.36) tilt 20; plate (0, 1.50, 8.214)

The head lamps (HeadLamp) are now the blade's two ends: x 1.10 to 1.93 each side, y 1.37 to 1.70, z -8.05 to -7.59 (mesh centre (0, 1.5345, -7.82)). The amber blade between them is Accent.

## The front's numbers
| Where | z | Height |
|---|---|---|
| The point (leading edge, centre) | -8.60 | 1.20 |
| Nose face's corners (x 2.00): leading edge | -7.60 | 1.80 |
| Wedge at the arrow's corner (x 2.10 and out) | -6.40 | 2.52 (keel there 1.72) |
| Wedge where the roll starts | -5.97 | 2.78 |
| Fender top over the front axle: crest / inner edge | -4.90 | 3.18 / 3.07 (keel 2.08; NOW crest 3.24, centre 2.22) |
| | -4.15 | 3.26 |
| Windscreen pillar's foot (round 8's) | -3.17 | 3.36 (cowl centre 2.49) |

- **Leading edge:** back 0.50 per stud out (63 degrees to the centre line each side), up 0.30 per stud out (17 degrees from ahead).
- **Wedge:** 0.60 up per stud of z (31 degrees), 0.06 to 0.08 over the swept tyre's top all the way.
- **Keel:** 13.4 degrees. The arrow's halves fall 9 degrees from it to the corner. Inner slopes are 43 degrees at the corner and 46 over the axle.
- **Light blade:** 0.08 tall, 0.05 deep, 0.08 under the leading edge, x -1.93 to 1.93. Amber for |x| under 1.10 (2.46 long on the face), white 0.93 long each end.
- **Nose face:** raked back 0.20 at its foot.
- **Splitter:** y 0.31 to 0.50 (the car's lowest point 0.31, limit 0.25), its front edge 0.03 behind the leading edge in plan.
- **Sill line on the cheek:** 0.95 at the wheel arch's front, 1.68 at the blade's end.
- **Cheek:** one flat upright face from the nose face's corner to z -6.90, then rounded into the flank.

## Other checks (the full build fails on any of them)
| Check | Result | Limit |
|---|---|---|
| Head / shoulders from the body | 0.256 / 0.26 | 0.15 |
| Canopy over each seat | 4.082 | 4.0 |
| Dash top | 2.55 | 2.75 |
| Yoke disc: points inside the car | 0 of 5,580 | 0 |
| Wing: deck under `at` | -0.003 | 0.0005 |
| Wing: posts under `at` | 0.105 to 0.126 | 0.15 |
| Air under the endplates | 0.146 | 0.1 |
| Header share | 0.000 | 0 |
| See-through rays across | 5 of 3,936 (round 8's own five, at the glass foot and the tail) | |
| See-through rays straight up | 0 of 7,527 | |

- Every role: 0 degenerate, 0 doubled, 0 non-manifold faces. The body is closed after all cuts.
- Mirror: HeadLamp, TailLamp, Glass, Interior have 0 off-mirror vertices. Paint has 3 (at most 0.007, rounding in the cuts). Accent and Trim are as round 8 (the yoke's recess and the dash strip on the driver's side).

## Pictures
All are drawn from `export\` by `tools\honest.py`: the files' own normals, a hard sun, a flat sky.

`renders\round10\`:
- `front3q.png` (the camera of `Solara_prow_front3q.jpg`)
- `front.png`
- `side.png`
- `top.png`
- `fp.png` (the driver's eye, 8 degrees down, 70-degree field, glass hidden; the yoke is a stand-in)
- `nose_closeup.png`
- `front3q_dusk.png`
- `now_vs_round9_vs_round10.png` (the three fronts from the front three-quarter and the straight front, labelled)

`renders\round10\extra\`:
- Round 10 from other places: `r10_front3q_r.png` (the shaded side), `r10_low3q.png`, `r10_high3q.png`, `r10_far3q.png` (30 studs), `r10_chase.png`, `r10_arch.png`, `r10_cowl.png`, `r10_tip.png`, `r10_corner.png`.
- Long lens, true side and front: `r10_sideflat.png`, `r10_frontflat.png`.
- Copies of the seven main views as `r10_<view>.png`.
- Another sun: `r10sunR_front3q.png`, `r10sunR_front.png`.
- Full steering lock: `r10steerL_steer.png`, `r10steerR_steer.png`.
- The same renderer on the other two cars (round 9 comes out lumpy, as in Studio): `now_*.png`, `r9_*.png` (front3q, front, side, top, fp, nose).

## Still weak (honest)
1. **The bonnet is still low between the fenders.** From straight ahead the fender tops stand 0.99 over the keel at the axle. It reads as a wedge with a drawn arrow, not as towers, but it is not one unbroken surface, and it cannot be at this road share.
2. **The arrow's inner slope on the side away from the sun is the darkest paint on the nose.** It is a 45-degree face; under a low side sun it is a dark triangle beside the arrow (`renders\round10\nose_closeup.png`, right-hand slope).
3. **The arrow has a corner beside each wheel, and the inner slope folds there.** The straight arrow is cleaner; it costs 9 to 15 road rays.
4. **The front is flat-faced where the tail is rounded.** On top there are three flat faces a side (the wedge, the inner slope, the arrow's half). They are flat and crisp by proof and the lines run on into the body's own, but the nose is more angular than the haunches.
5. **The dark nose face is large and plain** (0.6 tall at the point, 1.1 at the corners), and near black in Roblox.
6. **The white head lamps are short beside the amber** (0.83 each of 3.86 across from ahead). From 30 studs the blade reads as one line, mostly amber.
7. **The blade sits under the lip.** It cannot be seen from above or behind.
8. **The nose is 0.25 longer.** The hit box grows 0.08 if the rule is followed.
9. **Not seen in Roblox, not uploaded.** The renderer reproduced round 9's fault, but Roblox's own highlights and shadow softness will differ from Blender's.

## Not done, and one thing to clean up
- Nothing in Studio, no upload, no game file edited, no subagent. Everything I meant to write is inside the Solara folder.
- **REPORT.md:** my write was refused, so the file on disk is still round 9's text. This report replaces it.
- **A mistake to tidy:** one render run was given a relative output path, and Blender on Windows wrote 32 pictures to `C:\renders\round10\extra\`. I moved all of them into `renders\round10\extra\` and the tool now uses absolute paths. My removal of the three empty folders `C:\renders\round10\extra`, `C:\renders\round10`, `C:\renders` was refused by the safety check, so they are still there, empty, and can be deleted.

## How it is run
Everything is under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Solara\`. Blender 5.2.3 is at `D:\Program Files\Steam\steamapps\common\Blender\blender.exe`.

- `blender --background --python model.py -- --round 10` builds round 10 (FRONTS["R10"]) in about 45 seconds. It:
  - runs every check;
  - writes `export\` (7 OBJs, `report.json`, `creases.json`);
  - copies round 8's three files in and checks their hashes;
  - runs the crease proof on the written files.
- `bash tools\final_renders.sh` makes the pictures above.
- `python -I tools\check_normals.py export` runs the crease proof alone.
- `python -I tools\flatness.py export` prints the flatness table.
- `bash tools\try.sh NAME` does a trial build and its honest renders without touching `export\`.
- `model.py -- --front NOW|A --export-to DIR` builds round 8's or round 9's car again (their files come out byte for byte).
- `tools\fit_camera.py` fitted the stills' cameras. `tools\analyse.py` prints the driver's view as a map and the heights the front may have before it shows from the seat.
