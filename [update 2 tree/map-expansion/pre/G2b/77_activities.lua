-- map-expansion/77_activities.lua (contract G2, 2026-11-23: contracts/G2_things_to_do.md, reports/G2.md): THE THINGS TO DO
-- WITH THE CAR, built. Every place comes from tools/g2_data/parts.json (tools/g2_design.py --write: the same design that
-- wrote the rules' rows into fixes/stage_activities/src/Shared/Activities.lua), so the parts and the rules agree.
--   local C = loadstring(game:GetService("HttpService"):GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/common.lua", true))()
--   return C.run("77_activities.lua", mode, opt)      opt = { kind = "trial" | "golf" | "bowl" | "pad" | "updraft" | "orbs" |
--                                                     "campus" | "labs", id = "PAD_MESA" | { ids } } (none: every place)
--   "dry"   every chosen place built into a folder that is never parented: parts and lights per place (kit buildings by
--           Kit.estimate), nothing written
--   "apply" in the background (poll _G.MX_Activities): each chosen place (its own "undo" first, so applying again
--           replaces it): the groves' trees and rocks inside its footprints moved out (kept), the updraft pits dug (the
--           ground kept), its parts, rings (StuntRing models), fans (MXSpin), lamps (C.lamp), kit buildings
--           (78_citykit.lua's Kit.build), arcs (Beams), signs and boards (SurfaceGuis; a board is tagged ActivityBoard),
--           the game's own boost pads (cloned from Map.LoopBoosts), an updraft's rising air (ParticleEmitter), then any
--           ground over its flat decks cut away (kept). Waypoints before and after.
--   "undo"  the chosen places' folders gone, their ground pasted back newest first, what was moved put back
--   "check" read only, the chosen places that stand: counts (parts, lights; the most of ours within 1,024 of a place),
--           every prop crashable, nothing floating, no ground over a deck, nothing of ours in a road's deck box, nothing
--           foreign in a footprint, no quest person within 60, every launch arc clear, the sky climb's pylons standing
-- OWNS Map.MXLand.Activities.<id> (everything but buildings), Map.MXBuildings.Activities.<id> (kit buildings: solid,
-- anchored; RideWall once 80_ridewalls.lua MORE has { "MXBuildings", "Activities" }); records in
-- ServerStorage.MXRemoved.Activities_<id> (TerrainRegions with Corner and Order; moved things with MXParent).
-- After "apply": build/map/breakables.lua (the props: Kind Fence / Crate / Cone), 80_ridewalls.lua (with the MORE row).
local C, mode, opt = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
opt = opt or {}
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local T = workspace.Terrain
local V3 = Vector3.new
local UP = Vector3.yAxis
local DRY = mode == "dry"
local TAG = "activities" -- (attribute MX on what this makes)

local DATA = HttpService:JSONDecode(C.fetch(C.BASE .. "tools/g2_data/parts.json"))
assert(type(DATA) == "table" and type(DATA.places) == "table", "tools/g2_data/parts.json: no places")

local function v3(t: any): Vector3
	return V3(t[1], t[2], t[3])
end

-- the chosen places
local chosen = {}
do
	local ids = nil
	if type(opt.id) == "string" then
		ids = { [opt.id] = true }
	elseif type(opt.id) == "table" then
		ids = {}
		for _, id in opt.id do
			ids[id] = true
		end
	end
	for _, pl in DATA.places do
		local ok = true
		if ids then
			ok = ids[pl.id] == true
		elseif opt.kind == "labs" then
			ok = string.sub(pl.id, 1, 4) == "LABS"
		elseif opt.kind then
			ok = pl.kind == opt.kind
		end
		if ok then
			table.insert(chosen, pl)
		end
	end
	assert(#chosen > 0, "no place matches " .. HttpService:JSONEncode(opt))
end

local function landRoot(): Instance
	return L.folder(L.folder(map, "MXLand"), "Activities")
end
local function buildRoot(): Instance
	return L.folder(L.folder(map, "MXBuildings"), "Activities")
end
local function heldName(id: string): string
	return "Activities_" .. id
end
local function placeLand(id: string): Instance?
	local m = map:FindFirstChild("MXLand")
	local a = m and m:FindFirstChild("Activities")
	return a and a:FindFirstChild(id)
end
local function placeBuild(id: string): Instance?
	local m = map:FindFirstChild("MXBuildings")
	local a = m and m:FindFirstChild("Activities")
	return a and a:FindFirstChild(id)
end

----------------------------------------------------------------------------------------
-- UNDO (one place)
----------------------------------------------------------------------------------------
local function undoPlace(id: string): string
	local n = 0
	for _, f in { placeLand(id), placeBuild(id) } do
		if f then
			f:Destroy()
			n += 1
		end
	end
	local removed = SS:FindFirstChild("MXRemoved")
	local held = removed and removed:FindFirstChild(heldName(id))
	local pasted, back = 0, 0
	if held then
		local list = {}
		for _, c in held:GetChildren() do
			if c:IsA("TerrainRegion") then
				table.insert(list, c)
			end
		end
		table.sort(list, function(a, b)
			return a:GetAttribute("Order") > b:GetAttribute("Order")
		end)
		for _, tr in list do
			local c = tr:GetAttribute("Corner")
			T:PasteRegion(tr :: any, Vector3int16.new(c.X, c.Y, c.Z), true)
			tr:Destroy()
			pasted += 1
		end
		for _, c in held:GetChildren() do
			if c:GetAttribute("MXParent") then
				C.putBack(c)
				back += 1
			end
		end
		if #held:GetChildren() == 0 then
			held:Destroy()
		end
	end
	return ("%s: %d folders removed, %d ground boxes pasted back, %d things put back"):format(id, n, pasted, back)
end

if mode == "undo" then
	C.waypoint("Before activities (undo)")
	local lines = {}
	for _, pl in chosen do
		table.insert(lines, undoPlace(pl.id))
	end
	for _, root in { map:FindFirstChild("MXLand"), map:FindFirstChild("MXBuildings") } do
		local a = root and root:FindFirstChild("Activities")
		if a and #a:GetChildren() == 0 then
			a:Destroy()
		end
	end
	C.waypoint("Activities (undo)")
	return table.concat(lines, "\n")
end

----------------------------------------------------------------------------------------
-- PIECES
----------------------------------------------------------------------------------------
local MATS: { [string]: Enum.Material } = {}
local function matOf(name: string): Enum.Material
	local m = MATS[name]
	if m then
		return m
	end
	local ok, res = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	m = if ok and res then res else Enum.Material.SmoothPlastic
	MATS[name] = m
	return m
end
local CLASS = { B = "Part", W = "WedgePart", C = "Part", S = "Part" }
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
-- the groups whose flat-topped parts are driven on (tools/g2_*.py: Deck = the tracks' decks, Pad = the plates and run-ups,
-- Landing = the landing decks and targets, Paving = aprons and plazas ...)
local DECK_GROUPS = { Paving = true, Deck = true, Lane = true, Golf = true, MagRoll = true, Pad = true, Landing = true, ZeroG = true, Cannon = true }

local counts = { parts = 0, lights = 0, kits = 0, kitParts = 0, rings = 0, fans = 0, lamps = 0, beams = 0, signs = 0, pads = 0, digs = 0, moved = 0,
	cleared = 0, fx = 0, skipped = {} }
local perPlace: { [string]: { parts: number, lights: number } } = {}
local function skip(why: string)
	counts.skipped[why] = (counts.skipped[why] or 0) + 1
end
local function addCount(id: string, parts: number, lights: number)
	local pp = perPlace[id] or { parts = 0, lights = 0 }
	pp.parts += parts
	pp.lights += lights
	perPlace[id] = pp
	counts.parts += parts
	counts.lights += lights
end

local made = 0
local function breathe()
	made += 1
	if made % 150 == 0 then
		task.wait()
	end
end

local function makePart(r: any, parent: Instance): BasePart
	local p = Instance.new(CLASS[r.k] or "Part")
	if r.k == "C" then
		(p :: Part).Shape = Enum.PartType.Cylinder
	elseif r.k == "S" then
		(p :: Part).Shape = Enum.PartType.Ball
	end
	for _, f in FACES do
		(p :: any)[f] = Enum.SurfaceType.Smooth
	end
	p.Name = r.n
	p.Size = v3(r.s)
	p.CFrame = CFrame.fromMatrix(v3(r.p), v3(r.x), v3(r.y))
	p.Color = Color3.fromRGB(r.c[1], r.c[2], r.c[3])
	p.Material = matOf(r.m)
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = r.sh ~= 0
	if r.t then
		p.Transparency = r.t
	end
	if r.cc == 0 then
		p.CanCollide = false
	end
	if r.q == 0 then
		p.CanQuery = false
	end
	if r.prop then
		-- crashable: one part, through for cars until the breakables pass gives it its hit numbers (Kind is read there)
		p.CanCollide = false
		p.CanQuery = true
		p.CanTouch = true
		CS:AddTag(p, "Breakable")
		p:SetAttribute("Kind", r.prop)
	end
	for _, t in r.tags or {} do
		CS:AddTag(p, t)
	end
	for k, v in r.at or {} do
		if type(v) == "table" then
			p:SetAttribute(k, v3(v))
		else
			p:SetAttribute(k, v)
		end
	end
	p:SetAttribute("MX", TAG)
	p.Parent = parent
	breathe()
	return p
end

local function sub(parent: Instance, name: string?): Instance
	return L.folder(parent, name or "Parts")
end

-- the game's own boost pad (a Model of Map.LoopBoosts: plate `BoostPad` + six `Chevron`s), as 68_rural_places.lua finds it
local PAD
do
	local lb = map:FindFirstChild("LoopBoosts")
	local any
	for _, m in (if lb then lb:GetChildren() else {}) do
		local plate = m:IsA("Model") and m:FindFirstChild("BoostPad")
		if not (plate and plate:IsA("BasePart")) then
			continue
		end
		local chev = 0
		for _, q in m:GetChildren() do
			if q.Name == "Chevron" and q:IsA("BasePart") then
				chev += 1
			end
		end
		any = any or m
		if chev == 6 and math.abs(plate.Size.X - 20) < 0.5 and math.abs(plate.Size.Z - 26) < 0.5 then
			PAD = m
			break
		end
	end
	PAD = PAD or any
end

local Kit = nil
local function kit(): any
	if Kit == nil then
		local ok, k = pcall(C.run, "78_citykit.lua", "lib")
		Kit = if ok and type(k) == "table" then k else false
		if not ok then
			warn("[77_activities] the city kit did not load: " .. tostring(k))
		end
	end
	return Kit or nil
end

-- a ground box kept before this run changes it (Terrain:CopyRegion; attributes Corner and Order)
local order = 0
local function keepGround(id: string, region: Region3)
	local held = C.removed(heldName(id))
	local corner = region.CFrame.Position - region.Size / 2
	local c0 = V3(math.floor(corner.X / 4 + 0.5), math.floor(corner.Y / 4 + 0.5), math.floor(corner.Z / 4 + 0.5))
	local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(c0.X, c0.Y, c0.Z),
		Vector3int16.new(c0.X + region.Size.X // 4 - 1, c0.Y + region.Size.Y // 4 - 1, c0.Z + region.Size.Z // 4 - 1)))
	order += 1
	copy.Name = ("G%05d"):format(order)
	copy:SetAttribute("Corner", c0)
	copy:SetAttribute("Order", order) -- (a place's records are all one run's: "apply" pastes the old ones back first)
	copy.Parent = held
end

-- an oriented box's axis-aligned bounds as a Region3 on the 4-stud grid (+ pad)
local function boxRegion(cf: CFrame, size: Vector3, padBy: number): Region3
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf:PointToWorldSpace(V3(sx * hx, sy * hy, sz * hz))
				lo = lo:Min(p)
				hi = hi:Max(p)
			end
		end
	end
	return Region3.new(lo - V3(padBy, padBy, padBy), hi + V3(padBy, padBy, padBy)):ExpandToGrid(4)
end

-- (x, z) inside a polygon of { x, z } corners grown by g
local function inPoly(pts: { any }, x: number, z: number, g: number): boolean
	local n = #pts
	local cx, cz = 0, 0
	for _, q in pts do
		cx += q[1]
		cz += q[2]
	end
	cx /= n
	cz /= n
	local inside = false
	for i = 1, n do
		local a, b = pts[i], pts[(i % n) + 1]
		local da = math.max(1, math.sqrt((a[1] - cx) ^ 2 + (a[2] - cz) ^ 2))
		local db = math.max(1, math.sqrt((b[1] - cx) ^ 2 + (b[2] - cz) ^ 2))
		local ax, az = a[1] + (a[1] - cx) / da * g, a[2] + (a[2] - cz) / da * g
		local bx, bz = b[1] + (b[1] - cx) / db * g, b[2] + (b[2] - cz) / db * g
		if (az > z) ~= (bz > z) and x < ax + (z - az) * (bx - ax) / (bz - az) then
			inside = not inside
		end
	end
	return inside
end
local function inPrints(pl: any, x: number, z: number, g: number): boolean
	for _, pr in pl.prints or {} do
		if inPoly(pr.pts, x, z, g) then
			return true
		end
	end
	return false
end

-- the groves' trees and rocks (Map.MXLand.Rural and its folders) standing inside the place's footprints: out, kept
local TREEISH = { Tree1 = true, Tree3 = true, Palm = true, Pine1 = true, Pine2 = true, Rock = true, Boulder = true, Bush = true }
local function treeish(name: string): boolean
	return TREEISH[name] == true or string.match(name, "^Rock") ~= nil or string.match(name, "^Tree") ~= nil or string.match(name, "^Pine") ~= nil
end
local groveList: { Instance }? = nil
local function groveThings(): { Instance }
	if groveList then
		return groveList
	end
	local list = {}
	local land = map:FindFirstChild("MXLand")
	local rural = land and land:FindFirstChild("Rural")
	for _, d in (if rural then rural:GetDescendants() else {}) do
		if (d:IsA("Model") or d:IsA("BasePart")) and treeish(d.Name) then
			-- (only the outermost: a tree's parts go with it)
			local top = d.Parent
			if top and top:IsA("Model") and treeish(top.Name) then
				continue
			end
			table.insert(list, d)
		end
	end
	groveList = list
	return list
end
local function clearGroves(pl: any): number
	local n = 0
	for _, d in groveThings() do
		if not d.Parent or d:IsDescendantOf(SS) then
			continue
		end
		local p = if d:IsA("Model") then d:GetPivot().Position else (d :: BasePart).Position
		if inPrints(pl, p.X, p.Z, 6) then
			if not DRY then
				C.takeOut(d, heldName(pl.id))
			end
			n += 1
		end
	end
	return n
end

----------------------------------------------------------------------------------------
-- BUILD one place
----------------------------------------------------------------------------------------
local function lightsIn(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("Light") then
			n += 1
		end
	end
	return n
end

local function partsIn(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function attachAt(parent: BasePart, pos: Vector3, axis: Vector3): Attachment
	local a = Instance.new("Attachment")
	local x = axis.Unit
	local up = UP - x * x:Dot(UP)
	if up.Magnitude < 1e-3 then
		up = Vector3.zAxis - x * x:Dot(Vector3.zAxis)
	end
	a.Parent = parent
	a.WorldCFrame = CFrame.fromMatrix(pos, x, up.Unit)
	return a
end

local function buildPlace(pl: any, state: any)
	local id = pl.id
	local landF = if DRY then Instance.new("Folder") else L.folder(landRoot(), id, true)
	landF.Name = id
	landF:SetAttribute("Activity", pl.id)
	landF:SetAttribute("Kind", pl.kind)
	local buildF = if DRY then Instance.new("Folder") else nil
	local partsByName: { [string]: { BasePart } } = {}
	-- 1. trees and rocks of the groves out of the footprints
	counts.moved += clearGroves(pl)
	-- 2. the updraft pits
	for _, dg in pl.digs or {} do
		local c, size = v3(dg.c), v3(dg.size)
		local u = v3(dg.axes[1])
		local cf = CFrame.fromMatrix(c, u, UP)
		if not DRY then
			keepGround(id, boxRegion(cf, size, 4))
			T:FillBlock(cf, size, Enum.Material.Air)
		end
		counts.digs += 1
	end
	-- 3. the parts
	for _, r in pl.parts do
		local p = makePart(r, sub(landF, r.g))
		partsByName[r.n] = partsByName[r.n] or {}
		table.insert(partsByName[r.n], p)
	end
	-- 4. rings (StuntRing models: pivot = the centre, LookVector through it; Radius)
	for _, rg in pl.rings or {} do
		local m = Instance.new("Model")
		m.Name = rg.name
		for _, r in rg.parts do
			makePart(r, m)
		end
		local c = v3(rg.centre)
		m.WorldPivot = CFrame.lookAt(c, c + v3(rg.look))
		m:SetAttribute("Radius", rg.radius)
		m:SetAttribute("MX", TAG)
		if rg.stunt then
			CS:AddTag(m, "StuntRing")
		end
		m.Parent = sub(landF, rg.group or "Rings")
		counts.rings += 1
	end
	-- 5. fans (MXSpin: SpinController turns them about the pivot's Y)
	for i, fn in pl.fans or {} do
		local m = Instance.new("Model")
		m.Name = "Fan" .. i
		for _, r in fn.parts do
			makePart(r, m)
		end
		m.WorldPivot = CFrame.new(v3(fn.pivot))
		m:SetAttribute("SpinSpeed", fn.speed or 5)
		m:SetAttribute("MX", TAG)
		CS:AddTag(m, "MXSpin")
		m.Parent = sub(landF, "Fan")
		counts.fans += 1
	end
	-- 6. lamps (the highways' 3-part lamp with one SpotLight)
	for _, lp in pl.lamps or {} do
		local m = C.lamp(sub(landF, "Lamps"), v3(lp.at), v3(lp.inward), { height = lp.height or 22, arm = lp.arm or 8, name = "ActivityLamp" })
		m:SetAttribute("MX", TAG)
		counts.lamps += 1
	end
	-- 7. arcs: a Beam along the launch's flight (a cubic curve from the plate to the touchdown)
	for i, bm in pl.beams or {} do
		local p0, p3 = v3(bm.p0), v3(bm.p3)
		local anchor = Instance.new("Part")
		anchor.Name = "ArcAnchor" .. i
		anchor.Size = V3(1, 1, 1)
		anchor.CFrame = CFrame.new(p0)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor:SetAttribute("MX", TAG)
		anchor.Parent = sub(landF, bm.group or "Arc")
		local a0 = attachAt(anchor, p0, v3(bm.d0))
		local a1 = attachAt(anchor, p3, v3(bm.d1))
		local beam = Instance.new("Beam")
		beam.Name = "Arc"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.CurveSize0 = bm.c0
		beam.CurveSize1 = bm.c1
		beam.Segments = 24
		beam.Width0 = 1.6
		beam.Width1 = 1.6
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		local col = Color3.fromRGB(bm.color[1], bm.color[2], bm.color[3])
		beam.Color = ColorSequence.new(col)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 0.25) })
		beam.Parent = anchor
		counts.beams += 1
	end
	-- 8. signs and boards (a SurfaceGui on the front face; a board's lower part is the client's list of best times)
	for _, sg in pl.signs or {} do
		local best, bd = nil, math.huge
		for _, p in partsByName[sg.part] or {} do
			local d = (p.Position - v3(sg.at)).Magnitude
			if d < bd then
				best, bd = p, d
			end
		end
		if not best then
			skip("sign part not found")
			continue
		end
		local gui = Instance.new("SurfaceGui")
		gui.Name = "SignText"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0
		gui.MaxDistance = 600
		local t = Instance.new("TextLabel")
		t.Name = "Title"
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.Michroma
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(sg.color[1], sg.color[2], sg.color[3])
		t.Text = sg.text
		if sg.board then
			t.Position = UDim2.fromScale(0.05, 0.04)
			t.Size = UDim2.fromScale(0.9, 0.22)
			local line = Instance.new("Frame")
			line.Name = "Rule"
			line.BorderSizePixel = 0
			line.BackgroundColor3 = t.TextColor3
			line.BackgroundTransparency = 0.5
			line.Position = UDim2.fromScale(0.05, 0.275)
			line.Size = UDim2.fromScale(0.9, 0.008)
			line.Parent = gui
			CS:AddTag(best, "ActivityBoard")
			best:SetAttribute("ActivityBoard", pl.id)
		else
			t.Position = UDim2.fromScale(0.04, 0.1)
			t.Size = UDim2.fromScale(0.92, 0.8)
		end
		t.Parent = gui
		gui.Parent = best
		counts.signs += 1
	end
	-- 9. the game's own boost pads (the mag roll's lead-in, the rail cannon's rail)
	for i, bp in pl.boostPads or {} do
		if not PAD then
			skip("no pad Model in Map.LoopBoosts")
			break
		end
		local plate0 = PAD:FindFirstChild("BoostPad") :: BasePart
		local surf0 = plate0.CFrame * CFrame.new(0, -plate0.Size.Y / 2 - 0.01, 0)
		local rel = surf0:Inverse() * PAD:GetPivot()
		local dir = v3(bp.l).Unit
		local across = V3(dir.X, 0, dir.Z).Unit:Cross(UP)
		local up = across:Cross(dir).Unit
		if up.Y < 0 then
			up = -up
		end
		local top = v3(bp.p)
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
			end
		end
		m.Parent = sub(landF, "Boosts")
		counts.pads += 1
	end
	-- 10. an updraft's rising air (streaks off the grille up the column; no light)
	if pl.fx then
		local fx = Instance.new("Part")
		fx.Name = "UpdraftAir"
		fx.Size = V3(40, 1, 40)
		fx.CFrame = CFrame.new(v3(pl.fx.p))
		fx.Transparency = 1
		fx.Anchored = true
		fx.CanCollide = false
		fx.CanQuery = false
		fx.CanTouch = false
		fx.CastShadow = false
		fx:SetAttribute("MX", TAG)
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Streaks"
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Speed = NumberRange.new(70, 95)
		pe.Lifetime = NumberRange.new(pl.fx.h / 95, pl.fx.h / 75)
		pe.Rate = 26
		pe.SpreadAngle = Vector2.new(3, 3)
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel
		pe.Squash = NumberSequence.new(-2.5)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.25) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(0.8, 0.7), NumberSequenceKeypoint.new(1, 1) })
		pe.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
		pe.LightEmission = 0.4
		pe.LightInfluence = 0.6
		pe.Parent = fx
		fx.Parent = sub(landF, "Fan")
		counts.fx += 1
	end
	if not DRY then
		landF.Parent = landRoot()
	end
	local landParts, landLights = partsIn(landF), lightsIn(landF)
	addCount(id, landParts, landLights)
	-- 11. kit buildings (78_citykit.lua)
	for _, kt in pl.kits or {} do
		local K = kit()
		if not K then
			skip("the city kit did not load")
			continue
		end
		local spec = { name = kt.name, w = kt.w, d = kt.d, storeys = kt.storeys, style = kt.style, look = kt.look, roof = kt.roof, doors = kt.doors,
			garage = kt.garage, seed = kt.seed }
		if not K.Looks[spec.look] then
			skip("kit look " .. tostring(spec.look) .. " (town used)")
			spec.look = "town"
		end
		local at, front = v3(kt.at), v3(kt.front)
		if DRY then
			local ok, n = pcall(K.estimate, spec)
			if ok then
				addCount(id, n, 0)
				counts.kitParts += n
			else
				skip("Kit.estimate failed")
			end
		else
			buildF = buildF or L.folder(buildRoot(), id, true)
			local ok, model, info = pcall(K.build, spec)
			if ok and model then
				model:PivotTo(CFrame.lookAt(at, at + V3(front.X, 0, front.Z)))
				model:SetAttribute("MX", TAG)
				model:SetAttribute("Activity", id)
				model.Parent = buildF
				addCount(id, info.parts, 0)
				counts.kitParts += info.parts
			else
				skip("Kit.build failed: " .. tostring(model))
			end
		end
		counts.kits += 1
		task.wait()
	end
	if DRY then
		landF:Destroy()
		if buildF then
			buildF:Destroy()
		end
	end
	state.done += 1
	state.at = id
end

-- 12. (after a place stands) any ground over its flat decks cut away: the columns over each flat-topped deck part
-- (UpVector up, groups DECK_GROUPS) where a ray from 30 over the top meets the ground before the deck (kept first)
local rayT = RaycastParams.new()
rayT.FilterType = Enum.RaycastFilterType.Include
rayT.FilterDescendantsInstances = { T }
rayT.IgnoreWater = true
local function groundOver(p: BasePart): boolean
	local cf, s = p.CFrame, p.Size
	if cf.UpVector.Y < 0.95 or s.X < 2 or s.Z < 2 then
		return false
	end
	for _, f in { { 0, 0 }, { -0.42, -0.42 }, { 0.42, -0.42 }, { -0.42, 0.42 }, { 0.42, 0.42 } } do
		local top = cf:PointToWorldSpace(V3(f[1] * s.X, s.Y / 2, f[2] * s.Z))
		local r = workspace:Raycast(top + UP * 30, -UP * 29.9, rayT)
		if r then
			return true
		end
	end
	return false
end
local function clearOverDecks(pl: any): number
	local f = placeLand(pl.id)
	if not f then
		return 0
	end
	local n = 0
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") and d.Parent and DECK_GROUPS[d.Parent.Name] and d.CanCollide and groundOver(d) then
			local cf, s = d.CFrame, d.Size
			local boxCf = cf * CFrame.new(0, s.Y / 2 + 20.05, 0)
			local boxSize = V3(s.X + 1, 40, s.Z + 1)
			keepGround(pl.id, boxRegion(boxCf, boxSize, 2))
			-- (2026-11-23, the coordinator, after the first build left ground 1 .. 2.7 over five decks: an Air fill over
			-- the deck's top cannot clear it. Terrain's surface stands at its top solid cell's bottom + (occupancy + 0.5)
			-- x 4, up to 2 studs inside the empty cell above. So: each column under the deck (+2) gets its surface cell
			-- written for a ground 0.5 under the deck's top, everything above it Air; flat decks only (groundOver's).)
			do
				local top = cf.Position.Y + s.Y / 2
				local target = top - 0.5
				local b = 4 * math.floor((target - 2) / 4)
				local occT = math.max((target - b) / 4 - 0.5, 0.02)
				local hx, hz = s.X / 2 + 2, s.Z / 2 + 2
				local lo, hi = V3(math.huge, 0, math.huge), V3(-math.huge, 0, -math.huge)
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = cf:PointToWorldSpace(V3(sx * hx, 0, sz * hz))
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
				local reg = Region3.new(V3(lo.X, b - 4, lo.Z), V3(hi.X, b + 44, hi.Z)):ExpandToGrid(4)
				local mats, occ = T:ReadVoxels(reg, 4)
				local origin = reg.CFrame.Position - reg.Size / 2
				local kb = math.floor((b - origin.Y) / 4 + 0.5) + 1
				for x = 1, occ.Size.X do
					for z = 1, occ.Size.Z do
						local lp = cf:PointToObjectSpace(V3(origin.X + (x - 0.5) * 4, top, origin.Z + (z - 0.5) * 4))
						if math.abs(lp.X) <= hx and math.abs(lp.Z) <= hz then
							local high = false
							for y = kb + 1, occ.Size.Y do
								if occ[x][y][z] > 0 and mats[x][y][z] ~= Enum.Material.Water then
									high = true
								end
							end
							if high or (occ[x][kb][z] > occT and mats[x][kb][z] ~= Enum.Material.Water) then
								for y = kb + 1, occ.Size.Y do
									if mats[x][y][z] ~= Enum.Material.Water then
										mats[x][y][z] = Enum.Material.Air
										occ[x][y][z] = 0
									end
								end
								if mats[x][kb][z] == Enum.Material.Air or mats[x][kb][z] == Enum.Material.Water then
									mats[x][kb][z] = if kb > 1 and mats[x][kb - 1][z] ~= Enum.Material.Air then mats[x][kb - 1][z] else Enum.Material.Grass
								end
								occ[x][kb][z] = occT
							end
						end
					end
				end
				T:WriteVoxels(reg, 4, mats, occ)
			end
			n += 1
			breathe()
		end
	end
	return n
end

local function report(state: any): string
	local lines = {}
	table.insert(lines, ("%s: %d places, %d parts, %d lights; %d kit buildings (%d parts), %d rings, %d fans, %d lamps, %d arcs, %d signs, %d boost pads, %d pits, %d air effects; %d grove trees / rocks moved out; ground cut over %d deck parts"):format(
		if DRY then "DRY RUN (nothing written)" else "built", #chosen, counts.parts, counts.lights, counts.kits, counts.kitParts, counts.rings, counts.fans, counts.lamps,
		counts.beams, counts.signs, counts.pads, counts.digs, counts.fx, counts.moved, counts.cleared))
	for _, pl in chosen do
		local pp = perPlace[pl.id]
		if pp then
			table.insert(lines, ("  %-15s %-8s %5d parts %2d lights"):format(pl.id, pl.kind, pp.parts, pp.lights))
		end
	end
	local why = {}
	for k, v in counts.skipped do
		table.insert(why, ("%s x%d"):format(k, v))
	end
	if #why > 0 then
		table.sort(why)
		table.insert(lines, "  left out: " .. table.concat(why, ", "))
	end
	return table.concat(lines, "\n")
end

if mode == "dry" or mode == "apply" then
	local state = { phase = mode, done = 0, total = #chosen, at = "", finished = false, err = nil, report = nil }
	_G.MX_Activities = state
	if mode == "apply" then
		C.waypoint("Before activities")
		for _, pl in chosen do
			undoPlace(pl.id)
		end
	end
	task.spawn(function()
		local ok, err = pcall(function()
			for _, pl in chosen do
				buildPlace(pl, state)
				task.wait()
			end
			if not DRY then
				-- (rays see new parts and pasted ground only a moment later)
				task.wait(1)
				for _, pl in chosen do
					counts.cleared += clearOverDecks(pl)
				end
			end
		end)
		state.err = if ok then nil else tostring(err)
		state.report = report(state)
		state.finished = true
		if mode == "apply" then
			C.waypoint("Activities")
		end
	end)
	return mode .. " started: " .. #chosen .. " places; poll _G.MX_Activities"
end

----------------------------------------------------------------------------------------
-- CHECK (read only)
----------------------------------------------------------------------------------------
local problems = {}
local tallies = {}
local function bad(fmt: string, ...)
	if #problems < 60 then
		table.insert(problems, string.format(fmt, ...))
	end
end
local function tally(key: string, n: number?)
	tallies[key] = (tallies[key] or 0) + (n or 1)
end

local rayAll = RaycastParams.new()
rayAll.FilterType = Enum.RaycastFilterType.Exclude
rayAll.IgnoreWater = false
local excl = {}
local cars = workspace:FindFirstChild("Cars")
if cars then
	table.insert(excl, cars)
end
rayAll.FilterDescendantsInstances = excl

-- every part of ours (each place that stands)
local ours: { { p: BasePart, id: string } } = {}
local standing = {}
for _, pl in chosen do
	local lf, bf = placeLand(pl.id), placeBuild(pl.id)
	if not lf then
		bad("%s: not built", pl.id)
		continue
	end
	table.insert(standing, pl)
	for _, f in { lf, bf } do
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(ours, { p = d, id = pl.id })
				end
			end
		end
	end
end
local ourSet = {}
for _, o in ours do
	ourSet[o.p] = true
end

-- 1. counts: parts and lights per place, ours in all, the most of ours within 1,024 of any place's start
local all = {}
for _, rootName in { "MXLand", "MXBuildings" } do
	local r = map:FindFirstChild(rootName)
	local a = r and r:FindFirstChild("Activities")
	if a then
		table.insert(all, a)
	end
end
local totalParts, totalLights = 0, 0
for _, f in all do
	totalParts += partsIn(f)
	totalLights += lightsIn(f)
end
tally("parts (every place of ours)", totalParts)
tally("lights (every place of ours)", totalLights)
if totalParts > 9000 then
	bad("ours in all: %d parts (> 9,000)", totalParts)
end
if totalLights > 120 then
	bad("ours in all: %d lights (> 120)", totalLights)
end
do
	local every = {}
	for _, f in all do
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(every, d.Position)
			elseif d:IsA("Light") and d.Parent and d.Parent:IsA("BasePart") then
				table.insert(every, { light = (d.Parent :: BasePart).Position })
			end
		end
	end
	local worst, worstAt, worstL = 0, "", 0
	for _, pl in DATA.places do
		local c = v3(pl.frame.o)
		local n, nl = 0, 0
		for _, e in every do
			if typeof(e) == "Vector3" then
				if (e - c).Magnitude <= 1024 then
					n += 1
				end
			elseif (e.light - c).Magnitude <= 1024 then
				nl += 1
			end
		end
		if n > worst then
			worst, worstAt, worstL = n, pl.id, nl
		end
		if n > 3500 then
			bad("within 1,024 of %s: %d parts of ours (> 3,500)", pl.id, n)
		end
		if nl > 20 then
			bad("within 1,024 of %s: %d lights of ours (> 20)", pl.id, nl)
		end
	end
	tally(("the most of ours within 1,024 (at %s: %d lights)"):format(worstAt, worstL), worst)
end

-- 2. every prop crashable, 3. nothing floating
local PROP_NAMES = { Fence = true, Cone = true, TyreStack = true, Crate = true, Barrel = true, Bollard = true }
for _, o in ours do
	local p = o.p
	local isProp = CS:HasTag(p, "Breakable")
	if PROP_NAMES[p.Name] and not isProp then
		bad("%s: %s at (%.0f, %.0f) is not crashable (no Breakable tag)", o.id, p.Name, p.Position.X, p.Position.Z)
	end
	if isProp then
		tally("props")
		if type(p:GetAttribute("Kind")) ~= "string" or p.CanCollide or not p.CanTouch then
			bad("%s: prop %s not set up (Kind, CanCollide off, CanTouch on)", o.id, p.Name)
		end
		-- its foot: the lowest corner over the ground under it
		local cf, s = p.CFrame, p.Size
		local lowest = math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					lowest = math.min(lowest, cf:PointToWorldSpace(V3(sx * s.X / 2, sy * s.Y / 2, sz * s.Z / 2)).Y)
				end
			end
		end
		if p.Name == "TyreStack" or p.Name == "Cone" then
			lowest = p.Position.Y - s.X / 2 -- (an upright cylinder: its axis is X)
		end
		local saved = rayAll.FilterDescendantsInstances
		rayAll.FilterDescendantsInstances = { p, table.unpack(excl) }
		local r = workspace:Raycast(V3(p.Position.X, lowest + 3, p.Position.Z), -UP * 12, rayAll)
		rayAll.FilterDescendantsInstances = saved
		if not r then
			bad("%s: %s at (%.0f, %.0f) has nothing under it", o.id, p.Name, p.Position.X, p.Position.Z)
		elseif lowest - r.Position.Y > 0.6 then
			bad("%s: %s at (%.0f, %.0f) floats %.2f over what is under it", o.id, p.Name, p.Position.X, p.Position.Z, lowest - r.Position.Y)
		end
	end
end

-- 4. no ground over a deck
for _, o in ours do
	local p = o.p
	if p.Parent and DECK_GROUPS[p.Parent.Name] and p.CanCollide then
		tally("deck parts looked at")
		if groundOver(p) then
			bad("%s: ground over the deck %s at (%.0f, %.0f)", o.id, p.Name, p.Position.X, p.Position.Z)
		end
	end
end

-- 5. nothing of ours inside a road's deck box (the aprons meet the road's edge by design: left out)
do
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { map:FindFirstChild("Roads") }
	op.MaxParts = 4
	for _, o in ours do
		local p = o.p
		if not p.CanCollide or (p.Parent and p.Parent.Name == "Paving") or p.Transparency >= 1 then
			continue
		end
		local hits = workspace:GetPartBoundsInBox(p.CFrame, p.Size - V3(0.2, 0.2, 0.2), op)
		for _, h in hits do
			if not ourSet[h] then
				bad("%s: %s at (%.0f, %.0f) overlaps the road piece %s", o.id, p.Name, p.Position.X, p.Position.Z, h:GetFullName())
				break
			end
		end
	end
end

-- 6. nothing foreign in a footprint (parts that are not ours, not roads, not terrain, standing in a footprint's box)
do
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local ex = table.clone(all)
	local roads = map:FindFirstChild("Roads")
	if roads then
		table.insert(ex, roads)
	end
	if cars then
		table.insert(ex, cars)
	end
	op.FilterDescendantsInstances = ex
	op.MaxParts = 30
	for _, pl in standing do
		local seen = {}
		for _, pr in pl.prints or {} do
			local lo, hi = V3(math.huge, 0, math.huge), V3(-math.huge, 0, -math.huge)
			for _, q in pr.pts do
				lo = V3(math.min(lo.X, q[1]), 0, math.min(lo.Z, q[2]))
				hi = V3(math.max(hi.X, q[1]), 0, math.max(hi.Z, q[2]))
			end
			local mid = (lo + hi) / 2
			local gy = C.groundY(mid.X, mid.Z, 900) or 0
			local box = CFrame.new(mid.X, gy + 25, mid.Z)
			for _, h in workspace:GetPartBoundsInBox(box, V3(hi.X - lo.X, 46, hi.Z - lo.Z), op) do
				if h:IsA("Terrain") or seen[h] then
					continue
				end
				local q = h.Position
				if inPoly(pr.pts, q.X, q.Z, -1) and h.CanCollide then
					seen[h] = true
					bad("%s: %s stands in the footprint %s", pl.id, h:GetFullName(), pr.name)
				end
			end
		end
	end
end

-- 7. no quest person within 60 of a part of ours
do
	local ok, Places = pcall(function()
		local m = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Missions"):WaitForChild("Places")
		return require(m :: any)
	end)
	if ok and type(Places) == "table" then
		local n = 0
		for k, v in Places do
			if type(k) == "string" and string.sub(k, 1, 5) == "spot_" and type(v) == "table" and typeof(v.cf) == "CFrame" then
				n += 1
				local sp = v.cf.Position
				for _, o in ours do
					local p = o.p.Position
					if math.abs(p.X - sp.X) < 200 and math.abs(p.Z - sp.Z) < 200 and math.abs(p.Y - sp.Y) < 80 then
						local d = V3(p.X - sp.X, 0, p.Z - sp.Z).Magnitude - math.max(o.p.Size.X, o.p.Size.Z) / 2
						if d < 60 then
							bad("%s: %s within %.0f of the quest person at %s", o.id, o.p.Name, math.max(0, d), k)
							break
						end
					end
				end
			end
		end
		tally("quest people looked at", n)
	else
		tally("quest people (Missions.Places did not load)", 0)
	end
end

-- 8. every launch arc clear: car-sized boxes along each arc (its ends left out: the plate, the touchdown) and the
-- ground under the line between them
do
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	if cars then
		table.insert(ex, cars)
	end
	op.FilterDescendantsInstances = ex
	op.MaxParts = 8
	for _, pl in standing do
		for _, bm in pl.beams or {} do
			local p0, p3 = v3(bm.p0), v3(bm.p3)
			local p1 = p0 + v3(bm.d0).Unit * bm.c0
			local p2 = p3 - v3(bm.d1).Unit * bm.c1
			local function at(t: number): Vector3
				local u = 1 - t
				return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
			end
			local blocked = 0
			local N = 24
			for i = 3, N - 3 do
				local a, b = at((i - 0.5) / N), at((i + 0.5) / N)
				local mid = (a + b) / 2
				local cf = CFrame.lookAt(mid, b)
				for _, h in workspace:GetPartBoundsInBox(cf, V3(7.4, 4.6, (b - a).Magnitude + 4), op) do
					if h:IsA("BasePart") and h.CanCollide and not (h.Transparency >= 1 and not h.CanQuery) then
						blocked += 1
						bad("%s: the arc meets %s at (%.0f, %.0f, %.0f)", pl.id, h:GetFullName(), mid.X, mid.Y, mid.Z)
						break
					end
				end
				local r = workspace:Raycast(a, b - a, rayT)
				if r then
					blocked += 1
					bad("%s: the arc meets the ground at (%.0f, %.0f, %.0f)", pl.id, r.Position.X, r.Position.Y, r.Position.Z)
				end
			end
			tally("arcs looked at")
			if blocked == 0 then
				tally("arcs clear")
			end
		end
	end
end

-- 9. the sky climb's pylons stand on something (the ground or the slab)
for _, o in ours do
	if o.p.Name == "Pylon" then
		tally("pylons looked at")
		local foot = o.p.Position - UP * (o.p.Size.Y / 2)
		local saved = rayAll.FilterDescendantsInstances
		rayAll.FilterDescendantsInstances = { o.p, table.unpack(excl) }
		local r = workspace:Raycast(foot + UP * 0.5, -UP * 4, rayAll)
		rayAll.FilterDescendantsInstances = saved
		if not r then
			bad("%s: pylon at (%.0f, %.0f, %.0f) stands on nothing", o.id, foot.X, foot.Y, foot.Z)
		end
	end
end

-- 10. every board tagged, every launch zone set up
for _, o in ours do
	local p = o.p
	if CS:HasTag(p, "RaceLaunch") then
		tally("launch zones")
		for _, k in { "LaunchV", "LaunchU", "LaunchTime" } do
			if type(p:GetAttribute(k)) ~= "number" then
				bad("%s: launch zone without %s", o.id, k)
			end
		end
	end
	if CS:HasTag(p, "ActivityBoard") then
		tally("boards")
	end
end

local lines = {}
local keys = {}
for k in tallies do
	table.insert(keys, k)
end
table.sort(keys)
for _, k in keys do
	table.insert(lines, ("  %s: %d"):format(k, tallies[k]))
end
for _, pl in standing do
	local lf, bf = placeLand(pl.id), placeBuild(pl.id)
	table.insert(lines, ("  %-15s %5d parts %2d lights"):format(pl.id, partsIn(lf :: Instance) + (if bf then partsIn(bf) else 0), lightsIn(lf :: Instance)))
end
table.insert(lines, ("RESULT: %d things to look at"):format(#problems))
for _, p in problems do
	table.insert(lines, "  " .. p)
end
return table.concat(lines, "\n")
