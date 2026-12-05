# Prompt: many new car models, generated with Meshy first (Tesla Roadster Chase)

Paste everything below into a new Claude Code session opened in
`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (any account). It is written for a session that
has seen nothing of the earlier work.

---

You are taking on one major update of the Roblox game "Tesla Roadster Chase" (project folder
`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`): **a large set of new car models, which the
user generates with Meshy (the AI 3D model generator) before they go into the game.**

## The user's words (2026-11-20)

"we need a separate long prompt to really do 2 major updates. 1 to the map, expanding it a LOT to make it
significantly bigger, and then also another for a numerous amount of car models i need to generate with meshy
first". This session is the car models only. The map is another session's.

That is all the user has said so far. Which cars, how many, what they are for and how players get them are NOT
decided: you ask (step 1) before you plan. The order is fixed by their words: Meshy generation comes first,
and the user does it; your first deliverable makes that step easy for them.

## How the user wants this job run

- Plan it yourself, at full depth. Have Opus 5.5 subagents at max effort write the code, and read their output
  before it goes in: the user asked that subagent code be checked for unneeded, redundant or poor code. Brief
  each subagent with a written contract (files it may touch, what done means).
- The user works with several Claude desktop sessions at once in this folder. Before you write to `src\` or to
  Studio, look for `build\PORT_LOCK.txt`; if it exists and is not yours, wait. Take it for every push and
  delete it after the read-back. Push only your own paths with `build\tools\push_files.lua` (compare-and-swap)
  and run `build\tools\pack.py`.
- The user does all the visual testing. No play tests to see whether something works; check by code and with
  edit-mode stills, and say what only their eyes can judge.
- Never save or publish the main place; the user publishes.
- Read first: the global memory index `C:\Users\physt\.claude\projects\C--Users-physt\memory\MEMORY.md` and the
  linked files that apply: code conventions, make things modular, Roblox upload safety (an upload anomaly =
  STOP, the user checks roblox.com, never retry), upload images to the owning group, mesh vertex colours +
  overlay image, MeshPart collision can't be set by script, MeshPart seams crack, match a model to a reference
  sheet, model depth never painted shading, find clipping by colour, Blender is the Steam install
  (`D:\Program Files\Steam\steamapps\common\Blender\blender.exe`, `--background`), Studio 3D screenshots from
  scripts, UI icons (HUD / card art = Astra through the `codex-images` skill).
- `CLAUDE.md` in the project root is 1.5 MB of history. Never read it whole: grep it.

## What exists today (verify before relying on it)

- **Two drivable bodies.** The Roadster (`src\Shared\Visuals.lua`, `RoadsterGeometry.lua`) and the Roadster V2
  (`VisualsV2.lua`, `RoadsterGeometryV2.lua`), picked by the cosmetic slot **Body** (`src\Shared\Config.lua`
  Cosmetics; V2 = rarity Exotic, crate only, `stat = { topMul, accelMul, throw }`). How the V2 was added, file
  by file, is `[UPDATE TREES\car\port_v2\PORT_V2.md` (and `[UPDATE TREES\car\PORT.md`, the local copy
  `[UPDATE TREES\car model.rbxl`): read it before designing anything. It shows every place a body touches:
  Visuals dispatch, `CarVisualController` (LOOK_KEYS, rebuild on a Body change), `CosmeticTiers.kitFor(body)`
  (glow / trail / wing kits on a body's geometry), `CosmeticFx`, `ItemVisual` / `ItemPreview`, `Garage` cards
  and stat bars, `Showroom` / `LobbyShowcase`, `DoorLoop`, card art, crate odds, `TrafficController` throws.
- **Each body is a hand-written module of 160-190 KB.** A "numerous amount" of cars cannot each get one. The
  design problem of this update is ONE data-driven mesh-car path: a generic body builder that takes a per-car
  data table (mesh ids, sizes, wheel positions, light positions, seat and camera points, paint zones, kit
  anchor points, stats) so car number 3 and car number 30 cost a table, not a module (the user's rule: make
  things modular, no big late refactors).
- **Things a body must support here:** paints (plain, metal variants, moving "galaxy" tiles), rims and
  wheels that spin and steer, tint, wing, jets / BOOST smoke, underglow, trail, head and tail lamps that
  follow the day / night clock, butterfly doors on the Roadsters (ask whether new cars need opening doors),
  the cabin with a yoke for first person (since 2026-11-20 the driver's arms hold the yoke: `Shared/DriverPose`
  `YOKE` / `armRig`; a new car needs its yoke frame, seat and eye point), the seated driver pose inside the
  cabin box, the nameplate and crew tag, the police / traffic hit boxes (`ChaseConfig.Traffic.PlayerHalfWidth`
  / `Length`), the physics tune (`Shared/AChassis`), the garage, showroom, shop cards and icons.
- **AI traffic and police cars are separate systems** (`Shared/TrafficCars`, `TrafficHulls`, `PoliceCar`).
  If the new models are meant for traffic or police instead of (or as well as) the player, the work is
  different: ask.
- **Studio:** the main place is the Team Create window "[UPD] Tesla Roadster Chase". Tools fetch files through
  a relay: `python -I build\relay.py 58761`. Mesh uploads go to the group that owns the game, one at a time,
  the first checked by the user on roblox.com.

## Step 1: ask before planning (one round of clear questions, with your recommendation first)

1. What the cars are for: new cars players drive (Body items), AI traffic, police, or a mix.
2. The list: how many, which kinds (hypercar, muscle, SUV, truck, classic, concept), and whether they have
   a list or pictures already. Real makes and models, or original designs: a real brand's name or badge on
   an uploaded mesh or in a prompt is theirs to decide, so ask it plainly rather than assume.
3. How players get them and what they do: shop price, crate rarity, Robux, event reward; own top speed /
   acceleration / handling per car, or looks only.
4. What each car must support from the list above (paints and rims on every car? doors? first-person cabin
   with the arms, or third person only for some?). Fewer features per car = more cars sooner.
5. Their Meshy setup: plan and credits, text-to-3D or image-to-3D, the export formats they can download,
   whether they want you to make the reference images (front three-quarter and side views through the
   `codex-images` skill) for image-to-3D.
6. Build in the local copy `[UPDATE TREES\car model.rbxl` first and port when they have driven it, or
   straight in the main place.

## Step 2: the Meshy pack (the user's first step, so deliver it first)

Look up Meshy's current documentation before writing settings: its options change, and what you remember may
be out of date. Then give the user, per car, in one file `assets\cars\meshy\PACK.md` plus one folder per car:
- a text prompt that describes shape, proportions, stance and surface breakup in plain words, a negative
  prompt (no people, no ground, no text, no plates, no interior clutter unless the cabin is wanted), and
  the settings to pick (topology, target polygon count, symmetry, texture or untextured, PBR maps);
- for image-to-3D: the reference images, made to one template so every car comes out at the same angle;
- what to export (format, with or without textures) and exactly where to save it and how to name it, so
  your intake finds it without questions;
- a short "what a good result looks like" list: closed body, four separate wheel wells, wheels round,
  left and right the same, nothing fused to the ground.
Generate ONE car with them first and run it through step 3 end to end before they spend credits on the rest:
the first car is where the prompts and settings get corrected.

## Step 3: intake (Blender, scripted, repeatable)

One script per stage under a tools folder, run with Blender in the background, each car from its Meshy file
to game-ready parts with a printed report:
- orient and scale to the game's car frame (wheels on y = 0, -Z forward; the Roadster is about 14.6 studs
  long and 7 wide: derive each car's size from its class, not from Meshy's arbitrary scale);
- split what has to move or be recoloured: body, glass, four wheels (centred on their axles so they spin
  and steer), lamps, and the interior if a cabin is wanted; fix normals, close holes, remove floating bits;
- reduce to a triangle budget that suits phones (set the number from the current bodies' counts measured in
  Studio, and check Roblox's current mesh import limits in the docs rather than from memory);
- decide the paint method up front and bake for it: the game recolours bodies, so a baked colour texture
  fights the paint (see the vertex-colour / overlay memory). Glass, lamps, trim and tyres keep their own
  materials;
- measure and write the car's data table: wheel centres and radius, track and wheelbase, lamp positions,
  seat hip point, first-person eye, yoke frame, door hinge lines if any, the outline from above for hits,
  kit anchor points (wing, jets, underglow, trail);
- render a turntable still and a clipping check (every part a different colour) per car into `shots\`.

## Step 4: into Roblox

- Upload meshes and textures to the owning group following the upload-safety rules: the first one alone,
  stop for the user's roblox.com check, then one at a time; record every asset id with its checksum.
- Build the generic mesh-car module and its per-car data, in the local copy first. Prove it by expressing
  one existing pathway through it where that is cheap (for example the V2's garage card and stat bars reading
  the same data shape) rather than a parallel system beside the old ones. The two hand-written Roadsters stay
  as they are unless the user asks for them to move.
- Wire each car through every consumer listed in PORT_V2.md. Keep a table in your notes: car x feature
  (paint, rims, lamps, doors, cabin, arms, wing, jets, glow, trail, hit box, tune, card art, shop / crate
  row), each cell built / not wanted / to do.
- Physics: start every car from the Roadster's tune and change only what its class needs; record top speed
  and 0-60 measured by code for each.
- Card art and icons through the `codex-images` skill from your own renders of each car, one upload first.

## Step 5: checks by code, then hand over

Every script compiles; each car builds in edit mode with no part overlapping or floating; wheels sit in
their wells and on the ground at ride height; the driver fits the cabin box and the hands reach the yoke
(the existing `fp_arms_check.lua` in `backups\2026-11-20-peds-wanted-daynight\tools\` shows how that was
measured); triangle, part and draw-call counts per car against the budget; the garage, showroom and shop
show each car; stats read back; the existing sims that load the car code still pass. Give the user stills of
every car beside the Roadster at the same scale, say what was not checked, and port to the main place only
on their word, under the lock, with a PUBLISH STATE bullet at the top of that list in `CLAUDE.md`.

## Done means

The user has a Meshy pack they can run without asking you anything; the first car went the whole way and
its lessons are folded back into the pack; every generated car the user accepts is in the game through one
data-driven path with its feature table filled in; uploads are recorded; code checks pass with numbers; the
user has seen and driven them and said to port (or they wait in the copy, clearly marked); nothing was
published by you.
