--!strict
--[[
	TrainService (2026-11-21, user: "also add a train on the traintracks -> train cant be device intensiuve or be hit off
	tracks either", and on the plan: the train blocks police too): the police cars against the freight train. The train
	itself never exists on the server: its place at any moment is Shared/Train's timetable (Train.at at
	workspace:GetServerTimeNow()), which every client draws for itself (Controllers/TrainController). Nothing is sent.
	Every number is in Shared/TrainConfig; the design contract is backups\2026-11-21-train\SPEC.md (section 3).

	Every Police.Rate s: the train's place now; for every cop of PoliceService:cops() (not anchored) whose box, projected
	on world X / Z from its chassis CFrame (Police.HalfWidth / HalfLength), is inside the train (Train.contact):
	  * its velocity is set so its speed away from the track (by the side its centre is on) is at least Train.respond's
	    outSpeed and, while the train moves, its speed along the train's direction of travel at least carry. Its speed
	    into the train goes with that; Y is never touched; written only when it changed.
	  * at most once per Police.HitCooldown s per cop, when the closing speed or the train's speed is Police.MinHitSpeed+,
	    PoliceService:trafficHit(cop, speed): the existing spin-out (it credits the chased player).
	A cop far from the train costs two subtractions. Nothing runs when TrainConfig.Enabled or Police.Enabled is false.

	The timetable: Train.new(TrafficService:plan()), made again when the plan object changes (at first the plan is not
	there yet: Train.new(nil), every delay 0), built off the main path with task.spawn.

	Test hooks: TrainService.debug() -> { hits = n, shoves = n }; TrainService._step(now) = one police pass at server time
	now (what the Heartbeat loop calls); TrainService._timetable() -> the tt in use.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrainConfig = require(Shared:WaitForChild("TrainConfig"))
local Train = require(Shared:WaitForChild("Train"))

local TrainService = {}

local C = TrainConfig
local PO = C.Police
local TX = C.Track.X
local HALF_L = C.Length / 2
local abs, sqrt, max = math.abs, math.sqrt, math.max

-- a cop whose centre is further than this from the train's box (along X, and along Z past its ends) can't touch it
local REACH = C.HalfWidth + sqrt(PO.HalfWidth * PO.HalfWidth + PO.HalfLength * PO.HalfLength)

local services: { [string]: any } = {}
local tt: any = nil
local ttPlan: any = nil -- the traffic plan the last build was for (nil = none yet)
local tried = false -- a build has been started at least once
local building = false
local lastHit: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any -- cop -> server time of its last trafficHit
local counts = { hits = 0, shoves = 0 }

local function enabled(): boolean
	return C.Enabled == true and PO.Enabled == true
end

local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

-- (re)make the timetable when the traffic plan first appears or changes; off the main path
local function timetable(): any
	local TS = svc("TrafficService")
	local plan = if TS and TS.plan then TS:plan() else nil
	if (not tried or plan ~= ttPlan) and not building then
		tried, ttPlan, building = true, plan, true
		task.spawn(function()
			local ok, made = pcall(Train.new, plan)
			if ok then
				tt = made
			else
				warn("[TrainService] timetable failed:", made) -- (not tried again for this plan; the last one stays)
			end
			building = false
		end)
	end
	return tt
end

local function step(now: number)
	if not enabled() then
		return
	end
	local t = timetable()
	local PS = svc("PoliceService")
	if not t or not PS or not PS.cops then
		return
	end
	local z, v, dir = Train.at(t, now)
	local zMid = z - HALF_L
	local reachZ = HALF_L + REACH
	for _, cop in PS:cops() do
		local ch = cop.chassis
		if not ch then
			continue
		end
		local pos: Vector3 = ch.Position
		local dx = pos.X - TX
		local dz = pos.Z - zMid
		if dx > REACH or dx < -REACH or dz > reachZ or dz < -reachZ or ch.Anchored then
			continue
		end
		-- the cop's box on world X / Z
		local cf: CFrame = ch.CFrame
		local r, l = cf.RightVector, cf.LookVector
		local ex = abs(r.X) * PO.HalfWidth + abs(l.X) * PO.HalfLength
		local ez = abs(r.Z) * PO.HalfWidth + abs(l.Z) * PO.HalfLength
		local hit, side, depth, front = Train.contact(pos.X, pos.Z, ex, ez, pos.Y, z, v, dir)
		if not hit then
			continue
		end
		local vel: Vector3 = ch.AssemblyLinearVelocity
		local outSpeed, carry = Train.respond(vel.X, vel.Z, side, depth, front, v, "cop")
		-- closing speed: into the train from its side, and (in its path) the train catching it up
		local intoX = max(-vel.X * side, 0)
		local intoZ = if front then max(abs(v) - vel.Z * dir, 0) else 0
		local closing = sqrt(intoX * intoX + intoZ * intoZ)
		local vx, vz = vel.X, vel.Z
		if vx * side < outSpeed then
			vx = side * outSpeed
		end
		if carry > 0 and vz * dir < carry then
			vz = dir * carry
		end
		if vx ~= vel.X or vz ~= vel.Z then
			ch.AssemblyLinearVelocity = Vector3.new(vx, vel.Y, vz)
			counts.shoves += 1
		end
		local speed = max(closing, abs(v))
		if speed >= PO.MinHitSpeed and now - (lastHit[cop] or -math.huge) >= PO.HitCooldown then
			lastHit[cop] = now
			counts.hits += 1
			local ok, err = pcall(PS.trafficHit, PS, cop, speed)
			if not ok then
				warn("[TrainService] trafficHit:", err)
			end
		end
	end
end

function TrainService.debug(): { hits: number, shoves: number }
	return { hits = counts.hits, shoves = counts.shoves }
end

TrainService._step = step

function TrainService._timetable(): any
	return tt
end

function TrainService:Init() end

function TrainService:Start()
	if not enabled() then
		return
	end
	timetable()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < PO.Rate then
			return
		end
		acc = 0
		local ok, err = pcall(step, workspace:GetServerTimeNow())
		if not ok then
			warn("[TrainService] police:", err)
		end
	end)
end

return TrainService
