# Lambro Solo: a cabin round the game's seats (phase 1, files + pictures)

Script: `model.py` (Blender 5.2, headless; it edits the uploaded OBJs, never remodels them). Proof: `tools\checks.py`
(output `work\checks_final.json`, copied into `export\report.json`). Pictures: `tools\deliver.py` -> `renders\`.

## Why the Solo needed more than an interior

The game seats every driver with the hips at x -1.30, z +0.60 and the head's top at 3.83 (the passenger at x +1.30).
The Solo is a one-seat car: a narrow canopy on the centre line (x -1.6 .. 1.6) that ends at z -0.04, its own seat at
z -1.32. The game's seats lie behind the canopy, under the deck's sloping flanks (3.75 at x -1.3, 3.3 at x -1.85). Measured
with the project's seated dummy (head box 1.1 wide, top 3.83): today both heads stand through the deck (least distance
0.0; 27 / 26 of 40 rays up from the head's top meet nothing). Under the canopy it would be no better: its glass is 3.45
high at x -1.3. No eye position fixes that, so the smallest honest change touches the body over the two heads.

## What the cabin is

- **Two glass lobes** carry the canopy back over the two seats, one each side of the white spine (which keeps its two red
  lights): a top at 4.03 falling to 3.97 at z 1.8, a 60-degree side facet to the deck's outer flat at |x| 2.34, a 25-degree
  rear slope drawn in to the deck at z 3.0, a front facet slanting up from the canopy's rear edge. Same dark glass as the
  canopy (one Glass mesh: the game hides all of it in first person).
- **Inside:** two sports seats at x -+1.30 (the game's seat: cushion top 0.88, back reclined 18 degrees, headrests), door
  cards, a console, a rear bulkhead at z 2.25 (two-sided: it is seen through the lobes' rear glass), a long low dark dash
  under the canopy (lip 2.80 at z -1.30 rising to 2.93 at the canopy's front), a dark floor, a dark headliner under the
  spine, the dark top band of the doors, the yoke's column stub. Cabin colour (Interior) for seats, door cards, console,
  bulkhead; dark (Trim) for dash, floor, headliner, door tops, column, as the Roadster's and our own cars' cabins.
- **First person** from (-1.30, 3.60, 0.75): the front of the seated head, at the top of the project's 3.45 .. 3.65 eye
  heights (a lower eye sees less road over the Solo's high canopy base). The view: the road over the canopy's frame and
  the bonnet, the Roadster's yoke whole at the bottom, the centre screen right of it (all but its right 2 % inside the 16:9 rest picture).

## What changed, mesh by mesh

| Role | Triangles | Change |
|---|---|---|
| Paint | 4,276 -> 4,279 | cut exactly at box faces: the deck's flank over each seat (|x| 0.86 .. 2.08, z -0.02 .. 2.20, above y 2.90) and the brow's two wings over the canopy's rear shoulders (|x| 0.44 .. 1.36, z -0.97 .. -0.02, above y 3.70: they stood in the lobes' front and hung in the driver's upper view as loose shards); nothing added |
| Trim | 3,703 -> 4,363 | a dark slat inside the flank region cut; the canopy's frame bars moved in from the old Interior (88 of 92 triangles, positions and normals exact; the 4 of their rear arch between canopy and lobes dropped: it crossed the driver's view at eye height); the dark cabin pieces added (flat-shaded) |
| Glass | 86 -> 202 | the two lobes added; the canopy's own glass untouched |
| Interior | 442 -> 738 | all new (the old one-seat tub, its mangled wheel and the frame bars are gone from it) |
| Accent, HeadLamp, TailLamp, Rim, Tyre | same | byte for byte the uploaded files (sha256 in `export\report.json`) |

Whole car 9,919 -> 10,994 triangles (Rim / Tyre, 519, are not drawn in game: the Roadster's wheel is).

## Colours the template must give (phase 2)

- Interior is written with white vertex colours: it needs KitRole "Interior" (the player's cabin colour; Ivory by default),
  as `improve\round6\tools\kit_from_meshes2.lua` gives our own cars. With today's Solo template (Interior WHITE, no KitRole)
  the cabin would draw pure white.
- Trim keeps the uploaded Trim's vertex colour (0.0667) on every triangle, so today's template (Trim WHITE x that = 17,17,17)
  draws it as before. The canopy's frame bars therefore go from the old Interior's (27, 41, 53) to (17, 17, 17): darker,
  bluish tint gone.

## Row numbers (BodyKits)

```
eye = Vector3.new(-1.30, 3.60, 0.75),
eyePassenger = Vector3.new(1.30, 3.60, 0.75),
yoke = { at = Vector3.new(-1.30, 2.62, -0.88), tilt = 20 },
screen = { at = Vector3.new(0.08, 2.74, -0.98), yaw = 28, tilt = 14, width = 1.1, stalk = Vector3.new(0.06, 2.38, -1.40) },
```
Size, wheels, arch, jets, thrusters, hit and glow are unchanged (the plan and the side silhouette did not move).

## Weak points (honest)

1. It does not look the same from outside, though it is close: the rear/front silhouette over |x| 0.9 .. 2.3 rises up to
   0.65 (the lobes), the brow's wings are gone, and the deck behind the canopy is now glass with the seats seen through it.
   The side silhouette (1 of 322 samples moved, 0.013) and the plan (0 of 322) are unchanged.
2. The road shows from about 33 studs ahead: the canopy's base (2.98) and the bonnet set the car's own line at -6.2
   degrees straight ahead (-7.5 at 20 degrees left: 27 studs; -5.7 at 20 right: 36 studs; today's row eye: -4.8, 41 studs,
   and a frame bar standing to +7.3 degrees at 20 right). The lower half of the rest picture is mostly dash and bonnet;
   the road share 0.121 (Solara 0.098, today 0.014) is earned partly past the sills.
3. The eye sits above the canopy's own left side glass (3.3 .. 3.45 there): the driver looks over the canopy's left
   shoulder, the white sill and fender fill the lower left.
4. The cabin is plain: flat panels, no light lines (Accent was left untouched to keep the uploads to four).
5. Tight spots: the right front tyre at full lock 0.052 from the footwell's wall; the stand-in forearm capsule 0.078 from
   the screen (the first-person arms are off in the game); the screen's right edge reaches 1.02 of the 16:9 rest picture
   (2 % past its edge; the Roadster's own screen reaches 1.20).
6. Nothing was seen in Roblox (no Studio in phase 1): the pictures are Blender drawing every face one-sided, as Roblox does.

## Per-car seats (SEATS 2026-11-24): the one-seat Solo on its own seat (`model_solo.py`, `export_solo\`)

The game now seats the driver on the row's `seat`: here centred, the seat of the pants on 1.33, the body scaled so the
head's box (through the joints, neck level) tops out at 4.05: the default R15 at x0.745. The lobed two-seat proposal above
stays as it is in `export\`; this one keeps today's outside (no lobes) and changes only the Interior: **one upload,
Interior** (`NC_TRC_Car_Solo2_Interior`).

- **The stand-in:** `tools\r15.py` (the default R15 from Roblox's own rig file, seated by the staged seat code's rules; see
  the Devlo's DESIGN). On today's meshes it gives seats1's numbers: head 0.12 under the canopy (box) / 0.17 (round), the
  thighs and feet standing through the tub's walls (the tub is 1.4 wide; the thighs and feet 1.5 .. 1.58 wide).
- **The cockpit (Interior, 789 triangles; today 442):** today's canopy frame (k1, 92 triangles) and today's tub (k0) are
  kept exactly except inside |x| < 0.95, z -3.0 .. -0.15 under the tub's own flared ledge: there the narrow walls and the
  ledge's inner part are cut away (exact clipping in 11 slices; the ledge's new inner edge stands at x -+0.95). New: walls
  at x -+0.95 up to that edge, closing caps at z -3.0 and -0.15, the floor at today's height (1.18), a seat fitted to the
  seated body (the cushion under the thighs' underside, rising 12 degrees, bolsters beside them; a back reclined 18
  degrees 0.01 behind the torso, low side wings; a headrest 0.02 behind the head), a binnacle on the centre line from
  inside the dash back over the footwell (0.48 wide, its rear end round the column, its top stepping down ahead of it),
  the yoke's column into it (0.5 long). Today's seat, floor, headrest pieces and the mangled wheel (k2 .. k10) are gone.
  One colour, today's (27, 41, 53); the template is unchanged.
- **Row:**
```
eye = Vector3.new(0, 3.759, -0.9),
yoke = { at = Vector3.new(0, 3, -1.95), tilt = 20 },
screen = { at = Vector3.new(0, 3.02, -2.78), yaw = 0, tilt = 36, width = 0.8, stalk = Vector3.new(0, 2.68, -2.88) },
seat = { hip = Vector3.new(0, 1.85, -1), passenger = false, headTop = 4.05, elbow = Vector3.new(-1, -1, 0) },
```
  `passenger = false` is not supported by the seat code yet (seats1 section 3): until it is, the passenger seat sits on the
  driver's spot mirrored (the same place). The yoke is the nearest centre-line place where both hands reach the grips; the
  elbows point down and in (with (-0.4, -1, 0) the upper arms stood 0.033 into the ledge).
- **Proof** (`export_solo\checks.json`, `row.json`): head 0.123 under the canopy's outside (round head 0.172), 0.061 under
  its underside; shoulders 0.072 clear of the tub, 0.63 inside the skin; the seat of the pants 0.06 into the cushion; the
  soles 0.09 over the floor; the thighs against the bolsters (0.002), the calves on the cushion's front edge; the hands on
  the grips (0.000); the yoke's full turn clears the car by 0.394 and the legs by 0.309; the screen: 50 of 50 points seen,
  14.7 degrees off its face, corners 0.593 (16:9) / 0.723 (phone), its top 4.8 degrees under the car's own line, 0.64 from
  the yoke's sweep, 0.61 from the body, 0.04 off the binnacle; road share 0.132 at pitch -8 (today's row eye 0.014, Solara
  0.098), 0.182 at the rest pitch -5; the road from 21 studs ahead at -20 / 0 / +20 degrees; the outline unchanged (0 of
  781 samples); outside pictures 0.11 % / 0.05 % / 0.09 % of pixels changed (the cockpit through the canopy).
- **Weak points:** the canopy's own frame bars (kept: they are the outside's) cross the upper half of the first-person
  view; the screen sits low and small in the picture (0.8 wide, 2.0 from the eye) because the space between the yoke's
  hub and the car's line is tight; the cockpit is plain (flat panels, one colour), as today's was.
