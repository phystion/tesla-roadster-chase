# hidebars1 (HIDEBARS 2026-11-24): marks in red the pixels that change between two captures (the cabin view with the CanopyFrame shown and
# hidden), to show where the frame lies. python diff_cabin.py <shown.png> <hidden.png> <out_dir>
import sys, os
from PIL import Image, ImageChops
a = Image.open(sys.argv[1]).convert("RGB")
b = Image.open(sys.argv[2]).convert("RGB")
out = sys.argv[3]
prefix = sys.argv[4] if len(sys.argv) > 4 else "Solo_cabin"
b.save(os.path.join(out, prefix + "_frame_hidden_diag.jpg"), quality=90)
m = ImageChops.difference(a, b).convert("L").point(lambda v: 255 if v > 24 else 0)
n = sum(1 for v in m.getdata() if v)
print("changed px", n, "of", a.size[0] * a.size[1], "bbox", m.getbbox())
o = a.copy()
o.paste(Image.new("RGB", a.size, (255, 0, 0)), mask=m)
o.save(os.path.join(out, prefix + "_frame_marked_diag.jpg"), quality=90)
