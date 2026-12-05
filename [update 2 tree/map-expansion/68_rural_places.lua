-- map-expansion/68_rural_places.lua (contract X, 2026-11-22): THE PLACES ALONG THE SIDE ROADS, their trees, rocks, boost
-- pads and the T's stop signs, for the region "rural" (_G.MX_REGION = "rural": layouts/rural.lua's W.Places, W.Trees,
-- W.Rocks, W.Boosts). Run after 68_rural_roads.lua "grade", 40_roads.lua and 60_world.lua "net" (the stop signs read
-- the road data).
--   "dry"   everything built into a folder that is never parented (the real counts: parts, lights, per kind), the
--           ground work counted, nothing written
--   "apply" (re-running replaces: "undo" first) in the background, _G.MX_RuralPlaces: each place's ground (its yard and
--           buildings' pad level with its road's plain, the shoulder back to the ground as it was; a field or an
--           orchard on the ground as it is; drives, yards, crop rows and quays as the ground's own material), then its
--           buildings and props; the groves, the rocks, the boost pads; the STOP signs (city2/45_signals.lua)
--   "undo"  the folders gone, the ground pasted back newest first, anything moved off a place put back
--   "check" read only: every prop crashable (tagged Breakable, or a Model the breakables pass knows: Tree, Lamp, Bench),
--           every building a Model of Map.MXBuildings.Rural with its footprint (C2Rect), nothing floating (each prop's
--           and building's foot within 0.6 of the ground under it), nothing within 2 of a deck, the counts within 1,024
--           of W.Spots
-- OWNS Map.MXBuildings.Rural (the buildings: solid, anchored, CanTouch off, RideWall once 80_ridewalls.lua has
-- { "MXBuildings", "Rural" } in its list), Map.MXLand.Rural (props, piers, groves, rocks, boost pads), Map.MXLand.
-- StopSignsRural / SignalsRural; records in ServerStorage.MXRemoved.RuralPlaces (TerrainRegions: Corner, Order; moved
-- things: MXParent). Every part this makes carries no shadow but the buildings' bodies, roofs and the trees.
-- Buildings: ServerStorage.MXKit.House (the towns' house, 57_fill.lua's) and part-built ones (cottage, barn, silo,
-- water tower, mast, lighthouse, screen, shed, tower): no Creator Store model, nothing new from outside the place.
local C, mode = ...
local W = C.world()
assert(W.region == "rural", "68_rural_places.lua is the rural region's (_G.MX_REGION = \"rural\")")
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local T = workspace.Terrain
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local UP = Vector3.yAxis
local DRY = mode == "dry"
local TAG = C.tag -- (attribute MX on what this makes: "rural")
local REC = W.Records.places

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

----------------------------------------------------------------------------------------
-- UNDO
----------------------------------------------------------------------------------------
-- (and the ground boxes it pasted back: x0, z0, x1, z1 each, for clearDecks further down)
local function undo(): (string, { { number } })
	local n = 0
	local land = map:FindFirstChild("MXLand")
	local builds = map:FindFirstChild("MXBuildings")
	for _, f in { builds and builds:FindFirstChild("Rural"), land and land:FindFirstChild("Rural"), land and land:FindFirstChild("StopSignsRural"),
		land and land:FindFirstChild("SignalsRural") } do
		if f then
			f:Destroy()
			n += 1
		end
	end
	local removed = SS:FindFirstChild("MXRemoved")
	local held = removed and removed:FindFirstChild(REC)
	local pasted, back = 0, 0
	local boxes = {}
	if held then
		local list = {}
		for _, c in held:GetChildren() do
			if c:IsA("TerrainRegion") then table.insert(list, c) end
		end
		table.sort(list, function(a, b) return a:GetAttribute("Order") > b:GetAttribute("Order") end)
		for _, tr in list do
			local c = tr:GetAttribute("Corner")
			local cells = (tr :: any).SizeInCells
			T:PasteRegion(tr :: any, Vector3int16.new(c.X, c.Y, c.Z), true)
			if cells then table.insert(boxes, { c.X * 4, c.Z * 4, (c.X + cells.X) * 4, (c.Z + cells.Z) * 4 }) end
			tr:Destroy()
			pasted += 1
		end
		for _, c in held:GetChildren() do
			if c:GetAttribute("MXParent") then
				C.putBack(c)
				back += 1
			end
		end
	end
	return ("%d folders removed, %d ground boxes pasted back, %d things put back"):format(n, pasted, back), boxes
end

----------------------------------------------------------------------------------------
-- THE STYLES (the region's look: grass and desert on the mainland, harbour in the west, snow in the east, beach on
-- Coral Key): walls, roofs, trims, the yard's and the drive's ground
----------------------------------------------------------------------------------------
local STYLE = {
	grass = { wall = MAT.Plaster, walls = { RGB(238, 230, 210), RGB(244, 242, 236), RGB(236, 220, 170), RGB(178, 196, 170), RGB(196, 204, 214) },
		roof = MAT.RoofShingles, roofs = { RGB(70, 72, 78), RGB(96, 70, 56), RGB(118, 54, 46) }, trim = RGB(242, 240, 234), pitch = 0.55,
		yard = MAT.Ground, drive = MAT.Ground, crop = { MAT.Mud, MAT.LeafyGrass }, trees = { "Tree1", "Tree3" } },
	desert = { wall = MAT.Plaster, walls = { RGB(204, 150, 110), RGB(222, 190, 150), RGB(190, 112, 80), RGB(232, 214, 186) },
		roof = MAT.ClayRoofTiles, roofs = { RGB(176, 92, 64), RGB(160, 84, 60) }, trim = RGB(120, 82, 58), pitch = 0.3,
		yard = MAT.Sandstone, drive = MAT.Sand, crop = { MAT.Ground, MAT.Grass }, trees = {} },
	harbour = { wall = MAT.WoodPlanks, walls = { RGB(98, 120, 140), RGB(150, 62, 54), RGB(232, 232, 228), RGB(140, 146, 150), RGB(196, 160, 82) },
		roof = MAT.RoofShingles, roofs = { RGB(54, 58, 64), RGB(70, 76, 84) }, trim = RGB(236, 236, 232), pitch = 0.6,
		yard = MAT.Cobblestone, drive = MAT.Ground, crop = { MAT.Mud, MAT.Grass }, trees = { "Tree1", "Tree3" } },
	snow = { wall = MAT.Wood, walls = { RGB(92, 64, 48), RGB(112, 80, 58), RGB(140, 54, 46), RGB(128, 104, 82) },
		roof = MAT.Snow, roofs = { RGB(240, 244, 248) }, trim = RGB(62, 50, 42), pitch = 0.75,
		yard = MAT.Snow, drive = MAT.Ground, crop = { MAT.Ground, MAT.Snow }, trees = { "Pine1", "Pine2" } },
	beach = { wall = MAT.WoodPlanks, walls = { RGB(255, 190, 180), RGB(170, 230, 210), RGB(170, 210, 245), RGB(250, 232, 170), RGB(242, 242, 238) },
		roof = MAT.ClayRoofTiles, roofs = { RGB(246, 244, 238), RGB(236, 140, 118) }, trim = RGB(250, 250, 246), pitch = 0.4,
		yard = MAT.Sand, drive = MAT.Sand, crop = { MAT.Sand, MAT.LeafyGrass }, trees = { "Palm" } },
}
local WOOD = RGB(150, 108, 74)
local GREENS = { RGB(58, 132, 62), RGB(72, 150, 70), RGB(48, 118, 66), RGB(86, 158, 78) } -- (57_fill.lua's palm fronds)

----------------------------------------------------------------------------------------
-- THE PROTOTYPES that stand in the place: the towns' house, the game's fall trees and pines, a beach umbrella, the
-- ground boost pad
----------------------------------------------------------------------------------------
local MXKIT = SS:FindFirstChild("MXKit")
local HOUSE = MXKIT and MXKIT:FindFirstChild("House")
local PROPS = SS:FindFirstChild("MapProps")
local FALL = PROPS and PROPS:FindFirstChild("Fall")
local TREE_PROTO = {}
for _, nm in { "Tree1", "Tree3", "Palm" } do
	TREE_PROTO[nm] = FALL and FALL:FindFirstChild(nm)
end
for _, d in (if PROPS then PROPS:GetDescendants() else {}) do
	if d:IsA("Model") and (d.Name == "Pine1" or d.Name == "Pine2") and not TREE_PROTO[d.Name] then TREE_PROTO[d.Name] = d end
end
local UMBRELLA
do
	local coast = map:FindFirstChild("Coast")
	for _, d in (if coast then coast:GetDescendants() else {}) do
		if d:IsA("Model") and d.Name == "BeachUmbrella" and d:FindFirstChild("UmbrellaPole") then
			UMBRELLA = d
			break
		end
	end
end
-- the game's own boost pad (build/map/loopboosts.lua's, TrackKit's Pieces.boost): a Model of Map.LoopBoosts holding the
-- plate `BoostPad` (tag RaceBoost, attribute MaxAngle, 20 x 0.12 x 26) and its six `Chevron` parts; the first one that
-- is 20 x 26 with six chevrons, else the first with a plate
local PAD
do
	local lb = map:FindFirstChild("LoopBoosts")
	local any
	for _, m in (if lb then lb:GetChildren() else {}) do
		local plate = m:IsA("Model") and m:FindFirstChild("BoostPad")
		if not (plate and plate:IsA("BasePart")) then continue end
		local chev = 0
		for _, q in m:GetChildren() do
			if q.Name == "Chevron" and q:IsA("BasePart") then chev += 1 end
		end
		any = any or m
		if chev == 6 and math.abs(plate.Size.X - 20) < 0.5 and math.abs(plate.Size.Z - 26) < 0.5 then
			PAD = m
			break
		end
	end
	PAD = PAD or any
end
local KIND_NAMES = { [1] = "Tree1", [3] = "Tree3", [4] = "Palm", [5] = "Pine1", [6] = "Pine2" }

----------------------------------------------------------------------------------------
-- WHERE THINGS GO: the folders (in "dry" a folder that is never parented), the counts, the ground's records
----------------------------------------------------------------------------------------
local counts = { parts = 0, lights = 0, buildings = 0, props = 0, trees = 0, rocks = 0, pads = 0, boxes = 0, cut = 0, fill = 0, moved = 0, skipped = {}, overlap = 0,
	kept = 0, resettled = 0, rebuilt = 0, deckCut = 0, lowered = 0, rayDiff = 0 }
local perKind = {}
local BROOT, LROOT
local held, order = nil, 0
local function skip(why: string)
	counts.skipped[why] = (counts.skipped[why] or 0) + 1
end

-- THE GROUND AT (x, z) (water ignored; nil: none). A ray does NOT see terrain written a moment before: WriteVoxelChannels
-- changes the voxels at once but the terrain's collision (what a ray hits) only once Studio has rebuilt it, frames later
-- (2026-11-22, the coordinator's build: MidHamlet's fences stood 11 .. 13 over its yard, cut 11 under the old ground just
-- before they were placed). So every column this run writes keeps its new top here (`written`, its 4-stud column's
-- centre: the top cell's centre + 4 x its occupancy = the height the column was shaped to), and the ground between
-- column centres is the bilinear blend of the four round it, each from `written` where this run wrote it and from a ray
-- where it did not (that ground is as it stood). No written column near: a plain ray at the spot.
local written: { [number]: number } = {}
local function colKey(ix: number, iz: number): number
	return ix * 65536 + iz
end
-- THE PLACES' OWN GROUND: once a place is built, the columns of its footprint (and the strip before it, its drive's) are
-- its own (`claimed`: the place's number): no later place's yard shoulder changes them (places may stand 30 apart and a
-- shoulder reaches 24 .. 40, so a later one would reshape the ground under an earlier one's fences, benches and
-- buildings: the coordinator's floaters by the stand-in). `nowPlace`: the place being built (0: none)
local claimed: { [number]: number } = {}
local nowPlace = 0
-- (the ground boxes this run wrote ("apply") or pasted back ("undo"): x0, z0, x1, z1; see clearDecks)
local boxesXZ: { { number } } = {}
local function rayGround(x: number, z: number): number?
	return C.groundY(x, z, 700)
end
-- (`TRUST_RAYS`: set for the last pass, once rays are seen to hit what this run wrote: then the ground is what a ray
-- hits, the same ground "check" reads; `probes`: one written column per box, the one changed most, to see that by)
local TRUST_RAYS = false
local probes: { { number } } = {}
local function ground(x: number, z: number): number?
	if TRUST_RAYS then return rayGround(x, z) end
	local fx, fz = (x - 2) / 4, (z - 2) / 4
	local i0, k0 = math.floor(fx), math.floor(fz)
	local u, v = fx - i0, fz - k0
	local w00, w10, w01, w11 = written[colKey(i0, k0)], written[colKey(i0 + 1, k0)], written[colKey(i0, k0 + 1)], written[colKey(i0 + 1, k0 + 1)]
	if not (w00 or w10 or w01 or w11) then return rayGround(x, z) end
	local h00 = w00 or rayGround(i0 * 4 + 2, k0 * 4 + 2)
	local h10 = w10 or rayGround(i0 * 4 + 6, k0 * 4 + 2)
	local h01 = w01 or rayGround(i0 * 4 + 2, k0 * 4 + 6)
	local h11 = w11 or rayGround(i0 * 4 + 6, k0 * 4 + 6)
	if not (h00 and h10 and h01 and h11) then return rayGround(x, z) end
	return (h00 * (1 - u) + h10 * u) * (1 - v) + (h01 * (1 - u) + h11 * u) * v
end
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.FilterDescendantsInstances = { T }
waterParams.IgnoreWater = false
-- the water's surface at (x, z) (nil: no water there)
local function waterAt(x: number, z: number): number?
	local r = workspace:Raycast(V3(x, 200, z), V3(0, -260, 0), waterParams)
	return if r and r.Material == MAT.Water then r.Position.Y else nil
end

----------------------------------------------------------------------------------------
-- THE GROUND'S WORK: a rectangle (centre c, its axes t / n, half sizes hw along t and hd along n) and a rule per column
-- fn(a, b, dout, g, surf) -> h (the new surface; nil = leave it), mat (the top's material; nil = keep), paintOnly
-- (a = along t, b = along n from the centre, dout = how far outside the rectangle, g = the ground now). Each box is
-- kept first (Terrain:CopyRegion, attributes Corner and Order); in "dry" only counted.
----------------------------------------------------------------------------------------
local function shapeRect(c: Vector3, t: Vector3, n: Vector3, hw: number, hd: number, reach: number, fn: any)
	local ax = math.abs(t.X) * hw + math.abs(n.X) * hd + reach
	local az = math.abs(t.Z) * hw + math.abs(n.Z) * hd + reach
	local gmin, gmax = math.huge, -math.huge
	for x = c.X - ax, c.X + ax, 16 do
		for z = c.Z - az, c.Z + az, 16 do
			local g = ground(x, z)
			if g then gmin, gmax = math.min(gmin, g), math.max(gmax, g) end
		end
	end
	if gmin == math.huge then return end
	gmin = math.min(gmin, c.Y - 14)
	gmax = math.max(gmax, c.Y + 14)
	local region = Region3.new(V3(c.X - ax, gmin - 8, c.Z - az), V3(c.X + ax, gmax + 8, c.Z + az)):ExpandToGrid(4)
	local v = T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local corner = region.CFrame.Position - region.Size / 2
	local size = region.Size / 4
	local cut, fill, changed = 0, 0, false
	local probe, probeBy = nil, 1
	for ix = 1, size.X do
		local x = corner.X + 4 * ix - 2
		for iz = 1, size.Z do
			local z = corner.Z + 4 * iz - 2
			local rx, rz = x - c.X, z - c.Z
			local a, b = rx * t.X + rz * t.Z, rx * n.X + rz * n.Z
			local ex, ez = math.max(math.abs(a) - hw, 0), math.max(math.abs(b) - hd, 0)
			local dout = math.sqrt(ex * ex + ez * ez)
			if dout > reach then continue end
			-- (another place's own ground: left as that place left it)
			local owner = claimed[colKey((x - 2) // 4, (z - 2) // 4)]
			if owner and owner ~= nowPlace then
				if dout <= 0 then counts.overlap += 1 else counts.kept += 1 end
				continue
			end
			local top, g, surf = nil, nil, MAT.Grass
			for iy = size.Y, 1, -1 do
				local o = v.SolidOccupancy[ix][iy][iz]
				if o > 0 then
					top, g, surf = iy, corner.Y + 4 * iy - 2 + 4 * o, v.SolidMaterial[ix][iy][iz]
					break
				end
			end
			if not top or top == size.Y then continue end
			local h, mat, paintOnly = fn(a, b, dout, g :: number, surf)
			if h == nil and mat == nil then continue end
			if paintOnly then
				-- the material of the top two solid cells
				for iy = top, math.max(1, top - 1), -1 do
					if v.SolidOccupancy[ix][iy][iz] > 0 and v.SolidMaterial[ix][iy][iz] ~= mat then
						v.SolidMaterial[ix][iy][iz] = mat
						changed = true
					end
				end
				continue
			end
			if h == nil then continue end
			for iy = 1, size.Y do
				local y = corner.Y + 4 * iy - 2
				local eo = v.SolidOccupancy[ix][iy][iz]
				local o = math.clamp((h - y) / 4, 0, 1)
				-- (a cell meant to be empty is emptied however little is in it: a sliver left over a cut column is its top)
				if math.abs(o - eo) > 0.001 or (o <= 0 and eo > 0) then
					cut += math.max(eo - o, 0) * 64
					fill += math.max(o - eo, 0) * 64
					v.SolidOccupancy[ix][iy][iz] = o
					v.SolidMaterial[ix][iy][iz] = if o <= 0 then MAT.Air elseif eo <= 0 then (mat or surf) else v.SolidMaterial[ix][iy][iz]
					v.LiquidOccupancy[ix][iy][iz] = 0
					changed = true
				end
				-- the top's material (a yard, a quay)
				if mat and o > 0 and y + 2 >= h - 4 then
					v.SolidMaterial[ix][iy][iz] = mat
					changed = true
				end
			end
			-- (this column's new top, for everything this run stands on it: rays see it only frames later)
			written[colKey((x - 2) // 4, (z - 2) // 4)] = h
			if math.abs(h - (g :: number)) > probeBy then probe, probeBy = { x, z, g :: number }, math.abs(h - (g :: number)) end
		end
	end
	counts.boxes += 1
	counts.cut += cut
	counts.fill += fill
	if DRY or not changed then return end
	if probe then table.insert(probes, probe) end
	local c0 = V3(corner.X // 4, corner.Y // 4, corner.Z // 4)
	local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(c0.X, c0.Y, c0.Z),
		Vector3int16.new(c0.X + region.Size.X // 4 - 1, c0.Y + region.Size.Y // 4 - 1, c0.Z + region.Size.Z // 4 - 1)))
	order += 1
	copy.Name = ("G%05d"):format(order)
	copy:SetAttribute("Corner", c0)
	copy:SetAttribute("Order", order)
	copy.Parent = held
	T:WriteVoxelChannels(region, 4, { SolidMaterial = v.SolidMaterial, SolidOccupancy = v.SolidOccupancy, LiquidOccupancy = v.LiquidOccupancy })
	table.insert(boxesXZ, { corner.X, corner.Z, corner.X + region.Size.X, corner.Z + region.Size.Z })
end
-- NO GROUND OVER THIS REGION'S DECKS (2026-11-23, the coordinator: after a places rebuild two spots of ground stood
-- over MillRoad's deck at (5127, -1972) and (5130, -1964): the ground the places' boxes kept from before them had
-- them, so "undo" pasted them back): in every box this run wrote or pasted back, each column within the deck's half
-- width + 2 of one of this region's deck lines (68_rural_roads.lua's own band: the bed under the deck, its plain 2
-- beyond the edge; its shoulder starts there and is left alone) whose top stands over the deck's plain (0.6 under
-- the deck's top) is cut to that plain. Never raised; not kept for undo (ground over a deck is never wanted back).
-- Returns the columns cut.
local function clearDecks(): number
	if #boxesXZ == 0 then return 0 end
	local cutN = 0
	local reach = W.HALF + 2
	for _, ch in W.Chains do
		local pts = ch.pts
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local px0, px1 = math.min(a.X, b.X) - reach - 4, math.max(a.X, b.X) + reach + 4
			local pz0, pz1 = math.min(a.Z, b.Z) - reach - 4, math.max(a.Z, b.Z) + reach + 4
			local d = flat(b) - flat(a)
			local len = d.Magnitude
			if len < 0.01 then continue end
			local u = d / len
			for _, bx in boxesXZ do
				local ox0, ox1 = math.max(px0, bx[1]), math.min(px1, bx[3])
				local oz0, oz1 = math.max(pz0, bx[2]), math.min(pz1, bx[4])
				if ox0 >= ox1 or oz0 >= oz1 then continue end
				local ylo = math.min(a.Y, b.Y) + W.TOP - 12
				local yhi = math.max(a.Y, b.Y) + W.TOP + 12
				local region = Region3.new(V3(ox0, ylo, oz0), V3(ox1, yhi, oz1)):ExpandToGrid(4)
				local v = T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
				local corner = region.CFrame.Position - region.Size / 2
				local size = region.Size / 4
				local changed = false
				for ix = 1, size.X do
					local x = corner.X + 4 * ix - 2
					for iz = 1, size.Z do
						local z = corner.Z + 4 * iz - 2
						local rx, rz = x - a.X, z - a.Z
						local s = rx * u.X + rz * u.Z
						if s < -2 or s > len + 2 then continue end
						if math.abs(rx * u.Z - rz * u.X) > reach then continue end
						local plain = a.Y + (b.Y - a.Y) * math.clamp(s / len, 0, 1) + W.TOP - 0.6
						local top, g = nil, nil
						for iy = size.Y, 1, -1 do
							local o = v.SolidOccupancy[ix][iy][iz]
							if o > 0 then
								top, g = iy, corner.Y + 4 * iy - 2 + 4 * o
								break
							end
						end
						if not top or top == size.Y or (g :: number) <= plain + 0.02 then continue end
						for iy = 1, size.Y do
							local y = corner.Y + 4 * iy - 2
							local o = math.clamp((plain - y) / 4, 0, 1)
							if o < v.SolidOccupancy[ix][iy][iz] then
								v.SolidOccupancy[ix][iy][iz] = o
								if o <= 0 then v.SolidMaterial[ix][iy][iz] = MAT.Air end
								changed = true
							end
						end
						written[colKey((x - 2) // 4, (z - 2) // 4)] = plain
						cutN += 1
					end
				end
				if changed then
					T:WriteVoxelChannels(region, 4, { SolidMaterial = v.SolidMaterial, SolidOccupancy = v.SolidOccupancy, LiquidOccupancy = v.LiquidOccupancy })
				end
			end
		end
	end
	return cutN
end
if mode == "undo" then
	C.waypoint("Before " .. C.label .. " places (undo)")
	local r, boxes = undo()
	for _, b in boxes do table.insert(boxesXZ, b) end
	local cut = clearDecks()
	C.waypoint(C.label .. " places (undo)")
	return r .. ("; %d columns over this region's decks cut to their plain"):format(cut)
end
-- level at H inside (its top `mat`, nil: as it is), back to the ground over a shoulder 3 x the height it makes up
local function padRule(H: number, mat: any, shoulderMax: number?): any
	local smax = shoulderMax or 40
	return function(_a, _b, dout, g, _surf)
		if dout <= 0 then return H, mat end
		local S = math.clamp(3 * math.abs(g - H), 6, smax)
		if dout >= S then return nil end
		return H + (g - H) * smooth(dout / S), nil
	end
end
local function paintRule(mat: any): any
	return function(_a, _b, dout, _g, _surf)
		if dout > 0 then return nil end
		return nil, mat, true
	end
end

----------------------------------------------------------------------------------------
-- THE PIECES
----------------------------------------------------------------------------------------
local function part(props: { [string]: any }, class: string?): BasePart
	props.CastShadow = if props.CastShadow == nil then false else props.CastShadow
	local p = L.part(props, class)
	p:SetAttribute("MX", TAG)
	counts.parts += 1
	return p
end
local function deco(props: { [string]: any }, class: string?): BasePart
	props.CanCollide = false
	props.CanQuery = false
	return part(props, class)
end
-- (a prop's own footprint, for the place's room: set further down, once the room is)
local occupy: (BasePart) -> () = function(_p) end
-- a crashable prop: one part, no collision, queryable and touchable (escapes.lua's), tag Breakable, its Kind
local function prop(props: { [string]: any }, kind: string, class: string?): BasePart
	props.CanCollide = false
	props.CanQuery = true
	props.CanTouch = true
	props.Tags = { "Breakable" }
	local p = part(props, class)
	p:SetAttribute("Kind", kind)
	counts.props += 1
	occupy(p)
	return p
end
-- THE PLACE'S OWN ROOM (`room`, emptied for each place): the footprints of what stands in the place being built (its
-- buildings, fence lines, trees, lamps and props), each a rectangle on the ground (its middle, its width's way `u`,
-- half sizes). A house, a tree or a loose prop goes only where it `fits`: inside the place's footprint (less `edge`)
-- and `gap` clear of everything there; what does not fit is left out (a place that cannot hold its houses at full
-- size gets fewer houses, never smaller ones)
local room: { any } = {}
local nowPl: any = nil
local function rect(c: Vector3, u: Vector3, hw: number, hd: number, what: string?): any
	local uu = V3(u.X, 0, u.Z)
	uu = if uu.Magnitude > 1e-6 then uu.Unit else V3(1, 0, 0)
	return { c = V3(c.X, 0, c.Z), u = uu, v = V3(-uu.Z, 0, uu.X), hw = hw, hd = hd, what = what or "something" }
end
local function rectsMeet(A: any, B: any, gap: number): boolean
	local d = B.c - A.c
	for _, ax in { A.u, A.v, B.u, B.v } do
		local ra = A.hw * math.abs(A.u:Dot(ax)) + A.hd * math.abs(A.v:Dot(ax))
		local rb = B.hw * math.abs(B.u:Dot(ax)) + B.hd * math.abs(B.v:Dot(ax))
		if math.abs(d:Dot(ax)) > ra + rb + gap then return false end
	end
	return true
end
-- (inside the place being built: every corner in its frame within the footprint less `edge`; the strip before its
-- front, where its drive comes in, is not inside)
local function insidePlace(R: any, edge: number): boolean
	local pl = nowPl
	if not pl then return true end
	local F, n = pl.front, pl.n
	local t = V3(-n.Z, 0, n.X)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = R.c + R.u * (sx * R.hw) + R.v * (sz * R.hd)
			local rel = V3(p.X - F.X, 0, p.Z - F.Z)
			local a, b = rel:Dot(t), rel:Dot(n)
			if math.abs(a) > pl.w / 2 - edge or b < edge or b > pl.d - edge then return false end
		end
	end
	return true
end
local function fits(R: any, gap: number, edge: number?): (boolean, string?)
	if not insidePlace(R, edge or 0) then return false, "beyond the place's edge" end
	for _, Q in room do
		if rectsMeet(R, Q, gap) then return false, Q.what end
	end
	return true, nil
end
local function take(R: any): any
	table.insert(room, R)
	return R
end
-- (a part's footprint on the ground: its two most level axes, while a place is being built)
occupy = function(p: BasePart)
	if not nowPl then return end
	local cf, h = p.CFrame, p.Size / 2
	local axes = { { cf.RightVector, h.X }, { cf.UpVector, h.Y }, { cf.LookVector, h.Z } }
	table.sort(axes, function(x, y) return math.abs(x[1].Y) < math.abs(y[1].Y) end)
	take(rect(cf.Position, axes[1][1], axes[1][2], axes[2][2], p.Name))
end
local function building(name: string, place: any, cx: number, cz: number, u: Vector3, hw: number, hd: number, h: number): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("MX", TAG)
	m:SetAttribute("Place", place.id)
	m:SetAttribute("Style", place.style)
	m:SetAttribute("Height", math.floor(h * 10 + 0.5) / 10)
	m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(cx, cz, u.X, u.Z, hw, hd))
	m.Parent = BROOT
	counts.buildings += 1
	-- (its footprint and its eaves: in the place's room)
	take(rect(V3(cx, 0, cz), u, hw + 1.4, hd + 1.4, name))
	return m
end
-- a frame on the ground at y0: z along `back` (it looks the other way: its front), x = up x back (a right-handed frame:
-- the `_u` given is only the caller's note of its width's way)
local function frameAt(x: number, y0: number, z: number, _u: Vector3, back: Vector3): CFrame
	local bk = V3(back.X, 0, back.Z).Unit
	return CFrame.fromMatrix(V3(x, y0, z), UP:Cross(bk).Unit, UP, bk)
end
-- SETTLING ON THE GROUND (the coordinator's rule, 2026-11-22: no prop more than 0.3 over the ground under it, none sunk
-- more than 0.6; buildings level on their yard). A prop's FOOT is the points it stands on (`footPoints`, each part by its
-- own turned box, so an upright cylinder counts by its end, not its length); each foot point is judged against the
-- ground under ITSELF (`ground`: what this run wrote, else a ray), so a prop on a slope cannot touch at one corner and
-- hang over the ground at the other. Settled: its highest foot point `sink` under the ground there, unless that would
-- sink its deepest one more than 0.55: then the deepest one 0.55 under. A resting prop (a crate, a rock, a wreck, a bale,
-- a log, a trough) is first turned with the ground's slope under it, so its whole foot lies along the ground.
local SINK, FENCE_SINK, TREE_SINK, LAMP_SINK, ROCK_SINK = 0.3, 0.3, 0.4, 0.4, 0.35
local DEEPEST = 0.55 -- (the check's limit is 0.6)
local CORNERS = { V3(1, 1, 1), V3(-1, 1, 1), V3(1, -1, 1), V3(1, 1, -1), V3(-1, -1, 1), V3(-1, 1, -1), V3(1, -1, -1), V3(-1, -1, -1) }
local function lowestOf(parts: { BasePart }): Vector3?
	local best: Vector3? = nil
	for _, p in parts do
		local h = p.Size / 2
		for _, c in CORNERS do
			local w = p.CFrame:PointToWorldSpace(h * c)
			if not best or w.Y < (best :: Vector3).Y then best = w end
		end
	end
	return best
end
-- the points a part stands on, in the world: a ball its lowest point; a cylinder standing (its axis within 45 degrees of
-- upright) its lower end's disc (the middle and four points on the rim); a cylinder lying its lowest line (both ends and
-- the middle); any other part its box's lowest face (the four corners and the middle)
local function footPoints(p: BasePart): { Vector3 }
	local cf, h = p.CFrame, p.Size / 2
	local shape = if p:IsA("Part") then (p :: Part).Shape else nil
	if shape == Enum.PartType.Ball then return { cf.Position - V3(0, math.min(h.X, h.Y, h.Z), 0) } end
	if shape == Enum.PartType.Cylinder then
		local ax, r = cf.RightVector, math.min(h.Y, h.Z)
		if math.abs(ax.Y) >= 0.7071 then
			local c = cf.Position + (if ax.Y > 0 then -ax else ax) * h.X
			local e1, e2 = cf.UpVector * r, cf.LookVector * r
			return { c, c + e1, c - e1, c + e2, c - e2 }
		end
		local c = cf.Position + (V3(0, -1, 0) + ax * ax.Y).Unit * r
		return { c - ax * h.X, c, c + ax * h.X }
	end
	local axes = { { cf.RightVector, h.X }, { cf.UpVector, h.Y }, { -cf.LookVector, h.Z } }
	local fi, fs, lowest = 1, 1, math.huge
	for i, a in axes do
		for _, s in { 1, -1 } do
			if a[1].Y * s < lowest then lowest, fi, fs = a[1].Y * s, i, s end
		end
	end
	local c = cf.Position + axes[fi][1] * (fs * axes[fi][2])
	local o1, o2 = axes[fi % 3 + 1], axes[(fi + 1) % 3 + 1]
	local u1, u2 = o1[1] * o1[2], o2[1] * o2[2]
	return { c + u1 + u2, c + u1 - u2, c - u1 + u2, c - u1 - u2, c }
end
-- the shift (up +) that settles foot points: the highest one (over the ground under it) `sink` under, the deepest one
-- no more than DEEPEST under; nil: no ground under any
local function footShift(pts: { Vector3 }, sink: number): (number?, number)
	local hi, lo = -math.huge, math.huge
	for _, q in pts do
		local g = ground(q.X, q.Z)
		if g then
			hi, lo = math.max(hi, q.Y - g), math.min(lo, q.Y - g)
		end
	end
	if hi == -math.huge then return nil, 0 end
	local shift = -sink - hi
	if lo + shift < -DEEPEST then shift = -DEEPEST - lo end
	-- (and how far its highest foot point stands over the ground once shifted)
	return shift, hi + shift
end
-- the turn that takes "up" to the ground's own up at (x, z) (its slope over `reach` each way; at most 0.35 rad)
local function groundTurn(x: number, z: number, reach: number): CFrame
	local r = math.max(reach, 1)
	local gx0, gx1, gz0, gz1 = ground(x - r, z), ground(x + r, z), ground(x, z - r), ground(x, z + r)
	if not (gx0 and gx1 and gz0 and gz1) then return CFrame.identity end
	local nrm = V3(-((gx1 :: number) - (gx0 :: number)) / (2 * r), 1, -((gz1 :: number) - (gz0 :: number)) / (2 * r)).Unit
	local axis = V3(0, 1, 0):Cross(nrm)
	if axis.Magnitude < 1e-4 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.min(math.asin(math.min(axis.Magnitude, 1)), 0.35))
end
-- THE LAST PASS (`AGAIN`): every settling below is done once more when everything is built, on the ground as the whole
-- build left it, in the order things were made (so a crate on a crate follows the one under it): whatever changed the
-- ground under a prop after it was placed (its own place's drive, a place's ground that `claimed` could not keep apart),
-- the prop follows it. `FINAL`: that pass is running (nothing is recorded again)
local AGAIN: { () -> () } = {}
local FINAL = false
local function again(f: () -> ())
	if not FINAL then table.insert(AGAIN, f) end
end
-- a single part settled on the ground under its foot (`rest`: turned with the ground's slope first, about its middle)
local function settleNow(p: BasePart, sink: number?, rest: boolean?)
	local function turnWithGround()
		local pos = p.Position
		p.CFrame = CFrame.new(pos) * groundTurn(pos.X, pos.Z, math.max(p.Size.X, p.Size.Z) / 2) * (p.CFrame - pos)
	end
	if rest then turnWithGround() end
	local s, over = footShift(footPoints(p), sink or SINK)
	if s and not rest and over > 0.2 then
		-- (an upright prop on ground too steep for its foot to stand level on it: turned with the ground after all)
		turnWithGround()
		s = footShift(footPoints(p), sink or SINK)
	end
	if s then p.CFrame += V3(0, s, 0) end
end
local function settlePart(p: BasePart, sink: number?, rest: boolean?)
	local cf0 = p.CFrame
	settleNow(p, sink, rest)
	again(function()
		if not p.Parent then return end
		local was = p.CFrame
		p.CFrame = cf0
		settleNow(p, sink, rest)
		if (p.CFrame.Position - was.Position).Magnitude > 0.01 then counts.resettled += 1 end
	end)
end
-- a model settled on the ground under its foot parts' foot points (kept upright)
local function settleModelOn(m: Model, foot: { BasePart }, sink: number)
	local pts = {}
	for _, p in foot do
		for _, q in footPoints(p) do table.insert(pts, q) end
	end
	local s = footShift(pts, sink)
	if s then
		m:PivotTo(m:GetPivot() + V3(0, s, 0))
		if FINAL and math.abs(s) > 0.01 then counts.resettled += 1 end
	end
	again(function()
		if m.Parent then settleModelOn(m, foot, sink) end
	end)
end
-- a tree: the lowest point of its trunk `sink` under the ground at (x, z) (a trunk mesh's box holds its branches: its
-- corners stand far out, so the ground is read at the trunk itself)
local function settleModelAt(m: Model, foot: { BasePart }, sink: number, x: number, z: number)
	local low = lowestOf(foot)
	local g = ground(x, z)
	if low and g then
		local s = (g - sink) - (low :: Vector3).Y
		m:PivotTo(m:GetPivot() + V3(0, s, 0))
		if FINAL and math.abs(s) > 0.01 then counts.resettled += 1 end
	end
	again(function()
		if m.Parent then settleModelAt(m, foot, sink, x, z) end
	end)
end
-- a structure that is not a building (a boat, a pier): a Model in the place's own Structure folder
local function structure(name: string, folder: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("MX", TAG)
	m.Parent = L.folder(folder, "Structure")
	return m
end

-- A COTTAGE (a cabin, a hut, a shed, a stand) AT FULL SCALE (2026-11-23, the coordinator's measure: a player 5.5 tall,
-- a car 4; the towns' house's door 7.6): a door DOOR_W x DOOR_H, a storey STOREY (its walls o.h: STOREY x its
-- storeys, or taller for a work shed), windows WIN_W x WIN_H with their sills 3.2 over each floor. A body sunk 0.5, a
-- plinth, a gable roof of two wedges with its ridge along the width, a ridge cap, a chimney, the door and windows
-- standing proud of the wall (no faces in one plane: every detail 0.1 .. 0.3 out), a porch roof over the door. Faces
-- the road (its front at -back). Its own Model, its footprint C2Rect.
-- o: { w, d, h, chimney, porch, windows, wall, roof, trim, pitch, mat, roofMat }
local DOOR_W, DOOR_H, STOREY, WIN_W, WIN_H = 4, 7.8, 10.5, 3.6, 4.6
local PORCH_D = 4.4 -- (how far a porch stands out in front of the wall)
local function cottage(place: any, name: string, cf: CFrame, o: any): Model
	local w, d, h = o.w, o.d, o.h
	local rh = math.max(2, (d / 2) * o.pitch)
	local ov = 1.4
	local base = cf.Position
	local m = building(name, place, base.X, base.Z, cf.RightVector, w / 2, d / 2, h + rh)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	part({ Name = "Body", Size = V3(w, h + 0.5, d), CFrame = at(0, (h - 0.5) / 2, 0), Material = o.mat, Color = o.wall, CastShadow = true, Parent = m })
	part({ Name = "Plinth", Size = V3(w + 0.6, 1.4, d + 0.6), CFrame = at(0, 0.2, 0), Material = MAT.Concrete, Color = RGB(118, 114, 108), Parent = m })
	-- the roof: the front slope a wedge looking forward (its slope faces the front), the back one turned round
	local half = d / 2 + ov
	part({ Name = "Roof", Size = V3(w + 2 * ov, rh, half), CFrame = at(0, h + rh / 2, -half / 2), Material = o.roofMat, Color = o.roof, CastShadow = true, Parent = m }, "WedgePart")
	part({ Name = "Roof", Size = V3(w + 2 * ov, rh, half), CFrame = at(0, h + rh / 2, half / 2) * CFrame.Angles(0, math.pi, 0), Material = o.roofMat, Color = o.roof,
		CastShadow = true, Parent = m }, "WedgePart")
	deco({ Name = "Ridge", Size = V3(w + 2 * ov + 0.4, 0.6, 1.1), CFrame = at(0, h + rh + 0.05, 0), Material = MAT.SmoothPlastic, Color = o.trim:Lerp(o.roof, 0.6), Parent = m })
	if o.chimney then
		part({ Name = "Chimney", Size = V3(2.6, rh + 4, 2.6), CFrame = at(w / 2 - 3.6, h + (rh + 4) / 2 - 0.6, d / 4), Material = MAT.Brick, Color = RGB(132, 74, 60), Parent = m })
	end
	-- the door and the windows on the front (z = -d/2: the frames 0.25 proud, the glass 0.1 proud), a window each side
	deco({ Name = "Door", Size = V3(DOOR_W, DOOR_H, 0.5), CFrame = at(0, DOOR_H / 2, -d / 2 - 0.05), Material = MAT.Wood, Color = o.trim:Lerp(RGB(60, 40, 30), 0.7), Parent = m })
	-- (a window on a wall: its frame 0.25 proud of the wall, the glass 0.15: set back in its frame)
	local function window(x: number, y: number, z: number, turn: number)
		local wc = at(x, y, z) * CFrame.Angles(0, turn, 0)
		deco({ Name = "WindowFrame", Size = V3(WIN_W, WIN_H, 0.5), CFrame = wc, Material = MAT.SmoothPlastic, Color = o.trim, Parent = m })
		deco({ Name = "Window", Size = V3(WIN_W - 0.6, WIN_H - 0.6, 0.5), CFrame = wc * CFrame.new(0, 0, 0.1), Material = MAT.Glass, Color = RGB(70, 90, 110), Transparency = 0.25,
			Parent = m })
	end
	-- (a window's middle on each floor: its sill 3.2 over the floor; the floors STOREY apart, as many as the walls hold)
	local floors = math.max(1, math.floor(h / STOREY + 0.25))
	local nw = o.windows or 2
	for f = 0, floors - 1 do
		local y = f * STOREY + 3.2 + WIN_H / 2
		if nw >= 2 and w >= 16 then
			window(-w / 4 - 0.8, y, -d / 2, 0)
			window(w / 4 + 0.8, y, -d / 2, 0)
		end
		if nw >= 4 and d >= 10 then
			window(-w / 2, y, 0, math.pi / 2)
			window(w / 2, y, 0, -math.pi / 2)
		end
	end
	if o.porch and h >= STOREY then
		deco({ Name = "Porch", Size = V3(DOOR_W + 4.4, 0.4, PORCH_D), CFrame = at(0, DOOR_H + 1.4, -d / 2 - PORCH_D / 2), Material = MAT.WoodPlanks, Color = o.trim, Parent = m })
		for _, sx in { -(DOOR_W / 2 + 1.6), DOOR_W / 2 + 1.6 } do
			part({ Name = "Post", Size = V3(0.5, DOOR_H + 1.4, 0.5), CFrame = at(sx, (DOOR_H + 1.4) / 2, -d / 2 - PORCH_D + 0.4), Material = MAT.Wood, Color = o.trim, Parent = m })
		end
	end
	return m
end
local function cottageOpts(style: string, rng: Random, w: number, d: number, h: number, extra: any?): any
	local S = STYLE[style]
	local o = { w = w, d = d, h = h, chimney = style ~= "beach" and style ~= "desert", porch = true, windows = 4, mat = S.wall, wall = S.walls[rng:NextInteger(1, #S.walls)],
		roofMat = S.roof, roof = S.roofs[rng:NextInteger(1, #S.roofs)], trim = S.trim, pitch = S.pitch }
	for k, v in extra or {} do o[k] = v end
	return o
end

-- THE TOWNS' HOUSE (ServerStorage.MXKit.House: its pivot at its foot, looking out of its front), scaled, its siding in
-- one of the style's colours (57_fill.lua's way)
local HOUSE_SIZE = nil
if HOUSE then
	local _, size = HOUSE:GetBoundingBox()
	HOUSE_SIZE = V3(HOUSE:GetAttribute("Width") or size.X, HOUSE:GetAttribute("Height") or size.Y, HOUSE:GetAttribute("Depth") or size.Z)
end
local function bigHouse(place: any, name: string, cf: CFrame, s: number, col: Color3): Model?
	if not HOUSE then return nil end
	local m = HOUSE:Clone()
	if s ~= 1 then m:ScaleTo(s) end
	m:PivotTo(cf) -- (its pivot looks out of its front, as 57_fill.lua stands it: cf looks at the road)
	local hs = HOUSE_SIZE :: Vector3
	local p = cf.Position
	m.Name = name
	m:SetAttribute("MX", TAG)
	m:SetAttribute("Place", place.id)
	m:SetAttribute("Style", place.style)
	m:SetAttribute("Height", math.floor(hs.Y * s * 10 + 0.5) / 10)
	m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(p.X, p.Z, cf.RightVector.X, cf.RightVector.Z, hs.X * s / 2, hs.Z * s / 2))
	local siding = m:FindFirstChild("Color")
	for _, q in (if siding then siding:GetDescendants() else {}) do
		if q:IsA("BasePart") then q.Color = col end
	end
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = true
			q.CanTouch = false
			counts.parts += 1
		elseif q:IsA("Light") then
			counts.lights += 1
		end
	end
	m.Parent = BROOT
	counts.buildings += 1
	take(rect(p, cf.RightVector, hs.X * s / 2 + 1, hs.Z * s / 2 + 1, name))
	return m
end
local function houseSize(s: number): (number, number)
	if not HOUSE_SIZE then return 0, 0 end
	return HOUSE_SIZE.X * s, HOUSE_SIZE.Z * s
end

-- A BARN: a body, a gambrel roof (two steep wedges, two shallow), big doors on the front, a loft door, a cupola
local function barn(place: any, name: string, cf: CFrame, w: number, d: number, h: number, wallCol: Color3, roofCol: Color3, roofMat: any): Model
	local p = cf.Position
	local m = building(name, place, p.X, p.Z, cf.RightVector, w / 2, d / 2, h + d * 0.45)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	part({ Name = "Body", Size = V3(w, h + 0.5, d), CFrame = at(0, (h - 0.5) / 2, 0), Material = MAT.WoodPlanks, Color = wallCol, CastShadow = true, Parent = m })
	local lowR, lowH = d * 0.18, d * 0.26 -- the lower, steep pitch: in 0.18 d, up 0.26 d
	local upR, upH = d / 2 - lowR, d * 0.14
	local ov = 1.2
	for _, side in { -1, 1 } do
		local turn = if side < 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		part({ Name = "Roof", Size = V3(w + 2 * ov, lowH, lowR + ov), CFrame = at(0, h + lowH / 2, side * (d / 2 + ov - (lowR + ov) / 2)) * turn, Material = roofMat, Color = roofCol,
			CastShadow = true, Parent = m }, "WedgePart")
		-- (the upper slope a wedge with its high side at the ridge, standing on the lower ones' top)
		part({ Name = "Roof", Size = V3(w + 2 * ov, upH, upR), CFrame = at(0, h + lowH + upH / 2, side * (upR / 2)) * turn, Material = roofMat, Color = roofCol, CastShadow = true, Parent = m }, "WedgePart")
		-- (the gambrel's step: a block under the upper slopes over the body's middle)
	end
	part({ Name = "Loft", Size = V3(w, lowH, d - 2 * lowR), CFrame = at(0, h + lowH / 2, 0), Material = MAT.WoodPlanks, Color = wallCol, Parent = m })
	local trim = RGB(244, 242, 236)
	deco({ Name = "DoorFrame", Size = V3(w * 0.42 + 1.2, h * 0.72 + 0.6, 0.5), CFrame = at(0, h * 0.36 + 0.3, -d / 2 - 0.05), Material = MAT.SmoothPlastic, Color = trim, Parent = m })
	deco({ Name = "Door", Size = V3(w * 0.42, h * 0.72, 0.5), CFrame = at(0, h * 0.36, -d / 2 - 0.17), Material = MAT.WoodPlanks, Color = wallCol:Lerp(RGB(40, 20, 16), 0.35), Parent = m })
	part({ Name = "Cupola", Size = V3(4, 4, 4), CFrame = at(0, h + lowH + upH + 1.6, 0), Material = MAT.WoodPlanks, Color = trim, Parent = m })
	return m
end

-- A SILO: a drum and its dome (a ball as wide as it, half in it), a ladder up its side
local function silo(place: any, name: string, x: number, y0: number, z: number, r: number, h: number, look: Vector3): Model
	local m = building(name, place, x, z, V3(1, 0, 0), r, r, h + r)
	part({ Name = "Drum", Shape = Enum.PartType.Cylinder, Size = V3(h + 0.5, 2 * r, 2 * r), CFrame = CFrame.new(x, y0 + (h - 0.5) / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = RGB(176, 180, 182), CastShadow = true, Parent = m })
	part({ Name = "Dome", Shape = Enum.PartType.Ball, Size = V3(2 * r - 0.2, 2 * r - 0.2, 2 * r - 0.2), CFrame = CFrame.new(x, y0 + h - 0.3, z), Material = MAT.Metal,
		Color = RGB(200, 72, 60), CastShadow = true, Parent = m })
	local lp = V3(x, y0 + h / 2, z) + flat(look).Unit * (r + 0.35)
	deco({ Name = "Ladder", Size = V3(1.4, h - 2, 0.3), CFrame = CFrame.lookAt(lp, lp + look), Material = MAT.Metal, Color = RGB(90, 92, 96), Parent = m })
	return m
end

-- A TREE (the game's fall tree, palm or pine; breakable once build/map/breakables.lua has run): its foot on the ground,
-- its crown in the palette L.fallTree gives (a palm green, a pine its own)
local function tree(kind: string, x: number, z: number, s: number, rng: Random, folder: Instance): Model?
	local proto = TREE_PROTO[kind]
	if not proto then
		skip("no " .. kind .. " prototype")
		return nil
	end
	local g = ground(x, z)
	if not g then
		skip("tree: no ground")
		return nil
	end
	if waterAt(x, z) and (waterAt(x, z) :: number) > g then
		skip("tree: in water")
		return nil
	end
	local m = L.place(proto, V3(x, g - TREE_SINK, z), rng:NextNumber(0, math.pi * 2), s, folder)
	if nowPl then take(rect(V3(x, 0, z), V3(1, 0, 0), 2.5, 2.5, "a tree")) end
	-- (its trunk's foot TREE_SINK under the ground at the trunk: the mesh's own lowest point, whatever its pivot)
	local trunk = m:FindFirstChild("Trunk", true)
	if trunk and trunk:IsA("BasePart") then settleModelAt(m, { trunk }, TREE_SINK, x, z) end
	local pal = if kind == "Pine1" or kind == "Pine2" then nil elseif kind == "Palm" then GREENS else L.C.Fall
	local base = if pal then pal[rng:NextInteger(1, #pal)] else nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
			counts.parts += 1
			if base and d.Name == "Foliage" then
				local j = rng:NextNumber(-0.08, 0.08)
				d.Color = Color3.new(math.clamp(base.R + j, 0, 1), math.clamp(base.G + j * 0.8, 0, 1), math.clamp(base.B + j * 0.5, 0, 1))
			end
		end
	end
	m:SetAttribute("MX", TAG)
	counts.trees += 1
	return m
end
-- A FENCE along a line on the ground: panels of FENCE_LEN (each its own crashable prop, Kind Fence), each from the
-- ground under its one end to the ground under the other (the next panel starts where it ends), its bottom FENCE_SINK
-- under the ground at both ends; a panel whose ground at a quarter, the middle or three quarters lies more than 0.15 off
-- its line is split in two (down to 3 studs), so no panel hangs over a dip or cuts into a rise; gaps (a gate) where
-- `open(s)` is true
local FENCE_LEN = 12
local QUARTERS, EIGHTHS = { 0.5, 0.25, 0.75 }, { 0.5, 0.25, 0.75, 0.125, 0.375, 0.625, 0.875 }
local function panel(p0: Vector3, p1: Vector3, height: number, col: Color3, mat: any, folder: Instance, fine: boolean?)
	local g0, g1 = ground(p0.X, p0.Z), ground(p1.X, p1.Z)
	if not g0 or not g1 then return end
	-- (`fine`, a panel laid again in the last pass: its ground read at every eighth, split down to 1.6 studs)
	if (flat(p1) - flat(p0)).Magnitude > (if fine then 1.6 else 3.2) then
		for _, f in (if fine then EIGHTHS else QUARTERS) do
			local pf = p0:Lerp(p1, f)
			local gf = ground(pf.X, pf.Z)
			if gf and math.abs(gf - ((g0 :: number) * (1 - f) + (g1 :: number) * f)) > 0.15 then
				local pm = p0:Lerp(p1, 0.5)
				panel(p0, pm, height, col, mat, folder, fine)
				panel(pm, p1, height, col, mat, folder, fine)
				return
			end
		end
	end
	-- (laid by its BOTTOM edge, FENCE_SINK under the ground at each end's own spot; the panel stands square to that edge,
	-- so on a steep slope its top leans down the slope, not its foot up it)
	local b0, b1 = V3(p0.X, g0 - FENCE_SINK, p0.Z), V3(p1.X, g1 - FENCE_SINK, p1.Z)
	local look = (b1 - b0).Unit
	local right = look:Cross(UP).Unit
	local up = right:Cross(look)
	local part = prop({ Name = "Fence", Size = V3(0.5, height, (b1 - b0).Magnitude - 0.2), CFrame = CFrame.fromMatrix((b0 + b1) / 2 + up * (height / 2), right, up, -look), Material = mat,
		Color = col, Parent = folder }, "Fence")
	-- (in the last pass: a panel whose bottom edge no longer lies on the ground (every 1.5 studs within 0.25 over ..
	-- 0.55 under it) is laid again from the same two points)
	again(function()
		if not part.Parent then return end
		local h = part.Size / 2
		local k = math.max(2, math.ceil(2 * h.Z / 1.5))
		local ok = true
		for i = 0, k do
			local w = part.CFrame:PointToWorldSpace(V3(0, -h.Y, -h.Z + 2 * h.Z * i / k))
			local g = ground(w.X, w.Z)
			if g and (w.Y - g > 0.25 or g - w.Y > DEEPEST) then
				ok = false
				break
			end
		end
		if ok then return end
		part:Destroy()
		counts.parts -= 1
		counts.props -= 1
		counts.rebuilt += 1
		panel(p0, p1, height, col, mat, folder, true)
	end)
end
local function fence(a: Vector3, b: Vector3, height: number, col: Color3, mat: any, folder: Instance, open: any?)
	local len = (flat(b) - flat(a)).Magnitude
	if nowPl then take(rect((a + b) / 2, b - a, len / 2, 0.5, "a fence")) end
	local k = math.max(1, math.floor(len / FENCE_LEN + 0.5))
	for i = 0, k - 1 do
		local s0, s1 = len * i / k, len * (i + 1) / k
		if open and open((s0 + s1) / 2) then continue end
		panel(a:Lerp(b, s0 / len), a:Lerp(b, s1 / len), height, col, mat, folder)
	end
end
-- a crate standing on the ground (settled, turned with its slope), or on the crate `below` (a stack's upper one:
-- "CrateStacked", standing on the one below's top face, turned as it is)
local function crate(x: number, z: number, s: number, rng: Random, folder: Instance, col: Color3?, below: BasePart?): BasePart?
	local cf = CFrame.Angles(0, rng:NextNumber(0, math.pi / 2), 0)
	if below then
		local rel = CFrame.new(0, (below.Size.Y + s) / 2, 0) * cf
		local p = prop({ Name = "CrateStacked", Size = V3(s, s, s), CFrame = below.CFrame * rel, Material = MAT.WoodPlanks, Color = col or WOOD, Parent = folder }, "Crate")
		again(function()
			if p.Parent then p.CFrame = below.CFrame * rel end
		end)
		return p
	end
	local g = ground(x, z)
	if not g then return nil end
	local p = prop({ Name = "Crate", Size = V3(s, s, s), CFrame = CFrame.new(x, (g :: number) + s / 2, z) * cf, Material = MAT.WoodPlanks, Color = col or WOOD, Parent = folder }, "Crate")
	settlePart(p, SINK, true)
	return p
end
local function barrel(x: number, z: number, folder: Instance, col: Color3)
	local g = ground(x, z)
	if not g then return end
	local p = prop({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = V3(3.4, 2.4, 2.4), CFrame = CFrame.new(x, g + 1.7, z) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = col, Parent = folder }, "Cone")
	settlePart(p)
end
local function bale(x: number, z: number, folder: Instance, turn: number)
	local g = ground(x, z)
	if not g then return end
	local p = prop({ Name = "HayBale", Shape = Enum.PartType.Cylinder, Size = V3(4, 4.6, 4.6), CFrame = CFrame.new(x, g + 2.3, z) * CFrame.Angles(0, turn, 0), Material = MAT.Grass,
		Color = RGB(214, 186, 112), Parent = folder }, "Crate")
	settlePart(p, SINK, true)
end
local function lamp(x: number, z: number, inward: Vector3, folder: Instance)
	local g = ground(x, z)
	if not g then return end
	if nowPl then take(rect(V3(x, 0, z), V3(1, 0, 0), 1.5, 1.5, "a lamp")) end
	-- (its pole LAMP_SINK into the ground: C.lamp's own sink; then settled by its pole's foot, as every prop)
	local m = C.lamp(folder, V3(x, g, z), inward, { height = 16, arm = 4, name = "StreetLamp", brightness = 3, sink = LAMP_SINK })
	local pole = m:FindFirstChild("Pole")
	if pole and pole:IsA("BasePart") then settleModelOn(m, { pole }, LAMP_SINK) end
	m:SetAttribute("MX", TAG)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then counts.parts += 1 elseif d:IsA("Light") then counts.lights += 1 end
	end
end
-- a bench the breakables pass knows (a Model "Bench" with a Seat), its legs 0.1 into the ground
local function bench(cf: CFrame, folder: Instance)
	local m = Instance.new("Model")
	m.Name = "Bench"
	m:SetAttribute("MX", TAG)
	local parts = {
		part({ Name = "Seat", Size = V3(5, 0.4, 1.6), CFrame = cf * CFrame.new(0, 1.6, 0), Material = MAT.WoodPlanks, Color = WOOD, CanCollide = true, Parent = m }),
		part({ Name = "Back", Size = V3(5, 1.4, 0.3), CFrame = cf * CFrame.new(0, 2.7, 0.75), Material = MAT.WoodPlanks, Color = WOOD, Parent = m }),
		part({ Name = "Legs", Size = V3(4.4, 1.5, 1.2), CFrame = cf * CFrame.new(0, 0.7, 0), Material = MAT.Metal, Color = RGB(52, 54, 58), CanCollide = false, Parent = m }),
	}
	m.Parent = folder
	settleModelOn(m, { parts[3] }, 0.1)
	counts.props += 1
end

----------------------------------------------------------------------------------------
-- A PLACE: its frame (front F on the ground at its road's plain level, n into it, t along), its yard level H
----------------------------------------------------------------------------------------
local function frameOf(pl: any): (Vector3, Vector3, Vector3, number)
	local n = pl.n
	local t = V3(-n.Z, 0, n.X)
	return pl.front, t, n, pl.roadY + W.SURF
end
-- a point of the place: a along t, b into it from the front
local function P(pl: any, a: number, b: number): Vector3
	local F, t, n = frameOf(pl)
	return F + t * a + n * b
end
-- the drive: from the road's deck edge (its end, for a place at a road's end) to the place's front, 14 wide, level
-- with the road's plain, in the style's ground (no part: nothing to step over)
local function drive(pl: any, a: number?)
	local F, t, n, H = frameOf(pl)
	local gap = pl.opts.gap or 20
	local c = F + t * (a or 0) - n * (gap / 2)
	shapeRect(V3(c.X, H, c.Z), t, n, 7, gap / 2 + 1, 16, padRule(H, STYLE[pl.style].drive, 16))
end
-- a built place's own ground (`claimed`): every column whose centre lies in its footprint or the strip before it (its
-- drive's), 2 studs over each side
local function claim(pl: any, k: number)
	local F, t, n = frameOf(pl)
	local gap = pl.opts.gap or 20
	local a0, a1, b0, b1 = -pl.w / 2 - 2, pl.w / 2 + 2, -(gap + 2), pl.d + 2
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, a in { a0, a1 } do
		for _, b in { b0, b1 } do
			local p = F + t * a + n * b
			x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
		end
	end
	for ix = math.floor((x0 - 2) / 4), math.ceil((x1 - 2) / 4) do
		for iz = math.floor((z0 - 2) / 4), math.ceil((z1 - 2) / 4) do
			local rx, rz = ix * 4 + 2 - F.X, iz * 4 + 2 - F.Z
			local a, b = rx * t.X + rz * t.Z, rx * n.X + rz * n.Z
			if a >= a0 and a <= a1 and b >= b0 and b <= b1 then
				local key = colKey(ix, iz)
				if not claimed[key] then claimed[key] = k end
			end
		end
	end
end

local RECIPES = {}
-- hamlet: houses in a row, round a green or on a crescent, AT FULL SIZE: the towns' house at scale 1 (two where the
-- place has four houses or more, one under that; the middle of a row, the back of a green) and cottages COT_W x COT_D
-- of one storey (10.5); a picket fence before each (its gate at the middle), a tree behind, a lamp. Every house only
-- where it and its fence fit (`fits`: inside the place 4 from its edges, 10 clear of everything placed): a big house
-- that does not fit is tried as a cottage, a cottage that does not fit is left out (fewer houses, never smaller ones)
local COT_W, COT_D = 32, 24
function RECIPES.hamlet(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	local S = STYLE[pl.style]
	local count = pl.opts.houses or 4
	local bw, bd = houseSize(1)
	local nBig = if bw == 0 then 0 elseif count >= 4 then 2 else 1
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 40, padRule(H, nil))
	local function dims(kind: string): (number, number)
		if kind == "big" then return bw, bd end
		return COT_W, COT_D
	end
	-- the slots: { a, b (the house's middle in the place's frame), look (the way its front faces), kind }
	local slots = {}
	local arr = pl.opts.arr or "row"
	local greenRect = nil
	if arr == "row" then
		-- the big ones in the row's middle; fewer houses while a gap between them would be under 12 (each fence
		-- reaches 3 past its house's side): a cottage at the row's end goes first
		local kinds = {}
		for k = 1, count do kinds[k] = "cottage" end
		if nBig >= 1 then
			local mid = math.ceil(count / 2)
			kinds[mid] = "big"
			if nBig >= 2 and count >= 2 then kinds[math.min(count, mid + 1)] = "big" end
		end
		local function gapOf(): number
			local s = 0
			for _, k in kinds do s += (dims(k)) end
			return (pl.w - s) / (#kinds + 1)
		end
		while gapOf() < 12 and #kinds > 1 do
			local drop = #kinds
			if kinds[drop] == "big" and kinds[1] ~= "big" then drop = 1 end
			table.remove(kinds, drop)
		end
		local gap = gapOf()
		local a = -pl.w / 2 + gap
		for _, kind in kinds do
			local w, d = dims(kind)
			table.insert(slots, { a = a + w / 2, b = 14 + d / 2, look = -n, kind = kind })
			a += w + gap
		end
	elseif arr == "green" then
		-- the back row facing the road (the big ones first), their fronts in one line; the rest down the two sides
		-- facing in; the green between them
		local nb = math.ceil(count / 2)
		local back = {}
		for k = 1, nb do back[k] = if k <= nBig then "big" else "cottage" end
		local function widthOf(): number
			local s = 0
			for _, k in back do s += (dims(k)) end
			return s + 12 * (#back + 1)
		end
		while widthOf() > pl.w - 8 and #back > 1 do table.remove(back, #back) end
		local deepest = 0
		for _, k in back do deepest = math.max(deepest, select(2, dims(k))) end
		local frontB = pl.d - 6 - deepest
		local gap = (pl.w - 8 - (widthOf() - 12 * (#back + 1))) / (#back + 1)
		local a = -pl.w / 2 + 4 + gap
		for _, kind in back do
			local w, d = dims(kind)
			table.insert(slots, { a = a + w / 2, b = frontB + d / 2, look = -n, kind = kind })
			a += w + gap
		end
		-- (down each side from the front, a cottage turned to face in, its width along the side, its eaves 5 in from
		-- the place's edge)
		local sideA = pl.w / 2 - 5 - COT_D / 2 - 1.4
		-- (46 apart from 30 in: two a side stay 8 clear of each other's fence and of the back row's)
		local onSide = { [-1] = 0, [1] = 0 }
		for k = 1, count - #back do
			local side = if k % 2 == 1 then -1 else 1
			onSide[side] += 1
			table.insert(slots, { a = side * sideA, b = 14 + COT_W / 2 + (onSide[side] - 1) * (COT_W + 14), look = t * -side, kind = "cottage" })
		end
		-- the green: inside the side houses' fences and in front of the back row's
		local ga = sideA - COT_D / 2 - 7 - 8
		local gb0, gb1 = 18, frontB - 7 - 8
		if ga > 20 and gb1 - gb0 > 30 then greenRect = { a = ga, b0 = gb0, b1 = gb1 } end
	else -- crescent: cottages on an arc round a point near the front, facing it (the arc's own shape holds no big house)
		-- (as many as fit evenly over its 140 degrees: neighbours 58 apart on the arc keep their eaves, porches and fences
		-- clear where their fronts close in; the arc as wide as the footprint lets its end houses be)
		local R = math.min(pl.d * 0.75, pl.w * 0.5 - 20)
		local step = 2 * math.asin(math.min(1, 58 / (2 * R)))
		local nFit = math.max(1, math.min(count, math.floor(math.rad(140) / step + 1e-6) + 1))
		for k = 1, nFit do
			local ang = math.rad(-70 + 140 * (k - 1) / math.max(1, nFit - 1))
			if nFit == 1 then ang = 0 end
			local a, b = R * math.sin(ang), 12 + R * math.cos(ang) * 0.85
			local look = -(t * math.sin(ang) + n * math.cos(ang)).Unit
			table.insert(slots, { a = a, b = math.clamp(b, 22, pl.d - 22), look = look, kind = "cottage" })
		end
	end
	-- the houses: each with its fence (7 before its front, 3 past each side) where both fit (its eaves 8 clear of every
	-- other house's); its tree behind where that fits
	local fenceCol = if pl.style == "snow" then RGB(92, 64, 48) else RGB(244, 242, 236)
	local k = 0
	local lampAt = { P(pl, 0, 6) }
	for _, s in slots do
		local c = P(pl, s.a, s.b)
		local look = s.look
		local cf = frameAt(c.X, H, c.Z, t, -look) -- (x across its front, z into its back)
		local right = cf.RightVector
		local why = nil
		for _, kind in (if s.kind == "big" then { "big", "cottage" } else { "cottage" }) do
			local w, d = dims(kind)
			-- (a cottage's porch stands PORCH_D out before its front; the towns' house's footprint holds its own)
			local fr = if kind == "big" then 0 else PORCH_D
			local R = rect(c + look * (fr / 2), right, w / 2 + 1.4, d / 2 + 1.4 + fr / 2)
			local f0 = c + look * (d / 2 + 7) - right * (w / 2 + 3)
			local f1 = c + look * (d / 2 + 7) + right * (w / 2 + 3)
			local FR = rect((f0 + f1) / 2, right, w / 2 + 3, 0.5)
			local okH, whyH = fits(R, 8, 4)
			local okF, whyF = fits(FR, 2, 2)
			if not (okH and okF) then
				why = if okH then ("its fence meets " .. tostring(whyF)) else ("it meets " .. tostring(whyH))
				continue
			end
			why = nil
			k += 1
			local name = ("%s_%02d"):format(pl.id, k)
			local m = if kind == "big" then bigHouse(pl, name, cf, 1, S.walls[rng:NextInteger(1, #S.walls)]) else nil
			if not m then
				cottage(pl, name, cf, cottageOpts(pl.style, rng, COT_W, COT_D, STOREY))
				w, d = COT_W, COT_D
				f0 = c + look * (d / 2 + 7) - right * (w / 2 + 3)
				f1 = c + look * (d / 2 + 7) + right * (w / 2 + 3)
				take(rect(c + look * (d / 2 + PORCH_D / 2), right, DOOR_W / 2 + 2.2, PORCH_D / 2))
			end
			take(rect((f0 + f1) / 2, right, w / 2 + 3, 0.5))
			local flen = (f1 - f0).Magnitude
			fence(f0, f1, 3, fenceCol, MAT.WoodPlanks, folder, function(s0)
				return math.abs(s0 - flen / 2) < 4
			end)
			-- (a lamp's other places: beside this house, 6 out past its side, level with its middle)
			table.insert(lampAt, c + right * (w / 2 + 6))
			table.insert(lampAt, c - right * (w / 2 + 6))
			local kindT = S.trees[rng:NextInteger(1, math.max(1, #S.trees))]
			if kindT and #S.trees > 0 then
				local tp = c - look * (d / 2 + 16) + right * rng:NextNumber(-w / 3, w / 3)
				if fits(rect(tp, t, 2.5, 2.5), 3, 4) then
					tree(kindT, tp.X, tp.Z, if kindT == "Pine1" or kindT == "Pine2" then rng:NextNumber(0.3, 0.38) else rng:NextNumber(0.8, 1.1), rng, folder)
				end
			end
			break
		end
		if why then skip(("%s: a house at (%.0f, %.0f) left out (%s)"):format(pl.id, s.a, s.b, why)) end
	end
	-- the green (its grass, its tree, a bench, a lamp), or the lamp at the front: each where it fits
	if greenRect then
		local gc = P(pl, 0, (greenRect.b0 + greenRect.b1) / 2)
		shapeRect(gc + V3(0, H - gc.Y, 0), t, n, greenRect.a, (greenRect.b1 - greenRect.b0) / 2, 0,
			paintRule(if pl.style == "snow" then MAT.Snow elseif pl.style == "beach" then MAT.Sand else MAT.LeafyGrass))
		local kindT = S.trees[1]
		if kindT and fits(rect(gc, t, 3, 3), 3, 4) then tree(kindT, gc.X, gc.Z, if kindT == "Pine1" then 0.4 else 1.3, rng, folder) end
		local gb = P(pl, greenRect.a * 0.5, greenRect.b0 + 10)
		if fits(rect(gb, t, 3.5, 2), 2, 4) then
			local gg = ground(gb.X, gb.Z)
			if gg then bench(CFrame.lookAt(V3(gb.X, gg, gb.Z), V3(gb.X, gg, gb.Z) - n), folder) end
		end
		local lp = P(pl, -greenRect.a * 0.5, greenRect.b0 + 10)
		if fits(rect(lp, t, 1.5, 1.5), 2, 4) then lamp(lp.X, lp.Z, n, folder) end
	else
		-- (the first of: the front's middle, beside each house in turn: where it fits)
		for _, lp in lampAt do
			if fits(rect(lp, t, 1.5, 1.5), 2.5, 2) then
				lamp(lp.X, lp.Z, n, folder)
				break
			end
		end
	end
	drive(pl, 0)
end

-- a fenced field (the back part of the place) with crop rows or nothing; returns its rectangle (a0, a1, b0, b1)
local function field(pl: any, rng: Random, folder: Instance, b0: number, crops: boolean, gateA: number?)
	local F, t, n, H = frameOf(pl)
	local S = STYLE[pl.style]
	local a0, a1, b1 = -pl.w / 2 + 6, pl.w / 2 - 6, pl.d - 6
	local col = if pl.style == "snow" then RGB(92, 64, 48) elseif pl.style == "desert" then RGB(150, 112, 80) else WOOD
	local c00, c10, c11, c01 = P(pl, a0, b0), P(pl, a1, b0), P(pl, a1, b1), P(pl, a0, b1)
	local gate = gateA or 0
	local flen = a1 - a0
	fence(c00, c10, 4, col, MAT.WoodPlanks, folder, function(s) return math.abs(a0 + s - gate) < 8 end)
	fence(c10, c11, 4, col, MAT.WoodPlanks, folder)
	fence(c11, c01, 4, col, MAT.WoodPlanks, folder)
	fence(c01, c00, 4, col, MAT.WoodPlanks, folder)
	local _ = flen
	if crops then
		-- crop rows along t, 8 wide, two materials in turn (the ground's own: nothing to drive over)
		local k = 0
		for b = b0 + 8, b1 - 8, 8 do
			k += 1
			local mat = S.crop[(k % 2) + 1]
			local c = P(pl, (a0 + a1) / 2, b + 4)
			shapeRect(V3(c.X, H, c.Z), t, n, (a1 - a0) / 2 - 4, 4, 0, paintRule(mat))
		end
	end
	return a0, a1, b0, b1
end

-- farm: the towns' house at full size (white; a two-storey part-built farmhouse where the kit is missing or in the
-- desert), a barn and its silo round a yard at the front (deep enough for the house: 6 behind it), a fenced field with
-- crop rows behind, hay bales, a tree or two, the yard lamp; the trees, bales and lamp only where they fit
function RECIPES.farm(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	local S = STYLE[pl.style]
	local useKit = pl.style ~= "desert" and HOUSE ~= nil
	local hw, hd = 36, 28
	if useKit then hw, hd = houseSize(1) end
	local yardD = math.max(math.min(pl.d * 0.46, 96), 12 + hd + 6)
	shapeRect(P(pl, 0, yardD / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, yardD / 2, 36, padRule(H, nil))
	shapeRect(P(pl, 0, yardD / 2) + V3(0, H - F.Y, 0), t, n, pl.w * 0.18, yardD / 2 - 6, 0, paintRule(S.yard))
	local hc = P(pl, -pl.w / 2 + 12 + hw / 2, 12 + hd / 2)
	local cf = frameAt(hc.X, H, hc.Z, t, n)
	local m = if useKit then bigHouse(pl, pl.id .. "_house", cf, 1, if pl.style == "snow" then RGB(112, 80, 58) else RGB(244, 242, 236)) else nil
	if not m then cottage(pl, pl.id .. "_house", cf, cottageOpts(pl.style, rng, 36, 28, 2 * STOREY)) end
	local bwid, bdep, bh = 34, 44, 16
	local bc = P(pl, pl.w / 2 - 14 - bwid / 2, 10 + bdep / 2)
	local barnCol = if pl.style == "desert" then RGB(150, 110, 80) elseif pl.style == "harbour" then RGB(98, 120, 140) else RGB(150, 50, 42)
	barn(pl, pl.id .. "_barn", frameAt(bc.X, H, bc.Z, t, n), bwid, bdep, bh, barnCol, RGB(70, 72, 78), if pl.style == "snow" then MAT.Snow else MAT.RoofShingles)
	local sc = P(pl, pl.w / 2 - 14 - bwid - 10, 10 + bdep - 8)
	silo(pl, pl.id .. "_silo", sc.X, H, sc.Z, 5.5, 30, -n)
	field(pl, rng, folder, yardD + 6, true, pl.w / 2 - 30)
	for k = 1, 4 do
		for _ = 1, 8 do
			local bp = P(pl, rng:NextNumber(-pl.w / 4, pl.w / 4), yardD + 16 + rng:NextNumber(0, 30))
			if fits(rect(bp, t, 3, 3), 2, 6) then
				take(rect(bp, t, 3, 3))
				bale(bp.X, bp.Z, folder, rng:NextNumber(0, math.pi))
				break
			end
		end
	end
	local kindT = S.trees[1]
	if kindT then
		-- (beside the house and behind the barn)
		local planted = 0
		for _, tp in { P(pl, -pl.w / 2 + 12 + hw + 10, 22), P(pl, -pl.w / 2 + 12 + hw + 10, 40), P(pl, pl.w / 2 - 20, 10 + bdep + 12), P(pl, pl.w / 2 - 42, 10 + bdep + 12) } do
			if planted < 2 and fits(rect(tp, t, 3, 3), 4, 4) then
				take(rect(tp, t, 3, 3))
				tree(kindT, tp.X, tp.Z, if kindT == "Pine1" then 0.36 else 1.2, rng, folder)
				planted += 1
			end
		end
	end
	local lp = P(pl, 0, yardD * 0.5)
	if fits(rect(lp, t, 1.5, 1.5), 3, 4) then lamp(lp.X, lp.Z, -n, folder) end
	drive(pl, 0)
end
-- ranch (the desert's farm): an adobe house, a corral, bales, a trough, the yard lamp
function RECIPES.ranch(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	local S = STYLE[pl.style]
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 36, padRule(H, S.yard))
	local hc = P(pl, -pl.w / 4, 28)
	cottage(pl, pl.id .. "_house", frameAt(hc.X, H, hc.Z, t, n), cottageOpts(pl.style, rng, 38, 28, STOREY, { pitch = 0.25 }))
	local sh = P(pl, pl.w / 4, 24)
	cottage(pl, pl.id .. "_shed", frameAt(sh.X, H, sh.Z, t, n), cottageOpts(pl.style, rng, 26, 20, STOREY, { chimney = false, porch = false, windows = 2 }))
	-- the corral: a square of rails at the back
	local a0, a1, b0, b1 = -pl.w / 2 + 14, pl.w / 2 - 14, pl.d * 0.45, pl.d - 8
	local col = RGB(150, 112, 80)
	fence(P(pl, a0, b0), P(pl, a1, b0), 4, col, MAT.WoodPlanks, folder, function(s) return math.abs(a0 + s) < 8 end)
	fence(P(pl, a1, b0), P(pl, a1, b1), 4, col, MAT.WoodPlanks, folder)
	fence(P(pl, a1, b1), P(pl, a0, b1), 4, col, MAT.WoodPlanks, folder)
	fence(P(pl, a0, b1), P(pl, a0, b0), 4, col, MAT.WoodPlanks, folder)
	local tp = P(pl, 0, b0 + 14)
	local g = ground(tp.X, tp.Z)
	if g then
		settlePart(prop({ Name = "Trough", Size = V3(10, 2, 3), CFrame = CFrame.lookAt(V3(tp.X, g + 1, tp.Z), V3(tp.X, g + 1, tp.Z) + t), Material = MAT.Wood, Color = col, Parent = folder }, "Crate"),
			SINK, true)
	end
	-- (the bales in the corral, each where it fits)
	for k = 1, 5 do
		for _ = 1, 8 do
			local bp = P(pl, rng:NextNumber(a0 + 10, a1 - 10), rng:NextNumber(b0 + 10, b1 - 10))
			if fits(rect(bp, t, 3, 3), 2, 6) then
				bale(bp.X, bp.Z, folder, rng:NextNumber(0, math.pi))
				break
			end
		end
	end
	local lp = P(pl, 0, 30)
	if fits(rect(lp, t, 1.5, 1.5), 3, 4) then lamp(lp.X, lp.Z, -n, folder) end
	drive(pl, 0)
end
-- orchard: a fenced field of trees in rows (palms on the beach), a stand at the front with crates
function RECIPES.orchard(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	local S = STYLE[pl.style]
	shapeRect(P(pl, 0, 18) + V3(0, H - F.Y, 0), t, n, pl.w / 2, 18, 30, padRule(H, S.yard))
	-- (the stand 26 x 18, its porch on the road's side; its crates in a line beside it, each where it fits)
	local sc = P(pl, -pl.w / 2 + 26, 20)
	cottage(pl, pl.id .. "_stand", frameAt(sc.X, H, sc.Z, t, n), cottageOpts(pl.style, rng, 26, 18, STOREY, { chimney = false, windows = 2 }))
	for k = 1, 5 do
		local cp = P(pl, -pl.w / 2 + 26 + 13 + 6 + (k - 1) * 4.5, 20)
		if fits(rect(cp, t, 2, 2), 0.5, 4) then crate(cp.X, cp.Z, 2.6, rng, folder, RGB(170, 120, 80)) end
	end
	local a0, a1, b0, b1 = field(pl, rng, folder, 40, false, 0)
	local kind = if pl.style == "beach" then "Palm" else (S.trees[1] or "Tree1")
	for b = b0 + 14, b1 - 10, 22 do
		for a = a0 + 14, a1 - 10, 22 do
			local tp = P(pl, a + rng:NextNumber(-2, 2), b + rng:NextNumber(-2, 2))
			tree(kind, tp.X, tp.Z, if kind == "Palm" then rng:NextNumber(0.8, 1.0) else rng:NextNumber(0.62, 0.8), rng, folder)
		end
	end
	local lp = P(pl, 0, 30)
	if fits(rect(lp, t, 1.5, 1.5), 3, 4) then lamp(lp.X, lp.Z, -n, folder) end
	drive(pl, 0)
end
-- water tower: four legs, the tank, its roof and finial, a walkway ring, a ladder
function RECIPES.watertower(pl: any, _rng: Random, _folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 24, padRule(H, STYLE[pl.style].yard))
	local c = P(pl, 0, pl.d / 2)
	local m = building(pl.id .. "_tower", pl, c.X, c.Z, t, 9, 9, 52)
	local legH, r = 34, 9
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local foot = c + t * (s[1] * 6.5) + n * (s[2] * 6.5)
		part({ Name = "Leg", Size = V3(1.4, legH + 1, 1.4), CFrame = CFrame.new(foot.X, H + legH / 2 - 0.5, foot.Z), Material = MAT.Metal, Color = RGB(96, 100, 106), Parent = m })
	end
	part({ Name = "Tank", Shape = Enum.PartType.Cylinder, Size = V3(13, 2 * r, 2 * r), CFrame = CFrame.new(c.X, H + legH + 6.5, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = RGB(204, 208, 210), CastShadow = true, Parent = m })
	part({ Name = "TankRoof", Shape = Enum.PartType.Cylinder, Size = V3(1.6, 2 * r + 1.4, 2 * r + 1.4), CFrame = CFrame.new(c.X, H + legH + 13.6, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = RGB(120, 60, 54), Parent = m })
	part({ Name = "Finial", Shape = Enum.PartType.Ball, Size = V3(2.4, 2.4, 2.4), CFrame = CFrame.new(c.X, H + legH + 15, c.Z), Material = MAT.Metal, Color = RGB(120, 60, 54), Parent = m })
	deco({ Name = "Walkway", Shape = Enum.PartType.Cylinder, Size = V3(0.5, 2 * r + 3, 2 * r + 3), CFrame = CFrame.new(c.X, H + legH + 0.2, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = RGB(80, 82, 86), Parent = m })
	local lp = c - n * (r + 0.4) + V3(0, H + legH / 2 + 3 - c.Y, 0)
	deco({ Name = "Ladder", Size = V3(1.4, legH + 8, 0.3), CFrame = CFrame.lookAt(lp, lp - n), Material = MAT.Metal, Color = RGB(80, 82, 86), Parent = m })
end
-- radio mast: three tapering sections, a red light at the top (lit at night), its equipment hut
function RECIPES.mast(pl: any, rng: Random, _folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 24, padRule(H, MAT.Concrete))
	local c = P(pl, pl.w / 4, pl.d * 0.6)
	local m = building(pl.id .. "_mast", pl, c.X, c.Z, t, 3, 3, 120)
	local y = H - 0.5
	for k, s in { { 4.2, 44 }, { 3, 40 }, { 2, 36 } } do
		part({ Name = "Section", Size = V3(s[1], s[2] + 0.4, s[1]), CFrame = CFrame.new(c.X, y + s[2] / 2, c.Z) * CFrame.Angles(0, math.rad(45 * k), 0),
			Material = MAT.DiamondPlate, Color = if k == 2 then RGB(236, 236, 232) else RGB(200, 64, 56), Parent = m })
		y += s[2]
	end
	local beacon = part({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = V3(1.6, 1.6, 1.6), CFrame = CFrame.new(c.X, y + 0.6, c.Z), Material = MAT.SmoothPlastic,
		Color = RGB(255, 90, 80), Parent = m })
	local light = Instance.new("PointLight")
	light.Color = RGB(255, 60, 50)
	light.Range = 14
	light.Brightness = 2
	light.Shadows = false
	light.Parent = beacon
	CS:AddTag(light, "NightLight")
	counts.lights += 1
	local hc = P(pl, -pl.w / 4, pl.d * 0.45)
	cottage(pl, pl.id .. "_hut", frameAt(hc.X, H, hc.Z, t, n), cottageOpts(pl.style, rng, 18, 14, STOREY, { chimney = false, porch = false, windows = 2, mat = MAT.Concrete, wall = RGB(176, 178, 176) }))
end
-- lookout: a paved platform at the road's plain, a rail along its far edge, two benches, a telescope post
function RECIPES.lookout(pl: any, _rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 30, padRule(H, MAT.Cobblestone))
	fence(P(pl, -pl.w / 2 + 2, pl.d - 3), P(pl, pl.w / 2 - 2, pl.d - 3), 3.2, RGB(60, 64, 70), MAT.Metal, folder)
	for _, a in { -pl.w / 5, pl.w / 5 } do
		local bp = P(pl, a, pl.d * 0.55)
		local g = ground(bp.X, bp.Z)
		if g then bench(CFrame.lookAt(V3(bp.X, g, bp.Z), V3(bp.X, g, bp.Z) - n), folder) end
	end
	local sp = P(pl, 0, pl.d - 8)
	local g = ground(sp.X, sp.Z)
	if g then settlePart(prop({ Name = "Telescope", Size = V3(0.8, 4.2, 0.8), CFrame = CFrame.new(sp.X, g + 2.1, sp.Z), Material = MAT.Metal, Color = RGB(60, 64, 70), Parent = folder }, "Cone")) end
	drive(pl, 0)
end
-- quarry: a pit dug into the back of the place (9 deep, a ramp down from the front), a gravel heap, the crusher, its
-- floodlight
function RECIPES.quarry(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 36, padRule(H, MAT.Ground))
	local pb0, pb1 = pl.d * 0.38, pl.d - 14
	local pc = P(pl, 0, (pb0 + pb1) / 2)
	local hw, hd = pl.w / 2 - 22, (pb1 - pb0) / 2
	shapeRect(V3(pc.X, H, pc.Z), t, n, hw, hd, 0, function(_a, b, dout, _g, _surf)
		if dout > 0 then return nil end
		-- (b: along n from the pit's middle; the ramp the first 44 from its front edge)
		local fromFront = b + hd
		local depth = if fromFront < 44 then 9 * fromFront / 44 else 9
		return H - depth, if depth > 1 then MAT.Slate else MAT.Ground
	end)
	-- the heap, beside the pit's front
	local hc = P(pl, pl.w / 2 - 34, pl.d * 0.22)
	shapeRect(V3(hc.X, H, hc.Z), t, n, 0, 0, 22, function(a, b, _dout, g, _surf)
		local r = math.sqrt(a * a + b * b)
		if r > 22 then return nil end
		return math.max(g, H + 10 * (1 - r / 22)), MAT.Rock
	end)
	-- (the heap's and the pit's ground: no prop on them)
	take(rect(hc, t, 22, 22))
	take(rect(P(pl, 0, (pb0 + pb1) / 2), t, hw, hd))
	local cc = P(pl, -pl.w / 2 + 34, pl.d * 0.2)
	local m = cottage(pl, pl.id .. "_crusher", frameAt(cc.X, H, cc.Z, t, n), cottageOpts(pl.style, rng, 26, 20, 14, { chimney = false, porch = false, windows = 2, mat = MAT.CorrodedMetal,
		wall = RGB(150, 120, 80), roofMat = MAT.Metal, roof = RGB(96, 100, 106), pitch = 0.3 }))
	local _ = m
	local lp = P(pl, 0, pl.d * 0.3)
	if fits(rect(lp, t, 1.5, 1.5), 3, 4) then lamp(lp.X, lp.Z, n, folder) end
	for k = 1, 6 do
		for _ = 1, 10 do
			local bp = P(pl, rng:NextNumber(-pl.w / 3, pl.w / 3), pl.d * 0.3 + rng:NextNumber(-6, 6))
			if fits(rect(bp, t, 1.5, 1.5), 1.5, 6) then
				barrel(bp.X, bp.Z, folder, RGB(220, 160, 40))
				break
			end
		end
	end
	drive(pl, 0)
end
-- harbour: the quay (the yard at the road's plain, paved), the pier from its sea edge into water 90 off the shore (a
-- deck on piles, a rail of crashable panels each side, bollards, a lamp at its end), two boats at it, a boat shed
function RECIPES.harbour(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 30, padRule(H, MAT.Pavement))
	local side = pl.opts.pierSide or 1
	local dir = if side == 1 then n elseif side == 2 then t else -t
	local start = if side == 1 then P(pl, 0, pl.d) elseif side == 2 then P(pl, pl.w / 2, pl.d / 2) else P(pl, -pl.w / 2, pl.d / 2)
	local len = pl.opts.pier or 120
	local across = dir:Cross(UP).Unit
	local pierFolder = L.folder(folder, "Structure")
	-- the ground under the pier's strip cut to 1.4 under its deck (nothing through it), never raised
	local mid = start + dir * (len / 2)
	shapeRect(V3(mid.X, H, mid.Z), across, dir, 7, len / 2 + 4, 0, function(_a, _b, dout, g, _surf)
		if dout > 0 or g <= H - 1.4 then return nil end
		return H - 1.4, nil
	end)
	local top = H + 0.05
	local deckC = start + dir * (len / 2 - 2)
	part({ Name = "PierDeck", Size = V3(10, 1, len + 4), CFrame = CFrame.lookAt(V3(deckC.X, top - 0.5, deckC.Z), V3(deckC.X, top - 0.5, deckC.Z) + dir), Material = MAT.WoodPlanks,
		Color = RGB(132, 104, 78), CanCollide = true, Parent = pierFolder })
	for s = 10, len, 20 do
		for _, sx in { -4.2, 4.2 } do
			local p = start + dir * s + across * sx
			local floor = ground(p.X, p.Z) or (top - 20)
			local hgt = top - 1 - floor + 2
			if hgt > 1 then
				part({ Name = "Pile", Shape = Enum.PartType.Cylinder, Size = V3(hgt, 1.4, 1.4), CFrame = CFrame.new(p.X, floor - 2 + hgt / 2, p.Z) * CFrame.Angles(0, 0, math.pi / 2),
					Material = MAT.Wood, Color = RGB(96, 76, 60), Parent = pierFolder })
			end
		end
	end
	-- its rails: crashable panels standing on the deck's two edges (its first 12 open: the quay)
	for _, sx in { -4.6, 4.6 } do
		for s = 12, len - 6, FENCE_LEN do
			local a = start + dir * s + across * sx
			local b = start + dir * math.min(s + FENCE_LEN, len - 2) + across * sx
			local midp = (a + b) / 2
			prop({ Name = "Rail", Size = V3(0.4, 2.6, (b - a).Magnitude - 0.2), CFrame = CFrame.lookAt(V3(midp.X, top + 1.3, midp.Z), V3(b.X, top + 1.3, b.Z)), Material = MAT.Wood,
				Color = RGB(236, 232, 224), Parent = folder }, "Fence")
		end
	end
	local endP = start + dir * (len - 4)
	-- (on the pier's deck, not the ground: "PierLamp", which the ground check leaves alone; the breakables pass knows a
	-- lamp by its Pole, Head and Glow)
	local lampM = C.lamp(folder, V3(endP.X, top, endP.Z) + across * 3.2, -across, { height = 12, arm = 3, name = "PierLamp", brightness = 3, sink = 0 })
	lampM:SetAttribute("MX", TAG)
	for _, d in lampM:GetDescendants() do
		if d:IsA("BasePart") then counts.parts += 1 elseif d:IsA("Light") then counts.lights += 1 end
	end
	-- two boats moored at the pier's side, on the water
	for k, s in { len * 0.68, len * 0.9 } do
		local bc = start + dir * s + across * (if k == 1 then 11 else -11)
		local wy = waterAt(bc.X, bc.Z)
		if not wy then
			skip("boat: no water there")
			continue
		end
		local bcf = CFrame.lookAt(V3(bc.X, wy + 0.6, bc.Z), V3(bc.X, wy + 0.6, bc.Z) + dir)
		local m = structure(("boat%d"):format(k), folder)
		local hull = if k == 1 then RGB(236, 236, 232) else RGB(60, 96, 140)
		part({ Name = "Hull", Size = V3(6, 2.6, 13), CFrame = bcf * CFrame.new(0, 0, 1.5), Material = MAT.Wood, Color = hull, Parent = m })
		part({ Name = "Bow", Size = V3(6, 2.6, 5), CFrame = bcf * CFrame.new(0, 0, -7.5) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, 0), Material = MAT.Wood, Color = hull, Parent = m }, "WedgePart")
		part({ Name = "Cabin", Size = V3(4, 2.6, 4), CFrame = bcf * CFrame.new(0, 2.6, 2.5), Material = MAT.WoodPlanks, Color = RGB(244, 240, 230), Parent = m })
	end
	-- bollards on the quay's edge (none in the pier's mouth: its deck starts 4 back on the quay), a crate stack, the shed
	for k = -2, 2 do
		if k == 0 then continue end
		local bp = start - dir * 3 + across * (k * 10)
		local g = ground(bp.X, bp.Z)
		if g then
			settlePart(prop({ Name = "Bollard", Shape = Enum.PartType.Cylinder, Size = V3(2.4, 1.4, 1.4), CFrame = CFrame.new(bp.X, g + 1.2, bp.Z) * CFrame.Angles(0, 0, math.pi / 2),
				Material = MAT.Metal, Color = RGB(40, 42, 46), Parent = folder }, "Cone"))
		end
	end
	for k = 1, 6 do
		local cp = P(pl, pl.w / 2 - 14 - (k % 3) * 4, pl.d * 0.4 + math.floor(k / 3) * 4)
		crate(cp.X, cp.Z, 3.2, rng, folder, RGB(70, 110, 150))
	end
	local sc = P(pl, -pl.w / 2 + 24, pl.d * 0.35)
	cottage(pl, pl.id .. "_shed", frameAt(sc.X, H, sc.Z, t, n), cottageOpts(pl.style, rng, 28, 22, STOREY, { chimney = false, porch = false }))
	drive(pl, 0)
end
-- drive-in: the screen on its posts, the projector hut, a lot of the ground's asphalt, rows of speaker posts
function RECIPES.drivein(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 36, padRule(H, MAT.Asphalt))
	local sc = P(pl, 0, pl.d - 10)
	local m = building(pl.id .. "_screen", pl, sc.X, sc.Z, t, 32, 2, 40)
	for _, a in { -26, 26 } do
		local pp = sc + t * a
		part({ Name = "Post", Size = V3(2, 40.5, 2), CFrame = CFrame.new(pp.X, H + 19.75, pp.Z), Material = MAT.Metal, Color = RGB(70, 72, 76), Parent = m })
	end
	local face = CFrame.lookAt(V3(sc.X, H + 26, sc.Z), V3(sc.X, H + 26, sc.Z) - n)
	part({ Name = "Screen", Size = V3(62, 26, 1), CFrame = face, Material = MAT.SmoothPlastic, Color = RGB(236, 236, 230), CastShadow = true, Parent = m })
	deco({ Name = "ScreenFrame", Size = V3(64, 28, 0.6), CFrame = face * CFrame.new(0, 0, 0.6), Material = MAT.Metal, Color = RGB(40, 42, 46), Parent = m })
	local hc = P(pl, 0, pl.d * 0.25)
	cottage(pl, pl.id .. "_hut", frameAt(hc.X, H, hc.Z, -t, -n), cottageOpts(pl.style, rng, 20, 16, STOREY, { chimney = false, windows = 2 }))
	for b = pl.d * 0.42, pl.d - 40, 22 do
		for a = -pl.w / 2 + 20, pl.w / 2 - 20, 18 do
			local sp = P(pl, a, b)
			local g = ground(sp.X, sp.Z)
			if g then settlePart(prop({ Name = "Speaker", Size = V3(0.6, 4, 0.6), CFrame = CFrame.new(sp.X, g + 2, sp.Z), Material = MAT.Metal, Color = RGB(60, 62, 66), Parent = folder }, "Cone")) end
		end
	end
	local lp = P(pl, -pl.w / 2 + 10, pl.d * 0.3)
	lamp(lp.X, lp.Z, t, folder)
	drive(pl, 0)
end
-- scrapyard: a fence of corrugated panels round it (its gate at the front), piles of crates, barrels and wrecks (every
-- one crashable), the office
function RECIPES.scrapyard(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 30, padRule(H, MAT.Ground))
	local a0, a1, b0, b1 = -pl.w / 2 + 3, pl.w / 2 - 3, 3, pl.d - 3
	local col = RGB(120, 112, 100)
	fence(P(pl, a0, b0), P(pl, a1, b0), 6, col, MAT.CorrodedMetal, folder, function(s) return math.abs(a0 + s) < 10 end)
	fence(P(pl, a1, b0), P(pl, a1, b1), 6, col, MAT.CorrodedMetal, folder)
	fence(P(pl, a1, b1), P(pl, a0, b1), 6, col, MAT.CorrodedMetal, folder)
	fence(P(pl, a0, b1), P(pl, a0, b0), 6, col, MAT.CorrodedMetal, folder)
	-- the office first (24 x 18, its porch toward the gate's side), then the lamp; the wrecks, crate stacks and barrels
	-- each where it fits (up to 12 tries, 2 clear of everything)
	local oc = P(pl, -pl.w / 2 + 24, 20)
	cottage(pl, pl.id .. "_office", frameAt(oc.X, H, oc.Z, t, n), cottageOpts(pl.style, rng, 24, 18, STOREY, { chimney = false, mat = MAT.CorrodedMetal, wall = RGB(150, 140, 120) }))
	local lp = P(pl, 10, 20)
	if fits(rect(lp, t, 1.5, 1.5), 3, 4) then lamp(lp.X, lp.Z, n, folder) end
	local function spot(a0_: number, a1_: number, bb0: number, bb1: number, half: number): Vector3?
		for _ = 1, 12 do
			local p = P(pl, rng:NextNumber(a0_, a1_), rng:NextNumber(bb0, bb1))
			if fits(rect(p, t, half, half), 2, 6) then return p end
		end
		return nil
	end
	local wreck = { RGB(140, 40, 36), RGB(40, 70, 120), RGB(90, 96, 60), RGB(150, 140, 120), RGB(60, 60, 64) }
	for k = 1, 9 do
		local wp = spot(a0 + 12, a1 - 12, 30, b1 - 12, 5)
		local g = wp and ground(wp.X, wp.Z)
		if wp and g then
			-- (leaning a little on one long edge, settled with the ground's slope: its whole underside 0.3 .. 0.55 in)
			settlePart(prop({ Name = "Wreck", Size = V3(4.6, 3.2, 9), CFrame = CFrame.new(wp.X, g + 1.6, wp.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.05, 0.05)),
				Material = MAT.CorrodedMetal, Color = wreck[rng:NextInteger(1, #wreck)], Parent = folder }, "Crate"), SINK, true)
		end
	end
	for k = 1, 8 do
		local cp = spot(a0 + 10, a1 - 10, 26, b1 - 10, 2.6)
		if not cp then continue end
		-- (a stack: the bottom crate settled on the ground, each one above on the one below it)
		local below = crate(cp.X, cp.Z, 3.4, rng, folder)
		for lvl = 1, rng:NextInteger(1, 3) - 1 do
			if not below then break end
			below = crate(cp.X, cp.Z, 3.4, rng, folder, nil, below)
		end
	end
	for k = 1, 10 do
		local bp = spot(a0 + 8, a1 - 8, 20, b1 - 8, 1.5)
		if bp then barrel(bp.X, bp.Z, folder, if k % 2 == 0 then RGB(40, 90, 150) else RGB(200, 70, 40)) end
	end
	drive(pl, 0)
end
-- lighthouse: a white tower with red bands, its gallery, the lantern (lit at night), the keeper's cottage
function RECIPES.lighthouse(pl: any, rng: Random, _folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 30, padRule(H, MAT.Cobblestone))
	local c = P(pl, pl.w / 4, pl.d * 0.6)
	local m = building(pl.id .. "_tower", pl, c.X, c.Z, t, 7, 7, 66)
	local function drum(name: string, y0: number, hh: number, d: number, col: Color3, mat: any, extra: any?)
		local props = { Name = name, Shape = Enum.PartType.Cylinder, Size = V3(hh, d, d), CFrame = CFrame.new(c.X, y0 + hh / 2, c.Z) * CFrame.Angles(0, 0, math.pi / 2), Material = mat,
			Color = col, Parent = m }
		for k, v in extra or {} do props[k] = v end
		return part(props)
	end
	drum("Tower", H - 0.5, 50.5, 12, RGB(244, 244, 240), MAT.Concrete, { CastShadow = true })
	drum("Band", H + 14, 6, 12.3, RGB(200, 44, 40), MAT.Concrete)
	drum("Band", H + 34, 6, 12.3, RGB(200, 44, 40), MAT.Concrete)
	drum("Gallery", H + 50, 1, 16, RGB(50, 52, 56), MAT.Metal)
	local lantern = drum("Lantern", H + 51, 7, 8, RGB(255, 236, 170), MAT.Glass, { Transparency = 0.35 })
	drum("Cap", H + 58, 2.4, 10, RGB(200, 44, 40), MAT.Metal)
	local light = Instance.new("PointLight")
	light.Color = RGB(255, 230, 160)
	light.Range = 40
	light.Brightness = 3
	light.Shadows = false
	light.Parent = lantern
	CS:AddTag(light, "NightLight")
	counts.lights += 1
	local hc = P(pl, -pl.w / 4, pl.d * 0.45)
	cottage(pl, pl.id .. "_cottage", frameAt(hc.X, H, hc.Z, t, n), cottageOpts(pl.style, rng, 24, 18, STOREY))
	drive(pl, 0)
end
-- sawmill: an open shed (posts and a roof), the saw house, log piles (each log crashable), the lamp
function RECIPES.sawmill(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 36, padRule(H, STYLE[pl.style].yard))
	local sc = P(pl, pl.w / 4 - 6, pl.d * 0.6)
	local m = building(pl.id .. "_shed", pl, sc.X, sc.Z, t, 24, 16, 16)
	for _, a in { -22, 0, 22 } do
		for _, b in { -14, 14 } do
			local pp = sc + t * a + n * b
			part({ Name = "Post", Size = V3(1.4, 14.5, 1.4), CFrame = CFrame.new(pp.X, H + 6.75, pp.Z), Material = MAT.Wood, Color = RGB(92, 64, 48), Parent = m })
		end
	end
	part({ Name = "Roof", Size = V3(50, 1, 34), CFrame = frameAt(sc.X, H + 14.5, sc.Z, t, n), Material = if pl.style == "snow" then MAT.Snow else MAT.RoofShingles,
		Color = if pl.style == "snow" then RGB(240, 244, 248) else RGB(70, 72, 78), CastShadow = true, Parent = m })
	local hc = P(pl, -pl.w / 3, pl.d * 0.4)
	cottage(pl, pl.id .. "_saw", frameAt(hc.X, H, hc.Z, t, n), cottageOpts(pl.style, rng, 26, 20, STOREY, { porch = false }))
	for k = 1, 3 do
		local lp = P(pl, -pl.w / 2 + 20 + k * 18, pl.d - 18)
		local g = ground(lp.X, lp.Z)
		if g then
			-- (the bottom row's logs each settled on the ground; the rows above on them: "LogStacked", following the
			-- bottom row in the last pass)
			local baseY = -math.huge
			local bottoms, uppers = {}, {}
			for row = 0, 2 do
				for i = 0, 2 - row do
					local y = if row == 0 then g + 1.3 else baseY + row * 2.3
					local lg = prop({ Name = if row == 0 then "Log" else "LogStacked", Shape = Enum.PartType.Cylinder, Size = V3(16, 2.6, 2.6),
						CFrame = CFrame.new(lp.X + (i - (2 - row) / 2) * 2.7 * n.X, y, lp.Z + (i - (2 - row) / 2) * 2.7 * n.Z) * CFrame.lookAt(Vector3.zero, t).Rotation
							* CFrame.Angles(0, math.pi / 2, 0), Material = MAT.Wood, Color = RGB(150, 108, 74), Parent = folder }, "Crate")
					if row == 0 then
						settlePart(lg, SINK, true)
						baseY = math.max(baseY, lg.Position.Y)
						table.insert(bottoms, lg)
					else
						table.insert(uppers, { lg, row })
					end
				end
			end
			again(function()
				local by = -math.huge
				for _, b in bottoms do by = math.max(by, b.Position.Y) end
				for _, u in uppers do u[1].CFrame += V3(0, by + u[2] * 2.3 - u[1].Position.Y, 0) end
			end)
		end
	end
	local lp = P(pl, 0, 20)
	lamp(lp.X, lp.Z, n, folder)
	drive(pl, 0)
end
-- beach huts: a row of small pastel huts on the sand, beach umbrellas between them (the coast's own, when there is one)
function RECIPES.beachhuts(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 30, padRule(H, MAT.Sand))
	local k = 0
	for a = -pl.w / 2 + 16, pl.w / 2 - 16, 34 do
		k += 1
		local hc = P(pl, a, pl.d * 0.6)
		cottage(pl, ("%s_%02d"):format(pl.id, k), frameAt(hc.X, H, hc.Z, t, n), cottageOpts("beach", rng, 16, 14, STOREY, { chimney = false, porch = false, windows = 2 }))
		if UMBRELLA then
			local up = P(pl, a + 17, pl.d * 0.3)
			local g = ground(up.X, up.Z)
			if g then
				local m = L.place(UMBRELLA, V3(up.X, g, up.Z), rng:NextNumber(0, math.pi * 2), 1, folder)
				local pole = m:FindFirstChild("UmbrellaPole", true)
				if pole and pole:IsA("BasePart") then settleModelOn(m, { pole }, 0.4) end
				m:SetAttribute("MX", TAG)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then counts.parts += 1 end
				end
				counts.props += 1
			end
		end
	end
	drive(pl, 0)
end
-- lifeguard tower: four legs, a cabin, its roof, a ramp up, a flag
function RECIPES.lifeguard(pl: any, _rng: Random, _folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 24, padRule(H, MAT.Sand))
	local c = P(pl, 0, pl.d * 0.55)
	local m = building(pl.id .. "_tower", pl, c.X, c.Z, t, 5, 5, 20)
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local foot = c + t * (s[1] * 4) + n * (s[2] * 4)
		part({ Name = "Leg", Size = V3(0.8, 9.5, 0.8), CFrame = CFrame.new(foot.X, H + 4.25, foot.Z), Material = MAT.Wood, Color = RGB(236, 232, 224), Parent = m })
	end
	local cab = frameAt(c.X, H + 9, c.Z, t, n)
	part({ Name = "Cabin", Size = V3(10, 6, 10), CFrame = cab * CFrame.new(0, 3, 0), Material = MAT.WoodPlanks, Color = RGB(230, 70, 60), CastShadow = true, Parent = m })
	part({ Name = "Roof", Size = V3(12, 1, 12), CFrame = cab * CFrame.new(0, 6.5, 0), Material = MAT.WoodPlanks, Color = RGB(244, 242, 236), Parent = m })
	part({ Name = "Ramp", Size = V3(3, 9, 12), CFrame = cab * CFrame.new(0, -4.5, -11) * CFrame.Angles(0, math.pi, 0), Material = MAT.WoodPlanks, Color = RGB(236, 232, 224), Parent = m }, "WedgePart")
	deco({ Name = "Flag", Size = V3(0.3, 3, 4.4), CFrame = cab * CFrame.new(4.6, 10, 2.4), Material = MAT.Fabric, Color = RGB(230, 70, 60), Parent = m })
	deco({ Name = "FlagPole", Size = V3(0.3, 7, 0.3), CFrame = cab * CFrame.new(4.6, 9, 0), Material = MAT.Metal, Color = RGB(200, 200, 200), Parent = m })
end
-- boatyard: boats up on cradles, a slipway of the ground's concrete toward the water, the shed, crates
function RECIPES.boatyard(pl: any, rng: Random, folder: Instance)
	local F, t, n, H = frameOf(pl)
	shapeRect(P(pl, 0, pl.d / 2) + V3(0, H - F.Y, 0), t, n, pl.w / 2, pl.d / 2, 30, padRule(H, MAT.Concrete))
	local hulls = { RGB(236, 236, 232), RGB(60, 96, 140), RGB(176, 60, 50) }
	for k = 1, 3 do
		local bc = P(pl, -pl.w / 2 + 22 + (k - 1) * 30, pl.d * 0.62)
		local m = structure(("boat%d"):format(k), folder)
		local cf = CFrame.lookAt(V3(bc.X, H + 3.4, bc.Z), V3(bc.X, H + 3.4, bc.Z) + n)
		part({ Name = "Cradle", Size = V3(5, 2, 10), CFrame = cf * CFrame.new(0, -2.4, 0), Material = MAT.Wood, Color = RGB(96, 76, 60), Parent = m })
		part({ Name = "Hull", Size = V3(6, 2.6, 13), CFrame = cf * CFrame.new(0, 0, 1.5), Material = MAT.Wood, Color = hulls[k], CastShadow = true, Parent = m })
		part({ Name = "Bow", Size = V3(6, 2.6, 5), CFrame = cf * CFrame.new(0, 0, -7.5) * CFrame.Angles(0, math.pi, 0), Material = MAT.Wood, Color = hulls[k], Parent = m }, "WedgePart")
		-- (the boat on its cradle: 6 wide, from 8 behind its middle to 10 ahead, in the place's room)
		take(rect(bc + n * 1, t, 3.5, 9.5))
	end
	local sc = P(pl, pl.w / 2 - 26, pl.d * 0.5)
	barn(pl, pl.id .. "_shed", frameAt(sc.X, H, sc.Z, t, n), 30, 36, 14, RGB(98, 120, 140), RGB(54, 58, 64), MAT.RoofShingles)
	local lp = P(pl, 0, 14)
	if fits(rect(lp, t, 1.5, 1.5), 3, 4) then lamp(lp.X, lp.Z, n, folder) end
	for k = 1, 6 do
		for _ = 1, 10 do
			local cp = P(pl, rng:NextNumber(-pl.w / 3, pl.w / 3), pl.d * 0.3 + rng:NextNumber(-6, 6))
			if fits(rect(cp, t, 2.2, 2.2), 2, 6) then
				crate(cp.X, cp.Z, 3, rng, folder, RGB(70, 110, 150))
				break
			end
		end
	end
	drive(pl, 0)
end

----------------------------------------------------------------------------------------
-- THE GROVES, THE ROCKS, THE BOOST PADS
----------------------------------------------------------------------------------------
local onMap = OverlapParams.new()
onMap.FilterType = Enum.RaycastFilterType.Include
local roadsNear = OverlapParams.new()
roadsNear.FilterType = Enum.RaycastFilterType.Include
local ROCK_MAT = { [1] = { MAT.Slate, RGB(120, 122, 124) }, [2] = { MAT.Sandstone, RGB(196, 136, 92) }, [3] = { MAT.Basalt, RGB(70, 72, 76) }, [4] = { MAT.Slate, RGB(176, 182, 190) },
	[5] = { MAT.Limestone, RGB(214, 200, 170) } }
local function groves(rng: Random, folder: Instance)
	onMap.FilterDescendantsInstances = { map }
	roadsNear.FilterDescendantsInstances = { map.Roads }
	local list = W.Trees
	for i = 1, #list, 4 do
		local x, z, kind, s = list[i], list[i + 1], KIND_NAMES[list[i + 2]], list[i + 3] / 100
		local g = ground(x, z)
		if not g then
			skip("tree: no ground")
			continue
		end
		-- (nothing standing on its spot; no road part within 26 of its trunk: the slip lanes, a deck)
		local busy = false
		for _, p in workspace:GetPartBoundsInBox(CFrame.new(x, g + 4, z), V3(3, 7, 3), onMap) do
			if p.CanCollide or p.Transparency < 1 then
				busy = true
				break
			end
		end
		if busy then
			skip("tree: something stands there")
			continue
		end
		if #workspace:GetPartBoundsInBox(CFrame.new(x, g + 6, z), V3(52, 16, 52), roadsNear) > 0 then
			skip("tree: a road within 26")
			continue
		end
		tree(kind, x, z, s, rng, folder)
		if (i // 4) % 40 == 0 then task.wait() end
	end
end
local function rocks(rng: Random, folder: Instance)
	local list = W.Rocks
	for i = 1, #list, 4 do
		local x, z, s, st = list[i], list[i + 1], list[i + 2] / 10, list[i + 3]
		local g = ground(x, z)
		if not g then continue end
		local sz = V3(s * rng:NextNumber(0.9, 1.3), s * rng:NextNumber(0.55, 0.85), s * rng:NextNumber(0.8, 1.2))
		local m = ROCK_MAT[st] or ROCK_MAT[1]
		-- (turned with the ground's slope, then barely tilted (its edges at most 0.12 up or down), settled: its whole
		-- underside ROCK_SINK .. 0.55 into the ground, no edge of it clear)
		local tmax = math.min(0.04, 0.12 / math.max(sz.X, sz.Z))
		settlePart(prop({ Name = "Rock", Size = sz, CFrame = CFrame.new(x, g + sz.Y / 2, z) * CFrame.Angles(rng:NextNumber(-tmax, tmax), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-tmax, tmax)),
			Material = m[1], Color = m[2], Parent = folder }, "Crate"), ROCK_SINK, true)
		counts.rocks += 1
	end
end
-- THE BOOST PADS (contract F2's rule, 2026-11-23: the bare plates were blank, two to a road, overlapping and over the
-- road's edges): one game pad per W.Boosts row, centred on the 28-wide road (a pad boosts either way along it:
-- RaceFeatureController, within MaxAngle of its arrow or of the reverse), its arrow along the road, its plate's top
-- 0.07 over the deck, along the deck's slope (the plate 0.05 into the deck, the chevrons over it as the game lays them);
-- the Model's link to a loop (attribute Loop) cleared
local function boosts(folder: Instance)
	if not PAD then
		skip("no pad Model in Map.LoopBoosts")
		return
	end
	local plate0 = PAD:FindFirstChild("BoostPad") :: BasePart
	-- (the pad's own surface frame: its plate stands 0.01 over it, as Pieces.boost lays it)
	local surf0 = plate0.CFrame * CFrame.new(0, -plate0.Size.Y / 2 - 0.01, 0)
	local rel = surf0:Inverse() * PAD:GetPivot()
	for i, b in W.Boosts do
		local dir = V3(b.dx, b.dy, b.dz).Unit
		local across = V3(dir.X, 0, dir.Z).Unit:Cross(UP)
		local up = across:Cross(dir).Unit
		if up.Y < 0 then up = -up end
		local top = V3(b.x, b.y + W.TOP, b.z)
		local surf = CFrame.fromMatrix(top + up * (0.07 - plate0.Size.Y - 0.01), dir:Cross(up).Unit, up, -dir)
		local m = PAD:Clone()
		m:PivotTo(surf * rel)
		m.Name = ("Boost%02d"):format(i)
		m:SetAttribute("Loop", nil)
		m:SetAttribute("MX", TAG)
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") then
				q.Anchored = true
				q:SetAttribute("MX", TAG)
				counts.parts += 1
			end
		end
		m.Parent = folder
		counts.pads += 1
	end
end

----------------------------------------------------------------------------------------
-- BUILD (in "dry" into a folder never parented)
----------------------------------------------------------------------------------------
local function build(state: any)
	if DRY then
		BROOT, LROOT = Instance.new("Folder"), Instance.new("Folder")
	else
		BROOT = L.folder(L.folder(map, "MXBuildings"), "Rural", true)
		LROOT = L.folder(L.folder(map, "MXLand"), "Rural", true)
		held = C.removed(REC)
	end
	local rng = Random.new(68031)
	-- (another builder's tree or crashable prop standing on a place's footprint: moved, never destroyed; anything else
	-- there is counted and left: "dry" names it)
	do
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = { map.Roads, LROOT, BROOT }
		for _, pl in W.Places do
			local F, t, n = frameOf(pl)
			local c = F + n * (pl.d / 2)
			for _, p in workspace:GetPartBoundsInBox(CFrame.fromMatrix(c + V3(0, 20, 0), UP:Cross(n).Unit, UP, n), V3(pl.w + 8, 80, pl.d + 8), op) do
				if p:IsDescendantOf(LROOT) or p:IsDescendantOf(BROOT) then continue end
				local m = p:FindFirstAncestorOfClass("Model")
				local unit = if m and m:FindFirstChild("Trunk") then m elseif CS:HasTag(p, "Breakable") then p else nil
				if unit and unit.Parent and not unit:GetAttribute("MXParent") then
					if not DRY then C.takeOut(unit, REC) end
					counts.moved += 1
				elseif not unit then
					local top = p
					while top.Parent and top.Parent ~= map and top.Parent.Parent ~= map do top = top.Parent end
					skip(("%s: %s stands on it"):format(pl.id, top:GetFullName()))
				end
			end
		end
	end
	for k, pl in W.Places do
		state.done = k
		state.at = pl.id
		local before = counts.parts
		local folder = Instance.new("Folder")
		folder.Name = pl.id
		folder.Parent = LROOT
		local f = RECIPES[pl.kind]
		assert(f, pl.id .. ": no recipe for " .. pl.kind)
		nowPlace = k
		nowPl = pl
		room = {}
		f(pl, Random.new(68031 + k), folder)
		claim(pl, k)
		nowPlace = 0
		nowPl = nil
		room = {}
		local pk = perKind[pl.kind] or { places = 0, parts = 0 }
		pk.places += 1
		pk.parts += counts.parts - before
		perKind[pl.kind] = pk
		task.wait()
	end
	-- (no ground left over this region's decks in the boxes written or pasted back)
	state.at = "deck strips"
	if not DRY then counts.deckCut = clearDecks() end
	state.at = "groves"
	groves(rng, L.folder(LROOT, "Groves"))
	state.at = "rocks"
	rocks(rng, L.folder(LROOT, "Rocks"))
	state.at = "boosts"
	boosts(L.folder(LROOT, "Boosts"))
	-- the STOP signs at the T's (RoadNetwork.approachControl: the stems), by City 2's builder
	state.at = "stop signs"
	state.signs = C.city2("45_signals.lua", { root = C.rootName, prefix = W.net.prefix .. "_", lights = {}, signals = "SignalsRural", stops = "StopSignsRural", dry = DRY })
	if not DRY then
		local land = map:FindFirstChild("MXLand")
		local signs = land and land:FindFirstChild("StopSignsRural")
		for _, m in (if signs then signs:GetChildren() else {}) do m:SetAttribute("MX", TAG) end
	end
	-- the last pass: every prop settled once more on the ground as the whole build left it. Built for real, it first
	-- waits (up to 20 s) until rays hit what this run wrote: each box's most changed column (1+ studs), its ray nearer
	-- the new top than the old one (2026-11-23: the first rebuild asked for the ray within 0.3 of the new top and never
	-- got it: the real surface stood 0.4 .. 0.9 off the record in a few yards), then settles by rays: the very ground
	-- "check" reads. How far the rays' ground stands from the record at those columns is reported.
	state.at = "settling again"
	if not DRY then
		local function caught(): (boolean, number)
			local step = math.max(1, #probes // 80)
			local most = 0
			for i = 1, #probes, step do
				local p = probes[i]
				local h = written[colKey((p[1] - 2) // 4, (p[2] - 2) // 4)]
				local g = rayGround(p[1], p[2])
				if h and math.abs(h - p[3]) >= 1 then
					if not g or math.abs(g - h) >= math.abs(g - p[3]) then return false, 0 end
					most = math.max(most, math.abs(g - h))
				end
			end
			return true, most
		end
		local waits = 0
		while not caught() and waits < 80 do
			task.wait(0.25)
			waits += 1
		end
		local ok, most = caught()
		TRUST_RAYS = ok
		counts.rayDiff = most
		state.rays = if TRUST_RAYS then ("rays hit the new ground after %d waits (at the probed columns up to %.2f from the record): settled by rays"):format(waits, most)
			else "rays did not catch up in 20 s: settled by the record of what was written"
	end
	FINAL = true
	for i, f in AGAIN do
		f()
		if i % 500 == 0 then task.wait() end
	end
	FINAL = false
	-- the buildings on the ground as it is: one whose foot stands over 0.25 above the lowest ground under its footprint
	-- (nine points) is let down until its foot is 0.2 under it, kept level (2026-11-23: two mast huts stood 0.36 / 0.48
	-- over their yards after the first rebuild)
	if not DRY then
		for _, m in BROOT:GetChildren() do
			local f = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
			local cx, cz, ux, uz, hw, hd = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
			if not (cx and cz and ux and uz and hw and hd) then continue end
			local parts = {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then table.insert(parts, p) end
			end
			local low = lowestOf(parts)
			if not low then continue end
			local gmin = math.huge
			for _, a in { -1, 0, 1 } do
				for _, b in { -1, 0, 1 } do
					local g = ground(cx + ux * a * hw - uz * b * hd, cz + uz * a * hw + ux * b * hd)
					if g then gmin = math.min(gmin, g) end
				end
			end
			if gmin < math.huge and (low :: Vector3).Y - gmin > 0.25 then
				m:PivotTo(m:GetPivot() - V3(0, (low :: Vector3).Y - gmin + 0.2, 0))
				counts.lowered += 1
			end
		end
	end
end

local function report(state: any): string
	local lines = { ("%s: %d places, %d buildings, %d props, %d trees, %d rocks, %d boost pads; %d parts, %d lights; ground: %d boxes, %.0f studs^3 cut, %.0f filled; %d things moved off the places"):format(
		if DRY then "DRY RUN (nothing written)" else "built", #W.Places, counts.buildings, counts.props, counts.trees, counts.rocks, counts.pads, counts.parts, counts.lights,
		counts.boxes, counts.cut, counts.fill, counts.moved) }
	local kinds = {}
	for k in perKind do table.insert(kinds, k) end
	table.sort(kinds)
	for _, k in kinds do table.insert(lines, ("  %s: %d places, %d parts"):format(k, perKind[k].places, perKind[k].parts)) end
	local why = {}
	for k, v in counts.skipped do table.insert(why, ("%s %d"):format(k, v)) end
	table.sort(why)
	if #why > 0 then table.insert(lines, "  left out: " .. table.concat(why, ", ")) end
	table.insert(lines, ("  the last pass (%s): %d props settled again, %d fence panels laid again, %d buildings let down onto their yard; an earlier place's own ground kept: %d columns of a later yard's shoulder, %d inside a later yard"):format(
		state.rays or "a dry run: by the record", counts.resettled, counts.rebuilt, counts.lowered, counts.kept, counts.overlap))
	table.insert(lines, ("  ground over this region's decks: %d columns cut to the deck's plain"):format(counts.deckCut))
	table.insert(lines, "  stop signs: " .. tostring(state.signs))
	return table.concat(lines, "\n")
end

if mode == "dry" or mode == "apply" then
	local state = { phase = mode, done = 0, total = #W.Places, at = "", finished = false, err = nil, report = nil, signs = nil }
	_G.MX_RuralPlaces = state
	if mode == "apply" then
		C.waypoint("Before " .. C.label .. " places")
		local _, boxes = undo()
		for _, b in boxes do table.insert(boxesXZ, b) end
	end
	-- (the builder's own ground and its record of the columns it wrote, for a look from outside)
	state.ground, state.written = ground, written
	task.spawn(function()
		-- (the ground the undo just pasted back: rays see it only once Studio has rebuilt the terrain's collision, so
		-- the build waits a moment before it reads anything by a ray)
		if mode == "apply" then task.wait(1) end
		local ok, err = pcall(build, state)
		state.err = if ok then nil else tostring(err)
		state.report = report(state)
		if DRY then
			if BROOT then BROOT:Destroy() end
			if LROOT then LROOT:Destroy() end
		end
		state.finished = true
		if mode == "apply" then C.waypoint(C.label .. " places") end
	end)
	return mode .. " started: " .. #W.Places .. " places; poll _G.MX_RuralPlaces"
end

----------------------------------------------------------------------------------------
-- CHECK
----------------------------------------------------------------------------------------
local builds = map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild("Rural")
local land = map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("Rural")
assert(builds and land, "nothing built: run \"apply\" first")
local problems = {}
local function bad(fmt: string, ...)
	if #problems < 40 then table.insert(problems, string.format(fmt, ...)) end
end
local KNOWN = { Tree1 = true, Tree3 = true, Palm = true, Pine1 = true, Pine2 = true, Bench = true, StreetLamp = true, PierLamp = true, BeachUmbrella = true }
-- every prop crashable: a part tagged Breakable, or a part of a Model the breakables pass knows (by name), or of a pier /
-- the boost pads (structures, not props)
local propsN, notCrash = 0, 0
for _, d in land:GetDescendants() do
	if not d:IsA("BasePart") then continue end
	if d:FindFirstAncestor("Structure") or d:FindFirstAncestor("Boosts") then continue end
	propsN += 1
	local m = d:FindFirstAncestorOfClass("Model")
	local ok = CS:HasTag(d, "Breakable") or (m ~= nil and (KNOWN[m.Name] == true or CS:HasTag(m, "Breakable")))
	if not ok then
		notCrash += 1
		bad("not crashable: %s", d:GetFullName())
	end
end
-- every building a Model with its footprint; its foot on its yard: the LOWEST POINT OF ANY OF ITS PARTS (each part's own
-- turned box, so an upright cylinder's long axis counts as its height, never the model's box) no more than 0.3 over the
-- ground at any of nine points of its footprint (its corners, its sides' middles, its middle: no gap under any side)
-- and no more than 3 under it there (a yard that is not level under it)
local OVER, SUNK = 0.3, 0.6
local bN, floating, sunk = 0, 0, 0
for _, m in builds:GetChildren() do
	if not m:IsA("Model") then
		bad("not a Model under Map.MXBuildings.Rural: %s", m:GetFullName())
		continue
	end
	bN += 1
	local rect = m:GetAttribute("C2Rect")
	if not rect then bad("%s: no C2Rect", m.Name) end
	local parts = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			if not p.Anchored or p.CanTouch then bad("%s: %s not anchored or touchable", m.Name, p.Name) end
		end
	end
	local f = string.split(tostring(rect or ""), ",")
	local cx, cz, ux, uz, hw, hd = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
	local low = lowestOf(parts)
	if low and cx and cz and ux and uz and hw and hd then
		local gap, deep = -math.huge, -math.huge
		for _, a in { -1, 0, 1 } do
			for _, b in { -1, 0, 1 } do
				-- (u along the width, its turn across: the footprint's nine points)
				local x = cx + ux * a * hw - uz * b * hd
				local z = cz + uz * a * hw + ux * b * hd
				local g = ground(x, z)
				if g then
					gap = math.max(gap, (low :: Vector3).Y - g)
					deep = math.max(deep, g - (low :: Vector3).Y)
				end
			end
		end
		if gap > OVER then
			floating += 1
			bad("floating: building %s, its foot %.2f over the ground under its footprint", m.Name, gap)
		end
		if deep > 3 then
			sunk += 1
			bad("sunk: building %s, its foot %.2f under the ground under its footprint (the yard is not level under it)", m.Name, deep)
		end
	end
end
-- EVERY PROP ON THE GROUND UNDER ITS OWN SPOT (the coordinator's rule: no more than 0.3 over it, no more than 0.6 sunk),
-- every point of its foot against the ground under that point: a single part at its foot points (68's `footPoints`: a
-- block's lowest face's corners and middle, a standing cylinder's lower disc, a lying one's lowest line); a fence panel
-- along its whole bottom edge (every 1.5 studs); a lamp, an umbrella, a bench at their pole's / legs' foot points; a
-- tree by its trunk's lowest point, read at the tree's own spot (a trunk mesh's box holds its branches). Not judged: a
-- crate or log on another ("...Stacked"), a pier's rails and lamp (on the deck), the pier's structure, the boost pads.
local judged = 0
local function judge(what: string, ys: { number }, xs: { number }, zs: { number })
	local worstOver, worstSunk = -math.huge, -math.huge
	for k = 1, #ys do
		local g = ground(xs[k], zs[k])
		if g then
			worstOver = math.max(worstOver, ys[k] - g)
			worstSunk = math.max(worstSunk, g - ys[k])
		end
	end
	if worstOver == -math.huge then return end
	judged += 1
	if worstOver > OVER then
		floating += 1
		bad("floating: %s %.2f over the ground", what, worstOver)
	end
	if worstSunk > SUNK then
		sunk += 1
		bad("sunk: %s %.2f into the ground", what, worstSunk)
	end
end
local function judgePoints(what: string, pts: { Vector3 })
	local ys, xs, zs = {}, {}, {}
	for _, q in pts do
		table.insert(ys, q.Y)
		table.insert(xs, q.X)
		table.insert(zs, q.Z)
	end
	judge(what, ys, xs, zs)
end
local TREES = { Tree1 = true, Tree3 = true, Palm = true, Pine1 = true, Pine2 = true }
local FOOT = { StreetLamp = "Pole", BeachUmbrella = "UmbrellaPole", Bench = "Legs" }
for _, d in land:GetDescendants() do
	if d:FindFirstAncestor("Structure") or d:FindFirstAncestor("Boosts") then continue end
	if d:IsA("BasePart") and CS:HasTag(d, "Breakable") then
		if d.Name == "Rail" or string.find(d.Name, "Stacked$") then continue end
		if d.Name == "Fence" then
			local h = d.Size / 2
			local pts = {}
			local k = math.max(2, math.ceil(2 * h.Z / 1.5))
			for i = 0, k do
				table.insert(pts, d.CFrame:PointToWorldSpace(V3(0, -h.Y, -h.Z + 2 * h.Z * i / k)))
			end
			judgePoints(d:GetFullName(), pts)
		else
			judgePoints(d:GetFullName(), footPoints(d))
		end
	elseif d:IsA("Model") and FOOT[d.Name] then
		local pts = {}
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") and p.Name == FOOT[d.Name] then
				for _, q in footPoints(p) do table.insert(pts, q) end
			end
		end
		if #pts > 0 then judgePoints(d:GetFullName(), pts) end
	elseif d:IsA("Model") and TREES[d.Name] then
		local trunk = d:FindFirstChild("Trunk", true)
		local low = trunk and trunk:IsA("BasePart") and lowestOf({ trunk })
		if low then
			-- (read at the tree's own spot: its pivot, at the planting point before the breakables pass and at its Base
			-- after it)
			local at = d:GetPivot().Position
			judge(d:GetFullName(), { (low :: Vector3).Y }, { at.X }, { at.Z })
		end
	end
end
-- NOTHING STANDS IN ANOTHER THING (2026-11-23, the houses at full size): per place, no two buildings' footprints
-- (C2Rect) meet by more than 0.3, and no prop, fence panel, lamp, bench or tree trunk of the place stands more than
-- 0.3 inside a building's footprint
local overlaps = 0
do
	local byPlace = {}
	for _, m in builds:GetChildren() do
		local f = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
		local cx, cz, ux, uz, hw, hd = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
		local id = m:GetAttribute("Place")
		if cx and cz and ux and uz and hw and hd and id then
			byPlace[id] = byPlace[id] or {}
			table.insert(byPlace[id], { m = m, R = rect(V3(cx, 0, cz), V3(ux, 0, uz), hw, hd) })
		end
	end
	local function footRect(p: BasePart): any
		local cf, h = p.CFrame, p.Size / 2
		local axes = { { cf.RightVector, h.X }, { cf.UpVector, h.Y }, { cf.LookVector, h.Z } }
		table.sort(axes, function(x, y) return math.abs(x[1].Y) < math.abs(y[1].Y) end)
		return rect(cf.Position, axes[1][1], axes[1][2], axes[2][2])
	end
	for id, list in byPlace do
		for i = 1, #list do
			for j = i + 1, #list do
				if rectsMeet(list[i].R, list[j].R, -0.3) then
					overlaps += 1
					bad("overlap: buildings %s and %s", list[i].m.Name, list[j].m.Name)
				end
			end
		end
		local folder = land:FindFirstChild(id)
		for _, d in (if folder then folder:GetDescendants() else {}) do
			local R
			if d:IsA("BasePart") and (CS:HasTag(d, "Breakable") or d.Name == "Pole" or d.Name == "Legs") then
				R = footRect(d)
			elseif d:IsA("Model") and d:FindFirstChild("Trunk") then
				local at = d:GetPivot().Position
				R = rect(at, V3(1, 0, 0), 1, 1)
			end
			if not R then continue end
			for _, B in list do
				if rectsMeet(R, B.R, -0.3) then
					overlaps += 1
					bad("overlap: %s stands in building %s", d:GetFullName(), B.m.Name)
					break
				end
			end
		end
	end
end
-- nothing within 2 of a deck's edge (the region's own and every other road's), but the boost pads and the drives
local near = 0
local rop = OverlapParams.new()
rop.FilterType = Enum.RaycastFilterType.Include
rop.FilterDescendantsInstances = { builds, land }
for _, ch in W.Chains do
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		local len = (flat(b) - flat(a)).Magnitude
		local mid = (a + b) / 2
		for _, p in workspace:GetPartBoundsInBox(CFrame.lookAt(mid + V3(0, 6, 0), b + V3(0, 6, 0)), V3(2 * W.HALF + 4, 14, len), rop) do
			if p:FindFirstAncestor("Boosts") then continue end
			near += 1
			bad("%s stands within 2 of %s's deck", p:GetFullName(), ch.name)
		end
	end
end
-- the counts within 1,024 of W.Spots (what this region added: its folders, its decks)
local spots = {}
for _, s in W.Spots do table.insert(spots, { s[1], s[2], 0, 0 }) end
local function tally(root: Instance?)
	for _, d in (if root then root:GetDescendants() else {}) do
		local isPart, isLight = d:IsA("BasePart"), d:IsA("Light")
		if not (isPart or isLight) then continue end
		local host = if isPart then d else d.Parent
		if not (host and host:IsA("BasePart")) then continue end
		local pos = (host :: BasePart).Position
		for _, s in spots do
			if (pos.X - s[2].X) ^ 2 + (pos.Z - s[2].Z) ^ 2 <= 1024 * 1024 then
				if isPart then s[3] += 1 else s[4] += 1 end
			end
		end
	end
end
tally(builds)
tally(land)
tally(map.Roads:FindFirstChild(C.rootName))
local landRoot = map:FindFirstChild("MXLand")
tally(landRoot and landRoot:FindFirstChild("StopSignsRural"))
local lines = { ("CHECK: %d props (%d not crashable), %d buildings, %d props and models judged on the ground under them: %d floating (over %.1f), %d sunk (over %.1f); %d overlapping; %d within 2 of a deck; %d problems"):format(
	propsN, notCrash, bN, judged, floating, OVER, sunk, SUNK, overlaps, near, #problems) }
for _, s in spots do table.insert(lines, ("  within 1,024 of %s (%.0f, %.0f): %d parts, %d lights of this region"):format(s[1], s[2].X, s[2].Z, s[3], s[4])) end
for _, p in problems do table.insert(lines, "  " .. p) end
return table.concat(lines, "\n")
