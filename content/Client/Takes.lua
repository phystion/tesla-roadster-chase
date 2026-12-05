--!nonstrict
-- Takes (content bot, CONTENT PLACE ONLY): record your own drive and play it back ("rewind"). User
-- (2026-10-29), after the AI weaving bot: "maybe theres a way for me to do a specific route and then we
-- rewaind what i do and then maybe even add like a car in front", "or slow down time and then use the
-- route i do and speed it up".
--   REC: you drive; every physics step the car is written down: the chassis CFrame and velocities, every
--     other assembly of the rig (wheels: suspension, steering, spin) relative to it with its own
--     velocity, the pedals as pressed (gas +, brake / reverse -), handbrake, steer, BOOST, FLY and any
--     crash (AChassis/Arcade's impact); the car in front (LEAD) the same way in the same frame. With SLOW
--     on the world runs at Takes.SLOW (traffic, the car in front) and your car's top speed is cut to
--     match (the server's "slow"), so the take plays back at full speed later.
--   PLAY: the car goes back to the take's start, you sit in the passenger seat (the driver figure at the
--     wheel) and the car is put exactly where the take had it every step (PostSimulation, so each frame
--     draws the take's pose; velocities set too, and the game's Heartbeat readers (tyre sounds and smoke,
--     jets, the passenger camera) run after it). DriveController gets the take's pedals / handbrake /
--     steer / BOOST / FLY (the yoke turns, the jets show). When it ends (or PLAY stops it) the car rolls
--     to a stop on the handbrake and you're back behind the wheel. The centre screen and rear mirror run live
--     from the passenger seat meanwhile (LocalPlayer attribute ContentLiveScreen, read by the content
--     place's patched CockpitScreenController: content\tools\patch_cockpit_screen.lua; user: "Make it
--     live").
--   SOUND in PLAY = what you heard driving it (user: "on replay make sure the sounds are correct too with
--     actual game"): EngineSoundController plays your own car (engine, BOOST / FLY jets) only while
--     ClientMode is "Driving", so during PLAY the LocalPlayer attribute ContentReplay stands in for it
--     (the content place's patched copy: content\tools\patch_engine_sound.lua) and the drivetrain revs
--     on the take's pedals; the tyres' slide and roll read each wheel's recorded velocity and spin; the
--     take's crashes play the game's crash set at the car's nose (EngineSoundController.impact, like its
--     own car's impacts). The car in front sounds like another player's car (EngineLoad from its gas).
--   TRAFFIC REWIND: traffic is deterministic (Shared/Traffic: a car's pose is a function of time), so
--     while a take records or plays, Traffic.state / Traffic.query on this client are given the take's
--     scene time instead of the server's: the same cars in the same places every time.
--   LEAD: a car right in front of you on your own route (user: "for the lead the car needs to pretty
--     much always be directly in front of your car, and do the same route. maybe not same exact 1;1
--     movement but same route and he does turns first too"). While you record: LeadDrive, on the path
--     you're on now (your heading and turn rate carried on for its gap). In PLAY: on the path you really
--     drove, its gap further along it (ContentConfig.LeadGap bumper to bumper, give or take
--     LeadPath.GapVar, up to LeadPath.SideVar off your line: two slow waves each), so it reaches every
--     turn, swerve, jump and flip first, with your BOOST and gas there; closing up on you wherever a
--     traffic car of the take would be in its way (prepareLead). The take keeps which frames had LEAD on
--     (from REC with LEAD on or the moment it goes on, until it goes off; user: "if i add it in the
--     recording make it so the car is in front of me in that same recording during playback").
--   PLAY in first person = a dash cam at the front of the car (Takes.DASH).
-- Takes live for this play session (Takes.list); tests read Takes.state / Takes.list.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Traffic = require(Shared:WaitForChild("Traffic"))

local folder = ReplicatedStorage:WaitForChild("ContentBot")
local remote = folder:WaitForChild("Remote")
local CC = require(folder:WaitForChild("ContentConfig"))
local LeadRig = require(script.Parent:WaitForChild("LeadRig"))
local LeadDrive = require(script.Parent:WaitForChild("LeadDrive"))

local Takes = {}
Takes.SLOW = 0.5 -- the world's speed while recording with SLOW on
Takes.MAX_SECONDS = 180
-- PLAY in first person: a dash cam at the front of the car instead of the passenger's eyes (user: "can
-- we put 1st person like closer to front of car like a dash cam almost and so we dont see the inside
-- front of car"): from the road under the car's centre, right / up / forward (-z); held after the game's
-- camera each frame (it turns over with the car in a flip)
-- (3.15 up, 5.2 forward: over the hood just past the windshield, a sliver of hood at the bottom; at 4.4
-- forward the windshield frame and roof edge still showed)
Takes.DASH = Vector3.new(0, 3.15, -5.2)
Takes.DASH_PITCH = -3 -- degrees
Takes.list = {}
Takes.state = { phase = "idle", lead = false, slow = false, take = nil }
Takes.changed = Instance.new("BindableEvent")
local state = Takes.state

local ctl: any = {}
local Core: any = nil

---------------------------------------------------------------------------------------------
-- The scene clock: with a take running, server time t reads as T0 + k * (t - tStart) for traffic
---------------------------------------------------------------------------------------------
local clock: { tStart: number, T0: number, k: number }? = nil
local function sceneTime(t: number): number
	local c = clock
	if c then
		return c.T0 + c.k * (t - c.tStart)
	end
	return t
end
Takes.sceneTime = sceneTime

local origState, origQuery = Traffic.state, Traffic.query
local function clockedState(car: any, t: number)
	local cf, speed = origState(car, sceneTime(t))
	local c = clock
	return cf, if c and speed then speed * c.k else speed
end
Traffic.state = clockedState
Traffic.query = function(plan: any, pos: Vector3, radius: number, t: number)
	if not clock then
		return origQuery(plan, pos, radius, t)
	end
	-- (query reads Traffic.state inside: the plain one there, its time is mapped once here)
	Traffic.state = origState
	local ok, res = pcall(origQuery, plan, pos, radius, sceneTime(t))
	Traffic.state = clockedState
	if not ok then
		error(res)
	end
	return res
end

---------------------------------------------------------------------------------------------
-- The rig's assemblies (chassis first), by their path in the car model (the car in front is the same
-- AChassis rig, so its paths find the same parts on a fresh LeadRig in PLAY)
---------------------------------------------------------------------------------------------
local function pathOf(model: Model, part: Instance): string
	local names = {}
	local cur = part
	while cur and cur ~= model do
		table.insert(names, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(names, "/")
end

local function find(model: Model, path: string): BasePart?
	local cur: Instance? = model
	for _, n in string.split(path, "/") do
		cur = cur and cur:FindFirstChild(n)
	end
	return if cur and cur:IsA("BasePart") then cur else nil
end

local function assemblies(model: Model): { string }
	local ch = model.PrimaryPart
	local seen, out = {}, {}
	if ch then
		seen[ch.AssemblyRootPart or ch] = true
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Massless and not p.Anchored then
			local r = p.AssemblyRootPart
			if r and not seen[r] and r:IsDescendantOf(model) then
				seen[r] = true
				table.insert(out, pathOf(model, r))
			end
		end
	end
	return out
end

---------------------------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------------------------
local rec: any = nil
local recT0 = 0

-- a car's pose: its chassis (CFrame, velocities) and every other assembly of the rig relative to it,
-- with its own velocity and spin
local function snap(model: Model, parts: { string }, cache: { [number]: BasePart? }): any
	local ch = model.PrimaryPart
	if not ch then
		return nil
	end
	local cf = ch.CFrame
	local n = #parts
	local rel, spin, lin = table.create(n), table.create(n), table.create(n)
	for i, path in parts do
		local p = cache[i]
		if not p or not p.Parent then
			p = find(model, path)
			cache[i] = p
		end
		if p then
			rel[i] = cf:ToObjectSpace(p.CFrame)
			spin[i] = p.AssemblyAngularVelocity
			lin[i] = p.AssemblyLinearVelocity
		end
	end
	return { cf = cf, v = ch.AssemblyLinearVelocity, w = ch.AssemblyAngularVelocity, rel = rel, spin = spin, lin = lin }
end

local function capture()
	local dc = ctl.Drive
	local car = dc and dc.getCar()
	local f = rec and car and snap(car, rec.parts, rec.cache)
	if not f then
		return
	end
	local t = os.clock() - recT0
	local st = dc.state()
	local sim = dc.sim()
	local d, arc = sim and sim.drive, sim and sim.arcade
	-- a crash this step (Arcade's impact: walls, traffic, hard landings), as big as the game heard it
	local hit = nil
	if arc and arc.impactAt ~= rec.impactAt then
		rec.impactAt = arc.impactAt
		if os.clock() - arc.impactAt < 0.5 and (arc.impact or 0) > 0 then
			hit = arc.impact
		end
	end
	f.t = t
	-- the pedals as pressed: gas +, brake / reverse - (in reverse the brake pedal is the one that revs)
	f.axis = if d then (d.pedal or 0) - (d.IBrake or 0) else (st.pedal or 0)
	f.handbrake = d ~= nil and d.PBrake == true
	f.steer = st.steer or 0
	f.boost = st.boostActive == true
	f.fly = st.flying == true
	f.hit = hit
	f.lead = state.lead == true -- (PLAY puts the car in front on your path in these frames)
	table.insert(rec.frames, f)
	if t > Takes.MAX_SECONDS then
		Takes.stopRec()
	end
end

---------------------------------------------------------------------------------------------
-- Playing: a take's pose at a frame time
---------------------------------------------------------------------------------------------
local function frameAt(take: any, ft: number): (any, any, number)
	local frames = take.frames
	local i = take.cursor or 1
	if i > #frames or frames[i].t > ft then
		i = 1
	end
	while i < #frames and frames[i + 1].t <= ft do
		i += 1
	end
	take.cursor = i
	local a = frames[i]
	local b = frames[math.min(i + 1, #frames)]
	local span = b.t - a.t
	local u = if span > 1e-6 then math.clamp((ft - a.t) / span, 0, 1) else 0
	return a, b, u
end

-- puts a car where two of its snaps have it, u of the way from a to b; rate = how much faster than
-- recorded it plays (1 / the take's k at full speed). The car in front: moved by `shift`, its parts found
-- in the snaps through `map` (its part i = the snap's part map[i]; none: where it sits as built, `rest`)
local function poseFrom(model: Model, parts: { string }, a: any, b: any, u: number, rate: number, cache: { [number]: BasePart? }, shift: Vector3?, map: { [number]: number }?, rest: { [number]: CFrame }?)
	local ch = model.PrimaryPart
	if not ch then
		return
	end
	local cf = a.cf:Lerp(b.cf, u)
	if shift then
		cf += shift
	end
	local v = a.v:Lerp(b.v, u) * rate
	local w = a.w:Lerp(b.w, u) * rate
	ch.CFrame = cf
	ch.AssemblyLinearVelocity = v
	ch.AssemblyAngularVelocity = w
	for i, path in parts do
		local p = cache[i]
		if not p or not p.Parent then
			p = find(model, path)
			cache[i] = p
		end
		local j = if map then map[i] else i
		local ra, rb = j and a.rel[j], j and b.rel[j]
		if p and ra and rb and not p.Anchored then
			p.CFrame = cf * ra:Lerp(rb, u)
			-- its own velocity (a wheel's slide in a turn is what the tyre screech hears)
			local la, lb = a.lin and a.lin[j], b.lin and b.lin[j]
			p.AssemblyLinearVelocity = if la and lb then la:Lerp(lb, u) * rate else v
			p.AssemblyAngularVelocity = (a.spin[j] or Vector3.zero):Lerp(b.spin[j] or Vector3.zero, u) * rate
		elseif p and rest and rest[i] and not p.Anchored then
			p.CFrame = cf * rest[i]
			p.AssemblyLinearVelocity = v
			p.AssemblyAngularVelocity = w
		end
	end
end

---------------------------------------------------------------------------------------------
-- PLAY's car in front: on the path you drove, its gap further along it
---------------------------------------------------------------------------------------------
local LEAD_HZ = 15 -- gap samples a second of take
-- s: where a traffic car would be in its way it closes up this long before (and stays closed up as long
-- after), then eases back out
local LEAD_LOOK = 0.5

-- the frame at or before frame time ft (its own search: the main cursor is left alone)
local function indexAt(take: any, ft: number): number
	local frames = take.frames
	local lo, hi = 1, #frames
	if frames[hi].t <= ft then
		return hi
	end
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if frames[mid].t <= ft then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

-- studs along your path at frame i, u of the way to the next
local function arcOf(take: any, i: number, u: number): number
	local arc = take.arc
	local j = math.min(i + 1, #arc)
	return arc[i] + (arc[j] - arc[i]) * u
end

-- where your path is `at` studs along: frames a, b, u; past its end, how much further on (along your last
-- way)
local function pathAt(take: any, at: number): (any, any, number, Vector3)
	local arc, frames = take.arc, take.frames
	local n = #arc
	if at >= arc[n] then
		local last = frames[n]
		local fv = Vector3.new(last.v.X, 0, last.v.Z)
		local look = last.cf.LookVector
		local dir = if fv.Magnitude > 1 then fv.Unit else Vector3.new(look.X, 0, look.Z).Unit
		return last, last, 0, dir * (at - arc[n])
	end
	if at <= arc[1] then
		return frames[1], frames[1], 0, Vector3.zero
	end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if arc[mid] <= at then
			lo = mid
		else
			hi = mid
		end
	end
	local span = arc[hi] - arc[lo]
	return frames[lo], frames[hi], if span > 1e-6 then (at - arc[lo]) / span else 0, Vector3.zero
end

-- the car in front where your path is `at` studs along, `side` studs to the right of it: its centre, its
-- way (flat: the way you moved there, else your nose), the frames, and the shift off your pose there
local function leadSpot(take: any, at: number, side: number): (Vector3, Vector3, any, any, number, Vector3)
	local a, b, u, extra = pathAt(take, at)
	local cf = a.cf:Lerp(b.cf, u)
	local v = a.v:Lerp(b.v, u)
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 5 then
		local look = cf.LookVector
		f = Vector3.new(look.X, 0, look.Z)
	end
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local shift = extra + Vector3.new(-f.Z, 0, f.X) * side
	return cf.Position + shift, f, a, b, u, shift
end

-- Before PLAY: your path measured (take.arc: studs along it at each frame) and the car in front's gap at
-- each moment (take.leadGap, LEAD_HZ a second): LeadDrive.gapAt's, closer wherever a traffic car would be
-- where the car in front is put at that moment of the take (the take's own traffic: the same cars every
-- time), LEAD_LOOK s early, then smoothed. Only for a take with LEAD on somewhere.
local function prepareLead(take: any)
	if take.leadGap then
		return
	end
	local frames = take.frames
	local any = false
	for _, f in frames do
		if f.lead then
			any = true
			break
		end
	end
	if not any then
		return
	end
	local arc = table.create(#frames)
	local s, prev = 0, nil
	for i, f in frames do
		local p = f.cf.Position
		if prev then
			s += Vector3.new(p.X - prev.X, 0, p.Z - prev.Z).Magnitude
		end
		arc[i] = s
		prev = p
	end
	take.arc = arc
	local n = math.floor(take.duration * LEAD_HZ) + 2
	local raw = table.create(n)
	local tp = ctl.Traffic and ctl.Traffic.plan()
	local minG = CC.LeadPath.MinGap + 2 * 8.5
	for i = 1, n do
		local ft = (i - 1) / LEAD_HZ
		local g = LeadDrive.gapAt(ft)
		local fi = indexAt(take, ft)
		if tp and frames[fi].lead then
			local mine = arc[fi]
			local side = LeadDrive.sideAt(ft)
			local mid = leadSpot(take, mine + g / 2, 0)
			-- (the take's scene time itself: the plain query, its state unmapped too)
			Traffic.state = origState
			local ok, cars = pcall(origQuery, tp, mid, g / 2 + 30, take.T0 + take.k * ft)
			Traffic.state = clockedState
			if ok and type(cars) == "table" then
				while g > minG do
					local pos, f = leadSpot(take, mine + g, side)
					if LeadDrive.clearOf(cars, pos, f) then
						break
					end
					g -= 4
				end
				g = math.max(g, minG)
			end
		end
		raw[i] = g
		if i % 150 == 0 then
			task.wait()
		end
	end
	local w = math.ceil(LEAD_LOOK * LEAD_HZ)
	local lowest = table.create(n)
	for i = 1, n do
		local m = math.huge
		for j = math.max(1, i - w), math.min(n, i + w) do
			m = math.min(m, raw[j])
		end
		lowest[i] = m
	end
	-- (averaged over less than the low window: never above a sample where a car was in the way)
	local smooth = table.create(n)
	for i = 1, n do
		local sum, cnt = 0, 0
		for j = math.max(1, i - 3), math.min(n, i + 3) do
			sum += lowest[j]
			cnt += 1
		end
		smooth[i] = sum / cnt
	end
	take.leadGap = smooth
	take.leadRaw = raw
end

local function gapOf(take: any, ft: number): number
	local g = take.leadGap
	local x = ft * LEAD_HZ + 1
	local i = math.clamp(math.floor(x), 1, #g)
	local j = math.min(i + 1, #g)
	return g[i] + (g[j] - g[i]) * math.clamp(x - i, 0, 1)
end

-- the car in front's assemblies, each with your car's matching part in the snaps (same AChassis rig: the
-- same paths) and where it sits as built
local function leadMap(take: any, model: Model): ({ string }, { [number]: number }, { [number]: CFrame })
	local index = {}
	for i, path in take.parts do
		index[path] = i
	end
	local parts = assemblies(model)
	local map, rest = {}, {}
	local ch = model.PrimaryPart
	for i, path in parts do
		map[i] = index[path]
		local p = find(model, path)
		if p and ch then
			rest[i] = ch.CFrame:ToObjectSpace(p.CFrame)
		end
	end
	return parts, map, rest
end

local play: any = nil -- { take, t0, k, cacheMain, cacheLead, heard, leadRig, leadParts, leadMap, leadRest }
local tailInput: any = nil -- the handbrake a PLAY leaves on for a moment as it ends

local function leadAttrs(): { [string]: any }
	local car = ctl.Drive and ctl.Drive.getCar()
	local out = {}
	if car then
		for k, v in car:GetAttributes() do
			if k ~= "Owner" and k ~= "Driver" and k ~= "TeleportSeq" then
				out[k] = v
			end
		end
	end
	out.Owner = -4242
	return out
end

-- the car in front at a frame of the take, as another player's car is seen and heard: its jets, and its
-- engine load the way CarFxService mirrors a driver's gas (on past 0.25; EngineSoundController reads it
-- for every car it doesn't drive)
local function leadFrame(rig: any, f: any)
	local m = rig.model
	m:SetAttribute("BoostActive", f.boost)
	m:SetAttribute("Flying", f.fly)
	m:SetAttribute("EngineLoad", if (f.axis or 0) > 0.25 then 1 else 0)
end

-- a crash of the take: the game's crash set at the car's nose, the way EngineSoundController plays its
-- own car's impacts (same size, cooldown and sound group)
local function crashSound(car: Model, hit: number)
	local es = ctl.EngineSound
	local ch = car.PrimaryPart
	if es and ch then
		es.impact(car, hit, ch.Position + ch.CFrame.LookVector * 3, true)
	end
end

local function clearLead()
	if play and play.leadRig then
		play.leadRig:destroy()
		play.leadRig = nil
	end
end

local function step(dt: number)
	if state.phase == "recording" then
		-- LEAD on: the car in front, on the path you're on (tried twice a second until you have a car);
		-- LEAD off: gone. It is put before the capture.
		local live = LeadDrive.model()
		if state.lead and not live and os.clock() >= (rec.leadTryAt or 0) then
			rec.leadTryAt = os.clock() + 0.5
			LeadDrive.start(ctl, rec.k, leadAttrs())
		elseif not state.lead and live then
			LeadDrive.stop()
		end
		LeadDrive.step(dt)
		capture()
	elseif state.phase == "playing" then
		local p = play
		local dc = ctl.Drive
		local car = dc and dc.getCar()
		if not p or not car then
			return
		end
		local sceneT = os.clock() - p.t0
		local ft = sceneT / p.take.k
		if ft > p.take.duration then
			Takes.stopPlay()
			return
		end
		-- out of the passenger seat (seen once in testing, cause not found): sat back in
		local now = os.clock()
		if player:GetAttribute("Seat") ~= "PassengerSeat" then
			p.lostAt = p.lostAt or now
			if now - p.lostAt > 0.4 and now - (p.reseatAt or -math.huge) > 1.5 then
				p.reseatAt = now
				remote:FireServer("reseat")
			end
		else
			p.lostAt = nil
		end
		local rate = 1 / p.take.k
		local a, b, u = frameAt(p.take, ft)
		poseFrom(car, p.take.parts, a, b, u, rate, p.cacheMain)
		local arcade = dc.sim() and dc.sim().arcade
		if arcade then
			arcade.lastVel = car.PrimaryPart.AssemblyLinearVelocity -- (our pose: not an impact)
		end
		dc.debugInput = { axis = a.axis, steer = a.steer, pitch = 0, handbrake = a.handbrake == true, boost = a.boost, fly = a.fly }
		-- the take's crashes in the frames passed since the last step
		local at = p.take.cursor or 1
		for j = p.heard + 1, at do
			local hit = p.take.frames[j].hit
			if hit then
				crashSound(car, hit)
			end
		end
		p.heard = math.max(p.heard, at)
		-- the car in front (the frames LEAD was on in): on the path you drove, its gap further along it and a
		-- little off your line, with your BOOST / gas / jets there (it gets there first)
		local take = p.take
		if a.lead and take.leadGap then
			local mine = arcOf(take, take.cursor or 1, u)
			local _, _, la, lb, lu, shift = leadSpot(take, mine + gapOf(take, ft), LeadDrive.sideAt(ft))
			if not p.leadRig then
				p.leadRig = LeadRig.new(la.cf + shift, Vector3.zero, leadAttrs())
				LeadDrive.ghost(p.leadRig.model)
				p.leadParts, p.leadMap, p.leadRest = leadMap(take, p.leadRig.model)
			end
			poseFrom(p.leadRig.model, p.leadParts, la, lb, lu, rate, p.cacheLead, shift, p.leadMap, p.leadRest)
			leadFrame(p.leadRig, la)
			p.leadGap = gapOf(take, ft)
		elseif p.leadRig then
			clearLead()
		end
	end
end

---------------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------------
local function lastTake(): any
	return Takes.list[#Takes.list]
end

local function ground(cf: CFrame): CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	local pos = cf.Position
	local ride = 1.85
	local car = ctl.Drive and ctl.Drive.getCar()
	if car then
		ride = car:GetAttribute("RideHeight") or ride
	end
	pos -= Vector3.new(0, ride + 0.4, 0)
	return CFrame.lookAt(pos, pos + look)
end

local function waitFor(cond: () -> boolean, secs: number): boolean
	local t0 = os.clock()
	while not cond() do
		if os.clock() - t0 > secs then
			return false
		end
		task.wait(0.05)
	end
	return true
end

-- a request the server answers when it's done ("ride" / "place", ok: you sit where asked and the seat
-- held); false without an answer in `secs`
local answers: { [string]: boolean } = {}
local function ask(secs: number, what: string, ...: any): boolean
	answers[what] = nil
	remote:FireServer(what, ...)
	waitFor(function()
		return answers[what] ~= nil
	end, secs)
	return answers[what] == true
end

-- (a fresh profile starts in the tutorial: its overlay and steps have no place in a take)
local function skipTutorial()
	local tut = ctl.Tutorial
	if tut and player:GetAttribute("TutorialActive") == true then
		pcall(tut.skip)
	end
end

function Takes.startRec()
	if state.phase ~= "idle" then
		return
	end
	state.phase = "starting"
	Takes.changed:Fire()
	skipTutorial()
	-- (a PLAY that just ended: its handbrake and replay sounds go now, you drive)
	if ctl.Drive and tailInput ~= nil and ctl.Drive.debugInput == tailInput then
		ctl.Drive.debugInput = nil
	end
	player:SetAttribute("ContentReplay", nil)
	task.spawn(function()
		-- behind the wheel (a playback that was still ending left you in the passenger seat)
		if player:GetAttribute("Seat") ~= "DriverSeat" then
			ask(10, "place", nil)
		end
		local k = if state.slow then Takes.SLOW else 1
		remote:FireServer("slow", k)
		local car = ctl.Drive.getCar()
		if not car then
			state.phase = "idle"
			Takes.changed:Fire()
			return
		end
		local now = workspace:GetServerTimeNow()
		clock = if k ~= 1 then { tStart = now, T0 = now, k = k } else nil
		local sim = ctl.Drive.sim()
		rec = { frames = {}, k = k, T0 = now, parts = assemblies(car), cache = {}, impactAt = sim and sim.arcade and sim.arcade.impactAt }
		recT0 = os.clock()
		state.phase = "recording"
		Takes.changed:Fire()
	end)
end

function Takes.stopRec()
	if state.phase ~= "recording" or not rec then
		return
	end
	local frames = rec.frames
	if #frames >= 10 then
		rec.duration = frames[#frames].t
		rec.cache = nil
		table.insert(Takes.list, rec)
		state.take = #Takes.list
	end
	rec = nil
	clock = nil
	LeadDrive.stop() -- (LEAD stays on for the next REC)
	remote:FireServer("slow", 1)
	state.phase = "idle"
	Takes.changed:Fire()
end

function Takes.startPlay()
	if state.phase ~= "idle" then
		return
	end
	local take = lastTake()
	if not take then
		return
	end
	state.phase = "starting"
	Takes.changed:Fire()
	skipTutorial()
	task.spawn(function()
		local okLead, err = pcall(prepareLead, take)
		if not okLead then
			warn("[ContentBot] takes: the car in front:", err)
		end
		local cs = Core and Core.state or {}
		-- (answered once you sit in the passenger seat and the driver figure is at the wheel)
		local ok = ask(12, "ride", true, { spot = ground(take.frames[1].cf), max = cs.max ~= false, driver = cs.driver ~= false })
			and waitFor(function()
				local car = ctl.Drive.getCar()
				return player:GetAttribute("Seat") == "PassengerSeat" and car ~= nil and car.PrimaryPart ~= nil and not car.PrimaryPart.Anchored
			end, 4)
		if not ok then
			state.phase = "idle"
			Takes.changed:Fire()
			return
		end
		task.wait(0.3)
		local now = workspace:GetServerTimeNow()
		clock = { tStart = now, T0 = take.T0, k = 1 }
		take.cursor = 1
		play = { take = take, t0 = os.clock(), k = 1, cacheMain = {}, cacheLead = {}, heard = 0, leadRig = nil }
		state.phase = "playing"
		-- the centre screen and rear mirror live from the passenger seat, and your car's own sounds (the
		-- content place's patched CockpitScreenController / EngineSoundController read these; this client only)
		player:SetAttribute("ContentLiveScreen", true)
		player:SetAttribute("ContentReplay", true)
		Takes.changed:Fire()
	end)
end

function Takes.stopPlay()
	if state.phase ~= "playing" then
		return
	end
	local dc = ctl.Drive
	-- the car rolls to a stop on the handbrake, still heard (ContentReplay); then you're back behind the
	-- wheel and the driver figure goes (user: "after i press play and then stop, i get stuck in car, like in
	-- passenger seat. and i cant switch": you were left riding with the figure in the driver's seat, so
	-- ENTER could never seat you as the driver again)
	local tail = { axis = 0, steer = 0, pitch = 0, handbrake = true, boost = false, fly = false }
	tailInput = tail
	if dc then
		dc.debugInput = tail
	end
	task.delay(1.5, function()
		if dc and dc.debugInput == tail then
			dc.debugInput = nil
		end
		if state.phase == "idle" then
			remote:FireServer("ride", false)
			-- (heard until you drive it: no gap in the engine while you change seats)
			waitFor(function()
				return player:GetAttribute("ClientMode") == "Driving" or state.phase ~= "idle"
			end, 3)
		end
		if state.phase ~= "playing" then
			player:SetAttribute("ContentReplay", nil)
		end
	end)
	clock = nil
	clearLead()
	play = nil
	player:SetAttribute("ContentLiveScreen", nil)
	state.phase = "idle"
	Takes.changed:Fire()
end

function Takes.toggleRec()
	if state.phase == "recording" then
		Takes.stopRec()
	elseif state.phase == "idle" then
		Takes.startRec()
	end
end

function Takes.togglePlay()
	if state.phase == "playing" then
		Takes.stopPlay()
	elseif state.phase == "idle" then
		Takes.startPlay()
	end
end

-- LEAD: a car in front of you while you record (on before REC or any time during it; step brings it and
-- takes it away)
function Takes.setLead(on: boolean)
	state.lead = on == true
	Takes.changed:Fire()
end

-- the car in front is there (LEAD on while recording: false while it waits for a spot)
function Takes.leadLive(): boolean
	return LeadDrive.model() ~= nil
end

function Takes.setSlow(on: boolean)
	state.slow = on == true
	Takes.changed:Fire()
end

local function dashCam()
	if state.phase ~= "playing" or Takes.DASH == nil then
		return
	end
	local dc = ctl.Drive
	if not dc or dc.state().camera ~= "First" then
		return
	end
	local car = dc.getCar()
	local ch = car and car.PrimaryPart
	if not ch then
		return
	end
	local ride = car:GetAttribute("RideHeight") or 1.85
	local cam = workspace.CurrentCamera
	cam.CFrame = ch.CFrame * CFrame.new(Takes.DASH - Vector3.new(0, ride, 0)) * CFrame.Angles(math.rad(Takes.DASH_PITCH), 0, 0)
end

function Takes.init(controllers: any, core: any)
	ctl = controllers
	Core = core
	remote.OnClientEvent:Connect(function(what, ok)
		if type(what) == "string" then
			answers[what] = ok == true
		end
	end)
	RunService.PostSimulation:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok and not Takes.warned then
			Takes.warned = true
			warn("[ContentBot] takes:", err)
		end
	end)
	-- after CameraController (it sets the camera every frame): the dash cam wins in first person
	RunService:BindToRenderStep("ContentDashCam", Enum.RenderPriority.Last.Value + 2, function()
		pcall(dashCam)
	end)
end

return Takes
