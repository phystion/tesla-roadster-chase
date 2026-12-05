# The cameras again, principal point at the image's true centre (Studio can't shift it). The overhead frames + image 4 together, gauge = the tail's corner; heights pinned from the side photo. Then a camera per other photo, from points that the model and the car share.
import json, numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=3, suppress=True)
IMG = r"C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\bf7a5b7f-6a5e-4895-bd22-f95953761666\images"
OBS = {
 "t29.0": {"GF_L":(580.3,268),"RK_L":(609.2,285),"WT_L":(636.7,325.8),"GF_R":(637,242.5),"WT_R":(677.5,305.8),"TC_L":(650,374.2),"TC_R":(713.5,340.5),"MC_L":(635.8,369.2),"PT_L":(677.5,365.8),"PT_R":(689.2,357.5),"DO_L":(611.7,310),"DI_L":(620,305.8)},
 "t29.4": {"GF_L":(602,246.7),"RK_L":(628.3,265),"WT_L":(653,303.7),"GF_R":(653.7,225),"WT_R":(691.3,285.8),"TC_R":(722.5,319.2),"TC_L":(664.2,349.2),"MC_L":(650.8,340.8),"PT_L":(686.7,337.5),"PT_R":(700,331.7),"DO_L":(630,287.5),"DI_L":(640,283.3)},
 "t29.8": {"GF_L":(642.9,223.9),"RK_L":(661.4,242.1),"WT_L":(679.0,284.7),"GF_R":(697.1,209.6),"WT_R":(720.4,272.1),"GR_R":(719.3,299.3),"GR_L":(699.3,308.1),"TC_R":(742.9,309.3),"TC_L":(682.9,327.9),"PT_L":(707.9,325),"PT_R":(718.6,322.1),"DO_L":(662.1,266.4),"DI_L":(669.3,264.7)},
 "t30.2": {"GF_L":(655.3,205.8),"RK_L":(675,228.3),"WT_L":(688,272.8),"GF_R":(715,196.7),"WT_R":(733.3,265),"GR_R":(729.2,297.5),"GR_L":(708.3,301.7),"TC_R":(754.2,304.2),"TC_L":(687,319.2),"MC_L":(675,310.8),"PT_L":(714.2,317.2),"PT_R":(726.7,315),"DO_L":(671.3,250.5),"DI_L":(679.2,250.8)},
 "t30.6": {"GF_L":(653.3,186.7),"RK_L":(675,209.2),"WT_L":(688.3,256.7),"GF_R":(723.3,180),"WT_R":(745.8,250),"GR_R":(738.7,288.3),"GR_L":(712.5,290.8),"TC_R":(769.2,304.2),"TC_L":(685,312.5),"MC_L":(671.3,304.2),"PT_L":(720.3,311.7),"PT_R":(735.8,310),"DO_L":(668.7,233.3),"DI_L":(679.2,230.8)},
 "img4":  {"GF_L":(54.7,52.5),"RK_L":(77.5,77.5),"WT_L":(90.3,124.7),"GF_R":(122.5,46.7),"WT_R":(143.3,118.3),"GR_L":(114.2,157),"GR_R":(138.3,153.3),"TC_L":(85.8,177.5),"TC_R":(166.3,168.3),"MC_L":(74.2,169.2),"PT_L":(120.8,175.8),"PT_R":(135.3,173.3)},
}
SIZE = {v:(1280,720) for v in OBS}; SIZE["img4"]=(251,245)
INIT = {"GF":(2.8,2.80,-3.52),"RK":(2.1,3.94,-1.25),"WT":(2.15,3.79,3.02),"GR":(1.0,3.55,5.5),"TC":(3.2,3.24,6.9),"MC":(3.6,2.3,6.0),"PT":(0.6,2.7,6.9),"DO":(2.5,3.2,0.5),"DI":(2.0,3.9,0.5)}
NAMES=list(INIT)
FREE={k:(0,1,2) for k in NAMES}; FREE["TC"]=(); FREE["GF"]=(0,); FREE["RK"]=(0,); FREE["WT"]=(0,)
views=list(OBS)
R0=np.array([[1,0,0],[0,0,1],[0,-1,0]],float)
def Rx(a): c,s=np.cos(a),np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def Ry(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def Rz(a): c,s=np.cos(a),np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def R_top(c): return Rz(c[2])@Rx(c[0])@Ry(c[1])@R0
def proj(c,f,X,w,h,Rf=R_top):
    P=Rf(c)@X+c[3:6]
    return np.array([f*P[0]/P[2]+w/2,f*P[1]/P[2]+h/2])
def pt(pts,name):
    b,s=name.split("_"); q=np.array(pts[b],float)
    if s=="L": q[0]=-q[0]
    return q
def stage1(v,f0):
    o=OBS[v]; w,h=SIZE[v]
    tr,tl,gr,gl=[np.array(o[n]) for n in ("TC_R","TC_L","GF_R","GF_L")]
    tc=(tr+tl)/2; gf=(gr+gl)/2; dd=tc-gf
    rz=np.arctan2(-dd[0],dd[1]); W=np.linalg.norm(tr-tl); dist=f0*6.4/W
    best=None
    for a0 in (-0.7,-0.5,-0.25,0.0):
        for b0 in (-0.4,-0.2,0.0,0.2):
            c0=np.array([a0,b0,rz,0,0,dist],float)
            X=np.array([0,3.24,6.9]); P=R_top(c0)@X
            c0[3]=(tc[0]-w/2)*(P[2]+dist)/f0-P[0]; c0[4]=(tc[1]-h/2)*(P[2]+dist)/f0-P[1]
            def res(c):
                r=[]
                for n,uv in o.items():
                    q=proj(c,f0,pt(INIT,n),w,h); r+=[q[0]-uv[0],q[1]-uv[1]]
                return np.array(r)
            s=least_squares(res,c0,loss="soft_l1",f_scale=3)
            if best is None or s.cost<best.cost: best=s
    return best.x
F0={"frames":1800.0,"img4":1800.0*251/1280*3}
cams={v:stage1(v,1800.0 if v!="img4" else 1000.0) for v in views}
p0=[]
for k in NAMES:
    for a in FREE[k]: p0.append(INIT[k][a])
for v in views: p0+=list(cams[v])
p0+=[1800.0,1000.0]
def unpack(p):
    pts={k:np.array(INIT[k],float) for k in NAMES}; i=0
    for k in NAMES:
        for a in FREE[k]:
            pts[k][a]=p[i]; i+=1
    cs={}
    for v in views:
        cs[v]=p[i:i+6]; i+=6
    return pts,cs,p[i],p[i+1]
def res(p):
    pts,cs,f,f4=unpack(p); r=[]
    for v in views:
        ff=f4 if v=="img4" else f
        w,h=SIZE[v]
        k=1.0
        for n,uv in OBS[v].items():
            q=proj(cs[v],ff,pt(pts,n),w,h); r+=[(q[0]-uv[0])*k,(q[1]-uv[1])*k]
    r+=[(pts["DO"][2]-pts["DI"][2])*3,(pts["GR"][1]-3.5)*3,(pts["PT"][1]-2.67)*5,(pts["MC"][1]-2.3)*2]
    r.append((f-1800)/2000); r.append((f4-1000)/1500)
    return np.array(r)
sol=least_squares(res,np.array(p0),loss="soft_l1",f_scale=2,max_nfev=4000)
pts,cs,f,f4=unpack(sol.x)
print("f",f,"f4",f4,"cost",sol.cost)
for k in NAMES: print(k,pts[k])
n=sum(len(OBS[v]) for v in views)*2
print("rms px",np.sqrt(np.mean(res(sol.x)[:n]**2)))
out={}
for v in views:
    ff=f4 if v=="img4" else f
    w,h=SIZE[v]
    print(v,"a,b,rz",np.degrees(cs[v][:3]),"t",cs[v][3:])
    print("  ",{m:np.round(proj(cs[v],ff,pt(pts,m),w,h)-np.array(uv),1).tolist() for m,uv in OBS[v].items()})
    R=R_top(cs[v]); t=cs[v][3:6]
    out[v]=dict(R=R.tolist(),t=t.tolist(),f=float(ff),w=w,h=h)
# ---- the other photos, camera only
R0b=np.array([[1,0,0],[0,-1,0],[0,0,-1]],float)
PH=r"C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a2e54ee6-a97f-4810-8326-bc441710e063\images"
TAIL={"barL":(-3.16,3.1,6.87),"barR":(3.16,3.1,6.87),"plTL":(-0.565,2.675,6.76),"plTR":(0.565,2.675,6.76),"plBL":(-0.565,2.135,6.59),"plBR":(0.565,2.135,6.59),
 "r1":(-1.32,1.83,6.47),"r2":(-0.42,1.83,6.47),"r3":(0.42,1.83,6.47),"r4":(1.32,1.83,6.47),"finL":(-3.6,2.17,6.2),"finR":(3.6,2.17,6.2)}
BODY={"GF_R":(2.85,2.8,-3.52),"RK_R":(2.09,3.94,-1.25),"WT_R":(2.15,3.79,3.02),"GF_L":(-2.85,2.8,-3.52),"RK_L":(-2.09,3.94,-1.25),"WT_L":(-2.15,3.79,3.02),"TC_L":(-3.2,3.24,6.9),"TC_R":(3.2,3.24,6.9),
 "HF_R":(3.53,1.3,-4.8),"HR_R":(3.63,1.3,5.0),"HF_L":(-3.53,1.3,-4.8),"HR_L":(-3.63,1.3,5.0),"CW_R":(2.0,2.85,-4.46),"CW_L":(-2.0,2.85,-4.46),
 "TO_R":(3.21,3.75,8.28),"TIP_R":(3.5,2.9,7.57),"C1_R":(3.33,3.63,6.71),"TO_L":(-3.21,3.75,8.28),"TIP_L":(-3.5,2.9,7.57),"C1_L":(-3.33,3.63,6.71),"T0":(0,3.775,8.57),"L0":(0,3.75,6.96)}
ALL=dict(TAIL); ALL.update(BODY)
OTHER={
 "img3":dict(path=IMG+r"\3.png",size=(547,365),f=800,obs={"barL":(139.5,125),"barR":(403,125),"plTL":(248,142.7),"plTR":(295,142.7),"plBL":(248,166),"plBR":(295,166),"r1":(215.3,177.5),"r2":(252.5,177.5),"r3":(290,177.5),"r4":(327.3,177.5),"finL":(122.5,171.7),"finR":(420,171)},init=[-0.5,0,0,0,5,24],base="b"),
 "day":dict(path="DAY",size=(1450,966),f=7000,obs={"barL":(378,445),"barR":(1070,445),"plTL":(665,495),"plTR":(788,495),"plBL":(665,553),"plBR":(788,553),"r1":(580,583),"r2":(678,583),"r3":(776,583),"r4":(873,583),"finL":(330,555),"finR":(1118,555)},init=[-0.1,0,0,0,3,70],base="b"),
 "img2":dict(path=IMG+r"\2.webp",size=(2000,1125),f=2600,obs={"GF_R":(1240,500),"RK_R":(978,360),"WT_R":(567,387),"HF_R":(1270,715),"HR_R":(368,612),"TO_R":(182,360),"TIP_R":(165,455),"C1_R":(225,418)},init=[-0.15,0.95,0,0,3,16],base="b"),
 "img1":dict(path=IMG+r"\1.png",size=(1200,675),f=1100,obs={"GF_L":(650,302),"RK_L":(722,218),"WT_L":(868,258),"TC_L":(1000,273),"HF_L":(667,444),"HR_L":(974,389),"CW_L":(540,319),"CW_R":(331,317)},init=[-0.05,-2.2,0,0,3,20],base="b"),
 "stage":dict(path=PH+r"\3.png",size=(1280,640),f=1200,obs={"barL":(422,325),"barR":(890,345),"plTL":(600,368),"plTR":(688,372),"plBL":(598,411),"plBR":(686,415),"r1":(538,433),"r2":(602,436),"r3":(668,440),"r4":(736,443),"WT_R":(897,272)},init=[-0.05,-0.4,0,0,3,18],base="b"),
}
def Rb(c): return Rz(c[2])@Rx(c[0])@Ry(c[1])@R0b
for v,V in OTHER.items():
    w,h=V["size"]; o=V["obs"]; keys=list(o)
    def res1(p):
        c,ff=p[:6],p[6]; r=[]
        for k in keys:
            q=proj(c,ff,np.array(ALL[k]),w,h,Rb); r+=[q[0]-o[k][0],q[1]-o[k][1]]
        r.append((ff-V["f"])/V["f"]*2)
        return np.array(r)
    best=None
    for dyaw in (0,0.25,-0.25,0.5,-0.5):
        for da in (0,0.15,-0.15):
            for dist in (0.7,1.0,1.5):
                p0=np.r_[V["init"],V["f"]]; p0[1]+=dyaw; p0[0]+=da; p0[5]*=dist
                s=least_squares(res1,p0,max_nfev=2000)
                if best is None or s.cost<best.cost: best=s
    c,ff=best.x[:6],best.x[6]
    R=Rb(c); eye=-R.T@c[3:6]
    print(v,"f %.0f eye"%ff,eye,"rms %.2f"%np.sqrt(np.mean(res1(best.x)[:-1]**2)))
    print("  ",{k:np.round(proj(c,ff,np.array(ALL[k]),w,h,Rb)-np.array(o[k]),1).tolist() for k in keys})
    out[v]=dict(R=R.tolist(),t=c[3:6].tolist(),f=float(ff),w=w,h=h)
for v,d in out.items():
    R=np.array(d["R"]); t=np.array(d["t"])
    d["eye"]=(-R.T@t).tolist()
    # camera axes in car coordinates: image x right, image y DOWN, depth forward
    d["right"]=R[0].tolist(); d["down"]=R[1].tolist(); d["fw"]=R[2].tolist()
json.dump(out,open("cams4.json","w"),indent=0)
lines=["local CAMS = {"]
for v,d in out.items():
    lines.append('\t["%s"] = { eye = Vector3.new(%.4f,%.4f,%.4f), right = Vector3.new(%.6f,%.6f,%.6f), down = Vector3.new(%.6f,%.6f,%.6f), fw = Vector3.new(%.6f,%.6f,%.6f), f = %.3f, w = %d, h = %d },'%(v,*d["eye"],*d["right"],*d["down"],*d["fw"],d["f"],d["w"],d["h"]))
lines.append("}")
open("labcams.lua","w").write("\n".join(lines)+"\n")
print("\n".join(lines))
