# Orbit, round 8: the wheels tilted outward (2026-11-23)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

The user saw round 7 standing in Roblox: a plain black drum showed, and the lettering and white rim faced the road. Asked "Upload Orbit as it is now, or tilt its wheels outward first so the white rims show?", they answered **"Tilt wheels first"**. Files only: nothing in Studio, no upload.

## The rule
- `BodyKits.flatFrame(w) = CFrame.new(w.at) * CFrame.Angles(0, 0, side * (tilt - 90 deg))`, where side is the sign of `at.X`.
- The knuckle ("HoverWheel" in KitCar) turns about the car's Z axis through `at`, the tyre's middle.
- A right wheel's rim face is the knuckle's +X; a left wheel's is its −X (Visuals turns that tyre half round).
- KitCar spins the tyre slowly about this axle: `tWeld.C0 = Angles(-spin, 0, 0)`, `hoverSpin` 0.2 turns a second.
- Result: the rim's normal is (side·sin t, −cos t, 0). The outboard edge rises and the inboard edge drops.
  - The highest point is the tyre back's outboard edge (the wheel's own "raised inner edge").
  - The lowest point is the rim face's inboard edge ("the outer-lower tyre edge").
- In `model.py`, `wheel_axes` builds this frame; it poses the stand-ins, the clearance cylinders, the tread samples and the rim samples.

## Tilt: 37 degrees, all four wheels (left and right mirrored by the rule)
Measured with `model.py --vis --tilt t,t`. The "far 3/4" columns are the rear wheel from the front 3/4 camera and the front wheel from the rear 3/4 camera.

| tilt | far 3/4 (RR / FR) % | side_y5 mean cos |
|---|---|---|
| 33 | 0 / 0 | 0.345 |
| 34 | 9.5 / 1.9 | 0.361 |
| 35 | 57.4 / 43.3 | 0.378 |
| 37 | 63.2 / 51.0 | 0.410 |
| 40 | 70.2 / 57.0 | 0.457 |
| 45 | 78.1 / 63.2 | 0.532 |

- The far wheels sit at a cliff: at 35 they pass only on the edge, with their points at 79–80 degrees.
- 37 is the least tilt that meets every target with about two degrees in hand. Each extra degree lifts every pod by about 0.025.

## Wheels
- `at`: x ±2.45 and z −4.95 / +4.60 as in round 7; y is front 1.6479, rear 1.7247 (was 1.255 / 1.35).
- Radius 1.25. Tyre widths are front 0.8654 and rear 1.0577, as Kit.wheel builds them.
- **Lowest points:**
  - Bounding cylinder (the tyre part's box corner): 0.550.
  - The game's tyre shape (its rounded outer shoulder): 0.588.
  - The body's own lowest point stays 0.86, at the floor; the wheels hang 0.27–0.31 below it (the hover look).
- **Highest points:** 2.746 front, 2.899 rear.
- **Outermost points:** the tyres reach 3.673 / 3.723; their bounding cylinders 3.709 / 3.767.

## Visibility
Cameras (round 7's): side cameras 20 out at y 2 and 5; 3/4 cameras 22 out at 45 degrees, y 5. FR and RR are the near-side wheels.

**Rim: white disc, sampled evenly over its area**
- A point counts if the rim normal is within 80 degrees of the direction to the camera and nothing of the car is in the way. The wheel's own six bars and cap are part of the rim face and do not block it.
- Mean cosine is over the counted points. Round 7 scored 0 everywhere.

| camera | FR % / mean cos | RR % / mean cos | target |
|---|---|---|---|
| side_y2 | 98.4 / 0.551 | 98.4 / 0.554 | 30 % + cos 0.35 |
| side_y5 | 94.5 / 0.410 | 94.9 / 0.412 | 30 % + cos 0.35 |
| front3q_y5 | 87.2 / 0.285 | 63.2 / 0.199 | 20 % |
| rear3q_y5 | 51.0 / 0.197 | 87.4 / 0.279 | 20 % |

**Stricter reading: the bars blocking the white disc** (reported, not checked)

| camera | FR % | RR % |
|---|---|---|
| side_y2 | 51.5 | 51.6 |
| side_y5 | 43.6 | 44.9 |
| front3q_y5 | 33.0 | 14.0 |
| rear3q_y5 | 11.5 | 32.4 |

Under this reading the far 3/4 wheels fail; about 45 degrees would pass, with pods about 0.2 taller.

**Tread** (still measured, not checked)

| camera | FR r8 | RR r8 | FR r7 | RR r7 |
|---|---|---|---|---|
| side_y2 | 18.5 | 19.8 | 46.6 | 48.6 |
| side_y5 | 17.1 | 16.0 | 46.0 | 48.5 |
| front3q_y5 | 21.5 | 9.0 | 46.0 | 29.0 |
| rear3q_y5 | 8.8 | 12.2 | 26.5 | 36.6 |

The pods cover the upper tread (the plain drum) on purpose. The lower tread band, the lettered sidewall and the rim show.

**Viewing height:** the rims face out and down. From the side they show up to about 37 degrees up. From a 3/4 angle they turn nearly edge-on above about 20 degrees. My standard 3/4 stills sit 19 degrees up; `low_side` (y 2) and `wheel_closeup` (y 3) show the rims.

## Housings
- A 20-sided cylinder around each tilted axle, radius 1.40: 0.15 around the tyre, 0.133 at the flats.
- It runs from 0.15 over the tyre's back (the dark ceiling) along the axle, down and out through the road.
- It clears the whole solid the spinning tyre sweeps.
- It is open along the rim's own direction, so the rim face looks out and down through it.
- Its wall and ceiling are the dark liner. The hub stub runs down the axle to 0.02 off the back.

## Turbine pods (the caps)
- **Shape:** a shroud around each axle, joined onto the body; the outboard 240 degrees of a solid of revolution, with its ends inside the body.
  - Top: 0.09 over the housing's ceiling, domed toward the axle.
  - Side: 0.12 around the housing's wall.
  - A 0.20 crown between top and side.
- **Paint and band:** paint runs down to 0.18 above the lip, then a dark band to the lip. The lip sits 0.12 (front) / 0.18 (rear) along the axle from the wheel's middle. That is above the rim face, so a pod never hides the rim from a camera that faces it.
- **Crowns:** 3.02 front (at x 3.22), 3.17 rear (at x 3.16).
- **Lips** at the outboard side: 2.47 front, 2.50 rear.
- **Pod length along the car:** front −6.47 to −3.43, rear 3.08 to 6.12.
- The front pods rise 0.22 above the bonnet's centre line (2.80 at the wheel); the tilted wheel's raised edge needs that cover. They add humps to the side silhouette and show at the bonnet's corners in first person.
- The rear pods come level with the tail deck (3.18 at the wheel), beside its dark walls.
- The pods' seams with the body are hard edges: one clean valley each.

## Light
The violet line runs along each pod's lip: a notch 0.07 tall and 0.06 deep, its back face lit (Accent), looking out over the rim. It covers the part of the lip that stands clear of the body: front −106 to +57 degrees, rear −62 to +70 from the outboard-up direction.

## Rear haunches
- The haunch tops are now the rear pods' crowned domes, with a highlight roll along the crown and around the side.
- Round 7's crisp crest line is removed; no line was added.
- The tail corners behind the pods are a little fuller: `BULGE` 0.21 at z 6.4 and 0.16 at the Kamm edge, was about 0.13 / 0.10.

## Kept from round 7
- The teardrop plan, the canopy and its crown (Glass holds the same triangles), the tail blade, the Kamm tail, the diffuser and BOOST outlets, and the cabin (Interior is the same surface, re-triangulated). The wing pad and the plate are unchanged.
- The head-lamp blade now ends where the front pods begin: 4.63 wide, was 5.03. Its corner wraps are under the pods.

## Row numbers (OrbitNew)
```lua
size = Vector3.new(7.46, 4.36, 13.8),
	{ corner = "FL", at = Vector3.new(-2.45, 1.6479, -4.95), radius = 1.25, flat = true, tilt = 37, steer = false },
	{ corner = "FR", at = Vector3.new(2.45, 1.6479, -4.95), radius = 1.25, flat = true, tilt = 37, steer = false },
	{ corner = "RL", at = Vector3.new(-2.45, 1.7247, 4.6), radius = 1.25, flat = true, tilt = 37, steer = false },
	{ corner = "RR", at = Vector3.new(2.45, 1.7247, 4.6), radius = 1.25, flat = true, tilt = 37, steer = false },
jets = { Vector3.new(-2.45, 1.6479, -4.95), Vector3.new(2.45, 1.6479, -4.95), Vector3.new(-2.45, 1.7247, 4.6), Vector3.new(2.45, 1.7247, 4.6) },
hit = { 3.73, 6.95 },
glow = { halfX = 3.73, front = -6.85, back = 6.95, corner = 3.15, sillX = 3.1, sillY = 0.86, endY = 0.8, noseW = 3.99, tailW = 3.6, tailZ = 6.35,
	sideZ0 = -3.45, sideZ1 = 3.1, trailX = 2.45, trailZ = 6.15 },
```
- **Was:** size 7.4; y 1.255 / 1.35 with tilt 0; hit 3.7; glow halfX 3.7, corner 3.1, noseW 3.2.
- **Jets:** still at the wheels' middles.
- **Unchanged:** thrusters (±0.82, 1.467, 6.144), eye (−1.3, 3.5, 1.1), eyePassenger, accent, trim, yoke, plate (0, 2.3, 6.751).
- **Wing:** at (0, 3.0479, 5.66), width 4.48, as in round 7; the row says 3.0474.

## Checks (r25): 66 of 66 pass
- **Triangles:** 11,614 total (Paint 3,466, Trim 5,706, Accent 876, HeadLamp 90, TailLamp 30, Glass 792, Interior 654).
- **Mesh quality:** every mesh closed and mirrored, no coplanar overlaps.
- **Body:** lowest point 0.86.
- **Wheels:**
  - No body point inside any tilted cylinder grown 0.12: 0.133 on all four (hub stub aside, gap 0.02).
  - Lowest points 0.550 (cylinder) / 0.588 (tyre), under the body.
  - Each pod covers its tyre's back and its housing closes the inboard side: 0 of 200–202 rays escape.
  - The 8 rim checks pass (the table above).
- **Cabin:**
  - Heads 0.271 / 0.262 clear; glass over the head's centre 4.237 / 4.21.
  - Torsos 0.18; legs clear.
  - Dash top 2.612; yoke disc 0.386 clear.
- **Wing pad and plate:** pass.
- **Enclosure:** shell closed, cabin enclosed, nothing open from below.
- **First person:** the view above the horizon is open; the nose is seen from 6.5 degrees down.
- **Read-back:** every OBJ reads back to its mesh.

## Files
All in `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Orbit\`:
- `model.py` and `DESIGN.md` (round 8 section on top).
- `export\`: round 8's OBJs and `report.json`. Paint, Trim, Accent and HeadLamp changed; Glass and TailLamp are the same triangles as round 7; Interior is the same surface re-triangulated. All differ from `export_uploaded\` (round 5's).
- `export_round7\`: round 7, byte-identical.
- `export_round6\` and `export_uploaded\`: untouched.
- `renders\` (r25):
  - `side`, `low_side`, `front3q_colour`, `rear3q_colour`, `wheel_closeup`, `below`, `silhouette_side`, `old_vs_new_side.png` (round 7 over round 8)
  - `front3q`, `rear3q`, `top`, `front`, `rear`, `housing_FR_no_wheel`, `interior_cutaway`, `interior_cutaway_empty`, `interior_driver`, `wire`, `colours`
- `renders\rounds\`: `*_r24` and `*_r25` copies.
- `renders\rounds\round7\`: round 7's archive (renders, `model_round7.py`, `DESIGN_round7.md`, `report_round7.json`, `REPORT_round7.md`).

## Open points
- The row needs `tilt = 37` and the numbers above for the preview template.
- Not seen in Roblox yet. In particular: how white the rim reads facing down and out under Roblox light, and the pods' size at game distance.
