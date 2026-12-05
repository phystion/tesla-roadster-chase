# Contract: wing and licence-plate mounts for the Devlo X, the Lambro Solo and the Lambro Cyclone (rows only, cars2 only)

Same builder, same place, same rules as `BRIEF_Cabins2.md` (read its "The place" and "Files" sections again: cars2 only, the assert in
every run, no play test / save / publish / upload / Toolbox, no writes while a test runs, waypoints, fresh module clones, save-safe).
New folder for this round: `improve\mounts1\` (`stage\src\Shared\BodyKits.lua`, `pre_cars2\`, `tools\`, `stills\`). Mark every changed
line `MOUNTS 2026-11-24`.

## The user's words
- "make sure it uses the same things like can have a wing, be first person , and has the proper wheels etc." (2026-11-22)
- Told on 11-24 that neither the Devlo X nor the Lambro Solo can show a shop wing or a licence plate, and asked "Add wing and
  licence-plate mounts to the Devlo X and Lambro Solo next?": **"Yes, add mounts"**.
- The Lambro Cyclone has the same gap (no `wing`, no `plate` in its row). Including it is the COORDINATOR's addition under the first
  quote, not the user's word: keep its result separable (its own lines, its own stills), so it can be dropped.

## What changed since your report (the coordinator, after reading it)
- `Shared.BodyKits` in cars2 is now 43,854 bytes = `cabins2\stage\src\Shared\BodyKits.lua` = `cabins2\pushed2\`: your rows with two
  elbows changed from your own tries (Devlo `elbow = (-1, -1, 0)`, Solo `elbow = (-1.5, -1, 0)`); `cabins2\tools\section_i.lua` and the
  regenerated `seats_check.lua` expect them (370 / 0 after it; kit_systems_check 282 / 3, the same three).
- The four stood cars were removed and stood again with your tool (then "clean"); the dummies' parts are tinted yellow / blue / green
  (so they show in the dark cabins): keep that tint if you re-stand them (48 parts: Torso blue (40, 120, 220), Leg / Foot green
  (60, 170, 90), the rest yellow (245, 205, 48)).
- Your captures were blank because the cars2 window was minimized. The coordinator has restored it (behind the user's other windows):
  `capture_screenshot` works now. If a capture is blank again, stop after two tries and say so.

## What to build
The row entries exist already (`wing = { at, normal?, width? }`, `plate = { at, normal? }`: the top comment of BodyKits; helpers
`BodyKits.wingMount`, `plateFrame`; `KitCar` + `Visuals.Kit` build the Roadster's own deck wing and plate from them; Orbit, Nightfall
and Solara have them: follow how THEIR numbers were found, `improve\systems\` / `systems2\` reports and tools). Stage on
`cabins2\stage\src\Shared\BodyKits.lua`. No other script changes: if one would be needed, STOP and report why.

For each of the three cars, measured on the template's REAL meshes in cars2 (rays, as your measure tool does):
1. **`plate`**: the plate's centre on the tail's rear surface, on the centre line where the body allows it, facing the surface's own
   normal, where the whole plate (1.5 wide, 0.44 tall) lies on body (not over a lamp, a vent, an exhaust or a gap), is not hidden from
   straight behind, and is not sunk into or floating off the surface by more than 0.03 anywhere on its face. If no honest spot exists on
   the centre line, the best spot off it, and say so.
2. **`wing`**: where the game's deck wing stands: the deck's surface at the middle of where the stowed blade lies, its normal, and a
   `width` that fits the body there (the endplates stand 0.2 further out each side). The stowed AND the raised wing must not cut into
   the body, its glass or its own aero.
   - **The Devlo X has its own fixed rear wing (in its Trim mesh).** Find out honestly what a shop wing can be on it: a spot where the
     game's wing reads as part of the car without cutting into or doubling the body's own wing (for example on the deck below / ahead of
     it, or a narrow blade between its struts), or none. If every spot clashes, give the Devlo NO `wing` entry, say why with numbers, and
     show the best rejected try in a still so the user can decide. Do not edit the mesh.
   - The Solo and the Cyclone have engine decks with vents / louvres: the wing's feet should stand on solid deck.
3. For every equipped look, the whole range: every shop WING item of `Config.Cosmetics` + the Admin / event wing if the code has one,
   stowed and raised; the plate with a short and a long owner name and the VIP gold plate (mind `kit_systems_check`'s note: the VIP
   plate's shine starts a Heartbeat loop: try it on a detached test build only, as that check does).

## Checks
- A copy of `cabins2\tools\kit_systems_check.lua` in `mounts1\tools\` extended with these mounts (wing and plate built on each of the
  three cars at the row's frames, nothing of the body inside the wing's or plate's parts beyond 0.03, the rest of each car equal to
  cabins2's row built the same way; every other car bit for bit as before). Expected: its 3 known screen failures stay, nothing new.
- `cabins2\tools\seats_check.lua` as a copy pointed at the new staged file (section I compares the place's BodyKits with the staged
  file and the other fields of the rows with seats2's: the Devlo's / Solo's / Cyclone's `wing` / `plate` must be let through there;
  everything else as before): 0 failed.
- `round6\tools\shop_path_check.lua`: 0 failed.

## Push, stand, stills
- Push the one script (dry run first; `pre` = `cabins2\pushed2\`, kept as `mounts1\pre_cars2\`).
- Stand three cars in a free part of `Workspace.CarPreview` (a new lane or free slots; move nothing that stands): each with the Sport
  wing (or the shop's most common wing item) RAISED and a plate with the name "PLAYER", default paint. Leave them stood.
- Stills (JPEG, `mounts1\stills\`): per car `<Car>_rear.jpg` (rear three-quarter, the wing raised and the plate readable),
  `<Car>_rear_stowed.jpg` (the wing stowed), `<Car>_side.jpg` (side on: the wing against the body's line). For the Devlo also the best
  rejected try if it gets no wing. Look at each and say plainly what looks wrong. Camera back as the user left it; the window stays
  as it is (do not minimize or restore windows).

## Final message
A short summary first (per car: the numbers chosen, what fits and what does not, anything you are unsure of), then the full report
under a line `===== REPORT.md =====`: how each spot was found (the measurements), the row diff, the push result, each check's totals,
the stills' full paths with one honest line each, how to undo in cars2 (`pre_cars2`), and what a play test must still show (the wing
rising with speed, the plate's name on other clients). State plainly anything not verified.
