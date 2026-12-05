--!nonstrict
-- AChassis/Ledge (owning client): the car rolls up the small steps the city is full of
-- (2026-10-23, user: "the streets are a little high up, make it so the car can easily drive
-- up and on those ledges"). Numbers: DriveConfig.AChassis.Ledge.
-- Why it is needed: the tyres (radius 1.3) climb ~0.6 on their own and the body's box sits
-- 0.9 above the road with a square nose, so a 0.8-1.5 slab edge stops or bounces the car.
-- How: each frame on the ground, every tyre looks ahead along the travel direction (LookTime
-- of travel) at two heights above its own ground. A near-vertical face standing on the car's
-- own level (its foot within FootTolerance of the tyres) with a walkable top MinStep..MaxStep
-- above that foot, free space over its edge (else it is a wall) and a top at least TopDepth
-- deep (a ledge, never a barrier, a median or a coping; 2026-11-07: that was only checked over
-- CurbMax, and the height was read from the tyre, so a barrier seen from a road falling toward
-- it read as a kerb: the invisible walls in turns) is a step. Met at a shallow angle (under
-- GuardSin) while the car turns or steers away from it, it is not (2026-11-07). It gets a short
-- invisible ramp (AChassis/Assist: only this car's tyres touch it, the body passes through)
-- spanning where the wheels will cross the edge, its foot on the ground where it starts (it
-- spans the shallow ditch in front of most road slabs), laid before the tyres get there:
-- gentle at speed (the car rises at RiseSpeed studs/s at most: no launch), up to SlopeMax
-- when slow (the nose, 2.9 ahead of the axle and 0.9 up, clears it). It never cuts into a
-- tyre; a car already close gets a steeper one (kerbs) or none, and an axle pressed against
-- the step with the gas on and not climbing is lifted onto it (the caller applies
-- Ledge.step's return value). Never a step: Breakable props, Stick / Ramp stunt pieces,
-- terrain.
--
-- API: Ledge.new() -> L ; Ledge.reset(L)
--      Ledge.step(L, a, input) -> pop?   a = the Arcade state; input.gas -1..1, input.gear
--         pop = { pivot = Vector3, lead = Vector3, up = studs/s, push = Vector3 }: lift the
--         leading axle (lead) at `up`, turning about the trailing one (pivot)
--      Ledge.update(L, a)  ramps the car has left behind are cleared

local CollectionService = game:GetService("CollectionService")

local cfgAll = require(script.Parent.Parent:WaitForChild("DriveConfig"))
local K = cfgAll.AChassis.Ledge
local Assist = require(script.Parent:WaitForChild("Assist"))

local Ledge = {}
local Y = Vector3.yAxis
local DOWN = Vector3.new(0, -1, 0)

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude < 1e-4 then nil else f.Unit
end

-- never a step: breakable props (they snap when hit), stunt pieces, terrain
local function excluded(inst: Instance): boolean
	if inst:IsA("Terrain") then
		return true
	end
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if CollectionService:HasTag(cur, "Breakable") or CollectionService:HasTag(cur, "Stick") or CollectionService:HasTag(cur, "Ramp") then
			return true
		end
		cur = cur.Parent
	end
	return false
end

function Ledge.new()
	return { stallSince = nil, popUntil = 0, made = 0, pops = 0 }
end

function Ledge.reset(L)
	L.stallSince = nil
end

-- The step at a face hit q (outward normal nf) for a tyre on ground yLow: (top, h, yFoot) or nil.
-- 2026-11-07 (user: "during the map there is a bunch of random invisible barriers in road during turns you hit when on
-- road", "can you get rid of all of them", "there must be a recurring theme or framework causing this issue"; caught in
-- their own COAST race: a 3.26-tall ramp laid up the East Viaduct's barrier on its falling curve, the car 150 -> 17
-- studs/s against it): the step's height is measured from the ground AT ITS FACE (yFoot), which must be the car's own
-- level (FootTolerance), not from the tyre. From a tyre higher up a road that falls toward a barrier (the viaduct's
-- curves, a banked corner, a ramp down) the barrier's top read as a kerb and got a ramp in the road. And EVERY step must
-- have a top to drive onto, TopDepth deep (it was only the steps over CurbMax): a barrier, the median, a wall's coping
-- is a thin top (2 studs), never a step at any height.
local function readStep(params: RaycastParams, q: Vector3, nf: Vector3, yLow: number)
	-- the ground right in front of the face: the step's own foot, on the car's level
	local footFrom = Vector3.new(q.X, q.Y + 0.1, q.Z) + nf * K.FootOut
	local foot = workspace:Raycast(footFrom, DOWN * (footFrom.Y - yLow + K.FootTolerance + 0.2), params)
	if not foot or foot.Normal.Y < K.TopMinY then
		return nil
	end
	local yFoot = foot.Position.Y
	if math.abs(yFoot - yLow) > K.FootTolerance then
		return nil
	end
	local yc = yFoot + K.MaxStep + K.ClearAbove
	local edge = Vector3.new(q.X, yc, q.Z)
	-- free space above MaxStep over the edge and the top behind it: a step, not a wall
	local wall = workspace:Raycast(edge + nf * 1.0, -nf * (1.0 + K.TopDepth + 0.5), params)
	if wall and not excluded(wall.Instance) then
		return nil
	end
	local top = workspace:Raycast(edge - nf * K.EdgeIn, DOWN * (K.MaxStep + K.ClearAbove + 0.6), params)
	if not top or top.Normal.Y < K.TopMinY or excluded(top.Instance) then
		return nil
	end
	local h = top.Position.Y - yFoot
	if h < K.MinStep or h > K.MaxStep then
		return nil
	end
	-- a ledge you can drive onto (a sidewalk, a road slab, a plaza), not a barrier, a median or a wall's coping
	local deep = workspace:Raycast(edge - nf * K.TopDepth, DOWN * (K.MaxStep + K.ClearAbove + 0.9), params)
	if not deep or deep.Normal.Y < K.TopMinY or math.abs(deep.Position.Y - top.Position.Y) > K.TopTolerance then
		return nil
	end
	return top, h, yFoot
end

-- Does a ramp of length len (from the edge q, normal nf, along e over [s0, s1]) fit under
-- the car right now? Only the tyres touch it (the body passes through it), so every tyre
-- must keep (almost) its radius off its slope.
local function fits(a, q: Vector3, nf: Vector3, e: Vector3, s0: number, s1: number, yLow: number, h: number, len: number): boolean
	local r = a.tune.Rig.WheelRadius
	local top = Vector3.new(q.X, yLow + h, q.Z)
	local nr = (Y * len + nf * h).Unit
	for _, w in a.wheels do
		local c = w.Position
		local rel = c - top
		local p, s = rel:Dot(nf), rel:Dot(e)
		if p > 0 and p < len + r and s > s0 - 0.8 and s < s1 + 0.8 then
			if rel:Dot(nr) < r - 0.06 then
				return false
			end
		end
	end
	return true
end

-- Lay a ramp in front of the step. Returns true when one is there for the car now.
local function plan(L, a, q: Vector3, nf: Vector3, yLow: number, h: number, dir: Vector3, vel: Vector3, params: RaycastParams): boolean
	local as = a.assist
	local e = nf:Cross(Y).Unit
	local up = a.chassis.CFrame.UpVector
	local r = a.tune.Rig.WheelRadius
	-- where the wheels' paths cross the edge
	local dn = -dir:Dot(nf)
	local s0, s1 = math.huge, -math.huge
	for _, w in a.wheels do
		local c = w.Position - up * r
		local p = (c - q):Dot(nf)
		local t = if dn > 0.05 then math.max(p, 0) / dn else 0
		local s = (c + dir * t - q):Dot(e)
		s0, s1 = math.min(s0, s), math.max(s1, s)
	end
	s0 -= K.SpanMargin
	s1 += K.SpanMargin
	if s1 - s0 > K.SpanMax then
		-- very oblique: the first stretch of the crossing (the rest gets its own ramp later)
		if dir:Dot(e) >= 0 then
			s1 = s0 + K.SpanMax
		else
			s0 = s1 - K.SpanMax
		end
	end
	-- the step must be there along the whole span (driveways, corners, gaps): shrink to it
	local function topAt(s: number): boolean
		local p = q + e * s
		local res = workspace:Raycast(Vector3.new(p.X, yLow + K.MaxStep + K.ClearAbove, p.Z) - nf * K.EdgeIn, DOWN * (K.MaxStep + K.ClearAbove + 0.6), params)
		return res ~= nil and math.abs(res.Position.Y - (yLow + h)) < K.TopTolerance and res.Normal.Y >= K.TopMinY
	end
	local hitS = 0 -- the probe's own hit point is on the step
	for _ = 1, 3 do
		if topAt(s0) then
			break
		end
		s0 = (s0 + hitS) / 2
	end
	for _ = 1, 3 do
		if topAt(s1) then
			break
		end
		s1 = (s1 + hitS) / 2
	end
	if s1 - s0 < 3 then
		return false
	end
	local sm = (s0 + s1) / 2
	local yTop = yLow + h
	-- the ramp starts on the ground where it begins (road edges often have a shallow ditch in
	-- front of the slab: the ramp spans it), so its foot is read there
	local function footAt(d: number): number
		local p = q + e * sm + nf * d
		local res = workspace:Raycast(Vector3.new(p.X, yTop + 0.5, p.Z), DOWN * (K.MaxStep + 6), params)
		return if res then math.min(res.Position.Y, yTop - K.MinStep) else yLow
	end
	-- ramp length: gentle at speed, steeper when slow, steeper still if the car is close
	local vIn = math.max(0, -vel:Dot(nf))
	local slope = math.clamp(math.atan(K.RiseSpeed / math.max(vIn, 0.5)), K.SlopeMin, K.SlopeMax)
	-- a tighter ramp when the car is already close; a step taller than the nose's clearance
	-- (0.9) can't take one steeper than SlopeMax+ (the nose would meet the face first)
	local minSlope = math.tan(if h > K.CurbMax then K.SlopeMax + math.rad(2.5) else K.SlopeTight)
	local len = h / math.tan(slope)
	local yB = footAt(len)
	len = (yTop - yB) / math.tan(slope)
	yB = footAt(len)
	while not fits(a, q, nf, e, s0, s1, yB, yTop - yB, len) do
		len *= 0.85
		yB = footAt(len)
		if (yTop - yB) / len > minSlope then
			return false
		end
	end
	local rise = yTop - yB
	-- (2026-11-07) never taller than a step can be: a foot that found lower ground (the ramp running back off an edge,
	-- over a drop) would make a wall of it (the viaduct's ramp was 3.26 tall)
	if rise > K.MaxStep + K.RiseSlack then
		return false
	end
	local base = q + e * sm
	base = Vector3.new(base.X, yB, base.Z)
	-- WedgePart: high end at +Z (back), low end toward LookVector: the back sits on the step's
	-- face, the low edge faces the car; 0.02 over the top so no lip is left at the edge
	local size = Vector3.new(s1 - s0, rise + 0.02, len)
	local center = base + nf * (len / 2) + Y * (size.Y / 2)
	local part = Assist.part(as, size, CFrame.lookAt(center, center + nf), "WedgePart")
	Assist.add(as, "ledge", { part }, { q = q, nf = nf, e = e, s0 = s0, s1 = s1, len = len, h = rise, yLow = yB, slope = math.atan(rise / len) }, nil)
	L.made += 1
	return true
end

-- Ramps the car has climbed, passed or turned away from go.
function Ledge.update(L, a)
	local as = a.assist
	if not as then
		return
	end
	local now = os.clock()
	local up = a.chassis.CFrame.UpVector
	local r = a.tune.Rig.WheelRadius
	for _, item in Assist.list(as, "ledge") do
		local d = item.data
		local on, past, nearest = false, true, math.huge
		for _, w in a.wheels do
			local c = w.Position - up * r
			local rel = c - d.q
			local p, s = rel:Dot(d.nf), rel:Dot(d.e)
			if p > -0.5 then
				past = false
			end
			if p > -1 and p < d.len + 1.5 and s > d.s0 - 1.5 and s < d.s1 + 1.5 then
				on = true
			end
			nearest = math.min(nearest, p)
		end
		if on then
			item.onAt = now
		end
		local idle = now - (item.onAt or item.born)
		if (past and idle > 0.4) or (not on and idle > 1 and (nearest > d.len + 30 or now - item.born > K.Life)) then
			Assist.remove(as, item)
		end
	end
end

function Ledge.step(L, a, input)
	if not K.Enabled or not a.assist then
		return nil
	end
	Ledge.update(L, a)
	local now = os.clock()
	local ch = a.chassis
	local cf = ch.CFrame
	local up = cf.UpVector
	if not a.grounded or a.stickActive or a.flying or now < a.wreckUntil or up.Y < 0.75 or not Assist.ready() then
		L.stallSince = nil
		return nil
	end
	local vel = ch.AssemblyLinearVelocity
	local vh = Vector3.new(vel.X, 0, vel.Z)
	local fwd = flat(cf.LookVector) or Vector3.new(0, 0, -1)
	local gas = (input and input.gas) or 0
	local gear = (input and input.gear) or 1
	local dir, spd
	if vh.Magnitude > K.MinMove then
		dir, spd = vh.Unit, vh.Magnitude
	elseif gas > 0.25 and gear >= 0 then
		dir, spd = fwd, 0
	elseif gas < -0.25 and gear < 0 then
		dir, spd = -fwd, 0
	else
		L.stallSince = nil
		return nil
	end
	local params = a.rayParams
	local r = a.tune.Rig.WheelRadius
	local frontLeads = dir:Dot(fwd) >= 0
	-- look for a step's face ahead of every tyre (the trailing pair meets it after the
	-- leading pair has climbed it)
	local look = math.clamp(spd * K.LookTime, K.LookMin, K.LookMax) + r
	local best = nil
	for _, w in a.wheels do
		local hit = a.wheelHits and a.wheelHits[w]
		local gY = if hit then hit.Position.Y else w.Position.Y - r
		local base = Vector3.new(w.Position.X, gY, w.Position.Z)
		for _, hgt in K.ProbeHeights do
			local o = base + Y * hgt - dir * 0.3
			local res = workspace:Raycast(o, dir * (look + 0.3), params)
			if res and math.abs(res.Normal.Y) < K.FaceMaxY and res.Normal:Dot(dir) < -K.FaceMinFacing and not excluded(res.Instance) then
				if not best or res.Distance < best.res.Distance then
					best = { res = res, gY = gY, wheel = w }
				end
				break -- the lowest probe that finds a face decides for this tyre
			end
		end
	end
	if not best then
		L.stallSince = nil
		return nil
	end
	local q = best.res.Position
	local nf = flat(best.res.Normal)
	if not nf then
		return nil
	end
	local top, h, yFoot = readStep(params, q, nf, best.gY)
	if not top then
		L.stallSince = nil
		return nil
	end
	local vIn = -vel:Dot(nf)
	-- an axle pressed against the step with the gas on (a ramp couldn't be laid in time, or the
	-- car started there): lift that axle onto it, turning about the other one
	local stuckFront = string.sub(best.wheel.Name, 1, 1) == "F"
	local stuck, other = {}, {}
	for _, w in a.wheels do
		if (string.sub(w.Name, 1, 1) == "F") == stuckFront then
			table.insert(stuck, w)
		else
			table.insert(other, w)
		end
	end
	local function mid(list)
		local s = Vector3.zero
		for _, w in list do
			s += w.Position - up * r
		end
		return s / math.max(#list, 1)
	end
	local stuckP, otherP = mid(stuck), mid(other)
	local rig = a.tune.Rig
	-- what meets the step first ahead of that axle: the body's nose / tail (leading axle, a step
	-- taller than the body's clearance) or the tyre itself
	local reach = r + 0.6
	if stuckFront == frontLeads and h > K.CurbMax then
		reach = rig.Collider.Z / 2 - math.abs(if stuckFront then rig.FrontZ else rig.RearZ) + 0.8
	end
	local pushing = (frontLeads and gas > 0.3) or (not frontLeads and gas < -0.3)
	local climbing = false -- that axle is already on a ramp: it is getting up by itself
	for _, w in stuck do
		local hit = a.wheelHits and a.wheelHits[w]
		if hit and Assist.owns(a.assist, hit.Instance) then
			climbing = true
		end
	end
	if not climbing and (stuckP - q):Dot(nf) < reach and vIn < K.StallSpeed and spd < K.StallSpeed and pushing then
		L.stallSince = L.stallSince or now
		if now - L.stallSince > K.StallTime and now > L.popUntil then
			L.popUntil = now + K.PopCooldown
			L.stallSince = nil
			L.pops += 1
			local rise = math.max(h + K.PopClear - (stuckP.Y - yFoot), 0.3)
			return { pivot = otherP, lead = stuckP, up = math.sqrt(2 * a.g * rise), push = dir * K.PopPush }
		end
	else
		L.stallSince = nil
	end
	-- a ramp already covers this stretch of the edge: drive on (a much faster car than it was
	-- laid for gets a gentler one, if it has not reached it yet)
	for _, item in Assist.list(a.assist, "ledge") do
		local d = item.data
		if d.nf:Dot(nf) > 0.9 and math.abs((q - d.q):Dot(d.nf)) < 0.6 then
			local s = (q - d.q):Dot(d.e)
			if s > d.s0 - 1 and s < d.s1 + 1 then
				local tooSteep = math.tan(d.slope) * math.max(vIn, 0) > K.RiseSpeed * 1.8 and d.slope > K.SlopeMin + 0.01
				if tooSteep and not item.onAt and now - item.touched > 1 then
					Assist.remove(a.assist, item)
					break
				end
				return nil
			end
		end
	end
	-- (2026-11-07) a step met at a shallow angle while the car turns away from it (a kerb or a road edge running along a
	-- bend, a junction's corner): the straight line says the wheels cross it, the bend says they won't, and a ramp there
	-- is only something in the road for the turning car's tyres. Head-on, or turning into it: as before.
	local c = -dir:Dot(nf) -- sin of the angle off the face (1 = head-on)
	if c < K.GuardSin then
		local right = flat(cf.RightVector) or Vector3.new(1, 0, 0)
		local side = if right:Dot(-nf) >= 0 then 1 else -1 -- +1: the step is on the car's right
		local steer = (input and input.steer) or 0
		local yawToward = -ch.AssemblyAngularVelocity.Y * side -- rad/s turning towards the step
		if steer * side < -K.SteerAway or yawToward < -K.YawAway then
			return nil
		end
	end
	plan(L, a, q, nf, yFoot, h, dir, vel, params)
	return nil
end

return Ledge
