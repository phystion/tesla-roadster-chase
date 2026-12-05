-- map-expansion/63_stops.lua: ROADSIDE STOPS BUILT INTO THE HIGHWAYS (the user, 2026-11-21: "fill the empty space
-- across the entire mapp too either sections with buildings on the sides, or other roads/sideroads, or other places
-- and activities where the players can go"). MADE BY tools/make_stops.py FROM 61_stuntbays.lua: edit that or the
-- tool, not this file. A STOP = a stunt bay's road work (the barrier opened, a paved apron beside the deck, tapers,
-- an outer barrier) 170 deep, with a row of the main area's small buildings and the towns' house along its far
-- side, fronts to the highway, and a ground boost on the way out. Never where a stunt bay stands; 1,000+ apart.
-- (below: 61_stuntbays.lua's own header)
-- STUNTS BUILT INTO THE HIGHWAYS (the user, 2026-11-21, of stunt pieces set down on open
-- ground: "you have some random loop randomly placed not incorporated in the road"; asked what first: "Road stunts
-- first"). A STUNT BAY = a stretch of a ground-level highway whose barrier on one side is opened, a paved apron beside
-- the deck there (level with it, tapering in and out, its own barrier round the outside), and on the apron, in the line
-- of travel: a ground boost pad, then a stunt of the game's own (Map.StuntPark: a kicker ramp and a landing, the Loop,
-- the HalfPipe, the WallRideTunnel; their Ramp / Stick / RideWall / NightLight tags come with the copy). A car on the
-- highway steers right onto the apron, takes the stunt and steers back on: nothing stands on the deck itself.
-- Only on straight stretches, clear of every other road, on level ground, 1,600+ apart on one road, never behind a
-- road block. The barrier pieces and lamps taken out are kept in ServerStorage.MXRemoved.StuntBays<tag> for "undo".
-- Written directly by the planning session under the user's deadline.
--   C.run("61_stuntbays.lua", mode)   mode "dry" | "apply" | "undo"; owns Map.MXLand.StuntBays<tag>. Region: _G.MX_REGION.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local map = C.map
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local CS = game:GetService("CollectionService")
local NAME = "Stops" .. tostring(W.tag)
local land = L.folder(map, "MXLand")
local roadsRoot = map.Roads:FindFirstChild(W.root)
assert(roadsRoot, "the region's roads do not stand")
local removedRoot = C.removed(NAME)
local function undo(): string
	local f = land:FindFirstChild(NAME)
	local back = 0
	for _, o in removedRoot:GetChildren() do
		local parent = roadsRoot:FindFirstChild(o:GetAttribute("MXChain") or "")
		if parent then
			o.Parent = parent
			back += 1
		end
	end
	local cut = 0
	for _, d in roadsRoot:GetDescendants() do
		if d:GetAttribute("MXStop") then
			d:Destroy()
			cut += 1
		end
	end
	if f then f:Destroy() end
	return ("%d barrier pieces and lamps back, %d trimmed copies gone"):format(back, cut)
end
if mode ~= "dry" then
	C.waypoint("Before MX roadside stops (" .. mode .. ")")
	local r = undo()
	if mode == "undo" then
		C.waypoint("MX roadside stops (undo)")
		return "undo: " .. r
	end
end
local SP = map:FindFirstChild("StuntPark")
assert(SP, "Map.StuntPark is not there")
local HALF = 33
local KINDS: any = {
	loop = { want = 2, len = 430, width = 200, model = SP:FindFirstChild("Loop") },
	pipe = { want = 2, len = 720, width = 124, model = SP:FindFirstChild("HalfPipe") },
	tunnel = { want = 2, len = 480, width = 90, model = SP:FindFirstChild("WallRideTunnel") },
	jump = { want = 8, len = 440, width = 56 },
}
local ORDER = { "stop" }
KINDS = { stop = { want = 18, len = 420, width = 170 } }
local TAPER, APART = 130, 1000
local ramps = SP:FindFirstChild("Ramps")
local kicker, landing
for _, d in (if ramps then ramps:GetChildren() else {}) do
	if d.Name == "Kicker" and (not kicker or d.Size.X > kicker.Size.X) then kicker = d end
	if d.Name == "MegaLanding" then landing = d end
end
local pad
local lb = map:FindFirstChild("LoopBoosts")
for _, d in (if lb then lb:GetDescendants() else {}) do
	if d:IsA("BasePart") and d.Name == "BoostPad" then pad = d break end
end
local terr = RaycastParams.new()
terr.FilterType = Enum.RaycastFilterType.Include
terr.FilterDescendantsInstances = { workspace.Terrain }
terr.IgnoreWater = true
local function ground(x: number, z: number): number
	local hit = workspace:Raycast(V3(x, 700, z), V3(0, -1400, 0), terr)
	return if hit then hit.Position.Y else -99
end
-- the road blocks: nothing beyond them
local blocks = {}
local rb = land:FindFirstChild("RoadBlocks")
for _, b in (if rb then rb:GetChildren() else {}) do table.insert(blocks, b.Position) end
local function closed(x: number, z: number): boolean
	for _, b in blocks do
		if b.X < 0 and x < b.X + 200 then return true end
		if b.X > 0 and x > b.X - 200 and math.abs(z - b.Z) < 900 then return true end
	end
	return false
end
-- THE PLAN: straight stretches of the open ground-level highways, a bay on the right of one direction of travel
local plan, notes, perKind = {}, {}, {}
local takenAt = {}
-- (the stunt bays that stand: no stop within 800 of one)
local baysF = land:FindFirstChild("StuntBays" .. tostring(W.tag))
local bayAt = {}
for _, b in (if baysF then baysF:GetChildren() else {}) do
	local a = b:FindFirstChild("Apron")
	if a then table.insert(bayAt, a.Position) end
end
local rng = Random.new(6101)
local stretches = {}
for _, ch in W.Chains do
	local folder = roadsRoot:FindFirstChild(ch.name)
	if ch.kind == "highway" and not ch.raised and not ch.district and folder and not string.find(ch.name, "Stub") then
		local i = 1
		while i < #ch.pts do
			local a = ch.pts[i]
			local d0 = (V3(ch.pts[i + 1].X, 0, ch.pts[i + 1].Z) - V3(a.X, 0, a.Z)).Unit
			local j = i + 1
			while j < #ch.pts do
				local d1 = (V3(ch.pts[j + 1].X, 0, ch.pts[j + 1].Z) - V3(ch.pts[j].X, 0, ch.pts[j].Z)).Unit
				if d1:Dot(d0) < 0.99999 or math.abs(ch.pts[j + 1].Y - ch.pts[j].Y) > 0.01 then break end
				j += 1
			end
			local b = ch.pts[j]
			local len = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
			if len >= 900 and math.abs(b.Y - a.Y) < 0.01 then table.insert(stretches, { ch = ch, folder = folder, a = a, dir = d0, len = len }) end
			i = j
		end
	end
end
local function tryBay(kind: string, st: any, s0: number, sgn: number): any?
	local K = KINDS[kind]
	local td = st.dir * sgn
	local right = V3(-st.dir.Z, 0, st.dir.X) * sgn
	-- (the bay runs from q0 along its direction of travel)
	local q0 = V3(st.a.X, st.a.Y, st.a.Z) + st.dir * (if sgn > 0 then s0 else s0 + K.len)
	local mid = q0 + td * (K.len / 2) + right * (HALF + K.width / 2)
	if closed(mid.X, mid.Z) or W.sdf(mid.X, mid.Z) > -(K.width + 160) then return nil end
	for _, t in takenAt do
		if (t - mid).Magnitude < APART then return nil end
	end
	for _, t in bayAt do
		if (V3(t.X, 0, t.Z) - V3(mid.X, 0, mid.Z)).Magnitude < 800 then return nil end
	end
	local deckTop = st.a.Y + W.TOP
	local lo, hi = math.huge, -math.huge
	for i = -2, 2 do
		for j = 0, 2 do
			local p = q0 + td * (K.len / 2 + i * (K.len / 2 + TAPER) / 2) + right * (HALF + 4 + j * (K.width + 6) / 2)
			local g = ground(p.X, p.Z)
			lo, hi = math.min(lo, g), math.max(hi, g)
		end
	end
	if hi - lo > 14 or hi > deckTop + 12 or lo < deckTop - 9 then return nil end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { workspace.Terrain, st.folder }
	for _, f in land:GetChildren() do
		if string.find(f.Name, "^Roadside") then table.insert(skip, f) end
	end
	op.FilterDescendantsInstances = skip
	local boxCF = CFrame.lookAt(V3(mid.X, deckTop + 60, mid.Z) + right * 8, V3(mid.X, deckTop + 60, mid.Z) + right * 8 + td)
	if #workspace:GetPartBoundsInBox(boxCF, V3(K.width + 24, 240, K.len + 2 * TAPER + 60), op) > 0 then return nil end
	return { kind = kind, K = K, st = st, q0 = q0, td = td, right = right, mid = mid, deckTop = deckTop, sgn = sgn }
end
for _, kind in ORDER do
	perKind[kind] = 0
	local K = KINDS[kind]
	if true then
		for try = 1, 500 do
			if perKind[kind] >= K.want or #stretches == 0 then break end
			local st = stretches[rng:NextInteger(1, #stretches)]
			local room = st.len - K.len - 2 * (TAPER + 60)
			if room > 0 then
				local bay = tryBay(kind, st, TAPER + 60 + rng:NextNumber(0, room), if rng:NextNumber() < 0.5 then 1 else -1)
				if bay then
					table.insert(plan, bay)
					table.insert(takenAt, bay.mid)
					perKind[kind] += 1
					table.insert(notes, ("%s bay on the %s at (%.0f, %.0f), heading (%.2f, %.2f)"):format(kind, st.ch.name, bay.mid.X, bay.mid.Z, bay.td.X, bay.td.Z))
				end
			end
		end
	end
end
local head = ("%s: %d stops on %d straight stretches" .. string.char(10) .. "  %s"):format(NAME, #plan, #stretches, table.concat(notes, string.char(10) .. "  "))
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end

-- BUILDING
local folder = L.folder(land, NAME)
local DECK = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(82, 82, 84), Anchored = true, CanTouch = false, CastShadow = false,
	TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
local WALL = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(181, 181, 185), Anchored = true, CanTouch = false, CastShadow = false,
	TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
local function part(props: any, name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	for k, v in props do (p :: any)[k] = v end
	p.Name, p.Size, p.CFrame = name, size, cf
	p:SetAttribute("MX", true)
	p.Parent = parent
	return p
end
-- a model's foot against the ground it stands on in the stunt park
local function footGap(m: Instance, cf: CFrame, size: Vector3): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { m }
	local hit = workspace:Raycast(cf.Position + V3(size.X / 2 + 6, 40, 0), V3(0, -300, 0), rp)
	local g = if hit then hit.Position.Y else cf.Position.Y - size.Y / 2
	return (cf.Position.Y - size.Y / 2) - g
end
local stats = { barriers = 0, lamps = 0, parts = 0, trees = 0 }
for n, bay in plan do
	local K, q0, td, right, top = bay.K, bay.q0, bay.td, bay.right, bay.deckTop
	local f = L.folder(folder, ("%s_%02d"):format(bay.kind, n))
	local function at(s: number, t: number, y: number): Vector3
		return V3(q0.X, y, q0.Z) + td * s + right * t
	end
	local function face(p: Vector3): CFrame
		return CFrame.lookAt(p, p + td)
	end
	-- 1. the highway's barrier opened from the taper's start to its end; lamps on the apron go
	local s0, s1 = -TAPER, K.len + TAPER
	for _, d in bay.st.folder:GetChildren() do
		local pos = if d:IsA("BasePart") then d.Position elseif d:IsA("Model") then d:GetPivot().Position else nil
		if pos then
			local rel = V3(pos.X - q0.X, 0, pos.Z - q0.Z)
			local s, t = rel:Dot(td), rel:Dot(right)
			if d:IsA("BasePart") and d.Name == "Barrier" and t > HALF - 2 and t < HALF + 4 then
				local half = d.Size.Z / 2
				local a, b = s - half, s + half
				if b > s0 and a < s1 then
					for _, keep in { { a, math.min(b, s0) }, { math.max(a, s1), b } } do
						if keep[2] - keep[1] > 1 then
							local c = d:Clone()
							c.Size = V3(d.Size.X, d.Size.Y, keep[2] - keep[1])
							c.CFrame = d.CFrame + td * ((keep[1] + keep[2]) / 2 - s)
							c:SetAttribute("MXStop", true)
							c.Parent = d.Parent
						end
					end
					d:SetAttribute("MXChain", bay.st.ch.name)
					d.Parent = removedRoot
					stats.barriers += 1
				end
			elseif d:IsA("Model") and t > HALF - 2 and t < HALF + K.width + 8 and s > s0 - 10 and s < s1 + 10 then
				d:SetAttribute("MXChain", bay.st.ch.name)
				d.Parent = removedRoot
				stats.lamps += 1
			end
		end
	end
	-- (the ground under the stop levelled: filled to 7 under the deck's top and cleared from 6 under it up (smooth terrain swells over a slab otherwise); not recorded
	-- for undo: the mainland's 20_terrain reshape lays its own ground again)
	do
		local c = at(K.len / 2, HALF + K.width / 2 + 6, 0)
		local size = V3(K.width + 16, 0, K.len + 2 * TAPER + 16)
		local T = workspace.Terrain
		T:FillBlock(CFrame.lookAt(V3(c.X, top - 15, c.Z), V3(c.X, top - 15, c.Z) + td), V3(size.X, 16, size.Z), Enum.Material.Ground)
		T:FillBlock(CFrame.lookAt(V3(c.X, top + 17, c.Z), V3(c.X, top + 17, c.Z) + td), V3(size.X, 46, size.Z), Enum.Material.Air)
	end
	-- 2. the apron: a slab beside the deck, and its two tapers in steps; its outer barrier
	local y = top - 1 - 0.03
	part(DECK, "Apron", V3(K.width + 1, 2, K.len), face(at(K.len / 2, HALF + K.width / 2 - 0.5, y)), f)
	local STEPS = 5
	for k = 1, STEPS do
		local w = K.width * (STEPS - k + 0.5) / STEPS
		local l = TAPER / STEPS
		part(DECK, "Apron", V3(w + 1, 2, l + 0.02), face(at(-(k - 0.5) * l, HALF + w / 2 - 0.5, y - 0.01 * (k % 2))), f)
		part(DECK, "Apron", V3(w + 1, 2, l + 0.02), face(at(K.len + (k - 0.5) * l, HALF + w / 2 - 0.5, y - 0.01 * (k % 2))), f)
	end
	part(WALL, "Barrier", V3(2, 4, K.len), face(at(K.len / 2, HALF + K.width + 1, top + 1.1)), f)
	local diag = math.sqrt(TAPER ^ 2 + K.width ^ 2)
	for _, e in { { -TAPER / 2, 1 }, { K.len + TAPER / 2, -1 } } do
		local c = at(e[1], HALF + K.width / 2 + 1, top + 1.1)
		local along = (td * TAPER * e[2] + right * K.width).Unit
		part(WALL, "Barrier", V3(2, 4, diag), CFrame.lookAt(c, c + along), f)
	end
	-- 3. the ground boost, then the stunt, in the apron's middle line
	local lane = HALF + K.width / 2
	-- a ground boost on the way out, in the lane nearest the highway
	if pad then
		local c = pad:Clone()
		local p = at(K.len - 30, HALF + 16, top + c.Size.Y / 2 + 0.02)
		c.CFrame = face(p)
		c.Anchored = true
		c:SetAttribute("MX", true)
		c.Parent = f
	end
	-- the row of buildings along the far side, fronts to the highway
	local BL = game:GetService("ServerStorage").MapProps.Buildings
	local kitF = game:GetService("ServerStorage"):FindFirstChild("MXKit")
	local house = kitF and kitF:FindFirstChild("House")
	local WALLS = { Color3.fromRGB(196, 120, 96), Color3.fromRGB(214, 190, 150), Color3.fromRGB(160, 128, 104), Color3.fromRGB(226, 214, 196), Color3.fromRGB(150, 160, 150), Color3.fromRGB(120, 150, 170) }
	local PACK = { "building_01", "building_02", "building_03", "building_07", "building_09", "building_12" }
	local s = 24
	local front = -right
	while s < K.len - 70 do
		local useHouse = house ~= nil and rng:NextNumber() < 0.3
		local proto = if useHouse then house else BL.Pack[PACK[rng:NextInteger(1, #PACK)]]
		local sc = if useHouse then 0.8 else rng:NextNumber(0.3, 0.4)
		local _, bs = proto:GetBoundingBox()
		local w = (proto:GetAttribute("Width") or bs.X) * sc
		local dd = (proto:GetAttribute("Depth") or bs.Z) * sc
		if s + w > K.len - 20 or dd > K.width - 60 then
			s += 30
			continue
		end
		local base = at(s + w / 2, HALF + K.width - 6 - dd / 2, top)
		local m
		if useHouse then
			m = proto:Clone()
			m:ScaleTo(sc)
			m:PivotTo(CFrame.lookAt(base, base + front))
			m.Parent = f
			local siding = m:FindFirstChild("Color")
			local col = WALLS[rng:NextInteger(1, #WALLS)]
			for _, q in (if siding then siding:GetDescendants() else {}) do
				if q:IsA("BasePart") then q.Color = col end
			end
		else
			m = L.realBuilding(proto, base, front, sc, f, rng, 0.1)
			local col = WALLS[rng:NextInteger(1, #WALLS)]
			for _, q in m:GetDescendants() do
				if q:IsA("BasePart") and string.find(string.lower(q.Name), "wall", 1, true) then q.Color = col end
			end
		end
		-- (no ride faces are measured for these: a low shop is a wall, not a ride)
		CS:RemoveTag(m, "RideWall")
		m:SetAttribute("MX", true)
		s += w + rng:NextNumber(10, 26)
	end
	stats.parts += C.count(f)
	-- 4. roadside trees on the apron go
	for _, rf in land:GetChildren() do
		if string.find(rf.Name, "^Roadside") then
			for _, t in rf:GetChildren() do
				local q = t:GetPivot().Position
				local rel = V3(q.X - q0.X, 0, q.Z - q0.Z)
				local s, tt = rel:Dot(td), rel:Dot(right)
				if s > s0 - 12 and s < s1 + 12 and tt > 0 and tt < HALF + K.width + 16 then
					t:Destroy()
					stats.trees += 1
				end
			end
		end
	end
end
C.waypoint("MX roadside stops " .. NAME)
return ("%s\nbuilt: %d parts; %d barrier pieces opened, %d lamps and %d roadside trees made way"):format(head, stats.parts, stats.barriers, stats.lamps, stats.trees)
