-- lowpoly_import.lua: "High Quality LowPoly Car pack.rbxm" (Novex Empire; meshes by Sharkycat109) ->
-- ReplicatedStorage.RoadsterAssets.TrafficLowPoly, the cars TrafficController clones when
-- ChaseConfig.Traffic.Pack = "LowPoly" (user 2026-11-03: "we may change this back but change street cars to the
-- cars in High quality lopoly car pack"). Vetted 2026-11-03: its one Script is only a comment; 25 Models.
--
-- Run in execute_luau (edit mode), with the pack imported under ServerStorage._Quarantine:
--   import_rbxm { source = { path = <pack> }, parent_path = "ServerStorage._Quarantine" }
-- Returns the text of src/Shared/TrafficLowPoly.lua (the sizes the server's plan and the client need).
--
-- Each car: scaled x SCALE, turned to face -Z with its pivot on the road under the car's centre (CFrame.identity),
-- nothing but BaseParts, every part anchored and touching nothing, only the biggest casts a shadow.
-- Parts are Body1..BodyN, big ones first. Body parts the size of a real piece of the car stay directly under the
-- Model; everything else (tyres, rims, trim, lights) is under its Folder "Detail", which TrafficController takes out
-- of the world while the car is far away. A wheel's parts carry Hub (Vector3, car frame), Radius, Front, Spins.

local SCALE = 0.54 -- pack studs -> game studs: the middle car (28.9 long, 13 wide) comes out 15.6 x 7, the Roadster's 15.4 x 7
local BIG = 0.08 -- of the car's bounding box: a part this big is seen from any distance

local ChangeHistory = game:GetService("ChangeHistoryService")
local quarantine = game.ServerStorage:FindFirstChild("_Quarantine")
local pack = quarantine and quarantine:FindFirstChild("Car Pack")
assert(pack, "import the pack under ServerStorage._Quarantine first")
local assets = game.ReplicatedStorage:WaitForChild("RoadsterAssets")

local function bounds(parts: { BasePart }): (Vector3, Vector3)
	local lo, hi = Vector3.one * 1e9, Vector3.one * -1e9
	for _, p in parts do
		local half = p.Size / 2
		local r = p.CFrame
		local e = Vector3.new(
			math.abs(r.XVector.X) * half.X + math.abs(r.YVector.X) * half.Y + math.abs(r.ZVector.X) * half.Z,
			math.abs(r.XVector.Y) * half.X + math.abs(r.YVector.Y) * half.Y + math.abs(r.ZVector.Y) * half.Z,
			math.abs(r.XVector.Z) * half.X + math.abs(r.YVector.Z) * half.Y + math.abs(r.ZVector.Z) * half.Z
		)
		lo = lo:Min(r.Position - e)
		hi = hi:Max(r.Position + e)
	end
	return lo, hi
end

local function volume(p: BasePart): number
	return p.Size.X * p.Size.Y * p.Size.Z
end

ChangeHistory:SetWaypoint("Before low-poly traffic cars")
local out = Instance.new("Folder")
out.Name = "TrafficLowPoly"
local names, stats = {}, {}
local lines = {}

local sources = pack:GetChildren()
table.sort(sources, function(a, b)
	return a.Name < b.Name
end)
for _, src in sources do
	if not src:IsA("Model") then
		continue
	end
	local car = src:Clone()
	local parts: { BasePart } = {}
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			table.insert(parts, d)
		end
	end
	local lo, hi = bounds(parts)
	-- the pack's cars face +Z (red lights at -Z on all of them): the turn puts their nose at -Z, as the game wants
	local ground = CFrame.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2) * CFrame.Angles(0, math.pi, 0)
	local size = (hi - lo) * SCALE
	local boxVolume = size.X * size.Y * size.Z

	local tires = {}
	for _, p in parts do
		p.Parent = car -- out of whatever it was in, before everything else goes
		local rel = ground:ToObjectSpace(p.CFrame)
		p.Size *= SCALE
		p.CFrame = CFrame.new(rel.Position * SCALE) * rel.Rotation
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.AudioCanCollide = false
		p.EnableFluidForces = false
		p.Locked = true
		if p:IsA("MeshPart") then
			p.CollisionFidelity = Enum.CollisionFidelity.Box
			p.RenderFidelity = Enum.RenderFidelity.Automatic
		end
		if p.Name == "Tire" then
			table.insert(tires, p)
		end
	end
	for _, d in car:GetChildren() do
		if not d:IsA("BasePart") or d.Transparency >= 0.99 then
			d:Destroy()
		end
	end
	for _, p in parts do
		for _, d in p:GetChildren() do
			d:Destroy() -- welds, the spot light's attachment
		end
	end
	assert(#tires == 4, src.Name .. ": " .. #tires .. " tires")

	-- wheels: a tyre's centre is its hub, and what sits inside the tyre and is no bigger belongs to it
	local wheel: { [BasePart]: BasePart } = {}
	for _, t in tires do
		local radius = math.max(t.Size.X, t.Size.Y, t.Size.Z) / 2
		t:SetAttribute("Hub", t.Position)
		t:SetAttribute("Radius", radius)
		t:SetAttribute("Front", t.Position.Z < 0)
		t:SetAttribute("Spins", false) -- (round: rolling it shows nothing)
		wheel[t] = t
		for _, p in parts do
			if not wheel[p] and (p.Position - t.Position).Magnitude < radius * 0.75 and math.max(p.Size.X, p.Size.Y, p.Size.Z) <= radius * 2.2 then
				wheel[p] = t
				p:SetAttribute("Hub", t.Position)
				p:SetAttribute("Radius", radius)
				p:SetAttribute("Front", t.Position.Z < 0)
				p:SetAttribute("Spins", true)
			end
		end
	end

	-- big parts first: Body1 is the biggest, the only one casting a shadow
	table.sort(parts, function(a, b)
		local av, bv = volume(a), volume(b)
		if av ~= bv then
			return av > bv
		end
		return a.Position.X < b.Position.X
	end)
	local detail = Instance.new("Folder")
	detail.Name = "Detail"
	local big, wheelParts = 0, 0
	for i, p in parts do
		p.Name = "Body" .. i
		if wheel[p] then
			wheelParts += 1
		end
		if volume(p) >= boxVolume * BIG and not wheel[p] then
			big += 1
		else
			p.Parent = detail
		end
	end
	parts[1].CastShadow = true
	detail.Parent = car
	car.PrimaryPart = nil -- (one would pull the pivot off the road)
	car.WorldPivot = CFrame.identity
	car.Parent = out
	table.insert(names, src.Name)
	stats[src.Name] = { parts = #parts, big = big, wheelParts = wheelParts, size = { math.round(size.X * 100) / 100, math.round(size.Y * 100) / 100, math.round(size.Z * 100) / 100 } }
	table.insert(lines, string.format('\t["%s"] = { size = { %.3f, %.3f, %.3f } },', src.Name, size.X, size.Y, size.Z))
end

local old = assets:FindFirstChild("TrafficLowPoly")
if old then
	old:Destroy()
end
out.Parent = assets
quarantine:Destroy()
ChangeHistory:SetWaypoint("Low-poly traffic cars")

local text = table.concat({
	"--!strict",
	'-- GENERATED by build/tools/lowpoly_import.lua from "High Quality LowPoly Car pack.rbxm" (Novex Empire; meshes by Sharkycat109). Do not edit.',
	"-- The cars themselves are ReplicatedStorage.RoadsterAssets.TrafficLowPoly; these are their sizes for the plan and",
	"-- the wrecks, { width, height, length } in game studs (Scale 1: already x 0.54 of the pack's).",
	"local M = {}",
	"M.Scale = 1",
	"M.Cars = {",
	table.concat(lines, "\n"),
	"}",
	"return M",
	"",
}, "\n")
return { module = text, stats = stats, cars = #names }
