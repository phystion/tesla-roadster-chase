# Report V: THE PARACHUTE AND THE SKYDIVE (Cloud Nine, phase 2)

## STATE
- 2026-11-22: DONE, files only. Everything staged under `stage_skydive\src\` (5 new scripts, 9 changed scripts as whole
  files), the builders `31_skyshop.lua` and `66b_quests_skydive.lua`, the check `checks\skydive_sim.lua`. Nothing pushed,
  nothing in Studio, `src\` untouched. All 17 Luau files compile (Lune's `luau.compile`). Offline: `skydive_sim` 101 passed,
  0 failed; the staged MissionService on fakes 16 / 0; `66b` dry / apply / check / undo on a fake Studio 23 / 0 (undo gives
  the three scripts back byte for byte). Nothing has been played or seen.
- NEXT (the planning session): the push order at the end of this report.

## THE DESIGN AS BUILT (plain words)
- **The kiosk.** On the lot kept for it on Cloud Nine (x 2,046 .. 2,106, z 4,660 .. 4,720) stands a small open-fronted
  kiosk facing the middle avenue: pale stone walls, a plank floor, a roof with a gold edge, a red and white striped awning,
  a counter, three shelves of packed parachutes in five colours, a sign reading PARACHUTES, a red and white display canopy
  on two poles over the roof (the thing you see from the street and the road up), a wind sock, three crates behind.
  52 parts, 2 lights (a down light over the counter, a light in the sign; both NightLight). `31_skyshop.lua` builds it.
- **JETT, jump instructor,** stands on the avenue's east sidewalk in front of it (found by rays: planned (2033, 4690),
  facing the avenue). Fearless head, heat-vision goggles, the orange zip hoodie shaded jump-suit red, motorcycle pants,
  short black hair: all pieces the cast already wears. `66b_quests_skydive.lua` puts him in.
- **Buying.** His first talk while you have no parachute: "Nobody jumps off my runway without a parachute. Twenty-five
  grand." / "Then off the edge, through six of my rings, down onto the islet!" and the talk card shows PARACHUTE with
  the price ($25,000, in red). ACCEPT buys it (the server checks the cash, takes it, sets `profile.skydive.chute`) and in
  the same conversation starts his quest LEAP OF FAITH. Not enough cash: NOT ENOUGH CASH, nothing taken. Owned: never
  offered again. No Robux, no pass, not in crates.
- **The bail-out.** With the parachute, the game's own EXIT (button / F / gamepad X) pressed while your car is in the air
  in the JUMP ZONE (off the runway's end: x 1,850 .. 2,150, z 5,380 .. 6,200, y 150 .. 600, nothing solid within 12
  under the car) takes you out where the car is, at its speed, and takes the car away. Anywhere else, on the ground, in
  a chase, a race or its lobby, the tutorial, cuffed or being arrested, with someone riding along: EXIT exactly as before.
- **The free fall.** You fall spread-eagled, belly down, toward 55 studs/s down. What you carried out of the car keeps
  you going (it dies away over ~3 s, so a fast launch throws you far out); the move control steers you up to 40 studs/s
  across. The camera is Roblox's own on-foot camera, never moved.
- **The parachute.** JUMP (Space, the touch jump button, gamepad A) opens it; at y 90 (93 over the sea) it opens by
  itself. A canopy of seven cells in your car's paint and white appears over you. It flies forward at 80 studs/s, sinking
  4.5; the stick's left / right turns it (70 degrees a second at full stick); pulling back brakes (32 along, 11 down: a
  steep way to lose height on line).
- **The course.** Ten rings from the runway's end east round the floating rock and north to the islet: two you fall
  through (facing down and forward), eight you fly through under the canopy, the last over the islet's east half; each
  passes when your path crosses its plane within 30 of its centre (radius 28 + 2), any order, each once. They stand in the
  world (12 cyan and white segments each, the Sky Park's ring), so a dive outside the quest sees them too.
- **Landing.** On the islet's flat top: done. The score is rings x 100 plus a bull's-eye bonus (300 within 10 studs of the
  target's centre, nothing past 110). Your car then stands on the islet beside the target, facing the spur road; the
  normal ENTER works. In the sea, on any other surface (the road, the rock, the spur street), out of the dive area, after
  130 s, or caught by the server's judge: the game's own fade, and you are back at the runway's head in your car,
  facing the jump. No penalty either way. No fall damage, no ragdoll.
- **The quest.** LEAP OF FAITH (JETT; kind "skydive"): off the runway, bail out, pass at least 6 rings, land on the
  islet. $9,000 the first time, $2,250 a repeat (Config.Repeat: 25 %, once per 10 minutes). No clock. Its ping goes to the
  runway's end first, then the first ring. Landing on the islet with fewer than 6: the quest stays, its count starts again.
  Not in an arc (below).
- **For fun.** A parachute owner may jump in the zone any time, quest or not, for no pay: the same dive, the same rings,
  the score and your best (saved).
- **HUD.** No new button. While diving, one small pill a quarter down the screen: a down chevron and the height over the
  sea in the game's metre ("350 m"), and outside the quest a ring glyph and "3/10" (in the quest MissionHud's tracker
  counts "3/6"). After an islet landing, for 4.5 s: ring glyph "7/10", target glyph "12 m", the score (a crown on a new
  best). The very first dive: one hint in the Notice style, "JUMP: PARACHUTE" (words only).
- **Others.** Every client draws every diver within 700 studs: the pose (spread-eagled, then arms up under the canopy) and
  the canopy. How it replicates and costs: the body's position and turn are its owner's physics (characters already
  replicate: nothing extra); the phase is one player attribute (`Skydive` = "Fall" / "Canopy", set about three times a
  dive) and the paint one more (`SkyPaint`, once); each client builds 7 cell parts and 2 beams per visible canopy (never
  replicated) and writes ~10 joint transforms a frame per visible diver. Remote traffic: "start", one "ring" per ring, "end"
  to the diver only; "open" / "land" from the diver (rate 4).

## THE GETAWAY QUESTION (contract 6): does a new arc hold THE BOSS back?
**Yes.** `Rules.arcsDone` needs every arc complete before THE BOSS appears and his GETAWAY opens for a player who never
beat him; a new arc "cloudnine" would hold him behind this quest, i.e. behind a $25,000 purchase. So LEAP OF FAITH is
**arc-less** (no `arc`, no `after`), the way the bank jobs stand outside the arcs. Arc-less needs no rule change: `arc` is
read only in `Missions/Rules` (`arcs`, `arcDone`, `arcsDone`, `nextStory`, `nextAfter`); an arc-less quest with a giver is
open from the start (`unlocked`), gets JETT's "!" (`offers`), and is never part of `arcsDone`. Checked: `66b`'s check
compares `Rules.arcs()` before and after its blocks: identical (the arcs, each with its count of quests). The smallest rule
change if the user wants an arc after all: a `Config.SideArcs = { cloudnine = true }` that `Rules.arcsDone` skips (one
line in Config, one `if` in `arcsDone`).

## FILES
Base sizes = the `src\` file each staged copy was made from (2026-11-22, this PC). If `src\` has moved since, merge the
hunks marked `SKYDIVE 2026-11-22` onto it (`diff` the staged file against these bases).

New (whole):
| file | bytes | what |
|---|---|---|
| `stage_skydive\src\Shared\SkydiveConfig.lua` | 12,997 | every number (shop, zone, area, flight, canopy, rings, landing, score, car spots, judge, quest, look, HUD) |
| `stage_skydive\src\Shared\Skydive.lua` | 15,142 | the rules as pure functions: the frame-rate independent step, rings and their frames, ring crossing, landing, score, the judge's tests |
| `stage_skydive\src\Server\Services\SkydiveService.lua` | 20,457 | the parachute (buy, save), the bail-out (canBail / bail), the judge, the islet landing, the put-back |
| `stage_skydive\src\Client\Controllers\SkydiveController.lua` | 16,797 | my dive's rig (PlatformStand + LinearVelocity + AlignOrientation), JUMP opens, touch-down; every diver's pose and canopy; ring sounds outside the quest |
| `stage_skydive\src\Client\UI\SkydiveHud.lua` | 6,646 | the height / rings pill, the end readout |
| `31_skyshop.lua` (work folder) | 20,829 | map builder: the kiosk and the rings (`Map.MXLand.SkyShop`; dry / apply / undo / check) |
| `66b_quests_skydive.lua` (work folder) | 21,860 | JETT, his spot, his lines, LEAP OF FAITH into Missions Config / Places / Cast (blocks `-- MX SKYDIVE BEGIN .. END`, order mark `--[[MXSKY]]`; dry / apply / undo / check) |
| `checks\skydive_sim.lua` | 47,787 | the rules on a fake world (below) |

Changed (whole files; every change marked `SKYDIVE 2026-11-22`):
| file | base (src) | staged | what changed and why |
|---|---|---|---|
| `Shared\NetDefs.lua` | 12,955 (11-21 03:21Z) | 13,610 | ToServer `Skydive` (rate 4, a string: "open" / "land"); ToClient `Skydive` (start / ring / end). One RemoteEvent serves both, as `AdminAbuse` does |
| `Shared\NoticeConfig.lua` | 5,889 (11-21 10:34Z) | 6,057 | key `skyOpen` "JUMP: PARACHUTE", icon "none" (the first-dive hint) |
| `Server\Services\DataService.lua` | 35,602 (11-21 00:05Z) | 35,736 | `FIELD_OWNERS.skydive = "SkydiveService"` (one row): an owner that fails to load keeps the stored value |
| `Server\Services\CharacterService.lua` | 31,867 (11-07 03:43Z) | 33,051 | `onExit`: the driver asks `SkydiveService:canBail` first, yes = `bail` (else as before); `diving(player)` (attribute Skydive) refuses CALL CAR, DESPAWN, riding along; header note |
| `Server\Services\MissionService.lua` | 84,831 (11-21 03:21Z) | 91,840 | kind "skydive" in `makeActive` (rings from Shared/Skydive, frames, worldRings, base "rings", need, the runway approach); the "start" message made a function (`startPayload`) so a new try can resend it; `MissionService.skydiveEvent` (bail / ring / land / putback); JETT's sale in `onTalk`; `acceptSale` in `onAccept` (buy, then start his quest); `needs = "parachute"` guard; header bullet |
| `Client\Controllers\OnFootController.lua` | 10,965 (11-21 00:11Z) | 11,480 | no CALL CAR / DESPAWN / ENTER while `Skydive` is set; header note. The EXIT itself needed no change: the client already sends ExitCar in the air, the server decides |
| `Client\Controllers\TalkController.lua` | 73,655 (11-07 13:52Z) | 74,380 | `offerCard` takes the reply as `sale`: title / icon / price for a card that is not a mission |
| `Client\UI\TalkPanel.lua` | 82,730 (11-07 11:48Z) | 83,159 | `o.price`: the money row in red, first. The least change that lets one card carry a price; ACCEPT / LATER as they are |
| `Client\UI\Notice.lua` | 9,056 (11-07 03:43Z) | 9,171 | icon "none" = the words alone (one line) |

Missions Config / Places / Cast are not staged: `66b_quests_skydive.lua` writes its blocks into them in Studio (their bases:
Config 76,157, Places 56,412, Cast 25,033 bytes; after its apply 78,481 / 56,754 / 25,700 on today's `src\`).

## CHOICES THE USER WAS NOT ASKED (one list; PS = the planning session's, the rest mine)
1. (PS) A kiosk of plain parts on the lot, at most 90 parts / 2 lights; JETT, jump instructor, beside it on the sidewalk.
2. (PS) The parachute $25,000 cash, once, from JETT's talk card; saved in a new profile field.
3. (PS) EXIT in the air in the jump zone = the bail-out; elsewhere / chase / race / tutorial / cuffed = as before; the car
   taken away, put on the islet when the dive ends there.
4. (PS) Free fall ~55 down / 40 across; JUMP opens the canopy; it opens by itself 90 up; the course east round the rock and
   north to the islet; the sea or anything else = fade and back at the runway's head, no penalty; no fall damage.
5. (PS) The quest LEAP OF FAITH, kind "skydive", needs the parachute, 6 rings + the islet, $9,000, Config.Repeat, no clock.
6. (PS) A new arc "cloudnine" was the plan; I made the quest ARC-LESS instead (the GetAway section: an arc would hold
   THE BOSS behind a $25,000 purchase).
7. (PS) Outside the quest an owner may jump and glide any time, no pay.
8. (PS) No new button; a height readout, the ring count, a first-time hint in the Notice style.
9. The canopy's numbers: 80 along / 4.5 down (17.8 : 1), not about 75 / 14. At 14 down a canopy opened at once covers
   ~2,200 studs from the runway; the way round the rock to the islet is ~3,000 (the sim's autopilot never reached the islet
   at 5.4 : 1). Its ease 0.6 s.
10. The canopy's controls: the stick's left / right turns it (70 deg/s at full stick) and pulling back BRAKES (32 along, 11
    down): a way to lose spare height on line; "steered left / right" alone left no way down onto the islet but circling.
11. The free fall carries the car's momentum (dying over 3 s) plus its own steering (0.6 s): with one 1.5 s ease a free fall
    off a stock-speed car could never reach the first ring 120 clear of the cables' zone.
12. Ten rings, radius 28 (+2 slack), at the rows in `SkydiveConfig.Rings.List`: two free-fall rings (facing down and
    forward), eight canopy rings on bearings 160 .. 45 deg round the centre at r 950 .. 1,000, each lower than the one
    before by its way / (0.8 x the canopy's best glide), the last over the islet's east half (69 from the bull's-eye).
13. The sale's ACCEPT also starts LEAP OF FAITH (one conversation: the user's own rule "dont make it so players have to
    talk twice"); the card's title PARACHUTE, its icon the cloud-ring glyph, the price in red, ACCEPT keeps its word.
14. JETT's look (above) and his five lines; his colour red (224, 64, 52).
15. No bail-out while someone rides along in your car (EXIT as before): a passenger would be put out in mid-air.
16. The bail happens at once (no door animation): the car vanishes as you leave it.
17. The jump zone's top is 600 (not 520): a car FLYing up off the runway still gets the dive.
18. A DIVE AREA (x 1,150 .. 3,400, z 2,950 .. 6,450, y -40 .. 660): leaving it = put back (no gliding to the mainland, the
    city or anywhere the course never goes).
19. The judge's numbers: flat speed at most max(80, 40 + the launch's flat speed dying over 3 s) x 1.3 + 25; no climb over
    10 studs/s; at least 2.5 studs/s down on average over 1.5 s; never faster than (launch + 55) x 1.3 + 25 (a teleport);
    3 bad samples in a row = put back; 130 s at most; a client that says it touched down where nothing is under it =
    put back after 1 s ("stuck"). Rings count only on plausible segments.
20. "Anything else" includes the islet's own spur street and the road's deck (as the contract says): put back.
21. Landing on the islet short of 6 rings: the quest stays (not failed), its count starts again.
22. The score: rings x 100 + up to 300 for the bull's-eye (full within 10 studs, none past 110); the best is saved
    (`profile.skydive.best`), never paid; a crown on the end readout on a new best.
23. The car's spots: the islet (2200, 0.4, 3252) facing west (76 from the bull's-eye, off the target); the put-back
    (2000, 420.4, 5128) on the runway facing south.
24. The rings' look: the Sky Park's 12-segment lens ring, cyan and white; tagged SkyRing, NOT StuntRing (RingService pays
    cash for StuntRings).
25. The kiosk's design (stone, gold, red / white awning, shelves of packs, the PARACHUTES sign, the display canopy, the wind
    sock, crates); crates solid, the small things not.
26. The HUD's place (top centre, a quarter down: clear of the top row, the ping's arrow at the bottom centre and the touch
    controls) and that it shows the ring count only outside the quest (MissionHud counts in it).
27. The hint's words "JUMP: PARACHUTE", once per account (`profile.skydive.hint`), shown through UI/Notice with no icon.
28. The canopy: 7 cells on an arc 9 over the root, the car's paint (a galaxy paint or none = red) in turn with white, two
    dark lines (beams) to the shoulders, unfolding over 0.45 s; the pose angles (`SkydiveConfig.Look.Pose`).
29. The height readout = over the sea (not over what is under you).
30. The profile field's name and shape: `skydive = { chute, dives, best, hint }`.
31. Not enough cash = the game's own "NOT ENOUGH CASH"; a quest card for LEAP OF FAITH without a parachute = "BUY IT FIRST".

## AN HOUR OF REPEATING THE QUEST
$9,000 the first clear, then $2,250 a clear, once per 10 minutes from the last clear: at most 6 repeats an hour =
**$13,500 an hour** after the first; the first hour with the first clear **$20,250** (9,000 + 5 x 2,250). One loop (the
islet back up the Sky Road, ~6,700 studs = ~56 s at stock speed, then a ~47-60 s dive) takes ~2 minutes, so the
10-minute cooldown is the limit, not the drive. Fun dives pay nothing. The parachute ($25,000) is paid back by the first
clear plus about seven repeats. (For scale: the 18 new-city quests' theoretical ceiling is $208,350 an hour; a bank
$50,000 an hour.)

## OFFLINE CHECKS (what ran, what it showed)
- **Compile:** all 17 Luau files (5 new scripts, 9 changed, 2 builders, the sim) compile in Lune 0.10.5's `luau.compile`.
- **`checks\skydive_sim.lua`: 101 passed, 0 failed** (run offline in Lune with Roblox's datatypes; the real SkydiveConfig,
  Skydive and SkydiveService from `stage_skydive\`, everything else faked):
  - A the data (10 rings, need 6, everything inside the dive area, the car spots).
  - B frame-rate independence: 30 / 60 / 120 Hz, the same scripted controls: worst 0.32 studs over 35 s (canopy opened by
    JUMP, turns and the brake) and 0.012 over 15 s (opening by itself at y 90); free fall settles at 55 down / 40 across,
    the canopy at 80 / 4.5.
  - C a perfect flyer (an autopilot) from 20 launches (90 .. 180 studs/s, out 0.1 .. 0.5 s off the runway): every launch
    lands on the islet (23-28 studs from the bull's-eye) with 8-10 rings; all ten in one dive from 11 of them (from a
    stock-speed 110-120 launch out within 0.2 s); every ring passed by some flight.
  - D every ring missed (the same way flown 70 studs outside each): the islet still reached, canopy opened at once or after
    the free fall, 0 rings.
  - E clearances: every ring 160+ from the road's deck (helix sampled every 0.5 deg), 330+ from the rock, 122+ from the
    cables' zone, 144+ from the spur, 180+ from the bend, 121+ from every other ring; no ring in the way between two others.
  - F the service: buying ($10,000 refused and nothing taken; $30,000 bought, $5,000 left; twice refused; the save round
    trip, garbage, NaN, a fresh profile); the bail-out refused 16 ways (no parachute, before / west of / over the zone, the
    road's deck under it, a chase two ways, a race, a lobby, the tutorial, cuffed, an arrest under way, a passenger, a
    passenger asking, another's car, switched off) and taken in the zone; a whole dive judged at 10 Hz from a 60 Hz client
    (10 rings counted = the flight's 10, the islet, score 1,298, the car on the islet facing west, attributes gone, the best
    saved, MissionService told bail / 10 rings / land); a second player untouched; the hint once; the sea, the road's
    deck, a hovering client, a sliding (speed-hacking) client, out of the area and the clock all put back (fade out and in,
    the car at the runway's head facing south, the player seated, nothing left); a claimed landing on nothing put back
    after 1 s; a teleport through a ring not counted, a real pass counted; JUMP opens / the floor opens; a disconnect and a
    death mid-dive and a disconnect during the put-back's fade leave no dive, no car, no queued work.
- **The staged MissionService on fakes (16 / 0; a scratch script, not in the project):** JETT's first talk = the sale card
  ($25,000, PARACHUTE, jett_sell); LEAP OF FAITH can't start without the parachute; ACCEPT with $10,000 refused (NOT
  ENOUGH CASH), with $30,000 bought and the quest started; its start message = rings in the world, 10 frames, need 6, the
  ping at the runway's end; JETT's reminder while it runs; 5 rings + the islet = not cleared, reset, start resent; a ring
  twice counts once; a put-back resets; 7 rings + the islet = cleared, $9,000; then his thanks, then the cooldown.
- **`66b_quests_skydive.lua` on a fake Studio (today's `src\` Missions scripts):** dry 23 checks 0 failed (JETT at
  (2033.0, 420.60, 4690.0), the road 8 ahead, in the fake world); apply wrote, read back, fingerprints kept; check 22 / 0;
  undo gave all three scripts back byte for byte.
- How to run them again offline: Lune at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`
  with a host table `{ read = (path under stage_skydive\) -> text, compile = luau.load with an environment, Vector3, CFrame,
  Color3 }` from `@lune/roblox`, CFrame.lookAt replaced (Lune 0.10.5's lookAt points the wrong way along Z: build it from
  `CFrame.fromMatrix`). In Studio: the header of `checks\skydive_sim.lua` (any idle Studio, edit mode).

## RISKS
- **Escaping the police:** no bail-out in a chase (Heat, ChaseService:isChased) or an arrest. A chase picked in the
  POLICE picker DURING a dive is not refused here: the cops would come for an on-foot diver (not an escape, but untested).
- **Skipping a quest / reaching somewhere unintended:** a dive can't leave the dive area or end anywhere but the islet
  without a put-back; the canopy can't climb (the judge); the islet is reachable by road anyway, so the car put there is
  no shortcut. A teleporting exploiter can end a fun dive on the islet (the car there, a score in their own profile): no
  money, no quest (rings count only on plausible segments).
- **Lag:** three bad samples in a row (0.3 s) put a diver back; a long hitch on a bad connection could do it.
- **Ring sounds in the quest when FLYing the car through a ring:** MissionController predicts passes for any body, so a car
  flown through a ring sounds once with nothing counted (the server judges divers only).
- **The touch jump button under PlatformStand:** Roblox's TouchJump is expected to stay shown (Jumping stays enabled), and
  JumpRequest fires for key, button and pad; not seen. If it hides, the canopy still opens by itself at y 90.
- **Poses:** the joint angles are guesses for R15 (`.Transform` in PreSimulation, after the animations); R6 avatars get
  the canopy but no pose; how they look is unknown.
- **Other files the change rides on:** MissionController / MissionHud treat the quest as a "rings" course (worldRings);
  `build\tools\mission_sim.lua` has never seen kind "skydive" (it may need a line).
- **StreamingEnabled:** the rings are map parts and stream in as you fall toward them; the judge reads data, not parts.
- **The lot and JETT's sidewalk:** read from the place by the builders (they refuse if the lot isn't clear or no Sidewalk
  part is under JETT's planned spot +- 24 along).
- **Wet landing beside the islet:** the islet's terraces are under water; landing on its edge but in the water = the sea.

## WHAT ONLY A PLAY TEST CAN TELL
- The bail-out's feel: the car vanishing, the jump out, how fast EXIT answers in the air; whether the zone's box fits how
  players leave the runway (the car's real gravity and speeds; FLY off the end).
- The free fall's and the canopy's feel: speeds, the opening's jolt, the turn rate, the brake; the camera following a
  belly-down body; phones.
- Whether the ten rings read well from the air and the course is fun (how many players pass 6); the free-fall rings'
  facing; the canopy's look and colours; the pose on real avatars (R15 and the avatar joint upgrade).
- The kiosk's look; JETT's look and spot; the sale card with a price; the HUD pill's place on every device; the hint.
- Landing on the islet (the touch-down, the character getting up), the car appearing beside the target, getting in.
- Others seeing a diver (pose, canopy, smoothness), several divers at once on a low-end phone.
- The put-back's fade and the car at the runway's head.

## THE EXACT ORDER TO PUSH, BUILD AND CHECK (the planning session; never publish)
1. `build\PORT_LOCK.txt` taken (one take for steps 2-6), Studio in edit mode, no play test.
2. Merge if needed: compare each changed `src\` file's size with the base above; if one moved, merge the `SKYDIVE
   2026-11-22` hunks onto it and re-run the compile. Copy the 14 staged scripts into `src\` (the 5 new ones and the 9
   changed ones), `python -I build\tools\pack.py`.
3. ONE push with `build\tools\push_files.lua` (all together: the client's NetDefs, the server's services and the shared
   modules depend on each other): new (pre = nil) `ReplicatedStorage.Shared.SkydiveConfig`, `ReplicatedStorage.Shared.Skydive`,
   `ServerScriptService.Services.SkydiveService`, `StarterPlayer.StarterPlayerScripts.Controllers.SkydiveController`,
   `StarterPlayer.StarterPlayerScripts.UI.SkydiveHud`; changed (pre = the base files) `Shared.NetDefs`, `Shared.NoticeConfig`,
   `Services.DataService`, `Services.CharacterService`, `Services.MissionService`, `Controllers.OnFootController`,
   `Controllers.TalkController`, `UI.TalkPanel`, `UI.Notice`.
4. `_G.MX_REGION = "sky"`; `31_skyshop.lua` "dry" (the lot clear? the ten rings' places) -> "apply" (its checks: kiosk
   <= 90 parts / 2 lights, on the lot, nothing overlapped, rings where the data says, nothing solid within 120 of a ring in
   the place as built); `_G.MX_REGION = nil`.
5. `66b_quests_skydive.lua` "dry" (JETT's spot found? 23 checks) -> "apply"; read Config / Places / Cast back to `src\`
   (`tools\receiver.py`), `pack.py`.
6. `build\map\breakables.lua` is NOT needed (nothing breakable added); `build\tools\verify_all.lua` (Studio = disk).
7. Checks: `checks\skydive_sim.lua` (any idle Studio or offline), `31_skyshop.lua` "check", `66b_quests_skydive.lua`
   "check". Then the user plays it.
- Undo: `66b` "undo", `31_skyshop` "undo", push the 9 bases back, delete the 5 new scripts. A profile keeps `skydive`
  (DataService keeps a field it doesn't know).
- Re-placing a ring after a look: change its row in `SkydiveConfig.Rings.List` (pos, and `face` for a free-fall ring), run
  `checks\skydive_sim.lua` (sections C, D and E say whether the course still flies and clears), push SkydiveConfig, run
  `31_skyshop.lua` "apply" (the ring parts move with the data); the server reads the rings at start (a new server).
