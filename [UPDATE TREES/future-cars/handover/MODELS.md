# Handover: the two modelled cars (Nightfall, Solara)

Written mid-task, when the session had to stop. Nothing is finished or signed off.

## How to run

From any folder (paths come from the script's own location):

```
"D:\Program Files\Steam\steamapps\common\Blender\blender.exe" --background --factory-startup --python "C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\tools\model_cars.py" -- [Nightfall] [Solara] [--quick] [--debug] [--views ref1,front3q,...]
```

- No arguments: both cars. The script builds each car, measures it, exports `reduced\<Car>\<Role>.fbx`, writes `report.json` and the stills, then renders the line-up. It takes about 40 s.
- `--quick`: build and render only (to `shots\modelled\<Car>_wip_<view>.png`), with no export or report.
- `--debug`: grey paint and light-blue glass, for judging the forms.
- The views are ref1, ref2, front3q, rear3q, side, top, front_low, below and wire.

## File state

**All outputs are STALE.** The FBX files, both `report.json` files and the non-wip stills in `shots\modelled\` (including `lineup.png`) come from the last full run. After that run I edited the script and have not run it again:
- denser loft stations on both cars;
- a new `dip` column in Nightfall's table, which flattens the valley at the nose;
- glass cut to 28 stations × 9 segments;
- a shared `seat()` builder with bolsters and a headrest.

`tools\model_cars.py` on disk parses. The `*_wip_*` stills are my iteration images and can be deleted.

## Nightfall (hover coupe, reference 1)

**What is modelled:**
- A matte-black body lofted from tabulated sections. The fender crests stand over a W-shaped bonnet.
- A dark bubble canopy with a cabin cut under it.
- The nose has no grille and no badge. It has one wide pill intake with a single bar, under a cyan "blade" with a V at the centre and fangs turning down at the corners. Slim white headlamps sit above the blade.
- Four pods, sunk into domed pockets, each with a cyan ring round a dark nozzle; the lowest point is exactly 0.6.
- Dark cladding below the widest line, carrying the cyan sill strips.
- Forward-leaning side intakes.
- A Kamm tail with a red lamp bar, two bezelled BOOST outlets and a finned diffuser.
- A wing on two struts with end plates.
- An interior of two seats, a spine and a dash.

**Last run:** 9,566 triangles (Paint 2,348, Trim 3,738, Accent 1,408, HeadLamp 140, TailLamp 212, Glass 1,320, Interior 400). All budgets pass.

**Measured defects:**
- 81 "across" daylight rays pass at the very tail slice (Roblox z ≈ 8.02). This is probably a measuring artefact where the wing's end plates extend past the tail face; not yet checked.
- 2 TailLamp faces sit only 0.002 over a parallel surface (should be 0.02 or more).
- 2 Paint/Trim face pairs are near-coplanar.
- 12 Trim faces and 36 Interior faces have no mirror image. The cause is that boxes crossing x=0 (the intake bar, dash, spine, screen) are split along one diagonal.

**Looks wrong against the reference:**
- The side view still reads as a long flat slab.
- The top edge of the nose face is lumpy.
- The side intake is small.
- The wing's end plates are blocky.

## Solara (teardrop, reference 2)

**What is modelled:**
- A pearl-white teardrop body. The front and rear pods rise above a low bonnet.
- One long glass canopy with a painted spine (a strip down the centre line).
- Slanted glowing nose caves either side of a beak, each with a white lamp line along its upper lip.
- Trapezoid flank channels with glowing floors.
- A tail with a red lamp arc, two bezelled BOOST outlets and a diffuser.
- Wheel wells cut by one swept-hull cutter per corner, which covers the 17° steering range.
- Turbine rims: 14 swept blades, a silver lip, a dark barrel and a domed hub; the tyre has radius 1.35 and width 1.02.

**Last run:** 11,010 triangles as drawn (Paint 3,944, Trim 1,994, Accent 730, HeadLamp 236, TailLamp 188, Glass 1,320, Interior 374, Tyre 200, Rim 356).

**Measured defects:**
- **The wheel pair is 556 triangles, over the 520 limit.**
- **The rear wheels clear the body by only 0.05.** Something is left inside the rear well near Blender (2.28, -3.75, 1.63); I suspect the channel cutter or the boolean order.
- **The front wheels clear by 0.118 when steered** (0.12 required). The 40-ray hull ring cuts corners.
- 8 daylight rays pass near the nose tip and tail tip.
- 2 Paint/Trim face pairs are near-coplanar.
- 90 Paint faces have no mirror image: the spine strip crosses x=0 as single quads.
- 36 Interior faces have no mirror image (the same box issue as Nightfall).

**Looks wrong:**
- Under AgX the glow comes out salmon; it should be a deeper orange.
- The front pods look lumpy from the front.

## Decisions I made

- **Half body plus exact mirror.** I build one half, then drop the faces on x=0 and mirror, so the sides are exactly symmetric.
- **Coons-patch end caps** close the nose and tail.
- **Exact booleans for every recess.** Cutters carry their role as a material index.
- **Light strips stand 0.03 proud of the body**, with walls sunk 0.04 into it, so they are never coplanar with it.
- **The glass is its own loft**, tucked 0.04 under the body at its edge.
- **One swept-hull cutter per wheel.** Overlapping steered cylinders share exact lines and break the exact boolean.
- **Well clearance is 0.135** (0.12 was asked).
- **Stills use AgX tone mapping and a plain studio floor.** The floor shows the hover gap.
- **Body tables live in the script.** `NF_TABLE`, `NF_CANOPY`, `SO_TABLE` and `SO_CANOPY` are one column per station.

## What I was about to do next

1. Run the edited script and look at the results.
2. Bring the wheel pair to 520 or fewer: tyre and rim lip 18 steps, hub 10.
3. Front wells: a 72-point hull ring and 0.14 clearance.
4. Find and remove the face inside the rear well.
5. Build the boxes that cross x=0, and Solara's spine strip, as halves and mirror them.
6. Check the daylight rays, the TailLamp separation and the coplanar pairs.
7. Visual polish on both cars.
8. Do a final full run, review every still, and write the report.
