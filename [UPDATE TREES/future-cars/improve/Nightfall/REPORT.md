# Nightfall, round 5 (modern restyle): report

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

The brief is `improve\BRIEF_Round6_modern.md`. The user's words: "make sure models look like modern futuristic cars".

There were five render rounds, r20 to r24, and r24 is the delivered car. Every check in `model.py` passes on it. Nothing was written in Studio, nothing was uploaded, no Toolbox model was inserted, and no game file was touched.

## What changed (against round 4, as uploaded to cars2)
- **Silhouette.** It was three boxes; now it is one line.
  - The cowl moved forward to z -3.8. The bonnet rises at 15.6 degrees into a 22.2-degree windscreen, 6.6 degrees apart where they meet.
  - The crest is 4.191 at z -0.25.
  - The fastback falls at about 0.3 a stud to a flat pad at 2.66 (round 4's deck was at 2.96), which ends in a Kamm edge.
- **Canopy.** It is one dark visor.
  - The A pillars and roof rails are Trim inside and out, and there is no B pillar.
  - From above it is a shield: as wide as the fenders at the cowl, 2.75 over the seats, then narrowing to a point at z 5.3.
- **Skin.** The bonnet panel, every shut line, the louvre stack, the lit waist line and the black rear quarter are gone.
  - Each side keeps two creases: the shoulder line (H) and the sill undercut. The bonnet has its own two creases that meet at the nose tip as an arrow.
  - There are no handles and no mirrors.
- **Nose.** The toothed chin tray and the 0.30-tall lamp boxes are gone.
  - Two head-lamp blades (0.11 tall) run up and out and wrap the corners.
  - Two vertical air curtains run from the nose corners into the front wheel wells. Each is 0.38 wide and 0.56 tall, dark inside, and outlined in light.
  - The chin carries a clean splitter blade (y 0.42 .. 0.565).
- **Rear.** The tall black box with four pipes is gone.
  - A full-width red blade (0.10 tall) sits on the Kamm edge and wraps the corners.
  - Under it is a diffuser 1.0 deep (x +-2.30), with five fins and a lit outline round its mouth. The four BOOST outlets sit in its back wall.
  - Flying buttresses run from the roof rails' ends (z 2.0) to the pad (z 6.45) over dark tunnels. They taper from 0.54 x 0.14 to 0.34 x 0.10.
- **Colour.**
  - Default body (60, 34, 106) becomes (34, 22, 58): a near-black midnight violet with relative luminance 0.012 against 0.033, about 37% of the old.
  - Accent (128, 96, 255) becomes violet-blue (108, 108, 255).
  - The cabin stays dark with violet seat inserts (146, 104, 232).

## The eight points, judged on r24
1. **One-line silhouette: pass, with one weak spot.**
   - Measured: no dip before the crest (0.000) and no rise after it (0.000). The cowl is 6.6 degrees (limit 12).
   - The tail falls steadily to the pad. r24 removed r23's flat shelf over the rear wheel: 0.6 long at 3.31.
   - **Weak:** the crest at z -0.25 is only 0.18 ahead of the car's middle (z -0.07). The roof stays within 0.035 of its top from z -0.6 to 1.5, because the fixed seats' heads need the glass there (at least 4.023 over the head). The eye reads a flat, centred roof, not a strong cab-forward.
   - The last 1.45 of the line is the required flat wing pad.
2. **One dark canopy: pass, with one weak spot.**
   - The windscreen, side glass and roof glass form one shape. Pillars and rails are Trim, there is no body-colour pillar, and it is a shield from above.
   - The only body colour touching the canopy is the buttresses' start at the roof rails' ends.
   - **Weak:** in the side render, the side glass's sharp inward turn behind the seats catches the light as a bright slanted band that looks like a pillar. It is a reflection, not geometry.
3. **Taut clean skin: pass.**
   - Two feature lines a side, plus the bonnet's two creases.
   - No bonnet lid, vent panel, boot outline, shut lines, handles or mirrors.
   - Facets show on the curved panels in close views (a low triangle count, by design).
4. **Closed EV nose: pass.**
   - No grille, no kidney shapes, no badge and no lamp boxes.
   - The shield is closed. Air goes through two vertical curtains at the corners and under the dark receding chin.
   - I dropped the planned thin slot and the light line across the nose: in r20 that line read as a lit grille mouth.
5. **Light is the decoration: pass.**
   - Head lamps: two blades 0.11 tall (limit 0.14).
   - Tail: one full-width blade 0.10 tall that wraps the corners.
   - Accent lines 0.06 wide (the limit is 0.05 - 0.09; the lesson said 0.05 - 0.08 is plenty) run round each curtain, along each sill undercut and round the diffuser's mouth.
   - Each curtain outline has a 0.11 break at its top inner corner.
   - Side-view shares: Accent 1.2%, HeadLamp 0.1%, TailLamp 0.1%.
6. **Dark aero, floating body: pass, with one weak spot.**
   - Paint starts at y 1.08 mid-door: about the lower 24% of the body side is dark.
   - Splitter blade, sill blade, a diffuser 1.0 deep with five fins, and tunnels with a floor at 2.50 (up to about 0.7 deep), ramping out onto the pad.
   - Every recess is at least 0.12 deep. There is no flat dark panel anywhere on the paint.
   - **Weak:** from a high rear view the fins show as a comb against the renders' light floor. On Roblox's dark road this should read much less.
7. **Stance: pass.**
   - The game's wheel at radius 1.30, the largest this row has used, at the row's corners (+-2.80; z -4.85 / 4.95).
   - Arch 1.41; clearance 0.136 at rest and over full steering.
   - Lowest point 0.42 (the splitter); belly 0.43.
   - Overhangs: 3.20 front (3.35 with the splitter) and 3.10 rear.
8. **Rear: pass, with one weak spot.**
   - The fastback ends in a flat pad and a sharp Kamm edge, with the light blade on that edge and the diffuser under it.
   - The BOOST thrusters sit inside the diffuser, in its back wall.
   - The pad is flat (spread 0.000) and drawn as the fastback's last step.
   - **Weak:** the tail face between the blade and the diffuser is a plain body-colour panel about 1.1 tall with the plate. It reads slab-like from straight behind.

**Nightfall's own character:**
- It has the hardest creases: K, R, W, H, C and V are all sharp.
- Ref1's outlined nose openings appear as two curtains outlined in light, not as grilles.
- It has the flying buttresses with tunnels and a diffuser 1.0 deep.
- The near-black violet with violet-blue light reads menacing in the colour renders.
- I have not compared its width and height with the other two cars' round-5 numbers, so I don't claim "lowest and widest" is proven.

## The BodyKits row (round 5 = r24, measured on the exported meshes, `export\report.json`)
- **Size W x H x L:** 7.10 x 4.191 x 16.248 (was 7.04 x 4.18 x 16.325). L includes the splitter; the body runs z -8.05 .. 8.05.
- **Wheels (unchanged):** (+-2.80, 1.30, -4.85) steer; (+-2.80, 1.30, 4.95); radius 1.30.
- **Arch:** 1.41 (unchanged).
- **Jets (unchanged):** (+-1.29, 0.44, -4.85) and (+-1.86, 0.46, 4.95).
- **Thrusters:** (+-0.56, 0.90, 7.09) and (+-1.68, 0.90, 7.09). They were (.., 1.28, 7.84) and are now inside the diffuser.
- **Eye (unchanged):** (-1.3, 3.45, 1.05); passenger (1.3, 3.45, 1.05).
- **Hit (unchanged):** {3.25, 7.35}.
- **Wing mount:** at (0, 2.66, 7.40), normal (0, 1, 0), width 6.9.
  - It was at (0, 2.96, 7.40) with width 6.4.
  - The wider wing spans the tail blade (6.62 wide). Its end plates hang just outside the tail, with no body under their feet.
- **Yoke (unchanged):** hub (-1.3, 2.6, -0.36), tilt 20.
- **Plate:** centre (0, 1.96, 8.05), normal (0, 0, 1). It was (0, 2.22, 8.05).
- **Glow:**
  - Changed: halfX 3.52 (was 3.51), front -8.20 (was -8.28), sillX 2.70 (was 2.58), endY 0.37 (was 0.35), noseW 4.39 (was 2.21), tailW 5.95 (was 5.6).
  - Unchanged: back 8.05, corner 2.4, sillY 0.39, tailZ 7.65, sideZ0 -3.12, sideZ1 3.25, trailX 2.80, trailZ 5.50.
  - The corner 2.4 is a hand value: Solara's rule gives 0.5 for a V nose.
- **Colours:**
  - Proposed default body (34, 22, 58) and accent (108, 108, 255).
  - Unchanged: trim (24, 25, 28), interior default (146, 104, 232), glass (24, 26, 30).
- **Glass transparency:** Glass 0.28, GlassRoof 0.20 (unchanged).
- **Triangles: 9,310** (was 10,848).

| Mesh | Triangles | Centre | Size |
|---|---|---|---|
| Paint | 2,072 | (0, 2.483, 0) | 7.04 x 2.946 x 16.10 |
| Trim | 6,332 | (0, 2.273, -0.074) | 7.10 x 3.706 x 16.248 |
| Accent | 264 | (0, 1.517, 0.120) | 5.987 x 1.917 x 15.759 |
| HeadLamp | 24 | (0, 1.490, -7.276) | 6.007 x 0.390 x 0.988 |
| TailLamp | 20 | (0, 2.530, 7.797) | 6.616 x 0.100 x 0.453 |
| Glass | 184 | (0, 3.531, 0.75) | 5.50 x 0.979 x 9.098 |
| GlassRoof | 368 | (0, 3.522, 0.75) | 4.940 x 1.338 x 9.098 |
| Interior | 46 | (0, 1.892, 0.846) | 3.40 x 1.985 x 1.852 |

## Checks (r24; `fail` is empty for both the main checks and the design checks)
- **Budget:** 9,310 of 12,000. Interior 46 of 4,000; the largest mesh is Trim at 6,332 of 10,000.
- **Body and seats:**
  - The body is closed (0 edges not shared by exactly two faces, 0 flipped edges), volume 146.0.
  - No role has degenerate or doubled faces.
  - Paint, glass and lamps are exact mirrors. The faces without a mirror (Trim 242, Accent 8) are the driver's own pod and dash light, by design.
  - Seats: 404 triangles, mirror-exact.
- **Fit:**
  - Head clearance 0.266 and shoulders 0.291, for both seats.
  - Glass over the heads is at least 4.023; the walls at the shoulders are at least 2.57.
  - Legs clear by 0.016; the dash top at z -1 is 2.677.
- **Wheels:** 0.136 at rest and over steering on all four; a tyre first touches after 0.13 of rise.
- **Wing mount:**
  - The deck is flat (spread 0.000) and nothing is over the stowed blade.
  - The deployed wing crosses 0 faces, with 0.297 of clearance.
- **Yoke:** the disc is clear.
- **Plate:** flat (spread 0.000).
- **Daylight:** 0 of 3,750 rays get through across the body and 0 of 10,639 upward.
- **Interior:** seen only through glass (0 of 3,825 rays escape without glass).
- **First person** (r24 against round 4):
  - Blocked above the horizon: 9.49% (10.49%). The 0 - 10 degree band: 5.59% (5.0%).
  - A pillars 0.228 / 0.229.
  - Road seen below the horizon: 13.92% (20.95%).
  - The nose is not in view; only the cowl and the right fender top are seen ahead.
- **Design:**
  - Crest 4.191 at z -0.25; dip 0.000; rise 0.000; cowl 15.6 / 22.2 = 6.6 degrees.
  - Lamp blade 0.11, tail blade 0.10, light lines 0.06.
  - Side-view shares: Paint 68%, Trim 30.7%, Accent 1.2%, glass 13.2%.
- **Exports:**
  - `obj_check`: winding agrees with normals (1.0000) in every role.
  - The upload form equals the plain form.
  - 0 open edges at both weld grids.

## Rounds (front3q, side and silhouette_side of each are in `renders\rounds\`)
- **r20** (the restyle's first build): this round found the problems r21 fixed.
  - The crest sat behind the middle and the tail was high and blunt (the pad at 2.86).
  - The lit line across the nose read as a grille mouth, the square curtains read as lamp boxes, and the buttresses were thin struts.
  - The checks failed:
    - The wing deck's crown spread 0.034.
    - Daylight came through the lower tail.
    - The wing check crashed on the blade tips.
- **r21:** fixed all of that.
  - The crest moved to z -0.25, the pad to 2.66, and the tail now tapers.
  - The curtains became tall slots with closed light outlines.
  - The diffuser narrowed to +-2.30 with its fins inside the mouth, and the tail blade groove became 0.045 deep.
  - The shoulder now sweeps down behind the front arch.
  - Every check passed.
- **r22:** the bonnet creases meet at the nose tip as an arrow, and the tunnels ramp out over a longer run.
- **r23:** the buttresses taper, and the splitter is a thinner blade.
- **r24:** the shelf over the rear wheel is gone. The haunch top falls at the canopy's slope and the shoulder crease comes down with it (3.07 to 3.00).

## Still weak
- Cab-forward only just: the roof is a flat top over the fixed seats.
- The tail face between the blade and the diffuser is a plain slab of paint.
- From directly behind, the tunnel exits look like dark boxes; from some angles the buttresses still look like struts.
- From high rear views the diffuser fins look like a comb on a light floor.
- The curtain outlines look like brackets from straight ahead.
- First person shows less road ahead: 13.9%, against 21% in round 4.
- The side glass's inward turn flashes a pillar-like band in the side render.
- Facets show on curved panels in close views.
- The radius stays 1.30 (already the row's largest).
- The underglow corner 2.4 is a hand value.
- Nothing of round 5 has been seen in Roblox: the violet in Roblox's sun, the 0.06 lines' bloom and the shallow tail-blade groove are all unverified.

## Files (`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\Nightfall\`)
- `model.py` (build, checks and renders; `--round N`), `sheet.py` (writes the comparison sheet), and `DESIGN.md` (round 5: (a)/(b)/(c), the as-built summary, the rounds, the row).
- `export\`: the 8 OBJ meshes, `upload\`, and `report.json` for r24.
- `export_uploaded\`: the round-4 files exactly as uploaded (Nightfall2, standing in cars2).
- `renders\`: front3q, rear3q, side, silhouette_side, top, front, rear, front3q_colour, rear3q_colour, colours, interior_driver, interior_cutaway, wire (plus below, low and steer), and `old_vs_new_side.png` (round 4 over round 5, side and silhouette).
- `renders\rounds\`: r20 - r24 copies of front3q, side and silhouette_side, and `round4\` (its renders, report, `model.py` and silhouette).
- The quick-run work renders (`wip_*.png`) were moved out of `renders\` to `C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\8bcef940-e365-4b61-a4fd-fef46a1c3c17\scratchpad\wip_renders_r5`.

## What I did not do
- Nothing was written in Studio, nothing was uploaded, and no Toolbox model was inserted.
- I did not write to BodyKits or any other game file; the row's numbers are only in this report.
- Nothing was written outside `improve\Nightfall\` apart from the scratchpad.

## Reading of the brief
I read it as the coordinator did. One note: point 1's "crest ahead of the middle" is met by measurement but only by 0.18, because the fixed seats keep the roof up over the heads.
