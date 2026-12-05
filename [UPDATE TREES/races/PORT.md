# RACES: port notes

## PORTED into the main place, 2026-11-06 ~16:10-16:2xZ (races session; user: "port changes to live game Tesla Roadster Chase")
Done while holding `build\PORT_LOCK.txt` (four sessions ported at once: Admin Abuse, then heist, then races, then the crews /
codes copy). Nothing saved or published by me: the user publishes.
- **Scripts:** a three-way merge per file (base = `pre\`, races = `src\`, main = main's `src\` after the Admin Abuse and heist
  ports; scratch tools `merge.py` / `resolve.py` in the races session's scratchpad): 9 merged (NetDefs, ProgressConfig,
  ChaseService, CameraController, CarVisualController, DriveController, PoliceController, TrafficController, Hud: the only
  conflicts were lines both sides added side by side, kept both), 7 taken whole (main = `pre\`: CharacterService,
  VehicleService, DailyButton, PanelHost, RoadButton, SettingsPanel, ShopIcons), 40 new. Main layout: `src\Shared\Race\`
  (+ `TrackKit\`, `Tracks\`), `src\Server\Lib\Race*.lua`, `src\Server\Services\RaceService.lua`, `src\Client\...`;
  `build\tools\pack.py` MAP rows Shared/Race, Shared/Race/TrackKit, Shared/Race/Tracks; DataService FIELD_OWNERS
  `raceBest`, `raceFarm` = "RaceService". Backups of main's files before: `backups\2026-11-06-races-port\pre\`.
- **Push:** `tools\port_main_push.lua` (compare-and-swap against that backup, refuses any place but the main one): 59
  scripts, 59 read back; main Studio = disk 220 / 220, 0 strays, 220 compile.
- **Races x heist (new rules, both systems meet for the first time):** `Lib/RaceSchedule.busy` answers "quest" while
  the player attribute MissionId is set (no race joined, started, invited into or taken into on a quest: its falls,
  FlyFloor and endless jets must never run in a race), `RaceUIConfig.JoinNo.quest` "FINISH YOUR QUEST FIRST";
  MissionService.talkCheck refuses ("busy") and TalkController hides TALK while RaceState is set (lobby or race).
- **Map:** the stunt spots pass ran in main (`build\map\stuntspots.lua`, the main copy of `tools\stuntspots.lua`): building
  A out, the two viaduct bents and the yard pole moved, the 5 route boxes clear. Main's map then = races.rbxl's map plus
  heist's parts (`Map.Missions`, room walls in Coast / Suburbs / Venue).
- **Checks in main:** `tools\city_validate.lua` 0 FAIL on all 7 ground routes (the same warning counts as races.rbxl);
  `tools\heist_overlap.lua` (races.rbxl + main's heist boxes): the 15 tracks' parts and route lines clear of every collidable
  heist part. First run: CityIndustry 1 FAIL = heist's BIG RAY workbench (`Missions.spot_yard`, (-434, 4, -900)) on the
  z -900 lane into the yard loop; the heist session moved BIG RAY to (-488, 0.36, -936) and his bench behind him (under
  this port's lock), then both checks passed. `tools\server_race_sim.lua` 368 / 0 (races.rbxl, with the quest rule).
- **Lock released** after that; the crews / codes port goes next (`PORT_HANDOFF_CREWS.md`).
- **After the port (~17:31Z, under the lock again):** `UI/RaceAlerts`, the NEXT RACE heads-up card without its drop shadow
  (user: "dont make the top next race drop shadow ed"; invites keep theirs), into main by `tools\port_main_push.lua`
  (`pre` = `backups\2026-11-06-next-race-shadow\pre`); main Studio = disk 229 / 229, 229 compile, 0 strays. races.rbxl's
  Studio had closed unsaved at ~17:17Z (`notes\main.md`, last section), so only its `src\` has the change.

(Below: the notes written before the port, each part's hunks.)

## hud (HUD second column CREW / RACES / REWARD)
Changed scripts (whole files, from `src\`; started from `pre\`, which differs from the project's `src\Hud.lua`):
- `StarterPlayer/StarterPlayerScripts/UI/Hud` : buildMeta rebuilt (one cell builder, Side = Col1 + Col2), layoutSide()
  without its grid argument, new col2Shown / sideWidth / flowSide / stepCol2 / cellDot, `self:stepCol2()` called in
  Hud:step right after the side-column tween block, getElement crew / races / reward, PanelHost.adopt extra gets
  { Crew, Races, Reward } first. Removed: hasDailyCell, dailyCellShown, the tablet 2 x 2 grid, sideGrid, sideIsGrid.
- `StarterPlayer/StarterPlayerScripts/UI/DailyButton` : retired (Start no-op, state() = { mounted = false }).
- `StarterPlayer/StarterPlayerScripts/UI/ShopIcons` : DRAW.races (start-light tree), DRAW.crew (three people).
Depends on: `UI/PanelHost` MODULE.Races (ui agent) for the RACES press; `ReplicatedStorage.RaceState` NextAt and the
player attributes RaceInvites / RaceState (server agent); `ProgressConfig.Settings.races` (main). Art: `ProgressConfig.Icons.races`
/ `.crew` (main, Astra images) are what the HUD shows; DRAW.races / DRAW.crew are only the fallback.
On a port, diff the live `src\` Hud.lua against `pre\` first: 6 scripts of this copy differ from the project's src (SPEC).

## server (races: schedule, lobbies, referee, rewards)
New scripts (whole files from `src\`, ModuleScripts):
- `ReplicatedStorage/Shared/Race/RaceConfig`
- `ServerScriptService/Services/RaceService` (booted by Bootstrap)
- `ServerScriptService/Lib/RaceSchedule`, `Lib/RaceLobby`, `Lib/RaceFlow`, `Lib/RaceReferee`, `Lib/RaceRig` (not booted)
Changed scripts (started from `pre\`; on a port, merge these hunks into the live files, never copy whole files):
- `ReplicatedStorage/Shared/NetDefs`: ToServer RaceCreate {string} 1, RaceInvite {number} 4, RaceReply {string, boolean} 2,
  RaceStart {} 1, RaceLeave {} 1, RaceSkip {} 1, RaceRespawn {} 0.5; ToClient "Race".
- `ServerScriptService/Services/ChaseService`: `local raceHeld` table; `ChaseService:raceHold(player, on)` (new function before
  stepIncome); `startChase` refuses while raceHeld; `setMode` stores the pick in raceHeld while racing (after the Unlock check);
  PlayerRemoving clears raceHeld; header API line.
- `ServerScriptService/Services/VehicleService`: `raceHandles(player, why)` (lazy RaceService:onCarEvent); CarState field `held`;
  `spawn(..., exact)`; `teleport(player, ground, allowCovered, opts)` returns boolean, opts.exact skips the spawn guard,
  opts.hold keeps the rig anchored (st.held, st.moving stays true); new `release(player)`, `stopAbilities(player)`; resetCar /
  toRoad call raceHandles first ("reset" / "road"); onAbility refuses Fly / FlyBoost down with car attribute RaceNoFly; sanity loop:
  "destroyed" before the fresh-car spawn, "bounds" / "fall" before returnToRoad (bounds handled = the rest of the checks still
  run), "water" before returnToRoad.
- `ServerScriptService/Services/CharacterService`: `racing(player)` (lazy RaceService:isRacing); onExit, onRide (self or the
  car's owner racing), callable, despawnable refuse while racing; watchCharacter asks RaceService:onCharacter before spawning /
  placing beside the car; header paragraph.
Profile: new field `raceFarm = { n, t }` (custom-race repeat count), sanitized by RaceService (owner "RaceService"); optional:
add `raceFarm = "RaceService"` to DataService FIELD_OWNERS.
Collision group "RaceCars" (registered at the first race). Studio-only `ServerStorage.RaceDebug` BindableFunction.
Depends on: sky's `Shared/Race/RaceTracks` + `TrackKit` (nothing scheduled without them), ui's client (TrafficController /
PoliceController skip hits while my car has RaceGhost; RaceSkip on "soon" in Menu / Intro / Garage). Notes: `notes\server.md`.

## ui (races: RACES panel, invites, RACE IN, lights, race HUD, results)
New scripts (whole files from `src\`, ModuleScripts; the UI / Controllers ones are booted by the client Bootstrap):
- `ReplicatedStorage/Shared/Race/RaceUIConfig`
- `StarterPlayer/StarterPlayerScripts/Controllers/RaceController`
- `StarterPlayer/StarterPlayerScripts/UI/RaceKit`, `UI/RaceAlerts`, `UI/RaceMoments`, `UI/RaceHud`, `UI/RacesPanel`
Changed scripts (started from `pre\`; on a port, merge these hunks into the live files, never copy whole files):
- `UI/PanelHost`: `MODULE` gets `Races = "RacesPanel"` (+ its comment line).
- `Controllers/DriveController` stepMeters: after `local want = held and allowed and c ~= nil and not m.blocked`, an `if name == "Fly"
  and c and c.model:GetAttribute("RaceNoFly") == true then want = false; flyTap = false end` block (no FLY, no FLY jump / flip).
- `Controllers/TrafficController` checkContacts: after the over-flip check, `if car and car:GetAttribute("RaceGhost") == true then
  car = nil end` (no traffic contacts while ghosted; traffic is client-only).
- `Controllers/PoliceController` the per-frame loop: `local raceGhost = myCar ~= nil and myCar:GetAttribute("RaceGhost") ~= nil`
  after `local myCar = ...`, and the cop-hit branch reads `if ch and mine and myCar and not raceGhost then` (ram / block / air hit /
  pass / hit check off while ghosted).
- `UI/RoadButton.press`: while `RaceState` is "Racing" or "Grid" it sends `RaceRespawn` instead of `ToRoad`.
Depends on: server's "Race" remote + attributes + `ReplicatedStorage.RaceState` (SPEC 4.4), sky's `RaceTracks` + `TrackKit.resolve`
(read in a thread; 0 tracks = empty states), hud's RACES button calling `PanelHost.open("Races")` and its `Hud.leftCol` /
`Hud.centreTop` (where the race readout / the alerts sit). No race icons (redesign 2026-11-06): every track is shown by its
screenshot, ONE atlas image, `RaceUIConfig.TrackShots.atlas` = rbxassetid://135683232126692 (North & Co.; "" = dark SKY / GROUND gradients; layout in
`notes\ui.md` "TrackShots contract"), the buttons are `UI/MenuKit`'s pearl / smoked art. Server message "fade" (main's
`Controllers/RaceFadeController`) replaces the respawn flash. Sounds: library / Roblox ids in RaceUIConfig.Sounds (loaded and levelled in Studio). Notes:
`notes\ui.md`.

## sky (TrackKit, the 8 sky tracks, race feature effects)
New scripts only (whole files from `src\`; all ModuleScripts; nothing in an existing script changes, AChassis/Arcade
untouched):
- `ReplicatedStorage/Shared/Race/TrackKit` + its children `TrackKit/Geo`, `TrackKit/Spine`, `TrackKit/Catch`,
  `TrackKit/Pieces` (children are ModuleScripts parented UNDER the TrackKit ModuleScript): resolve / build / destroy,
  inGate / crossedGate / inCatch.
- `ReplicatedStorage/Shared/Race/FeatureConfig` (requires `Shared/DriveConfig` and `Shared/AChassis/Tune`).
- `ReplicatedStorage/Shared/Race/RaceTracks` (requires every ModuleScript under `Race/Tracks`).
- `ReplicatedStorage/Shared/Race/Tracks/SkyLoop`, `SkyHalo`, `SkySpiral`, `SkyForge`, `SkySwitchback`, `SkyCoaster`,
  `SkyLeap`, `SkyStratos` (data; all 8 are circuits: SkySpiral and SkyCoaster became 2-lap circuits on 2026-11-06;
  road.pads are baked: after changing a road, re-run `tools\sky_bake.lua` + `tools\sky_bake.py`).
- `StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController` (booted by the client Bootstrap; uses
  `DriveController.getCar()` / `.sim()` and the car's `#Weight` / `ArcadeAttach` from AChassis/Build).
Depends on: MaterialVariants DP Asphalt / DP Tunnel / DP Wall / DP Barrier / Concrete 1 / Fine Particles Concrete
(already in the live MaterialService); sound 9126229255 (already used by the intro); the SoundGroup RoadsterSfx
(SettingsController). Tags it creates on track parts: RaceTrack, RaceHoop, RaceBoost, RaceFloat, Stick, Ramp.
On a port: the server agent's RaceService builds / destroys the tracks (TrackKit.build into workspace.Races); nothing of
mine is placed in the map. The live Map's WorldMin / WorldMax must stay as in races.rbxl (tracks sit inside it).

## city (the 7 ground race tracks)
New scripts only (whole files from `src\`, all ModuleScripts of pure data; nothing in an existing script changes):
- `ReplicatedStorage/Shared/Race/Tracks/CityDowntown`, `CityRing`, `CityCoast`, `CityUptown`, `CityIndustry`,
  `CityPark`, `CityViaduct` (orders 2, 4, ..., 14; picked up by the sky agent's `RaceTracks`, built by `TrackKit`).
Depends on: `Race/TrackKit` + `Race/RaceTracks` (sky). The data is world coordinates measured on THIS map (races.rbxl's
`workspace.Map`: roads, CityStunts loops / walls / kickers / alleys, the Stunt Park, the ravine jump, the Western
Viaduct run, the beach accesses). If the live map differs where a route runs (a stunt moved, a building added, the
barriers changed), re-run before porting: `tools\city_recv.py` (background), `python -I tools\city_design.py probe`,
`tools\city_probe.lua` in Studio, `python -I tools\city_design.py write`, then `tools\city_validate.lua` (0 FAIL
expected) and push. No map edits: every feature (hoops, float zones, boost pads, COAST's beach exit ramp) is built by
TrackKit only while a race on that track runs. Notes: `notes\city.md`.

## map: stunt spots pass (main session, 2026-11-06; in races.rbxl only)
Three map changes in races.rbxl's `workspace.Map`, made by `tools\stuntspots.lua`, as the user approved them ("Remove
building A", "Move both pier sets", "Move the yard pole"; the two extra beach openings were NOT approved). They come from
the city agent's "Map facts found" (`notes\city.md`); no race route depended on the old spots.
- Downtown building "A" with its box at (-360.7, -414.4) (one of 8 models named A): stood on the warehouse up-ramp's
  run-up -> `ServerStorage.StuntSpotsRemoved` (its RideWall tag off while it's there).
- `Map.Roads.Coast.Coast` bents (2 columns 6 x 28 x 6 + a 56-stud cap) at z 852 and z 1252: stood on the ViaductRun
  causeway diagonals -> z 814 and z 1290 (3.8-4.4 studs off the causeway's edge); the columns reach 0.8 below the ground.
- `Map.Forest.PowerLines` PowerPole at (-494, -650), 9 studs inside the yard's west gate (z -655.5..-624.5) -> z -660,
  4.5 studs behind the barrier's end; its `Base` attribute moved with it, its wire Beams follow its attachments.
On a port (only when the user says so): run the same script in the main Studio in edit mode. Its guard at the bottom
refuses any place but races.rbxl: change that line for the main place first. `"dry"` (finds the pieces by size and
position, says NOT FOUND if the map differs), then `"apply"`, then `"check"` (5 route boxes clear). It belongs in
`build\map\stuntspots.lua` then, run after any map rebuild: after breakables.lua (it moves the pole's Base attribute),
before ridewalls.lua. `"undo"` puts all three back (checked once in races.rbxl: undo, apply again, same results).

## main: race ghosts (CarVisualController, 2026-11-06)
User: "for races make other player cars lower opacity -> obviously not colldible and no names over cars in this racing
mode". One existing script changed: `StarterPlayer/StarterPlayerScripts/Controllers/CarVisualController` (races copy's
version = the copy of 2026-11-05 + this change; the main game's file has changed since, e.g. WHEEL_HOLD: on a port MERGE
the hunks, never copy the whole file). Hunks: header comment; constants `GHOST_T` 0.6, `GHOST_GUI_DISTANCE`,
`RACE_GHOST_STATES`; Rec fields `ghost`, `ghostGuis`, `detailSet`; `setDetail` uses the ghost level; new `ghostOne` /
`setGhost`; build fills `detailSet` and connects the visual's DescendantAdded; `update` works out `meGhost` (my
RaceState Grid / Racing / Finished, or my car's RaceGhost) and ghosts every other car while I race and any RaceGhost car
for everyone; the nameplate hides on ghosts; `ghostState()` / `debugGhost(visual, on)` hooks. Collision is unchanged
(the server's RaceRig RaceCars group).

## main: off the route = fade and back (2026-11-06)
User: "for races as soon as someone veers off of path either by falling or driving somewhere else have the players screen
fade black and fade back to correct position". Races-copy files only (nothing of the main game's own scripts changes):
- `ReplicatedStorage/Shared/Race/RoutePaths` (NEW, generated by `tools\route_paths.py` from `tools\city_paths.json`): the 7
  ground tracks' route lines. Re-run and push whenever a city route changes.
- `ReplicatedStorage/Shared/Race/RaceConfig`: `Respawn.FadeOut` / `FadeIn` / `Settle` / `MaxBlack`, new `RaceConfig.OffRoute`.
- `ServerScriptService/Lib/RaceReferee`: `route(track, kit)`, `routeCheck(route, r, pos)`, `offPath(route, r, pos, now)`.
- `ServerScriptService/Lib/RaceFlow`: `race.route`; the referee loop sends an off-route racer back (`Flow.respawn` reason
  "fall" / "off"); every respawn sends "fade" first, waits FadeOut, places the car, sends "respawn" (or just "respawn"
  with cancelled when the race moved on meanwhile).
- `StarterPlayer/StarterPlayerScripts/Controllers/RaceFadeController` (NEW): the black cover (ScreenGui DisplayOrder 95).

## server, round 2 (2026-11-06 later): missed checkpoints, fair finish times, best-time boards, two race settings, FLY everywhere
Races-copy files (all mine; documentation only, nobody ports now):
- `ServerScriptService/Lib/RaceBoard` (NEW, not booted): the best time per map. **Store: OrderedDataStore
  `"RoadsterRaceBest_v1"`, scope = the track id, key = tostring(UserId), value = ms (lower is better). NEVER RENAME it once
  live** (every map's times hang on it). Studio: `"<TestStore>_RaceBest"` with DataService's TestStore (a published place),
  else a memory board (RaceService module attribute `MockRaceBoard` = JSON { "<trackId>": { "<userId>": ms } }).
  If the user wants Roblox's own leaderboard UI for one map, that registration is per store + scope in Creator Hub.
- `ServerScriptService/Lib/RaceReferee`: `crossFrac`, `ahead`, `advance` returns `{ kind = "skip", missed, hit, lap }` and the
  finish event's `k`; `fellOff(route, r, pos)`.
- `ServerScriptService/Lib/RaceFlow`: requires RaceBoard; `Board.prefetch` in `start`; `finishRacer(..., k)` (time cut at the
  finish plane, `r.sampleAt`), `Board.submit`, "finish" adds ms / best / prev / rank / record, "results" rows add best;
  `Flow.respawn`: "skip" exempt from AutoGap, allowed in Results (not in its last second), `r.sample = nil` after placing;
  referee: skip -> respawn "skip", finished racers' sky falls (`Referee.fellOff`), runs in Results too.
- `ServerScriptService/Lib/RaceRig`: never sets RaceNoFly (FLY in every race); `r.sampleAt`.
- `ServerScriptService/Lib/RaceSchedule`: `invitesOn`, `invitesOff`. `Lib/RaceLobby`: invites by `invitesOn`; `syncInvites`
  in `Lobby.tick` (RaceInvites = false while off, pending invites withdrawn).
- `ServerScriptService/Services/RaceService`: `Net.handle("RaceBoard", ...)`, sanitizer adds `profile.raceBest`,
  `Board.init` in Start.
- `ReplicatedStorage/Shared/Race/RaceConfig`: `Referee.SkipAhead`, `RaceConfig.Board`.
- `ReplicatedStorage/Shared/NetDefs`: Functions `RaceBoard = { rate = 3, args = { "string" } }`.
- `ReplicatedStorage/Shared/ProgressConfig`: `Settings.raceInvites` (toggle, default on, icon "invite"), "raceInvites" in
  `SettingOrder` right after "races"; `Icons.invite` = 136334399732753 (NC_TRC_Icon_Invite).
- `StarterPlayer/StarterPlayerScripts/UI/SettingsPanel` (from `pre\`; merge hunks on a port): WORD races = "NEXT RACE
  NOTIFICATION", raceInvites = "RACE INVITES"; row labels TextWrapped + TextScaled under a UITextSizeConstraint (max = the
  old size, min 60 %).
- `StarterPlayer/StarterPlayerScripts/Controllers/RaceFadeController`: the "MISSED CHECKPOINT" line on a "fade" with reason "skip".
Profile: new field `raceBest = { [trackId] = ms }` (owner RaceService; on a port add `raceBest = "RaceService"` and
`raceFarm = "RaceService"` to DataService FIELD_OWNERS). Settings key `raceInvites` (old profiles: on).
Checks: `tools\skip_check.lua`, `tools\server_board_sim.lua`, `tools\server_race_sim.lua` (new scenarios finishtime, board,
finishedfall). Notes: `notes\server.md` "Round 2".

## ui, third pass (2026-11-06 later): the LEADERBOARDS screens, NEW BEST / NEW RECORD, INVITES OFF, no FLY mark, camera at the start
Documentation only: nobody ports now (user, 2026-11-06: "do NOT port to live game ever yet").
Race-only scripts (they exist only in the races copy; on a port they go in whole, from `src\`, with the rest of the ui
section above): `ReplicatedStorage/Shared/Race/RaceUIConfig`, `StarterPlayer/StarterPlayerScripts/Controllers/RaceController`,
`UI/RaceKit`, `UI/RacesPanel`, `UI/RaceMoments`, `UI/RaceHud` (RaceAlerts unchanged).
Changed live script (started from `pre\`; on a port merge these hunks into the live file, never copy the whole file: main's
copy may have moved on):
- `StarterPlayer/StarterPlayerScripts/Controllers/CameraController`: a header note; `local snap = { untilT = -math.huge,
  pending = false, calls = 0 }` after `local camMode`; in the third-person view `cam3.fov` is set straight to its target while
  `state.snap` (else the usual ease); in the render step, right after the free-look decay, the snap block (free look 0,
  `cam3.fwd` / `cam3.k` nil, roll 0, up = world up off Stick surfaces, `fpRot` nil, `zoomShown = zoom.First`, `fpPitch` from
  the chassis, then `state = table.clone(state)` with `heading = ch.CFrame.LookVector` and `snap = true`); the new
  `CameraController.snapForward(seconds)`; `debugState` gets snapping / snapLeft / snapCalls. Nothing calls it but
  RaceController ("grid" until just after GO, "go"), so the game still never steers the player's camera otherwise.
Depends on the server's round 2 above: the `RaceBoard` function (NetDefs Functions), `profile.raceBest`, the "finish" /
"results" fields, Player attribute `RaceInvites` (false = invites off), and RaceRig no longer setting RaceNoFly.
Checks: `tools\ui3_camera_check.lua`, `tools\ui3_board_check.lua`, `tools\ui_preview.lua` (new screens). Notes:
`notes\ui.md` "Third pass".


## server, round 3 (2026-11-06 later): scheduled races opt-in (RaceJoin / RaceJoined)
Merge hunks (main has its own copies of none of these races files except NetDefs / ProgressConfig):
- Lib/RaceSchedule (whole file is races-only): header, `free` / `eligible`, `joinSlot`, `unjoin`, `join`, `skip`, `sweepJoins`,
  `tick` (joins by order, "soon" joined field).
- Services/RaceService: `ctx.joins` (was `ctx.skips`), `Net.on("RaceJoin")`, RaceSkip = leave, PlayerRemoving, RaceDebug
  "soon" re-keys joins and the new "join" command.
- Shared/NetDefs: `RaceJoin = { rate = 4, args = { "boolean" } }`, RaceSkip comment, "Race" comment ("soon" joined, "joinNo").
- Shared/ProgressConfig: the `races` comment only (NEXT RACE NOTIFICATION = the heads-up only).

## ui, fourth pass (2026-11-06 later): JOIN for the scheduled races, PLACE / CHECKPOINT / TIME, the payout into the balance
Documentation only: nobody ports now (user, 2026-11-06: "do NOT port to live game ever yet").
Race-only scripts (whole files from `src\`, with the ui sections above): `ReplicatedStorage/Shared/Race/RaceUIConfig`,
`Controllers/RaceController`, `UI/RaceKit`, `UI/RacesPanel`, `UI/RaceMoments`, `UI/RaceHud`, `UI/RaceAlerts`.
Changed live script (merge hunks into the live file, never copy it whole: main's copy has moved on):
- `StarterPlayer/StarterPlayerScripts/UI/Hud`:
  - the RACES button's m:ss chip: `CYAN_DEEP`, the chip / chipText build in `buildMeta` and the chip half of `stepCol2`
    removed (`self.col2` = rewardDot, racesDot, at). Only if the RACES button exists in the live HUD by then (the hud
    section above).
  - the race winnings hold: `HOLD_EXPECT`, `HOLD_MAX`, module-level `cashHold` / `Hud.cashHold` (after `Hud.__index`);
    `Hud:cashTarget(raw, now)`, `Hud:holdCash(amount, now?)`, `Hud:heldCash()`, `Hud:releaseCash()` (before
    `Hud:moneyPop`); in `Hud:step` the cash bookkeeping (cashShown / cashSeen / cashPending / the air bar's bank) replaced by
    `local cash = self:cashTarget(num(ui.profile.cash), now)`. Nothing else calls holdCash but RaceMoments, so without races
    the balance behaves exactly as before.
Depends on the server's round 3 above (RaceJoin, RaceJoined, "soon" joined, "joinNo") and the tracks set to 1 lap.
Checks: `tools\ui3_join_check.lua`, `tools\ui3_board_check.lua`, `tools\ui_preview.lua`. Notes: `notes\ui.md` "Fourth pass".

## tracks2 (2026-11-06 later): tracks sit in the map, big rings that boost, boost effects, no catch pads, 1 lap
Documentation only (nobody ports now: user, "do NOT port to live game ever yet"). Whole files from `src\` (no hooks in
anyone else's scripts):
- `ReplicatedStorage/Shared/Race/TrackKit`: `R.closed` (a circuit = `track.closed` / `road.closed` / laps > 1) gets ONE
  start / finish arch at the last checkpoint whatever the laps; a sprint keeps finish + start arches; no catch pads built
  (`R.catch` empty on sky tracks, `R.killY` = the lowest road - FeatureConfig.SkyKillBelow); `allowFly` defaults true; a
  checkpoint's `arch` (w, x, h, base, yl, yr, none; r / cy on Hoop-style gates) and a Hoop / Float's `floor` pass through.
- `TrackKit/Pieces`: rings drawn above `floor` only, a big ring gets more segments, the minimum radius 6; gates draw
  `arch` (each pylon from its own foot yl / yr); Hoop-style gates draw `arch.r` / `arch.cy`; the start / finish arch takes
  pylon feet; float posts reach `floor`.
- `ReplicatedStorage/Shared/Race/FeatureConfig`: Hoop / Boost pushes (+60 over 0.5 s, cap TopSpeed x 1.85), `Effects`
  (the two sounds, FOV kick, lines, glow, trail, flash), Gate.Height 60 (the drawn arch ArchHeight 24), SkyKillBelow 100.
- `StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController`: the boost effects (own car only; a ScreenGui
  "RaceBoostFx" DisplayOrder 40, a render step "RaceBoostFov" at Camera + 5, Trails on attachments `#RaceTrail0/1` on the
  chassis, Sounds "RaceBoost" in SoundService through RoadsterSfx).
- `ReplicatedStorage/Shared/Race/Tracks/*` (all 15: laps 1, allowFly true; the 7 City* regenerated: grids on the road,
  gates centred and fitted, air jump gates, road / wall / air rings, `closed = true`; the 8 Sky*: `road.closed = true`) and
  `ReplicatedStorage/Shared/Race/RoutePaths` (regenerated from tools/city_paths.json by tools/route_paths.py).
Depends on: sounds 123796710194563 ("Whoosh Swinging Sound") and 138976303209671 ("petal_get"), the user's picks, both
public; the SoundGroup RoadsterSfx; CameraController writing the FOV at Camera + 1 every frame (the kick adds on top).
On a port the City* data is measured on races.rbxl's map (building A removed, the viaduct bents and the yard pole moved:
"map: stunt spots pass" above): re-run the city pipeline against the live map first (notes\city.md "tracks2 pass").
Server (races-server): grids are on the route line now (no verge special case needed), killY is the lowest road - 100 on
sky tracks, every race is 1 lap and allows FLY.

## main, round 4 (2026-11-06 later): small fixes (details: notes\main.md "Round 4")
- `ServerScriptService/Lib/RaceReferee` `advance`: the finish never counts in front of the finish plane (`early`).
- `StarterPlayer/StarterPlayerScripts/UI/RaceHud` + `ReplicatedStorage/Shared/Race/RaceUIConfig` (`Size.markerOverArch`):
  the checkpoint marker over the drawn arch / hoop. RaceHud now also requires Shared/Race/FeatureConfig.
- `UI/RaceKit` `detailLine`: no "1 LAP". `UI/RacesPanel` hub order INVITE TO RACE / NEXT RACE IN / LEADERBOARDS.
- `UI/SettingsPanel` (a live file: merge the WORD line) "RACE NOTIFICATION"; `ReplicatedStorage/Shared/ProgressConfig`
  (live: merge the two Settings rows' `icon`); `UI/ShopIcons` (live: merge DRAW.raceLights / DRAW.raceInvite).

## main, round 5 (2026-11-06 later): stuck rule, instant missed checkpoint, FORGE fixes (details: notes\main.md "Round 5")
- `ReplicatedStorage/Shared/Race/RaceConfig`: `Referee.Miss`, `Stuck`.
- `ServerScriptService/Lib/RaceReferee`: `Referee.missed`, `Referee.stuck`, the miss in `advance` (how = "miss").
- `ServerScriptService/Lib/RaceFlow`: the stuck check in the referee loop ("stuck" respawn), r.stillPos cleared on placing.
- `ReplicatedStorage/Shared/Race/TrackKit/Spine` (`Spine.checkpoints`: no filler beside a wall ride) and
  `TrackKit/Pieces` (`Pieces.wall`: the ridge on the cap, the coping on it).
- `ReplicatedStorage/Shared/Race/Tracks/CityViaduct`: checkpoints 12 and 16 84 wide.
- `StarterPlayer/StarterPlayerScripts/UI/RacesPanel`: hub NEXT RACE IN / LEADERBOARDS (FASTEST TIMES) / INVITE TO RACE.
- New tool `tools/miss_check.lua` (read only); `tools/server_race_sim.lua` scenarios `miss`, `stuck`; `tools/skip_check.lua`
  reports an instant miss.
