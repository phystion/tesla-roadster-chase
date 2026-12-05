# V5 JOB D: the dive's client, the glider builder, the HUD, the bouncer's client, the sound player (2026-11-28)

Contract `contracts\V5b_gliders_build.md`; spec `reports\V5_design.md` (G4, G5, R9, D10 .. D14, B15, sections 7 .. 10),
`reports\V5_sounds.md`. Everything is in the stage `fixes\stage_v5\`. Nothing was written into the project's `src\`, nothing
touched Studio or an MCP tool, no play test, no upload. **No file that is nobody's was needed**: the client Bootstrap loads
every ModuleScript under `Controllers` / `UI` by itself, so the new `BouncerController` starts with no list to edit.

## 1. Files (all in `fixes\stage_v5\src\`; hunks marked `V5 2026-11-28`; `--!strict` on every one)

| file | bytes (was) | what |
|---|---|---|
| `Shared\Gliders.lua` NEW | 30,552 | the one glider builder (API of section 9, below) |
| `Shared\SkySfx.lua` NEW | 6,802 | the dive's / bouncer's sound player |
| `Client\Controllers\BouncerController.lua` NEW | 9,195 | the castle's squash and sounds on every client |
| `Client\Controllers\SkydiveController.lua` | 43,011 (38,698) | the glider, the switch, the floor, the free dive, the sound |
| `Client\Controllers\SkydiveSkyController.lua` | 25,806 (24,978) | `cloudBand` once a pass through the white |
| `Client\UI\SkydiveHud.lua` | 53,512 (43,592) | rewritten: one ratio, the readout, the glider button, LAND IN TARGET |
| `Client\Controllers\RaceFeatureController.lua` | 46,196 (35,859) | the KICK and the SOFT LANDING |
| `Shared\SkydiveView.lua` | unchanged | not needed (the canopy pose is today's, as the design says) |

### Shared/Gliders (written first; U builds on it)
- `Gliders.Styles` = the nine shapes' numbers: `ram` (today's canopy exactly: 9 cells 2.6 x 0.35 x 8, arc r 10, span 120, 11 up),
  `dome`, `para`, `kite`, `delta`, `twin`, `checker`, `admin`. A style is a list of part specs: an ARC cell (its frame follows
  the arc angle while opening: today's canopy maths), a part ON another part (the admin mark on the middle cell), or a FIXED
  part pulled to the style's hub while opening (dome, kite, delta).
- `row(id)` (Config row or nil), `colors(id, paint?)` (Classic = paint or Red 214,52,48 + White; else the row's color / accent /
  third), `swatch(id)` (`band` / `checker` / `gradient` with its ColorSequence), `model(id, paint?)` (a static open copy, pivot
  identity = the body's root, attribute `GliderUp` (+ `GliderId`), its lines as Beams whose both ends sit on the canopy's own parts:
  no extra part), `build(id, paint?, parent)` (the dive's Rig + the two tip ribbons from `Look.Trails.Ribbon`; the kite's tail
  ribbon too), `place(rig, base, open, sway, t, parts, cfs)` (appends; `open` 0..1 = the opening share, grow 0.25 -> 1 as
  today; `sway` -1..1 rolled `Look.Canopy.Sway` deg; the neon wave from a 48-step palette made once per anim, a part's Color
  written only when its step changes), `lines(rig, body)` (today's four lines from the torso's top corners; two for kite /
  delta), `destroy(rig)`, `parts(id)`.
- Every part: Anchored, Massless, CanCollide / CanQuery / CanTouch false, CastShadow false, Fabric (cloth) or SmoothPlastic
  (bars, neon, admin), never Neon, no light, no gui. Part counts 9 / 9 / 11 / 4 / 8 / 12 / 18 / 9 / 14 as the design.
- A row or a field missing in Config (S's file not there): the design's own row inside the module (`FALLBACK`); an unknown id
  builds Classic. The rows S wrote match the design.

### Shared/SkySfx
`row(name)` (the row only when its id is non-zero), `play(name, at?, opts?)` (pooled, 3 a name; at a part / a pooled attachment
at a Vector3 / 2D; `opts.volume` / `.pitch` MULTIPLY the row's; `start` = TimePosition; SoundGroup `RoadsterSfx`), `loop(name,
parent?)` -> `{ set(volume, pitch?), stop(fade?) }` (writes only on a 0.02 move). Id 0 / no row / no Sfx table = nothing, no
warning; a malformed row warned once; nothing plays outside a running game.

### Controllers/SkydiveController
- header: the V5 block; `buy()` gone from the API.
- `view`: `offer`, `low`, `locked` removed; `free`, `glider` added; `need` default 20.
- `teardown`: the three wind loops fade out over 0.3 s; `landSoft` (under a glider) / `landThud` (free fall) at the touch.
- `begin`: the free dive (`data.free` or attribute `SkyFree`): `d.floor = -1e6` until the ground is in the ray's reach, total /
  need 0; the three loops (`windFall`, `windCanopy`, `flutter`) on the root.
- NEW `markSwitch(d)` (S's `Skydive.markSwitch`, a no-op if missing); `switch()`: markSwitch before every hand open / close,
  `gliderOpen` / `gliderClose`. `SkydiveController.buy` REMOVED.
- NEW `fillGroundList`, `soundStep`; `stepRig`: THE FLOOR every frame from one ray (`Canopy.Ray` 300): course
  `max(AutoOpenY, ground + AutoOpenH)`, free `ground + AutoOpenH`, nothing hit: course 220 / free the last floor; the auto-open
  plays the whump; the padlock / `low` lines gone; the wind each frame (levels of V5_sounds.md, eased 0.12 s, no table made).
- `Look`, `buildCanopy`, `dropCanopy`: the canopy is `Gliders.build(SkyGlider or "Classic", paintColor(SkyPaint), folder())` +
  `Gliders.lines`; `Gliders.destroy`. `poseAll`: one kept BulkMoveTo list (was two new tables a frame), `Gliders.place(...)`.
- NEW `ringSound`; `onSkydive`: the "offer" branch gone; a ring plays its kind's `sfx` / `pitch` (the chain + `pitchStep` a ring
  in a row), the old boost sound while that row has no id. `Start`: the SkyArm listener for the card gone; the server's own
  open adopted plays the whump.

### Controllers/SkydiveSkyController
`frame()`'s end: `cloudBand` (2D) when the white goes over 0.5 during a dive, ready again under 0.3; reset when the stage goes off.

### UI/SkydiveHud (rewritten)
- ONE RATIO: a `Root` frame with a UIScale = UIController's `ui.scale` (its own rule when that is absent), sized to the gui in
  units every frame it changes; everything else in units. Classes phone / tablet / pc / tv (`ui.phone`, `ui.tablet`,
  IsTenFootInterface); a TV keeps everything inside a 5 % title-safe frame.
- `SkydiveHud.metrics(class)` / `SkydiveHud.layout(class, W, H, input, jump?)` / `defaultJump`: PURE; the HUD places itself from
  them (cached, made again only when an input changes) and the checks test the same code.
- THE READOUT at the bottom centre: chevron + height | ring + got / need (RING RUN: `SkyRings` / `SkyConfig.goal()`; free dive:
  the height alone); the islet end readout as before.
- THE GLIDER BUTTON: shadow, lip, round lit face (OPEN cyan / CLOSE amber), the SKY DIVE drawing in ink with two arrows out / in,
  a dim disc for the debounce only, the key under it (SPACE cap / A image / none). Touch: BOOST's size, centred on the jump
  button's x, 12 units over its top (read every 0.5 s; where Roblox puts it when hidden). Keyboard / gamepad: 76 units, 200
  right of centre, its key cap's bottom on the readout's line.
- LAND IN TARGET: the two triggers, once a dive; gold pill, bull's-eye, the words, pop 0.3 s (Back), hold 2.4 s, shrink 0.35 s
  toward the target marker; `targetSting`. The marker then gold and pulsing; above the band a gold edge arrow to the islet.
- GONE: the cross and its words, the padlock, the pad's card (`BUY_ACTION`, `bindBuy`), the pill under the event's bar.
- DIVE AGAIN, the arming ring, the next-ring marker (box 60, 46 from the edge), the target marker (40 / 52 on tablets): in units.
- A frame's error is warned once per message (was every frame). The gui is built at Start from the screen's size (rebuilt if
  the class turns out different).

### Controllers/RaceFeatureController
- header: KICK / SOFT LANDING. NEW `tryKick` (seen ahead: `nose + v dt >= -KickGap`, inside X / Y half sizes, along the arrow
  within MaxAngle at MinSpeed+; every assembly's velocity set at once, chassis spin 0, `arcade.lastVel` = the kick,
  `blockUntil = now + 0.6`, pushes cleared, cooldown, `whooshUp`, `BouncerController.kicked(zone)`), `startSoft` (the car's
  centre height measured by a ray at the kick), `softStep` (the brake rule of the design; held at SoftLand; `airBrake` at its
  start, `bounceLand` at the touch; the weight held until the ground has the car, at most 0.5 s after the touch / 12 s in all).
- `step`: a KICK loop before the LAUNCH loop (only zones with `Kick = true`); the LAUNCH loop skips those; a plain launch from a
  zone carrying `SoftLand` starts the soft landing too (none does today); the soft landing's push added after the launch's.
  `release` / the anchored branch clear it. The RaycastParams is made at the first use (nothing new at load).

### Controllers/BouncerController (new)
`kicked(zone)` (the driver's own client) and a watch of `workspace.Cars` (every 0.5 s which car is within 120 of the face;
every 0.1 s those near: within `SeeNear` 45 (+ the car's half length) climbing at `SeeRise` 150+, by velocity or by the measured
climb) -> once per castle per `Again` 1.5 s: `castleBoing`, `castleAir` 0.35 s later, `whooshUp` at another player's car, and
the squash: `SkydiveIntro.squashAt(s')` with s' = 3 s up to `N.SquashDeep` (0.32), then 0.32 + (s - 0.107); applied as the
film does (height x k along the mesh's up axis, across x w, the bottom kept), put back to the Size / CFrame read before when
the curve is still (or after 2.4 s). Never while the client's film is up (`SkyIntro` or `SkydiveIntroController.active()`):
a squash under way is put back at once.

## 2. Checks (Lune 0.10.5; `fixes\stage_v5\checks\`; run on the staged files as they stood at the end, S's / F's / U's included)

| check | result |
|---|---|
| `v5_d_compile.luau` (Lune `luau.compile` of my 8 files) | 8 ok, 0 failed |
| `v5_d_check.luau` (mine: A files, G Gliders, S SkySfx, W switch + floor, H HUD on 8 devices, B bounce, C castle) | **748 passed, 0 failed** |
| `v5_d_a2c_check.luau` = `stage_a2\checks\a2_c_check.luau` carried (it holds every check of `v4_c_check.luau`) | **4,794 passed, 0 failed** |
| `v5_d_a2ui_check.luau` = `a2_ui_check.luau` carried (D's sections H and A changed) | 178 passed, 6 failed: all 6 in S / Y (RING RUN's bar and results: U's files, the old goal-58 numbers: U's to carry). M / R (MONEY RUN) pass |
| `v5_d_g2_check.luau` = `tools\g2_check.luau` with RFC_NEW = my staged file, RFC_OLD = today's | 458 passed, 4 failed: the 4 are the known bowling fails (B3's real pins), as on today's src. **The same force frame for frame (6,600 frames, 16 scenes + the five updrafts): passes** |

What the numbers say:
- The bounce through the real staged module (frame model, gravity 90, 60 / 30 / 20 fps, entry 30 .. 258): kicked before the nose
  reaches the face every time; apex **341.0 .. 345.1** over the deck; air **5.80 .. 6.17 s**; lands z **5,158.7 .. 5,178.1**
  (the design said 5,161 .. 5,178: 20 fps lands 2.3 further north); touch-down **18.0 studs/s**; the most change in a frame after
  the kick **19.5** (< 21). Every assembly set, Arcade told (lastVel, blockUntil 0.6). Under MinSpeed / a zone without Kick: no
  kick, no ray.
- The HUD (px): SE 667x375 readout 204 x 26, button 66, LAND IN TARGET 238 x 36; iPhone 12 221 x 29 / 71 / 257 x 39; Pro Max
  247 x 32 / 80 / 288 x 43; Android 196 x 25 / 63 / 228 x 34; iPad 350 x 48 / 95 / 285 x 44; iPad Pro 466 x 64 / 126 / 381 x 59;
  PC 427 x 56 / 107 / 507 x 79; TV 519 x 69 / 131 / 616 x 96. On all eight: inside the safe area (TV: title-safe), clear of the
  cash bar, the minimap, the jump button and each other; DIVE AGAIN likewise.

## 3. Numbers and guesses that are mine
- The shapes not fixed by the design: dome gore inner radius 1.2 and its 8 gores from the apex at 35 deg; kite cross bar 6 from
  the nose / 9 from the tail, wedge 0.3 thick, tail ribbon 0.7 wide, 1.1 s; delta: leading-edge bars 0.22, keel from the nose to
  0.6 past the trailing edge, the A-frame 2.0 a side, 3.2 under the keel, 1.0 forward (the base bar 2.3 over the root); twin
  cells 6 deep; checker halves 4 deep; the admin mark 1.8 x 1.1 shield + a 1.0 point, two 0.22 bolt strokes, lying on the middle
  cell's top facing forward. Colour assignments: dome alternating with a white apex disc; para alternating; kite quarters
  diagonal; twin upper crimson / lower pearl; delta sail main, edges accent, keel and frame third.
- Materials: cloth Fabric; bars, Neon Pulse and Admin SmoothPlastic.
- The wind's eased levels (0.12 s), the hold's 0.25 start over 0.4 s; the flare read as `d.lean < -0.5` (the sign of S's lean is
  my reading); the canopy's forward share against `Canopy.SpeedForward` (110).
- The chain's pitch climbs per ring passed IN A ROW (any other kind resets it).
- `cloudBand`'s hysteresis 0.5 / 0.3.
- HUD: the readout's glyph 0.85 of the text, its padding 0.4 of its height; the button's lip 6 % of its size, the glyph 46 %;
  the dim disc 50 %; the prompt's padding; the gold marker's pulse (+12 %, 0.9 s); the key cap rides on the button's bottom
  edge (so the FACE ends half a cap over the readout's line: the design's "bottom = the readout's" read as the whole button with
  its key).
- The touch button = the HUD's BOOST button by the HUD's own code: (phone 84, else 92) x 1.3 on tablets = **119.6 units on a
  tablet; the design's table says 109 (84 x 1.3)**: I followed its rule "IS the BOOST button's size".
- The jump button where hidden: Roblox's TouchGui numbers (70 px at (W-95, H-90) on small screens, 120 at (W-170, H-210)).
- Kick: `KICK_BLOCK` 0.6 (Arcade's BlockGrace), `SOFT_MAX` 12, `SOFT_TOUCH` 0.6, `SOFT_MARGIN` 1, the car's half length from
  `GetExtentsSize` (8.1 when unreadable).
- Bouncer: `NEAR` 120, the watch 0.5 / 0.1 s, `LENGTH` 2.4 s, the "near the face" test SeeNear + 20..30 (a car's half length).

## 4. Where I left the design, and why
1. Tablet glider button 119.6 units, not 109 (above): the design's own rule (= BOOST) and its number disagree; the code's BOOST
   is 92 x 1.3 on tablets.
2. The kick's touch-down: the soft landing keeps holding the car's weight until the ground has it (a frame or so after the
   touch): ending it at the ray's 0.6 left let gravity add one unbraked frame (19.5 .. 22.5 studs/s at the touch). Now 18.0.
3. The keyboard / gamepad button's line: its key cap (not its face) ends on the readout's line.
4. `Gliders.model` also carries attribute `GliderId`; `Gliders.place` takes the OPENING SHARE (0..1) as `open` (the design's G4
   wrote `grow`; the section 9 API says `open`): the module turns it into today's 0.25 .. 1 grow.
5. SkydiveView not touched (not needed).

## 5. FOR the other jobs
- FOR U: Gliders as section 9. `model()` returns parts at their open frames around pivot = identity (no PrimaryPart);
  `ScaleTo` scales round it (Showroom already does). Its lines are Beams and the kite's tail a Trail: neither draws in a
  ViewportFrame (the canopy itself does). `swatch(id).seq` is set only for `gradient`.
- FOR U: `v5_d_a2ui_check.luau` sections S / Y still hold RING RUN's old numbers (goal 58, "23 rings light the first 10 marks",
  "all ten marks ... the rims"): 6 fails there are yours to carry to goal 20 / the glider prize.
- FOR S: nothing needed. The client already reads `free` / `glider` from "start" (falls back to `SkyFree` / `SkyGlider`), sends
  "open" / "cut" at any height (S's server must accept them: it does in the staged file), never asks for "buy", never reads
  "offer".
- FOR F: nothing needed; `BouncerController` reads `SkydiveIntro.squashAt` and `SkydiveIntro.N.SquashDeep` (both there).

## 6. Only a play test shows
- Every style at dive distance (26 behind): the dome's rim gaps (8 gores of 3.2 at r 7), the kite's tail, the delta over an
  upright body with the canopy pose's raised arms (its base bar 2.3 over the root: the hands may not meet it), the neon wave.
- The glider button above the real jump button on phones (a thumb reaching it), the debounce dim, OPEN / CLOSE read at a glance.
- The kick and the brake at real latency (the client sets the velocity; the server's sanity was the design's arithmetic), the
  castle's squash on another client (seen 0.1 .. 0.2 s late by the watch), whether the wheels follow the chassis cleanly.
- The wind's levels (no id yet), LAND IN TARGET's pop on a phone, the gold arrow above the band.
- A free dive's floor over roofs / bridges (the ray ignores cars, the canopy, local effects; water counts).

## 7. Faults found and not fixed
- `v5_d_a2ui_check` S / Y: 6 fails (U's, above). `v5_d_g2_check`: the 4 bowling fails (B3, not this batch).
- The HUD builds at Start from the screen's size before UIController's scale is known; on a device whose class differs from that
  guess it is rebuilt on the first frame (once).
- The watch on other clients reads velocity or the measured climb every 0.1 s: a bounce whose climb starts outside the 45 (+30)
  near zone (a car hitting the castle's far corner) shows no squash there.
- The gameplay squash and the film's both write the same mesh. BouncerController puts the castle back on the first frame the
  player attribute `SkyIntro` is set (the film builds after its 0.3 s of black, so it reads the castle at rest); only a film
  built without that attribute would read a squashed castle and later "restore" that size. Not seen in code, not tested live.
