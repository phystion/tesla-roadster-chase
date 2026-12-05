-- build/tools/police_model.lua: prepares the AI police car visual (2026-10-21, user: "didnt need
-- to make a model just use "9462704594" for poliece just make sure scripts arent harmful").
-- Source: ServerStorage.PoliceModel_Vetted.T488 ("Police Car." by davidiscoooooolll, 2022;
-- vetted and stripped by the main session: 114 scripts, 8 RemoteEvents, seats and values
-- removed). Kept there as the stripped source copy. This builds the game copy:
--   ReplicatedStorage.RoadsterAssets.PoliceCar (Model, PrimaryPart "ChassisRoot")
--   * re-checked: no LuaSourceContainer, RemoteEvent/Function, Seat, ValueBase, PackageLink
--   * scaled to the police physics body (CarPhysics chassis 7 x 14.6): 19 -> 15.5 long
--   * ChassisRoot: invisible, anchored, at the ground centre, facing -Z (Visuals convention);
--     every other part unanchored, Massless, non-colliding, non-queryable, welded to it
--   * wheels: each Wheels.<FL|FR|RL|RR> hub is welded to the root by a Weld named "Wheel"
--     (attributes Corner, Radius) that the client turns (roll + steer); the tyre/rim meshes
--     are welded to their hub
--   * no Neon (user: "remove the remaining neon everywhere"): every Neon part becomes
--     SmoothPlastic in its own colour; lightbar lenses get attribute Lens = "Red" | "Blue" |
--     "Amber" | "White" (+ BaseColor) for the client's flash; every SpotLight/SurfaceLight/
--     PointLight, Sound and constraint is removed and two PointLights are added ("RedLight",
--     "BlueLight", disabled)
--   * no studs: every face Smooth; small parts cast no shadow
--   * our own livery (user 2026-10-21: "replace 'City of Clifton' and the flag with our own
--     made-up city name, no real places"): the source's livery texture (5790893342: stripe,
--     POLICE, crest, US flag, "CITY OF CLIFTON", "CLIFTON POLICE", unit 2001) is cleared from
--     the "Armor" overlay meshes, and stud-sized SurfaceGuis on invisible panels add ours:
--     sides = navy / blue stripe, gold star crest at the front end, "POLICE", "EMBER BAY";
--     rear = "EMBER BAY POLICE" plate; both licence plates (a New Jersey image) become
--     "EB 214" Ember Bay plates. City name: EMBER BAY (fictional; web-checked
--     2026-10-21, no real town or police department of that name). Lit enough for night
--     (LightInfluence 0.35, Brightness 1.4, under the bloom threshold), no Neon, no upload.
-- Run in Edit mode (execute_luau loadstring); re-running replaces the game copy.

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")

local LENGTH = 15.5 -- the AI police physics body is 14.6 long; old cruiser visual was 15.5

local src = SS:FindFirstChild("PoliceModel_Vetted")
src = src and src:FindFirstChild("T488")
assert(src, "ServerStorage.PoliceModel_Vetted.T488 missing")

-- safety: nothing that can run or talk
local bad = {}
for _, d in src:GetDescendants() do
	if d:IsA("LuaSourceContainer") or d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent")
		or d:IsA("BindableFunction") or d:IsA("Seat") or d:IsA("VehicleSeat") or d:IsA("ValueBase") or d:IsA("PackageLink") then
		table.insert(bad, d.ClassName .. " " .. d:GetFullName())
	end
end
assert(#bad == 0, "unsafe content in the source: " .. table.concat(bad, ", "))

local folder = RS:FindFirstChild("RoadsterAssets")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "RoadsterAssets"
	folder.Parent = RS
end
local old = folder:FindFirstChild("PoliceCar")
if old then
	old:Destroy()
end

local m = src:Clone()
m.Name = "PoliceCar"
-- strip lights, sounds, constraints (the lightbar flash and siren are ours)
for _, d in m:GetDescendants() do
	if d:IsA("Light") or d:IsA("Sound") or d:IsA("Constraint") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
		d:Destroy()
	end
end

-- frame: ground centre, facing -Z (the model already faces -Z with its wheels on y = 0)
local _, size = m:GetBoundingBox()
local minY, cx, cz = math.huge, 0, 0
local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") then
		local cf, s = d.CFrame, d.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local p = cf:PointToWorldSpace(Vector3.new(sx * s.X, sy * s.Y, sz * s.Z))
					minY = math.min(minY, p.Y)
					x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
				end
			end
		end
	end
end
cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
local length = z1 - z0
local root = Instance.new("Part")
root.Name = "ChassisRoot"
root.Size = Vector3.new(0.4, 0.4, 0.4)
root.CFrame = CFrame.new(cx, minY, cz)
root.Transparency = 1
root.Anchored = true
root.CanCollide = false
root.CanQuery = false
root.CanTouch = false
root.CastShadow = false
root.TopSurface = Enum.SurfaceType.Smooth
root.BottomSurface = Enum.SurfaceType.Smooth
root.Parent = m
m.PrimaryPart = root
m:PivotTo(CFrame.identity)
local k = LENGTH / length
m:ScaleTo(m:GetScale() * k)
m:PivotTo(CFrame.identity)

-- materials, lenses, physics flags
local neon, lens = 0, { Red = 0, Blue = 0, Amber = 0, White = 0 }
local lightbar = m.Body:FindFirstChild("Lightbar")
local function lensKind(c: Color3): string
	local r, g, b = c.R, c.G, c.B
	if r > 0.8 and g > 0.8 and b > 0.8 then
		return "White"
	elseif r > 0.7 and g < 0.45 and b < 0.45 then
		return "Red"
	elseif b > r and b > 0.6 then
		return "Blue"
	end
	return "Amber"
end
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") and d ~= root then
		if d.Material == Enum.Material.Neon then
			neon += 1
			d.Material = Enum.Material.SmoothPlastic
			if lightbar and d:IsDescendantOf(lightbar) then
				local kind = lensKind(d.Color)
				d:SetAttribute("Lens", kind)
				d:SetAttribute("BaseColor", d.Color)
				lens[kind] += 1
			end
		end
		d.Anchored = false
		d.CanCollide = false
		d.CanQuery = false
		d.CanTouch = false
		d.Massless = true
		if d:IsA("Part") then
			d.TopSurface = Enum.SurfaceType.Smooth
			d.BottomSurface = Enum.SurfaceType.Smooth
		end
		if d.Size.Magnitude < 2 then
			d.CastShadow = false
		end
	end
end

-- welds: wheel hubs to the root ("Wheel", animated by the client), wheel meshes to their hub,
-- everything else to the root
local function weld(p0: BasePart, p1: BasePart, name: string?): Weld
	local w = Instance.new("Weld")
	w.Name = name or "Weld"
	w.Part0 = p0
	w.Part1 = p1
	w.C0 = p0.CFrame:ToObjectSpace(p1.CFrame)
	w.Parent = p1
	return w
end
local wheelsModel = m:FindFirstChild("Wheels")
local hubs = {}
if wheelsModel then
	for _, hub in wheelsModel:GetChildren() do
		if hub:IsA("BasePart") then
			hub.Transparency = 1
			local w = weld(root, hub, "Wheel")
			w:SetAttribute("Corner", hub.Name)
			-- radius from the tyre mesh (largest child)
			local r = 0
			for _, d in hub:GetDescendants() do
				if d:IsA("BasePart") then
					r = math.max(r, math.max(d.Size.Y, d.Size.Z) / 2)
					weld(hub, d)
					hubs[d] = true
				end
			end
			w:SetAttribute("Radius", if r > 0 then r else 1.2)
			hubs[hub] = true
		end
	end
end
-- livery ---------------------------------------------------------------------------------
local LIVERY_TEXTURE = "5790893342"
local cleared = 0
for _, d in m:GetDescendants() do
	-- the livery overlays: "Armor" meshes under "Paint" (the source copy's texture is cleared too)
	if d:IsA("MeshPart") and (string.find(d.TextureID, LIVERY_TEXTURE, 1, true) or (d.Name == "Armor" and d.Parent and d.Parent.Name == "Paint")) then
		d.TextureID = ""
		d.Color = Color3.fromRGB(236, 238, 242) -- the texture's white base (the mesh colour alone is grey)
		cleared += 1
	elseif (d:IsA("Decal") or d:IsA("Texture")) and string.find(d.Texture, LIVERY_TEXTURE, 1, true) then
		d:Destroy()
	end
end
-- textures Roblox took down (2026-11-07: assetdelivery 403 "wasModerated", thumbnails Blocked / Unknown; they never load,
-- every premiere and chase logged them failing): cleared, the part keeps its own colour; the palm mic and the police pad
-- (grey under their textures) go near-black like the real things. Interior details only.
local DEAD_TEXTURES = { "432747975", "1539341292", "5228557699", "1800773991" }
local DARKEN = { PalmMic = true, PolicePad = true }
for _, d in m:GetDescendants() do
	if d:IsA("MeshPart") then
		for _, id in DEAD_TEXTURES do
			if string.find(d.TextureID, id, 1, true) then
				d.TextureID = ""
				if DARKEN[d.Name] or (d.Parent and DARKEN[d.Parent.Name]) then
					d.Color = Color3.fromRGB(24, 25, 28)
				end
				break
			end
		end
	end
end
local CITY = "EMBER BAY"
local NAVY = Color3.fromRGB(16, 26, 70)
local BLUE = Color3.fromRGB(38, 92, 210)
local GOLD = Color3.fromRGB(235, 186, 70)
local WHITE = Color3.fromRGB(245, 247, 255)
local function panel(name: string, cf: CFrame, size: Vector3, face: Enum.NormalId): SurfaceGui
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = root.CFrame * cf
	part.Transparency = 1
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = m
	local g = Instance.new("SurfaceGui")
	g.Name = "Livery"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 120
	g.LightInfluence = 0.35
	g.Brightness = 1.4
	g.ZOffset = 1
	g.ClipsDescendants = true
	g.Parent = part
	return g
end
local function frame(parent: Instance, pos: UDim2, size: UDim2, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end
local function text(parent: Instance, s: string, pos: UDim2, size: UDim2, color: Color3, font: Enum.Font, stroke: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Text = s
	t.TextColor3 = color
	t.Font = font
	t.TextScaled = true
	if stroke then
		t.TextStrokeColor3 = stroke
		t.TextStrokeTransparency = 0.2
	end
	t.Parent = parent
	return t
end
-- sides: the doors are flat from z -3.6 to 1.6 between y 1.85 and 2.95 (measured surface x
-- +2.89..2.96 right, -2.83..-2.90 left); the panel sits just outside the outermost point
local SIDE_LEN, SIDE_H, SIDE_Y, SIDE_Z = 5.2, 1.1, 2.4, -1.0
for _, side in { 1, -1 } do
	local x = if side > 0 then 2.99 else -2.93
	local g = panel(if side > 0 then "LiveryRight" else "LiveryLeft", CFrame.new(x, SIDE_Y, SIDE_Z), Vector3.new(0.05, SIDE_H, SIDE_LEN), if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
	-- seen from outside, the car's front is the panel's right end on the right side, its left
	-- end on the left side
	local frontRight = side > 0
	frame(g, UDim2.fromScale(0, 0.62), UDim2.fromScale(1, 0.26), NAVY)
	frame(g, UDim2.fromScale(0, 0.9), UDim2.fromScale(1, 0.07), BLUE)
	local star = text(g, utf8.char(0x2605), UDim2.fromScale(if frontRight then 0.83 else 0.02, 0.02), UDim2.fromScale(0.15, 0.6), GOLD, Enum.Font.GothamBlack, NAVY)
	star.TextStrokeTransparency = 0
	text(g, "POLICE", UDim2.fromScale(if frontRight then 0.04 else 0.19, 0.04), UDim2.fromScale(0.77, 0.56), WHITE, Enum.Font.GothamBlack, NAVY)
	text(g, CITY, UDim2.fromScale(0.1, 0.64), UDim2.fromScale(0.8, 0.22), WHITE, Enum.Font.GothamBold, nil)
end
-- licence plates: the source's are a New Jersey municipal plate image (5494034869) with
-- "M 12345 G": replaced by a plain Ember Bay police plate "EB 214" (no real places)
for _, plateModel in m:GetDescendants() do
	if plateModel:IsA("Model") and (plateModel.Name == "FrontPlate" or plateModel.Name == "RearPlate") then
		for _, d in plateModel:GetDescendants() do
			if d:IsA("TextLabel") then
				local holder = d.Parent and d.Parent.Parent
				d.Text = if holder and holder.Name == "Number1" then "EB 214" else ""
				d.TextColor3 = NAVY
			elseif d:IsA("SurfaceGui") and d.Name == "P" then
				d:ClearAllChildren() -- the plate image (cleared in the source copy too)
				frame(d, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(240, 242, 246))
				frame(d, UDim2.fromScale(0, 0.86), UDim2.fromScale(1, 0.14), NAVY)
				text(d, CITY, UDim2.fromScale(0.1, 0.03), UDim2.fromScale(0.8, 0.22), NAVY, Enum.Font.GothamBold, nil)
			end
		end
	end
end
-- rear: the tailgate is flattest around y 2.3 (surface z 7.65..7.72 for x -1..1)
do
	local g = panel("LiveryRear", CFrame.new(0, 2.3, 7.76), Vector3.new(2.7, 0.42, 0.05), Enum.NormalId.Back)
	local plate = frame(g, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), NAVY)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = plate
	text(g, CITY .. " POLICE", UDim2.fromScale(0.05, 0.12), UDim2.fromScale(0.9, 0.76), WHITE, Enum.Font.GothamBlack, nil)
end

local parts = 0
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") and d ~= root then
		parts += 1
		if not hubs[d] then
			weld(root, d)
		end
	end
end

-- two real lights for the whole car (performance with many cops)
local function addLight(kind: string, color: Color3)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Lens") == kind then
			local l = Instance.new("PointLight")
			l.Name = kind .. "Light"
			l.Color = color
			l.Range = 16
			l.Brightness = 1.4
			l.Shadows = false
			l.Enabled = false
			l.Parent = d
			return
		end
	end
end
addLight("Red", Color3.fromRGB(255, 40, 50))
addLight("Blue", Color3.fromRGB(50, 110, 255))

local _, final = m:GetBoundingBox()
m:SetAttribute("Length", final.Z)
m:SetAttribute("Width", final.X)
m:SetAttribute("Height", final.Y)
m:SetAttribute("Source", "ServerStorage.PoliceModel_Vetted.T488 (asset 9462704594, vetted 2026-10-21)")
m.Parent = folder
return ("PoliceCar: %d parts, %.1f x %.1f x %.1f (scale %.3f), neon->smooth %d, lenses R%d B%d A%d W%d, wheels %d, livery texture cleared on %d"):format(
	parts, final.X, final.Y, final.Z, k, neon, lens.Red, lens.Blue, lens.Amber, lens.White, #(wheelsModel and wheelsModel:GetChildren() or {}), cleared)
