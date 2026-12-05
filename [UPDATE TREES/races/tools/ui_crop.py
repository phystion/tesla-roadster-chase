# ui agent: crop + nearest-neighbour zoom of a screenshot.  python -I ui_crop.py in.png out.png x y w h zoom
import sys
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
x, y, w, h, z = map(int, sys.argv[3:8])
im = Image.open(src).crop((x, y, x + w, y + h))
if z > 1:
    im = im.resize((w * z, h * z), Image.NEAREST)
im.save(dst)
print("saved", dst, im.size)
