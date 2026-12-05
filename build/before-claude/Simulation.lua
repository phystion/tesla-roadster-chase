-- Deterministic, server-authoritative arcade chassis and endless traffic.
-- This module touches no Instances/services; the client only renders snapshots.
local Config = require(script.Parent.Config)
local Simulation = {}
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function random(state, low, high)
    state.rng = (state.rng * 16807) % 2147483647
    local n = (state.rng - 1) / 2147483646
    if low then return math.floor(low + n * (high-low+1)) end
    return n
end
function Simulation.new(profile, tutorial, seed)
    local levels = profile.levels or {}
    local boost = clamp(levels.Boost or 0,0,5)
    return {
        active=true, time=0, distance=0, x=-5, vx=0, steer=0,
        speed=Config.BaseSpeed + (levels.Speed or 0)*5, hp=Config.MaxHP,
        flight=-1, flightDuration=Config.BaseFlightDuration + boost*0.22,
        height=0, roll=-1, rolled=false, charge=1,
        recharge=Config.RechargeTime-boost*0.45,
        speedLevel=clamp(levels.Speed or 0,0,5), handlingLevel=clamp(levels.Handling or 0,0,5),
        cash=0, survivalTime=0, survivalDistance=0, bonusCash=0, nearMisses=0, invulnerable=0, traffic={},
        tutorialStage=tutorial and 1 or 0, tutorialFinished=false, tutorialHold=0,
        warning="", spawnTimer=tutorial and 4 or 1, blockTimer=24,
        nextId=0, rng=math.max(1, math.floor(seed or 12345)%2147483647), endedReason=nil,
    }
end
function Simulation.input(state, steer)
    if state.active then state.steer=clamp(steer,-1,1) end
end
function Simulation.launch(state)
    if not state.active or state.charge < 0.999 or state.flight >= 0 then return false end
    state.charge=0
    state.flight=0
    state.height=0
    state.roll=-1
    state.rolled=false
    if state.tutorialStage==3 then state.tutorialStage=4 end
    return true
end
function Simulation.roll(state)
    if not state.active or state.flight < 0 or state.rolled then return false end
    if state.flight > state.flightDuration-Config.RollDuration then return false end
    state.roll=0
    state.rolled=true
    if state.tutorialStage==0 then state.bonusCash=state.bonusCash+Config.RollCash end
    if state.tutorialStage==4 then
        state.tutorialStage=5
        state.tutorialFinished=true
        state.tutorialHold=3
        state.spawnTimer=4
    end
    return true
end
function Simulation.stop(state, reason)
    if not state.active then return false end
    state.active=false
    state.endedReason=reason or "BUSTED"
    return true
end
local function addCar(state, lane, ahead, speed, kind)
    state.nextId=state.nextId+1
    table.insert(state.traffic, {
        id=state.nextId, s=state.distance+ahead, x=Config.Lanes[lane],
        speed=speed, kind=kind or "Sedan", colorIndex=random(state,1,#Config.TrafficColors),
        passed=false, hit=false,
    })
end
local function spawnRow(state, blocked)
    local ahead=blocked and 420 or (330+random(state,0,70))
    local speed=blocked and 38 or random(state,35,52)
    local gap=random(state,1,4)
    local density=clamp(0.42+state.survivalTime/180,0.42,0.86)
    local count=0
    for lane=1,4 do
        if blocked or (lane~=gap and random(state)<density) then
            local variety=random(state)
            addCar(state,lane,ahead+((not blocked) and random(state,-5,5) or 0),speed,blocked and "Roadblock" or (variety<0.22 and "Van" or variety<0.4 and "Sports" or "Sedan"))
            count=count+1
        end
    end
    if count==0 then
        local lane=gap%4+1
        addCar(state,lane,ahead,speed,"Sedan")
    end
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
    local entry,exit=clipAxis(x0,x1,6.9,0,1)
    if not entry then return false end
    entry,exit=clipAxis(z0,z1,14.5,entry,exit)
    if not entry then return false end
    -- Traffic is safely cleared above five studs of chassis lift.
    local atEntry=y0+(y1-y0)*entry
    local atExit=y0+(y1-y0)*exit
    return math.min(atEntry,atExit)<5
end
function Simulation.step(state, dt)
    if not state.active then return {} end
    dt=clamp(dt,0,0.05)
    local events={}
    local oldDistance,oldX,oldHeight=state.distance,state.x,state.height
    state.time=state.time+dt
    if state.tutorialStage==0 then state.survivalTime=state.survivalTime+dt end
    state.invulnerable=math.max(0,state.invulnerable-dt)
    local targetSpeed=math.min(Config.MaxSpeed+state.speedLevel*5,Config.BaseSpeed+state.speedLevel*5+state.survivalTime*0.25)
    state.speed=state.speed+(targetSpeed-state.speed)*math.min(1,dt*2)
    state.distance=state.distance+state.speed*dt
    if state.tutorialStage==0 then state.survivalDistance=state.survivalDistance+state.speed*dt end
    local response=8+state.handlingLevel*1.2
    local lateralSpeed=24+state.handlingLevel*1.9
    local desired=state.steer*lateralSpeed
    if math.abs(state.steer)<.05 then
        local nearest=Config.Lanes[1]
        for _,lane in ipairs(Config.Lanes) do if math.abs(lane-state.x)<math.abs(nearest-state.x) then nearest=lane end end
        desired=clamp((nearest-state.x)*6,-lateralSpeed,lateralSpeed)
    end
    state.vx=state.vx+(desired-state.vx)*(1-math.exp(-response*dt))
    state.x=clamp(state.x+state.vx*dt,-Config.MaxX,Config.MaxX)
    if math.abs(state.x)>=Config.MaxX then state.vx=0 end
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
    if state.tutorialStage==0 then
        state.spawnTimer=state.spawnTimer-dt
        state.blockTimer=state.blockTimer-dt
        if state.spawnTimer<=0 then
            local eta=420/math.max(1,state.speed-38)
            local rechargeRemaining=(1-state.charge)*state.recharge
            local blocked=state.blockTimer<=0 and rechargeRemaining<eta-1.3 and state.flight<0
            spawnRow(state,blocked)
            state.spawnTimer=math.max(1.1,2.15-state.survivalTime/180)
            if blocked then
                state.blockTimer=25
                state.spawnTimer=2.8
                table.insert(events,{type="Roadblock"})
            end
        end
    end
    state.warning=""
    for i=#state.traffic,1,-1 do
        local car=state.traffic[i]
        local oldRelative=car.s-oldDistance
        car.s=car.s+car.speed*dt
        local relative=car.s-state.distance
        if car.kind=="Roadblock" and relative>12 and relative<440 then
            local eta=relative/math.max(1,state.speed-car.speed)
            state.warning=eta<2.4 and "ROCKETS NOW · CLEAR THE ROADBLOCK" or "ROADBLOCK AHEAD · GET READY"
        end
        if not car.hit and state.invulnerable<=0 and sweptCollision(oldX-car.x,state.x-car.x,oldRelative,relative,oldHeight,state.height) then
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
        if not car.passed and oldRelative>=-14.5 and relative< -14.5 then
            car.passed=true
            local side=math.abs(state.x-car.x)
            if not car.hit and side>=7 and side<=9.3 and state.height<4 then
                state.nearMisses=state.nearMisses+1
                state.bonusCash=state.bonusCash+Config.NearMissCash
                table.insert(events,{type="NearMiss"})
            end
        end
        if relative< -35 then table.remove(state.traffic,i) end
    end
    state.cash=math.floor(state.survivalTime*Config.CashPerSecond)+state.bonusCash
    return events
end
function Simulation.snapshot(state)
    local traffic={}
    for _, car in ipairs(state.traffic) do
        table.insert(traffic, {id=car.id,s=car.s,x=car.x,speed=car.speed,kind=car.kind,colorIndex=car.colorIndex})
    end
    return {
        active=state.active,time=state.time,distance=state.distance,x=state.x,
        speed=state.speed,hp=state.hp,flight=state.flight,flightDuration=state.flightDuration,
        height=state.height,roll=state.roll,charge=state.charge,cash=state.cash,
        nearMisses=state.nearMisses,traffic=traffic,tutorialStage=state.tutorialStage,
        survivalTime=state.survivalTime,survivalDistance=state.survivalDistance,
        warning=state.warning,invulnerable=state.invulnerable,vx=state.vx,
    }
end
return Simulation
