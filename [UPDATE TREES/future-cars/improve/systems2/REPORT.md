# Flat wheels on hover cars (systems2): report

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

User, 2026-11-23: "remember each car even floating ones need to have the same tieres". Design (the coordinator's): a hover car wears the game's four wheels turned flat as its hover units. Staged files only: nothing under `src\` edited, no Studio calls, no uploads, nothing run.

## Status
| item | state |
|---|---|
| 1 Row data (`flat`, `tilt`, `hoverSpin`) | done, documented in the BodyKits header |
| 2 KitCar flat wheels | done (staged); not run |
| Spin decision | made: flat wheels spin slowly, `hoverSpin` default 0.2 turns/s |
| 3 RIMS / glow plate / WheelMode | checked by reading; nothing needed fixing |
| 4 Check | section 7 written in `systems2\tools\kit_systems_check.lua`; not run |
| Flat-wheel numbers for Nightfall / OrbitNew / NightfallNew | not done: a decision is needed (see Open) |

## Files
Starting points and baseline sizes (bytes) when copied:
| file | started from | baseline size | staged size |
|---|---|---|---|
| `systems2\stage\src\Shared\KitCar.lua` | `round2\stage\src\Shared\KitCar.lua` | 15,346 | 17,241 |
| `systems2\stage\src\Shared\BodyKits.lua` | `round2\stage\src\Shared\BodyKits.lua` | 23,324 | 24,973 |
| `systems2\tools\kit_systems_check.lua` | `systems\tools\kit_systems_check.lua` | 26,972 | 37,783 |

- **Visuals:** `systems\stage\src\Shared\Visuals.lua` (174,631) is unchanged and is not copied into systems2. Use the systems copy.
- **Correction to my round-1 report:** the systems check file is 26,972 bytes, not the 26,567 I gave (that was before its last edit). 26,972 is the version that ran 91 / 0.
- **`src` at the end of this job:** KitCar 11,670, BodyKits 15,490, Visuals 166,431. These are unchanged since round 1.
- round2's and systems' files are untouched.

## Row data (BodyKits)
- **`wheels` on a hover row:** may hold flat wheels: `{ corner = "FL" | "FR" | "RL" | "RR", at = Vector3 (the wheel's centre), radius = number, flat = true, tilt = number? }`.
  - `tilt` is in degrees: how far the axle leans outward from straight down (default 0).
  - The tyre is 2 x radius across. It is 0.69 x radius thick at the front corners and 0.85 x radius at the rear (the Roadster's front and rear tyre widths).
- **`hoverSpin`** (new row field): turns per second for the flat wheels; default `BodyKits.HoverSpin = 0.2`; 0 = still.
- **`BodyKits.flatFrame(w)`:** returns `CFrame.new(w.at) * CFrame.Angles(0, 0, side * (rad(tilt) - 90°))`, with side from the sign of `at.X` (as the Roadster wheel's own left/right turn).
  - The wheel's axle (its knuckle's X axis) becomes vertical, and the rim's outer face points down.
  - The outer face is +X on a right wheel and -X on a left wheel, so left and right are mirrored as upright wheels are.
- **`hover` keeps its meaning everywhere:** no tyre marks, smoke, sounds or rumble (TireFx), and nothing paired with the physics wheels. The header line for `wheels` now reads "with `hover` only flat ones".

## KitCar
- **Building a flat wheel** (`KitCar.lua` 114-168): it takes the same path as a template corner without a hub.
  - `Visuals.Kit.wheel` builds the Roadster's wheel (mesh wheel, or the parts wheel while the meshes are out), with every part name kept.
  - It is scaled about its axle to `radius`. The wheel is built even if the template has a hub at that corner.
  - Then the mount is renamed and its weld to the root is set to `BodyKits.flatFrame(w)`.
  - Each piece's CFrame is reset from its weld, because a model outside the world doesn't solve its welds (displays, checks).
- **Never paired:** the mount is named **`HoverWheel`**. `CarVisualController.lua:611` pairs only parts named "WheelKnuckle" with the physics wheels; those are the ones it moves (`:913-951`), clamps under the arch (`:941-946`) and spins (`:953-960`).
  - The flat tyre still lands in its `tyreWelds` map (`:602-609`). That map is only read for paired knuckles, so this is harmless.
  - A flat wheel gets no `WheelOffset`, `SpinScale` or `ArchMax`, and is not in `st.wheels`, so KitCar never steers or rolls it.
  - `skipWheels` stays false (`:918`, no paired wheels), and KitCar's own wheel loop has nothing upright to move.
- **Spin (decision: it spins):** KitCar.animate (`311-319`) turns each flat tyre's weld (`tWeld.C0 = Angles(-spin, 0, 0)`) about its own vertical axle at `hoverSpin` turns per second.
  - That is one weld write per flat wheel per frame. animate only runs for cars inside `CarVisualController`'s ANIMATE_DISTANCE (700 studs, `:874`), the same gate as upright-wheel spin.
  - With `hoverSpin = 0` nothing is written.
  - Left and right spin mirrored, like an axle's wheels.
  - It spins whatever the car does, including when parked: it reads as a running hover unit.
  - The lit rim plate is welded to the tyre, so it turns with it.
- **WheelMode:** the model's `WheelMode` comes from the built wheel ("Mesh" or "Parts"), as on wheeled template cars.

## RIMS, the glowing-rims plate and WheelMode: checked by reading
Line numbers are in `src` as it is now.
- **Rim colours:** `CosmeticFxController.lua:50-54` (TARGETS by name) and `:161-181` (`collect`). The flat wheel's pieces keep the names RimEdge, RimDisc, StarSpoke and HubCap (the parts wheel's StarSpoke ×5 a wheel). Every RIMS item's colour, material and reflectance (`:1068-1103`) lands on them as on the Roadster. **Works.**
- **Ring rims:** `setFaceInset` (`:207-218`) shrinks only the round face of the cylinder rim parts (their own Y/Z axes), so it doesn't care how the wheel lies. **Works.**
- **Glowing rims, mesh wheel:** `meshGlowPlate` (`:302-361`). The plate goes on the StarSpoke's own +X side (its outer face, now facing down) and is welded to the tyre (it turns with the spin). Its size is scaled by the spoke's height / 1.94, so it fits the scaled wheel. **Works.**
- **Which face lights:** `rimSurface` (`:262-266`) picks the face pointing away from the car's middle. For a flat wheel the plate sits below the middle (and outward with a tilt), so the lit face is the down / outward one. **Works.**
- **Glowing rims, parts wheel:** the spoke blocks (`:373-397`) use the same outward test. **Works.**
- **Shop Rims card:** `ItemPreview.lua:48-63, 76-118` always cuts the front-left wheel from the default (Roadster) template car. **Unaffected:** the card shows an upright Roadster wheel for every car, as before.
- **Shop showcase car:** `ItemVisual.lua:154-213` builds the hover car with its flat wheels and runs `Fx.applyTo` on it, so the RIMS colours show there.
- **Mesh-wheel rebuild:** `CarVisualController.lua:777-809`. A hover car built while the wheel meshes were unavailable has `WheelMode` "Parts" and is rebuilt once `Visuals.ensureWheels` (read as the Roadster's body, `:783`) is true, as upright kit cars are. A hover car without wheels keeps "Mesh" and is never rebuilt.
- **Far-away hiding:** `CarVisualController.lua:137-148`. The DETAIL list hides RimEdge, StarSpoke and HubCap beyond 150 studs, as on upright wheels.
- **TireFx:** `TireFxController.lua:27-29, 41, 50` reads `hover`, so a hover car has no tyre marks, smoke, sounds or rumble with or without flat wheels.

No fix was needed anywhere.

## Check (systems2\tools\kit_systems_check.lua)
- **Sources:** NEW loads KitCar and BodyKits from `systems2\stage`, and Visuals from `systems\stage`.
- **Section 2:** finds a row's template in `RoadsterAssets.<folder>` (round2's preview rows live in BodiesPreview). It leaves rows with flat wheels or `folder` out of the before/after compare, as it does rows with wing / yoke / plate.
- **Section 6:** expects 0 wheel parts only on hover rows without `wheels`.
- **Section 7 (new):** builds `__SysFlat` on a hover template: four flat wheels, radius 0.9, the rear two tilted 15 degrees, hoverSpin 0.5. It checks:
  - built by KitCar, with the Roadster's WheelMode;
  - the Roadster wheel's names (Tyre, RimEdge, RimDisc, StarSpoke, HubCap) in the same counts as the Roadster's four wheels;
  - 0 parts named "WheelKnuckle", 4 "HoverWheel"; the row still `hover`;
  - for each wheel: tyre centre at `at` (within 1e-3), 2 x radius across, axle angle from vertical = the tilt within 0.05 degrees, every rim piece below the tyre's centre;
  - steer 1 at 60 studs/s moves no mount;
  - hoverSpin 0.5 turns each tyre 0.314 rad in 0.1 s about its own axle;
  - `__SysFlatStill` (hoverSpin 0) never turns;
  - for every RIMS item, the real `src` CosmeticFxController.applyTo paints the flat wheels' rim pieces exactly as the Roadster's (name, colour, material, reflectance in order), makes the same number of RimGlowPlate parts, and puts each one under its wheel;
  - a hover row without wheels is among the before/after compares of section 2.
- **Run it** in the local copy with the templates (and round2's BodiesPreview), with the file server on 58761.

## How to merge
1. **On top of round2:** merge `systems2\stage\src\Shared\KitCar.lua` and `BodyKits.lua` over round2's (their baseline sizes: 15,346 / 23,324). They contain round2's `folder` field and the systems work unchanged, plus the blocks above.
2. **Into `src`:** compare `src\Shared\KitCar.lua` (11,670) and `BodyKits.lua` (15,490) and three-way merge. Visuals comes from `systems\stage` (baseline `src` 166,431).
3. Run the check, then push KitCar, BodyKits and Visuals together.

## Read, not run
Every file was read by hand for syntax and definition order:
- `BodyKits.flatFrame` / `HoverSpin` are defined before KitCar uses them, at build time.
- `continue` is inside the wheel loop.
- `st.flat` / `st.hoverSpin` are set on every build.

Nothing was run.

## Choices
- The flat wheel is the Roadster wheel scaled by `radius`, front / rear width by corner letter as upright wheels.
- The mount name is `HoverWheel`.
- Left / right comes from the sign of `at.X`, as the wheel builder does.
- `tilt` leans the axle outward.
- Flat wheels spin (default 0.2 turns/s, as row data); "still" is `hoverSpin = 0`.
- A template's own hub at a corner is ignored for a flat wheel: a flat wheel is always the Roadster's.

## Open
- **Decision needed: no row has flat wheels yet.** Nightfall (live) and the previews OrbitNew / NightfallNew model their own hover pods at their `jets` points (OrbitNew ±2.5, 0.83, ±4.6; NightfallNew ±2.45, 0.8, -4.85 / 4.95). Flat wheels belong in those same places. Either the pods give way to the wheels (a template change for the modellers), or wheels go in only where the pods allow.
- **No room check:** nothing checks that a template leaves room for a flat wheel under its body. Each wheel is 2 x radius across and 0.69–0.85 x radius thick, centred at `at`.
- **Shop card:** the shop's Rims card shows an upright Roadster wheel for every car, hover cars included (unchanged).
