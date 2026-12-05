# seats2 (SEATS2 2026-11-24): one-seat cars (`seat.passenger = false`) and the centred driver

(Written by the Opus subagent; saved by the coordinator from its final message.)

## 1. The entry
In `seat = { hip, passenger, headTop, recline, elbow }`, `passenger` can now be:
- **a Vector3:** the passenger's hips;
- **nil:** the driver's hips mirrored;
- **false:** the body has no passenger seat.

With `false`:
- `BodyKits.hasPassenger(id)` returns false.
- `BodyKits.seat(id, true)` still returns a table, so nothing that asks indexes nil. It holds the driver's numbers mirrored and `none = true`.
- Any other passenger value that is not a Vector3 counts as malformed: the body gets the Roadster's seat, with a warning.

Every row without `seat`, and every row whose `seat` has no `passenger = false`, gives the same tables and numbers as seats1.

## 2. Changed files
Lines are marked `SEATS2 2026-11-24`. The src variants are in `seats2\stage\src\` (on src, which equals seats1 since the port). The cars2 variants of the two server scripts are in `seats2\stage_cars2\`; their hunks land on the same lines as src except where noted.

- **`Shared/BodyKits.lua`** (41,182 bytes)
  - 64–67: what `passenger = false` means
  - 480–484: detects a one-seat row
  - 490–491: checks the type of `passenger`
  - 510: the `none` field
  - 514–519: new `BodyKits.hasPassenger(id)`
- **`Server/Services/VehicleService.lua`** (src 56,182 bytes; cars2 54,964; same lines)
  - 564–566: the old seat-making loop body becomes `makeSeat`, unchanged
  - 594–598: `addSeats` calls it
  - 603–628: `placeSeats(model, evict?)`. On a one-seat body it first calls `evict("PassengerSeat")`, then destroys the seat. On any other body it re-makes a missing seat with `makeSeat`. Both count as a change.
  - 645–647: a seat that was just made is counted once
  - 742–748: `applyLook` passes an evict callback that calls `CharacterService:vacateSeat`
- **`Server/Services/CharacterService.lua`** (src 39,622 bytes; cars2 38,662)
  - 34: API documentation
  - 60–61: BodyKits is required once; the x0.6 scaling floor is read from it
  - 545–555 (cars2 537–547): new `vacateSeat(car, seatName)`, which calls the existing `unseat` for whoever sits in that seat
  - 745–749 (cars2 731–735): RideCar on a one-seat car sends `tell(player, "busy")` and returns. Every other refusal stays silent, as before.
- **`Client/Controllers/DriverPoseController.lua`** (25,979 bytes)
  - 360–379: the seat look-up (`infoOf`). A one-seat car with its one seat is looked at again every 5 s instead of every 1 s. While a car is one-seat, its Body attribute is read each frame, so a change back to two seats is seen at once. Other cars are unchanged.
- **`Shared/AdminAbuse/CineDirector.lua`** (64,919 bytes)
  - 469–471: the friend is cast only when the film car's body has a passenger seat.

## 3. Every reader of the passenger seat, and the decision

| Reader | Decision |
|---|---|
| VehicleService (SEATS, addSeats, placeSeats, applyLook) | Changed |
| CharacterService RideCar | Changed: "busy" notice. Its delayed sit already looks the seat up again and skips it if missing; `seat()` returns false without the seat. |
| CharacterService `unseat` | Reused as the way out (door by seat name, `doorPoint` passenger side). Not changed. |
| CharacterService chase-or-cuffed loop that puts a passenger out | Not affected. |
| PassengerController `seatFree` / `target` | No seat means no target, so the HUD offers no RIDE. Not changed. |
| OnFootController | Its ride option comes from PassengerController; its passenger test goes by the seat's name. Not changed. |
| CameraController `rideCar`, Hud camera button, DriveController camera key, CarVisualController `rideOwner` | Go by the seat's name or the player's Seat attribute. Not changed. |
| DriverPoseController SEAT_NAMES / `infoOf` | Changed (see section 2). |
| SkydiveService:305 (src and cars2's own copy, both read) | `if seat and ...`: nil-safe. Not changed. |
| NetDefs RideCar | Not changed. |
| CineCast / CineDirector friend | Changed: no friend on a one-seat car. |
| Menu chase | Shows the driver only. Not changed. |
| ArrestService, RaceRig, RaceFlow, AdminFreeze | Driver seat only. Not affected. |

**The centred driver:**
- **Exit door point:** left first, ±6 studs. Fine for a centred seat; not changed.
- **Getting in your own car:** measured by distance to the car's centre. Not changed.
- **Held yoke and first-person arms:** each side is mirrored around the yoke. Proved: hands at x ±0.448 / ±0.443 / ±0.430 (R15 / tall / R6), within 0.10 of the grips.
- **Camera cabin box:** `cameraInside` (Visuals, VisualsV2) and DriverPoseController's CABIN_VIEW are symmetric. Not changed.
- **Menu chase:** seats the driver from `seat.hip`, which is centred. The old fixed seat at x -1.3 is only a fallback. Not changed.
- **LocalHide:** does not use positions. Not changed.
- **Accessory box:** DriverPose's CABIN is symmetric. Not changed.
- **First-person eye:** the row's own `eye`. Not changed.
- **Film interior shots:** CineShots' fixed interior camera (`ACROSS_FROM_DRIVER`) and DropFilm's `SEAT_HEAD` assume x -1.3. **Not changed:** the films are framed for the Roadster cabin; some shots follow the measured head.

## 4. Proofs
`seats2\tools\seats_check.lua`: **303 passed, 0 failed**.

- **Sections A–F:** seats1's whole check again, with OLD = before seats1 (cyclone1's BodyKits; DriverPose, VehicleService and CharacterService from `backups\2026-11-24-cyclone-seats-port\pre\src\`) and NEW = this round's files.
- **Section G, seats1 against seats2:**
  - src equals seats1's stage for all 4 files used.
  - `BodyKits.seat` gives the same tables for every body, driver and passenger.
  - addSeats + placeSeats give the same seats, welds, attributes and change lists, and no one is evicted; the same holds across Roadster ↔ Cyclone changes.
  - The fit, `seat`, refit and unseat code texts are unchanged.
  - The RideCar text is seats1's plus the one block, and on stubs it makes the same calls: free seat (open → seat → close), seat taken (nothing), no seat part (nothing).
  - `infoOf` gives the same result for every body, with and without a passenger seat.
- **Section H, on the test row `__OneSeat`** (hips (0, 1.85, -1.0), headTop 4.05, `passenger = false`, elbow (0, -1, 0), centred eye and yoke):
  - **Spawn:** no PassengerSeat; the driver's seat part sits at (0, -0.75, -1.15); a second `placeSeats` changes nothing.
  - **Ride request:** `[tell busy]`, no door, no seat. seats1's code would have stayed silent.
  - **Body change to it with both seats taken:** the passenger is put out once through vacateSeat → unseat, and the seat is gone. The driver is refitted centred at x0.7454, head drawn at 4.0500, hips at x 0.000.
  - **Back to the Roadster:** both seats are exactly as a fresh spawn's, no one is evicted, and the driver is exactly as at the first sit.

**The centred driver, fitted the server's way (CharacterService):**

| Avatar | Scale (of its own size) | Head as drawn |
|---|---|---|
| Default R15 | x0.7454 | 4.0500 |
| Tall (x1.15) | x0.6962 | 4.0500 |
| R6 | x0.7754 | 4.0500 |
| Very tall (x1.35) | at the x0.6 floor | 4.49 |

DriverPose's own fit (menu chase, films) puts the head at 4.0500 for all three avatars.

**Seat look-up (`infoOf`)** on the one-seat car: looked at again after 5 s; a change back to two seats is seen at once.

## 5. Push
`seats2\tools\push_seats2.lua`, dry run first, `pre` = `seats2\pre_cars2\` (seats1's pushed files). **PUSHED 5 scripts, every one read back equal:**

| Script | Bytes | Sum |
|---|---|---|
| BodyKits | 41,182 | 51157 |
| CineDirector | 64,919 | 19380 |
| VehicleService | 54,964 | 5271 |
| CharacterService | 38,662 | 28219 |
| DriverPoseController | 25,979 | 54437 |

The undo has been dry-run and would restore all 5.

## 6. Checks
| Check | Result |
|---|---|
| `seats2\tools\seats_check.lua` | 303 / 0 |
| `seats1\tools\kit_systems_check.lua` (with `_G.KIT_SYS3_NEW_BODYKITS` = seats2's stage) | 253 / 0 |
| `round6\tools\shop_path_check.lua` (Cyclone, Orbit, Nightfall, Solara, Solo, Devlo) | 49 / 0 |

cars2 is save-safe: 0 MeshParts without an asset id (982 / 332 / 68), 0 scripts under CarPreview, no sandbox folders, camera untouched.

## 7. What only a play test can tell
- Whether an equip can happen while a passenger rides (the shop parks the car), and if it can, the passenger stepping out by the door.
- The seat part being removed and re-made over the network, and the pose of a passenger in a re-made seat.
- The HUD with no RIDE button near a one-seat car.
- The centred driver's look, the held yoke on a real centred yoke, and the menu chase.
- A film on a one-seat car without the friend.

## 8. Undo (cars2)
Run `_G.SEATS2_PUSH_DRY = true; _G.SEATS2_PUSH_UNDO = true` (dry run), then `_G.SEATS2_PUSH_UNDO = true` alone, with `push_seats2.lua`.

## 9. Port note for the main place
- **Files:** the 5 files of `seats2\stage\src\`, pushed **in one push_files call** with `pre` = src (main = src = seats1 for these files; compare-and-swap will refuse otherwise).
- **Push them together:** CharacterService, DriverPoseController and CineDirector call `BodyKits.hasPassenger`. An old BodyKits would make RideCar, the seat look-up and the films' setup error.
- **No template change. Nothing changes in play until a row says `passenger = false`:** that is the Solo row's entry, coming from the modeller job.
- **Afterwards:** run `pack.py` and `verify_all`. Run `seats2\tools\seats_check.lua` and the kit check against main's files before the Solo row goes in.

## 10. Files
All under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\seats2\`:
- `stage\src\`, `stage_cars2\`, `pre_cars2\`
- `tools\seats_check.lua`, `tools\section_gh.lua`, `tools\push_seats2.lua`, `tools\make_stage_cars2.py`
