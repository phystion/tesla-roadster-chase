# Heist copy: better map, people to talk to, sky missions (design contract)

Local copy: `[UPDATE TREES\heist.rbxl`, open in its own Studio. robloxstudio MCP instance id **`instance:dce-2h3`** (place name `heist.rbxl`, PlaceId 0; re-check with `get_connected_instances` if a call fails: the id changes when Studio reopens). **Not the live game.** Five other Studios are open on this PC (`Tesla Roadster Chase` = the live cloud place, `races.rbxl`, `cops reward timer + community + crew.rbxl`, `Admin abuse + garage.rbxl`, `car model.rbxl`): never send anything to them.

## The user's request (2026-11-06, verbatim)
> connect to heist local file., Right now improve the map and logos on map -> see what we did for the quest. do that for map. Now , add different locations around the map in buildings and in general. Where you talk with people. Add to the map too, add like parkour or places in the sky where you can use the roadster to complete missions, either collecting tokens or reaching a certain area, or talking to people. For quest people make them r16, have smooth aniamtions, any billboard guis used make sure you make sure they look smooth when moving. For the talking system use a ui similar style to the one used dont be afraid to use smooth camera movements like zooming into characters face and out

Readings (the coordinator's): "r16" = R15. "what we did for the quest" = the 2026-11-01 QUESTS icon pass (`CLAUDE.md` lines ~339-345; sheet `assets\screenshots\2026-11-01-quests\all_quest_icons_round2.png`): plain glyphs replaced by clear, recognisable line drawings (cars, police car, fir, loop path, crash lines) in `UI/ShopIcons`; the minimap's markers (`DRAW.home/wrench/city/loop/factory/wave/tree/star`) were left as they were ("not asked"). Now the map gets that treatment. "the map" = the HUD minimap (+ a full map view, so the new places can be found). "a ui similar style to the one used" = the game's own Midnight Chrome look (QUESTS panel, `UIKit`, `MenuKit`).

## Ground rules (every agent)
- **NEVER PORT ANY OF THIS TO THE LIVE GAME** (user, 2026-11-06, said twice: "do NOT port to live game ever yet"). Nothing goes into the `Tesla Roadster Chase` Studio (`instance:4q9-yr0`), into `src\`, or into any other place, until the user says so in their own words. `port/*.md` and `PORT.md` are only a record for that day; no agent runs anything from them anywhere but heist.rbxl.
- **Edit only through the heist Studio** (`instance:dce-2h3`) and the files under `[UPDATE TREES\heist\`. **Never edit `src\`** (that tree is the live game; other sessions push it). Never save, never publish, never press shortcuts in Studio: the user saves.
- **Undo waypoints round every edit** (`ChangeHistoryService:SetWaypoint("Before ...")` / `("...")`): `tools/push.lua` and `tools/hook.lua` do it; any builder you write must too. Without them the user's Ctrl+Z deletes our new scripts.
- **No play tests** unless the coordinator says so (the user does the visual testing: memory `user-does-visual-testing`). Check by code: compile checks, edit-mode requires of real modules on fake data, numeric sims, edit-mode GUI previews (memory `roblox-gui-screenshot-technique`: real UI modules previewed in the edit view), screenshots of the edit viewport. If you think a running test is the only way to check something, say so in your report instead.
- **Never put emoji / non-BMP characters literally in execute_luau code** (the call hangs): `utf8.char(...)`.
- **No uploads** (icons are drawn in code, people use catalog items, animations are Roblox's own). If you believe an upload is needed, stop and say so.
- **Conventions** (memory `roblox-code-conventions`, the game's `CLAUDE.md` "Where things live"): ModuleScripts only (the two Bootstraps load every module under `ServerScriptService.Services`, `StarterPlayerScripts.Controllers` and `.UI`, call `Init` then `Start`), `--!strict` at the top of new modules, modules do nothing on require, Service = server / Controller = client, server owns cash and progress, data rows not code, config owns numbers and the functions derived from them. Reuse the game's own modules (`UIKit`, `ShopIcons.money`, `UISounds` via `UIKit.sound`, `Net`, `ViewCull`, `LocalHide`) instead of copying them.
- **Perf** (memory `optimize-builds-and-npc-scripts`; `CLAUDE.md` "Performance pass" ~line 1709): fewest parts, CastShadow off on flat / small parts, CanTouch off everywhere, CanQuery off on purely visual parts, Smooth surfaces (a `Part.new` is Studs: set Smooth), no Neon, every SurfaceGui with a MaxDistance, RenderFidelity Automatic, write properties only on change, skip off-screen work, phones on reduced rates. StreamingEnabled is ON: client code never assumes a far part exists; positions come from data (`Places`).
- **UI rules** (memory `ui-rules-every-roblox-game`, `ui-stroke-matches-fill`, `minimal-text-visual-ui`, `roblox-uistroke-border-seam`): fill reaches under the stroke (`BorderStrokePosition.Center`), depth (darker lip, soft shadow, top-to-bottom gradient, icons in a pressed-in well), a stroke is a darker shade of what it goes round, X / + drawn from bars, Robux icon never "R$", cash = `ShopIcons.money` (dollar icon + number), minimal text, icons over words, only a tap OUTSIDE closes a menu, gamepad + keyboard + touch for everything. Colours / fonts: `UIKit.C` (charcoal 20,23,27 / panel 28,32,38 / raised 38,43,50 / hair 58,64,73 / silver 230,233,237 / muted / dim / red 224,49,59 / cyan 95,227,255), `UIKit.F` (display Michroma, label GothamBold, body BuilderSansBold). Phones: `ui.phone` from UIController; the HUD scales with `ui.scale`.
- **World billboards are sized in studs and drawn smooth** (memory `roblox-billboard-jitter-fix`): every BillboardGui this feature makes carries the tag `WorldBillboard` and is converted by the new `BillboardController` (opt-in by tag; the game's other billboards are untouched). Hide Roblox's default overhead names on our people (`DisplayDistanceType = None`).
- **Camera**: never auto-steer the player's gameplay camera (memory `never-auto-move-player-camera`): guidance = screen-edge arrows + world beacons. The talk scene is an authored shot the player asked to start, so it owns the camera while open and gives it back smoothly.
- **Hand edits survive** (memory `studio-hand-edits-survive-rebuilds`): before re-running any builder over geometry that already exists, diff what's in Studio against your last build record and keep the user's changes.
- **Reports**: what you changed (files, Studio objects), what code checks proved (with numbers), what is NOT checked, anything the user must decide. Write your porting notes to `port/<AGENT>.md` (new scripts table + every hook as exact lines, like `admin-abuse\PORT.md`) and a short log to `notes/<AGENT>.md`. The coordinator merges them into `PORT.md`.

## File ownership (one writer per file)
Paths are DataModel paths under `heist\src\` (`.luau` = ModuleScript). Push with `tools/push.lua`; hook existing scripts with `tools/hook.lua` + your own `tools/hooks_<agent>.lua`.

| Agent | Owns |
|---|---|
| **MAP** | `StarterPlayer/StarterPlayerScripts/UI/MapIcons` (new: the map icon set), `UI/MapMarkers` (new: marker registry), `UI/MapData` (new, generated: water / parks / district blocks / footprints for the map's ground layer), `UI/MapLayers` (new: the map renderer both maps share), `UI/MapRoadNames` (new 2026-11-06: street / highway names along the roads), `UI/MapPing` (new 2026-11-06: guidance to the player's waypoint, the "ping"), `UI/WorldMap` (new: full-screen map), `UI/Minimap` + `UI/MinimapPOI` (full replacements of the game's files), `tools/map_*.lua`. (Once, 2026-11-06, at the coordinator's word: the pin branch taken out of MISSION's `MissionController`, so the ping has one guide.) |
| **WORLD** | Everything 3D under `workspace.Map.Missions` (new folder: spot dressing, interiors, sky courses, the sky deck), `ReplicatedStorage/Shared/Missions/Places` (generated + hand-editable data), `tools/build_world.lua` (re-runnable builder), `tools/world_*.lua` |
| **MISSION** | `ReplicatedStorage/Shared/Missions/Config` (people, missions, conversations, rewards), `Shared/Missions/Rules` (shared formulas), `ServerScriptService/Services/MissionService`, `StarterPlayerScripts/Controllers/MissionController` (tokens, rings, beacons, edge arrows, pickup feel), `StarterPlayerScripts/UI/MissionHud` (objective tracker, complete / fail banners), hooks into `Shared.NetDefs` and `Services.DataService` (`tools/hooks_mission.lua`) |
| **TALK** | `ReplicatedStorage/Shared/Missions/Cast` (each person's look + animations), `StarterPlayerScripts/Controllers/NpcController` (R15 people, animation, look-at, faces, LOD, name tags, talk prompt UI), `Controllers/BillboardController` (smooth world billboards, tag `WorldBillboard`), `Controllers/TalkController` (conversation flow + camera), `UI/TalkPanel` (the dialog UI), hooks into `CameraController`, `DriveController`, `OnFootController`, `UI.Hud` (`tools/hooks_talk.lua`) |

## Content (the coordinator's list; MISSION may tune numbers / words, WORLD picks exact spots)

### Places (ids are the contract; WORLD fills `Places`)
Talk spots ("in buildings and in general"; since 2026-11-06 people stand outside unless the user keeps them in: "typically keep people outside though"):

| id | where | inside a building? |
|---|---|---|
| `spot_tuning` | outside the Upgrade `TuningShop` on its apron (-220, 0.36, 500), clear of the garage pad (driving into the shop opens the garage, so inside she couldn't be reached) | no (moved out 2026-11-06, user) |
| `spot_piercafe` | on the pier head in front of the Coast `Pier.PierCafe` (600, 6.0, 2726), facing down the pier | no (moved out 2026-11-06 v6, user: "put the guy at the pier outside too"; his room stays furnished) |
| `spot_fishmarket` | outside the Coast `Harbour.FishMarket` on the promenade (2926, 0.35, 2223) | no (moved out 2026-11-06, user) |
| `spot_lighthouse` | Coast `Harbour.Lighthouse`: a small landing deck up at its gallery, big enough to land the Roadster | no (high up) |
| `spot_alley` | Downtown `Alley`, by a club door (~(301, 23, -235)) | doorway |
| `spot_parking` | Downtown `ParkingGarage`'s open deck (198, 28.4, -190) | no (open deck; user: "hes outside though") |
| `spot_showroom` | on the Venue plaza in front of the `Showroom` (-46, 0.3, -701) | no (moved out 2026-11-06, user) |
| `spot_cornershop` | on the grass in front of the Suburbs `CornerShop` (-196, -0.19, 1526.5), facing the Maple / Beach road corner | no (moved out 2026-11-06 v6, user: "for the 2nd guy you talk to make him outside"; his room stays furnished) |
| `spot_park` | Downtown `Park` gazebo | no |
| `spot_yard` | Industrial yard by its west gate's barrier, facing the lane from that gate into the yard loop, 20 off its edge (moved 2026-11-06 after the port: he and his workbench stood in that lane, the races' CityIndustry route and the plain game's way into the loop) | no |
| `spot_stuntpark` | StuntPark plaza | no |
| `spot_ravine` | Forest `RavineJump` (~(-1060, 4, 172)) overlook | no |
| `spot_penthouse` | the tallest Uptown tower's roof (a helipad; reached by climbing the wall in the car) | no (roof) |
| `spot_skydeck` | the SKY DECK: a floating deck high above Downtown / Uptown, the end of `course_skyline` | no (sky) |
| `spot_cloudring` | a floating platform high over the StuntPark: the start of `course_cloudring` | no (sky) |
| `spot_boss` | THE BOSS on the SKY DECK's east edge at a glass lectern, Uptown behind him (added 2026-11-06 for the story's finale) | no (sky) |

Courses ("parkour or places in the sky where you can use the roadster"):

| id | kind | where / idea |
|---|---|---|
| `course_firstflight` | tokens (8, any order) | beginner, south of the Home lot: a ramp onto P1, then a zigzag of four 60 x 28 decks 6 up each (tops 7 / 13 / 19 / 25) |
| `course_skyline` | tokens (11) + finish on the Sky Deck (goal 12) | from Downtown I's east roof wing (144: you drive up tower I's east wall; the quest's ping is the plaza in front of it, `approach`), 11 pieces of 88 x 44 (the first 120 x 44), 13.0 up each, up to the Sky Deck |
| `course_harbour` | tokens (10, any order) | from the jetty, five 88 x 44 decks (H5 88 x 28) in a hexagon round the lighthouse, 8.2 up each, then IRIS's deck (49.7, 60 x 44); never over the jetty |
| `course_cloudring` | rings (10, in order, inner radius 20) | rings high over the StuntPark (170-200 up, none over the Loop), from NOVA's platform N via refuel pads F1 / F2 (48 x 48 at y 150) |
| `course_yard` | tokens (8, any order) | CRUSHER: up warehouse 3's wall, a steel step, the gantry catwalk, a step by the container stack, the west strips of warehouses 2 and 1 across the roof gap, a deck on the north tank; no token needs the yard floor |
| `climb_nova` (Places.Climbs) | the climb to NOVA during `meetnova` | a ramp onto P1, then 10 decks of 88 x 44, 13.6 up each, in a spiral up to her platform N (150) |
| `climb_boss` (Places.Climbs) | the way up to THE BOSS during `meetboss` | the plaza at tower I's east wall, then SKYLINE's pads (roof, S1 .. S11, the Sky Deck) |
| `climb_iris` (Places.Climbs) | the way up to IRIS during `delivery` | the shore, the jetty (a real pad: a car in the sea goes back onto it), HARBOUR HOPS' H1 .. H5, IRIS's deck |

Sky runs (2026-11-06, user: "the platform after the scientist up is way too hard -> the rings too if you fall off it should teleport you back too"): SKYLINE, CLOUD RINGS and the Nova climb have checkpoint `pads`. While one of them is on (armed by standing on its start pad), FLY climbs up to 60 over the last pad stood on, over gaps too (MissionService's player attribute `FlyFloor`, read by a hook in `AChassis/Arcade`). A fall (`Rules.Fall`: more than 20 under both the last pad stood on and the next token / ring, or down on other ground 6+ below them, within 300 flat studs of the run) fades to black and puts the car back on that checkpoint pad (CLOUD RINGS: also F1 after 3 rings and F2 after 6, `after`). CLOUD RINGS has endless jets (`fullJets`) and 120 s. Every hop on these three passes stop-and-climb, full throttle and rolling with 4+ studs to spare (WORLD's `world_reach`).

Every air quest (round 6, the user: "Yes, ease them" for FIRST FLIGHT, HARBOUR HOPS and CRUSHER, then "for the falling fading thing we did make sure quests in air that have it like that"): FIRST FLIGHT, HARBOUR HOPS and CRUSHER got checkpoint pads too, and the way up to THE BOSS (`climb_boss`) and to IRIS (`climb_iris`) got climbs. Their tokens are any order (`Rules.Fall.AnyOrder`), so the checkpoint is the last pad stood on and the fall line follows the nearest token not got yet. A `ground` pad (the field, the jetty, the yard floor the run starts from) never arms a run; a `roof` pad's whole roof counts as that pad. On an armed run a car in the sea is a fall too (back on the pad about 0.4 s after touching the water, before the game's own sea return). CRUSHER's 150 s keeps running through falls. Every hop of the three passes A / B / C with 4.0+ studs to spare (worst: FIRST FLIGHT 6.0 / 5.2 / 6.0, HARBOUR 5.3 / 4.0 / 6.0, CRUSHER 6.0 / 4.1 / 5.6). No pads (a single climb, or a drop): LOOKOUT's fire tower, TEST DRIVE and THE GALA on tower K's roof, SPARE KEY's parking deck, GETAWAY's drop off the Sky Deck.

Reach zones: `zone_lighthouse` (the lighthouse deck), `zone_penthouse` (the Uptown roof), `zone_skydeck` (the Sky Deck), `zone_overlook` (a lookout / fire tower top in the Forest near the ravine), `zone_home` (the Home lot: GETAWAY's finish, added 2026-11-06).

**Reachability (WORLD must design to the real numbers, read them in `Shared/DriveConfig` `Fly` / `Boost` / `Jump` and `Shared/AChassis/Arcade` / `CarPhysics`):** FLY lifts only while under `Fly.MaxHeight` 60 studs over the ground below (over a platform the platform is the ground; above that the jets only hover), climbs at most `MaxRise` 22 studs/s, burns `Fly.Seconds` 4 (x the JETS upgrade), refills in `Recharge` 4.5 s, in the air too; every FLY press on the ground pops `Jump.Speed` 30 up. The car can drive up any building wall (WallRide / Ledge). So a sky course climbs from a roof (or a ramp) in steps a STOCK car can make with margin; say in your notes what each step needs.

### People (MISSION fills `Config.People`, TALK fills `Cast`)
`rosa` ROSA mechanic (spot_tuning) · `theo` THEO café owner (spot_piercafe) · `marv` MARV fisherman (spot_fishmarket) · `iris` IRIS lighthouse keeper (spot_lighthouse) · `dex` DEX club door (spot_alley) · `kenji` KENJI valet (spot_parking) · `margo` MARGO showroom dealer (spot_showroom) · `sal` SAL shopkeeper (spot_cornershop) · `juno` JUNO street painter (spot_park) · `ray` BIG RAY foreman (spot_yard) · `vix` VIX stunt coach (spot_stuntpark) · `hank` HANK ranger (spot_ravine) · `vale` MS. VALE tycoon (spot_penthouse) · `skye` SKYE, The Boss's assistant (spot_skydeck) · `nova` NOVA jet engineer (spot_cloudring) · `boss` THE BOSS inventor (spot_boss, added 2026-11-06). Fictional city: **EMBER BAY** (no real places or brands in any text).

### Story (2026-11-06; user: "make the story line around stealing - stealing the Tesla Roadster from the showroom running from cops/The Boss. The Boss is the one who invented the new Tesla Roadster")
THE BOSS, a vain cartoon genius (the presenter in the intro premiere), unveiled "his" new Roadster at Margo's showroom; the player stole it off the stage. The police and The Boss are after it. Each person helps, then names who to see next; the player learns Nova really designed the jets, wrecks The Boss's plans (drones, a car crusher, a convoy, the spare key), meets him on the Sky Deck and beats his police home; he lets them keep it "for now". Rules: never "Tesla" in a line ("the Roadster"); The Boss is fictional and never cruel; **only people talk, the player has no lines** (user: "for your player dont have dialogue actually only npcs"); their voice is three of the user's four mumble sounds played whole, one after another, with reverb (TalkPanel `VOICE`; the fourth, 5646714647, is switched off, `off = true`: sped up to match the others it was piercing), women x1.25 and men x1.1 by Cast `gender` (user: "make girl npcs pitched higher then they are now and guy npcs should be pitched like the girl ones are"), only while a line reveals.

### Missions (MISSION fills `Config.Missions`)

In story order (2026-11-06): each needs the one before it (`after`). Title = the HUD word; icon = its MapIcons picture.

| id | title | giver | kind | target | time | first reward |
|---|---|---|---|---|---|---|
| `firstflight` | FIRST FLIGHT | rosa | tokens | course_firstflight | none | 1,000 |
| `groceries` | TIP-OFF | sal | talk | rosa | 120 s | 800 |
| `meetnova` | THE ENGINEER | vix | talk | nova (spot_cloudring, up `climb_nova`) | none | 600 |
| `cloudring` | CLOUD RINGS | nova | rings | course_cloudring (endless jets) | 120 s | 3,000 |
| `skyline` | SKYLINE | juno | tokens + finish | course_skyline (ends on the Sky Deck) | none | 2,500 |
| `delivery` | ROADBLOCKS | theo | talk | iris (lighthouse deck) | 150 s | 1,200 |
| `harbour` | HARBOUR HOPS | marv | tokens | course_harbour | none | 2,000 |
| `highsociety` | THE GALA | skye | **deliver** (the drone plans), police stages 0-2 every 40 s, grace 15 | vale (penthouse roof) | 150 s | 2,500 |
| `yard` | CRUSHER | ray | tokens | course_yard | 150 s | 1,500 |
| `losethem` | LOSE THEM | ray | **escape** 2:00 counted, police stages 1-3 every 40 s, grace 8 | (none) | none | 2,000 |
| `overlook` | LOOKOUT | hank | reach | zone_overlook | 120 s | 1,200 |
| `vip` | SPARE KEY | dex | talk | kenji (parking top) | 90 s | 800 |
| `keyrun` | KEY RUN | kenji | **deliver** (the spare key), police stages 2-4 every 30 s, grace 8 | margo (showroom) | 120 s | 1,500 |
| `testdrive` | TEST DRIVE | margo | reach | zone_penthouse | 100 s | 1,800 |
| `meetboss` | THE BOSS | margo | talk | boss (Sky Deck) | none | 1,500 |
| `getaway` | GETAWAY | boss | **deliver**, police stages 3-5 every 20 s, grace 8 | zone_home | none | 5,000 (his last lines play as a call) |

The pier quests (ROADBLOCKS, HARBOUR HOPS) moved from 3rd / 4th to after SKYLINE on 2026-11-06 (user: "for the pier quests anyways put them as a later quest since its kind of hard to get to").

Chase quests (2026-11-06, user: "add chases like ones in admin abuse + garage local game ... escape the police for x amount of time and you adjust difficulty ... Or ... someone gives you and item and you have to go to a certain area/talk to person without getting caught by the cops ... for cop timers dont use default ones use the ones in the local file i gave you"; then "during this chase dont have a +$ hud ... put the escape centered and the police during this time will be under the right side map for mobile"):
- The cops: `Missions/ChaseRules` = Admin Abuse's run (`[UPDATE TREES\admin-abuse\` Config.Run: its 10 stages, its stock / maxed pull-out times `Bar`, `Power`), each quest stepping through its own stages (`chase = { from, to, every, grace }`), no extra cops for weak cars, no pot (StuntMult 0), no fine. Applied through `ChaseService.override` (hooks).
- ESCAPE counts like the Admin Abuse bar: chased, moving 12+ studs/s (3 s slow grace), not cuffed, not on a stunt piece. DELIVER: reaching the person or zone ends the chase first (then their arrive lines). Caught = MISSION FAILED, no fine, no money on the busted screen. NO POLICE in the picker or the quit X = quit.
- HUD: `UI/MissionChaseBar` centred at the top (title, red fill with the run's car icon, a yellow-to-orange reward circle at its end; DELIVER fills by the way covered and shows metres), replacing the tracker; the caught bar 8 px under it; no +$ anything (no EARNED, no $ / x popups, no centre multiplier); on phones only, the POLICE button moves under the minimap (the only thing that moves). Tablets: the top row crosses the middle, so the bar sits just under it.

Quest pings (2026-11-06, user: "for first quest add a ping to the first diamond you need to collect", "ping where the player needs to go for all of these quests and then obviously remove the pin if the quest timer runs out"): the active quest's objective is the ping (`MapMarkers.setWaypoint(pos, true, "quest")`): the person, the zone, the delivery target; none for ESCAPE. On a token / ring course (round 6, the user: "for the quests where you find muiltiple hoops/gems, etc make it so the ping only goes to the first one then after thats collected keep it gone") the ping goes only to the first token in Places order or ring 1, or to the course's `approach` when it has one (SKYLINE: the plaza at the foot of tower I's east wall, the only wall of it that is all east wing; it clears on arming, on arrival or on a token); once any token / ring is collected the ping is gone for the rest of that quest, through falls too. Cleared on TIME'S UP, failed, caught, quit; on MISSION COMPLETE it jumps to the next giver, unless that's the person being talked to (their offer comes in the same talk). MISSION's edge arrow hides while it's up.

Quest card (round 6, the user: "adjust the quests so its under the map"): MissionHud's tracker sits under the minimap, right-aligned with its right edge, 10 units under it, on PC, consoles and phones; under whatever already sits there (the Direct arm's DAILY cell, ENTER on phones), and on phones driving with the DAILY cell just left of it (BOOST is right under it). Tablets: the minimap stands over the steering pad, so the card sits right of the map, its bottom on the map's bottom. It moves back up 1 s after the thing under the map goes (no bouncing with ENTER). Roblox's leaderboard covers it on PC like it covers the minimap.

Rules: one active mission; accepting another replaces it. First clear pays the reward; a repeat pays `Repeat.share` 0.25 of it, once per `Repeat.cooldown` 600 s per mission (server clock, saved). Timed missions fail at 0 (retry from the giver). A mission can be quit from the HUD. Missions run during police chases, but nobody can be talked to during a chase (the prompt hides), except a chase quest's own delivery target. One linear chain since 2026-11-06 (was: only `cloudring` needed `meetnova`); a giver offers first clears before repeats; first clears now total $28,900 for sixteen. Economy context (user, 11-05/06): money was made "overall much slower" (NORMAL chase ~1k a minute; "no quest should go above $20k MAX"); these one-time rewards total ~$18k; repeats are small and rate-limited (memory `progression-models-must-be-adversarial`: say what the fastest repeat farm earns per hour in your notes).

## Contracts

### `Shared/Missions/Places` (WORLD)
```lua
return {
	Spots = { -- where a person stands; cf faces where they look by default (toward the player's usual approach)
		spot_tuning = { cf = CFrame.new(...), district = "Upgrade", inside = true },
	},
	Courses = {
		course_firstflight = {
			kind = "tokens",            -- "tokens" (any order counts) | "rings" (in order)
			start = CFrame.new(...),     -- where it begins (map marker, guidance before the first point)
			points = { Vector3.new(...), ... }, -- token centres / ring centres, in the intended order
			ringRadius = 14,            -- rings only: inner radius (studs); each ring faces the next point
			finish = { cf = CFrame.new(...), size = Vector3.new(...) }, -- optional box that must be reached after the points (skyline -> the Sky Deck)
			approach = Vector3.new(...), -- optional (v7): where the quest's one ping goes when the first point can't be reached from the ground (SKYLINE: the plaza at the foot of tower I's east wall)
			pads = { -- optional (v5): checkpoint pads for Rules.Fall, in run order; world_data builds a deck for each unless ground / roof / builtBy
				{ cf = CFrame.new(...), size = Vector3.new(w, 0, l), ground = true? , roof = true?, builtBy = "struct_x"?, after = 3? },
			},
			padOrder = "last" | "forward", -- optional: overrides Rules.Fall.AnyOrder (any-order courses: the checkpoint is the last pad stood on)
		},
	},
	Climbs = { -- checkpoint pads for a stretch of sky that isn't a course, armed while one of `missions` is active; the first pad is the ground it starts from and never counts
		climb_nova = { missions = { "meetnova" }, pads = { ... } }, -- also climb_boss (meetboss), climb_iris (delivery)
	},
	Zones = { zone_lighthouse = { cf = CFrame.new(...), size = Vector3.new(...) } },
}
```
Pads: `cf` = the top's centre (Y = the top, LookVector = the way on), `size` = (across, 0, along). `ground` = a map surface the run starts from: it never arms the run (once armed it can be the checkpoint on an any-order run). `roof` = a map surface that is a real pad (arms the run; world_data builds nothing on it). `builtBy` = another group builds that deck. `after` = rings passed before the pad (CLOUD RINGS).
WORLD writes a first version early (real spots chosen from the map, provisional course points), then refines. Everyone else reads it at runtime only.

### `Shared/Missions/Config` (MISSION)
```lua
return {
	People = { rosa = { name = "ROSA", role = "Mechanic", spot = "spot_tuning", color = Color3.fromRGB(...) }, ... },
	Missions = {
		firstflight = { giver = "rosa", kind = "tokens", course = "course_firstflight", reward = 1000,
			convo = { offer = "rosa_offer", progress = "rosa_progress", done = "rosa_done" } },
		delivery = { giver = "theo", kind = "talk", target = "iris", time = 150, reward = 1200,
			convo = { offer = "theo_offer", progress = "theo_progress", arrive = "iris_delivery", done = "theo_done" } },
		overlook = { giver = "hank", kind = "reach", zone = "zone_overlook", time = 120, reward = 1200, convo = {...} },
		cloudring = { giver = "nova", kind = "rings", course = "course_cloudring", time = 80, reward = 3000, after = "meetnova", convo = {...} },
	},
	Hello = { rosa = "rosa_hello", ... }, -- ambient when nothing else applies
	Convos = { -- short lines: 2-4 per convo, ~6-14 words each
		rosa_offer = { { who = "npc", text = "...", emote = "wave", shot = "close" }, { who = "player", text = "..." }, ... },
	},
	Repeat = { share = 0.25, cooldown = 600 },
}
```
`who` = "npc" (the person talked to) | "player" | another person's id. `emote` (optional) = a name in `Cast.Emotes` ("wave", "point", "shrug", "laugh", "cheer", "nod", "think"...). `shot` (optional) = "close" | "medium" | "two" | "player"; TalkController picks one when absent.

### Server <-> client (MISSION adds the NetDefs rows; Net validates rate + types)
- `Functions.MissionTalk = { rate = 2, args = { "string" } }`: npc id -> `{ ok = true, npc, convo = key, offer = missionId?, reward = number?, time = number?, repeatShare = number?, done = bool?, next = { convo, offer, reward, time?, first, repeatShare? }? }` or `{ ok = false, reason = "far" | "chase" | "busy" | "tutorial" }`. The server checks the player is within talk range of that person's spot (car or character), not in a chase, and applies talk objectives itself (arriving at the target completes a `talk` mission and returns its `arrive` convo). **One talk (2026-11-06, the user: "dont make it so players have to talk twice, just do it all in 1 convo"):** an `arrive` or a giver's `done` thanks from someone who also has a mission that can start now carries `next` (the same offer search; `reward` / `done` stay the clear just paid), and TalkController plays the first convo, then `next.convo`, then the offer card in the same talk (ACCEPT ignored for its first 0.5 s, `T.NextArm`; LATER at once). A chained offer can be accepted for `Rules.Offer.Chained` (120 s) longer than a plain one.
- `ToServer.MissionAccept = { rate = 2, args = { "string" } }` (mission id; server re-checks range to the giver, prerequisites, cooldown), `ToServer.MissionQuit = { rate = 1, args = {} }`.
- `ToClient "Mission"` (kind, data): `"start"` { id, kind, points?, got = {}, ends?, pingAt? } · `"got"` { id, index, got, goal } · `"ring"` { id, index } · `"complete"` { id, reward, first, seconds, ending?, here? } (`here` = the person being talked to: the auto-ping skips them when they're the next giver) · `"fail"` { id, reason } · `"quit"` { id } · `"state"` { done = { [id] = count }, ready = { [id] = seconds left of cooldown }, active? } (on join and after every change).
- Player attributes (server-set, replicated): `MissionId`, `MissionKind`, `MissionGot`, `MissionGoal`, `MissionEnds` (`workspace:GetServerTimeNow()` deadline), `MissionTarget` (person / zone id).
- Pickups / rings / zones are judged by the SERVER from the player's car or character position (10 Hz, swept segment tests so a fast car never skips a token); the client hides a token the moment it passes it (prediction) and the server confirms.
- Talk anchors: MissionService makes one invisible anchored part per spot (`workspace.MissionSpots`, attribute `Npc` = person id) with a ProximityPrompt (`Style = Custom`, attribute `HeistTalk = true`, HoldDuration 0, RequiresLineOfSight false, MaxActivationDistance tuned for on foot and in the car). The part also blocks characters from walking through the person (collides with characters only). TALK draws the prompt (its own look) and starts the talk.

### Client-local lock (TALK owns)
LocalPlayer attribute **`TalkActive`** = true while a conversation is open (set on this client only; never replicated). TALK's hooks make `CameraController` give up the camera, `DriveController` hold the car (no throttle / steer / abilities, handbrake on), `OnFootController` turn character controls off, and `Hud` hide while it is true. MissionHud and the minimap hide too (MISSION / MAP read it). TalkController drives the camera in its own RenderStep at `Enum.RenderPriority.Camera.Value + 20` (after every other camera writer: CameraController +1, CarShake +3, CarVisuals +5, Exhaust +6, OnFoot +10, SeatedBodyVisibility +11) and binds `BillboardController` after it (+21).

### Map markers (MAP owns `UI/MapMarkers`; MISSION writes into it)
```lua
MapMarkers.set(id: string, m: { pos: Vector3, icon: string, color: Color3?, pinned: boolean?, pulse: boolean?, z: number? })
MapMarkers.clear(id: string)
MapMarkers.all(): { [string]: Marker }
MapMarkers.Changed: RBXScriptSignal -- (id)
```
`pinned` = stays on the minimap rim with an arrow when out of range (the active target, the waypoint). MISSION registers: every person (`npc_<id>`: icon `talkOffer` when they have a mission for you, `talk` otherwise, `talkDone` once all theirs are done), every course start (`course_<id>`: icon `sky` / `token` / `ring`) and the active objective (`target`: pinned, pulsing). The district names and Home / Garage stay MAP's own.

Since 2026-11-06 (round 3, user: "lets keep map more simple", "For places with a quest, make them have a color, ones with out one make them grey", "Some things like locations no need to have icons for them just text", Home / Garage "Hide when off the minimap"):
- Both maps draw a marker in its colour only while it has a quest for you now (`MinimapPOI.lit(id, marker)`: a person with a mission to offer you, the rule of the `talkOffer` icon and TALK's "!"; a course while its mission is the one you are on; the target and the waypoint always), else as a smaller grey badge. MISSION's colours and icons are unchanged; the maps decide the look.
- Districts are names only; Home and Garage are grey places with their icons, not pinned (off the minimap they don't show).
- The player's waypoint is the "ping": `MapMarkers.setWaypoint(pos?, exact?)` (exact = a real place with its real height: a tap on a person / place on the world map; a tap on the open map is y 0, not exact) and `MapMarkers.waypoint() -> (Vector3?, boolean)`. MAP's `UI/MapPing` guides you to it (a 3D arrow with the distance in metres centred under it at the bottom of the screen, no backdrop, sized with the HUD's scale, clear of the HUD's bottom controls and right above TELEPORT TO ROAD; a pin over walls in the world) and clears it on arrival (within 40 studs on the map, and 30 of height for an exact one). An exact waypoint keeps its real height for the arrow, the metres and the pin, so a quest objective in mid-air can be the ping: `MapMarkers.setWaypoint(pos, true, tag)` (`MapMarkers.waypointBy()` reads the tag back). MISSION's edge arrow and beacon are the mission objective's only.

### Map icons (MAP owns `UI/MapIcons`; MISSION and TALK draw with it)
`MapIcons.draw(name, parent, size, color, pos?) -> holder` (same signature and line-icon language as `ShopIcons.draw`: rounded bars and outlines, `Icon` / `IconStroke` attributes so `UIKit.tint` works) and `MapIcons.has(name)`. Names: districts `home`, `garage`, `downtown`, `uptown`, `stuntpark`, `industrial`, `coast`, `forest`, `venue`, `suburbs`; people `talk`, `talkOffer`, `talkDone`, `boss`; head marks `bang`, `bubble` (TALK's 3D markers over people); missions `token`, `ring`, `zone`, `sky`, `clock`, `check`, `target`, `pin` (the waypoint), and each mission's `m_<id>` picture. `MapIcons.badge(parent, size, name, color, pos?, ink?)` is the map marker look (ink: the grey markers' light icon).

## Who does what first
1. MAP: `MapIcons` + `MapMarkers` pushed early (others require them), then the rest.
2. WORLD: a first `Places` early (real spots + provisional course points), then the builds.
3. MISSION and TALK: write against these contracts from the start; they meet at `MissionTalk` and `Config.Convos`.
4. The coordinator merges `port/*.md` into `PORT.md`, runs the whole-place compile check, and reports to the user.
