-- Deterministic, server-authoritative arcade chassis and endless traffic.
-- This module touches no Instances/services; the client only renders snapshots.
--
-- Fairness guarantees (tuning lives in Config.Traffic / Config.Roadblock):
--  * Every ordinary car and every roadblock shares Config.TrafficSpeed, so rows keep
--    their spacing and can never drift together into a full-width wall.
--  * Each new row is generated against the previous one: from every free lane of the
--    previous row, a free lane of the new row is reachable with the player's actual
--    steering speed in the time between the two rows.
--  * A roadblock only arrives when the player can answer it: it holds back while the
--    rockets recharge, while a flight that would not clear it is still in the air, and
--    while ordinary traffic is still ahead of the player.
--  * A launch pressed too early for an approaching roadblock is armed instead of
--    wasted and fires itself in the middle of the launch window.
--  * Wall-ride tunnels: inside one, x wraps around the tunnel cross-section (see
--    Config.Tunnel). Traffic stays on the floor. Near the exit the car is steered
--    back to a floor lane, and no traffic is ever met in that stretch or just after it.
local Config = require(script.Parent.Config)
local Simulation = {}

local Lanes = Config.Lanes
local Traffic = Config.Traffic
local Roadblock = Config.Roadblock
local Tunnel = Config.Tunnel
local Features = Config.Features
local LANES = #Lanes
local wrap = Config.wrapLateral
local HALF_LENGTH = Config.HitHalfLength
local HALF_WIDTH = Config.HitHalfWidth

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function random(state, low, high)
    state.rng = (state.rng * 16807) % 2147483647
    local n = (state.rng - 1) / 2147483646
    if low then return math.floor(low + n * (high-low+1)) end
    return n
end
local function ramp(state, from, to, seconds)
    return from + (to-from)*clamp(state.survivalTime/seconds, 0, 1)
end

function Simulation.new(profile, tutorial, seed)
    local stats = Config.stats(profile and profile.levels)
    return {
        active=true, time=0, distance=0, x=-5, vx=0, steer=0,
        speed=stats.baseSpeed, hp=Config.MaxHP, stats=stats,
        flight=-1, flightDuration=stats.flightDuration,
        height=0, roll=-1, rolled=false, charge=1, recharge=stats.recharge, armed=false,
        cash=0, survivalTime=0, survivalDistance=0, bonusCash=0, nearMisses=0, invulnerable=0, traffic={},
        tutorial=tutorial==true, tutorialStage=tutorial and 1 or 0, tutorialFinished=false, tutorialHold=0,
        warning="", alert=0, blockEta=-1, launchEarliest=0, launchLatest=0,
        spawnTimer=tutorial and 4 or 1, blockTimer=Roadblock.first, block=nil, lastRow=nil,
        feature=nil, nextFeature=nil, featureCycle=0, tunnelState=0,
        nextId=0, rng=math.max(1, math.floor(seed or 12345)%2147483647), endedReason=nil,
    }
end

function Simulation.input(state, steer)
    if state.active then state.steer=clamp(steer,-1,1) end
end

-- Closure speed against traffic; never below 1 so divisions stay finite.
local function closure(state)
    return math.max(1, state.speed - Config.TrafficSpeed)
end

-- True while an ordinary car is still in front of (or alongside) the player.
local function trafficAhead(state)
    for _, car in ipairs(state.traffic) do
        if car.kind ~= "Roadblock" and car.s - state.distance > -HALF_LENGTH then return true end
    end
    return false
end

local function ignite(state)
    state.charge=0
    state.flight=0
    state.height=0
    state.roll=-1
    state.rolled=false
    state.armed=false
    if state.tutorialStage==3 then state.tutorialStage=4 end
end

-- Returns ok, kind ("Launch" or "Armed").
function Simulation.launch(state)
    if not state.active or state.flight >= 0 or state.armed or state.charge < 0.999 then return false end
    local block = state.block
    if block and not trafficAhead(state) then
        local _, latest = Config.launchWindow(state.flightDuration, closure(state))
        if (block.s - state.distance)/closure(state) > latest then
            state.armed=true
            return true, "Armed"
        end
    end
    ignite(state)
    return true, "Launch"
end

-- Returns ok, cash awarded for the roll.
function Simulation.roll(state)
    if not state.active or state.flight < 0 or state.rolled then return false end
    if state.flight > state.flightDuration-Config.RollDuration then return false end
    state.roll=0
    state.rolled=true
    local cash = 0
    if state.tutorialStage==0 then
        cash = Config.RollCash
        state.bonusCash=state.bonusCash+cash
    end
    if state.tutorialStage==4 then
        state.tutorialStage=5
        state.tutorialFinished=true
        state.tutorialHold=3
        state.spawnTimer=4
    end
    return true, cash
end

function Simulation.stop(state, reason)
    if not state.active then return false end
    state.active=false
    state.armed=false
    state.endedReason=reason or "BUSTED"
    return true
end

-- The road feature the car is inside right now, if any.
local function currentFeature(state)
    local f = state.feature
    if f and state.distance >= f.s0 and state.distance < f.s1 then return f end
    return nil
end

-- Wall-ride state: 0 none, 1 inside a Tunnel or HalfPipe, 2 inside its exit stretch.
local function wallStatus(state)
    local f = currentFeature(state)
    if not f or not Features[f.kind].wallRide then return 0 end
    if state.distance >= f.s1 - state.speed*Tunnel.exitSeconds then return 2 end
    return 1
end

-- True when traffic placed `relative` studs ahead would be met somewhere unfair: in a
-- wall-ride exit stretch (the car may still be coming down a wall), anywhere on a loop,
-- or just after either.
local function meetsBlocked(state, relative)
    local f = state.feature
    if not f then return false end
    local meet = state.distance + relative*state.speed/closure(state)
    local after = f.s1 + state.speed*Tunnel.afterSeconds
    if f.kind == "Loop" then return meet >= f.s0 - 80 and meet <= after end
    return meet >= f.s1 - state.speed*Tunnel.exitSeconds - 60 and meet <= after
end

-- One feature at a time, rotating Tunnel, Loop, HalfPipe with open road between.
-- Scheduled at least 1800 studs ahead so the client knows it before drawing that road.
local function scheduleFeatures(state)
    local f = state.feature
    if f and state.distance > f.s1 + 300 then
        state.nextFeature = f.s1 + random(state, Features.gapMin, Features.gapMax)
        state.feature = nil
    end
    if not state.feature then
        state.nextFeature = state.nextFeature or state.distance + Features.first
        state.featureCycle += 1
        local kind = Features.rotation[(state.featureCycle-1) % #Features.rotation + 1]
        local s0 = math.max(state.nextFeature, state.distance + 1800)
        state.feature = {kind=kind, s0=s0, s1=s0+Features[kind].length}
    end
end

local function addCar(state, lane, s, kind)
    state.nextId=state.nextId+1
    local car = {
        id=state.nextId, s=s, x=Lanes[lane], speed=Config.TrafficSpeed, kind=kind,
        colorIndex=random(state,1,#Config.TrafficColors), passed=false, hit=false,
    }
    table.insert(state.traffic, car)
    return car
end

-- Lateral distance the player can still cover between leaving the previous row and
-- reaching a new row `spacing` studs behind it (both rows move at TrafficSpeed).
local function reachBetween(state, spacing)
    -- Assume the player will be a little faster by then: less time is the safe side.
    local target = math.min(state.stats.topSpeed, state.stats.baseSpeed + state.survivalTime*0.25)
    local closing = math.max(1, math.max(state.speed, target) + 2 - Config.TrafficSpeed)
    local seconds = (spacing - 2*HALF_LENGTH - 2*Traffic.jitter)/closing - Traffic.reaction
    return math.max(0, seconds)*state.stats.lateralSpeed
end

local function spawnRow(state)
    if meetsBlocked(state, Traffic.ahead) then
        state.lastRow = nil -- the car may come down anywhere on the floor after a feature
        return false
    end
    local s = state.distance + Traffic.ahead
    local density = ramp(state, Traffic.densityStart, Traffic.densityMax, Traffic.densityRamp)
    local gap = random(state,1,LANES)
    local occupied = {}
    for lane=1,LANES do occupied[lane] = lane~=gap and random(state)<density end
    local previous = state.lastRow
    if previous then
        local reach = reachBetween(state, s - previous.s)
        for from=1,LANES do
            if previous.free[from] then
                local reachable = false
                for to=1,LANES do
                    if not occupied[to] and math.abs(Lanes[to]-Lanes[from]) <= reach then reachable=true break end
                end
                if not reachable then
                    -- Open the occupied lane closest to this escape route.
                    local best, bestDistance = nil, math.huge
                    for to=1,LANES do
                        local d = math.abs(Lanes[to]-Lanes[from])
                        if occupied[to] and d < bestDistance then best, bestDistance = to, d end
                    end
                    if best then occupied[best]=false end
                end
            end
        end
    end
    local free = {}
    for lane=1,LANES do
        free[lane] = not occupied[lane]
        if occupied[lane] then
            local variety=random(state)
            local kind = variety<0.22 and "Van" or variety<0.4 and "Sports" or "Sedan"
            addCar(state, lane, s + random(state,-Traffic.jitter,Traffic.jitter), kind)
        end
    end
    state.lastRow = {s=s, free=free}
end

local function spawnRoadblock(state, events)
    local closing = closure(state)
    local _, latest = Config.launchWindow(state.flightDuration, closing)
    local ahead = math.max(Roadblock.minAhead, closing*(latest + Roadblock.lead))
    for _, car in ipairs(state.traffic) do
        if car.kind ~= "Roadblock" then ahead = math.max(ahead, car.s - state.distance + 60) end
    end
    if meetsBlocked(state, ahead) then return false end
    local s = state.distance + ahead
    for lane=1,LANES do addCar(state, lane, s, "Roadblock") end
    state.block = {s=s, holding=false}
    state.lastRow = nil
    state.blockTimer = Roadblock.interval
    table.insert(events, {type="Roadblock"})
end

-- Advances the pending roadblock. While the player cannot answer it (rockets
-- recharging, a flight that will not clear it, ordinary traffic still ahead) it is
-- held short of its launch window: it slows to the player's pace, never jumps away.
-- Once the window has opened it is never held again.
local function advanceRoadblock(state, dt, oldDistance)
    local block = state.block
    if not block then return end
    local before = block.s - oldDistance
    block.s = block.s + Config.TrafficSpeed*dt
    block.holding = false
    local closing = closure(state)
    local relative = block.s - state.distance
    local _, latest = Config.launchWindow(state.flightDuration, closing)
    if before/closing <= latest then return end
    if state.flight >= 0 then
        local up, down = Config.flightClearTimes(state.flightDuration)
        local enter, exit = (relative-HALF_LENGTH)/closing, (relative+HALF_LENGTH)/closing
        if enter >= up-state.flight and exit <= down-state.flight then return end
    end
    local ready = math.max(0, (1-state.charge)*state.recharge)
    if state.flight >= 0 then ready = math.max(ready, state.flightDuration-state.flight) end
    local clearing = 0
    for _, car in ipairs(state.traffic) do
        if car.kind ~= "Roadblock" then
            local r = car.s - state.distance
            if r > -HALF_LENGTH then clearing = math.max(clearing, (r+HALF_LENGTH)/closing) end
        end
    end
    local need = 0
    if ready > 0 then need = ready + 0.5 end
    if clearing > 0 then need = math.max(need, clearing + 0.6) end
    if need <= 0 then return end
    local hold = math.min(before, (latest + need)*closing)
    if hold > relative then
        block.s = state.distance + hold
        block.holding = true
    end
end

-- Roadblock timing, alert level and the armed auto-launch. Runs after traffic moved.
local function updateAlert(state, events)
    local block = state.block
    state.alert, state.blockEta, state.warning = 0, -1, ""
    if not block then state.armed=false return end
    local closing = closure(state)
    local relative = block.s - state.distance
    if relative < -HALF_LENGTH-1 then
        state.block=nil
        state.armed=false
        state.spawnTimer=math.min(state.spawnTimer, 0.5)
        return
    end
    local earliest, latest = Config.launchWindow(state.flightDuration, closing)
    local eta = relative/closing
    state.blockEta, state.launchEarliest, state.launchLatest = math.max(0, eta), earliest, latest
    if state.flight >= 0 then
        state.alert = 0
    elseif state.armed or eta > latest then
        state.alert = 1
    else
        state.alert = 2
    end
    if state.armed and state.flight < 0 and eta <= (earliest+latest)/2 then
        ignite(state)
        state.alert = 0
        table.insert(events, {type="Launch", armed=true})
    end
    state.warning = state.alert==1 and "ROADBLOCK AHEAD" or state.alert==2 and "LAUNCH NOW" or ""
end

-- Clip a swept 2D segment against each axis of a collision box.
-- Unlike a per-frame proximity check, this cannot tunnel through traffic.
local function clipAxis(a,b,radius,entry,exit)
    local delta=b-a
    if math.abs(delta)<0.000001 then
        if math.abs(a)>radius then return nil,nil end
        return entry,exit
    end
    local lo=(-radius-a)/delta
    local hi=(radius-a)/delta
    if lo>hi then lo,hi=hi,lo end
    entry=math.max(entry,lo)
    exit=math.min(exit,hi)
    if entry>exit then return nil,nil end
    return entry,exit
end
local function sweptCollision(x0,x1,z0,z1,y0,y1)
    local entry,exit=clipAxis(x0,x1,HALF_WIDTH,0,1)
    if not entry then return false end
    entry,exit=clipAxis(z0,z1,HALF_LENGTH,entry,exit)
    if not entry then return false end
    -- Traffic is safely cleared above ClearHeight of chassis lift.
    local atEntry=y0+(y1-y0)*entry
    local atExit=y0+(y1-y0)*exit
    return math.min(atEntry,atExit)<Config.ClearHeight
end

function Simulation.step(state, dt)
    if not state.active then return {} end
    dt=clamp(dt,0,0.05)
    local events={}
    local stats=state.stats
    local oldDistance,oldX,oldHeight=state.distance,state.x,state.height
    local running = state.tutorialStage==0
    state.time=state.time+dt
    if running then state.survivalTime=state.survivalTime+dt end
    state.invulnerable=math.max(0,state.invulnerable-dt)
    local targetSpeed=math.min(stats.topSpeed,stats.baseSpeed+state.survivalTime*0.25)
    state.speed=state.speed+(targetSpeed-state.speed)*math.min(1,dt*2)
    state.distance=state.distance+state.speed*dt
    if running then state.survivalDistance=state.survivalDistance+state.speed*dt end
    if running then scheduleFeatures(state) end
    state.tunnelState = wallStatus(state)
    local feature = currentFeature(state)
    -- Lateral rules for where the car is: open road (clamped to the asphalt), a half-pipe
    -- (clamped at the top of either wall) or a tunnel (wraps over the ceiling).
    local wraps = state.tunnelState>0 and Features[feature.kind].ceiling
    local limit = state.tunnelState>0 and Tunnel.halfPipeMax or Config.MaxX
    local function difference(a, b) return wraps and wrap(a-b) or a-b end
    local lateralSpeed=stats.lateralSpeed
    local desired=state.steer*lateralSpeed
    if state.tunnelState==2 then
        -- Exit stretch: bring the car back to the nearest floor lane the short way round.
        local target, best = Lanes[1], math.huge
        for _,lane in ipairs(Lanes) do
            local d=math.abs(difference(lane, state.x))
            if d<best then target, best = lane, d end
        end
        local diff=difference(target, state.x)
        desired=math.abs(diff)>4 and math.sign(diff)*lateralSpeed or diff*6
    elseif math.abs(state.steer)<.05 then
        -- Free steering with a gentle ease toward the nearest lane centre. On walls and
        -- ceilings the lanes continue every 10 studs.
        local nearest
        if state.tunnelState>0 then
            nearest=math.floor((state.x-5)/10+0.5)*10+5
            nearest=wraps and wrap(nearest) or clamp(nearest, -limit, limit)
        else
            nearest=Lanes[1]
            for _,lane in ipairs(Lanes) do if math.abs(lane-state.x)<math.abs(nearest-state.x) then nearest=lane end end
        end
        desired=clamp(difference(nearest, state.x)*Config.LaneAssist,-lateralSpeed,lateralSpeed)
    end
    state.vx=state.vx+(desired-state.vx)*(1-math.exp(-stats.steerResponse*dt))
    if wraps then
        state.x=wrap(state.x+state.vx*dt)
    else
        state.x=clamp(state.x+state.vx*dt,-limit,limit)
        if math.abs(state.x)>=limit then state.vx=0 end
    end
    state.charge=math.min(1,state.charge+dt/state.recharge)
    if state.flight>=0 then
        state.flight=state.flight+dt
        if state.flight>=state.flightDuration then
            state.flight=-1
            state.height=0
            state.roll=-1
            table.insert(events,{type="Land"})
        else
            state.height=math.sin(math.pi*state.flight/state.flightDuration)*Config.FlightHeight
        end
    end
    if state.roll>=0 then
        state.roll=state.roll+dt
        if state.roll>=Config.RollDuration then state.roll=-1 end
    end
    if state.tutorialStage==1 and state.x<=-6 then state.tutorialStage=2 end
    if state.tutorialStage==2 and state.x>=6 then state.tutorialStage=3 end
    if state.tutorialStage==5 then
        state.tutorialHold=state.tutorialHold-dt
        if state.tutorialHold<=0 then state.tutorialStage=0 end
    end
    if running then
        if state.lastRow then state.lastRow.s=state.lastRow.s+Config.TrafficSpeed*dt end
        state.blockTimer=state.blockTimer-dt
        if not state.block then
            if state.blockTimer<=0 then
                spawnRoadblock(state, events)
            else
                state.spawnTimer=state.spawnTimer-dt
                if state.spawnTimer<=0 then
                    if spawnRow(state)==false then
                        state.spawnTimer=0.2
                    else
                        state.spawnTimer=ramp(state, Traffic.intervalStart, Traffic.intervalMin, Traffic.intervalRamp)
                    end
                end
            end
        end
    end
    advanceRoadblock(state, dt, oldDistance)
    -- Unwrapped start of this step's lateral move, so crossing the tunnel seam over the
    -- ceiling is not swept across every floor lane.
    local fromX=state.x-wrap(state.x-oldX)
    for i=#state.traffic,1,-1 do
        local car=state.traffic[i]
        local oldRelative=car.s-oldDistance
        if car.kind=="Roadblock" and state.block then
            car.s=state.block.s
            car.speed=state.block.holding and state.speed or Config.TrafficSpeed
        else
            car.s=car.s+car.speed*dt
        end
        local relative=car.s-state.distance
        if not car.hit and state.invulnerable<=0 and sweptCollision(fromX-car.x,state.x-car.x,oldRelative,relative,oldHeight,state.height) then
            car.hit=true
            state.hp=state.hp-1
            state.invulnerable=1.5
            state.speed=math.max(55,state.speed*0.73)
            table.insert(events,{type="Hit",hp=state.hp})
            if state.hp<=0 then
                Simulation.stop(state,"BUSTED")
                table.insert(events,{type="Ended",reason="BUSTED"})
            end
        end
        if not car.passed and oldRelative>=-HALF_LENGTH and relative< -HALF_LENGTH then
            car.passed=true
            local side=math.abs(state.x-car.x)
            if not car.hit and side>=7 and side<=9.3 and state.height<4 then
                state.nearMisses=state.nearMisses+1
                state.bonusCash=state.bonusCash+Config.NearMissCash
                table.insert(events,{type="NearMiss",cash=Config.NearMissCash})
            end
        end
        if relative< -35 then table.remove(state.traffic,i) end
    end
    if state.active then updateAlert(state, events) end
    state.cash=math.floor(state.survivalTime*Config.CashPerSecond)+state.bonusCash
    return events
end

function Simulation.snapshot(state)
    local traffic={}
    for _, car in ipairs(state.traffic) do
        table.insert(traffic, {id=car.id,s=car.s,x=car.x,speed=car.speed,kind=car.kind,colorIndex=car.colorIndex})
    end
    local grounded = state.flight < 0
    local f = state.feature
    local inside = currentFeature(state)
    return {
        features=f and {{kind=f.kind, s0=f.s0, s1=f.s1}} or {},
        feature=inside and inside.kind or "",
        tunnel=state.tunnelState,
        tunnels=(f and f.kind=="Tunnel") and {{s0=f.s0, s1=f.s1}} or {},
        tunnelExit=(state.tunnelState>0 and f) and math.max(0, (f.s1-state.distance)/math.max(1, state.speed)) or -1,
        targetSpeed=math.min(state.stats.topSpeed, state.stats.baseSpeed+state.survivalTime*0.25),
        active=state.active,time=state.time,distance=state.distance,x=state.x,
        speed=state.speed,hp=state.hp,flight=state.flight,flightDuration=state.flightDuration,
        height=state.height,roll=state.roll,charge=state.charge,recharge=state.recharge,cash=state.cash,
        nearMisses=state.nearMisses,traffic=traffic,tutorialStage=state.tutorialStage,
        survivalTime=state.survivalTime,survivalDistance=state.survivalDistance,
        warning=state.warning,alert=state.alert,blockEta=state.blockEta,
        launchEarliest=state.launchEarliest,launchLatest=state.launchLatest,armed=state.armed,
        canLaunch=state.active and grounded and state.charge>=0.999 and not state.armed,
        canRoll=state.active and not grounded and not state.rolled and state.flight<=state.flightDuration-Config.RollDuration,
        invulnerable=state.invulnerable,vx=state.vx,
    }
end
return Simulation
