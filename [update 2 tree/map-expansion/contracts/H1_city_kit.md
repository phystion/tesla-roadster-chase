# Contract H1: small buildings built from the CITY'S OWN building kit (2026-11-23). FILES ONLY.

Read `contracts\_COMMON_2026-11-22.md` first (its rules bind you: files only, no Studio). MX = `[update 2
tree\map-expansion\`. Then `MX\HANDOVER.md` (the first 60 lines), `contracts\F4_building_scale.md` (the scale rule),
`reports\Z4b.md` sections 1-4, and `72_district_E.lua` (its `chalet` at line 311 and how it stands buildings on lots).

## The user (2026-11-23), shown two stills of Summit City's new district "Highstep"
**"these building models are way too basic referenece the models in the city and make them more like that"**, then:
"please keep showing me images so i can tell oyu how to adjust and fix". Earlier the same day: "irregular building
size too", "the houses you added are so small make sure all models and buildings are properly scaled", and of open
land: "minimized with things like side roads and less buildings".
The stills: `MX\stills\summit_city_highstep_above_2026-11-23.jpg`, `summit_city_highstep_street_2026-11-23.jpg`
(look at both).

## What was measured in the place
- **Highstep's part-built buildings are 10 parts each** (349 of them): two wall boxes (stone, timber), two roof
  wedges, two flat window parts, a door slab, a chimney, a balcony slab and a rail. No window frames, no trims, no
  eaves, one silhouette. The other builders' part-built buildings (the side roads' hamlets in `68_rural_places.lua`,
  Jackpot's `71_structure_J.lua`, the districts being designed) are of the same kind.
- **"The models in the city"** are two catalogues in `ServerStorage.MapProps.Buildings`:
  - `Pack` (12 designs `building_01..12`): 11 .. 48 MeshParts each, 119 .. 290 across at scale 1 (Downtown stands
    them at about x0.65): too big for a small lot.
  - **`Prefab` (11 designs A, B, C, E .. M): each is ASSEMBLED FROM A MODULAR KIT**, and the kit's pieces are there
    to clone: folders `Bldg_Bottom` (ground storey, 15 tall with its top trim: Wall, Window, Door, GarageDoor; 7.5 /
    15 wide; corners `c90o`), `Bldg_Top` (upper storeys: `WallShort` 15 tall = one storey, `Wall` / `Window` 45 tall
    = three; 7.5 / 30 wide; corners), `Cornices_Caps` (2.5 .. 3.5 tall: straight 7.5 / 30, corners), add-ons
    (awnings, a balcony, fire escapes, door leaves 4 x 7.5, planters, window planters), four styles A, B, C, D
    (brick / concrete / stucco walls with a Texture, dark trims with a SurfaceAppearance, glass, window panes). A
    wall module is 2 .. 5 MeshParts. **`MX\fixes\kit_dump.json`** (dumped for you from the place): `catalogue` =
    every module by name (its box, its parts: name, class, size, CFrame relative to the module's pivot, material,
    colour, mesh id, children's classes, CanCollide), `designs` = each Prefab design: its size and every module's
    CFrame relative to the design's foot centre (so you can read how the kit is assembled: which way a module's
    face points, where its pivot is, how corners and caps meet, what the loose parts (roof slab, floor) are).
  The kit at scale 1 has a 7.5-tall door and 15-tall storeys: the game's scale (rule: Prefab at x0.9 or more).

## What to make
### 1. `MX\78_citykit.lua`: ONE shared generator, used by every builder from now on
`C.run("78_citykit.lua", "lib")` returns the kit table (the pattern other builders use for shared helpers: see
`73_road_fixes.lua` mode "lib"). **The API other agents are coding against today (keep these names; add what you
need):**
```lua
local Kit = C.run("78_citykit.lua", "lib")
local model, info = Kit.build({
  name = "H040",            -- the Model's name
  w = 30, d = 37.5,         -- footprint in studs: multiples of 7.5, each at least 15 (the kit's grid)
  storeys = 2,              -- 1 .. 6: the ground storey + upper storeys (15 each at scale 1)
  style = "A",              -- the kit's own style letter: "A" | "B" | "C" | "D"
  look = "alpine",          -- a LOOK from Kit.Looks (below): palette, roof, add-ons, what stands at the door
  roof = nil,               -- override the look's roof: "flat" | "pitched" | "hip" | "shed" | "terrace"
  doors = 1, garage = false,-- on the front face (the Model's front is its -Z face; pivot = foot centre)
  seed = 123,               -- every choice left open is drawn from Random.new(seed): same spec, same building
  scale = 1,                -- 0.9 .. 1.1 (the scale rule); applied with ScaleTo
})
-- info = { parts = n, lights = 0, size = Vector3, door = height of its door as it stands }
Kit.estimate(spec) -> parts   -- without building, for budgets (exact, not a guess)
Kit.Looks                     -- the table of looks; a new look = a row
```
- **It clones the kit's own modules** (find each by name under `ServerStorage.MapProps.Buildings.Prefab`, cache
  them; never ids typed by hand): the walls, windows, doors, corners and caps a Prefab is made of, laid round ANY
  footprint on the 7.5 grid, so a small building has the city's own windows, trims, cornices and textures. Then
  what makes it a kind of building: a roof (flat with the kit's caps and roof clutter: vents, a tank, a skylight,
  AC boxes, a stair hut; or pitched / hip / shed built of wedges with real eaves, fascia boards and gable ends, a
  ridge, chimneys), and add-ons from the kit (awnings over shop fronts, balconies, fire escapes, planters) plus a
  few part-built ones per look (shutters, a porch with posts and steps, a timber frame, sign boards with no text or
  with the place's existing sign style, flower boxes, a snow load).
- **Looks, at least one per land, each plainly different** (yours to design; these are pointers): `alpine` (Summit
  City: stone ground storey, timber or render above, steep snow roofs with deep eaves, balconies with rails,
  chimneys, shutters), `casino` (Jackpot City: stucco, flat roofs with parapets, marquee awnings, a few Neon trims
  within the light budget: Neon material, no Light instances), `coast` (Coral Key: pastel render, hip roofs or roof
  terraces, awnings, balconies), `harbor` (Neon Harbor: brick, flat roofs with tanks and fire escapes, shop
  fronts), `town` (the three towns, roadside stops, the side roads' hamlets: clapboard or brick, porches, pitched
  roofs, garages). A look recolours WALL parts (colour and material; keep their Texture where it still reads) and
  keeps the kit's trims, glass and panes.
- **Variety by rule:** from one look and a seed: 1 .. 4 storeys, footprints from 15 x 22.5 to 45 x 60, L-shaped
  plans (two boxes sharing a wall, no module laid on the hidden wall), setbacks (an upper storey smaller than the
  ground one, the step roofed as a terrace), bays, corner entrances, shop fronts on the ground storey. No two
  neighbours the same.
- **Solid and cheap:** every building is one solid body a car can hit, land on and drive over the roof of (the
  game's RideWall pass measures a Model's faces: read `80_ridewalls.lua` and `city2\80_ridewalls.lua` for what it
  needs; the roof walkable, no hole a wheel finds, no interior). Collision: the kit's modules as they are in the
  Prefabs (most are Box) or, better, module parts CanCollide false with a few invisible-free solid cores (a body
  per box of the plan, a roof slab): say which you chose and why (physics cost, the ride-wall rays, breakables).
  CanTouch off, no shadows from small parts (CastShadow only on walls and roofs), anchored, no scripts, no lights.
- **Budget:** a 30 x 37.5 two-storey building should come to 40 .. 70 parts; state the formula and a table.
  Within 1,024 studs of any point the map allows 12,500 parts in all; Highstep's densest circle holds 8,503 today
  (its 385 buildings 4,802 parts in all). Where the budget is short the answer is FEWER, BIGGER, BETTER buildings
  (the user: "less buildings"), never the plain boxes.

### 2. A sample sheet to SHOW THE USER (mode "sample" / "unsample")
`C.run("78_citykit.lua", "sample", opt)` stands, on a pad it makes itself under `workspace.MXSamples` (default
centre `opt.at or Vector3.new(0, 700, -9000)`: empty sky over the north sea; a flat paved pad with a painted
kerb line), **a street of samples: for each look 4 .. 6 buildings side by side with fronts on one line** (different
footprints, storeys and plans), and at the row's start, for scale: one of today's 10-part chalets (a clone of any
`Map.MXBuildings.DistrictE` model named `H...`), one original Prefab (`Prefab.M`), a car-sized box (7 x 4 x 14.6)
and a player-sized box (2 x 5.4 x 1). It returns the list of camera shots for the planning session to photograph
(per look: an eye and a look-at point for a street-level three-quarter view and one from above; one of the whole
sheet). "unsample" removes `workspace.MXSamples`. Nothing else in the place is touched by these two modes.

### 3. Highstep's buildings swapped (in `72_district_E.lua`: a mode `"rebuild"`, and `"unrebuild"`)
Every part-built building of `Map.MXBuildings.DistrictE` (the 349 chalets and shops; not the 35 catalogue ones, not
the bell tower unless you better it) replaced on its own lot by a kit building of the `alpine` look: front to its
street, foot on its terrace's ground, inside its lot (no part over a sidewalk, a deck, a terrace wall's top or a
neighbour), merged into fewer, bigger buildings where two small lots side by side allow it or the budget needs it
(say how many buildings before and after). The old ones go to `ServerStorage.MXRemoved.DistrictE.Chalets` (undo
puts them back). `chalet()` itself is replaced so "apply" on a fresh place builds the new ones. Its "check" keeps
its rules (scale, doors, nothing floating or sunk, crashable props, the 1,024 budget) and adds: every building of
the district is a kit building or a catalogue one. The looks' numbers are DATA (`Kit.Looks`), so what the user
asks for after seeing the sample sheet is a change of rows, not of code.

## Proof without Studio
From `kit_dump.json`: assemble six test specs in Lune / Python with the dumped boxes and CFrames and show the walls
close (every perimeter stud covered once, corners meeting within 0.05, caps over walls, no module on a hidden
wall), the part counts against `Kit.estimate`, the heights (door 7.5 x scale; storeys). Compile every file. A
picture **`reports\H1_samples.png`**: elevations and plans of the sample street drawn from the same data (true
module outlines, window and door openings, roofs), each look's row, with today's chalet beside for comparison. It
is the first thing the user will be shown before the in-place sample: make it read.

## Output
`MX\78_citykit.lua`, the changed `72_district_E.lua` (keep a copy of the one you start from as
`pre\H1\72_district_E.lua`), `tools\h1_*`, `reports\H1.md` (the kit as you read it, the API as built, each look,
the part formula and table, collision choice, the proof's real counts, what only the place can show, run order
for the sample and for Highstep, undo), `reports\H1_samples.png`. Final message, five to ten lines.
