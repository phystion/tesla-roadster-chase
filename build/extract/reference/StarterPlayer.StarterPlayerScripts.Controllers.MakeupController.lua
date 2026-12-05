--!strict
-- MakeupController: the glam artist's brush, inside the moving car. While you
-- ride as the artist you sit in the passenger seat and do the makeup in the
-- vanity mirror (MakeupScreen's mirror is a ViewportFrame holding a copy of the
-- glam head, so no part of the car can ever clip into the view). Every touch or
-- mouse sample casts a ray through the mirror's camera onto the head's mesh
-- (EditableMesh); the hit's texture UV goes to FaceCanvas and the stroke is
-- recorded for the show. Paint lands exactly under the finger: the car only
-- nudges the mirror's view a little on bumps (the Cloud Cafe latte calms even
-- that). Picking a product frames its part of the face; two fingers (or the
-- right mouse button) turn the head, a pinch (or the wheel) zooms. The look
-- streams to the friend driving once a second. MakeupScreen is the UI for this.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FaceCanvas = require(Shared.FaceCanvas)
local LookCodec = require(Shared.LookCodec)
local MakeupData = require(Shared.MakeupData)
local HeadData = require(Shared.HeadData)
local AccessoryKit = require(Shared.AccessoryKit)

local Store = require(script.Parent.Parent.UI.Store)

local player = Players.LocalPlayer

local MakeupController = {}

-- state ------------------------------------------------------------------------
local active = false
local car: Model? = nil
local headPart: MeshPart? = nil
local head = HeadData.get()
local meshCache: { [string]: any } = {}
local mesh: any = nil -- EditableMesh
local canvas: any = nil
local rideKey: string? = nil
local look: any = nil
local history: { any } = {}
local future: { any } = {}
local redrawing = false
local listeners: { () -> () } = {}
local accModel: Model? = nil
local accKey = ""
local savedFinal = false
local dirty = false
local lastSend = 0

-- the vanity mirror (MakeupScreen hands us its ViewportFrame)
local mirror = {
	vpf = nil :: ViewportFrame?,
	cam = nil :: Camera?,
	head = nil :: MeshPart?,
	source = nil :: MeshPart?, -- the car's head the mirror copy was made from
}
local MIRROR_FOV = 30

-- while the mirror is up: the real head on the dash and the sun visor sit right
-- behind it, so they are hidden for you, and the road gets a soft blur
local hiddenParts: { BasePart } = {}
local blur: BlurEffect? = nil

local settings = {
	item = 12,
	color = MakeupData.Palettes.Classic.colors[1],
	size = MakeupData.Items[12].size,
	strength = MakeupData.Items[12].strength,
	softness = MakeupData.Items[12].softness,
	param = 1,
	stabilizer = true,
	mirror = false,
}

-- The mirror's framing: the camera looks at `focus` (a spot on the head, mesh
-- space) and shows `fit` mesh units of it top to bottom; yaw and pitch turn the
-- head. Picking a product eases to its part of the face; a pinch or the wheel
-- zooms toward the spot under the fingers / cursor.
local VIEWS = {
	FACE = { point = "face", fit = 1.2 },
	EYES = { point = "eyes", fit = 0.5 },
	LIPS = { point = "lips", fit = 0.4 },
}
-- picking a product frames its part of the face
local CATEGORY_VIEW = { Base = "FACE", Cheeks = "FACE", Eyes = "EYES", Lashes = "EYES", Lips = "LIPS", Stickers = "FACE" }
local view = { name = "FACE", focus = Vector3.zero, fit = 1.2, yaw = 0, pitch = 0 }
local YAW_MAX, PITCH_MIN, PITCH_MAX = math.rad(75), math.rad(-20), math.rad(35)
local FIT_MIN, FIT_MAX = 0.18, 1.6
-- the camera eases toward the framing above (`shown` is what it shows right now)
local shown = { focus = Vector3.zero, fit = 1.2, yaw = 0, pitch = 0, ready = false }

-- painting input
local paint = {
	down = false,
	input = nil :: InputObject?,
	last = nil :: Vector2?, -- last processed screen point
	pens = {} :: { any },
	hit = nil :: { point: Vector3, uv: Vector2 }?,
	hitMirror = nil :: { point: Vector3, uv: Vector2 }?,
}
-- turning / zooming
local touches: { [InputObject]: Vector2 } = {}
local gesture = { on = false, dist = 0, mid = Vector2.zero }
local rightDrag = { on = false, last = Vector2.zero }
local hover: Vector2? = nil -- the mouse over the mirror (brush ring)
-- the brush outline: under the mouse, around a painting finger, and for a moment
-- in the middle of the mirror while the size slider moves
local ring = { visible = false, pos = Vector2.zero, radius = 0 }
local previewUntil = 0

-- motion
local lastVel = Vector3.zero
local sway = Vector3.zero
local swayVel = Vector3.zero

local function emit()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

function MakeupController:On(fn: () -> ())
	table.insert(listeners, fn)
end

local function newLook()
	return {
		skin = MakeupData.DefaultLook.skin,
		eyes = MakeupData.DefaultLook.eyes,
		hairStyle = 0,
		hairColor = MakeupData.DefaultLook.hairColor,
		accessories = {},
		strokes = {},
	}
end

-- unlocks -------------------------------------------------------------------------

local function owns(itemId: string?): boolean
	if not itemId then
		return false
	end
	local profile = Store.get("profile")
	return profile ~= nil and profile.owned ~= nil and profile.owned[itemId] == true
end

local function rideUnlocked(kind: string, value: any): boolean
	return car ~= nil and car:GetAttribute(("Unlock_%s_%s"):format(kind, tostring(value))) == true
end

function MakeupController:IsPaletteOpen(name: string): boolean
	local p = MakeupData.Palettes[name]
	if not p or not p.unlock then
		return true
	end
	return rideUnlocked("palette", name) or owns(p.shop)
end

function MakeupController:IsStickerOpen(id: number): boolean
	for _, s in MakeupData.Stickers do
		if s.id == id then
			if not s.unlock and not s.shop then
				return true
			end
			return rideUnlocked("sticker", id) or owns(s.shop)
		end
	end
	return false
end

function MakeupController:IsAccessoryOpen(id: number): boolean
	for _, a in MakeupData.Accessories do
		if a.id == id then
			return a.unlock == nil or rideUnlocked("accessory", id)
		end
	end
	return false
end

function MakeupController:IsItemOpen(id: number): boolean
	local item = MakeupData.Items[id]
	return item ~= nil and (item.owned == nil or owns(item.owned))
end

-- the head mesh ----------------------------------------------------------------------

local function uvAt(origin: Vector3, dir: Vector3): (Vector2?, Vector3?)
	if not mesh then
		return nil, nil
	end
	local ok, faceId, point, bary = pcall(function()
		return mesh:RaycastLocal(origin, dir.Unit * 10)
	end)
	if not ok or not faceId or not bary then
		return nil, nil
	end
	local uvIds = mesh:GetFaceUVs(faceId)
	if not uvIds or #uvIds < 3 then
		return nil, nil
	end
	local a, b, c = mesh:GetUV(uvIds[1]), mesh:GetUV(uvIds[2]), mesh:GetUV(uvIds[3])
	local uv = a * bary.X + b * bary.Y + c * bary.Z
	return uv, point
end

-- parts of the texture paint never lands on (the eyeballs)
local function paintable(uv: Vector2): boolean
	for _, r in head.noPaint or {} do
		if uv.X >= r[1] and uv.X <= r[3] and uv.Y >= r[2] and uv.Y <= r[4] then
			return false
		end
	end
	return true
end

local function viewPoint(name: string): Vector3
	local pts = head.points
	if name == "eyes" then
		return (pts.eyeL + pts.eyeR) / 2
	end
	return pts[name] or pts.face
end

-- the look ---------------------------------------------------------------------------

local function refreshAccessories()
	local hp = mirror.head
	if not hp or not look or not mirror.vpf then
		return
	end
	local key = table.concat(look.accessories, ",")
	if accModel and accModel.Parent and key == accKey then
		return
	end
	if accModel then
		accModel:Destroy()
		accModel = nil
	end
	accKey = key
	if #look.accessories > 0 then
		local m = AccessoryKit.build(look.accessories, hp, head)
		m.Parent = mirror.vpf
		accModel = m
	end
end

-- the mirror -----------------------------------------------------------------------

local function clearMirror()
	if mirror.head then
		mirror.head:Destroy()
		mirror.head = nil
	end
	mirror.source = nil
	if accModel then
		accModel:Destroy()
		accModel = nil
		accKey = ""
	end
end

local function setCabinHidden(c: Model?)
	for _, p in hiddenParts do
		p.LocalTransparencyModifier = 0
	end
	table.clear(hiddenParts)
	if not c then
		return
	end
	for _, name in { "GlamHead", "VisorMirror", "VanityGlass" } do
		local inst = c:FindFirstChild(name, true)
		if inst then
			local list = if inst:IsA("BasePart") then { inst } else inst:GetDescendants()
			for _, d in list do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 1
					table.insert(hiddenParts, d)
				end
			end
		end
	end
end

local function setBlur(on: boolean)
	if on and not blur then
		local b = Instance.new("BlurEffect")
		b.Name = "MakeupBlur"
		b.Size = 6
		b.Parent = Lighting
		blur = b
	end
	if blur then
		blur.Enabled = on
	end
end

-- puts a copy of the car's glam head (same mesh, same live texture) in the mirror
local function ensureMirror()
	local vpf, hp = mirror.vpf, headPart
	if not vpf or not hp then
		return
	end
	if not mirror.cam or mirror.cam.Parent ~= vpf then
		local cam = Instance.new("Camera")
		cam.FieldOfView = MIRROR_FOV
		cam.Parent = vpf
		vpf.CurrentCamera = cam
		mirror.cam = cam
	end
	if mirror.head and mirror.source == hp and mirror.head.Parent == vpf then
		return
	end
	clearMirror()
	local copy = hp:Clone()
	for _, c in copy:GetChildren() do
		c:Destroy()
	end
	copy.Anchored = true
	copy.CastShadow = false
	copy.LocalTransparencyModifier = 0 -- the dash head it was copied from is hidden while the mirror is up
	copy.CFrame = CFrame.new() -- the face looks down -Z, toward the mirror camera
	if canvas then
		copy.TextureContent = canvas:content()
	end
	copy.Parent = vpf
	mirror.head = copy
	mirror.source = hp
	refreshAccessories()
end

-- the mirror camera's ray through a screen point; nil when the point is off the mirror
local function mirrorRay(screen: Vector2): (Vector3?, Vector3?)
	local vpf, cam = mirror.vpf, mirror.cam
	if not vpf or not cam then
		return nil, nil
	end
	local size = vpf.AbsoluteSize
	if size.X < 2 or size.Y < 2 then
		return nil, nil
	end
	local rel = screen - vpf.AbsolutePosition
	if rel.X < 0 or rel.Y < 0 or rel.X > size.X or rel.Y > size.Y then
		return nil, nil
	end
	local tanY = math.tan(math.rad(cam.FieldOfView) / 2)
	local nx = rel.X / size.X * 2 - 1
	local ny = rel.Y / size.Y * 2 - 1
	local dir = cam.CFrame:VectorToWorldSpace(Vector3.new(nx * tanY * size.X / size.Y, -ny * tanY, -1))
	return cam.CFrame.Position, dir.Unit
end

local function onMirror(screen: Vector2): boolean
	return mirrorRay(screen) ~= nil
end

-- Redraws the whole look. A request that arrives mid-redraw (Undo then Clear)
-- runs again once the current one finishes, so the canvas always ends current.
local redrawAgain = false
local function redraw()
	if not canvas then
		return
	end
	if redrawing then
		redrawAgain = true
		return
	end
	redrawing = true
	repeat
		redrawAgain = false
		canvas:setLook(look)
		canvas:redraw(600)
	until not redrawAgain or not canvas
	redrawing = false
end

local function sendLive(force: boolean?)
	if not look then
		return
	end
	if not force and (not dirty or os.clock() - lastSend < 1) then
		return
	end
	dirty = false
	lastSend = os.clock()
	Net.send("MakeupLive", LookCodec.encode(look))
end

-- painting -----------------------------------------------------------------------------

local function currentStroke()
	local item = MakeupData.Items[settings.item]
	return {
		item = settings.item,
		param = if item.kind == "stamp" then settings.param else 0,
		color = settings.color,
		size = settings.size,
		strength = settings.strength,
		softness = settings.softness,
		mirror = false,
		points = {},
	}
end

-- the mirror camera's ray through a screen point, in the head's mesh space
local function meshRay(screen: Vector2): (Vector3?, Vector3?)
	local hp = mirror.head
	if not hp then
		return nil, nil
	end
	local origin, dirW = mirrorRay(screen)
	if not origin or not dirW then
		return nil, nil
	end
	local s = hp.Size / hp.MeshSize
	return hp.CFrame:PointToObjectSpace(origin) / s, hp.CFrame:VectorToObjectSpace(dirW) / s
end

-- where on the head (mesh space) a screen point lands, and how many texels one
-- mesh unit covers there
local function surfaceAt(screen: Vector2): (Vector3?, number?)
	local o, d = meshRay(screen)
	if not o or not d or not mesh then
		return nil, nil
	end
	local ok, faceId, point = pcall(function()
		return mesh:RaycastLocal(o, d.Unit * 10)
	end)
	if not ok or not faceId or not point then
		return nil, nil
	end
	local density: number? = nil
	local vs = mesh:GetFaceVertices(faceId)
	local uvIds = mesh:GetFaceUVs(faceId)
	if canvas and vs and uvIds and #vs >= 3 and #uvIds >= 3 then
		local p1, p2, p3 = mesh:GetPosition(vs[1]), mesh:GetPosition(vs[2]), mesh:GetPosition(vs[3])
		local a1, a2, a3 = mesh:GetUV(uvIds[1]), mesh:GetUV(uvIds[2]), mesh:GetUV(uvIds[3])
		local area3 = (p2 - p1):Cross(p3 - p1).Magnitude
		local e1, e2 = (a2 - a1) * canvas.W, (a3 - a1) * canvas.W
		local areaUV = math.abs(e1.X * e2.Y - e1.Y * e2.X)
		if area3 > 1e-9 and areaUV > 1e-6 then
			density = math.sqrt(areaUV / area3)
		end
	end
	return point, density
end

-- mesh-space ray through a screen point (and its left/right mirror image)
local function cast(screen: Vector2)
	local o, d = meshRay(screen)
	if not o or not d then
		return nil
	end
	local uv, point = uvAt(o, d)
	if not uv or not point then
		return nil
	end
	local res: any = { uv = uv, point = point }
	if settings.mirror then
		local muv, mpoint = uvAt(Vector3.new(-o.X, o.Y, o.Z), Vector3.new(-d.X, d.Y, d.Z))
		res.muv, res.mpoint = muv, mpoint
	end
	return res
end

-- feeds one brush position to a pen; lifts it over seams and the eyes
local function step(pen, uv: Vector2?, point: Vector3?, prev): any
	if not uv or not point or not paintable(uv) then
		canvas:penBreak(pen)
		return nil
	end
	if prev then
		-- a big jump in texture space for a small move on the head = a UV seam
		local uvDist = (uv - prev.uv).Magnitude * canvas.W
		local meshDist = (point - prev.point).Magnitude * canvas.tpu
		if uvDist > meshDist * 3 + 6 then
			canvas:penBreak(pen)
		end
	end
	canvas:penTo(pen, uv.X, uv.Y)
	return { point = point, uv = uv }
end

local function paintAt(screen: Vector2)
	if not canvas or redrawing or #paint.pens == 0 then
		return
	end
	local hit = cast(screen)
	if not hit then
		for _, pen in paint.pens do
			canvas:penBreak(pen)
		end
		paint.hit = nil
		paint.hitMirror = nil
		return
	end
	paint.hit = step(paint.pens[1], hit.uv, hit.point, paint.hit)
	if paint.pens[2] then
		paint.hitMirror = step(paint.pens[2], hit.muv, hit.mpoint, paint.hitMirror)
	end
	dirty = true
end

-- the finger moved from the last point to `screen`: paint every few pixels
-- along the way so the line follows the curve of the face
local function paintTo(screen: Vector2)
	local from = paint.last
	paint.last = screen
	if not from then
		paintAt(screen)
		return
	end
	local d = (screen - from).Magnitude
	local n = math.clamp(math.ceil(d / 3), 1, 64)
	for i = 1, n do
		paintAt(from:Lerp(screen, i / n))
	end
end

local function beginStroke(screen: Vector2)
	if not canvas or redrawing or not look then
		return
	end
	paint.pens = { canvas:pen(currentStroke()) }
	if settings.mirror then
		table.insert(paint.pens, canvas:pen(currentStroke()))
	end
	paint.hit = nil
	paint.hitMirror = nil
	paint.last = nil
	paintTo(screen)
end

local function trimLook()
	-- keep under the codec's limits by dropping the oldest strokes
	local total = 0
	for _, s in look.strokes do
		total += #s.points // 2
	end
	local trimmed = false
	while #look.strokes > 1 and (#look.strokes > LookCodec.MAX_STROKES - 2 or total > LookCodec.MAX_POINTS - 400) do
		local s = table.remove(look.strokes, 1)
		total -= #s.points // 2
		trimmed = true
	end
	if trimmed then
		task.spawn(redraw)
	end
end

local function endStroke()
	if #paint.pens == 0 then
		return
	end
	local added = {}
	for _, pen in paint.pens do
		if canvas then
			canvas:penEnd(pen)
		end
		if #pen.stroke.points > 0 then
			table.insert(look.strokes, pen.stroke)
			table.insert(added, pen.stroke)
		end
	end
	paint.pens = {}
	paint.last = nil
	if #added > 0 then
		table.insert(history, { kind = "add", strokes = added })
		table.clear(future)
		trimLook()
		dirty = true
		emit()
		if player:GetAttribute("InTutorial") then
			Net.send("TutorialStep", "painted")
		end
	end
end

-- public API for MakeupScreen ------------------------------------------------------

function MakeupController:IsActive(): boolean
	return active
end

function MakeupController:GetSettings()
	return settings
end

function MakeupController:GetView()
	return view
end

function MakeupController:GetLook()
	return look
end

function MakeupController:SetView(name: string)
	local def = VIEWS[name]
	if def then
		view.name = name
		view.focus = viewPoint(def.point)
		view.fit = def.fit
		view.yaw = 0
		view.pitch = 0
		emit()
	end
end

function MakeupController:SetItem(id: number)
	local item = MakeupData.Items[id]
	if not item or not self:IsItemOpen(id) then
		return
	end
	settings.item = id
	settings.size = item.size
	settings.strength = item.strength
	settings.softness = item.softness
	if item.cat == "Lashes" or item.name == "Eyeliner" or item.name == "Brows" then
		settings.color = Color3.fromRGB(32, 22, 28)
	end
	local frame = CATEGORY_VIEW[item.cat]
	if frame then
		self:SetView(frame)
	end
	emit()
end

function MakeupController:SetColor(c: Color3)
	settings.color = c
	emit()
end

function MakeupController:SetSlider(name: string, v: number)
	if name == "size" or name == "strength" or name == "softness" then
		(settings :: any)[name] = math.clamp(v, 0, 1)
		if name == "size" then
			previewUntil = os.clock() + 1.2 -- show the new size on the head
		end
		emit()
	end
end

function MakeupController:SetSticker(id: number)
	if self:IsStickerOpen(id) then
		settings.param = id
		self:SetItem(16)
	end
end

-- (the brush no longer shakes; kept so old callers still work)
function MakeupController:SetStabilizer(on: boolean)
	settings.stabilizer = on
	emit()
end

function MakeupController:SetMirror(on: boolean)
	settings.mirror = on
	emit()
end

function MakeupController:RotateView(dir: number)
	view.yaw = math.clamp(view.yaw + dir * math.rad(22), -YAW_MAX, YAW_MAX)
	emit()
end

-- Zooms by `factor` (< 1 = closer), toward the spot on the head under `screen`.
function MakeupController:Zoom(factor: number, screen: Vector2?)
	local fit = math.clamp(view.fit * factor, FIT_MIN, FIT_MAX)
	if screen and fit ~= view.fit then
		local point = surfaceAt(screen)
		if point then
			view.focus += (point - view.focus) * (1 - fit / view.fit)
		end
	end
	view.fit = fit
	-- keep the focus on the head
	local half = (head.meshSize or Vector3.new(1, 2, 1)) / 2
	view.focus = Vector3.new(math.clamp(view.focus.X, -half.X, half.X), math.clamp(view.focus.Y, -half.Y, half.Y), math.clamp(view.focus.Z, -half.Z, half.Z))
end

-- the brush outline under the mouse: visible, screen position, radius in pixels
function MakeupController:GetBrushRing(): (boolean, Vector2, number)
	return ring.visible, ring.pos, ring.radius
end

function MakeupController:CanUndo(): boolean
	return #history > 0
end

function MakeupController:CanRedo(): boolean
	return #future > 0
end

function MakeupController:Undo()
	local action = table.remove(history)
	if not action or not look then
		return
	end
	if action.kind == "add" then
		for _ = 1, #action.strokes do
			table.remove(look.strokes)
		end
	elseif action.kind == "clear" then
		look.strokes = action.strokes
	end
	table.insert(future, action)
	dirty = true
	task.spawn(redraw)
	emit()
end

function MakeupController:Redo()
	local action = table.remove(future)
	if not action or not look then
		return
	end
	if action.kind == "add" then
		for _, s in action.strokes do
			table.insert(look.strokes, s)
		end
	elseif action.kind == "clear" then
		action.strokes = look.strokes
		look.strokes = {}
	end
	table.insert(history, action)
	dirty = true
	task.spawn(redraw)
	emit()
end

function MakeupController:Clear()
	if not look or #look.strokes == 0 then
		return
	end
	table.insert(history, { kind = "clear", strokes = look.strokes })
	table.clear(future)
	look.strokes = {}
	dirty = true
	task.spawn(redraw)
	emit()
end

function MakeupController:HasAccessory(id: number): boolean
	return look ~= nil and table.find(look.accessories, id) ~= nil
end

function MakeupController:ToggleAccessory(id: number)
	if not look or not self:IsAccessoryOpen(id) then
		return
	end
	local i = table.find(look.accessories, id)
	if i then
		table.remove(look.accessories, i)
	elseif #look.accessories < 4 then
		table.insert(look.accessories, id)
	end
	dirty = true
	refreshAccessories()
	emit()
end

function MakeupController:Done()
	if not look then
		return
	end
	endStroke()
	savedFinal = true
	Net.send("MakeupSave", LookCodec.encode(look), true)
	emit()
end

function MakeupController:IsSaved(): boolean
	return savedFinal
end

function MakeupController:StrokeCount(): number
	return look and #look.strokes or 0
end

-- MakeupScreen's vanity mirror (a ViewportFrame); called again whenever it rebuilds
function MakeupController:SetViewport(vpf: ViewportFrame?)
	if mirror.vpf == vpf then
		return
	end
	clearMirror()
	if mirror.cam then
		mirror.cam:Destroy()
		mirror.cam = nil
	end
	mirror.vpf = vpf
	shown.ready = false
	if active then
		ensureMirror()
	end
end

-- activation ---------------------------------------------------------------------------

local function setOwnCharacterHidden(hidden: boolean)
	local char = player.Character
	if not char then
		return
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function loadMesh(meshId: string): any
	local cached = meshCache[meshId]
	if cached then
		return cached
	end
	local ok, em = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromUri(meshId))
	end)
	if not ok then
		warn("[MakeupController] could not read the head mesh:", em)
		return nil
	end
	meshCache[meshId] = em
	return em
end

local function stopInput()
	paint.down = false
	paint.input = nil
	table.clear(touches)
	gesture.on = false
	rightDrag.on = false
	hover = nil
	ring.visible = false
end

local function activate(newCar: Model)
	local headModel = newCar:FindFirstChild("GlamHead", true)
	local hp = headModel and headModel:FindFirstChild("Head") :: MeshPart?
	if not hp then
		return
	end
	car = newCar
	headPart = hp
	head = HeadData.get(hp:GetAttribute("HeadId"))
	active = true
	MakeupController:SetView(view.name)
	local key = tostring(newCar:GetAttribute("RideId") or "") .. "/" .. tostring(newCar:GetAttribute("Tutorial") or "") .. "/" .. newCar.Name
	if key ~= rideKey or not look then
		rideKey = key
		look = newLook()
		history = {}
		future = {}
		savedFinal = false
	end
	shown.ready = false
	ensureMirror()
	setCabinHidden(newCar)
	setBlur(true)
	task.spawn(function()
		mesh = loadMesh(hp.MeshId)
		if not canvas then
			canvas = FaceCanvas.new(HeadData.paintBase(hp), head)
		end
		if canvas and headPart == hp then
			hp.TextureContent = canvas:content()
			if mirror.head then
				mirror.head.TextureContent = canvas:content()
			end
			redraw()
		end
		emit()
	end)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	refreshAccessories()
	emit()
end

local function deactivate()
	if not active then
		return
	end
	endStroke()
	active = false
	stopInput()
	if look and not savedFinal then
		sendLive(true)
	end
	if headPart and canvas then
		-- leave the painted look on the head for the drive to the show
		headPart.TextureContent = canvas:content()
	end
	headPart = nil
	car = nil
	clearMirror()
	setCabinHidden(nil)
	setBlur(false)
	Store.set("mirrorSway", nil)
	setOwnCharacterHidden(false)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
	end
	emit()
end

-- per frame: camera, the mirror's nudge, brush ring, live sync ---------------------------

local function bumpAhead(ch: BasePart): boolean
	local v = ch.AssemblyLinearVelocity
	local flatV = Vector3.new(v.X, 0, v.Z)
	if flatV.Magnitude < 8 then
		return false
	end
	local dir = flatV.Unit
	for _, bump in CollectionService:GetTagged("SpeedBump") do
		local pos = if bump:IsA("Model") then bump:GetPivot().Position elseif bump:IsA("BasePart") then bump.Position else nil
		if pos then
			local to = Vector3.new(pos.X - ch.Position.X, 0, pos.Z - ch.Position.Z)
			local d = to.Magnitude
			if d < 45 and d > 2 and to.Unit:Dot(dir) > 0.8 then
				return true
			end
		end
	end
	return false
end

local function placeMirrorCamera(dt: number)
	local mc, mh, vpf = mirror.cam, mirror.head, mirror.vpf
	if not mc or not mh or not vpf then
		return
	end
	local focus, fit = view.focus, view.fit
	if not shown.ready then
		shown.focus, shown.fit, shown.yaw, shown.pitch = focus, fit, view.yaw, view.pitch
		shown.ready = true
	elseif not paint.down then
		-- ease toward the framing (held still while a stroke is being painted)
		local a = 1 - math.exp(-dt * 9)
		shown.focus = shown.focus:Lerp(focus, a)
		shown.fit += (fit - shown.fit) * a
		shown.yaw += (view.yaw - shown.yaw) * a
		shown.pitch += (view.pitch - shown.pitch) * a
	end
	local s = mh.Size / mh.MeshSize
	-- turning swings the focus around the head's upright axis, so the same spot stays framed
	local turn = CFrame.Angles(0, shown.yaw, 0)
	local centre = head.centre or Vector3.zero
	local f = centre + turn:VectorToWorldSpace(shown.focus - centre)
	local focusW = f * s
	local size = vpf.AbsoluteSize
	local aspect = if size.Y > 1 then size.X / size.Y else 1
	local tanY = math.tan(math.rad(MIRROR_FOV) / 2)
	local dist = math.max(shown.fit * s.Y / 2 / tanY, shown.fit * 0.86 * s.X / 2 / (tanY * aspect))
	local dir = (turn * CFrame.Angles(math.rad(6) + shown.pitch, 0, 0)):VectorToWorldSpace(Vector3.new(0, 0, -1))
	-- a bump nudges the view a few pixels at most
	local nudge = Vector3.new(sway.X, sway.Y, 0) * 0.04 * shown.fit * s.Y
	mc.FieldOfView = MIRROR_FOV
	mc.CFrame = CFrame.lookAt(focusW + dir * dist + nudge, focusW + nudge)
end

-- screen position of a mesh-space point seen in the mirror
local function mirrorScreen(point: Vector3): Vector2?
	local mh, mc, vpf = mirror.head, mirror.cam, mirror.vpf
	if not mh or not mc or not vpf then
		return nil
	end
	local s = mh.Size / mh.MeshSize
	local rel = mc.CFrame:PointToObjectSpace(mh.CFrame:PointToWorldSpace(point * s))
	if rel.Z >= -1e-3 then
		return nil
	end
	local size = vpf.AbsoluteSize
	local tanY = math.tan(math.rad(mc.FieldOfView) / 2)
	local nx = rel.X / (-rel.Z * tanY * size.X / size.Y)
	local ny = -rel.Y / (-rel.Z * tanY)
	return vpf.AbsolutePosition + Vector2.new((nx + 1) / 2 * size.X, (ny + 1) / 2 * size.Y)
end

-- the brush outline: a circle the size the paint will land on the head
local function updateRing()
	ring.visible = false
	local mh, mc, vpf = mirror.head, mirror.cam, mirror.vpf
	if not mh or not mc or not vpf or not canvas or gesture.on or rightDrag.on then
		return
	end
	local at: Vector2? = nil
	if paint.down and paint.last then
		at = paint.last -- around the painting finger / cursor
	elseif hover then
		at = hover
	elseif os.clock() < previewUntil then
		at = mirrorScreen(shown.focus) -- the size slider just moved
	end
	if not at then
		return
	end
	local point, density = surfaceAt(at)
	if not point then
		return
	end
	local s = mh.Size / mh.MeshSize
	local world = mh.CFrame:PointToWorldSpace(point * s)
	local depth = (world - mc.CFrame.Position):Dot(mc.CFrame.LookVector)
	if depth <= 1e-3 then
		return
	end
	local pxPerStud = vpf.AbsoluteSize.Y / (2 * depth * math.tan(math.rad(mc.FieldOfView) / 2))
	-- a dab is a circle in texture space: on the head it covers r texels / local texel density
	local units = MakeupData.radiusUnits(settings.size)
	if density then
		units = units * canvas.tpu / density
	end
	ring.radius = units * (s.X + s.Y + s.Z) / 3 * pxPerStud
	ring.pos = at
	ring.visible = true
end

local function frame(dt: number)
	if not active then
		return
	end
	local hp = headPart
	local c = car
	if not hp or not c or not hp.Parent or not c.Parent then
		return
	end
	local ch = c.PrimaryPart
	if not ch then
		return
	end
	-- jostle: the car's acceleration rocks the mirror's view a little (in the car's frame)
	local vel = ch.AssemblyLinearVelocity
	local accel = (vel - lastVel) / math.max(dt, 1 / 240)
	lastVel = vel
	local accelLocal = ch.CFrame:VectorToObjectSpace(accel)
	local k = 1
	local steadyUntil = c:GetAttribute("SteadyUntil")
	if typeof(steadyUntil) == "number" and workspace:GetServerTimeNow() < steadyUntil then
		k = 0 -- Calm latte: a perfectly still mirror
	end
	local profile = Store.get("profile")
	if profile and profile.settings and profile.settings.Bumps == false then
		k *= 0.3
	end
	swayVel += (-accelLocal * 0.0011 * k - sway * 70 - swayVel * 10) * dt
	sway += swayVel * dt
	if sway.Magnitude > 0.18 then
		sway = sway.Unit * 0.18
	end
	Store.set("bumpAhead", bumpAhead(ch))
	Store.set("mirrorSway", Vector2.new(sway.X, sway.Y))

	-- the world: your view from the passenger seat, out through the windshield
	local cam = workspace.CurrentCamera
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local seat = c:FindFirstChild("PassengerSeat", true) :: BasePart?
	-- a little in front of your face: avatars (layered clothing, big head accessories)
	-- can draw over a camera placed inside the head even when hidden
	local eye = if seat then seat.CFrame * CFrame.new(0, 2.9, -1.5) else ch.CFrame * CFrame.new(1.65, 3.75, -1.7)
	cam.CFrame = eye * CFrame.new(sway * 0.6) * CFrame.Angles(math.rad(-9), 0, 0)
	cam.FieldOfView = 70
	setOwnCharacterHidden(true)

	ensureMirror()
	placeMirrorCamera(dt)
	updateRing()
	sendLive(false)
end

-- input -----------------------------------------------------------------------------------

local function touchCount(): number
	local n = 0
	for _ in touches do
		n += 1
	end
	return n
end

local function twoTouches(): (Vector2?, Vector2?)
	local a, b = nil, nil
	for _, p in touches do
		if not a then
			a = p
		elseif not b then
			b = p
		end
	end
	return a, b
end

-- turning the head by a screen drag of `delta` pixels
local function turnBy(delta: Vector2)
	local vpf = mirror.vpf
	local h = if vpf then math.max(100, vpf.AbsoluteSize.Y) else 300
	view.yaw = math.clamp(view.yaw - delta.X / h * math.rad(150), -YAW_MAX, YAW_MAX)
	view.pitch = math.clamp(view.pitch + delta.Y / h * math.rad(90), PITCH_MIN, PITCH_MAX)
end

local function startGesture()
	local a, b = twoTouches()
	if not a or not b then
		return
	end
	-- a second finger turns and zooms the head: the first finger's stroke stops here
	if paint.down then
		paint.down = false
		paint.input = nil
		endStroke()
	end
	gesture.on = true
	gesture.dist = math.max(8, (a - b).Magnitude)
	gesture.mid = (a + b) / 2
end

local function updateGesture()
	local a, b = twoTouches()
	if not gesture.on or not a or not b then
		return
	end
	local dist = math.max(8, (a - b).Magnitude)
	local mid = (a + b) / 2
	-- pinch: zoom toward the spot between the fingers; drag: turn the head
	MakeupController:Zoom(gesture.dist / dist, mid)
	turnBy(mid - gesture.mid)
	gesture.dist = dist
	gesture.mid = mid
end

function MakeupController:Init() end

function MakeupController:Start()
	Store.observe("role", function()
		local role = Store.get("role")
		local c: Model? = Store.get("car")
		if role == "Artist" and c then
			if not active or car ~= c then
				if active then
					deactivate()
				end
				activate(c)
			end
		elseif active then
			deactivate()
		end
	end)
	Store.observe("car", function()
		local role = Store.get("role")
		local c: Model? = Store.get("car")
		if role == "Artist" and c and (not active or car ~= c) then
			if active then
				deactivate()
			end
			activate(c)
		end
	end)
	Store.observe("match", function(m)
		if m and m.kind == "RideOver" and look and not savedFinal and Store.get("role") == "Artist" then
			MakeupController:Done()
		end
		if m and m.kind == "Intro" then
			-- a fresh ride: a fresh face
			look = nil
			rideKey = nil
		end
	end)
	Store.observe("show", function(sh)
		if sh and sh.kind == "Begin" and canvas then
			canvas:Destroy()
			canvas = nil
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not active then
			return
		end
		local t = input.UserInputType
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if t == Enum.UserInputType.Touch then
			if processed or not onMirror(pos) then
				return -- touches that start on a button or off the mirror are not ours
			end
			touches[input] = pos
			if touchCount() >= 2 then
				startGesture()
			elseif not paint.down then
				paint.down = true
				paint.input = input
				beginStroke(pos)
			end
		elseif t == Enum.UserInputType.MouseButton1 then
			if processed or paint.down or not onMirror(pos) then
				return -- strokes start on the mirror
			end
			paint.down = true
			paint.input = input
			beginStroke(pos)
		elseif t == Enum.UserInputType.MouseButton2 then
			if processed or not onMirror(pos) then
				return
			end
			rightDrag.on = true
			rightDrag.last = pos
		elseif t == Enum.UserInputType.Keyboard and not processed then
			local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
			local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			if ctrl and (input.KeyCode == Enum.KeyCode.Y or (input.KeyCode == Enum.KeyCode.Z and shift)) then
				MakeupController:Redo()
			elseif ctrl and input.KeyCode == Enum.KeyCode.Z then
				MakeupController:Undo()
			elseif input.KeyCode == Enum.KeyCode.Q then
				MakeupController:RotateView(-1)
			elseif input.KeyCode == Enum.KeyCode.E then
				MakeupController:RotateView(1)
			end
		end
	end)

	UserInputService.InputChanged:Connect(function(input, processed)
		if not active then
			return
		end
		local t = input.UserInputType
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if t == Enum.UserInputType.Touch then
			if touches[input] == nil then
				return
			end
			touches[input] = pos
			if gesture.on then
				updateGesture()
			elseif paint.down and input == paint.input then
				paintTo(pos)
			end
		elseif t == Enum.UserInputType.MouseMovement then
			hover = if onMirror(pos) then pos else nil
			if paint.down and paint.input and paint.input.UserInputType == Enum.UserInputType.MouseButton1 then
				paintTo(pos)
			elseif rightDrag.on then
				turnBy(pos - rightDrag.last)
				rightDrag.last = pos
			end
		elseif t == Enum.UserInputType.MouseWheel and not processed then
			if onMirror(pos) then
				MakeupController:Zoom(if input.Position.Z > 0 then 0.85 else 1 / 0.85, pos)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch then
			if touches[input] == nil then
				return
			end
			touches[input] = nil
			if input == paint.input and paint.down then
				paint.down = false
				paint.input = nil
				endStroke()
			end
			if gesture.on and touchCount() < 2 then
				gesture.on = false
				-- the finger still down after a turn doesn't paint until it lifts
				table.clear(touches)
			end
		elseif t == Enum.UserInputType.MouseButton1 then
			if paint.down and paint.input and paint.input.UserInputType == Enum.UserInputType.MouseButton1 then
				paint.down = false
				paint.input = nil
				endStroke()
			end
		elseif t == Enum.UserInputType.MouseButton2 then
			rightDrag.on = false
		end
	end)

	RunService:BindToRenderStep("GlamMakeup", Enum.RenderPriority.Camera.Value + 1, frame)
end

return MakeupController
