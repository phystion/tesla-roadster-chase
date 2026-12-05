-- Roadster Escape interface. Original source; no external asset scripts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("RoadsterEscape"):WaitForChild("Config"))
local UI = {}
UI.__index = UI

local C = {
    bg = Color3.fromRGB(13, 19, 24), panel = Color3.fromRGB(20, 29, 36),
    raised = Color3.fromRGB(31, 43, 51), line = Color3.fromRGB(57, 76, 86),
    text = Color3.fromRGB(239, 246, 247), muted = Color3.fromRGB(153, 174, 183),
    teal = Color3.fromRGB(73, 230, 200), amber = Color3.fromRGB(255, 190, 83),
    red = Color3.fromRGB(255, 100, 93), black = Color3.new(0, 0, 0),
}
local fallbackCosts = {150, 350, 700, 1200, 2000}
local fallbackCosmetics = {
    Paint = {{id="Silver",name="Silver",color={195,202,210},cost=0}},
    BoostColor = {{id="Cyan",name="Ion blue",color={60,220,255},cost=0}},
    Interior = {{id="Ivory",name="Ivory",color={226,222,210},cost=0}},
}
local function make(kind, props, parent)
    local obj = Instance.new(kind)
    for k,v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function corner(obj, size)
    make("UICorner", {CornerRadius=UDim.new(0,size or 12)}, obj)
end
local function stroke(obj, color, thickness)
    return make("UIStroke", {Color=color or C.line,Thickness=thickness or 1,Transparency=0.15}, obj)
end
local function label(parent, text, size, position, dimensions, color, font)
    return make("TextLabel", {BackgroundTransparency=1,Text=text,TextColor3=color or C.text,
        Font=font or Enum.Font.GothamMedium,TextSize=size or 18,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Center,Position=position or UDim2.new(),
        Size=dimensions or UDim2.fromScale(1,1),BorderSizePixel=0}, parent)
end
local function number(value)
    return math.max(0, tonumber(value) or 0)
end
local function cashText(value)
    local s=tostring(math.floor(number(value)))
    return "$"..s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end
local function timeText(value)
    local s=math.floor(number(value))
    return string.format("%02d:%02d",math.floor(s/60),s%60)
end
local function distanceText(value)
    return string.format("%.1f KM",number(value)/1000)
end
local function profileCash(profile)
    return profile and (profile.cash or profile.Cash) or 0
end
local function colorValue(value)
    if typeof(value)=="Color3" then return value end
    if type(value)=="table" then
        local r,g,b=value[1] or value.r or 180,value[2] or value.g or 190,value[3] or value.b or 200
        if math.max(r,g,b)<=1 then return Color3.new(r,g,b) end
        return Color3.fromRGB(r,g,b)
    end
    return C.teal
end
local function isOwned(profile, category, id, cost)
    if number(cost)==0 then return true end
    local owned=(profile.owned or {})[category] or (profile.owned or {})[string.lower(category)] or {}
    if owned[id]==true then return true end
    for _,v in ipairs(owned) do if v==id then return true end end
    return false
end
local function equipped(profile, category)
    local t=profile.equipped or {}
    return t[category] or t[string.lower(category)]
end

function UI.new(player, callbacks)
    local self=setmetatable({},UI)
    self.player=player or Players.LocalPlayer
    self.callbacks=callbacks or {}
    self.profile={cash=0,best=0,levels={},owned={},equipped={}}
    self.mode="Menu"
    self.connections={}
    self.held={left=false,right=false}
    self.buttons={}
    self.gui=make("ScreenGui",{Name="RoadsterEscapeUI",ResetOnSpawn=false,IgnoreGuiInset=false,
        DisplayOrder=50,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},self.player:WaitForChild("PlayerGui"))
    self.root=make("Frame",{Name="Canvas",BackgroundTransparency=1,Size=UDim2.fromScale(1,1)},self.gui)
    self.scale=make("UIScale",{},self.root)
    self.content=make("Frame",{Name="Content",BackgroundTransparency=1,Size=UDim2.fromScale(1,1)},self.root)
    self.notice=label(self.root,"",17,UDim2.new(.5,0,0,68),UDim2.fromOffset(520,42),C.text)
    self.notice.AnchorPoint=Vector2.new(.5,0)
    self.notice.TextXAlignment=Enum.TextXAlignment.Center
    self.notice.BackgroundColor3=C.raised
    self.notice.BackgroundTransparency=.05
    self.notice.Visible=false
    self.notice.ZIndex=80
    corner(self.notice,10)
    stroke(self.notice,C.teal)
    self.subtitleLabel=label(self.root,"",23,UDim2.new(.5,0,1,-50),UDim2.new(.86,0,0,64),C.text,Enum.Font.GothamBold)
    self.subtitleLabel.AnchorPoint=Vector2.new(.5,1)
    self.subtitleLabel.TextXAlignment=Enum.TextXAlignment.Center
    self.subtitleLabel.TextWrapped=true
    self.subtitleLabel.TextStrokeTransparency=.45
    self.subtitleLabel.Visible=false
    self.subtitleLabel.ZIndex=72
    -- This separate layer extends past the Roblox top inset for a true fade.
    self.fadeGui=make("ScreenGui",{Name="RoadsterEscapeFade",ResetOnSpawn=false,IgnoreGuiInset=true,
        DisplayOrder=100,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},self.player.PlayerGui)
    self.fadeFrame=make("Frame",{Name="Black",BackgroundColor3=C.black,BorderSizePixel=0,
        BackgroundTransparency=1,Size=UDim2.fromScale(1,1),Active=false},self.fadeGui)
    local function resize()
        if self.destroyed then return end
        local size=self.gui.AbsoluteSize
        if size.X<10 or size.Y<10 then return end
        local old=self.phone
        local oldTouch=self.touch
        local oldScale=self.scale.Scale
        self.phone=math.min(size.X,size.Y)<520
        self.touch=UserInputService.TouchEnabled
        local design=self.phone and Vector2.new(844,390) or Vector2.new(1280,720)
        local s=math.clamp(math.min(size.X/design.X,size.Y/design.Y),.45,2)
        self.scale.Scale=s
        self.root.Size=UDim2.fromOffset(size.X/s,size.Y/s)
        self.width=size.X/s
        self.height=size.Y/s
        self.notice.Size=UDim2.fromOffset(math.min(520,self.width-40),42)
        if old~=nil and (old~=self.phone or oldTouch~=self.touch or (self.touch and math.abs(oldScale-s)>.01)) then self:_refresh() end
    end
    table.insert(self.connections,self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
    table.insert(self.connections,UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(resize))
    table.insert(self.connections,UserInputService.LastInputTypeChanged:Connect(function(t)
        if t.Name:find("Gamepad") then self:_focus() end
    end))
    table.insert(self.connections,UserInputService.WindowFocusReleased:Connect(function() self:_releaseSteering() end))
    resize()
    self.phone=self.phone or false
    self.width=self.width or 1280
    self.height=self.height or 720
    return self
end

function UI:_call(name,...)
    local callback=self.callbacks[name]
    if callback then callback(...) end
end
function UI:_focus()
    if self.defaultButton and self.defaultButton.Parent and self.defaultButton.Visible then
        GuiService.SelectedObject=self.defaultButton
    end
end
function UI:_navigation()
    local available={}
    for _,btn in ipairs(self.buttons) do if btn.Selectable and btn.Active then table.insert(available,btn) end end
    for i,btn in ipairs(available) do
        btn.NextSelectionUp=available[i-1] or available[#available]
        btn.NextSelectionDown=available[i+1] or available[1]
        btn.NextSelectionLeft=btn.NextSelectionUp
        btn.NextSelectionRight=btn.NextSelectionDown
    end
    self.defaultButton=available[1]
    if UserInputService:GetLastInputType().Name:find("Gamepad") then self:_focus() end
end
function UI:_button(parent,text,position,size,action,style)
    local accent=style=="primary" and C.teal or style=="amber" and C.amber or C.raised
    local btn=make("TextButton",{Name=text:gsub("[^%w]",""),Text=text,Font=Enum.Font.GothamBold,
        TextSize=self.phone and 17 or 18,TextColor3=(style=="primary" or style=="amber") and C.bg or C.text,
        BackgroundColor3=accent,AutoButtonColor=true,Position=position,Size=size,
        BorderSizePixel=0,Selectable=true},parent)
    corner(btn,9)
    local outline=stroke(btn,style=="primary" and C.teal or C.line,1)
    btn.SelectionGained:Connect(function() outline.Color=C.amber outline.Thickness=3 end)
    btn.SelectionLost:Connect(function() outline.Color=style=="primary" and C.teal or C.line outline.Thickness=1 end)
    if action then btn.Activated:Connect(action) end
    table.insert(self.buttons,btn)
    return btn
end
function UI:_releaseSteering()
    self.held.left,self.held.right=false,false
    self:_call("steer",0)
end
function UI:_clear(mode)
    self:_releaseSteering()
    if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.gui) then GuiService.SelectedObject=nil end
    self.mode=mode
    self.buttons={}
    self.defaultButton=nil
    self.hud=nil
    self.subtitleLabel.Visible=false
    for _,child in ipairs(self.content:GetChildren()) do child:Destroy() end
end
function UI:_refresh()
    if self.mode=="Menu" then self:showMenu(self.profile)
    elseif self.mode=="Garage" then self:showGarage(self.profile)
    elseif self.mode=="HUD" then self:showHUD() if self.snapshot then self:update(self.snapshot) end
    elseif self.mode=="Result" then self:showResult(self.resultData or {})
    elseif self.mode=="Intro" then self:showIntro() end
end
function UI:setProfile(profile)
    if type(profile)=="table" then self.profile=profile end
    if self.mode=="Menu" or self.mode=="Garage" then self:_refresh() end
end
function UI:getMode() return self.mode end

function UI:showMenu(profile)
    if profile then self.profile=profile end
    self:_clear("Menu")
    local compact=self.phone
    local w=compact and 350 or 460
    local h=compact and 345 or 560
    local card=make("Frame",{Name="Menu",Size=UDim2.fromOffset(w,h),Position=UDim2.new(0,compact and 24 or 52,.5,0),
        AnchorPoint=Vector2.new(0,.5),BackgroundColor3=C.bg,BackgroundTransparency=.09,BorderSizePixel=0},self.content)
    corner(card,16)
    stroke(card,C.line)
    local pad=compact and 24 or 32
    label(card,"TESLA  /  ROADSTER",compact and 13 or 16,UDim2.fromOffset(pad,pad),UDim2.new(1,-pad*2,0,22),C.teal,Enum.Font.GothamBold)
    label(card,"ESCAPE",compact and 49 or 72,UDim2.fromOffset(pad,compact and 45 or 73),UDim2.new(1,-pad*2,0,compact and 65 or 94),C.text,Enum.Font.GothamBlack)
    label(card,"PROTOTYPE PURSUIT",compact and 12 or 15,UDim2.fromOffset(pad,compact and 104 or 169),UDim2.new(1,-pad*2,0,22),C.amber,Enum.Font.GothamBold)
    local description=label(card,"One stolen prototype. Endless pursuit.\nDodge traffic. Fire rockets. Stay ahead.",compact and 14 or 18,UDim2.fromOffset(pad,compact and 133 or 214),UDim2.new(1,-pad*2,0,compact and 42 or 58),C.muted)
    description.TextWrapped=true
    local top=compact and 189 or 303
    local bh=compact and 40 or 52
    local gap=compact and 8 or 12
    self:_button(card,"START CHASE",UDim2.fromOffset(pad,top),UDim2.new(1,-pad*2,0,bh),function() self:_call("start",false) end,"primary")
    self:_button(card,"GARAGE",UDim2.fromOffset(pad,top+bh+gap),UDim2.new(.5,-pad-gap/2,0,bh),function() self:_call("garage") end)
    self:_button(card,"LEARN TO DRIVE",UDim2.new(.5,gap/2,0,top+bh+gap),UDim2.new(.5,-pad-gap/2,0,bh),function() self:_call("start",true) end)
    label(card,cashText(profileCash(self.profile)).."   |   BEST "..distanceText(self.profile.best),compact and 13 or 16,UDim2.fromOffset(pad,top+bh*2+gap+14),UDim2.new(1,-pad*2,0,24),C.muted)
    local badge=label(self.content,"AUTO-DRIVE  /  YOU HANDLE THE ESCAPE",compact and 12 or 14,UDim2.new(1,-24,1,-18),UDim2.fromOffset(compact and 360 or 470,24),C.text,Enum.Font.GothamBold)
    badge.AnchorPoint=Vector2.new(1,1)
    badge.TextXAlignment=Enum.TextXAlignment.Right
    self:_navigation()
end

function UI:_hold(btn,key)
    btn.InputBegan:Connect(function(input)
        if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
        self.held[key]=true
        self:_call("steer",(self.held.right and 1 or 0)-(self.held.left and 1 or 0))
        local conn
        conn=input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState==Enum.UserInputState.End or input.UserInputState==Enum.UserInputState.Cancel then
                conn:Disconnect()
                self.held[key]=false
                self:_call("steer",(self.held.right and 1 or 0)-(self.held.left and 1 or 0))
            end
        end)
    end)
end
function UI:showHUD()
    self:_clear("HUD")
    local phone=self.phone
    local hud={}
    self.hud=hud
    local top=make("Frame",{Name="Telemetry",Position=UDim2.new(.5,0,0,10),AnchorPoint=Vector2.new(.5,0),
        Size=UDim2.fromOffset(phone and 600 or 780,phone and 56 or 76),BackgroundColor3=C.bg,BackgroundTransparency=.12,BorderSizePixel=0},self.content)
    corner(top,12)
    stroke(top)
    local cells={{"TIME","time"},{"DISTANCE","distance"},{"SPEED","speed"},{"RUN CASH","cash"},{"HULL","health"}}
    for i,entry in ipairs(cells) do
        local cell=make("Frame",{BackgroundTransparency=1,Position=UDim2.new((i-1)/5,10,0,0),Size=UDim2.new(.2,-20,1,0)},top)
        label(cell,entry[1],phone and 10 or 11,UDim2.fromOffset(0,phone and 6 or 10),UDim2.new(1,0,0,16),C.muted,Enum.Font.GothamBold)
        hud[entry[2]]=label(cell,"—",phone and 19 or 27,UDim2.fromOffset(0,phone and 23 or 31),UDim2.new(1,0,0,phone and 25 or 34),entry[2]=="health" and C.amber or C.text,Enum.Font.GothamBold)
    end
    local boost=make("Frame",{Name="Charge",Position=UDim2.new(.5,0,0,phone and 76 or 100),AnchorPoint=Vector2.new(.5,0),
        Size=UDim2.fromOffset(phone and 270 or 360,phone and 35 or 42),BackgroundTransparency=1},self.content)
    hud.chargeText=label(boost,"ROCKETS READY",phone and 11 or 12,UDim2.new(),UDim2.new(1,0,0,18),C.teal,Enum.Font.GothamBold)
    hud.chargeText.TextXAlignment=Enum.TextXAlignment.Center
    local bar=make("Frame",{BackgroundColor3=C.raised,BorderSizePixel=0,Position=UDim2.fromOffset(0,23),Size=UDim2.new(1,0,0,8)},boost)
    corner(bar,4)
    hud.fill=make("Frame",{BackgroundColor3=C.teal,BorderSizePixel=0,Size=UDim2.fromScale(1,1)},bar)
    corner(hud.fill,4)
    hud.warning=label(self.content,"",phone and 17 or 23,UDim2.new(.5,0,0,phone and 118 or 156),UDim2.new(.86,0,0,38),C.amber,Enum.Font.GothamBold)
    hud.warning.AnchorPoint=Vector2.new(.5,0)
    hud.warning.TextXAlignment=Enum.TextXAlignment.Center
    hud.warning.TextStrokeTransparency=.5
    hud.tutorial=label(self.content,"",phone and 15 or 20,UDim2.new(.5,0,1,phone and -92 or -112),UDim2.new(.72,0,0,54),C.text,Enum.Font.GothamBold)
    hud.tutorial.AnchorPoint=Vector2.new(.5,1)
    hud.tutorial.TextXAlignment=Enum.TextXAlignment.Center
    hud.tutorial.TextWrapped=true
    hud.tutorial.TextStrokeTransparency=.5
    if self.touch then
        -- Keep the smallest touch target at least 44 physical pixels after UIScale.
        local k=math.max(1,44/(58*math.max(.01,self.scale.Scale)))
        local left=self:_button(self.content,"◀",UDim2.new(0,22*k,1,-88*k),UDim2.fromOffset(78*k,66*k),nil)
        local right=self:_button(self.content,"▶",UDim2.new(0,110*k,1,-88*k),UDim2.fromOffset(78*k,66*k),nil)
        self:_hold(left,"left") self:_hold(right,"right")
        hud.launch=self:_button(self.content,"ROCKET",UDim2.new(1,-150*k,1,-88*k),UDim2.fromOffset(128*k,66*k),function() self:_call("launch") end,"primary")
        hud.roll=self:_button(self.content,"ROLL",UDim2.new(1,-256*k,1,-80*k),UDim2.fromOffset(96*k,58*k),function() self:_call("roll") end)
    else
        local hint=label(self.content,"A / D   STEER     SPACE   ROCKET     Q   BARREL ROLL",phone and 12 or 15,UDim2.new(.5,0,1,-27),UDim2.fromOffset(720,28),C.muted,Enum.Font.GothamBold)
        hint.AnchorPoint=Vector2.new(.5,1)
        hint.TextXAlignment=Enum.TextXAlignment.Center
        hud.controls=hint
        self:_button(self.content,"ROCKET",UDim2.new(1,-176,1,-98),UDim2.fromOffset(152,48),function() self:_call("launch") end,"primary")
        self:_button(self.content,"ROLL",UDim2.new(1,-176,1,-155),UDim2.fromOffset(152,44),function() self:_call("roll") end)
    end
    local minTouch=self.touch and 44/math.max(.01,self.scale.Scale) or 0
    self:_button(self.content,"EXIT",UDim2.new(0,16,0,12),UDim2.fromOffset(math.max(phone and 72 or 86,minTouch),math.max(34,minTouch)),function() self:_call("quit") end)
    -- Do not grab selection during active driving; input belongs to the car.
    self.defaultButton=nil
    self:update(self.snapshot or {})
end
function UI:update(snapshot)
    self.snapshot=snapshot or {}
    local s=self.snapshot
    local hud=self.hud
    if self.mode~="HUD" or not hud then return end
    hud.time.Text=timeText(s.survivalTime or s.time or s.elapsed)
    hud.distance.Text=distanceText(s.survivalDistance or s.distance)
    hud.speed.Text=string.format("%d MPH",math.floor(s.mph or number(s.speed)*(Config.MphPerStud or .65)))
    hud.cash.Text=cashText(s.cash or s.earnings or s.runCash)
    local hp=math.clamp(math.ceil(number(s.hp or s.health or 3)),0,3)
    hud.health.Text=tostring(hp).." / 3"
    hud.health.TextColor3=hp<=1 and C.red or C.amber
    local value=s.charge
    if value==nil then value=s.boost end
    if value==nil then value=1 end
    local max=s.maxCharge or s.boostMax or 1
    local ratio=math.clamp(number(value)/math.max(.01,number(max)),0,1)
    hud.fill.Size=UDim2.fromScale(ratio,1)
    local flying=s.flying or s.airborne or (type(s.flight)=="number" and s.flight>=0)
    hud.chargeText.Text=flying and "AIRBORNE  /  ROLL TO STYLE" or ratio>=.99 and "ROCKETS READY" or "ROCKETS RECHARGING"
    hud.fill.BackgroundColor3=ratio>=.99 and C.teal or C.amber
    hud.warning.Text=s.warning or ""
    local stage=s.tutorialStage or s.stage
    local pad=UserInputService:GetLastInputType().Name:find("Gamepad")~=nil
    local left=self.touch and "Hold the LEFT arrow" or pad and "Move the left stick LEFT" or "Hold A or LEFT"
    local right=self.touch and "Hold the RIGHT arrow" or pad and "Move the left stick RIGHT" or "Hold D or RIGHT"
    local rocket=self.touch and "Tap ROCKET" or pad and "Press A" or "Press SPACE"
    local roll=self.touch and "Tap ROLL" or pad and "Press X" or "Press Q"
    local instructions={
        "1 / 4  ·  "..left.." to steer. Your car accelerates automatically.",
        "2 / 4  ·  "..right.." to steer into another lane.",
        "3 / 4  ·  "..rocket.." to fly over the traffic.",
        "4 / 4  ·  "..roll.." while airborne for a barrel roll.",
        "TRAINING COMPLETE  ·  Keep driving. The chase is yours.",
    }
    hud.tutorial.Text=s.tutorialText or instructions[tonumber(stage)] or ""
    if hud.controls then hud.controls.Text=pad and "STICK / D-PAD   STEER     A   ROCKET     X   BARREL ROLL" or "A / D   STEER     SPACE   ROCKET     Q   BARREL ROLL" end
end

function UI:showGarage(profile)
    if profile then self.profile=profile end
    self:_clear("Garage")
    local phone=self.phone
    local margin=phone and 14 or 30
    local panel=make("Frame",{Name="Garage",Position=UDim2.fromOffset(margin,margin),Size=UDim2.new(0,phone and 470 or 570,1,-margin*2),
        BackgroundColor3=C.bg,BackgroundTransparency=.08,BorderSizePixel=0},self.content)
    corner(panel,14) stroke(panel)
    label(panel,"GARAGE",phone and 25 or 35,UDim2.fromOffset(22,12),UDim2.fromOffset(300,45),C.text,Enum.Font.GothamBlack)
    local money=label(panel,cashText(profileCash(self.profile)),phone and 20 or 26,UDim2.new(1,-150,0,14),UDim2.fromOffset(126,38),C.teal,Enum.Font.GothamBold)
    money.TextXAlignment=Enum.TextXAlignment.Right
    local scroller=make("ScrollingFrame",{Name="UpgradesAndFinishes",Position=UDim2.fromOffset(22,phone and 65 or 77),
        Size=UDim2.new(1,-44,1,phone and -126 or -145),BackgroundTransparency=1,BorderSizePixel=0,
        ScrollBarThickness=5,ScrollBarImageColor3=C.teal,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
        ScrollingDirection=Enum.ScrollingDirection.Y},panel)
    make("UIPadding",{PaddingRight=UDim.new(0,12),PaddingBottom=UDim.new(0,16)},scroller)
    make("UIListLayout",{Padding=UDim.new(0,12),SortOrder=Enum.SortOrder.LayoutOrder},scroller)
    local order=0
    local function heading(text,caption)
        order+=1
        local f=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,48),LayoutOrder=order},scroller)
        label(f,text,17,UDim2.new(),UDim2.new(1,0,0,23),C.teal,Enum.Font.GothamBold)
        label(f,caption,13,UDim2.fromOffset(0,25),UDim2.new(1,0,0,20),C.muted)
    end
    heading("PERFORMANCE","Every upgrade stays with your car.")
    local descriptions={Boost="Stay airborne longer.",Speed="Build speed and cover more road.",Handling="Steer faster with tighter control."}
    for _,id in ipairs({"Boost","Speed","Handling"}) do
        local level=math.clamp(number((self.profile.levels or {})[id] or (self.profile.levels or {})[string.lower(id)]),0,5)
        local costs=Config.UpgradePrices or Config.UpgradeCosts or fallbackCosts
        if type(costs[id])=="table" then costs=costs[id] end
        local cost=costs[level+1] or fallbackCosts[level+1]
        order+=1
        local row=make("Frame",{Name=id,Size=UDim2.new(1,0,0,phone and 76 or 86),BackgroundColor3=C.panel,BorderSizePixel=0,LayoutOrder=order},scroller)
        corner(row,10)
        label(row,string.upper(id).."  "..level.." / 5",18,UDim2.fromOffset(16,10),UDim2.new(1,-205,0,25),C.text,Enum.Font.GothamBold)
        label(row,descriptions[id],phone and 12 or 14,UDim2.fromOffset(16,42),UDim2.new(1,-205,0,24),C.muted)
        local btn=self:_button(row,level>=5 and "MAXED" or "UPGRADE  "..cashText(cost),UDim2.new(1,-180,.5,-22),UDim2.fromOffset(164,44),function()
            if level<5 then self:_call("buy",id,nil) end
        end,level>=5 and nil or "primary")
        if level>=5 then btn.Active=false btn.Selectable=false end
    end
    for _,category in ipairs({"Paint","BoostColor","Interior"}) do
        local titles={Paint="BODY PAINT",BoostColor="ROCKET COLOR",Interior="INTERIOR"}
        heading(titles[category],category=="Interior" and "Choose the cabin finish." or "Make the prototype yours.")
        local catalog=(Config.Cosmetics or {})[category] or fallbackCosmetics[category]
        for _,item in ipairs(catalog or {}) do
            local owned=isOwned(self.profile,category,item.id,item.cost)
            local active=equipped(self.profile,category)==item.id
            order+=1
            local row=make("Frame",{Name=tostring(item.id),Size=UDim2.new(1,0,0,62),BackgroundColor3=active and C.raised or C.panel,BorderSizePixel=0,LayoutOrder=order},scroller)
            corner(row,10)
            if active then stroke(row,C.teal,2) end
            local swatch=make("Frame",{BackgroundColor3=colorValue(item.color),BorderSizePixel=0,Position=UDim2.fromOffset(12,11),Size=UDim2.fromOffset(40,40)},row)
            corner(swatch,8)
            label(row,item.name or tostring(item.id),17,UDim2.fromOffset(66,10),UDim2.new(1,-250,0,40),C.text,Enum.Font.GothamBold)
            self:_button(row,active and "EQUIPPED" or owned and "EQUIP" or cashText(item.cost),UDim2.new(1,-180,0,10),UDim2.fromOffset(164,42),function()
                if not active then self:_call(owned and "equip" or "buy",category,item.id) end
            end,active and "primary" or nil)
        end
    end
    self:_button(panel,"BACK",UDim2.new(0,22,1,-54),UDim2.fromOffset(132,38),function() self:_call("menu") end)
    self:_button(panel,"START CHASE",UDim2.new(1,-222,1,-54),UDim2.fromOffset(200,38),function() self:_call("start",false) end,"primary")
    self:_navigation()
end

function UI:showResult(data)
    self.resultData=data or {}
    self:_clear("Result")
    local d=self.resultData
    local phone=self.phone
    local shade=make("Frame",{BackgroundColor3=C.bg,BackgroundTransparency=.28,Size=UDim2.fromScale(1,1),BorderSizePixel=0},self.content)
    local w,h=phone and 490 or 580,phone and 334 or 470
    local card=make("Frame",{Name="Results",Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromOffset(w,h),BackgroundColor3=C.bg,BorderSizePixel=0},shade)
    corner(card,16) stroke(card,C.line)
    label(card,d.tutorialComplete and "TRAINING COMPLETE" or "PURSUIT ENDED",13,UDim2.fromOffset(28,22),UDim2.new(1,-56,0,22),C.amber,Enum.Font.GothamBold)
    local busted=string.upper(tostring(d.reason or d.endedReason or ""))=="BUSTED"
    label(card,d.tutorialComplete and "READY TO RUN" or busted and "BUSTED" or "NICE GETAWAY",phone and 33 or 43,UDim2.fromOffset(28,phone and 49 or 68),UDim2.new(1,-56,0,62),C.text,Enum.Font.GothamBlack)
    local details=timeText(d.survivalTime or d.time or d.elapsed).." SURVIVED    /    "..distanceText(d.distance)
    label(card,details,phone and 15 or 18,UDim2.fromOffset(28,phone and 114 or 151),UDim2.new(1,-56,0,27),C.muted)
    label(card,"+"..cashText(d.earned or d.cash or d.reward),phone and 35 or 49,UDim2.fromOffset(28,phone and 149 or 198),UDim2.new(1,-56,0,58),C.teal,Enum.Font.GothamBold)
    label(card,"SURVIVAL REWARD",12,UDim2.fromOffset(28,phone and 203 or 256),UDim2.new(1,-56,0,20),C.muted,Enum.Font.GothamBold)
    self:_button(card,"RETRY",UDim2.new(0,28,1,-94),UDim2.new(1,-56,0,42),function() self:_call("start",false) end,"primary")
    self:_button(card,"GARAGE",UDim2.new(0,28,1,-44),UDim2.new(.5,-34,0,32),function() self:_call("garage") end)
    self:_button(card,"MENU",UDim2.new(.5,6,1,-44),UDim2.new(.5,-34,0,32),function() self:_call("menu") end)
    self:_navigation()
end
function UI:showIntro()
    self:_clear("Intro")
    local height=self.phone and 34 or 58
    make("Frame",{Name="TopLetterbox",BackgroundColor3=C.black,BorderSizePixel=0,Size=UDim2.new(1,0,0,height),ZIndex=70},self.content)
    make("Frame",{Name="BottomLetterbox",BackgroundColor3=C.black,BorderSizePixel=0,Position=UDim2.new(0,0,1,-height),Size=UDim2.new(1,0,0,height),ZIndex=70},self.content)
    local skip=self:_button(self.content,"SKIP INTRO",UDim2.new(1,-156,0,height+14),UDim2.fromOffset(138,36),function() self:_call("skip") end)
    skip.ZIndex=73
    self:_navigation()
end
function UI:subtitle(text)
    self.subtitleLabel.Text=text or ""
    self.subtitleLabel.Visible=text~=nil and text~=""
end
function UI:fade(alpha,duration)
    if self.fadeTween then self.fadeTween:Cancel() end
    self.fadeTween=TweenService:Create(self.fadeFrame,TweenInfo.new(duration or .5,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut),{BackgroundTransparency=1-math.clamp(alpha or 0,0,1)})
    self.fadeTween:Play()
    return self.fadeTween
end
function UI:notify(text)
    self.noticeToken=(self.noticeToken or 0)+1
    local token=self.noticeToken
    self.notice.Text=text or ""
    self.notice.Visible=true
    task.delay(3,function() if not self.destroyed and token==self.noticeToken then self.notice.Visible=false end end)
end
function UI:destroy()
    self.destroyed=true
    self:_releaseSteering()
    for _,conn in ipairs(self.connections) do conn:Disconnect() end
    if self.fadeTween then self.fadeTween:Cancel() end
    self.gui:Destroy()
    self.fadeGui:Destroy()
end
return UI
