--!strict
--[[
	LocalHide (client presentation helper, 2026-10-23, first used by the lobby showcase): hides
	instances on THIS client only and puts them back exactly. Nothing replicates; the server and
	the other players see no change.

	  local h = LocalHide.new()
	  h:container(inst)            -- inst and every descendant, now and later (DescendantAdded)
	  h:watch(parent, name)        -- container(parent[name]) once it exists
	  h:characters()               -- every player's character (respawns and new players too)
	  h:step(n)                    -- re-hide up to n entries that another script showed again
	  h:restore()                  -- everything back, connections dropped
	  h:count() -> number          -- entries held (tests)

	"Hidden" per class: BasePart / Decal (Texture) LocalTransparencyModifier 1; SurfaceGui /
	BillboardGui, Light, ParticleEmitter, Beam, Trail, Fire, Smoke, Sparkles Enabled false; Sound
	Volume 0 (set once, never fought over: engine scripts write it every frame); Humanoid
	DisplayDistanceType None (no name over the head).
	Other scripts write some of these too (CarVisualController's LOD, DriverPoseController's seated
	bodies, OnFootController's first person): step() puts the hidden value back and keeps the value
	they wrote as the one to restore, so restore() leaves what they last wanted. An instance that
	leaves and comes back (a police visual parked out of the workspace) keeps its first saved value.
]]

local Players = game:GetService("Players")

local LocalHide = {}
LocalHide.__index = LocalHide

local PROP = { ltm = "LocalTransparencyModifier", enabled = "Enabled", volume = "Volume", name = "DisplayDistanceType" }
local HIDDEN: { [string]: any } = { ltm = 1, enabled = false, volume = 0, name = Enum.HumanoidDisplayDistanceType.None }

local function kindOf(d: Instance): string?
	if d:IsA("BasePart") or d:IsA("Decal") then
		return "ltm"
	elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam")
		or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
		return "enabled"
	elseif d:IsA("Sound") then
		return "volume"
	elseif d:IsA("Humanoid") then
		return "name"
	end
	return nil
end

function LocalHide.new()
	local self = setmetatable({}, LocalHide)
	self.saved = {} :: { [Instance]: any }
	self.kinds = {} :: { [Instance]: string }
	self.list = {} :: { Instance }
	self.cursor = 1
	self.conns = {} :: { RBXScriptConnection }
	self.watched = {} :: { [Instance]: boolean }
	self.active = true
	return self
end

function LocalHide:hide(d: Instance)
	local k = kindOf(d)
	if not k then
		return
	end
	local prop = PROP[k]
	if self.saved[d] == nil then
		local ok, v = pcall(function()
			return (d :: any)[prop]
		end)
		if not ok or v == nil then
			return
		end
		self.saved[d] = v
		self.kinds[d] = k
		table.insert(self.list, d)
	end
	pcall(function()
		(d :: any)[prop] = HIDDEN[k]
	end)
end

function LocalHide:container(root: Instance)
	if not self.active or self.watched[root] then
		return
	end
	self.watched[root] = true
	self:hide(root)
	for _, d in root:GetDescendants() do
		self:hide(d)
	end
	table.insert(self.conns, root.DescendantAdded:Connect(function(d)
		if self.active then
			self:hide(d)
		end
	end))
end

function LocalHide:watch(parent: Instance?, name: string)
	if not parent or not self.active then
		return
	end
	local found = parent:FindFirstChild(name)
	if found then
		self:container(found)
	end
	-- (re)created later: hide that one too
	table.insert(self.conns, parent.ChildAdded:Connect(function(c)
		if self.active and c.Name == name then
			self:container(c)
		end
	end))
end

function LocalHide:characters()
	local function onChar(char: Model)
		self:container(char)
	end
	local function onPlayer(plr: Player)
		if plr.Character then
			onChar(plr.Character)
		end
		table.insert(self.conns, plr.CharacterAdded:Connect(function(char)
			if self.active then
				onChar(char)
			end
		end))
	end
	for _, plr in Players:GetPlayers() do
		onPlayer(plr)
	end
	table.insert(self.conns, Players.PlayerAdded:Connect(function(plr)
		if self.active then
			onPlayer(plr)
		end
	end))
end

-- Round-robin: up to n entries per call; returns how many had been shown again.
function LocalHide:step(n: number): number
	local list = self.list
	local count = #list
	if count == 0 or not self.active then
		return 0
	end
	local fixed = 0
	for _ = 1, math.min(n, count) do
		if self.cursor > count then
			self.cursor = 1
		end
		local d = list[self.cursor]
		self.cursor += 1
		local k = self.kinds[d]
		if k ~= "volume" and d.Parent then
			local prop = PROP[k]
			local v = (d :: any)[prop]
			if v ~= HIDDEN[k] then
				self.saved[d] = v -- what that script wants now: restore() gives it back
				;(d :: any)[prop] = HIDDEN[k]
				fixed += 1
			end
		end
	end
	return fixed
end

function LocalHide:restore()
	self.active = false
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	for d, v in self.saved do
		local k = self.kinds[d]
		pcall(function()
			(d :: any)[PROP[k]] = v
		end)
	end
	self.saved, self.kinds, self.list, self.watched, self.cursor = {}, {}, {}, {}, 1
end

function LocalHide:count(): number
	return #self.list
end

return LocalHide
