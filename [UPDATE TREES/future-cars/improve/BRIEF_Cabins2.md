# Contract: build the Devlo X and Lambro Solo cabins in the local copy cars2 (templates + rows + checks + stills)

You build and check. You work alone (no subagents). The coordinator reviews your diff and your stills; anything for the main game is
done later by the coordinator. You touch ONLY the local copy `cars2.rbxl`.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. This folder: `[UPDATE TREES\future-cars\improve\`.
Read first, in this order: this file; `Devlo\REPORT_SEATS.md` (the modeller's report for BOTH cars: what changed, the rows, the offline
proofs, what is not solved); `Devlo\export_seat\row.json` and `Solo\export_solo\row.json` (the rows with their notes); `cyclone1\REPORT.md`
(how the Lambro Cyclone's cabin was built in cars2 the same way: follow its method and reuse its tools as copies); `seats2\REPORT.md`
(the seat code now in cars2, with `passenger = false`); the top comment of `seats2\stage\src\Shared\BodyKits.lua` (the row entries).

## The user's words
- "1st person for some cars -> not the ones you made but other cars need work", "lambo especially"; "Yes, per-car seats"; "go" (build
  these two cabins); shown the modeller's pictures and asked about the uploads: "Yes, upload both".
- "make sure it uses the same things like can have a wing, be first person , and has the proper wheels etc.";
  "remember each car even floating ones need to have the same tieres".
- Their set-up: Opus agents build, the coordinator oversees. The user does the play testing: NO play test by you.

## What exists
- **Uploaded by the coordinator on 2026-11-24 (group North & Co. Games, read back "ok"; records in `..\upload\records.json`):**
  - `Devlo2/Trim` = **115597431085711** (5,761 triangles, 4 colours; file `..\upload\Devlo2\Trim.obj`, header `# center -0.006150
    2.119820 -0.500890`, `# size 7.138340 3.639660 16.006700`). It replaces the Devlo's Trim mesh (113330259873301).
  - `Solo2/Interior` = **130738486882991** (789 triangles, 1 colour; file `..\upload\Solo2\Interior.obj`, header `# center -0.028920
    2.662667 -2.313110`, `# size 3.324620 3.146317 5.846600`). It replaces the Solo's Interior mesh (88900342411584).
  - Every other mesh of both cars is byte for byte the file already uploaded (the coordinator compared the folders).
- **cars2 now (read by the coordinator a moment ago, edit mode, no test running):** `Shared.BodyKits` 41,182 bytes =
  `seats2\stage\src\Shared\BodyKits.lua`; `Shared.KitCar` 18,205 / `Visuals` 175,407 = `systems3\stage\src\Shared\`; `Shared.Config`
  52,351 = `round18\stage\src\Shared\Config.lua`; `DriverPose` 35,828; the server / client seat scripts = `seats2\stage_cars2\` and
  seats2's. Templates `ReplicatedStorage.RoadsterAssets.Bodies.Devlo` and `.Solo`: ChassisRoot + MeshParts Paint (KitRole Paint), Trim
  (SmoothPlastic, white, no role), Accent, Interior (SmoothPlastic, white, no role), HeadLamp, TailLamp, Glass (Material Glass, 0.5).
  `ServerStorage.CarTemplateBackups` holds earlier templates. `Workspace.CarPreview` holds Nightfall, Solara, Orbit, Screens.

## What to build
1. **Templates (cars2 only).** First a clone of each into `ServerStorage.CarTemplateBackups` as `Devlo_before_seat_2026_11_24` /
   `Solo_before_seat_2026_11_24`.
   - Devlo: the Trim part's mesh becomes 115597431085711, placed by the OBJ header's centre in the car frame exactly as
     `cyclone1\tools\cyclone_template.lua` places a swapped part (a MeshPart's MeshId cannot be set by script: a new MeshPart, every
     look property, attribute, tag and name copied from the old one); the template's `Interior` part is DELETED (the modeller: it is the
     Toolbox model's own lumpy wheel; check first that nothing in KitCar / Visuals / BodyKits needs a part of that name on this car).
   - Solo: the Interior part's mesh becomes 130738486882991, same way; nothing else changes.
   - A swapped part's size must equal the header's `# size` within 0.02; say what you measured.
2. **Rows.** Stage `cabins2\stage\src\Shared\BodyKits.lua` on `seats2\stage\src\Shared\BodyKits.lua` (= what cars2 holds; prove the
   bytes equal before you start). Only the Devlo's and the Solo's rows change; mark each changed line `CABIN2 2026-11-24`:
   - Devlo: `eye = (-1, 3.35, -1.4)`, `eyePassenger = (1, 3.35, -1.4)`, `yoke = { at = (-1, 2.5, -2.5), tilt = 20 }`,
     `screen = { at = (0.45, 2.34, -3.3), yaw = 20, tilt = 18, width = 1.1, stalk = (0.45, 2.72, -3.98) }`,
     `seat = { hip = (-1, 1.35, -1.5), headTop = 3.55, elbow = (-0.4, -1, 0) }`.
   - Solo: `eye = (0, 3.759, -0.9)`, `yoke = { at = (0, 3, -1.95), tilt = 20 }`,
     `screen = { at = (0, 3.02, -2.78), yaw = 0, tilt = 36, width = 0.8, stalk = (0, 2.68, -2.88) }`,
     `seat = { hip = (0, 1.85, -1), passenger = false, headTop = 4.05, elbow = (-1, -1, 0) }`.
   - Take the exact field shapes from `row.json` and from the Cyclone's row; keep every other entry of both rows (wheels, wing, plate,
     hit box, glow ...) as it is. If a row needs a passenger eye on a one-seat car, find what the code does when it is absent and say so.
   - If any OTHER script would have to change, STOP and report why: do not change it.
3. **Push** the one script to cars2 with `build\tools\push_files.lua` exactly as `cyclone1\tools\push_cyclone1.lua` does (dry run first;
   `pre` = what cars2 holds, read from the place and kept in `cabins2\pre_cars2\`).
4. **Measure on the real thing** (the way `cyclone1\tools\measure_heads.lua` did it: the game's own modules from a fresh clone, the real
   seated R15 dummy at the scale the seat code gives it, the real meshes): for each car the driver's (and the Devlo's passenger's) head
   clearance under the glass / canopy, the seat of the pants against the seat, the outer upper arms against the body's sides, the hands
   on the yoke, the eye's distance to the nearest surface, whether the centre screen is in view and clear of the yoke. Put your numbers
   beside the modeller's (its numbers are box estimates from Blender).
   - If a head stands through the glass, the eye sits inside a surface, or the hands miss the yoke by more than 0.1: you may correct ROW
     NUMBERS only (headTop, eye, yoke, screen, elbow), in small steps, each one reported with before / after. No new mesh, no code.
   - Known and NOT yours to fix: the Devlo passenger's outer arm in the door trim / out of the side and the two inner arms overlapping
     (report the real numbers); the Solo's canopy frame bars across the view.
5. **Checks (each must end 0 failed, or you say exactly what fails and why):** `seats2\tools\seats_check.lua` (as a copy in
   `cabins2\tools\`, extended: the Solo is now a REAL one-seat row: no PassengerSeat on it, a ride request refused, a body change to and
   from it with a passenger seated; the Devlo's seat parts at its own hips; every other car still bit for bit as before);
   `cyclone1\tools\kit_systems_check.lua` (a copy extended with both cars' yoke / screen / seat cases: `CenterScreen` is built on both
   and the wing, plate and wheels still work); `cyclone1\tools\preview_check.lua` on the stood Devlo and Solo; `round6\tools\shop_path_check.lua`.
6. **Stand both** in `Workspace.CarPreview` the way the earlier rounds' `stand_*.lua` tools do (in the default paint "Liquid Silver"
   (185, 191, 202)), beside what is there, without moving the others.
7. **Stills** (JPEG, into `cabins2\stills\`; the user sees them next, so they must be honest pictures of the Roblox build, not
   Blender): for each car (a) first person from the row's `eye`, drawn as the game draws it (Glass parts hidden as
   `KitCar.setInteriorView` does, the yoke and the centre screen in place), at the game's first-person field of view, 16:9; (b) the same
   looking 20 degrees right; (c) outside, front three-quarter, with the seated dummy / dummies inside; (d) the Solo from above through
   the canopy, the Devlo from the side through the glass. Name them `<Car>_fp.jpg`, `<Car>_fp_right.jpg`, `<Car>_out.jpg`,
   `<Car>_cabin.jpg`. Look at each one yourself and say plainly what looks wrong.

## The place: Studio MCP `robloxstudio`, instance id `instance:val-qt4` ("cars2.rbxl", PlaceId 0)
- Load the tools with ONE ToolSearch call (`select:mcp__robloxstudio__execute_luau,mcp__robloxstudio__capture_screenshot,mcp__robloxstudio__get_connected_instances,mcp__robloxstudio__get_request_status`).
- EVERY `execute_luau` starts with `assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")` and passes
  `instance_id = "instance:val-qt4"`. NEVER touch another instance (the main game "Tesla Roadster Chase" and another game are open in
  other windows: off limits). No play test, no save, no publish, NO UPLOAD of anything, no Toolbox. If a play test is running in cars2
  (`get_connected_instances` shows more than the edit peer: the user's), make no writes until it ends. No emoji literals in Luau.
  `ChangeHistoryService:SetWaypoint` before and after every edit.
- Files reach Studio by `HttpService:GetAsync("http://127.0.0.1:58761/<path under the game folder, URL-encoded>?x=" .. os.clock(), true)`.
- `require` in this Studio session may return a stale cached table: use fresh clones of the modules in a sandbox folder and delete it
  (destroying a clone of `ReplicatedStorage.Shared` prints a long "[review gate]" list: harmless, never paste it back).
- A screenshot needs the Studio window not minimized and the display awake; if a capture comes back as UI only or frozen, say so and
  stop trying after two attempts (the coordinator takes the stills then). Put the user's camera back where it was.
- Leave cars2 SAVE-SAFE: 0 MeshParts without an asset id under CarPreview / RoadsterAssets / CarTemplateBackups, 0 scripts under
  CarPreview, no sandbox folder left in ServerStorage / ReplicatedStorage / Workspace.

## Files
Write only under `improve\cabins2\` (new): `stage\src\Shared\BodyKits.lua`, `pre_cars2\`, `tools\`, `stills\`. Do not edit `src\`,
`PLAN.md`, the game's `CLAUDE.md`, `..\upload\`, or other rounds' files (copy a tool before changing it). Write scripts to files and run
them from files (Bash double quotes mangle backslashes; a quoted heredoc with an apostrophe fails). A file named REPORT.md may be refused
by the Write tool: do not fight it.

## Final message
A short summary first (what stands in cars2, the measured numbers that matter, every row number you changed and why, anything that
failed or that you are unsure of), then the full report under a line `===== REPORT.md =====`: the template changes (ids, sizes
measured), the row diff, the push result, the real measurements beside the modeller's, each check's totals, the stills' full paths with
one honest line each, what only a play test can tell, how to undo in cars2 (the two backups + `pre_cars2`), and a port note for the main
place (which template parts and which file; the coordinator does that only on the user's word). State plainly anything not verified.
