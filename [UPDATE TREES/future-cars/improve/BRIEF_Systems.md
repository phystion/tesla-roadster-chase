# Brief: template cars get the game's own systems (wing, first person, yoke) - staged files only

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. The job's plan and the user's words:
`[UPDATE TREES\future-cars\improve\PLAN.md` (read it first). You work alone; nobody answers questions: take the
choice that fits the code as it is and write it in your report.

## Why
The game's cars are the Roadster (built by `src\Shared\AChassis\Visuals.lua`), the Roadster V2 (`VisualsV2.lua`) and
"template cars" built by `src\Shared\KitCar.lua` from a row in `src\Shared\BodyKits.lua` plus a template model. The
user, 2026-11-22: "make sure it uses the same things like can have a wing, be first person , and has the proper wheels
etc." Today on a template car: `KitCar.setWing`, `poseWingAt`, `setDoors`, `setPlate`, `setYokeShake` are empty and
`KitCar.yoke()` returns nothing, so the shop's WING items change nothing on it, first person has no steering yoke and
no first-person arms, and there is no licence plate. Three of the template cars are being remodelled now with a real
interior, a wing mount and a yoke mount (see `improve\BRIEF_COMMON.md`: the modellers' rules; their reports will give
each car's `wingMount` and yoke mount numbers).

## The task
Make a template car take part in the same systems as the Roadster, driven by DATA in its BodyKits row, with nothing
changing for a row that does not carry the new fields and nothing changing for the Roadster / V2:
1. WING: a row field (suggested `wing = { at = Vector3, normal = Vector3?, width = number? }`) = where the game's
   wing stands on that body. `KitCar.setWing` / `poseWingAt` / `wingOn` then build and pose the SAME wing the Roadster
   wears for the equipped Wing item (shape, colour, the grip stat is already server side), from Visuals' own wing code,
   not a copy of it: find how Visuals builds and poses its wing and make that reusable (a function on `Visuals.Kit`
   or a small shared module), then call it from both. Every shop WING item must work.
2. FIRST PERSON: a row field (suggested `yoke = { at = Vector3, tilt = number? }`) = where the steering yoke stands.
   `KitCar` builds the Roadster's own yoke there (again through shared code), `KitCar.yoke()` returns what
   `Visuals.yoke()` returns for the Roadster, `KitCar.setYokeShake` works, so `DriverPoseController`'s first-person
   arms and the yoke shake work on a template car as they do on the Roadster. `KitCar.setInteriorView` already hides
   glass in first person: keep that, and make sure Interior-role parts are handled as the Roadster's cabin is (shown
   in first person, their detail rule from far away).
3. THE REST OF "etc.": go through every function `Visuals` exposes that `KitCar` stubs or lacks (list them all in your
   report with file:line): for each say what it does on the Roadster, and either implement it for template cars from
   row data (licence plate / VIP plate position `plate = { at, ... }` if it is cheap) or state why it stays off
   (doors: a template car's doors are part of its body mesh, so opening doors would need separate door meshes: say
   what the modellers would have to deliver).
4. HOVER cars (rows with `hover = true`: Nightfall; Orbit is becoming one): check every place that assumes wheels
   (tyre marks, smoke, sounds, wheel spin, the arch limit, `CarVisualController`'s wheel pairing, the garage /
   showroom preview, `ItemVisual`) and list what a hover car shows there today; fix only real faults (errors, a
   missing guard), and propose, without building it, a small hover idle (a slow bob / pod glow) as data.

## Hard rules
- STAGED FILES ONLY. Do not edit anything under `src\`. Copy each file you change to
  `[UPDATE TREES\future-cars\improve\systems\stage\src\<same path>` and edit the copy; the original stays as the
  baseline. New modules go there too. The coordinator merges and pushes later.
- NO Roblox Studio writes of any kind (no execute_luau that changes anything, no play test, no insert): the only
  Studio connected is the LIVE game's place. You may read scripts from disk only.
- Server authority, config-driven, modular (shared helpers, no copy-paste of Visuals' wing or yoke code), `--!strict`
  where the file has it, the file's own comment style (say what and why, quote the user's words once where a rule
  comes from them). No emoji. No new remotes unless truly needed (say why).
- Do not change stats, prices, crate odds, the bike's rows, or the Roadster's look. A Roadster built by your staged
  Visuals must be the same instance tree as today's (say how you proved it by reading).
- Other sessions edit `src\` too: start from the files as they are on disk NOW, and list in your report every file
  you staged with its byte size at the time you copied it, so a later merge can tell if `src\` moved.

## Checks (write them, do not run them in Studio)
A check script `improve\systems\tools\kit_systems_check.lua` in the style of the project's other checks
(`[UPDATE TREES\future-cars\handover\scratch_F1\kit_build_check.lua`, `f2\f2_check.lua`): loads the staged modules
from the project's file server (http://127.0.0.1:58761/, as `build\tools\push_files.lua` does), builds each body in
edit mode on a detached model, and asserts: a row with `wing` + each Wing item gives a wing at the mount, none without
the field; `yoke()` returns a part at the row's point and `setYokeShake` turns it; a hover row builds with no wheel
parts and no error from any function the controllers call; the Roadster's part census is unchanged. The coordinator
runs it in the local copy later.

## Deliverables (under `improve\systems\`)
- `stage\src\...` (the changed and new files), `tools\kit_systems_check.lua`, `REPORT.md`.
- `REPORT.md`: the row fields you added (name, type, meaning, default), exactly what a modeller must deliver for each
  (so the three remodels' numbers can be dropped in), every Visuals function vs KitCar's state (the table of point 3),
  the hover findings, each staged file with its baseline byte size, how to merge, what was read but not run, and what
  you chose where the brief left a choice.

Your final message to the coordinator: 10 lines at most: the files, the row fields, anything that needs a decision,
the weakest point. No praise of your own work.
