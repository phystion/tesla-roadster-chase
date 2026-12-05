# V3 S: SKYDIVE 3, the server, the rules, the data, the map builders (builder S, 2026-11-26)

Contract: `contracts\V3_skydive_intro.md` (sections 1-5, and 6 S). Stage: `fixes\stage_skydive3\`. Nothing was pushed, nothing
was run in Studio, no MCP tool was called. Builder F's and C's files were not touched.

## Summary

- 10 staged scripts changed (S's list), the two builder copies rewritten / changed, a new sim, a push table.
- `tools\v3_skydive_sim.luau` RUN with Lune 0.10.5 (`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`,
  the exe the earlier jobs' shell scripts name): **189 passed, 0 failed** (about 7 s). By section: A 41, B 1, C 17, D 85, E 10,
  F 6, G 29; 49 whole dives flown and judged in C.
- THE RINGS (the three autopilots of contract 6 S6, through the real `Skydive.step`, judged 10 times a second by the server's
  own pure tests, the boost on the judge's word): **perfect 17 of 18, average 17 of 18, sloppy 13 of 18; all three land on the
  islet (19 / 48 / 53 studs from the bull's-eye); never one bad sample.** Bars: 16 / 13 / 10.
- Every `pre\src\` copy of my ten files equals the project's `src\` today (checked byte for byte at the end of the job).

## 1. Files changed, file by file (line numbers are the staged file's)

### `src\Shared\SkydiveConfig.lua` (the coordinator's `SKYDIVE 3 2026-11-26` block kept as seeded, Intro.Cuts unchanged)
- 81-83: a comment in `Launch`: the ascent is gone; only Pads, Apex, EndSpeed, Arm (server) and Tumble (C's client) are read.
- 179-225: **THE COURSE RE-LAID.** New `SkydiveConfig.Course = { Fall 15, Lead 90, Top 2600, Drop 140, Step 40, Turn 12, Islet,
  Canopy = { {110, 260, 160}, {40, 260, 118}, {340, 260, 82} } }` and `course()` (replaces `stacks()`): the fifteen free-fall rings
  are one winding line (ring 1 is 90 along `Skydive.courseDir` from the apex at y 2600; each next ring 140 lower and 40 across,
  the line turning 12 degrees left at each ring), then three upright rings on a circle of radius 260 round the bull's-eye
  (bearings 110 / 40 / 340 = ESE, NE, NNW; heights 160 / 118 / 82), each facing along the circle (anticlockwise seen from above).
  `stack` is now 1 (the line) / 2 (the canopy's).
- 228: **`Rings.Boost.FallSpeed` 70 -> 45** (FallLift, the canopy's surge, the windows unchanged). Why: on a line whose rings are
  40 studs apart a 70 push threw the body past the next ring (the prototype sweeps: with 70 the average pilot missed every
  third ring; with 45 it holds the line).
- 257-259: the quest's comment (the intro, one dive, the car).
- Unchanged and fixed by the contract: `Enabled = true`, `Launch.Pads[1]` at z 5346, `Intro` (Cuts 17 / 9 / 7 / 6, Early 0.75,
  SkipAfter 0.5, HoldMax 25, Fade 0.3, CarWait 120, Bouncer, Vest), `Mission.Need = 10`, `Shop.Price` 25,000.

### `src\Shared\Skydive.lua`
- 13-14 (header), 90-104: `Skydive.courseDir()` (= `launchDir(1)`: from the runway's pad toward the apex, north-north-east) and
  `Skydive.diveStart() -> (pos, vel, look)` = apex + (0, 3, 0), facing `courseDir`, `Launch.EndSpeed` flat. Used by the
  service, the sim and (if they want) F's hold / C's client. `ascent` / `rideOk` stay, uncalled.

### `src\Server\Services\SkydiveService.lua` (written whole again; 1,397 lines)
- Header 1-60: the SKYDIVE 3 flow and API.
- 100-115: `IntroState`, `WaitState`; `DiveState` gains `car` (the islet car), `start` (the settle test), `intro`.
- 162-180: the profile's `seen` flag (sanitized).
- 202-208: `busy()` = a dive, a put-back, an intro or a car wait (every start refuses on it).
- 274-333: **THE LIFEJACKET** `vestOn` / `vestOff`: clones `RoadsterAssets.SkyProps.LifeJacket`, scales it by
  `max(torso.X / 2, torso.Z / 1)` (clamped 0.4 .. 3), `PivotTo(UpperTorso.CFrame)` (R6 `Torso` as a fallback), every part
  unanchored, Massless, CanCollide / CanQuery / CanTouch off, no shadow, a `Weld` (explicit C0, not a WeldConstraint) to the
  torso; Model named `SkyVest` in the character. Put on at EVERY dive's start (the intro's and the old bail-out's), taken off
  when the car is driven / the wait ends / the put-back places the car / a drop.
- 336-350: `radioBack` = `RadioService:handBack(player, car)` (uncarry as fallback).
- 400-455: `blockedStart(player, car, needCar)`: as before, plus `busy()`, and for a talk no car needed; riding along in someone
  else's car refuses ("busy").
- 529-578: `bail` (the old way in, EXIT / the edge): unchanged in what it does, minus the `auto` branch (the ride is gone).
- 581-595: `canLaunch` (a pad's checks) kept.
- 598-668: `groundOf`, **`take`** (Intro.Fade s in: the radio carried if seated, unseated, the car despawned, the root
  anchored where it stands; where the car stood is kept), `unhold`.
- 670-695: **`endIntro(why)`**: `introEnd { why }`, the root free, SkyIntro cleared, the focus the body's, the radio back.
- 697-759: **`SkydiveService:intro(player, from, pad?)`**: the refusals (Notice each), the cut ("full" sets `seen`), SkyIntro =
  server time, Net `intro { cut, pad, skip, t0, apex }`, the take after Intro.Fade.
- 761-817: `putIsletCar`, **`startDive`**: the body at `diveStart()`, the dive state, SkyPaint (the taken car's), Skydive =
  "Fall" then SkyIntro cleared, the focus, the dive count / hint, the vest, Net `start { ..., auto = true, intro = true }`, the
  quest's "bail", then the islet car (`Car.Islet`) put down (after Skydive is set, so RadioService keeps the radio with the diver).
- 819-847: `ready` / `skip` / `dive` (section 3.3-3.4 of the contract exactly: dive from `Cuts - Early`, skip when allowed and
  after `SkipAfter`, the hold then begins at once).
- 849-958: the pads (`tryLaunch` / `onBuy` now start the intro), the edge (SKYDIVE 2b) unchanged.
- 989-1035: `finishWait` and **`landIslet`**: SkyCar = true (set before Skydive is cleared), the car put again if it is gone,
  Net `end` + `need`, `enough`; the quest's "land" with `enough` and the car's position.
- 1037-1087: `putBack`: as before + the vest off and the radio handed back under the fade.
- 1089-1110: `drop` (any stage: intro, dive, wait).
- 1133-1213: the judge: the islet car is the dive's own (`has ~= st.car`); **the settle test** (below).
- 1215-1243: `judgeIntro` (the body gone = "gone"; a race or the tutorial = "taken"; the hold's focus; HoldMax by itself),
  `judgeWait` (driving their own car = "car"; the character gone = "gone"; CarWait = "wait").
- 1245-1275: `tick` = pads, edge, intros, dives, waits.

### `src\Server\Services\MissionService.lua` (hunks `SKYDIVE 3 2026-11-26`)
- 129: `Active.carWait: boolean?`.
- 1792-1796: the comment of the skydive block.
- 1819, 1853: "bail" / "putback" clear `carWait`.
- 1833-1851: **"land" with `count >= goal` no longer clears**: `carWait = true`, the "start" message sent again with the car's
  position as its approach (the client's own approach ping, `Rules.multiPing`), `approach` put back to pad 1 at once. **New kind
  "car"**: with `carWait`, `complete(player, st)` (pay, JETT's thanks, as every quest).
- 2091-2103: `skyIntro(player)` = `SkydiveService:intro(player, "talk")` under a pcall.
- 2132-2134 (`acceptSale`, the parachute's card) and 2171-2174 (`onAccept`, LEAP OF FAITH's own card): the intro right after
  `start(...)` succeeds. The goal 10 comes from the generator's `need = 10` (`a.goal = m.need`); the quest's ping before a dive
  is pad 1 (the existing `a.approach = K.Launch.Pads[1].pos`).

### `src\Server\Services\CharacterService.lua`
- 608-609: `diving()` adds `SkyIntro` (CALL CAR, DESPAWN, ride along refused).
- 642-644: `onEnter` refuses while `diving()` (the intro, a dive, the put-back); SkyCar is no block (the player must ENTER then).
- 679: `onExit` refuses while `SkyIntro` (as SkyRide).

### `src\Server\Services\ChaseService.lua`
- 482 (`startChase`), 891 (`setMode`): `SkyIntro` beside `Skydive` / `SkyRide`.

### `src\Server\Services\ActivityService.lua`
- 174 (`busy`): `SkyIntro` beside `SkyRide`.

### `src\Server\Services\VehicleService.lua`
- 1174-1176: the sanity loop's skydive allowance adds `SkyIntro`.
- 1307-1315, 1333, 1372-1380: `skyBusy()` (SkyIntro or Skydive set): the "Despawn", "EnterGarage", "ResetCar" and "ToRoad"
  remotes do nothing while it holds (nothing may move or take the player's car mid-intro or mid-dive / put-back).

### `src\Server\Services\RadioService.lua`
- 287-320: `skyHolds(player)` (Skydive "Fall" / "Canopy", SkyIntro or SkyCar), `applyKeep` (the old lines of `onCar` that put the
  last song into a new car, now a function), **`RadioService:handBack(player, car?)`**.
- 402-416 (`onCar`): a new car while `skyHolds` does NOT take the carried radio (it attaches off); otherwise exactly as before.
  Why: the islet car is now spawned at the dive's START, and the old `onCar` would have pulled the song out of the diver into a
  car 2,800 studs below.

### `src\Shared\NetDefs.lua`
- 89-90, 134-137: comments only ("ready" / "skip" / "dive"; "intro", "introEnd", start's `intro`, end's `need` / `enough`). Rate
  unchanged (6).

### `build\66b_quests_skydive.lua` (the generator copy)
- 11-13 (header), 38: **`need = 10`**.
- 54-63: JETT's lines (4 .. 16 words each, only JETT, no brand):
  - hello: "Highest runway in the world, and I teach people to leave it." / "Grab a parachute and my bouncer throws you sky high."
  - sell: "Nobody leaves my runway without a parachute. Twenty-five grand." / "Vest on, then my bouncer does the rest. Ten rings, then the islet!"
  - offer (the accept sends you up): "Vest on. My bouncer does the rest." / "Fall through ten of my rings, then land on the islet."
  - progress: "Ten of my rings, then back in your car on the islet!" / "Missed? My SKYDIVE pad by the bouncer sends you up again."
  - done: "Ten rings and a clean landing. You were born to fall."
- 199-201: the generated Missions comment for the new flow.
- 245 / 297-312 (checks): need 10; 18 rings and 10 a majority; `Enabled` true; the lines hold "ten", "vest", "bouncer", "car"
  and none of "six", "ride up", "flies you".
- **Its "apply" fits today's Missions scripts**: every anchor (`\tSpots = {`, `Cast.People = {`, `Config.People = {`,
  `Config.Hello = {`, `Config.Missions = {`, `Config.Convos = {`, `"getaway",\n}`) occurs exactly once in the staged Config /
  Places / Cast (= today's src) and outside the ROBBERY PLACES block; JETT / leapoffaith / MXSKY are absent (the "undo" state).

### `build\81_skydive_launch.lua` (rewritten; 858 lines)
- Pads (pad 1 now from the pushed config, z 5346; its arrow points along the runway at the bouncer), rings (18, the line cyan,
  the canopy's gold), as before.
- **THE BOUNCER**: a clone of `ServerStorage.ToolboxProps.SkyIntake.Bouncer`, refused if it holds any script; the mesh found by
  name `Meshes/HIELERA`; placed so its local +X is world +Z (the mat, its -X end, toward -Z), its bottom `Sink` under the runway's
  top, centred on `Intro.Bouncer.Centre`; mesh not solid / not queried / not touched (shadow kept: it is big); the collision
  parts kept solid AND queryable (the car's ground rays), CanTouch off, no shadow; lights / scripts / click detectors / prompts
  removed; PrimaryPart = the mesh; `WorldPivot = CFrame.new(Centre)` (identity: its +Z toward the runway's end); attributes
  `Bouncer = true`, `AssetId`; Persistent.
- **THE LIFEJACKET** asset `ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket` with its fitting frame MEASURED at run time
  (`vestFrame`, below), printed under "MEASURED IN STUDIO"; `_G.SKY3_VEST = { front = "+Z", up = "+Y" }` overrides it.
- Checks ("check", and after "apply"): the pads; nothing solid within 120 of any ring; the bouncer where the data says, its
  pivot, no script / light; **the castle's solid top under `Intro.Bouncer.Mat` measured by a ray (printed beside the data's
  421.96)**; **90 rays along +Z every stud across the runway at +1.2 / +2.5 / +4.0 must leave no open lane 5 studs wide**; the
  castle's solid x-span against the kerbs (printed); nothing else solid in its box; the vest asset's flags; **the vest put on a
  default R15 body made in Studio (`CreateHumanoidModelFromDescription`) and its box against the torso printed**.
- Undo: removes our folder (attribute `SkyBuild = 3`) and the SkyProps folder if ours; puts back only what THIS builder took
  out (attribute `SkyTook = 3`).
- **Which folder it assumes: none.** "apply" builds `Map.MXLand.Skydive2` fresh. If a `Skydive2` without `SkyBuild = 3` stands
  under `Map.MXLand` (SKYDIVE 2's, if the coordinator moved it back) it is kept in `ServerStorage.MXRemoved.Skydive3`.
  `ServerStorage.MXRemoved.SkydiveOff` is never touched. So the coordinator need NOT move SKYDIVE 2's folder back.

### New
- `tools\v3_skydive_sim.luau` (sections in its header).
- `fixes\stage_skydive3\push_rows.lua` (my 10 rows only; the coordinator merges F's and C's).

## 2. Run order in Studio (the coordinator)

1. Push ONE table: my `push_rows.lua` + F's + C's rows (`build/tools/push_files.lua`, dry then real). First check every
   `pre` still equals Studio.
2. `C.run("fixes/stage_skydive3/build/66b_quests_skydive.lua", "dry")` (any region), read its CHECKS (expect 0 failed), then
   `"apply"`. It reads the PUSHED SkydiveConfig (Enabled, Need 10, 18 rings), so it must come after step 1.
3. `_G.MX_REGION = "sky"`; `C.run("fixes/stage_skydive3/build/81_skydive_launch.lua", "dry")`: READ "MEASURED IN STUDIO" (the
   bouncer's mesh size, the vest's parts and the frame the rule chose; if the front / up is wrong, set `_G.SKY3_VEST` and dry
   again); then `"apply"` (its checks run at the end); `"check"` any time.
4. Undo, reverse order: 81 `"undo"`, 66b `"undo"`, push the ten `pre\src\` files back.

## 3. The course's numbers

| ring | position | way through |
|---|---|---|
| 1 | (2687, 2600, 3818) | down |
| 2 | (2695, 2460, 3779) | down |
| 3 | (2695, 2320, 3739) | down |
| 4 | (2687, 2180, 3700) | down |
| 5 | (2671, 2040, 3663) | down |
| 6 | (2648, 1900, 3631) | down |
| 7 | (2618, 1760, 3604) | down |
| 8 | (2584, 1620, 3584) | down |
| 9 | (2546, 1480, 3571) | down |
| 10 | (2506, 1340, 3567) | down |
| 11 | (2466, 1200, 3571) | down |
| 12 | (2428, 1060, 3583) | down |
| 13 | (2393, 920, 3603) | down |
| 14 | (2363, 780, 3630) | down |
| 15 | (2340, 640, 3662) | down |
| 16 | (2504, 160, 3389) | (0.34, 0, -0.94) |
| 17 | (2427, 118, 3101) | (-0.77, 0, -0.64) |
| 18 | (2171, 82, 3056) | (-0.94, 0, 0.34) |

- The line: 140 down and 40 across a ring (about 1.75 s apart at the neutral sink, 23 studs/s across: inside a 50 % track's
  40); it starts north-north-east (the dive's start way) and hooks left round toward the islet (the heading turns 156 degrees
  from ring 1 to ring 15). Ring 15 is at y 640 (over the cut-away floor 400).
- The canopy's three: 318 studs round and 42 down (16 -> 17), 272 round and 36 down (17 -> 18): a glide of 0.132, between the
  plain canopy (0.113) and the sped-up one (0.200). All on the islet's east side (its west is the islet's street and the road
  on piers, inside the 120-stud check boxes).
- Every ring passes SKYDIVE 2's placement checks (dive area, open sea, 120+ from the road up, the rock, the bend, the pier, the
  spur, 94+ between rings).

## 4. The three autopilots (sim section C)

| pilot | late | stick | rings | which | landing |
|---|---|---|---|---|---|
| perfect | 0 | 100 % | 17 | 1-15, 17, 18 | islet, 19 from the bull's-eye |
| average | 0.35 s | 70 % | 17 | 1-16, 18 | islet, 48 |
| sloppy (misses ring 1 on purpose, aims 120 beside it) | 0.6 s | 50 % | 13 | 4-11, 13-16, 18 | islet, 53 |

- How a pilot flies: it sees its own dive state `late` s old; in free fall it tracks at the next ring it can still reach (it
  gives up one it cannot and looks at the next, as a player would), the stick share caps the move; it opens at y 300 over a
  point 250 before ring 16; under the canopy it flies each ring from its approach side, then lands: straight in on a glide it
  can make, weaving either side of the line when a little high, flying away and back when far too high. The stick share
  caps every canopy input too.
- Nudged (lag x0.85 .. 1.15, stick x0.93 .. 1.07, 9 runs each): average worst 15, 9 / 9 on the islet; **sloppy worst 12, but
  only 6 / 9 on the islet** (a 50 % turn circles 131 studs wide, more than the islet's 110: a late, weak pilot that arrives high
  can overshoot it; the sim reports this, it does not judge it).
- Every extreme held all the way down (dive / track / flare 8 ways, hands off, circling on the brake and sped up, a switch
  whenever allowed): never struck by the judge. The cheats (teleport, too fast, climbing, hovering) caught.

## 5. What the sim proves about the service (section D; the real staged SkydiveService on fakes)

The intro from a talk on foot (cut "full" once, `seen` set, then "run"), from pad 1 ("bounce", the radio carried at the take)
and pad 2 ("jets"); the take at Intro.Fade (not before); no dive before `Cuts - Early`; no skip of "full", none before
SkipAfter; a skip then the dive at once; HoldMax by itself; the focus at the hold; the dive's start (position, facing, speed,
attributes, the vest welded, massless, no collisions; the islet car spawned while Skydive is set; the start payload); a whole
dive through the real judge to the islet (17 rings, need 10, enough); the car not taken for "another system"; SkyCar; ENTER
-> SkyCar cleared, the quest told ("car", enough), the radio handed back into that car; the refusals (chase, race, tutorial,
cuffed, passenger, a second intro, no parachute, another quest on a pad); a pad's card and BUY -> the intro; a short landing
(enough = false) and the wait running out; a reset while the car is owed; a death mid-dive; a reset before and a death after
the take; a race taking the player mid-intro and mid-dive; a leave mid-intro; the put-back; a new intro refused during a
put-back, a car wait and a dive; a client 0.6 s late reaching the apex (not struck) and one that never gets there (put back
after the settle time); the old bail-out and the edge. After every one: no skydive attribute, the root not anchored, the
focus nil, no SkyVest, no state left.

Sections E (MissionService's skydive block cut out and run) and F (the staged RadioService) as in the header.

## 6. Every guess and every number that is mine

- The course: Lead 90, Top 2600, Drop 140, Step 40, Turn 12 (left), the canopy's bearings 110 / 40 / 340, radius 260,
  heights 160 / 118 / 82. Found by sweeping the three autopilots over the space (prototype, not shipped).
- `Rings.Boost.FallSpeed` 70 -> 45.
- The dive's start faces `Skydive.courseDir()` (pad 1's launch way) for EVERY cut, "jets" too ("facing along Skydive.launchDir
  (toward the course)"): launchDir(2) points away from the course. **F's hold should face the same way.**
- The settle test: a sample more than 200 studs from where the server put the body is not judged for up to 2.0 s after the
  start (the client catching up with the server's move); after that it is judged as any.
- The vest: scale = max(torso width / 2, torso depth / 1) clamped 0.4 .. 3; the fitting frame's rule (front = toward the black
  strap along the red body's thin axis; up = away from the strap along the other axis it is furthest off; the origin puts the
  vest's top 0.05 over a 1.6-tall UpperTorso's top). Unmeasured until the builder runs.
- The vest also goes on for the old way in (EXIT in the jump zone) and comes off the same ways.
- A death or reset while the car is owed clears the quest if the rings were enough (the contract says so for the wait running
  out; I extended it to a death).
- An intro called off by a race ("taken") or a death puts no car back (the race / a respawn places the player).
- The bouncer check's open-lane limit: 5 studs.
- The sim's pilots' manners (give-up rule, OPEN_Y 300, LEAD 250, the landing pattern).

## 7. What I could not verify

- Nothing ran in Studio or on a client. In particular: the builder's two Toolbox clones (the bouncer's real collision parts, the
  mat's real height, a car really stopped by the castle; the vest's frame), `CreateHumanoidModelFromDescription` in edit mode,
  the 66b "apply".
- A server move of a client-owned character right after unanchoring its root (network ownership coming back, no snap-back):
  the settle test covers a short lag, not a fight.
- The anchored root for up to ~42 s (Cuts 17 + HoldMax 25) on a client-owned character; the vest's welds against C's
  procedural body animation.
- The radio in the real game (F ran the staged RadioService on fakes only).
- MissionService as a whole (only its skydive block ran): the accept paths with TalkController's card closing; the "start"
  message resent at an enough landing.
- Streaming at the hold (the focus moves at `holdAt` or on "ready").

## 8. Faults found and not fixed / to know

1. **The bouncer closes the old way in.** Driving off the runway's end (EXIT or the SKYDIVE 2b edge) needs the end open; the
   castle now stands across it (by the contract). The code of the old way in is kept and works (sim), but a car reaches the
   jump zone only by flying or squeezing past the castle's sides (the builder prints the side gaps).
2. **While the car is owed, the client's quest card reads 0 / 10**: the "start" message is resent to move the ping to the car,
   and the client's "start" handler resets its count (it ignores `got`). It also plays the start sound and calls
   QuestRevealController's `onStart` (SKYDIVE 2's short-landing reset already did the same).
3. **During the dive the quest's ping still points at pad 1** until the first ring is passed (`Rules.multiPing` drops the ping at
   count > 0). Not changed: resending "start" at the dive's start would play the start sound over the dive.
4. While the radio is carried, `ownCar(player)` finds the islet car's (off) radio: the RadioStation / RadioSkip / RadioSong /
   RadioPower remotes act on that car, not on the song the diver hears. C's RadioController decides what the player can press
   meanwhile.
5. Intro.Fade 0.3 s is measured from the server's send: on a slow connection the car may vanish before the client's screen is
   black (the client's film starts later than the server's clock).
6. `tools\v2_skydive_sim.luau` no longer fits the staged modules (it expects the ascent, the stacks, need 6).
7. `31_skyshop.lua "apply"` would stand the old ten rings again (as before).
8. The sloppy pilot's landing is sensitive to its lag and stick (6 of 9 nudged runs on the islet).
9. A player who never opens the canopy is opened at y 220 and loses about 40 in the opening's jolt: ring 16 (y 160) is still
   below them but only from close by; the autopilots open at 300.
