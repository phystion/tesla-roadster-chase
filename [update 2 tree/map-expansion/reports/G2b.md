# G2b: nothing starts by itself; the updraft throws; its rings boost (contract G2b, 2026-11-23)

Files only. Nothing run in any Studio, nothing pushed, nothing under `src\` edited, `CLAUDE.md` untouched, no agents.
Staged: `fixes\stage_activities2\` (8 scripts, their `pre\src\` = today's `src\`, re-copied and compared at the end:
all 8 equal). Builder `77_activities.lua` (the one I started from: `pre\G2b\77_activities.lua`; the tools and data I
started from: `pre\G2b\tools\`). Picture: `reports\G2b.png`. Every number and choice below is mine unless it says the
user's or the contract's.

The user (2026-11-23): "Dont like being forced into a race.", "for the windd turbine that needs to push you up fast",
and, added to the contract mid-way: "the rings shouldnt give you movey just boost you in the air like a speed boost".

## 1. The arming rule as built

- **Every one of the 25 places has a START pad** (a pale disc 18 across with the word START, a ring in the place's
  accent colour round it, on a paving slab flush with the lane or paving it adjoins; nothing to hit, no light, no Neon).
  Its place is the row's `pad` in `Shared/Activities` (written by `tools\g2_design.py --write`).
- **A car stopped on it is armed**: its chassis' middle within 9 studs of the pad's, slower than 5 studs/s, for 1.0 s
  (`Activities.Arm`). While it stands there a ring of 24 segments fills round the pad (the client draws it from the
  server's attributes). Then: a chime, the HUD panel shows the place's name and READY with the seconds left, and the
  marker (diamond, screen-edge chevron, minimap dot) points at where the run starts.
- **Armed lasts while the car stays on the pad and 20 s after it leaves** (the contract's 20 s, counted from leaving:
  my change, so a driver who arms and looks at the map for a moment is not timed out on the pad). Driving back onto
  the pad holds the clock again.
- **Only the armed place is ever asked whether a run starts**, by its judge's own start as before (gate, plate,
  grille, tee, start line). The start uses the arming up. **An unarmed car through any gate or over any plate:
  nothing**: no run, no event, no notice, no attribute.
- **The pad acts once per visit** (the car must leave it, 3 studs past its radius, before it acts again). Its act:
  not armed for it = armed (a run going on at another place is ended without a word first); armed for it = armed no
  more; **in that place's run = the run ends without a word** (finish `why = "quit"`, `quiet`: no card, no sound).
- **Refused** while in a chase, a race, the tutorial or cuffed (the game's own notice, when the pad would have acted,
  at most every 10 s a place) and in a story quest or a dive (silent; the ring never shows). An arming is lost,
  silently, when one of them begins, and out of the driver's seat.
- **A circuit's next lap** is still under way as the finish line is crossed, but on trial: until its first
  checkpoint, anything that ends it ends it without a word. After that checkpoint it is a lap like the first
  (OFF ROUTE as before).
- **SKY CLIMB**: the arch contract G2 built stays where it is, as scenery. The run's start gate is a counting plane
  140 studs up the road (70 before); the START pad is in a lay-by before it (section 4).
- State: server only (`ActivityService`, from its own 15 Hz samples). Player attributes for the client:
  `ActivityArm` + `ActivityArmT0` (the pad whose ring is turning, since when), `ActivityArmed` +
  `ActivityArmedUntil` (0 while still on the pad). **No new remote.**
- **What a plate / the column does to an unarmed car**: the push itself (the jump pads' LAUNCH, the column's throw)
  is the client's physics and still happens to any car that drives onto it; only the RUN (HUD, clock, judge, pay)
  needs arming. I read the contract's "does nothing at all (no HUD, no timer, no notice)" that way: each plate and
  fan is at the end of its own dead-end lane, and a fan that did nothing to a car that had not stopped on a pad
  first would read as broken. If the plates should be dead too, that is a small follow-up in
  `RaceFeatureController` (the client can read `ActivityArmed`): say so.

## 2. The column: before and after

| | before (G2, today's `src\`) | after |
|---|---|---|
| the rule | FLOAT air, `Lift 60`, under `Float.MaxRise` 30 studs/s, eased in over 0.2 s | COLUMN: a zone with `MaxRise` runs its own rule |
| top ring (104 up; 94 at the two 100-high ones), from a stop on the grille | **4.00 s** (3.67 s); the real module in the check. G2's own estimate was 4.3 | **1.28 s** (1.18 s) |
| speed up at the ring | 30 studs/s, and on over the column's top | 30 studs/s, braking; at rest 4 studs over the ring (108.0 up) |
| most climb speed | 30 studs/s | 95 studs/s |
| first frame | 0.2 s ease-in | `Kick` 420 studs/s^2 for 0.12 s (7 studs/s in the first 60 fps frame), then `Lift` 250 |
| most change of speed in one frame | | 7.0 studs/s at 60 fps; held to 21 at any frame rate (Arcade's crash threshold is 22) |
| at 30 / 20 fps | | the top ring in under 2 s, no frame over 21 studs/s (checked) |

- **The zone's attributes** (the builder sets them on the standing `UpdraftColumn`; `tools\g2_kinds.py` `UPDRAFT`):
  `MaxRise 95`, `Lift 250`, `Kick 420`, `Brake 300`, `Ease 20`, `Top 3`, `Pull 2`, `Face` (the glide's way).
- **The eased exit**: the climb is driven to a speed that depends on the height left: 95 studs/s until 20 studs under
  the rest height, then a steady braking to 0 there (2 under the marked height, 4 over the gold ring), arriving on a
  straight line so it does not jolt. Above the rest height it sinks back. The car comes to rest in the air at the
  ring instead of sailing on.
- **Upright**: the one force acts at the car's centre of mass in the world's frame, straight up and level, so it
  turns nothing (checked on the module's own `VectorForce`). AChassis/Arcade's air tilt keeps the car level as on any
  jump. The car is drawn to the column's middle line (so it goes up through the ring, not into its rim) until 8 .. 4
  studs under the rest height, where that lets go.
- **Nose along the glide** (`Face`): while the car climbs, the heading Arcade's air tilt holds is turned toward the
  glide at 2 rad/s. SNOW SPOUT's glide runs 83 degrees across its lane: without this the car left sideways. This
  writes Arcade's own `tilt.yaw` through `DriveController.sim()`: it is the one piece here that reaches into another
  module's state, and it does nothing where that state is not there.
- **A car crossing the fan flat out** is caught (the level pull is up to 420 studs/s^2: 200 studs/s stopped in 48
  studs, the box is 58 wide). One that still leaves the box sideways while climbing is braked to 8 studs/s of climb,
  so it never sails on up through the gentle air round the column. Checked at 150 and 200 studs/s: down softly.
- **No other FLOAT zone changes**: a zone without `MaxRise` runs the old lines. Proved: today's module and the staged
  one given the same frames give the same force on every one of 6,600 frames in 16 scenes (race FLOAT zones with the
  tracks' own Lift 30 and 0, a hoop, a boost pad, at 60 and 20 fps; contract G2's launch, ZERO-G, cushion and holo
  zones as built), and on the five updrafts as built.
- **More show**: the air effect is made again, stronger (streaks at 150 .. 190 studs/s, 70 a second, plus broad
  gusts; no light); entering the column plays the game's two boost sounds, FOV kick and speed lines (no new asset);
  the fan in the pit and the turbine beside it spin up while a car is over the fan (`SpinController`: `SpinNear`,
  `SpinFast`, `SpinAt`; the fan 5 -> 16 rad/s, the turbine 2.5 -> 7).

## 3. The rings: a boost, no money

- **The updrafts' 25 rings and RING TOSS's are BOOST rings.** They lose the `StuntRing` tag, so `RingService` never
  sees them: no RING stunt, no cash. **`RingService` is not changed, and every other stunt ring in the game keeps its
  rule** (the sky park's, the quests').
- Each ring holds an invisible `HoopZone` (tag `RaceHoop`): the game's own ring push in `RaceFeatureController`, with
  the boost sounds, FOV kick, speed lines, trail and the ring flashing. New per-zone attributes (none = the config's
  numbers, as every race hoop): `Add`, `Time`, `Cap`, `Dir`, `Flat`.
- **Sized so the next ring and the deck are reached** (the rings stand where G2 built them, nothing moved):

  | ring | push | speed after |
  |---|---|---|
  | top ring (going up through it) | out along the glide, 60 studs/s over 0.5 s; the speed across the glide taken out | 60 |
  | glide ring 1 | +75 over 0.6 s, along the car's level travel | 135 |
  | glide rings 2, 3, 4 | +60 over 0.5 s each, capped | 150, 165, 180 |
  | RING TOSS's ring | +20 over 0.3 s | touchdown 9 studs further (55 of the deck's 126) |

  With no BOOST held, from a stop on the grille: every glide ring passed within 5.1 studs of its middle (inner
  radius 16), down on the deck 683 .. 710 out at 181 along / 45 down. Driven in at 20 .. 100 studs/s: every ring
  still passed (at most 9 off its middle by the design's maths), the deck reached, paid.
- **BOOST and FLY refill** on any driver's pass, as the game's rings do (`ActivityService` calls
  `VehicleService:refillJets`, at most once per ring every 2 s).
- **Pay (still a proposal)**: an updraft's share is the landing alone. Landed on the deck (a touchdown, still
  upright 0.6 s later): all of `updraft` = **$220**. The column flown but down elsewhere: the least share = **$50**.
  Before: sixths of $220 by rings passed + landing. RING TOSS: a landing pays all of `pad` ($120) with or without
  the ring (the ring was x0.8 without). The hour's cap and the first-clear bonus are unchanged.
- **The judge**: the column counts when the car goes UP through the top ring, no sooner than 0.7 s after the fan;
  until then no ring and no landing counts. A car that drives from the fan to the deck, or flies to the rings some
  other way, gets no result. The rings are still counted for the HUD.

## 4. Where the pads stand

All 25 clear in the design's check: off every deck (their own road's by 4), in nothing of their own place, in no
air zone. Studs from the pad to where the run starts: MAG ROLL 104, ZERO-G 156, RAIL CANNON 225, HOLO RUN 28,
MUDLARK 224, DOCKSIDE 213, FROSTBITE 197, SKY CLIMB 59, CAR GOLF 207, ICE LANES 171, ROAD JUMP 159, the other jump
pads 34 .. 142, the updrafts 53.

- Circuits: against the paddock's side. Golf, bowling: beside the entry apron. Jump pads, updrafts: beside the
  lane's first stretch (ROAD JUMP: beside its turning pad). LABS: one per machine, at each machine's own lead-in.
- **SKY CLIMB: the contract's "shoulder at the road's foot" does not exist.** The road up is a 66-wide highway with
  a barrier on both edges and four lanes of 15. So the pad stands in a **lay-by** on the west side (the side a car
  bound for the city is on), just past where the exit lane from the Coast highway ends: a slab 26 x 28.5 flush with
  the deck at (1979, 2326), and **the one barrier piece beside it is taken out** (32 long, at (1991.2, 1.5,
  2323.7), measured in `fixes\dump_junctions.json`). The builder takes whatever solid road part reaches into a box
  3.2 x 4.4 x 27.5 there, keeps it, and prints what it took. `"unpatch"` and `"undo"` put it back.
  **That dump is from before the junction fixes of this morning**: if those added a flare at that piece's end, the
  cut takes it too and says so. The next barrier's end (at 2339) is then a free blunt end beside the lay-by's exit:
  not treated.

Nearest existing thing: the launch plates and the game's boost pad (drive over = it acts). Different: a pad that
does nothing to a moving car and arms a stopped one. The lay-by: nearest the roadside stops; different: an opening
in a highway barrier with one painted pad, no building.

## 5. What changed, by file:line (staged, marked `ACTIVITIES 2 2026-11-23` / `(G2b`)

- `Shared/Activities.lua`: `Arm` :54; `Kinds.updraft` (RiseMin, StartUp, Settle) :101; the 25 rows regenerated
  (each with `pad`; the updrafts with `column`, `riseTime`; SKY CLIMB's gate, route and length from 140 along).
- `Shared/ActivityRules.lua`: `payBase` :180 (RING TOSS), :183 (updraft).
- `Server/Services/ActivityService.lua`: `onPad` :137, `padAt` :149, `clearDwell` :388, `disarm` :397, `padActs`
  :408, `stepPads` :438, `stepRings` :487, `tryStart` :513 (only the armed row), `step` :535 (:555), `armedFor`
  :592; `quiet` :329; the chained lap on trial :370, :217.
- `Server/Lib/Activity/Updraft.lua`: `start` :20, `sample` :29 (the column :41, the touchdown :61).
- `Client/Controllers/RaceFeatureController.lua`: `COLUMN` :95, `columnSpeed` :136, the hoop's attributes :627, the
  FLOAT loop's one branch :721, a Dir push's `kill` :753, the column :791, `Face` :826, the exit brake :851.
- `Client/Controllers/ActivityController.lua`: `startTarget` :347, `ringParts` :373, `drawRing` :404, `readArm`
  :438, `stepArm` :459.
- `Client/UI/ActivityHud.lua`: READY :100, the updraft's card :166, `quiet` :471.
- `Client/Controllers/SpinController.lua`: `SpinNear` / `SpinFast` / `SpinAt` :13 .. :80.
- `77_activities.lua`: `laySign` :459, `doCuts` :511, `layAir` :549, `spinUp` :598, `setKept` :918, `patchPlace`
  :987, `unpatchPlace` :1075, the modes :1144, the check's part 11 :1534. `clearOverDecks` (:818, the planning
  session's) is unchanged and is what lowers ground over the new slabs.
- `tools\`: `g2_kit.py` (`start_pad` :337 / :361, `pad_overlaps` :416, `hoop_model`'s `boost` :128), `g2_kinds.py`
  (`UPDRAFT` :202, `updraft_fly` :226), `g2_more.py`, `g2_track.py`, `g2_cannon.py` (the pads), `g2_design.py`
  (`same_as_built` :458, the pad and glide checks :214), `g2_turbines.lua` (the spin-up attributes), `g2_check.luau`,
  new `g2_b_plan.py` (the picture).

## 6. Checks (all offline)

- **`tools\g2_check.luau`: 462 passed, 0 failed; 42 files compile; 0 warnings** (230 before). New in it:
  - every earlier run is armed first and still starts, finishes and pays as before (every kind);
  - **unarmed, all 25 rows: nothing started, sent, set or told** (SKY CLIMB from the Coast highway's edge, under the
    arch, past the lay-by, to the top);
  - arming: across the pad at speed arms nothing; half a second is not enough; 1 s arms; it holds 30 s on the pad;
    20 s after leaving it lapses and the gate then does nothing; the pad drops it; it acts once a visit; another
    place's pad takes it over; refused in a chase / tutorial / arrest (the notice) and a quest / a dive (silent);
    lost when a chase begins; lost out of the car; the pad ends a run without a word;
  - the chained lap: quiet before its first checkpoint, OFF ROUTE after it;
  - the boost rings: refill, once per 2 s, no cash, no event;
  - the updraft judge: no column = no result (on the ground, and through the rings without the top ring); the top
    ring 0.2 s after the fan refused; flown but off the deck = the least pay;
  - **the real `RaceFeatureController`** (today's and the staged one, loaded with the real `FeatureConfig`,
    `DriveConfig` and `Tune`, on a point car): each updraft from a stop, driven in at 20 / 60 / 100, at 30 and 20
    fps, at 150 and 200 studs/s and with BOOST held; the before on today's module; the frame-for-frame replays.
- **`tools\g2_design.py`: 0 problems**; 3,347 part records the same as G2 laid them (5 with changed attributes: the
  columns), 131 new (25 pads x 4, 26 ring zones, 5 stretches of gentle air past the decks). 4,504 parts and 39 lights
  in all (4,373 / 39 before; the budget 9,000 / 120); the densest 1,024 circle 1,292 parts at the LABS.

## 7. Only a play test shows

- Every client piece: the ring's look and whether it reads on a phone behind the car; the READY panel; **the word
  START on the pad (I am not sure which way up it reads: if it is upside down from the entry, turn `StartMark` 180
  degrees)**.
- Whether drivers understand "stop on the pad" with no other hint.
- The throw's feel, the camera through 95 studs/s of climb and the stop at the top; the car's attitude leaving the
  grille (the check's car is a point with no wheels).
- `Face`: whether Arcade's air tilt really turns the car to the glide in the time it has (SNOW SPOUT).
- The glide at 135 .. 180 studs/s, the touchdown at 181 along / 45 down, and what the car meets off the deck's far
  end.
- The lay-by: that the barrier piece is the one I measured, the opening's look, the blunt barrier end beside it.

## 8. Faults I found and did not fix

- **DUST DEVIL's landing deck probably lies in a cut in a hill.** The design's ground rises along its glide from
  400 out to 23 studs over the deck's level at the deck (the still shows the rise where the rings lead). The glide
  comes in 13 up where the ground is 19: the car would meet the hillside before the deck. My height data is the
  layout's 32-stud grid, so look at it in Studio first. Fixing it means raising or moving that deck: a rebuild of
  that place's landing, not a patch.
- **A BOOST held all the way overshoots**: the rings are passed above from the second on and the car comes down
  860 .. 900 out, past the deck. The gentle air now runs 320 studs past the deck, so it comes down softly (45 down),
  but it is a miss and pays $50.
- **A racer cannot drop a lap on the pad**: a trial's pad lies off its route, so leaving the track for it is OFF
  ROUTE first, with its card, as today. The quiet drop works where the pad is inside the play area (golf, bowling,
  the updrafts).
- The glide ends at 181 studs/s on a 150-long deck: it rolls off the far end, as G2's own design did at 162.

## 9. Run order (Studio, one take under `build\PORT_LOCK.txt`)

1. Push: `fixes\stage_activities2\push_rows.lua` (its header has the lines), dry first. The 8 scripts must still
   equal `pre\src\`.
2. `C.run("77_activities.lua", "patch")`; poll `_G.MX_Activities`; read its report (the cut's line names what it
   took). `"dry"` first shows the cut without making it.
3. `tools\g2_turbines.lua`.
4. `C.run("77_activities.lua", "check")`: part 11 looks at the pads (there, flush, nothing over them), the rings (no
   StuntRing, a HoopZone), the columns (MaxRise), the cut (open).
- Not needed after it: breakables (no prop), ride walls (no building), the maps.
- **Do not leave the patch in without the scripts**: the old controller would read the column's Lift 250 under its
  old cap and push the top ring straight up. Scripts without the patch is safe (nothing starts by itself at once;
  the column and rings as before).
- **Undo**: `C.run("77_activities.lua", "unpatch")` (new parts gone, the barrier back, the patch's ground pasted
  back, every attribute its old value, the rings StuntRing again), then push `fixes\stage_activities2\pre\src\`
  back. A later `"apply"` of a place lays all of this on a fresh build (and `"undo"` takes it).

## 10. Left out

- Dead plates and a dead column for unarmed cars (section 1).
- Anything in `RingService`, `Skydive*`, `Radio*`, `CharacterService`, `VehicleService` (not staged, not needed).
- Moving the rings or the decks; DUST DEVIL's landing; a taper on the barrier end at the lay-by.
- Minimap marks for the pads.
