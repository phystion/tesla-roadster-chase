# grid_crop.py <src image> <x0> <y0> <x1> <y1> <zoom> <step> <out> [gamma]
import sys
from PIL import Image, ImageDraw
src,x0,y0,x1,y1,k,step,out = sys.argv[1], *map(int,sys.argv[2:8]), sys.argv[8]
gamma = float(sys.argv[9]) if len(sys.argv)>9 else 1.0
im = Image.open(src).convert("RGB").crop((x0,y0,x1,y1))
if gamma != 1.0:
    im = im.point(lambda v: int(255*((v/255.0)**gamma)))
im = im.resize((im.width*k, im.height*k), Image.BICUBIC)
d = ImageDraw.Draw(im, "RGBA")
for x in range(x0 - x0%step + step, x1, step):
    px=(x-x0)*k
    d.line([(px,0),(px,im.height)], fill=(0,255,255,90), width=1)
    d.text((px+2,2), str(x), fill=(255,255,0,255))
for y in range(y0 - y0%step + step, y1, step):
    py=(y-y0)*k
    d.line([(0,py),(im.width,py)], fill=(0,255,255,90), width=1)
    d.text((2,py+2), str(y), fill=(255,255,0,255))
im.save(out)
print(out, im.size)
