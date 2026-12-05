# Contract G2b: no activity ever starts by itself; the turbines throw you up fast (2026-11-23). FILES ONLY.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. Then `contracts\G2_things_to_do.md`, `reports\G2.md` (whole), the scripts as they stand in
`src\` (they were pushed today): `Shared\Activities.lua`, `Shared\ActivityRules.lua`, `Server\Services\
ActivityService.lua`, `Server\Lib\Activity\*.lua`, `Client\Controllers\ActivityController.lua`, `Client\UI\
ActivityHud.lua`, `Client\Controllers\RaceFeatureController.lua` (FLOAT, LAUNCH), and the builder
`77_activities.lua` with its data (`tools\g2_design.py`, `tools\g2_data\`).

## The user played the build today (2026-11-23). Word for word
**"Dont like being forced into a race."** and **"for the windd turbine that needs to push you up fast"**. Also,
of the map: "still lot of open space ... still lackluster" (not this contract's to fix).
What happened (the planning session's reading, from the code): every activity starts by driving through its gate
or onto its plate. The sprint SKY CLIMB has its start arch across the sky road itself, so anyone driving up to
the sky city was put into a timed run with a HUD and "OFF ROUTE"; a circuit beside a road starts the moment a car
crosses its line. And the updraft's column lifts at `Lift = 60` under the FLOAT's rise cap, about 25 studs a
second: 110 studs in 4.3 s.

## 1. Nothing starts unless the player chose it
- **Rule: a run starts only after a deliberate act.** Design the least annoying deliberate act that needs no HUD
  button and no text wall, the same for every kind, and plain on phone, keyboard and pad. The planning session's
  pointer (better it if you can): **a START pad beside each place's entry, off the driving line: stop on it
  (under 5 studs/s for about 1 s: a ring fills round the pad's icon) = armed for that place for the next 20 s;
  the run then starts at the gate / plate as today. Not armed: the gate / plate does nothing at all (no HUD, no
  timer, no notice).** For a pad or an updraft, where the plate IS the place, the same pad sits before the
  run-up. Arming is server-side state (the server's own samples of the car); the client only draws the ring.
- SKY CLIMB: its arch may stay over the road as scenery, but it never starts a run for a car that was not
  armed on its own START pad on the shoulder at the road's foot.
- A circuit's "next lap is already under way" chaining stays only while the player keeps racing: leaving the
  track ends it quietly (no fail card for someone who just drove away).
- An armed or running player can always drop it: drive off (as today) or stop on the pad again.
- Chases, the tutorial, quests and dives refuse arming as they refuse starts today.

## 2. The turbine throws you up FAST
- The column must feel like being fired upward: **reach the top ring (100 .. 110 up) in about 1.5 s, not 4.3**:
  a much stronger lift with its own rise cap for this zone (today's FLOAT caps every zone's climb at one number:
  read `RaceFeatureController` FLOAT: `Lift`, `F.MaxRise`, `F.Ease`, `F.Gravity`): add a per-zone attribute
  (e.g. `MaxRise`, and an entry kick so the first frame already moves) without changing any other FLOAT zone in
  the game (the races' zones must behave bit for bit as today: prove it).
- The exit at the top must stay controllable: the lift eases off in the last 20 studs so the car tops out near
  the gold ring (within the judge's window), then the glide as today (its `GlideAir` lift may rise a little if
  the faster climb needs it to make the first ring). Keep the car upright through the column (the pad's rule
  refuses a tumbling car; say how the lift avoids spin).
- More show, since the user asked for a "wind turbine blowing you up": the planning session stood the game's
  windmill beside each pit today (`tools\g2_turbines.lua`: `Map.MXLand.Activities.<id>.Turbine`, rotor tagged
  MXSpin, SpinSpeed 2.5); add to the column what makes the blast read: fast streaks up the column (the builder's
  air effect, stronger), a whoosh by the game's existing boost sound path at entry (no new sound asset), the
  rotor spinning up while a car is in the column if that is a few lines.
- The server's updraft judge and its plausibility windows widened to the new speeds (an honest car never
  refused; a car that skips the column still refused). The pay is unchanged.

## Rules
- Changes marked `ACTIVITIES 2 2026-11-23`, additive, data-driven (the pads' places come from the design data:
  extend `tools\g2_design.py` so `Activities.Places` rows carry their START pad; regenerate, never hand-edit the
  DATA block). No new remote unless needed (say why). No Neon, no new Light, minimal text.
- The builder: `77_activities.lua` gains what lays the START pads and the stronger column (its `clearOverDecks`
  was rewritten by the planning session today to lower the ground by its surface cell: keep that; and
  `tools\g2_turbines.lua` must still run after an "apply": do not remove the `Turbine` folders' place). A mode
  to add ONLY the new pieces to the 25 places that stand (`"patch"`: no undo / rebuild of what stands), plus the
  normal "apply" laying them on a fresh build. Each pad on ground or paving flush with what it stands on, clear
  of every deck's lanes, crashable-free (a painted plate with a low kerb ring, nothing to hit).
- Staged scripts start from today's `src\` (re-copy `pre` right before you finish).

## Proof without Studio
`tools\g2_check.luau` extended: an unarmed car through every gate and plate: nothing starts, no event sent (all
25 rows); armed: starts as before (every kind); arming times out; arming refused in a chase / quest / tutorial;
SKY CLIMB driven unarmed from foot to top: nothing; the column flown with the new numbers on the real
`RaceFeatureController` force rule: time to the top ring, the speed there, the judge's result, the races' FLOAT
zones unchanged (same force, frame for frame, on a recorded path). Compile every file.

## Output
`MX\fixes\stage_activities2\src\...`, `pre\src\...`, `push_rows.lua`; `77_activities.lua` (revised; keep the one
you start from as `pre\G2b\77_activities.lua`), `tools\g2_*` updated, `reports\G2b.md` (what changed by
file:line, the arming rule as built, the column's numbers before / after, check counts, what only a play test
shows, run order: push, then `77_activities.lua` "patch", then `tools\g2_turbines.lua`), and a picture
`reports\G2b.png` (a START pad at a track and at the sky road's foot in plan, and the column's height against
time before / after). Final message, five to ten lines.

## CHANGED 2026-11-23, about 50 minutes after the agent started: THE AIR RINGS PAY NOTHING; THEY BOOST. (the planning session writes this file; nobody else does)
The user, word for word: **"the rings shouldnt give you movey just boost you in the air like a speed boost"**.
The updrafts' glide rings are StuntRing models today (RingService: a RING stunt with its cash, a boost refill).
For the activities' rings (the updrafts', and the ring at RING TOSS): passing one gives NO cash, no stunt cash
and no pay share: it gives a SPEED BOOST in the air: a push along the car's heading (the game's own boost push
path in `RaceFeatureController`: the kick the boost pads use, sized so the next ring and the landing deck are
reached with room), with the boost effect and sound, and the boost meter refilled as the game's rings do. Find
how RingService pays a ring and make these rings not pay WITHOUT changing the game's other stunt rings (the
user named the air rings they flew: the old map's stunt rings keep their rule; say so in the report). The
updraft's pay no longer has a rings share: its quality share comes from the landing alone (say the new numbers;
the pay stays a proposal). The judge still counts rings for the HUD.
