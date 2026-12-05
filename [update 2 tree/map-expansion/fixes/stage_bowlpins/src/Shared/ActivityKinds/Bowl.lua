--!strict
-- Shared/ActivityKinds/Bowl (contract G2, 2026-11-23; REAL PINS 2026-11-28, contract B3): ICE LANES' pins. The SERVER makes
-- them at start-up (Lib/Activity/BowlPins): ten real, loose, colliding pins a lane that everyone sees and any car or body
-- knocks about at any time, run or no run. The server stands them up again (a claimed roll, or free play once the deck is
-- clear) and counts them for a scored roll; no client makes, counts or reports pins any more.
--   Bowl.build(parent, row, lane) -> pins      ten pins on the lane's spots (Bowl.makePin each), anchored on their spots
--   Bowl.makePin(parent, name, spot, h, d) -> pin   one pin: a Model (PrimaryPart = the body, ModelStreamingMode Atomic)
--                                             of a body (white cylinder, collides) + a red band welded round its neck
--   Bowl.standing(spot, h) -> CFrame          a pin's standing frame on its spot (the cylinder's axis = its X, up)
--   Bowl.isDown(cf, spot, h) -> boolean       a pin (its body's CFrame: the cylinder's axis = RightVector) leans over
--                                             Down.Tilt degrees, has moved Down.Moved from its spot, or fell off the lane
--   Bowl.gone(pin) -> boolean                 the pin is no longer in the world (destroyed: fell under the map, ...)
--   Bowl.count(pins) -> number                the pins down now (a gone pin counts as down)
--   Bowl.Pins                                 the server's numbers for them (Lib/Activity/BowlPins)
-- The numbers: Shared/Activities.Kinds.bowl and the row's pin { d, h }. tools/g2_check.luau and
-- fixes/stage_bowlpins/check/b3_check.luau check isDown.
local Shared = script.Parent.Parent
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))

local K = Activities.Kinds.bowl
local UP = Vector3.yAxis

local Bowl = {}

-- (REAL PINS 2026-11-28) the server's pins: Tick s between two looks; a free lane's pins are simulated by the nearest
-- player within Own studs of its deck (kept until beyond OwnKeep, or another is nearer by Swap); a free lane with a pin
-- down is stood up again once it has been so for Restand s and nobody is within Clear studs of its deck; a stood pin is
-- loose again Loose s after (anchoring takes it back from an owning client); Look = lanes farther than this from every
-- player, and not dirty, are not read at all
Bowl.Pins = { Tick = 0.25, Own = 320, OwnKeep = 360, Swap = 30, Clear = 45, Restand = 6, Loose = 0.15, Look = 400 }

export type Pin = { model: Model, body: Part, band: Part, spot: Vector3, offset: CFrame }
export type Pins = { list: { Pin }, h: number, d: number }

-- a pin's standing frame on its spot: the cylinder's axis (X) up
local function standing(spot: Vector3, h: number): CFrame
	return CFrame.new(spot + UP * (h / 2 + 0.02)) * CFrame.Angles(0, 0, math.pi / 2)
end
Bowl.standing = standing

function Bowl.isDown(cf: CFrame, spot: Vector3, h: number): boolean
	local axis = cf.RightVector
	local tilt = math.deg(math.acos(math.clamp(math.abs(axis.Y), 0, 1)))
	if tilt > K.Down.Tilt then
		return true
	end
	local p = cf.Position
	local moved = Vector3.new(p.X - spot.X, 0, p.Z - spot.Z).Magnitude
	if moved > K.Down.Moved then
		return true
	end
	return p.Y < spot.Y + h / 2 - 3
end

function Bowl.makePin(parent: Instance, name: string, spot: Vector3, h: number, d: number): Pin
	local model = Instance.new("Model")
	model.Name = name
	local body = Instance.new("Part")
	body.Name = "Pin"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(h, d, d)
	body.Material = Enum.Material.SmoothPlastic
	body.Color = Color3.fromRGB(246, 246, 244)
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.CustomPhysicalProperties = PhysicalProperties.new(0.25, 0.25, 0.15, 1, 1)
	body.CastShadow = true
	body.Anchored = true
	body.CanCollide = true
	body.CanQuery = false
	body.CanTouch = false
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(1.2, d + 0.12, d + 0.12)
	band.Material = Enum.Material.SmoothPlastic
	band.Color = Color3.fromRGB(214, 40, 48)
	band.Massless = true
	band.CastShadow = false
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	-- the band round the neck, 72 % up the pin (the cylinder's axis is its X)
	local offset = CFrame.new(h * 0.22, 0, 0)
	local cf = standing(spot, h)
	body.CFrame = cf
	band.CFrame = cf * offset
	local weld = Instance.new("Weld")
	weld.Part0 = body
	weld.Part1 = band
	weld.C0 = offset
	weld.Parent = body
	body.Parent = model
	band.Parent = model
	model.PrimaryPart = body
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	return { model = model, body = body, band = band, spot = spot, offset = offset }
end

function Bowl.build(parent: Instance, row: any, lane: any, laneIndex: number?): Pins
	local h, d = row.pin.h, row.pin.d
	local pins: Pins = { list = {}, h = h, d = d }
	for i, s in lane.pins do
		local name = (if laneIndex then "Lane" .. laneIndex else "") .. "Pin" .. i
		table.insert(pins.list, Bowl.makePin(parent, name, Rules.v3(s), h, d))
	end
	return pins
end

function Bowl.gone(pin: Pin): boolean
	return pin.body.Parent ~= pin.model or pin.model.Parent == nil
end

function Bowl.count(pins: Pins): number
	local n = 0
	for _, pin in pins.list do
		if Bowl.gone(pin) or Bowl.isDown(pin.body.CFrame, pin.spot, pins.h) then
			n += 1
		end
	end
	return n
end

return Bowl
