--!strict
-- RoleService (2026-11-09): the server gives roles by Roblox UserId (Shared/Roles). As a player joins it sets the
-- player attribute Tester = true for a UserId in Roles.Testers; anyone else gets nothing (an attribute only the
-- server writes: a client setting it on itself changes only its own screen). The names show it (CrewNametagController,
-- CarVisualController, CrewPanel).
-- Studio only (never in a live server: RunService:IsStudio()): Workspace attribute "StudioTesters" = UserIds
-- ("79943553" or "1,2,3") makes those players testers while it is set, to look at the role in a play test without
-- putting anyone in the list; clearing it gives them back what the list says.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Roles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Roles"))

local RoleService = {}

local STUDIO = RunService:IsStudio()

local function studioIds(): { [number]: boolean }
	local out = {}
	if not STUDIO then
		return out
	end
	local v = workspace:GetAttribute(Roles.Tester.StudioAttr)
	if type(v) == "number" then
		out[v] = true
	elseif type(v) == "string" then
		for s in string.gmatch(v, "%d+") do
			out[tonumber(s) :: number] = true
		end
	end
	return out
end

-- Is this player a tester (the list, or in Studio the override)?
function RoleService.isTester(p: Player): boolean
	return Roles.isTesterId(p.UserId) or studioIds()[p.UserId] == true
end

local function apply(p: Player)
	local want = if RoleService.isTester(p) then true else nil
	if p:GetAttribute(Roles.Tester.Attr) ~= want then
		p:SetAttribute(Roles.Tester.Attr, want)
	end
end

function RoleService:Init() end

function RoleService:Start()
	Players.PlayerAdded:Connect(apply)
	for _, p in Players:GetPlayers() do
		apply(p)
	end
	if STUDIO then
		workspace:GetAttributeChangedSignal(Roles.Tester.StudioAttr):Connect(function()
			for _, p in Players:GetPlayers() do
				apply(p)
			end
		end)
	end
end

return RoleService
