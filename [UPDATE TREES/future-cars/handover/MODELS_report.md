# Report: the two modelled cars, Nightfall and Solara

Final full run: 2026-11-21 ~17:28Z, `tools\model_cars.py` with no arguments (both cars, about 25 s). Every output on disk
comes from that run of the current script: `reduced\Nightfall\*.fbx` + `report.json`, `reduced\Solara\*.fbx` +
`report.json`, and the stills in `shots\modelled\`. The `*_wip_*` iteration stills are deleted. Nothing here has been
uploaded or put in a place: these are files only.

Both cars are original designs after the references: no maker's badge, logo, grille signature or name anywhere.
Nightfall's nose is a cyan "blade" over one pill intake (not kidney grilles); Solara's nose is a beak between two caves.

## How to run

```
"D:\Program Files\Steam\steamapps\common\Blender\blender.exe" --background --factory-startup --python "<...>\future-cars\tools\model_cars.py" -- [Nightfall] [Solara] [--quick] [--debug] [--views ref1,front3q,...]
```
No car names = both. `--quick` renders `shots\modelled\<Car>_wip_<view>.png` only (no export, no measurements).
`--debug` = grey paint and light-blue glass, for judging forms. The script rebuilds everything from its tables.

## Every limit, as measured on the final run

| Limit | Required | Nightfall | Solara |
|---|---|---|---|
| Triangles as drawn (wheels counted 4 times) | <= 12,000 | **10,536** | **11,208** |
| Largest single mesh | <= 10,000 | 4,104 (Trim) | 4,786 (Paint) |
| Interior | <= 600 | 492 | 522 |
| Wheel pair (Tyre + Rim) | <= 520 | (hover) | **480** (192 + 288) |
| Wheel to body, at rest (least) | >= 0.12 | (hover) | front 0.1347, rear 0.1288 |
| Wheel to body, steered -17..17 deg (least) | >= 0.12 | (hover) | front 0.1334 (at +-17 deg) |
| Daylight rays straight across | 0 | 0 of 3,643 | 0 of 3,371 |
| Daylight rays straight up | 0 | 0 of 10,663 | 0 of 10,245 |
| Light faces over a parallel surface: least gap | >= 0.02 | Accent 0.0246, HeadLamp 0.0297, TailLamp 0.0291 (0 under 0.02) | Accent 0.0300, HeadLamp 0.0296, TailLamp 0.0288 (0 under 0.02) |
| Near-coplanar face pairs between roles | 0 | 0 | 0 |
| Left-right symmetry: faces without a mirror / largest vertex miss | 0 / 0 | 0 / 0.0 in all 7 roles | 0 / 0.0 in all 7 body roles (wheels: one wheel, cloned) |
| Degenerate / doubled / inward-turned closed islands | 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| FBX read back = exported | equal | every role: all vertices max diff 0.0, triangles identical, axes Y up / -Z front, unit 100, identity transform, vertex colours = tones | same, all 9 roles |
| Cabin furniture vs glass / paint / trim (least, crossings) | no crossing | 0.930 / 0.625 / 0.400, 0 crossing pairs, 0 furniture vertices uncovered | 0.386 / 0.359 / 0.350, 0, 0 |
| Driver's eye: room round it, glass over it, level look ahead | inside, sees out | 0.283 to the seat back, glass 0.889 above, meets the windscreen first | 0.281, glass 0.616 above, meets the windscreen first |

### The daylight measurement was fixed, and why (proof)
The first rule took each 0.1-stud slice's heights from every Paint / Trim vertex within 0.1 of it. That also tested
heights where the body has no section at that exact y: between Nightfall's rear deck and its wing (whose end plates,
with nothing under them, reach past the tail), and past the very tip of a tapering nose or tail. The rule now reads
each slice's section from the closed body shell itself (the lofted body after its cuts, no wing / pods / lamps /
glass), by vertical rays every 0.1 across: lowest point to the highest top, held under the glass. Proof that the old
failures were the rule's, not holes: the report keeps the old rule (`band_*`): Nightfall 66 old-rule rays, **all 66**
outside the shell's section at their y; Solara 7, **all 7** outside. The new rule did find two real gaps on the way,
both fixed in the model, not the rule: the cabin cut broke through Nightfall's new concave door, and its nose intake
was see-through sideways at the tip (narrowed to +-1.5 and the bumper face kept square below the blade).

## Game coordinates (studs, +Y up, nose toward -Z, +X = the car's right, ground y = 0, origin mid-footprint)

Meshes: `reduced\<Car>\<Role>.fbx`, all in this frame with identity transforms (Roblox places a MeshPart by its box
centre: each box is in `report.json` > meshes > <Role> > box). Wheels (Solara): Tyre and Rim are modelled at the origin,
axle along X, outer face +X: clone one per corner at its centre, turn the left ones 180 deg about Y.

### Nightfall (hover, no wheels)
- **size** (W, H, L) 7.047 x 3.754 x 16.105 (lowest point y 0.60 = the pods' undersides; canopy apex y 4.35).
- **hover pods** radius 0.92, centres at their undersides (y 0.60): FL (-2.55, 0.60, -4.90), FR (2.55, 0.60, -4.90),
  RL (-2.55, 0.60, 4.85), RR (2.55, 0.60, 4.85); each a can from y 0.60 up into the body. **jets** (FLY exits, order
  FL FR RL RR) = those four points, pointing (0, -1, 0). Body underside y 0.90.
- **BOOST outlets** (exit plane = the bezel lips): (-1.05, 1.95, 8.065) and (1.05, 1.95, 8.065), radius 0.27, out +Z.
- **lamps** (right-hand piece; left = x negated): head lamp centre (1.621, 2.418, -7.850), size 1.013 x 0.127 x 0.232,
  facing -Z; tail lamp bar half centre (1.204, 2.550, 7.854), size 2.407 x 0.155 x 0.420, facing +Z (one bar across
  the tail, x -2.41..2.41).
- **seats**: hip (driver) (-1.05, 1.75, 1.25), passenger (1.05, 1.75, 1.25); **eye** (driver) (-1.05, 3.414, 1.791),
  passenger (1.05, 3.414, 1.791) = 1.75 from the hip along the 18-deg seat back (an estimate: the game tunes its eye).
- **accent colour** for the row: (40, 230, 255) cyan; Trim tones (22,22,25) (36,37,42) (60,62,68); Interior (30,31,35)
  (48,49,55) (72,74,80). Paint is the player's paint (stills: (24, 25, 28) satin black).

### Solara (wheeled)
- **size** body 6.852 x 3.338 x 16.670; with wheels 6.852 x 3.788 x 16.670 (wheels touch y 0).
- **wheels**: radius 1.35, width 1.02, centres FL (-2.83, 1.35, -4.90), FR (2.83, 1.35, -4.90), RL (-2.83, 1.35, 5.10),
  RR (2.83, 1.35, 5.10); fronts steer +-17 deg (the wells are cut for it). Wheelbase 10.0, track 5.66.
- **BOOST outlets**: (-0.85, 1.12, 8.291) and (0.85, 1.12, 8.291), radius 0.26, out +Z. **jets** (no pods): under the
  floor inboard of each well, (+-1.80, 0.44, -4.90 / 5.10), pointing down.
- **lamps** (right-hand piece): head lamp line centre (1.385, 1.404, -7.852), size 1.683 x 0.569 x 0.742, facing -Z;
  tail lamp arc half centre (0.808, 1.674, 8.122), size 1.616 x 0.200 x 0.343, facing +Z.
- **seats**: hip (-0.98, 1.25, 1.00) / (0.98, 1.25, 1.00); **eye** (-0.98, 2.873, 1.656) / (0.98, 2.873, 1.656) (22-deg
  seat back).
- **accent colour**: (255, 100, 10) deep orange. Rim tones: lip / blades (198,200,205), barrel and back plate
  (236,104,28) orange (reads like the reference's glowing wheels; no glow in game), hub (120,123,130); Tyre (26,26,28);
  Trim (24,24,27) (74,76,82); Interior (86,60,42) tub, (214,204,190) seats, (150,118,92) frames.

## Triangles per role (final run)
- Nightfall: Paint 3,208, Trim 4,104, Accent 1,408, HeadLamp 140, TailLamp 212, Glass 972, Interior 492 = **10,536**.
- Solara: Paint 4,786, Trim 1,796, Accent 788, HeadLamp 236, TailLamp 188, Glass 972, Interior 522, Tyre 192, Rim 288
  (x 4 = 1,920 drawn) = **11,208** as drawn.

## What changed in this job (on top of MODELS.md)
- Limits: symmetric half-built boxes and spine strip; wheel wells cut by support-line rings (the old ray samples cut
  the hull's corners: that was the rear well's 0.05 and the front's 0.118); a lighter wheel pair; the daylight rule;
  the tail lamp bar lifted clear of the BOOST bezels; FBX read-back now compares every vertex and triangle.
- Nightfall's look: a thicker, muscular body (beltline 3.1, front fenders 3.45, rear haunches 3.70); a wasp-waist flank
  (overhanging shoulder, concave door, sill blade with the cyan line dropping behind the front fender and rising to the
  rear); a bigger raked side intake; a tall dark canopy with a fastback; a blunt nose with a smooth top edge (the
  lumps were a valley in the nose sections plus dissolve slivers on the paint); thin raked wing end plates.
- Solara's look: deep orange glow (AgX "Medium High Contrast" look, emission 0.55: plain AgX turned it salmon); the
  front pods' inner flanks smooth (they had 4 segments for an S-curve: creases); a taller glowing flank channel;
  orange rim barrels; light interior; seat backs now recline backward (they leaned forward over the cushions: a bug
  in both cars, found by the eye check).
- Stills: glass without dither grain or speckled shadows; Nightfall's canopy near black as in its reference.

## Stills (`shots\modelled\`)
Per car: `<Car>_ref1` / `_ref2` (the reference's view), `_front3q`, `_side`, `_rear3q`, `_wire`, plus `_top`,
`_front_low`, `_red_front3q` (the paint taking a player colour); and `lineup.png` (both cars beside a 16 x 7.6 x 4 box
standing for the game's Roadster).

## What still differs from the references
- **Nightfall** (ref 1): the reference's front fenders are rounder and its nose more curved in plan (ours is blunter
  and boxier at the corners); its canopy is a wider wrap-around screen with visible pillars (ours is one dark bubble
  with a long fastback); its bonnet has a carbon-weave middle panel (ours is one tone, the panel only in the form);
  its side intake sits higher and darker in a deeper scallop. The stills' camera is near but not fitted to the photo.
- **Solara** (ref 2): the reference's canopy is larger, framed by a dark outline, its cabin lit orange (ours is clear
  glass over a cream / brown cabin); its nose caves are bigger and wrap round the corners, with a dark rim and a
  glowing line over each (ours: smaller ovals glowing flat inside, a white lamp line over each); its flank is a deep
  concave cove round the glowing channel (ours: a trapezoid slot in a mostly convex flank); its wheels glow orange
  through the blades (ours: an orange barrel, no glow, since the game's Rim mesh cannot be partly Neon); its tyres are
  thinner. Seats and dash are boxes in both cars.

## With more time
1. Fit each reference's camera (least squares on shared points) and lay the photo over the render at one scale, as in
   `[UPDATE TREES\car\fit\`, then correct proportions by numbers rather than by eye.
2. Solara: a dark canopy outline (a thin Trim rim at the glass base), bigger wrap-round caves, a concave flank cove;
   a separate glowing wheel disc would need a new role the game does not have yet.
3. Nightfall: rounder front fenders and nose corners in plan, A-pillars / a wider windscreen, a deeper door scallop.
4. Interiors: shaped seats (lofted, not boxes) and a yoke, within the 600 budget.
5. Check both in the game's own lighting (Neon accents, the Glass role's transparency): the stills are Blender's.
