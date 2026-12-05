-- ref-map-car/tools/uninstall.lua: take the kit out of the place this Studio has open (edit mode).
--   R.start("tools/uninstall.lua", { mode = "dry" | "uninstall" })
-- By hand it is: delete ServerScriptService.RoadsterKit (and any RoadsterSpawn part). This tool does the same for
-- everything carrying the CollectionService tag "RoadsterKit" (the folder, the spawn parts tools/mapstep.lua placed)
-- and also re-enables the map scripts mapstep switched off (each to the Enabled it had: attribute
-- RoadsterKitWasEnabled; the three RoadsterKit* attributes go). The kit changes nothing else in a saved place.
local G, opts = ...
opts = opts or {}
local mode = opts.mode or "dry"
G.check("uninstall", mode ~= "uninstall")

local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local TAG = G.TAG

local out = {}
local function add(s)
	out[#out + 1] = s
end

local tops = {}
for _, inst in CollectionService:GetTagged(TAG) do
	local top = true
	local p = inst.Parent
	while p and p ~= game do
		if CollectionService:HasTag(p, TAG) then
			top = false
			break
		end
		p = p.Parent
	end
	if top and inst.Parent then
		tops[#tops + 1] = inst
	end
end

local disabled = {}
for _, svcName in { "Workspace", "ServerScriptService", "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "StarterPack", "StarterPlayer", "ServerStorage", "Lighting" } do
	for _, d in game:GetService(svcName):GetDescendants() do
		if d:IsA("BaseScript") and d:GetAttribute("RoadsterKitDisabled") == true then
			disabled[#disabled + 1] = d
		end
	end
end

add(("%s: %d tagged top-level instances, %d scripts to re-enable"):format(game.Name, #tops, #disabled))
for _, t in tops do
	add("  remove " .. t:GetFullName() .. " (+" .. #t:GetDescendants() .. ")")
end
for _, s in disabled do
	add("  re-enable " .. s:GetFullName() .. " -> Enabled = " .. tostring(s:GetAttribute("RoadsterKitWasEnabled")))
end
if mode ~= "uninstall" then
	return table.concat(out, "\n")
end

CHS:SetWaypoint("Before RoadsterKit uninstall (ref-map-car)")
for _, s in disabled do
	local was = s:GetAttribute("RoadsterKitWasEnabled")
	s.Enabled = was ~= false
	s:SetAttribute("RoadsterKitDisabled", nil)
	s:SetAttribute("RoadsterKitWasEnabled", nil)
	s:SetAttribute("RoadsterKitWhy", nil)
end
for _, t in tops do
	t:Destroy()
end
CHS:SetWaypoint("RoadsterKit uninstalled (ref-map-car)")
add(("UNINSTALLED: tagged instances left %d"):format(#CollectionService:GetTagged(TAG)))
return table.concat(out, "\n")
