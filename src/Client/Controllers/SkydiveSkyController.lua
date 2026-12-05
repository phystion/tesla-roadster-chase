--!strict
-- SkydiveSkyController (SKYDIVE 4 2026-11-27, contract V4 section 6 "C": [update 2 tree/map-expansion/contracts/
-- V4_skydive_high_varied.md, report reports/V4_C.md): THE SKY STAGE on the diver's own client. The user: "they need to like
-- skydivie in a place at first where they cant even see the ground and they are just floating in the air -> make it
-- optimized for all dervices". Nothing of it is in the map or replicated: only this client draws it, only while ITS player
-- dives (attribute Skydive "Fall" / "Canopy") or watches the opening film (attribute SkyIntro), and only while the camera
-- is above SkydiveConfig.Sky.Band.bottom. The maths is Shared/SkydiveView (pure); this places the parts.
--   * THE CLOUD DECK at Sky.DeckY: an OPAQUE white floor of DeckGrid x DeckGrid big tiles (each a DeckTile part drawn
--     bigger by a SpecialMesh: the deck reaches SkydiveView.sky().DeckWide across, its edge in the haze a few degrees
--     under the horizon) that follow the camera in WHOLE-TILE steps (the camera is always over the middle tile). Shown
--     while the camera is above the deck: from under it the ground stage is what there is.
--   * THE CLOUDS: pooled copies of ReplicatedStorage.RoadsterAssets.SkyProps.Cloud. In the air, one seeded cell per
--     Sky.CloudCell cube round the camera (fixed in the world: the diver falls past them), never near the course's line,
--     the film's climb or a ring's opening; on the deck, puffs half sunk in it (its surface: how near it is). The lists are
--     read again only when the camera crosses into another cell. A camera inside a cloud gets its white (SkydiveView.mist).
--   * THE WHITE-OUT: one full-screen white frame (ScreenGui SkyStageWhite, under every HUD) whose opacity follows the
--     camera's height through Sky.Band (both ways: the film climbs up through it), and a cloud's mist.
--   * THE SKY RINGS: the rings of stage "sky" are NOT in the map. Drawn here from Skydive.rings() with SkyProps.Ring (scaled
--     to the ring's radius, the parts marked Tint in its kind's colour): only unpassed ones from the diver's height down
--     to Rings.DrawAhead under it, at most Rings.DrawMax (cut further to keep the sky stage within Sky.Budget parts),
--     pooled; a moving ring is placed each frame by Skydive.ringCF(ring, workspace:GetServerTimeNow()) (the server judges
--     it there); a passed ring fades out in FADE s (its burst is SkydiveController's, at the body). In the film: the rings
--     from the apex down (nothing passed).
--   * A PASSED GROUND RING (the map's own, stage "ground") is dimmed on this client (LocalTransparencyModifier 0.7), all back
--     at the next dive's start and when the dive is over.
-- Everything is anchored, not solid, not queried, not touched, casts no shadow; no light. Nothing is created or destroyed
-- per frame: the pools are made the first time the sky stage is on and kept (parented out of the world when off).
-- API: SkydiveSkyController.sync()           (re-read now whether the stage is on: the film's finish() calls it)
--      SkydiveSkyController.debugState() -> { on, deck, air, puffs, rings, ringCap, parts, white }
-- V5 2026-11-28 (design D13; job D): THE CLOUD'S SOUND: the diver's own client plays SkydiveConfig.Sfx.cloudBand (Shared/SkySfx;
-- id 0 = nothing) once each time the white-out goes over BAND_ON during a dive (the deck's band or a cloud the camera is in),
-- ready again once it is under BAND_OFF. The film's own cue is the film's.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))
local Skydive = require(Shared:WaitForChild("Skydive"))
local SkydiveView = require(Shared:WaitForChild("SkydiveView"))
local SkySfx = require(Shared:WaitForChild("SkySfx")) -- V5 2026-11-28

local KA: any = SkydiveConfig -- (another builder is reshaping these blocks: every read with a default)
local SkydiveSkyController = {}
local player = Players.LocalPlayer
local V3 = Vector3.new

local BIND = "RoadsterSkyStage" -- after every camera (the film's Camera + 25): it reads the frame's final camera
local WHITE_GUI = "SkyStageWhite" -- (Controllers/SkydiveIntroController leaves this one on through the film)
local WHITE = Color3.fromRGB(246, 249, 252)
local DECK_COLOR = Color3.fromRGB(236, 241, 247)
local FADE = 0.35 -- s a passed sky ring takes to go
local RING_STEP = 40 -- studs of the reference height between two readings of the ring plan
local MIST_EVERY = 0.05 -- s between two readings of the clouds' mist
local RING_UNIT = 32 -- SkyProps.Ring's radius at scale 1 (contract V4 section 3)

local S: any = nil -- SkydiveView.sky()
local on = false
local built = false
local world: Folder? = nil -- in workspace while on
local deckFolder: Folder? = nil -- (inside world while the camera is above the deck)
local ringsFolder: Folder? = nil
local airFolder: Folder? = nil
local store: Folder? = nil -- (never in the world: free pool slots wait here)
local errors = 0 -- frames that errored; past ERRORS the stage stays off for the session (said once)
local ERRORS = 5

type CloudSlot = { model: Model, parts: { BasePart }, fallback: boolean, across0: number, key: string?, cloud: any }
type RingSlot = { model: Model, parts: { BasePart }, offs: { CFrame }, tint: { BasePart }, row: any, scale: number, dieAt: number? }

local deckParts: { BasePart } = {}
local deckShown = false
local airSlots: { CloudSlot } = {}
local puffSlots: { CloudSlot } = {}
local ringSlots: { RingSlot } = {}
-- what each list was last read for (integers compared each frame; `fresh` = read everything again)
local key = { fresh = true, di = 0, dk = 0, ai = 0, aj = 0, ak = 0, pi = 0, pk = 0, rRef = 0, rPassed = -2, rDying = -1, rDive = false, ring = false }
local ringCap = 0
local ringPartsEach = 12
local cloudPartsEach = 1
local path: { any }? = nil
local pathFrom: any = nil
local white: { gui: ScreenGui, frame: Frame, w: number }? = nil
local mistAt = -math.huge
local mistW = 0
local warned: { [string]: boolean } = {}
-- V5 2026-11-28: the cloud's sound (once a pass through the white)
local BAND_ON, BAND_OFF = 0.5, 0.3
local bandIn = false

local function warnOnce(key: string, ...: any)
	if not warned[key] then
		warned[key] = true
		warn("[SkydiveSky]", key, ...)
	end
end

local controllerMod: any = nil
local function controller(): any
	if controllerMod == nil then
		local m = script.Parent:FindFirstChild("SkydiveController")
		local ok, mod = false, nil
		if m then
			ok, mod = pcall(require, m)
		end
		controllerMod = if ok and type(mod) == "table" then mod else false
	end
	return controllerMod or nil
end

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
end

local function template(name: string): Instance?
	local ra = ReplicatedStorage:FindFirstChild("RoadsterAssets")
	local sp = ra and ra:FindFirstChild("SkyProps")
	return sp and sp:FindFirstChild(name)
end

-- a clone made plain: no script, no light, no sound, every part anchored and out of physics and queries
local function cleanClone(src: Instance): Model
	local m = src:Clone() :: any
	if not m:IsA("Model") then
		local holder = Instance.new("Model")
		m.Parent = holder
		m = holder
	end
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("Sound") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			plain(d)
		end
	end
	return m :: Model
end

local function partsOf(m: Model): { BasePart }
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- THE POOLS (made once, the first time the stage is on)
---------------------------------------------------------------------------------------------------------------------
local function newCloudSlot(): CloudSlot
	local src = template("Cloud")
	if src then
		local m = cleanClone(src)
		local _, size = m:GetBoundingBox()
		m.Name = "SkyCloud"
		return { model = m, parts = partsOf(m), fallback = false, across0 = math.max(size.X, size.Z, 1) / m:GetScale(), key = nil, cloud = nil }
	end
	-- (SkyProps.Cloud missing: one white puff drawn as a sphere mesh stretched flat; sized per cloud)
	warnOnce("no ReplicatedStorage.RoadsterAssets.SkyProps.Cloud: plain puffs stand in")
	local m = Instance.new("Model")
	m.Name = "SkyCloud"
	local p = Instance.new("Part")
	p.Name = "Cloud"
	p.Material = Enum.Material.SmoothPlastic
	p.Color = WHITE
	p.Size = V3(10, 4, 8)
	plain(p)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.Parent = m
	m.PrimaryPart = p
	return { model = m, parts = { p }, fallback = true, across0 = 10, key = nil, cloud = nil }
end

-- (SkyProps.Ring missing: 12 segments round a circle of RING_UNIT, all tinted)
local function fallbackRing(): Model
	warnOnce("no ReplicatedStorage.RoadsterAssets.SkyProps.Ring: a plain ring of 12 segments stands in")
	local m = Instance.new("Model")
	m.Name = "SkyRing"
	m.WorldPivot = CFrame.new()
	local seg = 2 * math.pi * RING_UNIT / 12 + 1.2
	for i = 0, 11 do
		local p = Instance.new("Part")
		p.Name = "Seg"
		p.Material = Enum.Material.SmoothPlastic
		p.Size = V3(seg, 2.6, 2.6)
		p.CFrame = CFrame.Angles(0, 0, i * 2 * math.pi / 12) * CFrame.new(0, RING_UNIT, 0)
		p:SetAttribute("Tint", true)
		plain(p)
		p.Parent = m
	end
	return m
end

local function newRingSlot(): RingSlot
	local src = template("Ring")
	local m = if src then cleanClone(src) else fallbackRing()
	m.Name = "SkyRing"
	local parts = partsOf(m)
	local tint = {}
	for _, p in parts do
		if p:GetAttribute("Tint") == true then
			table.insert(tint, p)
		end
	end
	if #tint == 0 then
		tint = parts -- (no part marked: the whole ring takes the kind's colour)
	end
	return { model = m, parts = parts, offs = {}, tint = tint, row = nil, scale = m:GetScale(), dieAt = nil }
end

local function build()
	if built then
		return
	end
	built = true
	S = SkydiveView.sky()
	local w = Instance.new("Folder")
	w.Name = "LocalSkyStage"
	world = w
	local st = Instance.new("Folder")
	st.Name = "LocalSkyStagePool"
	store = st
	local df = Instance.new("Folder")
	df.Name = "Deck"
	df.Parent = w
	deckFolder = df
	local rf = Instance.new("Folder")
	rf.Name = "Rings"
	rf.Parent = w
	ringsFolder = rf
	local af = Instance.new("Folder")
	af.Name = "Air"
	af.Parent = w
	airFolder = af
	-- the deck: DeckGrid x DeckGrid tiles, a DeckTile part each, drawn TileWide across by a SpecialMesh when it is bigger
	local phys = math.min(S.DeckTile, S.TileWide)
	local k = S.TileWide / phys
	for i = 1, S.DeckGrid * S.DeckGrid do
		local p = Instance.new("Part")
		p.Name = "DeckTile"
		p.Material = Enum.Material.SmoothPlastic
		p.Color = DECK_COLOR
		p.Size = V3(phys, S.DeckThick, phys)
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		plain(p)
		if k > 1.001 then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Brick
			mesh.Scale = V3(k, 1, k)
			mesh.Parent = p
		end
		p.Parent = df
		deckParts[i] = p
	end
	-- the clouds
	for i = 1, S.AirCap do
		local slot = newCloudSlot()
		slot.model.Parent = st
		airSlots[i] = slot
	end
	for i = 1, S.PuffCap do
		local slot = newCloudSlot()
		slot.model.Parent = st
		puffSlots[i] = slot
	end
	cloudPartsEach = if airSlots[1] then #airSlots[1].parts elseif puffSlots[1] then #puffSlots[1].parts else 1
	-- the rings: as many as the budget leaves (and never more than Rings.DrawMax)
	local probe = newRingSlot()
	ringPartsEach = math.max(1, #probe.parts)
	local R = type(KA.Rings) == "table" and KA.Rings or {}
	local drawMax = tonumber(R.DrawMax) or 10
	local left = S.Budget - #deckParts - (S.AirCap + S.PuffCap) * cloudPartsEach
	ringCap = math.clamp(math.floor(left / ringPartsEach), 1, drawMax)
	probe.model.Parent = st
	ringSlots[1] = probe
	for i = 2, ringCap do
		local slot = newRingSlot()
		slot.model.Parent = st
		ringSlots[i] = slot
	end
	-- the white-out
	local pg = player:WaitForChild("PlayerGui")
	local g = Instance.new("ScreenGui")
	g.Name = WHITE_GUI
	g.DisplayOrder = 5 -- (under every HUD: the game's at 50, this skydive's at 48)
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.Enabled = false
	pcall(function()
		g.ScreenInsets = Enum.ScreenInsets.None -- (the whole screen, the notch's strip too)
	end)
	local f = Instance.new("Frame")
	f.Name = "White"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = WHITE
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Active = false
	f.Parent = g
	g.Parent = pg
	white = { gui = g, frame = f, w = 0 }
end

---------------------------------------------------------------------------------------------------------------------
-- PLACING (only on a change: a new tile, a new cell, a new ring plan)
---------------------------------------------------------------------------------------------------------------------
local function setWhite(w: number)
	local wh = white
	if not wh then
		return
	end
	if math.abs(w - wh.w) < 0.004 and not (w == 0 and wh.w ~= 0) then
		return
	end
	wh.w = w
	local on2 = w > 0.003
	if wh.gui.Enabled ~= on2 then
		wh.gui.Enabled = on2
	end
	wh.frame.BackgroundTransparency = 1 - math.clamp(w, 0, 1)
end

local function placeCloud(slot: CloudSlot, c: any)
	local m = slot.model
	if slot.fallback then
		local p = slot.parts[1]
		p.Size = V3(c.size, c.size * 0.42, c.size * 0.8)
		p.CFrame = CFrame.new(c.pos) * CFrame.Angles(0, c.yaw, 0)
		return
	end
	local want = c.size / slot.across0
	if math.abs(m:GetScale() - want) > 1e-3 then
		m:ScaleTo(want)
	end
	local bcf = m:GetBoundingBox()
	m:PivotTo(CFrame.new(c.pos) * CFrame.Angles(0, c.yaw, 0) * bcf:ToObjectSpace(m:GetPivot()))
end

-- the pool's slots against the new list: a slot whose cloud is still in the list keeps it; the rest take the new ones
local function fitClouds(slots: { CloudSlot }, list: { any }, parent: Instance)
	local want: { [string]: any } = {}
	for _, c in list do
		want[c.key] = c
	end
	local free = {}
	for _, slot in slots do
		if slot.key and want[slot.key] then
			want[slot.key] = nil
		else
			slot.key, slot.cloud = nil, nil
			table.insert(free, slot)
		end
	end
	for _, c in list do
		if want[c.key] then
			local slot = table.remove(free)
			if not slot then
				break
			end
			slot.key, slot.cloud = c.key, c
			placeCloud(slot, c)
			if slot.model.Parent ~= parent then
				slot.model.Parent = parent
			end
		end
	end
	for _, slot in free do
		if slot.model.Parent ~= store then
			slot.model.Parent = store
		end
	end
end

local function skyPath(): { any }
	local rows = SkydiveView.ringList(Skydive)
	if path and pathFrom == rows then
		return path
	end
	local apex = (type(KA.Launch) == "table" and typeof(KA.Launch.Apex) == "Vector3" and KA.Launch.Apex) or V3(2650, 10000, 3900)
	path = SkydiveView.skyPath(rows, apex, S)
	pathFrom = rows
	return path :: { any }
end

local function releaseRing(slot: RingSlot)
	if slot.dieAt then
		for _, p in slot.parts do
			p.LocalTransparencyModifier = 0
		end
	end
	slot.row, slot.dieAt = nil, nil
	if slot.model.Parent ~= store then
		slot.model.Parent = store
	end
end

local function placeRing(slot: RingSlot, row: any, now: number)
	local m = slot.model
	local want = row.r / RING_UNIT
	if math.abs(slot.scale - want) > 1e-3 then
		m:ScaleTo(want)
		slot.scale = want
	end
	local cf = SkydiveView.ringCF(row, now, Skydive)
	m:PivotTo(cf)
	local pivot = m:GetPivot()
	for i, p in slot.parts do
		slot.offs[i] = pivot:ToObjectSpace(p.CFrame)
	end
	local col = SkydiveView.kindColor(row.kind)
	for _, p in slot.tint do
		if p.Color ~= col then
			p.Color = col
		end
	end
	slot.row = row
end

local function fitRings(list: { any }, rf: Instance, now: number)
	local want: { [number]: any } = {}
	for _, row in list do
		want[row.index] = row
	end
	local free = {}
	for _, slot in ringSlots do
		if slot.dieAt then
			continue -- (fading out: it lets go by itself)
		end
		if slot.row and want[slot.row.index] then
			want[slot.row.index] = nil
		else
			if slot.row then
				releaseRing(slot)
			end
			table.insert(free, slot)
		end
	end
	for _, row in list do
		if want[row.index] then
			local slot = table.remove(free)
			if not slot then
				break
			end
			placeRing(slot, row, now)
			slot.model.Parent = rf
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- ON / OFF
---------------------------------------------------------------------------------------------------------------------
local function setOn(want: boolean)
	if want == on then
		return
	end
	on = want
	if want then
		build()
		if world then
			world.Parent = workspace
		end
	else
		if world then
			world.Parent = nil
		end
		setWhite(0)
		-- (read everything again when it comes back: the camera is somewhere else by then)
		key.fresh = true
		for _, slot in ringSlots do
			if slot.row or slot.dieAt then
				releaseRing(slot)
			end
		end
	end
end

local function diving(): boolean
	local a = player:GetAttribute("Skydive")
	return a == "Fall" or a == "Canopy"
end

local function wanted(camY: number): boolean
	if not diving() and player:GetAttribute("SkyIntro") == nil then
		return false
	end
	local s = S or SkydiveView.sky()
	return camY > s.Band.bottom - 10
end

---------------------------------------------------------------------------------------------------------------------
-- EACH FRAME (while on: a few comparisons; the lists are read again only on a change; the moving rings are moved)
---------------------------------------------------------------------------------------------------------------------
local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}

local function frame()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local p = cam.CFrame.Position
	if not wanted(p.Y) then
		setOn(false)
		bandIn = false -- V5 2026-11-28
		return
	end
	setOn(true)
	local w = world
	if not w then
		return
	end
	local fresh = key.fresh
	key.fresh = false
	local clock = os.clock()
	-- THE DECK and its puffs: shown while the camera is above it; whole-tile steps
	local above = p.Y > S.DeckY + 1
	local df = deckFolder :: Folder
	if above ~= deckShown then
		deckShown = above
		df.Parent = if above then w else store
	end
	if above then
		local di, dk = SkydiveView.deckCell(p.X, p.Z, S)
		if fresh or di ~= key.di or dk ~= key.dk then
			key.di, key.dk = di, dk
			local _, centres = SkydiveView.deckLayout(p.X, p.Z, S)
			local cfs = table.create(#centres)
			for i, c in centres do
				cfs[i] = CFrame.new(c)
			end
			workspace:BulkMoveTo(deckParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local pi, pk = SkydiveView.puffCell(p, S)
		if fresh or pi ~= key.pi or pk ~= key.pk then
			key.pi, key.pk = pi, pk
			local _, plist = SkydiveView.deckPuffs(p, S, S.PuffCap)
			fitClouds(puffSlots, plist, df)
		end
	end
	-- THE CLOUDS in the air
	local ai, aj, ak = SkydiveView.airCell(p, S)
	if fresh or ai ~= key.ai or aj ~= key.aj or ak ~= key.ak then
		key.ai, key.aj, key.ak = ai, aj, ak
		local _, alist = SkydiveView.airClouds(p, S, SkydiveView.ringList(Skydive), skyPath(), S.AirCap)
		fitClouds(airSlots, alist, airFolder :: Folder)
	end
	-- THE SKY RINGS: from the diver's height (the film: the apex) down
	local SC = controller()
	local v = SC and SC.state and SC.state()
	local dive = v ~= nil and v.diving == true and typeof(v.pos) == "Vector3"
	local refY: number
	if dive then
		refY = (v.pos :: Vector3).Y
	elseif player:GetAttribute("SkyIntro") ~= nil and not diving() then
		refY = ((type(KA.Launch) == "table" and typeof(KA.Launch.Apex) == "Vector3") and KA.Launch.Apex.Y) or 10000
	else
		refY = p.Y
	end
	local dying = 0
	for _, slot in ringSlots do
		if slot.dieAt then
			dying += 1
		end
	end
	local ref = math.floor(refY / RING_STEP)
	local passedN = if dive then (tonumber(v.passedN) or 0) else -1
	local now = workspace:GetServerTimeNow()
	if fresh or key.ring or ref ~= key.rRef or passedN ~= key.rPassed or dying ~= key.rDying or dive ~= key.rDive then
		key.ring = false
		key.rRef, key.rPassed, key.rDying, key.rDive = ref, passedN, dying, dive
		local R = type(KA.Rings) == "table" and KA.Rings or {}
		local passed = if dive and type(v.passed) == "table" then v.passed else nil
		local plan = SkydiveView.ringPlan(SkydiveView.ringList(Skydive), refY, passed, math.max(0, ringCap - dying), tonumber(R.DrawAhead) or 2200)
		fitRings(plan, ringsFolder :: Folder, now)
	end
	-- the moving rings each frame, all in one BulkMoveTo; the passed ones fading
	table.clear(moveParts)
	table.clear(moveCFs)
	for _, slot in ringSlots do
		local row = slot.row
		if row and row.move then
			local cf = SkydiveView.ringCF(row, now, Skydive)
			for i, part in slot.parts do
				table.insert(moveParts, part)
				table.insert(moveCFs, cf * slot.offs[i])
			end
		end
		local die = slot.dieAt
		if die then
			local k = (clock - die) / FADE
			if k >= 1 then
				releaseRing(slot)
				key.ring = true -- (a slot is free again)
			else
				for _, part in slot.parts do
					part.LocalTransparencyModifier = k
				end
			end
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- THE WHITE: the band, and a cloud the camera is in (read 20 times a second)
	if clock - mistAt >= MIST_EVERY then
		mistAt = clock
		local m = 0
		for _, slot in airSlots do
			local c = slot.cloud
			if c and (p - c.pos).Magnitude < c.radius then
				m = math.max(m, SkydiveView.mist((p - c.pos).Magnitude, c.radius, S))
			end
		end
		if deckShown then
			for _, slot in puffSlots do
				local c = slot.cloud
				if c and (p - c.pos).Magnitude < c.radius then
					m = math.max(m, SkydiveView.mist((p - c.pos).Magnitude, c.radius, S))
				end
			end
		end
		mistW = m
	end
	local wNow = math.max(SkydiveView.whiteness(p.Y, S), mistW)
	setWhite(wNow)
	-- V5 2026-11-28: the cloud's sound, once a pass (a dive only: the film plays its own)
	if wNow > BAND_ON and not bandIn then
		bandIn = true
		if diving() then
			SkySfx.play("cloudBand")
		end
	elseif wNow < BAND_OFF then
		bandIn = false
	end
end

-- a passed GROUND ring (the map's own model, workspace.Map.MXLand.Skydive2.Rings.RingNN): dimmed on this client only
-- (LocalTransparencyModifier; nothing else of the map's model is touched), all of them back at the next dive's start
-- and when the dive is over
local MAP_DIM = 0.7
local dimmed: { BasePart } = {}
local function undim()
	for _, p in dimmed do
		if p.Parent then
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(dimmed)
end
local function dimMapRing(index: number)
	local map = workspace:FindFirstChild("Map")
	local land = map and map:FindFirstChild("MXLand")
	local sky = land and land:FindFirstChild("Skydive2")
	local rings = sky and sky:FindFirstChild("Rings")
	local m = rings and rings:FindFirstChild(("Ring%02d"):format(index))
	if not m then
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = MAP_DIM
			table.insert(dimmed, d)
		end
	end
end

-- a passed ring (the server's "ring" { index }): a sky ring fades out and its slot is free; a map ring is dimmed
local function onSkydive(kind: string, data: any)
	if kind == "start" then
		undim()
		return
	end
	if kind ~= "ring" or type(data) ~= "table" then
		return
	end
	local index = tonumber(data.index)
	if not index then
		return
	end
	local isSky = false
	for _, slot in ringSlots do
		if slot.row and slot.row.index == index then
			isSky = true
			if not slot.dieAt then
				slot.dieAt = os.clock()
			end
		end
	end
	if not isSky then
		for _, row in SkydiveView.ringList(Skydive) do
			if row.index == index then
				if row.stage == "ground" then
					dimMapRing(index)
				end
				break
			end
		end
	end
end

function SkydiveSkyController.sync()
	if not diving() and player:GetAttribute("SkyIntro") == nil then
		setOn(false)
	end
end

function SkydiveSkyController.debugState(): any
	local shown = function(list: { any }): number
		local n = 0
		for _, slot in list do
			if slot.key or slot.row then
				n += 1
			end
		end
		return n
	end
	local nRings = shown(ringSlots)
	local nAir, nPuff = shown(airSlots), shown(puffSlots)
	return {
		on = on, deck = deckShown, air = nAir, puffs = nPuff, rings = nRings, ringCap = ringCap,
		parts = (if deckShown then #deckParts + nPuff * cloudPartsEach else 0) + nAir * cloudPartsEach + nRings * ringPartsEach,
		white = if white then white.w else 0,
	}
end

function SkydiveSkyController:Init() end

function SkydiveSkyController:Start()
	Net.listen("Skydive", function(kind: string, data: any)
		local ok, err = pcall(onSkydive, kind, data)
		if not ok then
			warn("[SkydiveSky]", kind, err)
		end
	end)
	player:GetAttributeChangedSignal("Skydive"):Connect(function()
		if not diving() then
			undim() -- (the dive is over: the map's rings as everyone sees them)
		end
	end)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 30, function()
		if errors > ERRORS then
			return
		end
		local ok, err = pcall(frame)
		if not ok then
			-- an error here never leaves the stage up: off at once, said once; after ERRORS of them it stays off
			errors += 1
			warnOnce("frame: " .. tostring(err))
			pcall(setOn, false)
			if errors > ERRORS then
				warn("[SkydiveSky] the sky stage is off for this session after", errors, "errors")
			end
		end
	end)
end

return SkydiveSkyController
