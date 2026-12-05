# Three fixes after the Roadster V2 port (2026-11-07; the user's words, relayed by the "Tesla Roadster Chase mobile optimization" session):
#   1. "in live ggame update the old car to have the new wheels": the Roadster gets the six-bar Blender wheels ([TEST]'s, from the 2026-11-03 wheel work:
#      Visuals' WHEEL_MESHES / buildMeshWheel, WheelMode; Gloss Black's mesh finish for every car; RimEdge in the far-away LOD; spin by rate on every
#      car with mesh wheels; the mesh upgrade check for both bodies).
#   2. "clicking on the roadster v2 in shop sometimes is delayed and glitched": its first build waited inside the click for every download (body, wheels,
#      back end, cabin; ~1-1.4 s here, more on a phone) while the shop was half redrawn. VisualsV2.prefetch / ready, Visuals.prefetch / ready(body); the
#      shop starts the V2's downloads when it opens and shows the V2's picture until it can build it at once; the lobby turntable keeps each car it built.
#   3. "For premum adjust it so its 60% is the blue, 25% is purple etc, even if it doesnt match their rarities": the Premium crate's rows carry the colour
#      they show there, by their odds (60 Rare, 25 Epic, 10 Legendary, 4 Mythic, 1 Exotic); the items keep their own rarity everywhere else.
# Same machinery as merge_main.py: each anchor found exactly once in main's file as it is on disk now; a hunk already there is skipped. Run only under
# build\PORT_LOCK.txt.   python -I merge_fix2.py [--dry] [--root <src>]
import argparse, os, sys

MAIN_SRC = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\src"
HUNKS = []


def hunk(path, anchor, replacement):
    HUNKS.append((path, anchor, replacement))


# ================================================================ 1. the Roadster's wheels ================================================================
V = r"Shared\Visuals.lua"
hunk(V,
     '''-- reverse lens), the tail panel / diffuser with four outlets (exhaust + boost anchors), black
-- five-spoke wheels (no side mirrors since 2026-10-24), jets, the retracting flat rear wing (WING)
''',
     '''-- reverse lens), the tail panel / diffuser with four outlets (exhaust + boost anchors), black
-- six-bar wheels from Blender (WHEEL_MESHES; no side mirrors since 2026-10-24), jets, the retracting flat rear wing (WING)
''')

hunk(V,
     '''	cap = Color3.fromRGB(24, 24, 26),
}
local function buildWheel(b, st, x, z, front)
	local side = x < 0 and -1 or 1
''',
     '''	cap = Color3.fromRGB(24, 24, 26),
}

-- The wheel as uploaded meshes (2026-11-03, user with two photos: "lets work on the wheels on the
-- tesla roadster too. look and use the references and lets remake them in blender"; back on the Roadster 2026-11-07, user: "in live ggame update
-- the old car to have the new wheels"; [TEST]'s code, word for word): modelled in
-- Blender by build/tools/wheel_model.py from assets/references/roadster-wheels, uploaded by
-- build/tools/wheel_mesh_upload.lua. A white disc with a step, six wide gloss black bars with light
-- chamfers, dark slits with gold glints, a dark cap with a small emblem, lettering on the tyre (an
-- overlay image: the rest of the tyre is its vertex colour). One mesh per thing the shop paints, under
-- the old part names, so CosmeticFxController's roles, ItemPreview and the far-away LOD work as before:
-- Tyre (never repainted), RimEdge, RimDisc, StarSpoke (all six bars), HubCap. One mesh for all four
-- corners: +X is the outer face, left wheels turn it half way round Y (a rotation, not a mirror; the
-- photos show the same handedness on both sides of the car) and the rear tyre stretches it to TWR.
-- Each entry: asset id, triangles, its bounds' centre in the wheel frame (on a tyre WHEEL_W wide), its
-- size. A missing id, WHEEL_MESH_ON false or ReplicatedStorage.RoadsterEscape ForcePartsWheels = true
-- keep the wheel of parts below (model attribute WheelMode); a failed load retries every WHEEL_RETRY s
-- and CarVisualController swaps those cars later. Any change to the model: re-export, re-upload,
-- paste the new rows (wheel_mesh_upload W.rows()).
local WHEEL_MESH_ON = true
local WHEEL_RETRY = 20
local WHEEL_W = 0.9
local WHEEL_MESHES = {
	Tyre = { id = 84414572998550, tris = 208, center = V3(0, 0, 0), size = V3(0.9, 2.6, 2.585757) },
	RimEdge = { id = 84167542499860, tris = 60, center = V3(0.3985, 0, 0), size = V3(0.067, 2.21, 2.197893) },
	RimDisc = { id = 125661227688635, tris = 136, center = V3(0.2975, 0, 0), size = V3(0.295, 2.11, 2.4) },
	StarSpoke = { id = 104099286823260, tris = 42, center = V3(0.43, 0, 0), size = V3(0.03, 1.94, 1.789089) },
	HubCap = { id = 136910438096452, tris = 34, center = V3(0.4375, 0, 0), size = V3(0.009, 0.41, 0.41) },
}
local WHEEL_LETTERING = 71130365161778 -- the tyre's overlay image, NC_TRC_Wheel_TyreMarks (0 = none: the tyre has no marks)
-- The looks that aren't the mesh's own vertex colours (the shop's rims repaint all but the tyre).
local WHEEL_LOOK = {
	RimEdge = { color = WHEEL.lip, material = METAL, reflectance = 0.08 },
	RimDisc = { color = Color3.fromRGB(228, 230, 234), material = SMOOTH, reflectance = 0 }, -- 0: the dark cone in the slits stays dark, any more mirrors the sky on it
	-- gloss black = Metal with a little reflectance: dark SmoothPlastic mirrors the sky and reads grey-green
	-- (seen on these bars at 0.02 too), Metal at 0.05 reads flat black
	StarSpoke = { color = Color3.fromRGB(22, 23, 27), material = METAL, reflectance = 0.14 },
	HubCap = { color = Color3.fromRGB(34, 35, 38), material = METAL, reflectance = 0.08 },
}

local wheelTemplates, wheelLoading, wheelRetryAt, wheelError, wheelDebug = nil, false, 0, nil, nil
local lastWheels = "Parts"

local function wheelsWanted()
	if not WHEEL_MESH_ON then return false end
	local folder = ReplicatedStorage:FindFirstChild("RoadsterEscape")
	return not (folder and folder:GetAttribute("ForcePartsWheels") == true)
end

-- Every wheel mesh, loaded side by side, all or nothing.
local function loadWheels()
	for name, row in pairs(WHEEL_MESHES) do
		if not row.id or row.id == 0 then return nil, "no mesh asset for " .. name end
	end
	local made, pending, failure = {}, 0, nil
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
	for name, row in pairs(WHEEL_MESHES) do
		pending += 1
		task.spawn(function()
			local ok, mp = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(row.id)), options)
			end)
			if ok and mp then
				made[name] = mp
			else
				failure = failure or (name .. ": " .. tostring(mp))
			end
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 30 do
		task.wait()
	end
	if failure or pending > 0 then
		for _, mp in pairs(made) do mp:Destroy() end
		return nil, failure or "wheel meshes timed out"
	end
	if WHEEL_LETTERING ~= 0 then
		made.Tyre.TextureID = "rbxassetid://" .. tostring(WHEEL_LETTERING)
	end
	return made
end

-- Starts loading the wheel meshes without waiting (createRoadster calls it first, so they load
-- alongside the body).
local function wheelPrefetch()
	if wheelDebug or wheelTemplates or wheelLoading or not wheelsWanted() or os.clock() < wheelRetryAt then return end
	wheelLoading = true
	task.spawn(function()
		local made, err = loadWheels()
		if made then
			wheelTemplates, wheelError = made, nil
		else
			wheelError = tostring(err)
			-- a missing id never changes in a session; a failed load is retried
			if string.find(wheelError, "no mesh asset", 1, true) then
				wheelRetryAt = math.huge
			else
				wheelRetryAt = os.clock() + WHEEL_RETRY
				warn("[Visuals] wheel meshes unavailable, using the wheels of parts: " .. wheelError)
			end
		end
		wheelLoading = false
	end)
end

-- The wheel templates for a new build (waits for a load in flight), or nil = the wheels of parts.
local function ensureWheels()
	if wheelDebug then return wheelDebug end
	if not wheelsWanted() then return nil end
	wheelPrefetch()
	local t0 = os.clock()
	while wheelLoading and os.clock() - t0 < 30 do
		task.wait()
	end
	return wheelTemplates
end

local function buildMeshWheel(b, st, tpl, x, z, front)
	local side = x < 0 and -1 or 1
	local center = CF(x, G.RW, z)
	local width = front and G.TW or G.TWR
	-- the wheel frame: +X = the outer face. The knuckle keeps the car's axes (CarVisualController and
	-- Visuals.animate write its C0 and the tyre weld's C0 in them), so the half turn lives in the tyre
	-- weld's C1; the rim pieces are welded to the tyre, whose frame this is
	local turn = side < 0 and CFrame.Angles(0, math.pi, 0) or CFrame.identity
	local frame = center * turn
	local knuckle = b:part("WheelKnuckle", V3(0.2, 0.2, 0.2), center, COLORS.Trim, SMOOTH, { transparency = 1, shadow = false })
	local function piece(name, cf, size)
		local mp = tpl[name]:Clone()
		mp.Name = name
		mp.Size = size
		mp.CFrame = cf
		mp.Anchored = false
		mp.Massless = true
		mp.CanCollide = false
		mp.CanTouch = false
		mp.CanQuery = false
		mp.Transparency = 0
		mp.Parent = b.model
		b:tick()
		return mp
	end
	local T = WHEEL_MESHES.Tyre
	local tyre = piece("Tyre", frame, V3(width, T.size.Y, T.size.Z))
	tyre.Color = COLORS.Tyre
	tyre.Material = RUBBER
	tyre.CastShadow = true
	local tw = weld(knuckle, tyre)
	tw.C0 = CFrame.identity
	tw.C1 = turn:Inverse()
	-- the rim pieces sit on the tyre's outer face, so a wider tyre carries them out
	local out = (width - WHEEL_W) / 2
	for _, name in ipairs({ "RimEdge", "RimDisc", "StarSpoke", "HubCap" }) do
		local row, look = WHEEL_MESHES[name], WHEEL_LOOK[name]
		local mp = piece(name, frame * CF(out + row.center.X, 0, 0), row.size)
		mp.Color = look.color
		mp.Material = look.material
		mp.Reflectance = look.reflectance
		mp.CastShadow = false
		weld(tyre, mp)
	end
	st.wheels[#st.wheels + 1] = {
		kWeld = knuckle:FindFirstChildOfClass("Weld"),
		tWeld = tw,
		base = center,
		front = front,
	}
end

local function buildWheel(b, st, x, z, front)
	local tpl = ensureWheels()
	lastWheels = tpl and "Mesh" or "Parts"
	b.model:SetAttribute("WheelMode", lastWheels)
	if tpl then
		return buildMeshWheel(b, st, tpl, x, z, front)
	end
	-- the wheel of parts: only when the meshes are unavailable
	local side = x < 0 and -1 or 1
''')

hunk(V,
     '''	cabinPrefetch() -- the cabin meshes load alongside the body's
	buildBody(b, st)
''',
     '''	cabinPrefetch() -- the cabin meshes load alongside the body's
	wheelPrefetch() -- and the wheel meshes
	buildBody(b, st)
''')

hunk(V,
     '''	cabinDebug = templates
end

-- Traffic --------------------------------------------------------------------------------
''',
     '''	cabinDebug = templates
end

-- Visuals.ensureWheels() -> boolean: whether a new build gets the mesh wheels (never waits: it starts
-- a load when one is due); CarVisualController rebuilds a car with WheelMode "Parts" once true.
function Visuals.ensureWheels()
	if wheelDebug then return true end
	if not wheelsWanted() then return false end
	if wheelTemplates then return true end
	wheelPrefetch()
	return false
end

-- "Mesh" | "Parts": the wheels of the last build.
function Visuals.wheelMode()
	return lastWheels
end

-- Previews before an upload (build/tools/wheel_mesh_upload.lua W.templates()): new builds use these
-- MeshParts (made from EditableMeshes) as the wheel meshes; nil goes back to normal.
function Visuals.debugWheelTemplates(templates)
	wheelDebug = templates
end

-- Traffic --------------------------------------------------------------------------------
''')

# the dispatcher again: its state in one table (this chunk is near Luau's 200 locals with the wheels), ensureWheels for both bodies, prefetch / ready
hunk(V,
     '''--   ensureMesh / ensureCabin take a body ("V2" asks the V2 module), ensureWheels is the V2's alone (its six-bar wheels).
do
	local V2: any = nil
	local V2failed = false
	local function v2(): any
		if V2 == nil and not V2failed then
			local ok, m = pcall(function()
				return require(script.Parent:WaitForChild("VisualsV2", 10))
			end)
			if ok and type(m) == "table" then
				V2 = m
			else
				V2failed = true
				warn("[Visuals] Roadster V2:", m)
			end
		end
		return V2
	end
	for _, name in { "driftGalaxy", "nozzleOffsets", "setPlate", "applyCustomization", "setFlight", "setDoors", "setWing", "wingOn", "poseWingAt",
		"cameraInside", "animate", "animateJets", "setInteriorView" } do
		local own = Visuals[name]
		Visuals[name] = function(model, ...)
			local m = V2
			if m ~= nil and model ~= nil and m.owns(model) then
				return m[name](model, ...)
			end
			return own(model, ...)
		end
	end
	local createOwn = Visuals.createRoadster
	function Visuals.createRoadster(parent, equipped, Config)
		if type(equipped) == "table" and equipped.Body == "V2" then
			local m = v2()
			if m then
				local ok, car = pcall(m.createRoadster, parent, equipped, Config)
				if ok and car then
					return car
				end
				warn("[Visuals] Roadster V2 build:", car)
			end
		end
		return createOwn(parent, equipped, Config)
	end
	local ensureOwn, cabinOwn = Visuals.ensureMesh, Visuals.ensureCabin
	function Visuals.ensureMesh(body)
		if body == "V2" then
			return V2 ~= nil and V2.ensureMesh() == true
		end
		return ensureOwn()
	end
	function Visuals.ensureCabin(body)
		if body == "V2" then
			return V2 ~= nil and V2.ensureCabin() == true
		end
		return cabinOwn()
	end
	function Visuals.ensureWheels(body)
		return body == "V2" and V2 ~= nil and V2.ensureWheels ~= nil and V2.ensureWheels() == true
	end
end
''',
     '''--   ensureMesh / ensureCabin / ensureWheels take a body ("V2" asks the V2 module; both cars have the six-bar wheels since 2026-11-07).
--   prefetch(body) / ready(body) (2026-11-07, user: "clicking on the roadster v2 in shop sometimes is delayed and glitched"): the V2's first build
--   waited for every download inside the click; the shop starts them when it opens and shows the V2's picture until ready("V2").
--   (Its state in one table, D: this chunk is near Luau's 200 locals.)
do
	local D: any = { own = {} }
	function D.v2(): any
		if D.mod == nil and not D.failed then
			local ok, m = pcall(function()
				return require(script.Parent:WaitForChild("VisualsV2", 10))
			end)
			if ok and type(m) == "table" then
				D.mod = m
			else
				D.failed = true
				warn("[Visuals] Roadster V2:", m)
			end
		end
		return D.mod
	end
	for _, name in { "driftGalaxy", "nozzleOffsets", "setPlate", "applyCustomization", "setFlight", "setDoors", "setWing", "wingOn", "poseWingAt",
		"cameraInside", "animate", "animateJets", "setInteriorView" } do
		D.own[name] = Visuals[name]
		Visuals[name] = function(model, ...)
			local m = D.mod
			if m ~= nil and model ~= nil and m.owns(model) then
				return m[name](model, ...)
			end
			return D.own[name](model, ...)
		end
	end
	for _, name in { "createRoadster", "ensureMesh", "ensureCabin", "ensureWheels" } do
		D.own[name] = Visuals[name]
	end
	function Visuals.createRoadster(parent, equipped, Config)
		if type(equipped) == "table" and equipped.Body == "V2" then
			local m = D.v2()
			if m then
				local ok, car = pcall(m.createRoadster, parent, equipped, Config)
				if ok and car then
					return car
				end
				warn("[Visuals] Roadster V2 build:", car)
			end
		end
		return D.own.createRoadster(parent, equipped, Config)
	end
	function Visuals.ensureMesh(body)
		if body == "V2" then
			return D.mod ~= nil and D.mod.ensureMesh() == true
		end
		return D.own.ensureMesh()
	end
	function Visuals.ensureCabin(body)
		if body == "V2" then
			return D.mod ~= nil and D.mod.ensureCabin() == true
		end
		return D.own.ensureCabin()
	end
	function Visuals.ensureWheels(body)
		if body == "V2" then
			return D.mod ~= nil and D.mod.ensureWheels ~= nil and D.mod.ensureWheels() == true
		end
		return D.own.ensureWheels ~= nil and D.own.ensureWheels() == true
	end
	-- a body's downloads, started without waiting ("V2": loads the V2 module the first time)
	function Visuals.prefetch(body)
		if body == "V2" then
			local m = D.v2()
			if m and m.prefetch then
				m.prefetch()
			end
		end
	end
	-- whether a build of that body now waits for no download (the Roadster's load with the player's own car: always true here)
	function Visuals.ready(body)
		if body == "V2" then
			return D.mod ~= nil and D.mod.ready ~= nil and D.mod.ready() == true
		end
		return true
	end
end
''')

CV = r"Client\Controllers\CarVisualController.lua"
hunk(CV,
     '''	SeatAccent = true, DoorAmbient = true, StarSpoke = true, HubCap = true,
''',
     '''	SeatAccent = true, DoorAmbient = true, StarSpoke = true, HubCap = true,
	-- (2026-11-03, the mesh wheel; both cars since 2026-11-07: the lip goes too; the dark cone behind it fills the ring, one draw a
	-- wheel less. The bars' places stay dark for the same reason, so a far wheel still shows its star)
	RimEdge = true,
''')

hunk(CV,
     '''	v2: boolean?, -- a Roadster V2 visual (VisualsV2 marks its cars Body "V2"): its wing by the speed, its wheels' spin by a rate
''',
     '''	v2: boolean?, -- a Roadster V2 visual (VisualsV2 marks its cars Body "V2"): its wing by the speed
	meshWheels: boolean?, -- the six-bar mesh wheels (WheelMode "Mesh", both cars since 2026-11-07): their spin by a rate (WHEEL_SPIN)
''')

hunk(CV,
     '''	rec.v2 = visual:GetAttribute("Body") == "V2"
''',
     '''	rec.v2 = visual:GetAttribute("Body") == "V2"
	rec.meshWheels = visual:GetAttribute("WheelMode") == "Mesh"
''')

hunk(CV,
     '''		-- per body (2026-11-06): the Roadster V2's meshes are its own module's (ensureMesh / ensureCabin "V2"), and so are its six-bar
		-- wheels (WheelMode "Parts" while the wheel meshes were unavailable; Visuals asks VisualsV2 only once a V2 car was built)
''',
     '''		-- per body (2026-11-06): the Roadster V2's meshes are its own module's (ensureMesh / ensureCabin / ensureWheels "V2"); both cars' six-bar
		-- wheels (since 2026-11-07): WheelMode "Parts" while the wheel meshes were unavailable, rebuilt once they load
''')

hunk(CV,
     '''					wheels = body == "V2" and Visuals.ensureWheels ~= nil and Visuals.ensureWheels(body) == true,
''',
     '''					wheels = Visuals.ensureWheels ~= nil and Visuals.ensureWheels(body) == true,
''')

hunk(CV,
     '''						if rec.v2 then
							-- the Roadster V2's six-bar wheels turn at a rate (WHEEL_SPIN)
''',
     '''						if rec.meshWheels then
							-- the six-bar wheels turn at a rate (WHEEL_SPIN; both cars since 2026-11-07)
''')

# Gloss Black: the mesh finish for every car (it was the V2's alone)
hunk(r"Shared\Config.lua",
     '''		-- (v2: on the Roadster V2's six-bar wheel, 2026-11-06, the car model local copy's row: SmoothPlastic 0.1 mirrors the sky, on its disc it read
		-- teal; Metal stays black, a shade lighter than the bars so they still show. CosmeticFxController, V2 cars only)
		{ id = "Black", name = "Gloss Black", color = { 24, 25, 28 }, rarity = "Common", cost = 1800, crate = true, material = "SmoothPlastic", reflectance = 0.1,
			v2 = { color = { 40, 42, 47 }, material = "Metal", reflectance = 0.14 } },
''',
     '''		-- (2026-11-03, the six-bar wheel from Blender, on both cars since 2026-11-07: was { 24, 25, 28 } SmoothPlastic 0.1, which mirrors the sky: on
		-- the new disc it read teal. Metal stays black; a shade lighter than the bars, so they still show)
		{ id = "Black", name = "Gloss Black", color = { 40, 42, 47 }, rarity = "Common", cost = 1800, crate = true, material = "Metal", reflectance = 0.14 },
''')

hunk(r"Client\Controllers\CosmeticFxController.lua",
     '''	if rims and rims.v2 and visual:GetAttribute("Body") == "V2" then
		-- the Roadster V2's six-bar wheel wears some rims its own way (Config's row `v2`: Gloss Black)
		local r2 = table.clone(rims)
		for k, v in rims.v2 do
			r2[k] = v
		end
		rims = r2
	end
''',
     '')

# ================================================================ 2. the V2's click =======================================================================
V2F = r"Shared\VisualsV2.lua"
hunk(V2F,
     '''local function ensureMesh()
	if forceParts() then return false end
	if meshTemplates then return true end
''',
     '''local function ensureMesh()
	if forceParts() then return false end
	if meshTemplates then return true end
	-- a load already under way (Visuals.prefetch, 2026-11-07): wait for it instead of loading the same meshes again
	local t0 = os.clock()
	while Visuals._bodyLoading and Visuals._bodyLoading ~= coroutine.running() and os.clock() - t0 < 30 do
		task.wait()
	end
	if meshTemplates then return true end
''')

hunk(V2F,
     '''	function RearMesh.debug(tpl)
''',
     '''	function RearMesh.busy()
		return loading
	end

	function RearMesh.debug(tpl)
''')

hunk(V2F,
     '''Visuals.ensureMesh = ensureMesh
''',
     '''Visuals.ensureMesh = ensureMesh

-- In the main game (2026-11-07, user: "clicking on the roadster v2 in shop sometimes is delayed and glitched"): the first build waited for every
-- download (body, wheels, back end, cabin: about a second here, more on a phone) inside the click. prefetch starts them all without waiting (Visuals'
-- prefetch("V2"): the shop opening); ready = a build now waits for none (loaded, or the body's load done and the rest not in flight).
function Visuals.prefetch()
	Visuals._prefetched = true
	cabinPrefetch()
	wheelPrefetch()
	RearMesh.prefetch()
	if not meshTemplates and not Visuals._bodyLoading and not forceParts() then
		task.spawn(function()
			Visuals._bodyLoading = coroutine.running()
			pcall(ensureMesh)
			Visuals._bodyLoading = nil
		end)
	end
end
function Visuals.ready()
	return Visuals._prefetched == true and Visuals._bodyLoading == nil and (meshTemplates ~= nil or forceParts()) and not wheelLoading and not cabinLoading
		and not RearMesh.busy()
end
''')

G = r"Client\UI\Garage.lua"
hunk(G,
     '''function Garage.new(ui: any, fresh: boolean, keep: any?): any
''',
     '''-- The car module (Shared/Visuals), looked up once (2026-11-07, user: "clicking on the roadster v2 in shop sometimes is delayed and glitched"): the
-- Roadster V2's downloads start when the shop opens, and a car that would still wait for one shows its picture until it can be built at once.
local VisualsMod: any = nil
local function visuals(): any
	if VisualsMod == nil then
		local ok, m = pcall(function(): any
			return require(UIKit.Shared:WaitForChild("Visuals") :: ModuleScript)
		end)
		VisualsMod = if ok and type(m) == "table" then m else false
	end
	return VisualsMod or nil
end
function Garage.bodyReady(body: string?): boolean
	local V = visuals()
	return V == nil or V.ready == nil or V.ready(body) == true
end

function Garage.new(ui: any, fresh: boolean, keep: any?): any
''')

hunk(G,
     '''	self.upSel = (keep and keep.upSel) or "Boost"
	Garage.current = self
''',
     '''	self.upSel = (keep and keep.upSel) or "Boost"
	Garage.current = self
	-- the Roadster V2's downloads, now (its card is on the first tab)
	local V = visuals()
	if V and V.prefetch then
		pcall(V.prefetch, "V2")
	end
''')

hunk(G,
     '''function Garage:markSelected()
''',
     '''-- Draws the tab again once that car can be built without waiting for a download (one wait per car; given up after 30 s).
function Garage:whenBodyReady(body: string)
	self.bodyWaits = self.bodyWaits or {}
	if self.bodyWaits[body] then
		return
	end
	self.bodyWaits[body] = true
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 30 and not Garage.bodyReady(body) do
			task.wait(0.2)
		end
		self.bodyWaits[body] = nil
		if Garage.current == self and self.panel and self.panel.Parent and Garage.bodyReady(body) then
			self:renderBody(true)
		end
	end)
end

function Garage:markSelected()
''')

hunk(G,
     '''	local vis = if cat == "Engine" then { icon = "engine", color = Garage.rarityColor(item) }
		else { cat = cat, item = item, equipped = profile.equipped }
''',
     '''	local vis = if cat == "Engine" then { icon = "engine", color = Garage.rarityColor(item) }
		else { cat = cat, item = item, equipped = profile.equipped }
	if cat == "Body" and not Garage.bodyReady(item.id) then
		-- a car still downloading (the Roadster V2 the first time): its picture now, the 3D car once it can be built at once
		local CA = cardArt()
		local img = CA and CA.Ids and CA.Ids["body_" .. string.lower(item.id)]
		vis = if type(img) == "string" and img ~= "" then { image = img } else { icon = "car", color = Garage.rarityColor(item) }
		self:whenBodyReady(item.id)
	end
''')

hunk(G,
     '''	local parts = {}
	for k, v in equipped do
		table.insert(parts, tostring(k) .. "=" .. tostring(v))
	end
''',
     '''	-- a car still downloading (the Roadster V2 the first time): keep the view there is, draw it again once it can be built at once
	local bodyNow = if cat == "Body" and item then item.id else equipped.Body
	if bodyNow and not Garage.bodyReady(bodyNow) then
		self:whenBodyReady(bodyNow)
		return
	end
	local parts = {}
	for k, v in equipped do
		table.insert(parts, tostring(k) .. "=" .. tostring(v))
	end
''')

SR = r"Shared\Showroom.lua"
hunk(SR,
     '''-- Another car on the turntable (2026-11-06: the Roadster or the Roadster V2, the look's Body): built by its own module (Visuals picks it), where the
-- old one stood, the old one gone. MenuController reads the car through :car() each time, so it follows.
function Showroom:_rebuildCar()
	local ok, car = pcall(self.visuals.createRoadster, self.set, self.look, self.config)
	if not ok or not car then
		warn("[Showroom] car:", car)
		return
	end
	local old = self.carModel
	car.Parent = self.set
	self.carModel = car
	if old then old:Destroy() end
	self:_vis("setFlight", car, false, 0)
	local lp = game:GetService("Players").LocalPlayer
	if lp then self:_vis("setPlate", car, lp.Name) end
	self:_vis("setInteriorView", car, self.view == "Interior")
	self:_poseTable()
end
''',
     '''-- Another car on the turntable (2026-11-06: the Roadster or the Roadster V2, the look's Body): built by its own module (Visuals picks it) and kept,
-- so switching back and forth is instant (2026-11-07, user: "clicking on the roadster v2 in shop sometimes is delayed and glitched": it was built
-- again at every switch). One build at a time; a look that changed while it built is shown when it is done. MenuController reads the car through
-- :car() each time, so it follows.
function Showroom:_rebuildCar()
	self.cars = self.cars or {}
	if self.carModel then self.cars[self.carBody or "Roadster"] = self.carModel end
	local want = self.look.Body or "Roadster"
	if not self.cars[want] then
		if self.carBuilding then return end
		self.carBuilding = want
		local ok, made = pcall(self.visuals.createRoadster, nil, self.look, self.config)
		self.carBuilding = nil
		if not ok or not made then
			warn("[Showroom] car:", made)
			return
		end
		local lp = game:GetService("Players").LocalPlayer
		if lp then self:_vis("setPlate", made, lp.Name) end
		self.cars[want] = made
		want = self.look.Body or "Roadster"
		if not self.cars[want] then return self:_rebuildCar() end
	end
	local car = self.cars[want]
	if car == self.carModel then return end
	if self.carModel then self.carModel.Parent = nil end
	car.Parent = self.set
	self.carModel, self.carBody = car, want
	self:_vis("setFlight", car, false, 0)
	self:_vis("setDoors", car, nil, nil)
	self:_vis("setInteriorView", car, self.view == "Interior")
	self:_vis("applyCustomization", car, self.look, self.config)
	self:_poseTable()
end
''')

hunk(SR,
     '''function Showroom:destroy()
	self:hide()
	if self.set then self.set:Destroy() end
''',
     '''function Showroom:destroy()
	self:hide()
	for _, c in self.cars or {} do c:Destroy() end -- (the kept cars not on the turntable)
	if self.set then self.set:Destroy() end
''')

# ================================================================ 3. Premium's colours by odds ===========================================================
PC = r"Shared\ProgressConfig.lua"
hunk(PC,
     '''	Premium = { name = "Premium", product = "Crate_Premium", product5 = "Crate_Premium5", color = { 255, 80, 200 },
		items = { { "Body", "V2", 1 }, { "Underglow", "Pulse", 4 }, { "Trail", "Rainbow", 10 }, { "BoostColor", "Pink", 25 }, { "Rims", "Gold", 60 } } },
''',
     '''	-- (2026-11-07, user: "For premum adjust it so its 60% is the blue, 25% is purple etc, even if it doesnt match their rarities": a row's 4th value is the
	-- colour it shows in this crate, by its odds; the item keeps its own rarity everywhere else, and a duplicate pays its own rarity's refund)
	Premium = { name = "Premium", product = "Crate_Premium", product5 = "Crate_Premium5", color = { 255, 80, 200 },
		items = { { "Body", "V2", 1, "Exotic" }, { "Underglow", "Pulse", 4, "Mythic" }, { "Trail", "Rainbow", 10, "Legendary" }, { "BoostColor", "Pink", 25, "Epic" },
			{ "Rims", "Gold", 60, "Rare" } } },
''')

hunk(PC,
     '''				table.insert(out, { slot = row[1], item = item, rarity = item.rarity, pct = row[3] })
''',
     '''				table.insert(out, { slot = row[1], item = item, rarity = row[4] or item.rarity, pct = row[3] }) -- (row[4]: its colour in this crate)
''')

hunk(PC,
     '''				local item = Config.findCosmetic(row[1], row[2])
				if item and item.rarity then
					crate.odds[item.rarity] = (crate.odds[item.rarity] or 0) + row[3]
				end
''',
     '''				local item = Config.findCosmetic(row[1], row[2])
				local shown = row[4] or (item and item.rarity) -- (its colour in this crate)
				if item and shown then
					crate.odds[shown] = (crate.odds[shown] or 0) + row[3]
				end
''')

hunk(r"Server\Services\ShopService.lua",
     '''		refund = ProgressConfig.Rarity[rarity].refund
''',
     '''		refund = ProgressConfig.Rarity[pick.item.rarity or rarity].refund -- (the item's own rarity: a Premium row shows another colour, 2026-11-07)
''')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--root", default=MAIN_SRC)
    a = ap.parse_args()
    texts, crlf, changed = {}, {}, {}
    bad = 0
    for path, anchor, repl in HUNKS:
        full = os.path.join(a.root, path)
        if path not in texts:
            raw = open(full, encoding="utf-8", newline="").read()
            crlf[path] = "\r\n" in raw
            texts[path] = raw.replace("\r\n", "\n")
        s = texts[path]
        if repl and repl in s:
            print("already in:", path, anchor[:60].strip().replace("\n", " | "))
            continue
        n = s.count(anchor)
        if n != 1:
            if not repl and n == 0:
                print("already in (removed):", path, anchor[:60].strip().replace("\n", " | "))
                continue
            print("ANCHOR x%d: %s :: %s" % (n, path, anchor[:90].strip().replace("\n", " | ")))
            bad += 1
            continue
        texts[path] = s.replace(anchor, repl)
        changed[path] = True
        print("ok:", path, anchor[:60].strip().replace("\n", " | "))
    if bad:
        print("NOT WRITTEN: %d anchors" % bad)
        return 1
    if a.dry:
        print("dry run: %d files would change" % len(changed))
        return 0
    for path in changed:
        s = texts[path]
        if crlf[path]:
            s = s.replace("\n", "\r\n")
        open(os.path.join(a.root, path), "w", encoding="utf-8", newline="").write(s)
    print("written: %d files changed" % len(changed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
