# The whole car for the software renderer: body groups, rear meshes, tail parts, wheels, and the lid in its pose.
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render import load_dump, load_obj, CAR, PAINT
WHEELS=r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\wheels"
def box(name,a,b,col):
    xs,ys,zs=(a[0],b[0]),(a[1],b[1]),(a[2],b[2])
    v=np.array([(x,y,z) for x in xs for y in ys for z in zs],float)
    q=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    t=[]
    c=v.mean(0)
    for f in q:
        for tr in ((f[0],f[1],f[2]),(f[0],f[2],f[3])):
            n=np.cross(v[tr[1]]-v[tr[0]],v[tr[2]]-v[tr[0]])
            if n@(v[tr[0]]-c)<0: tr=(tr[0],tr[2],tr[1])
            t.append(tr)
    return dict(name=name,v=v,t=np.array(t),n=None,col=col,vcol=None)
def oriented_box(name,center,right,up,back,size,col):
    """A box with half-sizes along the given axes."""
    center=np.array(center,float); right=np.array(right,float); up=np.array(up,float); back=np.array(back,float)
    corners=[]
    for sx in (-1,1):
        for sy in (-1,1):
            for sz in (-1,1):
                corners.append(center+right*sx*size[0]/2+up*sy*size[1]/2+back*sz*size[2]/2)
    v=np.array(corners)
    q=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    t=[]
    c=v.mean(0)
    for f in q:
        for tr in ((f[0],f[1],f[2]),(f[0],f[2],f[3])):
            n=np.cross(v[tr[1]]-v[tr[0]],v[tr[2]]-v[tr[0]])
            if n@(v[tr[0]]-c)<0: tr=(tr[0],tr[2],tr[1])
            t.append(tr)
    return dict(name=name,v=v,t=np.array(t),n=None,col=col,vcol=None)
def transform(m,R,p):
    """Rotate the mesh by R about the pivot, then translate by p."""
    out=dict(m)
    out["v"]=(m["v"]-p[0])@R.T+p[0]+p[1]
    if m["n"] is not None: out["n"]=m["n"]@R.T
    return out
def Rax(a):
    c,s=np.cos(a),np.sin(a)
    return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def assemble(dump,wing=True,lift=0.32,back=1.0,aoa=-11.5,pivot=None,assets=None,wheels=True,tail_lean=0.31,ZT=6.9,YT=3.24,extra=None):
    d,ms=load_dump(dump)
    P=d["P"]
    body=[]
    lid=[]
    for m in ms:
        if m["name"] in ("WingBlade","WingUnder"):
            lid.append(m)
        else:
            body.append(m)
    A=assets or CAR
    for nm,col in (("RearDiffuser",None),("RearPanel",PAINT),("FrontMouth",None)):
        p=os.path.join(A,nm+".obj")
        if os.path.exists(p): body.append(load_obj(p,col))
    if wing:
        if pivot is None:
            pivot=np.array(d.get("wingPivot",[0,3.44,5.0]),float)
        R=Rax(np.radians(aoa))
        for m in lid:
            m2=dict(m)
            m2["v"]=(m["v"]-pivot)@R.T+pivot+np.array([0,lift,back])
            if m["n"] is not None: m2["n"]=m["n"]@R.T
            body.append(m2)
    else:
        for m in lid:
            if m["name"]=="WingBlade": body.append(m)
    tz=lambda y: ZT-tail_lean*(YT-y)
    body.append(box("RearHole",(-2.7,0.39,5.70),(2.7,1.63,5.72),(0,0,0)))
    if wing:
        R=Rax(np.radians(aoa))
        for side in (1,-1):
            for dz in (-0.2,0.2):
                top0=np.array([side*1.67,3.3,5.95])
                top=(top0-pivot)@R.T+pivot+np.array([0,lift,back])
                foot=np.array([side*1.6,2.66,6.2+dz])
                u=top-foot; L=np.linalg.norm(u); u=u/L
                r=np.cross(u,[0,0,1.0]); r=r/np.linalg.norm(r); b2=np.cross(r,u)
                body.append(oriented_box("rod",(top+foot)/2,r,u,b2,(0.04,L,0.04),(14,14,16)))
    # the tail's lamp block, red bar, plate: Visuals' parts
    for e in d.get("strips",[]):
        if e["name"] in ("TailBlock","TailRed","Plate"): continue
        col={"LED":(250,250,250)}.get(e["name"],(10,10,11))
        body.append(box(e["name"],e["a"],e["b"],col))
    # the lamp: straight, as Visuals builds it
    yb=3.1; zl=ZT-tail_lean*(YT-yb)
    body.append(box("band",(-3.17,2.96,zl-0.09),(3.17,3.2,zl+0.0),(12,12,14)))
    body.append(box("lens",(-3.16,3.03,zl+0.0),(3.16,3.17,zl+0.02),(92,10,16)))
    body.append(box("bar",(-3.14,3.0575,zl+0.02),(3.14,3.1425,zl+0.035),(240,45,45)))
    if wheels:
        tyre=(30,30,31); disc=(205,208,214); bars=(12,12,14)
        for z,front in ((P["ZF"],True),(P["ZR"],False)):
            for side in (1,-1):
                at=np.array([side*P["WX"],P["RW"],z])
                sx=1.0 if front else P["TWR"]/P["TW"]
                for part,col in (("WheelTyre",tyre),("WheelDisc",disc),("WheelSpokes",bars),("WheelHub",bars),("WheelLip",disc)):
                    p=os.path.join(WHEELS,part+".obj")
                    if not os.path.exists(p): continue
                    m=load_obj(p,col)
                    v=m["v"].copy(); n=m["n"].copy() if m["n"] is not None else None
                    if part=="WheelTyre": v[:,0]*=sx
                    off=0.0 if (part=="WheelTyre" or front) else (P["TWR"]-P["TW"])/2
                    if side<0:
                        v=np.c_[-v[:,0],v[:,1],-v[:,2]]
                        if n is not None: n=np.c_[-n[:,0],n[:,1],-n[:,2]]
                    v=v+at+np.array([side*off,0,0])
                    m["v"]=v; m["n"]=n; m["vcol"]=None
                    body.append(m)
    if extra: body+=extra
    return d,body
