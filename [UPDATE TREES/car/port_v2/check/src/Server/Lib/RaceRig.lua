--!strict
-- RaceRig (server agent, races local copy 2026-11-06): what a race does to one racer and puts back after.
--   prepare  at the count: police off (ChaseService:raceHold; never a chased or arrested player), the car's ground CFrame
--            saved (where they go back to), nothing moved yet
--   place    onto a grid slot (held still until GO) or back to a checkpoint: anyone else riding in the car out, the racer
--            out of another car, a fresh car if theirs is gone, an exact server teleport (no spawn guard: the track's own
--            arches and gates must not push the car off a sky road), back in the driver's seat, ghosted (FLY allowed on
--            every track since 2026-11-06: RaceNoFly is no longer set)
--   restore  ghost off, RaceNoFly off, attributes cleared, police mode back (a chase can start RaceConfig.PoliceGrace s
--            later), the car back where it was (the normal spawn guard there), seated, "end"
-- Ghosting: the car's body parts move from collision group "PlayerCars" to "RaceCars", which collides with what PlayerCars
-- collides with (the world, the track, Default) except every car group: PlayerCars, Police, RaceCars. The wheels stay in
-- "CarWheels" (world only) and the client's RideAssist helpers keep touching them. Traffic is client-side
-- (workspace.LocalTraffic, overlap tests in TrafficController): the client skips its traffic hits while its car has
-- RaceGhost (notes\server.md "What the client must do").

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("RaceConfig"))

local Rig = {}

local GROUP, BASE = "RaceCars", "PlayerCars"
local NOT_WITH = { PlayerCars = true, Police = true, RaceCars = true }
Rig.Group = GROUP

-- (Re)sets the RaceCars pairs: groups registered since the last race default to colliding with it.
function Rig.setupGroup()
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
			PhysicsService:RegisterCollisionGroup(GROUP)
		end
		local base = PhysicsService:IsCollisionGroupRegistered(BASE)
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			local name = g.name
			local on = not NOT_WITH[name] and (if base then PhysicsService:CollisionGroupsAreCollidable(BASE, name) else name == "Default")
			PhysicsService:CollisionGroupSetCollidable(GROUP, name, on)
		end
	end)
end

function Rig.ghost(car: Model, on: boolean)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			if on and d.CollisionGroup == BASE then
				d.CollisionGroup = GROUP
			elseif not on and d.CollisionGroup == GROUP then
				d.CollisionGroup = BASE
			end
		end
	end
	car:SetAttribute("RaceGhost", if on then true else nil)
end

-- The car's ground CFrame (VehicleService places a chassis RideHeight + 0.4 over the ground), facing flat.
function Rig.groundOf(car: Model): CFrame?
	local ch = car.PrimaryPart
	if not ch then
		return nil
	end
	local ride = tonumber(car:GetAttribute("RideHeight")) or 1.85
	local pos = ch.Position - Vector3.new(0, ride + 0.4, 0)
	local look = Vector3.new(ch.CFrame.LookVector.X, 0, ch.CFrame.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	return CFrame.lookAt(pos, pos + look)
end

local ATTRS = { "RaceState", "RaceId", "RaceTrack", "RaceNext", "RaceLap", "RacePos", "RaceCount", "RaceStartAt" }
function Rig.clearAttrs(ctx: any, p: Player)
	for _, k in ATTRS do
		ctx.attr(p, k, nil)
	end
end

-- At the count. false = this player can't race (a chase or an arrest under way).
function Rig.prepare(ctx: any, _race: any, r: any): boolean
	local p = r.player
	local Chase = ctx.svc("ChaseService")
	if Chase and Chase.raceHold and not Chase:raceHold(p, true) then
		return false
	end
	local AS = ctx.svc("ArrestService")
	if (AS and AS.isArresting and AS:isArresting(p)) or p:GetAttribute("Cuffed") ~= nil then
		if Chase and Chase.raceHold then
			Chase:raceHold(p, false)
		end
		return false
	end
	local VS = ctx.svc("VehicleService")
	local car = VS and VS:getCar(p)
	if car and car.PrimaryPart then
		r.home = Rig.groundOf(car)
		if VS.covered then
			local ok, c = pcall(VS.covered, (car.PrimaryPart :: BasePart).Position - Vector3.new(0, 2, 0), car)
			r.homeCovered = ok and c == true
		end
	end
	return true
end

local function seatIn(ctx: any, p: Player, car: Model)
	local CS = ctx.svc("CharacterService")
	if CS and CS:root(p) and not CS:isDriving(p) then
		pcall(CS.seat, CS, p, car, "DriverSeat")
	end
end

-- Onto `ground` (a ground-level CFrame): hold = stay anchored until Rig.release (the grid). Yields (the teleport's 0.2 s).
function Rig.place(ctx: any, race: any, r: any, ground: CFrame, hold: boolean): boolean
	local p = r.player
	local VS, CS = ctx.svc("VehicleService"), ctx.svc("CharacterService")
	if not VS or not p.Parent then
		return false
	end
	r.placing = true
	local car = VS:getCar(p)
	local fresh = false
	if not car or not car.PrimaryPart or not (car.PrimaryPart :: BasePart).Parent then
		car = VS:spawn(p, ground, true, true)
		fresh = true
	end
	local m = car :: Model
	if CS then
		-- nobody rides along in a race car; the racer out of anyone else's car
		for _, other in Players:GetPlayers() do
			if other ~= p then
				local c = CS:rideOf(other)
				if c == m then
					pcall(CS.unseat, CS, other)
				end
			end
		end
		local mine = CS:rideOf(p)
		if mine and mine ~= m then
			pcall(CS.unseat, CS, p, nil, true)
		end
	end
	Rig.setupGroup()
	Rig.ghost(m, true)
	-- FLY in every race (2026-11-06, user: "no race should have no fly"): RaceNoFly is never set any more (the checks for
	-- it in VehicleService / DriveController stay, harmless); cleared in case an older build of this script set it
	m:SetAttribute("RaceNoFly", nil)
	local ok = fresh and not hold
	if not ok then
		for _ = 1, 12 do
			if VS:teleport(p, ground, true, { exact = true, hold = hold }) then
				ok = true
				break
			end
			task.wait(0.1)
		end
	end
	seatIn(ctx, p, m)
	r.placing = false
	if hold then
		r.held = ok
		if r.releaseNow then
			Rig.release(ctx, r)
		end
	end
	local ch = m.PrimaryPart
	r.sample = if ch then ch.Position else nil
	r.sampleAt = ctx.now()
	return ok
end

-- GO: let the car go (now, or as soon as its grid placement is done).
function Rig.release(ctx: any, r: any)
	if r.placing then
		r.releaseNow = true
		return
	end
	r.releaseNow = nil
	r.held = false
	local VS = ctx.svc("VehicleService")
	if VS and VS.release then
		VS:release(r.player)
	end
	local car = VS and VS:getCar(r.player)
	local ch = car and car.PrimaryPart
	r.sample = if ch then ch.Position else r.sample
	r.sampleAt = ctx.now()
end

-- Everything back. goHome = the car is taken back to where it was (false: nothing was moved yet, or the player left).
function Rig.restore(ctx: any, race: any, r: any, goHome: boolean)
	local p = r.player
	local VS = ctx.svc("VehicleService")
	local car = VS and VS:getCar(p)
	if car then
		Rig.ghost(car, false)
		car:SetAttribute("RaceNoFly", nil)
	end
	if VS and VS.release then
		pcall(VS.release, VS, p)
	end
	Rig.clearAttrs(ctx, p)
	local Chase = ctx.svc("ChaseService")
	if Chase and Chase.raceHold then
		pcall(Chase.raceHold, Chase, p, false)
	end
	if goHome and p.Parent and VS then
		task.spawn(function()
			local home = r.home or VS:lotPoint(p)
			local c = VS:getCar(p)
			if c then
				VS:teleport(p, home, r.homeCovered == true)
			else
				c = VS:spawn(p, home, r.homeCovered == true)
			end
			c = VS:getCar(p)
			if c then
				seatIn(ctx, p, c)
			end
		end)
	end
	ctx.fire(p, "end", { id = race.id })
end

return Rig
