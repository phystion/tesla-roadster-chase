-- build/map/northwall.lua (traffic agent, 2026-10-27; user: "adjust the outerboarder now, like on
-- highways or if theres a high gate and nothing behind add the boarder there", then picked the
-- north edge: open grass and trees ran up to the invisible bound there). The same wall as
-- build/map/edgewall.lua's east / west walls (a DP Barrier jersey foot and a corrugated sound
-- wall 18 above the ground, a post every 30 studs), along z = WorldBounds.min.Z + 10 from the west
-- wall (x Coast.W - 190) to the east wall (x Coast.E + 80), so the three walls meet at the corners.
-- Kept cheap (user: "optimize to not lag"): on level ground one foot + one panel per stretch of up
-- to MAX_FLAT studs (the ground within FLAT_TOL), on slopes 30-stud pieces that follow it like
-- edgewall.lua's; no touch events; only the panels cast shadows (the foot and posts don't).
-- Additive: owns Map.EdgeWallNorth (every part and the folder tagged NorthEdgeWall2026_10_27).
-- Trees and small props standing on the line move (never destroyed) to
-- ServerStorage.NorthEdgeWall2026_10_27_Removed with attribute RevertParent.
-- _G.NorthWallDryRun = true: build nothing, report the line, its pieces and what is in the way.
-- _G.NorthWallRevert = true: everything moved goes back, the folder is deleted.
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/northwall.lua", true))()

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = L.V3
local MAT = Enum.Material

local TAG = "NorthEdgeWall2026_10_27"
local DRY = _G.NorthWallDryRun == true
local REVERT = _G.NorthWallRevert == true
local H = 18 -- wall top over the ground (edgewall.lua's normal height)
local FOOT = 4.4 -- the jersey barrier's height
local POST_STEP = 30
local SLOPE_PIECE = 30
local MAX_FLAT, FLAT_TOL = 240, 0.5
local SAMPLE = 5

local COAST, WB = RN.CoastBounds, RN.WorldBounds
local Z = WB.min.Z + 10
local X0, X1 = COAST.W - 190, COAST.E + 80

local map = L.map()
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

-- put back / clear an earlier run -----------------------------------------------------------
local removed = ServerStorage:FindFirstChild("NorthEdgeWall2026_10_27_Removed")
local function resolve(path: string): Instance?
	local node: Instance? = game
	for name in string.gmatch(path, "[^%.]+") do
		if node == game and name == "Workspace" then
			node = workspace
		elseif node then
			node = node:FindFirstChild(name)
		end
	end
	return node
end
if not DRY then
	local back = 0
	if removed then
		for _, inst in removed:GetChildren() do
			local parent = resolve(inst:GetAttribute("RevertParent") or "")
			if parent then
				inst:SetAttribute("RevertParent", nil)
				inst.Parent = parent
				back += 1
			end
		end
		if #removed:GetChildren() == 0 then
			removed:Destroy()
			removed = nil
		end
	end
	local old = map:FindFirstChild("EdgeWallNorth")
	if old then
		old:Destroy()
	end
	say("cleared: %d moved instances put back, old wall %s", back, if old then "deleted" else "none")
	if REVERT then
		return table.concat(report, "\n")
	end
end

-- the ground along the line --------------------------------------------------------------------
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
terrainParams.IgnoreWater = false
local function groundY(x: number): number
	local r = workspace:Raycast(V3(x, 400, Z), V3(0, -500, 0), terrainParams)
	return if r then r.Position.Y else 0
end
local n = math.ceil((X1 - X0) / SAMPLE)
local xs, gs = {}, {}
for i = 0, n do
	local x = X0 + (X1 - X0) * i / n
	xs[i + 1], gs[i + 1] = x, groundY(x)
end
local function rangeOf(i: number, j: number): (number, number)
	local lo, hi = math.huge, -math.huge
	for k = i, j do
		lo, hi = math.min(lo, gs[k]), math.max(hi, gs[k])
	end
	return lo, hi
end

-- pieces: long ones on level ground, 30-stud ones up and down slopes ---------------------------
local pieces = {} -- { x0, x1, lo, hi }
do
	local i = 1
	local slopeStep = math.max(1, math.floor(SLOPE_PIECE / ((X1 - X0) / n) + 0.5))
	while i < #xs do
		local j = i + 1
		while j < #xs and xs[j + 1] - xs[i] <= MAX_FLAT do
			local lo, hi = rangeOf(i, j + 1)
			if hi - lo > FLAT_TOL then
				break
			end
			j += 1
		end
		local lo, hi = rangeOf(i, j)
		if hi - lo > FLAT_TOL or xs[j] - xs[i] < SLOPE_PIECE then
			-- a slope: one 30-stud piece
			j = math.min(#xs, i + slopeStep)
			lo, hi = rangeOf(i, j)
		end
		table.insert(pieces, { xs[i], xs[j], lo, hi })
		i = j
	end
end
local slopes = 0
for _, p in pieces do
	if p[4] - p[3] > FLAT_TOL then
		slopes += 1
	end
end

-- what stands on the line ---------------------------------------------------------------------
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { map }
local skip = { map:FindFirstChild("Bounds"), map:FindFirstChild("EdgeWall"), map:FindFirstChild("EdgeWallNorth") }
local function skipped(p: Instance): boolean
	for _, s in skip do
		if s and p:IsDescendantOf(s) then
			return true
		end
	end
	return false
end
local function ownerOf(p: BasePart): Instance
	local node: Instance = p
	local best: Instance = p
	while node.Parent and node.Parent ~= map do
		if node:IsA("Model") then
			best = node
		end
		node = node.Parent :: Instance
	end
	return best
end
local toMove: { [Instance]: string } = {}
local flagged: { [Instance]: string } = {}
for _, pc in pieces do
	local len = pc[2] - pc[1]
	local cy = (pc[3] + pc[4]) / 2 + H / 2
	local box = CFrame.new((pc[1] + pc[2]) / 2, cy, Z)
	for _, p in workspace:GetPartBoundsInBox(box, V3(len, H + (pc[4] - pc[3]), 6), overlap) do
		if skipped(p) or (p.Transparency >= 0.99 and not p.CanCollide) then
			continue
		end
		local owner = ownerOf(p)
		if toMove[owner] or flagged[owner] then
			continue
		end
		local where = string.format("%s at (%.0f, %.0f, %.0f)", p:GetFullName(), p.Position.X, p.Position.Y, p.Position.Z)
		local size = Vector3.zero
		if owner:IsA("Model") then
			local _, s = (owner :: Model):GetBoundingBox()
			size = s
		elseif owner:IsA("BasePart") then
			size = (owner :: BasePart).Size
		end
		if owner:IsA("Model") and (CollectionService:HasTag(owner, "Breakable") or math.max(size.X, size.Z) <= 16) then
			toMove[owner] = where
		else
			flagged[owner] = where
		end
	end
	L.breathe(20)
end

local moveList, flagList = {}, {}
for inst, why in toMove do
	table.insert(moveList, string.format("move %s %s: %s", inst.ClassName, inst.Name, why))
end
for inst, why in flagged do
	table.insert(flagList, string.format("LEFT %s %s: %s", inst.ClassName, inst.Name, why))
end
table.sort(moveList)
table.sort(flagList)
local posts = math.floor((X1 - X0) / POST_STEP) + 1
say("north wall: z %.0f, x %.0f .. %.0f (%.0f studs), ground %.1f .. %.1f; %d pieces (%d on slopes) + %d posts = %d parts (30-stud pieces everywhere would be %d)",
	Z, X0, X1, X1 - X0, math.min(table.unpack(gs)), math.max(table.unpack(gs)), #pieces, slopes, posts, #pieces * 2 + posts, math.ceil((X1 - X0) / 30) * 3)
if DRY then
	say("DRY RUN: %d props to move, %d other things on the line", #moveList, #flagList)
	for _, s in moveList do
		say("  %s", s)
	end
	for _, s in flagList do
		say("  %s", s)
	end
	return table.concat(report, "\n")
end

-- build ----------------------------------------------------------------------------------------
for inst in toMove do
	if not removed then
		removed = Instance.new("Folder")
		removed.Name = "NorthEdgeWall2026_10_27_Removed"
		removed.Parent = ServerStorage
	end
	inst:SetAttribute("RevertParent", (inst.Parent :: Instance):GetFullName())
	inst.Parent = removed
end
local f = L.folder(map, "EdgeWallNorth", true)
L.tag(f, TAG)
local BARRIER = Color3.fromRGB(181, 181, 185)
local PANEL = Color3.fromRGB(122, 118, 108)
for _, pc in pieces do
	local x0, x1, lo, hi = pc[1], pc[2], pc[3], pc[4]
	local len = x1 - x0
	local base = lo - 2 -- sunk into the ground so slopes never open a gap underneath
	local h = H + (hi - lo)
	-- facing east: the panel sits on the map's side (+Z), as on the east / west walls
	local cf = CFrame.lookAt(V3((x0 + x1) / 2, 0, Z), V3(x1, 0, Z))
	L.part({ Name = "EdgeBarrier", Size = V3(2.4, FOOT + (lo - base), len + 0.6), CFrame = cf + V3(0, base + (FOOT + lo - base) / 2, 0),
		Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = BARRIER, CastShadow = false, Tags = { TAG }, Parent = f })
	local ph = h - FOOT
	L.part({ Name = "EdgeWallPanel", Size = V3(0.6, ph, len + 0.6), CFrame = cf * CFrame.new(0.6, 0, 0) + V3(0, lo + FOOT + ph / 2, 0),
		Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = PANEL, CastShadow = true, Tags = { TAG }, Parent = f })
end
local rot = CFrame.lookAt(Vector3.zero, Vector3.xAxis).Rotation
for k = 0, posts - 1 do
	local x = X0 + k * POST_STEP
	local gy = groundY(x)
	L.part({ Name = "EdgeWallPost", Size = V3(1.6, H + 1, 1.6), CFrame = CFrame.new(x, gy + (H + 1) / 2, Z) * rot * CFrame.new(1.2, 0, 0),
		Material = MAT.Metal, Color = Color3.fromRGB(70, 72, 76), CastShadow = false, Tags = { TAG }, Parent = f })
	if k % 50 == 0 then
		L.breathe(10)
	end
end
L.sanitize(f)
say("built: %d parts, %d props moved to ServerStorage, %d things left on the line", L.count(f), #moveList, #flagList)
for _, s in flagList do
	say("  %s", s)
end
return table.concat(report, "\n")
