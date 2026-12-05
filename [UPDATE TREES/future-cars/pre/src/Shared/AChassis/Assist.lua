--!nonstrict
-- AChassis/Assist (owning client): invisible helper geometry that only the player's own car
-- touches (2026-10-23). AChassis/Ledge lays short ramps in front of kerbs and road-slab
-- edges; AChassis/WallRide lays a quarter-pipe and a flat wall in front of a building face the
-- car is about to drive up. The parts are made on this client only (never replicated),
-- anchored, invisible, in collision group "RideAssist", which the server (AChassis/Build)
-- sets to collide with the car's tyres (CarWheels) only: the body box never scrapes or jams on
-- them, characters, police, traffic, wrecks and props pass through them, and every raycast in
-- the default collision group misses them (cameras, skid marks, props, the server never has
-- them).
-- The car's own probes see them through Assist.probe: a ray in group CarWheels that only
-- looks at the helper folder.
--
-- API: Assist.ready() -> boolean           the server set the group up (else nothing is made)
--      Assist.new(model) -> as ; Assist.clear(as) ; Assist.setDebug(on) (Studio: show them)
--      Assist.part(as, size, cframe, class?) -> BasePart   (one helper part)
--      Assist.add(as, kind, parts, data, stickScale?) -> item   (stickScale nil = not Stick)
--      Assist.remove(as, item) ; Assist.list(as, kind?) -> { item }
--      Assist.probe(as, origin, direction) -> RaycastResult?, item?  (marks item.touched)
--      Assist.stickScale(as, part) -> number?   the Stick SurfaceGravity share on that part
--      Assist.owns(as, part) -> boolean         one of the helper parts?
--      Assist.itemOf(as, part) -> item?         the item that part belongs to (kind, data)

local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")

local Assist = {}
Assist.GROUP = "RideAssist"
Assist.FOLDER = "RideAssist"

local SMOOTH = Enum.SurfaceType.Smooth
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
local debugShow = false

local readyAt, readyOk = -math.huge, false
function Assist.ready(): boolean
	local now = os.clock()
	if now - readyAt < 3 then
		return readyOk
	end
	readyAt = now
	local ok, res = pcall(function()
		return PhysicsService:IsCollisionGroupRegistered(Assist.GROUP)
			and PhysicsService:CollisionGroupsAreCollidable(Assist.GROUP, "CarWheels")
			and not PhysicsService:CollisionGroupsAreCollidable(Assist.GROUP, "Default")
	end)
	readyOk = ok and res == true
	return readyOk
end

local function folder(): Folder
	local f = workspace:FindFirstChild(Assist.FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = Assist.FOLDER
		f.Parent = workspace
	end
	return f :: Folder
end

function Assist.new(model: Model)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder() }
	params.CollisionGroup = "CarWheels"
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return {
		model = model,
		params = params,
		items = {}, -- [item] = true
		byPart = {}, -- [BasePart] = item
		count = 0,
	}
end

local function styleDebug(p: BasePart)
	if debugShow then
		p.Transparency = 0.55
		p.Color = Color3.fromRGB(70, 200, 255)
	else
		p.Transparency = 1
	end
end

-- Studio only: show the helper parts (screenshots, tuning)
function Assist.setDebug(on: boolean)
	if not RunService:IsStudio() then
		return
	end
	debugShow = on == true
	local f = workspace:FindFirstChild(Assist.FOLDER)
	if f then
		for _, p in f:GetDescendants() do
			if p:IsA("BasePart") then
				styleDebug(p)
			end
		end
	end
end

function Assist.part(as, size: Vector3, cf: CFrame, class: string?): BasePart
	local p = Instance.new(class or "Part")
	p.Name = "Assist"
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.CanQuery = true
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for _, f in FACES do
		(p :: any)[f] = SMOOTH
	end
	p.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.9, 0, 1, 1)
	p.CollisionGroup = Assist.GROUP
	styleDebug(p)
	p.Parent = folder()
	return p
end

function Assist.add(as, kind: string, parts: { BasePart }, data: any, stickScale: number?)
	local item = {
		kind = kind,
		parts = parts,
		data = data,
		stickScale = stickScale,
		born = os.clock(),
		touched = -math.huge,
	}
	as.items[item] = true
	as.count += 1
	for _, p in parts do
		as.byPart[p] = item
	end
	return item
end

function Assist.remove(as, item)
	if not as.items[item] then
		return
	end
	as.items[item] = nil
	as.count -= 1
	for _, p in item.parts do
		as.byPart[p] = nil
		p:Destroy()
	end
end

function Assist.clear(as)
	for item in as.items do
		Assist.remove(as, item)
	end
end

function Assist.list(as, kind: string?)
	local out = {}
	for item in as.items do
		if kind == nil or item.kind == kind then
			table.insert(out, item)
		end
	end
	return out
end

-- A ray that sees only the helper parts (as the tyres would touch them).
function Assist.probe(as, origin: Vector3, dir: Vector3)
	if as.count == 0 then
		return nil, nil
	end
	local res = workspace:Raycast(origin, dir, as.params)
	if not res then
		return nil, nil
	end
	local item = as.byPart[res.Instance]
	if item then
		item.touched = os.clock()
	end
	return res, item
end

function Assist.stickScale(as, part: Instance?): number?
	local item = part and as.byPart[part]
	return item and item.stickScale
end

-- Is this one of the helper parts?
function Assist.owns(as, part: Instance?): boolean
	return part ~= nil and as.byPart[part] ~= nil
end

-- The item a helper part belongs to (its kind and data), or nil.
function Assist.itemOf(as, part: Instance?)
	return part and as.byPart[part]
end

return Assist
