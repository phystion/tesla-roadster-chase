# pick.py <dir> <out> <cols> <cw> t1 t2 ...
import sys, os, bisect
from PIL import Image, ImageDraw
d, out, cols, cw = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
ts = [float(x) for x in sys.argv[5:]]
files = sorted(f for f in os.listdir(d) if f.startswith("f") and f.endswith(".jpg"))
ms = [int(f[1:7]) - 5000 for f in files]
first = Image.open(os.path.join(d, files[0]))
ch = int(cw * first.height / first.width)
rows = (len(ts) + cols - 1) // cols
sheet = Image.new("RGB", (cols * (cw + 3), rows * (ch + 3)), (20, 20, 22))
dr = ImageDraw.Draw(sheet)
for i, t in enumerate(ts):
    k = min(bisect.bisect_left(ms, int(t * 1000)), len(files) - 1)
    im = Image.open(os.path.join(d, files[k])).convert("RGB").resize((cw, ch), Image.LANCZOS)
    x, y = (i % cols) * (cw + 3), (i // cols) * (ch + 3)
    sheet.paste(im, (x, y))
    lab = "%.2f" % t
    dr.rectangle((x, y, x + 6 * len(lab) + 5, y + 11), fill=(0, 0, 0))
    dr.text((x + 2, y), lab, fill=(120, 240, 240))
sheet.save(out, quality=88)
print(out, sheet.size)
