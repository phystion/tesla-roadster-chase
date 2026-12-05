import sys, glob, os
from PIL import Image, ImageDraw, ImageFont
# sheet.py <dir> <out.jpg> <cols> <cellw> [first] [last]
d, out, cols, cw = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
first = int(sys.argv[5]) if len(sys.argv) > 5 else 1
last = int(sys.argv[6]) if len(sys.argv) > 6 else 999
times = [1.0, 3.2, 5.7, 7.65, 9.2, 10.6, 11.7, 12.9, 14.1, 15.1, 15.9, 16.9, 18.0, 19.0, 20.1, 21.2, 22.4, 23.3, 24.9, 25.9, 26.7, 27.25, 28.1, 28.93, 29.45, 30.35, 31.9, 33.0, 34.0, 35.5, 36.9, 37.95, 38.7, 39.5, 40.4, 42.0, 43.8, 45.2, 46.5, 49.0]
files = sorted(glob.glob(os.path.join(d, "s*.jpg")))
files = [f for f in files if first <= int(os.path.basename(f)[1:3]) <= last]
crop = (26, 323, 952, 844)
ch = int(cw * 521 / 926)
rows = (len(files) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cw, rows * ch), (20, 20, 20))
dr = ImageDraw.Draw(sheet)
for i, f in enumerate(files):
    im = Image.open(f).crop(crop).resize((cw, ch), Image.LANCZOS)
    x, y = (i % cols) * cw, (i // cols) * ch
    sheet.paste(im, (x, y))
    n = int(os.path.basename(f)[1:3])
    t = times[n - 1] if n - 1 < len(times) else 0
    dr.rectangle((x, y, x + 64, y + 13), fill=(0, 0, 0))
    dr.text((x + 2, y + 1), "%02d %.2f" % (n, t), fill=(255, 255, 0))
sheet.save(out, quality=88)
print(sheet.size)
