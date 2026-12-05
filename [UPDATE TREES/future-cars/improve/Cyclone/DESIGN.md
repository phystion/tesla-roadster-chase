# Lambro Cyclone: a first-person cabin (phase 1, files only)

## Why the old cabin view failed (measured on the uploaded meshes)
- The body is the Toolbox car's shell, reduced: a roof slab 0.18 thick, door skins, a Trim bulkhead behind the seats, an
  undertray at y 0.30 that faces down. Nothing else: no floor seen from inside, no dash, no firewall; from the cabin one
  looks straight through to the front wheels and the road (`renders\diag_first_eye_glass_opaque.png`).
- The 11-21 cabin eye (-0.26, 3.45, 0.32) was 0.21 under the roof's inner skin (3.66 there), and the windscreen was
  opaque: the top half of the view was the roof's inside (body colour), the middle the black glass. Hence "the top covers
  all view" and "the sides are clipping".
- The roof is too low for the game's seat (`renders\why_roof_vs_seat.png`). Over the driver's head line (x -1.30, z 1.05)
  the outer skin is at 3.72 and the inner skin at 3.54; a seated avatar's head reaches 3.83 (MaxHead), i.e. 0.11 over the
  outer skin and 0.29 over the inner one (over the head's whole 1.1 x 1.1 footprint: 0.20 over the outer skin). The
  Roadster's glass roof there is 3.92 .. 3.95. The Roadster's eye height 3.45 would be 0.09 under this roof's inner skin.
- The windscreen is long and very raked: base y 2.50 .. 2.62 at z -4.5 .. -5.0, top y 3.55 .. 3.63 at z -1.9 .. -2.0.
  From any eye under this roof it is a band about 10 .. 13 degrees tall; raising the eye trades sky for road, lowering it
  trades road for sky, and the headliner is never more than about 0.4 over the eye.

## What the cabin is
A two-seat supercar tub built inside the unchanged body. Every panel is placed by rays on the real meshes, 0.01 .. 0.04
inside the skin it covers, so it cannot stand outside the body. Two new meshes plus the thinned glass:
- `Interior` (544 triangles, the player's CABIN colour, KitRole "Interior"): two seats (a low cushion; the back is a
  bucket of a centre pad and two wings hugging the body's own sloping bulkhead, which stands exactly where a seat back's
  front face would be: there is no room for a seat back of its own), headrests, both door cards, the armrest.
- `CabinTrim` (744 triangles, dark (30, 31, 35), no KitRole, attribute Detail): the floor at y 0.75, the firewall at
  z -3.0, the kick panels, a long dash (its lip at y 2.60, z -1.32; its deck falling to the windscreen's base and meeting
  it), the steering column stub along the yoke's axis, the console (stack and tunnel), the lower rear bulkhead, two
  rear-corner slabs closing the open ducts beside the body's bulkhead, the window sills, the headliner (0.025 under the
  roof's inner skin, from the header back to where the roof meets the bulkhead), and an inner liner: copies, 0.02 toward
  the cabin, of the body's own painted faces still seen from the seats (A-pillar insides, frames). The floor, firewall,
  kick panels, lower bulkhead and corner slabs are 0.03 thick closed slabs, so no ray through the body's own gaps (under
  the sills, the front wheel wells) passes on into the cabin.
- `Glass` (196 of the uploaded 247 triangles): today's glass is a closed slab, outer sheet + inner sheet 0.18 behind it.
  Two sheets at Transparency 0.3 pass only about 0.09 of the light, so the cabin could not be seen. The inner sheet (51
  faces) is dropped; the outer sheet and the slab's edge faces are kept EXACTLY (every kept triangle equals an uploaded
  one; the mesh's box, centre and size are unchanged), so from outside the glass looks as it does today.

## The row (proposed; the game's seats, wheels and wheel places do not move)
- `eye = (-1.30, 3.22, 0.85)`, `eyePassenger = (1.30, 3.22, 0.85)`: at the seated head's face, 0.305 under the headliner
  (a lower eye than the Roadster's 3.45, as the brief allows: the avatar is hidden in first person).
- `yoke = { at = (-1.30, 2.40, -0.60), tilt = 20 }`: the Roadster's yoke, placed so the eye-to-hub offset (0, -0.82,
  -1.45) equals the Roadster's own (0, -0.85, -1.41): it frames the same in first person. Its swept solid (full turn) is
  clear of the car by 0.06; the column stub enters the dash at 0.77 along the axis.
- `screen = { at = (0.0, 2.48, -0.915), yaw = 26, tilt = 12, width = 1.3, stalk = (-0.05, 2.36, -1.62) }`: floating in
  front of the dash's face, the Roadster's way, its stalk ending inside the dash.
- Template step (later, not done): Glass = the new mesh, Material Glass, Transparency 0.3, Color (24, 26, 30), no
  KitRole (the TINT item tints it); Interior KitRole "Interior"; CabinTrim SmoothPlastic, Color (30, 31, 35), no KitRole,
  attribute `Detail` = true (hidden beyond 150 studs like the Roadster's cabin). The old `opaqueGlass` build is replaced.

## What changed on which mesh
| Role | Triangles | Changed | Why |
|---|---|---|---|
| Paint | 5,023 | no (byte-identical) | |
| Trim | 4,438 | no (byte-identical) | |
| HeadLamp | 92 | no (byte-identical) | |
| TailLamp | 102 | no (byte-identical) | |
| Rim, Tyre | 325, 191 | no (byte-identical; not in the template: the game puts the Roadster's wheel) | |
| Glass | 247 -> 196 | yes | inner sheet dropped so 0.3 transparency can be seen through |
| Interior | new, 544 | new | seats, door cards, armrest (cabin colour) |
| CabinTrim | new, 744 | new | the dark cabin: floor, dash, console, headliner, liners, closing slabs |
Body total 11,139 triangles (11,655 with the uploaded Rim and Tyre, which the template does not use).

## Head room: the smallest honest fix (proposed, not done: it is code)
In play nobody sees a seated head from outside: DriverPoseController hides seated bodies from any camera outside that
car's cabin box. It shows (a) from one seat looking at the other (the head enters the headliner by 0.3 .. 0.4) and (b) in
the main menu's chase, where your avatar clone sits in your equipped car with its head capped at 3.83 (DriverPose.ROOF_Y,
read from the code, not seen): in a Cyclone its head would come about 0.11 .. 0.2 through the roof from outside, today's
mesh included. The smallest fix that keeps the outside: a per-body head cap. The game already scales a seated avatar
whose head would pass the cap (seat attribute MaxHead in CharacterService; DriverPose.fitScale in the menu). A row
field, for example `headTop = 3.38` (road frame: the headliner over the head's footprint is 3.42 .. 3.43, less 0.04),
read in those two places would scale an avatar that reaches today's cap by (3.38 - 0.88) / (3.83 - 0.88) = 0.85 in this
car only. The alternative, raising the roof about 0.25 over the seats (as the Roadster's 3.92), changes the silhouette
and is not taken.

## Honest weak points
- The windscreen is a band: straight ahead it spans 5.8 degrees under level to 3.8 over (13.7 % of the picture's
  height); the headliner fills the top third of the rest view. The road is seen from about 32 studs ahead; the bonnet
  is not seen (only the cowl's edge). Road share fp_view's way (pitch -8): 0.091 (Solara 0.098); at the rest pitch -5:
  0.135. This is the body's glass, not the cabin's; only a higher roof would change it.
- The A-pillars are the body's own: about 0.3 across from the seat, thicker than the 0.25 the brief asks of new cars.
- About 0.5 % of the free-look rays from each seat still meet slivers of the body's paint (window frames behind the
  door, the A-pillars' feet, the cowl just under the windscreen's base): painted frames, as on many real cars.
- Through the body's own gaps (front wheel wells, under the sills) a camera outside now meets the dark outer side of a
  closing slab where today it met the hollow body (384 of 198,000 outside rays); never a cabin face. With the glass drawn
  opaque in both, the four outside renders differ from today's on 556 / 517 / 25 / 10 of 921,600 pixels (front 3/4,
  side, rear 3/4, top): inside the left headlamp housing (the dash's dark underside behind its gaps) and in the gap
  behind the front tyre (`renders\outside_before_after_glass_opaque.png`, `measure\outside_pixel_diff.json`).
- The passenger sees the screen 60 degrees off its face (it is turned 26 degrees to the driver); the other cars' 46 .. 48.
- The body itself reaches 0.13 into the game's tyre at the front arches when the wheel rises to the arch limit (today's
  meshes, unchanged); the new meshes stay 0.22 clear.
- The dummy fit is boxes; the real avatar's seated pose was not run. Nothing was seen in Roblox: no Studio, no upload.

## Variant B: a glass roof (files in `export_B\`; A above is unchanged in `export\`)
The roof over the cabin is dark glass on today's own roof surface; the silhouette and every outside surface stay where
they are (`renders\outside_A_vs_B.png`; black outlines of today's car and of B differ on 0 pixels of 921,600 in all four
views, `measure\outside_silhouette_today_vs_B.json`). The game hides every Material Glass part in first person
(KitCar.setInteriorView sets Transparency 1), so from the seats the roof is open sky (`renders\fp_A_vs_B.png`).
- **The panel:** today's Paint inside |x| <= 1.72, z <= 1.62, y >= 3.25 (`tools\roof.py`): from the windscreen's top
  back to just in front of the roof's own rear edge (z 1.65 .. 1.84); the side rails (x 1.72 out to the side glass,
  0.2 .. 0.3 wide) and the roof's rear strip stay body colour. The roof is a slab of stepped chevron panels (an outer
  skin 0.17 .. 0.18 over an inner skin, two halves meeting on the middle line). Each Paint triangle is cut by the panel:
  its parts outside stay Paint, its parts inside become glass where they are outside surface (the skin, and the front
  lips of the panels' steps, cut 0.04 under their lowest point seen from outside), and the rest is dropped (the inner
  skin, the walls between the panels). No headliner under the glass.
- **The header:** none in paint (the roof's front lip over the windscreen is glass). What stays is the body's own black
  Trim strip along the windscreen's top (Trim is unchanged): straight ahead it is a bar from 2.5 to 5.8 degrees over
  level, 3.3 degrees = 4.7 % of the picture's height. Taking it out would be a new Trim upload; not done.
- **GlassRoof is its own role** (Material Glass, Transparency 0.2, Nightfall's way; the template tool's
  `glass = { Glass = 0.3, GlassRoof = 0.2 }`): the windscreen and side glass keep A's 0.3, so the cabin reads through
  them as in A while the roof is darker, as roof glass is; and B's Glass stays byte-identical to A's (one Glass for both
  variants). One Glass mesh would force one transparency and change the Glass upload too.
- **Closing faces:** where the cut leaves the slab open (the rails' inner faces at x +-1.72, the rear strip's front at
  z 1.62), dark faces (CabinTrim) fill the section exactly between the outer skin's and the inner skin's cut lines, plus
  0.03 under them; through the glass they read as a thin black frame. A four-row headliner covers only the rear strip.
- **Meshes:** Paint 5,058 (4,865 of the uploaded 5,023 triangles untouched: corners within 5e-6, normals within 1e-4,
  same order; 193 pieces of the 158 the cut met), GlassRoof 106 (new), CabinTrim 810 (B's own), Interior 544 and Glass
  196 (byte-identical to A's), the other five byte-identical to today's. Body 11,346 triangles (11,862 with the uploaded
  Rim and Tyre). New uploads for B: Paint, GlassRoof, CabinTrim (Interior and Glass are A's files). The Paint mesh's box
  shrinks (centre y 2.095 -> 2.033, size y 3.570 -> 3.445: its top was the roof): the template places it by its header.
- **The eye:** `eye = (-1.30, 3.30, 0.85)`, `yoke = { at = (-1.30, 2.45, -0.56), tilt = 20 }` (the Roadster's own
  eye-to-hub (0, -0.85, -1.41) exactly), `screen = { at = (0.10, 2.42, -0.957), yaw = 22, tilt = 12, width = 1.3,
  stalk = (0.05, 2.30, -1.62) }` (its corners reach 0.993 of the 16:9 picture). The highest eye whose Trim bar stays off
  the horizon: at 3.38 the bar's foot is 0.8 degrees over level, at the Roadster's 3.45 it lies on the horizon
  (`measure\eye_study_B.json`). Road share 0.114 at pitch -8 and 0.165 at rest (A 0.091 / 0.135); straight
  ahead the picture is clear from 6.5 under level to its top but for the bar: 47 % of its height (A: a 13.7 % band);
  open sky in the upper half of the rest view 75 % (A 37 %). The bonnet barely shows (2.7 % of the lower half): the
  windscreen is long and raked and the cowl high, from any eye under this roof.
- **Heads** (a round seated head, radius 0.55, `checks.json` C0b): with today's cap 3.83 the crown stands 0.125 through
  the glass roof's surface and the head's outer upper side 0.07 .. 0.09 into the rail's edge. In first person (glass
  hidden) the other occupant's head shows whole except that side cut by the rail (A: 0.33 inside the headliner); from
  outside (only the menu chase shows a seated body) the crown pokes out of the glass, the rest shows dimly through it.
  The cap proposal betters A's: `headTop = 3.58` (the outer surface over the head's footprint is at 3.632 or more, less
  0.05), a scale of 0.915 (A 0.85): then nothing of the car is inside the head and it stays 0.125 under the glass.
- **Proofs** (`export_B\checks.json`, all pass): A5 / A6 / A7 (every Paint and GlassRoof triangle on its uploaded
  parent, the pieces of each cut face adding up to it within 0.005 %; no dropped piece seen from outside), A3 (198,000
  outside rays: no cabin face but through glass), A3b (all 17,567 of those rays that meet today's paint inside the panel
  meet B's glass roof; none a dropped piece), B1 (no hole from either seat), B2 paint seen 0.43 % / 0.47 % (A 0.52 % /
  0.42 %), seats, yoke, tyres and screen as A.
- **Weak points:** the Trim bar across the view; the left rail is 0.4 from the driver's head and fills the top-left
  corner (dark); the panels' steps show through the glass as faint lines; from outside the cabin's tops (seat backs,
  console) are seen dimly through the roof; the renders cast no shadow from glass (in the game the 0.2 roof may shade the
  cabin seen from outside; in first person it is at Transparency 1); 409 outside rays meet a closing slab's outer side
  through the body's gaps (A 384), never a cabin face. Nothing was seen in Roblox.

## Variant C: B with the cabin-colour faces seen only from outside made dark (files in `export_C\`; B unchanged)
Asked: make the light area under the rear glass dark (the Roblox stills `cyclone1\stills\Cyclone_rear3q_high.jpg`,
`seats1\stills\Cyclone_dummy_above_glass.jpg`). Measured by rays from cameras above and behind (`tools\rear_glass_study.py`,
`measure\rear_glass_study_B.json`, `_C.json`):
- **The light area is not the cabin.** The car has no engine-cover glass (its glass ends at z 2.91; the engine lid behind
  it runs to z 5.4). The lid is the body's own Trim: of 21,735 rays landing on it, 82.7 % meet Trim (17, 17, 17), 4.9 %
  Trim (27, 42, 53), 12.5 % its Paint frame, 0 Interior, 0 glass (`renders\rear_deck_what_is_it.png`: the stills beside the
  same views in flat colours). In the stills it looks the same with the glass hidden (`Cyclone_dummy_above_noglass.jpg`)
  and dark from the left (`Cyclone_dummy_roof.jpg`): it is the lid's own surface catching the light in Roblox. The Trim mesh
  is byte-identical to today's, so B did not change it, and nothing in Interior or CabinTrim can.
- **What C does change:** through the real rear glass (13 up-facing glass triangles behind the roof) 13.1 % of the rays
  met Interior in B. Of the 203 cabin-colour faces they met, 159 are also seen from the seats and stay (cushion tops,
  seat-back and wing fronts, headrest fronts, door cards); 44, plus 6 mirror twins = 50 faces, are seen from outside only
  (the armrest's top and sides, the cushions' outer sides, the backs and outer sides of the seat backs, wings and
  headrests): they move to CabinTrim with their own corners and normals. Through the rear glass Interior drops to 11.0 %.
  Interior 544 -> 494, CabinTrim 810 -> 860; body 11,346 triangles as B.
- **Proofs:** every other file byte-identical to B's; the cabin's 1,354 triangles are B's (494 + 810 in place, 50 moved,
  the moved ones within 5e-6); from both eyes and 16 points round each (757,588 rays, 1 degree over the free look) every ray
  meets the same surface at the same point as in B; first person renders 0 of 921,600 pixels different (`renders\fp_C.png`);
  outside 0 pixels from above and behind, 2,617 from straight above (the armrest between the seats, through the glass roof,
  is dark now: `renders\rear_glass_B_vs_C.png`); every check of B passes on C (`export_C\checks.json`).
- **Upload for C:** Interior and CabinTrim only. It does not darken the lid; that would need the Trim part itself (its
  material or colour in the template), which this job may not touch.
