-- Fairness harness for Simulation.lua. Runs in Studio's plugin VM via loadstring:
--   local run = loadstring(HttpGet("tests/sim_fairness.lua"))()
--   return run(ConfigTable, SimulationSource, options)
-- A lane-picking bot drives seeded chases; any collision means the generator or the
-- roadblock logic produced something the bot could not avoid.
return function(Config, simSource, options)
    options = options or {}
    local src = simSource:gsub("local Config = require%(script%.Parent%.Config%)", "local Config = ...")
    local Simulation = assert(loadstring(src))(Config)
    local Lanes = Config.Lanes
    local H = Config.HitHalfLength
    local dt = 1/30
    local report = {runs=0, seconds=0, rows=0, roadblocks=0, cleared=0, armed=0, holds=0, hits=0, hitKinds={}, walls=0, worst={}, wasted=0}

    local function sign(v) return v > 0 and 1 or v < 0 and -1 or 0 end

    -- Full-width wall audit over ordinary traffic: any z where all four lanes are blocked.
    local function wallAt(state)
        local cars = {}
        for _, car in ipairs(state.traffic) do
            if car.kind ~= "Roadblock" and car.s - state.distance > -H then table.insert(cars, car) end
        end
        for _, probe in ipairs(cars) do
            for offset = -H, H, 2 do
                local p = probe.s + offset
                local blocked = {}
                for _, car in ipairs(cars) do
                    if math.abs(car.s - p) < H then blocked[car.x] = true end
                end
                local n = 0
                for _, x in ipairs(Lanes) do if blocked[x] then n += 1 end end
                if n >= #Lanes then return true end
            end
        end
        return false
    end

    local trace
    for seed = 1, options.seeds or 20 do
        local levels = options.levels or {Boost=0, Speed=0, Handling=0}
        local state = Simulation.new({levels=levels}, false, seed*7919)
        local rngState = seed
        local function rnd() rngState = (rngState*16807)%2147483647 return rngState/2147483647 end
        local seenRows, seenBlocks = {}, {}
        local delay = options.reaction or 0
        local planTimer, steer, chosen = 0, 0, nil
        local hitsBefore = report.hits
        local t = 0
        while t < (options.seconds or 300) and state.active do
            t += dt
            -- Plan (with an optional reaction delay between re-plans).
            planTimer -= dt
            if planTimer <= 0 then
                planTimer = delay
                local nearest, nearestRel = nil, math.huge
                for _, car in ipairs(state.traffic) do
                    local rel = car.s - state.distance
                    if car.kind ~= "Roadblock" and rel > -H and rel < nearestRel then nearest, nearestRel = car, rel end
                end
                -- Skip rows the current flight will carry us over; plan for the first row we meet low.
                if state.flight >= 0 then
                    local up, down = Config.flightClearTimes(state.flightDuration)
                    local closing = math.max(1, state.speed - Config.TrafficSpeed)
                    nearest, nearestRel = nil, math.huge
                    for _, car in ipairs(state.traffic) do
                        local rel = car.s - state.distance
                        local enter, exit = (rel - H)/closing, (rel + H)/closing
                        local cleared = enter >= up - state.flight + 0.05 and exit <= down - state.flight - 0.05
                        if car.kind ~= "Roadblock" and rel > -H and not cleared and rel < nearestRel then nearest, nearestRel = car, rel end
                    end
                end
                local target = nil
                if nearest then
                    local occupied = {}
                    for _, car in ipairs(state.traffic) do
                        if car.kind ~= "Roadblock" and math.abs(car.s - nearest.s) < 2*H then occupied[car.x] = true end
                    end
                    local best = math.huge
                    for _, x in ipairs(Lanes) do
                        if not occupied[x] and math.abs(x - state.x) < best then best, target = math.abs(x - state.x), x end
                    end
                end
                chosen = target
            end
            -- Reaction delay applies to choosing a lane; holding the stick toward it is continuous.
            if chosen and math.abs(chosen - state.x) > 1 then steer = sign(chosen - state.x) else steer = 0 end
            -- Wall-rider: inside tunnels, climb to lateral position options.wallride (40 = wall,
            -- 75 = ceiling) and stay there; the simulation brings it down near the exit.
            if options.wallride and state.tunnelState == 1 then
                -- Climb only while the floor ahead is clear for the next ~1.8 s (a player
                -- would not drive through a car to reach the wall); once up, stay there.
                local closing = math.max(1, state.speed - Config.TrafficSpeed)
                local clear = true
                for _, car in ipairs(state.traffic) do
                    local rel = car.s - state.distance
                    if car.kind ~= "Roadblock" and rel > -H - 2 and rel < closing*1.8 + H then clear = false break end
                end
                if math.abs(state.x) > 28 or clear then
                    local diff = Config.wrapLateral(options.wallride - state.x)
                    steer = math.abs(diff) > 1 and sign(diff) or 0
                end
            end
            if options.wallride and state.tunnelState == 2 then report.descents = (report.descents or 0) + 1 end
            local f = state.feature
            if f and state.distance >= f.s0 and state.distance < f.s1 then
                report.featureSteps = report.featureSteps or {}
                report.featureSteps[f.kind] = (report.featureSteps[f.kind] or 0) + 1
            end
            if state.tunnelState and state.tunnelState > 0 then
                report.tunnelSteps = (report.tunnelSteps or 0) + 1
                if math.abs(state.x) > 30 then report.wallSteps = (report.wallSteps or 0) + 1 end
            end
            Simulation.input(state, steer)
            if options.trace then
                local rows = {}
                for _, car in ipairs(state.traffic) do
                    local rel = car.s - state.distance
                    if rel > -H and rel < 200 then table.insert(rows, string.format("%s@%.0f/%.0f", car.kind:sub(1,1), car.x, rel)) end
                end
                trace = trace or {}
                table.insert(trace, string.format("t=%.2f x=%.1f vx=%.1f steer=%d spd=%.0f h=%.1f | %s", t, state.x, state.vx, steer, state.speed, state.height, table.concat(rows, " ")))
                if #trace > 40 then table.remove(trace, 1) end
            end
            local snap = Simulation.snapshot(state)
            if options.early and snap.alert == 1 and snap.canLaunch and rnd() < 0.05 then
                local ok, kind = Simulation.launch(state)
                if ok and kind == "Armed" then report.armed += 1 end
            elseif snap.alert == 2 and snap.canLaunch then
                Simulation.launch(state)
            elseif options.wasteful and snap.canLaunch and rnd() < 0.02 then
                local ok, kind = Simulation.launch(state)
                if ok and kind == "Launch" then report.wasted += 1 end
            end
            if snap.canRoll and rnd() < 0.1 then Simulation.roll(state) end
            local events = Simulation.step(state, dt)
            if state.block and state.block.holding then report.holds += 1 end
            for _, car in ipairs(state.traffic) do
                if car.kind == "Roadblock" then
                    if not seenBlocks[car.id] then seenBlocks[car.id] = true; if car.x == Lanes[1] then report.roadblocks += 1 end end
                elseif not seenRows[car.s] then seenRows[car.s] = true end
            end
            for _, e in ipairs(events) do
                if e.type == "Hit" then
                    report.hits += 1
                    -- Find what we hit (closest car).
                    local closest, kind = math.huge, "?"
                    for _, car in ipairs(state.traffic) do
                        local d = math.abs(car.s - state.distance) + math.abs(car.x - state.x)
                        if d < closest then closest, kind = d, car.kind end
                    end
                    report.hitKinds[kind] = (report.hitKinds[kind] or 0) + 1
                    if options.trace and not report.trace then report.trace = table.concat(trace, "\n") end
                    local t = state.feature
                    local phase = not t and "noFeature" or state.distance < t.s0 and "before"..t.kind or state.distance < t.s1 and ("in"..t.kind..state.tunnelState) or string.format("after%s+%.0f", t.kind, state.distance - t.s1)
                    report.phases = report.phases or {}
                    report.phases[phase:gsub("%+%d+","+")] = (report.phases[phase:gsub("%+%d+","+")] or 0) + 1
                    if #report.worst < 6 then
                        table.insert(report.worst, "  phase="..phase)
                        table.insert(report.worst, string.format("seed %d t=%.1f x=%.1f speed=%.0f kind=%s alert=%d eta=%.2f window=[%.2f,%.2f] flight=%.2f charge=%.2f",
                            seed, t, state.x, state.speed, kind, snap.alert, snap.blockEta, snap.launchEarliest, snap.launchLatest, state.flight, state.charge))
                    end
                elseif e.type == "Land" then
                    -- counted via roadblocks passed below
                end
            end
            if options.audit and math.floor(t*30) % 15 == 0 and wallAt(state) then report.walls += 1 end
        end
        report.runs += 1
        report.seconds += t
        if report.hits == hitsBefore then report.cleared += 1 end
    end
    local kinds = {}
    for k, v in pairs(report.hitKinds) do table.insert(kinds, k.."="..v) end
    return string.format("runs=%d simSeconds=%.0f roadblocks=%d armed=%d wasted=%d holdSteps=%d hits=%d [%s] wallSamples=%d cleanRuns=%d\n%s",
        report.runs, report.seconds, report.roadblocks, report.armed, report.wasted, report.holds, report.hits, table.concat(kinds, ","), report.walls, report.cleared, table.concat(report.worst, "\n"))
        .. string.format(" tunnelSteps=%d wallSteps=%d descentSteps=%d", report.tunnelSteps or 0, report.wallSteps or 0, report.descents or 0)
        .. (function() local p = {} for k, v in pairs(report.phases or {}) do table.insert(p, k.."="..v) end return " hitPhases={"..table.concat(p, ",").."}" end)()
        .. (function() local p = {} for k, v in pairs(report.featureSteps or {}) do table.insert(p, k.."="..v) end return " featureSteps={"..table.concat(p, ",").."}" end)()
        .. (report.trace and ("\nTRACE\n"..report.trace) or "")
end
