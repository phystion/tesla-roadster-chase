# Contract C1: switching the police level mid-chase no longer throws the chase's money away (2026-11-24). FILES ONLY. One round, small.

Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`. MX = `[update 2 tree\map-expansion\`.
Do NOT read `CLAUDE.md` (2 MB). `MX\contracts\_COMMON_2026-11-22.md`: its "Hard limits" and "Tools on this PC" bind you.
You write files under `MX\fixes\stage_policeswitch\` only: never Studio, never `src\`.

## The player's report and the user's word
A player: "I reset the police level and all the money I earned via the harder level just vanished.."
The user: "make sure that it doesnt do that".

## What the code does today (read it: `src\Server\Services\ChaseService.lua`, 53,219 bytes)
- A chase's money goes into a pot (`st.earned`, `ChaseService:reward`: "settled when caught"). The ONLY way it is paid:
  `ChaseService:caught` (pays `earned` by `DS.addCash(player, earned, "Chase")`, then takes `d.Fine` by `DS.fine`,
  records the chase, 'Busted' event).
- `ChaseService:setMode` (the POLICE picker's remote "PoliceMode"), in its ordinary path:
  `if st.heat > 0 and st.name ~= mode then endChase(player, st) end`. `endChase` = `reset(st)` (the pot set to 0),
  a 2 s cooldown, `ChaseOff` event: "no fine, and the unsettled earnings are dropped". That is the report.
- `endChase` is also called for a chase QUEST's quit (the `MissionChase` branch higher up in `setMode`): that stays as it is.
- `safeEnd` (the spawn lot's safe zone) also drops the pot: NOT part of this job; do not change it (name it in the report).

## The rule to build (the coordinator's design; say so if you find a hole in it)
A level switch during an ordinary chase SETTLES the pot instead of dropping it:
- `fine = d.Fine` of the running chase (`st.d`, the same number `caught` would take), `earned = math.floor(st.earned)`.
- **If `earned > fine`: the player is paid `earned - fine`** (one `DS.addCash(player, earned - fine, "Chase")`; no separate
  `DS.fine` call, so cash they held before the chase is never touched). **Otherwise nothing is paid and nothing is taken:
  exactly today's behaviour.** So a switch is never worth more than being caught with the same pot, and never costs
  anything it does not cost today.
- Everything else of `endChase` stays: the `isArresting` guard (too late once the officer is there), `reset`, the 2 s
  cooldown, `writeAttrs`, `release`, the `ChaseOff` event (add fields `earned`, `fined`, `net` to it: numbers, 0 when
  nothing was paid; keep `type` and `difficulty` as they are).
- A paid switch records the chase for the saved Best Chase the way `caught` does (`DS.recordChase(player, earned, seconds)`),
  but does NOT count the quests' "chases" / "fines" (`PG.record`): those stay "caught" only.
- Applies ONLY to the ordinary path of `setMode` (the line quoted above), for a chase whose `st.d` is not a
  `MissionChase`, `AdminRun` or `AdminEvent` table and that is not the tutorial's (`st.tutorial`): those keep `endChase`
  exactly as today. Write it as its own small function beside `endChase`; mark your lines `POLICE SWITCH 2026-11-24`.
- It makes no difference whether the new pick is NO POLICE, a lower or a higher level: the running chase is settled,
  the new pick is stored as today.
- Never rename a saved field, a remote or a difficulty id. No new remote. No new text on screen ("minimal text": if the
  client already shows a "+$" for a "Chase" cash gain or for `ChaseOff`, use it; if a client line says the money was
  lost, tell me which; do not add words).

## Client
Read `src\Client\UI\Hud.lua` round its `ChaseOff` branch (line ~3018) and whatever else listens to `ChaseOff`
(`grep -rn ChaseOff src\Client`). Change a client file ONLY if without it the paid amount would be invisible or a
wrong thing would show (for example a "lost" readout); prefer an existing readout. Say what the player will see.

## Adversarial check (required; the user's rule: progression models must assume repeat-farming and every multiplier)
Write `MX\fixes\stage_policeswitch\check\switch_check.luau` (Lune; the Lune binary and how other checks stub the game's
services: see `MX\fixes\stage_bankchase\` and its report `MX\reports\B2.md`). Either drive the real `ChaseService`
module with stand-in services, or, if that costs too much, a faithful model of `caught` / the new settle taken from the
file's own lines (say which). Prove with numbers:
1. For every difficulty row of `src\Shared\ChaseConfig.lua` and pots from 0 to 50 x the fine: settle's gain <= caught's
   net gain when `earned >= fine`; settle = 0 change when `earned <= fine` (as before the fix).
2. A farmer who chases for T seconds and switches, repeated for an hour (2 s cooldown + the game's wait before a new
   chase starts), against one who lets himself be caught each time and one who drives one long chase: the switcher's
   money an hour is never above the better of the two. Take the pot's real rate from the config (income, ramp, the
   passes' and the cash multipliers at their largest).
3. The untouched paths: a chase quest's quit, an admin event's chase, the tutorial, `safeEnd`, a switch during an
   arrest, a switch with no chase running: bit for bit as before (no cash call).

## Deliverables
- `MX\fixes\stage_policeswitch\pre\src\...` = today's file(s) copied from `src\` right before you finish;
  `MX\fixes\stage_policeswitch\src\...` = the new file(s), same line endings as the originals, compiled
  (`luau-compile` / the compile helper named in `_COMMON`);
- `push_rows.lua` in the stage (rows `{ path, file, pre }` as the other stages have them);
- the check and its output; `MX\reports\C1.md`: what changed (the diff's hunks), what the player sees, the check's
  numbers, anything you would decide differently, the other places a pot can vanish that you saw.
Final message: at most eight lines: files changed with byte sizes, the check's counts, what the player sees, open points.
