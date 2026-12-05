-- ref-map-car/tools/mapstep.lua: the per-map step, outside the package (edit mode). Data: maps.lua, by place name.
--   R.start("tools/mapstep.lua", { mode = "dry" | "apply", noSpawn = true? })   (noSpawn: only the scripts and settings)
--   * one RoadsterSpawn part in Workspace on the measured spot (tagged RoadsterKit; the kit hides it at run time). In
--     the editor it is a see-through cyan slab the size of the car with its front face marked: move / turn it by hand.
--   * kit settings (attributes on ServerScriptService.RoadsterKit) only where the kit's own guess is wrong
--   * the map's own scripts that are a backdoor risk or fight the car: Enabled = false + attributes RoadsterKitDisabled,
--     RoadsterKitWasEnabled, RoadsterKitWhy on each. tools/uninstall.lua puts them back.
local G, opts = ...
opts = opts or {}
local mode = opts.mode or "dry"
G.check("mapstep", mode ~= "apply")
local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local TAG = G.TAG

local maps = G.load("maps.lua")
local entry = maps[game.Name]
assert(entry, "maps.lua has no entry for '" .. game.Name .. "' (a new map needs none: drop a part named RoadsterSpawn where you want the car)")

local function byNames(names)
	local cur = game:GetService(names[1])
	for i = 2, #names do
		cur = cur and cur:FindFirstChild(names[i])
	end
	return cur
end

local out = {}
local function add(s)
	out[#out + 1] = s
end
local kit = game:GetService("ServerScriptService"):FindFirstChild("RoadsterKit")
add(("%s: kit %s; spawn %s look %s"):format(game.Name, kit and "installed" or "NOT installed", tostring(entry.spawn.pos), tostring(entry.spawn.look)))
for _, d in entry.disable do
	local s = byNames(d.path)
	add(("  disable %s: %s"):format(table.concat(d.path, "."), s and (s.ClassName .. " Enabled=" .. tostring(s.Enabled) .. " ours=" .. tostring(s:GetAttribute("RoadsterKitDisabled"))) or "NOT FOUND"))
end
for k, v in entry.settings do
	add(("  setting %s = %s"):format(k, tostring(v)))
end
if mode ~= "apply" then
	return table.concat(out, "\n")
end
assert(kit and CollectionService:HasTag(kit, TAG), "install the kit first (tools/install.lua)")
for _, d in entry.disable do
	local s = byNames(d.path)
	assert(s and s:IsA("BaseScript"), "script to disable not found: " .. table.concat(d.path, "."))
end

CHS:SetWaypoint("Before RoadsterKit map step (ref-map-car)")
-- the spawn part (ours from an earlier run is replaced; a RoadsterSpawn the user made is left alone)
for _, inst in CollectionService:GetTagged(TAG) do
	if inst:IsA("BasePart") and inst.Name == "RoadsterSpawn" then
		inst:Destroy()
	end
end
if not opts.noSpawn then
	local look = Vector3.new(entry.spawn.look.X, 0, entry.spawn.look.Z).Unit
	local p = Instance.new("Part")
	p.Name = "RoadsterSpawn"
	p.Size = Vector3.new(8, 1, 17)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Color = Color3.fromRGB(95, 227, 255)
	p.Transparency = 0.5
	p.CFrame = CFrame.lookAt(entry.spawn.pos + Vector3.new(0, 1.5, 0), entry.spawn.pos + Vector3.new(0, 1.5, 0) + look)
	local d = Instance.new("Decal") -- the front face (the car's nose)
	d.Name = "Front"
	d.Face = Enum.NormalId.Front
	d.Texture = "rbxasset://textures/ui/Controls/DefaultController/DPadUp.png"
	d.Parent = p
	p:SetAttribute("Where", entry.where)
	CollectionService:AddTag(p, TAG)
	p.Parent = workspace
end

for k, v in entry.settings do
	kit:SetAttribute(k, v)
end
for _, dd in entry.disable do
	local s = byNames(dd.path)
	if s:GetAttribute("RoadsterKitDisabled") ~= true then
		s:SetAttribute("RoadsterKitWasEnabled", s.Enabled)
		s:SetAttribute("RoadsterKitDisabled", true)
	end
	s:SetAttribute("RoadsterKitWhy", dd.why)
	s.Enabled = false
end
CHS:SetWaypoint("RoadsterKit map step (ref-map-car): RoadsterSpawn part, unsafe map scripts off")
add("APPLIED" .. (if opts.noSpawn then " (no spawn part)" else "") .. "; tagged instances " .. #CollectionService:GetTagged(TAG))
for _, dd in entry.disable do
	local s = byNames(dd.path)
	add(("  %s Enabled=%s was=%s"):format(table.concat(dd.path, "."), tostring(s.Enabled), tostring(s:GetAttribute("RoadsterKitWasEnabled"))))
end
return table.concat(out, "\n")
