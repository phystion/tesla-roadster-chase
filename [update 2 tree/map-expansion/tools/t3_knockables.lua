-- tools/t3_knockables.lua (2026-11-28): the frozen knockable-looking props join the break system.
-- The user: "Seems theres many places in map that are blocked off and expected to have collisions"; shown the survey
-- (reports/T1_survey_2026-11-28.md), they picked "Knockables + stairs". This tool only GROUPS; the tagging and the
-- measuring are build/map/breakables.lua's (run it with mode "add" after "apply": it knows FarmPile, the farm's loose
-- props, TrafficCone and Bench).
--   _G.T3_MODE = "dry" | "apply" | "undo" | "check"        (execute_luau: loadstring(source)())
--   apply  (1) Map.Coast.Boardwalk: each loose BenchSeat + its BenchBack -> one Model "Bench" (Seat, Back), as
--              build/map/coast.lua lays them from now on;
--          (2) Map.MXLand.Farm."The Farm": its loose props (HayStack / HayBale / Wood / Wood Crate / Pumpkin /
--              BigPumpkin models up to 12 across, Wooden Barrel parts) that touch or stand on each other -> one Model
--              "FarmPile" a group (a pile breaks as one unit: nothing is left hanging in the air). Lone ones stay.
--   undo   every group of this tool opened again (names back), and the Breakable tag + its attributes taken off the
--          farm's props, the TrafficCones and the boardwalk benches
--   check  what is grouped, what is tagged, what is still frozen
-- Nothing is moved, resized, recoloured or made non-solid: below 10 studs/s these props are still solid things.
local CS = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")
local MODE = _G.T3_MODE or "dry"
local TAG = "Breakable"
local FARM = { HayStack = true, HayBale = true, Wood = true, ["Wood Crate"] = true, Pumpkin = true, BigPumpkin = true }
local FARM_MAX = 12
local MARGIN = 0.6 -- two props this close (their world boxes) are one pile
local ATTRS = { "Kind", "Base", "HitRadius", "CoreTop", "Height" }

local boardwalk = map:FindFirstChild("Coast") and map.Coast:FindFirstChild("Boardwalk")
local farmRoot = map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("Farm")
local farm = farmRoot and farmRoot:FindFirstChild("The Farm")
local stunt = map:FindFirstChild("Missions") and map.Missions:FindFirstChild("spot_stuntpark")

-- the world box of a part or a model's parts
local function box(inst: Instance): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local list = if inst:IsA("BasePart") then { inst } else inst:GetDescendants()
	for _, p in list do
		if p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size / 2
			local e = Vector3.new(
				math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
				math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
				math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
			)
			lo, hi = lo:Min(cf.Position - e), hi:Max(cf.Position + e)
		end
	end
	return lo, hi
end

local function farmProps(): { Instance }
	local out = {}
	if not farm then
		return out
	end
	for _, c in farm:GetChildren() do
		if c:IsA("Model") and FARM[c.Name] then
			local lo, hi = box(c)
			local s = hi - lo
			if math.max(s.X, s.Y, s.Z) <= FARM_MAX then
				table.insert(out, c)
			end
		elseif c:IsA("BasePart") and c.Name == "Wooden Barrel" then
			table.insert(out, c)
		end
	end
	return out
end

-- groups of props whose boxes are within MARGIN of each other
local function piles(props: { Instance }): { { Instance } }
	local boxes = {}
	for i, p in props do
		local lo, hi = box(p)
		boxes[i] = { lo - Vector3.one * MARGIN / 2, hi + Vector3.one * MARGIN / 2 }
	end
	local parent = {}
	for i = 1, #props do
		parent[i] = i
	end
	local function find(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	for i = 1, #props do
		for j = i + 1, #props do
			local a, b = boxes[i], boxes[j]
			if a[1].X <= b[2].X and b[1].X <= a[2].X and a[1].Y <= b[2].Y and b[1].Y <= a[2].Y and a[1].Z <= b[2].Z and b[1].Z <= a[2].Z then
				parent[find(i)] = find(j)
			end
		end
	end
	local groups: { [number]: { Instance } } = {}
	for i, p in props do
		local r = find(i)
		groups[r] = groups[r] or {}
		table.insert(groups[r], p)
	end
	local out = {}
	for _, g in groups do
		if #g >= 2 then
			table.insert(out, g)
		end
	end
	return out
end

local function benchPairs(): { { BasePart } }
	local out = {}
	if not boardwalk then
		return out
	end
	local backs = {}
	for _, c in boardwalk:GetChildren() do
		if c:IsA("BasePart") and c.Name == "BenchBack" then
			table.insert(backs, c)
		end
	end
	for _, c in boardwalk:GetChildren() do
		if c:IsA("BasePart") and c.Name == "BenchSeat" then
			local best, bd = nil, 3.0
			for _, b in backs do
				local d = (b.Position - c.Position).Magnitude
				if d < bd then
					best, bd = b, d
				end
			end
			if best then
				table.insert(out, { c, best })
			end
		end
	end
	return out
end

local function untag(inst: Instance)
	CS:RemoveTag(inst, TAG)
	for _, a in ATTRS do
		inst:SetAttribute(a, nil)
	end
end

if MODE == "undo" then
	CHS:SetWaypoint("Before knockables undo (t3)")
	local opened, untagged = 0, 0
	local function open(m: Instance)
		for _, c in m:GetChildren() do
			local was = c:GetAttribute("KnockNameWas")
			if typeof(was) == "string" then
				c.Name = was
				c:SetAttribute("KnockNameWas", nil)
			end
			c.Parent = m.Parent
		end
		m:Destroy()
		opened += 1
	end
	for _, root in { boardwalk, farm } do
		if root then
			for _, c in root:GetChildren() do
				if c:IsA("Model") and c:GetAttribute("KnockGroup") ~= nil then
					open(c)
				end
			end
		end
	end
	for _, p in farmProps() do
		if CS:HasTag(p, TAG) then
			untag(p)
			untagged += 1
		end
	end
	if stunt then
		for _, c in stunt:GetChildren() do
			if c.Name == "TrafficCone" and CS:HasTag(c, TAG) then
				untag(c)
				untagged += 1
			end
		end
	end
	CHS:SetWaypoint("Knockables undo (t3)")
	return string.format("undo: %d groups opened, %d units untagged", opened, untagged)
end

if MODE == "check" then
	local benches, benchTagged, loose = 0, 0, 0
	if boardwalk then
		for _, c in boardwalk:GetChildren() do
			if c:IsA("Model") and c.Name == "Bench" and c:GetAttribute("KnockGroup") == "bench" then
				benches += 1
				if CS:HasTag(c, TAG) and c:GetAttribute("Kind") == "Bench" and typeof(c:GetAttribute("Base")) == "Vector3" then
					benchTagged += 1
				end
			elseif c.Name == "BenchSeat" or c.Name == "BenchBack" then
				loose += 1
			end
		end
	end
	local pilesN, pileTagged, inPiles = 0, 0, 0
	if farm then
		for _, c in farm:GetChildren() do
			if c:IsA("Model") and c.Name == "FarmPile" then
				pilesN += 1
				inPiles += #c:GetChildren()
				if CS:HasTag(c, TAG) and typeof(c:GetAttribute("Base")) == "Vector3" then
					pileTagged += 1
				end
			end
		end
	end
	local singles, singleTagged = 0, 0
	for _, p in farmProps() do
		singles += 1
		if CS:HasTag(p, TAG) and typeof(p:GetAttribute("Base")) == "Vector3" then
			singleTagged += 1
		end
	end
	local cones, coneTagged = 0, 0
	if stunt then
		for _, c in stunt:GetChildren() do
			if c.Name == "TrafficCone" then
				cones += 1
				if CS:HasTag(c, TAG) and c:GetAttribute("Kind") == "Cone" then
					coneTagged += 1
				end
			end
		end
	end
	local total = 0
	for _, t in CS:GetTagged(TAG) do
		if t:IsDescendantOf(map) then
			total += 1
		end
	end
	return string.format("check: boardwalk benches %d grouped, %d tagged, %d loose bench parts left | farm piles %d (%d props in them), %d tagged; lone farm props %d, %d tagged | cones %d, %d tagged | Breakable units in the map %d",
		benches, benchTagged, loose, pilesN, inPiles, pileTagged, singles, singleTagged, cones, coneTagged, total)
end

local pairs_ = benchPairs()
local props = farmProps()
local groups = piles(props)
local grouped = 0
for _, g in groups do
	grouped += #g
end
local head = string.format("%s: %d boardwalk benches to pair | %d farm props: %d piles holding %d, %d lone", MODE, #pairs_, #props, #groups, grouped, #props - grouped)
if MODE == "dry" then
	local lines = { head }
	for i, g in groups do
		local names = {}
		for _, p in g do
			names[p.Name] = (names[p.Name] or 0) + 1
		end
		local s = {}
		for k, v in names do
			table.insert(s, v .. " " .. k)
		end
		table.sort(s)
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, p in g do
			local a, b = box(p)
			lo, hi = lo:Min(a), hi:Max(b)
		end
		table.insert(lines, string.format("  pile %d: %s | %.0f x %.0f x %.0f at %.0f, %.0f, %.0f", i, table.concat(s, ", "), hi.X - lo.X, hi.Y - lo.Y, hi.Z - lo.Z, (lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2))
	end
	return table.concat(lines, "\n")
end
if MODE ~= "apply" then
	return "unknown mode " .. tostring(MODE)
end

CHS:SetWaypoint("Before knockables grouping (t3)")
for _, pr in pairs_ do
	local seat, back = pr[1], pr[2]
	local m = Instance.new("Model")
	m.Name = "Bench"
	m:SetAttribute("KnockGroup", "bench")
	m.Parent = seat.Parent
	seat:SetAttribute("KnockNameWas", seat.Name)
	back:SetAttribute("KnockNameWas", back.Name)
	seat.Name = "Seat"
	back.Name = "Back"
	seat.Parent = m
	back.Parent = m
end
for _, g in groups do
	local m = Instance.new("Model")
	m.Name = "FarmPile"
	m:SetAttribute("KnockGroup", "farm")
	m.Parent = farm
	for _, p in g do
		p.Parent = m
	end
end
CHS:SetWaypoint("Knockables grouped (t3)")
return head .. " | grouped. Next: build/map/breakables.lua with mode \"add\""
