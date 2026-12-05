# V5 job F (the films): REPORT (2026-11-28)

Spec: `reports\V5_design.md` section 5 (F17, F18), section 7 (the film's two buttons), section 9 "F", section 10; `reports\V5_sounds.md`
(all); contract `contracts\V5b_gliders_build.md`. Stage `fixes\stage_v5\src\`. Nothing written into the project's `src\`, no Studio,
no MCP tool, no play test, no upload.

## 1. Files (mine only; no file of another job touched; no new file in `src`)

| file | before (pre\src) | after | marker |
|---|---|---|---|
| `src\Shared\SkydiveIntro.lua` | 64,032 bytes | 85,133 bytes | `V5 2026-11-28` |
| `src\Shared\SkydiveIntroClips.lua` | 12,862 | 18,598 | `V5 2026-11-28` |
| `src\Client\Controllers\SkydiveIntroController.lua` | 76,291 | 77,008 | `V5 2026-11-28` |

`--!strict` kept on all three. LF line ends, ASCII only.
New check files: `fixes\stage_v5\checks\v5_f_compile.luau`, `v5_intro_check.luau` (its last output: `v5_intro_check.out.txt`).

### 1.1 `Shared/SkydiveIntro`
- **`squashAt(s) -> (height, width)`** (added first, for D's BouncerController): the castle's curve `s` seconds after a contact;
  `s < 0` or NaN = 1, 1. `squash(plan, t)` = `squashAt(t - plan.ev.contact)`; its numbers are unchanged (checked frame by frame).
- `N.Event`: E1 / E3 rows, `BoostLead` and `N.EventRun` (B's flying start) gone; `E4 = { from = 4984 }` (it brakes to rest at
  `N.RunStart` = `Car.Runway.z` 5,128: v0 = 2 x 144 / 2.4 = 120, a = 50: z = 4,984 + 120u - 25u^2, the design's).
  New `N.GetIn` (shot G's numbers, below).
- `Shots`: E1 / E3 gone, E4's job re-worded, new `G` 3.2. `Order.full` = A1 A2 A3 A4 **G** B C D1 D2 (20.2); `Order.event` =
  E2 E4 A1 A2 A3 A4 G B C D1 D2 (25.8). run / bounce / jets unchanged.
- `cutLength`: S's `Intro.Cuts` first; "event" / "full" default to their own shots up to B + the run cut (25.8 / 20.2).
- `eventSetCar()` (new): the event's FIXED set, the car at `Car.Runway` facing the bouncer.
- `plan`: `plan.take` (where the vest's take starts in film time: 0 full, 5.6 event), `plan.swap` (G + 2.05), `ev.seatStart` =
  E2 (event) / the swap (full); B's flying start removed (B is the run cut's B in every cut); `eshot.E4 = { z0, v, a }`;
  `Clips.seat` without the call; `_getIn` when G and a set exist.
- New: `defaultSeat()` (DriverPose's standard seat when `ctx.seat` is not given), `seatedPose(plan, seat, t)` (the seated copy's
  root and joint angles at t: base x the seat take), `_getIn(plan, ctx)` (G's take ending in that pose; the walk's Hermite and
  its chord table), `_gRoot(plan, u)` (G's root: walk, stand at the door facing the car, turn its back, the sit as a curve down
  then in, EXACTLY the seat at the swap).
- `standRoot(plan, t)`: G's root from G on; the vest's yaw on take time. New `standClip(plan, t)`, `standOn`, `driverOn`,
  `driverVest` (who is shown when). `vest(plan, t, fk, scale)`: film time, the take's moments from `plan.take`.
- `_road`: E4 brakes, the convoy stops in a row behind (18 apart, left / right 8). `convoy`: E2 / E4 only. `eventSpots`: E2's and
  E4's first and last + the runway's two = 6.
- `car`: E2 BOOST on, E4 off; through A and G the parked set car, in G `doors = "Open"` from 0.95 to 2.05, from 2.45 the engine:
  `thrust = 0.2` and a rock (0.6 deg roll, 0.3 deg pitch, 0.05 studs, 7 Hz, a sine envelope that is 0 at G's end).
- `Cam`: E1 / E3 / `ScreenFace` gone; `E4` eye (2030, 427, 5000) -> (2024, 425, 5104), FOV 40 -> 46; new `G`.
  `camera`: the E1 branch gone; G's lens; B's rumble on B's own clock (so B is identical in every cut).
- Sound (F18): `SoundRows` with `sfx` (a `SkydiveConfig.Sfx` row) and `from` (today's CineSounds row, or a list); `Loops` +
  `windSky`; `mixFor` per V5_sounds.md section 3; NEW `Flow`, `keyedAt`, `mixes(plan)` (the flow rules, below); `cuesFor` per
  section 3 (exported as `_cuesFor` for the check); NEW `sfxRow(name)`; `audio(plan, rows)` builds the fallbacks (together /
  alternate) and every shot's flowing mix; every shot "EXT" (E1's "INT" gone).

### 1.2 `Shared/SkydiveIntroClips`
- `Clips.Call` and the seat take's glance at the call gone.
- New `Clips.sample` (CineRig's sampler, the same eases), `Clips.GetIn` (G's moments: Walk 0.95, Steps 0.10 / 0.40 / 0.70,
  Face 0.65, Turn 1.35, Sit 1.75, Swap 2.05, Start 2.45, Len 3.2, DoorOpen 0.95, DoorShut 2.05), `GetInJoints`, the walk / turn /
  sit key tables and `Clips.getIn(seated)`: starts on the vest take's last pose (every track's last key), three steps, the stand,
  the turn (knees dip), the crouch at 1.92, then `seated` at the swap.

### 1.3 `Controllers/SkydiveIntroController`
- `hudUnits(gui)` (new): UIController's `scale` / `phone`, else its own rule on the gui's size (x1.15 on a TV); `buildScreen`:
  SKIP gets a UIScale = s and its corner offset in units (12 / 8 phones, 18 / 12 else; a TV at least 5 % in: title-safe); SKY
  DIVE's existing UIScale is multiplied by s each hold frame; the phone's sizes only on a phone (a touch tablet took the phone's
  256 x 60 before: `phone()` = touch without keyboard); the units follow the controls' gui's size.
- The call card (colours, `callCard`, `callHead`, `buildCall`, the centre-screen measuring, its finish step, `T.CallPop`) gone.
- `build`: for "full" AND "event" the standing copy is made; it first waits (at most 1.0 s, `SEATED_SETTLE`) for CineCast's late
  fit of the seated copy, hands the plan `ctx.seat = { root = rig.seat, base = rig.base }`, and scales the standing copy to the
  seated one's `GetScale()`; the event's set is FIXED (`Intro.eventSetCar()`): the car stays where E4 stops it, the copy and the
  vest move along it by what `solveRest` would have slid the car; the set's points at take time; no event set = the run cut
  (its hold waits on the server's clock: `eventHold`, as before). `placeSet` also scores the walk's lane, the front of the nose
  and G's eye.
- `makeFK` and the pose use `Intro.standClip`; `solveRest` at take time.
- `pose`: who is shown from `standOn` / `driverOn`; the seated copy's vest hidden (LocalTransparencyModifier) while
  `driverVest` is false (E2 / E4); in G the car is animated every frame with `doors` and `doorStyle = look.DoorStyle` and
  `thrust` 0 / 0.2; the convoy's BOOST follows the lead's (off braking).
- `finish`: the film's sound fades over `T.HandOverFade` 0.4 s at the hand-over (was 0.5; V5_sounds.md rule 5).
- `failSafeDive`'s event default 25.8; `debugState` reports `set`, `swap`, `stand` (not `call`).

## 2. Checks (Lune 0.10.5)

- `checks\v5_f_compile.luau`: **3 compiled, 0 failed** (Lune's `luau.compile` on the three files).
- `checks\v5_intro_check.luau` (from `stage_a2\checks\a2_intro_check.luau`, on the STAGED files as they stood at the end: S's
  `SkydiveConfig` (Cuts full 20.2 / event 25.8, `Sfx` all id 0), S's `Skydive`, DriverPose / CineRig from `src`):
  **541 passed, 0 failed**. Sections: A sums / orders / S's Cuts / `sums()`; B the car's path in every cut (full G>B and E2>E4 the
  only new places; E4>A1 and G>B in the event continuous 0.00); C lenses; D FK (the standing body at A1|A2|A3|A4|G <= 0.1, **THE
  SWAP every one of 15 limb parts 0.0000 studs apart (float32)** in both cuts, the driver at every cut, the grab); E the vest
  in both cuts; F squash = squashAt, its four edge values; G into the hold; H every fallback a CineSounds row, every `sfx` a
  `SkydiveConfig.Sfx` row; I the sky (unchanged); J the event (E4's path and stop, the convoy's row, B .. the hold identical to
  the run cut's in car and lens for full and event, contact 0.444 s into C, the convoy only in E2 / E4, no meet, lens in no car,
  the car >= 9 % in E2 10.6 % / E4 42.0 % / G 88.2 %, 6 streaming spots, farthest 778 from FilmFocus, BOOST, DIVE AGAIN);
  K shot G (walk clear of the car, pace, at the door facing it, back turned, door / engine timing, the rock gone at its end,
  one copy at a time, the whole car and the copy's head in G's frame, the take's first pose); L the flow (both "ids 0" and
  "ids set": continuity across every cut and into the hold, no loop > 0.15 in 0.1 s, never under 0.15, cues >= 0.05 s after a
  cut, no one-shot restarted under its own tail, every cue has a sound, the fallbacks, every filled id used, 25 cue times of
  V5_sounds.md section 3); M the files read (ASCII, `--!strict`, no ReplicationFocus, no placeholder text, the call gone) and the
  film's two buttons on the eight devices of section 7.
- Section 10's `a2_intro_check` / `v4_intro_check` are carried INTO `v5_intro_check` (their numbers: full 20.2, event 25.8,
  E1 / E3 / the call / the flying start gone, contact 0.444 s into C, E4 to z 5,128). Not re-run on the old stages.
- Not run by me (other jobs'): `a2_c_check` reads my controller (its K line "the call's SurfaceGui is destroyed in finish()"
  no longer holds: E1 is gone): FOR D below.

## 3. Numbers and choices that are mine (GUESSES unless said)

- G's walk: `N.GetIn.Out = (-1, 0, -0.5)`, `K0 = 18`, `K1 = 6`, heading settle 0.25 s, bob 0.06; the pace up in 0.2 s, down
  over 0.3 s; the door at (-5.0, 0, 0.2) (the design's). Result: **12.2 studs, at most 17.8 studs/s, 0.72 off the Roadster's
  footprint** at the nose's corner.
- G's sit: straight down beside the car first (`Crouch` 0.45), then in; the turn through the car's rear (right, 180 deg) and the
  sit's last 90 deg on to the seat (one direction, no reversal).
- G's joint keys (walk, turn dip, crouch at 1.92: hips 62, knees -62, lean -10, hands forward); G's face keys.
- The rock 0.6 deg / 0.3 deg / 0.05 studs at 7 Hz; the lights `thrust` 0.2 (the design's).
- G's lens eye (-16.5, 4.2, -11.8) (see 4.2); E4's lens the design's example.
- The flow: keys every 0.05 s, rate 1.4 / s, a carried level eased in over max(0.25, gap / 1.2) s; the hold's mix 3 s.
- Sound: `footstep` 3 copies, `vestRustle` / `strapTug` 2; `castleBoing` falls back to `landingLow` at 3.6 (today's contact cue
  at 1.2), `whooshUp` to `whooshBig`; `cloudBand` 0.2 s before the deck; `holdSting` at the hold's first frame.
- SEATED_SETTLE 1.0 s; the event's convoy BOOST off with the lead's.

## 4. Where I left the design, and why

1. **The walk is 12.2 studs, not "about 8.2"**: from `BodyInCar` (-1.5, -9.3) to the door (-5.0, 0.2) the straight line alone is
   10.1, and rounding the nose's corner clear of it adds 2. At 0.95 s that is a brisk Roblox walk (WalkSpeed 16; peak 17.8).
2. **G's lens pulled back 1.6x along the design's own line** (eye (-16.5, 4.2, -11.8), the same aim and FOV 48): the design's eye
   (-11.5, 3.6, -7.5) put the nose's corners at 1.44 of the frame's half-width (out of a 16:9 frame); now the car and the copy's
   head stay inside 0.71 of it all shot.
3. **The flow rules win over the sound sheet's fast moves** (the design says F's check proves the rules): written drops faster
   than 0.15 in 0.1 s become ramps at 1.4 / s: C's engine 1.0 -> 0.25 in 0.15 s and road 1.0 -> 0 in 0.1 s at the contact (now
   about 0.54 s and 0.71 s, under the boing), D2's jets 0 -> 0.9 (written over 0.6 s, the sheet said 0.4), C2's jets, the jets
   cut's D1. Levels the sheet starts a shot with that the previous shot did not end on are carried in: C's wind starts at B's 0.25
   (the sheet: 0.2), B's wind comes up from G's 0, D1's jet from C's 0, A1 (event) from E4's road / wind, the hold from D2's end.
4. **B's chirp at B + 0.05 (11.25 / 16.85), not 11.23 / 16.83**: rule 4 (a cue 0.05 s or more after a cut); revRun stays at
   B + 0.05. The run cut's B (first shot, no cut before it) keeps today's chirp at 0.03.
5. **The event's set holds the car where E4 stops it; the copy and the vest move 0.59 studs along it** instead of the car
   sliding (the full cut's way), so E4 -> A1 and G -> B stay continuous (0.00).
6. **The standing copy is scaled to the seated copy's scale** (CineCast may shrink a tall avatar or one with tall hats to fit the
   cabin, 0.7 .. 1): otherwise no swap could be within 0.05. The whole gear-on then shows that size.
7. **The seated copy's vest is hidden in E2 / E4 by LocalTransparencyModifier** (the design: "seated WITHOUT the vest").
8. **No event set (no standing copy / no car) = the run cut**, as "full" already did.
9. The bouncer rows used by the film (`castleBoing`, `whooshUp`) have no fallback in the sheet: they fall back to the rows they
   replace (today's thump and whoosh), so the bounce is never quieter than today while the ids are 0. `castleAir`, `cloudBand`,
   `holdSting`, `doorOpen`, `doorClose`, `engineStart`, `revRun`, `brakeStop` play nothing until their ids are filled (as the
   sheet's "(none)").
10. The door uses Visuals' own timing (open 0.6 s, shut 0.5 s: 0.95 .. 1.55 and 2.05 .. 2.55), not the design's 0.4 s each;
   Visuals also plays its own door whoosh / thud at the hinge (3D), beside the film's `doorOpen` / `doorClose` rows.

## 5. FOR other jobs

- **FOR D**: `SkydiveIntro.squashAt(s)` is in, exactly as section 9 writes it; `SkydiveIntro.N.SquashDeep` (0.32) is there for
  your press-in. Your carried `a2_c_check` / `v5_d_check`: drop the K line "the call's SurfaceGui is destroyed in finish()" (E1 and
  the call are gone) and any read of `s.call`.
- **FOR S**: nothing needed (your staged `Intro.Cuts` full 20.2 / event 25.8 and `Sfx` rows are what I read). Text only:
  `SkydiveConfig` line ~129 still describes "event" as "the admin's call, the convoy up the rock, Cloud Nine's avenue = 10.2 s,
  then the run cut's 9.0"; the cut is now E2 + E4 + the gear-on + G + run.
- **FOR the coordinator (sound ids)**: when filling `Sfx`, the film reads `start` as `timePos`; `windSky` is a loop.

## 6. Only a play test shows

- G on a real avatar and body: the walk round the nose, the sit through the door frame (the copy passes the sill and roof edge
  for about 0.3 s), the swap's seam (exact on a standard R15 by FK; a scaled or Rthro avatar, an R6 avatar not checked), a body
  whose doors do not animate (KitCar), the rock and the lights at `thrust` 0.2 (Visuals' meaning of thrust on a parked car is not
  verified: it may light the floor jets).
- The full cut's G at the player's own spot: `placeSet` scores the walk's lane and G's eye, but a wall can still stand there.
- The event's set at the runway's head (other players' cars there are hidden on this client; props are not), E4's lens standing
  on the avenue's east lane 4.6 .. 6.6 studs over the deck (a lamp or a sign may stand there).
- The mix (no id known yet), the vest hidden on the driver in E2 / E4, SKY DIVE / SKIP at the new sizes on a phone, a tablet and
  a TV.

## 7. Faults found and not fixed

- **SKIP is 25.8 px tall on a 640 x 360 Android** (the design's 34 units x 0.758), under Roblox's 44 px touch guidance; SKY DIVE is
  194 x 49 px there (today a fixed 256 x 60 px). Both are the design's one-ratio rule; a larger touch area round SKIP would be a
  small change if wanted.
- The heading at G's start turns from the vest take's last (100 deg) toward the walk's way (about 76 deg) and back round to 180
  over the first 0.25 s: a small wobble while it starts.
- A Decal on the vest's parts (if the vest template had one) would not be hidden by the parts' LocalTransparencyModifier in E2 /
  E4 (the template's three MeshParts have none that I know of).
- CineCast's late fit is waited for at most 1.0 s; a slower fit would leave the standing copy at the unscaled size (the swap then
  off by the scale difference).

## ROUND 2 (the coordinator's follow-up, 2026-11-28): touch hit areas for SKIP and SKY DIVE

Only `src\Client\Controllers\SkydiveIntroController.lua` changed (77,008 -> 79,545 bytes; hunks marked `V5 2026-11-28 ROUND 2`).

- NEW `HIT_PX` = 44, `SkydiveIntroController.hitSize(w, h)` = (max(w, 44), max(h, 44)), `makeHit` (a transparent TextButton:
  no text, BackgroundTransparency 1, not Selectable, ZIndex 20) and `syncHit` (each frame: shown only while its button is shown,
  centred on the button's drawn box, at least 44 x 44 screen px; Position / Size written only when they change).
- `buildScreen`: on touch devices only (`UserInputService.TouchEnabled`), `s.skipHit` in the controls' gui (it calls the same
  click sound and `s.onSkip`) and `s.diveHit` in the film's gui (MouseButton1Down / Up / Leave give the face's pressed look, as
  the face's own handlers do; Activated = the sound and `s.onDive`). Keyboard / gamepad: nothing made, nothing changed.
- `step`: `syncHit(s.skipHit, s.skipBtn, skipOn)` every film frame; `syncHit(s.diveHit, s.diveFace, true)` every hold frame.
- Every drawn size is still the one-ratio rule's (syncHit writes only the hit's own Position and Size; no UIScale touched).
  Nothing else takes presses during the film (the HUD's guis are off); the hit areas reach only the buttons' own surroundings
  (SKIP top right, SKY DIVE bottom middle).
- Hit areas by the rule on section 7's touch devices: SKIP 44 tall on every phone and tablet (drawn 25 .. 42), 51 .. 85 wide;
  SKY DIVE already 45 .. 83 px tall where drawn (its hit area = its face).

Checks: `v5_f_compile` **3 compiled, 0 failed**; `v5_intro_check` **560 passed, 0 failed** (+19: the hit areas >= 44 x 44 px
for both buttons on the four phones and two tablets of section 7, and seven reads of the controller: HIT_PX 44, the max rule,
touch only, invisible and not selectable, following its button, the pressed look and press on SKY DIVE's, drawn sizes untouched).
Only a play test shows: a thumb on the real buttons (Roblox's own touch handling of a transparent button over a drawn one).
This closes "SKIP is 25.8 px tall on a 640 x 360 Android" of section 7 for touch.

## ROUND 3: THE GET-IN SHOT REWORKED (2026-11-28)

The user, after watching round 1's shot G: "getting into the car feels very unatural", "there was no walking animation". Shot G
is rebuilt; nothing else of the film is changed (A1 .. A4, B, C, D1, D2, the hold, E2, E4 and the other cuts play as before; B ..
the hold only start later by what G gained). Files only (the stage `fixes\stage_v5\src\`), no Studio, no MCP tool, no play test.
Before this round: `fixes\stage_v5\pre_round3\` (the three files and `v5_intro_check.luau`). Hunks marked `V5 ROUND 3 2026-11-28`.

**G is 6.0 s (was 3.2). `SkydiveConfig.Intro.Cuts` must become `full = 23.0` (20.2) and `event = 28.6` (25.8): NOT written by me
(another writer's file). Until they are, `SkydiveIntro.sums()` does not match and the plan warns and keeps D2 at 1.2 s.** Both
checks set the two rows from the shots in their own copy of the config and print a "TO SET" line while the staged file differs.

### 1. What changed

| file | before | after |
|---|---|---|
| `src\Shared\SkydiveIntroClips.lua` | 18,598 bytes | 57,941 |
| `src\Shared\SkydiveIntro.lua` | 85,133 | 85,718 |
| `src\Client\Controllers\SkydiveIntroController.lua` | 79,545 | 82,120 |

- **`SkydiveIntroClips`**: round 1's hand keys (`WALK`, `TURN_SIT`, `Clips.getIn(seated)`) are gone. NEW: the take is SOLVED for
  the body that plays it and baked into keys (a key every 1 / 40 s, "lin"):
  - `Clips.rigOf(chains, sizes, standY)`: the body's own measures (hip, thigh, shin, sole, toe; waist, shoulder, upper arm,
    forearm + hand) from its joints; a standard R15 sized by `standY` when the controller gives none.
  - `Clips.getIn(spec) -> { clip, root, info }`: the path, the pace, the gait's clock, the foot plants, the pelvis's height, the
    sit, a two-bone solve for each leg (hip, knee, ankle) and for the reaching arm, the bake; `root(u)` = the root's CFrame in the
    car's frame (exactly the vest take's last at 0, exactly the seat's from the swap on); `info` = the steps, the plants, the
    pace (the cues and the checks read it).
  - `Clips.GetIn` (the moments), `Clips.Gait` (the gait's numbers), `Clips.Sit` (the sit's numbers), `Clips.RigChains`.
- **`SkydiveIntro`**: `Shots.G.len = Clips.GetIn.Len`; `N.GetIn` = the set's numbers (the sill, the door's corner, the nose's
  corner, the hold); `_getIn` calls `Clips.getIn` (`plan.gi`, `plan.rig`); `_gRoot` = `plan.gi.root`; `Cam.G` and its branch of
  `camera` (a new lens, below); `mixFor` G (the idle from the starter on); `cuesFor` G (below). `car()` is untouched (it reads
  `DoorOpen` / `DoorShut` / `Start`).
- **`SkydiveIntroController`**: `standChains` (the standing copy's joints by `DriverPose.chainTo`, the foot's and head's sizes)
  -> `ctx.set.chains` / `ctx.set.sizes`; `placeSet` scores the new walk's lane and G's two lens points; the fail-safe's default
  28.6. The standing copy's scale is as round 1 left it: set ONCE in `build`, before its rig is made and behind the black; no
  frame of the film changes a size (so no pop; the check reads that from the file).

### 2. The action (how it is made)

- **The walk.** The root goes along three Hermite curves: from the vest take's last place along ITS OWN heading (no wobble at the
  start) to a point 1.45 off the nose's left corner, on to a point abeam of the open door's front corner 1.95 out, then in to the
  sill. Pace: eased in over 0.45 s, a cruise, eased out over 0.95 s; the cruise is the path's length / the time (4.70 studs/s for
  the standard set; the path is 14.1 studs, round 1's was 12.2 at 17.8). The body is turned along its way (<= 4 degrees off)
  until it passes the door's corner.
- **The feet never slide by construction**: each foot is PLANTED where its hip will be at 38 % of its stance and stays there; the
  leg is solved from the hip to the planted foot each key; the heel rolls up on the toe (to 42 degrees) when the leg is
  stretched behind. The gait's phase is the DISTANCE travelled / the step (never slower than 2.6 steps/s: the first step and the
  closing steps are taken at once), the step fitted near 1.0 x the leg so the last foot is in mid swing as the root stops. The
  pelvis rides as high as the planted legs allow (an envelope: it starts down before a foot lands ahead), which is its bob.
  The first step is the right foot's (the vest take ends with it lifted); the first key is the vest take's last pose exactly.
- **Arms, trunk, head**: the arms swing against the legs from where the feet really are (22 degrees at a full stride, the elbow
  bent 14 .. 38); the trunk leans in 5 degrees and counter-turns 7; the head is held level and turns toward the path 2.2 studs on.
- **The door** starts up at 1.2 s (0.6 s: Visuals), the walker still at the nose's corner: it is up 1.9 s before the walk ends.
- **Why the walk swings out**: the raised Butterfly door hangs its front corner at (-5.05, 3.06, -2.66) (shoulder height) and
  rises 0.78 a stud toward the rear. A line straight down the car's side put the left arm through it. The walk passes that
  corner 1.95 out, then comes in to the sill where the door's edge is over head height, ducking under it (the pelvis 0.21 lower,
  the trunk and head bowed 14 degrees) while it turns its back to the seat (a right turn of about 95 degrees over 1.3 s, the
  feet stepping under the turning hips).
- **The sit.** The hips go back and down (3.55 .. 4.05 s, the feet planted, the knees bending 60+ degrees) while the right
  hand goes up (solved: out in front of the chest, over the shoulder) to the TOP EDGE OF THE DOOR'S OPENING ahead of the seat;
  the trunk leans back 33 .. 40 degrees so the head passes UNDER THE ROOF RAIL ahead of the B pillar; the hips slide across to
  the seat (4.05 .. 4.8 s) as the body turns to face the wheel; the legs swing in round the hips (the right, then the left 0.1 s
  later), carried over the sill by that turn; the hand lets go and comes down to the yoke; the last 0.32 s ease every joint on
  to the seated copy's own angles, the last 0.15 s the root on to the seat's.
- **The swap** at 5.0 s: 0.0000 studs on every limb part (the standing take's last key IS the seated pose). The door starts
  down at 4.85 s (shut 5.35 s: the swap falls while it comes down), the engine at 5.4 s (lights `thrust` 0.2, the rock as
  round 1, gone by 6.0 s).
- **The lens**: from the car's left, lower and nearer than round 1 and more from the side (from further forward the raised door's
  front corner hangs across the driver): eye (-15.2, 3.8, -11.8) -> (-14.6, 3.0, -5.4) over 4.4 s (it trucks back along the car
  with the walker), aim (-3.9, 2.5, -5.6) -> (-3.1, 2.3, -0.3) from 0.5 s over 2.9 s, FOV 46 -> 42. No cut inside G.

### 3. G's timeline (s into G; film time = + 8.0 in "full", + 13.6 in "event")

| s | what |
|---|---|
| 0.00 | the vest take's last pose (turned 80 degrees, the right foot lifted); the right foot steps |
| 0.30, 0.625, 0.925, 1.225, 1.525, 1.825, 2.125, 2.425, 2.725, 3.075, 3.45, 3.825 | the twelve foot plants (R L R L ...) of a standard body at the seat's fit: a `footstep` cue on each |
| 0.45 | the cruise (4.70 studs/s) |
| 1.20 .. 1.80 | the door swings up (`doorOpen` at 1.20) |
| about 2.3 | abeam of the door's corner; from 2.4 the body turns its back to the seat and ducks |
| 3.15 | the right hand starts up |
| 3.55 .. 4.05 | the hips go back and down, leaning back; 3.70 the walk's root at rest; 3.825 the closing step lands |
| 4.05 | the hand at the opening's top edge; 4.02 the head nearest the roof rail (0.10 under it) |
| 4.05 .. 4.80 | the slide across, the turn to the wheel, the legs in (in through the opening: head 3.90 .. 4.28, torso 3.77 .. 4.24, right foot 4.40 .. 4.45, left foot 4.43 .. 4.49) |
| 4.75 | `seatSettle` |
| 4.85 .. 5.35 | the door comes down (`doorClose` at 5.30: its slam 0.05 s in = the door shut) |
| 5.00 | THE SWAP |
| 5.40 | the engine (`engineStart` at 5.42; the idle loop 0 -> 0.45 by 6.0) |
| 6.00 | the cut to B |

The foot plants are the BODY'S: a smaller or larger copy takes more or fewer steps over the same path in the same time (x0.70:
15 steps, x1.00: 11), and the cues follow them (`plan.gi.info.steps`). `reports\V5_sounds.md` section 3's G rows (footstep 8.10 /
8.40 / 8.70, doorOpen 8.95, seatSettle 9.85, doorClose 10.30, engineStart 10.50) are replaced by the table above; every later row
of "full" is + 2.8 s (revRun 14.05, the contact 17.044, the deck about 19.97, the hold 23.0), of "event" the same + 5.6.

### 4. Every number that is a GUESS (all of them until seen)

- The moments: `Len` 6.0, `Ta` 0.45, `Td` 0.95, `Rest` 3.7, `Down` 3.55, `Sill` 4.05, `Slide` 4.05, `Seat` 4.8, `Swap` 5.0,
  `DoorOpen` 1.2, `DoorShut` 4.85, `Start` 5.4.
- The gait: `Step` 1.0 x the leg (fitted to 0.94: 1.42 studs), `Swing` 0.8, `Bias` 0.38, `MinCadence` 2.6, `Width` 0.85, `ToeOut`
  5, `Lift` 0.14, `ToeUp` 10, `HeelMax` 42, `Drop` 0.05, `Arm` 22, `Elbow` 16, `Twist` 7, `Lean` 5, `HeadUp` 4, `LookAhead` 2.2,
  `LookGain` 0.6, `LookMax` 28. RESULT for the standard body at the fit: 3.3 steps a second (short R15 legs: 1.51 studs hip to
  ankle), the head's bob 0.105 studs. The pace 4.70 studs/s is the path / the time, not a number of its own.
- The sit: `Duck` 0.14, `DuckBow` -14, `LeanFwd` -6, `LeanSill` 33, `LeanIn` 40, `WaistFwd` -12, `NeckDuck` -18, `LookSeat` 38,
  `TurnHold` 0.2, `SlidePow` 1.5, `LegGap` 0.1, `LegUpBy` 0.45, `LegTuck` 0.22, `ReachLead` 0.4, `ReachA` / `ReachB`, `HoldFor`
  0.1, the arms' keys on the way to the wheel.
- The set (`N.GetIn`): `EnterZ` 1.15, `PostClear` 1.95, `CornerClear` 1.45, `TurnAfter` 0.3, the K's, `SillReach` 0.25, the hold
  `Rail` (-2.9, 3.5, -1.2). MEASURED from RoadsterGeometry, not guesses: `SillOut` 2.15, the door's corner (`PostOut` 3.75,
  `PostAhead` 3.41), `Corner` (-3.24, -7.95).
- The lens (section 2). The cues' levels (footstep 0.85, the last 0.7).

### 5. Checks (Lune 0.10.5)

- `checks\v5_f_compile.luau`: **3 compiled, 0 failed**.
- `checks\v5_g_check.luau` (NEW; output `v5_g_check.out.txt`): **343 passed, 0 failed**. The body = a standard R15's joints (the
  real rig's attachments: the root 3.0 over the soles) at the seat's fit x0.864 (DriverPose.fitScale: what the game shows), in
  both cuts, and x1.00, x0.70, and the car slid -0.4 / +0.8 along its length; the car = RoadsterGeometry's own sill, belt, roof,
  rail and door, Visuals' two hinges and timing. By forward kinematics, through the check's own joint table (not the solver's):
  - A the cuts from the shots; the moments in order.
  - B the root: A4 -> G one take (<= 0.1), G's first root = the vest take's last; **the pace <= 8 studs/s all shot (peak 5.96:
    the slide into the seat; the walk 4.70)**, eased from rest to rest, no step in it; the body turned along its way; the root
    1.32 off the car's plan outline (the hips' half + 0.15 asked); no part of the body inside the car's body on the way.
  - C the feet: the steps alternate from the right foot; **every planted foot's toe within 0.15 of its plant all the time it is
    down (worst 0.010) and its sole while the heel is down (0.010); independently, any toe on the ground (within 0.03) stays
    within 0.15 of where it touched (0.046) and the feet touch once a plant**; no foot under the ground; the solve reached
    every plant; each plant one step of the path on from the other foot's (the stride = the distance, within 3 %); the closing
    step as the root stops.
  - D the angles: no knee or elbow backward, the hips in range, no joint over 40 degrees between two keys (worst 30.7), the
    head's bob.
  - E the door: fully up before the hips cross the sill and while the walker is still ahead of it; **no part of the body within
    0.3 studs of the door's panel or glass while it is up or moving, the seated copy too while it comes down: Butterfly 0.40
    (the head under its edge at 3.65 s), GullWing 0.90**.
  - F getting in: **every part of the body crosses the car's skin only through the door's opening, with the door 60 % up or
    more: over the sill's top (0.80), under the belt line anywhere along the door, above it only ahead of the B pillar (z 0.3)
    and under the roof rail; the head's top under the roof line wherever it is under the canopy (0.12 at least); the head as a
    ball 0.10 off the roof rail at the nearest (4.02 s)**; nothing under the cabin's floor; the hand 0.06 from its hold; both
    knees bent 60+ degrees at the sill; both feet in by 4.86 s.
  - G THE SWAP: 0.0000 studs worst part (0.05 asked) in both cuts; settled before it (1.95 studs/s in the last 0.15 s), no part
    jumps in the sit; one copy at a time; G -> B head and hands <= 0.1 in the car.
  - H the lens: the walker whole in frame until it sits (0.46 / 0.68 of the half frame at most), 36 % of the frame's height or
    more; the door's opening and the seat in frame from the door up; the driver 23 %; the head in the seat seen past the raised
    door; never within 3 studs of the walker (9.5).
  - I the cues: a footstep exactly at each plant and no other; at each the foot has just come down; the door, the seat, the
    thud, the starter; the flow's rules through G (continuous into and out of it, <= 0.15 in 0.1 s, never silent, cues 0.05 s
    after a cut, a free copy for every overlap).
  - J the files: ASCII, `--!strict`, marked, compile; the scale set once before the rig; the chains handed over.
- `checks\v5_intro_check.luau` (updated: the cuts from the shots, section K re-written for the new G, L8's G cues from the take,
  L7 "ids 0" forces the ids to 0 in its own copy of the config): **568 passed, 0 failed** (output `v5_intro_check.out.txt`). Its
  sections B .. J, L, M run as they did: A4 -> G and the swap by its own FK, the car's path, B .. the hold identical to the run
  cut's, the flow in every cut.
- A drawing of what G's lens sees at 16 moments + the plan view, from the staged numbers (lines, no render):
  `checks\v5_g_sheet.jpg` (made by `v5_g_check.luau dump <json>` + `checks\v5_g_sheet.py`).

### 6. Found on the way (not G's, not changed)

- **A standing copy fitted under about x0.8 (tall hats, long avatars: CineCast's fit goes down to x0.7) cannot reach the bonnet
  in the vest take**: `solveRest` runs to its 3-stud limit (its own warning "the vest can't lie flush on this bonnet") and the
  car stands 3 studs further from the copy in A1 .. A4 (the check's x0.70 case: "the car slid 3.00"). That is round 1's "the
  standing copy is scaled to the seated copy's size" meeting the vest take's hand-picked reach. G copes (it walks the longer
  way, 15.7 studs at 5.25 studs/s), the gear-on does not look right there. Not fixed: A is not this round's.
- The intro check's own joint table has the knee's two attachments rounded so its body stands 2.81 over its soles with `standY`
  3 (its feet 0.19 off the ground in every shot); harmless there, left. The new check uses the real numbers.

### 7. Only eyes can judge

- Whether it READS as a natural walk: 3.3 steps a second on R15's short legs at 4.7 studs/s, the bob, the arm swing, the heel
  roll; the first step out of the vest take; the small veer away from the nose (the heading goes 100 -> 91 -> on round).
- The turn-in: about 1.3 s of stepping sideways and back under the raised door while ducking and turning (planned as "swing
  round to sit"; it may read as too long a sidle).
- The sit: the lean back under the rail with the hand at the opening's edge, the slide across the sill (2.4 studs in 0.75 s),
  the legs' swing; the last 0.3 s on to the seat.
- The lens: how the walker passing between it and the car reads; the driver through the opening and then through the door's
  glass (a dark Tint hides him after 5.35 s).
- A real avatar: every check is a standard R15's joints. Rthro proportions, wide shoulders, hats (the door and the rail are
  tested against the body's boxes only), R6 (no chains: the standard body's solve on a body it does not fit).
- A body that is not the Roadster: the sill, the door's corner, the nose's corner and the hold are the Roadster's numbers moved
  with the seat's hip point; a KitCar's doors do not move and its roof is elsewhere.
- The set in the full cut: a slope under the copy (the ground is taken as a straight ramp from the copy's ground to the car's),
  a wall in the wider lane (the set's search scores it, it can still lose).
- The sound: twelve footsteps at 0.3 s (the row has 3 copies), the door's thud against Visuals' own thud at the hinge.
