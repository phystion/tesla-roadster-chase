--!strict
-- ItemVisual: the "what it really looks like in game" view at the top of the garage detail card
-- (user, 2026-10-21: "left side add a visual of what this part or image actually looks like in
-- game"). Live 3D in a ViewportFrame where the parts stand still and only the CAMERA moves, so
-- nothing is re-posed per frame (a moving camera is ~free; moving parts is what costs):
--   Rims        the real wheel (ItemPreview "Rims"), close up, turning about its axle
--   Wing        the car's rear with that wing up (ItemPreview "Wing"); None = the clean deck
--   Doors       the car with those doors open (ItemPreview "Doors"); while the item is the one
--               picked in the menu (ItemVisual.setPicked) its doors loop (open, hold, close, pause:
--               UI/DoorLoop), here and on the showcase car
--   Paint / Tint / Interior   a whole car in your equipped look wearing this item, framed on what
--               it changes
--   Underglow / Trail / BoostColor   the same car on the showcase's platform disc with the effect
--               built from translucent 3D parts (fx3d: glow pools, ribbons, flames to the platform),
--               exactly as on the shop showcase; only the camera differs (lights, trails and
--               particles do not draw in a ViewportFrame)
-- One car per wing state is built once per session (Visuals + CosmeticFxController, exactly the
-- in-game look), re-dressed per item and cloned into the view.
--   Glider      V5 2026-11-28: the glider ALONE, open (ItemPreview "Glider" = Shared/Gliders.model), only the camera sways;
--               spec.whole (the in-game shop's turntable): the car in your look with that glider open over its roof
--               G6 2026-11-28 (the user: "make it so it displays the player holding them, not the car"): both views show
--               the glider with a copy of the player hanging under it (Shared/GliderHold: the detail card through
--               ItemPreview "Glider" + Holder, the turntable here), NO car; lit from the camera's side (KEY_LIGHT, as the
--               light-effect views). No copy (R6, none to be had) = the glider alone
-- API: ItemVisual.show(box, { cat, item, equipped, lite }) -> { destroy() } | nil
--   lite = phones (kept for callers; the view now runs every frame everywhere).
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ItemPreview = require(script.Parent:WaitForChild("ItemPreview"))
local Config = require(UIKit.Shared:WaitForChild("Config"))
-- GLOW / JETS / TRAIL tiers (2026-10-24): fx3d draws the same layers as the game
-- (CosmeticFxController / ExhaustFxController), tiered by CosmeticTiers.
local CosmeticTiers = require(UIKit.Shared:WaitForChild("CosmeticTiers"))
-- a paint's own stars (Career Gold's twinkles and glints; 2026-11-07): drawn as images over the view, no particles draw in it
local PaintStars = require(UIKit.Shared:WaitForChild("PaintStars"))
-- the jets' vapour colours (CarFeelConfig.Fly.Vapor), shared with ExhaustFxController
local VAPOR = require(UIKit.Shared:WaitForChild("CarFeelConfig")).Fly.Vapor

local ItemVisual = {}
ItemVisual.throttle = false -- true: phones step the view at 20 Hz (the old behaviour; for timing tests)

local FOV = 30
-- the JETS view: the car hovers this high so its jets show as long streams (2.6 until 2026-10-27:
-- the nozzles sit 0.2 over the tyre bottoms, so the jets were under 3 studs long); a pass set
-- (spec.set) keeps the old hover so its glow pool on the disc stays close to the car
local LIFT, LIFT_SET = 4.4, 2.6
-- dir = camera direction from the framed centre (the car faces -Z), fill < 1 = closer
local VIEWS = {
	Paint = { dir = Vector3.new(-0.95, 0.42, -0.8), fill = 0.8, sway = 0.4 },
	Tint = { dir = Vector3.new(-0.85, 0.78, -0.62), fill = 0.8, sway = 0.35 },
	Interior = { dir = Vector3.new(-0.45, 1.3, 0.3), fill = 0.86, sway = 0.3 },
	Underglow = { dir = Vector3.new(-1, 0.22, -0.42), fill = 0.82, sway = 0.25 },
	Trail = { dir = Vector3.new(-1, 0.3, 0.14), fill = 0.88, sway = 0.1 },
	BoostColor = { dir = Vector3.new(-1, 0.08, -0.5), fill = 0.84, sway = 0.2 },
	Wing = { dir = Vector3.new(0.9, 0.55, 1.0), fill = 0.8, sway = 0.35 },
	Body = { dir = Vector3.new(-0.95, 0.42, -0.8), fill = 0.8, sway = 0.4 }, -- (2026-11-06, the cars' cards, the BODY tab since 2026-11-21: the whole car)
	-- V5 2026-11-28: the glider alone (drawn through ItemPreview "Glider", whose VIEW holds the same dir / fill; the sway is this one)
	Glider = { dir = Vector3.new(-0.6, 0.55, -1), fill = 0.86, sway = 0.25 },
	-- a pass set (spec.set, ROADSTER AURORA): side-on so the glow pool, the jets under the hovering
	-- car and the trail ribbons behind it all show at once
	Set = { dir = Vector3.new(-1, 0.32, -0.22), fill = 0.86, sway = 0.2 },
}
-- the light-effect slots a pass set shows in 3D together (spec.set; 2026-10-24, user: "make it have
-- underglow, trail too in its display"): each slot's item from the set's look, drawn by fx3d. No
-- trail ribbons since 2026-10-27: the set's jets fire their BOOST out of the back instead (user: "for
-- aurora. lets tre to see if you can add boost to it instead of the ground trail"; the first, solid
-- one "looks really weird", then "make the flams and boost more realistic": textured, fx3d).
local FX_SLOTS = { "Underglow", "BoostColor" }
local KIND_SWAY = { Doors = 0.5, Wing = 0.4, Glider = 0.25 } -- (V5 2026-11-28: Glider = VIEWS.Glider.sway)
-- G6 2026-11-28: spec.whole with a glider: the glider with the player's copy under it (Shared/GliderHold) on the turntable
-- disc: the copy's lowest point HOLD_CLEAR over the disc, the disc HOLD_DISC across (the car's disc is its own size)
local HOLD_CLEAR, HOLD_DISC, HOLD_FEET = 1.2, 7, 3
local holdWarned = false
local function holdModel(id: string, onReady: (() -> ())?): (Model?, any)
	local ok, m, info = pcall(function(): (any, any)
		local mod = UIKit.Shared:FindFirstChild("GliderHold")
		if not mod then
			return nil, nil
		end
		local GH = (require :: any)(mod)
		return GH.pose(id, GH.avatar(onReady))
	end)
	if ok and typeof(m) == "Instance" and m:IsA("Model") then
		return m, info
	end
	if not ok and not holdWarned then
		holdWarned = true
		warn("[ItemVisual] glider", id, "not built:", m)
	end
	return nil, nil
end
-- spec.whole (the in-game shop's turntable): the whole car in your look + the selected item, on a
-- dark disc, turning slowly all the way round
local SHOWCASE = { dir = Vector3.new(-1, 0.42, -0.72), fill = 0.86 }
local SHOWCASE_CABIN = { dir = Vector3.new(-0.75, 1.45, -0.55), fill = 0.86 } -- CABIN: looking down into it
local SET_FILL = 0.97 -- a pass set's showcase (ROADSTER AURORA): framed on the car, closer
-- the light-effect views' light (camera space: from behind the camera, up and to its right)
local KEY_LIGHT = Vector3.new(-0.35, -0.65, -1).Unit
-- the turntable turns by itself at TURN (user: "make it spin slower": was 0.45), stops while the
-- player spins it (drag with a flick that eases out, a tap = a small nudge, gamepad right stick
-- while the view is selected) and eases back in after IDLE seconds
local TURN = 0.2 -- rad/s (~31 s a turn)
local DRAG = 0.012 -- rad per pixel dragged
local FLICK_DECAY = 3.2 -- 1/s
local NUDGE = 1.6 -- rad/s from a plain tap
local IDLE = 3 -- s before the auto-turn eases back in (over ~1 s)
local STICK = 2.4 -- rad/s at full right-stick tilt
local RIM_SPIN = 1.4 -- rad/s about the axle

local Visuals: any = nil
local Fx: any = nil
local function libs(): boolean
	if not Visuals then
		local ok, v = pcall(function()
			return require(UIKit.Shared:WaitForChild("Visuals"))
		end)
		Visuals = if ok then v else false
	end
	if Fx == nil then
		local ok, fx = pcall(function()
			return require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("CosmeticFxController") :: ModuleScript)
		end)
		Fx = if ok then fx else false
	end
	return Visuals ~= false
end

-- Viewport models are not simulated: put every part where its weld chain puts it (Visuals poses
-- the deck wing and doors through hinge weld C0s) and anchor it.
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

-- The dress-up car, one per wing state (a deployed wing is baked into the part CFrames), and its
-- Gull-Wing door rig (UI/DoorLoop) for the showcase's looping doors.
local holder = Instance.new("Folder")
holder.Name = "ItemVisualCars"
local masters: { [string]: Model } = {} -- [carKey]
local doorRigs: { [string]: { [string]: any } } = { Butterfly = {}, GullWing = {} } -- [style][carKey]
-- one dress-up car per body and wing state (2026-11-06: the Roadster V2 is a body of its own)
-- (2026-11-13: and one per fixed wing, an event's wing with a shape of its own, the Admin Wing "Admin": on a car baked with the deck wing out, or in,
-- the other kind would show in the wrong pose)
local function carKey(attrs: { [string]: any }): string
	local wing = attrs.Wing
	local state = if wing == nil or wing == "None" then "false" elseif wing == "Track" then "true" else tostring(wing)
	return tostring(attrs.Body or "Roadster") .. "|" .. state
end
local DoorLoop: any = nil
local function doorLoop(): any
	if DoorLoop == nil then
		local ok, m = pcall(function()
			return require(script.Parent:WaitForChild("DoorLoop") :: ModuleScript)
		end)
		DoorLoop = if ok then m else false
	end
	return DoorLoop or nil
end
local function master(attrs: { [string]: any }): Model?
	if not libs() then
		return nil
	end
	local wingOn = attrs.Wing ~= nil and attrs.Wing ~= "None"
	local m = masters[carKey(attrs)]
	if m then
		return m
	end
	local ok, built = pcall(function()
		local car = Visuals.createRoadster(nil, attrs, Config)
		if wingOn and Visuals.setWing then
			Visuals.setWing(car, true, true)
		end
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			end
		end
		local DL = doorLoop()
		if DL then
			for style, rigs in doorRigs do
				rigs[carKey(attrs)] = DL.capture(car, style) -- leaves the doors shut
			end
		end
		bake(car)
		car.Parent = holder -- CosmeticFxController.applyTo needs a parent
		return car
	end)
	if not ok or not built then
		warn("[ItemVisual] car failed:", built)
		return nil
	end
	masters[carKey(attrs)] = built
	return built
end

local STRIP = { "JointInstance", "WeldConstraint", "Light", "ParticleEmitter", "Beam", "Trail", "Sound", "Smoke", "Fire", "Sparkles" }
local function dressedCar(cat: string, attrs: { [string]: any }, flight: boolean?): Model?
	local m = master(attrs)
	if not m then
		return nil
	end
	pcall(Visuals.applyCustomization, m, attrs, Config)
	if Fx and Fx.applyTo then
		pcall(Fx.applyTo, m, attrs)
	end
	pcall(Visuals.setInteriorView, m, cat == "Interior")
	pcall(Visuals.setFlight, m, cat == "BoostColor" or flight == true)
	local c = m:Clone()
	for _, d in c:GetDescendants() do
		for _, cls in STRIP do
			if d:IsA(cls) then
				d:Destroy()
				break
			end
		end
	end
	return c
end

local function boxOf(points: { Vector3 }): (Vector3, Vector3)
	local lo, hi = points[1], points[1]
	for _, p in points do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	return (lo + hi) / 2, hi - lo
end

local function corners(cf: CFrame, size: Vector3): { Vector3 }
	local out = {}
	local h = size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, cf:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)))
			end
		end
	end
	return out
end

local function gui(class: string, props: { [string]: any }, parent: Instance): any
	local g = Instance.new(class)
	for k, v in props do
		(g :: any)[k] = v
	end
	g.Parent = parent
	return g
end

-- Camera distance along dir (from c) that keeps every point inside the view, for this box's
-- aspect (wide phone boxes are filled sideways instead of fitting a sphere vertically).
local function fitDist(points: { Vector3 }, c: Vector3, dir: Vector3, aspect: number, fov: number, margin: number): number
	local look = CFrame.lookAt(c + dir.Unit, c)
	local tv = math.tan(math.rad(fov / 2)) * margin
	local th = tv * aspect
	local d = 0
	for _, p in points do
		local lp = look:PointToObjectSpace(p) - look:PointToObjectSpace(c)
		local z = -lp.Z -- toward the camera
		d = math.max(d, z + math.abs(lp.X) / th, z + math.abs(lp.Y) / tv)
	end
	return d
end

-- screen position (0..1 of the viewport) of a world point; nil behind the camera
local function project(cam: Camera, vp: GuiObject, p: Vector3): Vector2?
	local lp = cam.CFrame:PointToObjectSpace(p)
	if lp.Z >= -0.05 then
		return nil
	end
	local s = vp.AbsoluteSize
	local aspect = if s.Y > 0 then s.X / s.Y else 1.6
	local t = math.tan(math.rad(cam.FieldOfView / 2))
	return Vector2.new(0.5 + (lp.X / -lp.Z) / (t * aspect) * 0.5, 0.5 - (lp.Y / -lp.Z) / t * 0.5)
end

---------------------------------------------------------------------------------------------
-- VIP pass display (2026-10-24, user: "vip display should show the vip plate and zoom in on it so
-- players see it, also make the plate like gold and shiny"). While the VIP pass is the shown item
-- (spec.vip, or on the shop showcase while the ROBUX tab has VIP selected: Garage.current.sel) the
-- camera eases (VIP_TIME, smoothstep) from its usual framing to the rear licence plate, close and
-- nearly square on; other items keep their framing and ease back out. SurfaceGuis do not draw
-- inside a ViewportFrame, so the plate's face (gold, ink VIP badge, your name, a shine sweeping
-- across, like Visuals.setPlate's VIP plate in the world) is a 2D plate laid over the projected
-- plate part, faded in as the camera arrives; the part itself turns gold for the moment it is small.
---------------------------------------------------------------------------------------------
local VIP_PASS = "VIP"
local VIP_TIME = 1.1 -- s to ease in / out
local VIP_FILL = 0.52 -- the plate's share of the view width (at most)
local VIP_TALL = 0.42 -- ... and of its height (0.3 until 2026-10-27)
local VIP_GOLD = Color3.fromRGB(226, 178, 64)
local VIP_INK = Color3.fromRGB(34, 30, 24)
local GarageMod: any = nil
local function vipSelected(): boolean
	if GarageMod == nil then
		local m = script.Parent:FindFirstChild("Garage")
		local ok, g = pcall(function()
			return require(m :: any)
		end)
		GarageMod = if ok and type(g) == "table" then g else false
	end
	local g = GarageMod and GarageMod.current
	return g ~= nil and g.tab == "Robux" and type(g.sel) == "table" and g.sel.Robux == VIP_PASS
end
local function plateName(): string
	local p = game:GetService("Players").LocalPlayer
	local s = string.gsub(string.upper(p and p.Name or ""), "[^%w_]", "")
	return string.sub(s, 1, 10)
end
local function vipOverlay(box: GuiObject): any
	local ck = ColorSequenceKeypoint.new
	local nk = NumberSequenceKeypoint.new
	local f = gui("CanvasGroup", {
		Name = "VipPlate", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
		Visible = false, ZIndex = 4, GroupTransparency = 1, Active = false,
	}, box)
	gui("UICorner", { CornerRadius = UDim.new(0.14, 0) }, f)
	gui("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({ ck(0, Color3.fromRGB(255, 230, 150)), ck(0.45, VIP_GOLD), ck(1, Color3.fromRGB(150, 106, 28)) }),
	}, f)
	local edge = gui("UIStroke", { Color = Color3.fromRGB(96, 66, 16), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	-- the embossed rim a real plate has, just inside its edge
	local rim = gui("Frame", {
		Name = "Rim", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -8, 1, -8), ZIndex = 5,
	}, f)
	gui("UICorner", { CornerRadius = UDim.new(0.12, 0) }, rim)
	gui("UIStroke", { Color = Color3.fromRGB(150, 106, 28), Thickness = 1.5, Transparency = 0.15 }, rim)
	local shine = gui("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, f)
	local sweep = gui("UIGradient", {
		Rotation = 18,
		Transparency = NumberSequence.new({ nk(0, 1), nk(0.4, 1), nk(0.5, 0.3), nk(0.6, 1), nk(1, 1) }),
	}, shine)
	local badge = gui("Frame", {
		Name = "Badge", BackgroundColor3 = VIP_INK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.04, 0.5), Size = UDim2.fromScale(0.25, 0.64), ZIndex = 6,
	}, f)
	gui("UICorner", { CornerRadius = UDim.new(0.2, 0) }, badge)
	local font = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	gui("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(0.84, 0.8), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		FontFace = font, TextScaled = true, TextColor3 = Color3.fromRGB(255, 214, 96), Text = "VIP", ZIndex = 7,
	}, badge)
	gui("TextLabel", {
		Name = "Name", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.64, 0.5),
		Size = UDim2.fromScale(0.62, 0.66), FontFace = font, TextScaled = true, TextColor3 = VIP_INK, Text = plateName(), ZIndex = 6,
	}, f)
	return { frame = f, sweep = sweep, edge = edge }
end

---------------------------------------------------------------------------------------------
-- The whole-car showcase (the in-world shop's turntable, spec.whole) turns all the way round, so
-- 2D overlays can't sit right there (user 2026-10-24: "left side and right side trail isnt
-- positioned right", "same with the jets", "for glow the platform blocks it"): they float over the
-- body from the far side and the dark disc hides the pool under the car. ViewportFrames draw no
-- lights, Trails, Beams or particles, so there the glow, trail and jets are 3D: translucent
-- SmoothPlastic parts (never Neon) in the view's WorldModel, coloured and tiered like the game
-- (CosmeticTiers), moved / recoloured every frame (moving parts under a WorldModel is cheap).
---------------------------------------------------------------------------------------------
local WHITE = Color3.new(1, 1, 1)
local function fxPart(wm: Instance, shape: Enum.PartType?, mesh: Enum.MeshType?): (BasePart, SpecialMesh?)
	local p = Instance.new("Part")
	p.Name = "ShowcaseFx"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = Vector3.one
	if shape then
		p.Shape = shape
	end
	local m: SpecialMesh? = nil
	if mesh then
		m = Instance.new("SpecialMesh")
		m.MeshType = mesh;
		(m :: SpecialMesh).Parent = p
	end
	p.Parent = wm
	return p, m
end

-- a flat glowing ellipse on the turntable (a squashed sphere mesh: soft edge, any aspect)
local function pad(wm: Instance, x: number, y: number, z: number, w: number, l: number, color: Color3, alpha: number): (BasePart, SpecialMesh)
	local p, m = fxPart(wm, nil, Enum.MeshType.Sphere)
	p.CFrame = CFrame.new(x, y, z)
	p.Color = color
	p.Transparency = alpha;
	(m :: SpecialMesh).Scale = Vector3.new(w, 0.03, l)
	return p, m :: SpecialMesh
end

-- the JETS smoke (fx3d BoostColor): the game's own smoke texture on camera-facing cards, per nozzle
-- SMOKE_STREAM puffs falling to the disc (SMOKE_RATE lives a second) and SMOKE_CLOUD rolling out there;
-- the flames are the BOOST core texture on cards along each jet
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
-- the flame: the BOOST core texture (white-hot end on the left, shock diamonds), as the game's
local FLAME_TEX = require(UIKit.Shared:WaitForChild("VfxTextures")).get("AfterburnerCore", "rbxasset://textures/particles/fire_main.dds")
local BOOST_SMOKE, BOOST_SMOKE_RATE = 8, 0.8 -- a pass set's BOOST trail: puffs per outlet, lives a second
local SMOKE_STREAM, SMOKE_CLOUD = 14, 5
local SMOKE_RATE, SMOKE_CLOUD_RATE = 0.9, 0.45

-- g: ground (turntable top y), cx, cz, xHalf, zMax, zLen, bottom, nozzles { Vector3 }, trailLen,
-- getCam () -> Camera?. Returns the per-frame step.
local function fx3d(wm: Instance, cat: string, item: any, g: any): (() -> ())?
	if not item or (item.default and cat ~= "BoostColor") or item.id == "None" then
		return nil
	end
	local st = CosmeticTiers.style(item)
	local lvl = math.clamp(st.level, 1, 4)
	local base = UIKit.colorOf(item.color)
	local t0 = os.clock()
	if cat == "Underglow" then
		-- the world's LED kit (CosmeticTiers.Kit, the same numbers; user 2026-10-26: "if you update
		-- anything make sure you update shop and garage too"): no SurfaceGuis or lights draw in a
		-- ViewportFrame, so the road glow is stacked flat ellipses round the body's outline with the
		-- same fade (CosmeticTiers.glowAt; band k's opacity makes the stack match it in its middle),
		-- and the strips are thin bright bars (+ a soft halo) just under the body's edges
		local tier = CosmeticTiers.Underglow[lvl]
		local K = CosmeticTiers.kitFor(g.body) -- (the car's own body's: the Roadster V2 has its own)
		local O, G = K.outline, K.glow
		local rootCf: CFrame = g.root or CFrame.new(g.cx, g.bottom, g.cz)
		local rot = rootCf.Rotation
		local midP = rootCf:PointToWorldSpace(Vector3.new(0, 0, (O.front + O.back) / 2))
		local y = g.ground + 0.03
		local halfL = (O.back - O.front) / 2
		local layers = {}
		local N = 9
		local prev = 0
		for i = 1, N + 1 do
			local reach = G.Margin * (1 - (i - 1) / N) -- how far past the outline this ellipse reaches
			local want, hot = CosmeticTiers.glowAt(if i > N then 0 else G.Margin * (1 - (i - 0.5) / N))
			-- (x1.3: no lights or bloom in a ViewportFrame, so the same opacity reads fainter here)
			want = math.min(0.95, want * 1.3)
			local a = math.clamp(1 - (1 - want) / (1 - prev), 0, 1)
			prev = want
			-- (a little over the outline's own size, so the ellipse covers its middle sides)
			local p = pad(wm, midP.X, y + i * 0.004, midP.Z, 2 * (O.halfX + reach) * 1.06, 2 * (halfL + reach) * 1.03, base:Lerp(WHITE, hot), 1 - a)
			p.CFrame = CFrame.new(midP.X, y + i * 0.004, midP.Z) * rot
			layers[i] = { p = p, a = a, hot = hot }
		end
		local strips = {}
		local LAP_DIR = { Vector3.zAxis, Vector3.xAxis, -Vector3.zAxis, -Vector3.xAxis } -- Kit.strips' lap order
		for i, s in K.strips do
			local cf = rootCf * CFrame.new(s.pos)
			local core = fxPart(wm)
			core.Size = s.size
			core.CFrame = cf
			core.Color = base:Lerp(WHITE, 0.45)
			local halo = fxPart(wm)
			halo.Size = s.size + Vector3.new(0.24, 0.2, 0.24)
			halo.CFrame = cf
			halo.Color = base
			halo.Transparency = 0.55
			local dir = LAP_DIR[i] or Vector3.zAxis
			strips[i] = { core = core, halo = halo, from = s.from, len = s.len, a = rootCf:PointToWorldSpace(s.pos - dir * s.len / 2), b = rootCf:PointToWorldSpace(s.pos + dir * s.len / 2) }
		end
		-- the chase (Epic+): a bright bead running round the strips, lap after lap
		local bead = if tier.chase then fxPart(wm, Enum.PartType.Ball) else nil
		if bead then
			bead.Size = Vector3.new(0.34, 0.34, 0.34)
			bead.Color = WHITE
		end
		return function()
			local t = os.clock() - t0
			local c = CosmeticTiers.colorAt(st.flow, base, os.clock())
			local k = 0
			if tier.breathe then
				local w = if st.flow == "cycle" then math.exp(-((t % 0.8) / 0.8) * 6) * 2 - 1 else math.sin(t * math.pi)
				k = tier.breathe * w
			end
			for _, L in layers do
				if st.flow then
					L.p.Color = c:Lerp(WHITE, L.hot)
				end
				L.p.Transparency = math.clamp(1 - L.a * (1 + k), 0, 1)
			end
			if st.flow then
				for _, s in strips do
					s.core.Color = c:Lerp(WHITE, 0.45)
					s.halo.Color = c
				end
			end
			if bead then
				local at = ((t * tier.chase) % 1) * K.lap
				for _, s in strips do
					if at >= s.from and at < s.from + s.len then
						bead.CFrame = CFrame.new(s.a:Lerp(s.b, (at - s.from) / s.len))
						break
					end
				end
			end
		end
	elseif cat == "Trail" then
		-- the world's trail (CosmeticTiers.Kit.trail / .Trail, user 2026-10-26: "update shop and
		-- garage too"): two ribbons lying flat on the turntable from just behind each rear tyre, a soft
		-- glow round a bright core, tapering and fading back over trailLen; always shown here (the
		-- preview car stands still). Flat parts set once; colours, pulses and sparkles every frame.
		local tier = CosmeticTiers.Trail[lvl]
		local KT = CosmeticTiers.kitFor(g.body).trail
		local rootCf: CFrame = g.root or CFrame.new(g.cx, g.bottom, g.cz)
		local rot = rootCf.Rotation
		local N = 12
		local len = g.trailLen
		local segs = {}
		local sparkParts = {}
		for _, side in { -1, 1 } do
			for i = 1, N do
				local x = (i - 0.5) / N
				local at = rootCf:PointToWorldSpace(Vector3.new(side * KT.X, 0, KT.Z + len * x))
				local glow = fxPart(wm)
				glow.Size = Vector3.new(math.max(0.1, tier.glow * (1 - 0.6 * x)), 0.02, len / N + 0.02)
				glow.CFrame = CFrame.new(at.X, g.ground + 0.02, at.Z) * rot
				local core = fxPart(wm)
				core.Size = Vector3.new(math.max(0.06, tier.core * (1 - 0.7 * x)), 0.03, len / N + 0.02)
				core.CFrame = CFrame.new(at.X, g.ground + 0.05, at.Z) * rot
				table.insert(segs, { glow = glow, core = core, x = x })
			end
		end
		local sparks = {}
		-- a row's own sparkle (the Admin Blue trail, CosmeticTiers.Sparkle): stars twinkling along and behind the ribbons, each a
		-- card of the game's sparkle texture turned to the camera (particles don't draw in a ViewportFrame), a new spot every time
		-- round; every 6th a bigger glint that flashes once
		local fancy = CosmeticTiers.sparkleOf and CosmeticTiers.sparkleOf(item) or nil
		local stars = {}
		local starParts = {}
		if fancy then
			for i = 1, 16 do
				local p = fxPart(wm)
				p.Transparency = 1
				p.Size = Vector3.new(0.5, 0.5, 0.05)
				local d = Instance.new("Decal")
				d.Texture = CosmeticTiers.SPARKLE
				d.Face = Enum.NormalId.Front
				d.Transparency = 1
				d.Parent = p
				stars[i] = { p = p, d = d, side = if i % 2 == 0 then 1 else -1, ph = (i - 1) / 16, seed = (i * 0.137) % 1, glint = i % 6 == 0 }
				table.insert(starParts, p)
			end
		elseif st.sparkle then
			for i = 1, 8 do
				local p = fxPart(wm, Enum.PartType.Ball)
				sparks[i] = { p = p, ph = i / 8, side = if i % 2 == 0 then 1 else -1 }
				table.insert(sparkParts, p)
			end
		end
		local hot = CosmeticTiers.hotSequence(base, 0.55)
		local function seqAt(seq: ColorSequence, x: number): Color3
			local kps = seq.Keypoints
			for i = 1, #kps - 1 do
				if x <= kps[i + 1].Time then
					local f = (x - kps[i].Time) / math.max(1e-4, kps[i + 1].Time - kps[i].Time)
					return kps[i].Value:Lerp(kps[i + 1].Value, f)
				end
			end
			return kps[#kps].Value
		end
		return function()
			local now = os.clock()
			local t = now - t0
			local gs = if st.flow then CosmeticTiers.flowSequence(st.flow, base, now) else hot
			local cs = if st.flow then CosmeticTiers.flowSequence(st.flow, base, now, 0.6) else hot
			local band = if tier.band then (t * tier.band) % 1 else nil
			local shimmer = if tier.shimmer then 1 + tier.shimmer * math.sin(t * 9) else 1
			for _, s in segs do
				local x = s.x
				s.glow.Color = seqAt(gs, x)
				s.glow.Transparency = math.clamp(tier.glowT + (1 - tier.glowT) * x * 1.1, 0, 0.97)
				s.core.Color = seqAt(cs, x):Lerp(WHITE, 0.15 * shimmer)
				local ct = 0.05 + 0.9 * x ^ 1.5
				if band then
					ct = math.max(0, ct - 0.5 * math.exp(-((x - band) / 0.09) ^ 2))
				end
				s.core.Transparency = ct
			end
			if #sparks > 0 then
				local cfs = table.create(#sparks)
				for i, s in sparks do
					local life = (t * 0.6 + s.ph) % 1
					local p = rootCf:PointToWorldSpace(Vector3.new(s.side * KT.X + math.sin(t * 3 + i) * 0.3, 0, KT.Z + len * life))
					local sz = 0.24 * math.sin(life * math.pi) + 0.02
					s.p.Size = Vector3.new(sz, sz, sz)
					s.p.Color = seqAt(gs, life):Lerp(WHITE, 0.45)
					s.p.Transparency = 0.1 + 0.6 * life
					cfs[i] = CFrame.new(p.X, g.ground + 0.25 + life * 0.6, p.Z)
				end
				(wm :: any):BulkMoveTo(sparkParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
			if #stars > 0 then
				local cam = g.getCam and g.getCam()
				local eye = if cam then cam.CFrame.Position else nil
				local c1, c2, c3 = CosmeticTiers.rgb(fancy.colors[1]), CosmeticTiers.rgb(fancy.colors[2]), CosmeticTiers.rgb(fancy.colors[3])
				local cfs = table.create(#stars)
				for i, s in stars do
					local cyc = t * (if s.glint then 0.8 else 0.5) + s.ph
					local u = cyc % 1 -- this star's life
					local n = math.floor(cyc) -- each time round a new spot along the ribbon
					local along = (s.seed + n * 0.618) % 1
					local across = (((s.seed * 7.3 + n * 0.377) % 1) - 0.5) * tier.glow * 0.8
					local p = rootCf:PointToWorldSpace(Vector3.new(s.side * KT.X + across, 0, KT.Z + len * along))
					local pos = Vector3.new(p.X, g.ground + 0.2 + u * 0.45, p.Z)
					local show, sz
					if s.glint then
						show = math.sin(u * math.pi) ^ 2 -- one quick flash
						sz = fancy.glint.size * 0.9 * math.sin(u * math.pi) + 0.02
					else
						show = (0.55 + 0.45 * math.cos(u * math.pi * 6)) * math.sin(u * math.pi) -- blinks as it fades
						sz = fancy.twinkle.size * 1.15 * (1 - 0.4 * u) + 0.02
					end
					s.p.Size = Vector3.new(sz, sz, 0.05)
					s.d.Transparency = math.clamp(1 - show, 0, 1)
					s.d.Color3 = if u < 0.35 then c1:Lerp(c2, u / 0.35) else c2:Lerp(c3, (u - 0.35) / 0.65)
					cfs[i] = if eye then CFrame.lookAt(pos, eye) else CFrame.new(pos)
				end
				(wm :: any):BulkMoveTo(starParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
	elseif cat == "BoostColor" then
		-- the jets as they look in the game (user 2026-10-27: "theres no way to make it smokey like it
		-- actually is in game, and then remove the bottom glow", "make the flams and boost more
		-- realistic"): ParticleEmitters and Beams don't draw in a ViewportFrame but Decals do, so the
		-- effects are the game's own textures on cards turned to the camera every frame (moved like the
		-- game's particles). Per FLY nozzle: the afterburner flame out of it (FLAME_TEX, the BOOST core
		-- texture: white-hot at the nozzle, shock diamonds, fading), a white layer in a coloured one
		-- (the user: "red has like the glow coming out of it thats white"), then a stream of smoke puffs
		-- (SMOKE_TEX) falling to the disc, streaked at first, growing, fading and slowing like the
		-- game's Drag, and a cloud rolling out where it lands. A pass set (g.boost) also fires the BOOST
		-- out of the four rear outlets (g.thrusters): the same flame along the outlet and its smoke trail
		-- (user: "for aurora ... add boost to it instead of the ground trail"). Colours: the vapour's
		-- (CarFeelConfig.Fly.Vapor) with the JETS item's tint, as in the game (Ice = its icy look;
		-- a `fire` item = its fire palette's colours); embers from Epic up. No lit pool on the disc
		-- (it read as underglow). (Earlier the same day: solid flame cylinders, cylinder vapour streams.)
		local jt = CosmeticTiers.Jets[lvl]
		local w = jt.width
		local fire = st.fire == true
		-- a fire item's colours, the game's own (Config.FirePalettes since 2026-11-20, as ExhaustFxController burns them)
		local fp = Config.firePalette(item)
		local fireCore, fireHot, fireMain = UIKit.colorOf(fp.core), UIKit.colorOf(fp.hot), UIKit.colorOf(fp.main)
		local tintOf = if fire then fireMain elseif item.default then nil else base
		local function vaporAt(x: number, c: Color3?): Color3
			local v = VAPOR.Hot:Lerp(VAPOR.Cool, x)
			local tint = c or tintOf
			return if tint then v:Lerp(tint, 0.5) else v
		end
		-- the smoke is vivid (user 2026-10-27: "for the smoke the thing is its not vibrant at all. make
		-- it vibrant"): the jet's own saturated colour (Ice's icy blue included), a little lighter by
		-- the flame (a pastel mix with white read grey in the view's light)
		local vividOf = if fire then fireMain else base
		local function smokeAt(x: number, c: Color3?): Color3
			return (c or vividOf):Lerp(WHITE, 0.3 * (1 - x))
		end
		local hotColor = if fire then fireCore else WHITE:Lerp(vaporAt(0), 0.25)
		local function flameColor(c: Color3?): Color3
			return if fire then fireMain else (c or tintOf or VAPOR.Cool)
		end
		local cards: { BasePart } = {}
		local decals: { Decal } = {}
		local function card(tex: string, color: Color3, alpha: number): number
			local p = fxPart(wm)
			p.Transparency = 1
			p.Size = Vector3.new(1, 1, 0.05)
			local d = Instance.new("Decal")
			d.Texture = tex
			d.Face = Enum.NormalId.Front
			d.Color3 = color
			d.Transparency = alpha
			d.Parent = p
			table.insert(cards, p)
			table.insert(decals, d)
			return #cards
		end
		-- a flame: a white-hot layer in a coloured one, both along the jet
		local function flame(): { hot: number, glow: number }
			return { hot = card(FLAME_TEX, hotColor, 0), glow = card(FLAME_TEX, flameColor(nil), 0.08) }
		end
		local function puffs(n: number): { any }
			local list = {}
			for k = 1, n do
				local a = math.random() * math.pi * 2
				list[k] = {
					i = card(SMOKE_TEX, vaporAt(0.3), 1), ph = (k - 1) / n + math.random() * 0.05,
					dx = math.cos(a), dz = math.sin(a), roll = math.random() * math.pi * 2, spin = (math.random() - 0.5) * 1.2,
				}
			end
			return list
		end
		local jets = {}
		for _, n in g.nozzles or {} do
			local embers = {}
			if (jt.embers or (if st.exclusive then 1 else 0)) > 0 then
				for i = 1, 4 do
					local p = fxPart(wm, Enum.PartType.Ball)
					p.Color = if fire then fireHot else vaporAt(0.2):Lerp(WHITE, 0.5)
					embers[i] = { p = p, ph = i / 4 + math.random() * 0.2, dx = math.random() - 0.5, dz = math.random() - 0.5 }
				end
			end
			table.insert(jets, {
				n = n, L = math.max(0.5, n.Y - g.ground), f = flame(),
				stream = puffs(SMOKE_STREAM), cloud = puffs(SMOKE_CLOUD), embers = embers,
			})
		end
		local boosts = {}
		if g.boost then
			for _, tcf in g.thrusters or {} do
				table.insert(boosts, { cf = tcf, f = flame(), trail = puffs(BOOST_SMOKE) })
			end
		end
		local cfs: { CFrame } = table.create(#cards)
		return function()
			local cam = g.getCam and g.getCam()
			if not cam or #cards == 0 then
				return
			end
			local eye = cam.CFrame.Position
			local now = os.clock()
			local t = now - t0
			local c = if st.flow then CosmeticTiers.colorAt(st.flow, base, now) else nil
			-- a card from `from` along `dir` (len long, h high), turned about that line to the camera;
			-- the texture's hot end (its left) at `from`
			local function along(i: number, from: Vector3, dir: Vector3, len: number, h: number)
				local mid = from + dir * (len / 2)
				local toCam = eye - mid
				local nrm = toCam - dir * toCam:Dot(dir)
				nrm = if nrm.Magnitude > 1e-3 then nrm.Unit else dir:Cross(Vector3.yAxis)
				cards[i].Size = Vector3.new(len, h, 0.05)
				cfs[i] = CFrame.fromMatrix(mid, -dir, nrm:Cross(dir))
			end
			local function facing(i: number, pos: Vector3, sx: number, sy: number, roll: number)
				cards[i].Size = Vector3.new(sx, sy, 0.05)
				cfs[i] = CFrame.lookAt(pos, eye, Vector3.yAxis) * CFrame.Angles(0, 0, roll)
			end
			local function burn(f: any, from: Vector3, dir: Vector3, len: number, width: number, fl: number)
				-- (the texture's flame fills about a third of its height)
				along(f.hot, from, dir, len * 0.62 * fl, 1.7 * width * fl)
				along(f.glow, from, dir, len * fl, 2.8 * width * fl)
				if c and not fire then
					decals[f.glow].Color3 = c
				end
			end
			local DOWN = -Vector3.yAxis
			for i, j in jets do
				local fl = 0.9 + 0.12 * jt.flicker * math.noise(t * 9, i * 1.7)
				local L = j.L
				burn(j.f, j.n, DOWN, math.min(L * 0.9, 3.6), w, fl)
				-- the stream: life u 0..1 from under the flame's hot part to the disc
				for _, s in j.stream do
					local u = (t * SMOKE_RATE + s.ph) % 1
					local y = math.min(L * 0.25, 1) + (L - math.min(L * 0.25, 1)) * (1 - (1 - u) ^ 1.7)
					local spread = u * w * 0.35
					local wd = (0.6 + 1.3 * u) * w
					facing(s.i, j.n + Vector3.new(s.dx * spread, -y, s.dz * spread), wd, wd * (1.8 - 0.8 * u), s.roll * 0.1)
					local dcl = decals[s.i]
					dcl.Transparency = math.clamp(0.05 + 0.72 * u ^ 1.2 + math.max(0, 0.08 - u) * 6, 0, 1)
					dcl.Color3 = smokeAt(u, c)
				end
				-- the cloud where it lands: rolling outward over the disc, rising a little, fading
				for _, s in j.cloud do
					local u = (t * SMOKE_CLOUD_RATE + s.ph) % 1
					local r = (0.3 + 2.4 * (1 - (1 - u) ^ 2)) * w
					local sz = (1.1 + 2.2 * u) * w
					facing(s.i, Vector3.new(j.n.X + s.dx * r, g.ground + 0.35 + 0.6 * u, j.n.Z + s.dz * r), sz, sz, s.roll + u * s.spin)
					local dcl = decals[s.i]
					dcl.Transparency = math.clamp(0.3 + 0.7 * u ^ 1.2 + math.max(0, 0.1 - u) * 5, 0, 1)
					dcl.Color3 = smokeAt(0.5 + 0.5 * u, c)
				end
				for _, e in j.embers do
					local life = (t * 1.6 + e.ph) % 1
					local sz = 0.2 * (1 - life) + 0.03
					e.p.Size = Vector3.new(sz, sz, sz)
					e.p.CFrame = CFrame.new(j.n + Vector3.new(e.dx * life * 1.4, -L * life, e.dz * life * 1.4))
					e.p.Transparency = 0.1 + 0.7 * life
					if c then
						e.p.Color = CosmeticTiers.colorAt(st.flow, base, now - life):Lerp(WHITE, 0.4)
					end
				end
			end
			-- BOOST out of the back: the game's afterburner and its smoke trail, straight back along the
			-- car like the game's (the outlets' axis leans down with the tail face; user 2026-10-27:
			-- "make engine straight not pointed down")
			for i, b in boosts do
				local fl = 0.9 + 0.12 * jt.flicker * math.noise(t * 11, i * 2.3 + 7)
				local ax = b.cf.XVector
				local dir = if math.abs(ax.Y) < 0.9 then Vector3.new(ax.X, 0, ax.Z).Unit else ax
				burn(b.f, b.cf.Position, dir, 4.2, w * 0.75, fl)
				for _, s in b.trail do
					-- from inside the flame's end straight back along the outlet (user: "make boost more
					-- straight in display too"), so the smoke grows out of it (no gap), no drift
					local u = (t * BOOST_SMOKE_RATE + s.ph) % 1
					local d = 2.6 + 7.5 * (1 - (1 - u) ^ 1.8)
					local sz = (0.55 + 1.2 * u) * w * 0.8
					facing(s.i, b.cf.Position + dir * d, sz, sz, s.roll + u * s.spin)
					local dcl = decals[s.i]
					dcl.Transparency = math.clamp(0.2 + 0.75 * u ^ 1.1 + math.max(0, 0.1 - u) * 5, 0, 1)
					dcl.Color3 = smokeAt(0.3 + 0.7 * u, c)
				end
			end
			(wm :: any):BulkMoveTo(cards, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	return nil
end
ItemVisual.debugFx3d = fx3d -- (Studio checks, 2026-11-07: one effect alone in a WorldModel)

-- Door whoosh / thud for the showcase's Gull-Wing loop (user 2026-10-24: "make the fly doors have a
-- sound too when they open and close"): a ViewportFrame plays no sounds, so two quiet 2D sounds in
-- SoundService (SettingsController puts them on the SFX volume) fire on the loop's open / close.
-- Visuals' own door sounds (ids, speed) at about 60 % of their volume.
local doorSounds: { [string]: Sound } = {}
local function doorSound(which: string)
	local s = doorSounds[which]
	if not s then
		s = Instance.new("Sound")
		s.Name = "ShowcaseDoor" .. which
		if which == "Open" then
			s.SoundId, s.Volume, s.PlaybackSpeed = "rbxassetid://9116495722", 0.2, 1.45
		else
			s.SoundId, s.Volume, s.PlaybackSpeed = "rbxassetid://9113205539", 0.45, 1
		end
		s.Parent = game:GetService("SoundService")
		doorSounds[which] = s
	end
	s.TimePosition = 0
	s:Play()
end

-- Engine sound in the shop (user 2026-10-24: "play engine sounds in garage"; every engine again since
-- 2026-10-31, Config.engineSoundInShop): ONE rev when an engine card is clicked
-- (Garage "engineRev" -> PanelHost -> ItemVisual.revEngine), as 2D sound (Shared/ShowcaseEngine, shared
-- with the garage turntable's Showroom); nothing on hover, opening a tab or equipping (2026-10-31, user:
-- "fix it when i hover a engine it plays the sound when i move. Play the sound just once when clicking on
-- card not equipping it when selected in game"). Until then a shown Hyper / Aurora idled quietly for as
-- long as its view was on screen and revved again each time the view came back.
local revPlayer: any = nil
local revConn: RBXScriptConnection? = nil
function ItemVisual.revEngine(engine: string)
	if revPlayer == nil then
		local ok, m = pcall(function()
			return require(UIKit.Shared:WaitForChild("ShowcaseEngine"))
		end)
		revPlayer = if ok then m.new(game:GetService("SoundService"), "ShowcaseEngine") else false
	end
	if not revPlayer then
		return
	end
	revPlayer:rev(engine)
	if not revConn then
		revConn = RunService.RenderStepped:Connect(function(dt)
			if not revPlayer:step(dt) and revConn then
				revConn:Disconnect()
				revConn = nil
			end
		end)
	end
end

-- one live view per host frame: a new one replaces (and stops) the last, so a door loop or an
-- engine owner never outlives a pick, a tab change or the shop closing
local liveByHost: { [Instance]: any } = {} -- strong keys (weak Instance keys drop live entries); cleared on destroy

-- The item the player actually PICKED in the shop / garage menu (Garage:pick -> "preview"), set
-- by PanelHost (HUD shop) and MenuController (lobby garage); nil after a tab change or when the
-- shop closes. Door loops run only for it, read live every frame (user 2026-10-24: "butterfly
-- doors need to go up when selected in menu -> not constantly when not in menu and equipped",
-- "it should also stop when you click away in shop"); the equipped item a tab opens on is not picked.
local picked: { cat: string, id: string }? = nil
function ItemVisual.setPicked(cat: string?, id: string?)
	picked = if cat and id then { cat = cat, id = id } else nil
end
local function isPicked(cat: string?, id: string?): boolean
	return picked ~= nil and picked.cat == cat and picked.id == id
end

local function onScreen(box: GuiObject): boolean
	if not box.Parent or box.AbsoluteSize.X < 2 then
		return false
	end
	local lc = box:FindFirstAncestorWhichIsA("LayerCollector")
	if lc and not lc.Enabled then
		return false
	end
	local p: Instance? = box
	while p and p:IsA("GuiObject") do
		if not (p :: GuiObject).Visible then
			return false
		end
		p = p.Parent
	end
	return true
end

function ItemVisual.show(box: GuiObject, spec: any): any
	local cat, item = spec.cat, spec.item
	local whole = spec.whole == true
	if not item and not whole and not spec.vip then
		return nil
	end
	-- a new view on the same host replaces the last one (its door loop and engine owner stop)
	local host = box.Parent
	local prior = host and liveByHost[host]
	if prior and prior.destroy then
		prior.destroy()
	end
	local equipped = table.clone(type(spec.equipped) == "table" and spec.equipped or {})
	if item and cat then
		equipped[cat] = item.id
	end
	local attrs = Config.lookAttributes(equipped)
	-- which light effects to draw in 3D: the item's own slot, or (spec.set) every effect slot the
	-- set's look fills (the Aurora pass: glow pool + jets and their BOOST, the car hovering LIFT_SET)
	local fxList: { { cat: string, item: any } } = {}
	if spec.set then
		for _, slot in FX_SLOTS do
			local it = equipped[slot] and Config.findCosmetic(slot, equipped[slot])
			if it and not it.default and it.id ~= "None" then
				table.insert(fxList, { cat = slot, item = it })
			end
		end
	elseif cat == "Underglow" or cat == "Trail" or cat == "BoostColor" then
		table.insert(fxList, { cat = cat, item = item })
	end
	local fxHas: { [string]: boolean } = {}
	for _, e in fxList do
		fxHas[e.cat] = true
	end
	local lifted = fxHas.BoostColor == true
	local lift = if spec.set then LIFT_SET else LIFT
	local handle: any = { conns = {} }
	local overlays: { () -> () } = {}
	local cam: Camera, vp: ViewportFrame
	local center: CFrame
	local rel: CFrame
	local spin: string = "sway"
	local driftCar: Model? = nil -- galaxy paints drift on the preview car (Visuals.driftGalaxy)
	local swayAmt = 0.4
	-- a Doors item (Butterfly or Gull-Wing) loops its doors while it is the picked item (user
	-- 2026-10-24: "gull wing show what hte gull wing animation looks like in the display looped",
	-- then "butterfly doors need to go up when selected in menu"): the detail view and the showcase
	-- car; not picked, the detail view holds them open and the showcase car shut
	local vip: any = nil -- the plate close-up state (VIP pass)
	local keyLight = false -- light from the camera's side (KEY_LIGHT): the light-effect views
	local doors: any = nil
	local doorStyle: string? = if cat == "Doors" and item ~= nil and doorRigs[item.id] then item.id else nil

	local kind = if whole then nil elseif cat == "Rims" then "Rims" elseif cat == "Doors" then "Doors" elseif cat == "Wing" and item.shape then "Wing"
		elseif cat == "Glider" then "Glider" else nil -- (V5 2026-11-28)
	if kind then
		local pattrs = if kind == "Rims" then { Rims = item.id }
			elseif kind == "Doors" then { DoorStyle = item.id, Loop = doorStyle ~= nil }
			elseif kind == "Glider" then { Glider = item.id, Holder = true } -- (G6 2026-11-28: the player's copy under it)
			else { WingFinish = item.id, Paint = equipped.Paint }
		local p = ItemPreview.attach(box, kind, pattrs)
		if not p then
			return nil
		end
		doors = p.doors
		vp = p.viewport
		cam = vp.CurrentCamera :: Camera
		center = p.center
		spin = if kind == "Rims" then "axle" else "sway"
		swayAmt = KIND_SWAY[kind] or 0.4
		if kind == "Glider" then
			keyLight = true -- G6 2026-11-28: lit from the camera's side as it sways
		end
	elseif whole and cat == "Glider" then
		-- G6 2026-11-28: the in-game shop's turntable for a glider: the player's copy hanging under it on the disc, NO car (the
		-- car's branch below is not run). One static model; only the camera turns, lit from its side (keyLight). No item
		-- picked yet: the tab's first glider
		local first = (Config.Cosmetics.Glider or {})[1]
		local gid = if item then item.id elseif first then first.id else nil
		local g: Model?, gi: any = nil, nil
		if type(gid) == "string" then
			-- (a driver in the in-world shop sits in the car: the copy is fetched once in the background; when it lands and this
			-- view is still the one shown, it is drawn again, now with the copy)
			g, gi = holdModel(gid, function()
				if box.Parent and vp and vp.Parent and host and liveByHost[host] == handle then
					local hit = box:FindFirstChild("SpinHit")
					if hit then
						hit:Destroy()
					end
					vp:Destroy()
					ItemVisual.show(box, spec)
				end
			end)
		end
		if not g then
			return nil
		end
		local view = SHOWCASE
		vp = gui("ViewportFrame", {
			Name = "Preview", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2,
			Ambient = Color3.fromRGB(185, 188, 196), LightColor = Color3.fromRGB(255, 252, 246), LightDirection = Vector3.new(-0.6, -1, -0.5),
		}, box)
		local wm = gui("WorldModel", {}, vp)
		g.Parent = wm
		spin = "turntable"
		keyLight = true
		-- the disc HOLD_CLEAR under the copy's lowest point (with no copy: under where a standard body's feet would hang)
		local lo = if gi and gi.holder then gi.minY else math.min(if gi then gi.minY else 0, -HOLD_FEET)
		local hi = if gi then gi.maxY else 12
		local base = lo - HOLD_CLEAR
		local disc = Instance.new("Part")
		disc.Name = "Turntable"
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored, disc.CanCollide = true, false
		disc.CanQuery, disc.CanTouch, disc.CastShadow = false, false, false
		disc.Material = Enum.Material.SmoothPlastic
		disc.Color = Color3.fromRGB(22, 26, 34)
		disc.Size = Vector3.new(0.25, HOLD_DISC, HOLD_DISC)
		disc.CFrame = CFrame.new(0, base - 0.14, 0) * CFrame.Angles(0, 0, math.rad(90))
		disc.Parent = wm
		local rim = disc:Clone()
		rim.Name = "TurntableRim"
		rim.Color = Color3.fromRGB(120, 200, 225)
		rim.Size = Vector3.new(0.2, HOLD_DISC + 0.5, HOLD_DISC + 0.5)
		rim.CFrame = disc.CFrame * CFrame.new(-0.04, 0, 0)
		rim.Parent = wm
		-- framed at every angle of the turn: a ring of points round the model's box at its top and its bottom, and the disc
		local gcf, gsize = g:GetBoundingBox()
		local gr = math.sqrt((gsize.X / 2) ^ 2 + (gsize.Z / 2) ^ 2)
		local pts = {}
		for i = 0, 15 do
			local a = i / 16 * math.pi * 2
			local x, z = gcf.Position.X + math.cos(a) * gr, gcf.Position.Z + math.sin(a) * gr
			table.insert(pts, Vector3.new(x, hi, z))
			table.insert(pts, Vector3.new(x, lo, z))
			table.insert(pts, Vector3.new(math.cos(a) * HOLD_DISC / 2, base - 0.3, math.sin(a) * HOLD_DISC / 2))
		end
		local c = boxOf(pts)
		center = CFrame.new(c)
		cam = gui("Camera", { FieldOfView = FOV }, vp)
		local aspect = spec.aspect or 1.6
		local dist = fitDist(pts, c, view.dir, aspect, FOV, view.fill)
		cam.CFrame = CFrame.lookAt(c + view.dir.Unit * dist, c)
		vp.CurrentCamera = cam
	else
		-- the cabin from higher up on the turntable (user: "cabin view in garage is messed up its
		-- blocked": at the showcase's usual height the roof and glass hid the seats)
		local view = if whole then (if cat == "Interior" then SHOWCASE_CABIN else SHOWCASE)
			elseif spec.vip and not cat then SHOWCASE
			-- (a pass set on the left card keeps its item's own centred view, user 2026-10-25: "dont make
			-- aurora on left side left side make it centered were it was before"; VIEWS.Set is unused)
			else VIEWS[cat]
		if not view then
			return nil
		end
		local car = dressedCar(cat or "Showcase", attrs, lifted)
		if not car then
			return nil
		end
		if equipped.Paint and (Config.findCosmetic("Paint", equipped.Paint) or {}).galaxy then
			driftCar = car
		end
		swayAmt = view.sway or 0
		if whole then
			spin = "turntable"
		end
		vp = gui("ViewportFrame", {
			Name = "Preview", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2,
			Ambient = Color3.fromRGB(185, 188, 196), LightColor = Color3.fromRGB(255, 252, 246), LightDirection = Vector3.new(-0.6, -1, -0.5),
		}, box)
		local wm = gui("WorldModel", {}, vp)
		car.Parent = wm
		if whole and cat == "Interior" then
			-- see-through glass from above, so the seats and dash read on the turning car
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") and (d.Material == Enum.Material.Glass or string.find(d.Name, "Glass")) then
					d.Material = Enum.Material.SmoothPlastic
					d.Transparency = math.max(d.Transparency, 0.88)
				end
			end
		end
		if whole and doorStyle then
			local DL = doorLoop()
			local rig = doorRigs[doorStyle][carKey(attrs)]
			doors = DL and rig and DL.bind(rig, car) or nil
		end
		-- the VIP plate close-up (spec.vip, or the showcase while VIP is selected)
		if spec.vip or whole then
			local plate = car:FindFirstChild("LicensePlate", true)
			if plate and plate:IsA("BasePart") then
				vip = { plate = plate, k = 0, color = plate.Color, refl = plate.Reflectance, gold = false }
			end
		end
		local root = car.PrimaryPart or car:FindFirstChild("ChassisRoot") or car:FindFirstChildWhichIsA("BasePart")
		if lifted then
			car:PivotTo(car:GetPivot() + Vector3.new(0, lift, 0))
		end
		-- frame on the parts you can see (hidden helpers, stowed pieces and light holders would
		-- otherwise make the car small in its box)
		local vis = {}
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.95 and d.Size.Magnitude < 40 then
				for _, q in corners(d.CFrame, d.Size) do
					table.insert(vis, q)
				end
			end
		end
		local bcf, bsize
		if #vis > 0 then
			local vc, vs = boxOf(vis)
			bcf, bsize = CFrame.new(vc), vs
		else
			bcf, bsize = car:GetBoundingBox()
		end
		-- frame on the real silhouette (every visible part corner), not the box round it
		local pts = if #vis > 0 then table.clone(vis) else corners(bcf, bsize)
		local ground: number? = nil -- the turntable's top (whole views)
		local trailLen = bsize.Z * 0.5
		-- GLOW / TRAIL / JETS look the same on the left detail card as on the shop showcase (user
		-- 2026-10-24: "the left side display hud doesnt match either for trail"): the same platform
		-- disc and 3D effects (fx3d), only the camera differs (the card's own angle and sway)
		local stage3d = whole or #fxList > 0
		keyLight = #fxList > 0
		if stage3d then
			-- a dark disc under the car (the garage turntable, UI version); framing points on a
			-- circle round it so the car fits at every angle of the turn. The JETS car hovers LIFT
			-- over it so its jets reach down to the disc.
			local r = math.sqrt((bsize.X / 2) ^ 2 + (bsize.Z / 2) ^ 2) * 1.04
			local base = bcf.Position.Y - bsize.Y / 2 - (if lifted then lift else 0)
			ground = base - 0.015
			local disc = Instance.new("Part")
			disc.Name = "Turntable"
			disc.Shape = Enum.PartType.Cylinder
			disc.Anchored, disc.CanCollide = true, false
			disc.Material = Enum.Material.SmoothPlastic
			disc.Color = Color3.fromRGB(22, 26, 34)
			disc.Size = Vector3.new(0.25, r * 2, r * 2)
			disc.CFrame = CFrame.new(bcf.Position.X, base - 0.14, bcf.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
			disc.Parent = wm
			local rim = disc:Clone()
			rim.Name = "TurntableRim"
			rim.Color = Color3.fromRGB(120, 200, 225)
			rim.Size = Vector3.new(0.2, r * 2 + 0.5, r * 2 + 0.5)
			rim.CFrame = disc.CFrame * CFrame.new(-0.04, 0, 0)
			rim.Parent = wm
			if whole then
				pts = {}
				-- the trail runs back past the disc: frame its end too; not for a pass set (ROADSTER
				-- AURORA: framed on the car and its disc, its ribbons may run out of the view; user
				-- 2026-10-27: "get closer to roadster aurora so its bigger and takes up more space")
				local rf = if fxHas.Trail and not spec.set then math.max(r, bsize.Z / 2 + trailLen) else r
				for i = 0, 15 do
					local a = i / 16 * math.pi * 2
					local x, z = bcf.Position.X + math.cos(a) * rf, bcf.Position.Z + math.sin(a) * rf
					table.insert(pts, Vector3.new(x, base - 0.3, z))
					table.insert(pts, Vector3.new(x, bcf.Position.Y + bsize.Y * 0.3, z))
				end
			else
				-- the detail card (small, fixed angle): framed on the car and what the effect adds (the
				-- ribbons' ends behind it, the jets' platform under it), the disc may run off the edges
				local cx0, cz0 = bcf.Position.X, bcf.Position.Z
				if fxHas.Trail then
					for _, sx in { -1, 1 } do
						table.insert(pts, Vector3.new(cx0 + sx * bsize.X * 0.4, base + bsize.Y * 0.4, cz0 + bsize.Z / 2 + trailLen))
					end
				end
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						table.insert(pts, Vector3.new(cx0 + sx * bsize.X * 0.5, base, cz0 + sz * bsize.Z * 0.5))
					end
				end
			end
		end
		-- (G6 2026-11-28: the glider over the car that stood here is gone: a whole glider view is the branch above)
		local bottom = bcf.Position.Y - bsize.Y / 2
		local cx, cz = bcf.Position.X, bcf.Position.Z
		local zMax = cz + bsize.Z / 2
		local xHalf = bsize.X / 2
		if stage3d and #fxList > 0 then
			-- 3D effects on the turntable (fx3d): placed in the world, hidden by the body like the
			-- real thing, never over it; a set draws each of its effects (glow, jets with their BOOST)
			local nozzles = {}
			if fxHas.BoostColor and Visuals.nozzleOffsets and root then
				local offs = Visuals.nozzleOffsets(masters[carKey(attrs)])
				for _, off in offs or {} do
					table.insert(nozzles, ((root :: BasePart).CFrame * off).Position)
				end
			end
			-- a set's BOOST outlets in the diffuser (Visuals: Attachments Thruster1..4, +X out the back)
			local thrusters = {}
			if fxHas.BoostColor and spec.set then
				for _, d in car:GetDescendants() do
					if d:IsA("Attachment") and string.match(d.Name, "^Thruster%d$") then
						table.insert(thrusters, d.WorldCFrame)
					end
				end
			end
			for _, e in fxList do
				local step = fx3d(wm, e.cat, e.item, {
					ground = ground or (bottom - 0.015), cx = cx, cz = cz, xHalf = xHalf, zMax = zMax, zLen = bsize.Z,
					bottom = bottom, nozzles = nozzles, trailLen = trailLen,
					boost = spec.set == true, thrusters = thrusters, body = attrs.Body, -- (body: its kit, CosmeticTiers.kitFor)
					root = if root then (root :: BasePart).CFrame else nil, -- the car's root (Kit positions)
					getCam = function()
						return cam
					end,
				})
				if step then
					table.insert(overlays, step)
				end
			end
		end
		local c, size = boxOf(pts)
		center = CFrame.new(c)
		cam = gui("Camera", { FieldOfView = FOV }, vp)
		local aspect = spec.aspect or 1.6
		-- fill: how much of the view the framed points take (smaller = more room for the sway); a pass
		-- set on the showcase sits closer still (SET_FILL)
		local dist = fitDist(pts, c, view.dir, aspect, FOV, if whole and spec.set then SET_FILL else view.fill)
		cam.CFrame = CFrame.lookAt(c + view.dir.Unit * dist, c)
		vp.CurrentCamera = cam
		-- a paint's own stars (Shared/PaintStars: Career Gold's), as images over the view on the car's paint
		local starLook = PaintStars.of(Config.findCosmetic("Paint", attrs.Paint))
		local starStep = if starLook then PaintStars.overlay(box, vp, car, starLook, attrs.Body) else nil
		if starStep then
			table.insert(overlays, starStep)
		end
	end

	rel = center:Inverse() * cam.CFrame
	local t0 = os.clock()
	local last = -math.huge
	-- turntable state: angle, flick velocity, last interaction, gamepad stick
	local spinState = { angle = 0, vel = 0, touched = -math.huge, prev = os.clock(), stick = 0 }
	if spin == "turntable" then
		local hit = gui("TextButton", {
			Name = "SpinHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = true,
			Size = UDim2.fromScale(1, 1), ZIndex = 6,
		}, box)
		local dragInput: InputObject? = nil
		local lastX, moved, lastT = 0, 0, 0
		table.insert(handle.conns, hit.InputBegan:Connect(function(input: InputObject)
			local ty = input.UserInputType
			if ty ~= Enum.UserInputType.Touch and ty ~= Enum.UserInputType.MouseButton1 then
				return
			end
			dragInput, lastX, moved, lastT = input, input.Position.X, 0, os.clock()
			spinState.vel = 0
			spinState.touched = os.clock()
		end))
		table.insert(handle.conns, UserInputService.InputChanged:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.Thumbstick2 then
				local x = input.Position.X
				spinState.stick = if math.abs(x) < 0.15 then 0 else x
				return
			end
			if not dragInput then
				return
			end
			local same = input == dragInput
				or (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
			if not same then
				return
			end
			local now = os.clock()
			local dx = input.Position.X - lastX
			lastX = input.Position.X
			moved += math.abs(dx)
			local da = dx * DRAG
			spinState.angle -= da
			local dt = math.max(1 / 240, now - lastT)
			lastT = now
			spinState.vel = spinState.vel * 0.5 + (-da / dt) * 0.5 -- the flick when released
			spinState.touched = now
		end))
		table.insert(handle.conns, UserInputService.InputEnded:Connect(function(input: InputObject)
			if not dragInput then
				return
			end
			if input == dragInput or (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1) then
				if moved < 6 then
					spinState.vel = NUDGE -- a tap: a short spin
				elseif os.clock() - lastT > 0.08 then
					spinState.vel = 0 -- held still before letting go: no flick
				end
				spinState.vel = math.clamp(spinState.vel, -8, 8)
				spinState.touched = os.clock()
				dragInput = nil
			end
		end))
		handle.spinState = spinState
	end
	local function frame()
		local t = os.clock() - t0
		if spin == "axle" then
			cam.CFrame = center * CFrame.fromAxisAngle(Vector3.xAxis, t * RIM_SPIN) * rel
		elseif spin == "turntable" then
			local now = os.clock()
			local dt = math.min(0.1, now - spinState.prev)
			spinState.prev = now
			local hitBox = box:FindFirstChild("SpinHit")
			if spinState.stick ~= 0 and hitBox and GuiService.SelectedObject == hitBox then
				spinState.angle += spinState.stick * STICK * dt
				spinState.touched = now
			end
			spinState.angle += spinState.vel * dt
			spinState.vel *= math.exp(-FLICK_DECAY * dt)
			local idle = now - spinState.touched
			local auto = math.clamp(idle - IDLE, 0, 1) -- eases back in after IDLE s
			spinState.angle += TURN * auto * dt
			cam.CFrame = center * CFrame.Angles(0, spinState.angle, 0) * rel
		else
			cam.CFrame = center * CFrame.Angles(0, math.sin(t * 0.55) * swayAmt, 0) * rel
		end
		if keyLight then
			-- the light comes from behind the camera, up and to its right (a studio key light that
			-- turns with the turntable), so the camera-facing smoke and flame cards get the full light
			-- and show their colours (user 2026-10-27: "make jets way more vibrant in shop display");
			-- under the fixed light they were often lit from behind (ambient only: grey)
			local ld = cam.CFrame:VectorToWorldSpace(KEY_LIGHT)
			if ld ~= vp.LightDirection then
				vp.LightDirection = ld
			end
		end
		if vip then
			-- ease toward / away from the plate close-up
			local now = os.clock()
			local dt = math.min(0.1, now - (vip.prev or now))
			vip.prev = now
			local want = spec.vip == true or (whole and vipSelected())
			vip.k = math.clamp(vip.k + (if want then dt else -dt) / VIP_TIME, 0, 1)
			local s = vip.k * vip.k * (3 - 2 * vip.k)
			local plate = vip.plate :: BasePart
			if s > 0 then
				if not vip.cam then
					-- square on to the plate's face (+X, away from the car) with the plate's own up as the
					-- view's up, so the plate and its recess read straight behind the flat 2D plate (user
					-- 2026-10-27: "the gold plate needs to look better, the model behind it is crooked": the
					-- old view from a touch above and the side tilted them), close enough that the plate
					-- fills VIP_FILL of the width or VIP_TALL of the height
					local p = plate.Position
					local n = plate.CFrame.RightVector
					vip.sx = 1
					if n:Dot(p - center.Position) < 0 then
						n, vip.sx = -n, -1
					end
					vip.n = n
					local up = plate.CFrame.UpVector
					if up.Y < 0 then
						up = -up
					end
					local a = box.AbsoluteSize
					local aspect = if a.Y > 0 then a.X / a.Y else (spec.aspect or 1.6)
					local tv = math.tan(math.rad(cam.FieldOfView / 2))
					local d = math.max(plate.Size.Z / VIP_FILL / (2 * tv * aspect), plate.Size.Y / VIP_TALL / (2 * tv))
					vip.cam = CFrame.lookAt(p + n * d, p, up)
				end
				cam.CFrame = cam.CFrame:Lerp(vip.cam, s)
			end
			local gold = vip.k > 0
			if gold ~= vip.gold then
				vip.gold = gold
				plate.Color = if gold then VIP_GOLD else vip.color
				plate.Reflectance = if gold then 0.25 else vip.refl
			end
			-- the 2D plate face over the part, fading in as the camera arrives
			local o = vip.overlay
			if s > 0.35 and vip.n and (cam.CFrame.Position - plate.Position):Dot(vip.n) > 0 then
				o = o or vipOverlay(box)
				vip.overlay = o
				local h = plate.Size / 2
				local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
				local sx = vip.sx
				for _, c in { Vector3.new(sx, 1, 1), Vector3.new(sx, 1, -1), Vector3.new(sx, -1, 1), Vector3.new(sx, -1, -1) } do
					local q = project(cam, vp, plate.CFrame:PointToWorldSpace(h * c))
					if q then
						lo, hi = lo:Min(q), hi:Max(q)
					end
				end
				if lo.X < hi.X then
					-- in scale (the viewport fills the box): offsets computed from AbsoluteSize (screen px)
					-- are shrunk again by the shop's UIScale, which put the plate up and left of the part
					-- (user 2026-10-27: "vip place display not correct in shop display")
					o.frame.Visible = true
					o.frame.Position = UDim2.fromScale((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2)
					o.frame.Size = UDim2.fromScale(hi.X - lo.X, hi.Y - lo.Y)
					o.frame.GroupTransparency = 1 - math.clamp((s - 0.35) / 0.45, 0, 1)
					-- the shine: a bright band sweeping across, then a pause
					local u = (now * 0.5) % 1
					o.sweep.Offset = Vector2.new(-1.1 + u * 2.6, 0)
				else
					o.frame.Visible = false
				end
			elseif o then
				o.frame.Visible = false
			end
		end
		for _, o in overlays do
			o()
		end
		if driftCar and Visuals and Visuals.driftGalaxy then
			pcall(Visuals.driftGalaxy, driftCar)
		end
		local DL = if doors then doorLoop() else nil
		if doors and DL and onScreen(box) then
			-- the loop's own clock runs only while this item is the picked one; unpicked mid-cycle it
			-- finishes the cycle (doors shut) and stops at the shut pause
			local now = os.clock()
			local ddt = math.min(0.1, now - (handle.doorPrev or now))
			handle.doorPrev = now
			local period = DL.Period or 2.9
			local lt = handle.doorT or 0
			local on = isPicked(cat, item and item.id)
			if on or (lt > 0 and lt % period >= (DL.Shut or 0.8)) then
				lt += ddt
				handle.doorT = lt
			end
			-- moves parts only while the doors swing (one BulkMoveTo), nothing while they hold
			if not whole and not on and lt == 0 then
				doors.pose(1) -- the detail view of an item that is only shown (not picked): doors open, still
			else
				doors.pose(DL.curve(lt))
			end
			-- the showcase's door sounds on the loop's open (0.8 s in) and close (2.4 s in)
			if whole then
				local u = lt % period
				local pu = handle.doorU or u
				local function crossed(at: number): boolean
					return (pu < at and u >= at) or (u < pu and (pu < at or u >= at))
				end
				if crossed(0.8) then
					doorSound("Open")
				elseif crossed(2.4) then
					doorSound("Close")
				end
				handle.doorU = u
			end
		end
	end
	frame()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not box.Parent or not vp.Parent then
			conn:Disconnect()
			return
		end
		local now = os.clock()
		-- every frame on phones too (user: "galaxy and the skin animation needs to be more smooth"):
		-- only the camera and the galaxy textures move, nothing is re-posed; ItemVisual.throttle = true
		-- brings back the old 20 Hz phone step (A/B timing)
		if spec.lite and ItemVisual.throttle and now - last < 0.05 then
			return
		end
		last = now
		frame()
	end)
	table.insert(handle.conns, conn)
	-- overlays need the box's real size
	table.insert(handle.conns, box:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, o in overlays do
			o()
		end
	end))
	function handle.destroy()
		for _, c in handle.conns do
			c:Disconnect()
		end
		handle.conns = {}
		if host and liveByHost[host] == handle then
			liveByHost[host] = nil
		end
	end
	box.Destroying:Connect(handle.destroy)
	if host then
		liveByHost[host] = handle
	end
	-- (no engine sound from a view since 2026-10-31: a click on an engine card revs it once, revEngine)
	return handle
end

return ItemVisual
