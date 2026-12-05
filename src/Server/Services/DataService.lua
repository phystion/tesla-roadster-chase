--!strict
-- DataService: player profiles. Session-locked DataStore saves with bounded load and
-- save retries (ported from the endless-runner server).
-- Live: DataStore STORE_NAME, key "p_<UserId>", value { version = 1, profile, session = { token,
-- expires } } (the session lock; NEVER rename the store: that would wipe every player).
-- Studio never touches the live store. Set one of these attributes on this module before Play:
--   TestStore = "<name containing TEST>"  a real DataStore just for tests (needs Studio API access)
--   MockDataStore = true                  an in-memory store that stores JSON like a DataStore;
--                                         MockSeed = JSON { [key] = record } preloads it,
--                                         MockFailures = N fails the next N calls, MockLatency delays
-- With neither, Studio profiles last one session. Studio test hooks: testSave, testRejoin
-- (leave + join again, optionally over a seeded record), testRecord (the stored record).
-- The chase board (2026-10-28, LeaderboardService) is an OrderedDataStore with the same Studio rules:
-- "<TestStore>_BestChase" with TestStore, else in memory (MockBoard = JSON { ["<UserId>"] = dollars }). Roblox's own
-- player list reads the live one for its FRIENDS / GLOBAL tabs once it is registered in Creator Hub.
-- A profile that could not be loaded is never saved (a temporary session), and loading keeps
-- whatever this build can't read (fields of a service that failed to load, a newer build's
-- fields and items) instead of resetting it.
-- The only way cash goes up is DataService:addCash, called by server services.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ProgressConfig = require(Shared.ProgressConfig)
local ChaseConfig = require(Shared.ChaseConfig)
local Net = require(Shared.Net)

local DataService = {}

local STORE_NAME = "RoadsterEscapeOpen_v1"
local LOAD_ATTEMPTS = 5
-- A profile another server still holds is retried this long (a leaving player's release save
-- can take ~40 s when DataStores are slow) before falling back to a temporary session.
-- SAVE LOCK WAIT 2026-11-28 (60 until then; user, of the #1 player after a publish: "they lost all upgrades, admin abuse items,
-- and 23 million dollars"): a lock lives LOCK_SECONDS (180) after its server last refreshed it. A server that is shut down
-- without its release save (a publish that restarts servers) leaves the lock held that long, and a player who rejoined at once
-- waited only 60 s, got a TEMPORARY session with an empty profile and took it for a wipe (his save was whole all along). Now a
-- new server waits the lock OUT (its whole life + a margin), so the real save loads; LOCK_NOTICE s into the wait the player is
-- told once what is happening.
local LOCK_SECONDS = 180
local LOCK_WAIT = LOCK_SECONDS + 20
local LOCK_NOTICE = 8
local AUTOSAVE_SECONDS = 60
local MAX_CASH = 1e12
-- largest single addCash credit (a sanity cap). 1e6 until 2026-11-05: a long INSANE chase's pot passes that (about 30 minutes with the cash
-- passes), and the rest was lost when it was paid
local MAX_CREDIT = 1e8
local isStudio = RunService:IsStudio()
local closing = false
local releasing = 0

type Session = {
	token: string,
	profile: any,
	loaded: boolean,
	persistent: boolean,
	saving: boolean,
	releasing: boolean,
	storageNotice: string?,
	ready: { (any) -> () },
}

local sessions: { [Player]: Session } = {}
local sanitizers: { { fn: (any, any) -> (), owner: string } } = {}
local readyListeners: { (Player, any) -> () } = {}
local releaseHooks: { (Player) -> () } = {}

-- Top-level profile fields other services validate (DataService:addSanitizer), by owner module.
-- If the owner's sanitizer did not run (its module failed to load) or errored, the stored value
-- is kept as it was instead of being reset to the default and saved over the real data. Add a
-- row here when a service starts owning a new field.
local FIELD_OWNERS: { [string]: string } = {
	receipts = "ShopService", crates = "ShopService", freeReward = "ShopService",
	passes = "ShopService", starterPack = "ShopService", firstJoin = "ShopService",
	daily = "ProgressionService", life = "ProgressionService", career = "ProgressionService",
	careerProg = "ProgressionService", starter = "ProgressionService", quests = "ProgressionService",
	careerMetric = "ProgressionService", invite = "ProgressionService",
	tutorial = "TutorialService",
	crew = "CrewService", codes = "CodeService", -- crews + reward codes (ported 2026-11-06 from the cops reward timer local copy)
	missions = "MissionService", -- (heist) { done, last, best } per mission id
	raceBest = "RaceService", -- (races) { [trackId] = ms }, the best time per map
	raceFarm = "RaceService", -- (races) { n, t }: custom-race repeats (the pay decay)
	cashBoost = "CashBoostService", -- (2026-11-07, reward codes) { mult, left }: a timed cash boost and the seconds of play it has left
	skydive = "SkydiveService", -- SKYDIVE 2026-11-22: { chute, dives, best, hint }: Cloud Nine's parachute (bought once) and the dives
	activities = "ActivityService", -- ACTIVITIES 2026-11-23 (contract G2): { v, best, runs, first, farm, hour }: the things to do with the car
}
-- settings keys DataService validates itself (the rest come from ProgressConfig.Settings)
local OWN_SETTINGS = { camera = true, radioStation = true, radioVolume = true, musicOn = true, police = true, radioV = true }

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

local function integer(n: any, low: number, high: number): number
	if not finite(n) then
		return low
	end
	return math.clamp(math.floor(n), low, high)
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

-- A deep copy a DataStore can hold: a non-finite number (NaN / inf from a bug anywhere) becomes 0
-- and values a DataStore can't store (functions, Instances, other userdata) are dropped, so one
-- bad value never makes every later save of the profile fail.
local scrubbed = 0
local function persistable(value: any, depth: number): any
	local t = type(value)
	if t == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			scrubbed += 1
			return 0
		end
		return value
	elseif t == "string" or t == "boolean" then
		return value
	elseif t == "table" and depth < 16 then
		local result = {}
		for k, item in value do
			local kt = type(k)
			if kt == "string" or kt == "number" then
				result[k] = persistable(item, depth + 1)
			end
		end
		return result
	end
	if value ~= nil then
		scrubbed += 1
	end
	return nil
end

local function mockStore()
	-- each record is kept as JSON, like a real DataStore (so encoding problems show up in Studio)
	local data: { [string]: string } = {}
	local seed = script:GetAttribute("MockSeed")
	if type(seed) == "string" and seed ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, seed)
		if ok and type(decoded) == "table" then
			for k, record in decoded do
				data[k] = HttpService:JSONEncode(record)
			end
		else
			warn("[DataService] MockSeed is not valid JSON")
		end
	end
	return {
		-- (2026-11-28: a plain read, as the live store has: load's look before its first write)
		GetAsync = function(_, key: string)
			local stored = data[key]
			return if stored then HttpService:JSONDecode(stored) else nil
		end,
		UpdateAsync = function(_, key: string, transform: (any) -> any)
			task.wait(script:GetAttribute("MockLatency") or 0.05)
			local failures = script:GetAttribute("MockFailures") or 0
			if failures > 0 then
				script:SetAttribute("MockFailures", failures - 1)
				error("mock DataStore failure", 0)
			end
			local stored = data[key]
			local result = transform(if stored then HttpService:JSONDecode(stored) else nil)
			if result == nil then
				return nil
			end
			data[key] = HttpService:JSONEncode(result)
			script:SetAttribute("MockWrites", (script:GetAttribute("MockWrites") or 0) + 1)
			return HttpService:JSONDecode(data[key])
		end,
	}
end

-- Live servers: the live store. Studio: a TEST store or the mock, never the live store.
local dataStore: any = nil
local storeMode = "session" -- live | test:<name> | mock | session (Studio, nothing saved)
if not isStudio then
	dataStore = DataStoreService:GetDataStore(STORE_NAME)
	storeMode = "live"
else
	local test = script:GetAttribute("TestStore")
	if type(test) == "string" and test ~= STORE_NAME and string.find(string.upper(test), "TEST", 1, true) then
		dataStore = DataStoreService:GetDataStore(test)
		storeMode = "test:" .. test
	elseif script:GetAttribute("MockDataStore") then
		dataStore = mockStore()
		storeMode = "mock"
	elseif test ~= nil then
		warn("[DataService] TestStore must be a store name containing TEST (never the live store)")
	end
end
local realStore = storeMode == "live" or string.sub(storeMode, 1, 5) == "test:"

-- Chase board (LeaderboardService, 2026-10-28): an OrderedDataStore of every player's BEST CHASE, the
-- most earned in one chase (profile.bestChase, player attribute BestChase; user: "make it chase whatever
-- was text leaderboard initially, just no cash"; it was the car's MPH and then the
-- longest chase for a few hours, as "RoadsterMph_v1" / "RoadsterLongestChase_v1", never live), key
-- "<UserId>", scope "global". Roblox's own player list shows it in its
-- FRIENDS / GLOBAL tabs once the experience's Leaderboard page in Creator Hub registers BOARD_NAME and
-- is Active (the HERE tab is leaderstats). NEVER rename BOARD_NAME: that orphans every score and the
-- registration. Same rules as the profiles: live servers use BOARD_NAME; Studio uses
-- "<TestStore>_BestChase" with TestStore set, else an in-memory board (module attribute MockBoard =
-- JSON { ["<UserId>"] = dollars } seeds it). Reads (boardGet, for checks) keep BOARD_RESERVE of the GetAsync
-- budget; the ordered writes have a budget of their own (the profiles use UpdateAsync).
local BOARD_NAME = "RoadsterBestChase_v1"
local BOARD_RESERVE = 10
-- One-time Best Chase resets by UserId (2026-10-29, user: "then reset my best chase just for me Cedar_rb
-- since im best in the world now"): on the player's next load from the store the profile's bestChase
-- goes to 0 and the tag is kept in profile.bestChaseReset, so it runs once; LeaderboardService then puts
-- the 0 on the board as the profile loads. A new tag for the same UserId resets again.
local BEST_CHASE_RESETS: { [number]: string } = {
	[79943553] = "2026-10-29", -- Cedar_RB
}
local function mockBoard()
	local data: { [string]: number } = {}
	local seed = script:GetAttribute("MockBoard")
	if type(seed) == "string" and seed ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, seed)
		if ok and type(decoded) == "table" then
			for k, v in decoded do
				if tonumber(v) then
					data[tostring(k)] = math.floor(tonumber(v) :: number)
				end
			end
		else
			warn("[DataService] MockBoard is not valid JSON")
		end
	end
	return {
		SetAsync = function(_, k: string, v: number)
			data[k] = v
		end,
		GetAsync = function(_, k: string)
			return data[k]
		end,
	}
end
local board: any = nil
local boardMode = "mock" -- live | test | mock
if not isStudio then
	board = DataStoreService:GetOrderedDataStore(BOARD_NAME)
	boardMode = "live"
elseif string.sub(storeMode, 1, 5) == "test:" then
	board = DataStoreService:GetOrderedDataStore(string.sub(storeMode, 6) .. "_BestChase")
	boardMode = "test"
else
	board = mockBoard()
end

-- Waits (until `deadline`) for more than `reserve` requests of `kind`; the mock never waits.
local function boardBudget(kind: Enum.DataStoreRequestType, reserve: number, deadline: number): boolean
	if boardMode == "mock" then
		return true
	end
	while DataStoreService:GetRequestBudgetForRequestType(kind) <= reserve do
		if os.clock() >= deadline then
			return false
		end
		task.wait(0.5)
	end
	return true
end

local function key(player: Player): string
	return "p_" .. player.UserId
end

local function waitForBudget(deadline: number)
	if not realStore then
		return
	end
	while DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync) < 1 and os.clock() < deadline do
		task.wait(0.5)
	end
end

-- Rebuilds a profile from stored data: known fields validated, the rest kept as stored.
local function sanitize(raw: any): any
	local profile = Config.newProfile()
	-- every settings row has a value, also rows added after a profile was saved (radioMuted, hideHud)
	for name, def in ProgressConfig.Settings do
		if profile.settings[name] == nil then
			profile.settings[name] = def.default
		end
	end
	if type(raw) ~= "table" then
		return profile
	end
	profile.cash = integer(raw.cash, 0, MAX_CASH)
	profile.bestEscape = integer(raw.bestEscape, 0, MAX_CASH)
	profile.longestChase = integer(raw.longestChase, 0, 1e7)
	profile.tutorialDone = raw.tutorialDone == true
	profile.bestChase = integer(raw.bestChase, 0, MAX_CASH)
	if type(raw.bestChaseReset) == "string" and #raw.bestChaseReset <= 40 then
		profile.bestChaseReset = raw.bestChaseReset -- BEST_CHASE_RESETS tag already applied
	end
	profile.chases = integer(raw.chases, 0, 1e9)
	if type(raw.levels) == "table" then
		for category, prices in Config.UpgradePrices do
			profile.levels[category] = integer(raw.levels[category], 0, #prices)
		end
	end
	for category, catalog in Config.Cosmetics do
		if type(raw.owned) == "table" and type(raw.owned[category]) == "table" then
			for _, item in catalog do
				if raw.owned[category][item.id] == true then
					profile.owned[category][item.id] = true
				end
			end
		end
		local equipped = type(raw.equipped) == "table" and raw.equipped[category]
		if type(equipped) == "string" and profile.owned[category][equipped] then
			profile.equipped[category] = equipped
		end
	end
	-- owned items this build doesn't know (a newer build's items) are kept, so a player who
	-- lands on an older server never loses them; equips stay valid catalog items only
	if type(raw.owned) == "table" then
		for category, items in raw.owned do
			if type(category) == "string" and #category <= 40 and type(items) == "table" then
				for id, v in items do
					if v == true and type(id) == "string" and #id <= 40 and not Config.findCosmetic(category, id) then
						profile.owned[category] = profile.owned[category] or {}
						profile.owned[category][id] = true
					end
				end
			end
		end
	end
	if type(raw.settings) == "table" then
		local s = raw.settings
		if s.camera == "First" or s.camera == "Third" then
			profile.settings.camera = s.camera
		end
		if finite(s.radioStation) then
			profile.settings.radioStation = integer(s.radioStation, 0, #Config.Radio)
		end
		if finite(s.radioVolume) then
			profile.settings.radioVolume = math.clamp(s.radioVolume, 0, 1)
		end
		if type(s.musicOn) == "boolean" then
			profile.settings.musicOn = s.musicOn
		end
		if type(s.police) == "string" and ChaseConfig.Difficulty[s.police] then
			profile.settings.police = s.police -- the POLICE picker's mode (ChaseService; ChaseConfig.Difficulties)
		end
		-- the settings panel's values (ProgressConfig.Settings)
		for name in ProgressConfig.Settings do
			local v = ProgressConfig.validSetting(name, s[name])
			if v ~= nil then
				profile.settings[name] = v
			end
		end
		-- DAY / NIGHT CYCLE (2026-11-20): a profile saved with NIGHT on before the setting existed keeps its night (the cycle
		-- off = held night), once: the key is saved from then on. Everyone else gets the new default, the cycle.
		if s.dayCycle == nil and s.night == true then
			profile.settings.dayCycle = false
		end
		-- radio defaults changed on 2026-10-21 (user: "make radio default max volume", "make default
		-- radio on late night"): once per profile (settings.radioV), the old untouched defaults
		-- (volume 0.6, station 1) move to the new ones (1.0, Late Night = 2)
		if s.radioV ~= 2 then
			local rv = profile.settings.radioVolume
			if type(rv) == "number" and math.abs(rv - 0.6) < 1e-6 then
				profile.settings.radioVolume = 1
			end
			if profile.settings.radioStation == 1 then
				profile.settings.radioStation = 2
			end
		end
		profile.settings.radioV = 2
		-- settings this build doesn't know (a newer build's) are kept as they are
		for name, v in s do
			if type(name) == "string" and #name <= 40 and not OWN_SETTINGS[name] and not ProgressConfig.Settings[name] then
				local vt = type(v)
				if vt == "boolean" or (vt == "number" and finite(v)) or (vt == "string" and #v <= 100) then
					profile.settings[name] = v
				end
			end
		end
	end
	-- fields other services own (ProgressionService / ShopService: crates, daily, quests...)
	local ran: { [string]: boolean } = {}
	local failed: { [string]: boolean } = {}
	for _, s in sanitizers do
		local ok, err = pcall(s.fn, profile, raw)
		if ok then
			ran[s.owner] = true
		else
			failed[s.owner] = true
			warn("[DataService] sanitizer failed:", s.owner, err)
		end
	end
	-- keep what this build could not read: a field whose owner's sanitizer did not run cleanly,
	-- and any field no code here knows (written by a newer build)
	for field, value in raw do
		if type(field) == "string" then
			local owner = FIELD_OWNERS[field]
			if owner then
				if not ran[owner] or failed[owner] then
					profile[field] = copy(value)
				end
			elseif profile[field] == nil then
				profile[field] = copy(value)
			end
		end
	end
	return profile
end

-- leaderstats (2026-10-28, user: "make it chase whatever was text leaderboard initially, just no cash";
-- Cash and Best Chase were the columns before, then MPH / Longest Chase for a few hours): "Best Chase"
-- only (IsPrimary). No Rank stat (user, with a picture of Roblox's leaderboard: "leaderboard like this but
-- with Best Chase and theres no level"): Roblox's leaderboard draws its own Rank column left of People
-- once the chase board is registered (LeaderboardService); a Rank stat of ours (13:10Z-~14:10Z) could
-- only sit right of Best Chase, since the plain list sorts by its leftmost stat. FRIENDS / GLOBAL come
-- from the chase board.
local OLD_STATS = { "Best Escape", "Cash", "MPH", "Longest Chase", "Rank" }

local function updateLeaderstats(player: Player, best: number)
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	for _, name in OLD_STATS do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local value = folder:FindFirstChild("Best Chase") :: IntValue?
	if not value then
		local v = Instance.new("IntValue")
		v.Name = "Best Chase"
		local primary = Instance.new("BoolValue")
		primary.Name = "IsPrimary"
		primary.Value = true
		primary.Parent = v
		v.Parent = folder
		value = v
	end
	(value :: IntValue).Value = best
end

-- Sends the profile to its owner, refreshes leaderstats and the car's look.
function DataService:push(player: Player)
	local session = sessions[player]
	if not session or not session.loaded then
		return
	end
	local result = copy(session.profile)
	result.receipts = nil -- server-only (ShopService's granted Robux purchase ids)
	result.saveStatus = if session.persistent then "Saved online" else "Session only"
	result.persistence = session.persistent
	result.loaded = true
	if player.Parent == Players then
		Net.fire(player, "Profile", result)
	end
	-- the most earned in one chase: the leaderboard ranks by it (LeaderboardService)
	local best = math.clamp(math.floor(session.profile.bestChase or 0), 0, 2 ^ 31 - 1)
	updateLeaderstats(player, best)
	player:SetAttribute("BestChase", best)
	player:SetAttribute("Cash", session.profile.cash)
	local ok, VehicleService = pcall(require, script.Parent:FindFirstChild("VehicleService") :: any)
	if ok and type(VehicleService) == "table" and VehicleService.applyLook then
		pcall(VehicleService.applyLook, VehicleService, player)
	end
end

function DataService:get(player: Player): any
	local session = sessions[player]
	return if session and session.loaded then session.profile else nil
end

function DataService:isPersistent(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.persistent
end

-- Runs fn(profile) once the player's profile has loaded (immediately if it has).
function DataService:onReady(player: Player, fn: (any) -> ())
	local session = sessions[player]
	if not session then
		return
	end
	if session.loaded then
		task.spawn(fn, session.profile)
	else
		table.insert(session.ready, fn)
	end
end

-- fn(player, profile) for every player whose profile loads from now on.
function DataService:OnProfileReady(fn: (Player, any) -> ())
	table.insert(readyListeners, fn)
end

function DataService:stats(player: Player)
	local profile = self:get(player)
	-- + the passes' top speed (Roadster Aurora +10 MPH): VehicleService sets the car's TopSpeed from this
	return Config.stats(profile and profile.levels, profile and profile.equipped, ProgressConfig.passMph(profile and profile.passes))
end

-- Chase board (see BOARD_NAME). The player's value goes on the board; false when not written. A live
-- profile that did not load from the store (a temporary session) never writes: it would put a
-- fresh car's value over the player's real one.
function DataService:boardSet(player: Player, value: number): boolean
	local session = sessions[player]
	if not board or not session or not session.loaded or not finite(value) then
		return false
	end
	if boardMode == "live" and not session.persistent then
		return false
	end
	if not boardBudget(Enum.DataStoreRequestType.SetIncrementSortedAsync, 0, os.clock() + 10) then
		return false
	end
	local ok, err = pcall(function()
		board:SetAsync(tostring(player.UserId), math.clamp(math.floor(value), 0, 2 ^ 31 - 1))
	end)
	if not ok then
		warn("[DataService] board write failed for", player.UserId, err)
	end
	return ok
end

-- A user's board value (Studio checks, tools): (true, dollars) | (true, nil) = no entry | (false) = not
-- read (budget, error). Waits up to `wait` s for budget.
function DataService:boardGet(userId: number, wait: number?): (boolean, number?)
	if not board or not boardBudget(Enum.DataStoreRequestType.GetAsync, BOARD_RESERVE, os.clock() + (wait or 0)) then
		return false, nil
	end
	local ok, v = pcall(function()
		return board:GetAsync(tostring(userId))
	end)
	if not ok then
		return false, nil
	end
	return true, if type(v) == "number" then v else nil
end

-- The only way cash increases. reason is logged in Studio for auditing.
function DataService:addCash(player: Player, amount: number, reason: string?)
	local profile = self:get(player)
	if not profile or not finite(amount) or amount <= 0 then
		return
	end
	amount = math.floor(math.min(amount, MAX_CREDIT))
	profile.cash = math.min(MAX_CASH, profile.cash + amount)
	if isStudio and reason then
		player:SetAttribute("LastReward", ("%s +%d"):format(reason, amount))
	end
	self:push(player)
end

function DataService:spendCash(player: Player, amount: number): boolean
	local profile = self:get(player)
	if not profile or not finite(amount) or amount < 0 or profile.cash < amount then
		return false
	end
	profile.cash -= math.floor(amount)
	self:push(player)
	return true
end

-- A chase ended (caught): best earnings and longest chase.
function DataService:recordChase(player: Player, earned: number, chaseSeconds: number)
	local profile = self:get(player)
	if not profile then
		return
	end
	if finite(earned) then
		profile.bestChase = math.max(profile.bestChase or 0, math.floor(earned))
	end
	if finite(chaseSeconds) then
		profile.longestChase = math.max(profile.longestChase, math.floor(chaseSeconds))
	end
	profile.chases = math.min(1e9, (profile.chases or 0) + 1)
	self:push(player)
end

-- A chase fine: takes up to `amount`, never below $0. Returns what was taken.
function DataService:fine(player: Player, amount: number): number
	local profile = self:get(player)
	if not profile or not finite(amount) or amount <= 0 then
		return 0
	end
	local taken = math.min(profile.cash, math.floor(amount))
	profile.cash -= taken
	self:push(player)
	return taken
end

-- fn(player) runs just before a leaving player's profile is saved (ChaseService: the fine
-- for quitting mid-chase).
function DataService:beforeRelease(fn: (Player) -> ())
	table.insert(releaseHooks, fn)
end

local function lockToken(player: Player): string
	return game.JobId .. ":" .. player.UserId .. ":" .. os.clock() .. ":" .. math.random(1, 1e9)
end

-- Loads and session-locks the profile, retrying transient errors (LOAD_ATTEMPTS, backoff) and
-- locks still held by a server that is releasing this player (up to LOCK_WAIT; an expired lock
-- is taken over). Falls back to a temporary session that is never saved.
local function load(player: Player, session: Session)
	session.profile = Config.newProfile()
	session.persistent = false
	if not dataStore then
		session.storageNotice = "Studio test: progress lasts for this server session."
	else
		local outcome = "error"
		local errors = 0
		local lockedSince: number? = nil
		local lockTold = false
		-- NEVER A FRESH PROFILE OVER A SAVE 2026-11-28: one plain read before the first write. If it shows a stored profile, a
		-- later UpdateAsync that hands over nothing (or a record with no profile) is refused and tried again: an existing save
		-- is never taken for a new player's and written over. (A store with no GetAsync, the Studio mock's older form: no guard.)
		local known = false
		if type(dataStore.GetAsync) == "function" then
			local okG, seen = pcall(function()
				return dataStore:GetAsync(key(player))
			end)
			known = okG and type(seen) == "table" and type(seen.profile) == "table"
		end
		while true do
			if player.Parent ~= Players then
				outcome = "left"
				break
			end
			local acquired, locked, refused = false, false, false
			waitForBudget(os.clock() + 5)
			local ok, record = pcall(function()
				return dataStore:UpdateAsync(key(player), function(old)
					acquired, locked, refused = false, false, false
					if type(old) == "table" and type(old.profile) == "table" then
						known = true
					elseif known then
						refused = true -- (a save was seen for this key: this answer is not the truth)
						return nil
					end
					if type(old) ~= "table" then
						old = {}
					end
					local lock = old.session
					if type(lock) == "table" and lock.token ~= session.token and finite(lock.expires) and lock.expires > os.time() then
						locked = true
						return nil
					end
					acquired = true
					return { version = 1, profile = sanitize(old.profile), session = { token = session.token, expires = os.time() + LOCK_SECONDS } }
				end)
			end)
			if ok and refused then
				ok, record = false, "the store answered with no profile for a key that has one"
			end
			if ok and acquired and type(record) == "table" then
				session.profile = sanitize(record.profile)
				local resetTag = BEST_CHASE_RESETS[player.UserId]
				if resetTag and session.profile.bestChaseReset ~= resetTag then
					session.profile.bestChase = 0
					session.profile.bestChaseReset = resetTag
				end
				session.persistent = true
				outcome = "ok"
				break
			end
			if ok and locked then
				outcome = "locked"
				lockedSince = lockedSince or os.clock()
				if os.clock() - (lockedSince :: number) >= LOCK_WAIT then
					break
				end
				if not lockTold and os.clock() - (lockedSince :: number) >= LOCK_NOTICE and player.Parent == Players then
					lockTold = true
					Net.fire(player, "Notify", "Loading your save from your last server. This can take a few minutes.")
				end
				task.wait(4)
			else
				outcome = "error"
				errors += 1
				warn("[DataService] load attempt", errors, "failed for", player.UserId, if ok then "" else record)
				if errors >= LOAD_ATTEMPTS then
					break
				end
				task.wait(math.min(8, 2 ^ errors))
			end
		end
		if outcome == "locked" then
			session.storageNotice = "Your save is open on another server. This session is temporary; rejoin later."
		elseif outcome == "error" then
			session.storageNotice = "Saving is unavailable right now. Progress this session is temporary."
		end
	end
	session.loaded = true
	player:SetAttribute("ProfileLoaded", true)
	DataService:push(player)
	if session.storageNotice and player.Parent == Players then
		Net.fire(player, "Notify", session.storageNotice)
	end
	for _, fn in session.ready do
		task.spawn(fn, session.profile)
	end
	table.clear(session.ready)
	for _, fn in readyListeners do
		task.spawn(fn, player, session.profile)
	end
end

-- Saves with bounded retries; a release save clears the lock and retries longer.
-- A lost lock is never retried: another server now owns the profile.
local function save(player: Player, session: Session, release: boolean, deadline: number?): boolean
	if not session.loaded or not session.persistent or not dataStore then
		return true
	end
	local until_ = deadline or (os.clock() + (if release then 30 else 12))
	while session.saving and os.clock() < until_ do
		task.wait(0.1)
	end
	session.saving = true
	local attempts = if release then 6 else 2
	local saved, lost = false, false
	for attempt = 1, attempts do
		scrubbed = 0
		local snapshot = persistable(session.profile, 0)
		if scrubbed > 0 then
			warn("[DataService] dropped", scrubbed, "values a DataStore can't hold (NaN / inf / objects) from", player.UserId)
		end
		local owned = false
		waitForBudget(until_)
		local ok = pcall(function()
			dataStore:UpdateAsync(key(player), function(old)
				owned = type(old) == "table" and type(old.session) == "table" and old.session.token == session.token
				if not owned then
					return nil
				end
				return {
					version = 1,
					profile = snapshot,
					session = if release then nil else { token = session.token, expires = os.time() + LOCK_SECONDS },
				}
			end)
		end)
		if ok and owned then
			saved = true
			break
		end
		if ok then
			lost = true
			break
		end
		warn("[DataService] save attempt", attempt, "of", attempts, "failed for", player.UserId)
		local pause = math.min(0.5 * 2 ^ attempt, 8)
		if attempt == attempts or os.clock() + pause > until_ then
			break
		end
		task.wait(pause)
	end
	session.saving = false
	local here = player.Parent == Players
	if lost then
		session.persistent = false
		if here then
			Net.fire(player, "Notify", "Your save session changed. Progress from now on is temporary.")
		end
	elseif not saved and not release then
		if here then
			Net.fire(player, "Notify", "Saving is delayed. The server will retry.")
		end
	elseif not saved then
		warn("[DataService] final save failed after retries for", player.UserId)
	end
	return saved
end

-- Saves now (Robux grants: ShopService answers ProcessReceipt only after this succeeds).
-- True when saved, or in a Studio session that has no store. A temporary session (its load
-- failed or the profile was locked elsewhere) is never saved, so it answers false: a Robux
-- grant there stays unprocessed and Roblox retries it once the real profile is loaded.
function DataService:saveNow(player: Player): boolean
	local session = sessions[player]
	if not session or not session.loaded then
		return false
	end
	if not dataStore then
		return true
	end
	if not session.persistent then
		return false
	end
	return save(player, session, false)
end

-- fn(profile, raw) runs whenever a stored profile is rebuilt: copy and validate the fields
-- your service owns from raw into profile (Config.newProfile holds their defaults). The owner is
-- the calling module's name (FIELD_OWNERS lists the fields each owner validates).
function DataService:addSanitizer(fn: (any, any) -> (), owner: string?)
	local name = owner
	if not name then
		local source = debug.info(fn, "s")
		name = if type(source) == "string" then string.match(source, "([%w_]+)$") else nil
	end
	table.insert(sanitizers, { fn = fn, owner = name or "?" })
end

-- The modules whose sanitizers are registered (Studio checks).
function DataService:sanitizerOwners(): { string }
	local out = {}
	for _, s in sanitizers do
		table.insert(out, s.owner)
	end
	return out
end

-- Test hook: a save now (release = true also clears the session lock, as on leaving).
function DataService:testSave(player: Player, release: boolean): boolean
	local session = sessions[player]
	return session ~= nil and save(player, session, release)
end

local function release(player: Player, session: Session)
	if session.releasing then
		return
	end
	session.releasing = true
	releasing += 1
	if session.loaded then
		for _, fn in releaseHooks do
			pcall(fn, player)
		end
	end
	save(player, session, true, os.clock() + (if closing then 25 else 40))
	releasing -= 1
	if sessions[player] == session then
		sessions[player] = nil
	end
end

local function added(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		token = lockToken(player),
		profile = Config.newProfile(),
		loaded = false,
		persistent = false,
		saving = false,
		releasing = false,
		storageNotice = nil,
		ready = {},
	}
	sessions[player] = session
	task.spawn(function()
		load(player, session)
		if player.Parent ~= Players or session.releasing then
			save(player, session, true)
			if sessions[player] == session then
				sessions[player] = nil
			end
		end
	end)
end

-- Studio test hook (inert in live servers): the player leaves and joins again on this server:
-- the release save (with the beforeRelease hooks), then a fresh load under a new lock. A `seed`
-- record ({ version, profile, session? }) replaces the stored one in between, to load an old
-- format. Only ever the Studio test store or the mock (Studio never opens the live store).
function DataService:testRejoin(player: Player, seed: any?): any
	if not isStudio or player.Parent ~= Players then
		return nil
	end
	local session = sessions[player]
	if session then
		release(player, session)
	end
	if seed ~= nil and dataStore then
		dataStore:UpdateAsync(key(player), function()
			return seed
		end)
	end
	added(player)
	local s = sessions[player]
	local t0 = os.clock()
	while s and not s.loaded and os.clock() - t0 < LOCK_WAIT + 30 do
		task.wait(0.1)
	end
	return { loaded = s ~= nil and s.loaded, persistent = s ~= nil and s.persistent, notice = s and s.storageNotice, seconds = os.clock() - t0, store = storeMode }
end

-- Studio test hook: the record stored for this player right now (read without writing).
function DataService:testRecord(player: Player): any
	if not isStudio or not dataStore then
		return nil
	end
	local stored = nil
	dataStore:UpdateAsync(key(player), function(old)
		stored = old
		return nil -- cancels the write: a read of the latest value
	end)
	return stored
end

function DataService:Init()
	Net.handle("GetProfile", function(player)
		local session = sessions[player]
		if not session or not session.loaded then
			return nil
		end
		local result = copy(session.profile)
		result.receipts = nil -- server-only, as in push
		result.loaded = true
		result.persistence = session.persistent
		return result
	end)
	Net.on("SettingSet", function(player, name, value)
		local profile = self:get(player)
		if not profile then
			return
		end
		local s = profile.settings
		if name == "camera" and (value == "First" or value == "Third") then
			s.camera = value
		elseif name == "radioVolume" and finite(value) then
			s.radioVolume = math.clamp(value, 0, 1)
		elseif name == "musicOn" and type(value) == "boolean" then
			s.musicOn = value
		elseif ProgressConfig.validSetting(name, value) ~= nil then
			s[name] = ProgressConfig.validSetting(name, value) -- settings panel (ProgressConfig.Settings)
		else
			return
		end
		self:push(player)
	end)
	Net.on("TutorialStep", function(player, step)
		local profile = self:get(player)
		if profile and step == "done" and not profile.tutorialDone then
			profile.tutorialDone = true
			self:push(player)
		end
	end)
	Players.PlayerAdded:Connect(added)
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			release(player, session)
		end
	end)
	game:BindToClose(function()
		closing = true
		for player, session in sessions do
			task.spawn(release, player, session)
		end
		local deadline = os.clock() + 27
		while (next(sessions) ~= nil or releasing > 0) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function DataService:Start()
	for _, player in Players:GetPlayers() do
		added(player)
	end
	task.spawn(function()
		while not closing do
			task.wait(AUTOSAVE_SECONDS)
			for player, session in sessions do
				if not session.releasing then
					task.spawn(save, player, session, false)
				end
			end
		end
	end)
	print("[DataService] ready:", storeMode, "| board:", boardMode, "| sanitizers:", table.concat(self:sanitizerOwners(), ", "))
end

return DataService
