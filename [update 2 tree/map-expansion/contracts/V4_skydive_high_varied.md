# V4: SKYDIVE 4: way higher, a sky-only first stage, a varied ring course, wider steering (2026-11-27)

Game: "Tesla Roadster Chase" (folder `Roadster Escape`). Coordinator: the skydive3 session. Two builders (S and C) work
from this contract, each on its OWN files (section 6). It builds on SKYDIVE 3, which is in the place since today: read
the top bullet of the PUBLISH STATE list in `CLAUDE.md` ("SKYDIVE 3"; the file is 2 MB: grep, read that bullet only)
and `contracts\V3_skydive_intro.md` (sections 3 to 5 still bind you unless this contract changes them).

## 1. The user's words (after seeing SKYDIVE 3's course)

"make the skydiive way higher up and rings way more variesd"
"theres no way you thin k thats varied, and high up"
"also make it so the player can go furthur left and right, they need to like skydivie in a place at first where they
cant even see the ground and they are just floating in the air -> make it optimized for all dervices though we could
make it so its a separate world and then eventually go to ground"

They are right about what stands: the dive starts at y 2,800 (SKYDIVE 2's height) and the course is 15 identical flat
rings of radius 32 on one even spiral (each 140 lower, 40 on, 12 degrees left) plus three canopy rings.

## 2. What the coordinator decided (build exactly this; the numbers marked "tune" are yours within the stated range)

1. **HEIGHT: the dive starts at y 10,000** (`Launch.Apex` = (2650, 10000, 3900); was 2,800). Nothing of the map limits
   it: `WorldMax` y 960 is for cars and the diver has none; up there nothing is streamed or drawn (good for phones);
   floats are exact enough. What limits it is time, so the fall is faster (3).
2. **TWO STAGES IN ONE AIR COLUMN, NO TELEPORT, NO SECOND PLACE.** THE SKY STAGE from 10,000 down to THE CLOUD DECK at
   `Sky.DeckY` = 3,400: only sky, clouds and rings; the ground cannot be seen (it is under an opaque cloud floor the
   diver's own client draws, and it is not streamed up there anyway). Falling through the deck the screen goes white
   for a moment (`Sky.Band`: from DeckY + 220 down to DeckY - 180); under it THE GROUND STAGE: the map below, the
   islet, the canopy, the landing, as SKYDIVE 3. Why not a far-off stage with a teleport: a teleport is a physics and
   judge discontinuity and a streaming hitch for nothing; one column needs neither, and the deck does the hiding.
3. **FASTER, WIDER STEERING** (`Fall`): Down 80 -> 110, DiveMul 1.6 (176 diving), FlareMul 0.5 (55), **Track 80 -> 150,
   Forward 80 -> 150**, Back 25 -> 60 (tune each within 15 %, keep Track and Forward >= 140). The judge's caps follow
   the config. The course is laid wide enough to need it: swings of several hundred studs.
4. **THE PARACHUTE OPENS ONLY UNDER `Canopy.OpenMaxY` = 1,400** (above it THE SWITCH is locked: a canopy from 10,000
   would hang for twenty minutes). It still opens by itself at 220. `Judge.MaxTime` fits the new fall.
5. **THE COURSE: about 44 rings in NINE SECTIONS that each play differently**, every section its own ring KIND with
   its own colour so a player reads what is coming. From the top (heights approximate; lay them exactly):
   - A WARM-UP (9,700 .. 9,100): 4 BIG flat rings (radius about 50), straight down, wide apart: nobody misses.
   - B SLALOM (8,900 .. 7,500): 6 flat rings (radius about 30) swinging hard left and right in turn, 250 .. 450 across
     each time: full track needed.
   - C CHAIN (7,300 .. 6,900): 6 SMALL rings (radius about 20) in a tight column 70 .. 90 apart: hold still, fast.
   - D THE LONG GAP (6,800 -> 6,000): 2 rings far apart with a big sideways offset (600+): a FLARE buys the time to
     cross, a dive overshoots.
   - E GATES (5,900 .. 5,000): 5 UPRIGHT or steeply tilted rings (the way through 45 .. 80 degrees from straight down)
     on a staircase: tracked through sideways.
   - F THE FORK (4,900 .. 4,300): two lines of 4 from one shared ring: an EASY line (big rings, gentle) and a HARD
     line (small rings, wide swings). A dive can take one line only; both lines' rings are in the count.
   - G MOVERS (4,200 .. 3,800): 4 rings that slide side to side or circle (amplitude 60 .. 100, period 4 .. 6 s), a
     pure function of server time so the server's judge and every client agree.
   - THE CLOUD DECK (3,400).
   - H BREAKOUT (3,000 .. 700): 6 rings of mixed sizes curving toward the islet as the ground comes into view.
   - I CANOPY: the 3 upright gold rings round the islet's east side (as today).
   **The quest needs a MAJORITY of the whole count** (`Mission.Need` = floor(n / 2) + 1, e.g. 23 of 44) in one dive +
   the islet + back in the car. It must be FAIR: an ordinary player on the EASY line passes the need (section S's proof).
6. **DEVICES.** Only the 9 ground-stage rings (H and I) are map models (Persistent, as today). THE SKY STAGE'S RINGS
   ARE NOT IN THE MAP: the diver's own client draws them from the config (a pool: the next unpassed rings within
   reach, never all 35 at once), so nobody else's device ever holds them. The cloud deck, the cloud props and the
   white-out are the diver's client's too. Budget in view during the sky stage: at most 160 parts, no lights, no
   shadows cast, nothing per frame that can be per change; streaks and bursts stay off on graphics levels 1 .. 3.
7. Unchanged: the opening film's structure and lengths (`Intro.Cuts`), the SKY DIVE press, the islet car, `SkyCar`,
   the put-back, every clean-up, the parachute's price, the quest's pay. **NEVER move a flying body's
   ReplicationFocus** (SKYDIVE 3's first fault); the far focus stays for the film's hold only. The server asks for
   the ground again (`askGround`) when the diver comes down to the deck.

## 3. The interface between S and C (fixed; ask in your report if it does not fit)

`Shared\Skydive.lua` (S writes, C calls):
- `Skydive.rings() -> { Ring }`, in play order, each `{ index: number, cf: CFrame (its frame at rest: LookVector = the way
  through), r: number (radius), kind: string, stage: "sky" | "ground", section: string ("A" .. "I"), branch: string?
  ("easy" | "hard" in the fork), move: { axis: Vector3 (unit, world), amp: number, period: number, phase: number,
  circle: boolean? }? }`.
- `Skydive.ringCF(ring, t) -> CFrame` (t = `workspace:GetServerTimeNow()`; a ring with no `move` returns `ring.cf`).
- `Skydive.ringReach(ring) -> number` (its radius + `Rings.Slack`), `Skydive.crossed(a, b, got, t) -> { number }`.
- `Skydive.canOpen(d)` is false above `Canopy.OpenMaxY`; `Skydive.step` and the rest keep their shapes.
`Shared\SkydiveConfig.lua` (S writes, C reads; C codes every read with a default):
- `Sky = { DeckY = 3400, Band = { top = 3620, bottom = 3220 }, Top = 10400, DeckSize = 16000, DeckTile = 2000,
  Clouds = 36, CloudReach = 900 }` (the deck: an opaque white floor centred under the diver; the props: pooled clouds
  recycled round the body; C may add fields it needs: write them in your report for S's file, S adds them at merge).
- `Rings.Kinds = { big = { color = Color3, ... }, slalom = ..., chain = ..., gap = ..., gate = ..., easy = ..., hard = ...,
  mover = ..., breakout = ..., canopy = ... }` (one colour a kind, clearly different, none Neon-only), `Rings.Slack`,
  `Rings.Boost`, `Rings.DrawAhead = 2200` (studs under the diver a sky ring is drawn from), `Rings.DrawMax = 10`.
- `Canopy.OpenMaxY = 1400`, `Launch.Apex`, `Fall.*`, `Mission.Need`, `Area` (tall and wide enough for the course).
Net "Skydive": unchanged names; "start" carries `need`; "ring" `{ index, got, total }` as today.
Assets the builder makes (S), the client clones (C): `ReplicatedStorage.RoadsterAssets.SkyProps.Ring` (a Model: a ring
of radius 32 at scale 1, its pivot = the ring's frame, LookVector the way through; the parts that take the kind's
colour carry attribute `Tint = true`; anchored, not solid, not queried, no shadow; `ScaleTo(r / 32)` gives any size) and
`ReplicatedStorage.RoadsterAssets.SkyProps.Cloud` (a copy of the game's own cloud prop `ServerStorage.MXKit.Cloud`: a
Model with one white Part "Cloud" about 100 .. 200 across; anchored, not solid, not queried, no shadow).
The ground-stage rings in the map: `workspace.Map.MXLand.Skydive2.Rings.RingNN` (NN = the ring's index in
`Skydive.rings()`, attributes `Index`, `Kind`, `Radius`), coloured by kind by the builder; a moving ring is never a
ground-stage ring.

## 4. Standing rules

As `contracts\V3_skydive_intro.md` section 5, with the stage `fixes\stage_skydive4\` (`src\` = the files as you change
them, already copied from today's `src\`; `pre\src\` = today's, never edit; `build\` = the two builders). Never write
into the project's `src\`, never touch Studio or any MCP tool, no play test: the coordinator pushes, runs the builders
and tests. Hunks in files that are not the skydive's own are marked `SKYDIVE 4 2026-11-27`. Lune 0.10.5 is at
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`; the sims of SKYDIVE 3 are
`tools\v3_skydive_sim.luau`, `tools\v3_c_check.luau`, `fixes\stage_skydive3\checks\v3_intro_check.luau`.
Outside the film the camera is never turned by code: a ring off screen is shown by a marker at the screen's edge.
Minimal text: the ring count is a number against the need beside a ring glyph; a locked switch is a dimmed button
with a small padlock drawn from frames, never a sentence.

## 5. PICTURE FIRST (S)

Before anything else S lays the course as data and draws `reports\V4_course.png` (python -I, PIL or matplotlib): LEFT
today's course, RIGHT the new one, to the SAME scale: a SIDE view with heights marked every 1,000 studs (and in the
game's metres, 2.5 studs each), the cloud deck drawn as a band, the sky stage and the ground stage named, each section
named and in its kind's colour, ring sizes to scale where they can be seen; under it a TOP view of both. Few words,
large. Look at your own picture (read the file) and fix overlaps before going on. The coordinator sends it to the user
while you build; do not wait for an answer.

## 6. The two jobs

### S: the course, the rules, the server, the map builder, the proof
Files: `Shared\SkydiveConfig.lua`, `Shared\Skydive.lua`, `Server\Services\SkydiveService.lua`, `Shared\NetDefs.lua`
(comments), `Server\Services\MissionService.lua` (only if the goal needs it), `build\81_skydive_launch.lua`,
`build\66b_quests_skydive.lua` (the need and JETT's lines: the number as a word, the cloud sea, still 4 .. 16 words a
line), new `tools\v4_skydive_sim.luau`, `tools\v4_course_picture.py`, the picture, `fixes\stage_skydive4\push_rows.lua`
(your changed files only), `reports\V4_S.md`.
1. The picture (section 5).
2. Config + rules by sections 2 and 3: per-ring radius / kind / move, `ringCF`, `crossed` with time (the judge passes
   the sample's server time; a mover is judged where it WAS at that time, with `Rings.MoveSlack` for latency),
   `canOpen`'s ceiling (server side too: an "open" above it is refused), the fall's numbers, `Area`, `MaxTime`,
   `askGround` once when the diver first comes under `Sky.Band.top`.
3. The builder: the 9 ground-stage rings by kind, the pads and the bouncer as they stand, the lifejacket as it stands
   (its frame is SEEN: do not touch that code), the two new assets `SkyProps.Ring` and `SkyProps.Cloud`; "undo" and
   "check" cover all of it. The sky stage's rings are NOT built in the map.
4. THE PROOF, `tools\v4_skydive_sim.luau`: three autopilots through the real `Skydive.step` (perfect; average = 0.35 s
   late at 70 % stick; sloppy = 0.6 s late at 50 % stick and misses its first ring), each on the EASY line and the
   perfect one also on the HARD line. Bars: average >= need + 6, sloppy >= need, perfect on the hard line >= n - 6;
   every one lands on the islet with the canopy opened under `OpenMaxY`. Also: every ring is passed by some autopilot,
   no two rings' reach overlap, the movers judged at their time, every section's stated character holds in numbers
   (the slalom really needs more than 60 % stick, the gap really is missed by a full dive, the chain is passed
   hands-off from its first ring). Report the counts and the dive's length in seconds for each autopilot.
5. Carry over what `tools\v3_skydive_sim.luau` checked for the server (every start, refusal and clean-up path).

### C: the sky stage on the client, the rings a client draws, the HUD, the film's sky
Files: `Client\Controllers\SkydiveController.lua`, `SkydiveCamController.lua`, `Client\UI\SkydiveHud.lua`,
`Shared\SkydiveView.lua`, `Shared\SkydiveIntro.lua`, `Shared\SkydiveIntroClips.lua`,
`Client\Controllers\SkydiveIntroController.lua`, a NEW `Client\Controllers\SkydiveSkyController.lua` if you want the
scenery apart, your own check in `fixes\stage_skydive4\checks\`, `reports\V4_C.md`. S's files change under you: read
`Shared\Skydive.lua` / `SkydiveConfig.lua` in the stage late, and code against section 3 with defaults.
1. THE SKY STAGE'S SCENERY, the diver's own client only, while the camera is above `Sky.Band.bottom` in a dive or in
   the film's sky shots: the cloud deck (opaque, white, big tiles that follow the diver in whole-tile steps so it has
   no edge in view; never a giant translucent sheet), pooled cloud props drifting past (seeded, recycled round the
   body, never in the diver's path or through a ring), the white-out through `Sky.Band` (a full-screen frame whose
   opacity follows the height, both ways), gone under the band and at every end of the dive. Say in your report how
   many parts are in view and what runs per frame.
2. THE SKY RINGS: drawn from `Skydive.rings()` with `SkyProps.Ring` (scaled to the ring's radius, tinted by its kind):
   only unpassed sky-stage rings from the diver's height down to `Rings.DrawAhead` under it, at most `Rings.DrawMax`,
   pooled; a mover is placed by `Skydive.ringCF(ring, serverTime)` each frame; a passed ring bursts and goes. The
   ground-stage rings are the map's own models: a passed one fades as today.
3. THE HUD: the count against the new need; a marker at the screen's edge toward the next unpassed ring when it is off
   screen (and nothing when it is on screen); THE SWITCH locked above `Canopy.OpenMaxY` (dimmed, a padlock from frames)
   and live under it; the height in the game's metres; phones as SKYDIVE 3 left them (the hint under the diver).
4. THE FILM's sky (cuts' lengths unchanged): D1 climbs through the cloud deck into open sky, D2 hangs at the new apex
   over the cloud sea with the first big rings under it (the car still big in the frame), the scenery of (1) on from
   the moment the camera is above the deck. The linger of the car copy after the press as today.
5. Carry over your checks (`tools\v3_c_check.luau`, `fixes\stage_skydive3\checks\v3_intro_check.luau`) to the new
   files; say what only a client run can show.
