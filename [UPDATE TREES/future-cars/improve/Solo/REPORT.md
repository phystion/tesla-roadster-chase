# First-person cabins for the Lambro Solo and the Devlo X (phase 1: files and pictures)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

Folders: `...\future-cars\improve\Solo\` and `...\improve\Devlo\`. Each has `model.py` (Blender 5.2, headless), `DESIGN.md`, `export\` (9 OBJs, `report.json` with triangles, sha256, what changed and the full proof, plus `proposal.json`), `renders\`, `tools\` and `work\` (scratch). Nothing was written anywhere else.

The proof is measured by `tools\checks.py` (in `export\report.json` under "proof"), using systems3 section 8's definitions where they apply.

## Lambro Solo

**What it is.** The game's seats (hips x -/+1.30, z 0.60, head top 3.83) lie behind the one-seat canopy, which is x -1.6 to 1.6 and ends at z -0.04. Today both dummy heads stand through the deck: least distance 0.0, and 27 / 26 of 40 rays up from the head's top meet nothing.

The proposal: two glass lobes carry the canopy back over both seats, either side of the spine. The spine keeps its two red lights. Each lobe has:
- a top from 4.03 at the front to 3.97 at z 1.8;
- a 60-degree side facet down to the deck at |x| 2.34;
- a 25-degree rear slope to the deck at z 3.0;
- a front facet slanting up from the canopy's rear edge.

Inside: two seats at x -/+1.30, door cards, a console, and a rear bulkhead (two-sided, because it shows through the lobes' rear glass). These are in the cabin colour. In dark Trim: a long low dash, the floor, a headliner under the spine, the doors' top band and the steering column.

**Row numbers**
```
eye = Vector3.new(-1.30, 3.60, 0.75), eyePassenger = Vector3.new(1.30, 3.60, 0.75),
yoke = { at = Vector3.new(-1.30, 2.62, -0.88), tilt = 20 },
screen = { at = Vector3.new(0.08, 2.74, -0.98), yaw = 28, tilt = 14, width = 1.1, stalk = Vector3.new(0.06, 2.38, -1.40) },
```
Size, wheels, arch, jets, thrusters, hit and glow are unchanged.

**What changed, by mesh**

| Role | Triangles | Change |
|---|---|---|
| Paint | 4,276 -> 4,279 | Cut exactly at box faces: the deck's flanks over the seats (\|x\| 0.86 to 2.08, z -0.02 to 2.20, above y 2.9) and the two wings over the canopy's rear corners (\|x\| 0.44 to 1.36, z -0.97 to -0.02, above y 3.7). |
| Trim | 3,703 -> 4,363 | A dark slat inside the cut region removed. The canopy frame bars moved in from the old Interior (88 of 92 triangles, exact), without the bar between canopy and lobes. The dark cabin pieces added. |
| Glass | 86 -> 202 | The two lobes added; the canopy's own glass is untouched. |
| Interior | 442 -> 738 | All new. |
| Accent, HeadLamp, TailLamp, Rim, Tyre | same | Byte-identical. |

Whole car: 9,919 -> 10,994 triangles (11,513 counting the unused Rim and Tyre). The largest mesh is 4,363.

sha256 of the export:
- Paint `9621514e3d67e45b25404525f5b120cd144756728cb645b23e1c493cd1ce086c`
- Trim `abe71656918d60d556622e320fee726786f436e6d7a62028b5bb48689b3b1ae2`
- Glass `d681c8e2add78fd21ef9858696d647140c0f09cd464ff3457d99ed1f505c3eae`
- Interior `5b2ce6055a2fd178ba519717f90857feada028734a578e161828162e7caf736b`
- Unchanged, equal to the upload: Accent `cd525c8e…6d57`, HeadLamp `85da871d…41fb`, TailLamp `2bfe89c8…2b624`, Rim `d300089a…a652`, Tyre `004f7a85…83ea`.

**Measured proof**

| Measure | Driver | Passenger |
|---|---|---|
| Head, least distance inside the shell (today 0.0) | 0.083 | 0.081 |
| Roof over the head, lowest | 3.966 | 3.934 |
| Rays up from the head top that meet nothing (today 27 / 26) | 0 | 0 |
| Shoulders, least distance | 0.103 | 0.015 (an old surface, same as today) |
| Legs clear: thighs / shins / feet | 0.100 / 0.008 / 0.020 | 0.001 / 0.008 / 0.020 |

- The passenger's thighs touch an old body surface on the right side by 0.001 (today 0.002). The shins and feet values are the floor.
- **Yoke:** its swept solid over a full turn hits nothing of the car; least gap 0.024.
- **Screen:**
  - all 50 display points seen past the car and the unturned yoke;
  - 12.5 degrees off its normal, 2.35 away;
  - the 16:9 corners reach 1.02 and the 19.5:9 corners 1.193 (the Roadster's own screen reaches 1.20);
  - the rim sits 6.1 degrees under the car's own line (the Roadster: 4.2);
  - clear of the yoke's sweep by 0.403 and of the stand-in arm capsules by 0.078 (the driver's forearm);
  - the passenger sees its centre at 60.7 degrees.
- **Road share** (Solara's way, pitch -8): 0.121, against the Solara's 0.098 and today's 0.014. At the game's pitch of -5 it is 0.176. The passenger's is 0.123.
- **Where the road starts:**

| Bearing | Line (deg) | Road from (studs) | Today |
|---|---|---|---|
| straight ahead | -6.2 | 33 | -4.8 (41) |
| 20 left | -7.5 | 27 | — |
| 20 right | -5.7 | 36 | a frame bar up to +7.3 |

- **Wheels:** the new pieces clear the tyres, with the fronts steered -/+30 and the 0.094 arch rise: FL 0.151, FR 0.052, RL 0.992, RR 0.993.
- **Outline:** side 1 of 322 samples moved (0.013, an old interior piece that poked through the glass); plan 0 of 322; front/rear 53 of 137 moved, up to 0.651.

**Pictures** (`renders\`): `summary.png`, `fp_before.png` (matches the old Roblox still), `fp_after.png`, `fp_after_right.png`, `fp_after_passenger.png`, `cabin.png`, `outside_before_after.png`, `seats_before_after.png`.

**Weak points**
- The outside is not identical: the lobes, the missing wings, and the cabin visible through the glass behind the canopy.
- The road shows from about 33 studs ahead.
- The eye sits above the canopy's own left side glass, so the white sill and fender fill the lower left.
- The cabin is plain flat panels with no light lines.
- Tight spots: the right front tyre is 0.052 from the cabin at full lock; the forearm capsule is 0.078 from the screen; the screen reaches 2% past the 16:9 edge.
- Colours depend on the template:
  - the Interior has white vertex colours and needs KitRole "Interior" (Ivory by default); without it the cabin draws pure white;
  - the Trim keeps its 0.0667 vertex colour, so the template is unchanged, but the frame bars go from dark blue-grey to near-black.

## Devlo X

**What I found.** The cabin sits ahead of the game's seat: its own seats are at x -/+1.1, the cushions span z -2.1 to -0.9, and its rear wall is at z -0.2. The game's seat lies under the engine cover:
- the dummy's head has all 40 of 40 rays open above it, both today and in this proposal;
- a rounded Roblox head there has 624 of about 1,000 surface points with nothing over them;
- the view from the game's seated head is from on top of the engine cover (`fp_at_game_seat.png`).

Inside the Devlo's own cabin, a rounded head fits under the roof only up to 3.40 high at x -1.10, or 3.50 at x -0.90. So no file change can hold a 3.83 head without changing the outside.

**Smallest honest change, proposed but not done**
- **(A) Code:** give each car its own seat place and head limit. That touches VehicleService's SEATS, CharacterService's MaxHead, DriverPose's hip, and Visuals.cameraInside's cabin box. For the Devlo: hips at about (-1.0, 0.88, -1.0), head limit 3.45, the avatar about 13% smaller. Its own seat shells would need replacing by low seats, which means a Trim upload.
- **(B) Body:** the roof would have to rise 0.6 to 1.3 over |x| 0.75 to 1.85, z 0.4 to 2.1. That is a different car.

**The cabin view I built.** The eye is on the driver's side of the real cabin. The lumpy blocks (the whole uploaded Interior, 28 triangles) are removed. The new Interior is 152 triangles: the yoke's column (2.26 long, running into the dash's foot at (-1.10, 1.85, -4.08)) with a shroud, and a new centre console; the screen's stalk comes out of the console. The Interior keeps the old 0.1059 vertex colour on purpose, so today's template draws it dark (27, 27, 27).

**Row numbers**
```
eye = Vector3.new(-1.10, 3.50, -0.60), eyePassenger = Vector3.new(1.10, 3.50, -0.60),
yoke = { at = Vector3.new(-1.10, 2.62, -1.95), tilt = 20 },
screen = { at = Vector3.new(0.35, 2.40, -2.80), yaw = 22, tilt = 24, width = 1.2, stalk = Vector3.new(0.15, 1.80, -3.05) },
```
The old screen spot would stand into the road view and be hidden by the yoke from this eye.

**Meshes:** only the Interior changed, 28 -> 152 triangles, sha256 `4a208c562b1b4c9712b8f92db35e5c403a30c5af505c19e09f8dbe1a43847558`. Paint, Trim, Accent, HeadLamp, TailLamp, Glass, Rim and Tyre are byte-identical (sha256 in `export\report.json`). Whole car: 9,917 -> 10,041 triangles (10,558 with Rim and Tyre).

**Measured proof**
- **Yoke:** its swept solid hits nothing; least gap 0.427.
- **Screen:**
  - all 50 points seen;
  - 10.6 degrees off its normal, 2.84 away;
  - the 16:9 corners reach 0.899, so it is fully inside; the 19.5:9 corners reach 1.096;
  - the rim is 6.6 degrees under the car's line;
  - clear of the yoke's sweep by 1.037 and of the arm capsules by 0.688;
  - the passenger sees it at 37.3 degrees.
- **Road share:** 0.086, against today's 0.057 and the Solara's 0.098. At pitch -5 it is 0.136; the passenger's is 0.086.
- **Where the road starts:**

| Bearing | Line (deg) | Road from (studs) |
|---|---|---|
| straight ahead | -10.5 | 19 |
| 20 left | -8.4 | 24 |
| 20 right | -9.4 | 21 |

- **Wheels:** the new pieces are 0.571 from the front-left tyre (0.549 at the arch rise); the other wheels are out of reach.
- **Outline:** 0 samples moved from the side, the front or above.

**Pictures** (`renders\`): `summary.png`, `fp_before.png` (matches the old still, screen included), `fp_after.png`, `fp_after_right.png`, `fp_after_passenger.png`, `fp_at_game_seat.png`, `cabin.png`, `outside_before_after.png`, `seats_before_after.png`.

**Weak points**
- The avatar is not held until (A) or (B) is done: its head stays through the engine cover, as today. That shows in talk shots and the garage, never in first person.
- The eye is 1.7 to 2.0 ahead of where the game puts the head.
- Road share 0.086, below the Solara's 0.098.
- The steering column is long.
- The body's wiper stays in view.

## Not verified
- Nothing ran in Roblox: not the live screen, the yoke, the avatars, the template colours, or the systems3 Studio check itself.
- My numbers re-implement that check's definitions in Blender against the exported OBJs, with the yoke drawn as the Roadster's yoke part by part.
- The dummies and capsules are the project's stand-ins, not real avatars.
