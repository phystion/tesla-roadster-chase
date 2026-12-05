# Progress: the two modelled cars (Nightfall, Solara), restarted job

## State (2026-11-21 ~17:30Z): DONE
- Final full run ~17:28Z of the current `tools\model_cars.py` (no edits since): every limit passes for both cars.
  All outputs on disk come from that run: `reduced\Nightfall\`, `reduced\Solara\` (FBX + report.json),
  `shots\modelled\` (no `*_wip_*` left). The write-up is `handover\MODELS_report.md` (limits with values, game
  coordinates, what still differs, what next).
- If anything is changed: run the script with no arguments (about 25 s) and re-read both report.json files; the
  limits are asserted / measured there (budget, daylight, light_separation, coplanar_overlaps, quality, fbx.readback,
  wheel_clearance, interior, eye).

## Script changes since MODELS.md (all in this job)
1. `sym_box()`: boxes crossing x = 0 built as the right half + `close_half` (exact symmetry).
2. `surface_strip(centre=True)` builds the right half only; Solara's spine = `close_half(...)`; strip faces oriented
   explicitly.
3. `swept_wheel`: rings = the polygon of the hull's support lines (contains the hull).
4. Solara wheels: `SO_STEPS = (24, 12)`, tyre 4 segments, rim 3, blades 3 segments: pair 480. Rim barrel orange.
5. Measurements: `separation` / `coplanar` list where; `daylight(roles, wheels, shell)` reads each slice's section
   through the closed body shell (`half`, the builders' 4th return value) and keeps the old band rule as `band_*`;
   FBX read-back compares every vertex and triangle; `eye` check (room, glass above, level look ahead).
6. Nightfall reworked (table columns `lw`, `ls` added; thicker body; wasp-waist door; canopy `NF_CANOPY` taller with a
   fastback; cabin cut `NF_CABIN_Y` inset 0.45; intake +-1.5; bumper face square below the blade (z-weighted plan
   sweep 0.05, no nose cap bulge); `NF_OUTLET`; wing 3.92 with thin plates; ref1 camera low / 26 mm).
7. `planar_dissolve(keep=Paint)` on both cars; Solara `SO_N` 8/3/7/6/2, middle stations 0.45 apart; `SMOOTH_ANGLE` 40;
   cabin cutter 24 stations.
8. Seat backs recline backward (`seat()`: + about X; was leaning forward); `seat_points()` eye = hip + 1.75 along the
   back; `lamp_boxes()`; BOOST outlets at the measured bezel lips (`EXITS`).
9. Stills: AgX "Medium High Contrast", Solara glow (255, 100, 10) at 0.55; glass BLENDED, backface culled, no shadow;
   Nightfall glass alpha 0.84.
