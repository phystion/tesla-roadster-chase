# V3: SKYDIVE 3: skydiving back in the game, opened by a cutscene (2026-11-26)

Game: "Tesla Roadster Chase" (folder `Roadster Escape`, main Team Create place 122379697375766). Coordinator: the
skydive3 session. Three builders work from this one contract, each on its OWN files (section 6). Read the whole
contract; your own section says what you deliver.

## 1. The user's words

"add the parachutes back to the game, add a cutsecene that appears right after you accept the quest. You should have a
cutscene where the player puts on a lifejacket -> make this with closeups, then car drives on a bouncer and gets shot up
into the air, Then we see the car flying super high up in the game and then add a button to Sky dive -> player then from
a really high up position should have to go through majority of the loops to finish then at end, the player needs to
jump back in their car and then they drive as normal"

Earlier, about the skydive as it stands (SKYDIVE 2, switched off on 11-24): "for now remove skydiving which is very
broken", "the skydiving still needs lots of work". They never said what was broken. NOTHING of SKYDIVE 2 has ever been
confirmed working on a client: its controllers, camera and HUD are compiled only. Treat every existing skydive file as
unproven code.

## 2. What exists (read before writing)

- Record: `CLAUDE.md` PUBLISH STATE bullets "SKYDIVE 2 + ACTIVITIES 2", "SKYDIVE 2b", "PUBLISH PREP ... SKYDIVING IS OFF"
  (the file is 2 MB: grep for those words, read only those bullets).
- Design and report of what stands: `contracts\V2_skydive_overhaul.md`, `reports\V2.md` (paths here are under
  `[update 2 tree\map-expansion\` unless they start with `src\` or `build\`).
- Scripts (`src\`): `Shared\SkydiveConfig.lua` (every number), `Shared\Skydive.lua` (pure rules), `Shared\SkydiveView.lua`,
  `Server\Services\SkydiveService.lua`, `Client\Controllers\SkydiveController.lua`, `SkydiveCamController.lua`,
  `Client\UI\SkydiveHud.lua`; marked hunks (`SKYDIVE 2 2026-11-23`, `SKYDIVE 2b`) in VehicleService, DriveController,
  CharacterService, ChaseService, ActivityService, RadioService / RadioController, MissionService, NetDefs.
- Quest data generator `66b_quests_skydive.lua` (JETT, LEAP OF FAITH, his lines), map builder `81_skydive_launch.lua`
  (pads + rings), check `tools\v2_skydive_sim.luau` (Lune; `lune` is not on PATH: find the exe the earlier jobs used,
  e.g. `where /r C:\Users\physt lune.exe`, or say in your report that you could not run it).
- Cutscene code to build on: `src\Shared\AdminAbuse\CineRig.lua` (R15 body posed by keyframe tables through joint
  Transforms; `Rig.fromCharacter(player)`), `CineClips.lua` (how clips are written), `CineCast.lua` (`Cast.seated`: a body
  in a car seat), `CineDirector.lua` (how a film takes the camera, hides the HUD, quiets the world and puts EVERYTHING
  back in `restore()`), `CineFx.lua`, `CineAudio.lua`, `src\Shared\Cinematic.lua`, `src\Shared\Visuals.lua` (builds a car
  from a player's look), `src\Shared\WorldQuiet.lua`.
- In the place today (measured 2026-11-27 01:2xZ): `SkydiveConfig.Enabled = false`; JETT / LEAP OF FAITH out of
  `Shared.Missions` Config / Places / Cast; `Map.MXLand.Skydive2` (2 pads `Pads.Pad_airfield` / `Pad_islet`, 18 `Rings`
  models, Persistent, tag `SkyRing`) is in `ServerStorage.MXRemoved.SkydiveOff.Skydive2`. JETT's kiosk stands
  (`Map.MXLand.SkyShop.Kiosk`); JETT's spot is (2033, 4690) on Cloud Nine (street level y 420.4).
- The runway: `Map.MXLand.SkyRock.Runway.Runway` 30 x 2 x 300, top y 420.4, x 1985 .. 2015, z 5100 .. 5400; a 0.6-high
  kerb along each side at x 1985.7 / 2014.3; nothing stands on it; open air beyond z 5400.
- Streaming: the place streams 1,024 studs round `ReplicationFocus` (the body by default). The rings are Persistent models.

## 3. THE NEW FLOW (decided by the coordinator; build exactly this)

THE REAL CAR NEVER FLIES. SKYDIVE 2's ascent (the driver's client flying its own sprung car up a timetable, the server
judging it, the hand-over at the apex) is taken out: it was the riskiest unproven part. The climb is a FILM on copies;
the dive starts with the body placed at the apex.

1. **Start.** Either (a) ACCEPT at JETT: the parachute card (buys it for `Shop.Price` and starts LEAP OF FAITH) or the
   quest's own card when the parachute is owned: right after `start(player, st, qid)` succeeds, MissionService calls
   `SkydiveService:intro(player, "talk")`; or (b) a car stopped 1 s on a launch pad (the existing arming, `scanPads`;
   without a parachute the pad's card sells it first, as today): `SkydiveService:intro(player, "pad", pad)`.
2. **The intro (server).** Refusals as `blockedStart` (chase, race, tutorial, arrest, busy, a passenger in the car), but a
   car is NOT needed for "talk" (the player may stand on foot). Refused from "talk": the quest stays active, a Notice, and
   the pad still works. Else: `cut` = "full" (from talk, `profile.skydive.seen` not yet true: then it is set), "run"
   (from talk, later), "bounce" (pad 1), "jets" (pad 2); `skip` allowed for every cut but "full". Player attribute
   `SkyIntro` = `workspace:GetServerTimeNow()`. Net "Skydive" "intro" `{ cut, pad, skip, t0, apex }`. `Intro.Fade` s later
   (the client's screen is black by then): the radio is carried (`RadioService:carry`) if seated, the player unseated, the
   car despawned, the body anchored where it stands (HumanoidRootPart.Anchored; unanchored again at the dive's start or
   when the intro is called off). While `SkyIntro` is set: no chase can start, no arrest, no CALL CAR / DESPAWN / ENTER /
   EXIT, no activity arms, nothing else may move or take the player (add `SkyIntro` wherever the servers test `SkyRide`).
   ReplicationFocus: the body until the hold; from the hold on `Stream.Focus` (as a dive above `FocusBelow`).
3. **The film (client)** plays `cut` on copies and ends in THE HOLD: the film car hanging at `Launch.Apex`, the SKY DIVE
   button on screen. Lengths to the hold: `SkydiveConfig.Intro.Cuts`. The client sends "ready" when the hold begins,
   "skip" when the player skips (only shown when `skip` was true), "dive" on the button.
4. **The dive starts (server)** on "dive" when `now - t0 >= Cuts[cut] - Early` (or after an accepted "skip", not before
   `SkipAfter`), or by itself `HoldMax` s after the hold should have begun. The body is unanchored and put at
   `Launch.Apex` + (0, 3, 0), facing along `Skydive.launchDir` (toward the course), velocity `Launch.EndSpeed` flat; the
   dive state as `bail(auto)` makes it (attribute `Skydive = "Fall"`, `SkyPaint`, the profile's dive count, the first
   dive's hint), the lifejacket on (below), `SkyIntro` cleared after `Skydive` is set. Net "Skydive" "start" with
   `intro = true, auto = true`. The player's car is put on the islet (`Car.Islet`) NOW and waits (the judge must not take
   that car for "another system took the player": it is the dive's own; if it is gone at the landing it is put again).
5. **The dive** as SKYDIVE 2 (free fall steered, THE SWITCH, 18 rings that boost, the canopy by itself at 220), fixed
   where the audit finds faults. The quest needs **`Mission.Need` = 10 of the 18 rings (a majority) in one dive + the
   islet**. The course must make 10 fair: today's stacks of three were laid so that ONE ring a stack is easy (the sim's
   easy dive: 8). Re-lay the 15 fall rings as one winding line down the fall (each ring reachable from the one before by
   an average player, the boost counted) and keep three canopy rings round the islet; prove it (section S).
6. **The end.** Islet landing: as today (score, "end"), plus `enough = rings >= Need` and attribute `SkyCar = true`: the
   player now has to GET IN THEIR CAR themself (the game's own ENTER). The quest's ping points at the car. When they are
   driving their own car: `SkyCar` cleared, the lifejacket off, and with `enough` the quest clears (its pay, JETT's
   thanks as every quest). Not in the car after `Intro.CarWait` s: `SkyCar` cleared, the lifejacket off, and the quest
   clears anyway if `enough` (nobody loses a cleared dive to a missing car). Not `enough`: the quest stays, its rings
   start again (as today); the islet's pad 2 = go again (cut "jets"). Sea / ground / judge / clock: the put-back as
   today (the car at the runway's head `Car.Runway`, the player in it, 220 studs before pad 1).
7. **Then they drive as normal:** after the end NO skydive attribute is left (`Skydive`, `SkyPaint`, `SkyIntro`, `SkyCar`,
   `SkyRide`, `SkyPad`, `SkyArm`, `SkyT0`, `SkyOff`), ReplicationFocus is the body, the root is not anchored, the radio is
   the car's again, the camera and HUD are the game's, no `SkyVest` on the body. A leave, a death or a reset at ANY point
   (film, hold, dive, waiting for the car) leaves nothing behind either.

Numbers that are fixed: everything in the staged `SkydiveConfig.lua` block `SKYDIVE 3 2026-11-26` (read it), `Shop.Price`
25,000, the quest's pay ($9,000 / repeat 25 %).

### The props (Toolbox, loaded and scanned by the coordinator: ZERO scripts in the loaded models)
- `ServerStorage.ToolboxProps.SkyIntake.Bouncer` (asset 10563852073): an inflatable bouncy castle. ONE MeshPart
  `Meshes/HIELERA` 37.95 x 18.42 x 26.64 (CollisionFidelity Box, CanCollide false, textured) + 14 unseen collision
  parts. In the MESH's own frame: the netted bounce room is at +X (pillars 18 tall at x -2.4 and 15.9), the slide in the
  middle, the BLUE LANDING MAT at the -X end (about x -19 .. -12, z -13 .. 9), the base slab's top 4.06 over the mesh's
  bottom everywhere. Thumbnail seen by the coordinator: green / yellow / red castle, blue mat.
- `ServerStorage.ToolboxProps.SkyIntake.LifeJacket` (asset 78161964260268): a Model of three anchored MeshParts (red
  SmoothPlastic body 2.12 x 2.10 x 1.16, navy Fabric 2.16 x 1.39 x 1.24, black straps 1.46 x 1.31 x 0.54): an R15 torso's
  size, the arm holes at the top. Which way its front faces is NOT measured: the builder measures it (the strap buckle
  / the open V is the front) and writes the fitting frame once, in one place.
- Use these. Do not build either from parts, do not load anything else from the Toolbox (you cannot scan it), add no
  decoration nobody asked for. Sounds: the game's own (`Race\FeatureConfig.Effects.Sounds`, CineAudio's, PropConfig's):
  no new asset ids.

## 4. The interface between the three builders (do not change it; ask in your report if it does not fit)

Net "Skydive" server -> client (the one player):
- `"intro", { cut: "full"|"run"|"bounce"|"jets", pad: number?, skip: boolean, t0: number (server time), apex: Vector3 }`
- `"introEnd", { why: string }`: the intro was called off before a dive: the client restores everything at once.
- `"start", { pos, vel, look, hint, total, auto, intro: boolean? }`: the dive began (as today + `intro`).
- `"ring"`, `"end"` as today; `"end"` (result "islet") adds `need: number, enough: boolean`.
Net "Skydive" client -> server (one string, as today's "open" / "cut" / "land" / "buy"): `"ready"`, `"skip"`, `"dive"`.
Player attributes (server-set, replicated): `SkyIntro: number?`, `Skydive: "Fall"|"Canopy"|"Back"?`, `SkyCar: boolean?`,
`SkyPaint`, `SkyPad` / `SkyArm` (the pad's arming ring, as today). `SkyRide` / `SkyT0` / `SkyOff` are never set any more.
Instances: `ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket` (a Model, PrimaryPart = the red body, pivot = the
fitting frame: `vest:PivotTo(upperTorso.CFrame)` puts it on an R15 body of scale 1; scale it by the torso's size / (2, 2,
1) for other bodies); `workspace.Map.MXLand.Skydive2.Bouncer` (Model, Persistent, PrimaryPart = the mesh, attribute
`Bouncer = true`; pivot = the footprint's centre on the runway's top, +Z of the pivot = toward the runway's end);
`SkyVest` = the vest Model inside a character (welded to UpperTorso, Massless, no collisions, no query).
Who writes what on the client during the hand-over: on "start" with `intro = true` the film controller gives the camera
back IN THAT FRAME (type, subject, FOV, every hidden thing shown again; a hard cut) and lets its car copy fly on 1 s then
removes it; SkydiveController / SkydiveCamController then run exactly as for any dive.

## 5. Standing rules (the user's)

- Work ONLY in the stage `fixes\stage_skydive3\` (`src\` = the files as you change them, already copied there from
  today's `src\`; `pre\src\` = today's files, never edit; `build\` = the two builders' copies). Never write into the
  project's `src\`, never touch Studio (no MCP writes, no play test: the coordinator pushes and tests), never publish.
  Other sessions change `src\` meanwhile: do not copy fresh files over the stage; if you need a file that is not in the
  stage, copy it into BOTH `pre\src\` and `src\` and say so in your report.
- Change existing game scripts by small hunks marked `SKYDIVE 3 2026-11-26`; the skydive's own files may be rewritten.
  `--!strict` stays where it is. No new remote: the "Skydive" event carries everything (NetDefs: comments + nothing else
  unless a rate must change).
- Never auto-move the player's camera outside the film (the dive camera frames, it never turns toward targets).
- Players never see a "soon" card, a placeholder or an internal error text; failures are logged with `warn`.
- UI: minimal text, icons / glyphs over words; a fill reaches under its stroke (`BorderStrokePosition.Center`); a
  stroke is a darker shade of its own fill; depth on cards (a darker lip, a soft shadow), none needed on a plain action
  button; an X or + is drawn from centred bars; phones: everything inside the safe area, clear of Roblox's jump button
  and the game's HUD columns, sized for real phone resolutions (e.g. 844 x 390, 667 x 375) not a scaled Studio window.
  Emoji never appear in code.
- A cutscene tells ONE event with cause and effect: every shot has one job, the subject is in every outside shot and
  big enough to read, screen direction is kept, what one shot starts the next sees through. A pose jump at a cut reads
  as a flicker: for every cut where the same body is on screen, the outgoing clip settles into the incoming clip's
  first pose (check hands and head by forward kinematics; over about 0.1 stud between similar angles is a fault). A prop
  appears from where it would really come. A player's own avatar stays whole (hats, hair): fit, never hide.
- Optimise: few parts, no shadows on small things, `CanTouch` / `CanQuery` off on scenery, nothing per frame that can be
  per change.
- Your report (`reports\V3_<S|F|C>.md`): what you changed file by file, what you could NOT verify, every guess and
  every number that is yours, faults you found and did not fix. Plain statements; no "should work".

## 6. The three jobs

### S: server, rules, data, map builders (files: `Shared\SkydiveConfig.lua`, `Shared\Skydive.lua`, `Shared\NetDefs.lua`,
`Server\Services\SkydiveService.lua`, `MissionService.lua`, `CharacterService.lua`, `ChaseService.lua`,
`ActivityService.lua`, `VehicleService.lua`, `RadioService.lua`, `Shared\Missions\*` ONLY through the generator
`build\66b_quests_skydive.lua`, `build\81_skydive_launch.lua`, a new `tools\v3_skydive_sim.luau`)
1. SkydiveService: the intro state machine of section 3 (its public `intro`), the dive's start without a car, the islet
   car at the dive's start, `SkyCar` and the wait for the car, the lifejacket on / off on the real body, the clean-up of
   section 3.7 at every exit; take the ride out (`launch` / `judgeRide` / `rides` / `SkyRide`); keep the old way in
   (EXIT in the jump zone, `scanEdge`) working as it is. Audit the whole file while you are in it (the judge, the
   put-back, `drop`, the streaming focus, a death mid-dive, a second start while one is ending) and fix what is wrong.
2. MissionService: the intro after the accept (both paths); the last step (the quest clears when the player drives
   their car after an `enough` landing: `skydiveEvent` gets a kind for it; the ping at the car meanwhile; the quest's
   ping before a dive = pad 1); the goal 10.
3. The other services: `SkyIntro` beside every `SkyRide` test that guards the player (chase start, arrest if any, CALL
   CAR / DESPAWN / EXIT / ENTER, activities).
4. `66b_quests_skydive.lua`: `need = 10`; JETT's lines for the new flow, 4 .. 16 words each, only JETT talks, never
   "Tesla" or a brand: the accept now sends you up at once ("Vest on. My bouncer does the rest." style); "ten of my
   rings"; the done line. `SkydiveConfig.Shop` lines as needed.
5. `81_skydive_launch.lua`: pad 1 at its new place; THE BOUNCER (a clone of the intake model, placed by
   `SkydiveConfig.Intro.Bouncer`: across the runway's end, the mat toward -Z, sunk `Sink`; its unseen collision parts
   stay solid so a car cannot drive through it or off the runway's end through it; Persistent; no light); the rings
   re-laid from `Skydive.rings()`; `ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket` made from the intake model with
   its fitting frame measured (the vest's own geometry: open top = up, the opening / buckle = front); "undo" takes all
   of it back; "check" covers each. It runs on the folder as it is in `ServerStorage.MXRemoved.SkydiveOff` OR under
   `Map.MXLand` (the coordinator moves it back first: say which you assume).
6. The course and the proof: `tools\v3_skydive_sim.luau` (from v2's, on the staged modules): the new start, the
   intro's refusals and timings, every clean-up path, and THE RINGS: three autopilots through the real `Skydive.step`
   (steer at the next ring: perfect; average = 0.35 s late and 70 % stick; sloppy = 0.6 s late, 50 % stick, misses its
   first ring) must pass >= 16, >= 13, >= 10 of 18 and land on the islet. Report the counts.

### F: the film (files: NEW `Shared\SkydiveIntro.lua`, NEW `Client\Controllers\SkydiveIntroController.lua`, clips in a NEW
`Shared\SkydiveIntroClips.lua` if you want them apart; a storyboard picture `reports\V3_storyboard.png`)
The story, one event: GEARED UP -> RUN -> BOUNCED -> UP THERE -> (the player's press) OUT.
- A. THE LIFEJACKET (cut "full" only, about 6 s, CLOSE-UPS, at the place the player stands when they accept: beside
  JETT's kiosk on Cloud Nine; the copy of the player's own avatar, everything they wear kept):
  A1 the red vest lying on the copy's car (bonnet or roof edge), the copy's hand comes in and lifts it;
  A2 chest-up from the front: arms through, the vest settles on the shoulders;
  A3 very close on the waist: both hands pull the black strap tight, a click, a tug;
  A4 head and shoulders: a nod, the turn toward the car door.
- B. THE RUN (cuts "full" and "run"): low, tracking beside the car (the copy at the wheel, vest on) as it speeds down
  the runway; the bouncer grows in the frame ahead.
- C. THE BOUNCE (cuts "full", "run", "bounce"): side-on at the runway's end: the car mounts the blue mat, the whole
  castle squashes (`Bouncer.Squash`, a local change to the map's own mesh, put back after), springs back past its size,
  the car is thrown straight up; the camera tilts after it. For "bounce" the car starts on pad 1 (where the real car
  stood) and rolls the 20 studs onto the mat. C2 (cut "jets"): on the islet's pad the car's jets light, it lifts off.
- D. THE SKY (every cut): D1 from above and behind the rising car, Cloud Nine's rock falling away under it (height you
  can read); D2 the car slows, hangs on its jets at `Launch.Apex`, the camera settles behind and above it looking down
  past it at the rings and the sea = THE HOLD: a gentle loop (sway, jets, a slow drift of the camera) for as long as it
  takes, the SKY DIVE button up (one big button low in the middle; the words SKY DIVE are the user's own; the key /
  button glyph for the device beside it: Space, gamepad A, tap), SKIP as a small corner control (two chevrons) when
  allowed. Keep the car big in the frame: a high drone shot where the car is a dot is a known complaint.
- The film is a pure function of time since its first frame on the client's own clock (as CineDirector's), shot on the
  REAL map with copies (the car from the player's look through `Visuals`, the body through `CineRig` / `CineCast`); the
  real body is hidden locally for the film. Black bars, the HUD hidden, the world quieted as CineDirector does; ONE
  `restore()` that puts every single thing back and runs whatever happens (the dive's start, "introEnd", the character
  gone, an error in a frame). Never leave the camera Scriptable.
- The ground far below the apex is beyond streaming until the server moves the focus at the hold: the sky shots must
  read without it (the car, the sky, clouds if the game draws them, the rock).
- Low-end: no DepthOfField dependence; nothing heavier than CineDirector's own films.
- Checks you can do without Studio: every cut's shots add up to `Intro.Cuts[cut]`; FK continuity at every cut with the
  body on screen; the car's path is continuous within a shot; the camera never looks through the car or the castle.
  Say plainly what only a run on a client can show.

### C: the dive on the client (files: `Client\Controllers\SkydiveController.lua`, `SkydiveCamController.lua`,
`Client\UI\SkydiveHud.lua`, `Shared\SkydiveView.lua`, `Client\Controllers\DriveController.lua`, `RadioController.lua`)
1. AUDIT, line by line, as code nobody has ever seen run: the dive's start (`begin`), the rig each frame, the input per
   device (keyboard, touch thumbstick, gamepad), THE SWITCH, the camera per phase and its release, the HUD on phones,
   the landing and `teardown`, a ring's boost, other players' divers, a death / reset / leave mid-dive, the put-back's
   fade. Find the faults a player would have called "very broken" and fix them. Write each fault found in the report
   with file:line, whether fixed, and how sure you are it is a fault.
2. Take the ascent out of the client (the car never flies: `beginAscent` / `stepAscent`, the "launch" message, the
   ascent camera phase and HUD height during it; DriveController's `SkyRide` hunk may stay as dead code or go: your
   call, said in the report).
3. The HUD for the new rule: the ring count against the need (`7 / 10`, a ring glyph, never a sentence), filled when
   reached; after an islet landing while `SkyCar` is set the dive HUD is gone and nothing of yours stays on screen; the
   pad's arming ring and the parachute's price card stay (the Robux icon is not involved: it is cash).
4. The lifejacket is the server's (a `SkyVest` Model in the character): make sure the procedural body animation and
   the canopy's lines do not fight it.
5. The dive starts from the film's hold now: on "start" the body is already in free fall at the apex; nothing of the
   film is yours.
