--!strict
-- GpsController: in-world directions for the crew's car. A pink arrow floats
-- out in front of the windshield (both seats look out from inside the car)
-- pointing along the road route to the chosen stop, and a soft
-- light pillar stands on the stop's drive-in pad. Client-only parts under the
-- camera, so nothing replicates.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Stops = require(Shared.Stops)
local RoadNetwork = require(Shared.RoadNetwork)

local Store = require(script.Parent.Parent.UI.Store)

local GpsController = {}

local folder: Folder
local arrow: Model
local beam: Part
local route: { Vector3 } = {}
local routeFor: string? = nil
local routeAt = 0

local PINK = Color3.fromRGB(255, 79, 163)

local function makeArrow(): Model
	local m = Instance.new("Model")
	m.Name = "GpsArrow"
	local function piece(size: Vector3, cf: CFrame, wedge: boolean)
		local p = Instance.new(if wedge then "WedgePart" else "Part") :: BasePart
		p.Size = size
		p.CFrame = cf
		p.Color = PINK
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 0.15
		p.Parent = m
		return p
	end
	-- a chevron made of two wedges pointing along -Z
	-- the bars' front tips meet on the centre line, so the "V" points forward (-Z)
	local base = piece(Vector3.new(0.5, 1.8, 3.2), CFrame.new(-1, 0, 0) * CFrame.Angles(0, math.rad(-35), 0), false)
	piece(Vector3.new(0.5, 1.8, 3.2), CFrame.new(1, 0, 0) * CFrame.Angles(0, math.rad(35), 0), false)
	m.PrimaryPart = base
	m.WorldPivot = CFrame.new()
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.new(1, 1, 1)
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = m
	return m
end

local function makeBeam(): Part
	local p = Instance.new("Part")
	p.Name = "GpsBeam"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(160, 14, 14)
	p.Color = PINK
	p.Material = Enum.Material.Neon
	p.Transparency = 0.72
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

function GpsController:Init() end

function GpsController:Start()
	folder = Instance.new("Folder")
	folder.Name = "Gps"
	folder.Parent = workspace.CurrentCamera
	arrow = makeArrow()
	beam = makeBeam()
	RunService.RenderStepped:Connect(function()
		local car: Model? = Store.get("car")
		local role = Store.get("role")
		local destId = car and car:GetAttribute("Destination")
		local stop = destId and Stops.ById[destId]
		local ch = car and car.PrimaryPart
		if not car or not ch or not stop or role == nil or car:GetAttribute("Frozen") then
			arrow.Parent = nil
			beam.Parent = nil
			return
		end
		-- route refresh (cheap A* over a small graph) once a second or on a new stop
		local now = os.clock()
		if routeFor ~= destId or now - routeAt > 1 then
			route = RoadNetwork.route(ch.Position, stop.zone)
			routeFor = destId
			routeAt = now
		end
		local pos = Vector3.new(ch.Position.X, 0, ch.Position.Z)
		local target = stop.zone
		for _, wp in route do
			if (wp - pos).Magnitude > 22 then
				target = wp
				break
			end
		end
		local dir = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
		if dir.Magnitude < 0.1 then
			dir = ch.CFrame.LookVector
		end
		-- 20 studs ahead, just under eye level: in view over the dash
		local hover = ch.CFrame:PointToWorldSpace(Vector3.new(0, 2.9, -20)) + Vector3.new(0, math.sin(now * 3) * 0.25, 0)
		arrow:PivotTo(CFrame.lookAt(hover, hover + dir.Unit))
		arrow.Parent = folder
		beam.CFrame = CFrame.new(stop.zone + Vector3.new(0, 80, 0)) * CFrame.Angles(0, 0, math.rad(90))
		beam.Transparency = 0.7 + 0.08 * math.sin(now * 2)
		beam.Parent = folder
	end)
end

return GpsController
