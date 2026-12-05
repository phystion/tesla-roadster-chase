# V3 builder C: the dive on the client (2026-11-26)

Contract: `contracts\V3_skydive_intro.md` section 6 "C". Stage: `fixes\stage_skydive3\src\`. No Studio was touched, no play
test was run. Line numbers in the table are those of the files as they were (`fixes\stage_skydive3\pre\src\...`).

## 1. The audit's findings

Sure = how sure I am that it is a fault a player would meet (high / medium / low). "New flow" = a fault only because the
dive now starts from the film's hold (an anchored body, no car).

| # | File:line (pre) | Fault | Why | Fixed | Sure |
|---|---|---|---|---|---|
| 1 | SkydiveController.lua:384-395 | `begin` never waited for the root to be unanchored | The intro holds `HumanoidRootPart.Anchored` until the dive starts. A rig built on an anchored root does not move: the dive hangs at the apex, after 1.5 + 0.6 s `slowFor` sends "land", the server puts the player back as "stuck". The player sees a frozen dive and a fade. | Yes: `begin` waits up to 2.0 s for an unanchored root, an out-of-seat body and `Skydive` = Fall / Canopy. If the root is still anchored after that, the rig is not built and a `warn` says "anchored". The server has to unanchor (S). | high (new flow) |
| 2 | SkydiveController.lua:408 | `LinearVelocity.MaxForce = math.huge` | The infinite force keeps pushing the body into whatever it touches (a cliff, the rock, a roof) until the ray or the 0.6 s slow test ends the rig. That means penetration, jitter and possibly a fling. | Yes: the force is capped at the whole body's mass x 1,500 studs/s^2. That is more than gravity plus anything the flight asks for (the dive's eased changes, a ring's instant canopy surge takes 0.04 s). | medium |
| 3 | SkydiveController.lua:338-374 | `teardown` left the flight's velocity on the body | When the server ends the dive first (islet landing judged on its 10 Hz pass, put-back, drop), the rig went with `teardown(false)` and the root kept the canopy's 80+ studs/s across and its sink. A body that had just stood up could skid across the islet or off its edge. | Yes: at every end the flat speed is capped at 16, the fall at 20 and the spin zeroed (not when seated). | medium |
| 4 | SkydiveController.lua:957-960 | An error inside `stepRig` was only warned, every frame | The rig stayed on the body with its last velocity. The body flew a straight line, never updated and never landed ("one nil each frame = a frozen dive"). | Yes: an error now tears the rig down once and warns once. The server's judge then puts the player back. | medium |
| 5 | SkydiveController.lua:536 | The slow test ("held up by a wall") counted while the engine paused this client for streaming | The server moves `ReplicationFocus` away from the body. If the place's StreamingIntegrityMode pauses the character (`Player.GameplayPaused`), the root stands still and 0.6 s later "land" goes out, then a "stuck" put-back. | Yes: no count while `GameplayPaused`. Whether the pause happens at all is not known (the place setting was not read). | medium |
| 6 | SkydiveCamController.lua (whole) | First person on foot: the diver is invisible and the camera cannot be turned | Roblox's TransparencyController hides your own body by ITS distance (0.5) while this camera is 15-26 studs out. In first person the mouse is locked to the centre, so the right-drag look never starts and the SWITCH button cannot be clicked. | Yes: while this camera holds, the body is shown (written only when the head is hidden, put back to Roblox's value at the release). A locked mouse (first person, shift lock, a right drag) turns this camera. | medium-high (any player zoomed all the way in) |
| 7 | SkydiveHud.lua:319, 331 | The target marker was drawn a top bar too low | `WorldToViewportPoint` pixels were used as offsets in a ScreenGui that starts under the top bar (and, on a notched phone, right of the notch). The bull's-eye marker sat 36-58 px under the bull's-eye. | Yes: converted through `GuiService:GetGuiInset()` and the gui's AbsolutePosition. | high |
| 8 | SkydiveHud.lua:198-201 | Phones: the SWITCH stood 4 px above Roblox's jump button | A thumb going for the usual bottom-right spot hits jump, which does nothing in a dive. | Yes: on touch the SWITCH covers the jump button (same centre, at least its size, re-aligned twice a second; the jump button is rebuilt on a resize). Its old spot is the fallback when no jump button is found. Keyboard / gamepad placement unchanged. | medium |
| 9 | SkydiveController.lua:576-585 | `jointsOf` used `FindFirstChild(name, true)` | That stops at the FIRST descendant with the name. A non-joint of that name (an accessory's part, a weld in the lifejacket) made it miss the real joint, which then never posed. A body still streaming in kept its missing joints for good. | Yes: all descendants are scanned (Motor6D or AnimationConstraint), never inside `SkyVest` or an Accessory, and a body with joints missing is scanned again once a second. | low-medium |
| 10 | SkydiveController.lua:389, 394 | `begin` accepted any `Skydive` value | A stale "Back" passed the test, and the rig was built then torn down in the next frame. | Yes: only Fall / Canopy. | low |
| 11 | SkydiveController.lua:780-821 | My own body was posed whenever the attribute was set, even with no rig (a `begin` that failed) | Joint Transforms fought the Humanoid's own state and animations on a body the rig was not flying. | Yes: my body is posed only while my rig exists. | low |
| 12 | SkydiveController.lua:491-544 | Nothing kept `PlatformStand` on | If another script reset it, the Humanoid would try to stand and walk a body moving at 128 studs/s. | Yes: re-asserted each frame while the rig flies (no other client or server script sets it today: grep). | low |
| 13 | SkydiveController.lua:496-504 | The dive's end said by the attribute alone was caught only by the change signal | A belt-and-braces gap. | Yes: `stepRig` also ends the rig when `Skydive` is not Fall / Canopy. | low |
| 14 | SkydiveController.lua:641-648 | The canopy lines started at the root, inside the new lifejacket's chest | Cosmetic: the lines came out of the vest's front. | Yes: they start at the UpperTorso's top corners (they ride the Waist pose), falling back to the root. | cosmetic |
| 15 | SkydiveView.lua:68, 110 | `camStep` with a nil heading or speed raised an error | The camera controller's pcall then released the camera every frame. camInfo always gives both today. | Yes, defensively (default heading -Z, speed 0). | low |
| 16 | SkydiveHud.lua:108, 159 | Strokes lighter than their fills | `C.hair` on charcoal / panel goes against the user's rule (a stroke is a darker shade of its fill). There was no `BorderStrokePosition` and no lip on the card. | Yes: darker strokes on the fill's edge (Center), and a 3 px darker lip under the pad's card (fixed size now). | rule |
| 17 | SkydiveHud.lua:375-380 | The ring count was hidden inside the quest and counted against 18 | It did not show the new rule (10 of 18). | Yes: `got / need` beside a ring glyph, always in the dive. The glyph is filled and both turn cyan at the need. | rule |
| 18 | SkydiveHud.lua:398-402 | The sentence "AUTO JUMP AT THE TOP" | It belonged to the ascent, which is gone, and it was a sentence. | Removed. | rule |
| 19 | SkydiveHud.lua:407 | Touch, first dive: the words DIVE / FLARE / TRACK were drawn round an empty middle | The player could not see what the words were around. | Yes: a stick glyph (ring + knob) in the middle. | low |
| 20 | SkydiveController.lua:212-318 | The ascent (VectorForce on `#Weight`, AlignOrientation on the chassis, a PD hold of the sprung car on a timetable) | This was the riskiest unproven part of SKYDIVE 2 (the contract's own reading). It is not a fault to fix but a part removed (section 3). | Removed | n/a |

Checked and found right (no change): ContextActionService Space / ButtonA at High+40 sinks the game's jump while diving
and is unbound at every teardown. `GetMoveVector` is the raw stick (x right, z -forward), and the controller turns it by the
camera, so W is a dive and the left side is left. `Humanoid:Move` from the ControlModule is ignored under PlatformStand.
The R15 Animate script stops its tracks in PlatformStanding, and joint Transforms are written in PreSimulation, after the
Animator (the pattern DriverPoseController / ArrestPoseController use). AnimationConstraint has `.Transform`. The joint
axes of the poses read right: a +X hip puts the leg forward, a -X knee bends it back, ±Z shoulders raise the arms out to
their own sides. The camera at RenderPriority.Camera + 2 runs after Roblox's camera (Camera) and CameraController
(Camera + 1, which does nothing on foot). OnFootController (Camera + 10) writes only the type and subject, so nothing
overwrites this camera's CFrame on foot. The ground ray excludes the character (the vest too), the cars and the local
folders. SkyRing rings are not solid (CLAUDE.md), so a ring does not end the dive. Other players' divers: no character or
root = no look, a new character = a new look, PlayerRemoving drops it. Other players' Transforms are written after their
replicated animations.

**Net, many listeners:** `Shared/Net.lua` `Net.listen` is `RemoteEvent.OnClientEvent:Connect(fn)`, so several listeners
work. SkydiveIntroController gets every "Skydive" message on its own connection, and NOTHING is forwarded from my
controller.

## 2. What changed, file by file

- **`Client/Controllers/SkydiveController.lua`** (rewritten, `--!strict` kept): the ascent taken out (below). Faults 1-14
  fixed. `begin` waits on a token (a newer "start", an "end" or a character change makes it give up). If the body is
  more than 40 studs from the server's `pos` when the rig starts, the client puts it there itself (it owns its
  character). On "intro" the pad's card, the last readout and the landing camera are cleared. "end" takes `need`.
  `view.need` comes from "start" / "end" / `Mission.Need`. camInfo is nil while `SkyIntro` is set. Shapes another builder
  may change are read with defaults (`KA.Launch.Tumble or 0.9`, `KA.Intro.Vest.Name or "SkyVest"`, `KA.Mission.Need or
  10`). The API is unchanged: `state()`, `camInfo()`, `switch()`, `buy()`.
- **`Client/Controllers/SkydiveCamController.lua`** (rewritten in place): fault 6 (first person, locked mouse). It stands
  down while `SkyIntro` is set (the film owns the camera), and a release into a film or a talk does not blend.
  `footFov` is not recorded during the film. The controller is looked up only if the module exists.
- **`Client/UI/SkydiveHud.lua`** (rewritten): faults 7, 8, 16-19. Nothing of the HUD shows while `SkyIntro`, `SkyCar` or a
  talk is on (the pad's arming ring and card too). The end readout can only show on an islet end with no car owed, which
  in the new flow is never. `ScreenInsets = CoreUISafeInsets` is set explicitly. Config reads have defaults.
- **`Shared/SkydiveView.lua`** (two hunks + the header): the "ascent" camera phase and its field-of-view term taken out
  (`camStep` returns nil for it), and fault 15. The body maths is unchanged.
- **`Client/Controllers/DriveController.lua`**: NOT changed. Its `SkyRide` hunk (SKYDIVE 2) stays as dead code, because
  `SkyRide` is never set any more. Taking it out would have been a larger edit to a file every drive runs, for nothing.
- **`Client/Controllers/RadioController.lua`**: NOT changed. The carried radio (`Music` with `Carried` in the root) is
  still picked up. If the film sets `ClientMode = "Intro"`, the radio is silent for the film (`MENU_MODES`): F's / the
  coordinator's call.
- **New check `[update 2 tree\map-expansion\tools\v3_c_check.luau`** (Lune 0.10.5 found at
  `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`; reuses `tools\v2_host.luau`):
  **640 passed, 0 failed.** What it covers:
  - A: the six files compile. This is Luau's compiler, NOT Roblox's type checker: no luau-analyze on this PC.
  - B: the camera frames each phase, "ascent" is gone, the largest one-frame camera move across fall -> canopy -> land is
    under 6 studs, a nil heading does not error, the fall never turns by itself, the player's turn is taken and the
    pitch limited, and 30 / 60 / 144 Hz settle within 0.5 stud.
  - C: 3,840 poses, every joint finite and within 200 degrees; `guess` is finite.
  - D: no ascent word in the code of the three client files; the new pieces are present; Drive / Radio are unchanged.
  - E: whole dives through the real staged `Skydive.step` at 30 / 60 / 144 Hz with the client's input shape: no NaN, the
    canopy opens by itself at the floor, and the switch's rules hold.

## 3. What was removed

From SkydiveController: `Ascent` type, `asc`, `beginAscent`, `stepAscent`, `endAscent`, the "launch" message, the ascent
branch of `camInfo`, `view.rideT` / `rideTime` / `rideFirst`, the `drive()` / `lazy()` helpers (only the ascent used
DriveController). From SkydiveView: the "ascent" phase. From SkydiveHud: the up chevron, "AUTO JUMP AT THE TOP", the
ascent's height pill. Nothing reads `SkyRide`, `SkyT0` or `SkyOff` on the client any more, apart from DriveController's
dead hunk.

## 4. My numbers and guesses

- `RIG_ACCEL = 1500` studs/s^2 (the rig's force cap per unit of body mass), `TEARDOWN_FLAT = 16`, `TEARDOWN_DOWN = 20`,
  `BEGIN_WAIT = 2.0` s, the 40-stud pivot-back threshold, the joint re-scan every 1 s, the jump-button re-align every 0.5 s.
- The canopy lines at UpperTorso (±0.42 x width, 0.48 x height).
- The stroke colours: pill (9, 11, 13) on charcoal, card (15, 17, 21) on panel, lip (11, 13, 16).
- Guess: S's server sets `Anchored = false`, puts the body at `Apex + (0, 3, 0)`, sets `Skydive = "Fall"` BEFORE firing
  "start". The client copes with any order within 2 s.
- Guess: the vest's welds and parts are not named like R15 joints (if one were, `jointsOf` now skips it anyway).
- The SWITCH keeps its words OPEN / CUT: one word each, as V2 had them. A drawn parachute glyph was not made (it is not
  seen anywhere yet, and an unseen glyph is a risk).

## 5. What only a client run can show

- Whether the body really flies on an avatar joint upgrade rig (AnimationConstraint joints). The limbs may be separate
  assemblies held by the constraints, so at 128 studs/s they may lag or sag. The rig's force carries the whole body's mass
  (the sum of all parts), but the joints' own strength is the engine's.
- Whether `Player.GameplayPaused` turns on at 2,800 with the focus moved (the place's StreamingIntegrityMode), and whether
  a paused client freezes the dive.
- The camera in first person (the body shown, the mouse turning it) and its hand-back.
- The SWITCH sitting over the jump button on an 844 x 390 and a 667 x 375 phone, and whether the game's CALL CAR button
  (left of the jump button) stays clear of it.
- The bull's-eye marker on the bull's-eye, the `7 / 10` pill, the card's lip.
- The pose angles (V2's guesses, reviewed by axis only). The canopy lines against the lifejacket.

## 6. For the others (not my files)

- **S, SkydiveService `judge`:** `(has ~= nil and has ~= st.leaving)` drops the dive as "taken" the moment the player has
  a car. The new flow puts the car on the islet AT the dive's start, so unless the judge knows that car, every dive ends
  in its first sample. (The contract says so; repeated here because the client sees exactly this as "the dive stops at once".)
- **S:** unanchor the root before (or as) "start" fires. A root still anchored 2 s after "start" = no rig (warned on the client).
- **Coordinator / the game's Hud:** during the dive the CALL CAR button (bottom right, left of the jump button) shows
  whenever the server sets `CarFar`. CharacterService refuses the press (attribute Skydive), so it is a dead button on
  screen. Not my file.
- **F:** Net gives each listener its own connection: nothing is forwarded to `SkydiveIntroController.onNet`.
- No config number needs adding. The client no longer reads `Camera.Ascent` or any `Launch` field but `Tumble` and
  `Arm.Time` (both with defaults).

## 7. Watch these first in the play test

1. The first frame after SKY DIVE: does the body move at once (not hanging at the apex)? Is "anchored" in the client log?
2. The dive keeps going while you own a car on the islet (the judge's "taken": S's).
3. Steering: W dives, S flares, A / D track, relative to where the camera looks. On a phone, the thumbstick does the same.
4. The SWITCH: Space / pad A / the round button over the jump button on a phone. OPEN, then CUT above 400, then the auto-open at 220.
5. The landing on the islet: you stand at once, no skid, you can walk to the car and ENTER works. Then nothing of the
   dive's HUD stays.
6. A diver in first person: is the body visible, and does the mouse turn the view?
7. The `7 / 10` pill and the bull's-eye marker (on the islet, not under it).
8. A second player watching: the pose, the canopy and the trails on another diver.
