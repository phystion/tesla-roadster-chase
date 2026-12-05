-- Local presentation: recycled highway, garage, and opening reveal.
local World = {}
World.__index = World
local function part(parent,name,size,cf,color,material)
 local p=Instance.new('Part');p.Name=name;p.Size=size;p.CFrame=cf;p.Color=color;p.Material=material or Enum.Material.SmoothPlastic;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.TopSurface=Enum.SurfaceType.Smooth;p.BottomSurface=Enum.SurfaceType.Smooth;p.Parent=parent;return p
end
local C=Color3.fromRGB
local function label(p,text,color,size,face)
 local g=Instance.new('SurfaceGui');g.Face=face or Enum.NormalId.Front;g.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud;g.PixelsPerStud=35;g.Parent=p
 local t=Instance.new('TextLabel');t.Size=UDim2.fromScale(1,1);t.BackgroundTransparency=1;t.Text=text;t.Font=Enum.Font.GothamBold;t.TextColor3=color or C(235,241,242);t.TextScaled=true;t.Parent=g;return t
end
local function folder(parent,name) local x=Instance.new('Model');x.Name=name;x.Parent=parent;return x end
function World.route(s) return 85*math.sin(s/700)+35*math.sin(s/2100) end
function World.frame(s,origin,x,y)
 local dx=85/700*math.cos(s/700)+35/2100*math.cos(s/2100)
 return CFrame.lookAt(Vector3.new(World.route(s)-World.route(origin),y or 0,-(s-origin)),Vector3.new(World.route(s)-World.route(origin)+dx,y or 0,-(s-origin)-1))*CFrame.new(x or 0,0,0)
end
function World.new(parent,visuals,config)
 local self=setmetatable({},World);self.root=folder(parent,'RoadsterWorld');self.visuals=visuals;self.config=config;self.garage=folder(self.root,'MidnightGarage');self.highway=folder(nil,'InfiniteHighway');self.stage=folder(nil,'Premiere');self.segments={};self.traffic={};self.police={};self.mode='Menu'
 self.car=visuals.createRoadster(self.root,{Paint='Silver',BoostColor='Ice',Interior='Ivory'},config)
 self:buildGarage();self:buildStage()
 for i=1,54 do self.segments[i]=self:makeSegment(i);if i%12==0 then task.wait() end end
 for i=1,2 do local car=visuals.createTraffic(self.highway,'police',i);self.police[i]=car end
 return self
end
function World:buildGarage()
 local g=self.garage
 part(g,'Floor',Vector3.new(150,1,150),CFrame.new(0,-.55,0),C(19,24,28),Enum.Material.Concrete)
 local ring=part(g,'Turntable',Vector3.new(.28,24,24),CFrame.new(0,-.08,0)*CFrame.Angles(0,0,math.pi/2),C(42,50,56),Enum.Material.Metal);ring.Shape=Enum.PartType.Cylinder
 for _,x in ipairs({-35,35}) do
  part(g,'Wall',Vector3.new(2,26,90),CFrame.new(x,12,-10),C(21,28,34),Enum.Material.Concrete)
  for z=-40,20,12 do part(g,'WallLight',Vector3.new(.15,12,.3),CFrame.new(x*.97,10,z),C(106,224,230),Enum.Material.Neon) end
 end
 part(g,'BackWall',Vector3.new(72,26,2),CFrame.new(0,12, -40),C(13,18,24))
 part(g,'Roof',Vector3.new(72,1,96),CFrame.new(0,22,-4),C(23,28,34))
 local sign=part(g,'RoadsterSign',Vector3.new(35,5,.3),CFrame.new(0,11,-38.8),C(13,18,24));label(sign,'T E S L A   /   R O A D S T E R',C(223,234,238))
 local sub=part(g,'EscapeSign',Vector3.new(26,2,.3),CFrame.new(0,6,-38.5),C(13,18,24));label(sub,'P R O T O T Y P E     0 0 1',C(64,204,214))
 for _,x in ipairs({-12,12}) do part(g,'FloorStrip',Vector3.new(.18,.05,65),CFrame.new(x,.02,-5),C(67,199,209),Enum.Material.Neon) end
 for _,z in ipairs({-20,0,20}) do
  local light=part(g,'CeilingSoftbox',Vector3.new(22,.3,2),CFrame.new(0,20,z),C(227,241,255),Enum.Material.Neon)
  local sl=Instance.new('SurfaceLight');sl.Face=Enum.NormalId.Bottom;sl.Brightness=.7;sl.Range=30;sl.Angle=140;sl.Parent=light
 end
end
local function person(parent,pos,suit,host)
 local m=folder(parent,host and 'Presenter' or 'Guest');local base=CFrame.new(pos)
 part(m,'Torso',Vector3.new(1.6,2.1,.85),base*CFrame.new(0,2.4,0),suit)
 part(m,'Shirt',Vector3.new(.55,1.6,.06),base*CFrame.new(0,2.55,-.45),C(232,229,220))
 local h=part(m,'Head',Vector3.new(1.15,1.2,1.05),base*CFrame.new(0,4.05,0),C(194,148,112));h.Shape=Enum.PartType.Ball
 local face=label(h,host and ':)' or '•‿•',C(30,25,23))
 for _,x in ipairs({-.44,.44}) do part(m,'Leg',Vector3.new(.65,1.5,.7),base*CFrame.new(x,.7,0),C(22,25,29)) end
 local arms={}
 for _,x in ipairs({-1.1,1.1}) do local arm=part(m,'Arm',Vector3.new(.55,1.8,.65),base*CFrame.new(x,2.5,0),suit);table.insert(arms,{part=arm,base=arm.CFrame,side=x}) end
 if host then
  arms[2].part.CFrame=base*CFrame.new(1.05,3.1,-.6)*CFrame.Angles(-1.2,0,0);arms[2].base=arms[2].part.CFrame
  local mic=part(m,'Microphone',Vector3.new(.22,.9,.22),base*CFrame.new(1.05,3.8,-.8)*CFrame.Angles(-.5,0,0),C(15,16,18),Enum.Material.Metal)
  local cap=part(m,'MicHead',Vector3.new(.38,.38,.38),mic.CFrame*CFrame.new(0,.5,0),C(77,81,86));cap.Shape=Enum.PartType.Ball
 end
 return {model=m,arms=arms,head=h,face=face}
end
function World:buildStage()
 local g=self.stage
 part(g,'PremiereGround',Vector3.new(110,1,90),CFrame.new(0,-1,0),C(20,22,28))
 part(g,'Stage',Vector3.new(48,1.8,25),CFrame.new(0,0,-9),C(35,36,42))
 part(g,'Backdrop',Vector3.new(50,22,2),CFrame.new(0,10,-22),C(12,15,23))
 local title=part(g,'LaunchTitle',Vector3.new(34,3,.2),CFrame.new(0,17,-20.8),C(12,15,23));label(title,'T E S L A   /   T H E   R E V E A L',C(238,239,242))
 self.curtains={}
 for _,x in ipairs({-10,10}) do
  local curtain=folder(g,'RedCurtain')
  for i=1,14 do part(curtain,'Velvet',Vector3.new(1.52,14,.65),CFrame.new(x-10+i*1.4,8,-8+(i%2)*.45),i%2==0 and C(135,13,27) or C(91,7,18),Enum.Material.Fabric) end
  curtain.WorldPivot=CFrame.new(x,8,-8);table.insert(self.curtains,{model=curtain,base=curtain:GetPivot(),side=x<0 and -1 or 1})
 end
 local pl=part(g,'EmptyPodium',Vector3.new(.35,18,18),CFrame.new(0,1,-15)*CFrame.Angles(0,0,math.pi/2),C(57,61,66),Enum.Material.Metal);pl.Shape=Enum.PartType.Cylinder
 self.host=person(g,Vector3.new(-10,1,0),C(18,22,32),true);self.crowd={}
 for row=1,3 do for col=1,10 do local p=person(g,Vector3.new(col*3.5-19,0,12+row*4.5),C(30+(col*19)%65,35+(row*23)%60,45+(col*13)%60),false);table.insert(self.crowd,p) end end
 for _,x in ipairs({-22,22}) do for _,z in ipairs({-16,4}) do
  local p=part(g,'StageLight',Vector3.new(1,1,1),CFrame.new(x,17,z),C(255,228,194),Enum.Material.Neon)
  local l=Instance.new('PointLight');l.Range=38;l.Brightness=2;l.Color=C(255,224,191);l.Parent=p
 end end
end
function World:animateStage(t)
 local open=math.clamp((t-4)/2,0,1);open=1-(1-open)^3
 for _,v in ipairs(self.curtains) do v.model:PivotTo(v.base*CFrame.new(v.side*18*open,0,0)) end
 self.host.face.Text=t>6 and ':O' or ':)'
 for _,a in ipairs(self.host.arms) do a.part.CFrame=a.base*CFrame.Angles(0,0,t>6 and a.side*.7 or math.sin(t*2)*.08) end
 for i,p in ipairs(self.crowd) do for _,a in ipairs(p.arms) do a.part.CFrame=a.base*CFrame.Angles(math.sin(t*2+i)*.13,0,(t<6 and .7 or .15)*a.side) end end
end
function World:makeSegment(i)
 local m=folder(self.highway,'HighwaySection'..i)
 part(m,'Asphalt',Vector3.new(44,.5,24.3),CFrame.new(0,-.3,0),C(49,53,59),Enum.Material.Asphalt)
 for _,x in ipairs({-10,0,10}) do part(m,'LaneDash',Vector3.new(.23,.035,9),CFrame.new(x,-.026,0),C(209,210,194)) end
 for _,x in ipairs({-21,21}) do part(m,'EdgeLine',Vector3.new(.22,.035,24.3),CFrame.new(x,-.025,0),C(233,178,74)) end
 for _,x in ipairs({-26,26}) do
  part(m,'Shoulder',Vector3.new(8,.4,24.3),CFrame.new(x,-.48,0),C(90,88,80),Enum.Material.Concrete)
  part(m,'Barrier',Vector3.new(.5,1.2,24.3),CFrame.new(x,1,0),C(130,143,149),Enum.Material.Metal)
  part(m,'Post',Vector3.new(.4,2,.4),CFrame.new(x,.8,-9),C(94,105,111),Enum.Material.Metal)
  local reflect=part(m,'Reflector',Vector3.new(.6,.45,.15),CFrame.new(x,1.5,9),C(255,183,73),Enum.Material.Neon)
 end
 part(m,'Desert',Vector3.new(290,1,24.3),CFrame.new(0,-1.3,0),C(150,133,103),Enum.Material.Sand)
 if i%3==0 then
  local pole=part(m,'LampPole',Vector3.new(.35,16,.35),CFrame.new(29,7.5,0),C(61,70,76),Enum.Material.Metal)
  part(m,'LampArm',Vector3.new(8,.3,.3),CFrame.new(25,15.5,0),C(61,70,76),Enum.Material.Metal)
  part(m,'Lamp',Vector3.new(3,.2,1.3),CFrame.new(22,15.3,0),C(255,232,180),Enum.Material.Neon)
 end
 if i%6==0 then
  local side=(i%12==0) and 1 or -1
  local rock=part(m,'DesertButte',Vector3.new(30+i%7,24+i%13,28),CFrame.new(side*(75+i%25),6,0)*CFrame.Angles(.13,i,.22),C(143,115,85),Enum.Material.Sandstone);rock.Shape=Enum.PartType.Ball
  local cap=part(m,'WeatheredRock',Vector3.new(20,17,17),rock.CFrame*CFrame.new(side*10,3,7),C(161,132,96),Enum.Material.Sandstone);cap.Shape=Enum.PartType.Ball
 end
 if i%13==0 then
  for _,x in ipairs({-23,23}) do part(m,'Gantry',Vector3.new(.5,20,.5),CFrame.new(x,9,0),C(84,99,107),Enum.Material.Metal) end
  part(m,'GantryTop',Vector3.new(47,.5,.5),CFrame.new(0,19,0),C(84,99,107),Enum.Material.Metal)
  local sign=part(m,'HighwaySign',Vector3.new(20,5,.35),CFrame.new(0,16.5,.35),C(27,77,72));label(sign,'COAST HIGHWAY\n↑  KEEP MOVING  ↑',C(232,239,229),nil,Enum.NormalId.Back)
 end
 m.WorldPivot=CFrame.new();return m
end
function World:setMode(mode)
 self.mode=mode;self.garage.Parent=mode=='Menu' and self.root or nil;self.highway.Parent=mode=='Run' and self.root or nil;self.stage.Parent=mode=='Intro' and self.root or nil
 if mode=='Intro' then self.car.Parent=nil else self.car.Parent=self.root end
 if mode=='Menu' then self.car:PivotTo(CFrame.new());self.visuals.setFlight(self.car,false,0) end
end
function World:render(s,dt)
 local d=s.distance or 0;local index=math.floor(d/24)
 local first=index-10
 for i,m in ipairs(self.segments) do local seg=first+((i-1-first)%#self.segments);m:PivotTo(World.frame(seg*24,d,0,0)) end
 local roll=(s.roll and s.roll>=0) and math.clamp(s.roll/.75,0,1)*math.pi*2 or 0
 local cf=World.frame(d,d,s.x or 0,(s.height or 0)+.1)*CFrame.Angles(0,-(s.vx or 0)*.004,roll-(s.vx or 0)*.0015)
 self.car:PivotTo(cf);self.visuals.setFlight(self.car,(s.flight or -1)>=0,roll)
 local active={}
 for _,v in ipairs(s.traffic or {}) do
  active[v.id]=true;local car=self.traffic[v.id]
  if not car then car=self.visuals.createTraffic(self.highway,v.kind,v.colorIndex);self.traffic[v.id]=car end
  car:PivotTo(World.frame(v.s,d,v.x,0))
 end
 for id,car in pairs(self.traffic) do if not active[id] then car:Destroy();self.traffic[id]=nil end end
 for i,car in ipairs(self.police) do
  local behind=22+(s.hp or 3)*6+i*8
  car:PivotTo(World.frame(d-behind,d,(i==1 and -10 or 10)+math.sin((s.time or 0)*1.5+i)*3,0))
  for _,p in ipairs(car:GetDescendants()) do if p:IsA('BasePart') and (p.Name:lower():find('siren') or p.Name:lower():find('police')) then p.Color=math.floor((s.time or 0)*7+i)%2==0 and C(255,40,48) or C(48,115,255) end end
 end
 return cf
end
function World:destroy() self.highway:Destroy();self.garage:Destroy();self.stage:Destroy();self.root:Destroy() end
return World
