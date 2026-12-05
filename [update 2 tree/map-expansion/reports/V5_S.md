# V5 (GLIDERS), JOB S: the server, the shared rules, the data, the two map builders (2026-11-28)

Contract `contracts\V5b_gliders_build.md`; specification `reports\V5_design.md` (job S = section 9); sounds `reports\V5_sounds.md`.
Everything is in the stage `fixes\stage_v5\`. Nothing was written into the project's `src\`, nothing touched Studio or an MCP
tool, no play test, no upload. Hunks are marked `V5 2026-11-28`; `--!strict` kept where it was; no new remote.

No file outside job S's list was written in the stage. New files of mine are check tools only (below) and `push_rows.lua`.

## 1. Files, function by function (bytes: today's pre -> staged)

| file | bytes |
|---|---|
| `src\Shared\Config.lua` | 53,082 -> 56,443 |
| `src\Shared\SkydiveConfig.lua` | 38,943 -> 46,023 |
| `src\Shared\Skydive.lua` | 32,929 -> 34,638 |
| `src\Shared\AdminAbuse\SkyConfig.lua` | 12,010 -> 14,181 |
| `src\Shared\NetDefs.lua` (comments only) | 18,347 -> 19,672 |
| `src\Server\Services\SkydiveService.lua` | 63,680 -> 75,513 |
| `src\Server\Services\MissionService.lua` | 95,675 -> 94,765 |
| `src\Server\Services\AdminAbuseService.lua` | 42,343 -> 44,863 |
| `src\Server\Lib\AdminSky.lua` | 17,160 -> 23,302 |
| `build\81_skydive_launch.lua` | 51,418 -> 59,288 |
| `build\66b_quests_skydive.lua` | 24,597 -> 25,618 |
| `push_rows.lua` (new: every job's 33 rows) | 5,757 |

**Shared/Config**
- `Config.Cosmetics.Glider` (NEW, after Interior): the nine rows of design G1 in catalogue order (Classic, Dome, Para, Kite,
  Delta, Twin, Checker, Neon, Admin): `id, name, color, accent, third?, rarity, cost, style, anim?, card = 0, event?`. Names are
  title case (`Classic`, `Sunset Dome`, ...: the shop upper-cases names, as every other row). CLASSIC `cost = 25000` written as
  a number (= `SkydiveConfig.Shop.Price`; Config does not require SkydiveConfig: a check proves they agree). No default, crate,
  robux, pass or stat. Not in `SlotOrder`.
- `Config.AnimPalettes.gliderNeon = { period = 3.0, colors = { {255,60,200}, {150,80,255}, {60,230,255} } }`.
- `Config.newProfile`: a slot's item is owned and equipped only when its row is `default = true`. The eleven old slots come out
  identical (checked against today's `newProfile`); `owned.Glider = {}`, `equipped.Glider = nil`. `defaultItem` unchanged.

**Shared/SkydiveConfig**
- `Shop`: `Convo` and `StartsQuest` removed; `Price 25000` and `OfferId` kept (OfferId only recognises an old client's ACCEPT);
  `Title` "GLIDER" (no card shows it).
- `Intro.Cuts`: full 17.0 -> 20.2, event 19.2 -> 25.8 (run 9, bounce 7, jets 6 unchanged).
- `Canopy`: `OpenMaxY`, `CutMinY` removed; `Cooldown` 1.5 -> 0.35; NEW `AutoOpenH = 60`, `Ray = 300` (the client's ray length,
  design D10's number given a name).
- `Judge`: `MaxTime` 540 -> 1500; `OpenSlack` removed; NEW `SwitchSlack = 0.1` (the server's debounce slack, was a local 0.4).
- `Rings.Kinds[k]`: `sfx` + `pitch` on every kind (big / easy / breakout / canopy -> ringSoft; slalom / hard / gate / gap / mover
  -> ringSharp; chain -> ringChain with `pitchStep = 0.06`). Pitches are mine: big 1.0, easy 1.05, breakout 0.95, canopy 0.9,
  slalom 1.0, hard 1.1, gate 0.95, gap 0.9, mover 1.05, chain 1.0.
- `Mission.Need = 20` (a plain number).
- NEW `Free = { AirProbe = 16, Out = (0, 4.7, -1), Up = 8 }`.
- NEW `Bounce = { Centre (2000, 425.4, 5361.2), Size (30, 10, 6), V -30, U 250, MinSpeed 30, MaxAngle 55, KickGap 0.3,
  SoftLand 18, SoftAcc 1260, SeeNear 45, SeeRise 150, Again 1.5 }` (design section 8 exactly).
- NEW `Sfx`: the 29 rows of V5_sounds.md, each `{ id = 0, volume, pitch = 1, loop, start = 0 }`, volumes from its tables, loops
  = windFall, windCanopy, flutter, windSky.

**Shared/Skydive**
- `Dive` + `floor?`, `noAuto?`; `newDive` sets `floor = nil, noAuto = false`.
- `canOpen` / `canCut`: the Cooldown only (no height).
- NEW `Skydive.floorOf(d)` (= `d.floor` or `AutoOpenY`), NEW `Skydive.markSwitch(d)` (sets `noAuto` when `d.p.Y <= floorOf(d)`).
- `Skydive.step`: with `noAuto` the fall is stepped with no auto-open; otherwise the crossing search runs at `floorOf(d)`.

**Shared/AdminAbuse/SkyConfig**
- `Goal = 20`, `goal()` returns it (`GoalPerNeed` gone). Marks 1..9 as today; `Marks[10] = { at = 1.0, land = true, glider =
  "Admin", rims = true }`. NEW `GliderSlot`, `GliderId`, `ringMarks()` (9), `landMark()` (10). `isPrize(mark)` = `mark.land ==
  true`. `gifts(n)` adds `glider`. `barSpec()` adds `prizeGlider = "Admin"`, `landMark`, `ringMarks`. `marksPassed` stays the plain
  count.

**Server/Services/SkydiveService**
- Requires `Shared/Config` (the Glider rows; never `Shared/Gliders`).
- `owns` = owns a Glider row; NEW `gliderOf`, `give(player, id, why)` (owned, equipped if none, pushed, Net "AdminAbuse"
  "skyGlider" { id, why }; false when owned already or unknown), `migrate(profile)` (run by the sanitizer after `sanitize`).
- REMOVED: `lend`, `lentTo`, the `lent` table, `buy`, `onBuy`; the "buy" word is ignored; Net "offer" is never sent.
- `tryLaunch`: no glider -> `tell("needGlider")` once per stop. `NOTICE.chute = "needGlider"` (an intro refused for want of a
  glider says so).
- `setLook` (NEW): SkyPaint + SkyGlider at every dive's start (startDive, bail, the free dive); `clearAttrs` clears SkyGlider and
  SkyFree too; Net "start" carries `glider`.
- `canBail`: inside JumpZone unchanged; outside it THE FREE DIVE (owns -> blockedStart -> `freeBlocked` (SkyIntro, AdminCine,
  AdminEvent, AdminRun) -> `airborneFree` (Free.AirProbe, water = nothing)) returns `(true, "free")`; any refusal returns
  `(false, "zone")` = today's EXIT.
- `bail`: `kind == "free"` -> NEW `bailFree` (radio carried, unseat, the body at chassis x Free.Out, velocity + Free.Up, car kept
  as `st.car`, Skydive Fall / SkyPaint / SkyGlider / SkyFree, no far focus, vest, countDive, Net "start" { free = true, total 0,
  need 0, glider }, no missionEvent).
- `judge`: no ring for a free dive; a free dive's branch (strikes / `inWorld` (Map WorldMin / WorldMax: x, z, y below) / MaxTime /
  classify / a claimed landing) ends in NEW `endFree` (attributes cleared, vest off, radio back, focus off, Net "end" { result =
  "free", where }); the course dive's fallback auto-open only `not st.noAuto`.
- `onSkydive`: "open" / "cut" at any height with `Cooldown - Judge.SwitchSlack`; a hand switch from a root at or under
  AutoOpenY sets `st.noAuto`. `drop`: no missionEvent for a free dive. `onLeave`: no `lent`. `debug` + `free`, `noAuto`.

**Server/Services/MissionService**
- `onTalk`: the sale block removed (JETT offers as any giver).
- `acceptSale` removed. `onAccept`: an ACCEPT with `Shop.OfferId` -> "needGlider" when no glider, else nothing; `needs ==
  "parachute"` without a glider -> "needGlider" (was "buyFirst"). Header note.

**Server/Lib/AdminSky**
- `lend` and its five calls removed; NEW `giveGlider` (CLASSIC via `SD:give(.., "event")`) before the film's order and in
  `stepPlayer` (see departures).
- `grant`: a mark's `glider` owned, equipped only when none is.
- `onDive`: "ring" pays `min(marksPassed, ringMarks())`; "land" (in time) -> `payLanding` (the ring marks first if a step failed,
  then mark 10 written first, granted, pushed, skyPaid { 10, 10 }); late landers handled first.
- `finish(why)`: a member who was in it, in an intro or a dive, with rings >= goal and paid < 10 goes to `late` (attributes kept);
  others get `sendOver` at once. `sendOver` adds `glider` once mark 10 is paid. `step`: `stepLate` (MaxTime, or no longer diving);
  the loop runs on while `late` is not empty. `join` skips a late lander. `leave` clears a late lander. `debug` + `late`.

**Server/Services/AdminAbuseService**
- NEW `commands.panel` + `panelLayout` (finite clamps ax / ay 0..1, k 0.6..1.6, h 0 or 120..4000; order = known `Config.Panel`
  ids, no duplicate, at most 40; `profile.adminPanel = clean`; no push). `onCommand`: "panel" runs behind `isAdmin` and does
  NOT use up `CommandGap` (see departures). Header note. No other command changed.

**Shared/NetDefs**: comments only (the "panel" word, "buy" ignored, "skyGlider", skyOver + glider, "start" + glider / free,
"end" result "free", "offer" never sent). Names and rates unchanged (the a2 carry proves the code lines are identical).

**build/66b_quests_skydive.lua**: QUEST need 20, NEED_WORD "twenty"; `jett_sell` gone; the design's four lines; its `verify`:
need 20 = Mission.Need (at most 45), no Shop.Convo and no jett_sell in the place, the pushed SkydiveConfig is V5's (no OpenMaxY,
Cooldown 0.35, Sfx), the words twenty / glider / target / cloud / vest / bouncer, never parachute / twenty-three / ten / six.

**build/81_skydive_launch.lua**: SkyBuild 5 (3 / 4 its own); refuses a pushed SkydiveConfig without `Bounce` / `markSwitch`;
`BOARD` (pad 1 (0, 26, -7), pad 2 (0, 20, 0)), `BOARD_FAR` 420, AlwaysOnTop false, LightInfluence 0; THE BOUNCE ZONE
`Skydive2.Bounce.BounceZone` (tag RaceLaunch, invisible, no collide / query / touch, no shadow, CFrame set before parenting,
LookVector +Z, attributes from `bounceAttrs(SkydiveConfig.Bounce)`); the kiosk's sign GLIDERS with `TextWas` (undo puts it back);
its `runChecks` adds: Bounce.Centre on the castle's face, the zone's place / flags / attributes, each board's offset / flags and
nothing of the map in a 20 x 6 x 4 box round it, the kiosk's word.

## 2. Checks (Lune 0.10.5; every file parses by `luau.compile`)

| check | result |
|---|---|
| `fixes\stage_v5\checks\v5_s_compile.luau` (job S's 11 files) | 11 ok, 0 failed |
| `tools\v5_s_sim.luau` (NEW: G N R F S P X B Z, see its header) | 213 passed, 0 failed |
| `tools\v5_s_a2sim.luau` (= `a2_sky_sim.luau` carried) | 202 passed, 0 failed |
| `tools\v5_s_v4sim.luau` (= `v4_skydive_sim.luau` carried) quick | 116 passed, 0 failed |
| `tools\v5_s_v4sim.luau` full | 313 passed, 0 failed (75 dives; V5's slowest glide 1,434 s, SKYDIVE 4's slowest dive 356 s, MaxTime 1500) |

Helpers: `tools\v5_s_config.luau` (loads a Config.lua with the project's DriveConfig), `tools\v5_s_pilot.luau` (= v4_pilot with
`K.Canopy.OpenMaxY or 1400`: the autopilot keeps its own "open for the gold rings under 1,400" rule, so its flights are SKYDIVE
4's). `tools\v4_pilot.luau`, `a2_sky_sim.luau`, `v4_skydive_sim.luau` themselves are untouched.

What the new sim proves (all on the staged files): the nine rows and the ladder; `newProfile` identical for the eleven old slots,
every other field identical, Glider empty; `lookAttributes` identical to today's; the migration (chute -> Classic owned + equipped,
idempotent over three runs, nothing taken, an owned equip kept, an unowned equip re-derived, an unknown id kept); owns / gliderOf;
a buy / re-buy / not-enough-cash / the chase's fine kept / equip unowned / the Admin row / Neon bought and equipped through the
project's REAL GarageService; needGlider once per stop on a pad (and again after leaving the pad), no "offer", "buy" ignored, the
pad's intro with a glider, SkyGlider = the owned one, cleared at the end; MissionService's own onTalk / onAccept (cut out of the
staged file): JETT's talk is his quest's offer with no price, ACCEPT with no glider = needGlider and nothing started, an old sale
card's id = needGlider / nothing, ACCEPT with a glider starts the quest and the intro; `give` once, skyGlider, the equipped one kept,
no lend / lentTo / buy / onBuy / "offer" left in the server's code; AdminSky: CLASSIC to a member put straight in, the ring marks
at 2..18, mark 10 never by a ring (20 and 22 rings: paid 9), paid by a landing with 20+, written before its reward (the Admin
glider and the rims written with paid already 10), once, a landing under 20 pays nothing, a put-back keeps the count; late landers
after "time" (paid on landing, then skyOver with glider; put back: skyOver with paid 9; landing unheard: skyOver at the next step;
past MaxTime: skyOver), after "stop", after "replaced" (paid for the old event, joined to the new one only after); THE FREE DIVE
(canBail out of the zone true / "free"; no glider = today's EXIT; refused in a chase, a race, the tutorial, cuffed, with a
passenger, in MONEY RUN, the CIA run, a skydive film, an Admin film, not driving; 12 over a street refused, 20 over it allowed,
over water allowed; inside the zone today's bail; the body at chassis x Out with v + Up; the car not despawned, nothing spawned;
the attributes and the "start" payload; no far focus ever; no missionEvent from start to end; flown through the real step at x
8,000 (outside the dive Area): never "area", no server auto-open, the sea = endFree "sea" with no put-back; WorldMax x = "bounds";
a body at y 1,200 still in the world; teleports = "judge"; MaxTime = "time"; a claimed landing = "land"; a death = dropped);
the switch (open at 10,000 taken, cut at once / at 0.2 s refused, at 0.3 s taken, open and close at 100 taken, a hand close under
220 never re-opened by the judge, one above 220 re-opened at 220; Skydive's step opens at 220 with no floor, at 480 with d.floor
480, never after markSwitch under the floor); commands.panel (clamps, NaN / inf, h's ranges, unknown / duplicate / long orders, a
non-admin refused and logged, a command right after a panel save runs); the Sfx table and the ring kinds' sounds, Bounce / Free /
Canopy / Judge / Cuts / Need / Shop numbers; the builders compile and their data (66b's row and lines evaluated from the text;
81's boards, the zone's attributes evaluated from `bounceAttrs`, the zone's flags, the kiosk, SkyBuild 5); job S's files marked,
`--!strict` kept, pre = the project's src, no non-ASCII; every staged file of every job has a push row.

Carried checks (design section 10): v4: Need 20, open at 10,000 / 2,000 taken, the 0.35 debounce, a cut at once refused, no pad
card (needGlider once, "buy" ignored), the intro without a glider = needGlider, start.glider, MaxTime 1500 with both the old
slowest dive and V5's slowest glide (the glider open from the apex, braked and circling; the design's 1,434 s), `markSwitch` /
`floorOf` exist. a2: goal 20, marks 2..20, ringMarks / landMark, mark 10 = the landing (Admin glider + rims), gifts' glider, cut
25.8 (fromFor, the PLAY's from / until), the first dive's landing pays mark 10 (skyPaid { 10, 10 }, Admin owned, Classic kept
equipped), skyOver goal 20 + glider; lend -> give (a stand-in in the fake profile where the old scenarios lend); **its section E
(MONEY RUN and the CIA run: the same calls as today's AdminAbuseService in all 14 scenarios) holds against today's file**.

Not run by me: 66b "check" and 81 "check" (Studio only: they read the place); the other jobs' checks (`checks\v5_d_*`,
`v5_intro_check`, `v5_u_*`: theirs, and their files were changing while I worked).

## 3. Numbers and guesses that are mine

- The ring kinds' pitches (section 1) and `chain.pitchStep` 0.06 (the design's).
- `Canopy.Ray = 300` (the design's 300 given a config name), `Judge.SwitchSlack = 0.1` (the design's SLACK as a config row).
- Glider names in title case (the design's table shows them in capitals: the shop upper-cases).
- The free dive asks the server to stream around the point 60 under the body (see departures).

## 4. Where I left the design, and why

1. **AdminSky also gives CLASSIC in `stepPlayer`** (a member put straight in with no film: tries used up, too little time left,
   a film already seen), not only before the film's order. The lent parachute reached every member in the event; without this a
   member with no film and no glider could not dive at all (pads say YOU NEED A GLIDER). It is still once per account (`give`
   refuses an owned row).
2. **"panel" does not use up `CommandGap`** (`onCommand` runs it before the gap test). Otherwise a command pressed within 0.4 s
   of a drag's end would be dropped silently. Every other command is gated exactly as today (the a2 carry's section E: same calls).
3. **The free dive's ground request**: `askGround` asks for Stream.Focus and the islet (course spots); a free dive anywhere asks
   for the point 60 studs under the body instead (`RequestStreamAroundAsync`, once). The focus is never moved off the body.
4. **`canBail` returns `(true, "free")`** for a free dive (CharacterService reads only the first value: unchanged); a free dive's
   refusal returns `(false, "zone")` so EXIT is today's.
5. **`profile.skydive.chute` stays as stored and is never written by V5** (the design's "kept as stored"); the sim's profiles carry
   `owned.Glider.Classic` for an old parachute (the migration's result on load).
6. **Late landers and "replaced"**: a late lander of the old event does not join the new event until that dive is over (joining
   at once would replace their record before their landing could pay the old event's mark 10).
7. `SkydiveConfig.Shop.Title` changed to "GLIDER" (nothing shows it any more) rather than removed (an old client file might read it).

## 5. FOR the other jobs (no hunk of theirs is needed for S's code to work; these are the interface points to keep)

- FOR D: `Skydive.markSwitch(d)` before `Skydive.open` / `Skydive.cut` on a hand switch; `d.floor` every frame (`Canopy.Ray`,
  `AutoOpenY`, `AutoOpenH`); the "start" payload's `free` / `glider`; "end" `result = "free"` with `where` (no put-back fade comes);
  the attribute `SkyFree`; `Rings.Kinds[k].sfx / pitch / pitchStep`; `Bounce` for RaceFeatureController / BouncerController
  (the zone's own attributes carry the kick numbers). D's staged SkydiveController already reads these with defaults.
- FOR U: Net "AdminAbuse" "skyGlider" { id, why = "event" } (sent by `SkydiveService:give`, possibly during a film); "skyOver"
  may now come after the event's end (a late lander) and carries `glider` when mark 10 was paid; `barSpec().prizeGlider` /
  `landMark` / `ringMarks`; `isPrize(mark)` is the landing mark now; NoticeConfig `needGlider` must be pushed with S's files (it is
  in U's staged NoticeConfig).
- FOR F: `Intro.Cuts.full` 20.2, `event` 25.8; `SkydiveConfig.Sfx` rows (ids 0).

## 6. The push and the run order (`fixes\stage_v5\push_rows.lua`: all 33 rows of the four jobs, 3 of them new)

1. Push the whole table in ONE push (dry first). The server sends words the new clients read, and the clients read S's config.
2. `C.run("%5Bupdate 2 tree/map-expansion/fixes/stage_v5/build/66b_quests_skydive.lua", "dry")`, then "apply" (any region).
3. `_G.MX_REGION = "sky"`; `C.run("%5Bupdate 2 tree/map-expansion/fixes/stage_v5/build/81_skydive_launch.lua", "dry")`, then
   "apply" (it refuses before the V5 SkydiveConfig is in the place).
4. 66b "check", 81 "check".
Undo: push `pre\src\` back (delete the three new modules); 81 "undo" then `fixes\stage_skydive4\build\81_skydive_launch.lua`
"apply"; `fixes\stage_skydive4\build\66b_quests_skydive.lua` "apply". After the push, copy the two builders over the
map-expansion root's `66b_quests_skydive.lua` / `81_skydive_launch.lua` (the stage's `pre\build\` = today's root copies).

## 7. What only a play test shows

- A free dive from a real EXIT: the body over the roof at the car's speed (the client may still hold the body in the seat for a
  sample: today's bail has the same moment), the empty car flying on and VehicleService's sea / bounds rules after the landing.
- The switch at 10,000 with real latency against the 0.1 s slack.
- RING RUN: the CLASSIC pop during a film (U), a late lander's results card after the bar has gone.
- The boards' new heights from the runway and the islet; the kiosk's GLIDERS sign; the bounce zone's kick (D's client).
- 66b / 81 "check" in the place.

## 8. Faults found and not fixed

- None in S's files by the checks. Noted: `SkydiveService:intro` refuses with "chute" -> needGlider for a talk too; MissionService
  already refuses first, so a talk never reaches it (no double notice in the sim).
- The old comments in the files' headers (SKYDIVE 2..4, RING RUN) still describe the lent parachute / the sale / OpenMaxY where
  they did; each file's V5 block says what replaced them.
