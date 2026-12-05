# Per-car seats: Devlo X and Lambro Solo (files and pictures only)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

## How the seated body was measured
- **The rig:** the default R15 is read from Roblox's own `characterR15DynamicHeadV2.rbxm`, parsed offline by `tools\rbxm_rig.py`. The default avatar's shape is applied on top: the head is 0.969 × 0.983 × 0.969 (cyclone1's measured head), and every other part's length is ×1.042.
- **Seating:** done by the staged seat code's rules. The seat of the pants sits on hip.y − 0.52, the body is scaled so the head's box tops out exactly at `headTop`, and DriverPose's pose is used. For the held yoke, `armRig` / `armPose` are copied line for line (`tools\r15.py`).
- **Check against seats1:** on today's meshes it reproduces seats1's numbers: x0.7454, the eyes at the face (Devlo (−1.0, 3.26, −1.50), Solo (0, 3.76, −0.90)), head clearances 0.12 / 0.17 / 0.26, and the seat of the pants 0.545 into the old Devlo shells.
- **Upper bound:** every part is drawn as a box, so the arms come out 0.04–0.09 wider than seats1's real meshes.

## Devlo X (`improve\Devlo\export_seat\`, `model_seat.py`)

**What changed**
- **Seats:** the car's own seat shells (two pieces of Trim) are moved 0.50 down, 0.08 inboard and 0.05 forward, and cut at the cabin floor (y 0.66).
- **Column:** the yoke's column (dark, in Trim, on x −1.0) runs 1.71 into the dash.
- **Kept exactly:** 5,501 of Trim's 5,626 triangles. Every other mesh is byte for byte today's file.
- **Triangles:** 10,541 in all, against the 12,000 budget.

**Template**
- Trim stays SmoothPlastic, colour white, no KitRole; only its MeshId is swapped.
- The Interior part is deleted.
- No new role is needed. The shop's cabin colour does not show on this car, as today.

**Row**
```
eye = Vector3.new(-1, 3.35, -1.4),
eyePassenger = Vector3.new(1, 3.35, -1.4),
yoke = { at = Vector3.new(-1, 2.5, -2.5), tilt = 20 },
screen = { at = Vector3.new(0.45, 2.34, -3.3), yaw = 20, tilt = 18, width = 1.1, stalk = Vector3.new(0.45, 2.72, -3.98) },
seat = { hip = Vector3.new(-1, 1.35, -1.5), headTop = 3.55, elbow = Vector3.new(-0.4, -1, 0) },
```

**Changed from the starting numbers, and why**

| Field | Start | Now | Why |
|---|---|---|---|
| hip z | −1.6 | −1.5 | The back now rests on the backrest (0.009 gap; it was 0.10 off). |
| yoke | (−1.0, 2.6, −2.7) | (−1.0, 2.50, −2.50) | The hands were 0.10 off the grips; now 0.006. |
| elbow | (0, −1, 0) | (−0.4, −1, 0) | The driver's outer arm went 0.069 into the door trim; now 0.002 clear. |
| eye height | at the face (3.26) | 0.09 higher (3.35) | Road share 0.054 → 0.093. The eye is inside the drawn head, which first person hides. |
| screen | today's dash screen | new place | From the new eye, today's screen is partly hidden by the yoke and sticks up into the road view. |

**Proof** (from `export_seat\checks.json`)
- **Body:** x0.745, head top 3.55.
  - **Head:** the head box is 0.094 under the outside (a round head 0.32). The box's rear-outer corner reaches 0.104 into the roof rail's underside; a round head clears it by 0.23.
  - **Shoulders:** 0.43 inside the skin.
  - **Seat and feet:** the seat of the pants is 0.005 into the cushion (today's shells: 0.52), and the soles are 0.11 above the floor.
  - **Hands:** 0.006 off the grips.
- **Yoke:** a full turn clears the car by 0.495 and the driver's legs by 0.326.
- **Eye:** 0.50 from the nearest surface.
- **Screen:**
  - all 50 points are visible, 17.1° off the screen's face;
  - its corners reach 0.956 of a 16:9 picture and 1.165 on a phone;
  - its top edge is 7.3° below the car's own line;
  - it is 0.98 from the yoke's sweep, 0.50 from both bodies and 0.03 off the dash, and its stalk ends inside the dash.
- **Road:**
  - road share 0.093 at pitch −8 (today 0.057, Solara 0.098) and 0.156 at the rest pitch −5;
  - the road starts 18 studs ahead (22 at 20° right);
  - at 20° left, the A-pillar blocks the view up to +10°.
- **Outside:**
  - the outline is unchanged (0 of 781 samples moved);
  - pixels changed: 0.24 % in the front three-quarter view, 0.00 % from the side, 0.02 % in the rear three-quarter view;
  - through the glass you can see that the seats sit 0.5 lower, and the column shows behind the yoke.

**Not solved: the passenger** (box measure, `row.json` notes)
- The outer upper arm is 0.431 into the door trim and 0.158 out of the car's side.
- The inner arms overlap by 0.36.
- A coded lap tuck (arms swung further in):

| Tuck angle | Arm out of the side | Into the door trim | Inner-arm overlap |
|---|---|---|---|
| 32° | 0.045 out | 0.375 | 0.327 |
| 40° | 0.08 inside the skin | 0.315 | 0.283 |

## Lambro Solo, one seat (`improve\Solo\export_solo\`, `model_solo.py`)
The two-seat version with lobes is unchanged in `export\`. Its first-person pictures were copied to `renders\lobed\` before the new ones replaced them.

**What changed**
- **Kept exactly:**
  - the canopy frame;
  - today's tub everywhere except a cut-out box (|x| < 0.95, z −3.0 to −0.15, below the tub's own ledge);
  - every other mesh, byte for byte.
- **New pieces:**
  - side walls at x ±0.95: the tub is now 1.9 wide between the ledges (it was 1.4);
  - end caps, and the floor at today's height (1.18);
  - a seat fitted to the body: a cushion with bolsters, an 18° back with low side wings, and a headrest;
  - a narrow binnacle on the centre line, carrying the column and the screen.
- **Removed:** the old seat, floor, headrest pieces and the mangled wheel.
- **Triangles:** the Interior has 789 (today 442; 254 of today's are kept exactly). 10,785 in all.

**Template:** unchanged. The Interior stays white with no KitRole, in one tone (27, 41, 53).

**Row**
```
eye = Vector3.new(0, 3.759, -0.9),
yoke = { at = Vector3.new(0, 3, -1.95), tilt = 20 },
screen = { at = Vector3.new(0, 3.02, -2.78), yaw = 0, tilt = 36, width = 0.8, stalk = Vector3.new(0, 2.68, -2.88) },
seat = { hip = Vector3.new(0, 1.85, -1), passenger = false, headTop = 4.05, elbow = Vector3.new(-1, -1, 0) },
```
- **Yoke:** the closest spot on the centre line where both hands reach the grips. At z −2.10 they fall 0.10 short.
- **Elbow (−1, −1, 0):** with (−0.4, −1, 0) the upper arms went 0.033 into the tub's ledge.
- **Screen:** sits just above the yoke's hub, 0.8 wide, inside your 0.6–1.1 range.

**Proof** (from `export_solo\checks.json`)
- **Body:** x0.745.
  - **Head:** 0.123 under the canopy's outside (a round head 0.172) and 0.061 under its underside.
  - **Shoulders:** 0.072 clear of the tub and 0.63 inside the skin.
  - **Seat:** the seat of the pants is 0.063 into the cushion.
  - **Legs and feet:** the soles are 0.089 above the floor, the thighs touch the bolsters (0.002), and the calves rest on the cushion's front edge.
  - **Hands:** on the grips.
- **Yoke:** a full turn clears the car by 0.394 and the legs by 0.309.
- **Screen:**
  - all 50 points are visible, 14.7° off its face;
  - its corners reach 0.593 of a 16:9 picture and 0.723 on a phone;
  - its top edge is 4.8° below the car's own line;
  - it is 0.64 from the yoke's sweep, 0.61 from the body and 0.04 off the binnacle.
- **Road:** road share 0.132 at pitch −8 (today 0.014) and 0.182 at −5. The road starts 21 studs ahead.
- **Outside:**
  - the outline is unchanged;
  - pixels changed: 0.11 % in the front three-quarter view, 0.05 % from the side, 0.09 % in the rear three-quarter view;
  - the change is the cockpit, seen through the canopy.

**Weak points**
- `passenger = false` is not supported by the code yet.
- The canopy frame bars cross the view.
- The screen is small and low in the picture: the space between the yoke's hub and the car's line is tight.
- The cockpit is plain (flat panels, one colour), as today's is.

## Files
- **Devlo:** `renders\seat_summary.png`, `renders\fp_after.png`, `renders\fp_after_right.png`, and the full set of pictures in `renders\seat\`. The first-pass pictures were remade into `renders\first_pass\`. The export folder holds `export_seat\report.json`, `row.json`, `checks.json` and `proposal.json`. A new section is at the end of `DESIGN.md`.
- **Solo:** the same files: `renders\seat_summary.png`, `fp_after.png`, `fp_after_right.png`, `renders\seat\`, and `export_solo\` with `report.json`, `row.json` and `checks.json`, plus a new `DESIGN.md` section.
- **Tools** (in each car's `tools\`): `r15.py`, `rbxm_rig.py`, `seatcheck.py`, `checks_seat.py`, `deliver_seat.py`, `seat_summary.py`, `report_seat.py`, `make_row.py`, `screen_try.py`, `eye_study.py`, `seatsection.py`, and for the Devlo `laptuck.py`.
- **Not verified:** nothing was run in Roblox. The pictures are Blender, drawing every face one-sided as Roblox does.
