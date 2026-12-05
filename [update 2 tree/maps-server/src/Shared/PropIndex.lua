--!strict
--[[
	PropIndex (props agent): the spatial grid of breakable props and the car-vs-prop hit
	test, shared by PropService (every prop, server) and PropController (the props streamed
	in on this client). Pure maths over the attributes build/map/breakables.lua stores, so
	a streamed model with only some of its parts present still has a full entry (a tree's
	crown: its trunk / branches' own collision geometry when they are here, below).

	PropIndex.new() -> index
	  index:add(inst) -> Entry?         (reads Kind/Base/HitRadius/CoreTop/Height/Crown; nil if untagged)
	  index:remove(inst)
	  index:get(inst) -> Entry?
	  index:replace(entry, newInst)     (respawned clone takes over the same entry)
	  index:query(cf, vel, halfW, halfL, look, minSpeed, flingMin, air?) -> { Entry }
	      entries a car at `cf` moving at `vel` touches within `look` seconds (only standing
	      ones, only at speed). The car box is halfW x halfL in the car's own X/Z.
	      Trees with a Crown attribute (build/map/breakables.lua, 2026-11-07) are also hit
	      higher up: the part of the car box (PropConfig.CarHalfHeight up and down, and its
	      climb / fall over `look`) above the crown's foot meeting the trunk / branches' own
	      collision geometry (GetPartsInPart, three points of the look-ahead; only the
	      measured outline while those parts aren't streamed in), or the leaves' measured
	      outline when `air` (the car is off the ground): a circle round the trunk's axis per
	      ring, against the box. The trunk test below it is unchanged.
	PropIndex.footprint(car: Model) -> (halfW, halfL)   (from the A-Chassis Chassis collider)
	PropIndex.slow(car, dir, speed, spec) -> dv         (the kind's speed loss on every assembly;
	                                                     server police cars; clients use their own bump)
]]

local PropConfig = require(script.Parent:WaitForChild("PropConfig"))

-- A tree's shape above its foot (attribute Crown "from,step;s1,s2,..;l1,l2,.."): ring i spans
-- from + (i - 1) x step .. from + i x step studs over Base; solid[i] = the trunk / branches'
-- outline radius there (0 where the trunk test already covers it), leaf[i] = the leaves'.
export type Crown = { from: number, step: number, solid: { number }, leaf: { number }, n: number, top: number, rmax: number }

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
	crown: Crown?,
	solids: { BasePart }?, -- (crown test cache: the tree's colliding parts here, the radius round
	gate: number?, --        its axis that holds them all, their top over Base)
	solidTop: number?,
}

local CELL = PropConfig.CellSize
local HALF_H = PropConfig.CarHalfHeight or 2.4

local function parseCrown(s: any): Crown?
	if type(s) ~= "string" then
		return nil
	end
	local parts = string.split(s, ";")
	if #parts < 3 then
		return nil
	end
	local head = string.split(parts[1], ",")
	local from, step = tonumber(head[1]), tonumber(head[2])
	if not from or not step or step <= 0 then
		return nil
	end
	local solid, leaf = {}, {}
	local rmax = 0
	for i, v in string.split(parts[2], ",") do
		solid[i] = math.max(tonumber(v) or 0, 0)
		rmax = math.max(rmax, solid[i])
	end
	for i, v in string.split(parts[3], ",") do
		leaf[i] = math.max(tonumber(v) or 0, 0)
		rmax = math.max(rmax, leaf[i])
	end
	if rmax <= 0 then
		return nil
	end
	local n = math.max(#solid, #leaf)
	return { from = from, step = step, solid = solid, leaf = leaf, n = n, top = from + n * step, rmax = rmax }
end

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
	self.crownMax = 0 -- the widest Crown ring indexed (the query's cell reach)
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
		crown = parseCrown(inst:GetAttribute("Crown")),
	}
	if e.crown then
		self.crownMax = math.max(self.crownMax, e.crown.rmax)
	end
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
	e.solids = nil
	self.byInst[inst] = e
end

-- Does the car box (at cf, then swept along vel for look seconds) reach the prop's core?
local function touchesCore(e: Entry, cf: CFrame, step: Vector3, halfW: number, halfL: number): boolean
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

-- the nearest point of the car box (at three points of the look-ahead) within r of the trunk's axis?
local function circleHits(e: Entry, cf: CFrame, step: Vector3, halfW: number, halfL: number, r: number): boolean
	if r <= 0 then
		return false
	end
	local rot = cf - cf.Position
	for _, t in { 0, 0.5, 1 } do
		local pos = cf.Position + step * t
		local p = rot:PointToObjectSpace(Vector3.new(e.base.X, pos.Y, e.base.Z) - pos)
		local dx = math.max(math.abs(p.X) - halfW, 0)
		local dz = math.max(math.abs(p.Z) - halfL, 0)
		if dx * dx + dz * dz <= r * r then
			return true
		end
	end
	return false
end

-- the tree's colliding parts that are here (none while its trunk isn't streamed in), the radius round
-- its axis that holds them all and their top over Base; kept until a part leaves
local function solidsOf(e: Entry): { BasePart }
	local list = e.solids
	if list and #list > 0 and list[1].Parent ~= nil then
		return list
	end
	local found: { BasePart } = {}
	local gate, top = 0, -math.huge
	local ok, all = pcall(function()
		return (e.inst :: any):GetDescendants()
	end)
	if ok and type(all) == "table" then
		for _, d in all do
			if typeof(d) == "Instance" and d:IsA("BasePart") and d.CanCollide and d.CanQuery then
				table.insert(found, d)
				local half = d.Size.Magnitude / 2
				gate = math.max(gate, Vector3.new(d.Position.X - e.base.X, 0, d.Position.Z - e.base.Z).Magnitude + half)
				top = math.max(top, d.Position.Y + half - e.base.Y)
			end
		end
	end
	e.solids, e.gate, e.solidTop = found, gate, top
	return found
end

-- the exact crown test's box (never parented: WorldRoot:GetPartsInPart takes it as it is)
local probe: Part? = nil
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- the car box's slice lo..hi studs over Base, level, turned to the car's heading, at three points of the
-- look-ahead, against the trunk / branches' own collision geometry
local function solidExact(e: Entry, list: { BasePart }, cf: CFrame, step: Vector3, lo: number, hi: number, halfW: number, halfL: number): boolean
	hi = math.min(hi, e.solidTop or hi)
	if hi <= lo or not circleHits(e, cf, step, halfW, halfL, e.gate or 0) then
		return false
	end
	local p = probe
	if not p then
		local n = Instance.new("Part")
		n.Anchored = true
		n.CanCollide = false
		n.CanTouch = false
		n.CanQuery = false
		probe = n
		p = n
	end
	local box = p :: Part
	box.Size = Vector3.new(2 * halfW, hi - lo, 2 * halfL)
	overlap.FilterDescendantsInstances = list
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local yaw = if look.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, look) else CFrame.identity
	local mid = e.base.Y + (lo + hi) / 2
	for _, t in { 0, 0.5, 1 } do
		local pos = cf.Position + step * t
		box.CFrame = CFrame.new(pos.X, mid, pos.Z) * yaw
		if #workspace:GetPartsInPart(box, overlap) > 0 then
			return true
		end
	end
	return false
end

-- ... or a tree's crown: the part of the car box above its foot (over the look-ahead's climb / fall `dy`)
-- meeting the trunk / branches (their own geometry when here, else their measured rings), or, in the air,
-- the leaves' measured rings
local function touchesCrown(e: Entry, c: Crown, cf: CFrame, step: Vector3, dy: number, halfW: number, halfL: number, air: boolean): boolean
	local y = cf.Position.Y - e.base.Y
	local lo = math.max(math.min(y, y + dy) - HALF_H, c.from)
	local hi = math.max(y, y + dy) + HALF_H
	if hi <= lo or lo > c.top then
		return false
	end
	local i0 = math.max(1, math.floor((lo - c.from) / c.step) + 1)
	local i1 = math.min(c.n, math.floor((hi - c.from) / c.step) + 1)
	local rs, rl = 0, 0
	for i = i0, i1 do
		rs = math.max(rs, c.solid[i] or 0)
		if air then
			rl = math.max(rl, c.leaf[i] or 0)
		end
	end
	if rl > 0 and circleHits(e, cf, step, halfW, halfL, rl) then
		return true
	end
	local list = solidsOf(e)
	if #list > 0 then
		return solidExact(e, list, cf, step, lo, hi, halfW, halfL)
	end
	return circleHits(e, cf, step, halfW, halfL, rs)
end

local function touches(e: Entry, cf: CFrame, step: Vector3, dy: number, halfW: number, halfL: number, air: boolean): boolean
	if touchesCore(e, cf, step, halfW, halfL) then
		return true
	end
	local c = e.crown
	return c ~= nil and touchesCrown(e, c, cf, step, dy, halfW, halfL, air)
end

function PropIndex:query(cf: CFrame, vel: Vector3, halfW: number, halfL: number, look: number, minSpeed: number, flingMin: number, air: boolean?): { Entry }
	local out = {}
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	if speed < math.min(minSpeed, flingMin) then
		return out
	end
	local step = flat * look
	local dy = vel.Y * look
	local inAir = air == true
	local a, b = cf.Position, cf.Position + step
	local reach = math.max(halfW, halfL) + math.max(10, self.crownMax + 1)
	local x0, z0 = cellOf(a:Min(b) - Vector3.new(reach, 0, reach))
	local x1, z1 = cellOf(a:Max(b) + Vector3.new(reach, 0, reach))
	for cx = x0, x1 do
		for cz = z0, z1 do
			local list = self.cells[keyOf(cx, cz)]
			if list then
				for _, e in list do
					if not e.down and speed >= (if e.fling then flingMin else minSpeed) and touches(e, cf, step, dy, halfW, halfL, inAir) then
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
