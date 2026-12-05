--!strict
-- AnyWall (server; StuntService): a WALL RIDE on any surface (2026-11-14, user: "for wall rides make it a wall ride on any surface
-- so any wall ride no matter how short counts as long as you stick to a new surface, only thing you cant do is farm the same
-- wall/building"). Until then only the map's gated wall-ride features counted. Numbers: ChaseConfig.Rewards.AnyWall.
--
-- ON A WALL (one sample; the server sees the car's own CFrame, never the client's helper wall, so it looks for the real wall):
--   the car's roof axis within Tilt of level (60 degrees+ of lean), moving MinSpeed+, turning over slower than MaxSpin, the FLY
--   jets off, a solid piece of the map within its ride height + Reach along the car's own down, facing the car's floor, and no
--   ground within Clear straight down (a car on its side on the street beside a wall is no wall ride). A loop is its own stunt.
-- IT COUNTS once the car has been on a wall for Hold s and the wall is NEW: its key (the building / structure, below) hasn't
--   counted for this player in the last Again s, and the car is Near+ studs from every spot that counted in that time (so pieces
--   of one structure don't count one after another). Riding on from one building to the next counts the next.
-- KEY: Terrain = a Grid square; else the nearest RideWall-tagged ancestor (a building); else the nearest Model under the map;
--   else the part's parent + name (a row of same-named panels is one wall); else the part.
local CollectionService = game:GetService("CollectionService")

local AnyWall = {}

export type Seen = { key: any, pos: Vector3, at: number }
export type State = { since: number?, seen: { Seen } }

function AnyWall.new(): State
	return { since = nil, seen = {} }
end

-- a teleport, another car, out of the seat: the ride starts over (what counted stays remembered)
function AnyWall.reset(w: State)
	w.since = nil
end

local keyOf: { [Instance]: any } = {}
local loopOf: { [Instance]: boolean } = {}

local function isLoop(inst: Instance, map: Instance?): boolean
	local v = loopOf[inst]
	if v == nil then
		v = false
		local a: Instance? = inst
		while a and a ~= map and a ~= workspace do
			if string.find(a.Name, "Loop", 1, true) then
				v = true
				break
			end
			a = a.Parent
		end
		loopOf[inst] = v
	end
	return v == true
end

function AnyWall.key(inst: Instance, pos: Vector3, cfg: any, map: Instance?): any
	if inst:IsA("Terrain") then
		local g = cfg.Grid
		return "T|" .. tostring(math.floor(pos.X / g)) .. "|" .. tostring(math.floor(pos.Z / g))
	end
	local k = keyOf[inst]
	if k ~= nil then
		return k
	end
	local model: Instance? = nil
	local a: Instance? = inst
	while a and a ~= map and a ~= workspace do
		if CollectionService:HasTag(a, "RideWall") and a:IsA("Model") then
			model = a
			break
		end
		if not model and a:IsA("Model") then
			model = a
		end
		a = a.Parent
	end
	if model then
		k = model
	elseif inst.Parent and inst.Parent ~= map and inst.Parent ~= workspace then
		k = inst.Parent:GetFullName() .. "|" .. inst.Name
	else
		k = inst
	end
	keyOf[inst] = k
	return k
end

-- The wall under the car's floor right now: the hit, or nil (not on a wall). world = what to ray in (workspace).
function AnyWall.under(cfg: any, ch: BasePart, car: Instance, params: RaycastParams, world: any?, map: Instance?): RaycastResult?
	local cf = ch.CFrame
	local up = cf.UpVector
	if math.abs(up.Y) > cfg.Tilt then
		return nil
	end
	if ch.AssemblyLinearVelocity.Magnitude < cfg.MinSpeed or ch.AssemblyAngularVelocity.Magnitude > cfg.MaxSpin then
		return nil
	end
	if car:GetAttribute("Flying") == true then
		return nil
	end
	local w = world or workspace
	local ride = tonumber(car:GetAttribute("RideHeight")) or 2.2
	local hit = w:Raycast(cf.Position, -up * (ride + cfg.Reach), params)
	if not hit or hit.Normal:Dot(up) < cfg.Facing then
		return nil
	end
	local inst = hit.Instance
	if map and not (inst:IsA("Terrain") or inst:IsDescendantOf(map)) then
		return nil
	end
	if isLoop(inst, map) then
		return nil
	end
	if w:Raycast(cf.Position, Vector3.new(0, -cfg.Clear, 0), params) then
		return nil
	end
	return hit
end

local function fresh(w: State, cfg: any, key: any, pos: Vector3, now: number): boolean
	local kept = {}
	local ok = true
	for _, s in w.seen do
		if now - s.at < cfg.Again then
			table.insert(kept, s)
			if s.key == key or (s.pos - pos).Magnitude < cfg.Near then
				ok = false
			end
		end
	end
	w.seen = kept
	return ok
end

-- One sample. true = a wall ride counts now (and is remembered).
function AnyWall.step(w: State, cfg: any, ch: BasePart, car: Instance, now: number, params: RaycastParams, world: any?, map: Instance?): boolean
	local hit = AnyWall.under(cfg, ch, car, params, world, map)
	if not hit then
		w.since = nil
		return false
	end
	if not w.since then
		w.since = now
	end
	if now - (w.since :: number) < cfg.Hold - 0.001 then -- (0.001: clock sums of 0.1 fall a hair short of Hold)
		return false
	end
	local pos = ch.Position
	local key = AnyWall.key(hit.Instance, hit.Position, cfg, map)
	if not fresh(w, cfg, key, pos, now) then
		return false
	end
	table.insert(w.seen, { key = key, pos = pos, at = now })
	return true
end

-- A gated wall-ride feature has just paid: whatever is under the car's floor is remembered as counted (no second count from it).
function AnyWall.note(w: State, cfg: any, ch: BasePart, car: Instance, now: number, params: RaycastParams, world: any?, map: Instance?)
	local cf = ch.CFrame
	local ride = tonumber(car:GetAttribute("RideHeight")) or 2.2
	local hit = (world or workspace):Raycast(cf.Position, -cf.UpVector * (ride + cfg.Reach), params)
	local key: any = if hit then AnyWall.key(hit.Instance, hit.Position, cfg, map) else "gate"
	table.insert(w.seen, { key = key, pos = ch.Position, at = now })
end

return AnyWall
