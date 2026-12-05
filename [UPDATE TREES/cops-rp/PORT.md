# COPS RP: what a port would take (a record only)

**Not a plan.** The user's rule for every `[UPDATE TREES` copy: never port into the main Studio, main `src\` or the live game
until they say so in their own words. This file only records what the COPS RP work touches, for that day.

## Files (28; `pushed\` = what the COPS RP Studio holds, `pre\` = the copy before, which was main `src\` on 2026-11-06 ~10:0xZ)
New (copy as they are):
- `ReplicatedStorage/Shared/CopsConfig.lua` (every number: roles, PLAYER CHASE, arrest bar, bounty, ARREST SPEED, the cop price, the pick scene)
- `ReplicatedStorage/Shared/CopCarBody.lua` (the police car a cop drives: PoliceCar's body + effect anchors, kit, nozzles, eye)
- `ReplicatedStorage/Shared/RoleScene.lua` (the pick screen's night scene at the Police HQ)
- `ServerScriptService/Services/CopsService.lua`
- `StarterPlayer/StarterPlayerScripts/Controllers/CopsController.lua`
- `StarterPlayer/StarterPlayerScripts/UI/RolePick.lua`
- `StarterPlayer/StarterPlayerScripts/UI/CopsHud.lua`
- `StarterPlayer/StarterPlayerScripts/Controllers/ThiefBotController.lua` (Studio's practice thief: drives a bot thief's car by itself; does
  nothing outside Studio or without the Workspace attribute TestThiefBot. Leave it out of a port unless the user wants the practice thief)
(The first build's `Shared/CopLightBar` and `Controllers/CopCarController` were deleted in the second round: `retired\2026-11-06-roadster-lightbar\`.)

Edited (main has moved on since: **merge the hunks, never copy the whole file**; every hunk is marked "COPS RP"):
- `Shared/ChaseConfig` (Difficulty.Player from CopsConfig with NORMAL's Earn x PayShare, playerPhase(mode), at the end)
- `Shared/NetDefs` (PickRole, CopUpgrade "Arrest" / "Role", ToClient Cops)
- `Shared/ProgressConfig` (Icons copBadge, thiefMask, playerChase, arrestSpeed: the four uploaded ids)
- `Shared/DayNightConfig` (Overrides.RolePick: the night look for the pick scene)
- `Shared/Showroom` (setCop: the police car on the turntable for cops; `_vis` / `_place` / `destroy` aware of it)
- `Services/ChaseService` (chased() skips a PlayerChase whose AI police are away, allowMode guards, playerPhase / playerAI and the
  PlayerChase branch in tick, ChaseStars, NO POLICE refused while CopBar is set, no tutorial flag for PlayerChase; requires CopsConfig)
- `Services/DataService` (FIELD_OWNERS `cop`)
- `Services/VehicleService` (toRoad refused while CopBar is set)
- `Controllers/MenuController` (PLAY: fade, the lobby song and showcase stop, RolePick; BACK: showMenu; RolePick.prepare in showMenu;
  refreshShowroomCar asks Showroom:setCop)
- `Controllers/TutorialController` (waits for the role; cops skip police / incar / claim)
- `Controllers/CarVisualController` (a CopCar car is the police car: built, placed every frame, wheels / light bar / steering wheel;
  rebuilt on a role change)
- `Controllers/ExhaustFxController` (the police car's nozzles, side-jet spot, cabin)
- `Controllers/CosmeticFxController` (the police car: only GLOW / TRAIL, by its own kit)
- `Controllers/CameraController` (the police car's first-person eye)
- `UI/Hud` (PLAYER CHASE in the picker with NO FINE, POLICE hidden for cops, CopBar in the caught bar, ChaseStars on the chase panel,
  the call / PlayerPhase / CopTakeover banners)
- `UI/Garage` (ARREST SPEED card for cops; cops' tabs: no WING, PAINT, RIMS, DOORS, TINT, CABIN; the ROLE tab for both sides)
- `UI/ItemVisual` (the police car in a cop's whole-car views, its kit and nozzles)
- `UI/Minimap` (ping circles, cop / thief dots)
- `UI/RoadButton` (hidden while CopBar is set)
- `UI/ShopIcons` (drawn stand-ins for the 4 icons)

## Data
- New profile field `profile.cop = { arrest = 0..5, owned = bool }` (CopsService's sanitizer; DataService FIELD_OWNERS `cop = "CopsService"`).
  Old profiles: missing = level 0, not owned. The store name never changes.
- Teams `Police` / `Thieves` are made by CopsService at Init (AutoAssignable off).

## Assets
The four icons on North & Co. Games (NC_TRC_Icon_Badge 92968321697196, _Mask 105430296356738, _Siren 121006029365328,
_Cuffs 97869089213555). The police car is the existing `ReplicatedStorage.RoadsterAssets.PoliceCar` (the AI police's asset).

## Putting it together with the heist copy (`[UPDATE TREES\heist\`)
The user's rule (2026-11-06): "make it so if you are a cop you cant do the heist quests", "quests in this version are in there and you can
do but not the lore gameplay quests", "storymode thats what i mean". So with both in one game: a cop (player attribute Role "Cop",
CopsService:isCop) can do the normal quests (daily slots, starter, career) but not the story mode: the heist's missions (its talk prompts /
mission givers and the mission steps) refuse a cop or don't show for one. What happens to a mission already under way when a thief turns
cop isn't decided: ask the user on that day. Neither copy has the other's code, so this is only written down (here, SPEC.md, CLAUDE.md).

## Checks to run again on that day
- `tools\cops_sim.lua` against the merged files (0 fails expected), compile, Studio = disk.
- The main game's own sims (`build\tools\police_sim.lua`) with the ChaseService hunks in: the AI modes must be unchanged.
- The garage / shop / lobby with Role nil (thieves and everyone before a pick) must look exactly as before.
