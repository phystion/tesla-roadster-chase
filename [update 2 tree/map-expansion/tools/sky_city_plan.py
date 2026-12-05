r"""The sky city: a cheap picture of the proposal for the user (2026-11-22). Nothing here touches Studio.
python -I sky_city_plan.py  ->  ..\sky_city_plan.png
World studs, (x, z), +x east, +z south; the lower strip is a side view (height against the way along the road up).
Decided by the user on 2026-11-21: "Its own floating city" over the sea, reached by a long climbing road from the
mainland, the parachute sold there; the skydive "Jump out, fall on foot". Everything else here is the proposal."""
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
F = lambda n: ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", n)
FR = lambda n: ImageFont.truetype(r"C:\Windows\Fonts\arial.ttf", n)

# ---- what stands (measured in the place on 2026-11-22)
OLD_MAP = (-2300, -1550, 3600, 2400)            # Downtown's land down to its south shore
COAST = [(-1400, 2162), (-680, 2227), (40, 2192), (760, 2152), (1480, 2214), (2200, 2212), (2920, 2151), (3300, 1540)]
COAST_BRIDGE = [(3000, 2150), (3900, 2150), (5700, 3900), (5700, 4800)]
CORAL_BOX = (4700, 4800, 10200, 7300)
BORDER = [(-9000, 4300), (-2312, 4600), (-700, 5200), (1500, 8500), (6500, 9100), (12000, 9200)]
PIER = (600, 2400)

# ---- the proposal
DECK_Y = 420                                    # the city's streets
CITY = (1500, 4700)                             # its middle
CITY_RX, CITY_RZ = 650, 500                     # the floating rock: 1,300 x 1,000
HELIX_R = 900                                   # the road up circles the city once
EXIT = (1500, 2214)                             # off the Coast highway's south side (exit and merge lanes)
FOOT = (1500, 3950)                             # level over the sea to here (the turn's north point), then the climb
GRADE = 0.095
LAND_PAD = (1500, 3250)                         # the skydive's landing islet, joined to the road's level part

S = 0.16                                        # px per stud
X0, Z0, X1, Z1 = -3200, 1200, 7200, 6600
W, H = int((X1 - X0) * S), int((Z1 - Z0) * S)
SIDE_H = 300
img = Image.new("RGB", (W, 110 + H + SIDE_H + 130), (18, 34, 56))
head = ImageDraw.Draw(img)
mimg = Image.new("RGB", (W, H), (18, 34, 56))
d = ImageDraw.Draw(mimg)
P = lambda x, z: ((x - X0) * S, (z - Z0) * S)

head.text((20, 14), "THE SKY CITY: where it floats, how high, the road up", font=F(30), fill=(255, 255, 255))
head.text((20, 54), "top view (north up); blue = sea; green = land that stands; gold = the proposal", font=FR(18), fill=(190, 205, 225))

# land that stands
a, b = P(OLD_MAP[0], OLD_MAP[1]), P(OLD_MAP[2], OLD_MAP[3])
d.rectangle([a[0], a[1], b[0], b[1]], fill=(46, 92, 60))
d.text((P(-600, 1500)[0], P(-600, 1500)[1]), "DOWNTOWN (the old map)", font=F(20), fill=(225, 240, 225))
a, b = P(CORAL_BOX[0], CORAL_BOX[1]), P(CORAL_BOX[2], CORAL_BOX[3])
d.rectangle([a[0], a[1], min(b[0], W), b[1]], fill=(60, 110, 74))
d.text((a[0] + 14, a[1] + 14), "CORAL KEY", font=F(20), fill=(225, 240, 225))
d.line([P(*p) for p in COAST], fill=(215, 215, 220), width=5)
d.text((P(-1300, 1950)[0], P(-1300, 1950)[1]), "Coast highway", font=FR(16), fill=(215, 215, 220))
d.line([P(*p) for p in COAST_BRIDGE], fill=(215, 215, 220), width=4)
d.text((P(4000, 2500)[0], P(4000, 2500)[1]), "Coast Bridge", font=FR(16), fill=(215, 215, 220))
d.line([P(*p) for p in BORDER], fill=(200, 80, 80), width=2)
d.text((P(-2900, 4350)[0], P(-2900, 4350)[1]), "the world's border (sea wall)", font=FR(15), fill=(220, 120, 120))
px = P(*PIER)
d.rectangle([px[0] - 6, px[1] - 4, px[0] + 6, px[1] + 22], fill=(150, 120, 90))
d.text((px[0] - 70, px[1] + 24), "the pier", font=FR(14), fill=(200, 180, 150))

GOLD = (255, 200, 70)
# the road up: level to the foot, then one rising turn round the city
d.line([P(*EXIT), P(*FOOT)], fill=GOLD, width=5)
start = -math.pi / 2
helix = []
turn = 2 * math.pi * 0.93
for i in range(0, 121):
    t = start + turn * i / 120
    r = HELIX_R - (HELIX_R - CITY_RX + 60) * max(0, i - 100) / 20
    helix.append(P(CITY[0] + r * math.cos(t), CITY[1] + r * math.sin(t) * (CITY_RZ + 250) / HELIX_R))
d.line(helix, fill=GOLD, width=5)
# the rock and its streets
c = P(*CITY)
d.ellipse([c[0] - CITY_RX * S, c[1] - CITY_RZ * S, c[0] + CITY_RX * S, c[1] + CITY_RZ * S], fill=(120, 104, 70), outline=GOLD, width=3)
for k in (-1, 0, 1):
    d.line([c[0] - 520 * S, c[1] + k * 230 * S, c[0] + 520 * S, c[1] + k * 230 * S], fill=(235, 225, 190), width=2)
for k in (-2, -1, 0, 1, 2):
    d.line([c[0] + k * 230 * S, c[1] - 400 * S, c[0] + k * 230 * S, c[1] + 400 * S], fill=(235, 225, 190), width=2)
d.text((c[0] - 62, c[1] - 12), "SKY CITY", font=F(22), fill=(30, 24, 10))
# the jump runway off its south edge, the landing islet
d.line([c[0], c[1] + CITY_RZ * S, c[0], c[1] + (CITY_RZ + 260) * S], fill=(255, 120, 90), width=5)
d.text((c[0] + 12, c[1] + (CITY_RZ + 275) * S), "jump runway", font=FR(15), fill=(255, 160, 130))
lp = P(*LAND_PAD)
d.ellipse([lp[0] + 30, lp[1] - 22, lp[0] + 90, lp[1] + 22], fill=(226, 206, 150), outline=(255, 120, 90), width=2)
d.text((lp[0] + 98, lp[1] - 10), "landing islet (your car waits here)", font=FR(15), fill=(255, 160, 130))
# clouds
for k in range(14):
    t = 2 * math.pi * k / 14 + 0.2
    q = P(CITY[0] + (CITY_RX + 110) * math.cos(t), CITY[1] + (CITY_RZ + 110) * math.sin(t))
    d.ellipse([q[0] - 22, q[1] - 12, q[0] + 22, q[1] + 12], fill=(236, 240, 248))
ex = P(*EXIT)
d.text((ex[0] + 12, ex[1] + 18), "exit + merge lanes off the Coast highway", font=FR(15), fill=GOLD)

climb = DECK_Y / GRADE
level = FOOT[1] - EXIT[1]
total = level + climb
# ---- side view
img.paste(mimg, (0, 110))
d = ImageDraw.Draw(img)
y0 = 110 + H + 30
d.text((20, y0 - 6), "side view: height along the road up", font=F(20), fill=(255, 255, 255))
bx0, bx1, by = 90, W - 60, y0 + SIDE_H - 40
sy = (SIDE_H - 90) / 960.0
sx = (bx1 - bx0) / (total + 700)
d.rectangle([bx0, by, bx1, by + 12], fill=(40, 90, 150))
for h, label, col in ((960, "960: the top of the world's border walls", (220, 120, 120)), (303, "303: the highest sky course today", (170, 185, 205)),
                      (56, "56: Sky Park", (170, 185, 205))):
    yy = by - h * sy
    d.line([bx0, yy, bx1, yy], fill=col, width=1)
    d.text((bx1 - 330, yy - 18), label, font=FR(14), fill=col)
road = [(bx0, by - 4), (bx0 + level * sx, by - 4), (bx0 + total * sx, by - DECK_Y * sy)]
d.line(road, fill=GOLD, width=5)
cx0 = bx0 + total * sx
d.polygon([(cx0, by - DECK_Y * sy), (cx0 + 620 * sx, by - DECK_Y * sy), (cx0 + 420 * sx, by - (DECK_Y - 170) * sy), (cx0 + 180 * sx, by - (DECK_Y - 150) * sy)], fill=(120, 104, 70))
d.text((cx0 - 30, by - DECK_Y * sy - 26), "the city's streets: %d up" % DECK_Y, font=F(16), fill=GOLD)
d.text((bx0 + 20, by - 30), "level over the sea, %d studs" % level, font=FR(14), fill=GOLD)
d.text((bx0 + (level + climb * 0.35) * sx, by - DECK_Y * sy * 0.35 - 34), "the climb: %d studs at %.1f %%  =  %d s at stock speed, %d s boosting" % (
    climb, GRADE * 100, climb / 120, climb / 162), font=FR(15), fill=GOLD)
d.text((20, y0 + SIDE_H + 6), "Size: a rock 1,300 x 1,000 with a ring street and 12 blocks, about 70 buildings, 40 clouds. About 4,500 parts in all "
       "(Downtown has 13,100 near the player).", font=FR(16), fill=(210, 220, 235))
d.text((20, y0 + SIDE_H + 30), "From Downtown's Coast highway to the city's streets: %d studs = about %d s at stock speed." % (total, total / 120), font=FR(16), fill=(210, 220, 235))
out = os.path.join(os.path.dirname(HERE), "sky_city_plan.png")
img.save(out)
print(out, img.size, "level", level, "climb", round(climb), "total", round(total), "seconds", round(total / 120))
