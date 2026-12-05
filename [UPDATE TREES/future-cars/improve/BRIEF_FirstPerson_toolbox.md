# Brief: a proper first-person cabin for the Toolbox cars (Lambro Cyclone, Lambro Solo, Devlo X), phase 1 = FILES + PICTURES ONLY

Your prompt names your car(s). Read this file whole, then `BRIEF_COMMON.md` (this folder: the game's fixed frame, seats, eye, wheels,
the OBJ form, the modellers' rules) and the last 60 lines of `PLAN.md`. You work alone (no subagents); nobody answers questions: take
the choice a careful car designer would and write it down.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. This folder: `[UPDATE TREES\future-cars\improve\`.

## The user's words (2026-11-24, driving these cars in first person in a play test)
- "1st person for some cars -> not the ones you made but other cars need work" (the ones "you made" = Orbit, Nightfall, Solara: our own
  models with real cabins; the "other cars" = the three reduced Creator Store models: Devlo X, Lambro Cyclone, Lambro Solo)
- "lambo especially" (the Lambro Cyclone)
- "wrong screen , should all have autopilot" (every car is to have the Roadster's centre screen showing the live "autopilot" road
  view; today Devlo has one, Cyclone and Solo have none because no spot in them passes: see `systems3\REPORT.md`)
- Earlier (11-21), of the Cyclone with its eye in the cabin: "the lambo the first person view the sides are clipping and the top covers
  all view". The fix made then was to put the eye OUTSIDE over the bonnet (row `eye = (0, 3.02, -5.47)`): that is what "needs work" now.
- Their taste for cars: SHARP and LEGIBLE beats soft and organic. Their standing rule: "make sure it uses the same things like can have
  a wing, be first person , and has the proper wheels etc."

## What is wrong today (verified by the coordinator; reproduce it first)
- The game seats EVERY car's driver at the same place: hips x -1.30, z +0.60 (passenger x +1.30); the first-person camera is the row's
  `eye`. These three bodies were never built round that seat: Cyclone's eye is over the bonnet (nothing but bonnet in view, no interior
  mesh at all, glass opaque); Solo's eye (-0.06, 3.45, -1.77) sits on the centre line in a single-seat cockpit with thick pillars and a
  mangled reduced steering wheel dead ahead; Devlo's eye (-0.02, 3.45, -1.44) is on the centre line too, lumpy blocks (its reduced
  wheel) on the dash. Stills of today's view: `systems3\stills\Cyclone_fp_no_screen.jpg`, `Solo_fp_no_screen.jpg`, `Devlo_fp_screen.jpg`.
- Our own three cars show what "right" looks like: `systems3\stills\Solara_fp_screen.jpg`, `Nightfall_fp_screen.jpg`, `Orbit_fp_screen.jpg`
  (eye (-1.30, 3.45, 1.05) at the seated driver's head, a real dash, the Roadster's yoke and screen from the row's `yoke` / `screen`).

## The goal
From first person each car reads as sitting INSIDE that car: a clear view of the road through its windscreen, its own bonnet / fenders
in the lower view, pillars and header framing the view without covering it, a real dash with the Roadster's yoke in front of the driver
and the centre screen where it can be read, a passenger seat beside (Solo: decide and say: keep it a single-seater with the driver on
the centre line only if the game's fixed seat allows it: it does NOT, the avatar sits at x -1.30: so its cabin must hold that seat).
FROM OUTSIDE THE CAR MUST LOOK THE SAME as today (silhouette, proportions, exterior surfaces, lamps, wheels): the user likes these
models; only what is needed for the cabin changes (interior, glass, the inner side of pillars / roof, a windscreen opening if the body
has none).

## Where things are
- Today's uploaded meshes of each car, in the car frame (wheels on y 0, -Z nose, +X right; `# center` / `# size` header lines):
  `..\upload\<Cyclone|Solo|Devlo>\<Role>.obj` (roles Paint, Trim, Glass, HeadLamp, TailLamp, Rim, Tyre, + Accent, Interior on Solo / Devlo;
  triangles: Cyclone Paint 5,023 Trim 4,438 Glass 247; Solo Paint 4,276 Trim 3,703 Interior 442 Accent 811 Glass 86; Devlo Paint 2,695
  Trim 5,626 Accent 1,141 Interior 28 Glass 164). The reduction's sources: `..\reduced\<Car>\*.fbx` + `report.json`; the original export
  `..\export\`. How each row number was measured: `..\rows\<Car>.lua`. The rows as they stand: `systems3\stage\src\Shared\BodyKits.lua`.
- How the game uses a row (`eye`, `yoke`, `screen`, `wing`, `plate`, wheels, glass hidden in first person): `systems3\stage\src\Shared\KitCar.lua`,
  `BodyKits.lua` (the doc block at its top), `Visuals.lua` (`setInteriorView`). The game's first-person camera: vertical field 70, the
  rest view pitched about -5 degrees.
- Tools you may reuse / copy into your own folder: `Solara\model.py` (how our cabins are built and checked: seat room, head room, road
  share `fp_view`, the yoke's disc), `Solara\tools\honest.py` (renders the EXPORTED OBJs with their own normals, as Roblox draws them),
  `Solara\tools\check_normals.py`, `flatness.py`. Blender: `D:\Program Files\Steam\steamapps\common\Blender\blender.exe --background --python ...`
  (ALWAYS absolute output paths: a relative one lands in `C:\renders`).

## Hard rules
- FILES ONLY, only under `improve\<Car>\` (new folders `Cyclone\`, `Solo\`, `Devlo\`). No Roblox Studio call of any kind, no upload, no
  Toolbox, no edit of `src\`, `PLAN.md`, the rows or any other file. A file named REPORT.md may be refused by the Write tool: do not
  fight it; put the report in your final message.
- Wheels, the game's seats and the wheel positions of the row do not move. The exterior stays the same from outside (prove it: before /
  after renders from four outside cameras, and the per-role list of what changed).
- A mesh you do not need to change stays BYTE-IDENTICAL to its `..\upload\<Car>\` file (sha256 in the report): every changed mesh is a
  new upload the user must approve. Change as few as you can (expected: a new Interior; Glass if it must open or thin; Paint / Trim only
  if a pillar, header or the body's inside really blocks the view and cannot be solved by the eye's place).
- The whole car at most 12,000 triangles, no mesh over 10,000; same OBJ form (`v x y z 1 1 1`, one `vn` per vertex, `f a/a/a`, the
  `# center` / `# size` lines), white vertex colours; creases as hard edges (split normals) where you mean a crease.
- The driver (hips -1.30, z 0.60, head top about 3.83 with the cushion at 0.88; `BRIEF_COMMON.md` SEATS) and the passenger must fit: head
  and shoulders inside the body with glass or roof over them, legs clear. If the car's roof is too low for a seated avatar, say so with
  the numbers and propose the smallest change (a lower eye is allowed: the avatar is hidden in first person; a head through the roof
  seen from OUTSIDE is not).
- No painted shading, no drawn panel lines, no shallow dark recesses (under 0.12 deep reads grey in Roblox), no body-colour slats.

## Phase 1 deliverables (then STOP: the user sees pictures before anything is uploaded)
Per car, in `improve\<Car>\`:
1. `renders\fp_before.png` (today's first person, rebuilt from the uploaded OBJs and the row's eye: it must look like the still above)
   and `renders\fp_after.png` (the proposal from its eye, 16:9, field 70, pitch -5, glass hidden as the game does), plus `fp_after_right.png`
   (the same eye turned 35 degrees right: the screen and the passenger side) and `cabin.png` (a view into the cabin from above / behind).
2. `renders\outside_before_after.png`: four outside cameras, before over after, proving the exterior is unchanged.
3. `export\<Role>.obj` for every role (changed ones new, unchanged ones byte-identical copies) + `export\report.json` (triangles per
   role, sha256, which changed).
4. Proposed row numbers: `eye`, `eyePassenger`, `yoke = { at, tilt }`, `screen = { at, yaw, tilt, width, stalk }` (the entry's meaning:
   `systems3\stage\src\Shared\BodyKits.lua` top doc), with the measured proof: every display point seen from the eye past the unturned
   yoke, the display inside the 16:9 rest view if the dash allows, the screen's rim not above the car's own line into the road view, the
   yoke's swept disc and the seated bodies clear, the road share from the seat (`fp_view`'s way) against our Solara's 0.098.
5. `DESIGN.md` (short): what the cabin is, what changed on which mesh and why, honest weak points.
Final message: a short summary first (per car: what the first person looks like now, which meshes would need an upload, anything that
could not be solved), then the full report under a line `===== REPORT.md =====`. State plainly anything not verified. Start the
summary with the path of the one picture the coordinator should look at first.
