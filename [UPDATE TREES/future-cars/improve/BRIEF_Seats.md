# Contract: per-car seat spot and head height (code), staged + proved in the local copy cars2

You write code and its code checks. You work alone (no subagents). The coordinator reviews your diffs line by line and does any push to
the main game later; you push ONLY to the local copy `cars2.rbxl`.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. This folder: `[UPDATE TREES\future-cars\improve\`.
Read first: this file; the last ~120 lines of `PLAN.md`; `cyclone1\REPORT.md` (the Cyclone as it stands in cars2, the heads and arms
measured on the real seated dummy); `Solo\REPORT.md` (= `Devlo\REPORT.md`: the finding that the fixed seat fits neither body, and the
modeller's proposed numbers); `Cyclone\REPORT_B.md` section 3 (the head cap idea).

## The user's words
- "1st person for some cars -> not the ones you made but other cars need work", "lambo especially".
- Asked "Let each car set its own seat spot in code, so avatars sit inside these cabins?": **"Yes, per-car seats"**.
- Their set-up: "opus agents to deploy, use fable to orchastrait and oversee work"; code conventions: config-driven, server authority,
  modular (one place holds a number, everything reads it); "make sure it uses the same things like can have a wing, be first person ,
  and has the proper wheels etc."

## What is fixed today (leads, verify each in the code)
- Server: `src\Server\Services\VehicleService.lua` about lines 545-590: `SEATS` = `DriverSeat` / `PassengerSeat` specs (hips at x -/+1.3,
  z 0.6 in chassis space, `MaxHead`, `Recline`, ...), made as invisible seat parts on every car with attributes `MaxHead` / `Recline`.
- Server: `src\Server\Services\CharacterService.lua` about lines 317-360: a seated character whose head would pass the seat's `MaxHead`
  is scaled down (`ScaleTo`).
- Shared: `src\Shared\DriverPose.lua`: `HIP = (-1.3, 1.35, 0.75)`, `CUSHION_Y = 0.85`, `ROOF_Y`, `RECLINE = 18`, `rootIn`, `roofAt`,
  `fitScale`, `armRig` (first-person arms on the yoke), `accessoriesOutside`; used by DriverPoseController, Visuals / VisualsV2, KitCar,
  Cinematic (the menu chase builds a seated driver), LocalHide, CrewNametagController, OnFootController, TalkController, the AdminAbuse
  films. `src\Shared\Visuals.lua` line 86: `CABIN_BOX` (cameraInside).
- A car's body can change while it stands spawned (the player equips another Body: the car's `Body` attribute changes; the visual is
  rebuilt on each client). Whatever you do on the server must follow that change, for the driver AND a passenger already seated.
- Kit cars: `Shared/BodyKits` rows (`eye`, `eyePassenger`, `yoke`, `screen`, ...) + `Shared/KitCar`.
- THE TRUTH FOR THE CODE IS `src\` (= the main place = the LIVE game; the improved cars were ported and published on 11-24).
  cars2's copies of scripts OUTSIDE Shared/BodyKits, KitCar, Visuals, Config are the main place's of about 11-22 and may differ from
  `src` (the main place has had other work since): for every script you change, compare cars2's own copy (read it from the place) with
  `src`; stage your change on `src` (`seats1\stage\src\...`, for the later port) and, where cars2's copy differs, ALSO as the same marked
  hunks on cars2's copy (`seats1\stage_cars2\...`), and push the cars2 variant there. Say which files differed and how.
- cars2 holds now: `Shared.BodyKits` = `cyclone1\stage\src\Shared\BodyKits.lua` (33,466 bytes: NEWER than `src\Shared\BodyKits.lua`,
  which lacks the Cyclone's cabin row), `Shared.KitCar` / `Visuals` = `systems3\stage\src\Shared\` (= src), `Shared.Config` =
  `round18\stage\src\Shared\Config.lua` (= src). Your BodyKits is staged on cyclone1's.

## What to build
1. **The mechanism.** A row may say where its occupants sit and how tall they may be, e.g. `seat = { hip = Vector3 (driver's hips, car
   frame: wheels on y 0, -Z nose), passenger = Vector3 | false, headTop = number, recline = number }` (design the entry yourself; document
   it at the top of BodyKits beside `yoke`). ONE helper (e.g. `BodyKits.seat(id)`) gives every reader the numbers; a row without the
   entry returns EXACTLY today's numbers, and every car without it must behave bit for bit as today (prove it: the old and new seat
   specs, poses and scales equal for Roadster, V2, Orbit, Nightfall, Solara, Solo, Devlo, NeonRider).
   - Server authority: the seat parts' place and `MaxHead` come from the car's body on the server (at spawn and when `Body` changes);
     clients only draw. No new remote unless truly needed. No per-frame work. Sanitize nothing from the client.
   - Every reader of the fixed seat follows: CharacterService's scaling, DriverPose (hip, cushion, roof, fitScale, rootIn, roofAt,
     armRig), the first-person arms, the passenger's pose, `cameraInside`'s cabin box if a seat leaves it, the menu chase's seated
     driver, enter / exit spots if they are derived from the seat, anything else your search finds. List every place you looked at and
     what you decided there (changed / not affected and why).
   - `passenger = false` (a one-seat car: no passenger seat offered) only if it is small and safe; otherwise leave it out and say what it
     would take. Do not build it half.
   - The Neon Rider (a bike, row `rider`) must be untouched.
2. **The Lambro Cyclone, applied in cars2 and PROVED on the real seated R15 dummy with the real meshes** (the way `cyclone1\tools\measure_heads.lua`
   measured: crowns 0.245 .. 0.300 through the glass roof, outer upper arms 0.47 / 0.38 out through the side skin):
   - heads: driver's and passenger's crowns under the glass roof's surface with a small margin (the roof surface over the heads is at
     about 3.705 / 3.710; note the real dummy's head top came out at 3.950 where the game's cap aims at 3.83: find out why and make the
     cap mean what it says, WITHOUT changing any other car's result);
   - arms: bring the outer upper arms inside the body's sides if a honest way exists that needs NO new mesh upload (a smaller cap, a
     seat a little inboard with the row's `eye` / `eyePassenger` / `yoke` following, a tucked-elbow pose parameter ...). The cabin's
     uploaded dash has its steering column stub at x -1.30: say what each option costs (the yoke off its column, the screen proof, the
     first-person framing against the Roadster's). If none is clean, keep the seat's x and report the numbers: heads are the must, arms
     are best effort (in play a seated body is hidden from outside cameras; it shows from the other seat and in the menu chase).
   - the Cyclone's first-person picture must stay as good as `cyclone1\stills\Cyclone_fp.jpg` (the eye is the row's `eye`, not the head).
3. **Devlo X and Lambro Solo: numbers only, NOT applied.** With your mechanism, measure in cars2 (read-only, real meshes) and propose for
   each: the seat (hips), headTop, eye, yoke, what scale a default avatar ends at, what still pokes through, and what it needs beyond
   code (the Devlo modeller says its own seat shells sit 0.5 .. 0.7 too high: a Trim upload; the Solo is a one-seat cockpit). These go to
   the modellers and the user; do not change those rows.
4. **Checks.** (a) A code check on fake inputs for the server logic (real modules on a fake world: seat specs per body, a body change
   with driver and passenger seated, MaxHead scaling numbers, defaults unchanged) in `seats1\tools\`; (b) a copy of
   `cyclone1\tools\kit_systems_check.lua` extended with the seat cases (must end 0 failed; 199 pass today); (c) `cyclone1\tools\preview_check.lua`
   on the stood Cyclone: its seated-dummy failure must turn into a pass (the two full-lock tyre points are the old body's own and stay);
   (d) `round6\tools\shop_path_check.lua` 0 failed. Stills into `seats1\stills\`: the Cyclone dummy car from above / behind and from the
   side (heads under the glass, arms), and `Cyclone_fp.jpg` again from the row's eye.

## The place: Studio MCP `robloxstudio`, instance id `instance:val-qt4` ("cars2.rbxl", PlaceId 0)
- EVERY `execute_luau` starts with `assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")` and passes
  `instance_id = "instance:val-qt4"`. NEVER touch another instance (the main game "Tesla Roadster Chase" is open in another window: off
  limits). No play test, no save, no publish, no upload, no Toolbox. If a play test is running in cars2 (the user's), make no writes
  until it ends. No emoji literals in Luau. `ChangeHistoryService:SetWaypoint` before and after every edit.
- Files reach Studio by `HttpService:GetAsync("http://127.0.0.1:58761/<path under the game folder, URL-encoded>?x=" .. os.clock(), true)`;
  scripts are pushed with `build\tools\push_files.lua` exactly as `cyclone1\tools\push_cyclone1.lua` does (dry run first; `pre` = what
  cars2 holds, read from the place and kept in `seats1\pre_cars2\`).
- `require` in this Studio session may return a stale cached table: use fresh clones of the modules in a sandbox folder and delete it
  (destroying a clone of `ReplicatedStorage.Shared` prints a long "[review gate]" list: harmless, never paste it back).
- Leave cars2 SAVE-SAFE (0 MeshParts without an asset id under CarPreview / RoadsterAssets / CarTemplateBackups, 0 scripts under
  CarPreview, no sandbox folder in ServerStorage) and the user's camera where it was.

## Files
Write only under `improve\seats1\` (new): `stage\src\...` (on `src`), `stage_cars2\...` (only where cars2's copy differs), `pre_cars2\`,
`tools\`, `stills\`. Mark every changed line `SEATS 2026-11-24`. Do not edit `src\`, `PLAN.md`, the game's `CLAUDE.md`, or other rounds'
files. A file named REPORT.md may be refused by the Write tool: do not fight it.

## Final message
A short summary first (what works, the Cyclone's heads and arms numbers before / after, anything that failed or that you were unsure
of), then the full report under a line `===== REPORT.md =====`: the row entry and the helper; every changed file with its lines and
purpose (src variant and cars2 variant); every reader you looked at and what you decided; the proofs (defaults unchanged, the server
check, the dummy measurements); the Devlo and Solo proposals; the push result; each check's totals; the stills' full paths; what only a
play test can tell; how to undo in cars2; and a port note for the main place (which files, in which order, what must be checked there).
State plainly anything not verified.
