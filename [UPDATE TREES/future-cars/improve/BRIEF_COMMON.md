# Brief, common part: remodel one car of "Tesla Roadster Chase" in Blender (round 1, files only)

You are remodelling ONE car body for a Roblox driving game. Your prompt names the car and its design direction. Read
this file whole first, then the files it points to, then model. You work alone; nobody will answer questions: take the
choice a careful car designer would and write it in your report.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Paths below are relative to it.
The job's plan and the user's own words: `[UPDATE TREES\future-cars\improve\PLAN.md` (read it).

## Hard rules
- FILES ONLY. Write only under `[UPDATE TREES\future-cars\improve\<Car>\`. Do not edit any other file.
- NO Roblox Studio writes of any kind: do not call any Studio tool that changes a place (no execute_luau, no insert, no
  import, no set_properties, no play test). The only Studio connected is the LIVE game's place. Read-only Creator Store
  lookups (search_assets, get_asset_details, get_asset_thumbnail) are allowed for reference pictures.
- NO uploads to Roblox, no network calls to any service, no API keys.
- TOOLBOX: look, never insert. If a Creator Store model would make a better base than your own model, list its asset
  id, name and creator in your report under "Toolbox candidates" with one line on why; do not download or insert it.
  (The user: "just make sure always when pulling from toolbbox theres no harmful scripts or scripts uneeded this si
  CRUTIAL": intake is a later, separate, scanned step.)
- No real car maker's shape copied 1:1, no badge, logo, name or grille signature of a real make. Original design.
- No emoji in any file. Plain ASCII in code.

## What exists (read before modelling)
- `[UPDATE TREES\future-cars\HANDOVER.md` section 3 (the cars), `SPEC.md` and `CONTRACT.md` (how a body plugs into the
  game: roles, the frame, wheels, eyes, seats).
- `[UPDATE TREES\future-cars\tools\model_cars.py`: the Blender script that made today's Nightfall and Solara (headless,
  mesh by code, export per role, renders). Reuse its structure, export and render helpers; replace the shapes.
- `[UPDATE TREES\future-cars\handover\MODELS.md`, `MODELS_report.md`, `G_report.md`: how those two were made, measured
  and brought into the game, and what was known to be wrong.
- `src\Shared\BodyKits.lua`: every car's row (size, wheels, eye, hit box, glow, hover, thrusters). The header explains
  each field. `src\Shared\KitCar.lua`: the builder that turns a template + row into the car.
- `src\Shared\AChassis\Visuals.lua` and `RoadsterGeometry.lua`: the Roadster, the game's reference car (its cabin,
  seats, yoke, wing, wheels, lamps). `src\Server\Services\VehicleService.lua` lines 543-590: the seats.
- Pictures: `[UPDATE TREES\future-cars\shots\in_game_five_cars.jpg` (Devlo X, Lambro Cyclone, the Roadster, Lambro
  Solo, the old Orbit: THE FIRST FOUR ARE THE QUALITY BAR), `shots\modelled\*.png` and `shots\in_game_nightfall_*.jpg`
  / `in_game_solara_*.jpg` (today's Nightfall and Solara: soft, lumpy, no detail: what the user wants improved),
  `[ new models\refs\` (the user's two reference images for Nightfall and Solara).
- Blender: `D:\Program Files\Steam\steamapps\common\Blender\blender.exe`, run with `--background --python <script>`.

## The frame and the fixed facts of the game (do not design against them)
- Units = Roblox studs. The car's frame: wheels stand on y = 0 (the road), +Y up, -Z = the nose, +X = the car's right.
  In Blender work in a frame of your choice but EXPORT in this one (model_cars.py shows the axis conversion that
  worked).
- One physics rig for every body: about 16 studs long, 7 wide. Keep the footprint within 0.4 studs of the car's present
  `size` in BodyKits unless the design needs otherwise (say so and give the new numbers).
- SEATS (fixed, the same for every body): the driver's hips sit at x = -1.30, z = +0.60, the seat cushion top about
  0.88 over the road; the passenger mirrored at x = +1.30. A seated avatar's head top reaches about 3.83 over the
  road (the Roadster's glass roof is at about 3.92 there). YOUR CABIN MUST HOLD BOTH: inner roof / canopy at least 4.0
  over the road above both seats, shoulder room x = -2.3 .. +2.3 at the seats, legs clear from z = -2.0 to +1.6, the
  floor at about 0.75. (Today's Solara fails this: a seated driver's head pokes 0.45 through its canopy.)
- FIRST PERSON: the camera sits at the driver's head, about (-1.30, 3.45 .. 3.65, +1.05 .. +2.2), looking forward
  5 to 11 degrees down. From there the player must see: the road ahead over a low dashboard (the dash top no higher
  than 2.75 at z = -1.0), the bonnet's end or nose shape, the A pillars thin (0.25 studs or less across the view),
  and a steering yoke position on the driver's side. Plan a yoke mount: a point on the dash at about
  (-1.30, 2.6, -0.36) (the Roadster's) with a column behind it; the game draws its own yoke there, do NOT model a
  wheel, model the column stub and a clear recess for it.
- INTERIOR (the user: "the monster truck has no interior"): a real cabin: floor, two seats (cushion, back, headrest),
  a dashboard with a centre screen recess, door cards / side panels, a rear bulkhead. Low detail but real geometry,
  seen through the glass from outside and all around you in first person. Nothing of the interior may be visible
  through the body from outside, and no outside panel may show through into the cabin.
- GLASS: its own mesh, see-through in game (transparency 0.2 .. 0.4). Model it as a thin surface with the cabin
  visible behind it, never as a solid dark dome.
- WHEELS ("has the proper wheels"): a wheeled car wears THE GAME'S OWN wheel (the Roadster's, scaled to the row's
  radius, about 1.0 wide). Do not model wheels or tyres. Model real ARCHES: an opening around each wheel centre with
  0.12 .. 0.2 clearance over the tyre, an inner arch liner (dark, role Trim) closing the hole so the cabin and the
  ground are not seen through it, and room for the front wheels to steer 30 degrees. Give the four wheel centres and
  the radius you designed for.
- A HOVER car has no wheels: it floats with its lowest body point 0.8 .. 1.1 over the road on FOUR hover units placed
  near where wheels would be (the physics still has four wheels there, unseen). Model the units as part of the car
  (housing: Trim; a glowing ring or emitter face pointing down: Accent). Give their four centres.
- WING ("can have a wing"): the game's wing items are separate parts the game mounts on the rear deck. Leave a clean
  mount: a flat or gently curved rear deck area at least 4.4 wide (x = -2.2 .. +2.2) and 1.2 long near the tail, and
  give its centre point and surface normal as `wingMount`. Do not model a wing of your own. Read how the Roadster's
  wing sits (Visuals.lua: search "wing") and make sure the game's wing would not cut through your body lines.
- LAMPS: head lamps (role HeadLamp) and tail lamps (role TailLamp) as real recessed units with a lens face, not
  painted patches. The game colours them itself and puts lights on them.
- EXHAUST / BOOST: one or two outlets at the tail; give their centres as `thrusters`.

## Mesh roles (one exported mesh per role; a role may be absent if truly unused)
`Paint` (the body colour: the player repaints it), `Trim` (dark unpainted: splitter, sills, arch liners, diffuser,
frames), `Accent` (the thin lit lines / emitters, glows in game), `HeadLamp`, `TailLamp`, `Glass`, `Interior` (the
whole cabin). One tone per material: NO painted shading, no vertex colours, no textures. Depth comes from real
curves, creases and recesses.

## Quality bar (what "improve" means here)
The present Nightfall, Solara and Orbit read as soft clay: lumpy subdivision blobs, no panel lines, no openings,
lamps and glows stuck on. Yours must read as a designed vehicle beside Devlo X and the Lambros:
- controlled surfaces: clean highlights, deliberate crease lines that run the length of the car, no dents or wobble;
- real openings with depth: intakes, vents, a splitter, a diffuser, door shut lines as thin real grooves;
- proportion: a clear stance, the cabin sitting right over the seats, short honest overhangs;
- a signature: one idea per car that makes it recognisable from 100 studs.
Hard-surface modelling (planned vertex loops, bevels, edge splits / sharp edges with auto smooth) is the right tool;
do not rely on a subdivision modifier over a rough cage.

## Budget
At most 12,000 triangles for the whole car without wheels (the Roadster is 11,846), at most 4,000 of them Interior.
Each role mesh under 10,000 triangles (Roblox's limit per mesh is far higher; this is the game's own budget).
No doubled faces, no inner faces nobody can see, consistent outward normals, every mesh watertight enough that no
gap shows from any camera outside or from the two seats.

## How to work
1. Read the files above. Look at the pictures (the Read tool shows images).
2. Write down your design in `improve\<Car>\DESIGN.md` before modelling: the idea, the side / top / front outline as
   numbers (key stations: nose tip, front axle or pod, cowl, roof peak, tail), the signature, what you are fixing.
3. Write `improve\<Car>\model.py` (Blender, headless). It builds the meshes by code, exports one OBJ per role to
   `improve\<Car>\export\<Role>.obj` in the game's frame, writes `improve\<Car>\export\report.json` (triangles per
   role, bounds per role, the numbers listed under Deliverables) and renders to `improve\<Car>\renders\`:
   `front3q.png`, `rear3q.png`, `side.png`, `top.png`, `front.png`, `rear.png`, `interior_driver.png` (the camera at
   the first-person eye, 8 degrees down, 70 degree vertical field of view, WITH a 16:9 frame), `interior_cutaway.png`
   (roof and glass hidden, from above-rear), `wire.png`. Render with a neutral studio light and a plain ground, the
   body in a mid grey AND once in the car's own colour (`front3q_colour.png`), glass see-through, accent parts
   emissive. Put a simple seated dummy (boxes for hips, torso, head at the seat numbers above) in `side.png` and the
   cutaway so the fit can be judged; never export the dummy. For a wheeled car put plain dark cylinders at the wheel
   centres in the renders (never exported) so the arches can be judged.
4. LOOK at your renders with the Read tool and criticise them honestly against the quality bar and the pictures of
   Devlo X / the Lambros. Fix and render again. Do at least FOUR rounds; keep going while a round still finds a real
   fault. Keep each round's `front3q.png` as `renders\rounds\front3q_r<N>.png` so the progress can be seen.
5. Check by code in the script (and fail loudly): the triangle budget, the seated dummy's head and shoulders inside
   the cabin with 0.15 to spare, nothing of the body inside the wheel / hover clearance, no geometry under y = 0.25
   for a wheeled car, the dash top limit, the wing mount's flat size, both seats mirrored.
6. Write `improve\<Car>\REPORT.md`.

## Deliverables (all under `improve\<Car>\`)
- `DESIGN.md`, `model.py`, `export\<Role>.obj` + `report.json`, `renders\*.png` (+ `renders\rounds\`), `REPORT.md`.
- `REPORT.md` holds: what the car is now in three lines; the numbers for its BodyKits row in the game's frame
  (size, wheels or hover unit centres + radius, arch limit if any, eye and eyePassenger, hit half width / half length,
  thrusters, glow line endpoints if you designed for an underglow, wingMount point + normal, yoke mount point, seat
  check values); triangles per role; what you fixed against the old model, with the two renders that show it best;
  an honest list of what is still weak; "Toolbox candidates" if any; what you did NOT do.
- Do not write to BodyKits.lua or any game file: the numbers go in the report.

Your final message to the coordinator: 10 lines at most: where the files are, triangles, the four best render
paths, the weakest point you know of, and anything that needs a decision. No praise of your own work.
