--!strict
-- DataService: the one owner of saved player data (ProfileStore). Every other
-- service reads and changes a save only through here. Fields the HUD shows all
-- the time are mirrored onto Player attributes (they replicate for free); the
-- rest goes to the owning client as a ProfileUpdate snapshot when it changes.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(ServerScriptService:WaitForChild("Lib"):WaitForChild("ProfileStore"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local DataService = {}

-- Never rename or reuse a key: saved profiles carry them forever.
local TEMPLATE = {
	Coins = 0,
	XP = 0,
	TutorialDone = false,
	Car = "RangeRover",
	Owned = {}, -- shop item id -> true
	DailyDay = 0, -- days claimed in the current streak
	DailyLast = 0, -- os.time() of the last claim
	PassClaimed = {}, -- tostring(level) -> true
	Settings = { Music = 0.6, Sfx = 0.8, Bumps = true, Hints = true },
	Stats = { Rides = 0, Stars = 0, FirstPlaces = 0, ShowWins = 0, BestStars = 0, Looks = 0 },
}

local store = ProfileStore.New("DivaRoadtrip_v1", TEMPLATE)
local profiles: { [Player]: any } = {}
local waiting: { [Player]: { thread } } = {}
local loadedListeners: { (Player, any) -> () } = {}
local changedListeners: { (Player, any) -> () } = {}

local function snapshot(data)
	local level, into, need = Config.levelFromXP(data.XP)
	return {
		coins = data.Coins,
		xp = data.XP,
		level = level,
		xpInto = into,
		xpNeed = need,
		title = Config.titleFor(level),
		tutorialDone = data.TutorialDone,
		car = data.Car,
		owned = data.Owned,
		daily = { day = data.DailyDay, last = data.DailyLast, now = os.time() },
		pass = data.PassClaimed,
		settings = data.Settings,
		stats = data.Stats,
	}
end

local function mirror(player: Player, data)
	local level, into, need = Config.levelFromXP(data.XP)
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Level", level)
	player:SetAttribute("XPInto", into)
	player:SetAttribute("XPNeed", need)
	player:SetAttribute("Title", Config.titleFor(level))
	player:SetAttribute("Car", data.Car)
	player:SetAttribute("TutorialDone", data.TutorialDone)
end

local function pushed(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	mirror(player, profile.Data)
	Net.fire(player, "ProfileUpdate", snapshot(profile.Data))
	for _, fn in changedListeners do
		task.spawn(fn, player, profile.Data)
	end
end

-- Runs `fn(player, data)` for every profile as it loads (and for ones already loaded).
function DataService:OnLoaded(fn: (Player, any) -> ())
	table.insert(loadedListeners, fn)
	for player, profile in profiles do
		task.spawn(fn, player, profile.Data)
	end
end

-- Runs `fn(player, data)` after any change made through Update.
function DataService:OnChanged(fn: (Player, any) -> ())
	table.insert(changedListeners, fn)
end

-- Non-yielding: the save if it is loaded, else nil.
function DataService:Peek(player: Player): any?
	local p = profiles[player]
	return p and p.Data
end

-- The one awaitable accessor: yields until the save loads (or `timeout`).
function DataService:Get(player: Player, timeout: number?): any?
	local p = profiles[player]
	if p then
		return p.Data
	end
	if not player.Parent then
		return nil
	end
	local list = waiting[player]
	if not list then
		list = {}
		waiting[player] = list
	end
	local thread = coroutine.running()
	table.insert(list, thread)
	local timedOut = false
	local delayed = task.delay(timeout or 15, function()
		timedOut = true
		local l = waiting[player]
		if l then
			local i = table.find(l, thread)
			if i then
				table.remove(l, i)
				task.spawn(thread)
			end
		end
	end)
	coroutine.yield()
	if not timedOut then
		task.cancel(delayed)
	end
	local loaded = profiles[player]
	if not loaded then
		warn(("[DataService] save for %s not ready"):format(player.Name))
		return nil
	end
	return loaded.Data
end

-- Changes a save. `fn` gets the data table; mirrors + snapshot go out after.
function DataService:Update(player: Player, fn: (any) -> ()): boolean
	local p = profiles[player]
	if not p then
		return false
	end
	fn(p.Data)
	pushed(player)
	return true
end

-- Coins + XP with a level-up toast. Returns the new level if it went up.
function DataService:Reward(player: Player, coins: number, xp: number, reason: string?): number?
	local before = 0
	local after = 0
	local ok = self:Update(player, function(d)
		before = Config.levelFromXP(d.XP)
		d.Coins = math.max(0, d.Coins + math.floor(coins))
		d.XP += math.max(0, math.floor(xp))
		after = Config.levelFromXP(d.XP)
	end)
	if not ok then
		return nil
	end
	if after > before then
		Net.fire(player, "Notify", "LevelUp", ("Level %d! %s"):format(after, Config.titleFor(after)))
		return after
	end
	return nil
end

function DataService:Spend(player: Player, coins: number): boolean
	local d = self:Peek(player)
	if not d or d.Coins < coins then
		return false
	end
	return self:Update(player, function(data)
		data.Coins -= coins
	end)
end

function DataService:Owns(player: Player, itemId: string): boolean
	local d = self:Peek(player)
	return d ~= nil and d.Owned[itemId] == true
end

function DataService:Snapshot(player: Player)
	local d = self:Peek(player)
	return d and snapshot(d)
end

local function onPlayer(player: Player)
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		-- another server holds the session or the store is down: try again on rejoin
		player:Kick("Your save couldn't load. Please rejoin!")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your save was opened somewhere else. Please rejoin!")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	pushed(player)
	local list = waiting[player]
	waiting[player] = nil
	if list then
		for _, t in list do
			task.spawn(t)
		end
	end
	for _, fn in loadedListeners do
		task.spawn(fn, player, profile.Data)
	end
end

function DataService:Init()
	Net.handle("GetProfile", function(player)
		return self:Snapshot(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		profiles[player] = nil
		local list = waiting[player]
		waiting[player] = nil
		if list then
			for _, t in list do
				task.spawn(t)
			end
		end
		if profile then
			profile:EndSession()
		end
	end)
end

function DataService:Start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
end

return DataService
