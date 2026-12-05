--!strict
-- AccessoryKit: the STYLE accessories (bow, tiara, flower crown, headband, star
-- clips, heart sunnies) built from small parts around a glam head. Positions are
-- in the head's mesh space using HeadData anchors, so they follow any head.
--
--   local model = AccessoryKit.build(ids, headPart, headData)   -- anchored, client-side
--   AccessoryKit.follow(model, headPart)                         -- call each frame for a moving head

local AccessoryKit = {}

local PINK = Color3.fromRGB(255, 92, 168)
local GOLD = Color3.fromRGB(255, 205, 80)
local WHITE = Color3.fromRGB(255, 255, 255)

local function part(model: Model, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

-- mesh-space position -> head-local offset (studs) for this head part
local function scaler(headPart: BasePart)
	local meshSize = (headPart :: any).MeshSize :: Vector3
	local s = headPart.Size / meshSize
	return function(v: Vector3): Vector3
		return v * s
	end, math.min(s.X, s.Y, s.Z)
end

local BUILDERS: { [number]: (Model, (Vector3) -> Vector3, number, any) -> () } = {}

BUILDERS[1] = function(m, at, k, a) -- bow
	local c = at(a.bow)
	local base = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(-18))
	for _, side in { -1, 1 } do
		part(m, Enum.PartType.Ball, Vector3.new(0.34, 0.24, 0.16) * k, base * CFrame.new(side * 0.17 * k, 0, 0) * CFrame.Angles(0, 0, math.rad(side * 14)), PINK)
		part(m, Enum.PartType.Block, Vector3.new(0.08, 0.22, 0.06) * k, base * CFrame.new(side * 0.07 * k, -0.17 * k, 0) * CFrame.Angles(0, 0, math.rad(side * 18)), PINK)
	end
	part(m, Enum.PartType.Ball, Vector3.new(0.12, 0.12, 0.12) * k, base, Color3.fromRGB(255, 160, 205))
end

BUILDERS[4] = function(m, at, k, a) -- headband: an arc of beads from ear to ear over the top
	local n = 15
	for i = 0, n do
		local t = -math.pi / 2 + math.pi * i / n
		local x = math.sin(t) * a.bandRX
		local y = a.bandBottomY + (a.bandTopY - a.bandBottomY) * math.cos(t)
		local pos = at(Vector3.new(x, y, a.bandZ))
		part(m, Enum.PartType.Ball, Vector3.new(0.09, 0.09, 0.09) * k, CFrame.new(pos), Color3.fromRGB(169, 131, 255))
	end
end

BUILDERS[5] = function(m, at, k, a) -- star clips
	for _, key in { "templeL", "templeR" } do
		local c = at(a[key])
		for i = 0, 4 do
			local ang = i * math.pi * 2 / 5
			part(m, Enum.PartType.Block, Vector3.new(0.05, 0.13, 0.04) * k, CFrame.new(c) * CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.05 * k, 0), GOLD, Enum.Material.Neon)
		end
		part(m, Enum.PartType.Ball, Vector3.new(0.07, 0.07, 0.07) * k, CFrame.new(c), WHITE, Enum.Material.Neon)
	end
end

BUILDERS[2] = function(m, at, k, a) -- tiara: a gold band at the front of the crown with three points
	local n = 9
	for i = 0, n do
		local t = math.pi * (0.25 + 0.5 * i / n)
		local x = math.cos(t) * a.crownRX
		local z = -math.sin(t) * a.crownRZ
		local pos = at(Vector3.new(x, a.crownY, z))
		part(m, Enum.PartType.Block, Vector3.new(0.09, 0.05, 0.04) * k, CFrame.lookAt(pos, at(Vector3.new(0, a.crownY, 0))), GOLD, Enum.Material.Metal)
		if i == 2 or i == 5 or i == 8 then
			local h = if i == 5 then 0.2 else 0.13
			part(m, Enum.PartType.Block, Vector3.new(0.05, h, 0.03) * k, CFrame.lookAt(pos, at(Vector3.new(0, a.crownY, 0))) * CFrame.new(0, h * 0.5 * k, 0), GOLD, Enum.Material.Metal)
			part(m, Enum.PartType.Ball, Vector3.new(0.06, 0.06, 0.06) * k, CFrame.new(pos) + Vector3.new(0, h * k, 0), Color3.fromRGB(150, 220, 255), Enum.Material.Glass)
		end
	end
end

BUILDERS[3] = function(m, at, k, a) -- flower crown: a ring of little flowers
	local n = 12
	local colors = { Color3.fromRGB(255, 150, 190), WHITE, Color3.fromRGB(255, 214, 90), Color3.fromRGB(190, 160, 255) }
	for i = 0, n - 1 do
		local t = math.pi * 2 * i / n
		local pos = at(Vector3.new(math.cos(t) * a.crownRX, a.crownY + 0.03, math.sin(t) * a.crownRZ))
		part(m, Enum.PartType.Ball, Vector3.new(0.13, 0.13, 0.13) * k, CFrame.new(pos), colors[i % #colors + 1])
		part(m, Enum.PartType.Ball, Vector3.new(0.06, 0.06, 0.06) * k, CFrame.new(pos + Vector3.new(0, 0.05 * k, 0)), Color3.fromRGB(255, 220, 90))
		if i % 2 == 0 then
			part(m, Enum.PartType.Ball, Vector3.new(0.1, 0.05, 0.06) * k, CFrame.new(pos) * CFrame.Angles(0, t, 0) * CFrame.new(0.09 * k, -0.02 * k, 0), Color3.fromRGB(120, 200, 120))
		end
	end
end

BUILDERS[6] = function(m, at, k, a) -- heart sunnies
	local l, r = at(a.eyeL), at(a.eyeR)
	local fwd = at(Vector3.new(0, 0, -0.09))
	for _, c in { l, r } do
		local cf = CFrame.lookAt(c + fwd, c + fwd * 2)
		part(m, Enum.PartType.Cylinder, Vector3.new(0.03, 0.2, 0.2) * k, cf * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 70, 140), Enum.Material.Glass).Transparency = 0.25
		part(m, Enum.PartType.Cylinder, Vector3.new(0.025, 0.23, 0.23) * k, cf * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0.01 * k, 0, 0), WHITE)
	end
	part(m, Enum.PartType.Block, Vector3.new((r - l).Magnitude * 0.35, 0.03 * k, 0.03 * k), CFrame.lookAt((l + r) / 2 + fwd, (l + r) / 2 + fwd * 2) * CFrame.new(0, 0.03 * k, 0), WHITE)
end

-- Builds the accessories `ids` for `headPart`. The model's pivot is the head part's CFrame.
function AccessoryKit.build(ids: { number }, headPart: BasePart, headData: any): Model
	local model = Instance.new("Model")
	model.Name = "Accessories"
	local at, k = scaler(headPart)
	local anchors = headData and headData.anchors
	if anchors then
		for _, id in ids do
			local fn = BUILDERS[id]
			if fn then
				fn(model, at, k, anchors)
			end
		end
	end
	-- parts were built around the origin in head-local space; move them onto the head
	model.WorldPivot = CFrame.new()
	model:PivotTo(headPart.CFrame)
	return model
end

function AccessoryKit.follow(model: Model, headPart: BasePart)
	model:PivotTo(headPart.CFrame)
end

return AccessoryKit
