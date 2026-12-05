--!strict
-- RaceBoard (server agent, races local copy 2026-11-06): the fastest time on each map. User: "add leaderboards for
-- fastest time for each map".
--   Store: live servers = OrderedDataStore STORE_NAME, scope = the track id, key = tostring(UserId), value = milliseconds
--          (lower is better). NEVER RENAME STORE_NAME once it is live: every time on every map hangs on it.
--          Studio with DataService's TestStore attribute (a name containing TEST, a published place) = "<TestStore>_RaceBest";
--          otherwise an in-memory board per track (RaceService's module attribute MockRaceBoard = JSON
--          { "<trackId>": { "<userId>": ms } } seeds it). races.rbxl is a local file (PlaceId 0): always the memory board.
--          Never the live store from Studio.
--   Personal best: profile.raceBest = { [trackId] = ms } (RaceService's sanitizer validates it). A finish that beats it (or
--          the first) updates it, writes the store in the background (UpdateAsync keeping the smaller value, budget-gated,
--          never delaying the race) and goes into the cached top list at once.
--   Top list per map: GetSortedAsync(true, Board.Top), cached Board.CacheTtl s, read again when asked and stale, one read
--          per map at a time, budget-gated with Board.ReadReserve left for the rest of the game; a failed read keeps the
--          old list. Names: players in the server directly, others in one GetUserInfosByUserIdsAsync batch, cached for the
--          server's life, fallback "Player".
--   RaceBoard function (NetDefs Functions, RaceService handles it): see Board.query / Board.summary for the exact shapes.
-- Everything outside (store, budget, players, names, clock) goes through `deps`, so tools\server_board_sim.lua can run the
-- real module on fakes (Board.setDeps).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("RaceConfig"))

local Board = {}

local STORE_NAME = "RoadsterRaceBest_v1" -- NEVER RENAME once live
Board.StoreName = STORE_NAME

-- [trackId] = { rows = { { userId, ms } } sorted (nil = never read), at = os.clock() of the read, busy = a read running }
local caches: { [string]: any } = {}
-- [trackId] = { [userId] = ms }: this server's new bests, merged into any list read later (store reads can lag a write)
local overlay: { [string]: { [number]: number } } = {}
local names: { [number]: { name: string, user: string } } = {}
local queue: { string } = {} -- maps waiting for a background read (the "*" summary)
local queued: { [string]: boolean } = {}
local pumping = false

-- Memory board: { [trackId] = { [key] = ms } }
local function memoryStore(seed: any)
	local data: { [string]: { [string]: number } } = {}
	if type(seed) == "string" and seed ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, seed)
		if ok and type(decoded) == "table" then
			for track, list in decoded do
				if type(track) == "string" and type(list) == "table" then
					data[track] = {}
					for k, v in list do
						local n = tonumber(v)
						if n then
							data[track][tostring(k)] = math.floor(n)
						end
					end
				end
			end
		else
			warn("[RaceBoard] MockRaceBoard is not valid JSON")
		end
	end
	local function scope(track: string)
		data[track] = data[track] or {}
		return data[track]
	end
	return {
		mode = "mock",
		update = function(track: string, key: string, fn: (any) -> any)
			local s = scope(track)
			local v = fn(s[key])
			if v ~= nil then
				s[key] = v
			end
		end,
		top = function(track: string, count: number): { { key: string, value: number } }
			local list = {}
			for k, v in scope(track) do
				table.insert(list, { key = k, value = v })
			end
			table.sort(list, function(x, y)
				if x.value ~= y.value then
					return x.value < y.value
				end
				return x.key < y.key
			end)
			while #list > count do
				table.remove(list)
			end
			return list
		end,
		raw = data,
	}
end

local function orderedStore(name: string, mode: string)
	local DSS = game:GetService("DataStoreService")
	local stores: { [string]: any } = {}
	local function get(track: string): any
		local s = stores[track]
		if not s then
			s = DSS:GetOrderedDataStore(name, track)
			stores[track] = s
		end
		return s
	end
	return {
		mode = mode,
		update = function(track: string, key: string, fn: (any) -> any)
			get(track):UpdateAsync(key, fn)
		end,
		top = function(track: string, count: number): { { key: string, value: number } }
			local page = get(track):GetSortedAsync(true, count):GetCurrentPage()
			local out = {}
			for _, e in page do
				table.insert(out, { key = e.key, value = e.value })
			end
			return out
		end,
	}
end

local deps: any

-- The memory board never waits (it costs no DataStore requests); the stores keep `reserve` requests of `kind` for the rest
-- of the game.
local function realBudget(kind: Enum.DataStoreRequestType, reserve: number): boolean
	if not deps.store or deps.store.mode == "mock" then
		return true
	end
	local DSS = game:GetService("DataStoreService")
	return DSS:GetRequestBudgetForRequestType(kind) > reserve
end

deps = {
	store = nil,
	budget = realBudget, -- (kind, reserve) -> boolean: a request may go now
	players = function(): { Player }
		return Players:GetPlayers()
	end,
	userInfos = function(ids: { number }): any
		return game:GetService("UserService"):GetUserInfosByUserIdsAsync(ids)
	end,
	clock = os.clock,
	spawn = task.spawn,
	wait = task.wait,
}

-- RaceService:Start: which store (see the header). opts = { seed = MockRaceBoard JSON?, testStore = DataService TestStore? }
function Board.init(opts: any?)
	opts = opts or {}
	if not RunService:IsStudio() then
		deps.store = orderedStore(STORE_NAME, "live")
	elseif game.PlaceId ~= 0 and type(opts.testStore) == "string" and string.find(string.upper(opts.testStore), "TEST", 1, true) then
		deps.store = orderedStore(opts.testStore .. "_RaceBest", "test")
	else
		deps.store = memoryStore(opts.seed)
	end
end

-- (tools) replace any of deps; resets every cache
function Board.setDeps(d: any)
	for k, v in d do
		deps[k] = v
	end
	table.clear(caches)
	table.clear(overlay)
	table.clear(names)
	table.clear(queue)
	table.clear(queued)
	pumping = false
end

function Board.mode(): string
	return if deps.store then deps.store.mode else "none"
end

local function validMs(v: any): number?
	local n = tonumber(v)
	if not n or n ~= n then
		return nil
	end
	n = math.floor(n + 0.5)
	local B = RaceConfig.Board
	if n < B.MinMs or n > B.MaxMs then
		return nil
	end
	return n
end
Board.validMs = validMs

-- profile.raceBest from a stored profile (RaceService's sanitizer): string keys <= 40 chars, ms in MinMs .. MaxMs, at most
-- MaxProfile maps (the fastest kept if there were more). Always a table (an empty one too: a nil field would make
-- DataService copy the raw value back unchecked).
function Board.sanitize(raw: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(raw) ~= "table" then
		return out
	end
	local list = {}
	for k, v in raw do
		local ms = validMs(v)
		if type(k) == "string" and #k > 0 and #k <= 40 and ms then
			table.insert(list, { k = k, ms = ms })
		end
	end
	table.sort(list, function(x, y)
		if x.ms ~= y.ms then
			return x.ms < y.ms
		end
		return x.k < y.k
	end)
	for i = 1, math.min(#list, RaceConfig.Board.MaxProfile) do
		out[list[i].k] = list[i].ms
	end
	return out
end

-- Names ------------------------------------------------------------------------------------------------------------

local function nameOf(userId: number): (string, string)
	for _, p in deps.players() do
		if p.UserId == userId then
			return p.DisplayName, p.Name
		end
	end
	local n = names[userId]
	if n then
		return n.name, n.user
	end
	return "Player", ""
end

-- One batch for every id in rows not in the server and not known yet (yields).
local function fetchNames(rows: { any })
	local inServer: { [number]: boolean } = {}
	for _, p in deps.players() do
		inServer[p.UserId] = true
	end
	local want = {}
	for _, row in rows do
		if not inServer[row.userId] and not names[row.userId] and row.userId > 0 then
			table.insert(want, row.userId)
		end
	end
	if #want == 0 then
		return
	end
	local ok, infos = pcall(deps.userInfos, want)
	if ok and type(infos) == "table" then
		for _, info in infos do
			local id = tonumber(info.Id)
			if id then
				names[id] = { name = tostring(info.DisplayName or info.Username or "Player"), user = tostring(info.Username or "") }
			end
		end
	end
	-- an id Roblox didn't answer for keeps the "Player" fallback; never asked again this server
	for _, id in want do
		if not names[id] then
			names[id] = { name = "Player", user = "" }
		end
	end
end

-- Cache ------------------------------------------------------------------------------------------------------------

local function sortRows(rows: { any })
	table.sort(rows, function(x, y)
		if x.ms ~= y.ms then
			return x.ms < y.ms
		end
		return x.userId < y.userId
	end)
	while #rows > RaceConfig.Board.Top do
		table.remove(rows)
	end
end

-- put (userId, ms) into a row list when it is better than the user's row there
local function merge(rows: { any }, userId: number, ms: number)
	for _, row in rows do
		if row.userId == userId then
			if ms < row.ms then
				row.ms = ms
				sortRows(rows)
			end
			return
		end
	end
	table.insert(rows, { userId = userId, ms = ms })
	sortRows(rows)
end

local function cacheOf(track: string): any
	local c = caches[track]
	if not c then
		c = { rows = nil, at = -math.huge, busy = false }
		caches[track] = c
	end
	return c
end

local function stale(c: any): boolean
	return c.rows == nil or deps.clock() - c.at >= RaceConfig.Board.CacheTtl
end

-- Reads a map's top list now (yields; one read per map at a time). false = not read (busy, budget, error).
function Board.refresh(track: string): boolean
	local c = cacheOf(track)
	if c.busy or not deps.store then
		return false
	end
	if not deps.budget(Enum.DataStoreRequestType.GetSortedAsync, RaceConfig.Board.ReadReserve) then
		return false
	end
	c.busy = true
	local ok, list = pcall(deps.store.top, track, RaceConfig.Board.Top)
	if ok and type(list) == "table" then
		local rows = {}
		for _, e in list do
			local id, ms = tonumber(e.key), validMs(e.value)
			if id and ms then
				table.insert(rows, { userId = math.floor(id), ms = ms })
			end
		end
		for id, ms in overlay[track] or {} do
			merge(rows, id, ms)
		end
		sortRows(rows)
		pcall(fetchNames, rows)
		c.rows, c.at = rows, deps.clock()
	else
		warn("[RaceBoard] read failed for", track, list)
	end
	c.busy = false
	return ok
end

-- A read in the background when the map's list is stale (nothing if one is running).
function Board.prefetch(track: string)
	local c = cacheOf(track)
	if stale(c) and not c.busy then
		deps.spawn(Board.refresh, track)
	end
end

-- The "*" summary's reads: one map at a time, each only within budget; a map the budget refuses waits and tries again.
local function pump()
	if pumping then
		return
	end
	pumping = true
	deps.spawn(function()
		local tries = 0
		while #queue > 0 and tries < 60 do
			local track = queue[1]
			local c = cacheOf(track)
			if not stale(c) then
				table.remove(queue, 1)
				queued[track] = nil
			elseif c.busy then
				deps.wait(0.5)
			elseif Board.refresh(track) then
				table.remove(queue, 1)
				queued[track] = nil
				tries = 0
			else
				tries += 1
				deps.wait(2)
			end
		end
		for _, t in queue do
			queued[t] = nil
		end
		table.clear(queue)
		pumping = false
	end)
end

local function enqueue(track: string)
	if not queued[track] then
		queued[track] = true
		table.insert(queue, track)
	end
	pump()
end

local function rowOut(i: number, row: any): any
	local name, user = nameOf(row.userId)
	return { rank = i, userId = row.userId, name = name, user = user, ms = row.ms }
end

-- The RaceBoard function, one map:
--   { ok = true, track, rows = { { rank, userId, name, user, ms } } (fastest first, at most Board.Show),
--     me = { ms = number?, rank = number? }, fresh = boolean }      fresh = false: an older list (or none) while a read runs
-- A map never read before waits up to `wait` s for its first read (the memory board answers at once).
function Board.query(track: string, player: Player?, myBest: number?, wait: number?): any
	local c = cacheOf(track)
	if stale(c) and not c.busy then
		deps.spawn(Board.refresh, track)
	end
	if c.rows == nil and (wait or 0) > 0 then
		local untilT = deps.clock() + (wait :: number)
		while c.rows == nil and c.busy and deps.clock() < untilT do
			deps.wait(0.1)
		end
	end
	local rows = {}
	local meRank: number? = nil
	for i, row in c.rows or {} do
		if i <= RaceConfig.Board.Show then
			table.insert(rows, rowOut(i, row))
		end
		if player and row.userId == player.UserId then
			meRank = i
		end
	end
	return {
		ok = true,
		track = track,
		rows = rows,
		me = { ms = myBest, rank = meRank },
		fresh = c.rows ~= nil and not c.busy and not stale(c),
	}
end

-- The RaceBoard function, "*": each map's record from the cache. tracks = { [trackId] = { name, userId, ms } };
-- pending = some map hasn't been read yet (its read is queued: one at a time, within budget).
function Board.summary(trackIds: { string }): any
	local tracks = {}
	local pending = false
	for _, id in trackIds do
		local c = cacheOf(id)
		if stale(c) then
			enqueue(id)
		end
		if c.rows == nil then
			pending = true
		elseif c.rows[1] then
			local name = nameOf(c.rows[1].userId)
			tracks[id] = { name = name, userId = c.rows[1].userId, ms = c.rows[1].ms }
		end
	end
	return { ok = true, tracks = tracks, pending = pending }
end

-- A finish. finishTime s, raceLength studs. profile = the racer's (or nil). Returns the finish message's extra fields:
-- { ms, best, prev, rank, record } (ms nil = the time doesn't count: too fast for the map, or out of range).
function Board.submit(ctx: any, player: Player, track: string, finishTime: number, raceLength: number): any
	local out: any = { best = false, record = false }
	if type(finishTime) ~= "number" or finishTime ~= finishTime or finishTime < raceLength / RaceConfig.Board.MaxAvgSpeed then
		return out
	end
	local ms = validMs(finishTime * 1000)
	if not ms then
		return out
	end
	out.ms = ms
	local DS = ctx and ctx.svc and ctx.svc("DataService")
	local profile = DS and DS:get(player)
	local prev: number? = nil
	if type(profile) == "table" then
		if type(profile.raceBest) ~= "table" then
			profile.raceBest = {}
		end
		prev = validMs(profile.raceBest[track])
	end
	out.prev = prev
	local function rankNow()
		local c = caches[track]
		for i, row in (c and c.rows) or {} do
			if row.userId == player.UserId then
				return i
			end
		end
		return nil
	end
	if prev and ms >= prev then
		-- not a new best: the board keeps the old best; rank = the player's place on it (in the cached top list)
		out.rank = rankNow()
		return out
	end
	out.best = true
	if type(profile) == "table" then
		profile.raceBest[track] = ms
		local n = 0
		for _ in profile.raceBest do
			n += 1
		end
		if n > RaceConfig.Board.MaxProfile then
			profile.raceBest = Board.sanitize(profile.raceBest)
		end
	end
	overlay[track] = overlay[track] or {}
	local o = overlay[track]
	o[player.UserId] = math.min(o[player.UserId] or math.huge, ms)
	local c = caches[track]
	if c and c.rows then
		merge(c.rows, player.UserId, ms)
	end
	out.rank = rankNow()
	out.record = out.rank == 1 -- a new best that is now the map's #1
	-- the store, in the background (live: only a profile that loaded from the store, like the chase board)
	local persistent = true
	if DS and DS.isPersistent and Board.mode() == "live" then
		local okP, p = pcall(DS.isPersistent, DS, player)
		persistent = okP and p == true
	end
	if persistent and deps.store then
		local key, store = tostring(player.UserId), deps.store
		deps.spawn(function()
			local tries = 0
			while not deps.budget(Enum.DataStoreRequestType.SetIncrementSortedAsync, 0) do
				tries += 1
				if tries > 20 then
					warn("[RaceBoard] no write budget for", track, key)
					return
				end
				deps.wait(0.5)
			end
			local ok, err = pcall(store.update, track, key, function(old: any): any
				local o2 = validMs(old)
				if o2 and o2 <= ms then
					return nil -- the store already has this or better
				end
				return ms
			end)
			if not ok then
				warn("[RaceBoard] write failed for", track, key, err)
			end
		end)
	end
	return out
end

return Board
