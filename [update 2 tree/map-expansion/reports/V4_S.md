# V4 S: SKYDIVE 4, the course, the rules, the server, the map builder, the proof (builder S, 2026-11-27)

Contract: `contracts\V4_skydive_high_varied.md` (sections 2-5, 6 S). Stage: `fixes\stage_skydive4\`. Nothing was pushed, nothing
ran in Studio, no MCP tool was called. Builder C's files were not touched (I read `Shared\SkydiveView.lua` in the stage to
check the fields C reads from my modules).

## Summary

- THE PICTURE: `reports\V4_course.png` (first version written before the rules; redrawn at the end from the final data with the
  perfect autopilot's real flight on it).
- THE COURSE: 45 rings in nine sections from y 9,760 down to 82, each its own kind and colour; the sky stage's 36 over the cloud
  deck at 3,400, the ground stage's 9 under it. **Need 23** (floor(45 / 2) + 1). The dive starts at y 10,003.
- THE PROOF: `tools\v4_skydive_sim.luau` **306 passed, 0 failed** (Lune 0.10.5, 630 s; A 93, B 1, C 50, D 91, E 12, F 5, G 54;
  74 whole and partial dives flown and judged). Autopilots: **perfect 41 of 45 on the easy line and 41 on the hard line** (41 is
  the most one dive can pass), **average 33**, **sloppy 26**; all land on the islet with the canopy opened under 1,400; dive
  lengths 155 / 150 / 123 / 119 s.
- 5 staged scripts changed (S's list); both builders changed; `push_rows.lua` (5 rows). No other file touched.

## 1. The course, section by section

The course is data in `Shared\SkydiveConfig.lua` (`SkydiveConfig.Course.Sections`), laid in THE COURSE'S FRAME: from the apex's
flat point (2650, 3900), `f` = studs forward along the dive's start way (`Skydive.courseDir`, north-north-east: the way the
body and the camera face as the dive starts; the free-fall camera's yaw stays there unless the player turns it, so `f` / `r`
are the player's own forward / right in free fall) and `r` = studs to its right; `y` = world height. `Skydive.rings()` lists the
45 rings by height (both fork lines interleaved), which is the play order. Picture: `reports\V4_course.png` (today's and the
new course side by side at one scale, side view with heights and metres, the cloud deck, the stages, each section in its
kind's colour, the perfect autopilot's real flight; a top view under it).

Kinds and colours (`Rings.Kinds`; none Neon, every pair 60+ apart in RGB, the nearest two 87: gap and canopy): big cyan (64, 200, 255),
slalom magenta (240, 70, 190), chain yellow (255, 240, 0), gap orange (255, 132, 28), gate violet (150, 92, 255), easy green
(46, 214, 104), hard red (232, 40, 46), mover blue (48, 104, 255), breakout white (250, 250, 250), canopy gold (240, 200, 80,
SKYDIVE 3's). The boost by kind (share of FallSpeed 45 along the heading / of FallLift 45 off the sink): 1 / 1 for all but
slalom 0.3 / 1 and hard 0.3 / 1 (a push along the heading throws a weave wide) and chain 0 / -0.9 (no push across, a 40 studs/s
pull DOWN: hold still and it sucks you through). Counts below: perfect / average / sloppy autopilot (easy line).

| | section | kind | rings (radius) | heights | layout (course frame f / r; world) | what you do | numbers that prove it |
|---|---|---|---|---|---|---|---|
| A | WARM-UP | big | 4 (55) | 9,760 / 9,500 / 9,300 / 9,100 | f 60 / 110 / 180 / 240, r 0 / -25 / 10 / 70; world (2675, 3845) .. (2812, 3710) | nothing much: the first is where the 30 studs/s carried out of the car drifts you hands-off, then 55 .. 90 across per 200 .. 260 down | 4 / 4 / 2 (the sloppy one misses A1 on purpose, and so A2: 128 off, out of its 50 % reach after its 0.6 s lag) |
| B | SLALOM | slalom | 6 (30) | 8,900 .. 7,500, every 280 | r +180 / -130 / +210 / -160 / +230 / -110 (swings -310 +340 -370 +390 -340), f 290 .. 490 | full track left, full track right; the widest with a flare | a pilot never late but held to 60 % stick: 3 of 6; 70 %: 4; 80 %: 5; 90 % and 100 %: 6. Autopilots 6 / 3 / 3 (the weak ones keep to one side: every other ring) |
| C | CHAIN | chain | 6 (20) | 7,300 .. 6,900, every 80 | one column at f 530, r 40 (world (2904, 3433)) | hold still: each ring pulls you down through the next (0.5 s apart) | hands off from C1: from still 6 of 6, from the perfect pilot's own way in 6 of 6, with 20 studs/s of its own across carried in 6 of 6; autopilots 6 / 6 / 6 |
| D | THE LONG GAP | gap | 2 (30, 40) | 6,800 -> 5,980 | D1 under the chain; D2 1,150 across in 820 down, 22 degrees back of right (where back + right on a keyboard takes you under the start's camera); world (2908, 3424) -> (3707, 4251) | flare AND track the whole way (glide 1.6); a track alone glides 1.36, a dive 0.85 | from the perfect pilot's own state at D1: a full dive at it misses by 429, a plain track falls short by 53, flare + track makes it. Autopilots 2 / 1 / 1 |
| E | GATES | gate | 5 (36) | 5,820 .. 4,990, every ~208 | leaning 50 / 60 / 70 / 75 / 80 degrees off straight down toward the left; each 157 further left (r 1,000 -> 372) and 30 on: a staircase of 0.75 across per stud down; world (3619, 4182) -> (3096, 3815) | track left through each, the gates more upright as you go | the perfect pilot passes each moving across along its lean at 50 / 53 / 52 / 52 / 35 studs/s; autopilots 5 / 3 / 1 (a 50 % stick glides at most about 0.68 < 0.75: it falls behind) |
| F | THE FORK | easy + hard | 1 shared (42) + 4 easy (45) + 4 hard (20) | 4,850; pairs at 4,695 / 4,540 / 4,385 / 4,230 | shared at f 300, r 300; EASY r 330 / 360 / 380 / 370 (steps 50 50 45 41: a gentle drift right); HARD r 100 / -90 / 90 / 140 (swings 204 194 184 64: out to the left and back) | choose: big rings drifting on, or small ones swung out wide (the hard line needs flare on its swings) | each pair at one height, 230 .. 450 apart: one ring of each pair a dive (41 = n - 4 the most); from Fe1 / Fe2 / Fh1 / Fh2 the perfect pilot told to take the other line's next ring cannot; perfect 5 on either line; average 5, sloppy 4 |
| G | MOVERS | mover | 4 (30) | 4,090 / 3,965 / 3,840 / 3,715 | over the fork's end (f 450 .. 470, r 250 .. 300): G1 slides across 80 / 5 s, G2 circles 70 / 6 s, G3 slides along 75 / 5.5 s, G4 circles 60 / 4 s | time it: dive or flare so you arrive when the ring is there | the perfect pilot 4 of 4, also with the judge 0.15 and 0.25 s behind its client; a body crossing a mover's rest place while the mover is away is not counted; autopilots 4 / 4 / 2 |
| | CLOUD DECK | | | 3,400 (white-out 3,620 .. 3,220) | the diver's client's opaque floor | | the ground asked for once, at the band's top |
| H | BREAKOUT | breakout | 6 (40 / 25 / 45 / 22 / 35 / 28) | 3,000 .. 750, every 450 | an arc round the south of the islet, Cloud Nine's rock on the left as it swings west: world (3090, 3604) -> (2950, 3800) -> (2760, 3935) -> (2560, 3990) -> (2400, 3990) -> (2310, 3900), turning 100 degrees; it ends south-south-west of the first gold ring, moving the way the gold rings run | follow the arc as the islet and the city come into view | steps 241 / 233 / 207 / 160 / 127 per 450 down; autopilots 6 / 6 / 6 |
| I | CANOPY | canopy | 3 (32) | 160 / 118 / 82 | SKYDIVE 3's: round the islet's east side (bearings 110 / 40 / 340 at 260), upright | under the canopy (it opens only under 1,400; by itself at 220) | autopilots 3 / 1 / 1 |

45 rings: 36 in the sky stage (A .. G, drawn by the diver's client), 9 on the ground stage (H, I: the map's). Need 23.
Nearest two rings' reaches: 36 studs apart (a mover anywhere on its path counted).

## 2. The proof: `tools\v4_skydive_sim.luau`

Run: `"C:/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe" run tools/v4_skydive_sim.luau` from
`[update 2 tree\map-expansion` (about 11 minutes; `quick` = the four main flights only, about a minute). Result: **306 passed,
0 failed** (A 93, B 1, C 50, D 91, E 12, F 5, G 54; 630 s). It writes `tools\v4_data\paths.json` (the four main flights) for the
picture.

THE AUTOPILOTS (`tools\v4_pilot.luau`), through the real `Skydive.step` at 60 steps a second, judged 10 times a second by the
server's own pure tests (`plausibleStep`, `crossed` with the sample's server time, `sinking`), the boost on the judge's word
(`Skydive.boost(d)` with no ring, as a client): one controller for all three; a skill is its lag (it steers on its own dive
as it was that many s ago) and its stick (the share of the move control it ever pushes).

| autopilot | line | rings | by section A B C D E F G H I | landing | canopy opened at | dive length |
|---|---|---|---|---|---|---|
| perfect (0 s late, 100 %) | easy | **41 of 45** | 4 6 6 2 5 5 4 6 3 | islet, 8 from the bull's-eye | 416 | 155 s |
| perfect | hard | **41 of 45** (bar n - 6 = 39) | 4 6 6 2 5 5 4 6 3 | islet, 4 | 405 | 150 s |
| average (0.35 s late, 70 %) | easy | **33** (bar need + 6 = 29) | 4 3 6 1 3 5 4 6 1 | islet, 24 | 327 | 123 s |
| sloppy (0.6 s late, 50 %, misses ring 1) | easy | **26** (bar need = 23) | 2 3 6 1 1 4 2 6 1 | islet, 39 | 319 | 119 s |

41 is the most one dive can pass (n - 4: one ring of each fork pair). Never one bad sample for any of them. The average
pilot also flown through the REAL SkydiveService (section D): the islet with 33 rings.

Nudged (lag x0.85 / 1 / 1.15, stick x0.93 / 1 / 1.07, 9 runs each): average 34 34 35 31 33 35 32 34 33 (worst 31, 8 of 9 on the
islet); sloppy 25 27 25 25 26 27 26 26 25 (worst 25, 6 of 9 on the islet: a 50 % canopy turns 130 studs wide, more than the
islet's 110, so a late weak one that arrives high can drift off it; SKYDIVE 3's sim found the same 6 of 9). The bars are
judged on the counts; the nudged landings are reported, as in SKYDIVE 3.

THE CHARACTER OF EACH SECTION (section C):
- B: never late, held to 60 % stick: 3 of 6; 70 %: 4; 80 %: 5; 90 %: 6; full: 6.
- C: hands off from ring C1: a still body 6 of 6; from the perfect pilot's own way in 6 of 6; with 20 studs/s of its own carried
  across (its steer, dying over TauSteer) 6 of 6.
- D: from the perfect pilot's own state just after D1, told to go for D2 one way only: a full dive misses it by 429, a plain
  track falls short by 53, flare + track makes it.
- E: every gate passed moving across along its lean (50 / 53 / 52 / 52 / 35 studs/s; the bar is 30).
- F: each pair at one height and further apart than both reaches; from Fe1 and Fe2 the perfect pilot told to take the hard
  line's next ring cannot, nor from Fh1 and Fh2 the easy line's; every flight passed at most one ring of each pair.
- G: the judge 0.15 and 0.25 s behind its client (positions that late, the word that late): still 4 of 4 movers, 41 of 45;
  `crossed` counts a mover where it was 0.25 s before the sample, and not at its rest place while the ring is away from it
  (section A, at a server clock of today's size, ~1.76e9 s).
- Every one of the 45 rings is passed by some autopilot. No two rings' reaches overlap (a mover anywhere on its path).
- Every extreme held all the way down from 10,000 (dive / track / flare 8 ways, hands off, circling on the brake and sped up, a
  switch whenever allowed): never struck by the judge. The slowest honest dive (a full flare circling to 1,400, then the
  canopy braked round a circle): 356 s, inside Judge.MaxTime 540; hands off to the switch's ceiling, then the canopy braked
  round a circle: 274 s. Cheats (teleport, too fast across, climbing, hovering) caught.

THE SERVICE (section D, SKYDIVE 3's checks carried over on the staged SkydiveService): the intro from a talk (cut "full" once,
then "run") and from each pad; the take at Intro.Fade; no dive before Cuts - Early; skips; HoldMax by itself; the hold's far
focus; the dive's start at y 10,003 (the focus the body's: never the far focus on a flying body); `start` with `total` 45 and
`need` 23; NO ground asked for at the start; an "open" at 10,000 refused, one at 2,000 refused, one under 1,400 taken; a whole
perfect dive through the real judge (41 rings, the movers judged at the samples' server times, the islet); THE GROUND ASKED FOR
ONCE (both spots, one call each) as the diver first comes under 3,620; the canopy opened under 1,400; SkyCar and the car; the
wait running out; every refusal (chase, race, tutorial, cuffed, passenger, a second intro, no parachute, another quest on a
pad); a pad's card and BUY; a death, a reset, a leave and a race at every stage; the put-back (hands off from 10,000 ends in
the sea: put back); a client late reaching the apex and one that never gets there; the old way in (low: the ground asked for
at once, and never again) and the edge. After every one: no skydive attribute, the root free, the focus nil, no SkyVest, no
state left; no warning from the service.

E (MissionService's skydive block, cut out and run): 22 rings counted once each, one short = no clear, enough = the car first,
the clear in the car or when the wait runs out, the put-back between, ring 45 counts, another quest untouched; the client's
own ring guess off (`a.radius = 0`).
F (the project's RadioService, read only): the take carries the radio, the islet car does not take it, handBack.
G: SKYDIVE 3's guards still in the project's ChaseService / CharacterService / ActivityService / VehicleService /
RadioService; SKYDIVE 4's lines in the staged files; the five `pre\src\` files equal the project's `src\` (2026-11-27); every
Skydive function C and the film call exists; the 5 staged scripts and both builders compile.

## 3. What I tuned and why (in the order it happened; every step measured by the sim)

The contract's numbers (the apex, the deck and band, the fall, OpenMaxY, DrawAhead / DrawMax, the Sky block) were not tuned.
The course was laid first as the contract's nine sections (the picture's first version), then flown by the three
autopilots after each change. Every change was to a SECTION's numbers, never to the idea; the bars were never met by making
a section plainer than its character (the checks of its character run beside the bars).

1. First pass: perfect 40 / 40 (easy / hard), average 30, sloppy 24 (bars 39 / 29 / 23). The chain's yellow was 48 from the
   canopy's gold: chain -> pure yellow (255, 240, 0).
2. THE GATES' STAIRCASE was 195 across per 170 down (slope 1.15): steeper than a 70 % stick can glide at all (its best is about
   1.03 with flare and track mixed), so the weaker pilots, once behind, never came back (average 1 of 5, and everything after
   it slipped). Now 157 across per ~208 down (0.75: a 70 % stick holds it, a 50 % one, 0.68, falls behind slowly), the gates
   radius 32 -> 36. The lean of each gate (50 .. 80 degrees) unchanged.
3. THE FORK: the easy line went left and the hard line right, and the staircase ends going left: a late diver (behind, to the
   right) could not get back to the easy line; and the two lines met at their end so that a hard-line diver could finish on
   the easy line. Mirrored: the easy line now drifts gently right from the staircase's end (steps 41 .. 50), the hard line
   swings out to the left and back (184 .. 204), the pairs at one height. Then the hard swings 224 -> 204 / 194 / 184: the
   perfect pilot missed one swing of 200 in 150 down (TauSteer 0.6 makes a reversal cost about 90 studs).
4. THE MOVERS followed the fork's end; amplitudes 60 .. 80 (90 was the first G3's), periods unchanged.
5. THE BREAKOUT was first a hook left that ended NORTH of the first gold ring's way in: every pilot came to its opening point
   moving south, away from the gold ring, and a 50 % canopy's U-turn (260 across) took it to within 100 studs of Cloud Nine's
   rock, under its top. Re-laid as an arc round the SOUTH of the islet that ends south-south-west of the first gold ring,
   moving the way the gold rings run (the canopy flies the way the body was going when it opens).
6. THE WARM-UP: A1 9,700 -> 9,760 and radius 50 -> 55 (the sloppy pilot's deliberate miss of A1 left A2 out of its reach;
   it still is: 128 off with reach 57, after its 0.6 s lag. Left so: the miss is its own choice).
7. The autopilot (not the course): a tilted gate was taken for "passed" when the body was past its infinite plane far off to
   the side (fixed: passed = under its rim); the canopy part now OPENS when a rollout of its own canopy flight (with its own
   lag) goes through the first gold ring, from a free fall that drifts along that ring's way in; under the canopy it flies the
   glide the ring needs (speed-up or brake: the plain glide is the flattest) and weaves off height it has too much of. Before
   that the weak pilots missed every gold ring (they opened too high or too late for their own stick).

Final: perfect 41 / 41 (the most one dive can pass), average 33, sloppy 26.

## 4. Files, file by file (line numbers are the staged files')

Sizes as staged: `Shared\SkydiveConfig.lua` 35,325 bytes, `Shared\Skydive.lua` 32,300, `Server\Services\SkydiveService.lua`
53,888, `Shared\NetDefs.lua` 17,182, `Server\Services\MissionService.lua` 95,675, `build\81_skydive_launch.lua` 51,418,
`build\66b_quests_skydive.lua` 24,597. (The stage's other changed files, SkydiveController, SkydiveIntroController, the new
SkydiveSkyController, SkydiveHud, SkydiveIntro, SkydiveView, are builder C's.)

### `src\Shared\SkydiveConfig.lua`
- Header: the SKYDIVE 4 block (the user's words, the two stages, the fall, the course, OpenMaxY).
- `Launch.Apex = (2650, 10000, 3900)` (was 2,800).
- NEW `SkydiveConfig.Sky = { DeckY 3400, Band { top 3620, bottom 3220 }, Top 10400, DeckSize 16000, DeckTile 2000, Clouds 36,
  CloudReach 900 }` (contract section 3 exactly; C may add fields).
- `Area = { min (1050, -40, 1900), max (5050, 10400, 6450) }` (top = `Sky.Top`; every ring 600+ inside its walls, checked).
- `Fall = { Down 110, DiveMul 1.6, FlareMul 0.5, Track 150, Forward 150, Back 60 }` (the contract's numbers, none tuned; TauV /
  TauCoast / TauSteer unchanged 0.7 / 3 / 0.6).
- `Canopy.OpenMaxY = 1400` (new; AutoOpenY 220 unchanged).
- `Rings`: `Radius 32` kept (the template's radius at scale 1 and a row's default), `Slack 2`, NEW `MoveSlack 3`, `MoveLag 0.3`,
  `Boost` unchanged, NEW `Kinds` (ten kinds: `color`, `boost` = share of FallSpeed, `lift` = share of FallLift, `word`), NEW
  `DrawAhead 2200`, `DrawMax 10`; `List` filled from `Course`.
- NEW `Course = { Sections = { A .. I }, Islet, CanopySize }` and `course()` (replaces SKYDIVE 3's winding line).
- `Judge.MaxTime 480 -> 540`, NEW `Judge.OpenSlack = 60`.
- `Mission.Need = floor(#Rings.List / 2) + 1` = 23 (computed: always a majority).
- Comments: Stream (the ground asked once under the deck).

### `src\Shared\Skydive.lua`
- Header: the SKYDIVE 4 interface.
- `Skydive.canOpen(d)`: also `d.p.Y <= Canopy.OpenMaxY`.
- `Skydive.boost(d, ring?)`: free fall by the ring's kind (`boost` x FallSpeed along the heading, `lift` x FallLift off the
  sink; the chain: 0 and -0.9 = a pull down). `ring` = a row or its index; none = `Skydive.passedRing(d.p)` (the client's
  SKYDIVE 3 call `Skydive.boost(d)` on the "ring" word still works and gets the right kind).
- Ring type: `{ index, cf, r, kind, stage, section, branch?, move?, pos, radius, stack }` (`pos` / `radius` / `stack` kept for
  old callers: MissionService reads `pos`).
- `Skydive.rings()`: the new shape; `stage` = "sky" above `Sky.DeckY`.
- NEW `Skydive.ringCF(ring, t)`: a slide (`axis x amp x sin`) or a circle round the rest place (`axis` and `up x axis` for a
  ring lying flat: the same as C's own fallback in SkydiveView), phase from `(t / period) % 1` (exact at today's server
  clock, ~1.76e9 s); `t` nil = at rest.
- `Skydive.ringReach(ring?)`: the ring's `r + Slack`; none = `Radius + Slack` (old callers).
- NEW `Skydive.passedRing(p, back?)`: the ring the body has just crossed (its plane behind the body by 0 .. 240, within reach +
  a mover's swing + 90 of its middle in the plane).
- `Skydive.crossed(a, b, got, t?, t0?)`: a mover judged where it WAS: the crossing point and its moment come from the path (a
  mover's plane never moves: it slides or circles in it), its middle taken at that moment and up to `Rings.MoveLag` before
  it (7 moments), the nearest against reach + `MoveSlack`. No `t`: every ring at rest.
- `boostRoom`: the strongest kind's push or the canopy's.

### `src\Server\Services\SkydiveService.lua`
- Header: the SKYDIVE 4 notes.
- `DiveState.prevS` (the last sample's server time), `DiveState.asked`.
- `groundBelow()` = `Sky.Band.top`.
- `bail` (the old way in, low): asks for the ground at once; `start` carries `need`.
- `startDive` (the intro's dive at 10,003): NO `askGround` (it was called here in SKYDIVE 3); `start` carries `need`.
- `judge`: `nowS = workspace:GetServerTimeNow()`; asks for the ground ONCE when the diver first comes under `Sky.Band.top`;
  `Skydive.crossed(prev, pos, st.got, nowS, st.prevS)`.
- `onSkydive` "open": refused when the root is higher than `OpenMaxY + Judge.OpenSlack` (the canopy still opens itself at 220).
- `debug` shows `asked`. Everything else (the intro, the take, the hold's far focus, `diveStart`, the islet car, SkyCar, the
  put-back, `drop`, the edge, the refusals) is SKYDIVE 3's, line for line.

### `src\Shared\NetDefs.lua` (comments only)
- The Skydive remote: "open" refused above OpenMaxY; "start" adds `need`. Names and rate unchanged.

### `src\Server\Services\MissionService.lua` (one hunk, `SKYDIVE 4 2026-11-27`)
- The skydive's `a.radius = 0` when `Rings.Kinds` exists. Why: MissionController guesses a ring pass on the client with ONE
  radius and every ring AT REST (`Rules.segCrossesRing(..., Rules.ringFrameAt(a.points, i, a.frames), r)`, then plays the ring
  sound). With rings from 20 to 55 and moving rings that guess rings for near misses of the small ones and for the rest place
  of a mover that is elsewhere. 0 = no guess: every pass sounds on the server's own "ring" word (as any pass the guess missed
  did before). Nothing else reads `a.radius` for this quest (MissionService judges kind "rings" only; the skydive is kind
  "skydive").

### `build\81_skydive_launch.lua`
- `BUILD = 4`; `ours()` = SkyBuild 3 or 4 (SKYDIVE 3's folder and SkyProps are this builder's own: "apply" replaces them);
  a stray Skydive2 goes to `ServerStorage.MXRemoved.Skydive4`; "undo" puts back only SkyTook = 4.
- `RING_SEGMENTS 12 -> 10`, `ringParts(parent, cf, r, color)`: 10 plain blocks round the circle (tube 2.6 x r / 32), all the
  colour given, attribute `Tint = true`, anchored, not solid / queried / touched, no shadow (not `L.lens`: its colour lift would
  make the map's rings paler than the client's).
- THE RINGS: only the 9 ground-stage rows (`stage == "ground"`): `Rings.RingNN` (NN = the index in `Skydive.rings()`: 37 .. 45),
  WorldPivot = the ring's frame, attributes Index / Kind / Radius / Section / Stack, Persistent, tag SkyRing, the kind's colour.
- NEW ASSETS in `ReplicatedStorage.RoadsterAssets.SkyProps`: `Ring` (the template: radius 32, frame at the origin facing down,
  no PrimaryPart, WorldPivot = the frame, attributes Radius / Segments) and `Cloud` (a clone of `ServerStorage.MXKit.Cloud`
  (Toolbox 71885479, 30_skyrock.lua's cloud); a lone part is put in a Model; scripts / lights / prompts removed; every part
  anchored, not solid / queried / touched, no shadow; the biggest part renamed "Cloud" if none is; the pivot = its box's
  middle, upright (PivotOffset when it has a PrimaryPart, else WorldPivot); attributes Across / Up / AssetId).
- "dry" refuses when `MXKit.Cloud` is missing or holds a script; prints the cloud's parts and box.
- CHECKS: the 9 ground rings (place, facing, radius, attributes, Persistent, tag, 10 parts on the circle, the kind's colour,
  Tint), no sky-stage ring in the map, nothing solid within 120 of a ground ring, the template (10 Tint parts on the radius-32
  circle about its pivot, flags, no PrimaryPart) and `ScaleTo(55 / 32)` / `ScaleTo(20 / 32)` measured, the cloud (flags, a part
  named Cloud, its pivot its box's middle). The pads, THE BOUNCER and THE LIFEJACKET's code (its frame is seen: not touched)
  are SKYDIVE 3's.

### `build\66b_quests_skydive.lua`
- `QUEST.need = 23`; `NEED_WORD = "twenty-three"`, `TOTAL = 45`.
- JETT's lines (only JETT, 4 .. 16 words, no "Tesla", no brand):
  - hello: "Highest jump in the world: you start above the clouds." / "Grab a parachute and my bouncer throws you sky high."
  - sell: "Nobody leaves my runway without a parachute. Twenty-five grand." / "Vest on, my bouncer does the rest. Twenty-three rings, then the islet!"
  - offer: "Vest on. My bouncer sends you over the cloud sea." / "Fall through twenty-three of my rings, then land on the islet."
  - progress: "Twenty-three of my rings, then back in your car on the islet!" / "Missed? My SKYDIVE pad by the bouncer sends you up again."
  - done: "Twenty-three rings from above the clouds. You were born to fall."
- Checks: need 23 = floor(45 / 2) + 1 against the pushed config, the apex at 10,000 and the Sky block (the pushed config is
  SKYDIVE 4's), the lines hold "twenty-three", "cloud", "vest", "bouncer", "car" and no word "ten" / "six".

### New
- `tools\v4_skydive_sim.luau` (the proof; sections in its header), `tools\v4_pilot.luau` (the autopilots it flies),
  `tools\v4_course_dump.luau` (both courses as JSON for the picture), `tools\v4_course_picture.py` (the picture),
  `tools\v4_data\course.json`, `paths.json` (data), `reports\V4_course.png`, `fixes\stage_skydive4\push_rows.lua` (my 5 rows).

## 5. Run order in Studio (the coordinator)

1. Push ONE table: my `push_rows.lua` (5 rows) + C's rows (`build/tools/push_files.lua`, dry then real). First check every
   `pre` still equals Studio (the sim's section G checked the five against the project's `src\` on 2026-11-27).
2. `C.run("fixes/stage_skydive4/build/66b_quests_skydive.lua", "dry")` (any region): read its CHECKS (expect 0 failed), then
   `"apply"` (it strips SKYDIVE 3's MX SKYDIVE blocks and writes the new ones: need 23, the new lines).
3. `_G.MX_REGION = "sky"; C.run("fixes/stage_skydive4/build/81_skydive_launch.lua", "dry")`: read "MEASURED IN STUDIO" (the
   cloud prop's parts and box; the lifejacket as before); then `"apply"` (it replaces SKYDIVE 3's Skydive2 folder and SkyProps:
   9 rings instead of 18, the two new assets; its checks run at the end); `"check"` any time.
4. Undo, reverse order: 81 `"undo"` (then `fixes/stage_skydive3/build/81_skydive_launch.lua` "apply" lays SKYDIVE 3's map
   again), 66b: `fixes/stage_skydive3/build/66b_quests_skydive.lua` "apply" (need 10, SKYDIVE 3's lines), push the five
   `pre\src\` files back.

## 6. For builder C and the coordinator (interface notes)

The interface of contract section 3 is implemented exactly; extensions only (old names kept):
- `Skydive.rings()` rows also carry SKYDIVE 3's `pos`, `radius` (= `r`) and `stack` (1 free fall, 2 canopy). C's
  `SkydiveView.ringList` reads `cf`, `r` / `radius`, `stage`, `kind`, `section`, `branch`, `move` (axis / amp / period / phase /
  circle): all there. The play order is by height; in the fork the easy and hard rings of a pair are interleaved (easy first).
- `Skydive.ringCF(ring, t)`: C's own fallback in SkydiveView turns a circle with `up x axis`, the same as mine for a ring lying
  flat (every mover lies flat), so even the fallback agrees.
- `Skydive.crossed(a, b, got, t, t0?)`: the optional `t0` (the earlier sample's server time) is mine; without it the segment is
  taken to start 1 / Judge.Hz before `t`.
- `Skydive.boost(d, ring?)`: the client may keep calling `Skydive.boost(d)` on the "ring" word (SKYDIVE 3's call): with no ring it
  finds the ring just crossed itself (`Skydive.passedRing(d.p)`), so the chain's pull down and the slalom's small push come out
  right. Passing the word's `index` (`Skydive.boost(d, data.index)`) is exact and cheaper. THE CHAIN NEEDS THIS: with the full
  push of SKYDIVE 3 (45 along the heading) a still body drifts out of a radius-20 column by the third ring.
- `Skydive.canOpen(d)` is false above 1,400 (the SWITCH locked); the server also refuses "open" from above 1,460.
- Net "Skydive" "start" carries `need` (23) beside `total` (45).
- `SkyProps.Ring`: 10 parts (all `Tint`), no PrimaryPart, pivot = the ring's frame with the way through down at rest; ScaleTo
  scales the tube with the ring. With `Rings.DrawMax` 10 that is at most 100 ring parts in view.
- `SkyProps.Cloud`: attributes `Across` / `Up` (its box, studs) to scale it by; its pivot is its box's middle.
- MissionService now sends the skydive quest `radius = 0`: MissionController makes no ring-pass guess for it (its guess used
  one radius and every ring at rest); every pass sounds on the server's "ring" word. If C's SkydiveController sounds its own
  burst on the same word, there are two sounds (MissionController's and C's) as in SKYDIVE 3.
- No field was added to `Sky` by me. C's report lists any it needs (S adds them at merge).

## 7. Every guess and every number that is mine

- Every course number (sections A .. H; I is SKYDIVE 3's): positions, heights, radii (55 / 30 / 20 / 30 + 40 / 36 / 42 + 45 +
  20 / 30 / 40 25 45 22 35 28 / 32), the gates' leans (50 / 60 / 70 / 75 / 80), the movers (80 / 5 s slide, 70 / 6 s circle, 75 /
  5.5 s slide, 60 / 4 s circle; phases 0 / 1.3 / 2.6 / 4.0). Total 45 (the contract said "about 44": its fork of "two lines of
  4 from one shared ring" is 9 rings), need 23 either way.
- The ten colours; the boost by kind (slalom 0.3, hard 0.3, chain 0 and a pull down of 0.9 x 45).
- `Rings.MoveSlack 3`, `Rings.MoveLag 0.3` (a mover judged where it was up to 0.3 s before the sample's crossing moment: the
  client's position reaches the server late; the movers' fastest point is 100 studs/s, so 0.3 s is a 30-stud window along
  its path), `Judge.OpenSlack 60` (a 0.35 s lag at 176 down), `Judge.MaxTime 540` (the slowest honest dive measured: 356 s).
- `Area` min (1050, -40, 1900), max (5050, 10400, 6450) (the course 600+ inside every wall; z 1,900 lets a lost diver come
  down over the old coast, which is a put-back as anywhere off the islet).
- `Skydive.passedRing`: 240 studs behind the plane at most, the ring's reach + a mover's amplitude + 90 across.
- `askGround` at `Sky.Band.top` (3,620), not at the deck.
- 10 segments a ring (was 12) for the parts budget; the ring's tube 2.6 at radius 32, scaling with the ring.
- The fork's shared ring is kind "easy" (green, big): everyone passes it; the hard line starts at the first red ring.
- The ground rings are coloured by kind exactly (SKYDIVE 3's were lifted 35 % toward white by `L.lens`, and striped white).
- The cloud's pivot at its box's middle, upright; the biggest part renamed "Cloud" when none is.
- MissionService's `radius = 0` for the skydive (section 4).
- The autopilots' manners: one controller for all three skills (its lag and its stick cap make the skill); the free-fall
  planner (9 ways to hold the stick from full flare to full dive, the camera turned to point the mix at the ring, neutral
  when comfortable else the most room), the one-ring look-ahead by rollout, the canopy's opening by rollout, the weave.

## 8. What I could not verify

- Nothing ran in Studio or on a client; everything above is Lune on fakes and the real pure modules.
- `ServerStorage.MXKit.Cloud`'s real shape (its part count, size, PrimaryPart): unknown here; the builder's "dry" prints it and
  refuses a script. Whether it reads well at the sizes C draws it.
- `Model:ScaleTo` on the ring template (a Model with no PrimaryPart; the builder's "check" measures it at 55 and 20).
- How a mover's latency really falls: the window (0.3 s before the crossing's moment) is a guess at a client's one-way delay
  plus the server's interpolation; the sim proves 0.15 and 0.25 s.
- That C's client applies the boost the way the sim does (the sim calls `Skydive.boost(d)` with no ring on the judge's word);
  C's code was not run with mine.
- The streaming: the ground asked for at 3,620 is there by the time the diver breaks out at 3,220 .. 3,000 (2 .. 4 s): not
  measured; the far focus of the film's hold (SKYDIVE 3's, unchanged) loads the same ground anyway.
- Real players: whether a keyboard player finds "back + right" for the long gap (the HUD's glyphs are C's), and how players
  steer the breakout's arc, which runs back toward where the dive began relative to the free fall's fixed camera (left and
  back), unless they turn the view.
- The canopy's gold rings: SKYDIVE 3's, flown by a better pilot than SKYDIVE 3's (the weak pilots still pass only the first).
- The 66b "apply" and 81 "apply" themselves (Studio only).
