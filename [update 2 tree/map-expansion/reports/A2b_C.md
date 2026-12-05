# A2b C: RING RUN, the film's event cut and the client UI (2026-11-27)

Builder C of contract `contracts\A2b_ring_run_build.md`, from the design `reports\A2_design.md`. Files only, in the stage
`fixes\stage_a2\src\`. Nothing was written into `src\`, nothing touched Studio or an MCP tool, no play test, no upload. Every
hunk is marked `RING RUN 2026-11-27`; `--!strict` is kept on all eight files. S's staged files were read at about 01:15 and
everything below runs against them (SkyConfig, SkydiveConfig `Cuts.event` / `FilmFocus` / `EventLoad`, SkydiveService's
"intro" fields `event` / `by` / `start`, AdminSky's "skyPaid" / "skyOver", the Sky* attributes).

## 1. What changed, file by file

### `Shared/SkydiveIntro.lua` (1,001 -> 1,378 lines; 7 old lines replaced, see 4.4)
- New cut `Order.event = { E1, E2, E3, E4, B, C, D1, D2 }` and shots E1 THE CALL 2.2, E2 UP THE ROCK 3.2, E3 THE TOP 2.4,
  E4 THE CITY 2.4. With the run cut's B 2.6 + C 2.0 + D1 2.4 + D2 2.0 the cut is 19.2 s = S's `Cuts.event`.
- `SkydiveIntro.cutLength(cut)`: `Intro.Cuts[cut]`; for "event" before S's row it defaults to E1..E4 + the run cut.
- The road: `SkydiveIntro.route(RoadNetwork)` builds one route from RoadNetwork's own chains (SkyTurnHigh, SkyRoadStub1
  reversed, SKAv2_N, SKAv2_S reversed), 73 nodes, 3,558 studs. It is a centripetal Catmull-Rom curve across, with the
  height taken straight from node to node, sampled every 2 studs. `roadAt`, `roadFrame` and `eventRoute()` load RoadNetwork
  lazily. If the road can't be read, `plan("event")` returns the run cut's plan with `fellBack = "road"`.
- E1 .. E3 are on the sky road: E1 starts at MXSKY_066 at 90 studs/s, E2 at MXSKY_076 at 110, E3 20 studs before
  MXSKY_097 at 100. The player's car drives the inner lane of the way up (8.5 right of the centre line).
- E4 runs straight down avenue 2 (x 2000) at 120 into B. B in the event cut is a FLYING START: z 4991.5 at a constant 120,
  the same end of B as the run cut. So the contact falls 0.444 s into C, and C, D1, D2 and the hold are the run cut's to
  1e-6 stud, lens included.
- `SkydiveIntro.convoy(plan, t, k)`: up to 4 cars, 18 apart, staggered over the inner and outer lanes (23.5) on the sky
  road, 8 left / right on the avenue. They show in E2 .. E4 only.
- `SkydiveIntro.eventSpots(plan)`: the streaming points (each road shot's first and last car point, B's start, the mat).
- Lenses `Cam.E1 .. E4`:
  - E1 is in the cabin, 1.3 off the centre screen's display face (`ScreenFace`, or the copy's own face measured by the
    controller), FOV 44, a 10 % push. A car with no screen uses the passenger's eye (`ctx.seatEye` = BodyKits.eye(body, true)).
  - E2 is fixed and turns after the lead car, at (1185, 334, 4770), FOV 40.
  - E3 is at the design's (1960, 424, 3880), FOV 46.
  - E4 backs down the avenue's east side from (2034, 426, 4880) to the design's (2034, 423.5, 5012), FOV 40 -> 46.
- Sound uses existing CineSounds rows only:
  - new SoundRows ring, gear, passHero, whoosh;
  - cues ring 0.15, beep 0.7, gear 1.9, flame E2 + 0.1, passHero E2 + 1.9, whooshBig E2 + 2.0, whoosh E3 + 1.2,
    elecPass E4 + 1.8;
  - E1 is an INT shot (muffled);
  - B's flying start has no tyre chirp.
- BOOST lights 0.2 s before E1 ends and burns on to 0.5 s before B ends.

### `Shared/SkydiveIntroClips.lua` (+20)
- `Clips.Call = { From 0.3, At 0.75, Hold 1.6, Back 2.0, Down -10, Turn -25 }`.
- `seat(ev)` takes `ev.call`: the head turns down and right to the screen (the waist a fifth of it), held, and back ahead
  by 2.0 s. The E1 -> E2 cut is on a still head.

### `Client/Controllers/SkydiveIntroController.lua` (1,622 -> 2,008 lines; 7 replaced)
- `begin` takes `data.event` / `data.by` (else the state's SkyBy) / `data.start` (DIVE AGAIN's lift-off frame), and accepts
  cut "event" before S's row. An event intro's black is capped at EventLoad + 2 + PreloadMax.
- `build`:
  - the copy's `CenterScreen` display face is measured;
  - the CONVOY is built from the other cars on this server (their attributes, Roadster body forced). Default Roadsters in
    Red / Blue / White / Orange fill the rest. The cars are empty and tinted, carry BOOST, and live in the film's folder;
  - THE STREAMING WAIT: rays for the deck under every `eventSpots` point until all are found or `s.got + EventLoad` passes;
  - THE FALLBACK CHAIN: every point found plays the event cut; only the runway's points found plays the run cut; none
    found goes straight to the hold;
  - the CALL CARD is a SurfaceGui in PlayerGui on the screen's Back face. A car with no screen gets a card in the frame's
    lower right. The card holds the admin's head (`GetUserThumbnailAsync` HeadShot 150, hidden if it fails), the
    `m_cloudring` glyph and a double up chevron. There is no word on it.
- `pose` places the convoy, and the card pops on the film's clock at E1 + 0.15 (no tween).
- `eventHold` keeps an event intro's hold (and SKY DIVE) from starting before the server's `t0 + cut - Early`, whatever
  the screen played after the wait.
- `enter` hides LocalPeds / LocalTraffic for the event cut, because E4's lens stands on the avenue's sidewalk.
- `finish` destroys the call's SurfaceGui. The convoy goes with the folder.
- `failSafeDive` uses cutLength.
- `debugState` reports played / spots / startAt / lateHold / convoy / call.

### `Client/Controllers/AdminAbuseController.lua` (+161; 5 replaced)
- `EventReady`: while a MONEY RUN is announced the word is exactly the old one. While a RING RUN is on or coming it is
  worldFree() and no SkyIntro.
- New `stepSky`. The bar shows while SkyId is set, SkyEvent is true, no film is up (SkyIntro, AdminCine, a CineDirector
  film, SkydiveIntroController.active()), not in the tutorial or a race, and the player is in the world or in a dive. It
  uses `SkyConfig.barSpec()` and `set{ untilT = SkyUntil, total = SkyRings, goal = SkyGoal or goal() }`. No AdminRunHud,
  night or music.
- `markWords` learns `m.rims` ("EXCLUSIVE RIMS").
- "skyPaid" puts a toast under the bar. "skyOver" shows `showSky` once there is no Skydive / SkyIntro / SkyCar / busted
  screen / arrest and the player is in the world, waiting at most `SkyConfig.ResultsWait` (150 s).
- The heartbeat steps the bar for either event.

### `Client/UI/AdminEventBar.lua` (+106; 24 replaced)
- One bar, a SPEC: `Bar.show(spec?)`, `Bar.spec()`. With no spec it uses `moneySpec()`, built from EventConfig /
  EventRules exactly as the file read them.
- The theme locals come from the spec's theme.
- A spec with `need()` places mark i at need(i, goal) / goal and re-lays its marks when the goal changes.
- The count shows a ring glyph from frames (a light ring on a darker one round it).
- `rewardIcon` learns `m.rims`: the 3D SKY RING wheel (ItemPreview "Rims"), else `spec.prizeImage`.

### `Client/UI/AdminRunResults.lua` (+79; 1 replaced)
- A `prizeRims` card: the 3D wheel, else `SkyConfig.Icons.rims`, with EXCLUSIVE under it.
- `eventCards` learns `m.rims`.
- `Results.showSky(data)` / `itemsForSky(data)`: RING RUN in the sky theme, the line "58 RINGS   BEST 31", the cards.
  If nothing was earned, one dim 0 card.

### `Client/UI/AdminAbusePanel.lua` (+20; 1 replaced)
- The `skyFilm` live key: PLAYING while `now - SkyPress < SkyConfig.cutSeconds(SkyCut) + After`.
- The other keys' test is unchanged (`... or (key == "skyFilm" and skyFilmUp())`).

### `Client/UI/SkydiveHud.lua` (+255; 0 replaced)
- The PILL stands under the bar (AdminRunBottom + 8 in this gui's space), only while SkyEvent is set and never higher
  than its own 25 %.
- DIVE AGAIN uses the SKY DIVE button's look and colours: a top-lit cyan face (gradient), a darker lip, a soft shadow,
  the stroke a darker shade on the edge, a pressed-in well with a white ring from frames, a double up chevron in dark ink
  (8, 40, 58), and the device's key. There is no word on it.
- Keys are U and gamepad L3 (L3 is passed on so it still closes an open HUD panel). Nothing else uses U on foot or driving;
  L3 only closes panels.
- Where it sits:
  - bottom centre;
  - phones 52 px up, over the HUD's bottom-centre speed pill (6 + 34), clear of the cash bar and the jump button;
  - tablets 18 px up;
  - PC 56 px up.
- It shows while SkyEvent is set, SkyId is set, and at least `SkyConfig.Again.MinLeft` s are left. It hides during
  SkyIntro / Skydive / SkyArm / Arrest / Cuffed / RaceState / AdminCine / TalkActive / TutorialActive, Heat > 0, another
  MissionId (LEAP OF FAITH is allowed) and anything other than Driving / OnFoot. It stays up while SkyCar waits (the
  server's "again" finishes the wait).
- A press sends Net "Skydive" "again". The button then rests dimmed for at least 3 s, and after that until something
  the server's answer depends on changes (ClientMode, SkyCar, MissionId, SkyEvent, Heat, RaceState, Arrest, whether the
  player's car exists), 20 s at most. S's "again" refusal is silent, so a refused press is never re-asked into the same
  state, and the button never looks dead for long.

## 2. The checks (Lune 0.10.5; all in `fixes\stage_a2\checks\`)

| tool | result | what |
|---|---|---|
| `a2_intro_check.luau` | **286 / 0** | SKYDIVE 4's `v4_intro_check` carried onto this stage, with every section run over the new cut too (sums, path continuity, lens, FK at every cut, the castle, into the hold, sound, the sky). Section J adds 103 checks: 19.2 s; E4 -> B continuous; z 4991.5 at 120; contact 0.444 s into C; C .. hold identical to the run cut (car and lens); the road line within 0.69 across / 0.08 up of the node-to-node deck; convoy lanes on the deck; no two convoy cars meet; the lens in no convoy car; the glance and its return; E1's lens in the cabin facing the display at <= 1.5; the no-screen lens; 10 streaming points, the farthest 814 from FilmFocus; the cues; the car >= 9 % of the frame in E2 .. E4; the fixed lenses off the deck; DIVE AGAIN's jets cut from 5 starts (islet pad, an islet slot, runway head, avenue, Downtown) through the deck into the hold |
| `a2_c_check.luau` (+ `a2_host.luau`) | **4,790 / 0** | SKYDIVE 4's `v4_c_check` (4,704) on this stage. A file the stage lacks reads src. Section K (86) checks: the eight files compile and keep `--!strict`, are marked, have no emoji, no ReplicationFocus, no SOON / TODO text, and write no camera outside the film; plus the film / controller / bar / HUD / panel code reads |
| `a2_ui_check.luau` (+ `a2_fake.luau`, `fake\`) | **191 / 0** | The game's own UI modules RUN off the engine. **M** MONEY RUN's bar, pre vs stage: 4 screens x 5 counts + toast + tweens + hide, 2,720 instance rows, **byte for byte the same**. **R** the results, pre vs stage: CIA show x3, showEvent x3, showEventMarks x2, showRewards, 2 screens, **the same**. **H** SkydiveHud out of the event, pre vs stage, PC and phone, foot / pad / dive / canopy: **the same** but DIVE AGAIN's hidden subtree, no warning. **S** RING RUN's bar on 4 screens (72). **Y** showSky (11). **A** DIVE AGAIN and the pill on PC / phone / tablet (94, including the refused-press hold) |
| `a2_diff.luau` | listing | every old line each file replaces (4.4) |

SKYDIVE 4's own tools in `fixes\stage_skydive4\checks\` still pass unchanged on their stage: 4,704 / 0 and 183 / 0. The
design's Studio tools (`admin_bar_check.lua` etc.) cannot run without Studio. `a2_ui_check`'s M / R / H sections are the
before / after stand-in the contract allows.

## 3. My numbers and guesses (all to be judged on screen)

- **E2's lens:** (1185, 334, 4770), FOV 40. The design's (1120, 300, 4700) held the car under 8 % for 0.25 s and stood
  below the deck's level.
- **E4's lens:** backs down from (2034, 426, 4880), FOV 40 -> 46. The design's fixed lens held it at 6 % for 0.6 s.
- **E3's lens** is the design's at FOV 46.
- **E1's lens:** 1.3 / 0.35 off the face; the passenger lens (1.25, 3.3, 0.9) looks at (-0.35, 2.75, -9), FOV 62.
- **Convoy:** gap 18 (the design's 16 put cars 0.2 apart side to side), lanes 8.5 / 23.5 on the highway and +-8 on the
  avenue.
- **The glance:** -10 / -25 degrees.
- **The call card:** colours navy (12, 26, 44) with a (6, 14, 26) edge, cyan disc (95, 227, 255) with a (30, 122, 152)
  edge; it pops at 0.15 s over 0.3 s.
- **Sound:** mix levels for E1 .. E4.
- **DIVE AGAIN:** sizes 150 x 54 (phone) / 184 x 64 (PC), offsets 52 / 18 / 56, rest 3 s, keys U / L3.
- **Streaming wait:** a deck ray counts within 2.5 studs of the point.

## 4. Not verified, risks, faults

1. **Nobody has seen any of it.** E3's and E4's lenses stand beside the decks: whether something stands there is unknown
   offline. E4 moves along the avenue's east sidewalk; peds are hidden, but lamps and trees are not.
2. **The road is RoadNetwork's line, not the laid deck.** Over the deck the line is within 0.69 / 0.08 of the
   node-to-node line. If the builders laid the decks otherwise, the cars float or sink by that much.
3. **The SurfaceGui call card is parented to PlayerGui with Adornee = the copy's CenterScreen.** It is not seen in
   Studio. The copy's own static screen SurfaceGui is under it (ZOffset 2).
4. **Four convoy copies on PC, built behind the black.** That is 5 cars' wheels animated a frame in E2 .. E4. Frame time
   was not measured; phones get 2.
5. **DIVE AGAIN from far away:** the jets film climbs from wherever the server's start is (Downtown's climb peaks at
   4,989 studs/s, the islet pad's at 4,345). It reads as a sky-launch from anywhere.
6. **Fallbacks are `warn`ed** once each per intro (internal log, nothing on screen).
7. The 4 `a2_diff` replacements in AdminEventBar listed there are exactly the spec reads. MONEY RUN equality is proven
   by the dump, not by reading.

### 4.4 Old lines replaced (from `a2_diff.luau`)

- SkydiveIntro: the `length` line, the seat call, B's `if u <= B.len`, B's boost, the cues' `if by.B`, the audio `kind`,
  `sums`.
- Controller: failSafeDive's `wantAt`, the black's two `filmFrom` lines and BuildMax, the cut check, debugState (plus one
  blank line from moving a block).
- AdminAbuseController: the four EventReady lines and the heartbeat's `if eventOn`.
- Panel: the `busy` line.
- Results: the prize `if`.
- Clips and SkydiveHud: none.

## 5. The coordinator's points from S, and how C fits them

1. `barSpec()`'s shape is used as given. The state's `SkyGoal` is used over `goal()` when set, and a new goal re-lays the
   marks.
2. MONEY RUN's spec is built inside AdminEventBar (`moneySpec`). EventConfig is untouched.
3. Both of the event's cuts take the streaming wait (`s.event = data.event == true or cut == "event"`); START's "run"
   stays skippable as the server says. DIVE AGAIN's `start` CFrame is where the jets cut lifts off.
4. "introEnd" with why = "stopped" ends the film through finish() as every introEnd does. The refused-again hold is in 1.
5. In every fallback (the run cut, the hold alone), `eventHold` keeps the hold and the SKY DIVE button from starting
   before `t0 + Cuts[cut] - Early + 0.15` server time (`s.lateHold`). The hold's picture shows; the button comes when the
   server will take the press.
6. EventReady while SkyId is set is in AdminAbuseController (the word: worldFree and no SkyIntro). Push the two sides
   together.

## 6. What C needs from S (all present in S's stage today)

- `Cuts.event`, `EventLoad`, `FilmFocus`.
- The "intro" message's `event` / `by` / `start`.
- SkyConfig: `Title`, `Marks`, `Theme` (+ `Panel` / `PanelEdge` / `Lip` / `Cards`), `Icons.rims`, `RimsSlot` / `RimsId`,
  `PrizeLabel`, `Again.MinLeft`, `ResultsWait`, `cutSeconds`, `After`, `goal`, `markNeed`, `marksPassed`, `barSpec`.
- "skyPaid" { from, to }; "skyOver" { id, why, rings, paid, best, dives, goal }.
- Every client fallback works without them.
- S's `push_rows.lua` covers S's files only. My eight files need rows of their own.
