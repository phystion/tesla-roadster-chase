-- Roadster Escape server. All cash, purchases, traffic, and collisions originate here.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local DataStoreService=game:GetService("DataStoreService")
local packageFolder=ReplicatedStorage:WaitForChild("RoadsterEscape")
local Config=require(packageFolder:WaitForChild("Config"))
local Simulation=require(packageFolder:WaitForChild("Simulation"))
local function remote(name)
    local existing=packageFolder:FindFirstChild(name)
    if existing and not existing:IsA("RemoteEvent") then existing:Destroy(); existing=nil end
    if not existing then existing=Instance.new("RemoteEvent"); existing.Name=name; existing.Parent=packageFolder end
    return existing
end
local Command=remote("Command")
local State=remote("State")
local sessions={}
local isStudio=RunService:IsStudio()
local dataStore=not isStudio and DataStoreService:GetDataStore("RoadsterEscape_v1") or nil
local closing=false
local function finite(n) return type(n)=="number" and n==n and n>-math.huge and n<math.huge end
local function integer(n,low,high)
    if not finite(n) then return low end
    return math.clamp(math.floor(n),low,high)
end
local function copy(value)
    if type(value)~="table" then return value end
    local result={}
    for key,item in pairs(value) do result[key]=copy(item) end
    return result
end
local function sanitize(raw)
    local profile=Config.newProfile()
    if type(raw)~="table" then return profile end
    profile.cash=integer(raw.cash,0,1000000000000)
    profile.best=integer(raw.best,0,1000000000000)
    profile.tutorialDone=raw.tutorialDone==true
    if type(raw.levels)=="table" then
        for category,prices in pairs(Config.UpgradePrices) do profile.levels[category]=integer(raw.levels[category],0,#prices) end
    end
    for category,catalog in pairs(Config.Cosmetics) do
        if type(raw.owned)=="table" and type(raw.owned[category])=="table" then
            for _,item in ipairs(catalog) do
                if raw.owned[category][item.id]==true then profile.owned[category][item.id]=true end
            end
        end
        if type(raw.equipped)=="table" and type(raw.equipped[category])=="string" and profile.owned[category][raw.equipped[category]] then
            profile.equipped[category]=raw.equipped[category]
        end
    end
    return profile
end
local function fire(player,kind,payload)
    if player.Parent==Players then State:FireClient(player,kind,payload) end
end
local function sendProfile(player,session)
    local result=copy(session.profile)
    result.saveStatus=session.persistent and "Saved online" or "Session only"
    result.persistence=session.persistent
    fire(player,"Profile",result)
    player:SetAttribute("RoadsterCash",session.profile.cash)
    player:SetAttribute("RoadsterBest",session.profile.best)
end
local function notice(player,text) fire(player,"Notice",text) end
local function lockToken(player)
    return game.JobId..":"..tostring(player.UserId)..":"..tostring(os.clock())..":"..tostring(math.random(1,1000000000))
end
local function loadProfile(player,session)
    session.profile=Config.newProfile()
    session.persistent=false
    if isStudio then
        session.storageNotice="Studio test: cash and upgrades last for this server session. Published games save automatically."
    else
        local acquired=false
        local success,record=pcall(function()
            return dataStore:UpdateAsync("p_"..player.UserId,function(old)
                if type(old)~="table" then old={} end
                local lock=old.session
                if type(lock)=="table" and lock.token~=session.token and finite(lock.expires) and lock.expires>os.time() then return nil end
                acquired=true
                return {version=1,profile=sanitize(old.profile or old),session={token=session.token,expires=os.time()+180}}
            end)
        end)
        if success and acquired and type(record)=="table" then
            session.profile=sanitize(record.profile)
            session.persistent=true
        elseif success then
            session.storageNotice="Your save is open on another server. This run is a temporary session; rejoin later to use your saved garage."
        else
            session.storageNotice="Online saving is unavailable. You can play, but cash and upgrades are temporary in this session."
            warn("[RoadsterEscape] Profile load unavailable for user",player.UserId)
        end
    end
    session.loaded=true
    player:SetAttribute("RoadsterProfileLoaded",true)
    player:SetAttribute("RoadsterPersistent",session.persistent)
    sendProfile(player,session)
    if session.wantsProfile and session.storageNotice then notice(player,session.storageNotice) end
end
local function saveProfile(player,session,release)
    if not session.loaded or not session.persistent then return end
    if session.saving then
        if not release then return end
        local deadline=os.clock()+8
        repeat task.wait(0.1) until not session.saving or os.clock()>deadline
        if session.saving then return end
    end
    session.saving=true
    local snapshot=copy(session.profile)
    local owned=false
    local success=pcall(function()
        dataStore:UpdateAsync("p_"..player.UserId,function(old)
            owned=type(old)=="table" and type(old.session)=="table" and old.session.token==session.token
            if not owned then return nil end
            return {version=1,profile=snapshot,session=not release and {token=session.token,expires=os.time()+180} or nil}
        end)
    end)
    session.saving=false
    if success and owned then
        session.lastSave=os.clock()
    elseif success then
        session.persistent=false
        session.storageNotice="Your save session changed. Progress from this session is now temporary."
        player:SetAttribute("RoadsterPersistent",false)
        notice(player,session.storageNotice)
    else
        warn("[RoadsterEscape] Save retry pending for user",player.UserId)
        if not release then notice(player,"Saving is delayed. The server will retry automatically.") end
    end
end
local function hideCharacter(character)
    local function hide(instance)
        if instance:IsA("BasePart") then
            instance.Transparency=1
            instance.CanCollide=false
            instance.CanTouch=false
            instance.CastShadow=false
        elseif instance:IsA("Decal") or instance:IsA("Texture") then instance.Transparency=1 end
    end
    for _,instance in ipairs(character:GetDescendants()) do hide(instance) end
    character.DescendantAdded:Connect(hide)
    local humanoid=character:WaitForChild("Humanoid",5)
    if humanoid then
        humanoid.WalkSpeed=0; humanoid.JumpPower=0; humanoid.JumpHeight=0
        humanoid.AutoRotate=false; humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
    end
    local root=character:WaitForChild("HumanoidRootPart",5)
    if root then root.Anchored=true; character:PivotTo(CFrame.new(0,10000,0)) end
end
local function finishRun(player,session,reason)
    local run=session.run
    if not run or session.settledRun==run then return end
    Simulation.stop(run,reason)
    session.settledRun=run
    session.profile.cash=math.min(1000000000000,session.profile.cash+math.max(0,math.floor(run.cash)))
    session.profile.best=math.max(session.profile.best,math.floor(run.survivalDistance))
    if run.tutorialFinished then session.profile.tutorialDone=true end
    fire(player,"Snapshot",Simulation.snapshot(run))
    fire(player,"Ended",{reason=reason or run.endedReason or "BUSTED",cash=run.cash,distance=run.survivalDistance,time=run.survivalTime,best=session.profile.best})
    sendProfile(player,session)
    session.run=nil
    player:SetAttribute("RoadsterRunActive",false)
end
local function purchase(player,session,payload,equipOnly)
    if type(payload)~="table" or type(payload.category)~="string" then return end
    if session.run then notice(player,"Visit the garage between chases."); return end
    local category=payload.category
    local profile=session.profile
    local prices=Config.UpgradePrices[category]
    if prices and not equipOnly then
        local level=profile.levels[category]
        local price=prices[level+1]
        if not price then notice(player,"This upgrade is already at maximum."); return end
        if profile.cash<price then notice(player,"Survive a little longer to earn more cash."); return end
        profile.cash=profile.cash-price
        profile.levels[category]=level+1
        sendProfile(player,session)
        notice(player,category.." upgraded to level "..tostring(level+1)..".")
        return
    end
    if type(payload.id)~="string" or #payload.id>40 then return end
    local item=Config.findCosmetic(category,payload.id)
    if not item then return end
    if not profile.owned[category][item.id] then
        if equipOnly then notice(player,"Purchase this finish first."); return end
        if profile.cash<item.cost then notice(player,"Not enough cash for this finish yet."); return end
        profile.cash=profile.cash-item.cost
        profile.owned[category][item.id]=true
    end
    profile.equipped[category]=item.id
    sendProfile(player,session)
    notice(player,item.name.." equipped.")
end
local function added(player)
    if sessions[player] then return end
    local session={token=lockToken(player),loaded=false,persistent=false,run=nil,tokens=50,tokenTime=os.clock(),lastStart=-10,lastProfile=-10,lastSave=os.clock(),snapshotTime=0}
    sessions[player]=session
    player.CharacterAdded:Connect(function(character) task.spawn(hideCharacter,character) end)
    if player.Character then task.spawn(hideCharacter,player.Character) end
    task.spawn(function()
        loadProfile(player,session)
        if player.Parent~=Players then saveProfile(player,session,true); sessions[player]=nil end
    end)
end
Command.OnServerEvent:Connect(function(player,action,payload)
    local session=sessions[player]
    if not session or type(action)~="string" or #action>20 then return end
    local now=os.clock()
    session.tokens=math.min(50,session.tokens+(now-session.tokenTime)*40)
    session.tokenTime=now
    if session.tokens<1 then return end
    session.tokens=session.tokens-1
    if action=="Profile" then
        if now-session.lastProfile<0.5 then return end
        session.lastProfile=now
        if not session.loaded then session.wantsProfile=true; return end
        sendProfile(player,session)
        if session.storageNotice then notice(player,session.storageNotice) end
        return
    end
    if not session.loaded or closing then return end
    if action=="Start" then
        if session.run or now-session.lastStart<1 then return end
        session.lastStart=now
        local tutorial=not session.profile.tutorialDone or (type(payload)=="table" and payload.tutorial==true)
        session.run=Simulation.new(session.profile,tutorial,math.random(1,2147483646))
        session.snapshotTime=0
        player:SetAttribute("RoadsterRunActive",true)
        fire(player,"Snapshot",Simulation.snapshot(session.run))
    elseif action=="Input" then
        if session.run and type(payload)=="table" and finite(payload.steer) then Simulation.input(session.run,math.clamp(payload.steer,-1,1)) end
    elseif action=="Launch" then
        if session.run then Simulation.launch(session.run) end
    elseif action=="Roll" then
        if session.run then Simulation.roll(session.run) end
    elseif action=="Quit" then
        if session.run then finishRun(player,session,"CHASE ENDED") end
    elseif action=="Buy" then purchase(player,session,payload,false)
    elseif action=="Equip" then purchase(player,session,payload,true) end
end)
local accumulator=0
RunService.Heartbeat:Connect(function(dt)
    accumulator=math.min(accumulator+dt,0.25)
    while accumulator>=1/30 do
        accumulator=accumulator-1/30
        for player,session in pairs(sessions) do
            local run=session.run
            if run and run.active then
                local events=Simulation.step(run,1/30)
                if run.tutorialFinished and not session.profile.tutorialDone then session.profile.tutorialDone=true end
                for _,event in ipairs(events) do
                    if event.type=="Hit" and run.active then notice(player,"COLLISION · "..tostring(run.hp).." integrity remaining")
                    elseif event.type=="NearMiss" then notice(player,"NEAR MISS +$"..tostring(Config.NearMissCash)) end
                end
                if not run.active then
                    finishRun(player,session,run.endedReason)
                else
                    session.snapshotTime=session.snapshotTime+1/30
                    if session.snapshotTime>=Config.SnapshotInterval then
                        session.snapshotTime=session.snapshotTime-Config.SnapshotInterval
                        fire(player,"Snapshot",Simulation.snapshot(run))
                    end
                end
            end
        end
    end
end)
Players.PlayerAdded:Connect(added)
for _,player in ipairs(Players:GetPlayers()) do added(player) end
Players.PlayerRemoving:Connect(function(player)
    local session=sessions[player]
    if not session then return end
    if session.run then finishRun(player,session,"CHASE ENDED") end
    saveProfile(player,session,true)
    sessions[player]=nil
end)
task.spawn(function()
    while not closing do
        task.wait(45)
        for player,session in pairs(sessions) do task.spawn(saveProfile,player,session,false) end
    end
end)
game:BindToClose(function()
    closing=true
    local remaining=0
    for player,session in pairs(sessions) do
        if session.run then finishRun(player,session,"CHASE ENDED") end
        remaining=remaining+1
        task.spawn(function() saveProfile(player,session,true); remaining=remaining-1 end)
    end
    local deadline=os.clock()+25
    while remaining>0 and os.clock()<deadline do task.wait(0.1) end
end)
packageFolder:SetAttribute("ServerReady",true)
packageFolder:SetAttribute("SimulationVersion",Config.Version)
print("[RoadsterEscape] Server ready. Authoritative chase, garage, and "..(isStudio and "Studio session storage." or "locked profile persistence."))
