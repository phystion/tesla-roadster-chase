# A2b: RING RUN, builder S (server, data, the rare item): REPORT (2026-11-27)

Contract `contracts\A2b_ring_run_build.md`, design `reports\A2_design.md`. Everything is in the stage
`fixes\stage_a2\src\` (the project's `src\` and Studio untouched; no play test, no upload). Hunks in existing files are
marked `RING RUN 2026-11-27`; `--!strict` is kept and on both new files. No new remote.

## 1. Files

### New
- **`Shared\AdminAbuse\SkyConfig.lua`** (12,010 bytes). Title `RING RUN`, BarTitle `FLY THROUGH THE RINGS`, **Total 360**, After 8,
  Tick 0.25, ReadyStale 12, `Cuts = { play = "event", start = "run" }`, Film { MinLeft 45, Tries 2, Retry 5 }, Again { MinLeft 30 },
  ResultsWait 150, GoalPerNeed 2.5, Marks (ten, `at` = i/10; 1..9 = MONEY RUN's own ladder, 10 = `rims = true`), RimsSlot `Rims`,
  RimsId `SkyRing`, PrizeLabel `EXCLUSIVE`, CashReason `Ring run`, Theme (EventConfig.Theme's keys and Cards), Icons
  { ring = "", clock = "", rims = 113670776569199 }. Functions: `goal()` = ceil(2.5 x SkydiveConfig.Mission.Need) = **58**,
  `markNeed(i, goal?)`, `marksPassed(rings, goal?)`, `record(profile, id, from)`, `cutSeconds(cut)`, `fromFor(press, cut)`,
  `isPrize(mark)`, `gifts(n)`, `barSpec()`.
- **`Server\Lib\AdminSky.lua`** (17,160 bytes). The event on a server (design 1.3): bind, start, stop, active, id, join, leave,
  ready, isIn, againOk, onDive (the watcher), state, debug, step, finish.

### Changed (find each by function name)
- **`Server\Services\AdminAbuseService.lua`**: requires AdminSky / SkyConfig; `skyKey`, `skyStopStamp`; `runMayStart` and
  `startEvent` refuse when older than the RING RUN and end it when newer (identical when no RING RUN is on); new `startSky`,
  `handlers.Sky`, `handlers.SkyStop`; `commands.cine` / `commands.run` / `commands.event` say `eventOn` while it is on;
  `commands.sky` (play / start / stop; refusals runOn / eventOn / filmOn); Init's seven Sky* attributes; `EventReady` goes to
  both events; join / leave; `AdminSky.bind`; `debug.sky`.
- **`Server\Services\SkydiveService.lua`**: `lent` + `SkydiveService:lend` / `lentTo`, `owns` = bought or lent;
  `SkydiveService.watch(fn)` + the watchers in `missionEvent`; `SkydiveService.againCheck`; `focus(player, mode)` ("hold" |
  "film" | off) with a second part at `Intro.FilmFocus`, `focusOf`; `blockedStart(..., opts)` (opts.event: no passenger /
  riding refusal; opts.wait: a SkyCar wait is no block); `take`: an event intro vacates the car, and only after the body is
  anchored the FILM focus; `intro(player, from, pad?, cut?)` with "event" (cut event | run; skip = cut ~= full and ~= event; hold
  + EventLoad; message event = true, by = state's SkyBy) and "again" (againCheck, cut jets, the wait finished first as
  "again", message start = CFrame); both refuse another quest; `freeSlot` + slots in `putIsletCar` / `putBack`; "again" in
  `onSkydive`; `lent` cleared in `onLeave`; `SkydiveService.introOf`. `finishWait` is now forward-declared (the intro calls it).
- **`Shared\SkydiveConfig.lua`**: `Intro.Cuts.event = 19.2`, `Intro.FilmFocus = (2000, 420, 4650)`, `Intro.EventLoad = 10`; after
  `Car`: `SlotClear 9`, the slot rules and the generated `Car.IsletSlots` (72) / `Car.RunwaySlots` (19).
- **`Shared\Skydive.lua`**: `carGround(which, slot?)` (none / past the list = the old spot), new `carSlots(which)`.
- **`Server\Services\ChaseService.lua`**: `startChase` refuses while `SkyEvent` (see 4.1 for the one exception); `setMode` refuses
  a pick other than NO POLICE while `SkyEvent` with the existing notice `eventChase`.
- **`Shared\Config.lua`**: Rims row `SkyRing` after Aurora Chrome; palette `skyring` (the design's rows verbatim).
- **`Shared\AdminAbuse\Config.lua`**: the panel row `sky` / RING RUN after MONEY RUN's (PLAY live `skyFilm`, START, STOP).
- **`Shared\AdminAbuse\State.lua`, `Shared\NetDefs.lua`**: comments only (checked: the code is the same).
- **`fixes\stage_a2\push_rows.lua`**: my 11 rows (2 new ModuleScripts + 9 changed against `pre\src\`), C's to be merged in.
- **`tools\a2_sky_sim.luau`**: the checks below.

## 2. Checks (Lune 0.10.5; what I ran, exactly)

| check | result |
|---|---|
| `tools\a2_sky_sim.luau` (new; the staged files) | **207 passed, 0 failed** (A 30, B 11, C 40, D 55, E 28, F 43), the last run after the final ChaseService hunk |
| `tools\v4_skydive_sim.luau quick` on a copy pointed at a merge (`fixes\stage_skydive4\src` + my staged SkydiveService / SkydiveConfig / Skydive / NetDefs; scratchpad `v4onA2`) | **115 passed, 0 failed** (= the unmodified stage's 115 / 0) |
| `v4_skydive_sim.luau` full, the same merge | 301 passed, 5 failed: the 5 are section G "pre/src equals the project's src" (skydive4's `pre\` is from before SKYDIVE 4 was pushed into `src\`); the unmodified stage gives the identical 301 / 5 |
| `fixes\stage_skydive4\checks\v4_c_check.luau` on the merge | **4,704 passed, 0 failed** |
| `fixes\stage_skydive4\checks\v4_intro_check.luau` on the merge | **183 passed, 0 failed** |

What a2_sky_sim proves:
- **A** goal 58 at Need 23 (53 / 55 / 58 / 63 at 21 / 22 / 23 / 25); marks at 6 12 18 24 29 35 41 47 53 58; marks 1..9 = EventConfig.Own.Marks;
  no Premium; $56,000 + 2 Street + 2 Pro + rims; record() same / older (nil) / newer / dirty values; cutSeconds, fromFor; barSpec's
  fields and the theme holding every EventConfig.Theme key; edges darker than fills; the Config row / palette and panel row text.
- **B** slot 1 = today's spots; 72 islet slots (nearest 12.1), 19 runway slots (nearest 16.0); no two 7 x 14.6 boxes overlap; every islet
  box on the flat top (r 110), off the target (r 38), pad 2 and the street's mouth; every runway box on the deck, off pad 1.
- **C** (the real SkydiveService on v4's fake world) lend / owns / leave; watch hears bail, every judged ring of a whole dive, land; the
  event intro (cut, no skip, event, by; focus nil before the take, "film" only once anchored, "hold" at Cuts + EventLoad, auto-dive at
  hold + HoldMax and not before, the body's own focus at the dive); START's run cut; a passenger (talk refused as today, event not; the
  car vacated); quest / chase refusals; STOP mid-film puts the car back with the driver in it, nothing left; DIVE AGAIN gated by
  againCheck; 40 dives in one second = 40 islet cars no two within 9, the first on slot 1; 19 put-backs on separate runway slots;
  **a watch on every tick: the far focus never on a body that is not anchored.**
- **D** (AdminSky + the real SkydiveService) who gets the film and when (free, tutorial, chase, quest, garage, stale word, late profile);
  the order saved first; refused, retried after 5 s, in with no film after 2; already diving = in, no film; two whole perfect dives
  through the real judge: 41 + 41 = 82 rings counted ring for ring, 10 marks; **every mark written to `rec.paid` before its reward,
  in order, each once**; skyPaid contiguous; no client word adds a ring or a mark; a non-member's judged rings count nothing; DIVE
  AGAIN (the wait finished as "again", jets from the car's place); rejoin = no second film, counts kept; a second server = no film,
  no mark twice; againOk false under 30 s; a ring at `until` not counted; natural end: SkyId cleared first, skyOver, no intro
  called off, every dive left as it was; STOP calls only the event's intros off (a talk intro is left), car back; replaced; a newer
  record left alone; nothing of the event or lent left on anyone.
- **E** (the real AdminAbuseService on fakes) PLAY / START / STOP; refusals runOn / eventOn / filmOn; the other rows say eventOn while it
  is on; PLAY heard twice; STOP before the older PLAY on a late server; a server opened after the press gets the same from / until;
  a past PLAY ignored; the three-way exclusion both ways with MONEY RUN and the CIA run; **14 scenarios of the MONEY RUN / CIA run run
  on today's file (`pre\src`) and the staged one give the identical log of calls.**
- **F** every staged file compiles, the hunks are marked, pre = src, `--!strict` kept, NetDefs and State changed in comments only.

## 3. The interface C must know (all as the design names them, plus these details)
- **SkyConfig** as above; `barSpec()` returns `{ kind = "sky", title, theme, marks, goal, need(i, g?), passed(n, g?), short(n),
  countIcon = "", countGlyph = "ring", clockIcon = "", isPrize, prizeLabel, prizeImage, rimsId, rimsSlot }`. Use the state's
  `SkyGoal` over `spec.goal` when set. `EventConfig.barSpec()` does NOT exist (EventConfig is in neither builder's list): C
  makes the MONEY RUN spec in the bar itself.
- **State**: `SkyId` set last / cleared first; `SkyFrom`, `SkyUntil`, `SkyCut` ("event" | "run"), `SkyGoal`, `SkyPress`, `SkyBy`.
  Player: `SkyEvent` (true while in), `SkyRings`, `SkyPaid` (cleared at the end and on leave).
- **Remotes**: AdminAbuse "skyPaid" `{ from, to }`, "skyOver" `{ id, why = time | stop | replaced, rings, paid, best, dives, goal }`
  (sent at the end to everyone who was in it, even mid-dive: C's card waits); command "sky". Skydive "again" (refused silently, no
  notice, when not allowed). "intro" `{ cut, pad, skip, t0, apex, event?, by?, start? }`: `event = true` and `by` on the event's
  film for BOTH its cuts (START's "run" too, which is skippable as the design says); `start` (CFrame) only on "again".
  "introEnd" why "stopped" on the admin's STOP.
- **Timing**: an event intro's server hold is `t0 + Cuts[cut] + EventLoad`; "dive" is accepted from `t0 + Cuts[cut] - Early` only,
  as today. In C's "nothing streamed: straight to the hold" fallback a SKY DIVE press before that moment is dropped by the
  server: keep the button inactive until then (the dive starts by itself at hold + HoldMax). A "ready" before that moment does
  not move the focus.
- **EventReady**: the server feeds it to both events; nobody gets a RING RUN film unless the client sends it while `SkyId` is set
  (C's hunk in AdminAbuseController). The word counts 12 s.

## 4. My choices and guesses (every one a number or a row to change)
1. **ChaseService.startChase lets a quest's own chase through during the event** (the override's `MissionChase` table: a bank
   getaway, a chase quest). As designed it refused every chase, which would make a heist or chase quest begun during the event
   fail "police" after MissionService's retry. Remembered picks and the POLICE picker are refused as designed.
2. **Runway slots every 17 studs** (the design said 14: a chassis is 14.6 long, two cars would touch nose to tail): 19 slots, not 25.
3. Islet slots: 72 (the design estimated 35) on its rings r 77 / 95 every 12, minus pad 2 (21), the street's mouth (bearings
   245..295) and 16 round slot 1; the cars face the bull's-eye (side by side on a ring, 3.4 apart end to end between the rings).
4. A refused film order counts a try (MONEY RUN counts orders); after 2 refusals the player is in the event with no film (as MONEY
   RUN's "straight in"). A refusal shows SkydiveService's own notice (e.g. busy), as any refused intro.
5. Rings count from the moment the player is in the event (their film ordered), not from `from`: the first big rings of the first
   dive fall before the clock starts. `dives` counts only dives begun before `until`.
6. A temporary save gets the film like anyone (MONEY RUN gives none); its film flag is just not kept.
7. STOP calls off intros with from "event" or "again" on every member, whichever RING RUN they came from.
8. The theme's colours (sky blue 64,172,255 to ice 226,246,255, navy edges) are mine, as the design said.

## 5. Not verified / open
- Nothing ran in Studio or a live server. The fakes are v4's: no physics, no streaming, no real MemoryStore or messaging.
- The slots are proved against the config's shapes only (islet r 110 flat, runway 30 wide, pads, target r 38): the map's own props or
  barriers on the islet and the runway's head are not known offline. VehicleService's spawn guard (`findClear`) still moves a car
  that would go into something.
- ChaseService's two hunks are checked by reading (F), not run.
- `rec.best` counts a dive's event rings, so a dive begun just before `until` reports only its rings before the end.
- Two whole dives fit in 360 s only if the player dives at the hold and goes again at once: in my sim the first draft lost the
  second dive's end to 30 s of extra waiting (2 x ~155 s + films is ~350 s of the 387 s from the press).
- The 5 G failures of the full v4 sim are the stale `pre\` of SKYDIVE 4's stage: the unmodified stage gives the same
  301 passed / 5 failed, the same five lines (run the same day).

## 6. Faults found, not fixed
- None in my files. In the design: `EventConfig.barSpec()` is named but EventConfig is not a file of either builder (see 3).
