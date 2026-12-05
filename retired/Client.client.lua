-- Roadster Escape client: state machine, input, chase camera, readiness and the
-- cinematic hand-off. The server owns every rule; this script only renders snapshots.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local package = ReplicatedStorage:WaitForChild("RoadsterEscape")
local Config = require(package:WaitForChild("Config"))
local Visuals = require(package:WaitForChild("Visuals"))
local World = require(package:WaitForChild("World"))
local UI = require(package:WaitForChild("UI"))
local cinematicModule = package:FindFirstChild("Cinematic")
local Cinematic = cinematicModule and require(cinematicModule) or nil
local Command = package:WaitForChild("Command")
local State = package:WaitForChild("State")
local camera = workspace.CurrentCamera

local START_RETRY = 2.5        -- seconds between Start resends while waiting for the first snapshot
local START_TIMEOUT = 20       -- give up this long after the profile is ready
local PROFILE_TIMEOUT = 40     -- give up waiting for a profile that never arrives
local INPUT_KEEPALIVE = 0.25

local legacyPreview = workspace:FindFirstChild("RoadsterPreview")
if legacyPreview then legacyPreview:Destroy() end

local world = World.new(workspace, Visuals, Config)
local engine = Instance.new("Sound")
engine.Name = "RoadsterMotor"
engine.SoundId = "rbxassetid://91466488581733"
engine.Looped = true
engine.Volume = 0
engine.Parent = SoundService
engine:Play()

local mode = "Menu"            -- Menu, Garage, Intro, Starting, Run, Results
local profile = Config.newProfile()
local profileReady = false
local ui
local director = nil
local introSeen = false
local latest, received = nil, 0
local predicted = nil          -- synthetic state rendered until the first snapshot arrives
local shownDistance = 0        -- smoothed render distance
local renderOffset = 0         -- render distance minus server distance, for seamless hand-offs
local shownX = nil
local pending = nil            -- {tutorial, since, nextSend, ready}
local hudTutorial = false
local garageView = "Exterior"
local previewChoice = nil      -- {category, id} while the garage previews a finish
local resultsAt = 0
local CRASH_SECONDS = 3.2      -- longest the crash plays before the results appear
local crashing, crashAt = false, 0
local endData = nil
local lastRender = nil         -- last run render state, the starting pose for a crash
local strayQuitAt = 0
local keyLeft, keyRight, touchAxis, padAxis = false, false, 0, 0
local lastSentAxis, nextInputSend = 0, 0
local camCF, camFov = nil, 60
local shake, dip, fovKick = 0, 0, 0
local lastHeight = 0
local lastLandAt = -10
local renderFlight = nil
local clock = 0

local function send(action, payload) Command:FireServer(action, payload) end
local function optional(fn, ...) if fn then pcall(fn, ...) end end

local function equippedWithPreview()
    local equipped = table.clone(profile.equipped or {})
    if previewChoice then equipped[previewChoice.category] = previewChoice.id end
    return equipped
end
local function refreshCar() Visuals.applyCustomization(world.car, equippedWithPreview(), Config) end

local function clearInputs()
    keyLeft, keyRight, touchAxis, padAxis = false, false, 0, 0
    lastSentAxis = 0
    send("Input", {steer = 0})
end

local function setGarageView(view)
    garageView = view or "Exterior"
    optional(Visuals.setInteriorView, world.car, garageView == "Interior")
    if garageView ~= "Rockets" then Visuals.setFlight(world.car, false, 0) end
end

local function resetCamera() camCF = nil end

local function stopDirector()
    if director then
        local d = director
        director = nil
        optional(d.cancel, d)
    end
end

local function showMenu()
    stopDirector()
    mode = "Menu"
    crashing, lastRender = false, nil
    pending = nil
    latest, predicted = nil, nil
    previewChoice = nil
    clearInputs()
    world:setMode("Menu")
    setGarageView("Exterior")
    refreshCar()
    ui:showMenu(profile)
    ui:setStatus(profileReady and "ready" or "loading")
    resetCamera()
end

local function freshRunState(distance)
    local stats = Config.stats(profile.levels)
    return {
        active = true, distance = distance or 0, x = -5, vx = 0, speed = stats.baseSpeed, hp = Config.MaxHP,
        flight = -1, flightDuration = stats.flightDuration, height = 0, roll = -1, charge = 1, recharge = stats.recharge,
        time = 0, traffic = {}, tunnels = {}, tunnel = 0, tunnelExit = -1, alert = 0, blockEta = -1, tutorialStage = 0, survivalTime = 0, survivalDistance = 0, cash = 0,
        canLaunch = false, canRoll = false, warning = "",
    }
end

local function sendStart()
    if not pending then return end
    pending.nextSend = os.clock() + START_RETRY
    send("Start", {tutorial = pending.tutorial})
end

-- Begins a run. `handoff` is the cinematic's final render state (nil for a plain start).
local function beginRun(tutorial, handoff)
    stopDirector()
    mode = "Starting"
    crashing, lastRender = false, nil
    previewChoice = nil
    refreshCar()
    setGarageView("Exterior")
    clearInputs()
    if not handoff then
        -- After a finished cinematic the world is already in Run mode at the handoff
        -- frame; resetting it there would snap the police and cut the shot.
        world:setMode("Run")
        optional(world.resetRun, world)
    end
    latest = nil
    predicted = freshRunState(handoff and handoff.distance or 0)
    for key, value in pairs(handoff or {}) do predicted[key] = value end
    predicted.traffic = {}
    predicted.tunnels = {}
    predicted.features = {}
    predicted.tunnel = 0
    shownDistance = predicted.distance or 0
    shownX = predicted.x or -5
    renderOffset = 0
    pending = {tutorial = tutorial, since = os.clock(), nextSend = 0, ready = profileReady and os.clock() or nil}
    hudTutorial = tutorial or not profile.tutorialDone
    ui:showHUD(hudTutorial)
    ui:setStatus("starting")
    sendStart()
end

local function failStart(text)
    pending = nil
    ui:fade(1, 0.2)
    task.delay(0.22, function()
        if mode ~= "Starting" then return end
        showMenu()
        ui:setStatus("error", text or "COULDN'T START")
        ui:fade(0, 0.4)
    end)
end

local function playIntro(tutorial)
    if not Cinematic then return false end
    stopDirector()
    mode = "Intro"
    clearInputs()
    local ok, created = pcall(Cinematic.new, {world = world, ui = ui, camera = camera, config = Config, visuals = Visuals})
    if not ok or not created then
        warn("[RoadsterEscape] Cinematic unavailable:", created)
        mode = "Menu"
        introSeen = true -- don't retry a broken intro on every start
        return false
    end
    director = created
    local this = created
    director:play(function(reason)
        if director ~= this then return end -- cancelled or replaced
        director = nil
        introSeen = true
        if reason == "finished" then
            local handoff = nil
            pcall(function() handoff = this:handoff() end)
            beginRun(tutorial, handoff)
            if handoff then camCF = World.chaseCamera(predicted) end
        else
            -- Skipped: the director left the screen black. Set the run up, then reveal it.
            beginRun(tutorial, nil)
            resetCamera()
            ui:fade(0, 0.45)
        end
    end)
    return true
end

local function start(tutorial)
    if mode == "Run" or mode == "Starting" or mode == "Intro" or mode == "Crash" then return end
    tutorial = tutorial == true
    if not introSeen and playIntro(tutorial) then return end
    ui:fade(1, 0.18)
    task.delay(0.2, function()
        if mode == "Starting" or mode == "Run" or mode == "Intro" then return end
        beginRun(tutorial, nil)
        resetCamera()
        ui:fade(0, 0.45)
    end)
end

local function cancelStart()
    if mode == "Intro" then return end
    if mode ~= "Starting" then return end
    pending = nil
    -- If the server already started this run, end it; the stray-run guard also covers races.
    send("Quit")
    ui:fade(1, 0.18)
    task.delay(0.2, function()
        if mode ~= "Starting" then return end
        showMenu()
        ui:fade(0, 0.4)
    end)
end

local skippedDirector = nil
local function skipIntro()
    -- The UI, the skip button and the key bindings can all fire for one press.
    if mode == "Intro" and director and skippedDirector ~= director then
        skippedDirector = director
        optional(director.skip, director)
    end
end

ui = UI.new(player, {
    start = start,
    garage = function()
        if mode == "Run" or mode == "Starting" or mode == "Intro" or mode == "Crash" then return end
        stopDirector()
        mode = "Garage"
        world:setMode("Menu")
        setGarageView("Exterior")
        ui:showGarage(profile)
        resetCamera()
    end,
    menu = function()
        if mode == "Run" or mode == "Starting" or mode == "Intro" or mode == "Crash" then return end
        showMenu()
    end,
    replayIntro = function()
        if mode ~= "Menu" and mode ~= "Garage" and mode ~= "Results" then return end
        if not playIntro(false) then ui:notify("INTRO UNAVAILABLE") end
    end,
    buy = function(category, id) send("Buy", {category = category, id = id}) end,
    equip = function(category, id) send("Equip", {category = category, id = id}) end,
    preview = function(category, id)
        if mode ~= "Garage" then return end
        previewChoice = (category and id) and {category = category, id = id} or nil
        refreshCar()
    end,
    garageView = function(view) if mode == "Garage" then setGarageView(view) end end,
    steer = function(axis) touchAxis = math.clamp(tonumber(axis) or 0, -1, 1) end,
    launch = function() if mode == "Run" then send("Launch") end end,
    roll = function() if mode == "Run" then send("Roll") end end,
    quit = function()
        if mode == "Run" then send("Quit") elseif mode == "Starting" then cancelStart() end
    end,
    skip = skipIntro,
    cancelStart = cancelStart,
})

local function onAction(name, inputState)
    local down = inputState == Enum.UserInputState.Begin
    local up = inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel
    if mode == "Intro" then
        if down and (name == "RoadsterLaunch" or name == "RoadsterSkip") then skipIntro() end
        return Enum.ContextActionResult.Sink
    end
    if name == "RoadsterSteerLeft" then
        if down then keyLeft = true elseif up then keyLeft = false end
    elseif name == "RoadsterSteerRight" then
        if down then keyRight = true elseif up then keyRight = false end
    elseif down and mode == "Run" then
        if name == "RoadsterLaunch" then send("Launch")
        elseif name == "RoadsterRoll" then send("Roll")
        elseif name == "RoadsterLeave" then send("Quit") end
    end
    if mode == "Run" or mode == "Starting" then return Enum.ContextActionResult.Sink end
    return Enum.ContextActionResult.Pass
end
ContextActionService:BindActionAtPriority("RoadsterSteerLeft", onAction, false, 2100, Enum.KeyCode.A, Enum.KeyCode.Left, Enum.KeyCode.DPadLeft)
ContextActionService:BindActionAtPriority("RoadsterSteerRight", onAction, false, 2100, Enum.KeyCode.D, Enum.KeyCode.Right, Enum.KeyCode.DPadRight)
ContextActionService:BindActionAtPriority("RoadsterLaunch", onAction, false, 2100, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
ContextActionService:BindActionAtPriority("RoadsterRoll", onAction, false, 2100, Enum.KeyCode.Q, Enum.KeyCode.ButtonX)
ContextActionService:BindActionAtPriority("RoadsterSkip", onAction, false, 2100, Enum.KeyCode.Return, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonStart)
ContextActionService:BindActionAtPriority("RoadsterLeave", onAction, false, 2100, Enum.KeyCode.ButtonSelect)

UserInputService.InputChanged:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.Thumbstick1 then
        local x = input.Position.X
        padAxis = math.abs(x) > 0.2 and math.clamp((math.abs(x) - 0.2)/0.6, 0, 1)*math.sign(x) or 0
    end
end)
UserInputService.WindowFocusReleased:Connect(clearInputs)
UserInputService.GamepadDisconnected:Connect(function() padAxis = 0; clearInputs() end)

-- Built-in character controls and core clutter are not part of this game.
task.spawn(function()
    local scripts = player:WaitForChild("PlayerScripts", 10)
    local module = scripts and scripts:WaitForChild("PlayerModule", 5)
    if module then pcall(function() require(module):GetControls():Disable() end) end
end)
task.spawn(function()
    for _ = 1, 20 do
        local touch = player.PlayerGui:FindFirstChild("TouchGui")
        if touch then touch.Enabled = false break end
        task.wait(0.5)
    end
end)
for _, coreType in ipairs({Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu}) do
    pcall(function() StarterGui:SetCoreGuiEnabled(coreType, false) end)
end
player.CharacterAdded:Connect(function(char)
    for _, v in ipairs(char:GetDescendants()) do if v:IsA("BasePart") then v.LocalTransparencyModifier = 1 end end
end)

local function showResults()
    mode = "Results"
    resultsAt = clock
    if type(endData) == "table" and endData.newBest then ui:event({type = "NewBest"}) end
    ui:showResult(endData)
    ui:fade(0, 0.2)
end

local function onEvent(event)
    if type(event) ~= "table" then return end
    ui:event(event)
    local kind = event.type
    if kind == "Hit" then
        shake = math.max(shake, 1)
        optional(world.effect, world, "Hit", event)
    elseif kind == "Launch" then
        fovKick = 5
        optional(world.effect, world, "Launch", event)
    elseif kind == "NearMiss" or kind == "Roll" then
        optional(world.effect, world, kind, event)
    end
end

State.OnClientEvent:Connect(function(kind, data)
    if kind == "Profile" then
        if type(data) ~= "table" then return end
        profile = data
        local wasReady = profileReady
        profileReady = data.loaded ~= false
        ui:setProfile(profile)
        refreshCar()
        if mode == "Garage" then ui:showGarage(profile)
        elseif mode == "Menu" then ui:showMenu(profile); ui:setStatus(profileReady and "ready" or "loading") end
        if pending and not pending.ready and profileReady then
            pending.ready = os.clock()
            if not wasReady then sendStart() end
        end
    elseif kind == "Snapshot" then
        if type(data) ~= "table" then return end
        if mode == "Starting" and data.active and pending then
            -- First snapshot of the run: continue from what is on screen without a cut.
            pending = nil
            renderOffset = shownDistance - (data.distance or 0)
            latest, received = data, os.clock()
            predicted = nil
            mode = "Run"
            GuiService.SelectedObject = nil
            ui:setStatus("ready")
            local tutorialRun = (data.tutorialStage or 0) > 0
            if tutorialRun ~= hudTutorial then hudTutorial = tutorialRun; ui:showHUD(tutorialRun) end
        elseif mode == "Run" then
            latest, received = data, os.clock()
        elseif data.active and mode ~= "Results" and os.clock() > strayQuitAt then
            -- A run we no longer want (cancelled start, race with a retry): end it.
            strayQuitAt = os.clock() + 1
            send("Quit")
        end
    elseif kind == "Event" then
        if mode == "Run" then onEvent(data) end
    elseif kind == "Ended" then
        if mode ~= "Run" and mode ~= "Starting" then return end
        pending = nil
        clearInputs()
        endData = data
        local busted = type(data) == "table" and string.upper(tostring(data.reason or "")) == "BUSTED"
        crashing = false
        if busted and lastRender and world.startCrash then
            -- The final hit: play the crash with the camera following the car, then results.
            crashing = pcall(world.startCrash, world, lastRender)
        end
        if crashing then
            mode = "Crash"
            crashAt = clock
        else
            showResults()
        end
    elseif kind == "StartFailed" then
        if mode == "Starting" then failStart(type(data) == "table" and data.reason or nil) end
    elseif kind == "Notice" then
        ui:notify(tostring(data))
    end
end)

-- Render state for this frame: the latest snapshot extrapolated by its age, with a
-- smoothed distance so snapshot corrections never make the road or traffic stutter.
local function runState(dt)
    if predicted then
        predicted.distance += predicted.speed*dt
        predicted.time = (predicted.time or 0) + dt
        shownDistance = predicted.distance
        local s = table.clone(predicted)
        s.distance = shownDistance
        return s
    end
    if not latest then return nil end
    local s = table.clone(latest)
    local lag = mode == "Run" and math.min(os.clock() - received, 0.25) or 0
    local target = latest.distance + latest.speed*lag + renderOffset
    shownDistance += (latest.speed or 0)*(mode == "Run" and dt or 0)
    shownDistance += (target - shownDistance)*(1 - math.exp(-8*dt))
    if math.abs(target - shownDistance) > 60 then shownDistance = target end
    s.distance = shownDistance
    local correction = shownDistance - target
    s.traffic = {}
    for i, v in ipairs(latest.traffic or {}) do
        local c = table.clone(v)
        c.s = v.s + v.speed*lag + renderOffset + correction
        s.traffic[i] = c
    end
    if latest.flight >= 0 then
        -- Never step backwards within a flight: a fresh snapshot slightly behind the
        -- extrapolation would otherwise lift the car again right at touchdown.
        local flight = latest.flight + lag
        if renderFlight and flight < renderFlight and renderFlight - flight < 0.5 then flight = renderFlight end
        renderFlight = flight
        s.flight = flight
        local duration = s.flightDuration or Config.BaseFlightDuration
        s.height = flight < duration and math.sin(math.pi*flight/duration)*Config.FlightHeight or 0
    else
        renderFlight = nil
    end
    if latest.roll >= 0 then
        s.roll = latest.roll + lag
        if s.roll >= Config.RollDuration then s.roll = -1 end
    end
    s.tunnels = {}
    for i, t in ipairs(latest.tunnels or {}) do
        s.tunnels[i] = {s0 = t.s0 + renderOffset + correction, s1 = t.s1 + renderOffset + correction}
    end
    s.features = {}
    for i, f in ipairs(latest.features or {}) do
        s.features[i] = {kind = f.kind, s0 = f.s0 + renderOffset + correction, s1 = f.s1 + renderOffset + correction}
    end
    -- Inside a wall-ride tunnel x wraps around the cross-section, so smooth the short way round.
    local inTunnel = (latest.tunnel or 0) > 0
    local targetX = latest.x + (latest.vx or 0)*lag
    targetX = inTunnel and Config.wrapLateral(targetX) or math.clamp(targetX, -Config.MaxX, Config.MaxX)
    shownX = shownX or targetX
    local step = (inTunnel and Config.wrapLateral(targetX - shownX) or (targetX - shownX))*(1 - math.exp(-20*dt))
    shownX = inTunnel and Config.wrapLateral(shownX + step) or shownX + step
    s.x = shownX
    s.time = (latest.time or 0) + lag
    return s
end

local function applyCamera(target, fov, dt, rate)
    camCF = camCF and camCF:Lerp(target, 1 - math.exp(-(rate or 10)*dt)) or target
    camFov = camFov + (fov - camFov)*(1 - math.exp(-6*dt))
    local cf = camCF
    if shake > 0.01 or dip > 0.01 then
        local n = clock*28
        local amount = shake*shake
        cf = cf*CFrame.new(math.noise(n, 1.3)*0.5*amount, math.noise(n, 5.7)*0.35*amount - dip, 0)
            *CFrame.Angles(math.noise(n, 9.1)*0.02*amount, 0, math.noise(n, 3.3)*0.03*amount)
    end
    shake *= math.exp(-4*dt)
    dip *= math.exp(-7*dt)
    fovKick *= math.exp(-3*dt)
    camera.CFrame = cf
    camera.FieldOfView = math.clamp(camFov + fovKick, 40, 100)
end

RunService.RenderStepped:Connect(function(dt)
    clock += dt
    camera.CameraType = Enum.CameraType.Scriptable
    if mode == "Menu" or mode == "Garage" then
        world:updateMenu(dt)
        if mode == "Garage" and garageView == "Rockets" then
            Visuals.setFlight(world.car, true, 0)
            optional(Visuals.animate, world.car, dt, {speed = 0, steer = 0, thrust = 0.85, time = clock, height = 0})
        end
        local view = mode == "Menu" and "Menu" or garageView
        local target, fov = world:garageCamera(view, clock)
        applyCamera(target, fov or 50, dt, 4)
    elseif mode == "Crash" or (mode == "Results" and crashing) then
        -- The World tumbles the car and returns a camera that follows it.
        local ok, target, fov, done = pcall(world.updateCrash, world, dt)
        if ok and typeof(target) == "CFrame" then applyCamera(target, fov or 60, dt, 7) end
        if mode == "Crash" and (not ok or done or clock - crashAt > CRASH_SECONDS) then
            if not ok then warn("[RoadsterEscape] crash animation failed:", target) end
            showResults()
        end
    elseif mode == "Starting" or mode == "Run" or mode == "Results" then
        local s = runState(dt)
        if s then
            if mode == "Results" then
                s.flight, s.height, s.roll = -1, 0, -1
                s.speed = math.max(0, (s.speed or 0)*math.exp(-(clock - resultsAt)*1.5))
            end
            world:render(s, dt)
            if mode == "Run" then lastRender = s end
            -- Touchdown: one landing effect per real drop to the road (launches come from
            -- the server's Launch event, so height jitter can never fake a second boost).
            local height = s.height or 0
            if lastHeight > 0.5 and height <= 0.01 and clock - lastLandAt > 0.6 then
                lastLandAt = clock
                dip = 0.9
                shake = math.max(shake, 0.35)
                optional(world.effect, world, "Land", s)
            end
            lastHeight = height
            local target, fov = World.chaseCamera(s)
            if mode == "Results" then
                -- Slow drift up and around the stopped car while the results show.
                local age = clock - resultsAt
                target = target*CFrame.new(math.sin(age*0.25)*6, 2 + math.min(age, 3), -math.min(age, 3)*2)
            end
            applyCamera(target, fov or 70, dt, mode == "Results" and 2 or 12)
            if mode == "Run" or mode == "Starting" then ui:update(s) end
        end
        if mode == "Starting" and pending then
            local now = os.clock()
            if now >= pending.nextSend then sendStart() end
            local waited = pending.ready and (now - pending.ready) or 0
            if (pending.ready and waited > START_TIMEOUT) or now - pending.since > PROFILE_TIMEOUT then
                failStart("COULDN'T START")
            end
        end
    end
    -- Steering input: sent on change, plus a keepalive so a dropped packet self-heals.
    if mode == "Run" then
        local axis = touchAxis ~= 0 and touchAxis or ((keyRight and 1 or 0) - (keyLeft and 1 or 0))
        if axis == 0 then axis = padAxis end
        local now = os.clock()
        if math.abs(axis - lastSentAxis) > 0.05 or now >= nextInputSend then
            lastSentAxis = axis
            nextInputSend = now + INPUT_KEEPALIVE
            send("Input", {steer = axis})
        end
    end
    local driving = mode == "Run" or mode == "Starting" or (mode == "Intro" and world.mode == "Run")
    local speed = (latest and latest.speed) or (predicted and predicted.speed) or Config.BaseSpeed
    engine.Volume += ((driving and 0.22 or 0) - engine.Volume)*math.min(1, dt*5)
    engine.PlaybackSpeed = 0.75 + speed/200
    player:SetAttribute("RoadsterClientMode", mode)
    if latest then
        player:SetAttribute("RoadsterDistance", math.floor(latest.distance))
        player:SetAttribute("RoadsterHeight", latest.height)
        player:SetAttribute("RoadsterTutorialStage", latest.tutorialStage)
    end
end)

-- Studio-only test hook so play tests can drive the client without clicking.
if RunService:IsStudio() then
    local hook = Instance.new("BindableFunction")
    hook.Name = "RoadsterClientTest"
    hook.OnInvoke = function(action, ...)
        if action == "state" then
            return {mode = mode, profileReady = profileReady, introSeen = introSeen, directing = director ~= nil,
                pending = pending ~= nil, garageView = garageView, world = world.mode, meshMode = Visuals.meshMode and Visuals.meshMode() or "?"}
        elseif action == "start" then start(...)
        elseif action == "markIntroSeen" then introSeen = true
        elseif action == "skip" then skipIntro()
        elseif action == "garage" then ui.callbacks.garage()
        elseif action == "menu" then ui.callbacks.menu()
        elseif action == "view" then ui.callbacks.garageView(...)
        elseif action == "preview" then ui.callbacks.preview(...)
        elseif action == "replay" then ui.callbacks.replayIntro()
        elseif action == "cancel" then cancelStart()
        elseif action == "send" then send(...)
        end
        return true
    end
    hook.Parent = player
end

showMenu()
send("Profile")
task.spawn(function()
    for _ = 1, 10 do
        task.wait(3)
        if profileReady then break end
        send("Profile")
    end
end)
