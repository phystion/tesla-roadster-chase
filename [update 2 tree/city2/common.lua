-- city2/common.lua: shared by the City 2 builders (mt2/common.lua with its names changed). Refuses any place but the
-- local copy city2.rbxl.
--   local C = loadstring(game:GetService("HttpService"):GetAsync(BASE .. "common.lua", true))()
--   return C.run("10_clear.lua", "dry")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
-- (2026-11-14: also the MAIN place, only when the runner sets _G.C2_PORT_MAIN = true first: the port the user asked for
-- while stage 6 was being built, "then port all changes to the live game". C.main is true there.)
-- (2026-11-21: map-expansion/common.lua loads this file with `guarded` = true: its own place guard has passed.)
local guarded = ...
local MAIN = game.PlaceId == 122379697375766 and _G.C2_PORT_MAIN == true
assert(guarded or MAIN or (game.Name == "city2.rbxl" and game.PlaceId == 0), "city2 builders refused: this Studio is '" .. game.Name .. "'")
assert(RunService:IsEdit() and not RunService:IsRunning(), "city2 builders refused: a test is running")

local C = {}
C.main = MAIN
C.ROOT = "http://127.0.0.1:58761/"
C.BASE = C.ROOT .. "%5Bupdate%202%20tree/city2/"
function C.fetch(url: string): string
	return (string.gsub(HttpService:GetAsync(url, true), "\r", ""))
end
function C.load(path: string, ...)
	local fn, err = loadstring(C.fetch(C.BASE .. path), "=" .. path)
	assert(fn, err)
	return fn(...)
end
function C.run(path: string, ...)
	return C.load(path, C, ...)
end
local lib, world
function C.lib()
	if not lib then
		local fn, err = loadstring(C.fetch(C.ROOT .. "build/map/lib.lua"), "=lib")
		assert(fn, err)
		lib = fn()
	end
	return lib
end
function C.world()
	world = world or C.load(C.layoutFile or "layout.lua")
	return world
end
function C.waypoint(name: string)
	game:GetService("ChangeHistoryService"):SetWaypoint(name)
end
local map = workspace:WaitForChild("Map")
C.map = map
-- new roads live under Map.Roads (the police treat it as road; the car never wall-rides it)
function C.roadsRoot(): Folder
	return C.lib().folder(map.Roads, C.rootName or "Bayline") :: Folder
end
function C.landRoot(): Folder
	return C.lib().folder(map, "City2Land") :: Folder
end
function C.own(parent: Instance, name: string): Folder
	return C.lib().folder(parent, name, true) :: Folder
end
function C.removed(name: string): Folder
	local r = ServerStorage:FindFirstChild("City2Removed")
	if not r then
		r = Instance.new("Folder")
		r.Name = "City2Removed"
		r.Parent = ServerStorage
	end
	return C.lib().folder(r, name) :: Folder
end

local MAT = Enum.Material
local V3 = Vector3.new
C.ROAD = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84) }
C.BARRIER = { Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = Color3.fromRGB(181, 181, 185) }
C.TUNNEL = { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = Color3.fromRGB(150, 148, 144) }
C.WALL = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(150, 148, 144) }
function C.with(base, more)
	local t = table.clone(base)
	for k, v in more do t[k] = v end
	return t
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = true
function C.groundY(x: number, z: number, from: number?): number?
	local r = workspace:Raycast(V3(x, from or 900, z), V3(0, -((from or 900) + 100), 0), params)
	return if r then r.Position.Y else nil
end

-- A street lamp in 3 parts (Pole, Head, Glow + one unshadowed SpotLight), the old highways' look; breakables.lua tags it.
local LAMP_DAY = Color3.fromRGB(190, 190, 184)
function C.lamp(parent: Instance, gnd: Vector3, inward: Vector3, o: { [string]: any }?): Model
	local L = C.lib()
	local opt = o or {}
	local h, arm, sink = opt.height or 30, opt.arm or 12, opt.sink or 1
	local m = Instance.new("Model")
	m.Name = opt.name or "HighwayLamp"
	local dir = V3(inward.X, 0, inward.Z).Unit
	L.part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = V3(h + sink, 0.9, 0.9),
		CFrame = CFrame.new(gnd + V3(0, (h - sink) / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = L.C.DarkMetal, CastShadow = false, Parent = m })
	local top = gnd + V3(0, h, 0)
	local tip = top + dir * (arm + 1.2)
	local cf = CFrame.lookAt((top + tip) / 2, tip)
	L.deco({ Name = "Head", Size = V3(1.5, 0.55, arm + 1.6), CFrame = cf, Material = MAT.Metal, Color = L.C.DarkMetal, Parent = m })
	local glow = L.deco({ Name = "Glow", Size = V3(1.3, 0.2, 3), CFrame = cf * CFrame.new(0, -0.38, -(arm + 1.6) / 2 + 1.6),
		Material = MAT.SmoothPlastic, Color = L.C.Lamp:Lerp(Color3.new(1, 1, 1), 0.35), Parent = m })
	local sp = Instance.new("SpotLight")
	sp.Face = Enum.NormalId.Bottom
	sp.Angle = 120
	sp.Range = 60
	sp.Brightness = opt.brightness or 9.41
	sp.Color = L.C.Lamp
	sp.Shadows = false
	sp.Parent = glow
	CollectionService:AddTag(sp, "NightLight")
	CollectionService:AddTag(glow, "NightLight")
	glow:SetAttribute("NightMaterial", glow.Material.Name)
	glow:SetAttribute("NightColor", glow.Color)
	glow:SetAttribute("NightTransparency", glow.Transparency)
	glow:SetAttribute("DayColor", LAMP_DAY)
	glow:SetAttribute("DayMaterial", "SmoothPlastic")
	m.Parent = parent
	return m
end
function C.count(inst: Instance): (number, number, number, number)
	local parts, lights, guis, n = 0, 0, 0, 0
	for _, d in inst:GetDescendants() do
		n += 1
		if d:IsA("BasePart") then parts += 1 elseif d:IsA("Light") then lights += 1 elseif d:IsA("SurfaceGui") then guis += 1 end
	end
	return parts, lights, guis, n
end
return C
