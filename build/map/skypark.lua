-- build/map/skypark.lua (stunt park 2, 2026-11-07): the SKY PARK, a second stunt park on the bare grass north of
-- Uptown, between the UptownNorth boulevard (z -760) and the ring highway's north side. User, play-testing the live
-- place beside the StuntPark's kickers at (1017.6, 2.4, 370.8), ~02:41Z: "add a place on the map thats empty and put
-- jumps and half pipes like where im at now -> also add rings in the air players can fly though for a bonus", then
-- "Same with when going through rings" (BOOST and FLY refill to full: RingService -> VehicleService:refillJets).
--
-- Site: x 486..1216, z -1024..-808 (730 x 216), flat grass (terrain -0.2), nothing on it (no part, tree or prop;
-- checked 2026-11-07). Entered from UptownNorth anywhere along it, straight on from Grand Avenue (x 900) and
-- UptownAve1 (x 640) across their junctions (no kerb there).
-- Pieces, built with stunts.lua's own recipes so the car treats them exactly as the StuntPark's:
--   Plaza          one concrete slab, top 0.2 (the StuntPark plaza's material, variant and colour)
--   HalfPipeA / B  the StuntPark half pipe's cross-section (floor 40, walls radius 30 in 9 bands curling to a
--                  135-degree lip, coping, lip caps, backings), running along x at z -968: A x 600..840, B x
--                  940..1140. HalfPipeFloor / HalfPipeWall tagged Stick (AChassis/Arcade's wall guide goes by those
--                  names); the Backing parts tagged RideWall with RideFaces (ridewalls.lua's analysis), like the
--                  StuntPark's; HALF PIPE gates both ways (Reward 80 x GateScale, Window 8, the StuntPark's) in
--                  Map.StuntGates.SkyPipeA / SkyPipeA2 / SkyPipeB / SkyPipeB2 (folder attribute SkyPark)
--   Ramps          a jump line along z -861, east: Kicker x 600..632 and x 760..792 (0 -> 9, 30 wide), MegaRamp
--                  x 950..1010 (0 -> 22, 44 wide), MegaLanding x 1080..1160 (16 -> 0): tagged Ramp, a RampBlock
--                  under each high end, a red lip strip (the StuntPark's kicker recipe, along x)
--   Rings          10 air rings, Models tagged StuntRing (attribute Radius 14; pivot = the centre, LookVector
--                  through it), 12 lens segments each (no collision, no queries, no shadow): a loop over the park,
--                  east over the jump line, round the east end, west along the half pipes' axis inside them, round
--                  the west end. RingService (server) checks the passes, pays them and refills the jets.
-- No lights, trees or other decoration (user rule). The lip caps are 0.04 proud of the backings and 0.08 longer (the
-- fix overlaps.lua made on the StuntPark's); ring segments alternate 0.08 in depth (no shared faces at the joints).
-- Owns Map.SkyPark and Map.StuntGates.SkyPipe*; changes nothing else in the world.
-- Run in EDIT mode in the main place (PlaceId 122379697375766) through execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/map/skypark.lua", true))()("dry")
-- modes: "dry" (default: builds the park out of the world, checks it and the site, changes nothing), "apply"
-- (build / rebuild, between two ChangeHistoryService waypoints), "undo" (delete everything it owns, between two
-- waypoints), "check" (the checks on the built park, changes nothing).
-- After a full map rebuild: run it after stunts.lua, before ridewalls.lua (ridewalls.lua tags these backings too).

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BASE = "http://127.0.0.1:58761/"
local L = loadstring(HttpService:GetAsync(BASE .. "build/map/lib.lua", true))()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local UP = Vector3.yAxis

local PLACE_ID = 122379697375766
local NAME = "SkyPark"
local GATE_PREFIX = "SkyPipe"
local RING_TAG = "StuntRing"
local ORANGE = Color3.fromRGB(255, 140, 40) -- the StuntPark's trim orange

local TOP = 0.4 -- RoadNetwork.ROAD_TOP (stunts.lua's TOP)
local SITE = { x0 = 486, x1 = 1216, z0 = -1024, z1 = -808 }
local PIPE = { z = -968, FLOOR = 40, R = 30, BANDS = 9, LIP = math.rad(135) }
local PIPES = { { key = "A", x0 = 600, x1 = 840 }, { key = "B", x0 = 940, x1 = 1140 } }
local LINE_Z = -861
local KICKERS = { { 600, 632 }, { 760, 792 } } -- x of the low and the high end, 0 -> 9, 30 wide
local MEGA = { 950, 1010 } -- 0 -> 22, 44 wide
local LANDING = { 1080, 1160 } -- 16 -> 0, 44 wide
local RING_R = 14 -- inner radius (RingService adds ChaseConfig.Rewards.Ring.Margin)
local RING_TUBE = 2
local RING_SEGMENTS = 12
local EAST, WEST, NORTH, SOUTH = V3(1, 0, 0), V3(-1, 0, 0), V3(0, 0, -1), V3(0, 0, 1)
-- the loop, in flying order: { centre, through, what is under it }
local RINGS = {
	{ V3(656, 25, LINE_Z), EAST, "plaza" }, -- just past the first kicker's lip: a plain jump goes through it
	{ V3(816, 25, LINE_Z), EAST, "plaza" }, -- past the second kicker
	{ V3(1045, 31, LINE_Z), EAST, "plaza" }, -- over the mega ramp's gap (the jump's top)
	{ V3(1195, 34, -915), NORTH, "plaza" }, -- the east turn
	{ V3(1085, 42, PIPE.z), WEST, "pipe" }, -- inside half pipe B, on its axis
	{ V3(990, 42, PIPE.z), WEST, "pipe" },
	{ V3(890, 38, PIPE.z), WEST, "plaza" }, -- between the two half pipes
	{ V3(790, 42, PIPE.z), WEST, "pipe" }, -- inside half pipe A
	{ V3(655, 42, PIPE.z), WEST, "pipe" },
	{ V3(530, 34, -915), SOUTH, "plaza" }, -- the west turn
}

local out: { string } = {}
local function say(s: string)
	table.insert(out, s)
end
local function f1(v: number): string
	return string.format("%.1f", v)
end

local STICK = { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(150, 146, 142), Tags = { "Stick" } }
local function stick(extra: { [string]: any }): { [string]: any }
	local p = table.clone(STICK)
	for k, v in extra do
		p[k] = v
	end
	return p
end

---------------------------------------------------------------------------------------------------------------------
-- the pieces (built into `park` and `gates`; both may be outside the world)
---------------------------------------------------------------------------------------------------------------------
local function halfPipe(parent: Instance, name: string, XA: number, XB: number, ZC: number): Model
	local f = Instance.new("Model")
	f.Name = name
	f.Parent = parent
	local FLOOR, R, BANDS, LIP = PIPE.FLOOR, PIPE.R, PIPE.BANDS, PIPE.LIP
	local LEN, XM = XB - XA, (XA + XB) / 2
	-- the run's two cut ends: each piece stops a different hair past XA / XB (floor 0.04, even wall bands 0, odd
	-- 0.08, backing 0.04, lip cap 0.08, coping 0.12), so no two touching end faces share a plane (the StuntPark's do:
	-- overlaps.lua left them); along the run only, so the riding surface is the StuntPark's to the stud
	L.beam(V3(XA - 0.04, TOP, ZC), V3(XB + 0.04, TOP, ZC), FLOOR + 0.6, 1.5, UP, stick({ Name = "HalfPipeFloor", Parent = f, Color = Color3.fromRGB(56, 60, 70), Material = MAT.Asphalt, MaterialVariant = L.MV.Road }), 0)
	for _, s in { -1, 1 } do
		local cz = ZC + s * FLOOR / 2
		local function pt(th: number, x: number): Vector3
			return V3(x, TOP + R - R * math.cos(th), cz + s * R * math.sin(th))
		end
		for k = 0, BANDS - 1 do
			local t0, t1 = LIP * k / BANDS, LIP * (k + 1) / BANDS
			local tm = (t0 + t1) / 2
			local e = if k % 2 == 1 then 0.08 else 0
			local mid0, mid1 = (pt(t0, XA - e) + pt(t1, XA - e)) / 2, (pt(t0, XB + e) + pt(t1, XB + e)) / 2
			local inward = V3(0, math.cos(tm), -s * math.sin(tm))
			local w = (pt(t1, XA) - pt(t0, XA)).Magnitude + 0.5
			L.beam(mid0, mid1, w, 1.5, inward, stick({ Name = "HalfPipeWall", Parent = f }), 0)
		end
		local lip, side = pt(LIP, XM), pt(math.pi / 2, XM)
		L.lens({ Name = "Coping", Size = V3(LEN + 0.24, 1, 1), CFrame = CF(XM, lip.Y + 0.8, lip.Z), Color = if s > 0 then ORANGE else C.LampCool, Parent = f })
		L.part({ Name = "Backing", Size = V3(LEN + 0.08, lip.Y + 2, 3), CFrame = CF(XM, (lip.Y + 2) / 2, side.Z + s * 2.5), Material = MAT.Concrete, Color = C.Concrete, Parent = f })
		local capW = s * (side.Z - lip.Z) + 4
		L.part({
			Name = "LipCap", Size = V3(LEN + 0.16, 2, capW + 0.04), CFrame = CF(XM, lip.Y + 2, (side.Z + lip.Z) / 2 + s * 2.02),
			Material = MAT.Concrete, Color = C.Concrete, Parent = f,
		})
	end
	return f
end

-- stunts.lua's kicker along x: a tilted plank slab (tag Ramp) from (x0, TOP + h0) to (x1, TOP + h1), a support block
-- under the high end, a red strip at the lip (0.04 over the surface: no shared face)
local function kicker(parent: Instance, x0: number, x1: number, width: number, h0: number, h1: number, name: string)
	local a, b = V3(x0, TOP + h0, LINE_Z), V3(x1, TOP + h1, LINE_Z)
	local dir = L.flat(b - a).Unit
	local right = dir:Cross(UP)
	local up = right:Cross((b - a).Unit).Unit
	L.beam(a, b, width, 2, up, { Name = name, Material = MAT.WoodPlanks, MaterialVariant = L.MV.Planks, Color = Color3.fromRGB(140, 110, 86), Parent = parent, Tags = { "Ramp" } }, 0)
	local hi = if h1 > h0 then b else a
	local lo = if h1 > h0 then a else b
	-- (no RampBlock under the high end since 2026-11-07, as in stunts.lua: its flat top stuck 0.25-0.76 up through the ramp; user: "remove
	-- this part on the ramp and any other ramp with it")
	L.beam(hi + up * 0.14, hi + up * 0.14 + (lo - hi).Unit * 1.2, width, 0.1, up, { Name = "Lip", Material = MAT.SmoothPlastic, Color = C.Red, Parent = parent, CanCollide = false, CanQuery = false, CastShadow = false }, 0)
end

local function ring(parent: Instance, name: string, centre: Vector3, through: Vector3): Model
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.lookAt(centre, centre + through.Unit)
	local rc = RING_R + RING_TUBE / 2
	local segLen = 2 * rc * math.tan(math.pi / RING_SEGMENTS) + 0.04
	for k = 0, RING_SEGMENTS - 1 do
		local a = (k + 0.5) / RING_SEGMENTS * 2 * math.pi
		L.lens({
			Name = "Ring", Size = V3(segLen, RING_TUBE, RING_TUBE * 1.25 + (if k % 2 == 1 then 0.08 else 0)),
			CFrame = cf * CFrame.new(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = if k % 2 == 0 then ORANGE else C.LampCool, Parent = m,
		})
	end
	m.WorldPivot = cf
	m:SetAttribute("Radius", RING_R)
	CollectionService:AddTag(m, RING_TAG)
	m.Parent = parent
	return m
end

local function gate(gates: Instance, folder: string, stunt: string, order: number, cf: CFrame, size: Vector3)
	local f = gates:FindFirstChild(folder)
	if not f then
		f = Instance.new("Folder")
		f.Name = folder
		f:SetAttribute("SkyPark", true)
		f.Parent = gates
	end
	local g = L.zone({ Name = "Gate" .. order, Size = size, CFrame = cf, Parent = f, CanTouch = true, Tags = { "StuntGate" } })
	g:SetAttribute("Stunt", stunt)
	g:SetAttribute("Order", order)
	g:SetAttribute("Reward", 80)
	g:SetAttribute("Window", 8)
end

local function build(park: Instance, gates: Instance)
	L.part({
		Name = "Plaza", Size = V3(SITE.x1 - SITE.x0, 1, SITE.z1 - SITE.z0), CFrame = CF((SITE.x0 + SITE.x1) / 2, 0.2 - 0.5, (SITE.z0 + SITE.z1) / 2),
		Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = Color3.fromRGB(132, 128, 122), CastShadow = false, Parent = park,
	})
	local across = PIPE.FLOOR + 2 * PIPE.R + 4
	for _, p in PIPES do
		halfPipe(park, "HalfPipe" .. p.key, p.x0, p.x1, PIPE.z)
		local len = p.x1 - p.x0
		local list = {
			{ CF(p.x0 + 12, 15, PIPE.z), V3(8, 30, across) },
			{ CF((p.x0 + p.x1) / 2, TOP + 26, PIPE.z), V3(math.floor(220 * len / 600 + 0.5), 16, across) },
			{ CF(p.x1 - 12, 15, PIPE.z), V3(8, 30, across) },
		}
		for i, g in list do
			gate(gates, GATE_PREFIX .. p.key, "HalfPipe", i, g[1], g[2])
			gate(gates, GATE_PREFIX .. p.key .. "2", "HalfPipe2", #list - i + 1, g[1], g[2])
		end
	end
	local ramps = Instance.new("Model")
	ramps.Name = "Ramps"
	ramps.Parent = park
	for _, k in KICKERS do
		kicker(ramps, k[1], k[2], 30, 0, 9, "Kicker")
	end
	kicker(ramps, MEGA[1], MEGA[2], 44, 0, 22, "MegaRamp")
	kicker(ramps, LANDING[1], LANDING[2], 44, 16, 0, "MegaLanding")
	local rings = Instance.new("Folder")
	rings.Name = "Rings"
	rings.Parent = park
	for i, r in RINGS do
		ring(rings, string.format("Ring%02d", i), r[1], r[2])
	end
	L.sanitize(park)
end

---------------------------------------------------------------------------------------------------------------------
-- finding what is built
---------------------------------------------------------------------------------------------------------------------
local function map(): Instance
	return assert(workspace:FindFirstChild("Map"), "no workspace.Map")
end
local function ownGates(): { Instance }
	local list = {}
	local sg = map():FindFirstChild("StuntGates")
	if sg then
		for _, c in sg:GetChildren() do
			if c:GetAttribute("SkyPark") == true or string.match(c.Name, "^" .. GATE_PREFIX .. "[AB]2?$") then
				table.insert(list, c)
			end
		end
	end
	return list
end
local function partsOf(root: Instance): { BasePart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- checks
---------------------------------------------------------------------------------------------------------------------
-- faces of two parts lying in one plane, facing the same way, overlapping (z-fighting); facing each other = hidden
local function faces(p: BasePart): { any }
	local cf, s = p.CFrame, p.Size
	local ax = { cf.RightVector, cf.UpVector, cf.LookVector }
	local half = { s.X / 2, s.Y / 2, s.Z / 2 }
	local list = {}
	for i = 1, 3 do
		local j, k = i % 3 + 1, (i + 1) % 3 + 1
		for _, sg in { -1, 1 } do
			table.insert(list, { n = ax[i] * sg, c = cf.Position + ax[i] * (sg * half[i]), u = ax[j], v = ax[k], hu = half[j], hv = half[k] })
		end
	end
	return list
end
local function rectsOverlap(a: any, b: any): boolean
	-- both in one plane: separating-axis test on a.u, a.v, b.u, b.v
	local d = b.c - a.c
	for _, axis in { a.u, a.v, b.u, b.v } do
		local ra = math.abs(a.u:Dot(axis)) * a.hu + math.abs(a.v:Dot(axis)) * a.hv
		local rb = math.abs(b.u:Dot(axis)) * b.hu + math.abs(b.v:Dot(axis)) * b.hv
		if math.abs(d:Dot(axis)) >= ra + rb - 0.02 then
			return false
		end
	end
	return true
end
local function coplanar(parts: { BasePart }): { string }
	local rows = {}
	local fs, rad = {}, {}
	for i, p in parts do
		fs[i] = faces(p)
		rad[i] = p.Size.Magnitude / 2
	end
	for i = 1, #parts do
		for j = i + 1, #parts do
			local a, b = parts[i], parts[j]
			if a.Transparency < 1 and b.Transparency < 1 and (a.Position - b.Position).Magnitude < rad[i] + rad[j] then
				for _, fa in fs[i] do
					for _, fb in fs[j] do
						if fa.n:Dot(fb.n) > 0.999 and math.abs((fb.c - fa.c):Dot(fa.n)) < 0.02 and rectsOverlap(fa, fb) then
							table.insert(rows, string.format("%s / %s at (%s, %s, %s)", a:GetFullName(), b:GetFullName(), f1(fa.c.X), f1(fa.c.Y), f1(fa.c.Z)))
						end
					end
				end
			end
		end
	end
	return rows
end

-- existing map parts (not ours) inside a box
local function others(cf: CFrame, size: Vector3, collideOnly: boolean, allow: ((BasePart) -> boolean)?): { string }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { workspace }
	local rows, seen = {}, {}
	for _, p in workspace:GetPartBoundsInBox(cf, size, op) do
		local mine = p:FindFirstAncestor(NAME) ~= nil or (p.Parent and p.Parent:GetAttribute("SkyPark") == true)
		local counts = if collideOnly then p.CanCollide else (p.CanCollide or p.Transparency < 1)
		if not mine and counts and not (allow and allow(p)) then
			local key = p:GetFullName()
			if not seen[key] then
				seen[key] = true
				table.insert(rows, string.format("%s (%s, %s, %s)", key, f1(p.Position.X), f1(p.Position.Y), f1(p.Position.Z)))
			end
		end
	end
	table.sort(rows)
	return rows
end
local function list(label: string, rows: { string })
	if #rows == 0 then
		say("  " .. label .. ": clear")
	else
		say(string.format("  %s: %d: %s", label, #rows, table.concat(rows, "; ", 1, math.min(#rows, 8))))
	end
end

-- the plaza rectangle's distance to a point (flat)
local function rectDist(x: number, z: number): number
	local dx = math.max(SITE.x0 - x, 0, x - SITE.x1)
	local dz = math.max(SITE.z0 - z, 0, z - SITE.z1)
	return math.sqrt(dx * dx + dz * dz)
end
-- the plaza rectangle's distance to a segment (flat; sampled every 4 studs, fine for these lengths)
local function segDist(a: Vector3, b: Vector3): number
	local n = math.max(1, math.ceil((b - a).Magnitude / 4))
	local best = math.huge
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		best = math.min(best, rectDist(p.X, p.Z))
	end
	return best
end

local function clearances()
	say("clearances (flat, from the plaza x " .. SITE.x0 .. ".." .. SITE.x1 .. ", z " .. SITE.z0 .. ".." .. SITE.z1 .. "):")
	-- roads: the surface edge (centre line distance - half width)
	local RN = L.roads()
	local roads = {}
	for _, e in RN.Edges do
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		local d = segDist(a, b) - e.width / 2
		table.insert(roads, { d, string.format("%s %s-%s %s", tostring(e.road or e.kind), e.a, e.b, f1(d)) })
	end
	table.sort(roads, function(p, q)
		return p[1] < q[1]
	end)
	say(string.format("  roads (surface edge): nearest %s; %s; %s%s", roads[1][2], roads[2][2], roads[3][2], if roads[1][1] < 0 then "  ROAD INSIDE THE PLAZA" else ""))
	-- race routes (ground tracks' lines) and every track's checkpoints / features
	local okR, RP = pcall(function()
		return loadstring(HttpService:GetAsync(BASE .. "src/Shared/Race/RoutePaths.lua", true))()
	end)
	if okR and type(RP) == "table" then
		local rows = {}
		for id, r in RP do
			local best = math.huge
			for i = 1, #r.pts - 1 do
				best = math.min(best, segDist(r.pts[i], r.pts[i + 1]))
			end
			if r.closed then
				best = math.min(best, segDist(r.pts[#r.pts], r.pts[1]))
			end
			table.insert(rows, { best, id .. " " .. f1(best) })
		end
		table.sort(rows, function(p, q)
			return p[1] < q[1]
		end)
		local s = {}
		for i = 1, math.min(3, #rows) do
			table.insert(s, rows[i][2])
		end
		say("  race route lines (centre): nearest " .. table.concat(s, "; "))
	else
		say("  race route lines: NOT READ (" .. tostring(RP) .. ")")
	end
	local okT, err = pcall(function()
		local TK = require(ReplicatedStorage.Shared.Race.TrackKit)
		local RT = require(ReplicatedStorage.Shared.Race.RaceTracks)
		local best, what, skyLow = math.huge, "?", math.huge
		for id, tr in RT.all() do
			local R = TK.resolve(tr)
			if R.kind == "Sky" then
				skyLow = math.min(skyLow, R.bounds.min.Y)
			end
			local function at(p: Vector3, label: string)
				local d = rectDist(p.X, p.Z)
				if p.Y < 150 and d < best then
					best, what = d, string.format("%s %s (%s, %s, %s)", tostring(id), label, f1(p.X), f1(p.Y), f1(p.Z))
				end
			end
			for i, cp in R.cps do
				at(cp.cf.Position, "checkpoint " .. i)
			end
			for _, ft in R.features or {} do
				if typeof(ft.cf) == "CFrame" then
					at(ft.cf.Position, ft.kind)
				end
			end
		end
		say(string.format("  race checkpoints / features under y 150: nearest %s at %s; sky tracks start at y %s", what, f1(best), f1(skyLow)))
	end)
	if not okT then
		say("  race tracks: NOT READ (" .. tostring(err) .. ")")
	end
	-- missions: every place in Missions/Places, and Map.Missions' pieces
	local okM, err2 = pcall(function()
		local Places = require(ReplicatedStorage.Shared.Missions.Places)
		local best, what = math.huge, "?"
		local function walk(t: any, path: string, depth: number)
			if depth > 6 then
				return
			end
			for k, v in t do
				local p = nil
				if typeof(v) == "CFrame" then
					p = v.Position
				elseif typeof(v) == "Vector3" then
					p = v
				elseif type(v) == "table" then
					walk(v, path .. "." .. tostring(k), depth + 1)
				end
				if p then
					local d = rectDist(p.X, p.Z)
					if d < best then
						best, what = d, path .. "." .. tostring(k)
					end
				end
			end
		end
		walk(Places, "Places", 0)
		local mb, mwhat = math.huge, "?"
		local ms = map():FindFirstChild("Missions")
		if ms then
			for _, p in ms:GetDescendants() do
				if p:IsA("BasePart") then
					local d = rectDist(p.Position.X, p.Position.Z)
					if d < mb then
						mb, mwhat = d, p:GetFullName()
					end
				end
			end
		end
		say(string.format("  missions: nearest place %s at %s; nearest Map.Missions part %s at %s", what, f1(best), mwhat, f1(mb)))
	end)
	if not okM then
		say("  missions: NOT READ (" .. tostring(err2) .. ")")
	end
	-- the city stunt next door: the ring's north wall ride (stuntzones.lua RingNorthStrip, z -1120..-1084)
	say(string.format("  RingNorthStrip wall ride (z -1120..-1084): %s north of the plaza", f1(SITE.z0 - -1084)))
end

-- the rings: height over what is under them, the loop's hops at FLY's numbers, the jumps that reach the first three
local function ringChecks(built: boolean)
	local DC = L.load("src/Shared/DriveConfig.lua")
	local A = DC.AChassis
	local F, J = A.Fly, A.Jump
	local G, RIDE = 90, 1.85 -- AChassis Tune.GravComp, Tune.Rig.ChassisY
	local margin = 2 -- = ChaseConfig.Rewards.Ring.Margin (RingService)
	local reach = RING_R + margin
	say(string.format("rings (inner radius %d, a pass within %d of the centre; FLY: %ss a meter, MaxRise %s, MaxHeight %s, Jump %s; gravity %d):", RING_R, reach, tostring(F.Seconds), tostring(F.MaxRise), tostring(F.MaxHeight), tostring(J.Speed), G))
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = {}
	local bad = 0
	for i, r in RINGS do
		local c = r[1]
		local ground
		if built then
			local hit = workspace:Raycast(c, V3(0, -200, 0), rp)
			ground = if hit then hit.Position.Y else -0.2
		else
			ground = if r[3] == "pipe" then TOP else 0.2
		end
		local over = c.Y - ground
		local bottom = over - RING_R - RING_TUBE
		-- the chassis at the centre: its FLY height = over - RIDE; must be under MaxHeight to climb there
		local ok = bottom >= 6 and over - RIDE <= F.MaxHeight - 5
		if not ok then
			bad += 1
		end
		say(string.format("  Ring%02d (%d, %d, %d): centre %s over the ground (%s), its bottom %s up%s", i, c.X, c.Y, c.Z, f1(over), f1(ground), f1(bottom), if ok then "" else "  BAD"))
	end
	-- hops round the loop: flat distance, climb; at 80 and 120 studs/s: seconds (FLY lasts F.Seconds, each ring refills it),
	-- climb rate needed (FLY climbs at most MaxRise)
	local worst = 0
	for i = 1, #RINGS do
		local a, b = RINGS[i][1], RINGS[i % #RINGS + 1][1]
		local d = L.flat(b - a).Magnitude
		local dh = b.Y - a.Y
		local t80, t120 = d / 80, d / 120
		local climb = if dh > 0 then dh / t120 else 0
		worst = math.max(worst, t80)
		local ok = t80 <= F.Seconds and climb <= F.MaxRise
		if not ok then
			bad += 1
		end
		local blocked = ""
		if built then
			local hit = workspace:Raycast(a, b - a, rp)
			if hit then
				blocked = "  BLOCKED by " .. hit.Instance:GetFullName()
				bad += 1
			end
		end
		say(string.format("  Ring%02d -> Ring%02d: %s studs flat, %+d up: %ss at 80 / %ss at 120 studs/s, climb %s studs/s%s%s", i, i % #RINGS + 1, f1(d), dh, f1(t80), f1(t120), f1(climb), if ok then "" else "  BAD", blocked))
	end
	-- from a standstill on the plaza: FLY's jump (Jump.Speed up) then the jets (MaxRise) to the highest ring centre
	local hi = 0
	for _, r in RINGS do
		hi = math.max(hi, r[1].Y)
	end
	local tUp = (hi - 0.2 - RIDE - J.Speed ^ 2 / (2 * G)) / F.MaxRise
	say(string.format("  from a standstill: up to the highest centre (y %d) in about %ss of FLY (the meter lasts %ss)", hi, f1(J.Speed / G + math.max(0, tUp)), tostring(F.Seconds)))
	-- plain jumps (no FLY): the launch speeds whose ballistic path (from the lip, along the ramp) crosses the ring's plane inside it
	local function jump(label: string, lipX: number, lipTop: number, slope: number, ringIdx: number)
		local r = RINGS[ringIdx][1]
		local okSpeeds = {}
		for v = 50, 160, 10 do
			local vx, vy = v * math.cos(slope), v * math.sin(slope)
			local y0 = lipTop + RIDE / math.cos(slope)
			local t = (r.X - lipX) / vx
			local y = y0 + vy * t - G / 2 * t * t
			if math.abs(y - r.Y) <= reach then
				table.insert(okSpeeds, tostring(v))
			end
		end
		say(string.format("  %s -> Ring%02d without FLY at %s studs/s", label, ringIdx, if #okSpeeds > 0 then table.concat(okSpeeds, ", ") else "NONE"))
	end
	jump("Kicker 1", KICKERS[1][2], TOP + 9, math.atan2(9, KICKERS[1][2] - KICKERS[1][1]), 1)
	jump("Kicker 2", KICKERS[2][2], TOP + 9, math.atan2(9, KICKERS[2][2] - KICKERS[2][1]), 2)
	jump("MegaRamp", MEGA[2], TOP + 22, math.atan2(22, MEGA[2] - MEGA[1]), 3)
	say(string.format("  ring checks: %d BAD", bad))
end

-- the map's ground layer rects (UI/MapData: { cx, cz, w, h, rot }), tools/map_data.lua's footprint rule
local function footprint(cf: CFrame, size: Vector3): string
	local function r1(v: number): number
		return math.floor(v * 10 + 0.5) / 10
	end
	local up = cf.UpVector
	if math.abs(up.Y) < 0.95 then
		local rv, uv, lv = cf.RightVector, cf.UpVector, cf.LookVector
		local hx = math.abs(rv.X) * size.X / 2 + math.abs(uv.X) * size.Y / 2 + math.abs(lv.X) * size.Z / 2
		local hz = math.abs(rv.Z) * size.X / 2 + math.abs(uv.Z) * size.Y / 2 + math.abs(lv.Z) * size.Z / 2
		return string.format("{%s,%s,%s,%s,0}", r1(cf.Position.X), r1(cf.Position.Z), r1(hx * 2), r1(hz * 2))
	end
	local rv = cf.RightVector
	local rot = math.deg(math.atan2(rv.Z, rv.X))
	local w, h = size.X, size.Z
	while rot >= 45 do
		rot -= 90
		w, h = h, w
	end
	while rot < -45 do
		rot += 90
		w, h = h, w
	end
	if math.abs(rot) < 0.05 then
		rot = 0
	end
	return string.format("{%s,%s,%s,%s,%s}", r1(cf.Position.X), r1(cf.Position.Z), r1(w), r1(h), r1(rot))
end
local function mapRects(park: Instance)
	local urban, structures = {}, {}
	for _, p in partsOf(park) do
		if p.Name == "Plaza" or p.Name == "HalfPipeFloor" then
			table.insert(urban, footprint(p.CFrame, p.Size))
		end
	end
	for _, m in park:GetChildren() do
		if m:IsA("Model") and string.match(m.Name, "^HalfPipe") then
			local cf, size = m:GetBoundingBox()
			table.insert(structures, footprint(cf, size))
		end
	end
	local ramps = park:FindFirstChild("Ramps")
	if ramps then
		for _, p in ramps:GetChildren() do
			if p:IsA("BasePart") and p.Size.Y >= 2 and math.min(p.Size.X, p.Size.Z) >= 8 and p.Size.X * p.Size.Z >= 200 then
				table.insert(structures, footprint(p.CFrame, p.Size))
			end
		end
	end
	say("map data: district SkyPark {" .. math.floor((SITE.x0 + SITE.x1) / 2 + 0.5) .. "," .. math.floor((SITE.z0 + SITE.z1) / 2 + 0.5) .. "}; urban " .. table.concat(urban, ",") .. "; structures " .. table.concat(structures, ","))
end

local function counts(park: Instance, gates: Instance)
	local n, rings = 0, 0
	for _, c in park:GetChildren() do
		local k = if c:IsA("BasePart") then 1 else #partsOf(c)
		n += k
		say(string.format("  %s: %d parts", c.Name, k))
	end
	for _, r in park:FindFirstChild("Rings"):GetChildren() do
		rings += 1
	end
	local g = 0
	for _, f in gates:GetChildren() do
		g += #partsOf(f)
	end
	local stick, ramp, ride = 0, 0, 0
	for _, p in partsOf(park) do
		if CollectionService:HasTag(p, "Stick") then
			stick += 1
		end
		if CollectionService:HasTag(p, "Ramp") then
			ramp += 1
		end
		if CollectionService:HasTag(p, "RideWall") then
			ride += 1
		end
	end
	say(string.format("  total %d parts (%d rings) + %d gate zones; tags: Stick %d, Ramp %d, RideWall %d", n, rings, g, stick, ramp, ride))
	local touch, shadowSmall, studs = 0, 0, 0
	for _, p in partsOf(park) do
		if p.CanTouch then
			touch += 1
		end
		if p.CastShadow and p.Size.Magnitude < 12 then
			shadowSmall += 1
		end
		for _, face in { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" } do
			if (p :: any)[face] ~= Enum.SurfaceType.Smooth then
				studs += 1
			end
		end
	end
	say(string.format("  CanTouch on: %d (park parts; the gates are the triggers); small parts casting shadows: %d; non-Smooth faces: %d", touch, shadowSmall, studs))
end

local function siteChecks(park: Instance)
	say("site (existing map parts in the way):")
	list("plaza footprint, y -1..80", others(CF((SITE.x0 + SITE.x1) / 2, 39.5, (SITE.z0 + SITE.z1) / 2), V3(SITE.x1 - SITE.x0, 81, SITE.z1 - SITE.z0), false))
	local rows = {}
	for _, p in partsOf(park) do
		for _, r in others(p.CFrame, p.Size, false) do
			table.insert(rows, p.Name .. " x " .. r)
		end
	end
	list("every new part's own box", rows)
end

local function approachChecks()
	say("approaches (collidable parts at car height, 1.4..7 over the plaza, not counting the ramps on the line):")
	local function rampish(p: BasePart): boolean
		return CollectionService:HasTag(p, "Ramp") or p.Name == "RampBlock"
	end
	local function boxRows(cf: CFrame, size: Vector3, allowRamps: boolean): { string }
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { workspace }
		local rows, seen = {}, {}
		for _, p in workspace:GetPartBoundsInBox(cf, size, op) do
			if p.CanCollide and not (allowRamps and rampish(p)) and p.Name ~= "Plaza" then
				local key = p:GetFullName()
				if not seen[key] then
					seen[key] = true
					table.insert(rows, string.format("%s (%s, %s, %s)", key, f1(p.Position.X), f1(p.Position.Y), f1(p.Position.Z)))
				end
			end
		end
		table.sort(rows)
		return rows
	end
	list("the jump line, x 486..1216 along z -861 +- 22", boxRows(CF((SITE.x0 + SITE.x1) / 2, 4.2, LINE_Z), V3(SITE.x1 - SITE.x0, 5.6, 44), true))
	list("west of half pipe A (x 486..598)", boxRows(CF(542, 4.2, PIPE.z), V3(112, 5.6, 40), false))
	list("between A and B (x 842..938)", boxRows(CF(890, 4.2, PIPE.z), V3(96, 5.6, 40), false))
	list("east of half pipe B (x 1142..1216)", boxRows(CF(1179, 4.2, PIPE.z), V3(74, 5.6, 40), false))
	list("in from Grand Avenue (x 874..926, z -808..-786)", boxRows(CF(900, 4.2, -797), V3(52, 5.6, 22), false))
	list("in from UptownAve1 (x 614..666, z -808..-786)", boxRows(CF(640, 4.2, -797), V3(52, 5.6, 22), false))
	-- inside each half pipe: nothing on its floor between the walls (car height over the floor)
	for _, p in PIPES do
		list("half pipe " .. p.key .. " floor", boxRows(CF((p.x0 + p.x1) / 2, TOP + 3.5, PIPE.z), V3(p.x1 - p.x0 - 2, 5.6, PIPE.FLOOR - 4), false))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- apply / undo / check / dry
---------------------------------------------------------------------------------------------------------------------
local function rideFaces(park: Instance): string
	local DriveConfig = L.load("src/Shared/DriveConfig.lua")
	local WallFaces = L.load("src/Shared/AChassis/WallFaces.lua")
	local B = DriveConfig.AChassis.BuildingRide
	local rows = {}
	for _, p in partsOf(park) do
		if p.Name == "Backing" then
			CollectionService:AddTag(p, B.Tag)
			local res = WallFaces.analyse(p, B)
			local n = 0
			if res then
				p:SetAttribute(WallFaces.ATTR, WallFaces.encode(res))
				for _, f in res.faces do
					if f.rideable then
						n += 1
					end
				end
			else
				p:SetAttribute(WallFaces.ATTR, nil)
			end
			table.insert(rows, string.format("%s %d", p.Parent and p.Parent.Name or "?", n))
		end
	end
	return table.concat(rows, ", ")
end

local function undo(): number
	local n = 0
	local old = map():FindFirstChild(NAME)
	if old then
		n += #partsOf(old)
		old:Destroy()
	end
	for _, g in ownGates() do
		n += #partsOf(g)
		g:Destroy()
	end
	return n
end

return function(mode: string?): string
	mode = mode or "dry"
	assert(game.PlaceId == PLACE_ID, "skypark.lua refused: not the main place (PlaceId " .. tostring(game.PlaceId) .. ")")
	assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
	local t0 = os.clock()
	say("skypark.lua " .. mode)
	if mode == "undo" then
		CHS:SetWaypoint("Before Sky Park undo")
		local n = undo()
		CHS:SetWaypoint("Sky Park undo")
		say("removed " .. n .. " parts (Map." .. NAME .. " and Map.StuntGates." .. GATE_PREFIX .. "*)")
	elseif mode == "dry" then
		local park = Instance.new("Folder")
		park.Name = NAME
		local gates = Instance.new("Folder")
		gates.Name = "StuntGates (dry)"
		build(park, gates)
		say("would build (nothing changed" .. (if map():FindFirstChild(NAME) then "; Map." .. NAME .. " exists and would be rebuilt" else "") .. "):")
		counts(park, gates)
		siteChecks(park)
		local cp = coplanar(partsOf(park))
		list("shared faces (z-fighting) among the new parts", cp)
		clearances()
		ringChecks(false)
		mapRects(park)
		park:Destroy()
		gates:Destroy()
	elseif mode == "apply" then
		CHS:SetWaypoint("Before Sky Park")
		local removed = undo()
		local park = Instance.new("Folder")
		park.Name = NAME
		local gates = Instance.new("Folder")
		build(park, gates)
		park.Parent = map()
		for _, g in gates:GetChildren() do
			g.Parent = map().StuntGates
		end
		gates:Destroy()
		say(string.format("built Map.%s (%d parts; %d removed first) and %d gate folders", NAME, #partsOf(park), removed, #ownGates()))
		say("RideFaces on the backings (rideable faces): " .. rideFaces(park))
		CHS:SetWaypoint("Sky Park")
		counts(park, map().StuntGates)
	else -- check
		local park = map():FindFirstChild(NAME)
		if not park then
			say("Map." .. NAME .. " is not built")
		else
			counts(park, map().StuntGates)
			local cp = coplanar(partsOf(park))
			list("shared faces (z-fighting) among the park's parts", cp)
			siteChecks(park)
			approachChecks()
			clearances()
			ringChecks(true)
			mapRects(park)
			local rf = {}
			for _, p in partsOf(park) do
				if p.Name == "Backing" then
					table.insert(rf, string.format("%s %s %s", p.Parent.Name, tostring(CollectionService:HasTag(p, "RideWall")), if p:GetAttribute("RideFaces") then "faces" else "NO FACES"))
				end
			end
			say("backings (RideWall, RideFaces): " .. table.concat(rf, ", "))
			local gs = {}
			for _, g in ownGates() do
				table.insert(gs, g.Name .. " " .. #g:GetChildren())
			end
			say("gate folders: " .. table.concat(gs, ", "))
		end
	end
	say(string.format("(%.2fs)", os.clock() - t0))
	return table.concat(out, "\n")
end
