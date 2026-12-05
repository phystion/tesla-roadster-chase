# V3 F: THE SKYDIVE INTRO FILM (builder F), 2026-11-26

Contract: `contracts\V3_skydive_intro.md` section 6 "F". Stage: `fixes\stage_skydive3\src\`. Nothing ran in Studio or on a
client; no Roblox Studio / MCP tool was called. S's and C's files were not touched. Picture: `reports\V3_storyboard.png`.

## 1. Files

New, in the stage (`fixes\stage_skydive3\src\`):
- `Shared\SkydiveIntro.lua` (824 lines): the film as data and pure functions of the film's time: each cut's shots, the
  car's path, the castle's squash, the standing copy's root and vest, the lens, the sound table. It touches no Instance.
- `Shared\SkydiveIntroClips.lua` (208 lines): the keyframes in CineClips' format: the lifejacket take (ONE take of 8.0 s for
  A1 .. A4), the standing root's turn, the driver's take (built per cut from that cut's events).
- `Client\Controllers\SkydiveIntroController.lua` (1,546 lines): builds the copies, poses them each frame, the SKY DIVE
  button and SKIP, `finish()` (the one restore).

No existing game script changed. `Client\Bootstrap.lua` requires every ModuleScript in `Controllers` (Init, then Start): the
new controller runs with no hook. No file was copied into `pre\src\`.

Checks (mine, outside `src\`): `fixes\stage_skydive3\checks\v3_intro_check.luau` (Lune 0.10.5; it loads the staged
SkydiveConfig, Skydive, SkydiveIntro, SkydiveIntroClips and `src`'s CineRig), `checks\v3_storyboard.py` (PIL),
`checks\v3_frames.json` (the check's frames, read by the picture). Run:
```
& "C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe" run "<stage>\checks\v3_intro_check.luau"
python -I "<stage>\checks\v3_storyboard.py"
```
Result now: **135 passed, 0 failed.**

## 2. The shot list (seconds from the film's first frame on the client's clock)

Lengths to the hold are `SkydiveConfig.Intro.Cuts` (S's): full 17.0, run 9.0, bounce 7.0, jets 6.0. D2 gets what the cut
leaves (`SkydiveIntro.D2Min` 1.2: below that the film warns and runs longer).

**full** (the first ACCEPT at JETT; never skippable)

| Shot | From | To | Length | Job |
|---|---|---|---|---|
| A1 | 0.00 | 2.20 | 2.2 | THE VEST: on the bonnet, the hand lifts it |
| A2 | 2.20 | 4.20 | 2.0 | ARMS THROUGH: it settles on the shoulders |
| A3 | 4.20 | 6.00 | 1.8 | THE STRAP: pulled tight, a click, a tug |
| A4 | 6.00 | 8.00 | 2.0 | READY: a nod, the turn to the door |
| B | 8.00 | 10.60 | 2.6 | THE RUN: beside the car, the bouncer ahead |
| C | 10.60 | 12.60 | 2.0 | THE BOUNCE: contact 11.044, release 11.544 |
| D1 | 12.60 | 15.00 | 2.4 | UP: from above, the ground falls away |
| D2 | 15.00 | 17.00 | 2.0 | THE TOP: it slows, hangs on its jets |
| Hold | 17.00 | the press | loops | THE HOLD: SKY DIVE |

**run** (later ACCEPTs): B 0.00-2.60, C 2.60-4.60 (contact 3.044, release 3.544), D1 4.60-7.00, D2 7.00-9.00, hold 9.00.
**bounce** (pad 1): Cb 0.00-2.60 (rolls from where the real car stood: contact 1.050 at 26.4 studs/s from pad 1's spot,
release 1.550), D1 2.60-5.00, D2 5.00-7.00, hold 7.00.
**jets** (pad 2, the islet): C2 0.00-1.60 (jets on 0.3, off the pad 0.5, 30 studs up at 1.6), D1 1.60-4.00, D2 4.00-6.00,
hold 6.00.

The lifejacket take's moments (`SkydiveIntroClips.Times`): reach 0.95, grab the strap 1.05, lift 1.15, hanging upright 1.6,
both hands 1.85, over the shoulders 2.2 (the A1/A2 cut), dropped into place 2.62, settled 2.75, smoothing 3.3, tug 3.55,
strap ends 4.4, buckle 4.75 (the click 4.78), pull 5.05, tugs 5.12 / 5.5, arms down 5.95, nod 6.45-7.05, the turn 7.3-8.0
(80 degrees to its right, toward the driver's door).

Changed at the end of this job: C 2.8 -> 2.0, Cb 3.4 -> 2.6, C2 2.4 -> 1.6, D1 1.6 -> 2.4 (the cut lengths unchanged).
Before, the thrown car stayed under 8 % of the frame's height for the last 1.05 s of C (4.2 % at its end); now 0.25 s
(6.4 % at its end). The cut comes 1.05 s after the throw and D1 carries the rise.

## 3. What each shot shows (lens numbers in `SkydiveIntro.Cam`; the master is 16:9, the controller widens the FOV for the
screen's own bars through Admin Abuse's `filmShape`)

- **A1** (close, high beside the vest on the bonnet, 40 deg, pushing in 12 %): the vest lies on its back on the bonnet; the
  copy's right hand comes in, takes the right shoulder strap, lifts it; it turns upright in the hand; the left hand joins;
  it rises toward the shoulders. The check samples 1.6 .. 2.19 s: the head is OUT of A1's frame, the vest IN.
- **A2** (chest-up from the front, 48 deg, a slow drift right): it drops onto the shoulders (0.06 under its place at 2.62,
  back by 2.75), the hands smooth it down, a tug.
- **A3** (very close on the waist, 42 deg): the strap's ends, the buckle and its click (CineSounds "beep" + "phoneClick"),
  the pull, two tugs, the arms down.
- **A4** (head and shoulders, 46 deg): the head up, a nod, the turn toward the door.
- **B** (low beside the car on the driver's side, a little behind, looking ahead across the bonnet, 58 deg, a faint runway
  rumble on the lens): the car (the copy at the wheel, vest on, glass see-through) from 15 to 120 studs/s, BOOST on from
  0.15 s, the castle ahead in the frame's left half.
- **C / Cb** (side-on from the east of the runway's end, fixed eye (2047, 425.5, 5349), 52 -> 58 deg): led onto the arriving
  car; the front wheels touch the mat's near edge (`Bouncer.Mat.Z - 3.4`) at the contact; the nose climbs to 18 deg, the
  castle squashes (deepest 0.32 s after the contact, 45 % of its height = S's `Bouncer.Squash`), springs back 16 % past its
  size; the car leaves 0.5 s after the contact nose up 32 deg and flips over the top (toward 150 deg), up at 260 studs/s
  dying away, 25 studs/s back north; the lens tilts after it (0.05 s behind, at most 68 deg up). The castle wobbles until
  1.6 s after the contact.
- **C2** (low beside the car on the islet's pad, 50 -> 56 deg): the jets light, it lifts off (50 studs/s2), turning from the
  pad's heading to the hold's (the apex lies behind it there).
- **D1** (above and behind the car, (4, 14, 20) in the hold's frame, looking 6 under it, 70 deg): the rock falls away under
  it; its attitude eases from the throw's to the climb's (nose up at most 55 deg); BOOST on; up to 870 studs/s
  (967 in "jets").
- **D2** (from its right side (22, 3, 2) round to the hold's lens, 60 -> 66 deg): it slows to the apex, BOOST off, the FLY
  jets on at 0.2 s, level.
- **THE HOLD** (eye (3, 15, 20) looking at (0, -12, -8) in the hold's frame, 66 deg breathing 1.2): the car hangs 5 under
  the apex (its ground frame; the dive's body appears at apex + 3, over its roof), bob 0.55 / 2.3 s, roll 2.4 deg / 3.1 s,
  pitch 1.4 deg / 2.7 s; the lens drifts up to 1.6 studs; SKY DIVE pops in over 0.28 s and pulses 3.5 % every 1.2 s.
  The hold faces `Skydive.courseDir()` (S's), the dive's own way.

The car's size (the check's measure: its 16 studs over the frame's height at its depth): B 144 % at its start (it fills
the frame beside the lens); C / Cb 6.4 % at their last frame, under 8 % for their last 0.25 s; C2 at least 44 %; D1 at least
47 %; D2 at least 49 %; the hold 49 % (about 45 % in the storyboard's mock render).

## 4. The vest: its frame, the hands on its straps and buckle

- The film reads only the pivot of `ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket` (S's builder measures it: +Y its
  open top, -Z its front, `vest:PivotTo(UpperTorso.CFrame)` = worn on a scale-1 R15). Template wait: 2 s for each of
  RoadsterAssets / SkyProps / LifeJacket; missing = a `warn` and the film plays without a vest.
- **On the bonnet:** on its back (its back 0.58 x scale behind its frame: `Vest.Thick`), its top toward the copy, placed so
  its right shoulder strap's grip point (`Vest.Grip` (0.55, 0.95, -0.4) in its frame) is under the copy's right hand at the
  grab. The CAR slides along its length (at most 3 studs either way, bisection, 3 passes for the bonnet's slope) until the
  vest's back meets the bonnet. Offline on the Roadster: the car slid -0.58, gap 0.000.
- **Lifted:** held in the right hand by that grip point, turning from lying to upright in the body's frame over 1.15-1.6 s.
  1.85-2.2: it moves to `Vest.Hi` (0.5 over its worn place, 0.1 back, tipped 8 deg) in A1's frame. A rigid vest cannot go
  over a head: in those 0.35 s it passes the head (out of frame) and the raised arms (possibly in frame).
- **Worn:** 2.2-2.75 it drops into place; from 2.75 it rides the UpperTorso; the tugs pull it down 0.035 / 0.045 / 0.06 and
  let go.
- **Scale:** per axis about its frame: (UpperTorso.X / 2, (UpperTorso.Y + LowerTorso.Y) / 2, UpperTorso.Z / 1), my reading
  of "the torso's size / (2, 2, 1)"; (1, 1, 1) on a standard R15. The arms are NOT re-solved for other bodies.
- **The targets the take was solved for** (each hand's grip point; a standard 5-stud R15 block body, soles at y 0, +X its
  right, -Z its front, its UpperTorso's centre at about 3.2; a joint-limited solve; all GUESSES until seen):

| Moment | Right hand | Left hand |
|---|---|---|
| grab 0.95-1.15 (waist 14 deg forward, neck 28 down) | (0.45, 2.85, -1.55) the strap on the bonnet | at its side |
| lift 1.55 | (0.60, 3.45, -0.95) | (-0.35, 3.00, -0.90) |
| both 1.85 | (0.55, 3.50, -1.00) | (-0.55, 3.50, -1.00) |
| through 2.20 | (0.95, 5.00, -0.35) | (-0.95, 5.00, -0.35) |
| down 2.55 | (0.45, 3.75, -0.75) | (-0.45, 3.75, -0.75) |
| smooth 3.30 | (0.40, 3.35, -0.72) | (-0.40, 3.35, -0.72) |
| tug 3.55 | (0.40, 3.20, -0.72) | (-0.40, 3.20, -0.72) |
| strap ends 4.40 | (0.75, 2.75, -0.70) | (-0.45, 2.75, -0.70) |
| buckle 4.75 | (0.10, 2.72, -0.72) | (-0.12, 2.72, -0.72) |
| pull 5.05 | (0.85, 2.70, -0.62) | (-0.12, 2.72, -0.72) |
| tug 5.45 | (0.30, 2.60, -0.70) | (-0.30, 2.60, -0.70) |

  The waist strap is assumed 0.62 under and 0.62 in front of the UpperTorso's centre (the point A3's lens frames), the
  buckle in its middle.

## 5. How each copy and prop is built, and taken away

On "intro": the screen goes black (a curtain over 0.12 s), the copies are built behind it (at most 6 s, downloads at most
2.5 s of that), at least 0.3 s of black, then the film. Everything is made in `workspace.SkyIntroFilm`.
- **The car copy:** `Visuals.createRoadster(folder, look, Config)` with the player's equipped look
  (`Config.lookAttributes(UIController.profile.equipped)`: BodyKits / KitCar bodies included, as CineDirector builds its
  film car); the builder's own "Driver*" parts removed; no collide / query / touch; plate = the player's name;
  see-through glass (`setInteriorView`); `CosmeticFxController.applyTo` (glow / trail); BOOST = `CineFx.boost` in the
  player's BoostColor; FLY jets = `ExhaustFxController.display(car, BoostColor)` (else `Visuals.setFlight`). Placed with
  `Visuals.place` only on frames its frame changed. Waits at (40000, 500, 40000) when in no shot.
- **The driver copy (every cut):** the avatar copied once the server has unseated the player (at most 1.2 s): seated,
  DriverPoseController hides tall hats locally and a copy would keep that. `CineRig.fromCharacter` (everything worn), else
  `CineRig.fromUser`; any `SkyVest` / `IntroVest` in it removed; decals' LocalTransparencyModifier 0. Seated by
  `CineCast.seated` with the car's own seat (`BodyKits.seat(look.Body)`); a vest clone welded to its UpperTorso.
- **The standing copy (cut "full"):** a second copy, `CineRig.new`; its vest held by its root until its first shot, then
  by the car, the right hand or the UpperTorso as the take goes (`SkydiveIntro.vest`).
- **The vests:** clones of the template; scripts, joints and constraints destroyed; scaled (section 4); unanchored,
  massless, no collide / query / touch, no shadow; one Weld per part to the holding part (C0 rewritten per frame).
- **The set (cut "full"):** the real car's ground frame when it stood within 30 studs of the player, else 8 headings round
  the player (the copy in front of the nose's left corner: `BodyInCar` (-1.5, 0, -9.3), facing the car); each tested for
  ground under the four wheels (within 1.2 of the car's level) and for map parts in the car's box, the copy's box and A1's
  lens; the least blocked wins (a `warn` if none is clear). The bonnet's height: `RoadsterGeometry.edgeY` for the Roadster
  bodies, rays on the copy for template cars (none hit: 0.45 x its height, with a `warn`). **No set = the film plays cut
  "run" and the hold waits the 8 s difference** (the server's clock is the full cut's).
- **The bouncer:** the map's own, `workspace.Map.MXLand.Skydive2.Bouncer` (1 s wait for each of MXLand / Skydive2 /
  Bouncer); its PrimaryPart's Size and CFrame are read once; each frame of the bounce its Size is scaled along whichever of
  its axes points up (and widened by the bulge) and it is moved down so its bottom stays. Put back to the exact Size and
  CFrame read when the squash returns to 1 and in `finish`. Missing = a `warn`, the bounce plays without the squash.
- **Sound:** `CineAudio.new(look, SkydiveIntro.audio(plan, AdminAbuse Config.CineSounds))`: only the game's own rows, no new
  id; a row the library lacks is left out. The world is quieted by `WorldQuiet` (fade out 0.3 s, back in 1 s).
- **The screen:** ScreenGui `SkyIntroFilm` (DisplayOrder 96, IgnoreGuiInset, ScreenInsets None): the black curtain, the
  bars (they open over the first 0.9 s), SKY DIVE (silver fill, a darker silver stroke at Center, Michroma charcoal words,
  the device's glyph beside them: SPACE keycap / gamepad A / nothing on touch; 300 x 72, phones 232 x 58; bottom middle,
  2.5 % of the screen over the bottom bar). ScreenGui `SkyIntroControls` (DisplayOrder 97, CoreUISafeInsets): SKIP, a small
  pill in the top right (UIKit's two-chevron boost icon + SPACE / gamepad B; 40 high, phones 34), shown from 0.6 s while
  the server allowed a skip.
- **While it plays** (from the end of the black): every enabled ScreenGui in PlayerGui off except ours and `RoadsterFade`,
  `HeistTalk`, `HeistTalkBack`, `HeistCall` (Roblox's TouchGui, with the jump button, is off too); PlayerList and Chat off
  if they were on; the mouse icon off (on in the hold, MouseBehavior Default each hold frame, never a saved one written
  back); `UI.modal` on; `LocalHide`: every character, `workspace.Cars`, the camera's Nameplates / CrewNametags,
  WorldBillboards, TaskTrailLocal, and for "full" LocalPeds / LocalTraffic / HeistNpcs / MissionLocal; the camera
  Scriptable, written at RenderPriority.Camera + 25; the FOV set to 70 at RenderPriority.First each frame (so
  SkydiveCamController's foot FOV and SettingsController never read the film's lens).
- **`finish(why, handOver)`**, once, each step in its own pcall, in this order: both render steps unbound; the SKIP / DIVE
  actions unbound; the watchers disconnected; the sound stopped (0.5 s at a hand-over, 0.25 s else); the castle's Size and
  CFrame back; the driver copy destroyed; the car copy: at a hand-over it LINGERS (moved to `workspace.SkyIntroLinger`,
  flies on 1.0 s along the hold's way (30 s + 30 s2, 12 s up), fades in its last 0.3 s, destroyed; a Heartbeat in a pcall
  and a 2 s backstop), else its jets off; then (only if the film had taken the screen) the camera Custom on the humanoid
  (FOV 70 unless ClientMode is Driving), the ScreenGuis back on, PlayerList / Chat back, the mouse icon back, `UI.modal` off
  unless a talk is up, `LocalHide` restored, `WorldQuiet` stopped; the two ScreenGuis destroyed; the film folder destroyed
  (the standing copy, the vests). Never entered: only the hide is restored (the camera was never taken).
- **The ways out:** "start" (hand-over), "introEnd", `SkyIntro` cleared with no `Skydive` 0.6 s later, CharacterRemoving,
  Humanoid.Died, a new "intro" (the old one finished first), more than 5 frames with an error (finish + the fail-safe dive),
  the copies not built in 6 s (the same), the modules not loading (the fail-safe dive), an Admin Abuse film on (`AdminCine`:
  not played, the fail-safe dive), the hold with no "start" for HoldMax + 10 s. The fail-safe dive sends "skip" (when
  allowed) and "dive" at the first moment the server accepts it, only if `SkyIntro` is still set and no dive began.

## 6. FK at each cut

**The standing copy** (one take runs through A1 .. A4: the same instant on both sides of each cut; soles at y 0):

| Cut | Right hand | Left hand | Head | Moved in 1/60 s (R / L / head) |
|---|---|---|---|---|
| A1 > A2 at 2.2 | (0.95, 5.00, -0.35) | (-0.95, 5.00, -0.35) | (0.00, 4.50, 0.11) | 0.000 / 0.000 / 0.000 |
| A2 > A3 at 4.2 | (0.63, 2.91, -0.76) | (-0.43, 2.90, -0.74) | (0.00, 4.46, -0.31) | 0.027 / 0.022 / 0.006 |
| A3 > A4 at 6.0 | (1.65, 2.05, -0.29) | (-1.65, 2.05, -0.29) | (0.00, 4.48, -0.17) | 0.001 / 0.001 / 0.004 |

**The driver** (one take per cut from its first ground shot to the hold; seat frame; cut "full" printed, every cut checked):

| Cut | Head | Right hand | Moved |
|---|---|---|---|
| B > C at 10.60 | (0.00, 4.50, 0.07) | (1.50, 1.97, -0.01) | 0.000 |
| C > D1 at 12.60 | (0.00, 4.49, 0.18) | (1.50, 1.98, -0.03) | 0.000 |
| D1 > D2 at 15.00 | (0.00, 4.50, 0.10) | (1.50, 1.97, -0.02) | 0.001 |

The check's limit is 0.1 stud across a cut. A4 > B is a change of place (the kiosk to the runway's head: the car 441 studs
away) and of copy (standing -> driving), not a pose match. **The car** across each cut moves only by its own speed (in
1/240 s, full): B>C 0.50, C>D1 0.76, D1>D2 3.56 studs.

## 7. What the offline check covers (135 passed, 0 failed)

On a standard R15 (a joint table), a flat set with the Roadster's bonnet (`RoadsterGeometry`), the castle as a box at
S's `Bouncer` numbers, `src`'s CineRig sampling the keys: every cut's shots add up to its `Cuts` length; the car's path has
no jump inside a shot and none across a cut beyond its own speed; the contact and the release fall inside the bounce shot,
the front wheels at the mat's near edge at the contact; the dive's body point (apex + 3) is over the hold car's roof; the
lens is never inside the car (the close-ups over the bonnet at least 0.6 over its surface), never inside the castle, never
looks through the castle at the car; A's lines of sight pass over the car's body; the car is in frame in every outside
shot (C / Cb / C2 may lose it off the top in their last 0.6 s); the hold's car is at least 30 % of the frame's height; FK
at every cut of every cut (section 6); the grab hand on the strap; the vest's stages meet without a jump; the squash stays
in its bounds; the hold is continuous and faces `courseDir`; every sound row exists in CineSounds.

## 8. Every guess and every number that is mine

- The car: RunV0 15 / RunV1 120 studs/s; ClimbPitch 18, SinkPitch 10, ReleasePitch 32 deg; Release 0.5 s; RiseV 260,
  RiseDecay 0.35, Drift 25; FlipTo 150 deg, FlipRate 2.4; LiftDelay 0.5, LiftAcc 50; ClimbMax 55; HoverPitch 12;
  HoldDrop 5; the hold's sway (above); the linger (1.0 s, its path).
- The castle's squash shape: SquashFrom 0.1, deepest 0.32 s, SpringTop 0.52, overshoot 16 %, wobble 0.62 s decaying 4.2/s,
  bulge 0.6, still by 1.6 s (its depth is S's 0.45).
- Every joint angle of both takes (`SkydiveIntroClips`), picked on a standard block body; the hand targets (section 4).
- The vest: Grip (0.55, 0.95, -0.4), Hi (0.5 up, 0.1 back, 8 deg), DropUnder 0.06 at 2.62, Thick 0.58, its lying pose; the
  per-axis scale reading.
- The set: BodyInCar (-1.5, 0, -9.3); the wheel and box tests; the 30-stud reach for the real car; the kit-car fallback
  0.45 x height.
- Every lens (section 3), the shot lengths, the bar's screen fit (Admin Abuse's `filmShape` / `jawEdge`).
- The sound: every level, loop level and cue time (nobody has heard the mix).
- Timings: black 0.12, at least 0.3 of black, build at most 6, downloads at most 2.5, bars open 0.9, SKIP from 0.6,
  a press counts 0.35 into the hold, the press re-sent every 1.5 s up to 3 times while no "start" came, give up at
  HoldMax + 10, 5 errored frames.
- The UI's sizes and places (section 5).

## 9. What only a client run can show

- The copies: the avatar copy with everything worn (layered clothing, tall hats) standing and seated in each car body;
  the seated fit in kit cars; the face.
- The vest on screen: the measured template's real look, whether it lies on the bonnet believably, the grip point on its
  strap, whether the hands meet its straps and buckle on the player's own proportions (only a standard body was solved);
  whether the raised arms show passing through it at A1's end.
- The set by the kiosk on the real map: whether a clear spot is found (else the run plays and the hold waits 8 s), what
  stands in the close-ups' backgrounds, kit-car bonnets found by rays (a Box collision on the bonnet's part gives the box's
  top: the vest floats).
- The castle: scaling the real textured MeshPart, its up axis, the car meeting the real mat (MatNear is from S's numbers).
- Streaming: the body is the focus until "ready"; D1's lower part has Cloud Nine's rock inside the 1,024 radius, the hold
  does not: the sea round the apex streams in only after the server moves the focus at "ready" (a pop-in during the
  hold); for "jets" the islet is the focus.
- The hand-over frame: the film releases the camera in the "start" frame; SkydiveCamController stands down while
  `SkyIntro` is set (C). This relies on S setting `Skydive` and clearing `SkyIntro` before it sends "start" (S's report says
  it does): a frame of Roblox's own camera at the apex is possible if they arrive otherwise.
- Cost: LocalHide over Cloud Nine (it steps 250 instances a frame), PreloadAsync's wait, the copies; frame rate on a phone.
- The sound mix; the SKY DIVE and SKIP sizes on real phones (844 x 390, 667 x 375); gamepad A / B and Space being sunk by
  the film's actions while they are bound.

## 10. The interface: what fit, what did not

- **Net allows several listeners** (`Net.listen` = `OnClientEvent:Connect`): the controller listens on its own; C forwards
  nothing. `SkydiveIntroController.onNet(kind, data)` is exposed anyway; an "intro" with the same `t0` is ignored, so a
  second caller does no harm. "start" ends the film whether or not it carries `intro`.
- **Sent:** "ready" on the hold's first frame; "skip" from the corner control (shown only when `skip` was true, from 0.6 s
  into the film = always after S's `SkipAfter` 0.5 s); "dive" on the button (from 0.35 s into the hold: always after
  `Cuts - Early`). Used from "intro": `cut`, `skip`, `t0` (duplicates), `apex` (else `Launch.Apex`), `pad` (only for the
  facing's fallback).
- **The real car's place** for "bounce" / "jets" / the set is read from `workspace.Cars.Roadster_<UserId>` when "intro"
  arrives (the server removes the car 0.3 s later; it arrives in order before that). Not found: pad 1's / pad 2's spot.
- **Facing:** the hold uses S's new `Skydive.courseDir()` (S: the dive starts facing it for every cut), else
  `launchDir(pad or 1)`.
- **MISFIT: the vest's scale.** The film scales per axis (contract 4: "the torso's size / (2, 2, 1)"); S's real-body vest
  uses one scale, max(width / 2, depth / 1) clamped 0.4 .. 3. Equal on a standard R15; on other bodies the film's vest and
  the dive's differ in shape across the hand-over's hard cut. One rule for both would remove it.
- **S's fault 5** (the car may vanish before the client's black): here the black is full 0.12 s after "intro" arrives and
  the removal is sent 0.3 s after it on the same connection, so it shows after the black unless one client frame takes
  longer than about 0.18 s.
- **A number I would change (kept as told):** `Cuts.full` 17.0 - `Cuts.run` 9.0 makes the lifejacket 8.0 s; the contract
  said about 6 s. For 6 s: `Cuts.full = 15.0` and the take re-timed (it is 8.0 s long).
- **C's question:** the film never sets `ClientMode`. The radio (the carried Sound in the body, the in-car copy) is quieted
  by `WorldQuiet` with the world and fades back in over 1 s at the end (at a hand-over: in the dive's first second).

## 11. Faults found and not fixed

1. C / Cb's last 0.25 s: the thrown car is 6.4 .. 8 % of the frame's height (the fixed lens tilting after it, as the
   contract asks).
2. A1's end (1.85 .. 2.2 s): the rigid vest passes through the head (out of frame) and the raised arms (maybe in frame).
3. Kit-car bonnets by rays (Box collision = a floating vest); other avatar proportions put the hands off the straps.
4. A failed set plays the run with an 8 s longer hold (the server's clock is the full cut's). A failed build or module load
   leaves the player on the normal screen, anchored, until the fail-safe dive starts at `t0 + Cuts - Early + 0.1`
   (16.35 s for "full").
5. The sky path peaks at 870 studs/s (967 for "jets"): fine for the lens on the car, beyond anything streaming follows.
