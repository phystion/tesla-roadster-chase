--!strict
--[[
	PropIndex (props agent): the spatial grid of breakable props and the car-vs-prop hit
	test, shared by PropService (every prop, server) and PropController (the props streamed
	in on this client). Pure maths over the attributes build/map/breakables.lua stores, so
	a streamed model with only some of its parts present still has a full entry.

	PropIndex.new() -> index
	  index:add(inst) -> Entry?         (reads Kind/Base/HitRadius/CoreTop/Height; nil if untagged)
	  index:remove(inst)
	  index:get(inst) -> Entry?
	  index:replace(entry, newInst)     (respawned clone takes over the same entry)
	  index:query(cf, vel, halfW, halfL, look, minSpeed, flingMin) -> { Entry }
	      entries a car at `cf` moving at `vel` touches within `look` seconds (only standing
	      ones, only at speed). The car box is halfW x halfL in the car's own X/Z.
	PropIndex.footprint(car: Model) -> (halfW, halfL)   (from the A-Chassis Chassis collider)
	PropIndex.slow(car, dir, speed, spec) -> dv         (the kind's speed loss on every assembly;
	                                                     server police cars; clients use their own bump)
]]

local PropConfig = require(script.Parent:WaitForChild("PropConfig"))

export type Entry = {
	inst: Instance,
	kind: string,
	spec: any,
	fling: boolean,
	base: Vector3,
	radius: number,
	coreTop: number,
	height: number,
	key: number,
	down: boolean,
}

local CELL = PropConfig.CellSize

local PropIndex = {}
PropIndex.__index = PropIndex

-- cell keys are numbers (Vector2 userdata would key the table by identity)
local function keyOf(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

local function cellOf(p: Vector3): (number, number)
	return math.floor(p.X / CELL), math.floor(p.Z / CELL)
end

function PropIndex.new()
	local self = setmetatable({}, PropIndex)
	self.cells = {} :: { [number]: { Entry } }
	self.byInst = {} :: { [Instance]: Entry }
	self.count = 0
	return self
end

function PropIndex:add(inst: Instance): Entry?
	local existing = self.byInst[inst]
	if existing then
		return existing
	end
	local base = inst:GetAttribute("Base")
	if typeof(base) ~= "Vector3" then
		return nil
	end
	local kind = inst:GetAttribute("Kind")
	local spec = PropConfig.Kinds[kind]
	if not spec then
		kind = PropConfig.DefaultKind
		spec = PropConfig.Kinds[kind]
	end
	local e: Entry = {
		inst = inst,
		kind = kind :: string,
		spec = spec,
		fling = spec.Mode == "Fling",
		base = base,
		radius = tonumber(inst:GetAttribute("HitRadius")) or 1,
		coreTop = tonumber(inst:GetAttribute("CoreTop")) or 10,
		height = tonumber(inst:GetAttribute("Height")) or 10,
		key = keyOf(cellOf(base)),
		down = false,
	}
	local list = self.cells[e.key]
	if not list then
		list = {}
		self.cells[e.key] = list
	end
	table.insert(list, e)
	self.byInst[inst] = e
	self.count += 1
	return e
end

function PropIndex:remove(inst: Instance)
	local e = self.byInst[inst]
	if not e then
		return
	end
	self.byInst[inst] = nil
	local list = self.cells[e.key]
	if list then
		local i = table.find(list, e)
		if i then
			table.remove(list, i)
		end
	end
	self.count -= 1
end

function PropIndex:get(inst: Instance): Entry?
	return self.byInst[inst]
end

function PropIndex:replace(e: Entry, inst: Instance)
	self.byInst[e.inst] = nil
	e.inst = inst
	e.down = false
	self.byInst[inst] = e
end

-- Does the car box (at cf, then swept along vel for look seconds) reach the prop's core?
local function touches(e: Entry, cf: CFrame, step: Vector3, halfW: number, halfL: number): boolean
	local y = cf.Position.Y
	if y < e.base.Y - 4 or y > e.base.Y + e.coreTop + 2 then
		return false
	end
	local rot = cf - cf.Position
	for _, t in { 0, 0.5, 1 } do
		local pos = cf.Position + step * t
		local p = rot:PointToObjectSpace(Vector3.new(e.base.X, pos.Y, e.base.Z) - pos)
		if math.abs(p.X) <= halfW + e.radius and math.abs(p.Z) <= halfL + e.radius then
			return true
		end
	end
	return false
end

function PropIndex:query(cf: CFrame, vel: Vector3, halfW: number, halfL: number, look: number, minSpeed: number, flingMin: number): { Entry }
	local out = {}
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	if speed < math.min(minSpeed, flingMin) then
		return out
	end
	local step = flat * look
	local a, b = cf.Position, cf.Position + step
	local reach = math.max(halfW, halfL) + 10
	local x0, z0 = cellOf(a:Min(b) - Vector3.new(reach, 0, reach))
	local x1, z1 = cellOf(a:Max(b) + Vector3.new(reach, 0, reach))
	for cx = x0, x1 do
		for cz = z0, z1 do
			local list = self.cells[keyOf(cx, cz)]
			if list then
				for _, e in list do
					if not e.down and speed >= (if e.fling then flingMin else minSpeed) and touches(e, cf, step, halfW, halfL) then
						table.insert(out, e)
					end
				end
			end
		end
	end
	return out
end

-- The car keeps most of its speed: every assembly of the rig (A-Chassis wheels are their own
-- assemblies) loses dv along `dir`, so the suspension sees no jolt. Returns dv.
function PropIndex.slow(car: Model, dir: Vector3, speed: number, spec: any): number
	local dv = math.min(speed * (spec.SpeedLoss or 0), spec.MaxLoss or 0)
	if dv <= 0 then
		return 0
	end
	local cut = dir * dv
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.AssemblyRootPart == d and not d.Anchored then
			d.AssemblyLinearVelocity -= cut
		end
	end
	return dv
end

function PropIndex.footprint(car: Model): (number, number)
	local ch = car.PrimaryPart
	if ch then
		local s = ch.Size
		return math.min(s.X, s.Z) / 2 + 0.4, math.max(s.X, s.Z) / 2 + 0.3
	end
	return PropConfig.CarHalfWidth, PropConfig.CarHalfLength
end

return PropIndex
