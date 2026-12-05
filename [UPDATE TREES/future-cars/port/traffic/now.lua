--!strict
--[[
	TrafficController (chase agent): renders the deterministic traffic (Shared/Traffic) near
	the camera from a pool of CarPack cars.

	Look: every car is the CarPack mesh set (Shared/TrafficCars, generated from CarPack.rbxl)
	built from FileMesh SpecialMeshes, wearing the stud-free copy of its original-colour
	atlas (Shared/TrafficAtlases), tinted by ChaseConfig.Traffic.Paints (just "Original" =
	white = no tint). The pack's own textures all have lego studs baked in and are never used. SurfaceAppearance and MeshPart.MeshId can't be set from scripts at runtime,
	which is why SpecialMesh carries the meshes. No studs anywhere (SmoothPlastic).
	Since 2026-11-03 ChaseConfig.Traffic.Pack picks the cars (user: "we may change this back but change street cars to
	the cars in High quality lopoly car pack"): "CarPack" is all of the above, "LowPoly" clones ready-made MeshParts from
	RoadsterAssets.TrafficLowPoly (their own colours and materials, one tyre and rim per wheel; about 21 parts a car, the
	CarPack's about 5). Further than DetailRange such a car draws only its big parts (about 5): its Folder "Detail" (tyres,
	rims, trim, lights) is out of the world, and those parts aren't moved.

	Budget: at most MaxRendered cars within RenderRadius, picked 4x a second, moved every
	frame with one BulkMoveTo. Parts are anchored, non-colliding and non-queryable, in
	workspace.LocalTraffic (CarPhysics probes ignore that folder).
	Out of view (2026-10-24 perf pass): every car's pose is still worked out each frame (inst.cf,
	which the cockpit screen reads), but its parts only move while it could show in the camera
	(Shared/ViewCull: where it is or where its parts were left). Cars behind / beside the camera
	cost nothing, and a car always moves on the frame it comes back into view.

	Crashes: the player's car overlapping a traffic car calls DriveController.crash(impulse,
	closing speed, the traffic car's own speed toward me, mode) (pcall; AChassis/Arcade.crash softens a
	hit by who hit whom). Since 2026-10-29 none of them wrecks my car: one I ran into ("mine") was a
	wreck from 60 studs/s of closing speed while I drove under 80 (user: "coming out of lot first car i
	hit the camera went back": it tumbled the car round). Since 2026-10-29 no traffic car is thrown
	any more, whoever hit whom (user: "when slow/stopping you can still hit cars and they go flying they
	shouldnt. also hitting a car head on shouldnt either. and cops shouldnt be able to hit cars and they
	go flying"): it jolts (nudge, ChaseConfig.Traffic.HitJolt) and drives on along its lane, passing
	through my car / the cop for HitJolt.Pass s.
	Since 2026-10-30 it goes by my speed (ChaseConfig.Traffic.Hits; user: "Make it so when you hit a car
	they fly again instead of being static. But make it so that if you are moving slow you go through cars
	and no sfx plays ... Current hitting cars should stay static at medium speed"): slow (under Hits.Ghost)
	with no gas = no hit at all (no crash, no sound: it drives through my car), medium = that jolt, fast
	(Hits.Fly+) = the physics wreck below again (knock / stepKnock: thrown, it tumbles, usually ends on its
	side or roof, stays where it came to rest until it is off screen or HiddenUntilFar away), which my car
	then passes through for good (its NoCollisionConstraints stay; "When you hit a car, it should not be
	collidible ... to prevent cluttering") and which is no longer reported to the server, so cops don't
	meet a box there either. Hits.Fly is 95 MPH ("going 95+ should cause the car to fly. same for cops
	too"): a cop doing that throws the car it hits as well (slower cops jolt it), and every wreck, a cop's
	too, is a ghost to my car.
	Who hit whom (2026-10-27, ChaseConfig.Traffic.FlyOver MinSpeed / HeadOnCos): a traffic car that runs
	into me (it comes at me faster than I go at it) or comes at me head-on doesn't throw my car
	(Arcade.crash "struck" / "headon": a head-on still slows me, with only a small shove back). Until
	2026-10-29 such a car flew up and over my car (FlyOver's other numbers, now unused) or aside; now it
	jolts like every other hit. Cops chasing me still fly when I ram them, roaming ones jolt
	(PoliceService / PoliceController, not traffic).
	Sitting in the road (2026-10-29, ChaseConfig.Traffic.Parked): once one traffic car has hit my
	standing car, the later ones pass through it until I move off, so they no longer pile up.
	Pile-up guard (2026-10-24): a cop knocks traffic only while moving (PoliceKnockSpeed+, one car
	per PoliceKnockCooldown); a wreck lying still WreckRestSeconds fades out even on screen,
	none lasts past WreckMaxSeconds, at most MaxWrecks (ChaseConfig.Traffic).
	Failed downloads (2026-11-06; checkAssets, below): an atlas or a mesh that couldn't be downloaded (a minute with no internet left 10
	models white for a whole test) is tried again, the model wears a plain colour meanwhile, and its cars take the texture once it comes.
	Ground races (2026-11-07, user: "for ground street races remove the cars on the street in the clients view during a race";
	ChaseConfig.Traffic.RaceOff, Traffic.raceOff): while I race on a ground (City) track, RACE IN .. the results, this client draws and
	meets no traffic: from the first frame no contact (mine or a cop's), every car fades out over RaceOff.Out s (no writes while out of
	view) and goes, a wreck fades as its own fade does (anchored, not solid, at once), and no car is taken. Out of the race (no
	RaceState, or a sky track) cars are taken again as always, and every car taken in the next RaceOff.Back s fades in over RaceOff.In s:
	none pops in round the finish or round home after the trip back. A sky race keeps its traffic (and the RaceGhost rule, below).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))
local CopView = require(Shared:WaitForChild("CopView"))
local Config = require(Shared:WaitForChild("Config")) -- (the car's Body: how far it throws traffic, its stat.throw)
local BodyKits = require(Shared:WaitForChild("BodyKits"))

local TC = ChaseConfig.Traffic
local S = Traffic.Scale
local PACKED = TC.Pack == "LowPoly"
local DETAIL = if PACKED then TC.DetailRange else math.huge
local player = Players.LocalPlayer

local TrafficController = {}

-- wheels: indexes of the wheel parts (CarPack wheels are one mesh per axle, both tyres), their
-- radius and whether they are the front axle; spin = rolled angle, yaw = last heading
type WheelInfo = { index: number, radius: number, front: boolean }
-- A LowPoly car's wheel: every wheel has its own parts round its hub (at, in the car's frame); rel = a part from the hub
type HubPart = { index: number, rel: CFrame, spins: boolean }
type Hub = { at: CFrame, radius: number, front: boolean, parts: { HubPart } }
-- jolt: a short visual kick after hitting a pedestrian (pedestrianHit)
-- cf = this frame's pose (moved or not); shown = where its parts were last put (nil = not yet)
-- count = parts moved (the first bigCount while far: parts past those are in detail, out of the world); alpha = their own
-- transparency, nil = all 0; hubs: LowPoly's wheels, in place of `wheels`
-- ver = the assetVersion its textures / colours were last put on at (checkAssets: a pooled one is brought up to date when taken)
type Inst = { model: Model, parts: { BasePart }, offsets: { CFrame }, key: string, wheels: { WheelInfo }, spin: number, steer: number, yaw: number?, jolt: { t: number, pitch: number, roll: number, shove: number, dur: number? }?, cf: CFrame?, shown: CFrame?, count: number, bigCount: number, near: boolean, detail: Instance?, alpha: { number }?, hubs: { Hub }?, ver: number? }
-- A knocked car is a wreck: an invisible, solid, unanchored box ("Wreck", the car's bounding
-- box, ~60 % of the Roadster's mass) simulated by this client's physics, with the car's parts
-- following it. The hit flings it with roll/pitch spin about the impact side, so it tumbles
-- like a ragdoll and usually ends on its side or roof (only sometimes on its wheels); the
-- physics keeps it on the road (never into it, never hovering). It stays solid: the Roadster,
-- cops and characters bump into it and push it (user 2026-10-21: "they should ragdoll almost
-- and flip. and they shouldnt be able to drive through and not be colidible in this state").
-- The car that hit it ignores it (NoCollisionConstraints) until they no longer overlap; my own car
-- for good since 2026-10-30 (ChaseConfig.Traffic.Hits: wrecks no longer clutter the road).
-- cf = the box's CFrame (centre) last frame; rest = lying still; landed = how it came to rest
type Knock = {
	proxy: BasePart,
	cf: CFrame,
	half: Vector3,
	t0: number,
	rest: boolean,
	landed: string?,
	ncc: { Instance }?,
	hitter: Model?,
	checkAt: number,
	groundAt: number,
	tServer: number, -- knock time (server clock), for the server's check
	reported: CFrame?, -- where the server was last told it lies (cops avoid it)
	reportAt: number,
	steered: boolean, -- the land-on-its-wheels check ran
	align: AlignOrientation?,
	restAt: number?, -- os.clock() it came to rest (nil while moving)
	fadeAt: number?, -- os.clock() it started fading out
}

local plan: any = nil
local folder: Folder
local pools: { [string]: { Inst } } = {}
local active: { [number]: Inst } = {} -- car id -> instance
local knocked: { [number]: Knock } = {}
local hidden: { [number]: boolean } = {}
local templates: { [string]: Model } = {}
local templateWheels: { [string]: { WheelInfo } } = {}
local templateHubs: { [string]: { Hub } } = {}
local templateAlpha: { [string]: { number } } = {}
local templateBig: { [string]: number } = {}
local packFolder: Instance? = nil -- RoadsterAssets.TrafficLowPoly
local WHEEL_RANGE = 320 -- wheels roll and steer only this close to the camera
local pickAcc = 0
local driveController: any = nil
local lastCrash = 0
local copKnockAt: { [Model]: number } = {} -- (strong keys; pruned in pick)
local faded: { [Inst]: boolean } = {} -- instances whose parts a fade left see-through
local passUntil: { [number]: number } = {} -- car id -> os.clock() it passes through my car until (pruned in pick)
TrafficController.debugHits = { ghost = 0, parked = 0, jolt = 0, fly = 0, copJolt = 0, copFly = 0 } -- hits by kind (tests; Traffic.Hits)
local parkedHit: Vector3? = nil -- where a traffic car hit my standing car (Traffic.Parked: later ones pass)
-- Ground races (ChaseConfig.Traffic.RaceOff): Traffic.raceOff as of this frame, when it last turned off, the cars fading in / out
-- (os.clock() each fade began)
local RO = TC.RaceOff
local raceOff = false
local raceBackAt = -math.huge
local fadeIn: { [Inst]: number } = {}
local fadeOut: { [Inst]: number } = {}
TrafficController.debugRace = { fadeIn = fadeIn, fadeOut = fadeOut, state = function(): (boolean, number) return raceOff, raceBackAt end } -- (tests)

local function setTint(name: string): Color3?
	return Traffic.Tints[name]
end

-- Template per (model, set) -------------------------------------------------------------------

-- A LowPoly car is ready-made (build/tools/lowpoly_import.lua): at the origin with its pivot on the road, Body1.. with
-- the big ones first, the rest under "Detail". Its colours are its own: the paint sets don't touch it.
local function packTemplate(modelName: string, key: string): (Model, { CFrame })
	local model = (packFolder :: Instance):FindFirstChild(modelName):Clone() :: Model
	local offsets, alpha, hubs, byHub = {}, {}, {}, {}
	local big, i = 0, 1
	while true do
		local p = model:FindFirstChild("Body" .. i, true) :: BasePart?
		if not p then
			break
		end
		offsets[i] = p.CFrame
		alpha[i] = p.Transparency
		if p.Parent == model then
			big = i
		end
		local hub = p:GetAttribute("Hub") :: Vector3?
		if hub then
			local h = byHub[hub]
			if not h then
				h = { at = CFrame.new(hub), radius = p:GetAttribute("Radius") :: number, front = p:GetAttribute("Front") == true, parts = {} }
				byHub[hub] = h
				table.insert(hubs, h)
			end
			table.insert(h.parts, { index = i, rel = h.at:Inverse() * p.CFrame, spins = p:GetAttribute("Spins") == true })
		end
		i += 1
	end
	model:SetAttribute("Key", key)
	templateHubs[key] = hubs
	templateAlpha[key] = alpha
	templateBig[key] = big
	return model, offsets
end

local function buildTemplate(modelName: string, setIdx: number): (Model, { CFrame })
	local key = modelName .. "|" .. setIdx
	if PACKED then
		return packTemplate(modelName, key)
	end
	local m = Traffic.Models[modelName]
	local raw = m.raw
	local tint = setTint(Traffic.SetNames[setIdx] or Traffic.SetNames[1])
	local model = Instance.new("Model")
	model.Name = "Traffic_" .. modelName
	local offsets = {}
	local wheelInfo = {}
	local lift = raw.size[2] * S / 2 -- bounding-box centre above the road
	for i, e in raw.parts do
		-- { meshId, mainTex, sx, sy, sz, px, py, pz, mx, my, mz }
		local size = Vector3.new(e[3], e[4], e[5]) * S
		local p = Instance.new("Part")
		p.Name = "Body" .. i
		p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = size.Magnitude > 3
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = tint or Color3.fromRGB(163, 162, 165)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://" .. tostring(e[1])
		if m.atlas then
			mesh.TextureId = "rbxassetid://" .. tostring(m.atlas)
		end
		mesh.Scale = Vector3.new(e[3] / e[9], e[4] / e[10], e[5] / e[11]) * S
		-- Wheels (round: height = length, below the centre) keep the atlas's own greys.
		local wheel = math.abs(e[4] - e[5]) < 0.3 and e[4] > 2.5 and e[7] < 0
		if tint and not wheel then
			mesh.VertexColor = Vector3.new(tint.R, tint.G, tint.B)
		end
		mesh.Parent = p
		p.Parent = model
		offsets[i] = CFrame.new(e[6] * S, e[7] * S + lift, e[8] * S)
		if wheel then
			table.insert(wheelInfo, { index = i, radius = math.max(0.3, e[4] * S / 2), front = e[8] < 0 })
		end
	end
	model:SetAttribute("Key", key)
	templateWheels[key] = wheelInfo
	return model, offsets
end

local templateOffsets: { [string]: { CFrame } } = {}

-- Failed downloads -------------------------------------------------------------------------------
-- (2026-11-06, user: "I also see non textured white cars why?": a minute with no internet in a test, and the atlases of 10 models, set once on
-- their templates, never came: those cars stayed white, the untextured part colour, until the test ended.) Roblox remembers a failed image:
-- asking for the same id again makes no new request, and every spelling of an id is that same entry (checked by code 2026-11-06). The asset
-- thumbnail service gives the same square picture under fresh ids, 420 or 150 square (other sizes fail). So every ASSET_CHECK s
-- (checkAssets): a model in use whose atlas has failed wears FALLBACK colours instead of white, and moves on to the next of TEX_TRIES, the next
-- one only after ASSET_CHECK x the tries so far (the three span about a minute and a half, past a short drop); once one comes its cars wear it,
-- going back to the best that reads loaded; all tried and none came: they're asked for again every minute. A mesh that failed (the same
-- entry trouble, no other source) is asked for again every minute and set again on its cars once it reads loaded.
local ASSET_CHECK = 12
local TEX_TRIES = { "rbxassetid://%d", "rbxthumb://type=Asset&id=%d&w=420&h=420", "rbxthumb://type=Asset&id=%d&w=150&h=150" }
local FALLBACK = { -- a plain body colour for a model while its atlas is missing (picked by its name), its wheels WHEEL_FALLBACK
	Color3.fromRGB(150, 154, 160),
	Color3.fromRGB(64, 68, 74),
	Color3.fromRGB(32, 34, 38),
	Color3.fromRGB(40, 58, 96),
	Color3.fromRGB(128, 32, 32),
	Color3.fromRGB(46, 78, 58),
}
local WHEEL_FALLBACK = Color3.fromRGB(30, 30, 32)
local texTry: { [string]: number } = {} -- model name -> the TEX_TRIES entry in use (nil = 1)
local texTried: { [string]: number } = {} -- ...the furthest one tried
local texAt: { [string]: number } = {} -- ...os.clock() it last moved on
local texBad: { [string]: boolean } = {} -- ...its atlas is missing now: FALLBACK colours
local meshBad: { [number]: boolean } = {} -- mesh asset id -> failed, asked for again
local askAt = 0 -- os.clock() of the last round of asking again
local assetVersion = 0 -- bumped on every change (Inst.ver)

local function fetchStatus(content: string): Enum.AssetFetchStatus?
	local ok, st = pcall(ContentProvider.GetAssetFetchStatus, ContentProvider, content)
	return if ok then st else nil
end

local function failed(st: Enum.AssetFetchStatus?): boolean
	return st == Enum.AssetFetchStatus.Failure or st == Enum.AssetFetchStatus.TimedOut
end

local function ask(content: string)
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, { content })
	end)
end

local function fallbackColour(modelName: string): Color3
	local h = 0
	for i = 1, #modelName do
		h = (h * 31 + string.byte(modelName, i)) % 1000003
	end
	return FALLBACK[h % #FALLBACK + 1]
end

-- One car of model `key` (its template or a copy) as things stand: the atlas entry in use, its colours (FALLBACK while the atlas is missing,
-- else the paint as buildTemplate set it), and with `refresh` (true = every mesh, a table = those mesh ids) its meshes set again.
local function applyAssets(model: Model, key: string, refresh: any)
	local modelName = string.match(key, "^(.-)|") or key
	local m = Traffic.Models[modelName]
	if not m or PACKED then
		return
	end
	local tex = if m.atlas then string.format(TEX_TRIES[texTry[modelName] or 1], m.atlas) else nil
	local missing = texBad[modelName] == true
	local wheels = {}
	for _, w in templateWheels[key] or {} do
		wheels[w.index] = true
	end
	local tint = setTint(Traffic.SetNames[tonumber(string.match(key, "|(%d+)$")) or 1] or Traffic.SetNames[1])
	local plain = tint or Color3.fromRGB(163, 162, 165)
	local fallback = fallbackColour(modelName)
	for i, e in m.raw.parts do
		local p = model:FindFirstChild("Body" .. i) :: BasePart?
		local mesh = p and p:FindFirstChildOfClass("SpecialMesh")
		if p and mesh then
			if tex and mesh.TextureId ~= tex then
				mesh.TextureId = tex
			end
			local want = if not missing then plain elseif wheels[i] then WHEEL_FALLBACK else fallback
			if p.Color ~= want then
				p.Color = want
			end
			if refresh == true or (type(refresh) == "table" and refresh[e[1]]) then
				local id = "rbxassetid://" .. tostring(e[1])
				mesh.MeshId = ""
				mesh.MeshId = id
			end
		end
	end
end

local function checkAssets()
	if PACKED then
		return
	end
	local now = os.clock()
	local again = now - askAt >= 60
	if again then
		askAt = now
	end
	local changed = false
	local refresh: { [number]: boolean } = {}
	local seen: { [string]: boolean } = {}
	for key in templates do
		local modelName = string.match(key, "^(.-)|") or key
		local m = Traffic.Models[modelName]
		if seen[modelName] or not m then
			continue
		end
		seen[modelName] = true
		if m.atlas then
			local try = texTry[modelName] or 1
			local tried = texTried[modelName] or 1
			-- the best entry tried that reads loaded (the full one first)
			local best: number? = nil
			for i = 1, tried do
				if fetchStatus(string.format(TEX_TRIES[i], m.atlas)) == Enum.AssetFetchStatus.Success then
					best = i
					break
				end
			end
			if best then
				if best ~= try or texBad[modelName] then
					texTry[modelName] = best
					texBad[modelName] = nil
					changed = true
				end
			elseif failed(fetchStatus(string.format(TEX_TRIES[try], m.atlas))) then
				if not texBad[modelName] then
					texBad[modelName] = true
					changed = true
				end
				if tried < #TEX_TRIES and now - (texAt[modelName] or 0) >= ASSET_CHECK * tried then
					-- the next entry: a fresh request
					tried += 1
					texTried[modelName] = tried
					texTry[modelName] = tried
					texAt[modelName] = now
					ask(string.format(TEX_TRIES[tried], m.atlas))
					changed = true
				elseif tried >= #TEX_TRIES and again then
					for i = 1, tried do
						ask(string.format(TEX_TRIES[i], m.atlas))
					end
				end
			end
		end
		for _, e in m.raw.parts do
			local id = e[1]
			local st = fetchStatus("rbxassetid://" .. tostring(id))
			if failed(st) then
				meshBad[id] = true
				if again then
					ask("rbxassetid://" .. tostring(id))
				end
			elseif st == Enum.AssetFetchStatus.Success and meshBad[id] then
				meshBad[id] = nil
				refresh[id] = true
				changed = true
			end
		end
	end
	if not changed then
		return
	end
	assetVersion += 1
	for key, tpl in templates do
		applyAssets(tpl, key, refresh)
	end
	for _, inst in active do
		applyAssets(inst.model, inst.key, refresh)
		inst.ver = assetVersion
	end
	-- wrecks and anything else shown (their parts sit in the folder too)
	for _, model in if folder then folder:GetChildren() else {} do
		local key = model:GetAttribute("Key")
		if type(key) == "string" and model:IsA("Model") then
			applyAssets(model, key, refresh)
		end
	end
end
TrafficController.debugAssets = { check = checkAssets, apply = applyAssets, texTry = texTry, texTried = texTried, texBad = texBad, meshBad = meshBad, templates = templates, tries = TEX_TRIES, fallback = fallbackColour } -- (tests)

local function setDetail(inst: Inst, near: boolean)
	if inst.detail and inst.near ~= near then
		inst.near = near
		inst.detail.Parent = if near then inst.model else nil
		inst.count = if near then #inst.parts else inst.bigCount
		if near then
			inst.shown = nil -- they still stand where it last had them: move it on this frame, seen or not
		end
	end
end

local function acquire(car: any, dist: number): Inst
	local key = car.model .. "|" .. car.set
	local pool = pools[key]
	if pool and #pool > 0 then
		local inst = table.remove(pool) :: Inst
		inst.shown = nil -- its parts still stand where it was released: move it on its first frame
		if inst.ver ~= assetVersion then
			-- (a texture, colour or mesh changed while it waited: checkAssets)
			applyAssets(inst.model, key, true)
			inst.ver = assetVersion
		end
		setDetail(inst, dist < DETAIL)
		inst.model.Parent = folder
		return inst
	end
	local tpl = templates[key]
	if not tpl then
		local model, offsets = buildTemplate(car.model, car.set)
		templates[key] = model
		templateOffsets[key] = offsets
		tpl = model
	end
	local model = (tpl :: Model):Clone()
	local parts = {}
	for i = 1, #templateOffsets[key] do
		parts[i] = model:FindFirstChild("Body" .. i, true) :: BasePart
	end
	local inst: Inst = {
		model = model, parts = parts, offsets = templateOffsets[key], key = key, wheels = templateWheels[key] or {}, spin = 0, steer = 0, yaw = nil,
		count = #parts, bigCount = templateBig[key] or #parts, near = true, detail = if PACKED then model:FindFirstChild("Detail") else nil,
		alpha = templateAlpha[key], hubs = templateHubs[key], ver = assetVersion,
	}
	setDetail(inst, dist < DETAIL)
	model.Parent = folder
	return inst
end

-- (RaceOff's fades) every part at least `a` see-through (1 = gone) over its own transparency; a = 0 = as built. Writes only what changed.
local function setAlpha(inst: Inst, a: number)
	local alpha = inst.alpha
	for i, p in inst.parts do
		local v = if alpha then math.max(a, alpha[i]) else a
		if p.Transparency ~= v then
			p.Transparency = v
		end
	end
	faded[inst] = if a > 0 then true else nil
end

local function release(inst: Inst)
	inst.model.Parent = nil
	fadeIn[inst] = nil
	fadeOut[inst] = nil
	if faded[inst] then
		faded[inst] = nil
		for i, p in inst.parts do
			p.Transparency = if inst.alpha then inst.alpha[i] else 0
		end
	end
	local pool = pools[inst.key]
	if not pool then
		pool = {}
		pools[inst.key] = pool
	end
	table.insert(pool, inst)
end
TrafficController.debugAssets.acquire = acquire -- (tests: build/tools/asset_recover_sim.lua)
TrafficController.debugAssets.release = release
TrafficController.debugAssets.active = active

-- Focus: the player's car, else the camera.
local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") and car.PrimaryPart then car else nil
end

local function focus(): Vector3
	local car = myCar()
	if car then
		return (car.PrimaryPart :: BasePart).Position
	end
	local cam = workspace.CurrentCamera
	return if cam then cam.Focus.Position else Vector3.zero
end

local function drive(): any
	if driveController then
		return driveController
	end
	local m = script.Parent:FindFirstChild("DriveController")
	if m then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" then
			driveController = mod
		end
	end
	return driveController
end

-- Selection (4 Hz) ------------------------------------------------------------------------------

local function pick(t: number)
	if raceOff then
		return -- (racing on a ground track: no traffic for me, RaceOff; the cars still fading out go in frame())
	end
	local f = focus()
	local list = Traffic.query(plan, f, TC.RenderRadius, t)
	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	local want: { [number]: boolean } = {}
	local dist: { [number]: number } = {}
	for i = 1, math.min(#list, TC.MaxRendered) do
		local id = list[i].car.id
		dist[id] = list[i].dist
		if hidden[id] and list[i].dist > TC.HiddenUntilFar and not knocked[id] then
			hidden[id] = nil
		end
		if not hidden[id] or knocked[id] then
			want[id] = true
		end
	end
	for id in knocked do
		want[id] = true
	end
	for m in copKnockAt do
		if not m.Parent then
			copKnockAt[m] = nil
		end
	end
	local clock = os.clock()
	for id, untilT in passUntil do
		if clock > untilT then
			passUntil[id] = nil
		end
	end
	-- knocked cars that are out of range come back
	local inList: { [number]: boolean } = {}
	for _, hit in list do
		inList[hit.car.id] = true
	end
	for id in hidden do
		if not knocked[id] and not inList[id] then
			hidden[id] = nil
		end
	end
	for id, inst in active do
		if not want[id] then
			release(inst)
			active[id] = nil
		end
	end
	for id in want do
		if not active[id] then
			local inst = acquire(plan.cars[id], dist[id] or 0)
			active[id] = inst
			if RO and os.clock() - raceBackAt < RO.Back then
				-- just out of a ground race (RaceOff): it fades in, never pops in
				fadeIn[inst] = os.clock()
				setAlpha(inst, 1)
			end
		end
	end
	if PACKED then
		for id, inst in active do
			local d = dist[id]
			if knocked[id] then
				setDetail(inst, true) -- (a wreck lies where it lies: `dist` is where its lane would have it by now)
			elseif d then
				-- (a little further to lose them than to get them: a car on the line doesn't flip)
				setDetail(inst, d < (if inst.near then DETAIL * 1.15 else DETAIL))
			end
		end
	end
end

-- Crashes ----------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true
local groundFilterAt = 0
local function refreshGroundFilter()
	local list: { Instance } = { folder }
	for _, name in { "Cars", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	if workspace.CurrentCamera then
		table.insert(list, workspace.CurrentCamera)
	end
	groundParams.FilterDescendantsInstances = list
	groundFilterAt = os.clock()
end

-- Road / terrain height under a point (nil over nothing). The ray starts just above the
-- car (not high above it): starting high would land a car under an overpass or a sign
-- gantry on top of it and leave it floating there.
local function groundUnder(pos: Vector3, above: number): (number?, Vector3?)
	if os.clock() - groundFilterAt > 2 then
		refreshGroundFilter()
	end
	local res = workspace:Raycast(pos + Vector3.new(0, above, 0), Vector3.new(0, -(above + 80), 0), groundParams)
	if not res then
		return nil, nil
	end
	-- a kerb side or wall face is not a floor: clamp against level ground at that height
	return res.Position.Y, if res.Normal.Y > 0.6 then res.Normal else Vector3.yAxis
end

local function dropWreck(k: Knock)
	if k.ncc then
		for _, c in k.ncc do
			c:Destroy()
		end
		k.ncc = nil
	end
	k.proxy:Destroy()
end

local WRECK_SIDE_SHARE = 0.65 -- of the wrecks coming down on their wheels, roll this share onto a side

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include
overlapParams.RespectCanCollide = true

-- fly = { up, spin?, lift }: a car thrown harder than the plain knock (checkContacts: up and over
-- the player's car, or launched by a hit from behind): that upward speed, that spin (else the
-- knock's own tumble), Lift studs up at once
local function knock(car: any, cf: CFrame, push: Vector3, hitter: Model?, fly: { up: number, spin: Vector3?, lift: number }?)
	local id = car.id
	if knocked[id] then
		return
	end
	local was = active[id]
	if was and fadeIn[was] then
		fadeIn[was] = nil -- (fading in after a race, RaceOff: thrown, it shows whole)
		setAlpha(was, 0)
	end
	-- at most MaxWrecks: the oldest one not yet fading starts fading
	local n, oldest = 0, nil
	for _, k in knocked do
		if not k.fadeAt then
			n += 1
			if not oldest or k.t0 < oldest.t0 then
				oldest = k
			end
		end
	end
	if oldest and n >= (TC.MaxWrecks or math.huge) then
		oldest.fadeAt = os.clock()
	end
	local m = Traffic.Models[car.model]
	local size = if m and m.raw
		then Vector3.new(m.raw.size[1], m.raw.size[2], m.raw.size[3]) * S
		else Vector3.new(car.width or 7, 5, car.length or 15)
	if m and m.hull then
		-- (2026-11-12: the wreck's solid box is as wide and long as the car's body and wheels, not its mirrors)
		size = Vector3.new(m.hull.width, size.Y, m.hull.length)
	end
	local half = size / 2
	local proxy = Instance.new("Part")
	proxy.Name = "Wreck"
	proxy.Size = size
	proxy.Transparency = 1
	proxy.CanCollide = true
	proxy.CanQuery = false
	proxy.CanTouch = false
	proxy.CastShadow = false
	proxy.TopSurface = Enum.SurfaceType.Smooth
	proxy.BottomSurface = Enum.SurfaceType.Smooth
	proxy.CFrame = cf * CFrame.new(0, half.Y + 0.05 + (if fly then fly.lift else 0), 0)
	local mine = myCar()
	local mass = if mine and mine.PrimaryPart then (mine.PrimaryPart :: BasePart).AssemblyMass * 0.6 else 400
	proxy.CustomPhysicalProperties =
		PhysicalProperties.new(math.clamp(mass / (size.X * size.Y * size.Z), 0.02, 50), 0.45, 0.15, 1, 1)
	local function nocollide(model: Model): { Instance }
		local list = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local c = Instance.new("NoCollisionConstraint")
				c.Part0 = proxy
				c.Part1 = part
				c.Parent = proxy
				table.insert(list, c)
			end
		end
		return list
	end
	-- the hitter passes through it until they separate (they overlap at the moment of the hit), and my
	-- own car for good, whoever threw it (a cop too; Traffic.Hits: wrecks don't clutter the road)
	local ncc: { Instance }? = if hitter then nocollide(hitter) else nil
	if mine and mine ~= hitter then
		nocollide(mine) -- (parented to the proxy: gone with it)
	end
	proxy.Parent = folder
	-- fling: a hop, the push, and a roll / pitch that tips the top away from the hit (a low
	-- bumper trips it), plus some yaw: it tumbles and often ends on its side or roof
	local flat = Vector3.new(push.X, 0, push.Z)
	local dir = if flat.Magnitude > 1 then flat.Unit else cf.RightVector
	local sp = push.Magnitude
	local roll = Vector3.yAxis:Cross(dir) * math.clamp(2 + sp * 0.09, 3, 11) * (0.75 + 0.5 * math.random())
	-- a barrel roll about the long axis too (a car flips over sideways far more easily than end
	-- over end), strongest for head-on / rear hits, which the push alone only pitches
	local across = math.abs(dir:Dot(cf.RightVector))
	local side = if dir:Dot(cf.RightVector) > 0.2 then 1 elseif dir:Dot(cf.RightVector) < -0.2 then -1 elseif math.random() < 0.5 then -1 else 1
	local barrel = cf.LookVector * side * math.clamp(5 + sp * 0.06, 6, 11) * (0.35 + 0.65 * (1 - across)) * (0.75 + 0.5 * math.random())
	local wobble = Vector3.new(0, (math.random() - 0.5) * 5, 0)
	if fly then
		proxy.AssemblyLinearVelocity = push + Vector3.new(0, fly.up, 0)
		proxy.AssemblyAngularVelocity = fly.spin or (roll + barrel + wobble)
	else
		proxy.AssemblyLinearVelocity = push + Vector3.new(0, 32 + math.min(22, sp * 0.22), 0) -- ~0.35-0.55 s in the air at gravity 196
		proxy.AssemblyAngularVelocity = roll + barrel + wobble
	end
	knocked[id] = {
		proxy = proxy,
		cf = proxy.CFrame,
		half = half,
		t0 = os.clock(),
		rest = false,
		landed = nil,
		ncc = ncc,
		hitter = hitter,
		checkAt = os.clock() + 0.1,
		groundAt = 0,
		tServer = workspace:GetServerTimeNow(),
		reported = nil,
		reportAt = 0,
		steered = false,
		align = nil,
	}
	hidden[id] = true
end

-- A resting wreck near a cop is reported to the server (TrafficService keeps a box only cops
-- collide with, and pursuing cops steer around it); again when it has been pushed 4+ studs.
-- Unused since 2026-10-30 (Traffic.Hits: wrecks block no one); kept for a revert.
local lastReport = 0
local function reportWreck(id: number, k: Knock, now: number)
	if not k.rest or now < k.reportAt or now - lastReport < 0.3 then
		return
	end
	k.reportAt = now + 0.5
	if k.reported and ((k.reported :: CFrame).Position - k.cf.Position).Magnitude < 4 then
		return
	end
	local cars = workspace:FindFirstChild("Cars")
	local near = false
	if cars then
		for _, m in cars:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Police") == true and m.PrimaryPart and ((m.PrimaryPart :: BasePart).Position - k.cf.Position).Magnitude < 300 then
				near = true
				break
			end
		end
	end
	if near then
		lastReport = now
		k.reported = k.cf
		Net.send("Wreck", id, k.tServer, k.cf, k.proxy.Size)
	end
end

-- Follow the wreck's physics box; returns the road-level pivot the car's parts hang from.
local function stepKnock(k: Knock, now: number): CFrame
	local proxy = k.proxy
	-- the hitter collides with it again once they no longer overlap; never my own car (Traffic.Hits,
	-- 2026-10-30: a wreck I made is a ghost to it for good, so wrecks don't clutter the road)
	if k.ncc and now >= k.checkAt and k.hitter ~= myCar() then
		k.checkAt = now + 0.1
		local hitter = k.hitter
		local apart = true
		if hitter and hitter.Parent and now - k.t0 < 3 then
			overlapParams.FilterDescendantsInstances = { hitter }
			apart = #workspace:GetPartBoundsInBox(proxy.CFrame, proxy.Size + Vector3.new(0.6, 0.6, 0.6), overlapParams) == 0
		end
		if apart then
			for _, c in k.ncc :: { Instance } do
				c:Destroy()
			end
			k.ncc = nil
		end
	end
	local cf = proxy.CFrame
	-- user: wrecks "typically not" land on their wheels. A box this flat settles on its wheels
	-- about 40 % of the time, so once it is coming down the right way up, about two in three
	-- are rolled on over onto the side that is already lower (a soft AlignOrientation keeping
	-- the yaw, so it still tumbles under physics), then let go.
	if not k.steered and now - k.t0 > 0.6 then
		k.steered = true
		if cf.UpVector.Y > 0.5 and math.random() < WRECK_SIDE_SHARE then
			local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
			local roll = if cf.RightVector.Y < 0 then -math.pi / 2 else math.pi / 2
			local att = Instance.new("Attachment")
			att.Parent = proxy
			local al = Instance.new("AlignOrientation")
			al.Mode = Enum.OrientationAlignmentMode.OneAttachment
			al.Attachment0 = att
			al.CFrame = CFrame.lookAt(Vector3.zero, look) * CFrame.Angles(0, 0, roll)
			al.Responsiveness = 14
			al.MaxAngularVelocity = 7
			al.MaxTorque = proxy.AssemblyMass * workspace.Gravity * 12
			al.Parent = proxy
			k.align = al
		end
	end
	if k.align and (now - k.t0 > 3 or math.abs(cf.UpVector.Y) < 0.05) then
		k.align:Destroy()
		k.align = nil
	end
	-- safety net: a box tunnelled into the road (a very fast hit) is put back on top of it
	if now - k.groundAt > 0.2 then
		k.groundAt = now
		local reach = math.abs(cf.RightVector.Y) * k.half.X + math.abs(cf.UpVector.Y) * k.half.Y + math.abs(cf.LookVector.Y) * k.half.Z
		local g = groundUnder(cf.Position, reach + 0.5)
		if g and cf.Position.Y - reach < g - 0.3 then
			cf += Vector3.new(0, g - (cf.Position.Y - reach) + 0.05, 0)
			proxy.CFrame = cf
		end
	end
	k.cf = cf
	local still = proxy.AssemblyLinearVelocity.Magnitude < 0.8 and proxy.AssemblyAngularVelocity.Magnitude < 0.5
	k.rest = still and now - k.t0 > 0.8
	if k.rest and not k.landed then
		local up = cf.UpVector.Y
		k.landed = if up > 0.7 then "wheels" elseif up < -0.7 then "roof" elseif math.abs(cf.LookVector.Y) > 0.7 then "nose" else "side"
	end
	return cf * CFrame.new(0, -k.half.Y, 0)
end

-- Studio test hooks (clip tests): knock a rendered car, list the knocked ones.
function TrafficController.debugKnock(id: number, push: Vector3): boolean
	local car = plan and plan.cars[id]
	if not car or not active[id] or not RunService:IsStudio() then
		return false
	end
	local cf = Traffic.state(car, workspace:GetServerTimeNow())
	knock(car, cf, push, myCar())
	return true
end

-- A traffic car hit a player on foot (called by the feel agent's PedHitController on the victim's
-- client): a short nose dip, a little roll and a sideways shove that fade over JOLT_TIME; the car
-- stays on its lane (no wreck: a person is light). Returns whether the car was found.
local JOLT_TIME = 0.45
function TrafficController.pedestrianHit(id: number, at: Vector3, speed: number): boolean
	local inst = active[id]
	if not inst or knocked[id] then
		return false
	end
	local cf = inst.cf or inst.parts[1].CFrame -- (the pose: an out-of-view car's parts aren't moved)
	local side = if (at - cf.Position):Dot(cf.RightVector) >= 0 then 1 else -1
	local k = math.clamp((speed or 30) / 120, 0.2, 1)
	inst.jolt = { t = os.clock(), pitch = 0.09 * k, roll = 0.05 * k * side, shove = -0.35 * k * side }
	return true
end

function TrafficController.debugActive(): ({ [number]: any }, { [number]: any })
	return active, knocked
end

-- My car ran into it (ChaseConfig.Traffic.HitJolt): a jolt away from the hit, on its lane.
local HJ = TC.HitJolt
local function nudge(id: number, at: Vector3, closing: number)
	local inst = active[id]
	if not inst or knocked[id] or not HJ then
		return
	end
	local cf = inst.cf or inst.parts[1].CFrame
	local side = if (at - cf.Position):Dot(cf.RightVector) >= 0 then 1 else -1
	local k = math.clamp(closing / HJ.Full, 0.25, 1)
	inst.jolt = { t = os.clock(), pitch = HJ.Pitch * k, roll = HJ.Roll * k * side, shove = -HJ.Shove * k * side, dur = HJ.Time }
end

local function checkContacts(t: number, poses: { [number]: CFrame }, speeds: { [number]: number })
	if raceOff then
		parkedHit = nil
		return -- (racing on a ground track: no traffic to meet, mine or a cop's; RaceOff)
	end
	-- the player's car
	-- only while I drive it: a parked car (I'm on foot) is left alone
	local car = if player:GetAttribute("ClientMode") == "Driving" then myCar() else nil
	if car then
		-- an over-flip (FLY pressed next to a car, AChassis/Arcade.flip) goes over traffic: no
		-- hits on the way (it starts low beside the car it clears)
		local dcs = drive()
		local sim = dcs and dcs.sim and dcs.sim()
		local fl = sim and sim.arcade and sim.arcade.flipping
		if fl and fl.over then
			car = nil
		end
		-- racing (races local copy 2026-11-06): racers ghost through every other car, traffic included. Traffic is drawn
		-- and hit on this client only, so the server can't do it: no contacts while my car has RaceGhost
		if car and car:GetAttribute("RaceGhost") == true then
			car = nil
		end
	end
	-- standing in the road (Traffic.Parked): moving off, or away from where a car hit me, ends it
	local PK = TC.Parked
	if parkedHit and car and PK then
		local ch = car.PrimaryPart :: BasePart
		local v = ch.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude >= PK.Speed or (ch.Position - parkedHit).Magnitude > PK.Leave then
			parkedHit = nil
		end
	elseif not car then
		parkedHit = nil
	end
	if car and os.clock() - lastCrash > 0.35 then
		local ch = car.PrimaryPart :: BasePart
		local cf = ch.CFrame
		local half = Vector2.new(BodyKits.hit(car:GetAttribute("Body"))) -- my car's body's box (2026-11-21)
		local pv = ch.AssemblyLinearVelocity
		local pvFlat = Vector3.new(pv.X, 0, pv.Z)
		local FO = TC.FlyOver
		local HT = TC.Hits
		local clock = os.clock()
		-- by my speed (Traffic.Hits, 2026-10-30): fast = it is thrown, medium = HitJolt's jolt (slow with no
		-- gas: no hit at all, below)
		local fast = HT ~= nil and pvFlat.Magnitude >= HT.Fly
		-- how far my throws fly, x (2026-11-06, the Roadster V2; user: "it should have ... hitting cars twice as far"): the Body item's stat.throw
		-- (Config.Cosmetics.Body; the Roadster's none = 1). Every throw of mine at Hits.Fly+ (MyHit, FlyOver over me or aside) leaves with its whole
		-- velocity x sqrt(throw), sideways and up alike, so its whole path is throw x as long and as high (the car model local copy's MyThrow); its spin
		-- unchanged. Cops' throws (PoliceKnockSpeed, Fly+) don't follow.
		local bodyItem = Config.findCosmetic("Body", car:GetAttribute("Body"))
		local throwK = math.sqrt(math.max(0, tonumber(bodyItem and bodyItem.stat and bodyItem.stat.throw) or 1))
		local ghost: boolean? = nil -- (asked of DriveController only on a contact)
		for id, pose in poses do
			local dist = (pose.Position - cf.Position).Magnitude
			if knocked[id] or dist > 40 or (passUntil[id] or 0) > clock then
				continue
			end
			local c = plan.cars[id]
			local tv = pose.LookVector * (speeds[id] or 0)
			local tvFlat = Vector3.new(tv.X, 0, tv.Z)
			local away = Vector3.new(cf.Position.X - pose.Position.X, 0, cf.Position.Z - pose.Position.Z)
			away = if away.Magnitude > 1e-3 then away.Unit else -pose.LookVector
			local rel = pv - tv
			local severity = math.max(0, -rel:Dot(away))
			-- who hit whom (user 2026-10-27, ChaseConfig.Traffic.FlyOver): it coming at me faster
			-- than I go at it, or head-on: it goes over me and my car isn't thrown back
			local theirs, mine = tvFlat:Dot(away), -pvFlat:Dot(away)
			local headOn = theirs > FO.MinSpeed and mine > FO.MinSpeed and tvFlat.Unit:Dot(pvFlat.Unit) < -FO.HeadOnCos
			local struck = not headOn and theirs > FO.MinSpeed and theirs > mine
			local flies = fast and (headOn or struck) and severity >= FO.MinClosing
			-- (2026-11-12: against the car's real outline, Traffic.overlapCar; its bounding box until then)
			local hit = dist < 22 and Traffic.overlapCar(cf, half, pose, c)
			if not hit and flies then
				-- launched a moment before the boxes touch, so it is up by the time it gets here
				hit = Traffic.overlapCar(cf + pvFlat * FO.Lead, half, pose + tvFlat * FO.Lead, c)
			end
			if hit and ghost == nil then
				-- slow with no gas: whoever hit whom, no crash, no sound, no jolt (user: "if you are moving
				-- slow you go through cars and no sfx plays. Like if moving slow + not pressing gas")
				ghost = false
				if HT and pvFlat.Magnitude < HT.Ghost then
					local dc = drive()
					local ok, st = pcall(function()
						return dc and dc.state and dc.state()
					end)
					ghost = not (ok and type(st) == "table" and (st.pedal or 0) >= 0.05)
				end
			end
			if hit and (parkedHit or ghost) then
				-- it drives through my car: slow with no gas, or my car stands in the road and a car already
				-- hit it
				passUntil[id] = clock + (if HJ then HJ.Pass else 1.5)
				local kind = if ghost then "ghost" else "parked"
				TrafficController.debugHits[kind] += 1
				continue
			end
			if hit then
				local impulse = away * (severity * TC.CrashImpulse + 8) - Vector3.new(rel.X, 0, rel.Z) * 0.35
				lastCrash = os.clock()
				if PK and pvFlat.Magnitude < PK.Speed then
					parkedHit = cf.Position -- the first car to hit my standing car (the rest pass)
				end
				local dc = drive()
				if dc and dc.crash then
					-- (+ its own speed toward me: Arcade.crash softens a hit by who hit whom; struck = it
					-- ran into me: felt, no shove; head-on: slows me with a small shove back; mine = I ran
					-- into it: never a wreck, at any speed)
					pcall(dc.crash, impulse, severity, theirs, if headOn then "headon" elseif struck then "struck" else "mine")
				end
				-- a car I hit and flipped counts toward a hit-and-run (WantedService; 2026-11-21, user: "for the hitting cars to start
				-- police, lets make it how many cars you hit and flip"): both throws below (Hits.Fly+), not the medium-speed jolt (it
				-- drives on) and not a car that ran into me ("struck": traffic can't brake)
				if fast and not struck then
					Net.send("NpcHit", "car", id, workspace:GetServerTimeNow())
				end
				if not fast then
					-- medium speed: it jolts and drives on along its lane, through my car for a moment (since
					-- 2026-10-29, Traffic.HitJolt; user 2026-10-30: "Current hitting cars should stay static at
					-- medium speed")
					nudge(id, cf.Position, severity)
					passUntil[id] = clock + (if HJ then HJ.Pass else 1.5)
					TrafficController.debugHits.jolt += 1
				elseif headOn or struck then
					TrafficController.debugHits.fly += 1
					Net.send("Bump", id, workspace:GetServerTimeNow()) -- (quests: BUMP CARS)
					-- fast, head-on / it ran into me: up and over my car flipping end over end (FlyOver; as before
					-- 2026-10-29), or aside under MinClosing
					if flies then
						local up = math.clamp(workspace.Gravity / 2 * (FO.PassLength / math.max(1, severity) + FO.Lead + 0.15), FO.UpMin, FO.UpMax)
						local spin = -pose.RightVector * FO.Spin + Vector3.new(0, (math.random() - 0.5) * 1.5, 0)
						local way = if tvFlat.Magnitude > 1 then tvFlat.Unit else -away
						-- (its extra push only while I'm fast too, like my own hits)
						local MH = TC.MyHit
						local top = math.max(MH.SlowSpeed + 1, tonumber(car:GetAttribute("TopSpeed")) or 120)
						local f = math.clamp((pvFlat.Magnitude - MH.SlowSpeed) / (top - MH.SlowSpeed), 0, 1) ^ MH.Curve
						knock(c, pose, (tvFlat * FO.Carry + way * FO.Boost * f) * throwK, car, { up = up * throwK, spin = spin, lift = FO.Lift })
					elseif throwK == 1 then
						knock(c, pose, tv * 0.5 - away * FO.AsideShove, car)
					else
						local push = (tv * 0.5 - away * FO.AsideShove) * throwK
						knock(c, pose, push, car, { up = (32 + math.min(22, push.Magnitude / throwK * 0.22)) * throwK, lift = 0 }) -- (the knock's own hop, x throwK)
					end
				else
					-- fast, I ran into it: thrown by how fast I was going (MyHit, as before 2026-10-29; user
					-- 2026-10-30: "Make it so when you hit a car they fly again instead of being static")
					TrafficController.debugHits.fly += 1
					Net.send("Bump", id, workspace:GetServerTimeNow()) -- (quests: BUMP CARS)
					local MH = TC.MyHit
					local top = math.max(MH.SlowSpeed + 1, tonumber(car:GetAttribute("TopSpeed")) or 120)
					local f = math.clamp((pvFlat.Magnitude - MH.SlowSpeed) / (top - MH.SlowSpeed), 0, 1) ^ MH.Curve
					local relFlat = Vector3.new(rel.X, 0, rel.Z)
					local push = tv + relFlat * (0.55 + (MH.Push - 0.55) * f) - away * (6 + (MH.Shove - 6) * f)
					local plain = 32 + math.min(22, push.Magnitude * 0.22) -- (the knock's own hop)
					local up = plain + (MH.Up + math.min(MH.UpMax, severity * MH.UpPerClosing) - plain) * f
					knock(c, pose, push * throwK, car, { up = up * throwK, lift = 0 })
				end
				break
			end
		end
	end
	-- police cars jolt the traffic they hit (visual; the server slows or spins the cop), only while
	-- moving and one car per cooldown: a stopped / stuck cop on a lane is passed through. They knocked
	-- it flying until 2026-10-29 (user: "cops shouldnt be able to hit cars and they go flying"); it
	-- jolts and drives on through the cop (HitJolt, like my own hits), and since 2026-10-30 a cop doing
	-- Traffic.Hits.Fly+ (95 MPH) throws it again (user: "going 95+ should cause the car to fly. same for
	-- cops too"), its wreck a ghost to my car like mine
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		local clock = os.clock()
		for _, m in cars:GetChildren() do
			-- (only cops this client shows: another player's pass through my traffic, Shared/CopView)
			if m:IsA("Model") and m:GetAttribute("Police") == true and m.PrimaryPart and CopView.shows(m) then
				local ch = m.PrimaryPart :: BasePart
				local cf = ch.CFrame
				local cv = ch.AssemblyLinearVelocity
				if Vector3.new(cv.X, 0, cv.Z).Magnitude < (TC.PoliceKnockSpeed or 0) or clock - (copKnockAt[m] or -math.huge) < (TC.PoliceKnockCooldown or 0) then
					continue
				end
				for id, pose in poses do
					if not knocked[id] and (passUntil[id] or 0) <= clock and (pose.Position - cf.Position).Magnitude < 20 then
						local c = plan.cars[id]
						if Traffic.overlapCar(cf, Vector2.new(3.5, 7.3), pose, c) then
							local cvFlat = Vector3.new(cv.X, 0, cv.Z)
							if TC.Hits and cvFlat.Magnitude >= TC.Hits.Fly then
								-- (the pre-2026-10-29 plough: its own speed + half the cop's, the knock's hop)
								knock(c, pose, pose.LookVector * (speeds[id] or 0) + cvFlat * 0.5, m)
								TrafficController.debugHits.copFly += 1
							else
								nudge(id, cf.Position, (cvFlat - pose.LookVector * (speeds[id] or 0)).Magnitude)
								passUntil[id] = clock + (if HJ then HJ.Pass else 1.5)
								TrafficController.debugHits.copJolt += 1
							end
							copKnockAt[m] = clock
							break
						end
					end
				end
			end
		end
	end
end

-- Frame -------------------------------------------------------------------------------------------

local partsBuf: { BasePart } = {}
local cfBuf: { CFrame } = {}
-- this frame's poses / speeds for checkContacts (reused, not new tables every frame)
local posesBuf: { [number]: CFrame } = {}
local speedsBuf: { [number]: number } = {}

-- Ground races (RaceOff), once a frame before the pick: into one, every car fades out from where it is (a wreck by its own fade: not
-- solid at once); out of one, the cars still fading out come back from where their fade had them, and cars taken for RaceOff.Back s
-- fade in (pick).
local function raceGate(now: number)
	local off = RO ~= nil and Traffic.raceOff(player)
	if off == raceOff then
		return
	end
	raceOff = off
	if not off then
		raceBackAt = now
	end
	for id, inst in active do
		local k = knocked[id]
		if off then
			if k then
				k.fadeAt = k.fadeAt or now
			else
				local fi = fadeIn[inst]
				fadeIn[inst] = nil
				fadeOut[inst] = now - (if fi then math.clamp(1 - (now - fi) / RO.In, 0, 1) else 0) * RO.Out
			end
		else
			local fo = fadeOut[inst]
			if fo then
				fadeOut[inst] = nil
				fadeIn[inst] = now - (1 - math.clamp((now - fo) / RO.Out, 0, 1)) * RO.In
			end
		end
	end
end

local function frame(dt: number)
	if not plan or (PACKED and not packFolder) then
		return
	end
	local t = workspace:GetServerTimeNow()
	local now = os.clock()
	raceGate(now) -- (before the pick: a race's first frame takes no car)
	pickAcc += dt
	if pickAcc >= 0.25 then
		pickAcc = 0
		pick(t)
	end
	table.clear(partsBuf)
	table.clear(cfBuf)
	table.clear(posesBuf)
	table.clear(speedsBuf)
	local poses, speeds = posesBuf, speedsBuf
	local n = 0 -- entries in partsBuf / cfBuf
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local view = ViewCull.frame()
	for id, inst in active do
		local cf
		local rolling = false
		local k = knocked[id]
		-- a ground race's fades (RaceOff): faded out = gone, faded in = as built
		local fo = if k then nil else fadeOut[inst]
		if fo and now - fo >= RO.Out then
			release(inst)
			active[id] = nil
			continue
		end
		local fi = if k then nil else fadeIn[inst]
		if fi and now - fi >= RO.In then
			fadeIn[inst] = nil
			setAlpha(inst, 0)
			fi = nil
		end
		if k then
			cf = stepKnock(k, now)
			-- (no reportWreck since 2026-10-30: a wreck blocks no one, cops included; Traffic.Hits)
			-- cleared out of sight (off screen or far), or faded out in view once it has lain
			-- still WreckRestSeconds / lived WreckMaxSeconds / is past MaxWrecks
			local clear = false
			if k.rest then
				k.restAt = k.restAt or now
			else
				k.restAt = nil
			end
			if not k.fadeAt and ((k.restAt and now - k.restAt > (TC.WreckRestSeconds or math.huge)) or now - k.t0 > (TC.WreckMaxSeconds or math.huge)) then
				k.fadeAt = now
			end
			if k.fadeAt then
				if k.proxy.CanCollide then
					-- nothing bumps into a fading wreck (anchored: it would fall through the road)
					k.proxy.Anchored = true
					k.proxy.CanCollide = false
				end
				local a = math.clamp((now - k.fadeAt) / math.max(0.05, TC.WreckFadeSeconds or 0.8), 0, 1)
				faded[inst] = true
				for i, p in inst.parts do
					p.Transparency = if inst.alpha then math.max(a, inst.alpha[i]) else a
				end
				if a >= 1 then
					clear = true
				end
			end
			if not clear and now - k.t0 > TC.TumbleSeconds then
				local centre = k.cf.Position
				local onScreen = false
				if cam then
					local _, vis = cam:WorldToViewportPoint(centre)
					onScreen = vis
				end
				clear = not onScreen or (centre - camPos).Magnitude > TC.HiddenUntilFar or now - k.t0 > 45
			end
			if clear or k.cf.Position.Y < -200 then
				if k.reported then
					Net.send("WreckGone", id)
				end
				dropWreck(k)
				knocked[id] = nil
				release(inst)
				active[id] = nil
				continue
			end
		else
			local speed
			cf, speed = Traffic.state(plan.cars[id], t)
			poses[id] = cf
			speeds[id] = speed
			local j = inst.jolt
			if j then
				local age = now - j.t
				local dur = j.dur or JOLT_TIME
				if age >= dur then
					inst.jolt = nil
				else
					local f = math.sin(math.pi * age / dur) -- up and back down
					cf = cf * CFrame.new(j.shove * f, 0, 0) * CFrame.Angles(-j.pitch * f, 0, j.roll * f)
				end
			end
			-- wheels roll by the distance driven and the front axle steers with the turn
			-- (user: "realised other cars dont have their wheels rolling")
			if (#inst.wheels > 0 or inst.hubs) and inst.near and (cf.Position - camPos).Magnitude < WHEEL_RANGE then
				rolling = true
				inst.spin = (inst.spin + (speed or 0) * dt) % 4096
				local look = cf.LookVector
				local yaw = math.atan2(-look.X, -look.Z)
				local target = 0
				if inst.yaw and dt > 0 and (speed or 0) > 2 then
					local d = (yaw - inst.yaw + math.pi) % (2 * math.pi) - math.pi
					-- bicycle model: steer angle ~ wheelbase x yaw rate / speed
					target = math.clamp(math.atan(9 * (d / dt) / speed), -0.45, 0.45)
				end
				inst.yaw = yaw
				inst.steer += (target - inst.steer) * math.min(1, dt * 8)
			else
				inst.yaw = nil
			end
		end
		inst.cf = cf
		-- out of view (where it is and where its parts stand): leave the parts, move nothing
		local shown = inst.shown
		if not k and shown then
			local c = plan.cars[id]
			local r = math.max(c.length or 16, c.width or 7) * 0.5 + 2 + ViewCull.MARGIN
			if not ViewCull.visible(view, cf.Position, r) and not ViewCull.visible(view, shown.Position, r) then
				continue
			end
		end
		inst.shown = cf
		if fo then
			setAlpha(inst, math.clamp((now - fo) / RO.Out, 0, 1))
		elseif fi then
			setAlpha(inst, math.clamp(1 - (now - fi) / RO.In, 0, 1))
		end
		local offsets, parts, first = inst.offsets, inst.parts, n
		for i = 1, inst.count do
			n += 1
			partsBuf[n] = parts[i]
			cfBuf[n] = cf * offsets[i]
		end
		if rolling then
			-- turn the wheel entries just added into their rolled / steered poses (from the
			-- cf * offset already there: the same products in the same order as before)
			local steerCF = CFrame.Angles(0, inst.steer, 0)
			for _, w in inst.wheels do
				local slot = first + w.index
				local spinCF = CFrame.Angles(-inst.spin / w.radius, 0, 0)
				cfBuf[slot] = if w.front then cfBuf[slot] * steerCF * spinCF else cfBuf[slot] * spinCF
			end
			if inst.hubs then
				for _, h in inst.hubs do
					local hub = if h.front then cf * h.at * steerCF else cf * h.at
					local rolled = hub * CFrame.Angles(-inst.spin / h.radius, 0, 0)
					for _, w in h.parts do
						cfBuf[first + w.index] = (if w.spins then rolled else hub) * w.rel
					end
				end
			end
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(partsBuf, cfBuf, Enum.BulkMoveMode.FireCFrameChanged)
	end
	checkContacts(t, poses, speeds)
end

function TrafficController.plan(): any
	return plan
end

function TrafficController.renderedCount(): number
	local n = 0
	for _ in active do
		n += 1
	end
	return n
end

function TrafficController:Init()
	local f = workspace:FindFirstChild("LocalTraffic")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalTraffic"
		f.Parent = workspace
	end
	folder = f :: Folder
	Net.listen("TrafficPlan", function(wire)
		if type(wire) ~= "table" then
			return
		end
		local m = Shared:WaitForChild("RoadNetwork", 20)
		if not m then
			return
		end
		local RN = require(m :: ModuleScript) :: any
		local ok, result = pcall(Traffic.inflate, RN, wire)
		if ok then
			for id, inst in active do
				release(inst)
				active[id] = nil
			end
			for _, k in knocked do
				dropWreck(k)
			end
			table.clear(knocked)
			table.clear(hidden)
			plan = result
		else
			warn("[TrafficController] plan:", result)
		end
	end)
end

function TrafficController:Start()
	if PACKED then
		task.spawn(function()
			packFolder = ReplicatedStorage:WaitForChild("RoadsterAssets"):WaitForChild("TrafficLowPoly")
		end)
	end
	RunService:BindToRenderStep("RoadsterTraffic", Enum.RenderPriority.Last.Value - 2, function(dt)
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[TrafficController]", err)
		end
	end)
	-- failed atlases and meshes tried again (checkAssets)
	task.spawn(function()
		while true do
			task.wait(ASSET_CHECK)
			local ok, err = pcall(checkAssets)
			if not ok then
				warn("[TrafficController] assets:", err)
			end
		end
	end)
end

return TrafficController
