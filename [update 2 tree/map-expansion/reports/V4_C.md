# V4 builder C: the sky stage on the client, the client-drawn rings, the HUD, the film's sky (2026-11-27)

Contract: `contracts\V4_skydive_high_varied.md` section 6 "C" (sections 2 to 4 bind). Stage: `fixes\stage_skydive4\src\`. No
Studio, no MCP tool, no play test. Only my files were written. `pre\src\` untouched. S's two files were read, not edited.

## 1. Files, one by one

| File | Bytes | What changed |
|---|---|---|
| `Client\Controllers\SkydiveSkyController.lua` | 24,978 | **NEW**: the whole sky stage (section 2). Collected by `Client\Bootstrap.lua` like every controller. |
| `Shared\SkydiveView.lua` | 31,383 | The camera and body maths are unchanged. **Added** a pure sky-stage section: `sky()` (Sky with every default), `whiteness`, `mist`, `deckCell` / `deckLayout`, `ringList` (reads both ring shapes), `ringCF` (S's when there is one), `ringPlan`, `nextRing`, `skyPath`, `airCell` / `airClouds`, `puffCell` / `deckPuffs`, `edgeMark`, `kindColor`. |
| `Client\Controllers\SkydiveController.lua` | 38,592 | Hunks marked `SKYDIVE 4`. `view.passed` (the ring indices from Net "ring" `{ index }`, cleared on "start" before the rig waits), `view.passedN`, `view.locked` (free fall above `Canopy.OpenMaxY`). The flight is unchanged. |
| `Client\UI\SkydiveHud.lua` | 31,329 | The next-ring edge marker, the padlock, and the islet marker hidden in the sky stage (section 4). |
| `Shared\SkydiveIntro.lua` | 46,674 | The sky shots only (section 5). Cut lengths are untouched. |
| `Client\Controllers\SkydiveIntroController.lua` | 56,182 | Three hunks. `LEAVE_GUIS` gains `SkyStageWhite`. `ctx.rings` gets the first sky ring, for the hold's aim. `finish()` gains a `try("sky")` step that calls `SkydiveSkyController.sync()`. |
| `Client\Controllers\SkydiveCamController.lua`, `Shared\SkydiveIntroClips.lua` | | Unchanged. The camera already reads `Fall.Down × DiveMul` from the config. |
| `checks\v4_c_check.luau`, `checks\v4_host.luau`, `checks\v4_intro_check.luau` | | The carried-over checks (section 7). |

Untouched by any of my code: `ReplicationFocus` (the check greps every client file), the body's anchoring, and the SKYDIVE 3 hand-over. On "start", `finish("start", true)` still gives the camera back in that frame.

## 2. The sky stage (`SkydiveSkyController`)

**When it is on:** the player's own attribute `Skydive` is Fall / Canopy, or `SkyIntro` is set, **and** the camera is above `Sky.Band.bottom` (minus 10). It is read every frame at `RenderPriority.Camera + 30`, after the film's Camera + 25 and the dive camera's + 2, so it sees the frame's final camera.

**When it goes off:** at every end of the dive, when the film is called off, and under the band. Off means:
- the world folder is parented out of the workspace;
- the white-out is disabled;
- the sky rings are released.

`sync()` from the film's `finish()` does the same at once if neither attribute is set. After 5 errored frames the stage stays off for the session, with one warning.

**What it is made of:**
- **Deck:** 3 × 3 opaque white tiles, each a 2,000-stud Part, SmoothPlastic, colour (236, 241, 247), 8 thick, top at `DeckY`. A SpecialMesh (Brick) draws each tile 35 times bigger, 70,000 across, so the deck is 210,000 across.
- **Deck steps:** whole tiles only. The camera is always over the middle tile, so the nearest edge is at least 70,000 away. From the stage's top (7,000 over the deck) that edge sits 5.7° under the horizon, inside the Atmosphere's haze.
- **When the deck shows:** only while the camera is above `DeckY`. From under the band the ground stage is all there is.
- **Air clouds:** 24 at most, pooled clones of `SkyProps.Cloud`.
  - They sit in seeded world cells of 380 studs within `CloudReach` 900 across and 630 up and down. A cell holds a cloud with a 0.34 chance, 140 to 420 across.
  - They stay between `DeckY + 260` and `Top`.
  - None is within `CloudClear` 140 + its own radius of the course line. The course line runs from the apex through each sky ring to the next one, with both lines of the fork, plus a mover's amplitude, plus the film's two climbs.
  - None is within its radius + the ring's reach + a mover's amplitude + 60 of any sky ring.
  - They are fixed in the world, so the diver falls past them. The list is read again only when the camera crosses a cell.
- **Deck puffs:** 12 at most, clones of the same model. Seeded 650-stud squares within 2,600, 320 to 900 across, lying in the deck (centre 6 % of their size under it).
- **White-out:** one full-screen frame in ScreenGui `SkyStageWhite` (DisplayOrder 5, under every HUD; IgnoreGuiInset; ScreenInsets None).
  - Opacity = `whiteness(camera Y)`: smoothstep, 0 at `Band.top` / `Band.bottom`, full at `DeckY`, in both directions.
  - It takes the larger of that and a cloud's `mist`. A camera inside a cloud's radius goes white up to 0.85, read 20 times a second. That hides the camera passing through a cloud mesh.
- **Sky rings:** `ringPlan` picks the unpassed rings of stage "sky" from the reference height down `Rings.DrawAhead` (2,200). It keeps a ring the diver is just going through (above them by less than r + 40), nearest first, capped by the budget.
  - The reference height is the diver's body in a dive, and `Launch.Apex.Y` in the film, with nothing passed.
  - Each ring is a pooled clone of `SkyProps.Ring`, sized with `ScaleTo(r / 32)` and coloured on its `Tint` parts with `Rings.Kinds[kind].color`.
  - A mover is placed every frame by `Skydive.ringCF(ring, workspace:GetServerTimeNow())`, which is S's function.
  - A passed ring fades over 0.35 s (LocalTransparencyModifier) and its slot is freed. The burst is the existing one, at the body.
- **Map rings:** a passed ground ring (the map's `RingNN`) is dimmed to 0.7 on this client. All of them come back at the next dive's start and when the dive ends. The contract says they "fade as today", but no client code faded them today, so this is new.
- **Shared settings:** everything is anchored, with `CanCollide` / `CanQuery` / `CanTouch` off and `CastShadow` false. There is no light, sound or script. A clone is stripped of scripts, lights, sounds and emitters.

**Parts in view (budget `Sky.Budget` 160):** deck 9 + air clouds 24 + puffs 12 (one part each, if S's Cloud is one part, as the contract says) + rings × parts-per-ring.
- The ring cap is computed at build time from the real template's part count: `floor((160 − 9 − 36 × cloudParts) / ringParts)`, clamped to 1 .. `DrawMax`. With 12-part rings that gives **9 rings, 153 parts**.
- Flown over S's real course: **at most 153 in view, 9 rings drawn at once at most**.

**Per-frame work while it is on:**
- 2 attribute reads and the camera position.
- Integer comparisons: deck cell (2), puff cell (2), air cell (3), ring key (4).
- One `BulkMoveTo` of the movers only: at most 4 rings × 12 parts = 48 CFrames.
- LocalTransparencyModifier writes on a fading ring, for 0.35 s.
- A mist test, 20 times a second, over at most 36 clouds.
- One transparency write when the white changes by more than 0.004.

**Work only on a change** (counts from a whole sky stage flown on S's course, 49 s):

| What changes | What runs | How often in one dive |
|---|---|---|
| A new deck tile | 9 tiles moved by one `BulkMoveTo` | 1 |
| A new puff square | Up to 12 clouds re-fitted | about 12 |
| A new air cell | 245 seeded cells hashed, then re-fitted (`ScaleTo` + `PivotTo` on new clouds only) | 34 |
| Height moves 40 studs, or a ring is passed | 45 rows filtered, ≤ 10 sorted, new rings placed | about 190 (every ~15 frames; cheap) |

**While it is off:** 2 attribute reads. Nothing is created per frame: the pools are made once, the first time the stage comes on (`build()`), and kept.

## 3. The HUD (`SkydiveHud`)

- **The count:** `got / need` beside the ring glyph, as before. `need` comes from "start" (S sends 23).
- **Next-ring marker:** shown only while that ring is off screen; nothing when it is on screen. The camera is never turned.
  - `nextRing` is re-chosen 5 times a second: of the rings not passed and not above the diver by more than half their radius, the one with the least (height to go + 0.35 × the distance across). In the fork that is the line under the diver.
  - Its screen point is computed every frame, at its `ringCF` position for a mover.
  - It sits on the inset edge (`edgeMark`, the same pad and bottom pad as the islet marker), mirrored when behind the camera.
  - It is a ring glyph in the kind's colour with a darker ring as its outline, plus a chevron arrow beside it pointing at the ring (bars with a darker stroke). There is no text.
- **The switch locked:** above `Canopy.OpenMaxY` in free fall (`view.locked`) the button is "disabled" and a padlock replaces OPEN.
  - The padlock is built from frames: a shackle (a rounded frame's stroke) half hidden by the body (a rounded frame) with a keyhole dot.
  - It carries the `Icon` / `IconStroke` attributes, so the button's style dims it.
- **The islet marker:** not shown while the diver is above `Band.bottom`, because the islet is under the deck. It is the same as before below that.
- **Height and phones:** height in metres (2.5 studs) as before. Phones are as SKYDIVE 3 left them.

## 4. The film's sky (`SkydiveIntro` + controller)

**Cuts:** the lengths are unchanged. The check gives 17 / 9 / 7 / 6, with D1 2.4 s and D2 2.0 s in every cut. The apex is the server's `apex` (S's `Launch.Apex` (2650, 10000, 3900)).

**D1 goes through the deck:**
- The sky curve is the old Hermite run on a time warp (`warpS`). The car passes the deck at 58 % of D1 and spends exactly 0.40 s in the band, at about 1,000 studs/s, so the white reads as a cloud rather than a flicker.
- At D1's start it keeps the throw's speed (checked). The climb never dips and the pace has no step.
- Peak speed is 3,740 studs/s (4,345 in "jets").
- 0.12 s after the deck the lens lifts its aim over the car, to `(0, −4, −26)` in the hold frame. D1 ends looking 21° down with the frame's top 14° over the horizon: open sky over the cloud sea, and the car still in frame.

**The climb's end comes up from behind the hold:**
- It moves up and 0.35 forward along the dive's way (`N.ApproachLean`, tangent `ApproachK` 0.5 × the climb's length). The warp's pace is 0 at the apex, so the car still stops there.
- **This was a fault I found against S's course:** in cut "jets" (the islet's pad lies AHEAD of the apex) the old straight climb flew the car through ring 1, within 1 stud of its tube. Now every cut clears every sky ring by more than 12.2 studs.

**D2 and the hold look at `plan.holdAt`:** `Cam.Hold.at` turned toward the first sky ring. That is S's ring 1 at y 9,700, radius 50, 300 under the apex, 60 studs ahead of it. The turn is the least that brings the ring inside 0.8 of the frame, and never so far that a corner of the car's box leaves it.
- Result: aim (0.38, −14.42, −5.49) instead of (0, −12, −8).
- The ring sits at 77 % of the half-height under the frame's middle, and the car is whole in the frame at 50 % of its height.

**Other film behaviour:**
- The scenery is on whenever the film's camera is above `Band.bottom`. The film leaves `SkyStageWhite` enabled while it hides the other GUIs. DisplayOrder 5 is under the film's bars (96).
- The car copy's linger after the press is as before.
- The hand-over is as before. The sky stage stays on through it because `Skydive` = Fall is set and the body is at 10,003.

## 5. Config fields I read: S's, and the ones I added (please put them in `SkydiveConfig.Sky`)

**Read from S's config, all present in S's staged file:**
- `Sky.DeckY / Band / Top / DeckSize / DeckTile / Clouds / CloudReach`
- `Rings.Kinds[k].color`, `Rings.DrawAhead`, `Rings.DrawMax`, `Rings.Slack`
- `Canopy.OpenMaxY`, `Launch.Apex`, `Launch.Pads`, `Intro.Bouncer.Mat`, `Mission.Need`

**Read from `Skydive`:** `rings()`, `ringCF`, `ringReach(ring)`. Every read has a default. S's `rings()` gives `stage`; for a new-shape row without one, I derive it from the height.

**Mine (the defaults are in `SkydiveView`'s `SKY_DEFAULT`; S can add them at merge with these values):**
- `DeckGrid = 3`
- `DeckFar = 30`: the deck reaches at least 30 × (Top − DeckY) across.
  - **S's `DeckSize = 16000` is too small for a camera 7,000 over the deck: its edge would sit 41° under the horizon. My code uses `max(DeckSize, DeckFar × (Top − DeckY))` = 210,000.**
  - Setting `DeckSize = 210000` would make the number say what is drawn.
- `DeckThick = 8`
- Air clouds: `CloudCell = 380`, `CloudShare = 0.34`, `CloudSize = { 140, 420 }`, `CloudFloor = 260`
- Deck puffs: `PuffShare = 1/3`, `PuffCell = 650`, `PuffReach = 2600`, `PuffSize = { 320, 900 }`, `PuffChance = 0.5`
- Clearances: `CloudClear = 140`, `RingClear = 60`
- `Mist = 0.85`, `Budget = 160`, `Seed = 20261127`

**From the film (`SkydiveIntro.N`):** `DeckShare = 0.58`, `DeckTime = 0.4`, `ApproachLean = 0.35`, `ApproachK = 0.5`.

**Assumed of S's assets:** `SkyProps.Ring` is radius 32 at scale 1, pivot = the ring's frame, about 12 parts (the real count sets the cap). `SkyProps.Cloud` is one part. If either is missing, a plain stand-in is drawn (12 tinted segments; a flattened sphere mesh) with one warning.

## 6. My numbers and guesses

- The numbers in section 5, plus these UI and timing values:
  - `FADE 0.35`, `RING_STEP 40`, mist at 20 Hz
  - `MAP_DIM 0.7`
  - the deck's colour (236, 241, 247) and the white (246, 249, 252)
  - the marker's 26-px ring and 24-px chevron, and the padlock at 0.4 of the switch
  - the next-ring score (height + 0.35 × the distance across)
  - the film's `after` aim and `upDelay` / `upTime` 0.12 / 0.6
- **Guess:** a SpecialMesh's scale is counted in Roblox's culling and draw distance, so the scaled tiles are not culled when their 2,000-stud parts are off screen. If they are, set `DeckGrid` to 11 and DeckSize to 22,000. The tiles are then real-size parts, 121 of them: the budget then has to drop clouds (`Clouds` lower) and the edge comes nearer.
- **Guess:** the game's Atmosphere (density 0.2 .. 0.33 in every DayNight look) hazes the deck's far part and the sky under the horizon into one colour, so its edge does not read.
- **Guess:** a 70,000-stud quad is within Roblox's far clipping. If the engine clips nearer, a curved edge of the deck shows; only a client run shows this.
- **Guess:** S's "ring" message still carries `index` (the position in `Skydive.rings()`), as SKYDIVE 3's does. `view.passed` and the sky ring's fade key on it.

## 7. Checks: what ran, against what

**Lune 0.10.5:**
- `checks\v4_c_check.luau`: **4,704 passed, 0 failed.**
- `checks\v4_intro_check.luau`: **183 passed, 0 failed.**

**Against S's REAL staged files:**
- S's `SkydiveConfig.lua` landed first. S's `Skydive.lua` (32,300 bytes, with `rings()` of the new shape, `ringCF`, `ringReach(ring)`) landed while I worked, and both checks' last runs read it.
- The C check:
  - A compiles all 8 of my files (a syntax check, not Roblox's type checker).
  - E runs whole dives through S's real `Skydive.step` from y 10,000: about 65 s at 60 Hz, no NaN.
  - H runs S's 45 rings (36 in the sky; per kind: big 4, slalom 6, chain 6, gap 2, gate 5, easy 5, hard 4, mover 4): no cloud through any of them.
  - I runs S's course data, flown through the sky stage by a test autopilot: no cloud near the course or a ring, at most 153 parts in view, 24 sky rings passed.
- The film check's I section uses S's real first sky ring for the hold's aim and all 36 for the "never through a ring" test.

**Against stand-ins:**
- C check F and G use a test course of my own in SKYDIVE 4's shape (A .. I, a fork, movers). F and G cover:
  - the plan, the next ring, the fork's path, seeded clouds, puffs, edge markers;
  - the mover fallback when there is no `Skydive.ringCF`;
  - an old-shape ring list.
- The C check's I section reads S's config rows through a stand-in `rings()`; it was written before S's `Skydive.lua` landed and is kept.
- Not offline: the `SkyProps` templates (they exist only in the place) and every Instance-side line of `SkydiveSkyController` / the HUD. Those are read, not run.

**Carried over:**
- V3's camera, pose, code-reading and dive sections.
- The whole V3 film check (sums, path continuity, lens, FK at cuts, vest, castle, hold, sound), now with SKYDIVE 4's apex.
- The new D code checks:
  - no `ReplicationFocus` in any of my files;
  - the sky stage never touches the character;
  - no `Instance.new` / `:Clone(` / `:Destroy(` / `ScaleTo(` / `GetDescendants` inside its `frame()`;
  - `BulkMoveTo` is used; shadows, collision, query and touch are off; no light is created;
  - the white-out's DisplayOrder is 5; the film leaves it on and calls `sync`;
  - the HUD has the lock and the marker; no emoji.

## 8. What only a client run can show

- Whether the deck reads as a cloud sea: its far edge and haze from the top, the SpecialMesh tiles' culling and far clip, and the look at night (it goes dark with the light).
- The cloud model's look, scaled 140 .. 900 across, and the puffs half-sunk in the deck. Whether the mist hides a camera passing through a cloud mesh.
- The white-out's 2 to 3 s in a dive, and its 0.4 s in the film: does it read as a cloud? Its colour against the deck.
- The sky rings' colours and size at 2,200 studs, and the movers' smoothness. Whether the server's judge agrees with where a moving ring is drawn: same function and clock, but `GetServerTimeNow` drift.
- The next-ring marker and padlock on phones (844 × 390, 667 × 375). Whether the marker meets the switch or the controls.
- The film:
  - D1 at 3,000+ studs/s (the car copy's jets and boost FX at that speed);
  - the deck appearing as the camera passes it;
  - whether ring 1 near the frame's bottom in the hold reads as "the rings under the car".
- Frame time on a low-end phone with 153 parts above the deck.

## 9. Watch these first

1. From the hold and the first second of the dive: the deck. Is there an edge, a seam, or a missing tile when you look at the horizon (the SpecialMesh culling guess)?
2. Falling through `DeckY`: the screen goes white smoothly and comes back with the map below. No frame shows the ground through a hole or the deck from under it.
3. The sky rings: there, tinted per kind, and gone with a fade when passed. The movers move and count where they are drawn.
4. The edge marker: it points at the next ring only while that ring is off screen. In the fork it points to the line you are on.
5. The switch above y 1,400 (560 m on the height pill): dimmed with the padlock; it turns to OPEN under it.
6. The film, D1: ground, then a white moment, then the cloud sea with sky above. D2 and the hold: the car big, ring 1 visible low in the frame.
7. After a sea or islet landing, a reset, or the film called off: nothing of the sky stage stays (no white, no deck, no clouds).
