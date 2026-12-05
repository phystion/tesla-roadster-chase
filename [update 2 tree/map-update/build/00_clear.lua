-- map-update/build/00_clear.lua: makes room. Nothing is destroyed: everything taken out is moved to
-- ServerStorage.MapUpdateRemoved with attribute RevertParent (its parent's full name), and "undo" puts it back.
--   1. OLD EDGE: Map.EdgeWall (the east / west walls), Map.EdgeWallNorth, Map.EdgeBlock (the invisible walls behind
--      them) go to MapUpdateRemoved.OldEdge: the world continues past all three now. (Map.Bounds is replaced by
--      40_edge.lua, which keeps the old one the same way.)
--   2. PROPS IN THE WAY (trees, bushes, lamps, signs, emitters ...): on the new roads' beds inside the old world, on
--      the new ridges, on the railway (the old spur's whole clearance box: the trees and the bush that stood on the
--      track, and its new stretch), and in the stunt sites reserved on old land (world.lua W.StuntSites, old = true)
--      -> MapUpdateRemoved.Props. Anything bigger is LEFT and listed.
--   3. JUNCTION MOUTHS: where a new road leaves an old highway (RN_N north, the Coast highway's NW corner and NE
--      corner) the highway's barrier / sound wall pieces across the mouth go to MapUpdateRemoved.Cut and what is left
--      of each either side of the mouth is rebuilt as a copy in Map.Roads.ExpansionCuts.
-- Modes: "dry" (default: lists, changes nothing), "apply", "undo".
--   return G.load("build/00_clear.lua", G, "dry")
local G, MODE = ...
MODE = MODE or "dry"
G.check("00_clear")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local RN = G.roads()
local W = G.load("build/world.lua", G)
local RL = G.load("src/ReplicatedStorage/Shared/RailLine.lua")
local XP = RN.Expansion
local N = RN.Nodes
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")
local V3 = Vector3.new
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

local function root(): Folder
	local f = ServerStorage:FindFirstChild("MapUpdateRemoved")
	if not f then
		f = Instance.new("Folder")
		f.Name = "MapUpdateRemoved"
		f.Parent = ServerStorage
	end
	return f
end
local function sub(name: string): Folder
	local r = root()
	local f = r:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = r
	end
	return f
end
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
local function stash(inst: Instance, folder: Folder)
	inst:SetAttribute("RevertParent", (inst.Parent :: Instance):GetFullName())
	inst.Parent = folder
end

-- undo -------------------------------------------------------------------------------------------
if MODE == "undo" then
	G.waypoint("Before map update clear undo")
	local back, lost = 0, 0
	local cuts = map.Roads:FindFirstChild("ExpansionCuts")
	if cuts then
		cuts:Destroy()
	end
	local r = ServerStorage:FindFirstChild("MapUpdateRemoved")
	for _, name in { "OldEdge", "Props", "Cut" } do
		local f = r and r:FindFirstChild(name)
		if f then
			for _, inst in f:GetChildren() do
				local parent = resolve(inst:GetAttribute("RevertParent") or "")
				if parent then
					inst:SetAttribute("RevertParent", nil)
					inst.Parent = parent
					back += 1
				else
					lost += 1
				end
			end
			if #f:GetChildren() == 0 then
				f:Destroy()
			end
		end
	end
	G.waypoint("Map update clear undone")
	return string.format("clear undo: %d instances put back, %d with no parent to go back to (left in storage)", back, lost)
end

local APPLY = MODE == "apply"
if APPLY then
	G.waypoint("Before map update clear")
end

-- 1. the old edge ----------------------------------------------------------------------------------
for _, name in { "EdgeWall", "EdgeWallNorth", "EdgeBlock" } do
	local f = map:FindFirstChild(name)
	if f then
		local n = 0
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		say("old edge: Map.%s (%d parts) -> MapUpdateRemoved.OldEdge", name, n)
		if APPLY then
			stash(f, sub("OldEdge"))
		end
	else
		say("old edge: Map.%s already out", name)
	end
end

-- 2. props in the way --------------------------------------------------------------------------------
local own = {}
for _, n in { "Expansion" } do
	local f = map:FindFirstChild(n)
	if f then
		table.insert(own, f)
	end
end
for _, n in { "Expansion", "ExpansionCuts" } do
	local f = map.Roads:FindFirstChild(n)
	if f then
		table.insert(own, f)
	end
end
local function mine(p: Instance): boolean
	for _, f in own do
		if p:IsDescendantOf(f) then
			return true
		end
	end
	return false
end
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { map }
overlap.MaxParts = 2000

local function ownerOf(p: BasePart): Instance
	local node: Instance? = p.Parent
	while node and node ~= map do
		if node:IsA("Model") then
			return node
		end
		node = node.Parent
	end
	return p
end
local function topFolder(inst: Instance): string
	local node: Instance = inst
	while node.Parent and node.Parent ~= map do
		node = node.Parent :: Instance
	end
	return node.Name
end
local SOFT = { Forest = true, Ambient = true, StreetFurniture = true, Props = true, Downtown = true, Escapes = false }
local toMove: { [Instance]: string } = {}
local flagged: { [Instance]: string } = {}
local function consider(p: BasePart, why: string)
	if mine(p) or p == workspace.Terrain then
		return
	end
	local top = topFolder(p)
	if top == "Bounds" or top == "EdgeBlock" or top == "EdgeWall" or top == "EdgeWallNorth" or top == "Roads" then
		return -- the edge is handled above; road pieces by the junction pass below
	end
	if p.Transparency >= 0.99 and not p.CanCollide then
		return -- zones, markers
	end
	local owner = ownerOf(p)
	if toMove[owner] or flagged[owner] then
		return
	end
	local size = Vector3.zero
	if owner:IsA("Model") then
		local _, s = (owner :: Model):GetBoundingBox()
		size = s
	else
		size = (owner :: BasePart).Size
	end
	local where = string.format("%s %s at (%.0f, %.0f, %.0f) [%s]", owner.ClassName, owner:GetFullName(), p.Position.X, p.Position.Y, p.Position.Z, why)
	local small = math.max(size.X, size.Z) <= 45
	if owner:IsA("Model") and (CollectionService:HasTag(owner, "Breakable") or (small and SOFT[top])) then
		toMove[owner] = where
	elseif owner:IsA("BasePart") and small and (top == "Forest" or top == "Ambient") then
		toMove[owner] = where
	else
		flagged[owner] = where
	end
end
local function sweep(cf: CFrame, size: Vector3, why: string)
	for _, p in workspace:GetPartBoundsInBox(cf, size, overlap) do
		consider(p, why)
	end
end

-- 2a. the new roads' beds (every new edge on the ground or on piers that touches the old world)
local OLD = W.Old
local function nearOld(p: Vector3): boolean
	return p.X > OLD.x0 - 150 and p.X < OLD.x1 + 250 and p.Z > OLD.z0 - 150
end
local swept = 0
for i = XP.FirstEdge, XP.LastEdge do
	local e = RN.Edges[i]
	local a, b = N[e.a], N[e.b]
	if e.deck ~= "tunnel" and (nearOld(a) or nearOld(b)) then
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(mid + V3(0, 14, 0), mid + V3(0, 14, 0) + (b - a))
		sweep(cf, V3(e.width + (if e.kind == "highway" then 14 else 10), 34, len + 4), e.road)
		swept += 1
	end
end
-- 2b. the new ridges: whatever stands where the ground rises more than 2.5 studs
local RB = W.RidgeBox
local ridgeN = 0
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") and d.Position.X > RB[1] and d.Position.X < RB[2] and d.Position.Z > RB[3] and d.Position.Z < RB[4] and d.Position.Y < 60 then
		if W.ridge(d.Position.X, d.Position.Z) > 2.7 then
			consider(d, "ridge")
			ridgeN += 1
		end
	end
end
-- 2c. the railway: the old spur's clearance box (22 wide, 24 high over the rails) and the new stretch to the tunnel
do
	local d0, d1 = 0, RL.Tunnels[1].d0
	local n = math.ceil((d1 - d0) / 60)
	for k = 0, n - 1 do
		local a, b = RL.point(d0 + (d1 - d0) * k / n), RL.point(d0 + (d1 - d0) * (k + 1) / n)
		local mid = (a + b) / 2 + V3(0, RL.RailTop + 12.6, 0)
		sweep(CFrame.lookAt(mid, mid + (b - a)), V3(RL.Clearance.width, 24, (b - a).Magnitude), "railway")
	end
end
-- 2d. props no query finds (bushes, grass clumps: CanQuery off), by where they stand: on a new road's bed or its
-- first 8 studs of verge, or within 9 studs of the old spur's centre line
local corr = W.corridors()
local byPlace = 0
for _, m in map:GetDescendants() do
	if m:IsA("Model") and not toMove[m] and not mine(m) then
		local top = topFolder(m)
		if SOFT[top] or CollectionService:HasTag(m, "Breakable") then
			local p = m:GetPivot().Position
			local d = corr(p.X, p.Z)
			local onRail = math.abs(p.X - RL.OldSpur.x) < 9 and p.Z > RL.OldSpur.z0 and p.Z < RL.OldSpur.z1
			local site = W.siteAt(p.X, p.Z, 6)
			local inSite = site ~= nil and site.old == true
			if (d and d < 8) or onRail or inSite then
				local _, s = m:GetBoundingBox()
				if math.max(s.X, s.Z) <= 45 and p.Y < 40 then
					toMove[m] = string.format("Model %s at (%.0f, %.0f, %.0f) [%s]", m:GetFullName(), p.X, p.Y, p.Z, if onRail then "railway" elseif inSite then "stunt site " .. site.name else "road bed")
					byPlace += 1
				end
			end
		end
	end
end
say("props: swept %d road edges, %d parts on the ridges, the railway d 0..%.0f; %d more found by where they stand", swept, ridgeN, RL.Tunnels[1].d0, byPlace)

-- 3. junction mouths in the old highways' barriers ---------------------------------------------------
local roadsF = map.Roads
local cutsF = roadsF:FindFirstChild("ExpansionCuts")
local JUNCTIONS = {
	{ node = "RN_N", toward = "NR_1", width = 52 },
	{ node = XP.Junctions.West, width = 66 },
	{ node = XP.Junctions.East, width = 66 },
}
-- the neighbour a new edge leads to from a junction node
local function newNeighbour(name: string): string?
	for i = XP.FirstEdge, XP.LastEdge do
		local e = RN.Edges[i]
		if e.a == name then
			return e.b
		elseif e.b == name then
			return e.a
		end
	end
	return nil
end
local cutList = {}
for _, j in JUNCTIONS do
	local c = N[j.node]
	local to = N[j.toward or newNeighbour(j.node) :: string]
	local dir = Vector3.new(to.X - c.X, 0, to.Z - c.Z).Unit
	local lat = dir:Cross(Vector3.yAxis)
	local half = j.width / 2 + 10
	-- the highway's edge is 33 from its centre line: look 22 .. 62 out, across the mouth's width
	local centre = c + dir * 42 + V3(0, 12, 0)
	local found = workspace:GetPartBoundsInBox(CFrame.lookAt(centre, centre + dir), V3(half * 2, 30, 40), overlap)
	for _, p in found do
		if p:IsDescendantOf(roadsF) and not mine(p) then
			local s = p.Size
			local look = p.CFrame.LookVector
			local flatDeck = math.abs(p.CFrame.UpVector.Y) > 0.9 and s.X >= 24 and s.Y <= 3
			if flatDeck or p:IsA("WedgePart") then
				continue -- the highway's own deck
			end
			local owner = ownerOf(p)
			if owner:IsA("Model") then
				-- a lamp or sign standing in the mouth
				if not toMove[owner] then
					toMove[owner] = string.format("%s %s [junction %s]", owner.ClassName, owner:GetFullName(), j.node)
				end
			elseif s.Z >= 6 and math.abs(look:Dot(dir)) < 0.6 then
				-- a long piece across the mouth: keep what lies outside it
				local k = look:Dot(lat)
				local l0 = (p.Position - c):Dot(lat)
				local sA, sB = (-half - l0) / k, (half - l0) / k
				if sA > sB then
					sA, sB = sB, sA
				end
				local L = s.Z / 2
				local pieces = {}
				if sA - -L > 1 then
					table.insert(pieces, { -L, math.min(sA, L) })
				end
				if L - sB > 1 then
					table.insert(pieces, { math.max(sB, -L), L })
				end
				table.insert(cutList, { part = p, pieces = pieces, node = j.node })
			else
				flagged[p] = string.format("%s %s size %.0f,%.0f,%.0f [junction %s]", p.ClassName, p:GetFullName(), s.X, s.Y, s.Z, j.node)
			end
		end
	end
end
for _, cinfo in cutList do
	local p = cinfo.part
	say("cut %s (%s, %.0f long) at junction %s -> %d piece(s) kept", p.Name, p.Parent.Name, p.Size.Z, cinfo.node, #cinfo.pieces)
	if APPLY then
		if not cutsF then
			cutsF = Instance.new("Folder")
			cutsF.Name = "ExpansionCuts"
			cutsF.Parent = roadsF
		end
		for _, pc in cinfo.pieces do
			local c = p:Clone()
			c.Size = V3(p.Size.X, p.Size.Y, pc[2] - pc[1])
			c.CFrame = p.CFrame * CFrame.new(0, 0, -(pc[1] + pc[2]) / 2)
			c:SetAttribute("CutFrom", p:GetFullName())
			c.Parent = cutsF
		end
		stash(p, sub("Cut"))
	end
end

-- move the props -------------------------------------------------------------------------------------
local moveList, flagList = {}, {}
local byTop = {}
for inst, why in toMove do
	table.insert(moveList, why)
	local t = topFolder(inst)
	byTop[t] = (byTop[t] or 0) + 1
	if APPLY then
		stash(inst, sub("Props"))
	end
end
for _, why in flagged do
	table.insert(flagList, why)
end
table.sort(moveList)
table.sort(flagList)
local tops = {}
for k, v in byTop do
	table.insert(tops, k .. " " .. v)
end
table.sort(tops)
say("%s: %d props %s (%s); %d other things LEFT in place", MODE, #moveList, if APPLY then "moved to MapUpdateRemoved.Props" else "would move", table.concat(tops, ", "), #flagList)
for _, s in flagList do
	say("  LEFT %s", s)
end
if _G.MU_ClearVerbose then
	for _, s in moveList do
		say("  move %s", s)
	end
end
if APPLY then
	G.waypoint("Map update clear")
end
return table.concat(report, "\n")
