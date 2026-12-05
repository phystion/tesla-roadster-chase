--!strict
-- ItemPreview: live 3D previews of physical car items (user: "for the things like rims, or
-- other assets -> make it so they typically resemble the actual asset"). A card gets a
-- ViewportFrame holding a copy of the REAL part from the car model Visuals builds (one
-- template car, built once): the front-left wheel for Rims, the rear wing for Wing. The item's
-- look is applied by CosmeticFxController.applyTo, exactly as on the car. Lit and framed the
-- same way for every card; it turns slowly while the card is hovered or gamepad-selected.
-- Parts are found by name (procedural car and Creator Store model car):
--   Rims  Tyre / RimEdge / RimDisc / StarSpoke / HubCap  |  WheelTyre / WheelRim / WheelDisc / WheelHub
-- Doors and Wing show a whole car of their own: the doors open, or the retracting rear wing up
-- (2026-10-21: a flat blade on swan-neck uprights), framed on parts named "Wing*" from behind.
-- Viewport models are not simulated, so their poses (door / wing hinge welds) are baked into the
-- part CFrames. attrs.Loop (Doors): doors shut, in a WorldModel, plus p.doors (UI/DoorLoop) for
-- the caller to open / close them in a loop (the Gull-Wing detail view).
-- "WingOnly" (2026-11-13): an event's fixed wing alone, no car under it (Shared/EventCosmetics.wingModel: the Admin Wing), for a
-- small picture of it as a prize (an event's bar, its results card): attach(card, "WingOnly", { WingFinish = "AdminWing" }).
-- V5 2026-11-28: "Glider": a glider alone, open (Shared/Gliders.model, D's: a fresh static model per card, nothing on a car), for
-- the RING RUN bar's prize circle and its results card: attach(card, "Glider", { Glider = "Admin" }). nil when Shared/Gliders
-- is not there or cannot build that id (the caller then draws its swatch).
-- G6 2026-11-28: attrs.Holder = true (the GLIDER tab's detail card, UI/ItemVisual): the glider with the player's copy hanging
-- under it (Shared/GliderHold; no copy = the glider alone); without it the glider alone as before. A glider is lit from the
-- camera's side (it was lit from behind: its faces sat in the ambient only and read dull).
-- API: ItemPreview.attach(card, kind, attrs) -> { viewport, setActive(on), destroy() }
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Config = require(UIKit.Shared:WaitForChild("Config"))

local ItemPreview = {}

local WHEEL_NAMES = {
	Tyre = true, RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true,
	WheelTyre = true, WheelRim = true, WheelDisc = true, WheelHub = true,
}
local VIEW = {
	-- three-quarter on the wheel's outer face (user 2026-10-24: "wheels icons need to look nicer"):
	-- the tyre's depth, the lip and the blade spokes' twist show; was nearly face-on (18 degrees)
	Rims = { dir = Vector3.new(-1, 0.24, 0.62), fill = 0.92 },
	-- (fixedFill, 2026-11-13: an event's fixed wing, the Admin Wing, is a taller box than the deck wing: a step further back, so its
	-- endplates' corners keep inside the picture as the deck wing's do)
	Wing = { dir = Vector3.new(0.9, 0.55, 1.0), fill = 0.95, fixedFill = 1.03 }, -- rear three-quarter, a little above the blade
	WingOnly = { dir = Vector3.new(0.9, 0.5, 1.0), fill = 1.0 }, -- the same side as the wing cards; the whole wing inside the picture
	Doors = { dir = Vector3.new(-0.9, 0.55, -0.75), fill = 0.62 }, -- front three-quarter, doors open
	Body = { dir = Vector3.new(-0.95, 0.42, -0.8), fill = 0.66 }, -- (2026-11-06, the cars' cards: the BODY tab since 2026-11-21) the whole car, front three-quarter
	Glider = { dir = Vector3.new(-0.6, 0.55, -1), fill = 0.86 }, -- V5 2026-11-28: the glider alone, front three-quarter, a little above (= ItemVisual VIEWS.Glider)
}
local SPIN = 0.9 -- rad/s while hovered
-- G6 2026-11-28: a glider's light (the old one came from behind the glider: dull, grey faces)
local GLIDER_LIGHT = { ambient = Color3.fromRGB(200, 202, 208), dir = Vector3.new(0.45, -0.9, 0.8) }
ItemPreview.GliderLight = GLIDER_LIGHT

local template: Model? = nil
local templateFailed = false
local pieces: { [string]: Model } = {}
local active: { [any]: boolean } = {}
local stepping = false

local function getTemplate(): Model?
	if template or templateFailed then
		return template
	end
	local ok, model = pcall(function()
		local Visuals = require(UIKit.Shared:WaitForChild("Visuals"))
		return Visuals.createRoadster(nil, Config.lookAttributes({}), Config)
	end)
	if ok and model then
		template = model
	else
		templateFailed = true
		warn("[ItemPreview] template car failed:", model)
	end
	return template
end

local function strip(p: BasePart)
	for _, c in p:GetChildren() do
		if c:IsA("JointInstance") or c:IsA("WeldConstraint") or c:IsA("Attachment") or c:IsA("Light") or c:IsA("ParticleEmitter") then
			c:Destroy()
		end
	end
	p.Anchored = true
	p.CanCollide = false
end

-- The piece for a kind, cut out of the template car once (front-left wheel / rear wing).
local function piece(kind: string): Model?
	if pieces[kind] then
		return pieces[kind]
	end
	local tpl = getTemplate()
	local root = tpl and (tpl.PrimaryPart or tpl:FindFirstChildWhichIsA("BasePart"))
	if not tpl or not root then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "Preview" .. kind
	for _, d in tpl:GetDescendants() do
		if d:IsA("BasePart") then
			local lp = root.CFrame:PointToObjectSpace(d.Position)
			local take = false
			if kind == "Rims" then
				take = WHEEL_NAMES[d.Name] == true and lp.X < 0 and lp.Z < 0
			elseif kind == "Wing" then
				take = string.sub(d.Name, 1, 4) == "Wing"
			end
			if take then
				local c = d:Clone()
				c:ClearAllChildren()
				for _, k in d:GetChildren() do
					if k:IsA("SpecialMesh") or k:IsA("SurfaceAppearance") or k:IsA("Decal") then
						k:Clone().Parent = c
					end
				end
				strip(c)
				if kind == "Wing" then
					c.Transparency = 0
					c.CastShadow = false
				end
				c.Parent = m
			end
		end
	end
	if #m:GetChildren() == 0 then
		return nil
	end
	pieces[kind] = m
	return m
end

local function step(dt: number)
	local any = false
	for p in active do
		any = true
		p.angle += dt * SPIN
		p.model:PivotTo(p.center * CFrame.Angles(0, p.angle, 0) * p.offset)
	end
	if not any then
		stepping = false
	end
end

-- Welds only move parts in the Workspace: put every part where its weld chain puts it (Visuals
-- poses the doors and the deck wing through hinge weld C0s) and anchor it.
local function bake(m: Model)
	local placed: { [BasePart]: CFrame } = {}
	local function place(p: BasePart): CFrame
		local cf = placed[p]
		if cf then
			return cf
		end
		local w = p:FindFirstChildOfClass("Weld")
		if w and w.Part1 == p and w.Part0 and w.Part0 ~= p then
			cf = place(w.Part0) * w.C0 * w.C1:Inverse()
		else
			cf = p.CFrame
		end
		placed[p] = cf
		return cf
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			place(d)
		end
	end
	for p, cf in placed do
		p.CFrame = cf
		p.Anchored = true
	end
end

-- Doors: a whole car of its own (Visuals keeps door state per built model), doors open; or, with
-- `loop` (the detail view of the Gull-Wing item), doors shut plus the rig that opens and closes
-- them over and over (UI/DoorLoop, the motion captured from Visuals' own door code).
local function doorCar(style: string?, loop: boolean?): (Model?, any)
	local rig: any = nil
	local ok, model = pcall(function()
		local Visuals = require(UIKit.Shared:WaitForChild("Visuals"))
		local m = Visuals.createRoadster(nil, Config.lookAttributes({ Doors = style }), Config)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			end
		end
		if loop then
			local DoorLoop = require(script.Parent:WaitForChild("DoorLoop")) :: any
			rig = DoorLoop.capture(m, style or "GullWing")
		else
			Visuals.setDoors(m, "Both", style)
			for _ = 1, 12 do
				Visuals.animate(m, 0.25, { speed = 0, steer = 0, thrust = 0, time = 0, height = 0, doors = "Both", doorStyle = style })
			end
		end
		bake(m)
		return m
	end)
	return if ok then model else nil, rig
end

-- Wing: a whole car with its wing up, built once per paint (no cabin detail or driver, hardly
-- seen from behind) and cloned per card; each clone gets the item's accent line here and its
-- blade / endplate finish from CosmeticFxController in attach.
local wingBase: { [string]: Model } = {}
local function wingCar(finish: string?, paint: string?): Model?
	local ok, model = pcall(function()
		local Visuals = require(UIKit.Shared:WaitForChild("Visuals"))
		-- (2026-11-13) an event's fixed wing (a row with a shape of its own: the Admin Wing, Shared/EventCosmetics) is a car of its own, built with that
		-- row; every deck wing ("Track") shares one car per paint, as before
		local row = Config.findCosmetic("Wing", finish)
		local own = row ~= nil and row.shape ~= nil and row.shape ~= "Track"
		local key = if own then tostring(paint) .. "|" .. tostring(finish) else tostring(paint)
		local base = wingBase[key]
		if not base then
			local m = Visuals.createRoadster(nil, Config.lookAttributes({ Wing = if own then finish else "Track", Paint = paint }), Config)
			if Visuals.setWing then
				Visuals.setWing(m, true, true)
			end
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and (string.sub(d.Name, 1, 6) == "Driver" or d:GetAttribute("Detail") == true) then
					d:Destroy()
				end
			end
			bake(m)
			wingBase[key] = m
			base = m
		end
		local m = base:Clone()
		local accent = if Visuals.wingAccent then Visuals.wingAccent(finish) else nil
		if accent then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "WingAccent" then
					d.Color = accent
				end
			end
		end
		return m
	end)
	return if ok then model else nil
end

-- Body (2026-11-06, the cars' cards; the BODY tab since 2026-11-21): the whole car of that body in the stock look, built once per body
-- (no driver; Visuals.createRoadster builds each body by the look's Body) and cloned per card.
local bodyBase: { [string]: Model } = {}
local function bodyCar(body: string?): Model?
	local key = body or "Roadster"
	local ok, model = pcall(function()
		local base = bodyBase[key]
		if not base then
			local Visuals = require(UIKit.Shared:WaitForChild("Visuals"))
			local m = Visuals.createRoadster(nil, Config.lookAttributes({ Body = key }), Config)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
					d:Destroy()
				end
			end
			bake(m)
			bodyBase[key] = m
			base = m
		end
		return base:Clone()
	end)
	return if ok then model else nil
end

-- An event's fixed wing ALONE, no car (2026-11-13, "WingOnly": a small picture of it as a prize): the row's shape built once by
-- Shared/EventCosmetics.wingModel (the very parts the car wears, anchored) and cloned per card. nil for a deck wing or no wing.
local wingAlone: { [string]: Model } = {}
local function wingOnly(finish: string?): Model?
	local ok, model = pcall(function(): Model?
		local row = Config.findCosmetic("Wing", finish)
		local shape = if row then row.shape else nil
		if type(shape) ~= "string" or shape == "Track" then
			return nil
		end
		local base = wingAlone[shape]
		if not base then
			local EC = require(UIKit.Shared:WaitForChild("EventCosmetics")) :: any
			base = EC.wingModel(shape)
			wingAlone[shape] = base
		end
		return base:Clone()
	end)
	return if ok then model else nil
end

-- V5 2026-11-28: a glider alone (Shared/Gliders.model: a fresh static model the caller owns). nil when the module is missing or
-- the id builds nothing; its failure is warned once per id.
local gliderWarned: { [string]: boolean } = {}
local function gliderOnly(id: any, paint: any, holder: boolean?): Model?
	if type(id) ~= "string" or id == "" then
		return nil
	end
	local ok, model = pcall(function(): any
		local c = if typeof(paint) == "Color3" then paint else nil
		if holder then
			-- G6 2026-11-28: with the player's copy under it (Shared/GliderHold)
			local hm = UIKit.Shared:FindFirstChild("GliderHold")
			if hm then
				local GH = (require :: any)(hm)
				return (GH.pose(id, GH.avatar(), c))
			end
		end
		local mod = UIKit.Shared:FindFirstChild("Gliders")
		if not mod then
			return nil
		end
		local G = (require :: any)(mod)
		return G.model(id, c)
	end)
	if ok and typeof(model) == "Instance" and model:IsA("Model") then
		return model
	end
	if not gliderWarned[id] then
		gliderWarned[id] = true
		warn("[ItemPreview] glider", id, "not built:", if ok then "no model" else model)
	end
	return nil
end

-- The framing box of the parts a kind is about (nil = the whole model).
local function focusBox(model: Model, kind: string): (CFrame?, Vector3?)
	if kind ~= "Wing" and kind ~= "WingOnly" then
		return nil, nil
	end
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local any = false
	for _, d in model:GetDescendants() do
		-- (shown parts only, 2026-11-13: under an event's fixed wing the deck wing lies shut and hidden in the body)
		if d:IsA("BasePart") and d.Transparency < 1 and (string.sub(d.Name, 1, 8) == "BodyWing" or string.sub(d.Name, 1, 4) == "Wing") then
			any = true
			local h = d.Size / 2
			for _, c in { Vector3.new(-1, -1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1),
				Vector3.new(-1, -1, 1), Vector3.new(1, -1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, 1, 1) } do
				local p = d.CFrame:PointToWorldSpace(h * c)
				lo, hi = lo:Min(p), hi:Max(p)
			end
		end
	end
	if not any then
		return nil, nil
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end

function ItemPreview.attach(card: GuiObject, kind: string, attrs: { [string]: any }): any
	local loop = kind == "Doors" and attrs.Loop == true
	local src, rig
	if kind == "Doors" then
		src, rig = doorCar(attrs.DoorStyle, loop)
	elseif kind == "Wing" then
		src = wingCar(attrs.WingFinish, attrs.Paint)
	elseif kind == "WingOnly" then
		src = wingOnly(attrs.WingFinish)
	elseif kind == "Body" then
		src = bodyCar(attrs.Body)
	elseif kind == "Glider" then
		src = gliderOnly(attrs.Glider, attrs.Paint, attrs.Holder == true) -- V5 2026-11-28 (G6: Holder)
	else
		src = piece(kind)
	end
	if not src then
		return nil
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Preview"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(185, 188, 196)
	vp.LightColor = Color3.fromRGB(255, 252, 246)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.5)
	if kind == "Rims" then
		-- a key light from the camera's upper left onto the OUTER face (the old light came from the
		-- far side, so the face sat in ambient only and every rim read flat and dark), less ambient
		-- so the spokes, lip and hub get real shading
		vp.Ambient = Color3.fromRGB(120, 124, 134)
		vp.LightColor = Color3.fromRGB(255, 253, 248)
		vp.LightDirection = Vector3.new(0.85, -0.75, -0.55)
	elseif kind == "Glider" then
		-- G6 2026-11-28: from above the camera's side (VIEW.Glider looks from the front left, above), a little more ambient
		vp.Ambient = GLIDER_LIGHT.ambient
		vp.LightDirection = GLIDER_LIGHT.dir
	end
	vp.Parent = card
	local model = if kind == "Doors" or kind == "Wing" or kind == "Body" or kind == "WingOnly" or kind == "Glider" then src else src:Clone()
	if loop then
		-- the looping doors move parts: under a WorldModel that is cheap (in a bare ViewportFrame
		-- every re-posed part costs a full re-upload)
		local wm = Instance.new("WorldModel")
		wm.Parent = vp
		model.Parent = wm
	else
		model.Parent = vp
	end
	local cf, size = model:GetBoundingBox()
	local fcf, fsize = focusBox(model, kind)
	if fcf and fsize then
		cf, size = fcf, fsize
	end
	local center = CFrame.new(cf.Position)
	local offset = center:Inverse() * model:GetPivot()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local v = VIEW[kind] or VIEW.Rims
	local radius = size.Magnitude / 2
	local fill = v.fill
	local fixedFill = (v :: any).fixedFill
	if kind == "Wing" and fixedFill then
		local row = Config.findCosmetic("Wing", attrs.WingFinish)
		if row ~= nil and row.shape ~= nil and row.shape ~= "Track" then
			fill = fixedFill
		end
	end
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * fill
	cam.CFrame = CFrame.lookAt(cf.Position + v.dir.Unit * dist, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	-- the item's look, exactly as on the car
	local ok, fx = pcall(function()
		return require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("CosmeticFxController") :: ModuleScript)
	end)
	if ok and fx and fx.applyTo and kind ~= "WingOnly" and kind ~= "Glider" then -- (a wing alone has no car to dress; V5: nor a glider)
		pcall(fx.applyTo, model, attrs)
	end
	local p: any = { viewport = vp, model = model, center = center, offset = offset, angle = 0 }
	if loop and rig then
		local DoorLoop = require(script.Parent:WaitForChild("DoorLoop")) :: any
		p.doors = DoorLoop.bind(rig, model) -- the caller steps it: p.doors.pose(DoorLoop.curve(t))
	end
	function p.setActive(on: boolean)
		if on then
			active[p] = true
			if not stepping then
				stepping = true
				local conn: RBXScriptConnection
				conn = RunService.RenderStepped:Connect(function(dt)
					step(dt)
					if not stepping then
						conn:Disconnect()
					end
				end)
			end
		else
			active[p] = nil
		end
	end
	function p.destroy()
		active[p] = nil
		vp:Destroy()
	end
	if card:IsA("GuiButton") then
		card.MouseEnter:Connect(function()
			p.setActive(true)
		end)
		card.MouseLeave:Connect(function()
			p.setActive(false)
		end)
		card.SelectionGained:Connect(function()
			p.setActive(true)
		end)
		card.SelectionLost:Connect(function()
			p.setActive(false)
		end)
	end
	vp.Destroying:Connect(function()
		active[p] = nil
	end)
	return p
end

return ItemPreview
