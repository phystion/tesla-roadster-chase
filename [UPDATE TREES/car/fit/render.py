# Software z-buffer render of the body dump (RoadsterGeometry groups + rear OBJ meshes), from a fitted camera, beside / over the reference.
import json, sys, os, numpy as np
from PIL import Image, ImageDraw
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\assets"
R0=np.array([[1,0,0],[0,0,1],[0,-1,0]],float)
def Rx(a): c,s=np.cos(a),np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def Ry(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def Rz(a): c,s=np.cos(a),np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def R_of(c): return Rz(c[2])@Rx(c[0])@Ry(c[1])@R0
PAINT=(205,209,216); GLASS=(20,24,32); TRIM=(14,14,16); DARK=(8,8,9); WELL=(40,40,42)
STYLE={"Paint":PAINT,"Glass":GLASS,"GlassDeck":GLASS,"Trim":TRIM,"Liner":DARK,"Cabin":(30,30,32),"WingBlade":PAINT,"WingUnder":(255,255,255),"WingWell":(255,255,255),"WingHole":(0,0,0)}
def style(n):
    if n in STYLE: return STYLE[n]
    if n.startswith("DoorPaint") or n.startswith("DoorRoofFrame") and "In" not in n: return PAINT
    if n.startswith("DoorGlass") or n.startswith("DoorRoofGlass"): return GLASS
    return (30,30,32)
def load_dump(path, skip=()):
    d=json.load(open(path,encoding="utf-8"))
    meshes=[]
    for name,g in d["groups"].items():
        if name in skip or not g["tris"]: continue
        v=np.array(g["verts"],float).reshape(-1,3); t=np.array(g["tris"],int).reshape(-1,3)
        n=np.array(g["normals"],float).reshape(-1,3) if g.get("normals") else None
        c=np.array(g["colors"],float).reshape(-1,3) if g.get("colors") else None
        meshes.append(dict(name=name,v=v,t=t,n=n,col=style(name),vcol=c))
    return d,meshes
def load_obj(path,col=None):
    pos,nrm,cols,tris,center=[],[],[],[],np.zeros(3)
    for line in open(path,encoding="ascii"):
        if line.startswith("v "):
            n=[float(x) for x in line.split()[1:]]; pos.append(n[:3]); cols.append(n[3:6] if len(n)>=6 else [1,1,1])
        elif line.startswith("vn"): nrm.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "): tris.append([int(t.split("/")[0])-1 for t in line.split()[1:4]])
        elif line.startswith("# center"): center=np.array([float(x) for x in line.split()[2:5]])
    v=np.array(pos)+center
    return dict(name=os.path.basename(path),v=v,t=np.array(tris),n=np.array(nrm),col=col or (255,255,255),vcol=np.array(cols))
SUN=np.array([0.35,0.8,0.48]); SUN/=np.linalg.norm(SUN)
def shade(col,n):
    k=0.42+0.62*max(0.0,float(np.dot(n,SUN)))
    return tuple(min(255,int(c*k)) for c in col)
def render(meshes,cam,f,box,scale,bg=(30,31,34),R=None,t=None,cx=0.0,cy=0.0):
    x0,y0,x1,y1=box
    W,H=int((x1-x0)*scale),int((y1-y0)*scale)
    img=np.zeros((H,W,3),np.uint8); img[:]=bg
    zb=np.full((H,W),1e18)
    if R is None:
        R=R_of(cam); t=np.array(cam[3:6])
    eye=-R.T@t
    for m in meshes:
        V=(R@m["v"].T).T+t
        u=f*V[:,0]/V[:,2]+cx; w=f*V[:,1]/V[:,2]+cy
        px=(u-x0)*scale; py=(w-y0)*scale; z=V[:,2]
        fn=np.cross(m["v"][m["t"][:,1]]-m["v"][m["t"][:,0]],m["v"][m["t"][:,2]]-m["v"][m["t"][:,0]])
        for k,tr in enumerate(m["t"]):
            a,b,c=tr
            # Roblox draws one side: outward = n . (eye - p) > 0
            if np.dot(fn[k],eye-m["v"][a])<=0: continue
            xs=[px[a],px[b],px[c]]; ys=[py[a],py[b],py[c]]
            mnx,mxx=max(int(min(xs)),0),min(int(max(xs))+1,W-1)
            mny,mxy=max(int(min(ys)),0),min(int(max(ys))+1,H-1)
            if mnx>mxx or mny>mxy: continue
            d=(ys[1]-ys[2])*(xs[0]-xs[2])+(xs[2]-xs[1])*(ys[0]-ys[2])
            if abs(d)<1e-9: continue
            gx,gy=np.meshgrid(np.arange(mnx,mxx+1)+0.5,np.arange(mny,mxy+1)+0.5)
            l0=((ys[1]-ys[2])*(gx-xs[2])+(xs[2]-xs[1])*(gy-ys[2]))/d
            l1=((ys[2]-ys[0])*(gx-xs[2])+(xs[0]-xs[2])*(gy-ys[2]))/d
            l2=1-l0-l1
            ins=(l0>=0)&(l1>=0)&(l2>=0)
            if not ins.any(): continue
            zz=l0*z[a]+l1*z[b]+l2*z[c]
            sub=zb[mny:mxy+1,mnx:mxx+1]
            vis=ins&(zz<sub)
            if not vis.any(): continue
            sub[vis]=zz[vis]
            nn=fn[k]
            if m["n"] is not None and len(m["n"])>0:
                nn=(l0[...,None]*m["n"][a]+l1[...,None]*m["n"][b]+l2[...,None]*m["n"][c])
                nl=np.linalg.norm(nn,axis=-1,keepdims=True); nn=nn/np.maximum(nl,1e-9)
                light=0.42+0.62*np.maximum(0,nn@SUN)
            else:
                nn=nn/max(np.linalg.norm(nn),1e-9); light=np.full(zz.shape,0.42+0.62*max(0,float(nn@SUN)))
            col=np.array(m["col"],float)
            if m.get("vcol") is not None and len(m["vcol"])>0:
                vc=(l0[...,None]*m["vcol"][a]+l1[...,None]*m["vcol"][b]+l2[...,None]*m["vcol"][c])
                rgb=col*vc*light[...,None]
            else:
                rgb=col[None,None,:]*light[...,None]
            target=img[mny:mxy+1,mnx:mxx+1]
            target[vis]=np.clip(rgb[vis],0,255).astype(np.uint8)
    return Image.fromarray(img)
def side_by_side(ref_path,box,scale,model_im,out,blend=0.5):
    ref=Image.open(ref_path).convert("RGB").crop(box)
    ref=ref.resize(model_im.size,Image.BICUBIC)
    over=Image.blend(ref,model_im,blend)
    w,h=model_im.size
    sheet=Image.new("RGB",(w*3+20,h),(10,10,10))
    sheet.paste(ref,(0,0)); sheet.paste(model_im,(w+10,0)); sheet.paste(over,(2*w+20,0))
    sheet.save(out)
