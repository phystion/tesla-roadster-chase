--!strict
-- Shared/ActivityKinds/Bowl (contract G2, 2026-11-23): ICE LANES' pins, on each client. Every client keeps its own ten pins
-- a lane: standing still and ghostly (no collision) while nobody here bowls on it, real loose pins (client physics: parts
-- this client made, simulated by it, so only this player's car knocks them) for the player's own roll, stood up again for
-- every roll. Controllers/ActivityController counts them after the server's "deck" (+ Settle s) and reports the count; the
-- server's judge (Lib/Activity/Bowl) checks the report's timing and range.
--   Bowl.build(parent, row, lane) -> pins      ten pins on the lane's spots (a body + a red band each), ghost
--   Bowl.stand(pins, live)                    every pin upright on its spot again; live = loose and solid, else ghost
--   Bowl.isDown(cf, spot, h) -> boolean       a pin (its body's CFrame: the cylinder's axis = RightVector) leans over
--                                             Down.Tilt degrees, has moved Down.Moved from its spot, or fell off the lane
--   Bowl.count(pins) -> number                the pins down now
--   Bowl.destroy(pins)
-- The numbers: Shared/Activities.Kinds.bowl and the row's pin { d, h }. tools/g2_check.luau checks isDown.
local Shared = script.Parent.Parent
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))

local K = Activities.Kinds.bowl
local UP = Vector3.yAxis

local Bowl = {}

export type Pin = { body: Part, band: Part, spot: Vector3, offset: CFrame }
export type Pins = { list: { Pin }, h: number, d: number, live: boolean }

-- a pin's standing frame on its spot: the cylinder's axis (X) up
local function standing(spot: Vector3, h: number): CFrame
	return CFrame.new(spot + UP * (h / 2 + 0.02)) * CFrame.Angles(0, 0, math.pi / 2)
end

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

local function setLive(pin: Pin, live: boolean)
	for _, p in { pin.body, pin.band } do
		p.Anchored = not live
		p.CanCollide = live and p == pin.body
		p.CanQuery = false
		p.CanTouch = false
	end
end

function Bowl.stand(pins: Pins, live: boolean)
	for _, pin in pins.list do
		pin.body.Anchored = true
		pin.band.Anchored = true
		local cf = standing(pin.spot, pins.h)
		pin.body.CFrame = cf
		pin.band.CFrame = cf * pin.offset
		pin.body.AssemblyLinearVelocity = Vector3.zero
		pin.body.AssemblyAngularVelocity = Vector3.zero
	end
	for _, pin in pins.list do
		setLive(pin, live)
	end
	pins.live = live
end

function Bowl.build(parent: Instance, row: any, lane: any): Pins
	local h, d = row.pin.h, row.pin.d
	local pins: Pins = { list = {}, h = h, d = d, live = false }
	for i, s in lane.pins do
		local spot = Rules.v3(s)
		local body = Instance.new("Part")
		body.Name = "Pin" .. i
		body.Shape = Enum.PartType.Cylinder
		body.Size = Vector3.new(h, d, d)
		body.Material = Enum.Material.SmoothPlastic
		body.Color = Color3.fromRGB(246, 246, 244)
		body.TopSurface = Enum.SurfaceType.Smooth
		body.BottomSurface = Enum.SurfaceType.Smooth
		body.CustomPhysicalProperties = PhysicalProperties.new(0.25, 0.25, 0.15, 1, 1)
		body.CastShadow = true
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Shape = Enum.PartType.Cylinder
		band.Size = Vector3.new(1.2, d + 0.12, d + 0.12)
		band.Material = Enum.Material.SmoothPlastic
		band.Color = Color3.fromRGB(214, 40, 48)
		band.Massless = true
		band.CastShadow = false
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
		body.Parent = parent
		band.Parent = parent
		local pin: Pin = { body = body, band = band, spot = spot, offset = offset }
		setLive(pin, false)
		table.insert(pins.list, pin)
	end
	return pins
end

function Bowl.count(pins: Pins): number
	local n = 0
	for _, pin in pins.list do
		if Bowl.isDown(pin.body.CFrame, pin.spot, pins.h) then
			n += 1
		end
	end
	return n
end

function Bowl.destroy(pins: Pins)
	for _, pin in pins.list do
		pin.body:Destroy()
		pin.band:Destroy()
	end
	table.clear(pins.list)
end

return Bowl
