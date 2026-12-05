# APPLY: the parachute and the skydive (contract V, reviewed 2026-11-22: `reports\V_review.md`)

Never publish. Studio in edit mode, no play test running (check TestOwner; never stop an untagged one). The relay on
58761 serves the project root. ONE take of `build\PORT_LOCK.txt` for steps 1-8. Paths below are from the project root
`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Bash lines are Git Bash, run from the project root.

## 1. Merge guard (src\ must still be the "before" set)
```
for f in Shared/NetDefs Shared/NoticeConfig Server/Services/DataService Server/Services/CharacterService Server/Services/MissionService Client/Controllers/OnFootController Client/Controllers/TalkController Client/UI/TalkPanel Client/UI/Notice; do cmp -s "src/$f.lua" "[update 2 tree/map-expansion/stage_skydive/pre/src/$f.lua" && echo "same $f" || echo "MOVED $f"; done
```
Prints `same ...` 9 times. Any `MOVED`: STOP. Another session changed that file since the review: re-apply the
`SKYDIVE 2026-11-22` / `SKYDIVE review` hunks of the staged file onto today's `src\` file, write it over the staged file,
copy today's `src\` file over `pre\src\`, compile both (Lune), then go on.
Also `ls src/Server/Services/SkydiveService.lua` must say "No such file" (nothing of this is in src\ yet).

## 2. Push, dry (execute_luau, edit mode)
```lua
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/"
local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/stage_skydive/push_rows.lua", true))()
args.dry = true
return run(args)
```
Expect `DRY RUN` and 14 lines: the 5 new ones "would be made", the 9 changed ones "would change", with the bytes and sums
in the table below. A `REFUSED: ... is neither pre ... nor disk` = Studio differs from `src\`: stop (verify_all names it).

## 3. Push (the same with `args.dry = false`)
Expect `PUSHED 14 scripts` and one `ok` line each (bytes and sums after CR is stripped):

| DataModel path | result | bytes | sum |
|---|---|---|---|
| ReplicatedStorage.Shared.SkydiveConfig | made | 12997 | 55038 |
| ReplicatedStorage.Shared.Skydive | made | 15142 | 20211 |
| ServerScriptService.Services.SkydiveService | made | 21046 | 27044 |
| StarterPlayer.StarterPlayerScripts.Controllers.SkydiveController | made | 17788 | 10596 |
| StarterPlayer.StarterPlayerScripts.UI.SkydiveHud | made | 6837 | 46669 |
| ReplicatedStorage.Shared.NetDefs | changed | 13610 | 49615 |
| ReplicatedStorage.Shared.NoticeConfig | changed | 5955 | 8734 |
| ServerScriptService.Services.DataService | changed | 34781 | 1124 |
| ServerScriptService.Services.CharacterService | changed | 33246 | 36633 |
| ServerScriptService.Services.MissionService | changed | 91840 | 39387 |
| StarterPlayer.StarterPlayerScripts.Controllers.OnFootController | changed | 11480 | 41091 |
| StarterPlayer.StarterPlayerScripts.Controllers.TalkController | changed | 72397 | 57821 |
| StarterPlayer.StarterPlayerScripts.UI.TalkPanel | changed | 83159 | 49231 |
| StarterPlayer.StarterPlayerScripts.UI.Notice | changed | 8959 | 20728 |

(The "before" sums, for a refusal's message: NetDefs 12955 / 62287, NoticeConfig 5789 / 61361, DataService 34648 / 55736,
CharacterService 31867 / 55074, MissionService 84831 / 59844, OnFootController 10965 / 64395, TalkController 71677 / 62737,
TalkPanel 82730 / 14513, Notice 8845 / 12173.)

## 4. The staged files into src\, then pack
```
S="[update 2 tree/map-expansion/stage_skydive/src"; for f in Shared/SkydiveConfig Shared/Skydive Server/Services/SkydiveService Client/Controllers/SkydiveController Client/UI/SkydiveHud Shared/NetDefs Shared/NoticeConfig Server/Services/DataService Server/Services/CharacterService Server/Services/MissionService Client/Controllers/OnFootController Client/Controllers/TalkController Client/UI/TalkPanel Client/UI/Notice; do cp "$S/$f.lua" "src/$f.lua" && echo "copied $f"; done
python -I build\tools\pack.py
```
`copied ...` 14 times; pack.py prints 301 numbered lines (296 before), among them
`ReplicatedStorage.Shared.Skydive  (15142 b)`, `ReplicatedStorage.Shared.SkydiveConfig  (12997 b)`,
`ServerScriptService.Services.SkydiveService  (21046 b)`, `...Controllers.SkydiveController  (17788 b)`,
`...UI.SkydiveHud  (6837 b)`.

## 5. The kiosk and the rings: `31_skyshop.lua` (execute_luau)
```lua
_G.MX_MAIN = true
_G.MX_REGION = "sky"
local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()
return C.run("31_skyshop.lua", "dry")   -- then the same with "apply"
```
then ALWAYS `_G.MX_REGION = nil`.
- "dry": `DRY RUN (nothing written)`, `on the lot: 0 parts in the kiosk's box; under its middle: ...SkyRock... at 419.80`
  (anything else on the lot: stop and look), then 10 lines `ring  1 at (2000, 340, 5622) facing (0.00, -0.55, 0.83), radius 28`
  .. `ring 10 at (2320, 35, 3335) ...` (the positions of `SkydiveConfig.Rings.List`).
- "apply": `APPLIED into Map.MXLand.SkyShop`, then `CHECKS: 0 failed` over 10 lines: the kiosk 52 parts (at most 90),
  2 lights, every part on the lot, anchored / CanTouch off, smooth, no overlap, the ring data read, 10 ring models, every
  ring where the data says, nothing solid within 120 of a ring. Map.MXLand.SkyShop = 52 + 120 ring parts.
  If "nothing solid within 120" fails, it names what: look before going on (the sim checked the planned surfaces only).

## 6. JETT and LEAP OF FAITH: `66b_quests_skydive.lua` (execute_luau; any region, `_G.MX_REGION = nil`)
`return C.run("66b_quests_skydive.lua", "dry")`, then `"apply"`.
- "dry": `JETT stands at (2033.0, 420.60, 4690.0) on a sidewalk, the road 8 studs ahead`, `CHECKS: 23, 0 failed`,
  `Config would go 76157 -> 78481 bytes`, `Places ... 56412 -> 56754`, `Cast ... 25033 -> 25700` (offline on today's
  src\; a different "from" size = another session's edit of that script since: read the fingerprint lines).
- "apply": the same checks, `Config 76157 -> 78481 bytes`, `Places 56412 -> 56754 bytes`, `Cast 25033 -> 25700 bytes`.
- Read the three back to src\: `python -I "[update 2 tree\map-expansion\tools\receiver.py" <a stage folder>` (port 58763),
  POST `Config`, `Places`, `Cast` from Studio (`ScriptEditorService:GetEditorSource`), copy them into
  `src\Shared\Missions\`, `python -I build\tools\pack.py` (301 lines again; Config 78481 b, Places 56754 b, Cast 25700 b).
- `return C.run("66b_quests_skydive.lua", "check")`: `CHECKS: 22, 0 failed` and the three "identical to what stood at
  the last apply" lines.

## 7. The checks
- The sim, offline (the harness in the review's scratch folder, see `reports\V_review.md`):
  `"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe" run runsim.luau` (in that folder)
  -> first line `skydive_sim: 102 passed, 0 failed`, last line `FAILS 0`. Or in any idle Studio, edit mode, with the
  snippet in the header of `checks\skydive_sim.lua` -> `skydive_sim: 102 passed, 0 failed`.
- `return C.run("31_skyshop.lua", "check")` with `_G.MX_REGION = "sky"` (then nil) -> `CHECKS: 0 failed`.
- `build\tools\verify_all.lua` (alone, ~21 s): Studio = disk for all 301 scripts, nothing differs, nothing missing.
- Not needed: `build\map\breakables.lua` (nothing breakable added), `80_ridewalls` (the kiosk is not a building).

## 8. Release `build\PORT_LOCK.txt`; records (NOTES.md, the PUBLISH STATE bullet: not published, not played).

## Undo (in this order)
1. `C.run("66b_quests_skydive.lua", "undo")` (Config / Places / Cast back byte for byte), read the three back to src\.
2. `_G.MX_REGION = "sky"`; `C.run("31_skyshop.lua", "undo")`; `_G.MX_REGION = nil`.
3. Push the "before" set back: push_rows' 9 changed rows with `file` and `pre` swapped (file = `.../pre/src/...`,
   pre = `.../src/...`), then delete the 5 new scripts in Studio (Shared.SkydiveConfig, Shared.Skydive,
   Services.SkydiveService, Controllers.SkydiveController, UI.SkydiveHud) between two waypoints.
4. Copy `stage_skydive\pre\src\*` over `src\`, delete the 5 new files from `src\`, `pack.py` (296 lines).
A profile keeps `skydive = { chute, dives, best, hint }` (DataService keeps a field it doesn't know): a bought parachute
comes back if the change is pushed again.
