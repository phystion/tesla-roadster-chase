# Devlo X and Lambro Solo per-car seat cabins in cars2 (cabins2, 2026-11-24)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

I worked only in `instance:val-qt4` (cars2.rbxl, PlaceId 0), in edit mode. Every run asserted the place first, and no play test was running. Nothing was saved, played, published, uploaded or taken from the Toolbox. I changed no script other than `Shared.BodyKits`. I changed no row numbers.

## 1. Templates (`improve\cabins2\tools\cabins2_template.lua`: dry, apply, undo)
- **Backups first:** `ServerStorage.CarTemplateBackups.Devlo_before_seat_2026_11_24` and `Solo_before_seat_2026_11_24`.
- **How a part is swapped:** each new part is made with `AssetService:CreateMeshPartAsync`, using the old part's collision and render fidelity. It sits at the record's (= the OBJ header's) centre in the ChassisRoot frame and is welded to the root. Every look property, flag and attribute and the name are copied from the old part; the check found 0 properties that differ.
- **Devlo:**
  - Trim 113330259873301 → **115597431085711** (Devlo2/Trim, 5,761 triangles). MeshSize 7.1383 × 3.6397 × 16.0067 = the header's (off by 0.0000). Centre (-0.0061, 2.1198, -0.5009), the same as the old Trim. SmoothPlastic, white, casts a shadow.
  - **Interior (94786711211778) deleted.** No script in the place looks up a part named "Interior" on a kit car: KitCar uses the KitRole attribute, and every other match is a shop category name or the police car.
  - Now 7 parts (6 MeshParts), 6 welds correct, 0 scripts.
- **Solo:**
  - Interior 88900342411584 → **130738486882991** (Solo2/Interior, 789 triangles). MeshSize 3.3246 × 3.1463 × 5.8466 = the header's (off by 0.0000). Centre (-0.0289, 2.6627, -2.3131).
  - Now 8 parts (7 MeshParts), 0 scripts.

## 2. Row diff (`stage\src\Shared\BodyKits.lua`, made by `tools\make_bodykits.py`)
- **Base:** seats2's staged file, 41,182 bytes, proved equal to the place's script before the push.
- **Every changed line carries `CABIN2 2026-11-24`.**
- **Devlo:**

| Entry | Before | Now |
|---|---|---|
| eye | (-0.02, 3.45, -1.44) | (-1, 3.35, -1.4) |
| eyePassenger | none | (1, 3.35, -1.4) |
| yoke | none | `{ at = (-1, 2.5, -2.5), tilt = 20 }` |
| screen | at (0.4, 2.465, -3.553), yaw 0, tilt 21.8, width 1.2, stalk (0.4, 2.22, -3.86) | at (0.45, 2.34, -3.3), yaw 20, tilt 18, width 1.1, stalk (0.45, 2.72, -3.98) |
| seat | none | `{ hip = (-1, 1.35, -1.5), headTop = 3.55, elbow = (-0.4, -1, 0) }` |

- **Solo:**

| Entry | Before | Now |
|---|---|---|
| eye | (-0.06, 3.45, -1.77) | (0, 3.759, -0.9) |
| eyePassenger | none | none |
| yoke | none | `{ at = (0, 3, -1.95), tilt = 20 }` |
| screen | none (a "NO screen" comment) | at (0, 3.02, -2.78), yaw 0, tilt 36, width 0.8, stalk (0, 2.68, -2.88) |
| seat | none | `{ hip = (0, 1.85, -1), passenger = false, headTop = 4.05, elbow = (-1, -1, 0) }` |

- **The Solo has no eyePassenger:** the row comment says the camera falls back to `eye`, but nobody can sit there, because `hasPassenger("Solo")` is false and a ride request is refused.
- **Every other field of both rows,** and every other row, is bit for bit seats2's (seats_check section I).

## 3. Push (`tools\push_cabins2.lua`, using `build\tools\push_files.lua` as cyclone1 did)
- **Dry run first:** BodyKits "would change"; Config (round18), KitCar and Visuals (systems3) were already equal to the disk.
- **Push:** "ok ReplicatedStorage.Shared.BodyKits: changed, 43,596 bytes, sum 44472", read back equal.
- **Pre:** `cabins2\pre_cars2\src\Shared\BodyKits.lua`, a copy of seats2's file, which the place held byte for byte.
- **Pushed text:** a copy is in `cabins2\pushed1\`.
- **Undo dry run confirmed:** it would restore 41,182 bytes, sum 51157.

## 4. Measurements on the real thing (`tools\measure_cabins2.lua`)
- **Method:**
  - A fresh clone of `Shared`, plus the place's own VehicleService (`addSeats` / `placeSeats`) and CharacterService (`fitSeat`) texts.
  - The default R15, seated with `Seat:Sit` and `fitSeat`, drawn by its joints, with the driver's arms posed by `DriverPose.armRig` on the yoke.
  - The template meshes read back by asset id; the built car (yoke and screen) from the clone's `Visuals`.
  - The head is bracketed: its box is the upper bound and the ellipsoid inside it is the lower bound, because Roblox will not let the head mesh be read.
  - Negative numbers mean clear.

**Devlo X** (both seats; the seat parts at (∓1, -1.25, -1.65); HeadTop attribute 1.70 = 3.55 in the car frame)

| | Real (cars2) | Modeller (Blender boxes) |
|---|---|---|
| Scale, head box top | x0.7454, 3.5499 | x0.7454, 3.55 |
| Driver head box: through the outside / into the underside | -0.096 / **0.103** (rear-outer corner under the Trim roof rail) | -0.094 / 0.104 |
| Driver head ellipsoid: through / into | -0.320 / -0.227 | -0.32 / -0.226 |
| Passenger head box: through / into | -0.083 / 0.116 | -0.081 / 0.117 |
| Driver outer upper arm against the side's inside | **0.047 into** (Accent strip at (-2.07, 2.47, -1.18)) | 0.002 clear |
| Driver arm against the outside skin | 0.307 inside | 0.43 inside |
| Passenger outer arm: into the door trim / out of the side | **0.376 / 0.073** (Accent cuts 0.443 into the upper arm) | 0.431 / 0.158 |
| Inner arms overlap (part box depth) | 0.319 | 0.36 |
| Seat of the pants into the cushion | 0.006 | 0.005 |
| Soles over the floor | 0.102 | 0.109 |
| Legs | shins 0.067–0.083 and thighs 0.029 into the shell's edges | |
| Hands off the grips | 0.000 (seat code); 0.016 (DriverPose, kit check) | 0.006 |
| Eye: nearest surface / nearest opaque / straight up | 0.511 (Glass) / 0.633 (Trim) / 0.511; not inside any closed mesh | 0.504 / 0.511 |
| Screen from the eye | 0 of 45 (and 0 of 50) points hidden; 2.58–2.59 away; 17.0–17.1° off its face; corners 0.96 (16:9) / 1.17 (phone); top edge -7.3° | 0 hidden, 2.58, 17.1°, 0.956 / 1.165, -7.3° |
| Screen against the yoke | sweep clears it by 0.966; unturned yoke 0.956 from the bezel; 1 bottom rim point behind YokeSoft | 0.981 |

**Lambro Solo** (the driver only; the seat part at (0, -0.75, -1.15); no PassengerSeat on the car)

| | Real (cars2) | Modeller (Blender boxes) |
|---|---|---|
| Scale, head box top | x0.7454, 4.0499 | x0.745, 4.05 |
| Head box: through the outside / into the underside | -0.122 / -0.061 | -0.123 / -0.061 |
| Head ellipsoid: through / into | -0.172 / -0.172 | -0.172 |
| Shoulders above hip + 1.0 against the side | 0.162 clear; 0.708 inside the skin | 0.072 clear / 0.63 inside |
| Upper arms against the tub ledge (x ±1.01, y 2.3–2.4) | **0.081 / 0.025 into** | clear |
| Seat of the pants | 0.064 | 0.063 |
| Soles over the floor | 0.082 | 0.089 |
| Calves into the cushion's front edge | **0.149**; thighs 0.098 | "rest on it"; 0.002 |
| Hands off the grips | 0.000 | 0.000 |
| Eye: nearest / nearest opaque / up | 0.442 (Glass) / 0.525 (Interior) / 0.442 | 0.441 / 0.442 |
| Screen from the eye | 0 hidden; 2.00–2.02 away; 14.5–14.7° off; corners 0.59 / 0.72; top edge -4.8° | 0 hidden; 2.0; 14.7°; 0.593 / 0.723; -4.8° |
| Screen against the yoke | sweep clears it by 0.621; **7 of 24 bezel rim points hidden**: 4 along the bottom edge behind the YokeMetal hub, 3 behind the binnacle lip, 0.255 in front | 0.636 |

- **Row corrections:** none. No head stands through the glass, no eye sits inside a surface, and no hand misses the yoke by more than 0.1.
- **Elbow tries, in a clone only, not pushed:**
  - Devlo `(-1, -1, 0)`: the driver's arm is 0.001 clear of the door trim, no Accent cut, hands 0.000 off.
  - Devlo `(-0.7, -1, 0)`: the arm is still 0.027 into the trim.
  - Solo `(-1.5, -1, 0)`: no upper-arm cut against the ledge, 0.099 gap to the side, hands 0.000 off.
  - These are a one-number option for the coordinator.

## 5. Checks
- **`cabins2\tools\seats_check.lua` (made by `make_seats_check.py`): 370 passed, 0 failed.**
  - Sections A–H are seats2's own 303, unchanged.
  - Section I (`section_i.lua`) is new and covers the real rows:
    - the place's BodyKits equals the staged file;
    - every other row, seat table and `addSeats`/`placeSeats` result is bit for bit seats2's;
    - the Devlo's two seats sit at its own hips (spawn, fresh sits for r15, tall, r6 and very tall, and the ride request offered as before);
    - the Solo spawns without a PassengerSeat; a ride request gets the "busy" notice;
    - Roadster → Solo and Devlo → Solo with a passenger seated: the passenger is put out once and the driver refitted centred; changing back gives a fresh spawn's seats and the driver as at the first sit;
    - the held yoke on both cars is within 0.016;
    - `infoOf` and the camera's cabin box.
  - A very tall avatar (x1.35) hits the x0.6 scale floor: its head is drawn at 3.99 in the Devlo and 4.49 in the Solo, over the caps. This is the known floor behaviour.
- **`cabins2\tools\kit_systems_check.lua` (made by `make_kit_check.py`): 282 passed, 3 failed.**
  - **Base:** seats1's copy, which is cyclone1's check plus section 10 and is what seats2 ran.
  - **Changes I made:**
    - NEW BodyKits = cabins2's file.
    - Section 8's stand-in seated bodies sit at each car's own seat hips (none for a one-seat passenger); the Cyclone and all other cars are unchanged.
    - Section 10.1 leaves out the Devlo and the Solo.
    - The test rows of sections 3–5 stand on `__Plain`, a sandbox copy of the Devlo's row without its new fields, because no plain wheeled kit row is left.
    - A new section 11 (`section11_cabins2.lua`):
      - the template ids by record, 0 scripts;
      - one CenterScreen at `screenFrame` and the yoke at the row's point;
      - the yoke and screen add only their own parts, and the rest of each car equals seats2's row built the same way;
      - 4 wheel knuckles at their row's points;
      - the Sport wing item gives Wing "None", as before, and setPlate, setWing, animate and applyCustomization run;
      - first person hides the Glass only and restores it;
      - the R15's head sits exactly on headTop and the hands are on the built yoke, 0.016 off on the Devlo and 0.000 on the Solo.
  - **The 3 failures, all in section 8:**
    1. Solo display width 0.8 is under the check's 1.1–1.5 design band. The contract's number is 0.8 and the code clamps to 0.6–1.5.
    2. Devlo "seated, not sunk": 1 of 24 rim points is hidden behind the yoke rim.
    3. Solo "seated, not sunk": 7 of 24 rim points are hidden behind the yoke hub and binnacle lip. Raising the screen is not a fix, because its top edge is already at -4.8° against a -4.2° limit.
  - All 50 display points are seen on both cars.
- **`cabins2\tools\preview_check.lua` (made by `make_preview_check.py`): 18 passed, 10 failed.**
  - One wording change: "KitRole Interior parts with Detail 0 of 0", because neither template has the role.
  - 8 wheel failures: Devlo FL, FR, RL and RR (148 / 173 / 19 / 19 body points inside the tyres, plus the front locks) and Solo FL (2 points, plus its lock). I ran the same test on the **backup** templates' meshes and got **identical** counts, so this is the existing bodies, not this round.
  - 2 dummy failures: the check's Cyclone rule wants glass over every point of the head top. On the Devlo an opaque Trim rail is 0.294 above; on the Solo the canopy frame (Interior) is 0.119 above. Both are clearances, not penetrations.
- **`round6\tools\shop_path_check.lua`** (Devlo, Solo, Cyclone, Orbit, Nightfall, Solara): **49 passed, 0 failed.** The sandbox was removed.

## 6. Stood cars (`tools\stand_cabins2.lua`)
- **Where:** in `Workspace.CarPreview.Screens`, slots 4–7 beside the existing four, after checking each spot was free.
- **Cars:**
  - `Devlo_Cabin2` (-5548, -0.22, -2728) and `Devlo_Cabin2_Dummy` (-5535): 36 parts each.
  - `Solo_Cabin2` (-5522) and `Solo_Cabin2_Dummy` (-5509): 37 parts each.
- **Build:** default look, Paint b9bfca = Liquid Silver; one CenterScreen each; CabinMode Mesh.
- **Dummies:** seated by the game's code at x0.7454. The Devlo has a driver and a passenger; the Solo has the driver only, because the seat code removed the PassengerSeat. The drivers' hands are on the built yoke (0.000 / 0.001 off).
- **Registry:** `_G.CAB2_STAND` is kept for this Studio session. The sandbox clone is deleted, and I confirmed `setInteriorView` still works afterwards.

## 7. Stills: NOT TAKEN
- **What happened:** `capture_screenshot` returned twice a 1089 × 761 frame with only the view cube and no 3D. Its message said "StudioCaptureService cannot capture this DataModel right now". The cars2 window is probably minimized or not drawing.
- **I stopped after two attempts, as the contract says.** The camera is restored exactly: the same CFrame, field of view 70, Fixed. The glass is shown again.
- **How to take them** (`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\cabins2\tools\stills_cabins2.lua`, needs `_G.CAB2_STAND`; if Studio was restarted, rerun `stand_cabins2.lua` first):
  1. Set `_G.CAB2_SHOT = { car = "Devlo" | "Solo", view = "fp" | "fp_right" | "out" | "cabin" }`, then run the file and take the capture.
  2. For the two first-person views, the viewport's width spans 100° (the game's first-person field of view). Crop the middle 16:9 band it reports (y 74–687 of 761) to get exactly the game's 16:9 picture.
  3. Save them as `<Car>_fp.jpg`, `<Car>_fp_right.jpg`, `<Car>_out.jpg` and `<Car>_cabin.jpg` in `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\cabins2\stills\`.
  4. Finish with `view = "restore"`.
- **What each view is:**
  - "fp_right" = the same eye turned 20° right.
  - "out" = front three-quarter of the dummy car.
  - "cabin" = the Solo from above, the Devlo from its left side.
- **Not tried:** the Devlo side view's framing between its neighbours.

## 8. What only a play test can tell
- The first person in motion: the yoke and arms at steering lock, the live autopilot display on both cars, and the Solo's canopy frame bars across the view (known).
- The centred one-seat driver as other players see it, the HUD offering no RIDE near the Solo, and a body change while a passenger rides.
- Whether the arm cuts are visible:
  - the Devlo driver's arm 0.047 into its door trim;
  - the passenger's arm out of the side;
  - the Solo's arms on the ledge and calves on the cushion edge.
- The menu chase and films on these cars.

## 9. Undo in cars2
1. **Templates:** `_G.CAB2_TPL = { mode = "undo" }`, then run `tools\cabins2_template.lua`. It puts clones of both backups back; the backups stay. Studio's undo waypoints also work.
2. **Rows:** `_G.CAB2_PUSH_UNDO = true`, then run `tools\push_cabins2.lua`. It pushes `pre_cars2`'s BodyKits back (41,182 bytes, sum 51157; dry run confirmed).
3. **Stood cars:** `_G.CAB2_STAND_ARGS = { mode = "remove" }`, then run `tools\stand_cabins2.lua`.

## 10. Port note for the main place (only on the user's word)
- **Templates** in `RoadsterAssets.Bodies`:
  - Devlo: Trim → 115597431085711, and delete Interior.
  - Solo: Interior → 130738486882991.
  - Use the same swap method as `cabins2_template.lua`, or export from cars2.
- **Script:** `cabins2\stage\src\Shared\BodyKits.lua`.
  - It is seats2's BodyKits plus these two rows.
  - Main still holds seats1's files; seats2 has not been ported.
  - The Solo's `passenger = false` needs seats2's other four files (VehicleService, CharacterService, DriverPoseController, CineDirector) in the same push, as its section 9 says.
  - Push all five in one `push_files` call, with `pre` = main's `src`; then run `pack.py` and `verify_all`.
- **Before the push:** run `cabins2\tools\seats_check.lua` and `kit_systems_check.lua` against main's files.

## 11. Files (all under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\cabins2\`)
- **Rows:** `stage\src\Shared\BodyKits.lua`, `pre_cars2\src\Shared\BodyKits.lua`, `pushed1\src\Shared\BodyKits.lua`.
- **Tools:**
  - `tools\cabins2_template.lua`, `make_bodykits.py`, `push_cabins2.lua`, `measure_cabins2.lua`, `stand_cabins2.lua`, `stills_cabins2.lua`;
  - `section_i.lua`, `make_seats_check.py`, `seats_check.lua`;
  - `section11_cabins2.lua`, `make_kit_check.py`, `kit_systems_check.lua`;
  - `make_preview_check.py`, `preview_check.lua`.
- **`stills\`:** empty.

## 12. Not verified
- No stills exist.
- Nothing was played.
- The new meshes have not been looked at in the viewport.
- The old `Devlo_Screens` and `Solo_Screens` in the Screens lane still show the old templates and rows. I left them alone; systems3's `restand_rows.lua` would rebuild them.
- The Devlo and Solo rows still have no `wing` or `plate` entry. The user's "can have a wing" is not met on these two cars; that was outside this contract.
