--!strict
-- Bootstrap (client, RoadsterKit): the game's client entry point (src/Client/Bootstrap.lua: load every module under
-- Controllers and UI, :Init() on all, then :Start() on all), run from ReplicatedStorage.RoadsterKitClient as a Script
-- with RunContext Client, so it also starts for players who were in before the kit was deployed.
-- The one addition: it first waits until the whole kit has replicated (the Loader writes the instance counts on the
-- two folders), since modules arriving over the network come in pieces.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

if not Players.LocalPlayer then
	return
end

local root = script.Parent :: Instance
local shared = ReplicatedStorage:WaitForChild("Shared")

local function waitFor(folder: Instance)
	local t0 = os.clock()
	while os.clock() - t0 < 60 do
		local want = folder:GetAttribute("KitInstances")
		if type(want) == "number" and #folder:GetDescendants() >= want then
			return
		end
		task.wait(0.1)
	end
	warn("[RoadsterKit] " .. folder.Name .. " did not arrive whole; starting with what is here")
end
waitFor(shared)
waitFor(root)

local Net = require(shared:WaitForChild("Net")) :: any
Net.init()

local modules: { ModuleScript } = {}
local function collect(folder: Instance)
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		elseif child:IsA("Folder") then
			collect(child)
		end
	end
end
collect(root:WaitForChild("Controllers"))
collect(root:WaitForChild("UI"))

local loaded: { { name: string, mod: any } } = {}
for _, m in modules do
	local ok, result = pcall(require, m)
	if ok then
		table.insert(loaded, { name = m.Name, mod = result })
	else
		warn("[RoadsterKit] failed to load", m.Name, result)
	end
end

for _, entry in loaded do
	if type(entry.mod) == "table" and entry.mod.Init then
		local ok, err = pcall(entry.mod.Init, entry.mod)
		if not ok then
			warn("[RoadsterKit] Init failed", entry.name, err)
		end
	end
end

for _, entry in loaded do
	if type(entry.mod) == "table" and entry.mod.Start then
		task.spawn(function()
			local ok, err = pcall(entry.mod.Start, entry.mod)
			if not ok then
				warn("[RoadsterKit] Start failed", entry.name, err)
			end
		end)
	end
end
