# Devlo X: the first-person cabin (phase 1, files + pictures)

Script: `model.py` (Blender 5.2, headless). Proof: `tools\checks.py` (output `work\checks_final.json`, copied into
`export\report.json`) and `tools\seatfit.py` (`work\seatfit_devlo.json`). Pictures: `tools\deliver.py` -> `renders\`.

## Where the game's seat lies in this body (the finding)

The Devlo is a cab-forward car: its cabin (its own two seats at x -+1.1, cushions z -2.1 .. -0.9, a rear wall at z -0.2)
sits ahead of the game's seat (hips x -1.30, z +0.60). The game's seat is under the engine deck behind that wall:

- The project's seated dummy there: 40 of 40 rays up from the head's top meet nothing (today and in this proposal: the
  meshes over it are unchanged). A rounded Roblox head (1.2 across, top 3.83) there: 624 of its ~1,000 surface points have
  no body over them. The heads stand 0.6 .. 1.3 through the deck (picture `renders\seats_before_after.png`).
- The view from the game's seated head (-1.30, 3.45, 1.05) is from on top of the engine cover, the roof's back in front
  (`renders\fp_at_game_seat.png`): it cannot be the eye.
- Even the Devlo's own cabin is too low for the game's avatar at the seats: under its roof a rounded head fits with its top
  no higher than 3.40 at x -1.10 (1 point uncovered; 28 at 3.50, 259 at 3.83) or 3.50 at x -0.90 (0 uncovered; 4 at 3.60).

So no file change that keeps this exterior can hold the game's avatar. The smallest honest change is not in the meshes:

- **(A, proposed) the game's code:** a per-row seat place and head limit, read where the seats are made and filled
  (VehicleService's SEATS, CharacterService's MaxHead, DriverPose's HIP for the pose, Visuals.cameraInside's cabin box):
  for the Devlo the driver's hips at about (-1.0, the game's cushion 0.88, z -1.0), the head limited to 3.45 (the avatar
  drawn about 13 % smaller in this car), the passenger mirrored. Its own seat shells (in Trim) stand 0.5 .. 0.7 higher
  (cushions at about 1.4 .. 1.6) and would have to be cut out and replaced by low seats (as the Solo's): one more upload
  (Trim). Not done here: it only makes sense with the code change.
- **(B, not drawn) the body:** to hold a 3.83 head at the game's seat the roof would have to rise 0.6 .. 1.3 over
  |x| 0.75 .. 1.85, z 0.4 .. 2.1, and the fastback start about 2 studs further back: a different car.

## What the cabin view is (the files)

- **The eye** on the driver's side of the Devlo's own cabin, under its roof (0.34 below it): (-1.10, 3.50, -0.60); the
  passenger's mirrored. The view: the windscreen framed by the A-pillars and the header, the left side window, the
  bonnet's shoulders, the dash, the Roadster's yoke, the centre screen right of it, fully inside the 16:9 rest picture.
- **The dash cleared:** the model's own reduced steering wheel (the "lumpy blocks", the whole of the uploaded Interior,
  28 triangles) is gone.
- **New Interior (152 triangles):** the yoke's column (from 0.12 behind the hub down its axis to the dash's foot at
  (-1.10, 1.85, -4.08): 2.26 long) with a shroud at the dash, and a centre console between the two seats (the Devlo had
  none: the screen's stalk comes out of its waterfall).
- Every other mesh (Paint, Trim, Accent, HeadLamp, TailLamp, Glass, Rim, Tyre) is byte for byte the uploaded file: from
  outside the car is the same (outline from the side, the front and above: 0 samples moved), except that through the glass
  the lumpy blocks are gone and the yoke and console show.
- Colour: the new Interior keeps the uploaded Interior's own vertex colour (0.1059), so today's template (Interior WHITE,
  no KitRole) draws it the same dark (27, 27, 27). This is the one place where I did not write white vertex colours: a
  column and console in the cabin colour (KitRole "Interior", Ivory by default) would read as white sticks.

## Row numbers (BodyKits)

```
eye = Vector3.new(-1.10, 3.50, -0.60),
eyePassenger = Vector3.new(1.10, 3.50, -0.60),
yoke = { at = Vector3.new(-1.10, 2.62, -1.95), tilt = 20 },
screen = { at = Vector3.new(0.35, 2.40, -2.80), yaw = 22, tilt = 24, width = 1.2, stalk = Vector3.new(0.15, 1.80, -3.05) },
```
replacing today's eye (-0.02, 3.45, -1.44) and screen (0.4, 2.465, -3.553: from the new eye it would stand into the road
view and be partly hidden by the yoke). Size, wheels, arch, jets, thrusters, hit and glow are unchanged.

## Weak points (honest)

1. The game's avatar is still not held: until (A) is done, it sits where the game puts it, its head through the engine
   deck, as today (seen in talk shots and the garage; never in first person). The eye is then 1.7 .. 2.0 ahead of that head.
2. The road share 0.086 (fp_view's way) is under our Solara's 0.098 (today's row eye: 0.057): the dash and cowl stand high
   for a roof this low, and the eye cannot go higher than about 3.5 under it. The car's own line is at -10.5 degrees
   straight ahead (the road from 19 studs).
3. The column is long (2.26) because the Devlo's dash face is far forward; it hides behind the yoke from the seat.
4. The windscreen wiper of the body stays in the view (it is part of the exterior).
5. Nothing was seen in Roblox (no Studio in phase 1): the pictures are Blender drawing every face one-sided, as Roblox does.

## Per-car seats (SEATS 2026-11-24): the Devlo on its own seats (`model_seat.py`, `export_seat\`)

The game now seats each occupant on the row's `seat` (BodyKits.seat): the seat of the pants on hip.y - 0.52, the body scaled
so the head's box (through the joints, neck level) tops out at `headTop` exactly. The (A) route above, built.

- **The stand-in** (`tools\r15.py`): the default R15 read from Roblox's own `characterR15DynamicHeadV2.rbxm` (parsed by
  `tools\rbxm_rig.py`, no Studio), the default description's shape as part factors (head 0.969 x 0.983 x 0.969, every other
  length x1.042 so the drawn head stands 3.649 over the seat of the pants at x1: seats1's three measured fits), seated by the
  staged code's rules, DriverPose's pose, the held yoke by DriverPose.armRig / armPose transcribed. Checked against seats1's
  own measures on today's meshes: the same scale (x0.7454), eye at the face (-1.0, 3.26, -1.50), head 0.12 / round 0.26 under
  the roof, seat of the pants 0.545 into the old shells (seats1: 0.51 .. 0.55). Its boxes are an upper bound (the arms
  measure 0.04 .. 0.09 wider than seats1's real meshes).
- **The seats:** the car's own two seat shells (Trim, 63 + 62 triangles) 0.50 lower, 0.08 inboard (centred under hips at
  x -+1.0), 0.05 forward, cut at the cabin floor (y 0.66). The rest of Trim is today's, triangle for triangle (5,501 of
  5,626 kept exactly). With hip z -1.5 the back lies on the backrest (0.009), the seat of the pants 0.005 into the cushion
  (the Roadster's own seat: 0.02), the calves rest on the front edge, the soles 0.11 over the floor.
- **The yoke:** its column (dark, 104 triangles) now in Trim at x -1.0 on the yoke's axis into the dash (1.71 long). The
  template's Interior part (the model's lumpy wheel) is deleted: **one upload, Trim** (`NC_TRC_Car_Devlo2_Trim`).
- **Row:**
```
eye = Vector3.new(-1, 3.35, -1.4),
eyePassenger = Vector3.new(1, 3.35, -1.4),
yoke = { at = Vector3.new(-1, 2.5, -2.5), tilt = 20 },
screen = { at = Vector3.new(0.45, 2.34, -3.3), yaw = 20, tilt = 18, width = 1.1, stalk = Vector3.new(0.45, 2.72, -3.98) },
seat = { hip = Vector3.new(-1, 1.35, -1.5), headTop = 3.55, elbow = Vector3.new(-0.4, -1, 0) },
```
  Changed from the starting numbers, each for a measured reason: hip z -1.6 -> -1.5 (the back on the backrest); yoke
  (-1.0, 2.6, -2.7) -> (-1.0, 2.50, -2.50) (the hands 0.10 -> 0.006 off the grips); elbow (0, -1, 0) -> (-0.4, -1, 0) (the
  driver's outer arm off the door trim: 0.069 into it -> 0.002 clear); the eye 0.09 over the face line (road share 0.054 ->
  0.093; inside the drawn head, which first person hides); a new screen place (today's from the new eye: hidden by the yoke
  and standing into the road view).
- **Proof** (`export_seat\checks.json`, `row.json`): head box 0.094 under the outside (round head 0.32), its rear-outer box
  corner 0.10 into the roof rail's underside (round head 0.23 clear); shoulders 0.43 inside the skin; the yoke's full turn
  clears the car by 0.495 and the driver's legs by 0.326; screen: 50 of 50 points seen, 17.1 degrees off, corners 0.956 (16:9)
  / 1.165 (phone), rim 7.3 degrees under the car's line, 0.98 from the yoke's sweep, 0.50 from both bodies, 0.03 off the
  dash; road share 0.093 at pitch -8 (today 0.057, Solara 0.098), 0.156 at the rest pitch -5; the road from 18 studs ahead;
  the outline from the side, the front and above unchanged (0 of 781 samples); outside pictures 0.24 % / 0.00 % / 0.02 % of
  pixels changed (the lower seats through the windscreen).
- **Not solved (code, not meshes):** the passenger's fixed lap pose puts the outer upper arm 0.43 into the door trim and its
  box corner 0.16 out of the side (seats1's real mesh: 0.07); the two occupants' inner arms overlap (0.36, boxes). A per-seat
  arm swing (seats1's "lap tuck") at 40 degrees would bring the arm 0.08 inside the skin (`row.json` notes).
- **Seen through the glass from outside:** the seats sit 0.5 lower; the column shows behind the yoke.
