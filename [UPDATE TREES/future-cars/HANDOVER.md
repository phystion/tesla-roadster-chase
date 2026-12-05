# Future cars: hand-over (written 2026-11-21 ~16:30Z by this PC's `date -u`, for the move to the user's other Claude account)

Read this first, then `handover\F1.md`, `handover\F2.md`, `handover\MODELS.md` (what each stopped job left), then the running record
`C:\Users\physt\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc\side-session-notes\local_b7fe1517-e4c3-4f2e-a07c-cc9adbd6a647\futuristic-cars.md`.
The project's `CLAUDE.md` has a paragraph "Local copy `[ new models\carsmodels.rbxl`" (older than this file where they differ).

Game: "Tesla Roadster Chase", project `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Main Studio window "[UPD] Tesla Roadster Chase"
(`instance:xs7-ckp` today, PlaceId 122379697375766, universe 10772217708). The cars' local copy: `[ new models\carsmodels.rbxl`, Studio `instance:ub5-foz`
today (PlaceId 0, `game.Name == "carsmodels.rbxl"`). Instance ids change when Studio restarts: `mcp__robloxstudio__get_connected_instances`.

## 0. The one thing a crash would lose
`carsmodels.rbxl` on disk was last written 2026-11-21 04:03 local (09:03Z), when the user made it. **Everything done in that Studio since is UNSAVED: the car
templates in `ReplicatedStorage.RoadsterAssets.Bodies`, `ServerStorage.CarIntake.*`, and the pushed scripts.** The session never saves (the user's rule);
saving is the user's to do or ask for. Nothing is lost for good if it closes: the scripts are `stage\src\` (push with `tools\push_rows.py` +
`build\tools\push_files.lua`), the templates rebuild from `tools\kit_from_meshes.lua` (uploaded meshes, `upload\records.json`, `reduced\<Car>\report.json`),
`tools\toolbox_strip.lua` + `tools\bike_intake.lua` + `tools\kit_template.lua` (the bike). It costs about an hour of tool runs.

## 1. Rules (the user's; all still stand)
- The user does ALL visual / play testing. Code checks and edit-mode stills only. Never stop a play test that is not yours.
- Never save or publish any place. Never touch " [MAPS] Testing Server" (`instance:g3v-q6o`).
- Main place / `src\` writes: one session at a time under `build\PORT_LOCK.txt` (take with `set -o noclobber`, delete after the read-back); scripts through
  `build\tools\push_files.lua`, then `python -I build\tools\pack.py`; ChangeHistory waypoints before and after; a PUBLISH STATE bullet in `CLAUDE.md`.
- Uploads: to the game's group North & Co. Games (427251353), ONE call each, never retried, STOP on any anomaly, each read back; the first of a kind is
  checked by the user on roblox.com before the rest. Each batch needs the user's go in their own words.
- No real car maker names, badges or logos ("use names like Lambro"). New content is never 1:1 with a real or existing thing.
- Toolbox models end with 0 scripts (scan + class whitelist: `tools\toolbox_scan.lua`, `tools\toolbox_strip.lua`).
- Shop icons (tab icons, each car's card picture) are Astra-generated in the existing format (codex-images skill), never drawn in code.
- Code is written by Opus subagents (`model: "opus"`; executing = high effort, planning / important 3D design = max) from a written brief; the session plans
  and reads every changed line for unneeded / redundant / poor code. No emoji literals in `execute_luau`.
- Fewest parts, no small shadows, CanTouch off. Reply buttons are phrased as requests, never as things the user did.
- **The user's Open Cloud API key was pasted into the old transcript once. It is written nowhere on disk and must never be. For any further Open Cloud
  write, ask the user for it again (per-command environment variable only) or have them run the script themself.**

## 2. What may go into the main place
Until 2026-11-21 ~15:4xZ the rule was "never port the cars until the user says". **The user then said, at the end of their list (section 4): "import into
live game too".** So the port is asked for, AFTER their list is done in the copy. NOTHING has been ported yet: the main place, `src\` and `CLAUDE.md`'s
PUBLISH STATE hold none of the cars. Not to port, by the same message: the Hover Pod ("dont add the hover pod in the game"). The two reference-image cars
(Nightfall, Solara) are not finished and were not part of that message: do not port them until the user has seen them and said so.

## 3. The cars
All in the copy's BODY tab (between UPGRADES and ENGINE). "Drivable" below = builds through the shared path and was checked by code; **nobody but the user has
played anything, and the user has now played them once (their list in section 4 is the result).** Mesh names `NC_TRC_Car_<Car>_<Role>`, all ids in
`upload\records.json` (41 records) and in the Studio copy's workspace attribute `FutureCarUploads`.

| id | name | source | state | card picture |
|---|---|---|---|---|
| `Devlo` | Devlo X | Toolbox 15681295144, reduced to 11,985 tris, 16 parts | in the copy, uploaded, drivable | 86254490213238 |
| `Cyclone` | Lambro Cyclone | Toolbox 2298103194, 11,966 tris, 14 parts | in the copy, uploaded, drivable | 88490598644107 |
| `Solo` | Lambro Solo | Toolbox 4701421488, 11,995 tris, 16 parts, rims "Neutral silver" | in the copy, uploaded, drivable | 139553584931499 |
| `Orbit` | Orbit | Toolbox 91436697537679 (alien body, sign removed, wheels / seat / underbody added), 11,300 tris, 15 parts | in the copy, uploaded, drivable; being lowered (F1) | 127903882954952 |
| `NeonRider` | Neon Rider | Toolbox bike 182563380, 28 plain parts, no upload; rider shown | in the copy, drivable; wheel clipping + part texture being fixed (F1) | 79859656421802 |
| `Pod` | Hover Pod | the user's Meshy jet ski, 6,000 tris, 2 parts | in the copy; **THE USER SAID REMOVE IT**; its assets stay uploaded, unused | 128480938256833 |
| `Nightfall` | (working name) hover coupe | modelled in Blender after `[ new models\refs\` | NOT finished, not uploaded, not in the copy: `handover\MODELS.md` | none |
| `Solara` | (working name) teardrop | modelled in Blender after `[ new models\refs\` | NOT finished, not uploaded, not in the copy: `handover\MODELS.md` | none |

Mesh asset ids (group-owned, each one call, Success, read back):
- Devlo: Paint 140003097591498, Trim 113330259873301, Accent 102261611084135, HeadLamp 118034247398001, TailLamp 92483246445939, Glass 79654212291020,
  Interior 94786711211778, Tyre 109625696596683, Rim 138646267471932
- Solo: Paint 117554089125047, Trim 78448915003399, Accent 106693491433821, HeadLamp 119205159231679, TailLamp 82200600984381, Glass 107581090204436,
  Interior 88900342411584, Tyre 104168712066301, Rim 96323634702747
- Cyclone: Paint 88207471580170, Trim 118997138485131, HeadLamp 84837126040905, TailLamp 109532965773888, Glass 91587291517611, Tyre 128061536582538,
  Rim 78648050055605
- Orbit: Paint 115976977532965, Glass 115992192637917, Accent 119429230174424, HeadLamp 104022288040605, Trim 82541828996421 (v1 132662831057977 unused),
  Interior 96626368637307 (v1 140179917000719 unused)
- Pod: Body 101348129259017, texture image 130579924905202 (both unused once the Pod is out)
- Once the cars wear the Roadster's wheels (the user's ask), every `Tyre` / `Rim` mesh above is unused too.

**Game pass 2093789132 "Neon Rider"**: created through Open Cloud at 1,250 Robux, NOT for sale, and now NOT WANTED: the user moved the Robux price to
Devlo X and put the bike in crates. Today it is still wired in `stage\src` (`ProgressConfig.Passes.NeonRider`, `PassOrder`, the Body row's
`pass = "NeonRider"`, `ownedOnly = true`, and the Studio-only `TestOwnPass` hook in `ShopService`): Run F2's item 4 removes all of that. The pass stays on
Roblox unused (tell the user; deleting or renaming it is theirs).

## 4. THE USER'S LATEST LIST (2026-11-21, after their play test), word for word, and where each item stands
"clicking on each car model should rotate like they do in the shop not just show the icon twice. For the lambo i dont know if you still have the popping we
had for gear shifting but can you add it to the lambo if we have it. make the "monster truck" lower to the ground why are the wheels so big. first person in
monster truck dont have the glass above in view, the lambo the first person view the sides are clipping and the top covers all view, dont add the hover pod
in the game, and the neon rider make the wheel not clip into the parts above it, also dont make the parts have that classic part texture. make devlo x the
rarest and most expensive out of all of them -> and it boosts faster than other cars, lambo should have weaker boost speed but faster regular driving, lambro
solo should be in the middle between these two, orbit should have fast 0-60 but not crazy top, devlo x should be the fastest. put it at 3mil dollars and make
it the robux amount instead of the bike. make it so lambro solo and the bike are in crates at the pink %, update premium so the cars are the 4% solo and 10%
for lambro cyclone , 25% for bike, and 60 %  for orbit. also make them use the wheels we already have for the roadster
import into live game too"

| # | ask | job | state at the stop |
|---|---|---|---|
| 1 | BODY tab: the selected car turns in 3D, not the picture twice | F2 item 1 | NOT DONE (lead in `handover\F2.md`: `Visuals.ready` for a kit body + the shop prefetching only "V2") |
| 2 | gear-shift pops on the Lambro Cyclone, if the code still exists | F1 item 6 | NOT BUILT, AND IT NEEDS THE USER: the pop effect's code is all still in `ExhaustFxController`, switched off since 10-28, but the car has had ONE gear since then, so no shift ever happens: a row flag alone would do nothing. Pops on the Cyclone need a new trigger (e.g. on lifting off the throttle at speed, or at fixed speed steps): ask the user which, don't invent one silently |
| 3 | Orbit lower, smaller wheels | F1 item 2 | NOT DONE (measured: the underbody limit allows a drop of at most 1.609; its search script's result was not in) |
| 4 | first person: Orbit no glass above; Cyclone no clipping sides / roof | F1 item 3 | NOT DONE (design + the camera's FOV numbers in `handover\F1.md`) |
| 5 | no Hover Pod in the game | F1 item 4 (BodyKits row `Shared/BodyKits.lua:134-149`, template) + F2 item 3 (Config row) | NOT DONE: the Pod is still in the copy's BODY tab |
| 6 | Neon Rider: wheels don't clip the parts above; no classic part texture | F1 item 5 | NOT DONE (measured: the wheel is a ring mesh, outer glow ring radius 1.798; the clipping front and rear fender wedges are identified in `handover\F1.md`) |
| 7 | Devlo X rarest + most expensive, $3,000,000, the 1,250 Robux item instead of the bike; boosts faster, the fastest | F2 items 2-4 | NOT DONE |
| 8 | Cyclone: weaker boost, faster regular driving; Solo between the two; Orbit fast 0-60, not a crazy top | F2 items 2-3 | NOT DONE |
| 9 | Lambro Solo and the bike in crates at "the pink %" | F2 items 3, 5 | NOT DONE |
| 10 | Premium crate: Solo 4 %, Cyclone 10 %, bike 25 %, Orbit 60 % | F2 item 5 | NOT DONE |
| 11 | the cars use the Roadster's wheels | F1 item 1 | NOT DONE (design decided in `handover\F1.md`; measured: the old arch edges already reach 0.03-0.18 into the tyres and the Roadster wheel at the same radius is never worse; the shop's glowing-rims plate would be the wrong size on a scaled wheel: `CosmeticFxController` needs a one-line fix) |
| 12 | "import into live game too" | the session, after 1-11 (section 7) | NOT STARTED |

The session's readings, ALREADY TOLD TO THE USER in its last message (they have not answered; none is confirmed): "the lambo" = Lambro Cyclone; "the pink
%" = rarity Mythic (Street 0.2 %, Pro 3 %; Solo and the bike share that pool with the Pulse glow and Rainbow trail, so each of the four is half as likely as
the two were); the Premium crate becomes cars only (V2 stays 1 %; the glow, trail, jet and gold rims leave it); speed order: regular top Cyclone > Solo >
Devlo, boosted top Devlo > Solo > Cyclone (Devlo the fastest only when boosting); the bike keeps its own two wheels; Devlo X = $3,000,000 or a 1,250 Robux
DEVELOPER PRODUCT `Body_Devlo` (the way engines are sold for cash or Robux), `id = 0` until it is created with the user's key (cash button only until then).
The session's placeholder numbers (told to the user as placeholders): every stat in `handover\brief_F2.md` item 3; Lambro Cyclone $1,200,000 Legendary;
Orbit $400,000 Epic.

## 5. The stopped jobs
| job | what it was doing | its files | restart |
|---|---|---|---|
| Run F1 (models / first person), Opus, high | list items 2-6, 11 | it stopped after reading and measuring: NO file changed, its two Studio calls only read, all six templates as they were. Its files when redone: `stage\src\Shared\KitCar.lua`, `BodyKits.lua`, `Visuals.lua` (the `Visuals.Kit` table), `Client\Controllers\ExhaustFxController.lua`, `CosmeticFxController.lua` (one line), perhaps `CarVisualController.lua` / `CameraController.lua`; `tools\kit_from_meshes.lua`, `kit_template.lua`, `bike_intake.lua`; `rows\*`; the copy's templates | `handover\brief_F1.md` + `handover\F1.md` (its measurements save the reading) |
| Run F2 (economy / shop), Opus, high | list items 1, 5 (Config row), 7-10 | it stopped while reading: NO file changed, no Studio call | `handover\brief_F2.md` + `handover\F2.md` (its findings: the boost sites incl. `ProgressionService.lua:440`, the `id = 0` product spots in Garage, the pass lines) |
| Blender modelling of the two reference-image cars, Opus, max | `tools\model_cars.py` -> `reduced\Nightfall\`, `reduced\Solara\`, `shots\modelled\` | script edited after its last run: every output there is STALE | `handover\MODELS.md` (the command line, the measured defects, the next steps). Its original brief is in the old transcript (search "model two concept cars"); in short: model both cars from the two images in `[ new models\refs\` headless in Blender (`D:\Program Files\Steam\steamapps\common\Blender\blender.exe --background --factory-startup --python`), role-split meshes (Paint, Trim, Accent, HeadLamp, TailLamp, Glass, Interior, wheels) at <= ~12,000 triangles a car, FBX in studs, Y up, nose -Z, in the format `tools\reduce_cars.py` writes, with a `report.json`, and stills |

**So at the stop (checked 16:3xZ): `stage\src` equals `pushed\src` for every pushed file (0 differ) = the copy's Studio holds exactly the staged scripts;
NOTHING of the user's latest list is done; the copy is as the user played it.** No upload, product, pass or image generation was in flight at the stop. No background shell command is running. `build\PORT_LOCK.txt` is not held by
this session.

After F1 and F2 are redone: read their diffs line by line (`stage\src` against `pushed\src`), push to the copy
(`python -I tools\push_rows.py` -> `build\tools\push_files.lua` with `instance:ub5-foz`, then `push_rows.py --snapshot`), re-run the checks (section 8).
F1 and F2 were given disjoint files so they can run at the same time; F2 must not edit F1's files and the other way round.

## 6. The shared car path (what a new car is)
A new car = a `Shared/BodyKits` row + a `Config.Cosmetics.Body` row + its template in `ReplicatedStorage.RoadsterAssets.Bodies.<id>`. One physics rig for
every body (`Shared/AChassis/*`, `VehicleService`); bodies differ in the client visual and `Config.stats`.
- `Shared\BodyKits.lua` (new): rows Roadster, V2, Devlo, Cyclone, Solo, Orbit, Pod, NeonRider; `get(id)`, `hit(id)`, `eye(id, passenger)`.
- `Shared\KitCar.lua` (new): the generic builder (clones the template, knuckles, lamps, thrusters, paint).
- `Shared\Visuals.lua`: the dispatcher (`D.modOf`) + the `Visuals.Kit` export table.
- Template contract: `ChassisRoot` PrimaryPart; parts unanchored, massless, no collisions; part attributes `KitRole` (Paint / Trim / Accent / Interior /
  HeadLamp / TailLamp / ReverseLamp), `KitWheel` (FL / FR / RL / RR) on a part named `Tyre`; model attributes Body, BodyMode "Kit", WheelMode "Mesh".
- BODY tab: `Client\UI\Garage.lua` TABS row `{ id = "Body", ... category = "Body", view = "Performance" }` after UPGRADES.
- Other edited scripts (22 edited + 2 new against `pre\src`): CameraController, CarVisualController, DriveController, DriverPoseController,
  ExhaustFxController, PoliceController, TireFxController, TrafficController, CardArt, Garage, ItemPreview, ItemVisual, ChaseService, ShopService,
  VehicleService, AChassis/Tune, Config, CosmeticTiers, DriverPose, PaintStars, ProgressConfig, Visuals.
- Full design: `SPEC.md`; how a body plugs into the game with file:line: `CONTRACT.md`.

Folders (all under `[UPDATE TREES\future-cars\`): `pre\src\` = the main game's `src\` of 11-21 ~05:30 local (the merge BASE); `stage\src\` = the scripts as
edited; `pushed\src\` = what the copy's Studio holds (F1 may have edited `stage\src` past it: diff); `tools\`; `rows\` (how each BodyKits number was
measured); `export\` (the user's Studio OBJ export of the four Toolbox cars); `reduced\<Car>\` (FBX + report); `upload\` (OBJ, packed card images,
`records.json`); `meshy\jetski\`; `shots\`; `handover\`. Card art: `assets\icons\cardart\body_*.png`, reference renders `assets\icons\raw\cardart\future\`.
Relay: `http://127.0.0.1:58761/` serves the project root (`[` = %5B, space = %20); POST `/upload/<name>` saves into `build\uploads\`.

## 7. The port into the main place (list item 12; not started)
1. Finish and review items 1-11 in the copy first.
2. Take `build\PORT_LOCK.txt`. Three-way merge `pre\src` (base) -> `stage\src` (ours) onto the main `src\` AS IT IS THEN (it keeps moving): files only we
   changed = ours; files only main changed = main's; both = `git merge-file <main copy> <pre> <stage>`. A dry run at 16:2xZ: 7 files changed on both sides;
   Garage, ShopService, DriverPose, ProgressConfig, Visuals merge clean; **CameraController (1 conflict) and DriverPoseController (4) need a hand merge**:
   main has since put the first-person eye back to (-1.3, 3.45, 1.05), switched the arms off (`DriverPose.Arms.Show`) and added the steering-wheel shake
   (`shakeYoke` / `shakeOff`); ours takes the eyes from `BodyKits.eye` and adds the rider pose (`riderOff`, `groundOf`, `rec.open` / `rec.rider`). Keep
   BOTH: main's shake + `Arms.Show`, ours' rider; check that `BodyKits`' Roadster / V2 eyes equal main's `FP_EYE` / passenger eye at that time.
   Other sessions' newer work in files we do not touch stays as it is.
3. Templates: `mcp__robloxstudio__export_rbxm` from the copy (`ReplicatedStorage.RoadsterAssets.Bodies.<id>` for Devlo, Cyclone, Solo, Orbit, NeonRider; NOT
   Pod) and `import_rbxm` into the main place's `ReplicatedStorage.RoadsterAssets.Bodies` (`tools\kit_from_meshes.lua` asserts PlaceId 0: do not run it in
   main). Waypoints before and after.
4. `build\tools\push_files.lua`, `python -I build\tools\pack.py`, `verify_all`, the read-back, delete the lock, a PUBLISH STATE bullet in `CLAUDE.md`
   (what went in, what was never played, the undo). Never save or publish.
5. Devlo X's developer product (1,250 Robux, name "Devlo X", for sale, managed pricing like the others; its image = the car's card art): needs the user's
   key again; then `ProgressConfig.Products.Body_Devlo.id = <id>` and a push.

## 8. Checks
Code only, edit mode, real modules from the staged files in a temp tree (edit-mode `require` of a place ModuleScript is cached: build from fresh
ModuleScripts with the relay text; `UIKit.sound` needs a silent `UISounds` stand-in). Per car: builds through `Visuals.createRoadster`, part / triangle
counts, wheels meet y = 0 and clear the body, lamps, paint roles, hit box, eye. `tools\neon_rider_check.lua` (the rider's hands / feet on the bike). Each
agent's brief lists the proofs it owes. Stills: `shots\`.

## 9. Known open defects (already told to the user before their play test)
Kit cars have no licence plate (no VIP plate). WING / DOORS / CABIN tabs change nothing on kit cars (RIMS will, once they wear the Roadster's wheels). Bike:
fork and bars don't turn, no lean, R6 riders hidden, no rider in the garage / showroom / films. `BodyKits`' Roadster row repeats ChaseConfig's hit-box
numbers. A few flipped faces on the reduced meshes. Prices and stats are placeholders until the user settles them.


## Restarted 2026-11-21 ~16:35Z on the other account
F1, F2 and the Blender job were started again from `handoverrief_F1.md` / `brief_F2.md` / `MODELS.md`. Each keeps `handover\<job>_progress.md` and ends with `handover\<job>_report.md`. Pops: the session decided to BUILD a pretend up-shift trigger for rows with `pops = true` (Cyclone), to be told to the user. Port prep: `port\merged\`.

## 2026-11-21 ~16:50Z: Run F2 (economy / shop) DONE and reviewed, NOT pushed yet
Report: `handover\F2_report.md`; check tool `f22_check.lua`. In `stage\src` (9 files: Config, ProgressConfig, Garage, AChassis/Arcade, AChassis/Tune, VehicleService, ShopService (= pre again), DriveController, ProgressionService): BODY tab 3D car (Garage.new prefetches every Body row), Body stat `boost` -> Config.stats boostScale / boostTop -> attribute BoostScale -> Tune / Arcade, the rows (Devlo Exotic $3,000,000 + product Body_Devlo id 0; Solo + NeonRider Mythic crate; Cyclone $1,200,000 Legendary; Orbit $400,000 Epic; Pod row out), Premium crate cars only, the bike pass out. To do at the push: remove attribute TestOwnPass from the copy ServerScriptService.Services.ShopService. Waiting for Run F1 (resumed ~16:42Z after a session restart; its files: KitCar, BodyKits, Visuals, ExhaustFx, CosmeticFx, tools, templates) before pushing both. The Blender job is resumed too.

## 2026-11-21 17:19-17:21Z: PORTED INTO THE MAIN PLACE (the user's list is done; not published)
Run F1 (`handover/F1_report.md`) and Run F2 (`handover/F2_report.md`) finished, were read line by line and pushed to the copy (15 scripts; one change by the
session: Devlo's and Solo's eyes put back to their seats). Then the port under the lock: 26 scripts + the five templates (`port/`); the record is the
PUBLISH STATE bullet "THE FUTURE CARS ARE IN THE MAIN PLACE" in the project's CLAUDE.md.
STILL OPEN:
1. TrafficController not ported (another session's unpushed edit, backups/2026-11-21-flip-count): merge and push once that session has pushed.
2. Devlo X's 1,250 Robux developer product: needs the user's Open Cloud key; then Products.Body_Devlo.id and a push (copy + main).
3. The two reference-image cars (Nightfall, Solara): the Blender job is running again (handover/MODELS_progress.md); then stills to the user, uploads on
   their go, templates, rows, card art.
4. The user's answers on the session's own choices: pops trigger (pretend up-shifts), the placeholder stats and the Cyclone / Orbit prices.

## 2026-11-21 ~17:28Z: Devlo X product made and wired
Product "Devlo X" 3734205900 (1,250 Robux flat: regional / managed pricing came out OFF; for sale; icon 110978300745704 = the card art), one Open Cloud call with the key the user pasted (env var only), read back. Body_Devlo.id set in stage, the copy and the main place (under the lock; before: backups/2026-11-21-future-cars/pre2). Studio GetProductInfo reports PriceInRobux 1000 for this account (default 1250): told the user, cause not found. Script: tools/make_product.mjs.

## 2026-11-21 ~17:35Z: the two modelled cars, first upload
The user saw the stills (shots/modelled) and said "Upload them". upload/Nightfall + upload/Solara OBJs made (tools/upload_obj.py on a scratch copy of the two reduced folders). FIRST mesh uploaded: NC_TRC_Car_Nightfall_Paint 138483925983137 (one call, read back ok: Mesh, the group, 3,208 tris). WAITING for the user roblox.com check before the other 13 body meshes (Nightfall Trim, Accent, HeadLamp, TailLamp, Glass, Interior; Solara Paint, Trim, Accent, HeadLamp, TailLamp, Glass, Interior). Solara Tyre / Rim NOT to upload unless the user wants its own turbine wheels (their rule: the cars wear the Roadster wheels). Then: kit_from_meshes needs report.json in its format + a hover path again for Nightfall (the hover input was removed with the Pod; BodyKits `hover` still exists), BodyKits + Config rows, card art, names from the user.

## 2026-11-21 ~17:45Z: the two modelled cars are uploaded (the user: "Upload the rest")
14 meshes on North & Co. Games, each one call, Success, read back ok (records.json has 55): Nightfall Paint 138483925983137, Trim 119927951894213, Accent 76649657202463, HeadLamp 108268360935278, TailLamp 122929513296004, Glass 87438369284266, Interior 131275690098567; Solara Paint 134264695764518, Trim 92050349566975, Accent 108032667282590, HeadLamp 138675702438600, TailLamp 101938921987948, Glass 136259351213996, Interior 92098951604770. Solara Tyre / Rim NOT uploaded (asked the user: Roadster wheels by default). NEXT: build both in the copy (Run G, Opus subagent: kit_from_meshes needs a no-wheels path for the hover car; BodyKits + Config rows from handover/MODELS_report.md), checks, stills, card art (Astra, upload on the user go), names from the user. NOT in the main place.

## 2026-11-21 ~18:10Z: Nightfall and Solara are in the COPY (not the main place)
Run G (handover/G_report.md, checks in handover/scratch_G): templates Bodies.Nightfall (8 parts, 10,536 tris, hover, glass 0.2) and Bodies.Solara (8 parts, 9,288 tris + the Roadster wheels, glass 0.3), BodyKits + Config rows (placeholders: names, Legendary $800,000, stats), pushed to the copy and snapshotted. stage/src is now AHEAD of the main place by these two cars (BodyKits, Config): do not port until the user has driven them and said so. Known: Solara eye lowered 0.25 (tablet upper view 9.9 %); the Roadster-seat driver head pokes 0.45 through Solara canopy (seen only in talk shots); bodies take the player paint (the stills show default white, not the reference black). Open: names, card art (Astra, upload on their go), Solara own turbine wheels (not uploaded), TrafficController merge.

## 2026-11-21 ~18:20Z: Nightfall and Solara card pictures uploaded and wired in the COPY
The user: "Make the cards", then "Upload the cards". Astra art (assets/icons/cardart/body_nightfall.png, body_solara.png; refs in assets/icons/raw/cardart/future; sheet shots/card_art_sheet2.png), 512 px, one call each, read back ok (Image, the group, checksums equal): NC_TRC_Car_Nightfall_Card 102113729949347, NC_TRC_Car_Solara_Card 112175536608175. `card` set on both Config rows, pushed to the copy, snapshotted. Both cars are ONLY in the copy: port (BodyKits + Config rows, two templates) only when the user says so after driving them. Still open: their names, prices / stats (placeholders), Solara own turbine wheels (not uploaded), TrafficController merge in main.

## 2026-11-21 18:16Z: Nightfall and Solara PORTED into the main place (the user: "Port them"; not published)
Under the lock: templates Bodies.Nightfall + Bodies.Solara imported (port/templates/bodies2.rbxm; part counts and sums equal the copy), BodyKits + Config pushed (pure additions over main; before: backups/2026-11-21-future-cars/pre3). Fresh clones of the pushed modules build both in main (Nightfall 8 parts, hover; Solara 32 parts on four Roadster wheels at y 0). Main now holds seven kit cars. NOTE: port/merge.py is only for a FIRST port (base = pre); after it, port by diffing src against stage (as done here). Open: TrafficController merge (flip-count session has not pushed: src 58233 vs Studio 58074 at 18:1xZ), names / prices / stats placeholders, Solara turbine wheels not uploaded.

## 2026-11-21 18:42Z: TrafficController ported (the last script of the port)
The flip-count job had pushed (Studio = src for TrafficController, WantedService, ChaseConfig), so the cars one change (the BodyKits require + my car box from BodyKits.hit) was merged onto its version (clean, 2 lines) and pushed under the lock (before: backups/2026-11-21-future-cars/pre4). Every stage script is now in the main place. Open: only the user choices (names, prices, stats, Solara turbine wheels, pops trigger, regional pricing on the Devlo X product) and their play test.

## 2026-11-21 ~19:15Z: the cars STAY (removal asked then taken back); the copy window is closed
The user told the coordinator at 18:31Z "remove orbit, n ightfall and solara bodys ... remove the tron bike too" (its three relays never reached this session), published, then to the coordinator "actually just keep them its fine, but make the prices starting at 100k ..." and to this session "dont actually remove them its fine". NOTHING was removed. The coordinator changed in main (backups/2026-11-21-car-prices): Orbit $100,000, Nightfall + Solara $250,000, Lambro Cyclone $400,000, Devlo X stays $3,000,000; the V2 row just before Devlo X; Pro crate Rare 41.5 / Mythic 5 (1.25 % each pink) / Exotic 0.5; Street and Premium unchanged. THE USER HAS PUBLISHED with all seven cars in. stage/src Config + ProgressConfig (Pro line) mirror that. carsmodels.rbxl is NO LONGER OPEN in Studio (19:15Z): its unsaved templates and scripts are gone; the main place is the source of truth now (pushed/src no longer describes any open place). Fallback fact: a Body id with no Config row drives the plain Roadster (Config.lookAttributes / Config.stats), so a row can be removed safely later.
