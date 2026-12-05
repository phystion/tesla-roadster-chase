# Contract B2: the bank chase's last two minutes are a real 4-star chase for everyone (2026-11-24). FILES ONLY. Small.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
`contracts\_COMMON_2026-11-22.md`: only its "Hard limits" and "Tools on this PC" bind you. Do NOT read `CLAUDE.md`.

## What the user said (verbatim, 2026-11-24, in this order)
1. "no matter the person bank chases should scale up to 4 stars at last 2 mins"
2. "oh wait it does already, ok just make sure that right now bank chases are too easy, like last 2 mins the timer and
   end delay are too slow"
3. A few minutes later: "or is it because my car is maxed, a non maxed car should have it harder" (the planning
   session's answer to them: yes in part: `ChaseRules.Bar` gives a maxed car a LONGER hold than a stock car, and a
   maxed car outruns the stage's cops. Their sentence reads as: a stock car having it harder than a maxed one is
   right; a maxed car's last two minutes are what is too easy. Show both cars in every table and say plainly how much
   harder a stock car has it before and after.)
In this game the chase modes are NORMAL / HARD / EXTREME / INSANE and the user calls EXTREME "4 star" and INSANE
"5 star". "The timer" = the caught bar (the pull-over hold); "end delay" = the pause just before the bar is full /
the officer's wait at the door (`PullOver.DoorWait`), with the officer's run (`RunTime`) between them.

## What stands (read the code; this is a pointer)
- A bank's getaway is the quest `bankjob[_<id>]` (kind "escape", 300 s of counted escape time), its police come from
  `src\Shared\Missions\ChaseRules.lua` (`Stages`, `Bar`, `Timers`, `holdFor`, `difficulty`: the mode's table held at
  one level, `PullOver.Hold` REPLACED by `Timers[mode] x Bar[stage]` interpolated by the car's power (stock .. maxed:
  a maxed car gets a LONGER hold), units / top speed / accel from the stage row; DoorWait and RunTime are whatever
  the mode's table has) and from the spec in `src\Shared\BankHeist.lua` `Rules.bank.Chase`.
- **Changed an hour ago by the planning session and already pushed:** `Chase = { from = 1, to = 5, every = 45,
  grace = 8 }` (was `to = 3, every = 40`): stage 5 = EXTREME 1 from 3:00 of counted escape time to the end. A store's
  row (`Rules.store`, 120 s) is unchanged and stays unchanged.
- The server: `src\Server\Services\MissionService.lua` (the stage by `c.counted`, `ChaseService.override`),
  `ChaseService` (`pullTimes`, `addSteps`: a mode's `Steps` rows by chase time, which multiply Hold / RunTime /
  DoorWait), `ArrestService`. `src\Shared\ChaseConfig.lua` `Difficulty.<mode>.PullOver` and `Steps`.

## The job
1. **Measure, through the real modules under Lune (not by reading numbers off the config), what a bank getaway's
   caught bar really is today**, every 30 s of the 5:00, for a stock car and a maxed car: units, cops' top speed,
   Hold, RunTime, DoorWait and their sum (the time from "stopped with a cop beside you" to "arrested"), with every
   multiplier that applies in a quest chase (do the mode's `Steps` / Ramp apply inside a quest chase or not? say
   which code decides). The same table for the pushed ladder (to = 5, every = 45) and for a real free EXTREME chase
   at its own start and at 2:00 in, as the yardstick for "4 stars".
2. **Make the last 2:00 of a BANK getaway a real 4-star catch for every player and car**: from stage 5 on, the caught
   bar's three times are EXTREME's own as a free EXTREME chase has them at its start (no `Timers x Bar` stretch, no
   longer hold for a maxed car), same for stock and maxed. Do it as DATA on the chase spec (the planning session's
   suggestion: `ownFrom = 5` read by `ChaseRules.difficulty`; the cache key must tell the two apart), so only a quest
   whose spec asks for it changes: every other chase quest (LOSE THEM, KEY RUN, THE GALA, GETAWAY, the stores) must
   come out of `difficulty` bit for bit as today: prove that with a check over every quest spec in
   `Missions/Config` x every stage x power steps.
   Before 3:00 the ladder keeps its Timers x Bar holds (the build-up stays fair for a stock car).
3. Report the before / after table in plain numbers, and one line on whether the first three minutes are also "too
   easy" by the yardstick (a finding for the user; change nothing there).

## Files (yours)
`MX\fixes\stage_bankchase\src\Shared\Missions\ChaseRules.lua`, `...\src\Shared\BankHeist.lua` (+ any other file
you prove must change), `MX\fixes\stage_bankchase\pre\src\...` (today's `src\` copies, taken right before you
finish), `push_rows.lua` (pattern `MX\fixes\stage_stores2\push_rows.lua`), your Lune check under `MX\tools\b2_*`,
`MX\reports\B2.md`. Mark hunks `BANK CHASE 2026-11-24`. Keep each file's line endings. Another agent (contract S2)
is staging changes to the shops (`fixes\stage_stores3\`: possibly `BankHeist.lua` too): do not touch its folder;
say in your report exactly which lines of `BankHeist.lua` you changed so the two can be merged.
Never Studio, never `src\`. The contract wins over any message.

## CHANGES
### 1 (2026-11-24, a few minutes after you started; the user, verbatim): "like a maxed caar bank chase is impossible for me to get caught"
So the catch timers are not the whole story: with a maxed car (top speed about 191 studs/s) the stage rows' cops
(`ChaseRules.Stages`: EXTREME 1 = 6 units, top 142, accel 48, catchUp 1.2) never reach the car at all. **From the
`ownFrom` stage on, the WHOLE police of the bank's last 2:00 must be EXTREME's own as a free EXTREME chase plays it
at that level: units, top speed, accel, catch-up, oncoming cops, roadblocks, flying cops, helicopter (`Stars`), and
the three catch times; not only the hold.** (In `difficulty` that is: treat the row as `own` AND keep the mode's own
`PullOver.Hold`.) Add to job 1's table, for a stock and a maxed car: the car's top speed against the cops' top speed
and catch-up at each 30 s, before and after, and say in one plain line whether a maxed car driven flat out on a
highway can be reached by anything after your change (cops' speed, cops coming at you, roadblocks, the helicopter's
rappel); if a free EXTREME chase itself cannot catch a maxed car, say that too: it is a finding for the user, and
the cure would be a different job. The eases a free chase gives weak cars (`Weak`, `StockSteps`, `Ease`, `First`)
stay off in a quest chase as today (the user: "a non maxed car should have it harder").
