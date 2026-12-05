# Heist copy: porting record (PORTED into the main place 2026-11-06, not published)

**PORTED 2026-11-06 ~16:0x-16:09Z into the main place `Tesla Roadster Chase` and main's `src\`, NOT published** (the user, in the heist session: "port changes to live game Tesla Roadster Chase"; before that, twice: "do NOT port to live game ever yet"). What went in and how: the PUBLISH STATE block "THE HEIST COPY IS IN THE MAIN PLACE" in `Roadster Escape\CLAUDE.md`. In short: the 22 files below into main's `src` (pack.py MAP + `Shared/Missions`), 26 of the 27 hooks (ChaseService #8 dropped: Admin Abuse's identical block calls the chained override; #7 / #9 act only on a quest's table, `od.MissionChase`; Hud #12 / #17 merged into Admin Abuse's lines), Admin Abuse's `Lib/AdminRun` `Run.bind` made to chain `ChaseService.override`, `ServerStorage.ToolboxProps` from this place, and `build_world.lua` apply (320 new instances, 460 parts, 8 shop parts changed). Backups: `Roadster Escape\backups\2026-11-06-heist-port\`. Main checked by code: verify 180 / 180, 180 compile, world_check / world_pad_check 0 problems, talk_ground_check 0 FAIL. This copy stays as the place to work on the missions further.

Design and contracts: `DESIGN.md`. Exact hook lines, ids, measurements and per-part details: `port\MAP.md`, `port\WORLD.md`, `port\MISSION.md`, `port\TALK.md` (and the logs in `notes\`). Built 2026-11-06 by four agents + the coordinator, in six rounds that day (below). State of the heist Studio at the end of round 6 (the coordinator's own runs): **22 / 22 heist files match disk, 164 scripts compile (0 failed), 27 / 27 hooks in (MISSION 19, TALK 8), mission_sim 402 / 402, tracker_check 128 / 128, talk_flow_harness 0 failed, world_check and world_pad_check 0 problems** (`tools\verify.lua`, `tools\mission_sim.lua`, `tools\tracker_check.lua`, `tools\talk_flow_harness.lua`, `tools\world_check.lua`, `tools\world_pad_check.lua`). Nothing saved by us: the user saves.

## After the port (2026-11-06 ~16:2xZ, main and this copy)

- **BIG RAY out of the yard loop's lane.** The races session's city-route validator, run in main after both ports, found `Missions.spot_yard.Workbench` (a solid toolbox prop, 6 x 6 x 3) and BIG RAY himself in the middle of the lane from the Industrial yard's west gate into the IndustrialLoop (z -916 .. -884, x -503 .. -406): the races' CityIndustry route and the plain game's way into that loop. Places v8: `spot_yard` (-440, 0.36, -900) facing west -> (-488, 0.36, -936) facing the lane (toward (-470, -900)), 7 inside the west barrier, under the west end of CRUSHER's step S (28 up). `tools\world_data.lua`: the bench now sits 6 behind him, turned his way (was 6 in +X: the same place while he looked down -X). Now 36 / 39 studs (him / the bench) off the lane's centre line, nothing of `Map.Missions` in the lane box. Pushed compare-and-swap to both Studios, `build_world` apply (only `spot_yard`: 1 updated, then a full dry run 328 unchanged in both). Checks: main world_check 0 problems (spot_yard on `Industrial.Yard`, reachable on foot), world_pad_check 0 (S's nearest person 47.2), talk_ground_check 16 people 0 FAIL, verify 220 / 220; this copy verify 22 / 22, 164 compile, hooks 19 / 19 + 8 / 8, mission_sim 402 / 402. Backups `Roadster Escape\backups\2026-11-06-yard-move\pre\`. Not played.
- **Main has moved on (2026-11-06 ~17:3xZ; this copy NOT changed).** The user now works on the missions in the main place ("ok now lets work in live game not the local game"). Main's Config, Rules, Places (v9), MissionService, MissionController, NpcController, TalkController, TalkPanel and MissionHud differ from this copy:
  - SKYLINE's ping is on tower I first, then on S1's token.
  - The dock quests (ROADBLOCKS, HARBOUR HOPS) are gone.
  - GETAWAY is a 10-minute escape with 5 Pro crates on every clear and a 24 h repeat.
  - THE BOSS shows only from his meeting on.
  - His face is on the ending call card.
  Main's own sim is `Roadster Escape\build\tools\mission_sim.lua`. Any later port from here must merge against main's files, never replace them. Main's `CLAUDE.md` has the details (PUBLISH STATE, ~17:3xZ).
- **What the races port added to the heist scripts in main** (merge against these on any later port; this copy doesn't have them, it has no races): `MissionService.talkCheck` refuses a talk while the player's `RaceState` is set ("busy", after the chase check); TalkController's prompt gate the same (no TALK in a race lobby or a race); RaceSchedule.busy = "quest" while `MissionId` is set (nobody on a quest joins or starts a race), so falls, FlyFloor and the endless jets never run inside a race.

## Round 6 (2026-11-06, after more play tests; nothing of it played yet)
- **Air quests forgiving (WORLD, MISSION):** the user: "Yes, ease them" (FIRST FLIGHT, HARBOUR HOPS and CRUSHER as forgiving as the sky runs), then "for the falling fading thing we did make sure quests in air that have it like that". Places v7:
  - **The three courses:** checkpoint pads on each.
    - FIRST FLIGHT: the ramp onto four 60 x 28 decks, 6 up each.
    - HARBOUR HOPS: five 88 x 44 decks 8.2 up each round the lighthouse. IRIS's deck is now 60 x 44, and `zone_lighthouse` moved with it.
    - CRUSHER: pad to pad (W3's wall, steel steps S and E3, the catwalk, the W2 and W1 strips, a deck on the north tank). No token needs the yard floor.
  - **Two climbs:** `climb_boss` (meetboss: the plaza at tower I's east wall, then SKYLINE's pads) and `climb_iris` (delivery: the shore, the jetty as a real pad, HARBOUR HOPS' H1 .. H5, IRIS's deck; the coordinator added H1 .. H5 after WORLD's note).
  - **Hops that failed** (A / B / C, old decks under the old rule): FIRST FLIGHT 1 / 3 / 1, HARBOUR 1 / 6 / 3, CRUSHER 3 / 4 / 5. Now none fails. Worst margins: 6.0 / 5.2 / 6.0, 5.3 / 4.0 / 6.0 and 6.0 / 4.1 / 5.6.
  - **MISSION's fall rules:** `Rules.Fall.AnyOrder` for those three courses: the checkpoint is the last pad stood on, and the fall line is the nearest token not got. `ground` pads never arm a run; a `roof` pad's whole roof counts as that pad. A car in the sea is a fall, back on the pad about 0.4 s after touching the water. CRUSHER's timer runs through falls.
  - **No pads**, because each is a single climb or a drop: LOOKOUT, TEST DRIVE, THE GALA, SPARE KEY, GETAWAY.
- **SKYLINE's way up (the user's pick: "Drive up tower I"):** the user: "the skyline the second one i cant reach the first platform its way too high".
  - The course starts on tower I's east-wing roof (144). Its east wall is the one to drive up: all east wing, 90 studs of flat run-up from the plaza at (404, 0.8, 200). No new parts.
  - The quest's ping goes to that plaza (Places `approach`, new). JUNO's lines now say to drive up the tall tower at the ping.
- **One talk (MISSION, TALK):** the user: "if lets say you talk to someone + get a quest form them, dont make it so players have to talk twice, just do it all in 1 convo".
  - An arrive or a thanks from someone who has a mission to offer now carries `next` (MissionTalk). TalkController plays both convos, then the offer card, in one talk.
  - The card ignores ACCEPT for its first 0.5 s (`T.NextArm`, TALK's addition: a stray Space / A from the drive can't start a police chase quest). LATER works at once.
  - Chained offers can be accepted 120 s longer (`Rules.Offer.Chained`). The "complete" event carries `here`, so the auto-ping skips the person you're talking to.
  - KENJI's, MARGO's and THE BOSS's arrive lines no longer say to talk again.
- **Quest card under the minimap (MISSION):** the user: "adjust the quests so its under the map".
  - Right-aligned with the minimap, 10 under it, and under the Direct-arm DAILY cell or ENTER when they're there.
  - Tablets: right of the map, since the steering pad is under it there.
  - New check `tools\tracker_check.lua`.
- **First-gem ping (MISSION):** the user: "for the quests where you find muiltiple hoops/gems, etc make it so the ping only goes to the first one then after thats collected keep it gone".
  - The ping goes to the first token or ring (or the course's `approach`).
  - It's gone for the rest of the quest once any token or ring is collected.

## Round 5 (2026-11-06, after more play tests; nothing of it played yet)
- **Voice (TALK):** women x1.25, men x1.1 (user: "make girl npcs pitched higher then they are now and guy npcs should be pitched like the girl ones are"); three sounds, 5646714647 still off. `TalkPanel.VOICE.pitch`.
- **Sky runs (WORLD):** Nova's climb rebuilt (a ramp + 10 decks 88 x 44, 13.6 up each; Places `Climbs.climb_nova`), SKYLINE 11 pieces 13.0 up each from building I's east roof wing (11 tokens, goal 12), CLOUD RINGS radius 20 at 170-200 up, refuel pads F1 / F2 48 x 48 at y 150 with `after = 3` / `6`. Every hop passes `world_reach` A / B / C with 4.2+ studs to spare under FlyFloor. New check `tools\world_pad_check.lua` (VehicleService's own guard on every checkpoint pad).
- **SAL and THEO outside (WORLD, Places v6):** user: "for the 2nd guy you talk to make him outside", "put the guy at the pier outside too". Their rooms stay furnished, nobody behind the counters.
- **Ping indicator (MAP):** at the bottom centre, no backdrop, the 3D arrow with the metres centred under it, sized with the HUD's scale, clear of the bottom controls and right above TELEPORT TO ROAD (user: "make indicator bottom of screen not top and dont add backdrop or anything behind it. should be centered arrow and m text under it"). An exact waypoint keeps its height (mid-air quest objectives). New `MapIcons` `m_escape`. Check `tools\ping_check.lua` 457 / 0.
- **Chase quests (MISSION):** new `Missions/ChaseRules` (Admin Abuse's run stages, pull-out times and power, copied; each quest steps through its own stages) and `UI/MissionChaseBar` (centred top bar, reward circle yellow to orange). THE GALA and GETAWAY became DELIVER quests, LOSE THEM (Big Ray, ESCAPE 2:00) and KEY RUN (Kenji to Margo, DELIVER) are new: 16 missions, $28,900. No fine, no pot, no +$ HUD, caught = failed; on phones POLICE moves under the minimap. Details: `DESIGN.md` "Missions", `port\MISSION.md`.
- **Pier quests later (MISSION):** ROADBLOCKS and HARBOUR HOPS after SKYLINE (user: "put them as a later quest since its kind of hard to get to"), lines and hints rewritten.
- **Quest pings (MISSION):** the active quest's objective is the ping (FIRST FLIGHT's first diamond, then each next one; rings; people; zones; delivery targets), cleared on time out / failed / caught / quit.

## Round 4 (2026-11-06)
- **Voice (TALK):** by Cast `gender` (women x1.1, men x0.9 then; round 5 raised both); 5646714647 switched off (`off = true`): an octave under the others, sped up twice to match, it was piercing (user: "the end vocal chopping is really high and piercing").
- **Falls on sky runs (MISSION):** `Rules.Fall`: checkpoint pads (Places `pads`), a fall fades to black and puts the car back on the last pad stood on; FLY climbs over gaps up to 60 above it (player attribute `FlyFloor`, two hooks in `AChassis/Arcade`); CLOUD RINGS endless jets (`fullJets`, the TutorialFly attribute) and 120 s.

## Round 2 (2026-11-06, after the user's first play test)
- **Story:** the missions are one linear chain around the theft (the player stole The Boss's new Roadster at the showroom premiere; the police and THE BOSS are after it), 14 missions (2 new: `meetboss`, `getaway`), new person THE BOSS (`boss`) on the Sky Deck (`spot_boss`, a glass lectern), GETAWAY finishes at `zone_home` (the Home lot) and plays his last lines as a call card (no camera, the car isn't held). First clears total $23,900. Story beats: `DESIGN.md` "Story".
- **Dialogue:** only people talk (every player line removed; TalkController skips any); the voice is short chops of four public mumble sounds (117138471132867, 78566355879660, 136969027013552, 5646714647), pitched per person, with reverb, only while a line reveals (TalkPanel `VOICE`; `VOICE.base` sets how sped up it is). Fixed: the first line showed nothing until a click (nothing called `TalkPanel:step`). Letters fade in as they type; a click shows the whole line, the next click moves on.
- **Talk camera:** you (and a passenger) show in your car during a talk (two new DriverPoseController hooks) and the car's glass turns see-through for it; the person looks at your head for the whole talk and your character looks back (this client only).
- **Talk prompt board** draws on top of walls and parts (opt-in on its world board; name tags and head marks still go behind walls).
- **Icons:** the quest / mission icons redrawn in the QUESTS panel's line style (people markers, goals, one picture per mission, The Boss's marker, a yellow pin for your own waypoint; head marks `bang` / `bubble` over people). District icons unchanged. Sheets: `shots\map_quest_icons_sheet.png`, `shots\map_head_marks_sheet.png`.
- **THE BOSS's outfit is all Roblox-made** (user: "Yes, switch it", after being told his community classic suit could be taken down): Business Coat - Gray shaded dark navy, Red Striped Tie, Black Slacks, the white shirt = the torso colour. The shade is new: Cast rows may have `tint = { [layered kind] = Color3 }`, applied by `Cast.dress(id, model)` (`SurfaceAppearance.Color`), which NpcController calls right after building a person. Ids and why: `port\TALK.md` THE BOSS.
- **Test helper (Studio only):** `MissionService.debugSkipTo(player, id)` marks every mission before `id` in the chain done (never pays, never removes clears, refused outside Studio), so a play test can start at any story step. Leave it out of a port or keep it: it does nothing live.
- **Coordinator edits to Config:** The Boss's GETAWAY offer says his police are racing you to the Home lot (no real chase starts), Margo's line after meeting him no longer assumes the getaway is done, and the NPC-only rewrite (27 edits, `who = "player"` count 0).

## Round 3 (2026-11-06, after more play tests)
- **Map (MAP):** the controller's virtual cursor turns on when the world map opens with a pad; the phone title row is slim; every place (people, mission places, Home, Garage, district names, the parked car) is clickable with hover / press / pop feedback and a ripple + pin drop, and a click pings it; street names along the roads (34 names from the world's own signs, new `UI/MapRoadNames`, world map only); the ping has a 3D arrow + metres at the top and a world pin (new `UI/MapPing`; it replaced MissionController's pin arrow); places with a quest for you in colour, the rest grey; districts as text only; N / E / S / W on the minimap; Home / Garage no longer pinned to its rim (user's answers).
- **Auto-ping (MISSION):** when a mission completes, the ping moves to the next mission's giver unless the player placed their own (`MapMarkers.setWaypoint(pos, exact, by)`, `waypointBy()`). The 10-minute / 25 % repeat rule is unchanged (user: "keep it then").
- **People (TALK, WORLD):** Margo, Marv and Rosa stand outside now (Places v4), Sal and Theo stay inside, Kenji stays on the parking deck (`inside = false`: an open deck); everyone stands exactly on their floor (two causes fixed in NpcController; `tools\talk_ground_check.lua`: 16 / 16 ok); nobody is built in the title screen or the intro; on touch a tap on the speech-bubble board talks (the TALK button stays); the shop doors' lintels sit under the shop canopy (7 studs tall); Marv's crates and Juno's easel moved off their feet.
- **Voice (TALK + coordinator):** the four sounds play whole, one after another, at x1.3 with reverb, one pitch for everyone, levelled, no gaps, each line opening on the next sound; 5646714647 (an octave under the others) plays at its own `pitch` 1.94 on top so it lands on their pitch (`TalkPanel.VOICE`).
- **THE BOSS's outfit:** Roblox-made only (see Round 2 above for the ids; Cast `tint` / `Cast.dress`).
- **Studio teleport bar:** built for the user to choose who stays inside, then removed at their request (`removed\dev_teleport\`).
- Checks at the end: `tools\verify.lua` 20 / 20 files, 162 scripts compile, hooks 12 / 12; `tools\mission_sim.lua` 107 / 107; `tools\talk_flow_harness.lua` 0 failed; `tools\talk_ground_check.lua` 16 / 16 ok; WORLD's `world_check` 0 problems. Nothing played, nothing saved by us.

## What the heist copy has
- **Map:** a new minimap (raised frame, real ground layer: sea, beach, parks, forest, 217 building footprints, roads with edges, nav arrow, N), 22 new map icons in the quest-icon style, every person / course / the active objective on it, and a full-screen WORLD MAP (click / tap the minimap, M, gamepad D-pad right; pan, zoom, tap to drop a waypoint).
- **People:** 15 dressed R15 people (Robloxian 2.0 bodies, catalog heads / hair / clothes, nothing uploaded) at 15 spots, 4 of them in new walk-in shop rooms; idles, waves, look-at, blinks, mouths that move with the text; smooth name tags and "!" markers (opt-in `WorldBillboard` tag, camera-facing SurfaceGuis).
- **Talking:** a talk prompt (T / gamepad LB / a TALK button on touch), a dialog panel in the QUESTS panel's look with a typewriter and an offer card, and a talk camera that zooms into the face, cuts between shots and zooms back out to the gameplay view.
- **Missions:** 12 missions (tokens, rings, reach a zone, talk to someone; some timed), judged by the server, paid once in full then 25 % per repeat every 10 minutes; an objective tracker, beacons, a screen-edge arrow.
- **World:** five sky / rooftop courses, the Sky Deck (with THE BOSS's lectern since round 2), a lighthouse landing deck, an Uptown helipad, a forest fire tower (`workspace.Map.Missions`, 405 parts, ~12.6k triangles).

## New scripts (ModuleScripts; files under `heist\src\` by DataModel path, pushed by `tools\push.lua`)
| Path | Owner | What |
|---|---|---|
| `ReplicatedStorage.Shared.Missions.Config` | MISSION | people, missions, every line of conversation, rewards |
| `ReplicatedStorage.Shared.Missions.Rules` | MISSION | every number and formula (ranges, radii, judge, pay, cooldowns) |
| `ReplicatedStorage.Shared.Missions.Places` | WORLD | where every spot, course point and zone is (data) |
| `ReplicatedStorage.Shared.Missions.Cast` | TALK | each person's look, idle style, emotes, faces |
| `ServerScriptService.Services.MissionService` | MISSION | talk anchors + prompts, MissionTalk / Accept / Quit, the judge, pay, save field |
| `StarterPlayerScripts.Controllers.MissionController` | MISSION | tokens, rings, boxes, beacon, edge arrow, map markers, pickup feel |
| `StarterPlayerScripts.Controllers.NpcController` | TALK | builds / animates the people, name tags, the talk prompt |
| `StarterPlayerScripts.Controllers.TalkController` | TALK | the conversation and the talk camera |
| `StarterPlayerScripts.Controllers.BillboardController` | TALK | smooth world billboards (tag `WorldBillboard`) |
| `StarterPlayerScripts.UI.TalkPanel` | TALK | the dialog UI and offer card |
| `StarterPlayerScripts.UI.MissionHud` | MISSION | objective tracker, MISSION COMPLETE / TIME'S UP banners |
| `StarterPlayerScripts.UI.MapIcons` | MAP | the map icon set + badges |
| `StarterPlayerScripts.UI.MapMarkers` | MAP | marker registry + the player's waypoint |
| `StarterPlayerScripts.UI.MapData` | MAP | the map's ground layer (generated by `tools\map_data.lua`) |
| `StarterPlayerScripts.UI.MapLayers` | MAP | draws ground + roads for both maps, in tiles |
| `StarterPlayerScripts.UI.WorldMap` | MAP | the full-screen map |
| `StarterPlayerScripts.UI.MapRoadNames` | MAP | street / highway names along the roads (world map) |
| `StarterPlayerScripts.UI.MapPing` | MAP | the ping's guide: 3D arrow + metres at the bottom centre, world pin |
| `ReplicatedStorage.Shared.Missions.ChaseRules` | MISSION | chase quests' cops (Admin Abuse's run stages and pull-out times) |
| `StarterPlayerScripts.UI.MissionChaseBar` | MISSION | the chase quests' top bar with the reward circle |

## Replaced scripts (whole files; the game's versions as of 2026-11-06 are in `heist\pre\`)
- `StarterPlayerScripts.UI.Minimap` (same API and fields, so Hud / DayNightBadge / DailyButton / TutorialOverlay / PanelHost need nothing)
- `StarterPlayerScripts.UI.MinimapPOI`

When porting, check whether the live copies of these two changed since 2026-11-06 (diff against `heist\pre\`).

## Hooks into existing scripts (exact text in the per-agent records; `tools\hook.lua` + `tools\hooks_mission.lua` / `hooks_talk.lua`, idempotent, NOT FOUND rather than guessing)
- `Shared.NetDefs`: `Functions.MissionTalk`, `ToServer.MissionAccept`, `ToServer.MissionQuit`, `ToClient "Mission"` (MISSION, 3 hooks)
- `Services.DataService`: `FIELD_OWNERS` row `missions = "MissionService"` (MISSION, 1 hook)
- `Controllers.CameraController` x2, `Controllers.DriveController` x1, `Controllers.OnFootController` x2, `UI.Hud` x1: each steps aside while LocalPlayer attribute `TalkActive` is set (TALK, 6 hooks)
- `Controllers.DriverPoseController` x2 (`visibility`): you and your passenger show in your car while `TalkActive` (TALK, round 2)
- `Shared.AChassis.Arcade` x2: FLY's hover rule counts from `FlyFloor` (the last checkpoint pad) on sky runs (MISSION, round 4)
- `Services.ChaseService` x4: `ChaseService.override` at a chase's start, as its stage moves on, holding through a mode pick, and the mission tag (MISSION, round 5)
- `UI.BustedScreen` x1: no money lines for a chase quest's catch (MISSION, round 5)
- `UI.Hud` x8: no centre multiplier, no $ / x popups, no pops over EARNED, no EARNED or FINE rows during a chase quest, the caught bar 8 px under the chase bar (`MissionBarBottom`), and on phones the POLICE button under the minimap (`Hud:missionPolice`) (MISSION, round 5)

## Saved data
One new profile field: `profile.missions = { done = { [id] = clears }, last = { [id] = os.time }, best = { [id] = seconds } }` (MissionService's sanitizer; made on first use). Nothing existing changes; the store name and key are untouched.

## World (not scripts)
- `workspace.Map.Missions`: built by `tools\build_world.lua` from `tools\world_data.lua` + `Places` (dry run / apply / undo; keeps hand edits).
- Changed map parts (the four shop rooms: PierCafe, FishMarket, CornerShop, Showroom; new room walls sit inside each building's own model so wall climbing still reads them as solid): originals in attribute `WorldWas`, restored by the builder's undo.
- `ServerStorage.ToolboxProps`: the props it clones (verified creators, no scripts; ids in `port\WORLD.md`).
- `workspace.MissionSpots` is made by MissionService at server start (not saved in the place).

## Keys (final, after the integration pass)
- Talk: **T**, gamepad **LB**, touch TALK button. Hidden while TELEPORT TO ROAD (T), a panel, the gamepad cursor, the radio popup or the police picker is up; in a chase; in the tutorial; in a car moving faster than a roll.
- World map: **M**, gamepad **D-pad right** (the D-pad is the HUD's: up radio, down cursor, left police, right map), or click / tap the minimap.

## Integration pass (coordinator, 2026-11-06)
- Talk prompt gamepad key D-pad right -> LB (MissionService `PROMPT_PAD`; TalkController: LB advances a talk like T). Reason: the WorldMap also opened on D-pad right.
- Waypoint guidance: with no active objective, MissionController's edge arrow points at the player's map pin and clears it within 40 studs.
- MARV's 14,242-triangle fish stall swapped for the CafeCounter + a 1,472-triangle fish crate stack (world_data.lua; `build_world.lua` apply on `spot_fishmarket`: 2 new, 1 removed, no hand edits). Talk camera re-checked there: 29 / 34 shots usable, every approach has a usable shot, no lens inside geometry.

## Checks to re-run before any port (all edit mode, read-only unless said)
`tools\verify.lua` (heist files vs Studio, compile, hooks) · `tools\mission_sim.lua` (402 checks) · `tools\chasebar_check.lua` · `tools\ping_check.lua` · `tools\talk_flow_harness.lua` · `tools\talk_shots_check.lua` · `tools\talk_ground_check.lua` · `tools\world_check.lua` · `tools\world_reach.lua` · `tools\world_pad_check.lua` · `tools\tracker_check.lua` · `tools\map_preview.lua`.
