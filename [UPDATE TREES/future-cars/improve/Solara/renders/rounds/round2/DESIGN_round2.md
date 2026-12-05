# Solara, remodelled: design (round 1 of the improvement; written before modelling, brought to the final numbers after round 5)

Frame of every number: the game's car frame, studs. Wheels stand on y = 0 (the road), +Y up, -Z = the nose, +X = the car's right.
Half-widths are |x|. The script (model.py) works in this frame and only turns it into Blender's (x, -z, y) to render and to run
booleans. model.py is the source of truth: every number here is read from it or from export\report.json.

## The idea
An elegant white wheeled streamliner after the user's reference (`[ new models\refs\ref2_white_concept_car_orange_glow.webp`):
two pontoon front fenders standing proud of a low bonnet, a big bubble canopy with a thin dark frame over a full cabin, a deep
teardrop cove carved along each flank with an orange glow lying in its floor, rear haunches standing up either side of a flat
rear deck, and a short Kamm tail that leans forward toward its foot. It is the "soft" car of the set: every surface is smooth,
but every edge is a deliberate cut: the fender / bonnet shut lines, the shoulder over the cove, the cove's raked front wall,
the arch lips, the intake and the lamp openings.

## Signature (what reads from 100 studs)
The reference's orange face: two wide swept orange brows (glowing slots) rising from beside the nose's centre out over the
fender fronts, a white head lamp recessed under each brow's outer half, a deep smile-shaped intake below them. At the tail a
full-width glowing blade (orange in the middle, the red tail lamps at its ends) in a deep slot, two round BOOST outlets
glowing inside. The orange glow in the floor of each flank cove. White body, a big clear bubble with a thin dark rim and one
slim body-coloured hoop over it behind the seats.

## One shoulder line
Front fender crown (y 3.12 over the front wheel) -> down the fender's trailing edge onto the beltline (2.72 along the cabin),
with the cove's roof under it (y 2.42 behind the front wheel, falling to 1.74 at the cove's tail point) -> it rises again into
the rear haunch (crown 3.18 over the rear wheel) -> down to the tail (1.94). The fender / body cut is the valley crease between each pod and the bonnet: a V-groove shut line (0.05 deep) from
z -7.60 to -3.45, joined across the car by the bonnet's rear shut line at z -3.22 in front of the glass.

## Outline (key stations)
| | z | what |
|---|---|---|
| nose | -8.35 | flat nose face (swept back at its sides in plan); bonnet's leading edge y 1.20; splitter lip to -8.42 |
| front axle | -4.90 | wheels r 1.35 at x +-2.83; fender crown y 3.12 at x 2.82; valley crease x 1.48 y 2.48; bonnet centre y 2.52 |
| cove | -2.95 .. 3.55 | teardrop: tall behind the front wheel (floor 0.96, roof 2.42), closing to a point ahead of the rear wheel |
| canopy tip | -2.95 | the glass starts on the bonnet's centre line, y 2.55 |
| firewall / dash | -2.30 / -0.95 | dash top 2.55 (limit 2.75 at z -1.0) |
| roof peak | +1.10 | glass y 4.26 at the centre; 4.06 or more over both seats (x +-1.3) |
| seat hips | +0.62 | x +-1.30, hips y 1.10, cushion top 0.88, cabin floor 0.75 |
| rear bulkhead | +2.35 | behind the seats; a dark tray runs on under the glass to its tail |
| hoop | +2.55 | a body-coloured band 0.14 wide round the glass (0.06 under it to 0.05 over), its feet in the body |
| canopy tail | +4.58 | the glass ends on the rear deck |
| rear axle | +5.00 | haunch crown y 3.18 at x 2.92 |
| wing pad | +6.70 .. +7.60 | flat deck y 2.45, flat to x +-2.42 at z 7.35: wingMount at (0, 2.45, 7.35), normal (0, 1, 0), width 4.3 |
| tail | +8.35 | Kamm face, top y 1.94, leaning 0.30 forward toward its foot; light blade y 1.70 +- 0.11 in a 0.20-deep slot |

Plan (half-width at the widest low line): 1.85 at the nose face, 3.00 at z -7.60, 3.45 over the front wheel, a waist of 3.10
along the cove, 3.45 over the rear wheel, 2.80 at z 7.60, 2.16 at the tail. Length 16.76, width 6.80 over the game's tyres (body
6.74), height 4.26 at the glass's peak.

## Wheels (the game's own wheel, not modelled)
Radius 1.35 (unchanged), centres FL (-2.83, 1.35, -4.90), FR (2.83, 1.35, -4.90), RL (-2.83, 1.35, 5.00), RR (2.83, 1.35, 5.00)
(the rear axle moved 0.10 forward from the old 5.10). The Roadster wheel scaled by 1.35 / 1.3: front tyre 0.935 wide, rear
1.142. Arches cut by the tyre swept through the steering (+-32 degrees at the front: the rig's 30.9 at full lock plus Ackermann)
and up 0.12 of suspension rise, grown by 0.15; liners dark (Trim). Measured: front 0.188 clear at rest, 0.185 over the whole
steer; rear 0.141; a tyre first touches after 0.26 of rise: arch 1.59.

## The cabin
Floor 0.75; two seats (cushion, bolsters, an 18-degree reclined back with wings, headrest) at x +-1.30; a low dash (top 2.55)
with a centre screen recess and an orange light line; the footwell under it; the yoke's column stub in its recess on the
driver's side (hub (-1.30, 2.60, -0.36), the column along (0, -0.342, -0.940), a clear disc 0.92 across and 0.55 deep round
the hub); door cards with an armrest and an orange light line; a centre console with an orange line; the rear bulkhead; a dark
tray under the glass's tail. Seats and door cards Interior (the cabin colour), the tub, dash, console and bulkhead Trim, light
lines Accent. Eye (-1.30, 3.45, 1.05) / passenger (1.30, 3.45, 1.05).

## Nose and tail details
- Nose: two swept orange brows, x 0.26 .. 2.78 each side, centre line y 1.12 rising to 1.52, 0.10 tall at the inner end and
  0.18 from the middle on, in 0.07-deep slots that glow walls and all (Accent); a head lamp under each brow's outer half
  (x 1.62 .. 2.66, 0.24 tall in its middle, lens-shaped), a HeadLamp lens at the back of a 0.22-deep dark pocket; the
  intake below them, its top a smile (y 0.96 at the middle, 1.035 at x +-1.30), its bottom level at 0.56, its ends rounded
  out to x +-1.50, 1.15 deep, a dark vane across it at half height; a dark splitter lip under it.
- Tail: the blade, its main feature: 0.22 tall (y 1.59 .. 1.81) in a 0.20-deep slot that glows walls and all, orange over
  x +-1.20, the red tail lamps x 1.28 .. 1.86 (narrowing into the tail's corner); a flat plate patch 1.70 x 0.52 (y 0.98 ..
  1.50) set square to the leaning face; two BOOST outlets (r 0.20 in raised bezels r 0.27, at (+-1.42, 1.24)) square to the
  face, their bottoms glowing; a diffuser tunnel x +-1.10 rising under the tail.
- A vertical air outlet through each front fender's trailing wall, from the wheel well into the cove (x 2.97 .. 3.25,
  y 1.36 .. 2.08).

## How the surface is built (what keeps it clean)
A loft of half-sections (feature lines K F W H B V T along z, monotone cubic interpolation) closed at each end by a flat
constrained-Delaunay cap, then warped: the ends' sides swept in plan (the tail's gently: 0.035 x the half-width squared,
brought in from z 6.4 over 1.9, so the haunches' highlights run clean into the tail), the tail leaning forward toward its foot
(brought in from z 7.2 over 1.1). The haunch crowns land on the wing pad gently (y 3.18 at the rear axle, 3.00, 2.66, 2.45 at
z 6.70). Openings are exact boolean cuts on the whole mirrored shell, one cutter per boolean; seats and trims are
unions. The paint's normals are taken from the uncut shell's own smooth shading wherever a face lies on it, so the cuts'
re-triangulation does not ripple the highlights (the OBJ carries those normals; the uploader sets them per face corner).

## What this fixes against the old Solara
- The seat fit: the old canopy was 3.50 over the driver's head point (a seated head poked 0.45 through); now 4.06 or more.
- A quiet face -> the reference's bold orange face: swept glowing brows over recessed head lamps, a deep smile intake.
- A blob with no edges -> designed cuts: fender / bonnet shut lines, a shoulder over a carved cove, crisp arch lips, real
  openings.
- Lamps stuck on -> recessed lamp units in pockets, light blades in channels.
- A dark solid dome -> clear glass with a thin dark frame over a full cabin.
- Rear wheel cleared by 0.07 and touching after 0.13 of rise -> 0.141 clear, 0.26 of rise; fronts cut for 32 degrees of steer.
- No wing mount -> a flat deck pad behind the haunches: the deck nowhere above `at` under the stowed blade, within 0.005 of
  it at the posts, 0.16 under the deployed endplates.
