-- build/map/sliproads.lua (traffic agent, 2026-10-27; user: "For the intersection between highway
-- and street, cars can not go straight. instead if cars want to go out make it so its an exit and
-- not an intersection between highway"; stage 3 approved: "Yes, build the slip roads (stage 3).")
-- Lays the slip roads of RoadNetwork.slipCurves() (the exact curves Shared/Traffic drives) as
-- Map.Roads.SlipRoads, opens the highway barrier (and the Ring's sound wall) where a ramp crosses
-- it, closes each street's old at-grade mouth with a barrier (the "nose"), paints the ramps' edge
-- lines and the highway's edge line across the old mouth, and takes away the stop signs where a
-- street now merges and the props standing in a ramp's way.
-- Kept cheap (user: "remember when building ... you need to optimize to not lag"): one box per
-- curve piece (pieces adaptive: at most SAG studs off the curve, up to MAX_PIECE long), only where
-- no road surface already covers the ramp; no shadows, no touch events; lines painted on the parts
-- (L.paintLine), no line parts. Neighbouring pieces alternate a few hundredths of a stud in height
-- (their small overlaps at the joints never flicker), every piece under the existing road top so
-- the highway and the streets stay on top where they overlap.
-- Never destroys anything that was there: removed instances (whole barrier / sound wall pieces,
-- whose kept lengths are re-laid as trimmed copies; stop signs; props) move to
-- ServerStorage.TrafficOverhaul2026_10_27_Removed with attributes RevertParent (old parent's full
-- name) and RemovedBy = "sliproads". Everything this builder makes is tagged
-- TrafficOverhaul2026_10_27 and TrafficOverhaul2026_10_27_Slip. Re-running first puts every
-- removed instance back and deletes its own pieces, so it is repeatable.
-- _G.SlipRevertOnly = true: the undo (everything put back, its pieces deleted, nothing rebuilt).
-- _G.SlipDryRun = true: build nothing; report per ramp the pieces, the terrain under / over them
-- and everything standing in the way (and what would happen to it).
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/sliproads.lua", true))()
--
-- OPEN MOUTHS (contract F2, 2026-11-23; staged copy [update 2 tree/map-expansion/fixes/stage_sliproads/sliproads.lua,
-- the file before it beside it in pre/; every change below is marked "F2 OPEN"). A tester, of the new land: "Pretty
-- much every highway in the new update is cut off with a barrier" and, of a car wedged at a barrier's end, "the fact
-- that its possible for the gap to cause issues when hugging the wall i think should be fixed". _G.SlipOpenMouths
-- (default ON; false = exactly the builder before it, nose and all):
--   * no nose across a road's mouth: a road meets its highway open, with a white stop line (1.2 wide, the road layer's
--     own) across its inbound half 3.5 past the highway's edge, and the highway's edge line left open across the mouth
--     as roads.lua paints it. The noses an earlier run laid are KEPT, not destroyed: moved to
--     ServerStorage.MXRemoved.RoadFixes with their two tags taken off (listed in attribute RoadFixTags) so no re-run
--     of this file deletes them; attributes RoadFix "mouths", RevertParent, KeptAt.
--   * nothing of a barrier between a join's two lanes: a side's INTERIOR is the polygon of its exit curve, across the
--     road, its merge curve (the road data's own points); a kept length of a cut barrier whose middle lies in it is not
--     laid again, and a whole barrier-like piece standing in it (no ramp crossing it: e.g. a highway piece left across a
--     road's mouth) is moved away like a cut one (RemovedBy "sliproads": a re-run puts it back first).
--   * every kept length that ends at a ramp's corridor ends in a FLARE: its last FLARE_LEN studs turned away from its
--     traffic side by FLARE_OFF (1 in 8), the end face behind the lane's outer edge (a lane's edge lies 1.5 past the
--     highway's deck edge, the flare's inner face ends 2 past it): no blunt end a car hugging the edge can catch. The
--     traffic side is the side of the piece facing its own chain's centre line (its folder's name in RoadNetwork), else
--     the side with a road surface 3 studs off it. A kept length too short for its flares is laid whole, shifted
--     outward by FLARE_OFF (both ends behind the lanes' edges).
--   * parts with attribute RoadFix ([update 2 tree/map-expansion/73_road_fixes.lua's: the corner paving, barrier
--     ends) are never cut, moved or reported as in a ramp's way.
-- The corner paving between a road, its lanes and the highway is 73_road_fixes.lua's ("floors"), not this file's.

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = L.V3
local UP = Vector3.yAxis
local N = RN.Nodes
local TOP = RN.ROAD_TOP
local TAG = "TrafficOverhaul2026_10_27"
local SLIP = "TrafficOverhaul2026_10_27_Slip"
local DRY = _G.SlipDryRun == true

local SAG = 0.25 -- a piece's chord may stray this far from the curve
local MAX_PIECE = 40
local DROP = { 0.05, 0.1 } -- piece tops this far under the curve (alternating), below the road top
local LANE_DROP = 0.1 -- a 2-lane side's second curve sits this much lower again (no overlap fights)
local MIN_THICK, MAX_THICK = 1.2, 6
local CORRIDOR_PAD = 1 -- studs either side of the ramp kept clear of barriers / props
local CLEAR_H = 8 -- height above the ramp that must be clear
local EDGE_IN = 0.75 -- the ramp's edge lines this far in from its edge
local NOSE_PAD = 10 -- the old barrier gap at a junction: the road's half width + this (roads.lua)
local PAINT_DIST = 600 -- MaxDistance of the Paint guis this builder creates (roads.lua's: 1400)
-- F2 OPEN: open mouths (see the header); false = the builder exactly as before
local OPEN = _G.SlipOpenMouths ~= false
local FLARE_LEN = 16 -- studs of a kept length's end turned away from its traffic
local FLARE_OFF = 2 -- ... by this much at the end (1 in 8)
local STOP_BACK = 3.5 -- the stop line across a road's inbound half, this far past the highway's edge
local STOP_WIDTH = 1.2 -- (the road layer's own stop line)

local map = L.map()
local roads = map.Roads
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

-- Removed instances ------------------------------------------------------------------------

local removed = ServerStorage:FindFirstChild("TrafficOverhaul2026_10_27_Removed")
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

local function moveAway(inst: Instance, why: string)
	if not removed then
		removed = Instance.new("Folder")
		removed.Name = "TrafficOverhaul2026_10_27_Removed"
		removed.Parent = ServerStorage
	end
	inst:SetAttribute("RevertParent", (inst.Parent :: Instance):GetFullName())
	inst:SetAttribute("RemovedBy", "sliproads")
	inst:SetAttribute("RemovedWhy", why)
	inst.Parent = removed
end

-- a re-run: everything an earlier run took away goes back, its own pieces go
if not DRY then
	local back, lost = 0, 0
	if removed then
		for _, inst in removed:GetChildren() do
			if inst:GetAttribute("RemovedBy") == "sliproads" then
				local parent = resolve(inst:GetAttribute("RevertParent") or "")
				if parent then
					inst:SetAttribute("RevertParent", nil)
					inst:SetAttribute("RemovedBy", nil)
					inst:SetAttribute("RemovedWhy", nil)
					inst.Parent = parent
					back += 1
				else
					lost += 1
				end
			end
		end
	end
	-- F2 OPEN: the noses an earlier run laid are kept (not destroyed): out of the map, their tags off so no later
	-- run of this file finds them
	local kept = 0
	if OPEN then
		local mx = ServerStorage:FindFirstChild("MXRemoved") or Instance.new("Folder")
		mx.Name = "MXRemoved"
		mx.Parent = ServerStorage
		local keep = mx:FindFirstChild("RoadFixes") or Instance.new("Folder")
		keep.Name = "RoadFixes"
		keep.Parent = mx
		for _, inst in CollectionService:GetTagged(SLIP) do
			if inst.Parent and inst:IsA("BasePart") and inst.Name == "SlipNose" and inst:IsDescendantOf(workspace) then
				inst:SetAttribute("RevertParent", (inst.Parent :: Instance):GetFullName())
				inst:SetAttribute("RoadFix", "mouths")
				inst:SetAttribute("RoadFixTags", TAG .. "," .. SLIP)
				inst:SetAttribute("KeptAt", os.time())
				CollectionService:RemoveTag(inst, TAG)
				CollectionService:RemoveTag(inst, SLIP)
				for _, ch in inst:GetDescendants() do
					CollectionService:RemoveTag(ch, TAG)
					CollectionService:RemoveTag(ch, SLIP)
				end
				inst.Parent = keep
				kept += 1
			end
		end
	end
	local gone = 0
	for _, inst in CollectionService:GetTagged(SLIP) do
		if inst.Parent and (inst:IsA("BasePart") or inst:IsA("Frame") or inst:IsA("Model")) then
			inst:Destroy()
			gone += 1
		end
	end
	for _, inst in CollectionService:GetTagged(SLIP) do
		if inst.Parent and inst:IsA("SurfaceGui") and #inst:GetChildren() == 0 then
			inst:Destroy()
		end
	end
	say("re-run: %d removed instances put back (%d without their parent), %d own pieces deleted", back, lost, gone)
	if OPEN then
		say("F2 OPEN: %d noses of an earlier run kept in ServerStorage.MXRemoved.RoadFixes (tags off)", kept)
	end
	if _G.SlipRevertOnly == true then
		-- the undo: everything back as it was, nothing rebuilt
		local f = roads:FindFirstChild("SlipRoads")
		if f then
			f:Destroy()
		end
		table.insert(report, "reverted (nothing rebuilt)")
		return table.concat(report, "\n")
	end
end
local folder = if DRY then nil else L.folder(roads, "SlipRoads", true)
if folder then
	L.tag(folder, TAG)
	L.tag(folder, SLIP)
	-- tag every stroke this run paints and every Paint gui it has to create
	local paintSeg, paintGui = L.paintSeg, L.paintGui
	L.paintGui = function(part: BasePart, face: Enum.NormalId): SurfaceGui
		local had = false
		for _, g in part:GetChildren() do
			if g:IsA("SurfaceGui") and g.Name == "Paint" and g.Face == face then
				had = true
			end
		end
		local g = paintGui(part, face)
		if not had then
			L.tag(g, TAG)
			L.tag(g, SLIP)
			g.MaxDistance = PAINT_DIST -- (a ramp's lines: no need to draw them from across the map)
		end
		return g
	end
	L.paintSeg = function(...): Frame?
		local fr = paintSeg(...)
		if fr then
			L.tag(fr, TAG)
			L.tag(fr, SLIP)
		end
		return fr
	end
end

-- Geometry helpers -------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function distToSeg(p: Vector3, a: Vector3, b: Vector3): number
	local ab = flat(b - a)
	local ap = flat(p - a)
	local l2 = ab:Dot(ab)
	local t = if l2 > 1e-9 then math.clamp(ap:Dot(ab) / l2, 0, 1) else 0
	return (ap - ab * t).Magnitude
end

-- indices of the curve points the pieces run between
local function reduce(pts: { Vector3 }): { number }
	local out = { 1 }
	local i = 1
	while i < #pts do
		local j = i + 1
		while j < #pts do
			local c = j + 1
			local a, b = pts[i], pts[c]
			local ok = flat(b - a).Magnitude <= MAX_PIECE
			if ok then
				for k = i + 1, c - 1 do
					if distToSeg(pts[k], a, b) > SAG then
						ok = false
						break
					end
				end
			end
			if not ok then
				break
			end
			j = c
		end
		table.insert(out, j)
		i = j
	end
	return out
end

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
local function terrainY(p: Vector3): number?
	local r = workspace:Raycast(p + UP * 60, -UP * 140, terrainParams)
	return if r then r.Position.Y else nil
end

-- road surfaces already there (every Map.Roads part, never this builder's own)
local surfParams = RaycastParams.new()
surfParams.FilterType = Enum.RaycastFilterType.Include
surfParams.FilterDescendantsInstances = { roads }
surfParams.RespectCanCollide = true
local function coveredAt(p: Vector3): boolean
	local r = workspace:Raycast(p + UP * 3, -UP * 6, surfParams)
	if not r or CollectionService:HasTag(r.Instance, SLIP) then
		return false
	end
	return r.Position.Y >= p.Y - 0.3 and r.Position.Y <= p.Y + 0.15 and r.Instance.Name ~= "Sidewalk"
end

-- Pieces -----------------------------------------------------------------------------------

-- A ramp's pieces: { a, b (centre-line points), cf (box, top at the piece's top), size, covered }
local function piecesOf(c: any, drop2: number): { any }
	local pts = c.pts
	local idx = reduce(pts)
	local width = c.width
	local out = {}
	-- the turn at each kept point (its two pieces' directions)
	local dirs = {}
	for k = 1, #idx - 1 do
		dirs[k] = flat(pts[idx[k + 1]] - pts[idx[k]]).Unit
	end
	for k = 1, #idx - 1 do
		local a, b = pts[idx[k]], pts[idx[k + 1]]
		local d = dirs[k]
		local function ext(other: Vector3?): number
			if not other then
				return 0
			end
			local cosT = math.clamp(d:Dot(other), -1, 1)
			local half = math.acos(cosT) / 2
			return width / 2 * math.tan(math.min(half, 0.6))
		end
		local e0, e1 = ext(dirs[k - 1]), ext(dirs[k + 1])
		local drop = DROP[(k % 2) + 1] + drop2
		local ta, tb = a - UP * drop, b - UP * drop
		local look = (tb - ta).Unit
		local right = look:Cross(UP).Unit
		local up = right:Cross(look).Unit
		local len = (tb - ta).Magnitude + e0 + e1
		local mid = (ta + tb) / 2 + look * ((e1 - e0) / 2)
		-- terrain under (thickness to reach it) and over (a hill to cut back)
		local lowest, highest = math.huge, -math.huge
		local samples, covered = 0, 0
		for _, u in { 0, 0.5, 1 } do
			for _, s in { -width / 2, -width / 4, 0, width / 4, width / 2 } do
				local p = a:Lerp(b, u) + right * s
				local ty = terrainY(p)
				if ty then
					lowest = math.min(lowest, ty)
					highest = math.max(highest, ty)
				end
				samples += 1
				if coveredAt(p) then
					covered += 1
				end
			end
		end
		local topY = (ta.Y + tb.Y) / 2
		local thick = MIN_THICK
		if lowest < math.huge then
			thick = math.clamp(topY - lowest + 0.6, MIN_THICK, MAX_THICK)
		end
		table.insert(out, {
			a = a,
			b = b,
			dir = d,
			right = right,
			cf = CFrame.fromMatrix(mid - up * (thick / 2), right, up, -look),
			size = V3(width, thick, len),
			top = topY,
			lowest = lowest,
			highest = highest,
			covered = covered == samples,
		})
	end
	return out
end

-- Is world point p inside the corridor of any piece (its box widened by pad, CLEAR_H high)?
local function inCorridor(pieces: { any }, p: Vector3, pad: number): boolean
	for _, pc in pieces do
		local top = pc.cf * CFrame.new(0, pc.size.Y / 2, 0)
		local q = top:PointToObjectSpace(p)
		if math.abs(q.X) <= pc.size.X / 2 + pad and math.abs(q.Z) <= pc.size.Z / 2 + pad and q.Y >= -1.5 and q.Y <= CLEAR_H then
			return true
		end
	end
	return false
end

-- Obstacles --------------------------------------------------------------------------------

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { map }

-- what owns a part for removal: the topmost Model below a Folder (a prop), else the part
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

local function isBarrierLike(p: BasePart): boolean
	if not p:IsDescendantOf(roads) or CollectionService:HasTag(p, SLIP) then
		return false
	end
	if p:GetAttribute("RoadFix") ~= nil then
		return false -- F2 OPEN: 73_road_fixes.lua's pieces are never cut
	end
	local mv = p.MaterialVariant
	-- (a sidewalk slab the ramp crosses is trimmed the same way: a driveway-like cut)
	return p.Name == "SoundWall" or p.Name == "FlyBarrier" or mv == "DP Barrier" or (p.Name == "Sidewalk" and p.ClassName == "Part")
end

local PROTECTED = { Stick = true, Ramp = true, StuntGate = true, PlayerSpawn = true, PoliceSpawn = true, GarageZone = true, RideWall = true }
local function protected(inst: Instance): boolean
	for tag in PROTECTED do
		if CollectionService:HasTag(inst, tag) then
			return true
		end
	end
	for _, d in inst:GetDescendants() do
		for tag in PROTECTED do
			if CollectionService:HasTag(d, tag) then
				return true
			end
		end
	end
	return false
end

-- the size of a model / part (props are small; anything bigger is reported, never moved)
local function extentOf(inst: Instance): Vector3
	if inst:IsA("Model") then
		local _, size = inst:GetBoundingBox()
		return size
	elseif inst:IsA("BasePart") then
		return inst.Size
	end
	return Vector3.zero
end

-- Trim a barrier-like box part to what lies outside every corridor: returns the kept intervals
-- along its long axis (local Z), in studs from its -Z end.
local function keptIntervals(p: BasePart, corridors: { { any } }): ({ { number } }, number)
	local len = p.Size.Z
	local n = math.max(2, math.ceil(len))
	local keep = {}
	local cutAny = false
	local runStart: number? = nil
	for i = 0, n do
		local z = -len / 2 + len * i / n
		local w = p.CFrame * CFrame.new(0, 0, z)
		local inside = false
		for _, pieces in corridors do
			if inCorridor(pieces, w.Position, CORRIDOR_PAD + p.Size.X / 2) then
				inside = true
				break
			end
		end
		if inside then
			cutAny = true
			if runStart then
				table.insert(keep, { runStart, len * i / n })
				runStart = nil
			end
		elseif not runStart then
			runStart = len * i / n
		end
	end
	if runStart then
		table.insert(keep, { runStart, len })
	end
	return keep, if cutAny then 1 else 0
end

local function relay(p: BasePart, keep: { { number } })
	local len = p.Size.Z
	for _, iv in keep do
		local l = iv[2] - iv[1]
		if l >= 2 then
			local c = p:Clone()
			for _, ch in c:GetChildren() do
				ch:Destroy() -- (no copies of welds / lights / guis on a trimmed length)
			end
			c.Size = V3(p.Size.X, p.Size.Y, l)
			c.CFrame = p.CFrame * CFrame.new(0, 0, -len / 2 + (iv[1] + iv[2]) / 2)
			L.tag(c, TAG)
			L.tag(c, SLIP)
			c.Parent = p.Parent
		end
	end
end

-- Sides ------------------------------------------------------------------------------------

local curvesBySide: { [string]: { any } } = {}
for _, c in RN.slipCurves() do
	local key = c.node .. "|" .. c.street
	curvesBySide[key] = curvesBySide[key] or {}
	table.insert(curvesBySide[key], c)
end

local counts = { pieces = 0, skipped = 0, barriersCut = 0, relaid = 0, noses = 0, signs = 0, props = 0, lines = 0, flagged = 0, carve = 0 }
local allCorridors: { { any } } = {}
local sideData = {}

for _, side in RN.slipSides() do
	local key = side.node .. "|" .. side.street
	local curves = curvesBySide[key] or {}
	local J = N[side.node]
	local d = flat(N[side.street] - J).Unit -- toward the street
	local lanes2 = #side.lanes > 1
	local sd = { side = side, ramps = {} }
	for ci, c in curves do
		-- a 2-lane side: the curves of its inner lane (hw 3) sit lower than the outer lane's
		local drop2 = if lanes2 and c.hw == 3 then LANE_DROP else 0
		local pieces = piecesOf(c, drop2)
		table.insert(allCorridors, pieces)
		table.insert(sd.ramps, { curve = c, pieces = pieces })
		local open, len, hill, gap = 0, 0, 0, 0
		for _, pc in pieces do
			len += pc.size.Z
			if not pc.covered then
				open += 1
				if pc.highest > pc.top - 0.1 then
					hill = math.max(hill, pc.highest - pc.top)
				end
				if pc.lowest < pc.top - MAX_THICK then
					gap = math.max(gap, pc.top - pc.lowest)
				end
			end
		end
		say("%s %s %s hw%d: %d pieces (%d covered by road already), %.0f studs; terrain over the top by %.1f, under the deepest box by %.1f",
			c.kind, side.node, side.street, c.hw, #pieces, #pieces - open, len, hill, gap)
		local _ = ci
	end
	table.insert(sideData, sd)
end

-- F2 OPEN: each side's interior (the polygon of its curb lane's exit curve, across the road, its merge curve), the
-- traffic side of a barrier piece, its flared relays --------------------------------------------------------------
local interiors = {} -- { { key, poly = { Vector3 (flat) }, x0, x1, z0, z1, y } }
local function inPoly(x: number, z: number, poly: { Vector3 }): boolean
	local inside = false
	local j = #poly
	for i = 1, #poly do
		local a, b = poly[i], poly[j]
		if (a.Z > z) ~= (b.Z > z) and x < (b.X - a.X) * (z - a.Z) / (b.Z - a.Z) + a.X then
			inside = not inside
		end
		j = i
	end
	return inside
end
if OPEN then
	for key, curves in curvesBySide do
		local ex, me = nil, nil
		for _, c in curves do
			if c.kind == "exit" and (not ex or c.hw > ex.hw) then
				ex = c
			elseif c.kind == "merge" and (not me or c.hw > me.hw) then
				me = c
			end
		end
		if ex and me then
			local poly = {}
			for _, p in ex.pts do
				table.insert(poly, flat(p))
			end
			for _, p in me.pts do
				table.insert(poly, flat(p))
			end
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, p in poly do
				x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
			end
			table.insert(interiors, { key = key, poly = poly, x0 = x0, x1 = x1, z0 = z0, z1 = z1, y = N[ex.node].Y })
		end
	end
end
-- the side whose interior holds world point p (flat), or nil
local function interiorAt(p: Vector3): any?
	for _, it in interiors do
		if p.X >= it.x0 - 1 and p.X <= it.x1 + 1 and p.Z >= it.z0 - 1 and p.Z <= it.z1 + 1 and math.abs(p.Y - it.y) < 12 and inPoly(p.X, p.Z, it.poly) then
			return it
		end
	end
	return nil
end
local chainNodes: { [string]: { string } } = {}
for _, ch in RN.Chains do
	chainNodes[ch.name] = ch.nodes
end
-- +1 when piece p's traffic (its road) lies on its +RightVector side, -1 on the other, nil when it can't tell
local function trafficSign(p: BasePart): number?
	local right = flat(p.CFrame.RightVector)
	if right.Magnitude < 0.5 then
		return nil
	end
	right = right.Unit
	local nodes = p.Parent and chainNodes[(p.Parent :: Instance).Name]
	if nodes then
		-- toward the nearest point of the chain's centre line (the piece's own road)
		local best, bestD = nil, math.huge
		local q = flat(p.Position)
		for i = 1, #nodes - 1 do
			local a, b = N[nodes[i]], N[nodes[i + 1]]
			if a and b then
				local ab = flat(b - a)
				local l2 = ab:Dot(ab)
				local t = if l2 > 1e-9 then math.clamp((q - flat(a)):Dot(ab) / l2, 0, 1) else 0
				local c = flat(a) + ab * t
				local d = (c - q).Magnitude
				if d < bestD then
					best, bestD = c, d
				end
			end
		end
		if best and bestD < 200 and bestD > 0.5 then
			return if (best - q):Dot(right) > 0 then 1 else -1
		end
	end
	-- else: the side with a road surface 3 studs off the piece, at its foot's level
	local foot = (p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)).Position.Y + 1
	local hits = {}
	for _, s in { 1, -1 } do
		local q = p.Position + right * s * (p.Size.X / 2 + 3)
		local r = workspace:Raycast(Vector3.new(q.X, foot + 2.5, q.Z), -UP * 6, surfParams)
		hits[s] = r ~= nil and math.abs(r.Position.Y - foot) < 1.6
	end
	if hits[1] and not hits[-1] then
		return 1
	elseif hits[-1] and not hits[1] then
		return -1
	end
	return nil
end
-- the box of a barrier piece whose inner face runs from local point a to local point b (p's frame; x = across,
-- z = along), `ts` its traffic side (+1 / -1 along local X): the solid lies on the other side of that face
local function flareCF(p: BasePart, a: Vector3, b: Vector3, ts: number): (CFrame, Vector3)
	local l = b - a
	local len = l.Magnitude
	local u = l / len
	local m = Vector3.new(-u.Z, 0, u.X) -- (perpendicular in the local xz plane)
	if m.X * -ts < 0 then
		m = -m -- outward: away from the traffic side
	end
	local c = (a + b) / 2 + m * (p.Size.X / 2)
	local cf = CFrame.lookAt(c, c + u, Vector3.yAxis)
	return p.CFrame * cf, V3(p.Size.X, p.Size.Y, len + 0.1)
end
-- what the open relay of piece p over its kept intervals will be: { cf, size, kind } list, and notes
local function openPlan(p: BasePart, keep: { { number } }): ({ any }, { string })
	local len = p.Size.Z
	local out, notes = {}, {}
	local ts: number? = nil
	local function lp(u: number, x: number): Vector3
		return Vector3.new(x, 0, -len / 2 + u) -- (local point: u studs from the -Z end, x across)
	end
	local wall = p.Name ~= "Sidewalk" -- (a sidewalk slab a ramp crosses is relaid as before: never dropped, never flared)
	for _, iv in keep do
		local a0, b0 = iv[1], iv[2]
		local l = b0 - a0
		if l < 2 then
			continue -- (as relay(): too short to lay)
		end
		if not wall then
			table.insert(out, { cf = p.CFrame * CFrame.new(0, 0, -len / 2 + (a0 + b0) / 2), size = V3(p.Size.X, p.Size.Y, l), kind = "copy" })
			continue
		end
		local mid = p.CFrame * lp((a0 + b0) / 2, 0)
		local it = interiorAt(mid)
		if it then
			table.insert(notes, string.format("not laid again: %.0f of %s inside %s's mouth", l, p:GetFullName(), it.key))
			continue
		end
		local lo, hi = a0 > 0.5, b0 < len - 0.5 -- (an end at a ramp's corridor)
		if (lo or hi) and ts == nil then
			ts = trafficSign(p) or 0
		end
		if not (lo or hi) or ts == 0 then
			if (lo or hi) and ts == 0 then
				table.insert(notes, "no flare (its traffic side is unclear): " .. p:GetFullName())
			end
			table.insert(out, { cf = p.CFrame * CFrame.new(0, 0, -len / 2 + (a0 + b0) / 2), size = V3(p.Size.X, p.Size.Y, l), kind = "copy" })
			continue
		end
		local sgn: number = ts :: number
		local need = (if lo then FLARE_LEN else 0) + (if hi then FLARE_LEN else 0) + 2
		local fl, off = FLARE_LEN, FLARE_OFF
		if l < need then
			if lo and hi then
				-- too short to flare both ends: laid whole, shifted out by FLARE_OFF
				table.insert(out, { cf = p.CFrame * CFrame.new(-sgn * FLARE_OFF, 0, -len / 2 + (a0 + b0) / 2), size = V3(p.Size.X, p.Size.Y, l), kind = "shifted" })
				table.insert(notes, string.format("shifted %.1f out (%.0f long, ramps at both ends): %s", FLARE_OFF, l, p:GetFullName()))
				continue
			end
			fl = l - 1
			off = fl / 8
			if off < 1.6 then
				table.insert(out, { cf = p.CFrame * CFrame.new(-sgn * FLARE_OFF, 0, -len / 2 + (a0 + b0) / 2), size = V3(p.Size.X, p.Size.Y, l), kind = "shifted" })
				table.insert(notes, string.format("shifted %.1f out (%.0f long): %s", FLARE_OFF, l, p:GetFullName()))
				continue
			end
		end
		local a, b = a0 + (if lo then fl else 0), b0 - (if hi then fl else 0)
		local inner = sgn * p.Size.X / 2 -- (the inner face, local x)
		if b - a >= 0.5 then
			table.insert(out, { cf = p.CFrame * CFrame.new(0, 0, -len / 2 + (a + b) / 2), size = V3(p.Size.X, p.Size.Y, b - a), kind = "copy" })
		end
		if hi then
			local cf, size = flareCF(p, lp(b, inner), lp(b0, inner - sgn * off), sgn)
			table.insert(out, { cf = cf, size = size, kind = "flare" })
		end
		if lo then
			local cf, size = flareCF(p, lp(a, inner), lp(a0, inner - sgn * off), sgn)
			table.insert(out, { cf = cf, size = size, kind = "flare" })
		end
	end
	return out, notes
end

-- Obstacles of every ramp (one scan; an obstacle may touch several ramps)
local medianFolder = roads:FindFirstChild("Median")
local seen: { [Instance]: boolean } = {}
local toCut: { BasePart } = {}
local toMove: { [Instance]: string } = {}
local flagged: { [Instance]: string } = {}
for _, sd in sideData do
	for _, r in sd.ramps do
		for _, pc in r.pieces do
			local top = pc.cf * CFrame.new(0, pc.size.Y / 2 + 0.25 + CLEAR_H / 2, 0)
			local size = V3(pc.size.X + CORRIDOR_PAD * 2, CLEAR_H, pc.size.Z)
			for _, p in workspace:GetPartBoundsInBox(top, size, overlap) do
				if seen[p] or CollectionService:HasTag(p, SLIP) or not p:IsA("BasePart") then
					continue
				end
				if p:GetAttribute("RoadFix") ~= nil then
					continue -- F2 OPEN: 73_road_fixes.lua's pieces (paving, barrier ends) are never in a ramp's way
				end
				seen[p] = true
				-- invisible triggers, the median and road surfaces at road level are not in the way
				if (p.Transparency >= 0.99 and not p.CanCollide) or (medianFolder and p:IsDescendantOf(medianFolder)) then
					continue
				end
				local where = string.format("%s at (%.0f, %.0f) for %s %s", p:GetFullName(), p.Position.X, p.Position.Z, r.curve.kind, sd.side.node .. "<" .. sd.side.street)
				-- a road deck piece (flat in the world, whatever its rotation: L.triangle wedges lie on
				-- their side) at about the ramp's level is a surface, not something in the way
				local cf, sz = p.CFrame, p.Size
				local tall = math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
				local deck = p:IsDescendantOf(roads) and tall <= 3.2 and p.Position.Y + tall / 2 <= pc.top + 1.5
				if isBarrierLike(p) and p.Size.Z >= p.Size.X then
					table.insert(toCut, p)
				elseif deck then
					continue
				else
					local owner = ownerOf(p)
					local ext = extentOf(owner)
					local furniture = map:FindFirstChild("StreetFurniture")
					if protected(owner) then
						flagged[owner] = "protected: " .. where
					elseif owner:IsA("Model") and (CollectionService:HasTag(owner, "Breakable") or (furniture and owner:IsDescendantOf(furniture)) or (math.max(ext.X, ext.Z) <= 16 and ext.Y <= 40)) then
						-- props: trees, lamps, signs (breakable or street furniture) and anything small
						toMove[owner] = where
					elseif owner:IsA("BasePart") and p.Name == "Sidewalk" then
						flagged[owner] = "sidewalk: " .. where
					else
						flagged[owner] = string.format("big %s (%.0f x %.0f x %.0f): %s", owner.ClassName, ext.X, ext.Y, ext.Z, where)
					end
				end
			end
		end
		L.breathe(20)
	end
end

-- stop signs where a street now merges (its approach has no stop any more)
local stops = map:FindFirstChild("StreetFurniture") and map.StreetFurniture:FindFirstChild("StopSigns")
for _, sd in sideData do
	local side = sd.side
	local J = N[side.node]
	local d = flat(N[side.street] - J).Unit
	for _, m in (stops and stops:GetChildren() or {}) do
		if m:IsA("Model") and not toMove[m] then
			local plate = m:FindFirstChild("Plate")
			local pos = m:GetPivot().Position
			local rel = flat(pos - J)
			if plate and rel.Magnitude < 90 and rel:Dot(d) > 20 and flat((plate :: BasePart).CFrame.LookVector):Dot(d) > 0.9 then
				toMove[m] = string.format("stop sign at (%.0f, %.0f): %s<%s merges now", pos.X, pos.Z, side.node, side.street)
			end
		end
	end
end

-- F2 OPEN: whole barrier-like pieces standing inside a side's interior (no ramp crosses them: e.g. a highway piece left
-- across a road's mouth) go too
local toDrop: { BasePart } = {}
if OPEN then
	local cutSet = {}
	for _, p in toCut do
		cutSet[p] = true
	end
	local dropSeen = {}
	for _, it in interiors do
		local c = Vector3.new((it.x0 + it.x1) / 2, it.y + 2, (it.z0 + it.z1) / 2)
		for _, p in workspace:GetPartBoundsInBox(CFrame.new(c), V3(it.x1 - it.x0 + 4, 14, it.z1 - it.z0 + 4), overlap) do
			if dropSeen[p] or cutSet[p] or not p:IsA("BasePart") then
				continue
			end
			dropSeen[p] = true
			if isBarrierLike(p) and p.Name ~= "Sidewalk" and p.Size.Z >= p.Size.X and interiorAt(p.Position) then
				table.insert(toDrop, p)
			end
		end
	end
end

-- Report the plan ---------------------------------------------------------------------------

local cutList = {}
for _, p in toCut do
	table.insert(cutList, string.format("cut %s (%.0f long) at (%.0f, %.0f)", p.Name, p.Size.Z, p.Position.X, p.Position.Z))
end
local moveList, flagList = {}, {}
for inst, why in toMove do
	table.insert(moveList, string.format("move %s %s: %s", inst.ClassName, inst.Name, why))
end
for inst, why in flagged do
	table.insert(flagList, string.format("LEFT %s %s: %s", inst.ClassName, inst.Name, why))
end
table.sort(cutList)
table.sort(moveList)
table.sort(flagList)

if DRY then
	say("DRY RUN: %d barrier / wall pieces to trim, %d props / signs to move, %d things left in a ramp's way", #cutList, #moveList, #flagList)
	for _, s in cutList do
		say("  %s", s)
	end
	for _, s in moveList do
		say("  %s", s)
	end
	for _, s in flagList do
		say("  %s", s)
	end
	if OPEN then
		-- F2 OPEN: what the open relay would lay
		local kinds = { copy = 0, flare = 0, shifted = 0 }
		local notes = {}
		for _, p in toCut do
			local keep = keptIntervals(p, allCorridors)
			local plan, ns = openPlan(p, keep)
			for _, q in plan do
				kinds[q.kind] += 1
			end
			for _, n in ns do
				table.insert(notes, n)
			end
		end
		say("F2 OPEN (dry): no nose at %d sides (a stop line each); the cut pieces' kept lengths: %d laid as before, %d flared ends, %d shifted out; %d whole pieces inside a mouth to move away",
			#sideData, kinds.copy, kinds.flare, kinds.shifted, #toDrop)
		table.sort(notes)
		for _, n in notes do
			say("  %s", n)
		end
		for _, p in toDrop do
			say("  move away (inside a mouth): %s at (%.0f, %.0f), %.0f long", p:GetFullName(), p.Position.X, p.Position.Z, p.Size.Z)
		end
	end
	return table.concat(report, "\n")
end

-- Build --------------------------------------------------------------------------------------

local ASPHALT = { Name = "SlipRoad", Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), CastShadow = false, Tags = { TAG, SLIP } }

-- 1. barrier / sound wall lengths a ramp crosses: the piece goes, its kept lengths come back
local openCounts = { copy = 0, flare = 0, shifted = 0, inside = 0, dropped = 0, lines = 0 }
for _, p in toCut do
	local keep = keptIntervals(p, allCorridors)
	if OPEN then
		-- F2 OPEN: the kept lengths outside every mouth, their ends at a ramp flared
		local plan = openPlan(p, keep)
		for _, q in plan do
			local c = p:Clone()
			for _, ch in c:GetChildren() do
				ch:Destroy()
			end
			c.Size = q.size
			c.CFrame = q.cf
			if q.kind ~= "copy" then
				c:SetAttribute("SlipFlare", q.kind)
			end
			L.tag(c, TAG)
			L.tag(c, SLIP)
			c.Parent = p.Parent
			openCounts[q.kind] += 1
		end
		counts.relaid += #plan
	else
		relay(p, keep)
		counts.relaid += #keep
	end
	moveAway(p, "slip road crosses it")
	counts.barriersCut += 1
end
-- F2 OPEN: whole pieces inside a mouth
for _, p in toDrop do
	moveAway(p, "inside a slip join's mouth (F2 OPEN)")
	openCounts.dropped += 1
end
-- 2. stop signs / props
for inst, why in toMove do
	moveAway(inst, why)
	if why:find("stop sign") then
		counts.signs += 1
	else
		counts.props += 1
	end
end
counts.flagged = #flagList

-- 3. the ramps
for _, sd in sideData do
	for _, r in sd.ramps do
		for _, pc in r.pieces do
			if pc.covered then
				counts.skipped += 1
			else
				local props = table.clone(ASPHALT)
				props.Size = pc.size
				props.CFrame = pc.cf
				props.Parent = folder
				L.part(props)
				counts.pieces += 1
			end
		end
	end
	L.breathe(10)
end

-- 4. the nose: the highway's barrier across the street's old mouth (where roads.lua left its gap)
for _, sd in sideData do
	local side = sd.side
	local J = N[side.node]
	if OPEN then
		-- F2 OPEN: no nose and no edge line across the mouth; a stop line across the road's inbound half (the lanes on
		-- the right of a driver heading for the highway), STOP_BACK past the highway's edge, centre + 1.6 to edge - 1.2
		local outward = flat(N[side.street] - J).Unit
		local rin = (-outward):Cross(UP).Unit
		local at = J + outward * (side.inEdge.width / 2 + STOP_BACK) + UP * TOP
		local drawn = L.paintLine(at + rin * 1.6, at + rin * (side.edge.width / 2 - 1.2), STOP_WIDTH, L.C.LineWhite, {})
		counts.lines += drawn
		if drawn > 0 then
			openCounts.lines += 1
		else
			say("F2 OPEN: no road surface for the stop line at %s<%s", side.node, side.street)
		end
		continue
	end
	-- the highway edge on the street's side, along the edge the exit comes in on
	local e = side.inEdge
	local other = if e.a == side.node then e.b else e.a
	local along = flat(J - N[other]).Unit -- driving toward J
	local outward = flat(N[side.street] - J).Unit
	local right = along:Cross(UP).Unit
	if right:Dot(outward) < 0 then
		right = -right
	end
	local hw = e.width / 2
	local gapHalf = side.edge.width / 2 + NOSE_PAD
	local template: BasePart? = nil
	for _, p in toCut do
		if p.MaterialVariant == "DP Barrier" and p.Name ~= "FlyBarrier" then
			template = p
			break
		end
	end
	if template then
		local base = J + right * (hw + 1) + UP * (TOP + 3.2 - 2.1) -- (barrier centre: top 3.2 over the road)
		local cf = CFrame.lookAt(base, base + along)
		local nose = template:Clone()
		for _, ch in nose:GetChildren() do
			ch:Destroy()
		end
		nose.Name = "SlipNose"
		nose.Size = V3(template.Size.X, template.Size.Y, gapHalf * 2 + 1.6)
		nose.CFrame = cf
		L.tag(nose, TAG)
		L.tag(nose, SLIP)
		nose.Parent = folder
		counts.noses += 1
		-- the highway's edge line across the old mouth (roads.lua paints it with the same gap)
		local lat = hw - 1.5
		local pa, pb = J + right * lat - along * gapHalf + UP * TOP, J + right * lat + along * gapHalf + UP * TOP
		counts.lines += L.paintLine(pa, pb, 0.6, L.C.LineWhite, {})
	else
		say("no barrier template near %s<%s: nose skipped", side.node, side.street)
	end
end

-- 5. the ramps' edge lines, where they leave the highway's / the street's carriageway
local function insideCarriageway(p: Vector3, side: any): boolean
	for _, e in { side.inEdge, side.outEdge, side.edge } do
		local a, b = N[e.a], N[e.b]
		local ab = flat(b - a)
		local t = math.clamp(flat(p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		local lat = (flat(p - a) - ab * t).Magnitude
		local limit = if e.kind == "highway" then e.width / 2 - 1.5 else e.width / 2 - 0.5
		if t > 0 and t < 1 and lat < limit then
			return true
		end
	end
	return false
end
for _, sd in sideData do
	for _, r in sd.ramps do
		local c = r.curve
		local pts = c.pts
		for _, s in { -1, 1 } do
			local off = s * (c.width / 2 - EDGE_IN)
			local line = {}
			for i, p in pts do
				local dir = flat((pts[math.min(i + 1, #pts)] - pts[math.max(i - 1, 1)])).Unit
				local q = p + dir:Cross(UP).Unit * off
				table.insert(line, { q, insideCarriageway(q, sd.side) })
			end
			-- runs of points outside the carriageways, each run thinned like the pieces (a stroke
			-- per straight-enough stretch, not one per 3-stud curve point)
			local i = 1
			while i <= #line do
				if line[i][2] then
					i += 1
				else
					local run = {}
					while i <= #line and not line[i][2] do
						table.insert(run, line[i][1])
						i += 1
					end
					if #run >= 2 then
						local keep = reduce(run)
						for k = 1, #keep - 1 do
							counts.lines += L.paintLine(run[keep[k]], run[keep[k + 1]], 0.5, L.C.LineWhite, {})
						end
					end
				end
			end
		end
		L.breathe(10)
	end
end

say("built: %d ramp pieces (%d stretches already covered by road skipped), %d barrier / wall pieces trimmed (%d lengths re-laid), %d noses, %d stop signs and %d props moved to ServerStorage, %d strokes painted, %d things left in a ramp's way",
	counts.pieces, counts.skipped, counts.barriersCut, counts.relaid, counts.noses, counts.signs, counts.props, counts.lines, counts.flagged)
if OPEN then
	say("F2 OPEN: no nose at %d sides, %d stop lines painted; kept lengths: %d laid as before, %d flared ends, %d shifted out; %d whole pieces inside a mouth moved away",
		#sideData, openCounts.lines, openCounts.copy, openCounts.flare, openCounts.shifted, openCounts.dropped)
end
for _, s in flagList do
	say("  %s", s)
end
return table.concat(report, "\n")
