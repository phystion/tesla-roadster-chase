# Lambro Cyclone: first-person cabin (phase 1: files and pictures)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

## 1. Why the cabin view failed (measured on today's uploaded meshes)

**What the body is.** It is a reduced Toolbox shell:
- the roof is a slab 0.18 thick;
- the door skins are there, plus a Trim bulkhead behind the seats;
- there is an undertray at y 0.30, but it faces down, so it can't be seen from inside;
- there is no cabin floor, no dash and no firewall. From inside you look straight through to the front wheels and the road (`renders\why_old_cabin_eye_11_21.png`).

**Why the 11-21 cabin eye looked broken.** That eye, (-0.26, 3.45, 0.32), was 0.21 under the roof's inner skin, and the glass was opaque:
- the top half of the picture was the inside of the roof, in body colour;
- the middle was black glass;
- the lower part looked through the hollow front of the car.

That is "the top covers all view" and "the sides are clipping".

**The roof against the game's fixed seat** (`renders\why_roof_vs_seat.png`, `renders\why_heads_through_roof_side.png`):

| Over the driver's head line (x -1.30, z 1.05) | Height |
|---|---|
| Roof outer skin | 3.72 |
| Roof inner skin | 3.54 |
| Top of a seated avatar's head | 3.83 |
| The Roadster's glass roof at the same spot | 3.92–3.95 |

- The head stands 0.11 above the outer skin on its centre line, and 0.20 above it across the head's whole footprint.
- The Roadster's eye height (3.45) would sit only 0.09 under this roof's inner skin.

**The windscreen.** Its base is at y 2.50–2.62 (z -4.5 to -5.0) and its top at y 3.55–3.63 (z -1.9 to -2.0). From any eye under this roof it shows as a band about 10–13° tall.

## 2. What the cabin is

A two-seat tub built inside the unchanged body. Every panel was placed by casting rays onto the real meshes, 0.01–0.04 inside the skin it covers.

- **`Interior`** (cabin colour):
  - two seats: a low cushion, and a bucket back hugging the body's own bulkhead. The bulkhead stands exactly where a seat back's front face would go, so there is no room for a separate seat back;
  - headrests, both door cards, and the armrest.
- **`CabinTrim`** (dark):
  - floor at y 0.75 and firewall at z -3.0, plus the kick panels;
  - a long dash: its lip at y 2.60 and z -1.32, its deck meeting the windscreen's base;
  - steering column stub, and the console (stack and tunnel);
  - lower rear bulkhead, and two slabs closing the open ducts beside the bulkhead;
  - window sills;
  - headliner, 0.025 under the roof's inner skin, running from the header back to the bulkhead;
  - an inner liner: copies of the 58 faces of body paint still visible from the seats, set 0.02 toward the cabin.
  - The floor, firewall, kick panels, lower bulkhead and corner slabs are closed 0.03 slabs. That stops rays coming through the body's own gaps (under the sills, through the wheel wells) from reaching into the cabin.
- **`Glass`:** today's glass is a closed slab, so two sheets 0.18 apart. At Transparency 0.3, two sheets let through only about 0.09 of the light. I dropped the inner sheet (51 faces) and kept the outer sheet and the slab's edge faces exactly as they are. Box, centre and size are unchanged.

## 3. Proposed row numbers

The game's seats, the wheels and their positions, `hit`, `glow`, `jets` and `thrusters` all stay as they are.

```lua
eye = Vector3.new(-1.3, 3.22, 0.85),
eyePassenger = Vector3.new(1.3, 3.22, 0.85),
yoke = { at = Vector3.new(-1.3, 2.4, -0.6), tilt = 20 },
screen = { at = Vector3.new(0.0, 2.48, -0.915), yaw = 26, tilt = 12, width = 1.3, stalk = Vector3.new(-0.05, 2.36, -1.62) },
```

**The eye:**
- it sits 0.305 under the headliner; the nearest surface to it is 0.304 away;
- the eye-to-yoke-hub offset is (0, -0.82, -1.45), against the Roadster's own (0, -0.85, -1.41), so the yoke frames the same way.

**Screen proof** (rays on the real meshes, from the eye):

| Test | Result |
|---|---|
| Display points visible past the unturned yoke | 50 of 50 |
| Corners in the rest picture, 16:9 / 19.5:9 (1 = edge) | 0.989 / 0.871 |
| Rim points whose sight line reaches the road | 0 (highest rim point 9.0° below level) |
| Angle off the display's face | 12° |
| Distance from the eye | 2.31 |
| Bezel gap to the car | 0.042 |
| Clearance to the yoke's full-turn swept shape | 0.195 |
| Clearance to the driver's arm | 0.443 |
| Clearance to the passenger's body | 0.662 |
| Stalk end | inside the dash |

**Yoke and seats:**
- the yoke's full-turn swept shape and the clear zone behind it are free of the car (least gap 0.06);
- the dash top at z -1.0 is 2.338 (the limit is 2.75);
- the seated legs clear everything;
- the shoulders stay inside the glass.

**Road share (measured the same way as the Solara's `fp_view`):** 0.091 at pitch -8 (Solara 0.098), 0.135 at the rest pitch -5.

## 4. Meshes

Files are in `...\improve\Cyclone\export\`. SHA-256 hashes:

| Role | Triangles | Status | SHA-256 |
|---|---|---|---|
| Interior | 544 | new | `677022812bf5519d5b204780c596f832e4931aadfc36c30bcadfb65cd55e7971` |
| CabinTrim | 744 | new | `5428569978f0ec467355f6e15c9bbe213556d583da07c8f69a9a40d1ccecdfa4` |
| Glass | 196 (was 247) | changed | `ed360c56051356e48770306d61c28cccb54107900f64a7675dd1ff430e2fd688` (upload `57e53a74…6f45`) |
| Paint | 5,023 | identical | `a55d9b9c6cf7346c2414f05ee8db46713bcd7adccb0c2d69cd070a3b3a231109` |
| Trim | 4,438 | identical | `f6fc3accf66145f0134554226d296ca1487de016b92ff04a42af463cf5c41f2d` |
| HeadLamp | 92 | identical | `835814f27e79bff7b9bde20b17503a1956811ad8f99634f77070a107feb487ef` |
| TailLamp | 102 | identical | `00b3ba66f9133b529d00170b3d4d2f8849a249f98b4bb2313ec2e1519867c6c0` |
| Rim | 325 | identical | `62d1a308286e405ef5775d1072b38f7268ceaa20d43bbd61f43e17f8064d16e8` |
| Tyre | 191 | identical | `237732f810c48b35afffbcff4b674d6c5e8a54f272ef44229bdcbea06894996e` |

- **Totals:** 11,139 triangles for the car's own meshes; 11,655 if the uploaded Rim and Tyre are counted (the template doesn't use them).
- **File format:** the uploader's OBJ form (`# center` / `# size`, white vertex colours, one `vn` per vertex, `f a/a/a`, LF line endings).

**For the template step later (not done):**
- Glass: Material Glass, Transparency 0.3, Color (24, 26, 30), no KitRole. This replaces the old `opaqueGlass` build.
- Interior: KitRole "Interior", the way `kit_from_meshes2` does it. The older `kit_from_meshes` leaves it untagged.
- CabinTrim: SmoothPlastic, Color (30, 31, 35), no KitRole, attribute `Detail = true`.

## 5. Proof that the outside is unchanged (`export\checks.json`)

- **Unchanged meshes:** all six are byte-identical to today's files.
- **Glass:** every exported triangle equals an uploaded one (same corners, same normals).
- **No cabin seen through the body:** 198,000 rays from 220 outside cameras. Zero hit a cabin face except through the glass; 21,577 saw the cabin through the glass.
- **Pixel comparison with the glass drawn opaque in both** (`renders\outside_before_after_glass_opaque.png`):
  - differing pixels out of 921,600: 556 / 517 / 25 / 10 (front 3/4, side, rear 3/4, top);
  - the two spots are inside the left headlamp housing (the dash's dark underside now shows through its gaps) and in the gap behind the front tyre (a dark closing slab where today you see through the hollow body);
  - 384 outside rays meet such a slab's outer side; none meets a cabin face.
- **Wheels:** the new meshes stay 0.22 clear of the game's tyres at rest, steered 30° and raised to the arch limit. The body itself already reaches 0.13 into the raised front tyres today.
- **Comparison sheet:** `renders\outside_before_after.png` shows the same four cameras, before over after, with the glass at Transparency 0.3.

## 6. Head room: the smallest honest fix (proposed, not done)

- **The proposal:** a per-car head cap. The game already shrinks a seated avatar whose head would pass the cap (the seat's `MaxHead` in CharacterService, and `DriverPose.fitScale` in the menu). A row field `headTop = 3.38` (the headliner over the head's footprint is at 3.42–3.43, less 0.04), read in those two places, would shrink an avatar that reaches today's cap to (3.38 − 0.88) / (3.83 − 0.88) = 0.85, in this car only.
- **Not taken:** raising the roof about 0.25 over the seats. It would change the silhouette.

## 7. Weak points, and what isn't verified

- **The view:** the windscreen band and the headliner (section 1). The A-pillars are the body's own, about 0.3 across from the seat.
- **Leftover body paint seen from inside:** 0.52% of the driver's free-look rays and 0.42% of the passenger's still meet slivers of body paint. They are at the window frames behind the doors, the feet of the A-pillars, and the cowl just under the windscreen's base, and read like painted frames.
- **Screen from the passenger:** seen 60° off its face (the other cars: 46–48°).
- **Not verified:**
  - nothing was run in Roblox or Studio, and nothing was uploaded;
  - the renders are Blender EEVEE drawn one-sided, with stand-ins for the game's yoke and screen;
  - the seat fit uses box dummies, not a real avatar;
  - the menu-chase head clipping is read from code (`Cinematic.MenuChase` builds the car from the equipped look);
  - the live autopilot screen has never run on a kit car.
- **Not done:** the template, any edit to `src`, rows or PLAN, the head cap code, and a `wing` entry (not asked for in this brief).
- **A tooling bug I hit:** Blender 5.2 hangs when a mesh with free custom normals goes through a bmesh round trip. The cutaway renderer now cuts on the arrays instead.

## 8. Files (all under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Cyclone\`)

- `DESIGN.md`
- `export\` — every role's `.obj`, `report.json`, `row.json` (row numbers and proofs), `checks.json`
- `renders\`:
  - first person: `fp_before.png`, `fp_after.png`, `fp_after_right.png`, `fp_before_after.png`, `fp_look_around.png`
  - cabin: `cabin.png`, `cabin_top.png`
  - outside: `outside_before_after.png`, `outside_before_after_glass_opaque.png`
  - why it failed: `why_roof_vs_seat.png`, `why_old_cabin_eye_11_21.png`, `why_heads_through_roof_side.png`
  - working images in `renders\work\`
- `measure\` — `body.json`, `cabin.json`, `outside_pixel_diff.json`
- `tools\` — `model.py` builds the meshes, `checks.py` runs the proofs and the screen search, `shots.py` / `render.py` / `sheets.py` make the pictures, `measure_*.py` take the measurements
