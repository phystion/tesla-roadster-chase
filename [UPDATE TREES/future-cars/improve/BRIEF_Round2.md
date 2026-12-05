# Brief, round 2: the staged systems code and the three remodels stood up in the LOCAL place cars2 (no upload)

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Read first, whole: `[UPDATE TREES\future-cars\improve\PLAN.md` (the user's words, the rules), then `improve\systems\REPORT.md`, then the three cars' reports `improve\Orbit\REPORT.md`, `improve\Nightfall\REPORT.md`, `improve\Solara\REPORT.md`, then `[UPDATE TREES\future-cars\HANDOVER.md` sections 0-3 and the tools it names (`tools\kit_upload.lua`, `tools\kit_from_meshes.lua`, `tools\kit_template.lua`). You work alone; nobody answers questions: take the choice that fits and write it down.

## THE ONE RULE THAT MUST NOT BREAK
Two Studio windows are connected to the robloxstudio MCP, among others:
- `cars2.rbxl` (PlaceId 0): THE ONLY PLACE YOU MAY WRITE TO. Its instance id was `instance:val-qt4` when this was written;
  ids change, so call `get_connected_instances` and pick the instance whose placeName is exactly `cars2.rbxl`.
- "Tesla Roadster Chase" (PlaceId 122379697375766) is the LIVE game's place. NEVER send it a call that changes anything.
EVERY `execute_luau` you send must (1) pass that cars2 `instance_id` explicitly and (2) begin with
`assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)`. No call without both. Do not
touch any other connected Studio (other games are open). Do not save, publish or start a play test anywhere.
Do not edit anything under `src\` on disk (the live game's source). No uploads to Roblox of any kind (no
CreateAssetAsync, no Open Cloud): uploads wait for the user's go. No Toolbox insert. No emoji literals in any
execute_luau source (they hang the bridge). Long jobs: `task.spawn` and poll a `_G` value (the bridge waits ~30 s).

## Part A: the systems code into cars2, checked for real
1. The staged files are `improve\systems\stage\src\Shared\{Visuals,KitCar,BodyKits}.lua`; their baselines are the
   same paths under `src\`. cars2 is a copy of the main place of 2026-11-22, so its three scripts should equal `src\`.
2. Push the three staged files into cars2 with the project's compare-and-swap tool `build\tools\push_files.lua`
   (rows: `path` = the script in cars2, `file` = the staged path, `pre` = the `src\` path; it reads files from the
   project's file server http://127.0.0.1:58761/ : check the server answers first; if cars2 has HttpService off,
   turn it on IN cars2 only and say so). Dry run first.
3. Run `improve\systems\tools\kit_systems_check.lua` in cars2. It has never been run: expect to fix the check itself
   and possibly the staged code. Fix in the STAGED files (and the check), push again, run again, until it passes or
   you can name a real defect you could not fix. Keep a list of every change you made to the staged code with the
   reason. Do not weaken an assertion to make it pass; if a check is wrong, say why.
4. Read `DriverPose.Arms.Show` in cars2 and say what it is.

## Part B: the three remodels standing in cars2 as real template cars, WITHOUT uploading
The remodels exist only as OBJ files (`improve\<Car>\export\<Role>.obj`, the format `tools\kit_upload.lua` reads). A
MeshPart normally needs an uploaded mesh. For a look in Studio's own renderer, build each role mesh in cars2 from its
OBJ as an EditableMesh (AssetService:CreateEditableMesh, vertices / normals / triangles from the file read over the
file server) and make a MeshPart from it with `AssetService:CreateMeshPartAsync(Content.fromObject(mesh))`. Such a
part lives only in this Studio session's edit mode (it is not saved and will not survive a play test): that is
understood and fine; say it in your report. Keep the OBJ's own normals (Solara's Paint carries hand-set normals).
1. For each of Orbit, Nightfall, Solara: build a template model in the shape `KitCar` expects (read `KitCar.lua`,
   `tools\kit_template.lua`, `tools\kit_from_meshes.lua`, and an existing template such as
   `ReplicatedStorage.RoadsterAssets.Bodies.Devlo` in cars2): `ChassisRoot`, one part per role with its `KitRole`,
   materials as the existing templates use (Glass see-through, lamps, Accent), welds, no wheels (Solara's are added by
   KitCar from its row; Orbit and Nightfall are hover cars).
   Put them in `ReplicatedStorage.RoadsterAssets.BodiesPreview` in cars2 under the names `Orbit`, `Nightfall`,
   `Solara` (a NEW folder: leave `RoadsterAssets.Bodies` and its old Orbit / Nightfall / Solara templates alone).
2. Rows: write the three cars' new BodyKits rows from their reports (every number is there, including `wing`,
   `yoke`, `plate`, `hover`, the hover unit centres as `jets`, `trim`, `size`, `eye`, `hit`, `thrusters`, `glow`,
   `arch` for Solara) into a staged copy `improve\round2\stage\src\Shared\BodyKits.lua` that starts from the systems
   stage's BodyKits. Use NEW row ids `OrbitNew`, `NightfallNew`, `SolaraNew` with `template` pointing at the preview
   templates, so the old three cars stay as they are in cars2 for comparison. If KitCar finds templates only in
   `Bodies`, add the smallest staged change that lets a row name its folder (say what you did). Push to cars2.
3. Stand each new car in cars2's Workspace on a clear spot, built through the REAL path (the same call the game makes:
   Visuals' dispatcher / `KitCar.createRoadster` with an equipped table: a paint, and for one copy of each car a Wing
   item so the game's wing shows on its mount; build one more copy of each with no wing), anchored, in a folder
   `Workspace.CarPreview`, with the old model of the same car beside it and a Roadster at the end of the row for
   scale. Put a seated R15 dummy in the driver's seat position of one copy of each new car (hips at x -1.30, z 0.60
   in the car frame, as `VehicleService`'s seats put them) to show the fit.
4. Stills (edit view, `selection` action view + `capture_screenshot`, or a scripted camera you put back afterwards):
   for each new car: front 3/4, rear 3/4, side, a close view of the wing on its mount, and a first-person view from
   the row's `eye` looking forward 8 degrees down (hide the glass as the game does in first person; show the yoke if
   Part A's yoke builds). Save them under `improve\round2\stills\<Car>_<view>.jpg`. If the viewport returns black or
   empty frames, say so and skip the stills rather than retrying many times.
5. Check by code in cars2 and report: each new car builds with no error; its part count; the wing's parts sit on the
   deck (lowest wing part's bottom against the row's `wing.at` height); the yoke hub is at the row's point; nothing
   of the body is inside the hover clearance / Solara's tyres; the dummy's head is under the glass.

## Deliverables (under `improve\round2\`)
- `stage\src\Shared\BodyKits.lua` (+ any other file you had to stage), the helper Luau you ran as files under
  `tools\` (so the build can be repeated: one script that rebuilds the preview templates from the OBJs, one that
  stands the cars up), `stills\`.
- If you changed files under `improve\systems\stage\` or the check, they stay there, changed in place.
- Your final message (the report; do not try to write a REPORT.md file): Part A's outcome (the check's result, each
  fix with its reason, what still fails), Part B's outcome per car (built or not, numbers, still paths, what looks
  wrong in Roblox's renderer that the Blender renders hid), what is in cars2 now and how to remove it, and anything
  that needs the user's decision. Plain facts, no praise.
