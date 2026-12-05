# Orbit, round 7: the flat tyres shown (render rounds r22, r23)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

## What the car is now
- The round-6 modern hover coupe (a teardrop with one dark canopy, light blades, violet lines and an aero tail) now shows its four wheels lying flat.
- Each wheel sits at a corner under a cap. Its tyre stands out of the body's side, and its outer half is open from the road up to the cap.
- A violet line along each cap's lower edge lights the tyre below it.

The user's answer when asked what the wheels should be was "Show flat tyres". Their standing rule: "each car even floating ones need to have the same tieres".

## What changed against round 6 (`renders\old_vs_new_side.png`: round 6 on top, round 7 below; shaded on the left, silhouettes on the right)
- **Wheels:** out to x ±2.45 (were ±2.10). Everything else about them is unchanged: y 1.255 / 1.35, z -4.95 / 4.60, radius 1.25, flat, axis (0, -1, 0), fixed, tyre widths 0.8654 / 1.0577. The tyres' outer edges are at ±3.70: 0.32 past the waist (3.38) and 0.13–0.17 past the caps' lips.
- **Caps and openings:**
  - Each cap's underside is 0.15 over its tyre (front 1.838, rear 2.029).
  - Under it, a "D" in plan: the housing's inner half (radius 1.40, dark) closes the tyre's inner side. Everything outboard of the wheel's axis is open from the road up, for ±1.40 along the car.
  - The paint ends 0.18 over each cap's underside, leaving a dark lip. It runs flat over the opening, and its ends ease down to the sill line by ±2.15.
- **Light:** the round-6 lit rings at the nacelles' mouths are removed. A violet line runs along each cap's lower edge: a notch 0.07 tall and 0.07 deep in the lip's outer corner, its face lit, facing out and down onto the tyre, unbroken over the opening.
- **Canopy crown:** 0.10 higher over the heads; the roof's peak is 4.36 at z -0.40 (was 4.30), still ahead of the car's middle.
- **Rear haunches:** a fuller crown plus one crisp crest line along each, from z 3.5 to 6.6. They had read as flat slabs in Roblox's sun.
- **Model:**
  - The cuts run in three passes: the caps and their lines, then the canopy alone, then the cabin and details. In one pass Blender's boolean left holes in the mesh at the canopy's tail.
  - The violet line's notch follows the cap's edge in plan; set on the surface's own normals it twisted through itself and emptied the body.
  - Station counts were changed: 10 over the front wheels, 18 over the rear haunches.
- **Best renders:** `front3q_colour.png`, `low_side.png` (camera at y 2.0) and `rear3q_colour.png`.

## Visibility of the flat tyres' treads
Cameras are on the car's right. The side cameras are 20 out at y 2.0 and y 5.0. The 3/4 cameras are 22 out at 45 degrees (front right, rear right) at y 5.0.

A tread point counts as seen if it faces the camera and nothing of the car's opaque meshes or the four wheels lies on the line to it. The table gives % of each tyre's tread points; about 50 % is the most any camera can see. Round 6 measured 0 % for every tyre and every camera (front 3/4 FL 0.0).

| Camera | FL | FR | RL | RR | Target (FR, RR) |
|---|---|---|---|---|---|
| side, y 2.0, 20 out | 0.0 | 46.6 | 0.0 | 48.6 | 35 % |
| side, y 5.0, 20 out | 0.0 | 46.0 | 0.0 | 48.5 | 35 % |
| front 3/4, y 5.0, 22 out | 0.8 | 46.0 | 0.0 | 29.0 | 25 % |
| rear 3/4, y 5.0, 22 out | 0.0 | 26.5 | 0.0 | 36.6 | 25 % |

The white six-bar rims are on the wheels' downward faces (axis fixed down). They show only from below (`below.png`).

## Numbers for the BodyKits row (game frame)

| Field | Value |
|---|---|
| size | 7.40, 4.36, 13.80 (was 7.43, 4.30, 13.80; the body alone 7.178 × 3.497 × 13.80, y 0.86–4.357) |
| hover | true |
| FL / FR at | (-/+2.45, 1.255, -4.95); tyre width 0.8654; rim face y 0.8223; tyre top y 1.6877 |
| RL / RR at | (-/+2.45, 1.35, 4.60); tyre width 1.0577; rim face y 0.8212; tyre top y 1.8788 |
| wheel radius / axis | 1.25, flat, axis (0, -1, 0), steer false (was x ±2.10) |
| jets | at the four wheel centres, pointing (0, -1, 0) |
| eye / eyePassenger | (-1.30, 3.50, 1.10) / (1.30, 3.50, 1.10) (unchanged) |
| hit | half width 3.70, half length 6.95 (was 3.71) |
| thrusters | (±0.82, 1.467, 6.144), out (0, 0, 1), radius 0.19 (unchanged) |
| wing | at (0, 3.0474, 5.66), normal (0, 1, 0), width 4.48 (was 3.0492 / 4.44) |
| plate | at (0, 2.30, 6.751), normal (0, -0.287, 0.958), 1.6 × 0.5 (unchanged) |
| yoke | hub (-1.30, 2.60, -0.36), tilt 20, column (-1.30, 2.50, -1.52) → (-1.30, 2.585, -0.47) (unchanged) |
| palette | body (255, 198, 26), accent (176, 72, 255), interior (54, 56, 62), trim (30, 31, 35), glass (24, 26, 30) at 0.4 (unchanged) |
| HeadLamp | box centre (0, 1.744, -6.447), size 5.025 × 0.349 × 0.707 (was (0, 1.728, -6.559), 5.76 × 0.316 × 0.482): the blade's ends stop at the front openings |
| TailLamp | centre (0, 2.771, 6.602), size 4.374 × 0.086 × 0.569 (unchanged) |

Glow, with round-6 values in brackets:

| Field | Value | Field | Value |
|---|---|---|---|
| halfX | 3.70 (3.72) | tailW | 3.60 |
| front | -6.85 | tailZ | 6.35 |
| back | 6.95 | sideZ0 | -3.45 (-3.48) |
| corner | 3.10 (2.02) | sideZ1 | 3.10 (3.13) |
| sillX | 3.10 | trailX | 2.45 (2.10) |
| sillY | 0.86 | trailZ | 6.15 |
| endY | 0.80 | noseW | 3.20 (1.60) |

## Triangles
- Paint 2,376, Trim 5,536, Accent 598, HeadLamp 88, TailLamp 30, Glass 792, Interior 654.
- Total 10,074 (round 6: 11,490).

## Meshes
- **Against round 6 (`export_round6\`):** Paint, Trim, Accent, HeadLamp, Glass and Interior changed. TailLamp has the same triangles; only its bytes differ.
- **Interior:** I didn't redesign the cabin. The flat door cards and rear bulkhead came out re-triangulated, and the bulkhead's top corners follow the canopy cut, which moved slightly with the new stations.
- **Against the uploaded set (`export_uploaded\`, round 5):** all seven changed.

New file sizes and sha1 prefixes:

| Role | Bytes | sha1 |
|---|---|---|
| Paint | 221,737 | 6e451221e684 |
| Trim | 644,353 | e909f1509495 |
| Accent | 66,989 | 5677a00ba4e1 |
| HeadLamp | 9,796 | 9350720e8dbb |
| TailLamp | 3,427 | bc6894c6003a |
| Glass | 61,022 | a13d7f8ab755 |
| Interior | 70,363 | 3426c3a6d805 |

## Checks (66 / 66 pass)
- **Budget and mesh quality:** within budget; no degenerate, doubled or inward faces; left-right mirrored; no coplanar overlaps between roles.
- **Hover and wheels:** lowest body point 0.86. Each flat wheel is 0.133 clear sideways (the housing's 20-sided inner wall) and 0.15 over the tyre; hub stubs 0.02. Rim faces at 0.822 / 0.821, under every body point.
- **Caps (new):** each cap covers its tyre and its housing closes the tyre's inner half (rays up, up-inward, up-forward and up-back from over the tyre, and level rays inward beside it, all meet the body).
- **Tyre visibility (new):** FR and RR meet 35 % from both side cameras and 25 % from both 3/4 cameras.
- **Seats:**
  - Head clearance 0.271 (hip 0.60) and 0.262 (hip 0.75), up from 0.206 / 0.192. Shoulders 0.18, enclosed; legs cross nothing.
  - Glass over the head's centre 4.237 / 4.210, up from 4.141 / 4.112. Roblox's fit check gave 0.064 on round 6; it should read about 0.16 now, but I couldn't measure that here.
- **Dash and yoke:** dash top 2.612 at z -1.0 (limit 2.75); yoke disc 0.386 clear.
- **Wing and plate:** pad flat across 4.48; posts 0.059 / 0.081 under `at`; endplates 0.297 clear. Plate patch flat to 0.0.
- **Enclosure:** shell closed (0 open edges); cabin enclosed (20,025 rays, 0 escape; 135 points inside the dash and console skipped); nothing seen through the car from below.
- **First person:** unchanged. 0 % covered above the horizon, no pillars, nose seen from 6.5 degrees down, cabin from 13.25.
- **Exports:** every OBJ reads back equal to its mesh.

## Still weak
1. From the side the tyres read as plain dark bands. The white rims face the road and show only from below.
2. FR's tread from the rear 3/4 camera is 26.5 %, just over the 25 % target; the body behind the front opening hides its rear quarter.
3. Small folds remain where the front fender meets the nose (near the head blade's ends) and where the rear haunch meets the tail deck's dark wall.
4. The haunch crest adds a third crisp line at the rear, beyond round 6's two per side.
5. The wheels are now the widest point (7.40; body 7.18), and the hit box follows them (3.70).
6. First person is unchanged from round 6: the yellow nose isn't seen from the driver's eye, and the road shows down to 6.5 degrees.
7. Not seen in Roblox (files only).

## Not done
- Nothing in Studio, no upload, no Toolbox, no network.

## Files (under `[UPDATE TREES\future-cars\improve\Orbit\`)
- **Model and design:** `model.py` (new: `--vis` mode, `low_side` render, tyre-visibility and cap checks); `DESIGN.md` (new round-7 section).
- **Export:** `export\*.obj` and `export\report.json`.
- **Earlier exports:** `export_round6\` (round 6's export, kept); `export_uploaded\` (unchanged, the uploaded round-5 set).
- **Renders** in `renders\`: front3q, rear3q, side, low_side, silhouette_side, top, front, rear, front3q_colour, rear3q_colour, colours, below, housing_FR_no_wheel, interior_driver, interior_cutaway, interior_cutaway_empty, wire, old_vs_new_side.
- **Per round** in `renders\rounds\`: front3q, side, low_side, silhouette_side and front3q_colour for r22 and r23. Round 6 is archived in `renders\rounds\round6\` (its renders, report, script and design notes).
