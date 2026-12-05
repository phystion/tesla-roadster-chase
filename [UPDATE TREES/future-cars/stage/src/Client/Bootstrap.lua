--!strict
-- Bootstrap (client): the only client entry point. Loads every module under
-- Controllers and UI, runs :Init() on all, then :Start() on all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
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
collect(script.Parent:WaitForChild("Controllers"))
collect(script.Parent:WaitForChild("UI"))

local loaded: { { name: string, mod: any } } = {}
for _, m in modules do
	local ok, result = pcall(require, m)
	if ok then
		table.insert(loaded, { name = m.Name, mod = result })
	else
		warn("[Bootstrap] failed to load", m.Name, result)
	end
end

for _, entry in loaded do
	if type(entry.mod) == "table" and entry.mod.Init then
		local ok, err = pcall(entry.mod.Init, entry.mod)
		if not ok then
			warn("[Bootstrap] Init failed", entry.name, err)
		end
	end
end

for _, entry in loaded do
	if type(entry.mod) == "table" and entry.mod.Start then
		task.spawn(function()
			local ok, err = pcall(entry.mod.Start, entry.mod)
			if not ok then
				warn("[Bootstrap] Start failed", entry.name, err)
			end
		end)
	end
end
