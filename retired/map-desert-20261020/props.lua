-- build/map/props.lua: loads the vetted Creator Store props into ServerStorage.MapProps.
-- Every asset was checked with get_asset_details (creator verified, free, hasScripts = false)
-- before being listed here. Loading strips every script, PackageLink, Camera and Weld anyway,
-- anchors everything and turns collision off (props are decoration; the world is the road).
-- Map builders clone from ServerStorage.MapProps by key.

local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()

local ASSETS = {
	-- key = { id, creator, note }
	Palm = { 10354687850, "LoucDu44", "Low Poly Palm Tree, 9 MeshParts" },
	PalmSimple = { 1436325105, "LegendaryFrosts", "Palm Tree (Low-Poly), 2 MeshParts" },
	Cactus = { 5074211161, "Exp_p", "Low-Poly Cactus, 1 MeshPart" },
	Cactuses = { 16995096640, "Perfectuary", "Cactuses (saguaro group), 3 MeshParts" },
	Rocks = { 10730751733, "sshhhh6408", "Desert Rocks Pack, 15 MeshParts" },
}

local STRIP = {
	Script = true, LocalScript = true, ModuleScript = true, PackageLink = true,
	Camera = true, Weld = true, WeldConstraint = true, ManualWeld = true, Motor6D = true,
	Sound = true, ClickDetector = true, ProximityPrompt = true, BodyMover = true,
}

local folder = ServerStorage:FindFirstChild("MapProps")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "MapProps"
	folder.Parent = ServerStorage
end

local report = {}
for key, info in ASSETS do
	local old = folder:FindFirstChild(key)
	if old then
		old:Destroy()
	end
	local ok, objs = pcall(function()
		return game:GetObjects("rbxassetid://" .. info[1])
	end)
	if not ok or not objs[1] then
		table.insert(report, key .. " FAILED " .. tostring(objs))
		continue
	end
	local root = objs[1]
	for i = 2, #objs do
		objs[i]:Destroy()
	end
	local stripped = 0
	for _, d in root:GetDescendants() do
		if STRIP[d.ClassName] or d:IsA("LuaSourceContainer") or d:IsA("JointInstance") then
			d:Destroy()
			stripped += 1
		end
	end
	-- no studs: Smooth faces, no Studs variants, no decals/textures
	local s = L.sanitize(root)
	stripped += s.decals + s.scripts
	local parts = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = true
			parts += 1
		end
	end
	if root:IsA("Model") and not root.PrimaryPart then
		local biggest, vol = nil, -1
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and d.Size.X * d.Size.Y * d.Size.Z > vol then
				biggest, vol = d, d.Size.X * d.Size.Y * d.Size.Z
			end
		end
		root.PrimaryPart = biggest
	end
	root.Name = key
	root:SetAttribute("AssetId", info[1])
	root:SetAttribute("Creator", info[2])
	root.Parent = folder
	table.insert(report, string.format("%s id=%d by %s parts=%d stripped=%d", key, info[1], info[2], parts, stripped))
end
return table.concat(report, "\n")
