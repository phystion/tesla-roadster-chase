"""tools/z4b_design.py (contract Z4b, 2026-11-23): THE NUMBERS of Summit City's terraced district ("Highstep"), one place
for every choice, read by tools/z4b_gen.py (the roads) and tools/z4b_blocks.py (everything else). x east, z south, world
studs. The east as built: layouts/east.lua (the ridge along x 17,300, 90 high, its west foot at x 16,200; the west flank
grid's avenues x 15,320 / 15,760 / 16,200; streets z -1,380 .. 1,780 every 395; the three streets over the ridge at z
-985 / 200 / 1,385; the crest road along x 17,300 at y 90)."""

# the ridge (layouts/east.lua RIDGE) and the city's numbers this district stands on
RIDGE = dict(x=17300, z0=-1900, z1=2300, h=90, flank=1100, ends=900)
FOOT_W = 16200          # the west foot avenue (EWAv3): re-laid as THE FOOT (Talweg)
AV2 = 15760             # the west flank grid's middle avenue EWAv2: the district's west seam (stays)
CREST_X = 17300         # the crest road (ECrestN / ECrestS): the district's east seam (stays)
STREETS_Z = [-1380, -985, -590, -195, 200, 595, 990, 1385, 1780]  # the west grid's streets (EWSt1 .. 9)
OVER_Z = [-985, 200, 1385]   # the three streets over the ridge (EOver1 .. 3): laid again whole, their east halves as before
TOP = 0.4
SURF = -0.2

# THE STEPS: the foot at 0, two terraces, the crest at 90 (the over streets' arc lengths allow exactly two level crossings:
# reports/Z4b.md "the streets over the ridge")
LEVELS = [0, 30, 60, 90]

# where the two terraces cross each street over the ridge (x; the ideal for equal ramps is 16,566.7 / 16,933.3)
CROSS = {
    1: {-985: 16560, 200: 16572, 1385: 16564},
    2: {-985: 16928, 200: 16940, 1385: 16930},
}
# the over streets' profile: level LEVEL_HALF each side of a terrace crossing (the crossing street's half width), every
# change of grade eased over EASE (a parabola), the second crossing's level stretch grown by the tuned extra (z4b_gen)
LEVEL_HALF = 18
EASE = 24

# the bows: how far each contour street bulges WEST in the middle of each stretch between two streets over the ridge
# (a sin^2 bulge between straight stubs STUB long each side of a crossing): the hillside's spurs, the streets' bows
BOW = {
    0: {"N": 30, "NS": 70, "SS": 100, "S": 40},   # the foot: the corner -> O1, O1 -> O2, O2 -> O3, O3 -> the corner
    1: {"NS": 120, "SS": 132},
    2: {"NS": 64, "SS": 92},
}
STUB = 45

# the terraces' ends: each runs past O1 / O3 toward the ring, drifts toward the other, and the two meet in a U-turn
# (a climbing semicircle) at each end: THE NORTH BEND and THE SOUTH BEND
END_Z = {"N": -1330, "S": 1640}
T2_END_X = {"N": 16862, "S": 16858}   # T2 drifts west to here before the bend (T1 runs straight on)

# THE RISERS (the terrace walls): riser k under terrace k's downhill side, DOWN studs west of its centre line; riser 3
# UP studs east of terrace 2 (the crest shelf behind it)
RISER_DOWN = 90
RISER3_UP = 258
RISER_THICK = 14          # the wall (the sharp step of the ground lies inside it)
STEP_SHARP = 8            # the ground's step under a wall (inside the wall's thickness)
GAP_WIDE = 260            # the ground's step where a road climbs through (a smooth slope)
GAP_HALF = 112            # half the length of a riser's gap at a street over the ridge (road + bench)
GAP_EASE = 36             # the step widens over this on each side of a gap
FADE = {"N": (-1330, -1450), "S": (1690, 1810)}   # the terraced ground fades into the ridge's own slope here

# the district's outline (the polygon "clear" and "terrain" work in): the west flank grid's east column (EWAv2's line to
# the foot) from street 1 to street 9, and the ridge's west flank from the foot to the crest road between the U-turns'
# outer benches
POLY = [(AV2, -1380), (FOOT_W, -1380), (FOOT_W, -1612), (CREST_X, -1612), (CREST_X, 1924), (FOOT_W, 1924), (FOOT_W, 1780), (AV2, 1780)]

# street classes
SPINE = dict(width=52, lanes=4, speed=70)   # the boulevard over the ridge (EOver2): as built
STREET = dict(width=36, lanes=2, speed=55)  # the foot, the other streets over the ridge: as built
TERRACE = dict(width=36, lanes=2, speed=45)
LANE = dict(width=24, lanes=2, speed=30)
LINK = dict(width=28, lanes=2, speed=30)    # the switchback links (24 + 4: their hairpins)
LEG = dict(width=36, lanes=2, speed=45)     # the lower town's streets (they go on from the grid's streets)

PREFIX = "MXE_T_"
