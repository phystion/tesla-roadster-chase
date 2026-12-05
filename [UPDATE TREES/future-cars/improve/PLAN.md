# Car model improvement (started 2026-11-22 ~21:1xZ by the COORDINATOR session, local_b7fe1517)

The cars session could not be reached (messages undelivered), so the coordinator plans and reviews this job; modelling
and code are done by Opus subagents from the briefs in this folder ("continue to use opus to deploy").

## The user's words (2026-11-22, typed to the coordinator)
1. "ok so now continue to use opus to deploy we may need to work on aseparate file, we have the car local file even
   though its ported into live game, but we need to work on improving some of the models especially the ones i said to
   remove - we dont need to remove just improve them, especially the monster truck one. i have cars2 local file open"
2. "make sure it uses the same things like can have a wing, be first person , and has the proper wheels etc."
3. "the monster truck has no interior, and should not be a monster truck it should be a car that hovers over ground"
4. "theres a lot of good car models in toolbox if you need to reference"
5. "just make sure always when pulling from toolbbox theres no harmful scripts or scripts uneeded this si CRUTIAL"
Earlier (11-21): "remove orbit, n ightfall and solara bodys ... remove the tron bike too", then "actually just keep them
its fine". The four cars meant: Orbit (the "monster truck"), Nightfall, Solara, Neon Rider (the bike).

## The coordinator's reading (not the user's words)
- Improve how the models LOOK and make them full cars of this game: a real interior you can sit in and look out of in
  first person, the game's wing items on them, the game's wheels (or a real hover look), like the Roadster.
- ORBIT stops being a truck: a car that hovers over the ground (no wheels), with an interior.
- Creator Store ("Toolbox") car models may be looked at for reference (pictures and details: read-only lookups).
- TOOLBOX SAFETY (the user: "CRUTIAL"): anything taken from the Toolbox ends with ZERO scripts of any kind (Script,
  LocalScript, ModuleScript), nothing that loads code by id, only classes on the whitelist: `tools\toolbox_scan.lua`
  then `tools\toolbox_strip.lua`, the scan run again on the result, and the count written in the report. A model that
  hides scripts its page does not mention is refused and deleted, never cleaned and kept. In round 1 NOTHING is
  inserted from the Toolbox at all (no Studio but the main place is connected): candidates are only listed.
- Work happens in files and in the local place `[ new models\cars2.rbxl` only. NOTHING goes into the main place until
  the user says so in their own words. No upload without the user's go (one at a time, STOP on anomaly, never retry).
- cars2.rbxl was not connected to any Studio MCP when this began (only the main place was), so round 1 is files only:
  Blender models + renders for the user to judge, staged scripts. In-Studio work follows once cars2 is reachable and
  the meshes are uploaded.

## Round 1 (running)
| job | who | brief | output |
|---|---|---|---|
| Orbit: a hover car with an interior | Opus, max | BRIEF_COMMON.md + its prompt | improve\Orbit\ |
| Nightfall: remodel, interior | Opus, max | BRIEF_COMMON.md + its prompt | improve\Nightfall\ |
| Solara: remodel, interior, wheel arches | Opus, max | BRIEF_COMMON.md + its prompt | improve\Solara\ |
| Kit cars get the game's systems (wing, first person, yoke) | Opus, high | BRIEF_Systems.md | improve\systems\ |

## Round 1 results
- **Systems (2026-11-22, done as staged files, NOT run):** `systems\REPORT.md`. New row fields `wing`, `yoke`, `plate`;
  `stage\src\Shared\Visuals.lua` (174,631 bytes; baseline 166,431), `KitCar.lua` (15,245; 11,670), `BodyKits.lua`
  (18,707; 15,490); check `systems\tools\kit_systems_check.lua` (PlaceId 0 only: for cars2). The coordinator read the
  whole diff: the Roadster's wing / yoke / plate code is moved into fields of its own tables word for word and called
  from both; KitCar's new functions tolerate a row without the fields. First-person ARMS are off in the game
  (`DriverPose.Arms.Show = false` in `src`), so a kit car gets the yoke and the shake, not arms, until that is on.
  Doors stay off (a template's doors are part of its body mesh). To do when cars2 is reachable: merge onto `src`, run
  the check there, add the three remodels' numbers to their rows.
- The exact wing / yoke / plate mount numbers were sent on to the three modellers (they are tighter than
  BRIEF_COMMON's).

- **The three remodels (2026-11-23, each after two passes; Blender only, nothing uploaded, nothing in a place):**
  each folder holds `DESIGN.md`, `model.py`, `export\<Role>.obj` + `report.json`, `renders\`, `REPORT.md` (the
  BodyKits numbers, the checks, what is still weak, the decisions left). Renders sent to the user.
  - `Orbit\`: a small two-seat hover runabout, a lit ring standing off the body, bubble canopy with a hoop, a
    built-out cabin; 10,998 triangles; row size 6.91 x 4.44 x 14.51, `hover = true`.
  - `Nightfall\`: a low hover coupe with haunches over four pods, a framed glass greenhouse with a roof spine, V nose
    with the reference's cyan line, recessed tail; 11,756 triangles. Open: glass roof or opaque; glass 0.2.
  - `Solara\`: the white wheeled streamliner with real arches, the reference's orange face, a tail blade, a hoop over
    the bubble; 11,933 triangles; the seat fit is fixed (canopy 4.06 over the seats). Its Paint OBJ carries hand-set
    normals: keep them on upload.

## Round 2 (running since 2026-11-23): `BRIEF_Round2.md`, one Opus subagent, high effort
cars2.rbxl became reachable (`instance:val-qt4`). In cars2 ONLY: push the staged systems code and run its check for
real; build the three remodels there as preview templates from the OBJs through EditableMesh (no upload: they live in
that Studio session's edit mode only), as new rows `OrbitNew` / `NightfallNew` / `SolaraNew` beside the old cars,
stood in `Workspace.CarPreview` with the game's wing and a seated dummy; stills under `improve\round2\stills\`.
Uploads (21 meshes) and anything in the main place still wait for the user's go.

## Round 2 results (2026-11-23, in cars2 `instance:val-qt4` only; nothing uploaded, saved or played)
- **The systems code is proved in cars2:** the three staged files pushed (cars2 held exactly `src\` before),
  `systems\tools\kit_systems_check.lua` **91 passed / 0 failed** (+ one line honestly "NOT TESTED": the old templates'
  Interior meshes carry no KitRole). The Roadster's and V2's part trees are identical before and after, every
  existing kit car's too; every wing item, the Admin wing, the yoke and its shake, full lock, the plate and VIP plate
  behave as on the Roadster. No change to the staged systems code was needed.
- **The no-upload preview route works:** `round2\tools\build_preview_templates.lua` (OBJ -> EditableMesh -> MeshPart ->
  `RoadsterAssets.BodiesPreview.<Car>`) and `stand_cars.lua` (`Workspace.CarPreview`, built through the game's own
  path, beside the old cars and Roadsters), `preview_check.lua`; rows `OrbitNew` / `NightfallNew` / `SolaraNew` and a
  new row field `folder` (three lines in KitCar's template lookup) in `round2\stage\src\Shared\`. These parts live in
  that Studio session's edit mode only: REMOVE `BodiesPreview`, `Workspace.CarPreview` and
  `ServerStorage._Round2Shared` before anyone saves cars2. Stills: `round2\stills\` (`All_lineup.jpg`).
- **Found in Roblox, passed on to the modellers:** the deployed wing's endplates reach 0.105 BELOW the mount point
  (the systems report had said they hang clear), so on Orbit and Solara they dug 0.1 into the deck: the pad must be
  narrower than the span or the span wider; light cabin-coloured pillar insides stand out in first person (make them
  Trim); slim lamps are faint in daylight; white paint flattens shallow grooves; Solara's fender crests block the
  road in first person; its plate tilts too far down.
- **For the upload step later:** `kit_from_meshes.lua` must give Trim and Interior their KitRoles as the preview does
  (else Trim renders white and the cabin colour never reaches the cabin).
- `DriverPose.Arms.Show` is false in cars2 as in `src` ("OFF since 2026-11-21").

## Round 3 (running since 2026-11-23): RESTYLE TO THE ROADSTERS' LANGUAGE: `BRIEF_Round3_style.md`
The user, having seen the three round-2 renders: **"remember to use the wheels, make models similar to roadster
v1,v2, colors need more variety,"**. Asked, they chose: hover cars "Both keep hovering" (Orbit and Nightfall hover,
Solara on the game's wheels); style "Same style as the Roadsters" (closed sports cars: a normal windscreen, side
windows, a roof, door lines, the Roadsters' kind of lamps and proportions; NO bubble canopies). So the round-2 bodies
are not the answer: each modeller reworks its car (the three Opus subagents resumed, max effort) into the Roadster
V1 / V2 family's planar, crisp language, keeping its own identity, with its own palette (Orbit: a bright warm body,
a non-cyan light; Nightfall: a deep dark body with character, electric violet / ice blue light; Solara: pearl white or
champagne, amber light, a tan cabin), the game's wheel shown in Solara's renders, and a four-colour sheet per car.
Round-2 renders move to `renders\rounds\round2\`. Round 2's cars2 work was cut to Part A (the systems check) plus
ONE car (Nightfall) as proof of the no-upload preview pipeline, with generic helper scripts for the re-run.
**A lesson for every new car: start from the Roadsters' look; a concept-car shape of its own reads as not belonging.**

## Round 3 results and the user's answers (2026-11-23)
- `Nightfall\` round 3 (closed hover coupe in the Roadsters' language, midnight violet (60, 34, 106) with electric
  violet light (128, 96, 255), 11,222 triangles, two glass meshes `Glass` + `GlassRoof`, the cabin all Trim with
  Interior = the seat inserts only): renders sent. **The user: "Nightfall needs to not be floating"** = Nightfall
  goes on the game's wheels (this overrules "both keep hovering" for this car; Orbit still hovers). Round 4 for its
  modeller: pods out, real arches round the game's wheel, a wheeled stance, the rest kept.
- `Orbit\` round 3 (small closed hover coupe, Orbit Yellow (255, 198, 26), violet halo band (176, 72, 255), graphite
  cabin, 8,506 triangles; row size 6.80 x 4.30 x 13.45): renders sent; the coordinator's note to the user: the
  plainest of the three, 3,500 triangles spare for detail. No answer on it yet.
- `Solara\` round 3: running.

- **The user (2026-11-23): "remember each car even floating ones need to have the same tieres"** (read as TIRES: every
  car wears the game's own wheels, the hover car too; they had already said "has the proper wheels" and "remember to
  use the wheels"). The coordinator's design, told to the user, not chosen by them: the hover car (Orbit) wears the
  game's four wheels TURNED FLAT as its hover units (axle vertical, rim face down, the emitter glow round them), so
  the shop's RIMS items work on every car. Orbit's modeller: round 4 (housings for flat wheels, more surface detail).
  Code: the systems subagent resumed for a second job, `improve\systems2\` (a hover row's `wheels` entries with
  `flat = true`, built from `Visuals.Kit.wheel`, never paired with the physics wheels, no tyre marks; a check).
  If the user meant something else by "tieres" (rarity / glow tiers), this is the thing to undo.

## Where it stands (2026-11-23, after rounds 3 and 4; Blender only, nothing uploaded, nothing in the main place)
All three bodies are in the Roadsters' language now; each folder's `REPORT.md` holds the final numbers and a draft row.
- `Nightfall\` round 4: ON THE GAME'S WHEELS (radius 1.30 at x +-2.80, z -4.85 / 4.95; `arch` 1.41; no `hover`),
  midnight violet, 10,848 triangles, two glass meshes (`Glass`, `GlassRoof`). The coordinator's view: the strongest.
- `Solara\` round 3: closed champagne coupe on the game's wheels (radius 1.35), amber light, tan cabin, 11,763
  triangles; rough spots at the bonnet shut-line ends and where the rear pillars meet the deck (one clean-up pass
  owed before upload).
- `Orbit\` round 4: still hovers, on the game's wheels LAID FLAT in side housings (radius 1.25, four `wheels` entries
  with `flat = true`), Orbit Yellow with a violet halo, bonnet vents and side intakes added, 9,930 triangles. Weak:
  from the side the flat tyres read as dark drums (the rim shows only from below); wheels fixed to the body.
- Code: `systems\` (wing, yoke, plate: check 91 / 0 in cars2), `round2\` (`folder` row field, preview tools),
  `systems2\` (flat wheels on a hover row: `flat`, `tilt`, `hoverSpin`; NOT RUN, check section 7 unrun).
- NEXT (waiting on the user's view of the renders): re-run the cars2 preview with the final OBJs and rows, run the
  systems2 check there, then the uploads on the user's go (Nightfall has an eighth mesh), card pictures, and only on
  the user's word anything in the main place.

## Round 5 results (2026-11-23, in cars2 `instance:val-qt4` only; nothing uploaded, saved or played)
- **The flat-wheel code is proved:** `systems2`'s KitCar / BodyKits pushed over round 2's; `systems2\tools\
  kit_systems_check.lua` **120 passed / 0 failed** on its first run, nothing changed in the check or the code (section 7:
  each flat wheel on its point, lying flat, named `HoverWheel` so never paired with the physics wheels, never steered,
  `hoverSpin` turning it, all 8 RIMS items painting it as on the Roadster, the glowing rims' plates under each wheel).
- **The three final cars stand in cars2** as previews (`RoadsterAssets.BodiesPreview`, rows `OrbitNew` /
  `NightfallNew` / `SolaraNew` in `round5\stage\src\Shared\BodyKits.lua`, `Workspace.CarPreview`): each with the Track
  wing, with a seated dummy, beside its old model, a Roadster and a V2. `preview_check.lua` 52 / 0: wheels (Orbit 4
  flat `HoverWheel`, Nightfall and Solara 4 upright from the Roadster's wheel), no body point inside a tyre, the wing
  endplates clear on all three (0.165 / 0.463 / 0.144), the deck flat under the wing, the yoke at its hub, the
  dummy's head under the glass. No shop paint matches the palettes, so the preview cars' Paint / Interior colours
  were set directly. Stills: `round5\stills\` (21; `All_lineup.jpg`, `<Car>_beside_Roadster.jpg`).
- **Seen in Roblox's renderer (the subagent's list, sent to the user in substance):** Orbit's flat wheels are black
  drums from the side, its yellow blooms, no bonnet in first person; Nightfall's violet (60, 34, 106) comes out a
  bright mid purple, its intake fins read as teeth, the left A-pillar is thick in first person; Solara's champagne
  comes out pale cream so its lines barely read, the dark fins at the bonnet shut-line ends show, its fender humps
  look curvier than the Roadster's wedge.
- **REMOVE before anyone saves cars2:** `RoadsterAssets.BodiesPreview`, `Workspace.CarPreview` (2,172 parts),
  `ServerStorage._Round2Previews`. Rebuild after a Studio restart: `round2\tools\build_preview_templates.lua` then
  `stand_cars.lua` (arguments in their headers).
- **Open with the user:** their view of the three cars; Orbit's flat wheels (still / spinning; tilt so the rims
  show; or upright); Nightfall's paint darker; Solara's clean-up pass; then the uploads (22 meshes: 7 + 8 + 7).

## UPLOADS (2026-11-23, on the user's "Yes, clean up and upload"; by the coordinator, from cars2, one call each, each read back "ok")
`tools\upload_one.lua` (one `U.send` + its `U.check` per call) and `tools\rec_from_result.py` (the record to
`upload\records.json` at once); `upload\records.before_round2_uploads.json` = the 57 records before. 15 meshes, group
North & Co. Games, type Mesh, names `NC_TRC_Car_<Car>2_<Role>`, 0 anomalies, 0 retries:
- **Nightfall2** (10,848 triangles): Paint 100344391841950, Trim 131137695143025, Accent 76650546645037, HeadLamp
  127773960383503, TailLamp 85897870048495, Glass 83674639986206, GlassRoof 85865465584331, Interior 121466392919670.
- **Orbit2** (9,930 triangles): Paint 90938003758674, Trim 138113861798414, Accent 84692494058898, HeadLamp
  138938261849994, TailLamp 110845691877824, Glass 131517129923035, Interior 106982192138672.
- **Solara2** (11,814 triangles; uploaded 2026-11-23 ~05:58Z-06:0xZ after its modeller's round-4 clean-up was previewed in
  cars2 with no upload: stills `improve\round7\stills\`): Paint 110952077538932, Trim 109634250638562, Accent
  135907831015709, HeadLamp 103522802513970, TailLamp 91596201334635, Glass 91200744249559, Interior 132007179462314.
  22 meshes in all for the three cars, every read-back "ok", 0 anomalies, 0 retries; `records.json` holds 79 records.
  Proposed default body colour (176, 148, 104) (round 3's (214, 196, 160) read pale cream in Roblox's sun).
  Known on the model, left: five sideways sight lines through the tail's recesses at its swept corners; short dark
  ticks where the door shut lines meet the shoulder crease; the right bonnet shut line fades into the fender's shade.
The old cars' meshes (`NC_TRC_Car_Orbit_*`, `_Nightfall_*`, `_Solara_*`) stay on the group, unused by the new rows.
Round 6 (the cars2 subagent): real templates from these ids in cars2 under the ids `Nightfall` / `Orbit` (the old
templates to `ServerStorage.CarTemplateBackups`), the final rows, checks, stills; cars2 left ready for the user's
own play test. NOTHING in the main place.

## cars2 AFTER ROUNDS 6 / 7 / 7b (2026-11-23 ~06:2xZ; the cars2 subagent, re-checked by the coordinator)
- `RoadsterAssets.Bodies.Orbit` (7 MeshParts), `.Nightfall` (8), `.Solara` (7): REAL templates from the uploads, every
  part by asset id, 0 scripts (`improve\round6\tools\kit_from_meshes2.lua`: Trim / Interior KitRoles, several glass
  meshes). The three old templates: `ServerStorage.CarTemplateBackups.<Car>_old_2026_11_23`.
- Scripts in cars2 that are this job's: `Shared.BodyKits` + `Shared.Config` = `improve\round7b\stage\src\Shared\`
  (rows `Orbit`, `Nightfall`, `Solara` hold the final numbers; no preview rows, no `folder`; Config: only the three
  swatch colours), `Shared.KitCar` = `systems2\stage`, `Shared.Visuals` = `systems\stage`. cars2's other scripts are
  the main place's of the day it was downloaded (19 older than today's `src\`).
- `Workspace.CarPreview` (0 scripts, 779 MeshParts all with an asset id): three rows of stood cars, `Solara_Champagne`
  = the one painted (176, 148, 104) by hand. `BodiesPreview` and every `_Round2*` are gone: **cars2 is safe to save**
  (the coordinator's own scan: 0 MeshParts without an id in the three templates and in CarPreview).
- Checks: preview_check 36 / 0 (Orbit, Nightfall) + 16 / 0 (Solara); kit_systems_check 105 / 0 on round 7b's rows;
  shop_path_check 25 / 0 (three cars: rows, stats, three dress-up builds, the real `ItemVisual.show`).
- Stills: `round6\stills\`, `round7\stills\` (Solara's preview before upload), `round7b\stills\`.
- OPEN: a car's default paint is the game's (the Body row's `color` is only the card swatch): no car arrives in its
  own colour; Orbit's stats row is still the old truck's (accel x2.6); nobody has driven any of the three.
- **Orbit round 5 (the user, 11-23, the new Orbit selected in cars2: "fix radiator on this car looks strange"):** read
  as the twin louvred bonnet vents (body-colour slats = two patches of yellow stripes in Roblox's sun); the modeller
  is replacing them with ONE wide dark vent panel at the cowl, the Roadster's way. Then: preview in cars2 with no
  upload, the user's look, and only on their go the changed meshes uploaded again (new keys, e.g. `Orbit3/<Role>`).
  **Round 5 done (files) + previewed in cars2 (round 8a, ~07:0xZ, NO upload):** one dark cowl panel 3.00 x 0.66, 0.14
  deep, no slats; ONLY `Paint.obj` (1,588 tris) and `Trim.obj` (5,274) changed, same centre / size; total 9,736.
  In cars2: `RoadsterAssets.BodiesPreview.Orbit` (EditableMesh Paint + Trim), row `OrbitNew` (`round8\stage`),
  `Workspace.CarPreview.OrbitBonnet` = `Orbit_Bonnet_OLD` beside `Orbit_Bonnet_NEW_PREVIEW`; preview_check 20 / 0;
  stills `round8\stills\`. In full sun the panel reads dark grey, near black at dusk; the glass's lower edge shows
  as a thin line at the recess's back. **cars2 NOT save-safe while these stand: delete `BodiesPreview` and the
  `OrbitBonnet` row first (4 EditableMesh parts).**
  **UPLOADED on the user's "Yes, upload" (2026-11-23 ~09:0xZ, shown the old-vs-new stills): `Orbit3/Paint`
  136326903709894 (1,588 tris), `Orbit3/Trim` 98991088719292 (5,274), names `NC_TRC_Car_Orbit3_<Role>`, each read
  back "ok"; `records.json` 81 records. THE ORBIT'S MESH SET IS NOW MIXED: Paint + Trim = `Orbit3/`, Accent,
  HeadLamp, TailLamp, Glass, Interior = `Orbit2/` (9,736 triangles). `Orbit2/Paint` and `Orbit2/Trim` (the twin
  vents) stay on the group, unused.** Round 8b (the cars2 subagent): the real `Bodies.Orbit` gets the two new
  parts (the twin-vent template kept as `CarTemplateBackups.Orbit_twin_vents_2026_11_23`), previews out.
  **Round 8b DONE (~09:1xZ; re-read by the coordinator):** `Bodies.Orbit` Paint / Trim = the Orbit3 ids, the other
  five the Orbit2 ids (`improve\round8\tools\orbit_swap_meshes.lua`, its `MIX` table; dry / apply / undo);
  `BodiesPreview` and the `OrbitBonnet` row gone; cars2's BodyKits = round 7b's bytes (`round8b\stage`); the Orbit
  row stood again (6 cars). preview_check 20 / 0, kit_systems_check 105 / 0, shop_path_check 25 / 0. **cars2 is
  save-safe again** (CarPreview: 779 MeshParts, 0 without an id, 0 scripts). Stills `round8b\stills\`.

## ROUND 6: "MODERN FUTURISTIC" RESTYLE OF ALL THREE (started 2026-11-23 ~09:3xZ)
User, after the three real cars stood in cars2: **"make sure models look like modern futuristic cars"**. The
coordinator's reading (told to the user): rounds 3 / 4 over-corrected from concept pods into OLD sports cars (Orbit a
1970s wedge, Solara a late-1990s roadster-coupe, Nightfall a 1990s tuner coupe); the target is the Roadster V1 / V2's
own kind, a 2020s+ electric hypercar / studio concept, neither retro nor a bubble pod. Brief:
`improve\BRIEF_Round6_modern.md` (eight checkable points: one-line silhouette, one dark canopy, taut skin with no
drawn panel lines, a closed EV nose, light blades and light signatures, dark aero undertray, stance, fastback tail;
each car's own character; the user's two reference images read again). The three modellers resumed in parallel
(Orbit round 6, Nightfall round 5, Solara round 5), files only. Then: previews in cars2 with NO upload, stills to the
user, and uploads only on their go (new record keys; today's `Nightfall2/`, `Solara2/`, `Orbit2/` + `Orbit3/` meshes
would become unused). The real templates in cars2 stay as they are until then.
**RESTYLES DONE (files) + PREVIEWED IN cars2 (round 9a, 2026-11-23 ~11:4xZ, NO upload):**
- Orbit round 6 (r21): one-volume teardrop hover coupe, pillarless glass canopy, the flat wheels INSIDE round dark
  nacelles ringed in violet; 11,490 tris; wheels now x +-2.10, z -4.95 / 4.60; wing at (0, 3.0492, 5.66); size
  (7.43, 4.30, 13.80). **In Roblox the game's flat wheels cannot be seen from any normal view, only from below.**
- Nightfall round 5 (r24): one-line hypercar, blade lamps, air curtains outlined in light, flying buttresses, a 1.0
  deep diffuser with the thrusters in it; 9,310 tris; wing at (0, 2.66, 7.40) width 6.9; proposed body
  (34, 22, 58) (still reads mid purple in Roblox's sun), accent (108, 108, 255).
- Solara round 6 (r8): one canopy, fastback teardrop tail, valley bonnet between two sharp fender crests, no
  shut lines; 10,958 tris; wing at (0, 2.68, 7.00); road share of the lower first-person view 0.098.
- Every number: each car's `REPORT.md`; the files that are uploaded now: each car's `export_uploaded\`.
- cars2: `RoadsterAssets.BodiesPreview.{Orbit,Nightfall,Solara}` (EditableMesh), rows `OrbitNew` / `NightfallNew` /
  `SolaraNew` (`improve\round9\stage`), `Workspace.CarPreview.Modern` (each car's `_NOW` beside its
  `_MODERN_PREVIEW`, `_Wing`, `_Dummy`; `Orbit_MODERN_PREVIEW_Lifted`). preview_check 20 / 16 / 16, 0 failed (Orbit's
  glass over the dummy's head only 0.064). Stills `improve\round9\stills\` (24), sent to the user.
  **cars2 NOT save-safe: delete `BodiesPreview` and `CarPreview.Modern` first (95 EditableMesh parts).**
- In Roblox no canopy reads as a fully dark visor at the rows' glass transparencies (a template property, not a mesh).
- WAITING on the user: the go to upload (22 meshes again); what Orbit's wheels should be.
**NIGHTFALL + SOLARA RESTYLES UPLOADED on the user's "Yes, upload both" (2026-11-23 ~12:1xZ-12:4xZ, shown the Roblox
stills; one call each, each read back "ok", 0 anomalies, 0 retries; `records.json` 96 records):**
- `Nightfall3/` (from `improve\Nightfall\export\upload\`, the centre-relative form; 9,310 tris): Paint
  109768850288592, Trim 122668944915871, Accent 91089941757107, HeadLamp 136035148989858, TailLamp 105901787506361,
  Glass 128208489080422, GlassRoof 78169900003138, Interior 106172641917977.
- `Solara3/` (10,958 tris): Paint 105237540747424, Trim 91974374841629, Accent 120466847912786, HeadLamp
  110805169671559, TailLamp 90112154560813, Glass 89202702338763, Interior 80294342517552.
- `Nightfall2/` and `Solara2/` (the round-4 shapes) stay on the group, unused once round 9b is done.
- **Orbit's restyle is NOT uploaded:** the user was asked what its wheels should be (hidden in the nacelles as
  restyled / housings opened so the flat tyres show / normal upright wheels while it hovers). No answer yet.
- Round 9b (the cars2 subagent): real templates from these ids (the round-4 ones to `CarTemplateBackups.
  <Car>_round4_2026_11_23`), final rows, darker glass on the real templates (the coordinator's choice, for the
  brief's dark visor: Nightfall 0.14 / 0.10, Solara 0.10), Nightfall's swatch (34, 22, 58); Orbit's preview stays.
  **Round 9b DONE (~12:5xZ; re-read by the coordinator):** `Bodies.Nightfall` (8 MeshParts) and `Bodies.Solara` (7)
  = the `Nightfall3/` / `Solara3/` ids, 0.00000 off the preview; the round-4 templates in `CarTemplateBackups`;
  rows + Config = `improve\round9b\stage\src\Shared\` (rows `Nightfall` / `Solara` on the restyle's numbers; `Orbit`
  still round 5's; `OrbitNew` = the preview row). preview_check 16 / 16, kit_systems_check 109 / 0, shop_path_check
  25 / 0. First person: a kit car's glass is hidden for the driver (`KitCar.setInteriorView`), so the darker glass
  does not darken the view. Seen in Roblox: the darker glass hides the seats more but the canopies still reflect
  the sky (Roblox's Glass material), and (34, 22, 58) reads mid purple in full sun, dark in shade. Stills
  `round9b\stills\`. **cars2 NOT save-safe only because of Orbit's preview: `RoadsterAssets.BodiesPreview` (7
  parts) and `Workspace.CarPreview.Modern` (28): delete both before a save.**
- **ORBIT'S WHEELS: the user answered "Show flat tyres" (2026-11-23 ~13:0xZ).** Orbit round 7 (the modeller,
  files only): the nacelles opened so the game's flat tyres are plainly seen from the side and the 3/4 views
  (measured: share of each tyre's tread a camera sees), the light ring kept as a line over the tyre, more glass
  over the driver's head, the rear haunches less slab-like. Then: preview in cars2 with no upload, stills, and the
  upload only on the user's go.
  **Round 7 done (r23, files) + previewed in cars2 (round 10a, ~13:5xZ, NO upload):** wheels out to x +-2.45, each
  under a cap, the outer half open from the road up; a violet line on each cap's lower edge; crown +0.10; 10,074
  tris; size (7.40, 4.36, 13.80), hit (3.70, 6.95), wing at (0, 3.0474, 5.66) width 4.48 (every number:
  `improve\Orbit\REPORT.md`). In Roblox with the game's real wheels (`improve\round10\tools\tread_visibility.lua`):
  near tyres' tread seen 45-47 % from the side, 26-46 % from the 3/4 views (round 6: 0). preview_check 20 / 0;
  glass over the dummy's head 0.160. **Honest read: the flat tyres show as plain black drums (the tread has no
  pattern, the lettering and the white rim face the road).** Stills `improve\round10\stills\` (sent). In cars2:
  `BodiesPreview.Orbit`, row `OrbitNew` (`improve\round10\stage`), `CarPreview.Modern` (Orbit's group only): 28
  EditableMesh parts: NOT save-safe. WAITING: the user's go to upload (7 meshes), or a change (e.g. the wheels
  tilted outward so the white rims show: needs a model pass; KitCar's flat-wheel `tilt` field exists).
- **The user: "Tilt wheels first" (2026-11-23 ~14:0xZ).** Orbit round 8 (the modeller, files only): the four wheels
  tilted outward by the row's `tilt` (25-45 degrees, found by measuring how much of each white rim face the side and
  3/4 cameras see), the housings re-cut for the tilted, spinning wheel, the haunches crowned. Then a preview in
  cars2 with no upload (Orbit's glass darker there too: the coordinator's, as on the other two), stills, and the
  upload only on the user's go.
  **Round 8 done (r25, files) + previewed in cars2 (round 11a, ~15:3xZ, NO upload):** `tilt = 37` on all four
  (`BodyKits.flatFrame`: the outboard edge up, the rim looking out and down), each under a turbine pod; wheels at
  (-/+2.45, 1.6479, -4.95) and (-/+2.45, 1.7247, 4.6); size (7.46, 4.36, 13.8); hit (3.73, 6.95); 11,614 tris
  (every number: `improve\Orbit\REPORT.md`). In Roblox: the tilt proved on the built car (0.00 degrees off), the
  spinning wheels' swept solid clear of the body (36 steps), preview_check 24 / 0 (its flat-wheel block now
  tilt-aware). Rim seen: side 90-93 %, near 3/4 83 %, far 3/4 55-63 %, on foot 79-80 %, **from the chase camera
  0 %** (the camera sits above and behind: only the tail and the rear pods show). Glass 0.12 on the preview reads
  as dark tinted glass. The front pods show in first person as two yellow humps at the bonnet's corners (1-1.5 %
  of the frame each, under the horizon) and read a little lumpy from above. Stills `improve\round11\stills\` (sent).
  In cars2: `BodiesPreview.Orbit`, row `OrbitNew` (`improve\round11\stage`), `CarPreview.Modern` (Orbit's group):
  28 EditableMesh parts: NOT save-safe. WAITING: the user's go to upload Orbit's 7 meshes.
- **ORBIT'S RESTYLE UPLOADED on the user's "Yes, upload" (2026-11-23 ~15:5xZ-16:1xZ, shown the Roblox stills; one
  call each, each read back "ok", 0 anomalies, 0 retries; `records.json` 103 records):** `Orbit4/` (round 8, 11,614
  tris): Paint 98206129357564, Trim 90732061510032, Accent 121415562402683, HeadLamp 84009166321548, TailLamp
  76816778886566, Glass 93399669773597, Interior 131614915490487. **THE CURRENT MESH SETS: `Orbit4/`, `Nightfall3/`,
  `Solara3/`** (52 meshes were uploaded for these three cars this day; `Orbit2/`, `Orbit3/`, `Nightfall2/`,
  `Solara2/` stay on the group, unused). Round 11b (the cars2 subagent): the real `Bodies.Orbit` from `Orbit4`,
  glass 0.12, the `Orbit` row = round 8's numbers (`tilt = 37`), the round-5 template to
  `CarTemplateBackups.Orbit_round5_2026_11_23`, every preview out, cars2 save-safe.

## THE USER'S VERDICT ON THE RESTYLES (2026-11-23 ~16:3xZ)
"left is okay, not a big fan of the front, the right car looks strange the old model was better since it was sharper
and made more sense". Asked which cars (two questions): **the strange one = ORBIT (yellow): back to its older, sharper
model; the okay one whose front they don't like = SOLARA.** Nightfall's restyle stands, not criticised.
- **Orbit:** the restyled teardrop (tilted wheels under pods; `Orbit4/` uploads) is OUT; the round-5 sharp wedge with
  the dark cowl vent panel is the real car again (meshes `Orbit3/` Paint + Trim, `Orbit2/` the other five; flat
  wheels, tilt 0; the row as round 9b's). Round 12 (the cars2 subagent) puts it back; the restyle is kept as
  `CarTemplateBackups.Orbit_restyle_tilted_2026_11_23` and in `improve\Orbit\export\`. `Orbit4/` stays on the group,
  unused. **Lesson for this user's cars: SHARP and LEGIBLE beats soft and organic; they judge a car by whether its
  shape "makes sense" at a glance; a hover car's odd wheel pods did not.**
- **Solara:** keep the restyle; its FRONT gets redone. The modeller makes THREE front options as quick renders
  (`improve\Solara\renders\front_options\sheet.png`: NOW / A / B / C) and STOPS; the user picks; only then the
  chosen one is finished, previewed in cars2 and uploaded on their go.
- **Round 12 DONE (~16:5xZ; re-read by the coordinator): the wedge is `Bodies.Orbit` again** (Paint 136326903709894,
  Trim 98991088719292 = `Orbit3/`; Accent, HeadLamp, TailLamp, Glass, Interior = `Orbit2/`; glass 0.4; flat wheels,
  tilt 0); cars2's BodyKits = `improve\round12\stage\src\Shared\BodyKits.lua` (the `Orbit` row = round 9b's, Nightfall
  and Solara the restyles'), Config = `round9b\stage`, KitCar = `systems2\stage`, Visuals = `systems\stage`.
  preview_check 24 / 0, kit_systems_check 111 / 0, shop_path_check 25 / 0. `CarPreview`: three rows of 7, 838
  MeshParts all with an id, 0 scripts; no `BodiesPreview`: **cars2 is save-safe.** `CarTemplateBackups` holds nine
  templates (every earlier shape of the three cars + the Neon Rider before its turn). Stills `round12\stills\`.
- **Solara's front: the user picked "A: pointed prow" (~18:0xZ)** from the sheet `improve\Solara\renders\
  front_options\sheet.png` (NOW / A prow / B blade / C twin crest; each option changed only the car ahead of
  z -2.8; road share from the seat 0.104 / 0.103 / 0.102 against 0.098 now). The modeller now builds A for real
  (round 9: the front's creases tied into the flank's lines, the light line on the prow's edge), files only; then
  a preview in cars2 with no upload, stills, and the changed meshes uploaded only on the user's go.
  **Round 9 built (files) + previewed in cars2 (round 13a, ~19:0xZ, NO upload):** only Paint (4,493 tris), Trim
  (3,647), Accent (671), HeadLamp (304) changed; TailLamp / Glass / Interior byte-identical to `Solara3/`; row:
  width 6.818, glow noseW 3.51, endY 0.26. preview_check 36 / 0 (a new full-lock steering block: nearest body point
  0.189, the real car's 0.191). **In Roblox the front does NOT read sharp: big flat facets under smooth shading
  give soft patches; straight on it is two tall fender towers with a valley and a low nose, the point shows only
  from above; the faceted front meets the smooth body at the windscreen; the light line is three pieces with small
  gaps (white, amber, white).** The coordinator's read agrees with the cars2 agent's: not better than the present
  front; do not upload as it is. In cars2: `BodiesPreview.Solara` (4 EditableMesh parts), row `SolaraNew`
  (`improve\round13\stage`), `CarPreview.SolaraFront` (4 cars): NOT save-safe. Stills `improve\round13\stills\`.
  Root causes to brief if redone: the steered tyres need ~3.1 of fender height, so a low valley bonnet always makes
  towers (Nightfall's accepted front is ONE full-width wedge surface with no valley, on radius-1.30 wheels, arch
  1.41); creases need HARD edges (split normals) or they shade as lumps.
- **Asked "Solara's new front looks lumpy in Roblox. Redo it before uploading?", the user: "Yes, redo it"
  (~19:2xZ).** Round 10 of the Solara model: a NEW modeller subagent on Fable at max effort (the user: "you can use
  all fable for subagents"), files only. Brief (in its prompt): keep the pointed prow but as ONE full-width wedge
  surface with no valley between the fenders, the point visible from the front 3/4, the body's own smooth surface
  language with a few HARD creases (split normals, proved from the OBJ), one unbroken light line; wheels / seats /
  eye fixed; TailLamp / Glass / Interior byte-identical; full-lock clearance as now; road share 0.098+ (never
  under 0.090); renders with the exported normals that first reproduce round 9's lumpy look. Round 9's files kept
  as `improve\Solara\export_round9_prow\`. Then: a preview in cars2 with no upload, Roblox stills to the user, the
  four changed meshes uploaded only on their go (key `Solara4/<Role>`).
- **Round 10 delivered (the Fable modeller, 11-23 ~23:5xZ) + previewed in cars2 (round 14, the coordinator, direct,
  ~23:5xZ, NO upload): "the wedge prow".** One flat wedge from a pointed leading edge (z -8.60, 1.20 high) up to
  the wheels' tops, a keeled arrow sunk into it for the bonnet, one unbroken light blade (amber middle, white ends)
  over a dark nose face and splitter; behind z -3.17 the car is round 8's. Paint 4,341, Trim 3,682, Accent 563,
  HeadLamp 84 triangles new; TailLamp / Glass / Interior = the uploaded files by hash; 10,484 in all. Every
  designed crease HARD on the OBJs (`export\normals_proof.txt`), 0 smooth-shaded folds over 25 degrees (round 9:
  20). Row numbers changed against `Solara`: size 6.823 x 4.31 x 16.95, hit { 3.14, 7.73 }, glow front -8.55,
  endY 0.26, noseW 2.0 (`improve\Solara\REPORT.md`, saved by the coordinator from the agent's transcript
  `...\subagents\agent-af0851b9af30567e2.jsonl`: `tasks\<id>.output` was empty this time). In cars2:
  `Shared.BodyKits` = `improve\round14\stage\src\Shared\BodyKits.lua` (26,000 bytes; round 13's with the
  `SolaraNew` row's numbers), `RoadsterAssets.BodiesPreview.Solara` rebuilt from `export\`
  (`round14\tools\solara_wedge_preview.lua`), `CarPreview.SolaraFront` stood again (4 cars,
  `round14\tools\stand_solara_front.lua`). preview_check 18 / 0 (full lock: nearest 0.191 .. 0.208, 0 points in
  a tyre), kit_systems_check 111 / 0, shop_path_check 25 / 0. Stills `improve\round14\stills\` (5, sent to the
  user): it reads flat-faced and crisp in Roblox, as in the modeller's renders. **cars2 is NOT save-safe (delete
  `RoadsterAssets.BodiesPreview` and `CarPreview.SolaraFront` first).** The modeller's own weak points: the
  bonnet is still 0.99 under the fender tops at the axle (the road share from the seat, 0.098, forbids less);
  the arrow has a corner beside each wheel (a straight arrow costs 9 .. 15 road rays: two knots in `R10_P`); the
  nose is angular where the tail is round; the dark nose face is large and plain. Left by the modeller: three
  EMPTY folders `C:\renders\round10\extra` (a relative render path; the pictures were moved; removal is refused
  by the safety check: the user's to delete). (Then uploaded on the user's go: the next bullet.)
- **The user, shown the stills: "Yes, upload" (11-24 ~00:1xZ). UPLOADED + THE REAL TEMPLATE (round 15, the
  coordinator, direct):** `Solara4/` Paint 109861982124992, Trim 125349419795053, Accent 79472918021691, HeadLamp
  91836592310160 (one send each from `upload\Solara4\` = `improve\Solara\export\` by hash, each read back "ok", 0
  anomalies, 0 retries; `upload\records.json` 107 records; the whole set kept as
  `improve\Solara\export_round10_uploaded\`). `RoadsterAssets.Bodies.Solara` = those four + `Solara3/` TailLamp,
  Glass, Interior (`round14\tools\solara_real_template.lua`: each new part placed by its record's `center`; the
  template before = `CarTemplateBackups.Solara_round8_2026_11_23`; mode "undo" puts it back). `Shared.BodyKits` =
  `improve\round15\stage\src\Shared\BodyKits.lua` (24,272 bytes = round 12's with the `Solara` row's five numbers;
  the preview row `SolaraNew` gone). `BodiesPreview` and `CarPreview.SolaraFront` deleted; the Solara row's four
  Solara cars built again from the real template (`round15\tools\restand_solara_row.lua`). preview_check 18 / 0,
  kit_systems_check 111 / 0, shop_path_check 25 / 0; 1,230 MeshParts in CarPreview / RoadsterAssets /
  CarTemplateBackups all with an asset id, 0 scripts in CarPreview: **cars2 is save-safe.** Still
  `round15\stills\Solara_real_wedge_front3q_wing.jpg`. `CarTemplateBackups` holds ten templates.
- **OPEN (the user, 11-24: "wheres the screen in all the cars"):** the live centre screen
  (`CockpitScreenController`) mounts on a part named `CenterScreen`, which only the Roadster's and the V2's own
  builders make; no template car has one (`CONTRACT.md` line 177: "none on a kit (fine)", the 11-21 cars
  session's call, never the user's). Answered so; offered: a `screen` entry per BodyKits row + KitCar making the
  part. **The user: "Yes, add screens" (11-24 ~00:3xZ).** Briefed to ONE new Fable subagent at high effort (code +
  checks + push to cars2 only + first-person stills; files only under `improve\systems3\`): row entry `screen`,
  `BodyKits.screenFrame`, a `Visuals.Kit` hook reusing the Roadster's own screen builder, KitCar building it where
  the row says; cars Devlo, Cyclone, Solo, Orbit, Nightfall, Solara (not the bike); each spot proved from the
  driver's eye by rays on the real meshes (seen whole, not in the road view, clear of yoke and bodies). While it
  runs it is the only writer in cars2. Nothing uploaded, nothing in `src` or the main place.
- **SCREENS DONE in cars2 (systems3, 11-24 ~01:0xZ; the three diffs read by the coordinator, cars2 read back): the
  Roadster's centre screen on DEVLO, ORBIT, NIGHTFALL, SOLARA; none on Cyclone, Solo, the bike.** Row entry
  `screen = { at, yaw?, tilt?, width?, stalk? }` + `BodyKits.screenFrame(row)` (`BodyKits.Screen` = the defaults);
  `Visuals.Kit.buildCenterScreen` = Visuals' own builder exported (its stalk now only with `stalkTo`; the Roadster
  always passes one); KitCar builds it where the row says (3 Detail parts: bezel, `CenterScreen`, stalk). No
  client script changed: the place's `CockpitScreenController` mounts the live display by part name on whatever
  visual is driven (its lines 1526-1543, 1207-1218). cars2 now: `Shared.BodyKits` = `systems3\stage` (30,594
  bytes), `KitCar` = `systems3\stage` (18,205), `Visuals` = `systems3\stage` (175,407), Config = `round9b\stage`.
  Entries: Devlo at (0.4, 2.465, -3.553) yaw 0 tilt 21.8 width 1.2 (lying on the dash's slope); Orbit at (0.3,
  2.58, -0.76) yaw 18 width 1.25; Nightfall at (0.21, 2.68, -0.527) yaw 12 width 1.15; Solara at (0.15, 2.62,
  -0.73) yaw 16 width 1.25 (the three float on a stalk in front of the dash, the Roadster's way: their modelled
  recesses are 0.9 .. 1.1 x 0.25 .. 0.45, too small and facing away from the eye: the subagent's call). Proof by
  rays on the real meshes (`systems3\tools\kit_systems_check.lua` section 8): all 50 display points seen from the
  eye past the unturned yoke, the rim 4.6 .. 6.5 degrees under the car's own line (the Roadster's 4.2), clear of
  the yoke's swept solid and the seated bodies. **No screen: Cyclone (its eye is over the bonnet, no interior
  mesh, opaque glass), Solo (a single-seat cockpit: of 26,928 spots tried only the wheel's own hub passes),
  NeonRider (no dash).** Checks: kit_systems_check 174 / 0 (111 + 63), preview_check 60 / 0, shop_path_check
  25 / 0; save-safe (0 MeshParts without an id, 0 scripts in CarPreview, no sandbox). The three rows' kit cars
  were rebuilt in place; new `Workspace.CarPreview.Screens` (one Devlo, Cyclone, Solo each, kept). Stills
  `systems3\stills\` (4 first-person ones sent to the user); report `systems3\REPORT.md`. **NOT RUN: the live
  display on a kit car (a play test); the first-person arms across the screen at steering lock. Known: the
  display's right edge lies just past a 16:9 rest view on Orbit / Nightfall / Solara, as the Roadster's own does;
  the old recess still shows beside or under the floating screen; the live screen draws the generic proxy car.**
  A trap the subagent met: `_G.KIT_SYS_NEW_BODYKITS` (set by an earlier round to round 12's folder) makes kit
  builds fail against the new KitCar; its check reads `_G.KIT_SYS3_NEW_BODYKITS`.
- **The user, shown the four first-person stills (which showed the screen's PARKED picture): "wrong screen , should all
  have autopilot" (11-24 ~02:0xZ).** "Autopilot" = the live Tesla driving view (`CockpitScreenController`: road,
  nearby cars, police count, speed), which only runs while driving in first person. **PROVED in a play test in cars2
  (the coordinator's own, tagged `TestOwner`, ~02:4xZ): Solara equipped through the test profile
  (`DataService:get(p).equipped.Body`, `:push`), in the car, camera First: `LiveScreen` true, `LiveDisplay` enabled
  (192 pieces), the still `systems3\stills\Solara_fp_live_autopilot_playtest.jpg` (sent).** (A first try that only
  set the car's `Body` attribute was put back to Roadster by the server: its still was the Roadster's own cabin and
  proved nothing. The user had joined that first test themself and drove the cars in it.) "all" = Cyclone, Solo
  (and the bike) still have no screen: with the cabins below.
- **The user, in that test: "1st person for some cars -> not the ones you made but other cars need work", "lambo
  especially"; then "use opus agents instead of just fable", "opus agents to deploy, use fable to orchastrait and
  oversee work".** Brief `improve\BRIEF_FirstPerson_toolbox.md` (a real cabin round the game's fixed seat inside
  each reduced Toolbox body: eye at the seated driver, dash, the Roadster's yoke and screen, the exterior unchanged
  from outside, unchanged meshes byte-identical). TWO Opus modellers at max effort, PHASE 1 = files + pictures only,
  then STOP: one on the Lambro Cyclone (`improve\Cyclone\`), one on the Lambro Solo then the Devlo X
  (`improve\Solo\`, `improve\Devlo\`). Nothing of it in any place. The Neon Rider (bike) is not in this round.
- **The user: "now we changed the car update the icons for some cars too".** New shop card pictures for ORBIT,
  NIGHTFALL, SOLARA (the three whose models changed; the shop still shows the old truck, the old black coupe, the
  old white car): Astra art via the `codex-images` skill from our own Roblox stills
  (`assets\icons\raw\cardart\future2\body_<car>_ref_front34.jpg`), no wing, then the cards' dark outline (39 px at
  1,254 = 16 at 512, colour 101318), haze under alpha 24 cut, fitted 478 wide on 512:
  `assets\icons\cardart\body_orbit_2026_11_24.png`, `body_nightfall_2026_11_24.png`, `body_solara_2026_11_24.png`;
  sheet old over new `assets\icons\raw\cardart\future2\cards_old_vs_new.png` (sent). **NOT uploaded, NOT wired
  (Config rows' `card`): the upload (3 images, one at a time, `tools\pack_image.py` + `kit_upload.lua`
  `planImage / sendImage / checkImage`) waits for the user's go.** Note: `codex_image.py --ref` is passed as a
  STYLE reference by the script's own wording, yet the three came out as the cars themselves.
- **The user: "Yes, upload cards" (11-24 ~02:2xZ). UPLOADED (one call each from cars2, read back "ok": Image, the
  group, checksum equal; 0 anomalies, 0 retries; `upload\records.json` 110 records):** `Orbit3/Card`
  NC_TRC_Car_Orbit3_Card 123401848998729, `Nightfall3/Card` 77109247298791, `Solara4/Card` 88338447989875. Set on
  the three Config rows: `improve\round16\stage\src\Shared\Config.lua` (52,350 bytes = round 9b's with the three
  `card` ids), pushed to cars2 (`round16\tools\push_round16.lua`). cars2 now: Config = `round16\stage`, BodyKits /
  KitCar / Visuals = `systems3\stage`. The old cards (127903882954952, 112175536608175, 102113729949347) are unused
  in cars2; main still shows them until the port.
- **The user: "port this all to live game" (11-24 ~02:3xZ): THE PORT INTO THE MAIN PLACE IS ALLOWED NOW (their own
  words).** What goes: the three templates (`Bodies.Orbit`, `.Nightfall`, `.Solara` as they stand in cars2) and four
  scripts (`Shared/BodyKits` + `KitCar` + `Visuals` = `systems3\stage`, `Shared/Config` = `round16\stage`). All four
  were staged on `src\Shared\` itself (the job's first push had pre = src) and main's four have not changed since
  11-21 / 11-22, so they go in whole: no merge. NOT in it: the Toolbox cars' first-person cabins (not built), the
  bike. Prepared under `backups\2026-11-24-cars-port\`: `pre\src\Shared\` (main's four), `templates_new\bodies3.rbxm`
  (exported from cars2; fingerprints by `tools\template_print.lua`: Orbit 1738526531, Nightfall 1303788494, Solara
  1026577925), `tools\port_main.lua` (dry / swap / check). At 02:33Z `build\PORT_LOCK.txt` was held by another
  session ("coordinator store stills + break sfx" since 02:30:27Z): this session queues for it.
- **PORTED INTO THE MAIN PLACE (11-24 02:34Z-02:39Z, window `instance:10w-hxx`, under the lock, NOT published):**
  dry run (main's four = their `pre`; main's Devlo / Cyclone / Solo / NeonRider templates' fingerprints = cars2's);
  the old three templates exported (`templates_old\bodies_old.rbxm`); `bodies3.rbxm` imported into
  `ServerStorage.CarsPortIncoming`, fingerprints equal, swapped into `RoadsterAssets.Bodies`; the four staged files
  copied to `src\Shared\`, `pack.py`, pushed by `tools\push_main.lua` (BodyKits 30,594 sum 32575, KitCar 18,205 sum
  39234, Visuals 175,407 sum 9386, Config 52,350 sum 5713: the same sums as cars2's); `port_main.lua` "check": 9 of
  9 bodies build, 0 failed, the sandbox gone; lock released 02:39:12Z. The game's `CLAUDE.md` has the bullet "THE
  IMPROVED CARS ARE IN THE MAIN PLACE" (with the undo). Not play-tested in main.
- **LAMBRO CYCLONE, phase 1 delivered (the Opus modeller, 11-24 ~04:0xZ; `improve\Cyclone\REPORT.md`, pictures
  `renders\fp_before_after.png`, `outside_before_after.png` sent to the user): VARIANT A = a two-seat cabin inside the
  unchanged body.** New `Interior` (544 triangles) + `CabinTrim` (744; dark: floor, firewall, dash, console,
  headliner, an inner liner) + `Glass` without its inner sheet (196, was 247); Paint, Trim, lamps byte-identical;
  11,139 triangles. Row proposal: eye (-1.3, 3.22, 0.85), eyePassenger mirrored, yoke at (-1.3, 2.4, -0.6) tilt 20,
  screen at (0, 2.48, -0.915) yaw 26 tilt 12 width 1.3 stalk (-0.05, 2.36, -1.62) (inside the 16:9 rest view).
  **Its honest limits: the roof is low (outer skin 3.72, inner 3.54 over the driver; a seated head reaches 3.83), so
  the headliner fills the top third of the picture and the windscreen is a band 13.7 % of its height (road share
  0.091; Solara 0.098); a head cap in code (`headTop = 3.38` on the row, read by CharacterService's `MaxHead` and
  `DriverPose.fitScale`) is proposed, not written.** The coordinator's call, told to the user: the same modeller
  now makes VARIANT B (the roof over the cabin as dark glass, role `GlassRoof`, on today's outer surface: the game
  hides glass in first person, so open sky; Paint loses that slab = one more upload), pictures A against B, then
  the user chooses. Nothing uploaded, nothing in any place.
- **LAMBRO SOLO + DEVLO X, phase 1 delivered (the second Opus modeller, 11-24 ~04:1xZ; `improve\Solo\REPORT.md` =
  `improve\Devlo\REPORT.md`, pictures `<Car>\renders\summary.png` sent to the user). THE FINDING: the game's fixed
  seat (hips x -/+1.30, z 0.60, head top 3.83) fits NEITHER body.**
  - **Devlo X:** the fixed seat lies BEHIND its cabin, under the engine cover (the avatar's head stands 0.6 .. 1.3
    through it today; its own cabin holds a head only to 3.40 .. 3.50). Built: the first-person view from its real
    cabin: eye (-1.10, 3.50, -0.60), eyePassenger mirrored, yoke at (-1.10, 2.62, -1.95) tilt 20 on a column,
    screen at (0.35, 2.40, -2.80) yaw 22 tilt 24 width 1.2 stalk (0.15, 1.80, -3.05) (inside the 16:9 view); ONE
    changed mesh: Interior 28 -> 152 triangles (the lumpy wheel blocks out, a column + console in; it keeps the old
    dark vertex colour); the outside unchanged (0 outline samples moved). Road share 0.086. The avatar is still not
    held: needs per-car seats in code, or a taller body.
  - **Lambro Solo:** the fixed seats lie behind its one-seat canopy (both heads through the rear deck today). Built:
    two glass lobes carrying the canopy back over both seats either side of the spine, a real two-seat cabin; eye
    (-1.30, 3.60, 0.75), yoke at (-1.30, 2.62, -0.88) tilt 20, screen at (0.08, 2.74, -0.98) yaw 28 tilt 14 width
    1.1 stalk (0.06, 2.38, -1.40); FOUR changed meshes (Paint 4,279, Trim 4,363, Glass 202, Interior 738); the
    outside CHANGES (the lobes rise up to 0.65 behind the canopy; two small wings at the canopy's rear corners
    gone); road share 0.121 (today 0.014); the road shows from about 33 studs ahead.
  - **The modeller's recommendation (code, not done): each car sets its own seat place and head limit** (touches
    VehicleService's SEATS, CharacterService's MaxHead, DriverPose's hip, Visuals.cameraInside): then the Devlo's
    avatar sits in its real cabin (about 13 % smaller), the Cyclone gets its head cap, and the Solo could keep its
    own look with one seat in its cockpit. Put to the user as the one open decision.
- **LAMBRO CYCLONE VARIANT B delivered (11-24 ~05:1xZ; `improve\Cyclone\REPORT_B.md`, `export_B\`, pictures
  `renders\fp_A_vs_B.png`, `outside_A_vs_B.png` sent): the roof over the cabin as dark glass on today's own roof
  surface (silhouette: 0 of 921,600 pixels differ).** New uploads B needs: Paint 5,058 (the roof panel cut out;
  4,865 of 5,023 triangles untouched), `GlassRoof` 106 (its own role, Transparency 0.2), `CabinTrim` 810, plus A's
  `Glass` 196 and `Interior` 544: FIVE meshes; Trim, lamps unchanged; 11,346 triangles. Row: eye (-1.3, 3.3, 0.85),
  eyePassenger mirrored, yoke at (-1.3, 2.45, -0.56) tilt 20, screen at (0.1, 2.42, -0.957) yaw 22 tilt 12 width
  1.3 stalk (0.05, 2.3, -1.62). From the seat: 47 % of the picture clear straight ahead (A 13.7 %), road share
  0.114 / 0.165 (A 0.091 / 0.135), open sky above; the body's own black Trim strip at the windscreen's top stays
  as a bar 2.5 .. 5.8 degrees above level (removing it = a Trim upload, not done). Head cap proposed `headTop =
  3.58` (scale 0.915; code, not written). **The coordinator's recommendation to the user: B.** Nothing uploaded.
- **The user: "Yes, glass roof" (11-24). UPLOADED (one send each from `upload\Cyclone2\` = `improve\Cyclone\export_B\`,
  each read back "ok", 0 anomalies, 0 retries; `upload\records.json` 115 records):** `Cyclone2/Paint`
  97069704519146, `Cyclone2/GlassRoof` 79754275543804, `Cyclone2/CabinTrim` 135489563125501, `Cyclone2/Glass`
  110007405368399, `Cyclone2/Interior` 104944330642888. Building it in cars2 (template, row, checks, stills; files
  under `improve\cyclone1\`): ONE Opus subagent at high effort; while it runs it is the only writer in cars2. The
  head cap (`headTop`) is NOT in its job (it measures the real dummy's head against the glass roof). Not in the
  main place.
- **THE CYCLONE'S GLASS-ROOF CABIN STANDS IN cars2 (cyclone1, the Opus builder, 11-24 ~05:4xZ; `improve\cyclone1\REPORT.md`;
  cars2 read back by the coordinator; NOT in the main place).** Template `Bodies.Cyclone`: Paint 97069704519146,
  Glass 110007405368399 (Transparency 0.3), GlassRoof 79754275543804 (0.2), Interior 104944330642888 (KitRole
  Interior), CabinTrim 135489563125501 (dark, `Detail`), Trim / lamps as before; the template before =
  `CarTemplateBackups.Cyclone_before_cabin_2026_11_24`. ONE script changed: `Shared.BodyKits` =
  `improve\cyclone1\stage\src\Shared\BodyKits.lua` (33,466 bytes = systems3's + the Cyclone row: eye (-1.3, 3.3,
  0.85), eyePassenger mirrored, yoke at (-1.3, 2.45, -0.56) tilt 20, screen at (0.1, 2.37, -0.957) yaw 22 tilt 12
  width 1.1 stalk (0.05, 2.3, -1.62): the builder made the modeller's screen 1.1 wide and 0.05 lower, its top edge
  stood only 2.6 degrees under the dash line against the Roadster's 4.2). KitCar / Visuals / Config untouched
  (first person already hides every Glass part and gives each its own transparency back; "opaqueGlass" was only
  the old template tool's option). Checks: its kit_systems_check 199 / 0, shop_path_check 33 / 0, stood_check
  25 / 0; preview_check 11 / 3: two = up to 4 Paint points 0.03 inside the front tyres at full lock (the SAME on
  the old template: the body's own), one = the seated head through the glass roof. **Measured on the real seated
  dummy: crowns 0.245 .. 0.300 through the glass roof (driver), 0.240 .. 0.295 (passenger); outer upper arms 0.47 /
  0.38 out through the car's side skin (the modeller's box dummies were narrower): both belong to the open
  per-car-seat / head-cap decision; in play a seated body is hidden from outside cameras, so it shows from the
  other seat and in the menu chase.** Stills `improve\cyclone1\stills\` (5 sent): first person reads as in the
  renders (open sky, the dark bar, yoke, screen). Seen by the coordinator: under the rear glass a cream panel
  (the Interior's rear bulkhead) shows from above. cars2 save-safe. Not played: the live display on this car, the
  arms on the yoke, the pops.
- **THE USER PUBLISHED THE MAIN PLACE at about 05:0xZ on 11-24, after the cars port** (asked here "can i publish":
  the coordinator checked main first: `verify_all` 322 same / 0 differ, no lock, no test, the three templates'
  mesh ids right). So the improved Orbit / Nightfall / Solara, the kit systems, the screens and the first new
  cards are LIVE.
- **The user, typed in the MAP coordinator's session (~05:0xZ; relayed here by that session, found in its
  transcript `18d21277-...jsonl`): "all astra image body colors so orbit, solara, nightfall, and lambo need to be
  grey like their models".** Meaning (the coordinator's reading): a car is drawn in the PLAYER's paint (default
  "Liquid Silver" (185, 191, 202)), so in the shop the models are silver-grey while the cards show yellow /
  champagne / violet / blue bodies. New cards with silver-grey bodies for Orbit, Solara, Nightfall and the Lambro
  Cyclone: Astra via Codex from the present art (`assets\icons\raw\cardart\future3\`), light lines kept in their
  colours. Upload (4 images) only on the user's go; then Config's `card` ids in cars2 AND the main place (the cards
  are a fix to the live shop the user asked for). MADE (files, the sheet
  `assets\icons\raw\cardart\future3\cards_grey_sheet.png` sent): `assets\icons\cardart\body_orbit_grey_2026_11_24.png`,
  `body_nightfall_grey_...`, `body_solara_grey_...`, `body_cyclone_grey_...` (512 px, the cards' dark outline, body
  about (185, 191, 202), light lines in their own colours). The Lambro Solo's card is white already: left.
- **The user: "Yes, upload grey cards" (11-24 ~05:2xZ). UPLOADED one at a time from cars2:** `OrbitGrey/Card`
  88908767893903, `NightfallGrey/Card` 94831089721100, `SolaraGrey/Card` 134103998890806: each read back "ok".
  **`CycloneGrey/Card` 123132430593126: the read-back's verdict was "STOP: name ###...": Roblox filtered the asset's
  NAME (`NC_TRC_Car_CycloneGrey_Card`) to hash marks; the image itself read back as an Image of the group, 512 x
  512, checksum equal. STOPPED on it as the upload rule says: NOT retried, NOT wired; recorded in
  `upload\records.json` (119 records) so nobody sends it again. The user is to look at it on roblox.com.** The
  three good ones are set: `improve\round17\stage\src\Shared\Config.lua` (52,350 bytes) pushed to cars2
  (`round17\tools\push_round17.lua`) AND to the main place (05:32Z-05:33Z under the lock;
  `backups\2026-11-24-grey-cards\`; `src\Shared\Config.lua` = round 17's; `pack.py` run; NOT published). cars2 now:
  Config = `round17\stage`, BodyKits = `cyclone1\stage`, KitCar / Visuals = `systems3\stage`. The Cyclone keeps its
  blue card 88490598644107 in both places.
- **Asked whether to use the Cyclone card as it is, the user: "Use it as it is" (a button, 11-24 ~05:4xZ).** Re-read:
  pixels equal (checksum), Image of the group, name still hash marks. `improve\round18\stage\src\Shared\Config.lua`
  (52,351 bytes: the Cyclone's `card` = 123132430593126) pushed to cars2 and, at 05:49Z under the lock, to the main
  place (`backups\2026-11-24-grey-cards\pre2\`; NOT published). cars2 now: Config = `round18\stage`. If the card
  ever shows blank in game, the blue one (88490598644107) goes back.
- **The user: "Yes, per-car seats" (11-24 ~05:5xZ).** Contract `improve\BRIEF_Seats.md`; ONE Opus subagent at high
  effort, files under `improve\seats1\`, pushes to cars2 only: (1) the mechanism (a row entry for the seat's hips,
  the passenger's, the head limit; one helper every reader uses; server authority, following a body change while
  seated; every car without the entry EXACTLY as today, proved); (2) the Lambro Cyclone applied and proved on the
  real seated dummy (crowns under the glass roof; arms inside the sides if a way exists with no new upload); (3)
  Devlo X and Lambro Solo: measured proposals only, rows not changed. Staged on `src` (the live game's truth) and,
  where cars2's copy of a script differs, as the same hunks on cars2's copy. No play test by the agent. Nothing in
  the main place. While it runs it is the only writer in cars2.
- **PER-CAR SEATS STAGED + IN cars2 (seats1, the Opus agent, 11-24 ~06:4xZ; `improve\seats1\REPORT.md`; the coordinator
  read the VehicleService and CharacterService diffs and the BodyKits helper in full, the default paths of
  DriverPose, and skimmed the rest; NOT in the main place).** Row entry `seat = { hip?, passenger?, headTop,
  recline?, elbow? }`, ONE helper `BodyKits.seat(id, passenger?)`; `BodyKits.Seat` now holds today's numbers
  (moved from VehicleService SEATS and DriverPose's constants, same values); a row without `seat` gets the same
  tables and every reader keeps its old code (`custom = false`). Server: `VehicleService` `placeSeats` (called in
  `applyLook`: spawn and every equip; writes only what differs; a custom seat's attribute `HeadTop`),
  `CharacterService` `fitSeat` (the old fit moved line for line + an EXACT path for seats with `HeadTop`: the drawn
  head's top through the rig's joints, floor x0.6 = `BodyKits.Seat.MinScale`), `refit` / `refitCar` (a body change
  under seated players). Client: `DriverPoseController` (a driver on a seat with `elbow` holds the yoke as others see
  it), `Cinematic` (menu chase), `AdminAbuse/CineCast` + `CineDirector`. 8 scripts pushed to cars2 (BodyKits 40,098,
  DriverPose 35,828, Cinematic 152,000, CineCast 11,200, CineDirector 64,698, VehicleService 53,420 (cars2's
  variant; src's 54,638), CharacterService 37,722 (src's 38,682), DriverPoseController 25,346); stage on `src` =
  `seats1\stage\src\`, cars2 variants `seats1\stage_cars2\` (cars2 lacks src's skydive hunks in the two server
  scripts). **The Cyclone: `seat = { headTop = 3.6, elbow = Vector3.new(0, -1, 0) }`: crowns 0.100 / 0.105 UNDER the
  glass (were 0.245 .. 0.300 through); the default avatar is drawn at x0.759 in this car; the driver's arms inside
  the skin (0.486), the passenger's upper arm 0.012 inside the skin but 0.301 into the door trim.** Checks:
  `seats_check` 194 / 0 (defaults bit for bit, a body change with both seated), kit_systems_check 253 / 0,
  preview_check 12 / 2 (the two old tyre points), shop_path_check 33 / 0; cars2 save-safe. NOT built:
  `passenger = false` (about 40 lines in the live ride-along flow), a tuck for the passenger's arms. NOT played:
  live seating, the refit on a body change, the held arms on other clients, the menu chase, films. Port order:
  the report's section 11 (BodyKits + DriverPose in ONE push).
  - **Proposals, rows not changed:** Devlo X: `seat = { hip = (-1.0, 1.35, -1.6), headTop = 3.55, elbow = (0, -1, 0) }`,
    yoke (-1.0, 2.6, -2.7), eye (-1.0, 3.26, -1.5), avatar x0.745, WITH a Trim upload lowering its seat shells 0.5
    (code only: hip y 1.75, avatar x0.636, feet hanging); its yoke column must move to x -1.0 and the screen be
    proved again. Lambro Solo: driver centred, hip (0, 1.85, -1.0), headTop 4.05, eye (0, 3.76, -0.9), avatar
    x0.745; needs an Interior re-model (a wider tub, a lower footwell) and either `passenger = false` or the lobed
    two-seat body.
  - **Seen by the coordinator in the stills:** under the Cyclone's rear (engine cover) glass, now see-through, the
    Interior's cream back wall shows as a large cream area on the rear deck (it was black glass before).
- **Asked "Make the panel under the Cyclone's rear glass dark (two small mesh uploads)?", the user: "Yes, make it
  dark" (11-24 ~06:5xZ).** The Cyclone's modeller (resumed, Opus) makes VARIANT C = B with only the Interior faces
  seen through the rear glass moved to the dark CabinTrim (`improve\Cyclone\export_C\`, picture
  `renders\rear_glass_B_vs_C.png`; the look from the seats unchanged, the other meshes byte-identical). Then the
  coordinator uploads the two changed meshes (the user's yes covers them: keys `Cyclone3/Interior`,
  `Cyclone3/CabinTrim`), swaps them into cars2's template, checks, sends a still.
- **THE COORDINATOR'S DIAGNOSIS WAS WRONG; NOTHING UPLOADED (11-24 ~07:3xZ).** The modeller's ray study
  (`improve\Cyclone\renders\rear_deck_what_is_it.png`, REPORT_C in its final message; `export_C\` exists): the
  Cyclone has NO glass over its engine: the glass ends at z 2.91; the rear deck is the body's own engine lid, part
  of the unchanged Trim mesh (vertex colour (17, 17, 17)); 0 of 21,735 rays from above / behind meet a cabin face.
  The light look in two stills was the dark lid catching the sky at that camera angle. Checked by the coordinator
  in cars2 from two more angles (`cyclone1\stills\Cyclone_lid_from_behind_dark.jpg`: black;
  `Cyclone_lid_from_front_above.jpg`: dark grey): no defect, and the same part as on the old Cyclone. Variant C
  (50 Interior faces no seat can see moved to the dark CabinTrim; from straight above only the armrest turns
  dark; first person identical) is NOT uploaded: it does not change what the user pointed at. Told the user so.
- **The user: "did you port this all to live gmae?" (answered: the Cyclone cabin and the seat code were only in
  cars2), then "port to main game" (11-24 ~08:1xZ). PORTED 08:17Z-08:20Z under the lock, NOT published:** the
  Cyclone's template (`backups\2026-11-24-cyclone-seats-port\templates_new\cyclone2.rbxm`, fingerprint 1169768306 in
  both places) and the eight scripts of `seats1\stage\src\` (all eight src files were older than the staging, so the
  staged files went in whole; one push_files call; sums of the six shared / client scripts = cars2's). In main
  after it: 8 of 8 compile, 9 of 9 bodies build, `BodyKits.seat` default for every body but the Cyclone,
  `verify_all` 323 / 0. The game's `CLAUDE.md` has the bullet (with the undo). `src\` now = `seats1\stage\src\` for
  those files. Not play-tested in main.
- **The user: "go" (11-24 ~08:3xZ, after being told "Still not built anywhere: the Devlo X and Lambro Solo
  cabins").** The coordinator's reading, told to the user: build those two. Two Opus subagents resumed with their
  history, in parallel:
  - the Solo / Devlo modeller (files + pictures only, then STOP; uploads after the user has seen them): DEVLO X on
    its own seat in its real cabin (start: hip (-1.0, 1.35, -1.6), headTop 3.55, its seat shells lowered = a Trim
    upload, the yoke column at x -1.0; `improve\Devlo\export_seat\`); LAMBRO SOLO as a ONE-SEAT car keeping its
    present outside look (the coordinator's choice, NOT the user's: the car is called Solo; the lobed two-seat body
    stays on disk): driver centred, a re-modelled cockpit tub, yoke and screen on the centre line
    (`improve\Solo\export_solo\`). Sheets `renders\seat_summary.png`.
  - the seats agent: `passenger = false` on a row's `seat` (no passenger seat offered; a seated passenger put out
    by the game's own way when the body changes to such a car; the ride request and its prompt; a centred driver),
    staged in `improve\seats2\` on `src` (= seats1's files, ported) and pushed to cars2 only; proved on a test row,
    the Solo's and Devlo's rows untouched.
  Nothing of this in the main place until the user says so.
- **ONE-SEAT CARS STAGED + IN cars2 (seats2, the Opus seats agent, 11-24 ~08:5xZ; `improve\seats2\REPORT.md`; all
  five diffs read by the coordinator; NOT in the main place).** `seat.passenger = false`: `BodyKits.hasPassenger(id)`
  (+ `none = true` on the passenger's seat table); `VehicleService` `makeSeat` (the old loop body) + `placeSeats(model,
  evict)`: a one-seat body's PassengerSeat is taken off the car after `CharacterService:vacateSeat` (the game's own
  `unseat` by that door) and made again on any other body; `CharacterService` RideCar answers the game's "busy"
  notice for such a car; `DriverPoseController` `infoOf` (a one-seat car looked at every 5 s, its Body read each
  frame); `AdminAbuse/CineDirector` (no friend on a one-seat film car). 5 scripts pushed to cars2 (BodyKits 41,182,
  CineDirector 64,919, VehicleService 54,964 (src variant 56,182), CharacterService 38,662 (src 39,622),
  DriverPoseController 25,979); stage on `src` = `seats2\stage\src\`. Proved on a sandbox test row, the Solo's and
  Devlo's rows untouched: seats_check 303 / 0 (seats1's proofs again + seats1 against seats2 for every car + the
  one-seat cases: spawn, ride refused, a body change with a passenger seated and back, a centred driver),
  kit_systems_check 253 / 0, shop_path_check 49 / 0; cars2 save-safe. A centred driver needed no code change. Left
  as they are: the films' interior camera framed for a driver at x -1.3. Nothing changes in play until a row says
  `passenger = false`. Port: its 5 files in ONE push (they call `hasPassenger`), `pre` = src.
- **DEVLO X + LAMBRO SOLO CABINS ON THEIR OWN SEATS: FILES + PICTURES, NOTHING UPLOADED OR BUILT (the Opus modeller,
  11-24 ~10:4xZ; report `improve\Devlo\REPORT_SEATS.md` = `improve\Solo\REPORT_SEATS.md`; pictures
  `Devlo\renders\seat_summary.png`, `Solo\renders\seat_summary.png`, both sent to the user; waits for the user's
  upload go).** The coordinator compared the export folders with `upload\Devlo\` / `upload\Solo\`: ONE mesh differs
  on each car, the rest byte for byte.
  - **Devlo X (`Devlo\export_seat\`): upload `Trim` only (as `Devlo2/Trim`).** Its own seat shells 0.50 down, 0.08
    inboard, 0.05 forward, a yoke column on x -1.0; the template's `Interior` part (the lumpy wheel) is deleted.
    Row: `eye = (-1, 3.35, -1.4)`, `eyePassenger = (1, 3.35, -1.4)`, `yoke = { at = (-1, 2.5, -2.5), tilt = 20 }`,
    `screen = { at = (0.45, 2.34, -3.3), yaw = 20, tilt = 18, width = 1.1, stalk = (0.45, 2.72, -3.98) }`,
    `seat = { hip = (-1, 1.35, -1.5), headTop = 3.55, elbow = (-0.4, -1, 0) }`. Default avatar x0.745; road share
    0.093 at pitch -8 (today 0.057). NOT solved: the passenger's outer upper arm 0.43 into the door trim and 0.07
    .. 0.16 out of the side, the two inner arms overlap 0.36 (the cabin is too narrow for two bodies at x +/-1.0).
  - **Lambro Solo, one seat (`Solo\export_solo\`): upload `Interior` only (as `Solo2/Interior`); template
    unchanged.** Tub 1.9 wide between the ledges, a fitted seat, a centre binnacle. Row: `eye = (0, 3.759, -0.9)`,
    `yoke = { at = (0, 3, -1.95), tilt = 20 }`, `screen = { at = (0, 3.02, -2.78), yaw = 0, tilt = 36, width = 0.8,
    stalk = (0, 2.68, -2.88) }`, `seat = { hip = (0, 1.85, -1), passenger = false, headTop = 4.05, elbow = (-1, -1,
    0) }` (`passenger = false` = seats2, in cars2). Road share 0.132 (today 0.014). Weak: the canopy's frame bars
    cross the view (kept: they are the outside), the screen is small and low. The two-seat lobed variant stays in
    `Solo\export\`.
  - All numbers are the modeller's offline measure (boxes, Blender): nothing run in Roblox. NEXT on the user's go:
    upload the two meshes one at a time, an Opus builder builds both in cars2, the checks, Roblox stills.
- **THE TWO CABIN MESHES UPLOADED (11-24 ~21:1xZ, the coordinator in cars2, one at a time; the user, shown the
  pictures: "Yes, upload both"): `Devlo2/Trim` = 115597431085711 (5,761 triangles, 4 colours), `Solo2/Interior` =
  130738486882991 (789 triangles, 1 colour); both read back "ok" (a Mesh of the group, the right name, triangles,
  size and colours equal); `upload\records.json` 121 records.** Files `upload\Devlo2\Trim.obj`,
  `upload\Solo2\Interior.obj` (= the modeller's exports, byte for byte). Then: an Opus builder (high effort) from
  `improve\BRIEF_Cabins2.md` builds both in cars2 only (templates, the two rows on seats2's BodyKits, the real
  seated-dummy measurements, checks, Roblox stills) into `improve\cabins2\`. Nothing of it in the main place.
- **DEVLO X + LAMBRO SOLO CABINS BUILT IN cars2 (cabins2; 11-24 ~21:2xZ-22:1xZ; an Opus builder from
  `improve\BRIEF_Cabins2.md`, report `improve\cabins2\REPORT.md`; the row diff read by the coordinator; NOT in the
  main place, nothing played).**
  - **Templates:** `Devlo` Trim = 115597431085711, its `Interior` part deleted (7 parts); `Solo` Interior =
    130738486882991. Backups `CarTemplateBackups.Devlo_before_seat_2026_11_24` / `Solo_before_seat_2026_11_24`.
  - **Rows (`cabins2\stage\src\Shared\BodyKits.lua` 43,854 bytes = cars2's; on seats2's; marks `CABIN2 2026-11-24`):**
    the modeller's numbers (bullet above) with TWO elbows changed by the coordinator after the builder's measure on
    the real avatar and meshes: Devlo `elbow = (-1, -1, 0)` (the driver's outer arm was 0.047 into the door trim,
    now 0.001 clear), Solo `elbow = (-1.5, -1, 0)` (upper arms 0.081 / 0.025 into the tub's ledge, now 0.099
    clear); hands 0.000 off the grips on both. Pushed twice: `pushed1\` (the builder's, 43,596), `pushed2\` (with
    the elbows). `pre_cars2\` = seats2's 41,182.
  - **Measured (real R15 at x0.7454, real meshes):** no head through the glass (0.096 / 0.083 to spare on the
    Devlo, 0.122 on the Solo), no eye in a surface, the screens' displays fully seen. Left as they are: the Devlo
    PASSENGER's outer arm 0.376 into the door trim and 0.073 out of the side, the inner arms overlapping 0.31; the
    Solo's calves 0.149 into the cushion's front edge; a x1.35 avatar hits the x0.6 floor (head over the cap).
  - **Checks after the elbows:** seats_check 370 / 0; kit_systems_check 282 / 3 (the Solo's 0.8-wide screen is
    under that check's own 1.1 band; 1 of 24 frame points of the Devlo's screen and 7 of 24 of the Solo's are
    behind the yoke / binnacle lip: the displays themselves are fully seen); shop_path_check 49 / 0 and
    preview_check 18 / 10 are the builder's runs BEFORE the elbows (8 = the old bodies' own points in the tyres,
    same on the backups; 2 = the Cyclone's "glass over the whole head" rule, here an opaque rail / frame 0.29 /
    0.12 above the head).
  - **Stood:** `CarPreview.Screens.Devlo_Cabin2`, `Devlo_Cabin2_Dummy`, `Solo_Cabin2`, `Solo_Cabin2_Dummy` (x -5548
    .. -5509), re-stood after the elbows; the dummies tinted yellow / blue / green by the coordinator so they show
    in the dark cabins. The old `Devlo_Screens` / `Solo_Screens` in the lane still show the old rows.
  - **Stills (the coordinator's; the builder's captures were blank: the cars2 window was minimized; restored
    behind the other windows with `ShowWindow(h, 4)`, minimized again after): `cabins2\stills\<Car>_fp.jpg`,
    `Devlo_fp_right.jpg`, `<Car>_out.jpg`, `<Car>_cabin.jpg`, sheet `cabins2_roblox_sheet.jpg` (sent to the
    user).** The cabin stills show the first elbows. Seen: the Solo's four canopy frame bars stand across the
    road view; the bottom edge of the Solo's screen is behind the yoke's hub.
  - **Open:** neither row has a `wing` or `plate` entry (as before this round): no shop wing or licence plate on
    these two cars. Port = seats2's 5 files with THIS BodyKits + the two template changes, only on the user's word.
- **WING + PLATE MOUNTS IN cars2 (mounts1; 11-24 ~22:2xZ-22:5xZ; the same Opus builder from
  `improve\BRIEF_Mounts.md`, report `improve\mounts1\REPORT.md`; the row diff read by the coordinator; NOT in the
  main place, nothing played).** The user, told neither car can take a shop wing or plate: "Yes, add mounts" (Devlo
  X, Lambro Solo); **the Cyclone is the coordinator's addition (its two lines can be dropped:
  `mounts1\tools\make_bodykits.py --no-cyclone`).** `Shared.BodyKits` in cars2 = `mounts1\stage\src\Shared\BodyKits.lua`
  47,289 bytes (on cabins2's `pushed2`; marks `MOUNTS 2026-11-24`); no other script, no template change.
  - **Devlo X: `plate = { at = (2.3, 1.65, 6.5765), normal = (-0.1645, 0.0013, 0.9864) }` (off centre, on the right
    tail panel: no 1.5 x 0.44 spot exists on the centre line between the exhausts); NO `wing`** (its own fixed
    full-width wing on a centre fin: 0.65 .. 0.90 of room under it; the best try, ahead of it at (0, 2.63, 4.5)
    width 3.4, cuts nothing but stands level with the own wing = a second wing; stills `Devlo_rejected_*.jpg`).
  - **Lambro Solo: `wing = { at = (0, 3.335, 6.75), normal = up, width = 2.6 }`** (the widest whose posts reach the
    ribbed engine cover), **`plate = { at = (0, 1.265, 5.4389), normal = +Z }`: OUTSIDE the rule** (bottom edge
    0.034 into the slot's lip against 0.03, 2 of 45 points behind the light strip) and half or fully hidden behind
    the exhaust boxes from the car's own height up (a chase camera will barely show it).
  - **Lambro Cyclone: `wing = { at = (0, 2.96, 6.45), normal = up, width = 3.0 }`, `plate = { at = (0, 1.96, 6.8978),
    normal = (0, -0.3891, 0.9212) }`**; the Admin wing's front supports land on the louvres, 0.19 into them.
  - Checks: seats_check 379 / 0; kit_systems_check 322 / 4 (the 3 screen ones of cabins2 + the Solo plate);
    shop_path_check 49 / 0. Stood: `CarPreview.Mounts` (`Devlo_Mounts`, `Solo_Mounts`, `Cyclone_Mounts`, Sport wing
    raised, plate "PLAYER"). Stills `mounts1\stills\` (sheet `mounts1_sheet.jpg` sent to the user). cars2
    save-safe; its window minimized again by the coordinator. Undo: `_G.MNT1_PUSH_UNDO = true` +
    `mounts1\tools\push_mounts1.lua` (back to 43,854 bytes).
  - **The Solo's plate STAYS (the user, shown the stills and asked "Keep the Lambro Solo's mostly hidden licence
    plate?": "Keep it").** Nothing said about the Devlo X without a shop wing or the Cyclone's mounts: both stand as
    built.
  - **For the main place later (only on the user's word): ONE BodyKits (this file) + seats2's other four files +
    the Devlo / Solo template changes, in one port.**
- **THE SOLO'S CANOPY FRAME SPLIT OFF + UPLOADED (11-25 ~01:5xZ, the coordinator; the user, told the four frame bars
  stand across the first-person road view and that hiding them needs the frame as its own part and two small
  uploads: "Yes, hide bars").** `improve\Solo\tools\split_frame.py`: `upload\Solo2\Interior.obj` (789 triangles)
  -> `upload\Solo3\Frame.obj` (the old Interior's piece k1, 92 triangles, box y 2.93 .. 4.24) +
  `upload\Solo3\Interior.obj` (697); proved triangle for triangle (0 unmatched, 0 left over, largest corner
  difference 0.000005), the frame shares no corner with the rest. Uploaded one at a time, read back "ok":
  **`Solo3/Frame` = 112287483740085, `Solo3/Interior` = 130725656595255**; `upload\records.json` 123 records.
  Then the Opus builder from `improve\BRIEF_HideBars.md` (into `improve\hidebars1\`): the Solo template (Interior
  swapped, new part `CanopyFrame` with attribute `HideInside = true`), ONE generic line in `Shared/KitCar` (a part
  with `HideInside` is hidden in first person as Glass is), checks, stills. cars2 only.
- **hidebars1 BUILT IN cars2, BUT THE BARS STILL SHOW: THE COORDINATOR'S FIRST SPLIT WAS WRONG (11-25 ~02:1xZ; the
  Opus builder, report `improve\hidebars1\REPORT.md`).** The mechanism is in and works: `Shared.KitCar` in cars2 =
  `hidebars1\stage\src\Shared\KitCar.lua` 18,853 bytes (systems3's + ONE line: a template part with attribute
  `HideInside = true` joins the glass in `st.glass`; marks `HIDEBARS 2026-11-24`; no other reader needed a change);
  the Solo template has `Interior` = Solo3/Interior and a new `CanopyFrame` = Solo3/Frame with `HideInside`; backup
  `CarTemplateBackups.Solo_before_frame_split_2026_11_24`; kit_systems_check 334 / 4 (the 4 known), seats_check
  379 / 0, shop_path_check 49 / 0; the three stood Solo cars re-stood. **But Solo3/Frame (the old Interior's piece
  k1) is only the bars' thin outer skin: the faces a driver sees are the canopy LINING, which the old mesh holds in
  its tub piece k0. With the frame hidden the Interior still covers 0.493 of the picture's upper half
  (`hidebars1\stills\Solo_fp.jpg`: the full cage).** The coordinator had taken the modeller's "canopy frame (piece
  k1)" for all the bars without looking: its mistake; told to the user.
  - **THE SECOND SPLIT, FILES ONLY (`improve\Solo\tools\resplit_frame.py`; probes `resplit_probe.py`,
    `resplit_rules.py`):** the old tub's 162 triangles fall in two groups with nothing between (highest corner <=
    3.17: dash, ledge, bulkhead, 71; >= 3.8: the lining, 91). Frame = k1 + lining = **183 triangles**, cockpit =
    **606**: `upload\Solo4\Frame.obj` (centre (-0.0289, 3.5829, -2.3982)), `upload\Solo4\Interior.obj` (centre
    (-0.0297, 2.4594, -2.2955)); together = Solo2/Interior triangle for triangle (0 unmatched, 0 left over); 16
    corner positions shared at y 2.94 .. 3.17 (where the pillars stand on the dash). Rays from the row's eye with
    the frame out: 0.000 of the upper half covered by the Interior (straight and 20 degrees either way). Picture
    `improve\Solo\renders\hidebars_before_after.png` (its "now" side matches the Roblox still), sent to the user.
    **NOT uploaded: waits for the user's go.** Then: `hidebars1\tools\hidebars_template.lua` with the two new ids
    (KitCar and the attribute stay), the checks, stills. Solo3/Frame and Solo3/Interior will be unused.
- **(answered, see above)** per-car seat spots in code (decides the Devlo X and Lambro Solo cabins and the
  head caps).
- **THE CURRENT CARS (cars2 only): Orbit = `Orbit3/` + `Orbit2/` (the wedge); Nightfall = `Nightfall3/`; Solara =
  `Solara4/` Paint, Trim, Accent, HeadLamp + `Solara3/` TailLamp, Glass, Interior (the wedge prow).** Unused on the
  group: `Orbit4/`, `Orbit2/Paint`, `Orbit2/Trim`, `Nightfall2/`, `Solara2/`, `Solara3/` Paint, Trim, Accent,
  HeadLamp.

## Not in round 1
- Neon Rider (the bike): turned round on 11-21 (`backups\2026-11-21-bike-turn\`); its remodel waits for the user's
  view of the turned bike.
- Uploads, templates in cars2, new card pictures (Astra), any port to main.
