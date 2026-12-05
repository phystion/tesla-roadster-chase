-- ref-map-car/tools/survey.lua (READ ONLY): what is in this place that the kit must not clash with, its service
-- settings, and every script with its source (posted to tools/recv/<key>_scripts.json for the audit).
local G = ...
G.check("survey", true)
local out = {}
local function add(s) out[#out + 1] = s end

local function kids(svc, max)
	local t = {}
	for i, c in svc:GetChildren() do
		if i > (max or 40) then t[#t + 1] = "... +" .. (#svc:GetChildren() - (max or 40)) break end
		t[#t + 1] = c.Name .. ":" .. c.ClassName
	end
	return table.concat(t, ", ")
end
for _, name in { "Workspace", "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "Lighting", "MaterialService", "SoundService", "Teams" } do
	local s = game:GetService(name)
	add(name .. " (" .. #s:GetChildren() .. "): " .. kids(s, 30))
end
local SP = game:GetService("StarterPlayer")
add("StarterPlayer: " .. kids(SP))
for _, c in SP:GetChildren() do add("  " .. c.Name .. ": " .. kids(c)) end

local function prop(o, p)
	local ok, v = pcall(function() return o[p] end)
	return p .. "=" .. (if ok then tostring(v) else "?")
end
local t = {}
for _, p in { "CameraMode", "CameraMaxZoomDistance", "CameraMinZoomDistance", "DevComputerCameraMovementMode", "DevTouchCameraMovementMode", "DevComputerMovementMode", "DevTouchMovementMode", "CharacterWalkSpeed", "CharacterJumpPower", "CharacterJumpHeight", "CharacterUseJumpPower", "LoadCharacterAppearance", "EnableMouseLockOption", "AutoJumpEnabled", "HealthDisplayDistance", "NameDisplayDistance", "AvatarJointUpgrade" } do
	t[#t + 1] = prop(SP, p)
end
add("StarterPlayer props: " .. table.concat(t, " "))
local P = game:GetService("Players")
add("Players: " .. prop(P, "CharacterAutoLoads") .. " " .. prop(P, "RespawnTime") .. " " .. prop(P, "MaxPlayers"))
local W = workspace
t = {}
for _, p in { "Gravity", "FallenPartsDestroyHeight", "StreamingEnabled", "SignalBehavior", "PhysicsSteppingMethod", "RejectCharacterDeletions", "TouchesUseCollisionGroups", "MeshPartHeadsAndAccessories", "ModelStreamingBehavior", "FluidForces", "AvatarUnificationMode", "PrimalPhysicsSolver", "MoverConstraintRootBehavior", "PlayerCharacterDestroyBehavior", "SandboxedInstanceMode", "IKControlConstraintSupport" } do
	t[#t + 1] = prop(W, p)
end
add("Workspace props: " .. table.concat(t, " "))
local PS = game:GetService("PhysicsService")
t = {}
for _, g in PS:GetRegisteredCollisionGroups() do t[#t + 1] = g.name end
add("Collision groups: " .. table.concat(t, ", "))
add("workspace attrs: " .. G.json(W:GetAttributes()))
for _, n in { "Map", "Cars", "LocalTraffic", "LocalEffects", "Wrecks" } do
	local m = W:FindFirstChild(n)
	add("workspace." .. n .. ": " .. (if m then m.ClassName .. " children " .. #m:GetChildren() else "none"))
end
local RS = game:GetService("ReplicatedStorage")
for _, n in { "Shared", "Remotes", "RoadsterEscape" } do
	local m = RS:FindFirstChild(n)
	add("ReplicatedStorage." .. n .. ": " .. (if m then m.ClassName else "none"))
end
local CS = game:GetService("CollectionService")
t = {}
for _, tag in CS:GetAllTags() do t[#t + 1] = tag .. "=" .. #CS:GetTagged(tag) end
add("tags: " .. table.concat(t, ", "))

-- spawns, seats, humanoids, terrain
local spawns, seats, vseats, hums, tools = {}, 0, 0, 0, 0
local scripts = {}
local function visit(root)
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			local okS, src = pcall(function() return d.Source end)
			local en = nil
			if d:IsA("BaseScript") then
				local okE, e = pcall(function() return d.Enabled end)
				en = okE and e
			end
			local rc = nil
			pcall(function() rc = d.RunContext.Name end)
			scripts[#scripts + 1] = { path = d:GetFullName(), class = d.ClassName, enabled = en, runContext = rc, source = if okS then src else "<unreadable>" }
		elseif d:IsA("SpawnLocation") then
			spawns[#spawns + 1] = d:GetFullName() .. " @" .. tostring(d.Position) .. " en=" .. tostring(d.Enabled)
		elseif d:IsA("VehicleSeat") then
			vseats += 1
		elseif d:IsA("Seat") then
			seats += 1
		elseif d:IsA("Humanoid") then
			hums += 1
		elseif d:IsA("Tool") then
			tools += 1
		end
	end
end
for _, name in { "Workspace", "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "Lighting", "MaterialService", "SoundService", "Teams", "Chat", "TextChatService" } do
	local ok, s = pcall(function() return game:GetService(name) end)
	if ok and s then visit(s) end
end
add("SpawnLocations (" .. #spawns .. "): " .. table.concat(spawns, " | "))
add(("Seats %d, VehicleSeats %d, Humanoids %d, Tools %d"):format(seats, vseats, hums, tools))
local okT, cells = pcall(function() return W.Terrain:CountCells() end)
add("Terrain cells: " .. tostring(okT and cells))
add("Scripts (" .. #scripts .. "):")
for _, s in scripts do
	add(("  %s [%s en=%s rc=%s] %d bytes"):format(s.path, s.class, tostring(s.enabled), tostring(s.runContext), #s.source))
end
local okP, err = pcall(G.post, G.key .. "_scripts.json", G.json(scripts))
add("posted scripts: " .. tostring(okP) .. " " .. tostring(err))
return table.concat(out, "\n")
