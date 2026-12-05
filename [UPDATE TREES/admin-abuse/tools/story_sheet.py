# story_sheet.py <run dir> <out.jpg> [cols] [width]: one labelled frame for each shot of the film, in order, from a recorded run
# (grab_video.ps1 names frames f<ms+5000>.jpg). The film's shots are listed here by hand: id, length, the moment in the shot to show, a caption.
import bisect, os, sys
from PIL import Image, ImageDraw, ImageFont

SHOTS = [
    ("hook", 3.20, 1.0, "One chase: at the lens, two cruisers on its tail"),
    ("hook", 3.20, 1.9, "Past the street car, right at the lens"),
    ("hook", 3.20, 2.5, "BOOST: the camera whips round after it"),
    ("hook", 3.20, 2.95, "A cruiser tears past"),
    ("eyes", 1.25, 0.9, "In-car close: he's seen his way out"),
    ("turn", 2.20, 0.6, "Boost, from behind the car"),
    ("turn", 2.20, 1.45, "Sideways round the corner"),
    ("turn", 2.20, 2.0, "Boost again"),
    ("copturn", 1.20, 0.3, "At the lens and past it"),
    ("copturn", 1.20, 0.9, "The cruiser can't make the corner"),
    ("impact", 0.90, 0.2, "Trips on the kerb, goes over"),
    ("wreck", 1.25, 0.7, "The wreck; the Roadster far off"),
    ("lookback", 2.70, 0.7, "Looks back, a smile"),
    ("lookback", 2.70, 2.2, "Forward: shocked"),
    ("whoa", 0.96, 0.6, "The friend sees it too"),
    ("roof", 1.21, 1.1, "Cruisers swing across the road"),
    ("blockfront", 1.60, 1.2, "The barricade, officers run out"),
    ("behind", 1.60, 1.3, "The Roadster isn't slowing"),
    ("set", 2.40, 0.4, "Inside: the shock goes"),
    ("set", 2.40, 1.65, "A look at the friend, a smile"),
    ("set", 2.40, 2.3, "Set"),
    ("jets", 0.75, 0.55, "Jets, the nose lifts"),
    ("over", 0.60, 0.3, "Over them"),
    ("upside", 0.60, 0.4, "Upside down above the lights"),
    ("float", 1.10, 0.7, "Inside: both lose gravity"),
    ("land", 1.25, 1.02, "Lands, bumps back up"),
    ("slam", 1.38, 1.1, "Back in the seats, laughing"),
    ("flyoff", 2.35, 0.15, "Drives off"),
    ("flyoff", 2.35, 0.65, "Jets: flies past, left to right"),
    ("flyoff", 2.35, 1.6, "Climbing away"),
    ("officer", 3.20, 0.7, "The officer on his radio"),
    ("officer", 3.20, 1.5, "A hand out at where it went"),
    ("officer", 3.20, 3.05, "A footstep: his head turns"),
    ("leg", 3.20, 0.4, "Far things sharp"),
    ("leg", 3.20, 2.2, "A shoe, slowly: near sharp, far soft"),
    ("arh", 0.76, 0.4, "\"ARH!\""),
    ("rant", 2.56, 1.3, "\"You idiots...\""),
    ("phone", 2.20, 1.25, "The phone"),
    ("call", 2.08, 1.0, "\"Call backup...\""),
    ("point", 3.60, 1.5, "\"You guys...\""),
]
ORDER = ["hook", "eyes", "turn", "copturn", "impact", "wreck", "lookback", "whoa", "roof", "blockfront", "behind", "set", "jets", "over", "upside", "float", "land", "slam", "flyoff", "officer", "leg", "arh", "rant", "phone", "call", "point"]

d, out = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 5
cw = int(sys.argv[4]) if len(sys.argv) > 4 else 400
off = float(sys.argv[5]) if len(sys.argv) > 5 else 0.0 # s from a frame name's zero to the film's first frame (director.filmStartedMs)
lens = {}
for s in SHOTS:
    lens[s[0]] = s[1]
start = {}
t = 0.0
for sid in ORDER:
    start[sid] = t
    t += lens[sid]
files = sorted(f for f in os.listdir(d) if f.startswith("f") and f.endswith(".jpg"))
ms = [int(f[1:7]) - 5000 for f in files]
first = Image.open(os.path.join(d, files[0]))
# the bars off: the picture only
top = int(first.height * 0.128)
ch = int(cw * (first.height - 2 * top) / first.width)
rows = (len(SHOTS) + cols - 1) // cols
pad = 22
sheet = Image.new("RGB", (cols * (cw + 4), rows * (ch + pad + 4)), (18, 18, 20))
dr = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arial.ttf", 13)
except Exception:
    font = ImageFont.load_default()
for i, (sid, _, u, cap) in enumerate(SHOTS):
    at = start[sid] + u + off
    k = min(bisect.bisect_left(ms, int(at * 1000)), len(files) - 1)
    im = Image.open(os.path.join(d, files[k])).convert("RGB")
    im = im.crop((0, top, im.width, im.height - top)).resize((cw, ch), Image.LANCZOS)
    x, y = (i % cols) * (cw + 4), (i // cols) * (ch + pad + 4)
    sheet.paste(im, (x, y))
    dr.text((x + 3, y + ch + 3), "%.1f  %s" % (start[sid] + u, cap), fill=(225, 225, 225), font=font)
sheet.save(out, quality=88)
print(out, sheet.size, "total", round(t, 2))
