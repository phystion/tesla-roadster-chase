# Run G report (2026-11-21): Nightfall and Solara in the copy

Studio `instance:ub5-foz` (carsmodels.rbxl, PlaceId 0). Nothing saved, uploaded, played or pushed. Lasting change in the place: the two
templates only (waypoints "Before kit template X" / "Kit template X"). All temp trees (`_FC_G`, the stills' pad) are gone.

## 1. tools\kit_from_meshes.lua (+4 changed lines, header doc)
- `report.json` is fetched first; a report with `hover` (Nightfall's) needs no wheel radius and has no corners:
  `assert(radius or rep.hover, ...)`, `wheels = rep.wheels or rep.orbit and rep.orbit.wheels or rep.hover and {}`.
- New input `glass` = the Glass Transparency (`cfg.glass or if cfg.opaqueGlass then 0 else 0.5`); Cyclone's `opaqueGlass` unchanged.
- No converter needed: the tool places meshes from `records.json` (centre / size / tris / id, present for all 14) and reads only
  `wheels.<corner>.centre` from the report, which model_cars.py writes in the same shape. Solara's radius comes from `wheels = { radius = 1.35 }`
  (its Tyre was not uploaded).
- Built: `Bodies.Nightfall` `{ name = "Nightfall", glass = 0.2 }`: 8 parts (root + 7 MeshParts), 7 welds, 10,536 tris. `Bodies.Solara`
  `{ name = "Solara", glass = 0.3, wheels = { radius = 1.35 } }`: 8 parts, 9,288 tris. Read back: ChassisRoot PrimaryPart (anchored, as every
  template's), meshes unanchored / massless / CanCollide, CanTouch, CanQuery off / a Weld each, KitRole on Paint, Accent, HeadLamp, TailLamp,
  0 scripts. Every mesh is >= 1.5 at its largest side, so all cast shadows (the tool's rule).
- Glass: the GLASS colour (24, 26, 30), Material Glass; Nightfall Transparency 0.2 (smoked, near black), Solara 0.3. In the stills the cabins do
  not read through either.

## 2. BodyKits rows (after Orbit) + rows\Nightfall.lua, rows\Solara.lua (every number's source)
Measured by `handover\scratch_G\measure.py` (z slices of the uploaded meshes), `wheel_gap.py`, `fp.py`, `seat.py`.
- Nightfall: `hover`, size (7.05, 4.35, 16.11), jets = the pods (+-2.55, 0.6, -4.9 / 4.85), thrusters (+-1.05, 1.95, 8.065), eyes the report's
  (+-1.05, 3.414, 1.791), hit { 3.25, 7.35 }, glow { 3.52, -8.04, 8.07, corner 0.8, sillX 2.98, sillY 0.85, endY 0.89, noseW 5.63, tailW 5.49,
  tailZ 7.92, sideZ -3.83..3.78, trail 2.55 / 5.77 }, accent (40, 230, 255).
- Solara: size (6.85, 3.79, 16.67), wheels the report's at r 1.35, arch 1.48, jets (+-1.8, 0.44, -4.9 / 5.1), thrusters (+-0.85, 1.12, 8.291),
  eyes (+-0.98, 2.623, 1.656), hit { 3.16, 7.61 }, glow { 3.43, -8.37, 8.3, corner 2.4, sillX 2.86, sillY 0.4, endY 0.47, noseW 3.61, tailW 2.0,
  tailZ 8.15, sideZ -3.45..3.79, trail 2.83 / 5.65 }, accent (255, 100, 10).
- No `trim` (Trim / Interior carry vertex tones, as Devlo). Accent = Neon + KitRole Accent painted by KitCar from `accent` (Devlo's path).

## 3. Config.Cosmetics.Body: the two rows after Cyclone's, exactly as given, comment extended (placeholders, the user's three quotes).

## 4. Checks
- `handover\scratch_G\g_build_check.lua` (staged Visuals, KitCar, BodyKits, CarFeelConfig, Config, CosmeticTiers in `_FC_G`): **0 failed**.
  Nightfall 8 parts, no Tyre / knuckle, WheelMode Mesh (CarVisualController pairs no wheels: rec.wheels empty, `skipWheels` false: as the Pod
  ran), every Visuals per-frame / customise call runs. Solara 32 parts (27 MeshParts), 4 Roadster wheels (Tyre / RimEdge / RimDisc /
  StarSpoke / HubCap), tyres' lowest y 0.0000, knuckles at the row's points, SpinScale 0.963, ArchMax 1.48, spin 0.7407 rad per stud = 1 / r
  (the other kit cars' sign). Both: 1 head + 1 tail lens with 2 lights, paint on Paint, accent Neon, setInteriorView glass 1 then back,
  4 FLY nozzles down, 4 BOOST anchors, underglow kit from the row. Triangles: bodies 10,536 / 9,288; the Roadster wheels' own on top.
- Wheel gaps (`wheel_gap.py`, tyre solid cylinder at the scaled Roadster width front 0.9346 / rear 1.1423, all seven meshes, 0.02 sampling):
  front 0.1347 at rest, 0.1346 steered +-17.2 deg; rear 0.0738 at rest (the well's inner wall low down: the wider rear tyre). Touch at a rise
  of 0.135 front (also steered) / 0.130 rear -> arch 1.48. No clipping, no number changed for it.
- First person (`fp.py`, glass hidden, phone 57.6 / PC 67.7 / tablet 83.6 deg and +36, pitch -5, 64 x 36 rays):
  Nightfall report eyes pass: 0.0 % above the horizon blocked (0.1 % phone +36), nearest hit 1.465.
  Solara report eyes FAIL on the tablet: 11.3 % / 11.8 % (the painted spine down the canopy's middle, x +-0.2, y 3.08..3.79). Raising, moving
  out to -1.28 or forward to z 0.856 does not fix it; **lowered 0.25 to y 2.623**: phone 8.6 / 6.0 %, PC 9.8 / 7.3 %, tablet 9.9 / 9.4 %,
  nearest hit 1.195, nearest surface any way 0.151 (> near plane 0.1). Margin is thin (9.9 %).
- BODY tab: F2's `f2_check.lua` part item1g (renamed tree `_FC_G`): Nightfall / Solara detail and showcase are turning 3D views of that car;
  their grid cards DO hold a ViewportFrame (the check's "no ViewportFrame" line fails for them by design: no `card` -> Garage.drawCard ->
  ItemPreview 3D). Orbit's sway / turntable read 0.0000 between two steps in that run (not this job's rows; a timing reading, not looked into).
- Seat (`seat.py`; Roadster driver seat in the visual frame: seat (-1.3, 0.95, 0.6), pants y 1.18, head top <= 4.18):
  Nightfall: the body is inside the cabin; a default head top (3.95) is 0.39 under the canopy glass, a MaxHead head 0.16 under; door 1.9 to
  the left; the pants sit 0.57 under the modelled seat hip (1.75) and 0.25 outboard of it: hips inside the seat cushion.
  Solara: pants 0.02 under the seat furniture, 0.14 from the cabin side; the eye height 3.45 is 0.05 under the glass; a default head top
  (3.95) is **0.45 above the canopy** at x -1.3 (glass there 3.50), a MaxHead head 0.66 above: the head pokes through the roof.
  Where it shows: DriverPoseController hides every seated body from outside in third person; KitCar.cameraInside is false, so a passenger
  never sees it either; only TALK shots (your own car) show the driver. No seat offset added (as asked).

## 5. Stills (edit mode, the real path, stock look, a pad at y 1000; the Studio window was restored behind other windows for the captures
and minimized again): `shots\in_game_nightfall_front3q.jpg`, `in_game_nightfall_rear3q.jpg`, `in_game_solara_front3q.jpg`,
`in_game_solara_rear3q.jpg`. The edit camera was put back to Fixed, FOV 70 (its earlier view was not recorded).

## Play test only
The glass darkness in the game's light and at night; Nightfall's hover look (pods 0.6 over the road), FLY jets at the pods and BOOST at the
bezels; the lowered Solara eye (it now looks lower over the bonnet); the rear arch grazing at full compression (0.13 of rise); underglow and
trail placement; tyre marks absent on Nightfall; first-person on a real tablet; the driver through Solara's roof in talk shots; the
placeholder stats and prices; phones.
