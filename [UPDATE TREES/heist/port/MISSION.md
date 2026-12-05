# MISSION: porting record (DO NOT PORT)

**DO NOT PORT ANY OF THIS TO THE LIVE GAME** (user, 2026-11-06, twice: "do NOT port to live game ever yet"). This only records what the heist copy has, for the day the user asks in their own words.

## New scripts (all ModuleScripts; files under `heist\src\`)

| DataModel path | File | What |
|---|---|---|
| `ReplicatedStorage.Shared.Missions.Config` | `src\ReplicatedStorage\Shared\Missions\Config.luau` | 15 people, 12 missions (+ `title`, `icon`), `Order`, `Hello`, every conversation, `Repeat` |
| `ReplicatedStorage.Shared.Missions.Rules` | `src\ReplicatedStorage\Shared\Missions\Rules.luau` | every number + formula: talk / pickup / ring ranges, swept segment tests, plausibility, payout, cooldown, deadline, goal |
| `ServerScriptService.Services.MissionService` | `src\ServerScriptService\Services\MissionService.luau` | anchors + prompts, MissionTalk / Accept / Quit, the 10 Hz judge, rewards, profile field, events, attributes |
| `StarterPlayer.StarterPlayerScripts.Controllers.MissionController` | `src\StarterPlayer\StarterPlayerScripts\Controllers\MissionController.luau` | tokens, rings, goal box, beacon, edge arrow, predicted pickups, MapMarkers, prompt ranges |
| `StarterPlayer.StarterPlayerScripts.UI.MissionHud` | `src\StarterPlayer\StarterPlayerScripts\UI\MissionHud.luau` | tracker card, MISSION COMPLETE / TIME'S UP / MISSION FAILED banners |

Depends on (other agents, all required lazily; missing = skipped): `Shared.Missions.Places` (WORLD), `UI.MapMarkers` + `UI.MapIcons` (MAP). TALK's TalkController calls `MissionTalk` / `MissionAccept` and reads `Config.Convos`.

## Hooks (exact text; `tools\hooks_mission.lua`, applied by `tools\hook.lua`)

1. `ReplicatedStorage.Shared.NetDefs`, after `ClaimDaily = { rate = 1, args = {} },`:
```lua
		-- missions (heist; MissionService): accept the offer a talk just made (mission id; the server re-checks range,
		-- prerequisite, cooldown) / quit the active mission (the HUD's X)
		MissionAccept = { rate = 2, args = { "string" } },
		MissionQuit = { rate = 1, args = {} },
```
2. `ReplicatedStorage.Shared.NetDefs`, before `"PedHitFx",` (ToClient list):
```lua
"Mission", -- (kind, data) missions (heist; MissionService): start / got / ring / complete / fail / quit / state
		
```
3. `ReplicatedStorage.Shared.NetDefs`, after `ClaimFreeReward = { rate = 1, args = {} },` (Functions):
```lua
		-- missions (heist; MissionService): talk to a person (npc id) -> { ok, npc, convo, offer?, reward?, time?, ... }
		-- or { ok = false, reason = "far" | "chase" | "busy" | "tutorial" }
		MissionTalk = { rate = 2, args = { "string" } },
```
4. `ServerScriptService.Services.DataService`, after `tutorial = "TutorialService",` (FIELD_OWNERS):
```lua
	missions = "MissionService", -- (heist) { done, last, best } per mission id
```

No other existing script is touched (Hud.lua, Config.newProfile, TutorialService, ChaseService: read only).

## Contract details MISSION added or fixed (DESIGN.md readers: TALK, MAP, WORLD)

- **`MissionTalk` reply, extra fields:** `first` (bool, with `offer`: first clear or repeat), `active` (mission id, with the giver's `progress` convo), `cleared` (mission id, with that mission's `done` convo), `wait` (s until a repeat, with `done` convo while on cooldown), `mission` (id, with `done = true` on arrival). `done = true` only when THIS talk completed a talk mission (its `arrive` convo).
- **What a person says, in order:** your active talk mission's target -> `arrive` (completes it, pays) · the giver of your active mission -> `progress` · the giver right after a clear (within `Rules.Done.Window` 300 s, once) -> `done` · an open mission of theirs (first clear, or a repeat off cooldown) -> `offer` · all theirs on cooldown -> `done` + `wait` · else `Hello`. Nova before `meetnova` -> `nova_hello`.
- **`MissionAccept` only works for the offer the last talk made** (within `Rules.Offer.Expire` 120 s) and re-checks range to the giver, chase / tutorial, prerequisite and cooldown. Accept fails silently (no event).
- **Events, extra fields:** `"start"` also carries `goal`, `course`, `zone`, `target`, `ring` (rings: 1), `finish` ({ cf, size }), `radius` (rings: inner + slack). `"got"` / `"ring"` carry `got` and `goal`. `"quit"` carries `replaced = true` when accepting another replaced it. `"fail"` reasons: `"time"`, `"died"`, `"missing"` (its place isn't in Places).
- **Talk anchors:** part centre = `spot.cf * CFrame.new(0, 3.5, 0)`, size 2.4 x 7 x 2.4 (Places: spot cf = the floor under the feet, so it stands from the floor to 7 up), collision group `HeistNpc` (collides with `Characters` only: not cars, riders, Default). Prompt `Talk`: `Style = Custom`, `HoldDuration 0`, `RequiresLineOfSight false`, `KeyboardKeyCode T` (E / X enter the car, C / Y call it), `GamepadKeyCode ButtonL1` (LB; was DPadRight until the coordinator's integration: the WorldMap opens on D-pad right), `ActionText "TALK"`, `ObjectText` = the name, `Exclusivity OnePerButton`, attributes `HeistTalk = true` and `Npc`. Server `MaxActivationDistance` = `Rules.Talk.Car` 24; MissionController sets it on its own client to `Rules.Talk.Foot` 10 while on foot (prompts are judged on the client). The server allows `Rules.Talk.Slack` 6 more.
- **Map markers:** course markers use the course id as the marker id (`course_firstflight`, ... = DESIGN's `course_<id>`); `target` icon = `token` / `ring` / `zone` / `target` (talk). People `npc_<id>`: `talkOffer` while a first clear is open to you, `talkDone` once all theirs are cleared, else `talk`.
- **Waypoint:** the player's map pin (the "ping") is MAP's: UI/MapPing guides to it (3D arrow + metres, world pin) and clears it on arrival (round 3; the coordinator's earlier edge-arrow branch in MissionController is gone). MissionController's edge arrow is the mission objective's only.
- **Death fails the active mission** ("died"). A car put away / called mid-mission does not (tokens count on foot: radius `Rules.Pickup.Foot` 6).
- **Profile:** `profile.missions = { done = { [id] = clears }, last = { [id] = os.time }, best = { [id] = seconds } }`; made on first use for new players (sanitizers run only on stored profiles); unknown ids kept (future missions), at most 200 per table.

## Storyline rewrite (2026-11-06, coordinator: the user's "make the story line around stealing - stealing the Tesla Roadster from the showroom running from cops/The Boss. The Boss is the one who invented the new Tesla Roadster")

- **Config** rewritten: every conversation, every Hello, mission titles and icons; ids kept. New person `boss` ("THE BOSS", Inventor, `spot_boss`, Hello `boss_hello`); roles: MARGO "Showroom Dealer", SKYE "The Boss's Assistant", NOVA "Jet Engineer". New missions `meetboss` (margo, talk -> boss, after testdrive, $1,500) and `getaway` (boss, reach `zone_home`, 50 s, $4,000, after meetboss). One linear chain through `after`, in `Config.Order`: firstflight, groceries, delivery, harbour, meetnova, cloudring, skyline, highsociety, yard, overlook, vip, testdrive, meetboss, getaway. Icons `m_firstflight` .. `m_getaway` (MAP's MapIcons). First clears total $23,900 (was $18,400), none over $20k.
- **Needs from others:** WORLD: `Places.Spots.spot_boss` (Sky Deck) and `Places.Zones.zone_home` (the Home lot); until then THE BOSS has no talk anchor and `getaway` answers fail "missing". TALK: THE BOSS's look in `Cast.People.boss` (NpcController only builds people that have a Cast row). MAP: the `m_*` icons and the `boss` person marker (MissionHud draws a stand-in by mission kind until `MapIcons.has(m_*)`).
- **New contract detail: `convo.ending`** (Config) and **`"complete"` event field `ending`** (MissionService): the getaway carries `ending = "boss_done"`, so the client could play The Boss's last lines the moment the player reaches Home (he is up on the Sky Deck). Nothing plays it yet: TALK's call (e.g. a radio call / a text card). Without it the ending is heard by talking to The Boss again.
- **MissionService:** a giver offers their first-time missions before any repeat (MARGO offers THE BOSS meeting before a repeat of her test drive). **MissionController:** `personIcon("boss")` = MapIcons `"boss"` once MAP has it; `MissionController.personIcon` exported for the sim. **MissionHud:** a mission icon MapIcons doesn't have yet falls back to the drawn icon of its kind.
- Locked givers (the mission before theirs not cleared) answer their Hello, which names who to see first, and show the plain `talk` marker (checked in the sim on the real MissionController).

## Auto-ping (2026-11-06, round 3; user's play test: "after i finished the 1st task where do i go", then "Yes, auto-ping them")

- **What:** when a mission completes and that opens the next story mission (a mission in `Config.Order` whose `after` is the one just done, not done yet), MissionController sets the ping (MAP's waypoint) to that mission's giver, at their spot (`exact = true`), so UI/MapPing's arrow / metres / world pin lead there. Works on a first clear and on a repeat that still leaves the next mission open.
- **Never over the player's own ping:** it only sets the ping when there is none, or the current one is its own (`by = "mission"`).
- **Cleared:** by MapPing's own arrival rule (40 flat), by MissionController when the player is within 45 studs flat / 30 up of that person, when that person's mission starts (talked to them), or when nothing of theirs is on offer any more (done another way). If the player puts down their own ping, MissionController forgets its own.
- **Nothing:** after GETAWAY (nothing after it), after a repeat when the next mission is already done, when the player already stands by the next giver (THE ENGINEER ends at NOVA, who gives CLOUD RINGS; THE BOSS meeting ends at THE BOSS, who gives GETAWAY), or when the giver's spot isn't in Places.
- **MapMarkers (MAP's file), small API addition:** `setWaypoint(pos, exact, by)` (third argument optional: nil = the player, a tag = set by the game; stored on the marker, part of the "changed" test) and `waypointBy() -> string?`. WorldMap's two-argument calls are unchanged (= the player's).
- **Files:** `UI/MapMarkers` (above), `Controllers/MissionController` (the auto-ping block after `refreshTarget`; `"complete"` counts the mission done locally before the server's `"state"`; `checkAutoPing` in the 0.5 s loop; test hooks `autoPingState`, `autoPingCheck`). Server unchanged.

## Falls off a sky run + CLOUD RINGS full jets (2026-11-06, round 4; user's play test: "for the platform after the scientist up is way too hard -> the rings too if you fall off it should teleport you back too")

- **Places contract read (WORLD writes it):** `Places.Courses[id].pads` (CLOUD RINGS, SKYLINE) and `Places.Climbs[id] = { missions = { ids }, pads }` (`climb_nova` = THE ENGINEER, meetnova). A pad = `{ cf = top centre (Y = the top, LookVector = the way on), size = Vector3(w, 0, l) }`, in order (first = the start pad / the ground the climb starts from, last = the end pad). Missing or empty = no respawn on that run; bad entries are skipped (`cleanPads`).
- **The rule (Rules.Fall: Drop 20, Margin 4, Ground 6, GroundDrop 6, Pad 2, Stand 6, Leash 300, FadeOut 0.25, Hold 0.12, FadeIn 0.45, Cooldown 1.5, Retry 0.4):**
  - Standing on a pad = over its footprint (+2 each side), 0..6 above its top (car centre or root). The checkpoint = the furthest pad stood on this run; it only moves forward.
  - **Nothing until the first pad is stood on** (accepting SKYLINE in the park never sends anyone to the roof); **a climb's first pad (the ground) doesn't count**, so walking round the plaza never respawns. (The coordinator's brief said "before any, the first pad": changed so nobody is pulled onto a run they haven't started.)
  - Fallen = more than 20 under both the checkpoint's top and the objective's bottom (rings: the lower of the next ring and the last one passed, centre - (radius + 2 slack) - 4; tokens: the lower of the first not got and the last got, centre - 4; then the finish box's bottom; a climb: the checkpoint only), or within 6 studs over something that isn't one of the run's own pads at least 6 under both (a roof, terrain, water). Only within 300 flat studs of the run's pads / objectives / a climb's target.
  - Never while cuffed, the `Arrest` attribute is set or ArrestService:isArresting, at a person's spot at their level (a talk), or as a passenger (only the player's own car is moved).
  - Then Net "Mission" "fall" `{ id, phase = "out", checkpoint }` (MissionHud fades to black, 0.25 s), after 0.3 s the car goes on the pad with `VehicleService:teleport(player, ground, true)` (standing still, facing on, level), or the character with PivotTo (on foot), then `{ id, phase = "in", placed }` (it holds 0.12 s and fades back, 0.45 s; the client fades back by itself 2.5 s after an "out" with no "in"). Tokens / rings got stay got, the clock runs on. 1.5 s before another respawn can start.
  - **Never home:** VehicleService:teleport sends a blocked target to a Home stall, so the pad spot is checked first with `VehicleService.blockedAt` (centre, then a quarter of the pad in each way); all blocked = no teleport (left where they are, faded back). A refused teleport (the car mid-move: TeleportSeq didn't change) is tried once more after 0.4 s. `allowCovered = true`, so a pad under something is never refused for cover. (Small race left: blocked between our check and teleport's own, a few ms.)
- **CLOUD RINGS:** `Config.Missions.cloudring.time` 80 -> **120**, new field `fullJets = true` (Config header documents it): MissionService sets player attribute `TutorialFly` = true while it's active (DriveController and VehicleService skip the FLY drain while it's set; both checks confirmed in the heist copy), sets it again each judge tick if anything cleared it, and clears it on complete / fail (time, died) / quit / replaced / leave (`setJets`; not while TutorialActive, whose own FLY step owns it). TutorialService only clears it in its own tutorial steps / its 120 s timer after its own FLY step, never during a mission (nobody can talk to anyone in the tutorial). New NOVA line (end of `nova_offer`): "I topped up your jets. Up there they won't run dry!".
- **Files:** `Missions/Rules` (`Rules.Fall`, `onPad`, `onPadTop`, `fallLine`, `padGround`), `Missions/Config` (above), `Services/MissionService` (`cleanPads`, `Places.Climbs`, Active `pads / padFrom / cp / falling / fallReady / climbTarget`, `fallCheck`, `respawn`, `placeCar`, `placeChar`, `setJets`; `MissionService.debug` also gives `cp`, `pads`, `falling`, `jets`; `MissionService.debugFalls`), `Controllers/MissionController` (`"fall"` passed on through `changed`), `UI/MissionHud` (the fade: ScreenGui `MissionFade`, DisplayOrder 95, IgnoreGuiInset, ScreenInsets None; `MissionHud.debugFade()`). No new remote (the existing "Mission" event), no hooks.
- **Arming (accepted by the coordinator):** nothing happens until a pad is stood on: on a course its first pad (the start pad: NOVA's platform N, I's roof), on a climb its second (the first is the ground it starts from).
- **FlyFloor (round 4, part 2; WORLD: above MaxHeight 60 over the ground the jets only hover, so on these runs a car could only gain height over a pad):** MissionService sets player attribute `FlyFloor` (a world Y) = the checkpoint pad's top while the run is armed and the player is within its area (the same 300 flat studs as the respawn); nil when not armed, outside the area, and on complete / fail (time, died) / quit / replaced / leave; never for a mission without pads. Written only when it changes (`setFloor`). `MissionService.debug` gives `floor`.
- **Arcade hook** (two entries in `tools\hooks_mission.lua`, applied with `tools\hook.lua`; on the client only, `Players.LocalPlayer` is nil on the server so nothing is read there):
  1. after `local Arcade = {}` in `ReplicatedStorage.Shared.AChassis.Arcade`:
```lua
-- heist (MISSION): MissionService's player attribute FlyFloor (a world Y: the checkpoint pad's top on a sky run
-- with pads). While it is a number, FLY's hover rule measures the height above it too, so the jets climb over the
-- gap to the next pad; nil = the old rule. Cached: read only when the attribute changes.
local heistFlyFloor: number? = nil
do
	local lp = Players.LocalPlayer
	if lp then
		local function readFloor()
			local v = lp:GetAttribute("FlyFloor")
			heistFlyFloor = if type(v) == "number" then v else nil
		end
		readFloor()
		lp:GetAttributeChangedSignal("FlyFloor"):Connect(readFloor)
	end
end
```
  2. in the FLY lift block, the line `if a.height > F.MaxHeight or cf.Position.Y > top then` replaced by:
```lua
		local hoverH = if heistFlyFloor
			then math.min(a.height, math.max(0, cf.Position.Y - (a.tune.Rig.ChassisY or 2) - heistFlyFloor))
			else a.height -- (heist: the FLY floor)
		if hoverH > F.MaxHeight or cf.Position.Y > top then
```
  `a.height` itself is untouched (everything else reads it as before). Nil FlyFloor = `hoverH = a.height`, the old rule exactly.

## Chase quests, the pier quests later, the quest's ping (2026-11-06, round 5)

User: "add chases like ones in admin abuse + garage local game ... for cop timers dont use default ones use the ones in the local file i gave you and adjust for that", "during this chase dont have a +$ hud and also, put the escape centered and the police during this time will be under the right side map for mobile since thats the only one being moved", "for the pier quests anyways put them as a later quest since its kind of hard to get to", "for first quest add a ping to the first diamond you need to collect", "ALso ping where the player needs to go for all of these quests and then obviously remove the pin if the quest timer runs out".

New scripts: `ReplicatedStorage.Shared.Missions.ChaseRules` (`src\ReplicatedStorage\Shared\Missions\ChaseRules.luau`), `StarterPlayer.StarterPlayerScripts.UI.MissionChaseBar` (`src\StarterPlayer\StarterPlayerScripts\UI\MissionChaseBar.luau`). Changed: Missions Config / Rules, MissionService, MissionController, MissionHud.

Hooks #7-#18 in `tools\hooks_mission.lua` (exact text there; markers in brackets):
- ChaseService #7 after `st.d = CC.weakened(st.d, share)`: the override at a chase's start (also `name = st.name`, `st.firstChase`, `st.ease = nil`) ["a chase quest's own cops, MissionService.chaseOverride"].
- ChaseService #8 before `local level = CC.level(d, seconds - (st.levelBase or 0))`: the override as the stage moves on ["a chase quest's stage moves on"].
- ChaseService #9 before `local st = stateOf(player)` + `if st.mode == mode and not fromProfile then` in setMode: another mode changes nothing, NO POLICE ends it (`endChase`) ["a chase quest's chase holds its own rules"].
- ChaseService #10 the Busted event gets `mission = d.MissionChase` ["mission = d.MissionChase"].
- BustedScreen #11 the two money lines only `if not evt.mission` ["a chase quest's catch shows no money lines"].
- Hud #12 stepAir `local air = ... and not MissionChase` ; #13 popup returns for $ / x amounts while MissionChase ; #14 no Income pops over EARNED ; #15 EARNED row hidden ; #16 the caught bar 8 px under `MissionBarBottom` ; #17 new `Hud:missionPolice(on)` before `function Hud:step` ; #18 its call before `if self.topRight then` (phones, MissionChase, not HIDE HUD).
- Player attributes: MissionChase, MissionChaseKind, MissionCount, MissionNeed, MissionFrom, MissionStage (server), MissionBarBottom (client). Net "Mission" "arrived" { id, target }.
- Heist facts the port must re-check: main's ChaseService has the gentle first chase (`FirstChase`) the heist copy lacks; main's PullOver has RunTime / DoorWait (here Hold is the whole pull-out time: ChaseRules' "adjust" would differ there).
- Config.Order (16): firstflight, groceries, meetnova, cloudring, skyline, delivery, harbour, highsociety, yard, losethem, overlook, vip, keyrun, testdrive, meetboss, getaway.
- The quest's ping: MissionController `questPing` / `clearQuestPing` / `arrowFor` (MapMarkers.setWaypoint(pos, true, "quest")).
- Ring checkpoints (Places v6 `after` on F1 = 3, F2 = 6): MissionService `fallCheck` also moves the checkpoint to the furthest pad whose `after` (>= 1) is at or under the rings passed, once the run is armed; `cleanPads` keeps `after`.
- Hud hook #16 (after #15): `ui:_put(self.fineRow, "Visible", chase and not (player and player:GetAttribute("MissionChase") == true))` ["a chase quest has no FINE either"]; the hooks after it renumber by one (the caught bar #17, missionPolice #18 / #19).
- Any-order falls (FIRST FLIGHT, HARBOUR HOPS, CRUSHER): Rules.Fall `AnyOrder`, `WaterCooldown`, `WaterProbe`; MissionService `Active.padOrder`, `cleanPads` keeps `ground`, `cleanPlaces` passes a course's `padOrder`, `makeActive` sets it, `objectiveBottom(a, pos)` (nearest not-got token on a "last" run), `rayDown` / `cellWet` / `inWater` (terrain water: a ray down + two voxel cells), `fallCheck` (last-pad rule, ground pads don't arm, the water fall first), `MissionService.debugWater` (tests). Main's CarPhysics.inWater uses the same cell test.

## Round 6 (2026-11-06): one conversation, quest card under the map, first-only course ping
- MissionService: `offerFor`, MissionTalk `next` on arrive / thanks, `complete(..., here)`, chained offers' `extra` expiry, start message `pingAt` (Places `approach`), cleanPlaces keeps `approach`, Climb leash for a DELIVER to a person.
- Rules: `Offer.Chained`, `multiPing`. Config: three arrive lines, Juno's SKYLINE lines.
- MissionController: `pingSpent`, `pingAt`, auto-ping skips `here`. MissionHud: placement under the minimap (`debugHudRoot`, `debugTrail` test hooks).
- Tools: `tools/tracker_check.lua` (new), mission_sim sections 18 / 19 / 21.
- Round 6b: `Rules.Offer.Chained`; MissionService roof pads (`roof` kept by cleanPads, `roofPartsFor`, `onIt` in fallCheck, the ground rule skips a roof pad's part; Active `hasRoof` / `roofParts` / `roofCount`; debug `roofs`).
