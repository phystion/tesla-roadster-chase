--!strict
-- EventTally: the MONEY RUN's bag count for the whole game (2026-11-13; Shared/AdminAbuse/EventConfig.Count holds every number and
-- the budget). One tally per event on each server (Lib/AdminEvent makes it):
--   * WRITES. This server's pick-ups go into ONE of `Shards` counter keys (chosen from its JobId) with UpdateAsync every `Flush` s
--     (+ jitter), only when it has new ones. A shard holds { c = { [server tag] = that server's own running count }, n = their sum }:
--     the callback sets this server's count to what it is now, so a write repeated after an answer was lost, or a callback run again
--     after a conflict, puts the same number there and counts nothing twice; a failed write loses nothing (the count is still here)
--     and is tried again after Backoff s.
--   * READS. The game's total lives in `Totals` keys { total, at, claim }; this server reads ONE of them (from its JobId) with
--     GetAsync every `Read` s (+ jitter). A total older than `Fresh` s: this server takes the key's claim (an UpdateAsync that only
--     one server wins), counts the shards with ListItemsAsync (every page, by key) and writes the sum back (never under what is
--     there). So one server per key counts every Fresh s, whatever the number of servers; the rest pay one request unit a read.
--   * WHAT A SERVER SHOWS: total() = the most it has read + its own pick-ups not written yet (+ the catch-up, below); it never
--     goes down, and without a catch-up never shows more than the game has really picked up.
--   * THE CATCH-UP (2026-11-14; EventConfig.CatchUp, given as opts.boost = { from, untilT, goal, cfg }): at each step's time the
--     count should be a share of the goal. The server that has just counted the shards for its total key looks at the key "boost"
--     of the totals map: a step that is due and not decided yet is decided there (UpdateAsync, only the first write stands):
--     { gap, t0, t1 } = how many to add, from when to when (server time). The deciders copy the decisions into their total keys, so
--     every server gets them with the total it already reads, and total() adds gap x how far now is between t0 and t1: the same
--     number at the same moment on every server, on top of what players keep picking up.
-- Studio and place 0 never touch MemoryStore (a test there would write into the live game's event): two tables stand in, shared by
-- every tally of that event in the process, through the same code.
--   local t = Tally.new({ id = eventId, cfg = EventConfig.Count })      (tests: job, shards, totals, now, wait, spawn, rng, warn)
--   t:start()                 its two loops
--   t:add(n)                  pick-ups on this server
--   t:total() -> n            what this server shows
--   t:flushSoon()             the write loop's next turn now (the event's end)
--   t:stop()                  the loops end
--   t:close() -> boolean      (yields) the loops end and the last pick-ups are written, CloseTries tries: the server is closing
--   t:flushNow() / t:readNow() -> boolean     one write / one read now (the loops call them; tests)
--   t:debug() -> { mine, acked, read, shown, shard, total, req = { get, update, list, pages, fail } }

local MemoryStoreService = game:GetService("MemoryStoreService")
local RunService = game:GetService("RunService")

local Tally = {}
Tally.__index = Tally

local function hash(s: string, salt: number): number
	local h = salt
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	return h
end

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

-- The stand-in for one hash map (Studio, place 0): the three calls the tally makes, on a table.
local function standIn(): any
	local items: { [string]: any } = {}
	local map = {}
	function map:GetAsync(key: string): any
		return copy(items[key])
	end
	function map:UpdateAsync(key: string, fn: (any) -> any, _ttl: number?): any
		local new = fn(copy(items[key]))
		if new ~= nil then
			items[key] = copy(new)
		end
		return new
	end
	function map:ListItemsAsync(_count: number): any
		local page = {}
		for k, v in items do
			table.insert(page, { key = k, value = copy(v) })
		end
		local pages = { IsFinished = true }
		function pages:GetCurrentPage(): { any }
			return page
		end
		function pages:AdvanceToNextPageAsync() end
		return pages
	end
	return map
end

local standIns: { [string]: { shards: any, totals: any } } = {}

local function loopback(): boolean
	return RunService:IsStudio() or game.PlaceId == 0
end

-- The event's two maps: the stand-ins, or MemoryStore's (their names carry the event's id, so a new event starts at 0).
local function open(id: string, cfg: any): (any, any)
	if loopback() then
		local s = standIns[id]
		if not s then
			s = { shards = standIn(), totals = standIn() }
			standIns[id] = s
		end
		return s.shards, s.totals
	end
	local key = string.sub((string.gsub(id, "[^%w]", "")), 1, 16)
	local ok, shards, totals = pcall(function()
		return MemoryStoreService:GetHashMap(cfg.Map .. "_" .. key .. "_S"), MemoryStoreService:GetHashMap(cfg.Map .. "_" .. key .. "_T")
	end)
	if not ok then
		warn("[AdminEvent] no MemoryStore for the count:", shards)
		return nil, nil
	end
	return shards, totals
end

function Tally.new(opts: any): any
	local self = setmetatable({}, Tally)
	local cfg = opts.cfg
	self.cfg = cfg
	self.id = opts.id
	self.now = opts.now or function(): number
		return workspace:GetServerTimeNow()
	end
	self.wait = opts.wait or task.wait
	self.spawn = opts.spawn or task.spawn
	self.rng = opts.rng or Random.new()
	self.warn = opts.warn or warn
	local job: string = opts.job or game.JobId
	-- this server's name in its shard: its JobId without the dashes, 12 letters (a few thousand servers: no two alike)
	local tag = string.sub((string.gsub(job, "[^%w]", "")), 1, 12)
	self.tag = if tag == "" then "local" else tag
	self.shardKey = "s" .. tostring(hash(job, 7) % cfg.Shards)
	self.totalKey = "t" .. tostring(hash(job, 13) % cfg.Totals)
	self.shards, self.totals = opts.shards, opts.totals
	if not self.shards or not self.totals then
		self.shards, self.totals = open(self.id, cfg)
	end
	self.mine = 0 -- every bag picked up on this server in this event
	self.acked = 0 -- how many of them are in the shard for sure
	self.read = 0 -- the most this server has read of the game's total
	self.shown = 0
	self.on = false
	self.flushing = false
	self.wake = 0 -- (flushSoon: the write loop's wait ends when this moves on)
	self.req = { get = 0, update = 0, list = 0, pages = 0, fail = 0 }
	self.boost = opts.boost -- the catch-up: { from, untilT, goal, cfg = EventConfig.CatchUp }, or nil = none
	self.gaps = {} :: { [string]: { gap: number, t0: number, t1: number } } -- the steps decided, by step number
	return self
end

-- The catch-up's part of the count right now: each decided step's gap x how far now is through its fill.
function Tally:boostNow(): number
	local now: number? = nil
	local sum = 0
	for _, e in self.gaps do
		if e.gap > 0 then
			now = now or self.now()
			sum += e.gap * math.clamp(((now :: number) - e.t0) / math.max(1, e.t1 - e.t0), 0, 1)
		end
	end
	return math.floor(sum)
end

-- Decisions read from the store (a total key's `boost`, or the boost key's `g`): the first seen of a step is kept.
function Tally:_sawBoost(g: any)
	if type(g) ~= "table" then
		return
	end
	for k, e in g do
		if type(e) == "table" and not self.gaps[tostring(k)] then
			local gap, t0, t1 = tonumber(e[1]), tonumber(e[2]), tonumber(e[3])
			if gap and t0 and t1 then
				self.gaps[tostring(k)] = { gap = math.max(0, math.floor(gap)), t0 = t0, t1 = t1 }
			end
		end
	end
end

-- The decided steps as the store holds them.
function Tally:_boostOut(): { [string]: { number } }
	local out = {}
	for k, e in self.gaps do
		out[k] = { e.gap, e.t0, e.t1 }
	end
	return out
end

-- Called by the server that has just counted every shard (`sum` = the game's real count): reads the decisions and decides any
-- step that is due and has none. One key for the whole game; only the first write of a step stands.
function Tally:_decide(sum: number)
	local B = self.boost
	if not B or not self.totals then
		return
	end
	local cfg = B.cfg
	local ok, v = pcall(function()
		self.req.get += 1
		return self.totals:GetAsync("boost")
	end)
	if not ok then
		self:_failed("catch-up read", v)
		return
	end
	if type(v) == "table" then
		self:_sawBoost(v.g)
	end
	local now = self.now()
	if now >= B.untilT then
		return
	end
	local due = false
	for i, step in cfg.Steps do
		if now >= B.from + step.at and not self.gaps[tostring(i)] then
			due = true
		end
	end
	if not due then
		return
	end
	local okU, res = pcall(function()
		self.req.update += 1
		return self.totals:UpdateAsync("boost", function(old: any): any
			-- (may run more than once: it only looks at what it is given, `sum` and `now`)
			local o = if type(old) == "table" then old else {}
			local g = if type(o.g) == "table" then o.g else {}
			local eff = sum
			for _, e in g do
				if type(e) == "table" then
					eff += math.max(0, tonumber(e[1]) or 0) -- (earlier steps count in full: their fills are under way or done)
				end
			end
			local changed = false
			for i, step in cfg.Steps do
				local key = tostring(i)
				if g[key] == nil and now >= B.from + step.at then
					local aim = step.share * (if step.share >= 1 then 1 + (cfg.Margin or 0) else 1) -- (the last one: a little past the goal)
					local gap = math.max(0, math.floor(aim * B.goal + 0.5) - eff)
					local t0 = now + cfg.Lead
					local last = B.untilT - cfg.EndPad
					local t1 = if step.share >= 1 then last else math.min(t0 + cfg.Over, last)
					g[key] = { gap, t0, math.max(t0 + 1, t1) }
					eff += gap
					changed = true
				end
			end
			if not changed then
				return nil
			end
			o.g = g
			return o
		end, self.cfg.Ttl)
	end)
	if not okU then
		self:_failed("catch-up write", res)
		return
	end
	if type(res) == "table" then
		self:_sawBoost(res.g)
	else
		-- (nothing was written: another server decided between our read and our write; read theirs)
		local ok2, v2 = pcall(function()
			self.req.get += 1
			return self.totals:GetAsync("boost")
		end)
		if ok2 and type(v2) == "table" then
			self:_sawBoost(v2.g)
		end
	end
end

function Tally:add(n: number)
	if n > 0 then
		self.mine += math.floor(n)
	end
end

function Tally:total(): number
	-- (never less than this server's own bags: with the game's total unread it still counts every pick-up here)
	local v = math.max(self.read + (self.mine - self.acked), self.mine) + self:boostNow()
	if v > self.shown then
		self.shown = v
	end
	return self.shown
end

function Tally:_saw(total: any)
	local n = tonumber(total)
	if n and n == n and n < math.huge and n > self.read then
		self.read = math.floor(n)
	end
end

function Tally:_failed(what: string, err: any)
	self.req.fail += 1
	self.warn("[AdminEvent] count " .. what .. " will retry: " .. tostring(err))
end

-- This server's count into its shard. true = everything picked up so far is there.
function Tally:flushNow(): boolean
	if self.mine <= self.acked then
		return true
	end
	if self.flushing or not self.shards then
		return false
	end
	self.flushing = true
	local want = self.mine
	local tag = self.tag
	local ok, err = pcall(function()
		self.req.update += 1
		self.shards:UpdateAsync(self.shardKey, function(old: any): any
			-- (may run more than once: it only ever looks at what it is given)
			local v = if type(old) == "table" then old else {}
			local c = if type(v.c) == "table" then v.c else {}
			local had = math.max(0, tonumber(c[tag]) or 0)
			if want <= had then
				return nil -- already there (this write landed before and its answer was lost): nothing to change
			end
			c[tag] = want
			local n = 0
			for _, x in c do
				n += math.max(0, tonumber(x) or 0)
			end
			v.c = c
			v.n = n
			return v
		end, self.cfg.Ttl)
	end)
	self.flushing = false
	if not ok then
		self:_failed("write", err)
		return false
	end
	if want > self.acked then
		self.acked = want
	end
	return true
end

-- Every shard, summed. nil = not read whole (never a part of it).
-- 2026-11-14 (user, from the live game: "the counter only counts per each server not EVERY server combined", "after a while the
-- bags additional being collected dont increase it"): this used ListItemsAsync, which on the REAL store never finished inside its
-- page budget (run from Studio against MemoryStore: "more than 8 pages" every time, with two items in the map; the stand-in's one
-- page had hidden it) and costs far more request units than its one call. So no server ever read a total: each showed only its
-- own bags, and once those were written out its number stood still. Now each shard is read by its own key (cfg.Shards GetAsync
-- calls, one unit each), which is why there are few shards.
function Tally:_list(): number?
	local sum = 0
	for i = 0, self.cfg.Shards - 1 do
		local ok, v = pcall(function()
			self.req.get += 1
			return self.shards:GetAsync("s" .. tostring(i))
		end)
		if not ok then
			self:_failed("count", v)
			return nil
		end
		if type(v) == "table" then
			sum += math.max(0, tonumber(v.n) or 0)
		end
	end
	self.req.list += 1
	return sum
end

-- The game's total from this server's total key; counted afresh by this server when what is there is old and nobody else is at it.
-- true = the read went through.
function Tally:readNow(): boolean
	local cfg = self.cfg
	if not self.totals or not self.shards then
		return false
	end
	local ok, v = pcall(function()
		self.req.get += 1
		return self.totals:GetAsync(self.totalKey)
	end)
	if not ok then
		self:_failed("read", v)
		return false
	end
	local at, claim = 0, nil :: number?
	if type(v) == "table" then
		self:_saw(v.total)
		self:_sawBoost(v.boost)
		at = tonumber(v.at) or 0
		claim = tonumber(v.claim)
	end
	-- the catch-up: a step due for Late s that this server still hasn't heard of (the counts for its total key kept failing):
	-- the boost key itself, and the decision from the count this server knows if nobody has made it
	local B = self.boost
	if B then
		local t = self.now()
		for i, step in B.cfg.Steps do
			if not self.gaps[tostring(i)] and t >= B.from + step.at + B.cfg.Late then
				self:_decide(self.read + (self.mine - self.acked))
				break
			end
		end
	end
	local now = self.now()
	if now - at < cfg.Fresh or (claim ~= nil and now - claim < cfg.Claim) then
		return true -- fresh, or another server is counting right now
	end
	-- the claim: only one server's write of it goes through
	local won = false
	local okC, errC = pcall(function()
		self.req.update += 1
		self.totals:UpdateAsync(self.totalKey, function(old: any): any
			won = false
			local o = if type(old) == "table" then old else {}
			local t = self.now()
			if t - (tonumber(o.at) or 0) < cfg.Fresh then
				return nil
			end
			local c = tonumber(o.claim)
			if c and t - c < cfg.Claim then
				return nil
			end
			o.claim = t
			won = true
			return o
		end, cfg.Ttl)
	end)
	if not okC then
		self:_failed("claim", errC)
		return false
	end
	if not won then
		return true -- someone else has it: their count comes with the next read
	end
	local sum = self:_list()
	if not sum then
		return false -- (the claim runs out by itself in Claim s)
	end
	self:_saw(sum)
	self:_decide(sum) -- (the catch-up: this server has the freshest count, so it looks whether a step is due)
	local boost = self:_boostOut()
	local counted = self.now()
	local okW, errW = pcall(function()
		self.req.update += 1
		self.totals:UpdateAsync(self.totalKey, function(old: any): any
			local o = if type(old) == "table" then old else {}
			o.total = math.max(tonumber(o.total) or 0, sum)
			o.at = math.max(tonumber(o.at) or 0, counted)
			o.claim = nil
			if next(boost) ~= nil then
				o.boost = boost -- (the catch-up's decisions: every server on this key reads them with the total)
			end
			return o
		end, cfg.Ttl)
	end)
	if not okW then
		self:_failed("total", errW)
	end
	return true
end

local function backoff(cfg: any, fails: number): number
	local list = cfg.Backoff
	return list[math.min(fails, #list)]
end

function Tally:start()
	if self.on then
		return
	end
	self.on = true
	local cfg = self.cfg
	-- writes: the servers spread over the Flush s; a turn with nothing new costs nothing
	self.spawn(function()
		local fails = 0
		local delay = self.rng:NextNumber(0, cfg.Flush)
		while self.on do
			local woke = self.wake
			local left = delay
			while left > 0 and self.on and self.wake == woke do
				local step = math.min(left, 1)
				self.wait(step)
				left -= step
			end
			if not self.on then
				break
			end
			if self.mine > self.acked then
				fails = if self:flushNow() then 0 else fails + 1
			else
				fails = 0
			end
			delay = if fails > 0 then backoff(cfg, fails) else cfg.Flush + self.rng:NextNumber(0, cfg.Jitter)
		end
	end)
	-- reads: at once (a server opened mid-event shows the game's total straight away), then every Read s
	self.spawn(function()
		local fails = 0
		while self.on do
			fails = if self:readNow() then 0 else fails + 1
			self.wait(if fails > 0 then backoff(cfg, fails) else cfg.Read + self.rng:NextNumber(0, cfg.Jitter))
		end
	end)
end

function Tally:flushSoon()
	self.wake += 1
end

function Tally:stop()
	self.on = false
end

function Tally:close(): boolean
	self.on = false
	for i = 1, self.cfg.CloseTries do
		if self.mine <= self.acked then
			return true
		end
		if self:flushNow() then
			return true
		end
		if i < self.cfg.CloseTries then
			self.wait(i)
		end
	end
	return self.mine <= self.acked
end

function Tally:debug(): any
	return {
		mine = self.mine, acked = self.acked, read = self.read, shown = self.shown, shard = self.shardKey, total = self.totalKey,
		tag = self.tag, req = self.req, gaps = self.gaps, boost = self:boostNow(),
	}
end

return Tally
