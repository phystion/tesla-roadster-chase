# Per-car seats (seats1, SEATS 2026-11-24): the mechanism, the Lambro Cyclone in cars2, Devlo X / Lambro Solo proposals

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

Asked: "Let each car set its own seat spot in code, so avatars sit inside these cabins?" — answered "Yes, per-car seats". Work was done in the local copy cars2 only (`instance:val-qt4`). Nothing was played, saved, published or uploaded.

## 1. The row entry and the helper

**Row entry** (documented in BodyKits' header after `screen`):

`seat = { hip = Vector3?, passenger = Vector3?, headTop = number, recline = number?, elbow = Vector3? }`

- **`hip`**: the driver's hip joint in the car frame. The Roadster's is (-1.3, 1.35, 0.75). The whole seat moves by `hip` minus that point: VehicleService's seat part, the cushion and MinButt all follow.
- **`passenger`**: the passenger's hip joint. Nil means the driver's hip mirrored.
- **`headTop`**: an exact cap. It is the highest point of the seated head's box, carried through the rig's own joints in the drawn pose with the neck turned level. A taller avatar is scaled down to fit, never below `BodyKits.Seat.MinScale` (x0.6). Accessories that reach above `headTop` are hidden while seated.
- **`recline`**: degrees; nil means 18.
- **`elbow`**: the driver holds the yoke with the game's first-person arm solver, elbows pointing this way, as everyone else sees them. It needs the row's `yoke`.

**Helper:** `BodyKits.seat(id, passenger?)`.
- A row without `seat` returns the identical tables `BodyKits.Seat.Driver` / `.Passenger`. These hold today's numbers, moved here as the one place that holds them:
  - hip (-1.3, 1.35, 0.75), cushion 0.85, roof 3.83, recline 18
  - seat-part offset (-1.3, -1.25, 0.6), MaxHead 1.98, MinButt -1.02
  - the passenger's mirrored
- A row with `seat` returns a cached custom table: custom = true, hip, cushion, headTop, recline, the seat-part offset, maxHead = 1.98 + (headTop - 3.83), minButt, minScale, elbow. The passenger never gets `elbow`.
- A malformed entry falls back to the Roadster's seat, with a warning.

**The Cyclone's row:** `seat = { headTop = 3.6, elbow = Vector3.new(0, -1, 0) }`. It keeps the Roadster's seat place, because the uploaded dash has its steering column stub at x -1.30.

## 2. Changed files

Every changed line is marked `SEATS 2026-11-24`. The src variants are under `seats1\stage\src\`; the cars2 variants of the two server scripts are under `seats1\stage_cars2\`.

**`Shared/BodyKits.lua`** (40,098 bytes; staged on cyclone1's file)
- 60–75: documentation of the `seat` entry
- 173–178: the Cyclone's `seat`
- 437–504: `BodyKits.Seat` (today's numbers, `MinScale` 0.6) and `BodyKits.seat`

**`Shared/DriverPose.lua`** (35,828 bytes)
- 30–34: header
- 40–45: RECLINE, HIP, CUSHION_Y and ROOF_Y are now read from `BodyKits.Seat.Driver` (same values)
- 198–208: `measure` adds `headChain` / `headHalf`, read from the joints
- 212–276: new `chainTo`, `partAt`, `headTopAt`
- 279–286: `rootIn(m, scale, seat?)`
- 316–331: `accessoriesOutside(char, carFrame, seat?)` adds the `headTop` limit
- 344–359: `fitScale(m, seat?)`, exact for custom seats
- 549–551 and 587: `armRig(..., elbow?)`
- Without a seat, or with a seat that is not custom, every function runs its old code.

**`Server/Services/VehicleService.lua`** (src variant 54,638 bytes; cars2 variant 53,420)
- 63: requires BodyKits
- 554–563: SEATS built from `BodyKits.Seat`
- 594–627: new `placeSeats(model)`. It moves the seat parts to the body's seat and sets MaxHead, Recline, MinButt and HeadTop, writing only what differs.
- 715–721: `applyLook`, which is the only thing that writes a car's Body attribute (at spawn and on every equip), now calls `placeSeats`, and then `CharacterService:refitCar` if a seat changed.
- No new remote and no per-frame work.

**`Server/Services/CharacterService.lua`** (src variant 38,682 bytes; cars2 variant 37,722)
- 33: API documentation
- 57–59: `Ride.fit`, plus requires of DriverPose and `SEAT_MIN_SCALE`
- 264–360: `fitSeat`. Today's fit and scaling code is moved here line for line, and an exact path is added for seats with HeadTop. The exact path scales by the share that puts the drawn head top on the cap, around MinButt, with at most two steps and the x0.6 floor.
- 409–424: `seat()` keeps what the sit started from and calls `fitSeat`.
- 444–474: `refit(player)` and `refitCar(car)`. They give the body its own size back, reset the SeatWeld, and fit it again while it stays seated.

**`Client/Controllers/DriverPoseController.lua`** (25,346 bytes)
- 91–93: new record fields
- 277–319: `heldOff` / `heldPose`: the held yoke for a driver on a seat with `elbow`, not in your own first person. The arm rig is re-read every 0.5 s and re-solved only when the yoke turns.
- 340–342 and 543: the accessory check gets the seat.
- 493: the body's seat is read with the 0.5 s check.
- 508–513: the held pose, or today's fixed pose.

**`Shared/Cinematic.lua`** (152,000 bytes; the lobby menu chase)
- 2744–2799: on a body change, re-seat the driver; `_heldArms`; `_seat`
- 2946: a new avatar resets its size and arms
- 2964–2973: the fit uses the look's body seat, from the avatar's own size
- 2989–2996: recline from the seat; the held yoke
- 3003: accessories against the seat

**`Shared/AdminAbuse/CineCast.lua`** (11,200 bytes)
- 147–214: `Cast.seated(..., seat?)` uses the seat's rootIn, recline, cap and room.

**`Shared/AdminAbuse/CineDirector.lua`** (64,698 bytes)
- 33: require BodyKits
- 464, 477: the driver and friend get the film car's seat. The films' arms stay in the fixed pose.

**Which cars2 copies differed from src.** Only the two server scripts. The hunks above land on identical lines in both variants, and a script checked that cars2's own differences are kept exactly.
- **VehicleService**: cars2 lacks src's SKYDIVE 2 meter mirror (src 1020–1026) and the sanity loop's skydive allowance (src 1123–1134).
- **CharacterService**: cars2 lacks src's EXIT IN THE AIR hunk (src 425–435), the SkyRide line in `diving()` (src 521–522) and the SkyRide no-exit block (src 587–591).
- Equal to src: DriverPose, Cinematic, CineCast, CineDirector, DriverPoseController, KitCar, Visuals, VisualsV2, Config, CameraController.
- cars2's BodyKits = cyclone1's staged file.

## 3. Every reader I looked at

| Reader | Decision |
|---|---|
| VehicleService SEATS / addSeats | Changed (placeSeats, follows the body). |
| CharacterService scaling | Changed: exact fit for custom seats; refit on a body change for the driver and a passenger already seated. |
| DriverPose HIP / CUSHION / ROOF / RECLINE | Now read from BodyKits.Seat (same values). |
| DriverPose rootIn, fitScale, accessoriesOutside | Changed: optional seat argument. |
| DriverPose roofAt / CABIN | Unchanged: the custom cap is applied as an extra limit. |
| DriverPose armRig | Optional elbow argument. |
| DriverPose pose / armPose | Unchanged (proved equal). |
| First-person arms (`DriverPose.Arms.Show`) | Not affected: they are off, and the eye is the row's. |
| The passenger's pose | Unchanged (lap). |
| DriverPoseController | Accessories and the held yoke changed. The seat's Recline was already read from the seat attribute. CABIN_VIEW not affected: every seat is inside it. |
| Visuals / VisualsV2 CABIN_BOX (cameraInside) and KitCar.cameraInside | Not affected: every row's hips and cap are inside the box (check 10.3). The proposed Devlo and Solo eyes are inside it too. |
| Visuals / VisualsV2 SEAT | The Roadster's drawn seats: not affected. |
| Menu chase (Cinematic) | Changed. |
| Admin Abuse films (CineCast / CineDirector) | Changed: seat and cap only. DropFilm's friend sits in their own Roadster: unchanged. |
| CameraController eye | The row's `eye`: not affected. |
| Enter / exit spots (CharacterService doorPoint, PassengerController) | Fixed offsets of ±6, not derived from the seat: not affected. |
| ArrestService, RaceRig, RaceFlow, SkydiveService, AdminFreeze, MissionController, RingSoundController, MenuController, OnFootController, Hud, CarVisualController | Use seat names only: not affected. |
| TalkController | Reads the real head: follows by itself. |
| LocalHide, CrewNametagController | Not position-based: not affected. |
| KitCar | Not affected. |
| Neon Rider (`rider`) | Untouched: no `seat`, checked. |

**`passenger = false`:** not built. It would take:
- BodyKits returning false
- placeSeats removing and re-adding the PassengerSeat on a body change, after putting a seated passenger out by their door
- RideCar refusing
- checking SkydiveService:305 and PassengerController for a missing seat
- DriverPoseController's missing-seat re-look running every 1 s for that car

That is about 40 lines across 4–5 files in the live ride-along flow.

## 4. Proofs

**`seats1\tools\seats_check.lua`: 194 passed, 0 failed.** It runs the real code texts of the staged files and of src, in a sandbox, on fake cars with real R15 and R6 rigs.
- **A:** the 8 cars have no `seat`. Every row without one gets the default tables, and those equal VehicleService's old SEATS and DriverPose's old constants. Every row is unchanged except the Cyclone's new entry.
- **B:** old against new DriverPose for an R15, a tall R15 and an R6, driver and passenger: measure, pose (R = 0, 18, 32), fitScale, rootIn and accessoriesOutside are equal bit for bit, with no seat and with the Roadster seat. **B2:** a custom seat puts the drawn head on `headTop` to within 0.003.
- **C:** old addSeats against new addSeats + placeSeats for the 8 bodies plus an unknown one: seats, welds and attributes equal. Roadster → Cyclone moves both seats and sets HeadTop; Cyclone → Roadster is equal to the old again; a second call writes nothing.
- **D:** the old seat-fit closures against the new `fitSeat` on Roadster seats, for four bodies and both seats: SeatWeld C0 / C1, scale and RE_SeatScale are equal. Today's numbers, for the record:

  | Avatar | Scale today | Drawn head top today (MaxHead = 3.83) |
  |---|---|---|
  | Default R15 | x0.807 | 3.774 |
  | R6 | x0.874 | 3.895 |
  | Tall (x1.15) | x0.897 | 4.334 |
  | Very tall (x1.35) | x1.053 | 4.944 |

- **E:** a driver (default) and a passenger (tall) seated in a Roadster, then the body is changed to the Cyclone. Both seats move and both bodies are refitted under the cap (driver x0.7591, head 3.5999; passenger x0.7090 of 1.15, head 3.6000). Back to the Roadster gives the same result as the first sit (C0 / C1 within 1e-4, scale exact), and a second refit changes nothing. A fresh sit in the Cyclone: R6 x0.7897; very tall x0.81 of 1.35 sits at the x0.6 floor with its head at 3.995.
- **F:** armRig / armPose without `elbow` equal the old ones. partAt and headTopAt equal the rig drawn by its joints. Only the Cyclone's driver holds the yoke.

**Dummy measurements (Cyclone).** The dummies were re-seated by `seats1\tools\restand_dummies.lua`, using this round's server code. The numbers in the table at the top come from `cyclone1\tools\measure_heads.lua`. Extra detail:
- The head box's rear-top corner (an upper bound) reaches 0.164 / 0.148 into the rear strip's underside (CabinTrim). The round head clears the rails by 0.19.
- The seat of the pants is 0.116 above the cushion; the feet are 0.011 above the floor.

**Options for the arms, and what each costs:**
- **A smaller cap:** the cap itself already took the arm from 0.47 to 0.13 out. Going further shrinks the avatar.
- **A seat moved inboard by about 0.2:** the yoke would sit beside its column stub at x -1.30, the screen and first-person framing would need re-proving, and the two occupants' inner arms would meet.
- **Tucking the fixed arm angles:** the hands come 0.85–1.1 off the grips and the arms cross. Rejected.
- **Chosen: the held yoke with elbows down.** The cost is the first-person arm solver's work on other clients, for Cyclone drivers only.
- **Passenger lap tuck (not built):** an inward swing of 32 / 40 degrees, measured, would put the arm 0.118 / 0.210 inside the skin. It needs a per-seat pose parameter.

**First person:** the eye is unchanged. `seats1\stills\Cyclone_fp.jpg` frames the same as cyclone1's still.

## 5. Devlo X and Lambro Solo: proposals only, rows not changed

Measured with `seats1\tools\measure_cabin.lua`: the real meshes, the default R15 seated by the game's code, and the "eye" placed at the face.

**Devlo X**

A. With a Trim upload that lowers the seat shells about 0.5:
- Seat: `seat = { hip = (-1.0, 1.35, -1.6), headTop = 3.55, elbow = (0, -1, 0) }`
- Yoke: (-1.0, 2.6, -2.7), tilt 20. The hands land 0.07 from the grips.
- Eye: (-1.0, 3.26, -1.5), 0.59 under the glass.
- Default avatar: x0.745.
- Head: clear. Box 0.12 under the outside; the round head 0.26–0.32 under.
- Driver's arms: 0.33 inside the skin, but 0.03 into the inner trim.
- Passenger's upper arm (lap pose): 0.067 out.
- Today's shells: the seat of the pants sits 0.51–0.55 into them, which is what the upload is for.

B. Code only, sitting on the present shells:
- hip (-1.0, 1.75, -1.6), headTop 3.55, yoke (-1.0, 2.8, -2.7), eye (-1.0, 3.32, -1.59)
- Default avatar: x0.636.
- The seat of the pants is 0.145 into the cushion's front edge, and the feet hang 0.51 above the floor. Everything else is inside.

Either way the yoke column (the modeller's Interior puts it at x -1.10) must move to x -1.0, and the screen at (0.4, 2.465, -3.553) must be proved again from the new eye.

For reference, today the Devlo's head stands 0.77 through the engine cover, its shoulders are 1.08 out and its feet 0.59 into the floor.

**Lambro Solo** (a one-seat cockpit)
- Seat: driver centred at hip (0, 1.85, -1.0), headTop 4.05, no `elbow`. The model's own wheel is about 2 studs ahead and out of reach.
- Eye: (0, 3.76, -0.9), 0.44 under the canopy.
- Default avatar: x0.745.
- Head: clear by 0.12–0.17.
- Shoulders: 0.02 inside the skin, 0.10 into the tub's inner wall.
- Thighs: 0.72 into the tub's side walls (the tub is ±0.7 wide).
- Feet: 0.57 through the footwell floor (at 1.18).
- With hip y 2.1 and headTop 4.08: x0.685, thighs 0.41 in, feet 0.51 in.

Beyond code, the Solo needs two things:
1. An Interior re-model and upload: a wider tub at the hips and a lower footwell.
2. Either `passenger = false` (not built; costed in section 3) or the modeller's lobed two-seat body, which is 4 meshes. Today's passenger sits behind the canopy with the head 0.52 through the deck.

## 6. Push

`seats1\tools\push_seats1.lua` uses `build\tools\push_files.lua`. Dry run first; `pre` = `seats1\pre_cars2\`. Result: **PUSHED 8 scripts, every one read back equal.**

| Script | Bytes | Sum |
|---|---|---|
| BodyKits | 40,098 | 26347 |
| DriverPose | 35,828 | 53529 |
| Cinematic | 152,000 | 12471 |
| CineCast | 11,200 | 54685 |
| CineDirector | 64,698 | 373 |
| VehicleService | 53,420 | 7947 |
| CharacterService | 37,722 | 14378 |
| DriverPoseController | 25,346 | 176 |

The undo has been dry-run and would restore all 8.

## 7. Checks

| Check | Result |
|---|---|
| `seats1\tools\seats_check.lua` | 194 / 0 |
| `seats1\tools\kit_systems_check.lua` (cyclone1's plus DriverPose on both sides, section 9 allowing `seat`, new section 10) | 253 / 0 |
| `cyclone1\tools\preview_check.lua` | 12 / 2 (was 11 / 3) |
| `round6\tools\shop_path_check.lua` (Cyclone, Orbit, Nightfall, Solara) | 33 / 0 |

- preview_check's two failures are the FL and FR full-lock tyre points: the old body's own, as expected.
- Its seated-dummy test now **passes**: glass is over every point of the head top, at least 0.039 above it.

cars2 is save-safe:
- MeshParts without an asset id: 0 (CarPreview 982, RoadsterAssets 332, CarTemplateBackups 68).
- Scripts under CarPreview: 0.
- No sandbox folders; only the old `_OldGame` remains.
- The user's camera is restored.

## 8. Stills

All in `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\seats1\stills\`:
- `Cyclone_dummy_above_glass.jpg`: from above and behind; no crown shows through the glass.
- `Cyclone_dummy_above_noglass.jpg`: the same view with the glass hidden; both heads, and the driver's hands on the yoke.
- `Cyclone_dummy_side_right.jpg`: from the right side.
- `Cyclone_dummy_side_left_noglass.jpg`: the driver's side, from the gap to the Solo.
- `Cyclone_fp.jpg`: first person from the row's eye.

## 9. What only a play test can tell

- Live seating on the server with real avatars (Rthro, layered clothing, accessories hidden over the cap)
- ScaleTo and SeatWeld changes replicating while the car's owner simulates it
- Whether the game lets a body change while someone is seated (the shop parks the car); the refit path is proved only on fake inputs
- The held-yoke arms on other clients and in the menu chase
- Films with a Cyclone, which keep the fixed arms
- How a x0.76 avatar reads in the passenger seat's view

## 10. Undo in cars2

1. Run the push tool with `_G.SEATS1_PUSH_DRY = true; _G.SEATS1_PUSH_UNDO = true` (dry run), then again with only `_G.SEATS1_PUSH_UNDO = true`.
2. Put the old dummies back with Studio undo to the waypoint "Before seats1 restand dummies", or re-run `cyclone1\tools\stand_cyclone.lua`.

## 11. Port note for the main place

1. **BodyKits and DriverPose together, in one push_files call.** DriverPose reads `BodyKits.Seat` when it is required, so an old BodyKits breaks every DriverPose user.
   - The staged BodyKits includes cyclone1's Cyclone cabin row, which needs the Cyclone2 template in the main place. If that template is not ported, port the mechanism with the Cyclone's `seat` line left out.
2. **VehicleService and CharacterService** as hunks on the main place's own copies. Compare them with src first; `seats1\tools\make_stage_cars2.py` shows how to apply the hunks.
3. DriverPoseController, Cinematic, CineCast, CineDirector.
4. Run `pack.py` and `verify_all`.
5. In the main place, re-run seats_check (it reads the staged files) and the kit check. Then a play test:
   - a Roadster seat behaves as today
   - a Cyclone driver and passenger fit
   - equipping a body while seated, if the game allows it

## 12. Tools

All in `seats1\tools\`:
- `seats_check.lua`, `kit_systems_check.lua` (made by `make_check.py` from `section10_seats.lua`)
- `restand_dummies.lua`, `measure_cabin.lua`, `survey_cabin.lua`, `stills.lua`
- `push_seats1.lua`
- `make_pre_cars2.py` (with `pre_cars2_hunks.json`), `make_stage_cars2.py`
