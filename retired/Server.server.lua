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
local closing=false
local releasing=0
local LOAD_ATTEMPTS=5
local QUEUED_START_SECONDS=30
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

-- Studio testing only: setting the "MockDataStore" attribute on this script before Play
-- swaps in an in-memory store, and "MockFailures" = N makes the next N calls throw, so
-- the load and save retry paths can be exercised without touching real player data.
local function mockStore()
    local data={}
    return {
        UpdateAsync=function(_,key,transform)
            task.wait(script:GetAttribute("MockLatency") or 0.05)
            local failures=script:GetAttribute("MockFailures") or 0
            if failures>0 then
                script:SetAttribute("MockFailures",failures-1)
                error("mock DataStore failure",0)
            end
            local result=transform(copy(data[key]))
            if result~=nil then data[key]=copy(result) end
            script:SetAttribute("MockWrites",(script:GetAttribute("MockWrites") or 0)+(result~=nil and 1 or 0))
            return copy(result)
        end,
    }
end
local dataStore=nil
if not isStudio then
    dataStore=DataStoreService:GetDataStore("RoadsterEscape_v1")
elseif script:GetAttribute("MockDataStore") then
    dataStore=mockStore()
end
local function key(player) return "p_"..player.UserId end
local function waitForBudget(deadline)
    if isStudio then return end
    while DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)<1 and os.clock()<deadline do
        task.wait(0.5)
    end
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
    result.loaded=true
    fire(player,"Profile",result)
    player:SetAttribute("RoadsterCash",session.profile.cash)
    player:SetAttribute("RoadsterBest",session.profile.best)
end
local function notice(player,text) fire(player,"Notice",text) end
local function lockToken(player)
    return game.JobId..":"..tostring(player.UserId)..":"..tostring(os.clock())..":"..tostring(math.random(1,1000000000))
end

-- Loads and session-locks the profile, retrying transient errors and locks still
-- held by a server that is releasing this player. Falls back to a temporary session.
local function loadProfile(player,session)
    session.profile=Config.newProfile()
    session.persistent=false
    if not dataStore then
        session.storageNotice="Studio test: cash and upgrades last for this server session. Published games save automatically."
    else
        local outcome="error"
        for attempt=1,LOAD_ATTEMPTS do
            if player.Parent~=Players then outcome="left" break end
            local acquired,locked=false,false
            waitForBudget(os.clock()+5)
            local success,record=pcall(function()
                return dataStore:UpdateAsync(key(player),function(old)
                    acquired,locked=false,false
                    if type(old)~="table" then old={} end
                    local lock=old.session
                    if type(lock)=="table" and lock.token~=session.token and finite(lock.expires) and lock.expires>os.time() then
                        locked=true
                        return nil
                    end
                    acquired=true
                    return {version=1,profile=sanitize(old.profile or old),session={token=session.token,expires=os.time()+180}}
                end)
            end)
            if success and acquired and type(record)=="table" then
                session.profile=sanitize(record.profile)
                session.persistent=true
                outcome="ok"
                break
            end
            outcome=(success and locked) and "locked" or "error"
            if not success then warn("[RoadsterEscape] Profile load attempt",attempt,"failed for user",player.UserId) end
            if attempt<LOAD_ATTEMPTS then task.wait(outcome=="locked" and 4 or math.min(8,2^attempt)) end
        end
        if outcome=="locked" then
            session.storageNotice="Your save is open on another server. This run is temporary; rejoin later to use your saved garage."
        elseif outcome=="error" then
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

-- Saves with bounded retries. A release save (leaving / shutdown) clears the session
-- lock and retries for longer; a lost lock is never retried because another server
-- now owns the profile. Returns true when the data reached the store.
local function saveProfile(player,session,release,deadline)
    if not session.loaded or not session.persistent or not dataStore then return true end
    deadline=deadline or os.clock()+(release and 30 or 12)
    while session.saving and os.clock()<deadline do task.wait(0.1) end
    session.saving=true
    local attempts=release and 6 or 2
    local saved,lost=false,false
    for attempt=1,attempts do
        local snapshot=copy(session.profile)
        local owned=false
        waitForBudget(deadline)
        local success=pcall(function()
            dataStore:UpdateAsync(key(player),function(old)
                owned=type(old)=="table" and type(old.session)=="table" and old.session.token==session.token
                if not owned then return nil end
                return {version=1,profile=snapshot,session=not release and {token=session.token,expires=os.time()+180} or nil}
            end)
        end)
        if success and owned then saved=true break end
        if success then lost=true break end
        warn("[RoadsterEscape] Save attempt",attempt,"of",attempts,"failed for user",player.UserId)
        local pause=math.min(0.5*2^attempt,8)
        if attempt==attempts or os.clock()+pause>deadline then break end
        task.wait(pause)
    end
    session.saving=false
    if saved then
        session.lastSave=os.clock()
        if release then session.released=true end
    elseif lost then
        session.persistent=false
        session.storageNotice="Your save session changed. Progress from this session is now temporary."
        player:SetAttribute("RoadsterPersistent",false)
        notice(player,session.storageNotice)
    elseif release then
        warn("[RoadsterEscape] Final save failed after retries for user",player.UserId)
    else
        notice(player,"Saving is delayed. The server will retry automatically.")
    end
    return saved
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
    local previousBest=session.profile.best
    session.profile.cash=math.min(1000000000000,session.profile.cash+math.max(0,math.floor(run.cash)))
    session.profile.best=math.max(session.profile.best,math.floor(run.survivalDistance))
    if run.tutorialFinished then session.profile.tutorialDone=true end
    fire(player,"Snapshot",Simulation.snapshot(run))
    fire(player,"Ended",{
        reason=reason or run.endedReason or "BUSTED",cash=run.cash,distance=run.survivalDistance,time=run.survivalTime,
        best=session.profile.best,newBest=session.profile.best>previousBest,nearMisses=run.nearMisses,
        tutorial=run.tutorial and run.survivalTime<1,
    })
    sendProfile(player,session)
    session.run=nil
    player:SetAttribute("RoadsterRunActive",false)
end
local function startRun(player,session,tutorialRequested)
    if session.run then
        -- The client lost track of its run (for example a retried Start): resync it.
        fire(player,"Snapshot",Simulation.snapshot(session.run))
        return
    end
    local tutorial=not session.profile.tutorialDone or tutorialRequested==true
    session.run=Simulation.new(session.profile,tutorial,math.random(1,2147483646))
    session.snapshotTime=0
    player:SetAttribute("RoadsterRunActive",true)
    fire(player,"Snapshot",Simulation.snapshot(session.run))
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
        if not price then notice(player,"Already at maximum."); return end
        if profile.cash<price then notice(player,"Not enough cash yet."); return end
        profile.cash=profile.cash-price
        profile.levels[category]=level+1
        sendProfile(player,session)
        notice(player,string.upper(category).." LEVEL "..tostring(level+1))
        return
    end
    if type(payload.id)~="string" or #payload.id>40 then return end
    local item=Config.findCosmetic(category,payload.id)
    if not item then return end
    if not profile.owned[category][item.id] then
        if equipOnly then notice(player,"Purchase this finish first."); return end
        if profile.cash<item.cost then notice(player,"Not enough cash yet."); return end
        profile.cash=profile.cash-item.cost
        profile.owned[category][item.id]=true
    end
    profile.equipped[category]=item.id
    sendProfile(player,session)
    notice(player,string.upper(item.name).." EQUIPPED")
end
local function release(player,session)
    if session.releasing then return end
    session.releasing=true
    releasing+=1
    session.queuedStart=nil
    if session.run then finishRun(player,session,"CHASE ENDED") end
    saveProfile(player,session,true,os.clock()+(closing and 25 or 40))
    releasing-=1
    if sessions[player]==session then sessions[player]=nil end
end
local function added(player)
    if sessions[player] then return end
    local session={token=lockToken(player),loaded=false,persistent=false,run=nil,tokens=50,tokenTime=os.clock(),lastStart=-10,lastProfile=-10,lastSave=os.clock(),snapshotTime=0}
    sessions[player]=session
    player.CharacterAdded:Connect(function(character) task.spawn(hideCharacter,character) end)
    if player.Character then task.spawn(hideCharacter,player.Character) end
    task.spawn(function()
        loadProfile(player,session)
        if player.Parent~=Players or session.releasing then
            -- Left while loading: release the lock this load may have just taken.
            saveProfile(player,session,true)
            if sessions[player]==session then sessions[player]=nil end
            return
        end
        local queued=session.queuedStart
        session.queuedStart=nil
        if queued and not closing and os.clock()-queued.at<QUEUED_START_SECONDS then
            session.lastStart=os.clock()
            startRun(player,session,queued.tutorial)
        end
    end)
end
Command.OnServerEvent:Connect(function(player,action,payload)
    local session=sessions[player]
    if not session or session.releasing or type(action)~="string" or #action>20 then return end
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
    if action=="Start" then
        if closing then fire(player,"StartFailed",{reason="SERVER RESTARTING"}) return end
        local tutorial=type(payload)=="table" and payload.tutorial==true
        if not session.loaded then
            -- Queue it: the run starts the moment the profile finishes loading.
            session.queuedStart={tutorial=tutorial,at=now}
            return
        end
        if not session.run and now-session.lastStart<1 then return end
        session.lastStart=now
        startRun(player,session,tutorial)
        return
    end
    if not session.loaded or closing then return end
    if action=="Input" then
        if session.run and type(payload)=="table" and finite(payload.steer) then Simulation.input(session.run,math.clamp(payload.steer,-1,1)) end
    elseif action=="Launch" then
        if session.run then
            local ok,kind=Simulation.launch(session.run)
            if ok then
                fire(player,"Event",{type=kind})
                fire(player,"Snapshot",Simulation.snapshot(session.run))
            end
        end
    elseif action=="Roll" then
        if session.run then
            local ok,cash=Simulation.roll(session.run)
            if ok then
                fire(player,"Event",{type="Roll",cash=cash})
                fire(player,"Snapshot",Simulation.snapshot(session.run))
            end
        end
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
                    if event.type~="Ended" and (event.type~="Hit" or run.active) then fire(player,"Event",event) end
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
    if session then release(player,session) end
end)
task.spawn(function()
    while not closing do
        task.wait(45)
        for player,session in pairs(sessions) do
            if not session.releasing then task.spawn(saveProfile,player,session,false) end
        end
    end
end)
game:BindToClose(function()
    closing=true
    for player,session in pairs(sessions) do task.spawn(release,player,session) end
    local deadline=os.clock()+27
    while (next(sessions)~=nil or releasing>0) and os.clock()<deadline do task.wait(0.1) end
end)
-- Studio-only hook so play tests can exercise saving without leaving the game.
if isStudio then
    local hook=Instance.new("BindableFunction")
    hook.Name="RoadsterServerTest"
    hook.OnInvoke=function(action,player,...)
        local session=player and sessions[player]
        if not session then return "no session" end
        if action=="save" then
            local started=os.clock()
            local ok=saveProfile(player,session,...)
            return {ok=ok,seconds=os.clock()-started,persistent=session.persistent,writes=script:GetAttribute("MockWrites")}
        elseif action=="session" then
            return {loaded=session.loaded,persistent=session.persistent,run=session.run~=nil,cash=session.profile and session.profile.cash,queued=session.queuedStart~=nil}
        elseif action=="cash" then
            session.profile.cash=math.max(0,math.floor(tonumber((...)) or 0))
            sendProfile(player,session)
            return session.profile.cash
        end
        return "unknown"
    end
    hook.Parent=script
end
packageFolder:SetAttribute("ServerReady",true)
packageFolder:SetAttribute("SimulationVersion",Config.Version)
print("[RoadsterEscape] Server ready. Authoritative chase, garage, and "..(dataStore and (isStudio and "mock" or "locked profile") or "Studio session").." storage.")
