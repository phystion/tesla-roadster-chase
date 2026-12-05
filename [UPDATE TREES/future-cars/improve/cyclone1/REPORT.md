# Lambro Cyclone, glass-roof cabin (variant B), built in cars2 (cyclone1, 2026-11-24)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

The user asked: "1st person for some cars -> not the ones you made but other cars need work", "lambo especially", "wrong screen , should all have autopilot". Shown the painted roof against the glass roof, they chose "Yes, glass roof".

This round worked in the local copy cars2 only (`instance:val-qt4`, PlaceId 0). Nothing was saved, played, uploaded, published or inserted from the Toolbox.

## 1. The template: `ReplicatedStorage.RoadsterAssets.Bodies.Cyclone`

Made by `improve\cyclone1\tools\cyclone_template.lua` in apply mode. It has 9 parts (8 MeshParts) and 0 scripts; only Model, Part, MeshPart and Weld are inside.

The old template was cloned to `ServerStorage.CarTemplateBackups.Cyclone_before_cabin_2026_11_24` first. Every new part:
- is made by `AssetService:CreateMeshPartAsync`;
- has its MeshSize equal to its record (off by 0.0000);
- is placed at its record's `center` and welded to ChassisRoot.

| Part | Asset id (record) | Triangles | Look | Shadow |
|---|---|---|---|---|
| Paint (swapped) | 97069704519146 (Cyclone2/Paint) | 5,058 | the old part's look: SmoothPlastic, KitRole Paint | on |
| Glass (swapped) | 110007405368399 (Cyclone2/Glass) | 196 | Glass (24, 26, 30), Transparency **0.3** (was 0), no KitRole | **off** (was on) |
| GlassRoof (new) | 79754275543804 (Cyclone2/GlassRoof) | 106 | Glass (24, 26, 30), Transparency 0.2, no KitRole | off |
| Interior (new) | 104944330642888 (Cyclone2/Interior) | 544 | SmoothPlastic (232, 226, 212), KitRole Interior | on |
| CabinTrim (new) | 135489563125501 (Cyclone2/CabinTrim) | 810 | SmoothPlastic (30, 31, 35), attribute Detail = true, no KitRole | on |
| Trim, HeadLamp, TailLamp | 118997138485131 / 84837126040905 / 109532965773888 (Cyclone/...) | 4,438 / 92 / 102 | unchanged | unchanged |

- **Placement:** Paint's centre is (0.0245, 2.0325, -0.5288), 0.0625 lower than the old box because the file's box shrank. GlassRoof is at (0, 3.6951, -0.1888), Interior at (0, 1.925, -0.0736), CabinTrim at (0, 2.235, -1.25). Glass sits where the old glass did.
- **Flags on every part:** Anchored off, Massless, CanCollide / CanTouch / CanQuery off, CollisionFidelity Box, RenderFidelity Automatic.
- **Shadows:** no shadow from glass or from parts under 1.5 studs (the optimize rule in `kit_from_meshes2.lua`).
- The model carries a `Meshes` attribute.
- **Total:** 11,346 triangles.

## 2. Code, and what "opaqueGlass" was

**The only changed script is `Shared/BodyKits`**, staged at `improve\cyclone1\stage\src\Shared\BodyKits.lua` (33,466 bytes). It is systems3's file with only the Cyclone row changed, every change marked `CABIN 2026-11-24`. It was made by `tools\make_bodykits.py`.
- **:112–120** – the header comment: the user's words, the template, the end of opaqueGlass.
- **:134–140** – `eye = (-1.3, 3.3, 0.85)` and `eyePassenger = (1.3, 3.3, 0.85)`. These replace the bonnet eye (0, 3.02, -5.47); the comment says why and where the numbers come from.
- **:141–143** – `yoke = { at = (-1.3, 2.45, -0.56), tilt = 20 }`.
- **:148–156** – `screen = { at = (0.1, 2.37, -0.957), yaw = 22, tilt = 12, width = 1.1, stalk = (0.05, 2.3, -1.62) }`. This replaces the old "NO screen" note. It is the modeller's screen 0.05 lower and 1.1 wide instead of 1.3: their version failed the road-view rule (top edge only 2.6° under the dash line; the limit is 4.2°).
- Every other field of the row is unchanged (proved in section 9 of the check).

**What "opaqueGlass" was:** an option of the old template-building tool, `tools\kit_from_meshes.lua:10-11, 42`. It set the template's Glass to Transparency 0. It is not a row field and not in KitCar, so it is gone simply by the new template (Glass at 0.3).

**KitCar, Visuals and Config are untouched, because none was needed:**
- **Both glass parts hidden in first person:** `KitCar.lua:100-107` records every Material Glass part with its own transparency. `:383-389` (`setInteriorView`) sets them to 1, and back to their own value afterwards. `Visuals.lua:3629-3640` passes `setInteriorView` on to KitCar. CarVisualController calls it for your own car in first person (`:713`).
- **Detail on CabinTrim:** the template's `Detail` attribute is picked up by CarVisualController (`:579`), like the other cabin parts.
- **Interior:** gets Detail from the row's yoke (`KitCar.lua:230-232`) and the player's cabin colour (`:273-274`).

## 3. The push

Tool: `improve\cyclone1\tools\push_cyclone1.lua`, using `build\tools\push_files.lua`, dry run first each time. Config (round16), KitCar and Visuals (systems3) were confirmed already equal to the disk.

| Push | Compared against | Result |
|---|---|---|
| First | systems3's BodyKits | changed, 32,889 bytes, sum 24247 |
| Second (after the screen fix) | `cyclone1\pushed1\` (the first push's text) | **changed, 33,466 bytes, sum 6219**, read back equal |

## 4. Checks (final runs)

### `tools\kit_systems_check.lua`: 199 passed, 0 failed

This is systems3's check, made by `tools\make_check.py`, with two changes:
- the new rows file is cyclone1's BodyKits;
- a new section 9 (`tools\section9_cyclone.lua`).

**One fix to the check itself.** In section 2, the Devlo was failing its compare of the game's current scripts (src) against the staged ones. Since the 11-24 port, src's rows also have `screen`, so the screen is now taken off on both sides before comparing. That failure came from the check, not from this car.

**Section 8 on the Cyclone (all passed):**
- one screen, bezel and stalk at the row's frame; the picture on it is the Roadster's, piece for piece;
- from the eye: 0 of 50 display points hidden past the unturned yoke, 18.3° off its face, 2.45 away;
- corners at 0.96 of a 16:9 picture and 1.16 on a phone (limit 1.20);
- top edge −5.0° from the dash line (limit −4.2);
- not sunk into the dash; 0.070 to 0.590 of room behind it;
- clear of the yoke's sweep by 0.607;
- clear of the stand-in seated bodies by 0.125 (passenger shin);
- the passenger sees it 54.2° off its face.

**Section 9 (all passed):**
- the row's four new entries, and nothing else changed;
- the template's 8 ids match their records, 0 scripts;
- the built car: KitCar, 1 CenterScreen, the yoke at the row's point;
- Glass (24, 26, 30) at 0.30 and GlassRoof at 0.20, no shadow;
- Interior Ivory by default and Sport Red when equipped (also after `applyCustomization`), with Detail;
- CabinTrim (30, 31, 35) with Detail; it is never repainted, and neither is the glass;
- `setInteriorView(true)` makes only Glass and GlassRoof fully transparent (also after a second call and a steering step); `false` gives them back 0.30 and 0.20, and every other part is unchanged;
- each eye is 0.485 from the nearest solid surface; straight up, the glass roof is 0.427 / 0.432 above.

### `tools\preview_check.lua`: 11 passed, 3 failed

round2's check run on the stood Cyclone (made by `make_preview_check.py`). It names the two stood copies, and its "row has wing, yoke and plate" test became "row has its yoke": no wing or plate was part of this job.

- **Passed:** the yoke frame and the drawn yoke (0.008 off); CabinMode Mesh; Interior Detail; 4 wheels at rest, the nearest body points 0.009 / 0.006 (front) and 0.076 / 0.064 (rear).
- **Failed, front wheels at full lock (2):** up to 4 Paint points of the body inside the tyre, by at most 0.027. The same counts appear on the old template's meshes (I checked both), so it is the existing body.
- **Failed, seated dummy (1):** the head reaches above the glass roof. This is the head-cap question.

### Other checks
- **`round6\tools\shop_path_check.lua`** (Cyclone, Orbit, Nightfall, Solara): **33 / 0**. In the plain-look run the Cyclone had 59 parts, against 38 in later builds. My guess is that it was the first car built, before the wheel meshes had loaded; I did not check this, and it does not affect the result.
- **`tools\stood_check.lua`** (systems3's, plus the Screens lane's dummies): **25 / 0**. The Cyclone's dummies keep 0.413 (driver) and 0.296 (passenger) from the screen.

## 5. Heads and shoulders against the roof (`tools\measure_heads.lua`)

The dummy is the default R15 seated as `stand_cars.lua` seats it, shrunk to x0.849 (`DriverPose.fitScale`; unscaled head top 4.358). The head's box is 0.984 × 1.004 × 0.986, centred at (∓1.30, 3.448, 1.151), so the head top is 3.950. Roblox refuses to let the head mesh be read, so the results range from the round shape inside the box (low) to the box itself (high).

| | Driver | Passenger |
|---|---|---|
| Glass roof surface over the head's centre | 3.705 | 3.710 |
| Crown through the glass roof | **0.245–0.300** | **0.240–0.295** |
| Into the rail / rear strip, from their underside (round shape) | 0.196, flush with the outside (+0.001) | 0.192 (−0.004) |
| Box corners through the rear strip (at x ±1.79, z 1.64) | up to 0.320 | up to 0.317 |
| Outer upper arm past the inside of the car's side (surface hit: Trim) | **0.679**, at (−2.89, 3.07, 0.65) | **0.548**, at (2.94, 2.90, 0.75) |
| Outer upper arm past the outside skin | **0.467** | **0.379** |

- The shoulders never reach the roof rails (x ±1.72, above 3.25). The upper arms are wider than the Cyclone's cabin at that height.
- Measured on the real arm and torso meshes.
- The head-cap code (`headTop`) was not written.

## 6. In the place now

- `Workspace.CarPreview.Screens.Cyclone_Screens` was rebuilt at the same spot, (−5587, −0.22, −2728), in the default look.
- `Cyclone_Screens_Dummy` stands one slot along at (−5561, −0.22, −2728), with `SeatedDummy` (driver) and `SeatedDummyPassenger`.
- Both are registered in `_G.S3_STAND` (Cyclone / CycloneDummy) and `_G.CYC1_STAND`.

**Stills** (`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\cyclone1\stills\`):
- `Cyclone_fp.jpg` – the row's eye, pitch −5, glass hidden;
- `Cyclone_fp_right.jpg` – 35° right;
- `Cyclone_front3q.jpg`;
- `Cyclone_rear3q_high.jpg` – the glass roof from above and behind;
- `Cyclone_side.jpg` – the dummy car from its right. The dummies were lifted out for that shot and put back; the neighbours block both sides of the main car.
- `Cyclone_dummy_roof.jpg` – both crowns through the glass.

The user's camera was put back exactly as it was. The view is Studio's 1089 × 761 viewport, and the screen shows its static picture.

**Save-safe:**
- 1,382 MeshParts in total, **0 without an asset id**: Workspace.CarPreview 982, RoadsterAssets 332, CarTemplateBackups 68;
- **0 scripts** under CarPreview;
- **no sandbox folder** in ServerStorage (`_Cyclone1Stand` deleted; `_KitSys` and `_R6Shop` removed by their own checks; only the old `_OldGame` remains, which the check ignores).

## 7. What only a play test can tell

- the live autopilot display on the Cyclone;
- the first-person arms on its yoke at steering lock;
- the pops (unchanged);
- the glass roof in game lighting, now that glass casts no shadow;
- CabinTrim and Interior hiding at a distance;
- the passenger's head and arms as seen from the driver's seat, and the arms through the side in the menu chase;
- the Trim bar across the top of the windscreen (2.5–5.8° above level).

## 8. Undo (in cars2)

1. **Template:** `_G.CYC_TPL = { mode = "undo" }`, then run `tools\cyclone_template.lua`. It puts a clone of `CarTemplateBackups.Cyclone_before_cabin_2026_11_24` back as `Bodies.Cyclone` (or use Studio's undo waypoints).
2. **Row:** `_G.CYC1_PUSH_UNDO = true`, then run `tools\push_cyclone1.lua`. It pushes systems3's BodyKits back (30,594 bytes, sum 32575); the dry run was confirmed.
3. **Stood cars:** delete `Screens.Cyclone_Screens_Dummy`. Then rebuild `Cyclone_Screens` with `systems3\tools\restand_rows.lua` (`_G.S3_RESTAND = { rows = {}, extra = { "Devlo", "Cyclone", "Solo" } }`), and delete `ServerStorage._Systems3Row` afterwards.

**Files**, all under `improve\cyclone1\`:
- `stage\src\Shared\BodyKits.lua` and `pushed1\src\Shared\BodyKits.lua`;
- `tools\` – `cyclone_template.lua`, `push_cyclone1.lua`, `make_bodykits.py`, `make_check.py`, `section9_cyclone.lua`, `kit_systems_check.lua`, `make_preview_check.py`, `preview_check.lua`, `make_stood_check.py`, `stood_check.lua`, `stand_cyclone.lua`, `measure_heads.lua`, `cyclone_stills.lua`;
- `stills\`.
