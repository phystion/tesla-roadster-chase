--!strict
--[[
	WorldQuiet (client presentation helper, 2026-10-23; first used by the lobby showcase, user:
	"make sure in intro title you dont hear any sounds in background in the menu"): fades every
	sound of the world out on THIS client and back in again, and leaves the screen's own sounds
	alone. Nothing replicates.

	  local q = WorldQuiet.new({ fadeOut = s, fadeIn = s })
	  q:start()            -- fade the world out: every world Sound now and each one that appears
	  q:stop(instant?)     -- fade it back in; then every Sound is back in its own SoundGroup
	  q:state() -> { on, level, sounds, groups }   (tests)

	World sound: any Sound in the workspace (traffic and player cars: engines, tyres, crashes,
	radios; the police and their sirens; characters; props; the map's ambience; anything a menu
	scene left behind) and the in-car radio copy (attribute Radio, in SoundService). Untouched:
	every other Sound in SoundService / PlayerGui (UISounds' clicks and hovers, the stings, the
	menu music).
	How: no Sound's Volume is written (the engine scripts write theirs every frame) and
	SettingsController's groups keep the volumes it gives them: each world Sound is moved into a
	"WorldQuiet" SoundGroup nested in the group it was in (nested groups multiply, so the settings'
	volume still applies) and only those nested groups fade (volume = level^2, an even-sounding
	fade). stop() fades them back to 1, then swaps every Sound back into its own group (the same
	level, so no step) and removes them. A Sound that leaves the world while it is quiet gets its
	own group back within PRUNE_EVERY s.
]]

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local WorldQuiet = {}
WorldQuiet.__index = WorldQuiet

local TAG = "WorldQuiet" -- the nested groups' name and attribute
local PRUNE_EVERY = 2 -- s between checks for Sounds that left the world

local function isWorld(s: Sound): boolean
	return s:IsDescendantOf(workspace) or s:GetAttribute("Radio") == true
end

-- Every Sound under root (one native query where the engine has it).
local function soundsIn(root: Instance): { Instance }
	local ok, list = pcall(function()
		return (root :: any):QueryDescendants("Sound")
	end)
	if ok and type(list) == "table" then
		return list
	end
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Sound") then
			table.insert(out, d)
		end
	end
	return out
end

function WorldQuiet.new(opts: any?)
	local o = opts or {}
	local self = setmetatable({}, WorldQuiet)
	self.fadeOut = o.fadeOut or 0.4
	self.fadeIn = o.fadeIn or 1
	self.on = false
	self.level = 1 -- 1 = the world as loud as ever, 0 = silent
	self.goal = 1
	self.own = {} :: { [Sound]: any } -- each quieted Sound -> its own SoundGroup (false: none)
	self.groups = {} :: { [Instance]: SoundGroup } -- its own group (SoundService: none) -> the nested one
	self.conns = {} :: { RBXScriptConnection }
	self.loop = nil :: RBXScriptConnection?
	self.pruneAt = 0
	self.warned = false
	return self
end

-- The nested group for Sounds whose own group is `own` (made on first use).
function WorldQuiet:_group(own: SoundGroup?): SoundGroup
	local key: Instance = own or SoundService
	local g = self.groups[key]
	if g and g.Parent == key then
		return g
	end
	local n = Instance.new("SoundGroup")
	n.Name = TAG
	n.Volume = self.level * self.level
	n:SetAttribute(TAG, true)
	n.Parent = key
	self.groups[key] = n
	return n
end

function WorldQuiet:_take(d: Instance)
	if not self.on or not d:IsA("Sound") then
		return
	end
	local s = d :: Sound
	if self.own[s] ~= nil or not s.Parent or not isWorld(s) then
		return
	end
	local own = s.SoundGroup
	if own and own:GetAttribute(TAG) ~= nil then
		return
	end
	self.own[s] = own or false
	s.SoundGroup = self:_group(own)
end

function WorldQuiet:_give(s: Sound)
	local own = self.own[s]
	self.own[s] = nil
	pcall(function()
		local cur = s.SoundGroup
		if cur and cur:GetAttribute(TAG) ~= nil then
			s.SoundGroup = if own then own else nil
		end
	end)
end

-- Everything back: each Sound in its own group, the nested groups gone, the loop off.
function WorldQuiet:_finish()
	for s in self.own do
		self:_give(s)
	end
	self.own = {}
	for _, g in self.groups do
		g:Destroy()
	end
	self.groups = {}
	if self.loop then
		self.loop:Disconnect()
		self.loop = nil
	end
end

function WorldQuiet:_step(dt: number)
	local goal = self.goal
	if self.level ~= goal then
		local time = if goal < self.level then self.fadeOut else self.fadeIn
		local step = if time > 0 then dt / time else 1
		self.level = if goal < self.level then math.max(goal, self.level - step) else math.min(goal, self.level + step)
		local v = self.level * self.level
		for _, g in self.groups do
			g.Volume = v
		end
	end
	if goal >= 1 and self.level >= 1 then
		self:_finish()
		return
	end
	local now = os.clock()
	if now >= self.pruneAt then
		self.pruneAt = now + PRUNE_EVERY
		for s in self.own do
			if not s.Parent or not isWorld(s) then
				self:_give(s)
			end
		end
	end
end

function WorldQuiet:_run()
	if self.loop then
		return
	end
	self.loop = RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(self._step, self, dt)
		if not ok and not self.warned then
			self.warned = true
			warn("[WorldQuiet] " .. tostring(err))
		end
	end)
end

function WorldQuiet:start()
	self.goal = 0
	if not self.on then
		self.on = true
		local function added(d: Instance)
			if d:IsA("Sound") then
				-- deferred: SettingsController puts a new Sound in its group first
				task.defer(function()
					self:_take(d)
				end)
			end
		end
		table.insert(self.conns, workspace.DescendantAdded:Connect(added))
		table.insert(self.conns, SoundService.DescendantAdded:Connect(added))
		for _, root in { workspace, SoundService } do
			for _, d in soundsIn(root) do
				self:_take(d)
			end
		end
	end
	self:_run()
end

function WorldQuiet:stop(instant: boolean?)
	if self.on then
		self.on = false
		for _, c in self.conns do
			c:Disconnect()
		end
		self.conns = {}
	end
	self.goal = 1
	if instant or (next(self.own) == nil and next(self.groups) == nil) then
		self.level = 1
		self:_finish()
	else
		self:_run()
	end
end

function WorldQuiet:state(): any
	local n, g = 0, 0
	for _ in self.own do
		n += 1
	end
	for _ in self.groups do
		g += 1
	end
	return { on = self.on, level = self.level, sounds = n, groups = g }
end

return WorldQuiet
