-- build/map/breakables.lua: tags the roadside props that break and fall when a car hits
-- them at speed (PropService / PropController, Shared/PropConfig). Run after every builder,
-- after finish.lua (it reads the map as built) and before bounds/verify. Re-running is safe:
-- it clears the Model tags it gave last time and tags whatever the builders made now, so a
-- district rebuild (or the stunts agent removing props) needs only this pass again.
--
-- What breaks (Kind attribute, one breakable unit per Model):
--   Tree   Tree1 / Tree3 / Palm models (fallprops.lua via L.fallTree): Trunk + Foliage
--   Lamp   every L.lamp model (Pole + Arm + Head + Glow): street, road, highway, lot, lane,
--          park, boardwalk, pier, quay, ramp, apron lamps, floodlights, light masts
--   Pole   forest PowerPoles (North Pole template, wires are Beams to the next pole)
--   Bench  the park benches (Seat + Back + Legs)
--   Umbrella  coast.lua's beach umbrellas (BeachUmbrella: UmbrellaPole + Umbrella canopy)
--   Fence / Crate / Cone   escapes.lua's single-part Breakables (already tagged there; this
--          pass only adds the hit attributes)
--   (2026-11-28, the user: "many places in map that are ... expected to have collisions", picked "Knockables +
--   stairs") THE FARM's loose props (Map.MXLand.Farm."The Farm": a HayStack / HayBale / Wood / Wood Crate model or
--   a "Wooden Barrel" part that is its direct child = Crate; a FarmPile model = props that touch or stand on each
--   other, grouped by map-expansion/tools/t3_knockables.lua so a pile goes as one = Crate), every TrafficCone
--   model (the Stunt Park's three) = Cone, and the boardwalk's benches (coast.lua lays them as Bench models now).
-- Never: buildings, walls, barriers, bridges, tunnels, roads, bushes and grass (no
-- collision), fallen logs, anything tagged Stick or Ramp or inside such a model.
--
-- Each tagged unit gets attributes (world space, measured once here so clients that only
-- have part of a streamed model still know where it stands):
--   Base       Vector3  ground point under the centre of the solid core (trunk / pole)
--   HitRadius  number   horizontal radius of the solid core around Base (raycast-measured)
--   CoreTop    number   height of the solid core above Base (cars above it pass)
--   Height     number   height of the whole prop above Base (fall length)
--   Crown      string   trees only (2026-11-07, "Tree tops" in Shared/PropConfig): the tree's shape
--                       above CROWN_FROM studs over Base, ring by ring every CROWN_STEP studs,
--                       "from,step;s1,s2,..;l1,l2,..": s = the solid trunk / branches' outline radius
--                       (rays at the real collision geometry; 0 where it is no wider than
--                       HitRadius + CROWN_SLACK, which the trunk test covers; PropIndex tests the
--                       trunk's own geometry while it is streamed in, these rings only otherwise and
--                       for the server's reach), l = the leaves' (rays at copies of the non-colliding
--                       Foliage with CanQuery on, in a WorldModel under CoreGui: nothing else in the
--                       place changes). Radii rounded up to 0.1.
-- and the Model's WorldPivot moves to Base (upright, keeping its yaw), so it falls about it.
--
-- Modes (the chunk's argument): nil = the whole pass above; "crowns" = only (re)write every
-- tagged tree's Crown (nothing else touched); "crowns-dry" = measure and report, write nothing;
-- "crowns-undo" = remove every Crown attribute. The crowns modes also return { [tree] = Crown }.
-- "add" (2026-11-28) = tag and measure only what is not tagged yet: no tag cleared, no unit measured again (seconds
-- where the whole pass measures 10,000 tree crowns).

local MODE = ...
local CollectionService = game:GetService("CollectionService")
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")

local TAG = "Breakable"
local TREES = { Tree1 = true, Tree3 = true, Palm = true, Pine1 = true, Pine2 = true } -- (Pine1 / Pine2: Summit City's kerb pines, 2026-11-22; Trunk + Foliage as the others)
local report = {}
-- (2026-11-28) the farm's loose props: a model by its name, as a direct child of "The Farm"
local FARM = { HayStack = "Crate", HayBale = "Crate", Wood = "Crate", ["Wood Crate"] = "Crate", Pumpkin = "Cone", BigPumpkin = "Cone" }
local FARM_MAX = 12 -- a farm model wider than this is not one prop (some of its crates are rows of loose planks)

local function kindOf(m: Model): string?
	if TREES[m.Name] and m:FindFirstChild("Trunk") then
		return "Tree"
	elseif m:FindFirstChild("Pole") and m:FindFirstChild("Head") and m:FindFirstChild("Glow") then
		return "Lamp"
	elseif m.Name == "PowerPole" and m:FindFirstChild("Pole") then
		return "Pole"
	elseif m.Name == "Bench" and m:FindFirstChild("Seat") then
		return "Bench"
	elseif m.Name == "BeachUmbrella" and m:FindFirstChild("UmbrellaPole") then
		return "Umbrella"
	elseif m.Name == "TrafficCone" then
		return "Cone"
	elseif m.Name == "FarmPile" then
		return "Crate"
	elseif FARM[m.Name] and m.Parent and m.Parent.Name == "The Farm" then
		local size = m:GetExtentsSize()
		return if math.max(size.X, size.Y, size.Z) <= FARM_MAX then FARM[m.Name] else nil
	end
	return nil
end

-- (2026-11-28) a loose single part that breaks: the farm's barrels (escapes.lua tags its own parts itself)
local function partKindOf(p: BasePart): string?
	if p.Name == "Wooden Barrel" and p.Parent and p.Parent.Name == "The Farm" then
		return "Cone" -- (as escapes.lua's Barrel)
	end
	return nil
end

local function stunty(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= map do
		if CollectionService:HasTag(cur, "Stick") or CollectionService:HasTag(cur, "Ramp") then
			return true
		end
		cur = cur.Parent
	end
	for _, d in inst:GetDescendants() do
		if CollectionService:HasTag(d, "Stick") or CollectionService:HasTag(d, "Ramp") then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------------------------
-- Tree crowns (attribute Crown, see the header)
---------------------------------------------------------------------------------------------
local CROWN_FROM, CROWN_STEP, CROWN_SLACK = 6, 3, 0.25
local CROWN_DIRS, CROWN_SUB = 32, { 0.5, 1.5, 2.5 }
local CORNERS = {
	Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1),
	Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1),
}
local crownWorld: WorldModel? = nil
local solidParams = RaycastParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Include
local leafParams = RaycastParams.new()
leafParams.FilterType = Enum.RaycastFilterType.Include

-- the widest point of the included geometry in one ring: rays from `out` studs round the axis in
-- toward it, at three heights inside the ring
local function ringRadius(world: WorldRoot, params: RaycastParams, axis: Vector3, h: number, out: number): number
	local r = 0
	for _, sub in CROWN_SUB do
		for k = 0, CROWN_DIRS - 1 do
			local a = k * 2 * math.pi / CROWN_DIRS
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local hit = world:Raycast(axis + Vector3.new(0, h + sub, 0) + d * out, -d * out, params)
			if hit then
				r = math.max(r, Vector3.new(hit.Position.X - axis.X, 0, hit.Position.Z - axis.Z).Magnitude)
			end
		end
	end
	return r
end

local function crownNum(r: number): string
	if r <= 0 then
		return "0"
	end
	local s = string.format("%.1f", math.ceil(r * 10 - 1e-6) / 10) -- rounded up: never under the measure
	return (string.gsub(s, "%.0$", ""))
end

-- the Crown attribute's value for a tree (nil: nothing above its foot that the trunk test misses)
local function measureCrown(unit: Model, base: Vector3, hitRadius: number): string?
	local solids, leaves = {}, {}
	local top, out = -math.huge, 10
	for _, d in unit:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(if d.CanCollide then solids else leaves, d)
			local cf, s = d.CFrame, d.Size / 2
			for _, c in CORNERS do
				local w = cf:PointToWorldSpace(s * c)
				top = math.max(top, w.Y - base.Y)
				out = math.max(out, Vector3.new(w.X - base.X, 0, w.Z - base.Z).Magnitude + 5)
			end
		end
	end
	if not crownWorld or not crownWorld.Parent then
		local wm = Instance.new("WorldModel")
		wm.Name = "__BreakablesCrownProbe"
		wm.Parent = game:GetService("CoreGui")
		crownWorld = wm
	end
	local world = crownWorld :: WorldModel
	local copies = {}
	for _, p in leaves do
		local c = p:Clone()
		for _, ch in c:GetChildren() do
			ch:Destroy()
		end
		c.Anchored = true
		c.CanQuery = true
		c.Parent = world
		table.insert(copies, c)
	end
	solidParams.FilterDescendantsInstances = solids
	leafParams.FilterDescendantsInstances = copies
	local s, l = {}, {}
	local n, last = 0, 0
	local h = CROWN_FROM
	while h < top do
		n += 1
		local rs = if #solids > 0 then ringRadius(workspace, solidParams, base, h, out) else 0
		if rs <= hitRadius + CROWN_SLACK then
			rs = 0
		end
		local rl = if #copies > 0 then ringRadius(world, leafParams, base, h, out) else 0
		s[n], l[n] = crownNum(rs), crownNum(rl)
		if rs > 0 or rl > 0 then
			last = n
		end
		h += CROWN_STEP
	end
	for _, c in copies do
		c:Destroy()
	end
	if last == 0 then
		return nil
	end
	return string.format("%d,%d;", CROWN_FROM, CROWN_STEP) .. table.concat(s, ",", 1, last) .. ";" .. table.concat(l, ",", 1, last)
end

local function crownDone()
	if crownWorld then
		crownWorld:Destroy()
		crownWorld = nil
	end
end

if type(MODE) == "string" and string.sub(MODE, 1, 6) == "crowns" then
	-- only the trees' Crown attribute (nothing else: tags, Base, HitRadius, CoreTop, Height, pivots stay)
	local trees, wrote, same, none, removed, bytes, solidTrees, widest, widestLeaf = 0, 0, 0, 0, 0, 0, 0, 0, 0
	local strings: { [Instance]: string } = {} -- (second result: each tree's measured Crown, for tools)
	local ok, err = pcall(function()
		for _, t in CollectionService:GetTagged(TAG) do
			if t:IsA("Model") and t:IsDescendantOf(map) and t:GetAttribute("Kind") == "Tree" then
				trees += 1
				if MODE == "crowns-undo" then
					if t:GetAttribute("Crown") ~= nil then
						t:SetAttribute("Crown", nil)
						removed += 1
					end
				else
					local base = t:GetAttribute("Base")
					local c = if typeof(base) == "Vector3" then measureCrown(t, base, tonumber(t:GetAttribute("HitRadius")) or 1) else nil
					if c then
						strings[t] = c
						bytes += #c
						local parts = string.split(c, ";")
						for _, v in string.split(parts[2], ",") do
							widest = math.max(widest, tonumber(v) or 0)
						end
						if string.find(parts[2], "[1-9]") then
							solidTrees += 1
						end
						for _, v in string.split(parts[3], ",") do
							widestLeaf = math.max(widestLeaf, tonumber(v) or 0)
						end
					else
						none += 1
					end
					if t:GetAttribute("Crown") == c then
						same += 1
					elseif MODE == "crowns" then
						t:SetAttribute("Crown", c)
						wrote += 1
					end
				end
				task.wait() -- one tree a frame (~3,000 rays): a play test in this Studio keeps its frame rate
			end
		end
	end)
	crownDone()
	assert(ok, err)
	return string.format("%s: %d trees, %d written, %d unchanged, %d removed, %d with nothing over the trunk test; %d with solid branches past it (widest %.1f), widest leaves %.1f; %d bytes of Crown",
		MODE, trees, wrote, same, removed, none, solidTrees, widest, widestLeaf, bytes), strings
end

-- clear last run's Model tags (escapes.lua owns the single-part ones; streetfurniture.lua tags
-- its own Models and marks them OwnBreakable)
local ADD = MODE == "add" -- (2026-11-28) only what is not tagged yet
local cleared = 0
for _, t in CollectionService:GetTagged(TAG) do
	if not ADD and t:IsA("Model") and t:IsDescendantOf(map) and not t:GetAttribute("OwnBreakable") then
		CollectionService:RemoveTag(t, TAG)
		cleared += 1
	end
end

local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Exclude
downParams.RespectCanCollide = true
local coreParams = RaycastParams.new()
coreParams.FilterType = Enum.RaycastFilterType.Include

-- Measure one unit: its solid parts, the ground under them, the core's centre and radius.
local function measure(unit: Instance, solids: { BasePart }): (Vector3?, number, number, number)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in solids do
		local cf, s = p.CFrame, p.Size / 2
		for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
			local w = cf:PointToWorldSpace(s * c)
			lo, hi = lo:Min(w), hi:Max(w)
		end
	end
	if lo.X == math.huge then
		return nil, 0, 0, 0
	end
	local guess = (lo + hi) / 2
	-- the ground: the lowest surface on the core's vertical line that is not below its foot
	-- (skips decks and barriers higher up; finds the surface over a buried pole's foot)
	local skip: { Instance } = { unit }
	local groundY = lo.Y
	local top = hi.Y + 1
	for _ = 1, 8 do
		downParams.FilterDescendantsInstances = skip
		local g = workspace:Raycast(Vector3.new(guess.X, top, guess.Z), Vector3.new(0, -(top - lo.Y) - 2, 0), downParams)
		if not g then
			break
		end
		if g.Position.Y >= lo.Y - 1 then
			groundY = g.Position.Y
		end
		if g.Instance:IsA("Terrain") then
			break
		end
		table.insert(skip, g.Instance)
	end
	-- radial rays toward the guess at car-bumper heights find the real core outline
	coreParams.FilterDescendantsInstances = solids
	local pts = {}
	for _, h in { 1, 2.5, 4 } do
		for k = 0, 11 do
			local a = k * math.pi / 6
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local o = Vector3.new(guess.X, groundY + h, guess.Z) + d * 30
			local r = workspace:Raycast(o, -d * 30, coreParams)
			if r then
				table.insert(pts, r.Position)
			end
		end
	end
	local centre = Vector3.new(guess.X, 0, guess.Z)
	if #pts >= 3 then
		local sum = Vector3.zero
		for _, p in pts do
			sum += Vector3.new(p.X, 0, p.Z)
		end
		centre = sum / #pts
	end
	local radius = 0
	for _, p in pts do
		radius = math.max(radius, (Vector3.new(p.X, 0, p.Z) - centre).Magnitude)
	end
	if #pts < 3 then
		radius = math.max(hi.X - lo.X, hi.Z - lo.Z) / 2
	end
	return Vector3.new(centre.X, groundY, centre.Z), radius, hi.Y - groundY, 0
end

local counts, n = {}, 0
local function tagUnit(unit: Instance, kind: string)
	local solids: { BasePart } = {}
	local all: { BasePart } = {}
	if unit:IsA("BasePart") then
		all = { unit }
		solids = { unit }
	else
		for _, d in unit:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(all, d)
				if d.CanCollide then
					table.insert(solids, d)
				end
			end
		end
	end
	if #solids == 0 then
		-- non-colliding single parts (escapes breakables): their own box is the core
		solids = all
	end
	if #solids == 0 then
		return
	end
	local base, radius, coreTop = measure(unit, solids)
	if not base then
		return
	end
	local top = coreTop
	for _, p in all do
		top = math.max(top, p.Position.Y + p.Size.Magnitude / 2 - base.Y)
	end
	if unit:IsA("Model") then
		local _, size = unit:GetBoundingBox()
		top = math.min(top, size.Y + 1)
		local look = unit:GetPivot().LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local yaw = if flat.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, flat) else CFrame.identity
		unit.WorldPivot = CFrame.new(base) * yaw
		unit:SetAttribute("Kind", kind)
	end
	unit:SetAttribute("Base", base)
	unit:SetAttribute("HitRadius", math.clamp(math.floor(radius * 100 + 0.5) / 100, 0.4, 9))
	unit:SetAttribute("CoreTop", math.floor(coreTop * 10 + 0.5) / 10)
	unit:SetAttribute("Height", math.floor(math.max(top, coreTop) * 10 + 0.5) / 10)
	if kind == "Tree" and unit:IsA("Model") then
		unit:SetAttribute("Crown", measureCrown(unit, base, unit:GetAttribute("HitRadius")))
	end
	CollectionService:AddTag(unit, TAG)
	counts[kind] = (counts[kind] or 0) + 1
	n += 1
	if n % 150 == 0 then
		task.wait()
	end
end

for _, d in map:GetDescendants() do
	if d:IsA("Model") then
		local kind = kindOf(d)
		if kind and not stunty(d) and not (ADD and CollectionService:HasTag(d, TAG)) then
			tagUnit(d, kind)
		end
	elseif d:IsA("BasePart") and not CollectionService:HasTag(d, TAG) then
		-- (2026-11-28) this pass's own loose parts: tagged here, measured with escapes.lua's below
		local kind = partKindOf(d)
		if kind and not stunty(d) then
			d:SetAttribute("Kind", kind)
			CollectionService:AddTag(d, TAG)
		end
	end
end
-- escapes.lua's single-part breakables keep their own tag and Kind
for _, t in CollectionService:GetTagged(TAG) do
	if t:IsA("BasePart") and t:IsDescendantOf(map) then
		if stunty(t) then
			CollectionService:RemoveTag(t, TAG)
		elseif not (ADD and t:GetAttribute("Base") ~= nil) then
			tagUnit(t, tostring(t:GetAttribute("Kind") or "Crate"))
		end
	end
end

crownDone()

local list = {}
for k, v in counts do
	table.insert(list, k .. " " .. v)
end
table.sort(list)
table.insert(report, string.format("Breakable: %d units (%s); cleared %d old model tags", n, table.concat(list, ", "), cleared))
return table.concat(report, "\n")
