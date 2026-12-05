--!nonstrict
-- Core (content bot, CONTENT PLACE ONLY): the client side of the content bot (user, 2026-10-29: "put
-- me in the passenger, and then have a bot that plays the game extremely well weaving through").
--   BOT: the server seats you in your own car's passenger seat (a dressed driver figure in the driver's
--     seat) and this client drives the car, through the game's own stack: DriveController's Studio
--     input hook (debugInput) feeds AChassis/Drive + Arcade exactly like keys would (BOOST meter, flip
--     physics, sounds, jets). Your camera is the game's passenger camera, untouched (V switches 1st /
--     3rd). Planner picks the manoeuvre, Pilot turns it into wheel / pedal inputs.
--   FLIPS: when boxed in (and now and then for show) a BACK flip over the car ahead, or a SIDE flip over
--     the car beside in the middle lane (Arcade.flip with an aimed `over` push, like FLY pressed by a
--     car), only when the hop's low parts and the landing are clear.
--   LEAD: a second Roadster (LeadRig, this client only) drives ahead weaving the same way; the bot car
--     follows it (with the bot off it waits for you to follow it by hand).
-- Where: the Ring (Road). Starting away from it, the car is put on a clear stretch of it first.
-- Test hooks (Studio): Core.state, Core.metrics, Core.debug, Core.setBot / setLead / setFlips /
--   setMax / setDriver, Core.resetMetrics(), Core.flipNow(kind) .
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local AC = Shared:WaitForChild("AChassis")
local Arcade = require(AC:WaitForChild("Arcade"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))

local folder = ReplicatedStorage:WaitForChild("ContentBot")
local CC = require(folder:WaitForChild("ContentConfig"))
local remote = folder:WaitForChild("Remote")

local Road = require(script.Parent:WaitForChild("Road"))
local Planner = require(script.Parent:WaitForChild("Planner"))
local Pilot = require(script.Parent:WaitForChild("Pilot"))
local LeadRig = require(script.Parent:WaitForChild("LeadRig"))

local Core = {}
Core.state = { bot = false, lead = false, flips = true, max = true, driver = true, phase = "off" }
Core.changed = Instance.new("BindableEvent")
Core.debug = {}
local state = Core.state

local PLAN_EVERY = 0.1 -- s between plans
local STUCK_AFTER = 1.2 -- s stopped / turned across the road / on its side before it is put back
local UNSTICK_GAP = 3 -- s between put-backs
local FLIP_GAP = 3.5 -- s between flips at least
local STYLE_MIN, STYLE_MAX = 10, 17 -- s between flips for show
local START_WAIT = 8 -- s for the server to seat you before giving up

local ctl: any = {} -- the game's controllers (Drive, Traffic, Settings, Tutorial)
local road: any = nil
local hints: { [any]: number } = {}
local main = { pilot = Pilot.new(), plan = nil, planAt = 0, hint = nil, prevDT = nil, flipAt = -math.huge, styleAt = 0 }
local lead: any = nil -- { rig, pilot, plan, planAt, hint, prevDT }

---------------------------------------------------------------------------------------------
-- Metrics (tests and the report): ghost hits (the passenger's car has no traffic hits, so a real
-- overlap would show as driving through a car), passes and how close they were, flips.
---------------------------------------------------------------------------------------------
local function freshMetrics()
	return {
		t0 = os.clock(),
		time = 0,
		dist = 0,
		maxSpeed = 0,
		overlaps = {}, -- { t, who, id, depth }
		passes = 0,
		nearMisses = 0, -- passes within 3 studs of side clearance
		minClear = math.huge,
		flips = {}, -- { t, kind, need, startY, peakY, landUp, landT }
		boxed = 0,
		plans = 0,
		planMs = 0,
		planMsMax = 0,
		leadOverlaps = 0,
		leadTime = 0,
		leadGapSum = 0,
		leadGapN = 0,
	}
end
Core.metrics = freshMetrics()
function Core.resetMetrics()
	Core.metrics = freshMetrics()
	return Core.metrics
end

local overlapping: { [string]: boolean } = {}
local sideOf: { [string]: number } = {}
local function watchCar(who: string, model: Model, dt: number)
	local ch = model.PrimaryPart
	local tc = ctl.Traffic
	if not ch or not tc then
		return
	end
	local m = Core.metrics
	local act = tc.debugActive()
	local tplan = tc.plan()
	if not act or not tplan then
		return
	end
	local cf = ch.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	local right = look:Cross(Vector3.yAxis)
	for id, inst in act do
		local pose = inst.cf
		local car = tplan.cars[id]
		if not pose or not car then
			continue
		end
		local off = pose.Position - cf.Position
		if off.Magnitude > 45 then
			continue
		end
		local key = who .. id
		local dy = cf.Position.Y - pose.Position.Y
		local hit = dy < 7 and Traffic.overlap(cf, Vector2.new(Planner.EGO_HW, Planner.EGO_HL), pose, Vector2.new(car.width / 2, car.length / 2))
		if hit and not overlapping[key] then
			table.insert(m.overlaps, { t = os.clock() - m.t0, who = who, id = id, lat = off:Dot(right), lon = off:Dot(look), dy = dy })
			if who == "lead" then
				m.leadOverlaps += 1
			end
		end
		overlapping[key] = hit or nil
		-- a pass: the car goes from ahead of my nose to behind it (only when on the ground)
		local lon = off:Dot(look)
		local side = if lon > 0 then 1 else -1
		local was = sideOf[key]
		sideOf[key] = side
		if who == "main" and was == 1 and side == -1 and dy < 7 then
			local clear = math.abs(off:Dot(right)) - Planner.EGO_HW - car.width / 2
			if clear < 12 then
				m.passes += 1
				m.minClear = math.min(m.minClear, clear)
				if clear < 3 then
					m.nearMisses += 1
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------
-- Controllers and cars
---------------------------------------------------------------------------------------------
local function myCar(): Model?
	local dc = ctl.Drive
	return dc and dc.getCar() or nil
end

local function riding(): boolean
	return player:GetAttribute("Seat") == "PassengerSeat" and player:GetAttribute("SeatCar") == player.UserId
end

-- the speeds the bots plan with: the car's own (TopSpeed, BOOST's top) held to ContentConfig's pace
local function carLimits(model: Model): (number, number)
	local top = model:GetAttribute("TopSpeed") or 120
	local cap = top * (1 + DriveConfig.AChassis.Boost.TopSpeedBonus)
	return math.min(top, CC.CruiseSpeed or top), math.min(cap, CC.BoostSpeed or cap)
end

local function egoFrom(agent: any, ch: BasePart, sRef: number, top: number, cap: number, meter: number, boosting: boolean): any
	local s, d, idx = road:project(ch.Position, agent.hint)
	agent.hint = idx
	local _, tx, tz = road:at(s)
	local v = ch.AssemblyLinearVelocity
	return {
		s = s,
		sRef = sRef,
		base = road:ds(sRef, s),
		d = d,
		vs = v.X * tx + v.Z * tz,
		vd = -v.X * tz + v.Z * tx,
		ad = 0,
		top = top,
		cap = cap,
		boostMeter = meter,
		boosting = boosting,
		curve = road:curvature(s, math.max(90, v.Magnitude * 2.2)),
		pos = ch.Position,
		vel = v,
		hint = idx,
	}
end

-- the last LOG_N plans of the bot car (tests read Core.debug.log)
local LOG_N = 400
local function logPlan(row: any)
	local log = Core.debug.log
	if not log then
		log = {}
		Core.debug.log = log
	end
	table.insert(log, row)
	if #log > LOG_N then
		table.remove(log, 1)
	end
end

local function carInfo(ch: BasePart, top: number): any
	local w = ch.AssemblyAngularVelocity
	return { cf = ch.CFrame, vel = ch.AssemblyLinearVelocity, yawRate = -w:Dot(ch.CFrame.UpVector), top = top }
end

---------------------------------------------------------------------------------------------
-- Where to start: on our side of the Ring already = right here; else the clearest straight
---------------------------------------------------------------------------------------------
local function onRing(pos: Vector3, look: Vector3): (boolean, boolean)
	local fwd = Road.directionAt(pos, look)
	local r = Road.get(fwd)
	local s, d = r:project(pos)
	local p = r:world(s, 0)
	return d > 1 and d < 31 and math.abs(pos.Y - p.Y) < 8, fwd
end

-- A ground CFrame on a straight, flat stretch of the Ring with the most free road behind (the car
-- starts from a standstill: traffic must not come up behind it while it gets going) and some ahead.
local function pickStart(): CFrame?
	local tc = ctl.Traffic
	local tplan = tc and tc.plan()
	if not tplan then
		return nil
	end
	local tStart = workspace:GetServerTimeNow() + 1.4
	local all = Traffic.query(tplan, Vector3.new(150, 0, -50), 6000, tStart)
	local best, bestScore = nil, -math.huge
	for _, fwd in { true, false } do
		local r = Road.get(fwd)
		local lanes = { {}, {}, {} }
		for _, q in all do
			local s, d = r:project(q.cf.Position)
			if d > 0 and d < 33 then
				table.insert(lanes[Planner.laneOf(d)], s)
			end
		end
		for _, list in lanes do
			table.sort(list)
		end
		local s = 0
		while s < r.L do
			-- straight and flat 150 behind to 500 ahead
			if r:curvature(s - 150, 650) < 1e-4 then
				local p0 = r:world(s, 0)
				local p1 = r:world(s + 400, 0)
				if math.abs(p1.Y - p0.Y) < 1 and math.abs(p0.Y - 0.4) < 2 then
					for lane = 1, 3 do
						local behind, ahead = math.huge, math.huge
						for _, cs in lanes[lane] do
							local rel = r:ds(s, cs)
							if rel < 0 then
								behind = math.min(behind, -rel)
							else
								ahead = math.min(ahead, rel)
							end
						end
						local score = math.min(behind, 600) + 0.5 * math.min(ahead, 220) + (if lane == 3 then 25 else 0)
						if behind > 150 and ahead > 45 and score > bestScore then
							bestScore = score
							local p, tx, tz = r:at(s)
							local at = p + Vector3.new(-tz, 0, tx) * Road.LANES[lane]
							best = CFrame.lookAt(at, at + Vector3.new(tx, 0, tz))
						end
					end
				end
			end
			s += 30
		end
	end
	Core.debug.startScore = bestScore
	return best
end

---------------------------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------------------------
local function flipNow(egoM: any, tracks: any, now: number, force: string?): boolean
	local car = myCar()
	local dc = ctl.Drive
	local sim = dc and dc.sim()
	local a = sim and sim.arcade
	if not car or not a or a.flipping or not a.grounded or (now - main.flipAt < FLIP_GAP and not force) then
		return false
	end
	if egoM.vs < 45 then
		return false
	end
	local g = a.g or 90
	local boxed = main.plan and main.plan.boxed
	local style = now >= main.styleAt
	if not force and not (boxed or style) then
		return false
	end
	local f = nil
	if force ~= "side" then
		f = Planner.backFlip(road, egoM, tracks, g)
	end
	if force == "side" or (not force and style and (not f or math.random() < 0.35)) then
		f = Planner.sideFlip(road, egoM, tracks, g) or f
	end
	if not f then
		return false
	end
	local top = car:GetAttribute("TopSpeed") or 120
	local ch = car.PrimaryPart
	if Arcade.flip(a, f.fwd, f.side, top, f.push) then
		main.flipAt = now
		main.styleAt = now + STYLE_MIN + math.random() * (STYLE_MAX - STYLE_MIN)
		main.plan = nil
		table.insert(Core.metrics.flips, {
			t = now - Core.metrics.t0,
			kind = f.kind,
			need = boxed == true,
			startY = ch.Position.Y,
			peakY = ch.Position.Y,
			pLong = f.pLong,
			pLat = f.pLat,
			landD = f.landD,
			d = egoM.d,
			s = egoM.s,
			v = egoM.vs,
		})
		Core.debug.lastFlip = f
		return true
	end
	return false
end

local function planAll(now: number)
	local tc = ctl.Traffic
	local dc = ctl.Drive
	local car = myCar()
	local ch = car and car.PrimaryPart
	if not ch or not road then
		return
	end
	local tplan = tc and tc.plan()
	local t0 = os.clock()
	local t0s = workspace:GetServerTimeNow()
	local sRef, dMain, idx = road:project(ch.Position, main.hint)
	main.hint = idx
	local top, cap = carLimits(car)
	local speed = ch.AssemblyLinearVelocity.Magnitude
	-- only the traffic the bots can meet within the horizon: ahead, what they gain on it at full BOOST;
	-- behind, what comes up on them while they are slower than it (a standing start)
	local speed0 = math.max(0, ch.AssemblyLinearVelocity:Dot(ch.CFrame.LookVector))
	local ahead = math.max(260, (cap - 80) * Planner.P.H + 120) + (if lead then CC.LeadGap + 80 else 0)
	local behind = math.max(70, (100 - speed0) * Planner.P.H + 70)
	local center = ch.Position + ch.CFrame.LookVector * ((ahead - behind) / 2)
	local botOn = state.phase == "on"
	local dcState = dc.state()
	local egoM = egoFrom(main, ch, sRef, top, cap, dcState.boostMeter or 0, dcState.boostActive == true)
	local minD = egoM.d
	if lead and lead.rig.chassis then
		local _, ld = road:project(lead.rig.chassis.Position, lead.hint)
		minD = math.min(minD, ld)
	end
	local tracks = Planner.tracks(road, tplan, sRef, center, t0s, (ahead + behind) / 2 + 60, ahead, behind, hints, minD)
	Core.metrics.tracksMs = (Core.metrics.tracksMs or 0) + (os.clock() - t0) * 1000
	-- the lead car first (it sees the bot car's last plan, or your car driven straight on)
	local leadTrack = nil
	if lead and lead.rig.chassis and lead.rig.chassis.Parent then
		local lch = lead.rig.chassis
		local ltop, lcap = carLimits(lead.rig.model)
		local egoL = egoFrom(lead, lch, sRef, ltop, lcap, lead.rig:boostMeter(), lead.rig.boost.active)
		local others = table.clone(tracks)
		local mt = if botOn and main.plan then Planner.agentTrack(road, main.plan, now, sRef, "main") else Planner.carTrack(0, egoM.d, egoM.vs, "main")
		if mt then
			table.insert(others, mt)
		end
		-- its pace keeps the car behind it LeadGap studs back, bumper to bumper (user: "car in front needs
		-- to be much closer to my car"): on ahead while that car is right behind, easing off as it drops
		-- back; never under traffic's speed (traffic would drive through it)
		local gap = egoL.base - Planner.EGO_HL * 2
		local want = math.clamp(egoM.vs + (CC.LeadGap + 8 - gap) * 0.7, 105, CC.LeadSpeedShare * lcap)
		lead.plan = Planner.plan(road, egoL, others, { t0 = now, prevDT = lead.prevDT, wantSpeed = want })
		lead.prevDT = lead.plan.dT
		lead.planAt = now
		leadTrack = Planner.agentTrack(road, lead.plan, now, sRef, "lead")
		Core.metrics.leadTime += PLAN_EVERY
		Core.metrics.leadGapSum += gap
		Core.metrics.leadGapN += 1
	end
	if botOn and not (dc.sim() and dc.sim().arcade and dc.sim().arcade.flipping) then
		local others = tracks
		local ctx: any = { t0 = now, prevDT = main.prevDT }
		if leadTrack then
			others = table.clone(tracks)
			table.insert(others, leadTrack)
			ctx.follow = { track = leadTrack, gap = CC.LeadGap }
		end
		main.plan = Planner.plan(road, egoM, others, ctx)
		main.prevDT = main.plan.dT
		main.planAt = now
		local pl = main.plan
		if pl.boxed then
			Core.metrics.boxed += 1
		end
		logPlan({
			t = now - Core.metrics.t0, s = egoM.s, d = egoM.d, vs = egoM.vs, vd = egoM.vd, dT = pl.dT, T = pl.T, vT = pl.vT,
			boost = pl.boost, boxed = pl.boxed, cost = pl.cost, hit = pl.hitAt, n = pl.checked, tracks = #others,
			via = pl.via, lane = pl.lane,
		})
		flipNow(egoM, others, now, nil)
	end
	local ms = (os.clock() - t0) * 1000
	local m = Core.metrics
	m.plans += 1
	m.planMs += ms
	m.planMsMax = math.max(m.planMsMax, ms)
	Core.debug.tracks = #tracks
	Core.debug.egoM = egoM
end

---------------------------------------------------------------------------------------------
-- The lead car
---------------------------------------------------------------------------------------------
local function contentAttrs(): { [string]: any }
	local equipped = { Wing = CC.Look.Wing }
	local out: { [string]: any } = Config.lookAttributes(equipped)
	local s = Config.stats(CC.MaxLevels, { Engine = CC.MaxEngine, Wing = CC.Look.Wing })
	out.TopSpeed = CC.TopSpeed or s.topSpeed
	out.Accel = s.accel
	out.GripScale = s.grip
	out.BoostSeconds = s.boostSeconds
	out.FlySeconds = s.flySeconds
	out.JetRecharge = s.jetRecharge
	out.Owner = CC.LeadOwner
	return out
end

local function spawnLead(): boolean
	local car = myCar()
	local ch = car and car.PrimaryPart
	if not ch then
		return false
	end
	local on, fwd = onRing(ch.Position, ch.CFrame.LookVector)
	if not on then
		return false
	end
	road = Road.get(fwd)
	local s, d = road:project(ch.Position)
	local v = ch.AssemblyLinearVelocity
	local _, tx, tz = road:at(s)
	local vs = math.max(0, v.X * tx + v.Z * tz)
	-- a clear spot ahead: my lane first, then the others, LeadGap .. +60 studs on
	local tplan = ctl.Traffic.plan()
	local t0s = workspace:GetServerTimeNow()
	local tracks = Planner.tracks(road, tplan, s, ch.Position, t0s, 500, 400, 100, hints)
	local lane0 = Planner.laneOf(d)
	local order = { lane0, if lane0 == 2 then 1 else 2, if lane0 == 3 then 1 else 3 }
	for _, extra in { 0, 20, 40, 60 } do
		for _, lane in order do
			local base = CC.LeadGap + Planner.EGO_HL * 2 + extra
			local dd = Road.LANES[lane]
			local fake = { base = base, d = dd, vs = vs, vd = 0 }
			local ok = true
			for _, tr in tracks do
				for k = 1, tr.n do
					local t = (k - 1) * Planner.P.DT
					if math.abs(tr.s[k] - (base + vs * t)) < 30 and math.abs(tr.d[k] - dd) < 9 then
						ok = false
						break
					end
				end
				if not ok then
					break
				end
			end
			if ok then
				local p, ttx, ttz = road:at(s + base)
				local at = p + Vector3.new(-ttz, 0, ttx) * dd
				local ride = car:GetAttribute("RideHeight") or 1.85
				local look = Vector3.new(ttx, 0, ttz)
				local cf = CFrame.lookAt(at, at + look) + Vector3.new(0, ride + 0.4, 0)
				local rig = LeadRig.new(cf, look * vs, contentAttrs())
				lead = { rig = rig, pilot = Pilot.new(), plan = nil, planAt = 0, hint = nil, prevDT = dd }
				Core.debug.leadSpawn = { lane = lane, base = base, vs = vs }
				return true
			end
		end
	end
	return false
end

local function removeLead()
	if lead then
		lead.rig:destroy()
		lead = nil
	end
end

---------------------------------------------------------------------------------------------
-- RAIL: on the ground the car is pulled onto its planned line every physics step (user: "we can add
-- our own driving system/code for you to drive perfectly and make it look cool"; steering the physics
-- like a player slid it off the line in the Ring's corners, into the wall and over the yellow line).
-- Its flat velocity becomes the line's (along + across) plus a pull back onto it, its yaw rate the
-- line's own turn plus a pull onto its heading; up / down, pitch and roll stay the physics' own
-- (suspension, bumps, landings), and every assembly of the rig moves together (Arcade's addVelocity /
-- addSpin way), so the wheels and body stay one car. The wheels still get the pilot's steering and
-- gas (they turn and spin with the line, the motor sounds right). Off while flipping or in the air.
---------------------------------------------------------------------------------------------
-- ACCEL: the most it may change the car's flat velocity (studs/s per s); MAX_YAW_ACC the yaw rate's
local RAIL = { K_POS = 6, K_HEAD = 9, MAX_TURN = 2.5, ACCEL = 260, MAX_YAW_ACC = 12 }
Core.RAIL = RAIL

-- the rig's moving parts (heavy parts only), read once; their assembly roots are looked up every
-- step (a root can change: seating someone, a weld) so no assembly is pushed twice
local function rigParts(model: Model, cache: any): { BasePart }
	if cache.model ~= model or not cache.parts or os.clock() - (cache.at or 0) > 5 then
		local parts = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and not p.Massless then
				table.insert(parts, p)
			end
		end
		cache.model, cache.parts, cache.at = model, parts, os.clock()
	end
	return cache.parts
end

local function railStep(agent: any, model: Model, arcade: any, dt: number)
	local plan = agent.plan
	local ch = model.PrimaryPart
	if not plan or not ch or not arcade or arcade.flipping or not arcade.grounded or ch.Anchored then
		return
	end
	if os.clock() < (arcade.wreckUntil or 0) then
		return
	end
	local tau = os.clock() - plan.t0 + dt
	local s = plan.s0 + Planner.sAt(plan, tau)
	local d, vd = Planner.dAt(plan, tau)
	local vs = Planner.vAt(plan, tau)
	local p, tx, tz = road:at(s)
	local t = Vector3.new(tx, 0, tz)
	local r = Vector3.new(-tz, 0, tx)
	local pos = ch.Position
	local want = p + r * d
	local err = Vector3.new(want.X - pos.X, 0, want.Z - pos.Z)
	if err.Magnitude > 25 then
		return -- far off the line (just landed, put back): let the next plan start from here
	end
	local vDes = t * vs + r * vd + err * RAIL.K_POS
	-- never past the bot's pace (BOOST's), whatever the line says
	local _, capV = carLimits(model)
	if vDes.Magnitude > capV + 8 then
		vDes = vDes.Unit * (capV + 8)
	end
	-- yaw: the line's own turn (the road's bend at this offset) + onto the line's heading
	local _, _, idx = road:project(pos, agent.railHint)
	agent.railHint = idx
	local K = road.K[idx] or 0
	local kd = K / math.max(0.2, 1 - K * d)
	local look = ch.CFrame.LookVector
	local lf = Vector3.new(look.X, 0, look.Z)
	local hd = Vector3.new(vDes.X, 0, vDes.Z)
	local yawW = -vs * kd -- (+ about world up = turning left; K + = bending right)
	if lf.Magnitude > 0.2 and hd.Magnitude > 1 then
		lf, hd = lf.Unit, hd.Unit
		local ang = math.atan2(lf:Cross(hd).Y, lf:Dot(hd))
		yawW += math.clamp(ang * RAIL.K_HEAD, -RAIL.MAX_TURN, RAIL.MAX_TURN)
	end
	local v = ch.AssemblyLinearVelocity
	local w = ch.AssemblyAngularVelocity
	local dv = Vector3.new(vDes.X - v.X, 0, vDes.Z - v.Z)
	local maxDv = RAIL.ACCEL * dt
	if dv.Magnitude > maxDv then
		dv = dv.Unit * maxDv
	end
	local dw = Vector3.new(0, math.clamp(yawW - w.Y, -RAIL.MAX_YAW_ACC * dt, RAIL.MAX_YAW_ACC * dt), 0)
	local center = ch.AssemblyCenterOfMass
	agent.railCache = agent.railCache or {}
	local seen = {}
	for _, p in rigParts(model, agent.railCache) do
		local root = p.Parent and p.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			root.AssemblyLinearVelocity += dv + dw:Cross(root.AssemblyCenterOfMass - center)
			root.AssemblyAngularVelocity += dw
		end
	end
	arcade.lastVel = ch.AssemblyLinearVelocity -- (our own change: not an impact)
end

---------------------------------------------------------------------------------------------
-- Stuck: stopped while it wants to drive, turned across the road or on its side for STUCK_AFTER s
-- (a spin into a wall, a bad landing): put back in the clearest lane 25 studs on, facing along the
-- road (the bot car by the server's VehicleService:teleport, the lead car here)
---------------------------------------------------------------------------------------------
local function putBackSpot(agent: any, ch: BasePart): CFrame
	local s = road:project(ch.Position, agent.hint)
	local p, tx, tz = road:at(s + 25)
	local tplan = ctl.Traffic and ctl.Traffic.plan()
	local t0s = workspace:GetServerTimeNow()
	local best, bestGap = nil, -1
	for lane = 1, 3 do
		local at = p + Vector3.new(-tz, 0, tx) * Road.LANES[lane]
		local gap = math.huge
		if tplan then
			for _, later in { 0.4, 1.1, 1.8 } do
				for _, q in Traffic.query(tplan, at, 90, t0s + later) do
					gap = math.min(gap, q.dist)
				end
			end
		end
		if gap > bestGap then
			bestGap, best = gap, CFrame.lookAt(at, at + Vector3.new(tx, 0, tz))
		end
	end
	return best :: CFrame
end

local function stuck(agent: any, ch: BasePart, dt: number, now: number, flipping: boolean): boolean
	local s = road:project(ch.Position, agent.hint)
	local _, tx, tz = road:at(s)
	local cf = ch.CFrame
	local along = cf.LookVector.X * tx + cf.LookVector.Z * tz
	local wantGo = agent.plan ~= nil and (agent.plan.vT or 0) > 30
	local bad = (ch.AssemblyLinearVelocity.Magnitude < 8 and wantGo) or along < 0.5 or cf.UpVector.Y < 0.4
	if bad and not flipping then
		agent.stuckFor = (agent.stuckFor or 0) + dt
	else
		agent.stuckFor = 0
	end
	if agent.stuckFor > STUCK_AFTER and now - (agent.unstuckAt or -math.huge) > UNSTICK_GAP then
		agent.stuckFor = 0
		agent.unstuckAt = now
		Core.metrics.unsticks = (Core.metrics.unsticks or 0) + 1
		return true
	end
	return false
end

---------------------------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------------------------
-- (only the input table this bot put there is ever cleared: Takes drives the car with its own)
local ownInput: any = nil
local function setInputs(inp: any?)
	local dc = ctl.Drive
	if not dc then
		return
	end
	if inp then
		local dbg = ownInput or {}
		dbg.axis, dbg.steer, dbg.pitch, dbg.handbrake, dbg.boost, dbg.fly = inp.axis, inp.steer, 0, inp.handbrake == true, inp.boost == true, false
		ownInput = dbg
		dc.debugInput = dbg
	elseif ownInput then
		if dc.debugInput == ownInput then
			dc.debugInput = nil
		end
		ownInput = nil
	end
end

local function heartbeat(dt: number)
	local now = os.clock()
	local car = myCar()
	local ch = car and car.PrimaryPart
	-- start / stop
	if state.phase == "starting" then
		if riding() and ch and not ch.Anchored and car:GetAttribute("TopSpeed") then
			local on, fwd = onRing(ch.Position, ch.CFrame.LookVector)
			if on then
				road = Road.get(fwd)
				state.phase = "on"
				main.plan, main.prevDT, main.hint = nil, nil, nil
				main.styleAt = now + STYLE_MIN
				Core.changed:Fire()
			end
		elseif now - (state.startAt or now) > START_WAIT then
			state.phase = "off"
			state.bot = false
			Core.changed:Fire()
		end
	elseif state.phase == "on" and (not riding() or not ch) then
		-- you got out (EXIT), or the car went away: the bot stops
		state.phase = "off"
		state.bot = false
		setInputs(nil)
		remote:FireServer("ride", false)
		Core.changed:Fire()
	end
	if lead and (not lead.rig.model.Parent or not ch) then
		removeLead()
		state.lead = false
		Core.changed:Fire()
	end
	local active = state.phase == "on" or lead ~= nil
	if not active or not ch then
		if state.phase ~= "on" then
			setInputs(nil)
		end
		return
	end
	if not road then
		local _, fwd = onRing(ch.Position, ch.CFrame.LookVector)
		road = Road.get(fwd)
	end
	if now - math.max(main.planAt, if lead then lead.planAt else 0) >= PLAN_EVERY or (state.phase == "on" and not main.plan) then
		planAll(now)
	end
	local m = Core.metrics
	if state.phase == "on" then
		local top = carLimits(car)
		local sim = ctl.Drive.sim()
		local a = sim and sim.arcade
		local flipping = a and a.flipping
		if flipping then
			-- in the air: wheel straight, foot down, no BOOST; note the hop for the report
			setInputs({ axis = 1, steer = 0, boost = false })
			local f = m.flips[#m.flips]
			if f then
				f.peakY = math.max(f.peakY, ch.Position.Y)
			end
		elseif main.plan then
			local inp = main.pilot:step(dt, road, carInfo(ch, top), main.plan, now)
			setInputs(inp)
			local f = m.flips[#m.flips]
			if f and not f.landT and a and a.grounded and now - main.flipAt > 0.3 then
				f.landT = now - m.t0 - f.t
				f.landUp = ch.CFrame.UpVector.Y
			end
		else
			setInputs({ axis = 0, steer = 0, boost = false })
		end
		local v = ch.AssemblyLinearVelocity.Magnitude
		m.time += dt
		m.dist += v * dt
		m.maxSpeed = math.max(m.maxSpeed, v)
		watchCar("main", car, dt)
		if stuck(main, ch, dt, now, flipping ~= nil) then
			remote:FireServer("unstick", putBackSpot(main, ch))
			main.plan = nil
		end
	end
	if lead and lead.plan then
		local lch = lead.rig.chassis
		local ltop = carLimits(lead.rig.model)
		lead.rig:setInput(lead.pilot:step(dt, road, carInfo(lch, ltop), lead.plan, now))
		watchCar("lead", lead.rig.model, dt)
		if stuck(lead, lch, dt, now, lead.rig.arcade.flipping ~= nil) then
			lead.rig:place(putBackSpot(lead, lch))
			lead.plan = nil
		end
	end
end

---------------------------------------------------------------------------------------------
-- Buttons (the panel) and test hooks
---------------------------------------------------------------------------------------------
function Core.setBot(on: boolean)
	if on then
		if state.phase ~= "off" then
			return
		end
		state.bot = true
		state.phase = "starting"
		state.startAt = os.clock()
		local tut = ctl.Tutorial
		if tut and player:GetAttribute("TutorialActive") == true then
			pcall(tut.skip)
		end
		local spot = nil
		local car = myCar()
		local ch = car and car.PrimaryPart
		if not ch or not onRing(ch.Position, ch.CFrame.LookVector) then
			spot = pickStart()
		end
		Core.debug.startSpot = spot
		remote:FireServer("ride", true, { spot = spot, max = state.max, driver = state.driver })
	else
		state.bot = false
		state.phase = "off"
		setInputs(nil)
		main.plan = nil
		remote:FireServer("ride", false)
	end
	Core.changed:Fire()
end

function Core.setLead(on: boolean)
	if on then
		if not lead then
			state.lead = spawnLead()
		end
	else
		removeLead()
		state.lead = false
	end
	Core.changed:Fire()
	return state.lead
end

function Core.setFlips(on: boolean)
	state.flips = on == true
	Core.changed:Fire()
end

function Core.setMax(on: boolean)
	state.max = on == true
	remote:FireServer("max", state.max)
	Core.changed:Fire()
end

function Core.setDriver(on: boolean)
	state.driver = on == true
	remote:FireServer("driver", state.driver)
	Core.changed:Fire()
end

-- tests: a flip now if one fits ("back" / "side"), true when it started
function Core.flipNow(kind: string?): boolean
	local egoM = Core.debug.egoM
	local car = myCar()
	if not egoM or not car then
		return false
	end
	local ch = car.PrimaryPart
	local top, cap = carLimits(car)
	local sRef = road:project(ch.Position, main.hint)
	local tc = ctl.Traffic
	local t0s = workspace:GetServerTimeNow()
	local tracks = Planner.tracks(road, tc.plan(), sRef, ch.Position, t0s, 400, 300, 100, hints)
	local dcState = ctl.Drive.state()
	local ego = egoFrom(main, ch, sRef, top, cap, dcState.boostMeter or 0, dcState.boostActive == true)
	return flipNow(ego, tracks, os.clock(), kind or "back")
end

function Core.road()
	return road
end

function Core.lead()
	return lead
end

function Core.main()
	return main
end

function Core.init(controllers: any)
	ctl = controllers
	remote.OnClientEvent:Connect(function(what, ok)
		if what == "ride" and ok == false and state.phase == "starting" then
			state.phase = "off"
			state.bot = false
			Core.changed:Fire()
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(heartbeat, dt)
		if not ok then
			Core.debug.err = err
			if not Core.debug.warned then
				Core.debug.warned = true
				warn("[ContentBot]", err)
			end
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		if state.phase == "on" and road and RAIL.on ~= false then
			local car = myCar()
			local sim = ctl.Drive and ctl.Drive.sim()
			if car and sim then
				local ok, err = pcall(railStep, main, car, sim.arcade, dt)
				if not ok and not Core.debug.railWarned then
					Core.debug.railWarned = true
					warn("[ContentBot] rail:", err)
				end
			end
		end
		if lead then
			local ok, err = pcall(lead.rig.step, lead.rig, dt)
			if ok and road and RAIL.on ~= false then
				ok, err = pcall(railStep, lead, lead.rig.model, lead.rig.arcade, dt)
			end
			if not ok and not Core.debug.leadWarned then
				Core.debug.leadWarned = true
				warn("[ContentBot] lead:", err)
			end
		end
	end)
end

return Core
