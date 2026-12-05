# compose2.py <ref image> <x0 y0 x1 y1 of the ref> <shot> [<shot2>] <out>: the ref crop | shot crop (fills by the box's aspect) [| shot2] | blend of ref and shot
import sys
from PIL import Image
args=sys.argv[1:]
ref=args[0]; box=tuple(float(v) for v in args[1:5]); shots=args[5:-1]; out=args[-1]
R=Image.open(ref).convert("RGB").crop(tuple(int(v) for v in box))
H=761; asp=(box[2]-box[0])/(box[3]-box[1]); W=int(round(asp*H))
R=R.resize((W,H),Image.LANCZOS)
ims=[R]
for sh in shots:
    S=Image.open(sh).convert("RGB")
    cx=S.width/2
    S=S.crop((int(cx-W/2),0,int(cx-W/2)+W,S.height)).resize((W,H),Image.LANCZOS)
    ims.append(S)
ims.append(Image.blend(R,ims[1],0.5))
sheet=Image.new("RGB",(sum(i.width for i in ims)+10*(len(ims)-1),H),(10,10,12))
x=0
for i in ims:
    sheet.paste(i,(x,0)); x+=i.width+10
sheet.save(out,quality=92)
print(sheet.size)
