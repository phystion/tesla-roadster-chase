-- map-expansion/81_skydive_launch.lua (contract V2, SKYDIVE 2 2026-11-23: contracts/V2_skydive_overhaul.md; report reports/V2.md):
-- THE SKYDIVE'S TWO LAUNCH PADS AND ITS RINGS, RE-LAID. Everything it makes is in ONE folder: Map.MXLand.Skydive2.
--   Pads   one per row of SkydiveConfig.Launch.Pads (read from the PUSHED Shared modules, so the map and the server never
--          differ): a painted disc lying on the surface found there by a ray (the runway's deck; the islet's sand), its top
--          0.04 over it, NOT solid (the car drives on the deck under it: no step), not queried, no shadow: an orange disc, a
--          dark inner disc, a white up-arrow of two bars, the word SKYDIVE painted on it (a SurfaceGui), and over it a
--          BillboardGui sized in studs reading SKYDIVE with an up arrow (seen from the road; nothing a car can hit, nothing
--          that floats: it is a label, not a part). No Neon, no Light.
--   Rings  one Model per ring of Skydive.rings() (18: five stacks of three lying flat down the fall, three upright round the
--          islet): 12 lens segments each (the Sky Park's ring, as 31_skyshop.lua built them), the stacks cyan and white, the
--          canopy's three gold and white; not solid, not queried, no shadow; pivot = the ring's frame; attributes Radius,
--          Index, Stack; tag SkyRing (never StuntRing: RingService pays cash for those); ModelStreamingMode Persistent (a
--          diver 2,800 studs up has them on the client: SkydiveConfig.Stream).
--   The OLD rings (31_skyshop.lua's Map.MXLand.SkyShop.Rings, ten round the rock) go to ServerStorage.MXRemoved.Skydive2
--   (moved, not deleted; "undo" puts them back). 31_skyshop.lua "apply" would stand rings again from the same data inside
--   SkyShop: run this builder's "apply" after it.
-- C.run("81_skydive_launch.lua", mode): "dry" (the plan and what the place says at each spot; nothing written) | "apply"
-- (undo, build, then the checks) | "undo" | "check" (the checks on what stands). Region "sky" only: _G.MX_REGION = "sky".
-- Run it AFTER the push of fixes\stage_skydive2 (it reads the pads and the rings from the pushed modules).
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
assert(C.region == "sky", ("81_skydive_launch.lua builds in the sky region only: _G.MX_REGION = \"sky\" (the region is %s)"):format(tostring(C.region)))
local map = C.map
local L = C.lib()
local V3 = Vector3.new
local CF = CFrame.new
local RGB = Color3.fromRGB
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local NAME, REC = "Skydive2", "Skydive2"
local land = map:FindFirstChild("MXLand")
local state = { mode = mode, phase = "start", finished = false, result = nil :: string? }
_G.MX_Skydive2 = state
local function done(text: string): string
	state.result, state.finished, state.phase = text, true, "done"
	return text
end

local ORANGE, DARK, WHITE, CYAN, GOLD = RGB(255, 150, 60), RGB(44, 48, 56), RGB(240, 240, 236), RGB(95, 227, 255), RGB(240, 200, 80)
local RING_TUBE, RING_SEGMENTS = 2.6, 12
local made = 0
local function tick()
	made += 1
	if made % 60 == 0 then
		task.wait() -- (yields: Studio stays answering)
	end
end

----------------------------------------------------------------------------------------
-- THE DATA: the pushed Shared modules, required from a throw-away copy (in edit mode a plain require hands back a copy
-- cached before the last push: 66_quests_mx.lua's lesson)
----------------------------------------------------------------------------------------
local function data(): (any?, string?)
	local shared = RS:FindFirstChild("Shared")
	if not shared or not shared:FindFirstChild("SkydiveConfig") or not shared:FindFirstChild("Skydive") then
		return nil, "ReplicatedStorage.Shared.SkydiveConfig / Skydive are not in the place: push fixes\\stage_skydive2 first"
	end
	local tmp = Instance.new("Folder")
	tmp.Name = "__Skydive2Probe"
	shared.SkydiveConfig:Clone().Parent = tmp
	shared.Skydive:Clone().Parent = tmp
	tmp.Parent = RS
	local ok, res = pcall(function()
		local S = require(tmp.Skydive)
		local K = S.Config
		assert(K.Launch and K.Launch.Pads and S.ascent, "the pushed SkydiveConfig has no Launch block: it is the old one (push fixes\\stage_skydive2)")
		local paths = {}
		for i in K.Launch.Pads do
			local list = {}
			for k = 0, 60 do -- the first 6 s of the climb, every 0.1 s
				list[k + 1] = (S.ascent(i, k / 10, nil))
			end
			paths[i] = list
		end
		return { pads = K.Launch.Pads, apex = K.Launch.Apex, rings = S.rings(), paths = paths, islet = K.Land.Islet }
	end)
	tmp:Destroy()
	if not ok then
		return nil, "the pushed Skydive modules do not run: " .. tostring(res)
	end
	return res, nil
end

local function solidParams(): OverlapParams
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, n in { "Cars", "LocalTraffic", "LocalEffects" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(skip, f)
		end
	end
	local mine = land and land:FindFirstChild(NAME)
	if mine then
		table.insert(skip, mine)
	end
	op.FilterDescendantsInstances = skip
	op.RespectCanCollide = true
	return op
end

-- the surface under a pad's point: (y, what) by a ray from 6 over it
local function surface(p: Vector3): (number?, string)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	rp.IgnoreWater = true
	local skip: { Instance } = {}
	local mine = land and land:FindFirstChild(NAME)
	if mine then
		table.insert(skip, mine)
	end
	rp.FilterDescendantsInstances = skip
	local res = workspace:Raycast(p + V3(0, 6, 0), V3(0, -14, 0), rp)
	if not res then
		return nil, "nothing"
	end
	return res.Position.Y, res.Instance:GetFullName()
end

----------------------------------------------------------------------------------------
-- THE CHECKS (the place as it stands; `root` = Map.MXLand.Skydive2 or nil for a dry run)
----------------------------------------------------------------------------------------
local function runChecks(d: any, root: Instance?): (string, number)
	local out, fails = {}, 0
	local function need(ok: any, what: string, info: any?)
		if not ok then
			fails += 1
		end
		table.insert(out, (if ok then "ok   " else "FAIL ") .. what .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
	end
	local op = solidParams()
	for i, pad in d.pads do
		local y, what = surface(pad.pos)
		need(y ~= nil and math.abs((y :: number) - pad.pos.Y) <= 0.6, ("pad %d (%s): a surface under it at the data's height %.2f"):format(i, pad.id, pad.pos.Y),
			if y then ("%.2f on %s"):format(y, what) else what)
		-- flat: the surface at the disc's four edges within 0.3 of its middle
		local flat = true
		for _, o in { V3(pad.r - 1, 0, 0), V3(-pad.r + 1, 0, 0), V3(0, 0, pad.r - 1), V3(0, 0, -pad.r + 1) } do
			local ye = surface(pad.pos + o)
			if not ye or not y or math.abs(ye - (y :: number)) > 0.3 then
				flat = false
			end
		end
		need(flat, ("pad %d: its whole disc lies on one level surface"):format(i))
		-- nothing solid standing on it (a 14-tall box over the disc)
		local hits = {}
		for _, p in workspace:GetPartBoundsInBox(CF(pad.pos + V3(0, 8, 0)), V3(2 * pad.r, 14, 2 * pad.r), op) do
			if p ~= workspace.Terrain and #hits < 5 then
				table.insert(hits, p:GetFullName())
			end
		end
		need(#hits == 0, ("pad %d: nothing solid stands on it"):format(i), table.concat(hits, "; "))
		-- the climb's first 6 s: nothing solid within 14 studs of the line (a car is 16 long), no terrain across it
		local near, tried = {}, 0
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { workspace.Terrain }
		local path = d.paths[i]
		for k = 12, #path do -- (from 1.2 s: the car has left the deck it stood on)
			tried += 1
			for _, p in workspace:GetPartBoundsInRadius(path[k], 14, op) do
				if p ~= workspace.Terrain and #near < 5 then
					table.insert(near, ("%.1f s: %s"):format((k - 1) / 10, p:GetFullName()))
				end
			end
			if k > 12 and workspace:Raycast(path[k - 1], path[k] - path[k - 1], rp) and #near < 5 then
				table.insert(near, ("%.1f s: terrain"):format((k - 1) / 10))
			end
		end
		need(#near == 0, ("pad %d: the climb's first 6 s clear of everything solid (%d points)"):format(i, tried), table.concat(near, "; "))
	end
	-- the rings: nothing solid within 120 studs of any centre (the place as built)
	local close = {}
	for i, r in d.rings do
		for _, p in workspace:GetPartBoundsInRadius(r.pos, 120, op) do
			if p ~= workspace.Terrain and #close < 6 then
				table.insert(close, ("ring %d: %s"):format(i, p:GetFullName()))
			end
		end
	end
	need(#close == 0, ("nothing solid within 120 studs of any of the %d rings"):format(#d.rings), table.concat(close, "; "))
	if root then
		local padsF, ringsF = root:FindFirstChild("Pads"), root:FindFirstChild("Rings")
		need(padsF ~= nil and #padsF:GetChildren() == #d.pads, "one pad model per pad in the data", padsF and #padsF:GetChildren())
		local okPos, n = true, 0
		for i, r in d.rings do
			local m = ringsF and ringsF:FindFirstChild(("Ring%02d"):format(i))
			if m and m:IsA("Model") then
				n += 1
				local pv = m:GetPivot()
				if (pv.Position - r.pos).Magnitude > 0.05 or pv.LookVector:Dot(r.cf.LookVector) < 0.999 or m:GetAttribute("Radius") ~= r.radius then
					okPos = false
				end
			end
		end
		need(n == #d.rings, "one ring model per ring in the data", n)
		need(okPos, "every ring where the data says, facing its way, its radius")
		local parts, lights, solid, neon, scripts = 0, 0, 0, 0, 0
		for _, x in root:GetDescendants() do
			if x:IsA("BasePart") then
				parts += 1
				if x.CanCollide or x.CanQuery or x.CanTouch or not x.Anchored then
					solid += 1
				end
				if x.Material == Enum.Material.Neon then
					neon += 1
				end
			elseif x:IsA("Light") then
				lights += 1
			elseif x:IsA("LuaSourceContainer") then
				scripts += 1
			end
		end
		need(solid == 0, "every part anchored, not solid, not queried, not touched", solid)
		need(neon == 0 and lights == 0 and scripts == 0, "no Neon, no Light, no script", ("%d / %d / %d"):format(neon, lights, scripts))
		table.insert(out, ("     %d parts in Map.MXLand.%s"):format(parts, NAME))
		local old = land and land:FindFirstChild("SkyShop") and land.SkyShop:FindFirstChild("Rings")
		need(old == nil, "the old rings (Map.MXLand.SkyShop.Rings) are out of the map", old and #old:GetChildren())
	end
	return table.concat(out, "\n"), fails
end

----------------------------------------------------------------------------------------
-- UNDO
----------------------------------------------------------------------------------------
local function undo(): string
	local gone, back = 0, 0
	local mine = land and land:FindFirstChild(NAME)
	if mine then
		gone = #mine:GetDescendants()
		mine:Destroy()
	end
	for _, x in C.removed(REC):GetChildren() do
		if x:GetAttribute("MXParent") then
			C.putBack(x)
			back += 1
		end
	end
	return ("%d instances of Map.MXLand.%s removed, %d things put back from ServerStorage.MXRemoved.%s"):format(gone, NAME, back, REC)
end

if mode == "undo" then
	C.waypoint("Before MX skydive launch (undo)")
	local text = undo()
	C.waypoint("MX skydive launch (undo)")
	return done("UNDONE: " .. text)
end

local d, why = data()
if not d then
	return done("REFUSED, NOTHING WRITTEN: " .. tostring(why))
end
if mode == "check" then
	local root = land and land:FindFirstChild(NAME)
	local text, fails = runChecks(d, root)
	return done(("CHECK (%s): %d failed\n%s"):format(if root then "what stands" else "NOTHING STANDS: the place only", fails, text))
end

local plan = {}
for i, pad in d.pads do
	local y, what = surface(pad.pos)
	table.insert(plan, ("pad %d \"%s\" at (%.0f, %.2f, %.0f), radius %s: the place's surface there %s"):format(i, pad.id, pad.pos.X, pad.pos.Y, pad.pos.Z, tostring(pad.r),
		if y then ("%.2f (%s)"):format(y, what) else "NOT FOUND"))
end
table.insert(plan, ("the apex (%.0f, %.0f, %.0f); %d rings"):format(d.apex.X, d.apex.Y, d.apex.Z, #d.rings))
for i, r in d.rings do
	table.insert(plan, ("ring %2d (stack %d) at (%.0f, %.0f, %.0f) facing (%.2f, %.2f, %.2f), radius %s"):format(i, r.stack, r.pos.X, r.pos.Y, r.pos.Z,
		r.cf.LookVector.X, r.cf.LookVector.Y, r.cf.LookVector.Z, tostring(r.radius)))
end
if mode == "dry" then
	local text, fails = runChecks(d, nil)
	return done(("DRY RUN, NOTHING WRITTEN (%d of the place's checks failed)\n%s\n%s"):format(fails, table.concat(plan, "\n"), text))
end

----------------------------------------------------------------------------------------
-- BUILD
----------------------------------------------------------------------------------------
assert(land, "Map.MXLand does not stand")
for i, pad in d.pads do
	local y = surface(pad.pos)
	if not y then
		return done(("REFUSED, NOTHING WRITTEN: no surface under pad %d (%s) at (%.0f, %.0f): the data and the place differ\n%s"):format(i, pad.id, pad.pos.X, pad.pos.Z,
			table.concat(plan, "\n")))
	end
end
state.phase = "build"
C.waypoint("Before MX skydive launch (apply)")
local undone = undo()
local root = Instance.new("Folder")
root.Name = NAME
local padsF = Instance.new("Folder")
padsF.Name = "Pads"
padsF.Parent = root

local function paint(props: any): BasePart
	props.Material = Enum.Material.SmoothPlastic
	props.TopSurface, props.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	props.CanTouch = false
	props.Anchored = true
	tick()
	return L.deco(props)
end
local function word(parent: Instance, adornee: BasePart?, size: number)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "SKYDIVE"
	t.Font = Enum.Font.Michroma
	t.TextScaled = true
	t.TextColor3 = WHITE
	t.TextStrokeColor3 = DARK
	t.TextStrokeTransparency = 0.2
	t.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = t
end
for i, pad in d.pads do
	local y = surface(pad.pos) :: number
	local m = Instance.new("Model")
	m.Name = ("Pad_%s"):format(pad.id)
	-- a disc = a Cylinder lying flat (its axis, X, turned upright)
	local function disc(name: string, r: number, lift: number, color: Color3): BasePart
		return paint({ Name = name, Shape = Enum.PartType.Cylinder, Size = V3(0.2, 2 * r, 2 * r), Color = color,
			CFrame = CF(pad.pos.X, y + lift - 0.1, pad.pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Parent = m })
	end
	local base = disc("Pad", pad.r, 0.04, ORANGE)
	disc("Inner", pad.r - 1.6, 0.08, DARK)
	-- the up-arrow: two bars meeting at a point, toward the apex over the ground
	local to = V3(d.apex.X - pad.pos.X, 0, d.apex.Z - pad.pos.Z).Unit
	local at = V3(pad.pos.X, y + 0.11, pad.pos.Z)
	local face = CFrame.lookAt(at, at + to)
	for _, s in { 1, -1 } do
		paint({ Name = "Arrow", Size = V3(1.3, 0.06, pad.r * 0.9), Color = WHITE,
			CFrame = face * CF(s * pad.r * 0.22, 0, -pad.r * 0.12) * CFrame.Angles(0, math.rad(s * 38), 0), Parent = m })
	end
	-- the word painted on the pad (read from behind the arrow), and the label over it (studs-sized)
	local plate = paint({ Name = "Word", Size = V3(pad.r * 1.3, 0.06, pad.r * 0.34), Color = DARK, Transparency = 1, CFrame = face * CF(0, 0, pad.r * 0.55), Parent = m })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 24
	sg.LightInfluence = 0.3
	sg.MaxDistance = 300
	sg.Parent = plate
	word(sg, plate, 200)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Size = UDim2.fromScale(18, 4.5) -- (studs)
	bb.StudsOffsetWorldSpace = V3(0, 15, 0)
	bb.MaxDistance = 700
	bb.LightInfluence = 0
	bb.Adornee = base
	bb.Parent = base
	word(bb, nil, 96)
	m.WorldPivot = CF(pad.pos.X, y, pad.pos.Z)
	m:SetAttribute("Pad", i)
	m:SetAttribute("Radius", pad.r)
	m:SetAttribute("MX", true)
	m.Parent = padsF
end

-- THE RINGS
local ringsF = Instance.new("Folder")
ringsF.Name = "Rings"
ringsF.Parent = root
for i, r in d.rings do
	local m = Instance.new("Model")
	m.Name = ("Ring%02d"):format(i)
	local rc = r.radius + RING_TUBE / 2
	local segLen = 2 * rc * math.tan(math.pi / RING_SEGMENTS) + 0.04
	local main = if r.stack >= 6 then GOLD else CYAN
	for k = 0, RING_SEGMENTS - 1 do
		local a = (k + 0.5) / RING_SEGMENTS * 2 * math.pi
		tick()
		local seg = L.lens({
			Name = "Ring", Size = V3(segLen, RING_TUBE, RING_TUBE * 1.25 + (if k % 2 == 1 then 0.08 else 0)),
			CFrame = r.cf * CF(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = if k % 2 == 0 then main else WHITE, Parent = m,
		})
		seg.CanTouch = false
		seg.Anchored = true
	end
	m.WorldPivot = r.cf
	m:SetAttribute("Radius", r.radius)
	m:SetAttribute("Index", i)
	m:SetAttribute("Stack", r.stack)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	CS:AddTag(m, "SkyRing")
	m.Parent = ringsF
end
-- the old rings out of the map (kept)
local old = land:FindFirstChild("SkyShop") and land.SkyShop:FindFirstChild("Rings")
local took = 0
if old then
	took = #old:GetChildren()
	C.takeOut(old, REC)
end
root.Parent = land
C.waypoint("MX skydive launch (apply)")
state.phase = "checks"
task.wait(0.2) -- (queries see parts made a moment ago only after a step)
local text, fails = runChecks(d, root)
return done(("APPLIED into Map.MXLand.%s (before: %s; the old Rings folder with %d rings taken out)\n%s\nCHECKS: %d failed\n%s"):format(NAME, undone, took,
	table.concat(plan, "\n"), fails, text))
