-- map-expansion/31_skyshop.lua: CLOUD NINE's PARACHUTE KIOSK and THE SKYDIVE's RINGS (contract V: contracts/V_parachute_skydive.md;
-- the code: stage_skydive\src\ Shared/SkydiveConfig, Shared/Skydive, Services/SkydiveService, Controllers/SkydiveController).
-- Everything here is plain parts made by code, in ONE folder: Map.MXLand.SkyShop.
--   Kiosk   JETT's parachute kiosk on the lot kept for it (x 2,046 .. 2,106, z 4,660 .. 4,720, on the slab at 419.8), its open
--           front to the WEST (the middle avenue's east sidewalk, where JETT stands: 66b_quests_skydive.lua): a plank floor,
--           pale stone back and side walls, a roof with a gold edge, a red and white striped awning over the front, a counter
--           (wood top, a red band), three shelves of packed parachutes on the back wall, a sign reading PARACHUTES over the
--           awning, a red and white display canopy on two poles over the roof (the thing seen from the street), a wind sock,
--           a few crates behind. At most 90 parts and 2 lights (asserted): one down light over the counter, one in the sign,
--           both NightLight (the day-night cycle switches them).
--   Rings   the skydive's rings where SkydiveConfig.Rings.List says (read from the pushed Shared modules, so the map and the
--           judge never differ): 12 lens segments each (the Sky Park's ring, build/map/skypark.lua), cyan and white, not
--           solid, not queried, no shadow, the Model's pivot = the ring's frame (LookVector through it), attribute Radius.
--           NOT tagged StuntRing (RingService would pay cash for them); tag SkyRing.
-- C.run("31_skyshop.lua", mode[, opts]): "dry" (the plan and what stands on the lot; nothing written) | "apply" (undo, build,
-- then the checks) | "undo" | "check" (the checks on what stands). Region "sky" only: _G.MX_REGION = "sky". Run it AFTER the
-- push of SkydiveConfig / Skydive (it reads the rings from them) and after 30_skyrock.lua; again after any change of the
-- ring list (the rings move with it). opts.force = true builds on a lot that is not clear (the dry run says what is there).
local C, mode, opts = ...
opts = if type(opts) == "table" then opts else {}
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
assert(C.region == "sky", ("31_skyshop.lua builds in the sky region only: _G.MX_REGION = \"sky\" (the region is %s)"):format(tostring(C.region)))
local map = C.map
local L = C.lib()
local V3 = Vector3.new
local CF = CFrame.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local NAME = "SkyShop"
local land = map:FindFirstChild("MXLand")
local state = { mode = mode, phase = "start", finished = false, result = nil :: string? }
_G.MX_SkyShop = state
local function done(text: string): string
	state.result, state.finished, state.phase = text, true, "done"
	return text
end

----------------------------------------------------------------------------------------
-- THE NUMBERS
----------------------------------------------------------------------------------------
local LOT = { x0 = 2046, x1 = 2106, z0 = 4660, z1 = 4720, ground = 419.8 } -- (SkydiveConfig.Shop.Lot, 30_skyrock's LOT)
local FLOOR_TOP = 420.4 -- the streets' deck level
-- the kiosk's box: front (west) face x0, back x1, z0 .. z1 along the street, walls H tall
local K = { x0 = 2058, x1 = 2082, z0 = 4673, z1 = 4707, H = 12, wall = 1, roof = 1, over = 2 }
local MAX_PARTS, MAX_LIGHTS = 90, 2
local STONE = { Material = MAT.Limestone, Color = RGB(212, 202, 182) } -- the sky style's pale stone (30_skyrock's rim)
local GOLD = { Material = MAT.Metal, Color = RGB(196, 152, 64) } -- the sky style's gold-ochre trim
local WOOD = { Material = MAT.WoodPlanks, MaterialVariant = L.MV.Planks, Color = RGB(150, 112, 78) }
local RED, WHITE, CYAN = RGB(214, 52, 48), RGB(240, 240, 236), RGB(95, 227, 255)
local PACKS = { RGB(214, 52, 48), RGB(240, 240, 236), RGB(40, 92, 196), RGB(236, 132, 40), RGB(232, 196, 64) }
local RING_TUBE, RING_SEGMENTS = 2.4, 12

----------------------------------------------------------------------------------------
-- THE RINGS' DATA: the pushed Shared modules, required from a throw-away copy (in edit mode a plain require hands back a copy
-- cached before the last push: 66_quests_mx.lua's lesson)
----------------------------------------------------------------------------------------
local function ringData(): ({ any }?, string?)
	local shared = RS:FindFirstChild("Shared")
	if not shared or not shared:FindFirstChild("SkydiveConfig") or not shared:FindFirstChild("Skydive") then
		return nil, "ReplicatedStorage.Shared.SkydiveConfig / Skydive are not in the place: push them first"
	end
	local tmp = Instance.new("Folder")
	tmp.Name = "__SkyShopProbe"
	shared.SkydiveConfig:Clone().Parent = tmp
	shared.Skydive:Clone().Parent = tmp
	tmp.Parent = RS
	local ok, res = pcall(function()
		return require(tmp.Skydive).rings()
	end)
	tmp:Destroy()
	if not ok then
		return nil, "the Skydive module does not run: " .. tostring(res)
	end
	return res, nil
end

----------------------------------------------------------------------------------------
-- WHAT STANDS ON THE LOT (anything but the rock's slab where the kiosk goes)
----------------------------------------------------------------------------------------
local function lotReport(): (string, number)
	local op = OverlapParams.new()
	op.RespectCanCollide = false
	local box = CF((K.x0 + K.x1) / 2 - 1, FLOOR_TOP + K.H / 2 + 0.5, (K.z0 + K.z1) / 2)
	local size = V3(K.x1 - K.x0 + 6, K.H + 1, K.z1 - K.z0 + 6)
	local found, names = 0, {}
	for _, p in workspace:GetPartBoundsInBox(box, size, op) do
		if not p:IsDescendantOf(map.MXLand:FindFirstChild(NAME) or Instance.new("Folder")) and p ~= workspace.Terrain then
			found += 1
			if #names < 8 then
				table.insert(names, p:GetFullName())
			end
		end
	end
	-- the ground under the lot's middle
	local params = RaycastParams.new()
	local hit = workspace:Raycast(V3((LOT.x0 + LOT.x1) / 2, 600, (LOT.z0 + LOT.z1) / 2), V3(0, -300, 0), params)
	local under = if hit then ("%s at %.2f"):format(hit.Instance:GetFullName(), hit.Position.Y) else "nothing"
	return ("on the lot: %d parts in the kiosk's box%s; under its middle: %s"):format(found, if found > 0 then " (" .. table.concat(names, ", ") .. ")" else "", under), found
end

----------------------------------------------------------------------------------------
-- UNDO
----------------------------------------------------------------------------------------
local function undo(): string
	local f = land and land:FindFirstChild(NAME)
	if not f then
		return "nothing of Map.MXLand." .. NAME .. " stood"
	end
	local n = 0
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	f:Destroy()
	return ("Map.MXLand.%s removed (%d parts)"):format(NAME, n)
end

----------------------------------------------------------------------------------------
-- THE CHECKS (on what stands)
----------------------------------------------------------------------------------------
local function runChecks(root: Instance?): string
	local out, bad = {}, 0
	local function need(ok: any, what: string, info: any?)
		if not ok then
			bad += 1
		end
		table.insert(out, (if ok then "ok   " else "FAIL ") .. what .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
	end
	if not root then
		return "FAIL Map.MXLand." .. NAME .. " does not stand"
	end
	local kiosk, ringsF = root:FindFirstChild("Kiosk"), root:FindFirstChild("Rings")
	local kp, kl = 0, 0
	for _, d in (if kiosk then kiosk:GetDescendants() else {}) do
		if d:IsA("BasePart") then
			kp += 1
		elseif d:IsA("Light") then
			kl += 1
		end
	end
	need(kiosk ~= nil and kp <= MAX_PARTS and kp > 0, "the kiosk: at most 90 parts", kp)
	need(kl <= MAX_LIGHTS, "the kiosk: at most 2 lights", kl)
	local inLot, anchored, faces = true, true, true
	for _, d in (if kiosk then kiosk:GetDescendants() else {}) do
		if d:IsA("BasePart") then
			anchored = anchored and d.Anchored and not d.CanTouch
			local p = d.Position
			if p.X < LOT.x0 or p.X > LOT.x1 or p.Z < LOT.z0 or p.Z > LOT.z1 then
				inLot = false
			end
			for _, s in { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" } do
				if (d :: any)[s] ~= Enum.SurfaceType.Smooth then
					faces = false
				end
			end
		end
	end
	need(inLot, "every kiosk part's centre on the lot")
	need(anchored, "every part anchored, CanTouch off")
	need(faces, "every face smooth (no studs)")
	-- the kiosk's solid parts against everything else of the place (a part of another builder inside one: overlap)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { root }
	op.RespectCanCollide = true
	local hits = {}
	for _, d in (if kiosk then kiosk:GetDescendants() else {}) do
		if d:IsA("BasePart") and d.CanCollide then
			for _, p in workspace:GetPartBoundsInBox(d.CFrame, d.Size - V3(0.1, 0.1, 0.1), op) do
				if p ~= workspace.Terrain and not string.find(p:GetFullName(), "SkyRock.Slab", 1, true) and #hits < 6 then
					table.insert(hits, d.Name .. " x " .. p:GetFullName())
				end
			end
		end
	end
	need(#hits == 0, "the kiosk's solid parts overlap nothing else (the slab under the floor aside)", table.concat(hits, "; "))
	-- the rings: as the data says
	local data, why = ringData()
	need(data ~= nil, "the ring data read from the pushed modules", why)
	if data and ringsF then
		local okPos, okCount = true, #ringsF:GetChildren() == #data
		for i, r in data do
			local m = ringsF:FindFirstChild(("Ring%02d"):format(i))
			if not m or not m:IsA("Model") or (m:GetPivot().Position - r.pos).Magnitude > 0.01 or m:GetPivot().LookVector:Dot(r.cf.LookVector) < 0.9999
				or m:GetAttribute("Radius") ~= r.radius then
				okPos = false
			end
		end
		need(okCount, "one ring model per ring in the data", #ringsF:GetChildren())
		need(okPos, "every ring where the data says, facing its way, its radius")
		-- the real world round each ring: anything solid within 120 studs of its centre (the sim checks the planned
		-- surfaces; this is the place as built)
		local near = {}
		local op2 = OverlapParams.new()
		op2.FilterType = Enum.RaycastFilterType.Exclude
		op2.FilterDescendantsInstances = { root }
		op2.RespectCanCollide = true
		for i, r in data do
			for _, p in workspace:GetPartBoundsInRadius(r.pos, 120, op2) do
				if p ~= workspace.Terrain and #near < 10 then
					table.insert(near, ("ring %d: %s"):format(i, p:GetFullName()))
					break
				end
			end
		end
		need(#near == 0, "nothing solid within 120 of any ring (the place as built)", table.concat(near, "; "))
	end
	table.insert(out, 1, ("CHECKS: %d failed"):format(bad))
	return table.concat(out, "\n")
end

if mode == "undo" then
	C.waypoint("Before MX sky shop (undo)")
	local r = undo()
	C.waypoint("MX sky shop (undo)")
	return done("undo: " .. r)
end
if mode == "check" then
	return done(runChecks(land and land:FindFirstChild(NAME)))
end

state.phase = "plan"
local data, why = ringData()
local lotText, lotFound = lotReport()
local plan = { lotText }
if data then
	for i, r in data do
		table.insert(plan, ("ring %2d at (%.0f, %.0f, %.0f) facing (%.2f, %.2f, %.2f), radius %s"):format(i, r.pos.X, r.pos.Y, r.pos.Z,
			r.cf.LookVector.X, r.cf.LookVector.Y, r.cf.LookVector.Z, tostring(r.radius)))
	end
else
	table.insert(plan, "RINGS NOT PLANNED: " .. tostring(why))
end
if mode == "dry" then
	return done("DRY RUN (nothing written)\n" .. table.concat(plan, "\n"))
end
if not data then
	return done("REFUSED, NOTHING WRITTEN: " .. tostring(why))
end
if lotFound > 0 and opts.force ~= true then
	return done("REFUSED, NOTHING WRITTEN: the lot is not clear (opts.force = true builds anyway)\n" .. table.concat(plan, "\n"))
end

----------------------------------------------------------------------------------------
-- BUILD
----------------------------------------------------------------------------------------
state.phase = "build"
C.waypoint("Before MX sky shop (apply)")
local undone = undo()
assert(land, "Map.MXLand does not stand")
local root = Instance.new("Folder")
root.Name = NAME
local kiosk = Instance.new("Model")
kiosk.Name = "Kiosk"
kiosk.Parent = root
local function with(base: any, more: any): any
	local t = table.clone(base)
	for k, v in more do
		t[k] = v
	end
	return t
end
local function box(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): (CFrame, Vector3)
	return CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), V3(x1 - x0, y1 - y0, z1 - z0)
end
local top = FLOOR_TOP + K.H
local mz = (K.z0 + K.z1) / 2
-- floor (0.05 into the slab: no face on the slab's top), back and side walls, roof, its gold edge
do
	local cf, s = box(K.x0, K.x1, LOT.ground - 0.05, FLOOR_TOP, K.z0, K.z1)
	L.part(with(WOOD, { Name = "Floor", CFrame = cf, Size = s, Parent = kiosk }))
	cf, s = box(K.x1 - K.wall, K.x1, FLOOR_TOP, top, K.z0, K.z1)
	L.part(with(STONE, { Name = "BackWall", CFrame = cf, Size = s, Parent = kiosk }))
	for _, side in { { K.z0, K.z0 + K.wall }, { K.z1 - K.wall, K.z1 } } do
		cf, s = box(K.x0 + 0.02, K.x1 - K.wall, FLOOR_TOP, top - 0.02, side[1], side[2])
		L.part(with(STONE, { Name = "SideWall", CFrame = cf, Size = s, Parent = kiosk }))
	end
	cf, s = box(K.x0 - K.over, K.x1 + 0.5, top, top + K.roof, K.z0 - K.over, K.z1 + K.over)
	L.part(with(STONE, { Name = "Roof", CFrame = cf, Size = s, Parent = kiosk }))
	cf, s = box(K.x0 - K.over - 0.3, K.x0 - K.over + 0.5, top - 0.3, top + K.roof + 0.3, K.z0 - K.over - 0.3, K.z1 + K.over + 0.3)
	L.part(with(GOLD, { Name = "RoofEdge", CFrame = cf, Size = s, Parent = kiosk }))
end
-- the awning: six stripes from the roof's front edge sloping down and out (not solid: over head height)
do
	local n = 6
	local x0, y0 = K.x0 - K.over - 0.3, top - 0.4
	local x1, y1 = x0 - 6.5, top - 3.2
	local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
	local w = (K.z1 - K.z0 + 2 * K.over) / n
	for k = 0, n - 1 do
		local z = K.z0 - K.over + w * (k + 0.5)
		local mid = V3((x0 + x1) / 2, (y0 + y1) / 2, z)
		local cf = CFrame.lookAt(mid, mid + V3(x1 - x0, y1 - y0, 0).Unit) -- (along the slope; its length along Z)
		L.deco({ Name = "Awning", CFrame = cf, Size = V3(w + (if k % 2 == 1 then 0.04 else 0), 0.3 + (if k % 2 == 1 then 0.04 else 0), len), Material = MAT.Fabric,
			Color = if k % 2 == 0 then RED else WHITE, Parent = kiosk })
	end
end
-- the counter: a stone base, a wood top, a red band on its face
do
	local cf, s = box(K.x0 + 2, K.x0 + 4, FLOOR_TOP, FLOOR_TOP + 3.6, K.z0 + 3, K.z1 - 3)
	L.part(with(STONE, { Name = "CounterBase", CFrame = cf, Size = s, Parent = kiosk }))
	cf, s = box(K.x0 + 1.4, K.x0 + 4.4, FLOOR_TOP + 3.6, FLOOR_TOP + 4.0, K.z0 + 2.6, K.z1 - 2.6)
	L.part(with(WOOD, { Name = "CounterTop", CFrame = cf, Size = s, Parent = kiosk }))
	cf, s = box(K.x0 + 1.9, K.x0 + 2.0, FLOOR_TOP + 2.2, FLOOR_TOP + 3.0, K.z0 + 3.2, K.z1 - 3.2)
	L.deco({ Name = "CounterBand", CFrame = cf, Size = s, Material = MAT.SmoothPlastic, Color = RED, Parent = kiosk })
end
-- three shelves of packed parachutes on the back wall (the packs not solid: they are small)
do
	local shelfX0, shelfX1 = K.x1 - K.wall - 3.2, K.x1 - K.wall
	for row, y in { FLOOR_TOP + 3.2, FLOOR_TOP + 6.6, FLOOR_TOP + 10.0 } do
		local cf, s = box(shelfX0, shelfX1, y - 0.3, y, K.z0 + 3, K.z1 - 3)
		L.part(with(WOOD, { Name = "Shelf", CFrame = cf, Size = s, Parent = kiosk }))
		for k = 0, 4 do
			local z = K.z0 + 5.5 + k * ((K.z1 - K.z0 - 11) / 4)
			local c = PACKS[(k + row) % #PACKS + 1]
			L.deco({ Name = "ParachutePack", CFrame = CF((shelfX0 + shelfX1) / 2 - 0.1, y + 1.25, z) * CFrame.Angles(0, math.rad((k % 3 - 1) * 6), 0),
				Size = V3(2.4, 2.5, 2.8), Material = MAT.Fabric, Color = c, Parent = kiosk })
		end
	end
end
-- the sign over the awning: PARACHUTES (its face to the street: west), a light in it
do
	local cf = CF(K.x0 - K.over - 0.2, top + K.roof + 2.4, mz) * CFrame.Angles(0, math.rad(90), 0) -- (its front face: -X, the street)
	local sign = L.deco({ Name = "Sign", CFrame = cf, Size = V3(24, 4.2, 0.6), Material = MAT.SmoothPlastic, Color = RGB(28, 32, 38), Parent = kiosk })
	local g = Instance.new("SurfaceGui")
	g.Name = "Words"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 24
	g.LightInfluence = 0
	g.MaxDistance = 900
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "PARACHUTES"
	t.Font = Enum.Font.Michroma
	t.TextScaled = true
	t.TextColor3 = WHITE
	t.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	pad.Parent = t
	g.Parent = sign
	local pl = Instance.new("PointLight")
	pl.Color = RGB(255, 236, 210)
	pl.Range = 16
	pl.Brightness = 1.2
	pl.Shadows = false
	pl.Parent = sign
	CS:AddTag(pl, "NightLight")
	-- a gold board behind it, a little larger all round (the sign's back face rests on its front)
	local cf2, s2 = box(K.x0 - K.over + 0.1, K.x0 - K.over + 0.6, top + K.roof - 0.02, top + K.roof + 4.8, mz - 12.4, mz + 12.4)
	L.deco(with(GOLD, { Name = "SignFrame", CFrame = cf2, Size = s2, Parent = kiosk }))
end
-- the down light over the counter (one SpotLight in a small lamp under the roof's front)
do
	local lamp = L.deco({ Name = "CounterLamp", CFrame = CF(K.x0 + 3, top - 0.3, mz), Size = V3(1.2, 0.5, 6), Material = MAT.SmoothPlastic, Color = RGB(240, 236, 226), Parent = kiosk })
	local sp = Instance.new("SpotLight")
	sp.Face = Enum.NormalId.Bottom
	sp.Angle = 110
	sp.Range = 18
	sp.Brightness = 2
	sp.Color = RGB(255, 236, 210)
	sp.Shadows = false
	sp.Parent = lamp
	CS:AddTag(sp, "NightLight")
end
-- the display canopy over the roof: seven cells on an arc, red and white, on two poles (seen from the street and the road up)
do
	local cx, cy = (K.x0 + K.x1) / 2, top + K.roof + 9
	local R, span, cells = 9, math.rad(120), 7
	for _, z in { mz - 6, mz + 6 } do
		-- (up to just under the canopy where it passes over the pole)
		local cf, s = box(cx - 0.3, cx + 0.3, top + K.roof, cy - R + math.sqrt(R * R - 36) - 0.25, z - 0.3, z + 0.3)
		L.deco(with(GOLD, { Name = "CanopyPole", CFrame = cf, Size = s, Parent = kiosk }))
	end
	for k = 1, cells do
		local a = -span / 2 + span * (k - 0.5) / cells
		-- the arc runs along the street (Z), its cells' depth across it (X)
		local cf = CF(cx, cy - R + R * math.cos(a), mz + R * math.sin(a)) * CFrame.Angles(a, 0, 0)
		L.deco({ Name = "CanopyCell", CFrame = cf, Size = V3(8, 0.35 + (if k % 2 == 0 then 0.04 else 0), 2 * R * math.sin(span / cells / 2) + 0.08), Material = MAT.Fabric,
			Color = if k % 2 == 1 then RED else WHITE, Parent = kiosk })
	end
end
-- a wind sock on a pole by the front corner, blowing east (three stripes, smaller each)
do
	local px, pz = K.x0 - 4, K.z1 + 4
	local cf, s = box(px - 0.25, px + 0.25, FLOOR_TOP - 0.6, FLOOR_TOP + 16, pz - 0.25, pz + 0.25)
	L.part(with(GOLD, { Name = "SockPole", CFrame = cf, Size = s, Parent = kiosk }))
	for k = 0, 2 do
		local d = 1.6 - k * 0.35
		L.deco({ Name = "WindSock", Shape = Enum.PartType.Cylinder, CFrame = CF(px + 1.5 + k * 2.2, FLOOR_TOP + 15.2 - k * 0.3, pz), Size = V3(2.2, d, d),
			Material = MAT.Fabric, Color = if k % 2 == 0 then RGB(236, 112, 40) else WHITE, Parent = kiosk })
	end
end
-- crates behind the kiosk (solid: the car can bump them)
do
	for k, c in { { 2090, 4680, 4 }, { 2094.5, 4683, 3 }, { 2091, 4700, 3.5 } } do
		local h = c[3]
		L.part(with(WOOD, { Name = "Crate", CFrame = CF(c[1], LOT.ground + h / 2 - 0.05, c[2]) * CFrame.Angles(0, math.rad(k * 17), 0), Size = V3(h, h, h), Parent = kiosk }))
	end
end
kiosk:SetAttribute("MX", true)

-- THE RINGS
local ringsF = Instance.new("Folder")
ringsF.Name = "Rings"
ringsF.Parent = root
for i, r in data do
	local m = Instance.new("Model")
	m.Name = ("Ring%02d"):format(i)
	local rc = r.radius + RING_TUBE / 2
	local segLen = 2 * rc * math.tan(math.pi / RING_SEGMENTS) + 0.04
	for k = 0, RING_SEGMENTS - 1 do
		local a = (k + 0.5) / RING_SEGMENTS * 2 * math.pi
		L.lens({
			Name = "Ring", Size = V3(segLen, RING_TUBE, RING_TUBE * 1.25 + (if k % 2 == 1 then 0.08 else 0)),
			CFrame = r.cf * CF(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = if k % 2 == 0 then CYAN else WHITE, Parent = m,
		})
	end
	m.WorldPivot = r.cf
	m:SetAttribute("Radius", r.radius)
	m:SetAttribute("Index", i)
	CS:AddTag(m, "SkyRing")
	m.Parent = ringsF
end
root.Parent = land
C.waypoint("MX sky shop (apply)")
state.phase = "checks"
return done(("APPLIED into Map.MXLand.%s (before: %s)\n%s\n%s"):format(NAME, undone, table.concat(plan, "\n"), runChecks(root)))
