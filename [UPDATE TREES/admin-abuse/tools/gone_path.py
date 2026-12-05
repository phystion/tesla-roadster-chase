# The film's shot "gone", worked out, printed as a Lua key table for CineShots. { t, x, z, yaw, y, pitch, roll }
# The cops' view: the Roadster flying straight away up Grand from the barricade (user: "from cops perspective of the car flying out into distance until its so
# small it dissapears"). Size on screen goes with 1 / distance, and at a steady speed a car only gets so small: on this lens 7 studs wide is still a pixel at
# 14,000 studs. So the distance grows by the same share each second: it shrinks at a steady rate all the way, and starts at the speed it left the last shot at.
import math

LEN = 3.3          # to just past where the shot takes it away (heroTo)
LENS_Y = 4.9       # the camera (CineShots: "gone")
LENS_Z = -692.5
D0 = 80            # studs from the lens on the first frame
D_END = 20000      # at heroTo = 3.25
HERO_TO = 3.25
K = math.log(D_END / D0) / HERO_TO
CLIMB = math.tan(math.radians(3.4))  # on a straight climb: it sinks on the screen toward where that line ends
RISE = 6.5
PX_PER_STUD_1080 = 540 / math.tan(math.radians(15))  # FOV 30

rows = []
t = 0.0
while t <= LEN + 1e-6:
    d = D0 * math.exp(K * t)
    z = LENS_Z - d
    y = LENS_Y + RISE + CLIMB * d
    pitch = 5.0 + 3.0 * math.exp(-2.5 * t)  # nose up, settling
    roll = -2.0 * math.exp(-2.0 * t)  # the last of the bank it left the fly-off with
    rows.append("{ %g, 1, %.2f, 0, %.2f, %.2f, %.2f }" % (round(t, 2), z, y, pitch, roll))
    t += 0.1
print("local GONE_KEYS = { " + ", ".join(rows) + " }")
print("-- K %.3f /s, speed at the start %.0f studs/s" % (K, K * D0))
for t in (0, 0.5, 1, 1.5, 2, 2.5, 3, 3.25):
    d = D0 * math.exp(K * t)
    print("-- t %.2f: %6.0f studs off, %5.1f px wide (7 studs) at 1080p, its jets (15 tall) %5.1f px" % (t, d, 7 * PX_PER_STUD_1080 / d, 15 * PX_PER_STUD_1080 / d))
