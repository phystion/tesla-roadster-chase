# Solara, round 10: the wedge prow (export\ = round 10; round 9's files are kept in export_round9_prow\)

Why: round 9's pointed prow stood in Roblox and did not read (`..\round13\stills\Solara_prow_*.jpg`). Its flat facets were
exported with averaged normals, so Roblox shaded them as soft patches; from ahead the car was two tall fender towers with
a valley and a low nose between them; the faceted front met a smooth body; the light line was three pieces with gaps.
The user's taste: sharp and legible beats soft and organic. Round 10 keeps the pointed prow and makes it one wedge.

What the front is now (`model.py`, FRONTS["R10"]; every number in the car's frame):
- **One wedge.** One flat plane across the whole car, from the leading edge up to the tops of the front wheels:
  y = 1.20 + 0.60 x (z + 8.60), the least slope the swept tyres allow (0.07 over them). The leading edge's two arms and
  both fenders' tops lie in it, out to the car's sides. In side view it is one straight line from the point (1.20 at
  z -8.60) to the wheel's top (2.78 at z -5.97); there it rolls level in one even curve (3.07 at z -5.0) and climbs on
  to round 8's fender top at the windscreen pillar's foot (3.36 at z -3.17). The fenders are the wedge's own upper
  corners, not boxes behind a low nose.
- **The bonnet is an arrow sunk into the wedge.** It starts with no width and no depth at the point and opens toward the
  windscreen: two flat halves falling 9 degrees from a hard keel (one straight line from the point to round 8's cowl,
  13.4 degrees), and a flat inner slope each side (about 45 degrees) up to the wedge. The arrow's corner stands beside
  each wheel's front (x 2.10, z -6.40 on the wedge; 1.05 at its floor); from there it runs straight back between the
  wheels into the windscreen base's own corners. Ahead of the corner the keel, the arrow's edge and the fender top's
  inner edge are three straight lines from one point, so every face between them is exactly flat.
- **Why the bonnet stays low between the fenders.** The swept tyres need 2.97 of height from x 2.2 out; the driver looks
  over the bonnet's middle at 8 to 12 degrees down. A bonnet raised to the fenders' height hides the road (see "The
  trade" below). So the height difference is not hidden: it is drawn, as the arrow, with its edges hard.
- **The leading edge is a V in plan and from ahead.** It runs back 0.5 per stud out and climbs 0.30 per stud out, from
  1.20 at the point to 1.80 at the nose face's corners (x 2.00, z -7.60). The keel runs into its point.
- **The nose face.** A body-colour lip 0.08 tall under the leading edge; ONE light blade 0.08 tall and 0.05 deep right
  across (x -1.93 .. 1.93), cut as one slot by one cutter: amber (Accent) for |x| under 1.10, the white head lamps
  (HeadLamp) its two ends, meeting edge to edge with no wall and no gap; dark (Trim) below it, raked back 0.20 at its
  foot; a dark splitter (y 0.31 .. 0.50) under the leading edge's own V.
- **The dark underbody sweeps up into the nose.** The sill line (paint over dark) climbs each cheek from the wheel
  arch's front (0.95) straight to the blade's end (1.68), so the body colour comes to a point at the lamp and the blade
  carries the line across the nose. The cheek itself is one flat upright face from the nose face's corner to the arch.
- **Hard edges** (marked in the model, proved on the exported files by `tools\check_normals.py`): the keel, the arrow's
  two edges, the fender tops' inner edges, the inner slopes' fold at the arrow's corner, the shoulders' top edges, the
  crest (round 8's own crease: it rises out of the wedge over the wheel and runs on to the pillar's foot and the
  beltline), the sill line, the floor's edge, the nose face's outline and its centre line. Nothing else in the front is
  hard; behind the arrow's corner the sheets turn smoothly into round 8's between z -4.15 and -3.17.
- **Round 8 exactly from z -3.17 back.** TailLamp, Glass and Interior are round 8's uploaded files byte for byte; Paint,
  Trim, Accent and HeadLamp are new. The nose is 0.25 longer (point at z -8.60; overall length 16.95).

The trade (the driver's view against one clean wedge): the road's share of the driver's lower view is 255 rays of 2,592
(0.098; the uploaded car 254, round 9 269). Tried and measured on the way:
- the fenders' tops as the wedge with a slim straight-sided arrow from the point to the wheels' tops (the cleanest
  drawing): 240 .. 246 rays (0.093 .. 0.095): the wedge's inner edges stand in the driver's sight ahead of the wheels;
- the arrow's corner moved forward to the wheels' fronts (as built): 255;
- a wider channel with steep walls: 255 and more, but it reads as a valley between two rails again.
So the arrow has a corner beside each wheel, and its inner slopes are about 45 degrees: that is what the uploaded car's
road share costs. The pictures to judge by: `renders\round10\` (drawn from the exported files with their own normals, a
hard sun and a flat sky: `tools\honest.py`).

# Solara, round 9 built: front A, "the pointed prow" (the user's pick), refined into the car (export_round9_prow\ = round 9)

What A became, against its sketch (`renders\front_options\A_*.png`; `model.py` FRONTS["A"], the sketch kept as "A1"):
- **One line on the nose's side, lined up with the flank.** The sketch's big flat face between the wheel and the nose now
  has one fold: the shoulder line H, a crisp crease from the white head lamp's end up and back to the wheel arch's front
  (the face above it leans in 23 .. 45 degrees, the face under it out 6 .. 10), carried on over the arch into the flank's
  own shoulder line (H, the line just over the lit cove), where it softens into round 8's fold by z -3.17. The sill line
  W runs on round the nose's corner and across its face as the dark line (the nose's dark band now starts at W's own
  height, 0.66). The fenders' tops keep their one crisp front edge (z -6.60), across the fender only.
- **The light line on the prow's edge.** One thin line right under the prow's leading edge (the nose's top outline as
  built, read from the mesh): amber across the middle (0.08 tall, one cutter over the centre line), white head lamps
  (0.10 tall) on to the corners, where the line turns back a short way along the shoulder line H and ends on it.
- **The point.** A short upright face 0.52 wide at the tip (its hinges rounded 0.08): pointed in plan, not a spike; the
  leading edge runs level across it (1.24) and the spine rises from there.
- **The spine** crisp from the tip back, dying smoothly into round 8's cowl by z -3.17 (no step: the tray's edge at the
  windscreen's foot is round 8's own).
- **Below the line**: the paint face closed, the dark band from the sill line's height, the dark splitter turned to the
  prow in plan.
- **Round 8 exactly from z -3.17 back**: the blend ends on round 8's own loft station, so the windscreen's foot, the
  cove, the cabin and everything behind stand on the same triangles. TailLamp, Glass and Interior are round 8's uploaded
  files byte for byte (Interior's door cards came out of the boolean split along other diagonals: the same surface, area
  equal to 1e-6, so round 8's file is kept); Paint, Trim, Accent and HeadLamp are new.
- Side top line: nose 1.26 (the spine at the point), the fender's front edge 2.93 at z -6.55, 3.10 over the front axle,
  3.39 at the windscreen pillar's foot (round 8's), then as round 8.
- First person: road 0.104, fenders 0.029, bonnet 0.034 (the sketch's 0.029 / 0.034; round 8's 0.098 / 0.031 / 0.038);
  header 0.000. Triangles 10,929 as exported.

# Solara, round 9: three front options (files only, for the user to pick; nothing built or uploaded)

The user, of the uploaded round-8 car in Roblox: "left is okay, not a big fan of the front"; their taste, from the other
cars: sharp and legible. Each option changes only the car ahead of the windscreen's feet: its own feature-line table for
the front, straight lines between a few knots (faceted planes, crisp edges across at the fenders' fronts), blended into
round 8's between z -3.45 and -2.80; from -2.80 back the body is round 8's exactly. `export\` is untouched (the uploaded
Solara3 set, also in `export_round8_uploaded\`); `model.py -- --front A|B|C|NOW --options` renders a front's set into
`renders\front_options\` with its numbers (`<front>_numbers.json`). The first smooth versions are kept as A0 / B0 / C0.

- **A, PROW**: the nose pointed in plan; one crisp spine along the bonnet's centre from the prow's point to the windscreen,
  the bonnet's halves two planes falling from it; flat-topped fenders with a crisp front edge (z -6.60); one thin light
  line right across the prow and round its corners (amber across the middle, white 0.10-tall head lamps at the corners);
  a pointed dark splitter; no intake.
- **B, BLADE**: one flat low plane from a straight, sharp edge right across the nose's full width (y 1.24) back to the
  windscreen; the face under the edge set back 0.28 and dark, so the blade floats; the fenders crisp flat-topped pods
  rising out of the plane with steep fronts (edge at z -7.05); white L lamps at the corners (legs 0.09 wide), upright air
  curtains with amber walls; a wide straight dark lower blade.
- **C, TWIN CREST**: a razor ridge (0.52 wide; 0.24 tall at the fender's front, 0.19 over the axle, 0.10 at the
  windscreen's feet) on a level shelf along each fender, straight from over
  the wheel to the nose's corners, closing in toward the nose; the bonnet a flat deck sunk between steep walls; a thin V of
  light across the nose's face from the ridges' ends down to its middle (white 0.10-tall lamps at the top ends, amber arms).

| | road | fenders | bonnet | triangles |
|---|---|---|---|---|
| NOW (round 8) | 0.098 | 0.031 | 0.038 | 10,958 |
| A | 0.104 | 0.029 | 0.034 | 10,732 |
| B | 0.103 | 0.031 | 0.034 | 10,732 |
| C | 0.102 | 0.029 | 0.037 | 10,608 |

(first-person lower half, split as round 8's: "fenders" outside round 8's valley line.) All three: front wheels 0.188 at
rest, 0.185 over the full steering sweep, rise 0.26 (as now); 0 of about 6,100 rays from above over the front wheels meet
the wheel well before paint (the bonnet's edges have to stay inside x 1.25 .. 1.30 over the wheels, or the steered tyres
cut through the fenders' inner faces); sideways see-through 5 (round 8's own 5, at the glass foot and the tail), from
below 0; no shut lines, no grille, no badge; header 0.000. The row numbers the nose sets (the glow's front, corner and
nose width, the hit box) are measured again when the chosen front is built for real.

# Solara, round 6: a modern streamliner (design; written before modelling; rounds 3 / 4 below for the record)

## (a) Five things in the round-4 car that read OLD
1. Humped front fenders either side of a sunken bonnet, a valley crease and black shut lines between them (a 1990s
   roadster's front).
2. The side's top line dips behind the front wheel (fender crown 3.08 down to a beltline of 2.70) and then climbs a
   separate, upright windscreen: a step at the cowl, not one line.
3. A body-colour B-pillar, body-colour rails and body-colour sails: the glass reads as panes in a frame (a three-box cabin),
   not as one canopy.
4. A separate rear deck: a raised lid with gutters and paint steps beside it (a boot lid), haunches standing above it.
5. Black-stroke shut lines (bonnet sides, bonnet rear, door slots) and an open mouth with a vane: drawn-on panel work and a
   grille-like intake.

## (b) The side silhouette, in one sentence
One rising-then-falling sweep: the low nose climbs over the front wheel and on, without a dip, into a long raked visor
whose highest point sits over the windscreen's top, then falls in one fastback curve onto a convex teardrop tail that
ends in a low Kamm edge with the light blade on it.

## (c) The modern cues used, and where
- One-line silhouette: the fender crowns run on at 3.05 .. 3.12 to the windscreen's feet (z -2.80), which stand on them;
  the bonnet's centre rises to 2.96 at the cowl so the bonnet and the windscreen meet within about 12 degrees.
- One dark canopy: windscreen, side glass and fastback glass are one skin from z -2.80 to 6.20; rails and header dark
  (Trim); no B-pillar, no sails; from above a teardrop.
- Taut skin: the top is one smooth surface (no creases but the sill line W and the shoulder line H, both running the whole
  length); no bonnet or boot outlines; the door's only lines are two hairlines (0.05) between the sill and shoulder lines.
- Closed EV nose: the intake is one thin dark slot low down (0.12 tall); the light is the decoration: the two swept amber
  brows outline the nose, two slim white blades under them wrap the corners.
- Light signatures: the brows, the lit floor of the flank coves (Solara's own, after ref2), the tail blade following the
  Kamm edge's arc into the corners.
- Aero in dark trim: the dark lower body (floor, chamfer, splitter blade, the tail's valance with the four BOOST outlets
  as jets inside the diffuser, fins between them); the cove as the side air path; a slim dark vent ahead of the rear arch.
- Stance and rear: the game's wheels (radius 1.35) in tight arches; the tail a dome whose shoulders roll off under the
  wing's endplates; the wing's pad is the dome's top (no lid).

## Round 6 finishing pass (renders\rounds\*_r7.png, *_r8.png; r8 = the exported car)
- The bonnet is a low valley between the two fender crests (one smooth surface, no line): centre line 2.22 at the front
  axle, 2.56 at the cowl (z -2.80; was 2.65 / 2.96 in r6); the beltline under the side glass back to 2.76 .. 2.86.
- Each fender crest is a sharp ridge (a hard crease, its flanks 0.10 .. 0.16 lower) from the head lamp's outer end up into
  the windscreen pillar's foot (3.24 over the front wheel, 3.40 at the pillar's foot); the shoulder line is smooth now.
- Head lamp blades 0.14 tall at most (were 0.24); the rear-quarter vent 0.14 deep; the canopy's rails end at the roof's
  rear, so the fastback is one pane; the dark tray starts at z -2.55 (was -2.75).
- First person, lower half: fenders 0.031, bonnet 0.038, cabin 0.833, road 0.098 (r6: 0.022 / 0.059 / 0.878 / 0.041;
  round 4: 0.047 / 0.039 / 0.791 / 0.123); upper half: header 0.000, A-pillars and rails 0.119.
- Side top line: nose 1.25 -> 3.24 over the front wheel -> 3.39 at the pillar's foot -> the roof's peak 4.26 at z 0.20 ->
  4.05 (2.45), 3.45 (4.20), 3.00 (5.20) -> the tail 2.72 (6.20), 2.41 (8.20). Triangles 10,958.

## Round 6 result (export\report.json; rounds: renders\rounds\round6_quick_m1..m5_* and *_r6.png)
- Side top line (max height every 0.25): nose 1.25 -> over the front wheel 3.08 -> rising 3.20 .. 3.37 to the windscreen's
  feet at z -2.80 -> the A-pillar rolling up to the roof's peak 4.26 at z 0.20 -> the fastback falling 4.13 (2.0), 3.48
  (4.2), 2.85 (5.7) -> the tail 2.72 (6.2), 2.57 (7.2), 2.39 (8.2) to the Kamm edge.
- Bonnet / windscreen at the centre line where they meet: about 14 / 22 degrees (8 apart); along the A-pillar's foot the
  fender line and the pillar meet within about 2 degrees (a 0.03 flat just behind the foot).
- Canopy: one glass skin z -3.10 (centre) .. 6.45 (centre), feet bowed in plan; dark rails and header; dark tray under all
  of it. Triangles 10,998 (Paint 4,375, Trim 3,950, Accent 819, HeadLamp 40, TailLamp 146, Glass 204, Interior 1,464).
- Wing at (0, 2.68, 7.00), width 4.6 (posts' deck 0.105 .. 0.126 under `at`, 0.14 of air under the endplates).
- First person (lower half): fenders 0.022 (round 4: 0.047), bonnet 0.059, cabin 0.878, road 0.041 (round 4: 0.123: the
  cowl rose to make one line); upper half: header 0.000, A-pillars and rails 0.140.

# Solara, round 3: a closed grand tourer in the Roadsters' language (design; round 4 = a clean-up pass, below)

## Round 4 (clean-up before upload; no redesign)
After the user saw the round-3 car in Roblox Studio beside a Roadster ("Yes, clean up and upload"):
- Bonnet shut lines: the side lines (the loft's notch, 0.11 wide and deep) ease from full depth at z -4.40 to 0.04 at
  -3.28 and stop by -3.17; the rear line (z -3.22, 0.11 wide, 0.22 deep, its ends at the valleys) cuts the stop away, so
  the three grooves end in each other with nothing left standing. (The fin was the rear line's front wall where it ran on
  0.04 .. 0.07 up the fender pod's steep inner facet past the valley.) Over
  the front wheels the valley sits at x 1.50 (was 1.62 .. 1.64): the steered tyre's sweep reaches in to x 1.61 there and
  the deeper notch had opened into the wheel well.
- A-pillars: each runs 0.20 down into the cowl, its lowest segment's cabin face body colour (no dark notch at the foot).
- Header 0.30 further back (z 0.05): out of the driver's view (8 degrees down, 70-degree field).
- Sails (C-pillars): closed solids from the B-pillar to the fastback's foot, standing in the body: one clean line where each
  leaves the haunch's crest, running down into the deck at the foot.
- Door slots 0.11 wide, floors 0.13 under the side, each closed at the shoulder crease by a dark backer plate (the side
  leans out under the crease, so a slot opened the overhang through from below).
- The intake's ends at x +-1.26 (was 1.50): inside the nose's swept tip.
- Shoulder crease 0.05 further out along the doors and the rear quarter (a harder bend).
- Rear quarter: a slim dark vent under the shoulder crease, over the cove's roof (z 2.33 .. 3.35, 0.09 tall, 0.10 deep,
  rising 0.04 toward the rear, its ends raked).
- Default body colour (176, 148, 104), a deep warm champagne for Roblox's strong sun ((214, 196, 160) came out cream).
- See-through checks after it: 0 of 7,785 rays straight up pass; 5 of 3,968 straight across pass, all in the tail's last
  0.05 .. 0.25 (z 8.1 / 8.3), where the tail's own recesses (the plate's patch, the blade's slot, the outlets' band) wrap
  round its swept, leaning corners: the openings of recesses, not holes into the car.

Frame of every number: the game's car frame, studs. Wheels stand on y = 0 (the road), +Y up, -Z = the nose, +X = the car's right.
Half-widths are |x|. model.py is the source of truth: every number here is read from it or from export\report.json. The
round-2 car (the bubble-canopy streamliner) is kept for comparison in renders\rounds\round2\ (with its model, design and
report).

## The idea
The light car of the set and the family's elegant GT: a closed two-seat coupe on the game's own six-spoke wheels, drawn
the way the Roadsters are drawn (straight facets meeting in hard creases, a dark lower body, dark glass in a body-colour
frame, a full-width light bar on the tail's top edge, round outlets in a black valance), keeping what made Solara Solara:
two front fenders standing proud of a low bonnet, the orange face of two swept brows, the cove along each flank with its
lit floor, haunches either side of the wing pad, the full-width tail blade.

## How the body is drawn
One loft along z (38 stations) of a 24-point half-section of straight facets, every feature line a hard crease all along:
floor - black chamfer - W (the paint / black line, the door's foot) - the side, leaning out - H (the shoulder, the main crease)
- the shoulder facet - the crown (a narrow flat top between two creases, B0 outside, B1 inside) - the inner facet - V (the
valley; over the bonnet a notch 0.11 deep and 0.11 wide = the bonnet's shut line) - the gutter floor - the lid's edge (a
step at the rear lid) - the lid / bonnet - the centre. Flat CDT end caps with a level line where their colour changes.
- Front fenders: crowns 3.08 over the front axle with a flat top from x 1.92 to 3.34 (the steered tyre's sweep, 32 degrees +
  0.12 rise + 0.15 clearance, reaches up to y 2.97 over x 2.28 .. 3.38); the bonnet between them low (2.36 at the axle) and
  wide (its edge at x 1.34 over the wheels, round 4: the valley at 1.50), so the road shows between the pods from the seat.
- Beltline 2.72 along the cabin (the crown), shoulder crease 2.38 .. 2.46, paint line 1.05.
- Rear haunches: crown 3.06 over the rear axle, falling to 2.65 at the wing pad and 2.42 at the tail (the Roadsters' rear
  fenders fall to the tail); behind the rear wheel the gutter stays inboard of the swept tyre to z 6.2 and swings out to
  x 2.6 by z 6.5 (round 3 found the arch opening the gutter from above at z 6.0: fixed).
- Wing pad: the lid flat at y 2.45 from z 6.2 to 7.95, 3.66 wide; the gutters beside it at y 2.20 .. 2.24 (0.13 of air
  under the wing's endplates).

## Greenhouse (the Roadsters' kind)
One glass skin lofted along z (14 stations): the windscreen ramps from the cowl (z -2.45) to the header (z 0.05, round 4;
was -0.25); the roof (edge 4.06, centre 4.18 .. 4.24) to z 2.40; the fastback ramps down to the rear lid at z 5.90. The
windscreen's and the fastback's feet hug the body's cross-section. Body-colour frame strips (0.14 wide, dark Trim inner
faces; the A-pillars' lowest segment body colour inside): A-pillars + roof rails + the fastback's edges, the header, the
B-pillars at z 1.80. The door window ahead of the B-pillar; behind it the sails (C-pillars): closed solids (outer faces
paint, inner wall and front end dark) rising from just under the haunch's crest to the roof's edge, standing in the body
and running down into the deck at the fastback's foot. The roof is a dark glass panel between the rails. Glass judged with
the game's glass: (24, 26, 30), Transparency 0.2.
- Door: shut lines at z -2.55 and 1.80 (0.11 wide slots, floors 0.13 under the side, each closed at the shoulder crease by
  a dark backer), the paint line W its foot, the beltline its top, the B-pillar over its rear line.

## Cabin
The seats are the game's (hips at z 0.60); the tub, footwells and dash cut from the body under the glass: dash top 2.55,
the yoke's recess on the driver's side, a centre screen, door cards and a console; Interior role = tan / saddle.
Roof inner over both seats 4.096 (>= 4.0); head 0.27, shoulders 0.26 from the dummy.

## Lights and details
Nose: two swept orange brows (Accent) from the nose's centre out over the fender fronts, white head lamps under their outer
halves, a dark intake, a black splitter and lower nose (below y 0.50). Flanks: the cove from behind the front wheel to ahead
of the rear wheel, its floor a glowing Accent band facing out. Tail: the blade = a full-width lit bar at y 1.98 with red
lamp ends (TailLamp), the plate under it upright (normal (0, 0, 1), centre (0, 1.50, 8.214)), a black valance below y 1.12
with a recessed band holding the four round BOOST outlets and fins between them; a dark diffuser.

## Palette (renders and the shop card)
Body deep warm champagne (176, 148, 104) (round 4; round 3's (214, 196, 160) came out cream in Roblox's sun); accent warm
amber-orange (255, 128, 24); interior saddle tan (150, 92, 52); trim /
lower body (30, 31, 35); glass (24, 26, 30) at Transparency 0.2. colours.png shows it also in (196, 26, 32), (26, 50, 132),
(20, 20, 22). One mesh per role; no painted shading.

## Numbers (export\report.json)
(Round 4's final run.) Size 6.824 x 4.257 x 16.77. Triangles 11,814 (Paint 4,895, Trim 4,247, Accent 872, HeadLamp 40,
TailLamp 138, Glass 156, Interior 1,466). Wheels at x +-2.83, z -4.90 / 5.00, radius 1.35 (front steer); arch 1.59;
clearances front 0.188 / 0.185 steered, rear 0.141. Wing at (0, 2.45, 7.05), normal (0, 1, 0), width 4.6 (0.13 of air
under its endplates). Eye (-1.30, 3.45, 1.05), passenger (1.30, 3.45, 1.05). Yoke hub (-1.30, 2.60, -0.36), tilt 20.
First person, share of the lower half of the view: fenders 0.047, bonnet 0.039, cabin (dash, pillars) 0.791, road 0.123;
of the upper half: header 0.000, A-pillars and rails 0.102, clear 0.898.
