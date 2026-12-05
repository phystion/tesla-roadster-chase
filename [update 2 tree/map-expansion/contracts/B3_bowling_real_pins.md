# Contract B3: ICE LANES' pins become real, shared physics objects any car can knock around (2026-11-28). FILES ONLY. One round.

Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`. MX = `[update 2 tree\map-expansion\`.
Do NOT read `CLAUDE.md` (2 MB). `MX\contracts\_COMMON_2026-11-22.md`: its "Hard limits" and "Tools on this PC" bind you
(files only: no Studio, no MCP, no push, no play test, no git, no other agents; helper scripts by the Write tool).
You write under `MX\fixes\stage_bowlpins\` and `MX\reports\B3.md` only: never `src\`.

## The user's report (from the LIVE game, word for word, with a screenshot of a car beside the two pin racks)
"this spot should not be anchored and should have collisions. Seems theres many places in map that are blocked off and
expected to have collisions , this one clearly being bowling pins needs to have some way to hit them around instead of
being still"

## Why the pins are still today (found by the session; read these files, they are short)
- `src\Shared\ActivityKinds\Bowl.lua` (131 lines): every CLIENT builds its own ten pins a lane. They are "ghost"
  (Anchored, CanCollide off) unless that player armed the START pad, crossed a lane's start line and the server sent
  "start" / "roll": only then `Bowl.stand(pins, true)` makes them loose for that one roll. A player who simply drives at
  the pins (the user) drives through still, anchored, non-colliding pins.
- `src\Client\Controllers\ActivityController.lua`: `showPlace` (bowl branch), `dropPlace`, `pinsOf`, `bowlRoll`,
  `bowlIdle`, the "roll" / "deck" / "pins" / "finish" events, and the count + `report("pins", ...)` at `r.countAt`.
- `src\Server\Lib\Activity\Bowl.lua` (95 lines): the judge; `Bowl.report` trusts the client's pin count 0..10 (the
  security audit of 11-25 flagged it).
- `src\Server\Services\ActivityService.lua`: `ctx`, `tryStart`, `step`, `finish`, `drop`, the "ActivityReport" handler.
- `src\Shared\Activities.lua`: `Kinds.bowl`, the row `BOWL_ICE` (two lanes; `pin = { d = 4.4, h = 13 }`; each lane's
  `pins` spots, `deck` box 44 x 16 x 60, `start` box). THIS FILE IS GENERATED (`MX\tools\g2_design.py`): do not hand-edit.
- `src\Server\Services\SoccerService.lua`: how this game already hands a loose ball's network ownership about.
- In the place (measured today): each lane = `StartDeck` (top y 12.4) -> `LaneDrop` wedge -> `LaneFlat` (Ice, top y 0.4,
  40 x 74) with ten anchored `PinSpot` discs (top 0.45, CanCollide on) and a `Backstop` 8.6 high at the far end; gutters
  3 high at the sides. Nothing else stands on the decks. Streaming is on (target 1,024). FallenPartsDestroyHeight -500.
  A player's car is simulated by that player's client (`chassis:SetNetworkOwner(player)`, VehicleService).

## What to build (the session's design; if you find a hole in it, say so in the report and take the nearest safe choice)
**The pins are made by the SERVER at start-up: real, unanchored, colliding parts everyone sees, standing on their spots
all the time. Any car (or body) knocks them around at any time, run or no run. They stand up again by themselves. A
scored roll is counted by the server from the real pins; the client's count is no longer asked or trusted.**

1. **NEW `ServerScriptService.Lib.Activity.BowlPins`** (stage: `src\Server\Lib\Activity\BowlPins.lua`). One table of
   lanes for every row of kind "bowl" (config-driven: a second bowling place must work from its row alone).
   - `BowlPins.init(ctx)`: builds the pins (through `Shared/ActivityKinds/Bowl.build`, see 3) into ONE server-made folder
     `workspace.ActivityPins.<row id>` and starts ONE loop (`task.wait(Tick)`, Tick 0.25 s). Idempotent.
   - `BowlPins.claim(row, laneIndex, run) -> boolean`: false when another run holds that lane (its `phase` is
     "rolling" or "deck"). On true: every pin of the lane stood on its spot again (a missing / destroyed pin is made
     again), the lane's owner = `run.player`.
   - `BowlPins.count(row, laneIndex) -> number`: pins down now by `Bowl.isDown` (a destroyed pin counts as down).
   - `BowlPins.release(run)`.
   - The loop, per lane:
     a. a claim whose run is no longer its player's run (`ctx.runOf(player) ~= run`) or whose phase is not "rolling" /
        "deck" is released (a run can end by `finish` / `drop` from many places; do not hook them all).
     b. NETWORK OWNERSHIP, so the first hit is crisp for the car that makes it (a client-simulated car into parts that
        client does not simulate hits a wall): claimed lane -> the bowler. Free lane -> the nearest player (their car's
        chassis when driving, else their HumanoidRootPart) within `Own` 320 studs of the lane's deck centre, kept until
        they are beyond `OwnKeep` 360 or another player is nearer by 30+ studs (no flapping); nobody -> 
        `SetNetworkOwnershipAuto()`. Only call the engine when the wanted owner CHANGED; never on an anchored part;
        every call in a pcall; a player who left is never an owner.
     c. FREE PLAY RESTAND: a free lane with any pin down (or gone) is "dirty since t". When it has been dirty `Restand`
        6 s AND no player (car or body, as in b) is within `Clear` 45 studs of the deck centre, stand all ten again.
        (So pins never pop up into a car sitting among them; a camper keeps them down: fine.)
     d. Read pin CFrames (20 reads) only for lanes with a player within 400 studs or already dirty.
   - STANDING A PIN AGAIN (shared by claim and c): on the server `Anchored = true`, CFrame to its standing frame, both
     velocities zero, band with it; then after 0.15 s `Anchored = false` (anchoring takes the simulation back from an
     owning client: a bare CFrame write on a client-owned part can be overwritten by that client), then ownership by b.
     The pin must be loose again well before a bowler can arrive (start line to deck >= `MinRoll` 1.2 s).
   - Cost rules: no per-frame work, no Touched, no new remote, no attribute spam, nothing at all for the 24 other
     activities. Parts: body CanCollide on / CanQuery off / CanTouch off / CastShadow on (13 studs tall); band Massless,
     CanCollide off, CanQuery off, CanTouch off, CastShadow off. One `Model` a pin (`PrimaryPart` = body,
     `ModelStreamingMode = Atomic`) so body and band stream together. 20 pins = 40 parts, 0 lights, 0 scripts in them.
2. **`Lib/Activity/Bowl` (the judge):**
   - `start` and the "ready" -> "rolling" step: only when `Pins.claim(row, k, run)` gives true (a busy lane is not a
     start: nothing happens, no notice, no text; the other lane still works).
   - phase "deck": at `s.t - run.deckT >= K.Settle` the judge counts `Pins.count(row, run.lane)` and scores it
     (`scored`), then `Pins.release(run)`. The old "none reported within Settle + 4 s = 0" branch goes.
   - `Bowl.report` goes (the service already ignores a judge without `report`). Update the header comment.
   - The judge must still load and run in the Lune checks with a stand-in for BowlPins (see "Checks"): take the pins
     module through `ctx` (e.g. `ctx.pins`), set by the service, not by a top-level `require` of a Roblox-only module.
3. **`Shared/ActivityKinds/Bowl`:** keep `isDown`, `standing`, `count`'s rule and the look of a pin exactly; `build`
   now serves the server (Model a pin as in 1; no "ghost" state any more). Add the numbers as `Bowl.Pins = { Tick = 0.25,
   Own = 320, OwnKeep = 360, Clear = 45, Restand = 6, Loose = 0.15 }`. Remove what nothing calls any more.
4. **`Services/ActivityService`:** the smallest hunks, marked `REAL PINS 2026-11-28`: `ctx.runOf(p)`, `ctx.pins`, and in
   `:Start()` the pins' `init` (pcall + warn; a failure there must not stop the other 24 activities).
5. **`Controllers/ActivityController`:** the client makes no pins and sends no "pins" report any more. Remove the bowl
   branches that build / stand / count / destroy them; keep everything the HUD and the target marker read
   (`r.phase`, `r.lane`, `r.roll`, `r.scores`, the pulses, `ActivityHud.result`). `Shared/ActivityKinds/Bowl` stays
   requirable by the client only if the client still uses something of it; else drop the require.
   The file minus the bowl hunks must equal today's byte for byte (say how you proved it).
6. Comments that say "each player's own (client physics)" in files you stage: corrected. `Activities.lua`: only if
   `python -I MX\tools\g2_design.py` reproduces today's `src\Shared\Activities.lua` byte for byte WITHOUT writing into
   `src\` (find its dry / output option; if it can only write into `src\`, do not run it): then correct the comment in
   the generator and stage the regenerated file. Otherwise leave it and say so.

## Never
A new remote; a renamed remote, saved field or row id; text on screen (no "lane busy", no error text for players); a
change to pay, to the START pad / arming rules, to golf / orbs / trials / pads / updrafts; anything per frame.

## Checks (required)
- `MX\fixes\stage_bowlpins\check\b3_check.luau` (Lune: `"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe" run ...`;
  see how `MX\tools\g2_check.luau` runs the real ActivityService and judges on a fake world, and reuse its stand-ins):
  the REAL staged `Lib/Activity/Bowl`, `BowlPins` and `Shared/ActivityKinds/Bowl` on fake parts (a fake part needs
  CFrame, Anchored, velocities, Parent, `SetNetworkOwner` / `SetNetworkOwnershipAuto` that record their calls and
  ERROR when the part is anchored, as the engine does). Prove at least: (1) a full three-roll game scored from the
  fake pins' poses (0, 4, 10 down; a destroyed pin = down), the client "pins" report changing nothing; (2) a second
  player cannot start on a claimed lane and can on the other; a claim dies with its run (dropped mid-roll) within one
  tick; (3) ownership: the bowler during a claim; the nearest player in free play; no engine call while the owner is
  unchanged over 100 ticks; no call ever on an anchored part; back to auto when everyone left; a leaving player;
  (4) restand: only after Restand s dirty AND the deck clear; a pin under y -500 (Parent nil) is made again; every pin
  loose (unanchored) again 0.15 s after a stand; (5) the judge's timing rules that stay (MinRoll "quick", 15 s roll
  timeout, 90 s idle) give the same results as today's file on the same samples.
- Run `MX\tools\g2_check.luau` against your staged files in place of the originals: list every line that now fails and why
  (lines about the client's pin report are expected to; nothing about another kind may change).
- Syntax-compile every staged Lua file with Lune.

## Deliver
- `MX\fixes\stage_bowlpins\src\...` = each changed / new file WHOLE, at its `src\` relative path;
  `MX\fixes\stage_bowlpins\pre\src\...` = today's copy of each changed file (byte for byte, copied before you edit).
- `MX\reports\B3.md`: what changed per file (hunks, sizes in bytes), the check results as numbers, every choice of
  yours that this contract did not make, what a second player on the same lanes will see, what remains cheatable, what
  nobody has played. Under 120 lines.
Your final message: the report's path and five lines of result. Do not ask questions: take the safe choice and list it.
