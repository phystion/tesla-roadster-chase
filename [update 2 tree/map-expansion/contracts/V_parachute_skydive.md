# Contract V: THE PARACHUTE AND THE SKYDIVE (Cloud Nine, phase 2)

You design and write game code (Luau) for the Roblox game "Tesla Roadster Chase", as STAGED FILES plus a small map
builder and a report. You do NOT run anything in Studio and use no MCP: the planning session reviews, pushes and
runs. Files only, no git, no agents of your own.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Work folder:
`[update 2 tree\map-expansion\`. The game's scripts are in `src\` (by DataModel path; `build\tools\pack.py` knows the
mapping): READ them there, NEVER write there. You write under `[update 2 tree\map-expansion\stage_skydive\`.

## What the user asked (2026-11-21, word for word) and decided
"for one of the cities, add a place where you can buy a parachute, and then using that parachute have a mission where
the player can fly into the sky starting from a really high altitude, and sky dive from their car, so that means lets
have one of the cities in the sky or part of the city in the sky". Asked how: **"Jump out, fall on foot"** (drive off
the sky city's edge, bail out in the air, free-fall as the character, steer through rings, open the parachute, land on
a target; the car waits where you land). On 2026-11-22 they told the planning session to take its recommended choices
without asking ("keep approving for me dont stop"): the choices below marked (PS) are the planning session's and go
into your report's list of things the user was not asked.
Standing rules of theirs you must keep: the camera is NEVER steered by code; only people talk, the player has no
lines; minimal text, no new HUD button where an existing control does the job; touch controls work on phones and
tablets; server authority (the client asks, the server decides, pays and saves); no "coming soon" texts; the word
"Tesla" in no line; low-end phones are the limit; not 1:1 with an existing quest.

## What stands (built 2026-11-22; `reports\U1.md`, `reports\U2.md`, `layouts\sky.lua`, `30_skyrock.lua`)
CLOUD NINE: a floating rock over the sea, centre (2000, 4700), streets at y 420 (deck tops 420.4), sea surface y -3.
- THE JUMP RUNWAY: from the ring street at (2000, 5100) due south to (2000, 5400), 30 wide, top y 420.4, no wall across
  its end. Its end stands at radius 700 from the centre.
- THE ROAD UP circles the rock CLOCKWISE on radius 760 (deck 66 wide: r 727 .. 793): deck top about y 0 at the north,
  110 at the east, 223 at the south (it passes about 25 studs south of the runway's end, 197 below it), 330 at the
  west, 420 back at the north. 18 thin cables run from its inner barrier up to the rock (between r 600 and r 760).
- THE LANDING ISLET: at sea level, centre (2260, 3300), radius 110, flat sand top y 0.4, a red / white target (rings
  76 / 48 / 20 across) at its middle; a 36-wide street reaches it from the level road at (2000, 3300).
- THE SHOP'S LOT (empty, on the slab at y 419.8): x 2,046 .. 2,106, z 4,660 .. 4,720, its front (west side) on the
  middle avenue's east sidewalk.
- 39 clouds round the rim (not solid, not queried).

## The design (PS = the planning session's choice; change one only with a reason, stated in the report)
1. **THE SHOP (PS):** a small open-fronted kiosk on the lot, built from plain parts by code (finished-looking: a
   counter, an awning, a wall of packed parachutes, a sign reading PARACHUTES; at most 90 parts, 2 lights; nothing
   that reads as cut off or unfinished), and beside it ONE NEW PERSON on the sidewalk: **JETT, jump instructor** (a
   Cast row from catalog pieces the cast already wears; `src\Shared\Missions\Cast.lua`).
2. **BUYING (PS):** the parachute is bought ONCE for **$25,000** cash, from JETT's talk card (his first talk offers
   it; the card's accept button buys: use the talk panel as it is, with the least change that lets one card carry a
   price). Server: checks cash, takes it, sets a NEW saved flag on the profile; say exactly how the save field is
   added so every existing profile and DataService rule holds (read `src\Server\Services\DataService.lua`: how
   `profile.missions` and `profile.cop` were added). No Robux, no pass, not in crates.
3. **BAILING OUT (PS):** with the parachute owned, the game's own EXIT control (the Enter / Exit button and key:
   `OnFootController`, remote `ExitCar`, `CharacterService`) works IN THE AIR inside Cloud Nine's JUMP ZONE: a box
   south of the runway's end (about x 1,850 .. 2,150, z 5,380 .. 6,200, y 150 .. 520; tune it) while the car is off
   the ground. Outside that zone, in a chase, a race, the tutorial or cuffed: exactly as today. On a bail-out the
   server takes the player out at the car's position and speed, and takes the car away (it is put on the islet when
   the dive ends: 5).
4. **THE DIVE (new on-foot movement, client-predicted, server-checked):**
   - FREE FALL: the character falls spread-eagled, fast (about 55 studs/s down), steering with the move control
     (about 40 studs/s across), turning to face its travel; the camera follows as it does on foot (never steered).
   - THE PARACHUTE: opened with the game's own JUMP control (button / key) or by itself at a floor height (PS: opens
     itself 90 over the sea so nobody dies of forgetting); a simple canopy of parts over the character (made by code,
     its colour the player's car paint if cheap, else red and white); then a glide: about 14 studs/s down, 75 forward,
     steered left / right.
   - THE COURSE (PS): from the jump zone the way leads EAST ROUND the rock and NORTH to the islet (about 2,700 studs
     along, 420 down): rings in the air on that line (the missions' ring drawing as it is, or its on-foot form), each
     at least 120 studs clear of the road's deck, the rock, the cables' zone (r < 800 about the centre below y 400) and
     of each other's line of sight problems; the last ring over the islet. Place them by maths in the builder / data
     from the numbers above and say how the planning session re-places them after a look.
   - LANDING: on the islet's flat top = done; the score = rings passed + how near the bull's-eye. In the sea or on
     anything else = the game's own fall-and-put-back (a fade, then back at the runway's head in the car), no penalty.
   - No fall damage in any of it; no ragdoll; other players see a falling / gliding character (say how it replicates
     and what it costs).
5. **THE CAR WAITS:** when the dive ends on the islet, the player's car stands on the islet's flat top beside the
   target, facing the spur road, and the normal Enter control works. (Read `VehicleService` / `CharacterService`:
   how a car is placed: `placeBeside`, `respawnAtLot`, the air quests' put-back.)
6. **THE MISSION (PS):** JETT gives ONE new quest of a NEW kind "skydive": title **LEAP OF FAITH**; needs the
   parachute (his offer line says so without the player answering); objective: drive off the runway, bail out, pass at
   least 6 of the rings, land on the islet; reward **$9,000** first clear, repeats by `Config.Repeat` as every quest;
   a clock only if the system needs one (PS: none). It joins a new arc "cloudnine" that is open from the start and
   does NOT gate GETAWAY harder than the arcs that stand (read `Rules.arcs` / `arcsDone`: say plainly whether a new arc
   holds GETAWAY back; if it does, make this quest arc-less the way `bankjob` is giverless-and-outside, or say what the
   smallest rule change is). Data in its own marked blocks `-- MX SKYDIVE BEGIN .. END` in the three Missions scripts.
   **Outside the mission (PS): a player who owns the parachute may jump and glide in the jump zone any time, for fun,
   with no pay; the car is put on the islet the same way.**
7. HUD (PS): no new button. While falling: one small readout of height (metres as the game's ping shows them) and the
   word-free ring count the missions already draw; a brief hint the first time only, in the game's Notice style.

## What to write (all under `stage_skydive\`)
- `src\...` : every NEW script whole, and every CHANGED script as the whole new file at its `src\` path (so the
  planning session can diff it against `src\` and push with `build\tools\push_files.lua`). Keep changes to existing
  scripts as small as they can be, each marked `-- SKYDIVE 2026-11-22`. One physics rig, existing remotes where they
  fit, new remotes in `Shared/NetDefs` with rates. Every number in ONE new config module (`Shared/SkydiveConfig`).
- `31_skyshop.lua`: a map builder in the work folder's own pattern (`common.lua`; "dry" | "apply" | "undo"; owns
  `Map.MXLand.SkyShop`; its own checks at the end of "apply" as `30_skyrock.lua` does): the kiosk on the lot and
  whatever the dive needs in the world (the jump zone and landing zone as invisible, non-solid, tagged parts if the
  code reads them from the map; the ring places if they live in the map rather than in data).
- `66b_quests_skydive.lua` or an addition to the pattern of `67_quests_cities.lua` (read it): the builder that puts
  JETT, his spot (found on the real sidewalk by rays, as 67 finds its people) and the quest into the Missions scripts
  in Studio, with "dry" / "apply" / "undo" / "check".
- `checks\skydive_sim.lua`: the rules run on a fake world in edit mode (the pattern: `build\tools\mission_sim.lua`,
  `backups\2026-11-20-garage-bank\tools\heist_check.lua`): buying (not enough cash, twice, the save), bail-out refused
  everywhere it must be, the fall's and the glide's numbers frame-rate independent (30 / 60 / 120 Hz give the same
  path within a stud), every ring reachable from the jump zone by a player who steers perfectly AND the islet still
  reachable after missing every ring, landing scored, sea landing puts back, the car placed, a second player
  unaffected, a disconnect mid-dive leaves no car or state behind.
- `reports\V.md` (in the work folder's `reports\`): STATE first (kept true as you go: a restart may cut you off);
  the design as built; every file with what changed and why; every PS choice and every choice of your own that the
  user was not asked, in one list with its number; what an hour of repeating the quest pays; risks (exploits: can the
  bail-out or the glide be used to escape police, skip a quest, reach somewhere unintended?); what only a play test
  can tell; the exact order to push, build and check.

## Rules
Read before you write: `HANDOVER.md` (never the root's `CLAUDE.md` whole: 1.7 MB; grep it), `src\Shared\NetDefs.lua`,
`src\Server\Services\CharacterService.lua`, `VehicleService.lua`, `MissionService.lua`, `DataService.lua`,
`src\Client\Controllers\OnFootController.lua`, `MissionController.lua`, `CameraController.lua`, `src\Client\UI\
TalkPanel.lua`, `MissionHud.lua`, `Notice.lua`, `src\Shared\Missions\*`, `src\Shared\AChassis\Arcade.lua` (FLY and
`FlyFloor`: do not change how they behave). Other sessions edit `src\` too: note the size of every `src\` file you
based a staged file on, so a later change there is seen at merge time. Compile-check every Luau file in a real Luau
(Lune at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool,
execute only: `require("@lune/luau").compile(source)`). Write files with your file tool, never a shell heredoc; helper
scripts stay outside the project.
