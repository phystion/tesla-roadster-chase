-- city2/50_sides.lua: what stands beside the Bayline on the land bridge, so the highway is never an empty road.
-- All on the bridge's level top (x 4360..4530, 16 above the plain), level with the road, reached through the two
-- openings in its barriers at x 4445:
--   "charge": the CHARGE PLAZA south of the road: a paved lot, a white canopy with a cyan edge over ten chargers, and a
--             ramp up onto the canopy's roof (drive over it and off its east end)
--   "field":  the BALLOON FIELD north of the road: a paved strip and three round launch pads (the balloons themselves
--             come in the balloon stage)
--   "trees":  the game's own fall trees (ServerStorage.MapProps.Fall, L.fallTree: Tree1 / Tree3, breakable once
--             build/map/breakables.lua has run) scattered over the bridge, clear of the road and the two places
--   "all":    the three; "undo": Map.City2Land emptied.
-- Owns Map.City2Land.<ChargePlaza | BalloonField | Trees>.
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local land = C.landRoot()
if mode == "undo" then
	land:ClearAllChildren()
	return "Map.City2Land emptied"
end
local PT = W.Level + W.TOP - 0.04 -- the places' paving: 0.04 under the road's own top
local GROUND = W.Level + W.SURF
local PAVE = { Name = "Paving", Material = MAT.Concrete, MaterialVariant = "DP Asphalt", Color = Color3.fromRGB(74, 74, 78) }
local CONC = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(150, 148, 144) }
local WHITE = { Material = MAT.SmoothPlastic, Color = Color3.fromRGB(232, 236, 240) }
local DARK = { Material = MAT.Metal, Color = L.C.DarkMetal }
local CYAN = Color3.fromRGB(70, 226, 255)
local out = {}
local function slab(parent: Instance, x0: number, x1: number, z0: number, z1: number, drop: number?, props: { [string]: any }?): BasePart
	return L.part(C.with(props or PAVE, { Size = V3(x1 - x0, 3, z1 - z0), CFrame = CFrame.new((x0 + x1) / 2, PT - 1.5 - (drop or 0), (z0 + z1) / 2), Parent = parent }))
end
local function neon(parent: Instance, size: Vector3, cf: CFrame, name: string?): BasePart
	return L.deco({ Name = name or "Glow", Size = size, CFrame = cf, Material = MAT.Neon, Color = CYAN, Parent = parent })
end
local function lampAt(parent: Instance, x: number, z: number, ix: number, iz: number)
	C.lamp(parent, V3(x, GROUND, z), V3(ix, 0, iz), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
end

local function charge()
	local f = C.own(land, "ChargePlaza")
	local P = W.Charge
	slab(f, P.x0, P.x1, P.z0, P.z1)
	-- the apron from the road's south edge (the barrier is open at x 4445 +- 34)
	-- (31: 2 under the edge of the road's deck, 66 wide since 2026-11-21 "dont add a breakdown lane"; was 46 for the 96 deck)
	slab(f, 4413, 4477, W.AxisZ + 31, P.z0, 0.02).Name = "Apron"
	-- the canopy: four columns, a roof, a cyan edge
	local cx, cz, RX, RZ = 4465, 730, 100, 44
	local under, top = PT + 12.4, PT + 14
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			L.part(C.with(WHITE, { Name = "Column", Size = V3(2.4, under - PT, 2.4), CFrame = CFrame.new(cx + sx * (RX / 2 - 6), (PT + under) / 2, cz + sz * (RZ / 2 - 6)), Parent = f }))
		end
	end
	L.part(C.with(WHITE, { Name = "Roof", Size = V3(RX, top - under, RZ), CFrame = CFrame.new(cx, (under + top) / 2, cz), Parent = f }))
	local my = (under + top) / 2
	neon(f, V3(RX + 0.6, 0.5, 0.3), CFrame.new(cx, my, cz - RZ / 2 - 0.15), "Edge")
	neon(f, V3(RX + 0.6, 0.5, 0.3), CFrame.new(cx, my, cz + RZ / 2 + 0.15), "Edge")
	neon(f, V3(0.3, 0.5, RZ), CFrame.new(cx - RX / 2 - 0.15, my, cz), "Edge")
	neon(f, V3(0.3, 0.5, RZ), CFrame.new(cx + RX / 2 + 0.15, my, cz), "Edge")
	-- ten chargers in two rows under it: a white post with a cyan strip
	local posts = 0
	for _, z in { cz - 10, cz + 10 } do
		for k = 0, 4 do
			local x = cx - 35 + k * 17.5
			L.part(C.with(WHITE, { Name = "Charger", Size = V3(1.4, 5, 1), CFrame = CFrame.new(x, PT + 2.5, z), Parent = f }))
			neon(f, V3(0.5, 3.2, 1.06), CFrame.new(x, PT + 2.9, z), "ChargerGlow")
			posts += 1
		end
	end
	-- the ramp up onto the roof from the west (30 %): over the canopy and off its east end
	local x0r, x1r = cx - RX / 2 - 46, cx - RX / 2
	local h = top - PT
	local centre = V3((x0r + x1r) / 2, PT + h / 2, cz)
	L.part(C.with(CONC, { Name = "RoofRamp", Size = V3(36, h, x1r - x0r), CFrame = CFrame.lookAt(centre, centre - V3(1, 0, 0)), Tags = { "Ramp" }, Parent = f }), "WedgePart")
	-- the sign: a dark pylon with a cyan bar
	L.part(C.with(DARK, { Name = "Pylon", Size = V3(3, 34, 3), CFrame = CFrame.new(P.x0 + 14, PT + 17, P.z0 + 14), Parent = f }))
	L.part(C.with(DARK, { Name = "PylonBoard", Size = V3(1.2, 16, 10), CFrame = CFrame.new(P.x0 + 14, PT + 27, P.z0 + 14), CanCollide = false, Parent = f }))
	neon(f, V3(1.4, 12, 2.4), CFrame.new(P.x0 + 14, PT + 27, P.z0 + 14), "PylonGlow")
	-- (no lamp on the north-east corner: the Gate Flyover leaves the highway there)
	for _, c in { { P.x0 + 6, P.z1 - 6, 1, -1 }, { P.x1 - 6, P.z1 - 6, -1, -1 } } do
		lampAt(f, c[1], c[2], c[3], c[4])
	end
	local parts, lights = C.count(f)
	table.insert(out, ("charge plaza %d x %d, canopy %d x %d (roof top %.1f over the lot, ramp %d long): %d parts, %d lights, %d chargers"):format(P.x1 - P.x0, P.z1 - P.z0, RX, RZ, h, x1r - x0r, parts, lights, posts))
end

local function field()
	local f = C.own(land, "BalloonField")
	local P = W.Field
	slab(f, P.x0 + 4, P.x1 - 4, P.z1 - 50, P.z1)
	slab(f, 4413, 4477, P.z1, W.AxisZ - 31, 0.02).Name = "Apron"
	local pads = 0
	for _, x in { 4395, 4445, 4495 } do
		local z = P.z0 + 50
		L.part(C.with(CONC, { Name = "LaunchPad", Shape = Enum.PartType.Cylinder, Size = V3(3, 52, 52),
			CFrame = CFrame.new(x, PT - 1.5 + 0.02, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = f }))
		L.deco({ Name = "PadRing", Shape = Enum.PartType.Cylinder, Size = V3(3, 57, 57), Material = MAT.Concrete, MaterialVariant = "DP Line",
			Color = L.C.LineYellow, CFrame = CFrame.new(x, PT - 1.5 - 0.05, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = f })
		pads += 1
	end
	for _, c in { { P.x0 + 8, P.z1 - 44, 1, 1 }, { P.x1 - 8, P.z1 - 44, -1, 1 } } do
		lampAt(f, c[1], c[2], c[3], c[4])
	end
	local parts, lights = C.count(f)
	table.insert(out, ("balloon field: a %d x 50 strip, %d launch pads 52 across: %d parts, %d lights"):format(P.x1 - P.x0 - 8, pads, parts, lights))
end

-- THE WOODS (since the platform, 2026-11-14): the game's own falling trees in groves over the hills between the old map
-- and City 2, round the beltway, and in the open middles of the outer city's blocks. Never on a road or within 30 of
-- one, never in the core (inside Shore Drive), near a building, by the edge walls or on the old bridge's places (those
-- have their own trees). No shadows (too many, too far). Runs in the background: _G.C2_Woods.
local function woods()
	local f = C.own(land, "Woods")
	local FALL = game:GetService("ServerStorage").MapProps.Fall
	local rng = Random.new(20261115)
	local state = { n = 0, tries = 0, finished = false, err = nil, report = "" }
	_G.C2_Woods = state
	local builds = C.map:FindFirstChild("City2Buildings")
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { builds }
	local cell = {} -- placed trees in 32-stud cells (18 apart at least)
	local WANT = 700
	task.spawn(function()
		local ok, err = pcall(function()
			while state.n < WANT and state.tries < 40000 do
				state.tries += 1
				local x, z = rng:NextNumber(4900, 11110), rng:NextNumber(-1500, 2180)
				local inBelt = W.beltD(x, z) < 0
				-- groves: a slow pattern decides where trees stand at all
				local grove = math.sin(x / 210 + 0.6) * math.cos(z / 190 - 1.1) + 0.5 * math.sin((x - z) / 97)
				if grove < (if inBelt then 0.25 else -0.1) then continue end
				if math.abs(z - W.WallZ) < 40 or math.abs(x - W.WallX) < 40 or W.sdf(x, z) > -60 then continue end
				if (x - W.City.x) ^ 2 + (z - W.City.z) ^ 2 < 740 * 740 then continue end
				if W.roadGap(x, z) < 30 then continue end
				local key = math.floor(x / 32) * 4096 + math.floor(z / 32)
				local near = false
				for gx = -1, 1 do
					for gz = -1, 1 do
						for _, q in cell[key + gx * 4096 + gz] or {} do
							if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < 18 * 18 then near = true end
						end
					end
				end
				if near then continue end
				local h = W.height(x, z)
				if builds and #workspace:GetPartBoundsInBox(CFrame.new(x, h + 30, z), V3(44, 80, 44), op) > 0 then continue end
				local proto = if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
				local m = L.fallTree(proto, V3(x, h, z), rng, rng:NextNumber(0.9, 1.6), f)
				for _, d in m:GetChildren() do
					if d:IsA("BasePart") then d.CastShadow = false end
				end
				cell[key] = cell[key] or {}
				table.insert(cell[key], Vector2.new(x, z))
				state.n += 1
				if state.n % 25 == 0 then task.wait() end
			end
		end)
		state.err = if ok then nil else tostring(err)
		local parts = C.count(f)
		state.report = ("woods: %d trees (%d parts) in %d tries"):format(state.n, parts, state.tries)
		state.finished = true
		C.waypoint("City 2 woods")
	end)
	table.insert(out, "woods started; poll _G.C2_Woods")
end

local function trees()
	local f = C.own(land, "Trees")
	local FALL = game:GetService("ServerStorage").MapProps.Fall
	local rng = Random.new(20261114)
	local placed = {}
	local function inRect(R: any, x: number, z: number, m: number): boolean
		return x > R.x0 - m and x < R.x1 + m and z > R.z0 - m and z < R.z1 + m
	end
	local n, tries = 0, 0
	while n < 130 and tries < 4000 do
		tries += 1
		local x, z = rng:NextNumber(4110, 4846), rng:NextNumber(100, 1050) -- (Shore Drive runs along x 4880)
		if W.sdf(x, z) > -40 or W.offRoad(x, z) < 80 or W.roadGap(x, z) < 26 then continue end
		if inRect(W.Charge, x, z, 14) or inRect(W.Field, x, z, 14) then continue end
		if math.abs(x - 4445) < 40 and math.abs(z - W.AxisZ) < 110 then continue end -- the two aprons
		local ok = true
		for _, q in placed do
			if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < 18 * 18 then ok = false break end
		end
		if not ok then continue end
		local h = W.height(x, z)
		local proto = if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
		local m = L.fallTree(proto, V3(x, h, z), rng, rng:NextNumber(0.9, 1.5), f)
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and (V3(x, 0, z) - V3(4445, 0, W.AxisZ)).Magnitude > 260 then d.CastShadow = false end
		end
		table.insert(placed, Vector2.new(x, z))
		n += 1
		if n % 20 == 0 then task.wait() end
	end
	local parts = C.count(f)
	table.insert(out, ("trees: %d (%d parts)"):format(n, parts))
end

C.waypoint("Before Bayline sides (" .. mode .. ")")
if mode == "charge" or mode == "all" then charge() end
if mode == "field" or mode == "all" then field() end
if mode == "trees" or mode == "all" then trees() end
if mode == "woods" then woods() end
C.waypoint("Bayline sides (" .. mode .. ")")
return table.concat(out, "\n")
