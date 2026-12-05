--!strict
--[[
	CopLightBar (COPS RP, local copy only, 2026-11-06): the police light bar on a cop player's Roadster: a dark base on the roof glass's
	peak (RoadsterGeometry roof 4.02 at z 1.0 in the visual's own space) with a red lens on the left and a blue one on the right. No Neon:
	lit lenses are bright SmoothPlastic with self-lit SurfaceGui faces (LightInfluence 0) and a PointLight each, dark when off. Used by
	Controllers/CopCarController (cars in the world with attribute CopCar) and UI/RolePick (the COP card's preview, in a ViewportFrame:
	there only the lens colours show, SurfaceGuis and lights don't draw in one).
	API: CopLightBar.attach(visual) -> bar? (once per visual; its parts welded to the visual's root AND placed, so it sits right in a
	ViewportFrame too) ; CopLightBar.set(bar, redOn, blueOn, lights?) ; CopLightBar.flash(t) -> redOn, blueOn ; CopLightBar.remove(visual)
]]

local CopLightBar = {}

-- in the visual root's space (-Z = the nose): the roof's peak
CopLightBar.ROOF = Vector3.new(0, 4.02, 1.0)
local BASE_SIZE = Vector3.new(2.3, 0.09, 0.5)
local LENS_SIZE = Vector3.new(0.98, 0.17, 0.42)
local LENS_X = 0.6

local RED_ON, RED_OFF = Color3.fromRGB(255, 46, 52), Color3.fromRGB(92, 14, 18)
local BLUE_ON, BLUE_OFF = Color3.fromRGB(70, 140, 255), Color3.fromRGB(14, 30, 92)

local function part(name: string, size: Vector3, color: Color3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = false
	p.CFrame = cf
	return p
end

-- self-lit faces for a lens (Top, Front, Back and its outer side)
local function glow(lens: Part, color: Color3, outer: Enum.NormalId): { SurfaceGui }
	local out = {}
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, outer } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Lit" .. face.Name
		g.Face = face
		g.LightInfluence = 0
		g.Brightness = 2
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 20
		g.Enabled = false
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = g
		g.Parent = lens
		table.insert(out, g)
	end
	return out
end

function CopLightBar.attach(visual: Model): any
	local root = visual.PrimaryPart
	if not root or visual:FindFirstChild("CopLightBar") then
		return nil
	end
	local folder = Instance.new("Model")
	folder.Name = "CopLightBar"
	local function add(p: Part, offset: CFrame)
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
		p.Parent = folder
	end
	local roof = CopLightBar.ROOF
	local baseCf = CFrame.new(roof + Vector3.new(0, BASE_SIZE.Y / 2, 0))
	local base = part("Base", BASE_SIZE, Color3.fromRGB(18, 20, 24), root.CFrame * baseCf)
	add(base, baseCf)
	local lensY = roof.Y + BASE_SIZE.Y + LENS_SIZE.Y / 2
	local redCf = CFrame.new(-LENS_X, lensY, roof.Z)
	local blueCf = CFrame.new(LENS_X, lensY, roof.Z)
	local red = part("LensRed", LENS_SIZE, RED_OFF, root.CFrame * redCf)
	local blue = part("LensBlue", LENS_SIZE, BLUE_OFF, root.CFrame * blueCf)
	red.Transparency, blue.Transparency = 0.08, 0.08
	add(red, redCf)
	add(blue, blueCf)
	-- (a thin divider between the lenses)
	local mid = part("Divider", Vector3.new(0.2, LENS_SIZE.Y, LENS_SIZE.Z * 0.9), Color3.fromRGB(28, 30, 36), root.CFrame * CFrame.new(0, lensY, roof.Z))
	add(mid, CFrame.new(0, lensY, roof.Z))
	local lightR = Instance.new("PointLight")
	lightR.Color, lightR.Range, lightR.Brightness, lightR.Shadows, lightR.Enabled = RED_ON, 12, 2.5, false, false
	lightR.Parent = red
	local lightB = Instance.new("PointLight")
	lightB.Color, lightB.Range, lightB.Brightness, lightB.Shadows, lightB.Enabled = BLUE_ON, 12, 2.5, false, false
	lightB.Parent = blue
	folder.Parent = visual
	local bar = {
		model = folder, red = red, blue = blue, lightR = lightR, lightB = lightB,
		guiR = glow(red, RED_ON, Enum.NormalId.Left), guiB = glow(blue, BLUE_ON, Enum.NormalId.Right),
		redOn = false, blueOn = false, lights = false,
	}
	return bar
end

-- Lens states; lights = whether the PointLights may come on (only near the camera)
function CopLightBar.set(bar: any, redOn: boolean, blueOn: boolean, lights: boolean?)
	local L = lights == true
	if bar.redOn ~= redOn then
		bar.redOn = redOn
		bar.red.Color = if redOn then RED_ON else RED_OFF
		for _, g in bar.guiR do
			g.Enabled = redOn
		end
	end
	if bar.blueOn ~= blueOn then
		bar.blueOn = blueOn
		bar.blue.Color = if blueOn then BLUE_ON else BLUE_OFF
		for _, g in bar.guiB do
			g.Enabled = blueOn
		end
	end
	local wantR, wantB = redOn and L, blueOn and L
	if bar.lightR.Enabled ~= wantR then
		bar.lightR.Enabled = wantR
	end
	if bar.lightB.Enabled ~= wantB then
		bar.lightB.Enabled = wantB
	end
end

-- The flash pattern (the AI cruisers' R R . . B B . . rhythm): red, gap, blue, gap, about 1.5 cycles a second.
function CopLightBar.flash(t: number): (boolean, boolean)
	local ph = (t * 1.5) % 1
	return ph < 0.36, ph >= 0.5 and ph < 0.86
end

function CopLightBar.remove(visual: Model)
	local m = visual:FindFirstChild("CopLightBar")
	if m then
		m:Destroy()
	end
end

return CopLightBar
