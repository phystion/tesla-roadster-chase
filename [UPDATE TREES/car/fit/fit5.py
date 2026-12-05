# Cameras for images 1, 2 and the stage photo, from the points the car and the model share now. Writes their rows into the lab.
import json, re, numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=3, suppress=True)
R0b=np.array([[1,0,0],[0,-1,0],[0,0,-1]],float)
def Rx(a): c,s=np.cos(a),np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def Ry(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def Rz(a): c,s=np.cos(a),np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def Rb(c): return Rz(c[2])@Rx(c[0])@Ry(c[1])@R0b
def proj(c,f,X,w,h):
    P=Rb(c)@np.array(X)+c[3:6]
    return np.array([f*P[0]/P[2]+w/2,f*P[1]/P[2]+h/2])
VIEWS={
 "img2":dict(size=(2000,1125),f=2600,init=[-0.15,0.95,0,0,3,16],pts=[
   ((2.76,2.88,-3.52),(1240,500),1.0),   # the windshield's corner, where the side window starts
   ((2.09,3.84,-1.25),(978,360),1.0),    # the pillar's top
   ((2.08,3.7,3.0),(567,387),1.0),       # the window's rear top corner
   ((2.44,3.33,2.6),(577,420),1.0),      # its lower corner
   ((3.63,1.3,5.0),(368,612),1.0),       # rear hub
   ((3.46,2.84,1.41),(665,485),1.0),     # the door's rear line at the crease
   ((3.3,1.13,0.52),(717,675),0.6),      # ... at its foot
   ((3.53,1.3,-4.8),(1270,715),0.25),    # front hub (the axle isn't the real car's)
 ]),
 "img1":dict(size=(1200,675),f=1100,init=[-0.05,-2.2,0,0,3,20],pts=[
   ((-2.0,2.85,-3.85),(540,319),1.0),    # windshield base, near
   ((2.0,2.85,-3.85),(331,317),1.0),     # far
   ((-2.76,2.88,-3.52),(650,302),1.0),   # the pillar's foot
   ((-2.09,3.84,-1.25),(722,218),1.0),   # its top
   ((-2.08,3.7,3.0),(858,238),1.0),      # the window's rear top corner
   ((-2.44,3.33,2.6),(868,258),0.6),     # its lower corner
   ((-3.2,3.24,6.9),(1000,273),1.0),     # the tail's corner
   ((-3.63,1.3,5.0),(974,389),0.6),      # rear hub
   ((-3.53,1.3,-4.8),(667,444),0.25),    # front hub
 ]),
 "stage":dict(size=(1280,640),f=1300,init=[-0.05,-0.4,0,0,3,18],pts=[
   ((-3.16,3.1,6.87),(422,325),1.0),((3.16,3.1,6.87),(890,345),1.0),
   ((-0.565,2.675,6.76),(600,368),1.0),((0.565,2.675,6.76),(688,372),1.0),((-0.565,2.135,6.59),(598,411),1.0),((0.565,2.135,6.59),(686,415),1.0),
   ((-1.32,1.83,6.47),(538,433),1.0),((-0.42,1.83,6.47),(602,436),1.0),((0.42,1.83,6.47),(668,440),1.0),((1.32,1.83,6.47),(736,443),1.0),
   ((2.08,3.7,3.0),(897,272),1.0),((3.63,1.3,5.0),(985,480),0.5),
 ]),
}
rows={}
for v,V in VIEWS.items():
    w,h=V["size"]; pts=V["pts"]
    def res(p):
        c,f=p[:6],p[6]; r=[]
        for X,uv,k in pts:
            q=proj(c,f,X,w,h); r+=[(q[0]-uv[0])*k,(q[1]-uv[1])*k]
        r.append((f-V["f"])/V["f"]*5)
        return np.array(r)
    best=None
    for dyaw in (0,0.25,-0.25,0.5,-0.5):
        for da in (0,0.15,-0.15):
            for dist in (0.7,1.0,1.5):
                p0=np.r_[V["init"],V["f"]]; p0[1]+=dyaw; p0[0]+=da; p0[5]*=dist
                s=least_squares(res,p0,max_nfev=2000)
                if best is None or s.cost<best.cost: best=s
    c,f=best.x[:6],best.x[6]; R=Rb(c); eye=-R.T@c[3:6]
    print(v,"f %.0f eye"%f,eye,"residuals",[np.round(proj(c,f,X,w,h)-np.array(uv),0).tolist() for X,uv,k in pts])
    rows[v]='\t["%s"] = { eye = Vector3.new(%.4f,%.4f,%.4f), right = Vector3.new(%.6f,%.6f,%.6f), down = Vector3.new(%.6f,%.6f,%.6f), fw = Vector3.new(%.6f,%.6f,%.6f), f = %.3f, w = %d, h = %d },'%(v,*eye,*R[0],*R[1],*R[2],f,w,h)
lab=r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\tools\v6_lab.lua"
s=open(lab,encoding="utf-8",newline="").read()
for v,line in rows.items():
    s,n=re.subn(r'\t\["%s"\] = \{[^\n]*\},'%v,line,s); assert n==1
open(lab,"w",encoding="utf-8",newline="").write(s)
print("lab updated")
