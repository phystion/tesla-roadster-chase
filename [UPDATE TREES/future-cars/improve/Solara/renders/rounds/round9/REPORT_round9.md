# Solara, round 9: front A, "the pointed prow" (the user's pick), built into the car: report

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

## The car in three lines
The long grand tourer of round 8, with a new front: a pointed prow carrying a crisp spine. The prow's leading edge holds one thin light line (amber across the middle, white head lamps at the corners) that turns back a short way along the shoulder fold. That fold carries on over the front wheel into the flank's shoulder line, above the lit cove.
From z -3.17 back the car is round 8 exactly: canopy, flanks, coves, tail, cabin.
Champagne (176, 148, 104), amber (255, 128, 24), tan cabin (150, 92, 52).

## Refinements of the picked sketch
1. **The nose's side:** one fold, the shoulder line H.
   - It runs as a crisp crease from the white lamp's end up and back to the wheel arch's front.
   - Above the fold the face leans in 23 to 45 degrees; below it, out 6 to 10.
   - It continues over the arch into the flank's shoulder line and softens into round 8's fold by z -3.17.
   - The sill line W runs on round the nose's corner and across its face: the nose's dark band starts at W's own height, 0.66.
   - The fender tops keep one crisp front edge at z -6.60, across the fender only.
2. **The spine:** crisp from the point, fading smoothly into round 8's cowl by z -3.17. The tray's edge at the windscreen's foot is round 8's own.
3. **The light line:** one thin line right under the prow's leading edge (read from the built mesh). Amber in the middle, 0.08 tall; white head lamps at the corners, 0.10 tall (0.11 seen from ahead), each turning back along H and ending on it.
4. **The point:** a short upright face 0.52 wide with its corners rounded 0.08. The leading edge runs level across it at 1.24 and the spine rises from there.
5. **Under the line:** a closed painted face, the dark band, and a dark splitter turned to the prow in plan. No intake slot.

## Side top line
| Where | z | Height |
|---|---|---|
| Nose (the spine at the point) | -8.30 | 1.26 |
| Fender's front edge | -6.55 | 2.93 |
| Over the front axle | -4.80 | 3.10 |
| | -3.55 | 3.22 |
| Windscreen pillar's foot (round 8's) | -2.80 | 3.39 |
| Roof's peak | 0.20 | 4.26 |
| Fastback | 4.20 | 3.45 |
| | 5.20 | 3.00 |
| Tail | 6.20 | 2.72 |
| | 8.20 | 2.41 |

## BodyKits row (changes since round 8 in bold)
- **size:** (**6.818**, 4.31, 16.77); round 8 was 6.824
- **wheels:**
  - FL (-2.83, 1.35, -4.90) and FR (2.83, 1.35, -4.90): radius 1.35, steering
  - RL (-2.83, 1.35, 5.00) and RR (2.83, 1.35, 5.00): radius 1.35
  - arch 1.59
- **jets:** (-1.30, 0.36, -4.90), (1.30, 0.36, -4.90), (-1.85, 0.36, 5.00), (1.85, 0.36, 5.00)
- **thrusters:** (-0.416, 0.827, 7.970), (-1.210, 0.827, 7.924), (0.416, 0.827, 7.970), (1.210, 0.827, 7.924)
  - normal (-0.034, -0.223, 0.974)
- **eye:** (-1.30, 3.45, 1.05); eyePassenger (1.30, 3.45, 1.05)
- **hit:** (3.14, 7.65)
- **glow:** halfX 3.46, front -8.30, back 8.35, corner 0.5, sillX 2.26, sillY 0.38, **endY 0.26** (was 0.32), **noseW 3.51** (was 4.72), tailW 4.29, tailZ 7.95, sideZ0 -3.19, sideZ1 3.37, trailX 2.83, trailZ 5.55
- **accent** (255, 128, 24); **trim** (30, 31, 35)
- **wingMount:** at (0, 2.68, 7.00), normal (0, 1, 0), width 4.6
- **yoke:** hub (-1.30, 2.60, -0.36), tilt 20 degrees, column axis (0, -0.342, -0.940), clear disc 0.92 across, 0.55 deep
- **plate:** centre (0, 1.50, 8.214), normal (0, 0, 1), size 1.70 × 0.52
- **default body colour:** (176, 148, 104)

## Checks (final build)
| Check | Result | Limit |
|---|---|---|
| Head distance from body (both seats) | 0.256 | 0.15 |
| Shoulder distance from body (both seats) | 0.26 | 0.15 |
| Roof inside over each seat | 4.082 | 4.0 |
| Front wheel clearance, at rest / full steering | 0.188 / 0.185 | 0.12 |
| Rear wheel clearance | 0.141 | 0.12 |
| Dash top at z -1.0 | 2.55 | 2.75 |
| Lowest point (y) | 0.31 | 0.25 |
| Yoke disc: points inside the car | 0 of 5,580 (closest 0.022) | 0 |
| Deck above `at` under the stowed blade | -0.003 | 0.0005 |
| Deck at the wing posts | 0.105 .. 0.126 below `at` | 0.15 |
| Air under the endplates | 0.146 (feet 2.575, deck 2.429) | 0.1 |
| Road share of the lower view | 0.104 | 0.10 |
| Fenders' share | 0.029 | 0.029 (A's sketch) |
| Bonnet's share | 0.034 | 0.034 (A's sketch) |
| Header share of the upper view | 0.000 | 0 |
| Rays from above meeting the wheel well before paint | 0 of 6,108 | 0 |
| Lamp height, white / amber (seen from ahead) | 0.11 / 0.08 | 0.14 |

- Every wheel can rise 0.26 before it touches.
- First person, lower half: fenders 0.029, bonnet 0.034, cabin 0.833, road 0.104. Round 8 was 0.031 / 0.038 / 0.833 / 0.098.
- First person, upper half: header 0.000, pillars and rails 0.118, clear 0.882.
- See-through rays:
  - Straight across: 5 of 3,955 pass, all round 8's own: two at the glass foot (y 2.8, z 6.0) and (2.7, 6.3); three at the tail (0.9, 8.1), (1.0, 8.1), (1.7, 8.3).
  - Straight up: 0 of 7,527.
- Enclosure: the body is closed after all cuts (0 open, 0 non-manifold edges). Every role has 0 degenerate, 0 doubled and 0 non-manifold faces.
- Mirror check (off-mirror vertices):
  - Glass, TailLamp, HeadLamp and Interior: 0.
  - Paint: 1, at most 0.001 off at the point.
  - Accent: 10 at the point, up to 0.0016 off (rounding in the cut), and 1 at the yoke side's dash strip, as in round 8.
  - Trim: 142, from the yoke recess on the driver's side, as in round 8.

## Meshes against round 8 (`export_round8_uploaded\` = Solara3 as uploaded)
- **New, to upload:** Paint (4,493 triangles), Trim (3,647), Accent (671), HeadLamp (304).
- **Round 8's file byte for byte, keep Solara3's ids:**
  - TailLamp (146) 90112154560813
  - Glass (204) 89202702338763
  - Interior (1,464) 80294342517552
- Interior's door cards came out of the cut split along other diagonals: 14 / 8 triangles differ, the area matches to 1e-6, and one edge midpoint is 0.0003 off. The surface is the same, so round 8's file is kept.
- Total as exported: 10,929 (budget 12,000; largest mesh 4,493 of 10,000; cabin 1,464 of 4,000).

## Render rounds
1. **r9a:** found a notch at the arch's front-top edge, a sideways see-through at the point, a V-kink in the white lamp at each corner, and the bonnet share 0.001 over the sketch's.
2. **r9b:** all four fixed; every number met.
3. **Final:** a stronger shoulder fold at the wheel's front, then the full build.
   - I tried wider fender tops at the nose to smooth a highlight. That raised the fender and bonnet shares to 0.030 / 0.035, so I reverted it.
   - I ran the full build three times on the same design; the second and third runs only fixed the test that decides which files keep round 8's bytes. The renders are the same.

## Still weak
- From the full front three-quarter view the shoulder fold is subtle; it reads clearly up close and from the side.
- A soft highlight remains on each fender's inner face near the nose.
- There is a change of surface style at the windscreen's feet: the front is faceted, round 8's body behind it smooth. It reads as one car in the renders.
- The spine stops just short of the glass. It must, for the glass to stay round 8's.
- The tray's small edge steps at the windscreen's foot are round 8's own.
- Not seen in Roblox. Not uploaded.

## Not done
- Nothing in Studio, no upload, no Toolbox insert, no game file edited.
- `export_round8_uploaded\` keeps the uploaded Solara3 set.

## Files
All under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Solara\`:
- `model.py`:
  - `-- --round 9` builds and exports round 9 (front A).
  - `-- --front A1|B|C|NOW --options` re-renders the sketch, the other options or round 8 without touching `export\`.
- `DESIGN.md` (round-9 section)
- `export\` (7 OBJs and `report.json`)
- `renders\`:
  - views: `front3q`, `rear3q`, `side`, `silhouette_side`, `top`, `front`, `rear`, `wire`
  - colour: `front3q_colour`, `rear3q_colour`, `colours`
  - cabin: `interior_driver`, `interior_cutaway`
  - comparisons: `old_vs_new_front.png`, `old_vs_new_side.png`
- `renders\rounds\round8\` (round 8's renders, script, design notes and report) and `renders\rounds\*_r9.png`
- `renders\front_options\` (the three options and the sheet)
