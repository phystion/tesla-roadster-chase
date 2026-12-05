# final_sheet.py <run dir> <scratch dir>: the reference beside the film at the same time, from a real run recorded by grab_video.ps1
# (frames named f<film ms + 5000>.jpg, already cropped to the picture). Writes contact_sheet_reference_vs_film.jpg beside tools.
import bisect, os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont

RUN = sys.argv[1]
SCRATCH = sys.argv[2]
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "contact_sheet_reference_vs_film.jpg")
VIDEO = os.path.join(os.path.dirname(os.path.dirname(HERE)), "refernece", "reference aniamtion.mp4")
FF = r"C:\Users\physt\AppData\Local\Programs\Python\Python310\ffmpeg.exe"
REFDIR = os.path.join(SCRATCH, "reframes")
os.makedirs(REFDIR, exist_ok=True)

# sample time: the shot it shows (times in the reference and the film are the same up to 33.4 s)
pairs = [
    (1.0, "01"), (3.6, "02"), (5.7, "03"), (7.47, "04"), (9.2, "05"), (10.6, "06"), (11.7, "07"), (12.9, "08"), (14.1, "09"),
    (15.3, "10"), (15.9, "11"), (16.9, "12"), (17.9, "13"), (19.0, "14"), (20.1, "15"), (21.2, "16"), (22.5, "17"), (23.3, "18"),
    (24.9, "19"), (25.9, "20"), (26.6, "21"), (27.25, "22"), (28.1, "23"), (28.93, "24"), (29.45, "25"), (30.35, "26"), (31.9, "27"), (33.0, "28"),
]
past = [
    (33.8, "29 drone"), (35.8, "29 drone"), (36.9, "30 police"), (37.95, "31 shoe"), (38.7, "31 rack"), (39.5, "31 focused"),
    (40.3, "32 ARH!"), (42.0, "33 voice 1"), (43.5, "34 phone"), (44.6, "34 phone"), (45.3, "34 to ear"), (46.5, "35 voice 2"), (49.0, "36 voice 2"), (50.6, "36 end"),
]
bars = [-0.8, -0.5, -0.2, 0.3, 0.6, 50.8, 51.5, 52.5]

files = sorted(f for f in os.listdir(RUN) if f.startswith("f") and f.endswith(".jpg"))
ms = [int(f[1:7]) - 5000 for f in files]

def film(t, w, h):
    k = min(bisect.bisect_left(ms, int(t * 1000)), len(files) - 1)
    return Image.open(os.path.join(RUN, files[k])).convert("RGB").resize((w, h), Image.LANCZOS)

def ref(t, w, h):
    p = os.path.join(REFDIR, "r_%05.2f.jpg" % t)
    if not os.path.exists(p):
        subprocess.run([FF, "-y", "-loglevel", "error", "-ss", str(t), "-i", VIDEO, "-frames:v", "1", "-q:v", "3", p], check=True)
    return Image.open(p).convert("RGB").resize((w, h), Image.LANCZOS)

font = ImageFont.load_default()
def tag(dr, x, y, text, color):
    dr.rectangle((x, y, x + 6 * len(text) + 6, y + 12), fill=(0, 0, 0))
    dr.text((x + 3, y), text, fill=color, font=font)

cw, ch = 320, 180
PAD, head, cols = 4, 18, 3
pw = cw * 2 + PAD
W = cols * pw + (cols - 1) * 8
rows = (len(pairs) + cols - 1) // cols
pastCols = 7
cw2 = (W - (pastCols - 1) * PAD) // pastCols
ch2 = int(cw2 * 9 / 16)
pastRows = (len(past) + pastCols - 1) // pastCols
cw3 = (W - (len(bars) - 1) * PAD) // len(bars)
ch3 = int(cw3 * 9 / 16)
H = head + rows * (ch + PAD) + head + pastRows * (ch2 + PAD) + head + ch3 + PAD
sheet = Image.new("RGB", (W, H), (28, 28, 30))
dr = ImageDraw.Draw(sheet)
y = 0
dr.text((4, y + 3), "Reference (left, yellow) beside the film at the same time (right, cyan). Real run of the film, Studio test, HD 720.", fill=(230, 230, 230), font=font)
y += head
for k, (t, name) in enumerate(pairs):
    x = (k % cols) * (pw + 8)
    yy = y + (k // cols) * (ch + PAD)
    sheet.paste(ref(t, cw, ch), (x, yy))
    sheet.paste(film(t, cw, ch), (x + cw + PAD, yy))
    tag(dr, x + 2, yy + 2, "ref %.2fs" % t, (255, 220, 60))
    tag(dr, x + cw + PAD + 2, yy + 2, "#%s %.2fs" % (name, t), (90, 230, 240))
y += rows * (ch + PAD)
dr.text((4, y + 3), "Past the reference: the drone climbing, the officer on his radio, the shoe and the focus pull, the chief's two lines in separate shots, the phone between them.", fill=(230, 230, 230), font=font)
y += head
for k, (t, name) in enumerate(past):
    x = (k % pastCols) * (cw2 + PAD)
    yy = y + (k // pastCols) * (ch2 + PAD)
    sheet.paste(film(t, cw2, ch2), (x, yy))
    tag(dr, x + 2, yy + 2, "#%s %.2fs" % (name, t), (90, 230, 240))
y += pastRows * (ch2 + PAD)
dr.text((4, y + 3), "The bars: closing over the game, parting onto shot 1; closing at the end, the game back behind them.", fill=(230, 230, 230), font=font)
y += head
for k, t in enumerate(bars):
    x = k * (cw3 + PAD)
    sheet.paste(film(t, cw3, ch3), (x, y))
    tag(dr, x + 2, y + 2, "%.2fs" % t, (255, 255, 255))
y += ch3 + PAD
sheet = sheet.crop((0, 0, W, y))
sheet.save(OUT, quality=88)
print(sheet.size, OUT)
