# Contract T1 (plan only): a crop of the plan picture for a closer look (a check, not a deliverable).
#   python -I tools/t1_crop.py <out.png> x0 y0 x1 y1
import os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
img = Image.open(os.path.join(os.path.dirname(HERE), "reports", "T1_plan.png"))
x0, y0, x1, y1 = [int(v) for v in sys.argv[2:6]]
img.crop((x0, y0, x1, y1)).save(sys.argv[1])
print("written", sys.argv[1])
