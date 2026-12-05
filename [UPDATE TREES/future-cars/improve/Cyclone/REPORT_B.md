# Lambro Cyclone, variant B: a glass roof (phase 1: files and pictures)

(Written by the Opus subagent; saved by the coordinator from its final message.)

All paths are under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Cyclone\`. Variant A is untouched in `export\`; B is in `export_B\`.

## 1. What B changes

**The glass panel** (`tools\roof.py`) is today's Paint inside |x| ≤ 1.72, z ≤ 1.62, y ≥ 3.25:
- It runs from the windscreen's top back to just in front of the roof's own rear edge (z 1.65–1.84).
- The side rails stay body colour (x 1.72 out to the side glass, 0.2–0.3 wide), and so does the roof's rear strip.
- The roof is a slab of stepped chevron panels: an outer skin 0.17–0.18 above an inner skin, in two halves meeting on the centre line.

**How each Paint triangle is split:**
- the part outside the panel stays Paint;
- the part inside becomes glass where it is outside surface: the skin, plus the front lips of the panels' steps, cut 0.04 below their lowest point that can be seen from outside;
- the rest is dropped: the inner skin, and the walls between the panels.
- There is no headliner under the glass.

**The header.** There is no painted header; the roof's front lip over the windscreen is glass too. What remains is the body's own black Trim strip along the windscreen's top (Trim is unchanged). Straight ahead it is a bar from 2.5 to 5.8 degrees above level: 3.3 degrees, or 4.7 % of the picture's height. Removing it would need a new Trim upload, which I didn't do.

**GlassRoof is its own role:** Material Glass, Transparency 0.2, as on the Nightfall. In the template tool that is `glass = { Glass = 0.3, GlassRoof = 0.2 }`. Why not one Glass mesh:
- the windscreen and side glass keep A's 0.3, so the cabin reads through them as in A, while the roof is darker, as roof glass usually is;
- B's Glass stays byte-identical to A's;
- one Glass mesh would force a single transparency and would also change the Glass upload;
- either way, `KitCar.setInteriorView` sets every Material Glass part to Transparency 1 in first person, so the roof disappears from the seat with no code change.

**Closing faces.** Where the cut leaves the roof slab open, dark CabinTrim faces fill the gap exactly between the outer skin's and the inner skin's cut lines, plus 0.03 below them. That happens at the rails' inner faces (x ±1.72) and at the rear strip's front (z 1.62). Through the glass they read as a thin black frame. A four-row headliner covers only the painted rear strip.

## 2. The view from the seat, beside A

| | A | B |
|---|---|---|
| Eye | (-1.30, 3.22, 0.85) | (-1.30, 3.30, 0.85) |
| Straight over the eye | headliner, 0.305 up | the glass roof, 0.43 up (hidden in first person) |
| Clear straight ahead | -5.8° to 3.8°: a 13.7 % band | -6.5° to 2.4°, then 5.9° to the picture's top: 47 % |
| Road share, pitch -8 / rest -5 | 0.091 / 0.135 | 0.114 / 0.165 |
| Open sky, upper half of the rest view | 37 % | 75 % |
| Bonnet, share of the lower half at rest | 1.7 % | 2.7 % |
| Eye to yoke hub | (0, -0.82, -1.45) | (0, -0.85, -1.41), exactly the Roadster's |

**Eyes tried in B's body** (`measure\eye_study_B.json`; road share at pitch -8 / rest):

| Eye | Trim bar | Road share |
|---|---|---|
| 3.22, z 0.85 | 4.2° to 7.5° | 0.091 / 0.135 |
| **3.30, z 0.85 (chosen)** | 2.5° to 5.8° | 0.114 / 0.165 |
| 3.38, z 0.85 | 0.8° to 4.2° | 0.136 / 0.204 |
| 3.45, z 1.05 (the Roadster's) | -0.6° to 2.6°, on the horizon | 0.157 / 0.225 |
| 3.30, z 1.05 / 0.65 | — | 0.161 / 0.159 at rest |

- 3.30 is the highest eye that keeps the bar 2.5° clear of the horizon, so distant traffic stays visible under it.
- Moving the eye ±0.2 forward or back changes the road share by less than 0.006, so it stays at the seated head's face (z 0.85).
- The bonnet barely shows from any eye under this roof: the windscreen is long and raked, and the cowl is high.

## 3. Heads

Measured with a round seated head of radius 0.55 (`checks.json` C0b).

**With today's cap (head top 3.83):**
- the crown stands 0.125 through the glass roof's surface;
- the head's outer upper side reaches 0.07–0.09 into the rail's edge.

**What that means for what shows:**
- **First person:** the glass is hidden, so the other occupant's head shows whole, except that upper outer side cut by the rail. In A the head went 0.33 into the headliner.
- **From outside:** only the menu chase shows a seated body. There the crown pokes out of the glass and the rest of the head shows dimly through it.

**Proposal:** `headTop = 3.58`. The outer surface over the head's footprint is at 3.632 or higher; I took 0.05 off that. A tall avatar is then scaled to (3.58 − 0.88) / (3.83 − 0.88) = 0.915; A's proposal was 3.38, a scale of 0.85. At 3.58 nothing of the car is inside the head and it stays 0.125 under the glass. This is code and was not done.

## 4. Proposed row numbers (B)

```lua
eye = Vector3.new(-1.3, 3.3, 0.85),
eyePassenger = Vector3.new(1.3, 3.3, 0.85),
yoke = { at = Vector3.new(-1.3, 2.45, -0.56), tilt = 20 },
screen = { at = Vector3.new(0.1, 2.42, -0.957), yaw = 22, tilt = 12, width = 1.3, stalk = Vector3.new(0.05, 2.3, -1.62) },
```

**Screen proof:**

| Test | Result |
|---|---|
| Display points visible past the unturned yoke | 50 of 50 |
| Corners in the rest picture, 16:9 / 19.5:9 (1 = edge) | 0.993 / 0.939 |
| Rim points whose sight line reaches the road | 0 (highest rim point 11.5° below level) |
| Angle off the display's face | 17.6° |
| Bezel gap to the car | 0.023 |
| Clearance to the yoke's swept shape | 0.291 |
| Clearance to the driver's arm | 0.537 |
| Clearance to the passenger's body | 0.602 |
| Stalk end | inside the dash |
| Seen from the passenger | 53.8° off its face (A: 60°) |

## 5. Meshes (`export_B\`)

| Role | Triangles | Status | SHA-256 |
|---|---|---|---|
| Paint | 5,058 | new upload | `74369f0a444388941ed166f0471820fef363db713b932e8781cd1ba44930bf6e` |
| GlassRoof | 106 | new role, new upload | `41df606a34e88cf3705c34949a56d2fc50ae32e3d519adb332eaa88feee81e8c` |
| CabinTrim | 810 | B's own | `342f647cedd6e62c5e93e550dca5845170ffa38f33862d664f002b4db33ab6f1` |
| Interior | 544 | = A's | `677022812bf5519d5b204780c596f832e4931aadfc36c30bcadfb65cd55e7971` |
| Glass | 196 | = A's | `ed360c56051356e48770306d61c28cccb54107900f64a7675dd1ff430e2fd688` |
| Trim | 4,438 | = today's | `f6fc3accf66145f0134554226d296ca1487de016b92ff04a42af463cf5c41f2d` |
| HeadLamp | 92 | = today's | `835814f27e79bff7b9bde20b17503a1956811ad8f99634f77070a107feb487ef` |
| TailLamp | 102 | = today's | `00b3ba66f9133b529d00170b3d4d2f8849a249f98b4bb2313ec2e1519867c6c0` |
| Rim | 325 | = today's | `62d1a308286e405ef5775d1072b38f7268ceaa20d43bbd61f43e17f8064d16e8` |
| Tyre | 191 | = today's | `237732f810c48b35afffbcff4b674d6c5e8a54f272ef44229bdcbea06894996e` |

- **Totals:** 11,346 triangles for the car's own meshes, 11,862 with the uploaded Rim and Tyre. No mesh is over 10,000.
- **Paint:** 4,865 of the 5,023 uploaded triangles are untouched: corners within 5e-6 (the files' own rounding), normals within 1e-4, same order. The other 158 were cut by the panel; their outside parts became 193 Paint pieces, on their parent triangle within 0.00018.
- **The Paint mesh's box shrinks,** because its top used to be the roof: centre y 2.095 → 2.033, size y 3.570 → 3.445. The template places it from the file's own header, so nothing breaks.
- **Template step for later (not done):** GlassRoof is Material Glass, Transparency 0.2, the glass colour, no KitRole. Everything else is as in A.

## 6. Proofs (`export_B\checks.json`; every check passes)

**The outside is unchanged:**
- The five untouched meshes are byte-identical to today's, and Glass and Interior to A's.
- Every Paint and GlassRoof triangle lies on the uploaded triangle it came from, and the pieces of each cut triangle add up to it within 0.005 %.
- Every glass-roof face has a recorded ray proving it can be seen from outside. No dropped piece can be.
- 198,000 rays from 220 outside cameras: none hit a cabin face except through glass. 36,021 saw the cabin through glass.
- Of those rays, 17,567 hit today's paint inside the panel. In B, all of them hit the glass roof and none a dropped piece.
- Black silhouettes of today's car and B (glass opaque, four views): 0 of 921,600 pixels differ by more than 8 levels.

**From the seats:**
- No ray leaves the car except through a window (9,906 rays per seat).
- Body paint is still seen in 0.43 % of the driver's rays and 0.47 % of the passenger's (A: 0.52 % / 0.42 %).

**Fit:**
- The legs are 0.008 clear, the shoulders inside the shell.
- The yoke's full-turn sweep clears the car by 0.065. The dash and column top in front of the driver is at 2.40 (the limit is 2.75).
- The new meshes stay 0.22 clear of the game's tyres, even steered and raised.

## 7. Weak points, and what isn't verified

- **The Trim bar** runs across the view, 2.5° to 5.8° above level. It is the body's own part.
- **The left rail** is about 0.4 from the driver's head and fills the top-left corner of the rest view (dark).
- **The roof's panel steps** show through the glass as faint lines.
- **From outside, the cabin shows from above:** seat backs and the console, dimly through the 0.2 glass.
- **Shadows:** the renders cast no shadow from glass. In the game the 0.2 roof may shade the cabin as seen from outside. In first person the roof is at Transparency 1, so the renders match there.
- **Closing slabs:** 409 outside rays (A: 384) meet a closing slab's outer face through the body's own gaps. None meets a cabin face.
- **Screen:** its corners reach 0.993 of the 16:9 rest picture, so its right edge is within 1 % of the picture's edge.
- **Not verified:** nothing was run in Roblox. The renders are Blender EEVEE with stand-ins for the yoke and screen, and the seat fit uses box and sphere dummies.
- **Not done:** the template, any edit to `src`, rows or PLAN, the head-cap code, and removing the Trim bar.

## 8. Files

- `DESIGN.md`: section "Variant B" added at the end.
- `export_B\`: the meshes above, plus `report.json`, `row.json`, `checks.json` and `roof_split.json` (which part of each cut triangle went where).
- Main pictures:
  - `renders\fp_A_vs_B.png`
  - `renders\fp_B_right.png`
  - `renders\outside_A_vs_B.png`
- Working pictures in `renders\work\`:
  - first person: `view_*_A.png`, `view_*_B.png`;
  - outside: `out_B_*`, `out_B_opaque_*`;
  - silhouettes: `out_sil_*`, `sil_diff_*`;
  - roof close-ups: `roof_closeup_B_front.png`, `roof_closeup_B_rear.png`, `roof_closeup_B_side.png`.
- `measure\`: `eye_study_A.json`, `eye_study_B.json`, `outside_silhouette_today_vs_B.json`.
- `tools\`:
  - `roof.py` (new): the roof cut and the closing faces.
  - `model.py` builds either variant, chosen by an environment variable:
    - rebuild B with `CYC_VARIANT=B CYC_EYE=-1.30,3.30,0.85`;
    - with `CYC_EXPORT_OUT` set to a scratch folder, A was rebuilt byte-identical.
  - `checks.py` checks whichever folder `CYC_EXPORT_DIR` points to.
  - `eye_study.py`, `shots.py` and `sheets.py` make the eye table and the pictures.
