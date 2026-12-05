-- Cross-device controller and cinematic presentation.
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local Run=game:GetService('RunService')
local UIS=game:GetService('UserInputService')
local CAS=game:GetService('ContextActionService')
local GuiService=game:GetService('GuiService')
local player=Players.LocalPlayer
local package=RS:WaitForChild('RoadsterEscape')
local Config=require(package:WaitForChild('Config'))
local Visuals=require(package:WaitForChild('Visuals'))
local World=require(package:WaitForChild('World'))
local UI=require(package:WaitForChild('UI'))
local Command=package:WaitForChild('Command')
local State=package:WaitForChild('State')
local camera=workspace.CurrentCamera
local preview=workspace:FindFirstChild('RoadsterPreview');if preview then preview:Destroy() end
local world=World.new(workspace,Visuals,Config)
local engine=Instance.new('Sound');engine.Name='RoadsterMotor';engine.SoundId='rbxassetid://91466488581733';engine.Looped=true;engine.Volume=0;engine.Parent=game:GetService('SoundService');engine:Play()
local mode='Menu'
local profile={cash=0,best=0,levels={Boost=0,Speed=0,Handling=0},equipped={Paint='Silver',BoostColor='Ice',Interior='Ivory'},owned={Paint={Silver=true},BoostColor={Ice=true},Interior={Ivory=true}}}
local ui,latest,received,shown=nil,nil,0,nil
local pendingTutorial=false
local introToken=0
local keyLeft,keyRight,touchAxis,padAxis=false,false,0,0
local nextInput=0
local introSeen=false
local cameraReady=false
local function send(action,payload) Command:FireServer(action,payload) end
local function clearInputs() keyLeft=false;keyRight=false;touchAxis=0;padAxis=0;send('Input',{steer=0}) end
local function menu()
 introToken+=1;mode='Menu';latest=nil;shown=nil;clearInputs();world:setMode('Menu');Visuals.applyCustomization(world.car,profile.equipped,Config);ui:showMenu(profile);cameraReady=false
end
local function runStart()
 introToken+=1;mode='Starting';ui:fade(1,.12);world:setMode('Run');ui:showHUD();latest=nil;shown=nil;cameraReady=false;send('Start',{tutorial=pendingTutorial});ui:fade(0,.55)
end
local function cinematic()
 introToken+=1;local token=introToken;mode='Intro';introSeen=true;world:setMode('Intro');ui:showIntro();ui:fade(0,.4)
 task.spawn(function()
  local start=os.clock();local cut=false
  while mode=='Intro' and introToken==token do
   local t=os.clock()-start
   if t<3.6 then
    ui:subtitle('"Ladies and gentlemen… the future of driving."')
   elseif t<6.4 then
    ui:subtitle('"The all-new Tesla Roadster!"')
   elseif t<8.9 then
    ui:subtitle('"Wait… WHERE IS THE CAR?!"')
   else
    if not cut then cut=true;ui:fade(1,0);world:setMode('Run');ui:fade(0,.4) end
    ui:subtitle('YOU BORROWED THE FUTURE.  NOW KEEP IT.')
   end
   if t<9 then
    world:animateStage(t)
    local eye=t>6.4 and Vector3.new(-1,6,11) or Vector3.new(17-t*.8,9,28-t*.4)
    camera.CFrame=CFrame.lookAt(eye,t>6.4 and Vector3.new(-9,4,0) or Vector3.new(0,6,-8));camera.FieldOfView=t>6.4 and 45 or 57
   else
    local s={distance=600+(t-9)*135,x=math.sin(t)*4,height=0,flight=-1,roll=-1,time=t,hp=1,traffic={}}
    world:render(s,1/60);camera.CFrame=t<11 and CFrame.lookAt(Vector3.new(24,13,85),Vector3.new(0,2,8)) or CFrame.lookAt(Vector3.new(-17,6,-21),Vector3.new(0,2,14));camera.FieldOfView=68
   end
   if t>=12.6 then ui:fade(1,.35);task.wait(.35);if introToken==token then runStart() end;return end
   Run.RenderStepped:Wait()
  end
 end)
end
local function start(tutorial)
 if mode=='Run' or mode=='Starting' or mode=='Intro' then return end
 pendingTutorial=tutorial==true or not profile.tutorialDone
 clearInputs()
 if not introSeen then cinematic() else runStart() end
end
ui=UI.new(player,{
 start=start,
 garage=function() mode='Garage';world:setMode('Menu');ui:showGarage(profile);cameraReady=false end,
 menu=menu,
 buy=function(category,id) send('Buy',{category=category,id=id}) end,
 equip=function(category,id) send('Equip',{category=category,id=id}) end,
 steer=function(v) touchAxis=v end,
 launch=function() if mode=='Run' then send('Launch') end end,
 roll=function() if mode=='Run' then send('Roll') end end,
 quit=function() if mode=='Run' or mode=='Starting' then send('Quit') end end,
 skip=function() if mode=='Intro' then runStart() end end,
})
local function action(name,state,input)
 local down=state==Enum.UserInputState.Begin
 local ended=state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel
 if name=='RoadsterSteerLeft' then if down then keyLeft=true elseif ended then keyLeft=false end
 elseif name=='RoadsterSteerRight' then if down then keyRight=true elseif ended then keyRight=false end
 elseif name=='RoadsterLaunch' and down and mode=='Run' then send('Launch')
 elseif name=='RoadsterRoll' and down and mode=='Run' then send('Roll')
 elseif name=='RoadsterLeave' and down and mode=='Run' then send('Quit') end
 if mode=='Run' then return Enum.ContextActionResult.Sink end
 return Enum.ContextActionResult.Pass
end
CAS:BindActionAtPriority('RoadsterSteerLeft',action,false,2100,Enum.KeyCode.A,Enum.KeyCode.Left,Enum.KeyCode.DPadLeft)
CAS:BindActionAtPriority('RoadsterSteerRight',action,false,2100,Enum.KeyCode.D,Enum.KeyCode.Right,Enum.KeyCode.DPadRight)
CAS:BindActionAtPriority('RoadsterLaunch',action,false,2100,Enum.KeyCode.Space,Enum.KeyCode.ButtonA)
CAS:BindActionAtPriority('RoadsterRoll',action,false,2100,Enum.KeyCode.Q,Enum.KeyCode.ButtonX)
CAS:BindActionAtPriority('RoadsterLeave',action,false,2100,Enum.KeyCode.Backspace,Enum.KeyCode.ButtonB)
UIS.InputChanged:Connect(function(input)
 if input.KeyCode==Enum.KeyCode.Thumbstick1 then padAxis=math.abs(input.Position.X)>.15 and input.Position.X or 0 end
end)
UIS.WindowFocusReleased:Connect(clearInputs)
UIS.GamepadDisconnected:Connect(function() padAxis=0;clearInputs() end)
task.spawn(function()
 local scripts=player:WaitForChild('PlayerScripts');local module=scripts:WaitForChild('PlayerModule',3)
 if module then pcall(function() require(module):GetControls():Disable() end) end
 local touch=player.PlayerGui:FindFirstChild('TouchGui');if touch then touch.Enabled=false end
end)
player.CharacterAdded:Connect(function(char)
 for _,v in ipairs(char:GetDescendants()) do if v:IsA('BasePart') then v.LocalTransparencyModifier=1 end end
end)
State.OnClientEvent:Connect(function(kind,data)
 if kind=='Profile' then
  profile=data;ui:setProfile(profile);Visuals.applyCustomization(world.car,profile.equipped,Config)
  if mode=='Garage' then ui:showGarage(profile) elseif mode=='Menu' then ui:showMenu(profile) end
 elseif kind=='Snapshot' then
  latest=data;received=os.clock()
  if mode=='Starting' and data.active then mode='Run';GuiService.SelectedObject=nil end
 elseif kind=='Ended' then
  mode='Results';clearInputs();ui:showResult(data);ui:fade(0,.2)
 elseif kind=='Notice' then ui:notify(tostring(data)) end
end)
local clock=0
Run.RenderStepped:Connect(function(dt)
 clock+=dt;camera.CameraType=Enum.CameraType.Scriptable
 if mode=='Menu' or mode=='Garage' then
  local angle=math.sin(clock*.11)*.16
  world.car:PivotTo(CFrame.Angles(0,angle,0))
  local target=CFrame.lookAt(Vector3.new(18,8,-19),Vector3.new(6,2,5))
  camera.CFrame=cameraReady and camera.CFrame:Lerp(target,math.min(1,dt*5)) or target;cameraReady=true;camera.FieldOfView=52
 elseif (mode=='Run' or mode=='Results') and latest then
  local s=table.clone(latest);local lag=mode=='Run' and math.min(os.clock()-received,.2) or 0
  s.distance=latest.distance+latest.speed*lag
  s.traffic={}
  for i,v in ipairs(latest.traffic or {}) do local c=table.clone(v);c.s=v.s+v.speed*lag;s.traffic[i]=c end
  if latest.flight>=0 then s.flight=latest.flight+lag;s.height=math.sin(math.clamp(s.flight/(s.flightDuration or 2.8),0,1)*math.pi)*15 end
  if latest.roll>=0 then s.roll=latest.roll+lag end
  shown=shown or s.x;shown=shown+(s.x-shown)*math.min(1,dt*18);s.x=shown
  local cf=world:render(s,dt)
  local anchor=World.frame(s.distance,s.distance,s.x*.38,0)
  local desired=CFrame.lookAt((anchor*CFrame.new(0,11+(s.height or 0)*.25,29)).Position,(anchor*CFrame.new(0,2+(s.height or 0)*.45,-28)).Position)
  camera.CFrame=cameraReady and camera.CFrame:Lerp(desired,math.min(1,dt*7)) or desired;cameraReady=true;camera.FieldOfView=math.clamp(65+(s.speed-100)*.15,65,77)
  if mode=='Run' then ui:update(s) end
 end
 if mode=='Run' and clock>=nextInput then
  nextInput=clock+.06
  local axis=touchAxis~=0 and touchAxis or (keyRight and 1 or 0)-(keyLeft and 1 or 0)
  if axis==0 then axis=padAxis end
  send('Input',{steer=axis})
 end
 player:SetAttribute('RoadsterClientMode',mode)
 local engineActive=mode=='Run' or (mode=='Intro' and world.mode=='Run')
 engine.Volume=engine.Volume+((engineActive and .22 or 0)-engine.Volume)*math.min(1,dt*5)
 engine.PlaybackSpeed=.75+(latest and latest.speed or 100)/200
 if latest then player:SetAttribute('RoadsterDistance',math.floor(latest.distance));player:SetAttribute('RoadsterHeight',latest.height);player:SetAttribute('RoadsterTutorialStage',latest.tutorialStage) end
end)
menu();send('Profile')
task.delay(3,function() send('Profile') end)
