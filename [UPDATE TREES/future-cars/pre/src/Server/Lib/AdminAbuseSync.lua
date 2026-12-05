--!strict
-- AdminAbuseSync: the wire between servers for Admin Abuse. A packet { Id, Sent, Stamp, Action, Data } goes out through
-- MessagingService (retries with backoff) and, for what must outlive the message (timers, a cinematic), into one
-- MemoryStore row every server re-reads every few seconds: a server that missed the message or opened afterwards gets the
-- state from there. The receiver (AdminAbuseService.dispatch) drops ids it has seen, so a packet may arrive by any path.
--
-- 11-07 later, as +1 Jump Verity's AdminCountdownSync (the user: its countdown "worked fully properly"): every server that hears a packet
-- by message also writes its rows (Rows), so it is in the state row even if the server that sent it closes before its own write lands; the
-- row keeps the newest per slot by Stamp, a tie by Id (the receiver's own rule); a packet sent here is stamped after everything this server
-- has seen (its clock may be behind another's); a failed read waits longer each time (2, 4, then 8 s).
-- Studio and place 0 NEVER touch either service: Studio tests would reach live servers, and these calls fail in an
-- unpublished file. `loopback` stands in with the same code path: the packet comes back after Delay as if from another
-- server (so duplicates are tested), and the row lives in a table. Sync.debugRow / debugPoll let a test play a late server.
--   local s = Sync.new({ dispatch = function(packet, recovered) end })
--   s:start()
--   s:publish(action, data, rows?) -> packet    rows: { [rowKey] = packet or true (this packet) }

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AdminAbuse"):WaitForChild("Config"))

local Sync = {}
Sync.__index = Sync

Sync.LoopDelay = 0.25 -- s: the loopback's "other server" hears a packet this late

local function isLoopback(): boolean
	return RunService:IsStudio() or game.PlaceId == 0
end

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

function Sync.new(opts: { dispatch: (any, boolean) -> () })
	local self = setmetatable({}, Sync)
	self.dispatch = opts.dispatch
	self.loopback = isLoopback()
	self.active = false
	self.row = {} :: { [string]: any } -- the loopback's MemoryStore row
	self.map = nil :: any
	self.pending = {} :: { any } -- rows waiting to be written (a failed write retries with the next poll)
	self.lastStamp = 0 -- the newest Stamp this server has seen or sent (a packet sent here is stamped after it)
	self.failures = 0 -- reads failed in a row (the wait grows)
	self.log = {} :: { string }
	return self
end

function Sync:_note(text: string)
	table.insert(self.log, text)
	if #self.log > 60 then
		table.remove(self.log, 1)
	end
end

-- Newest wins, the same everywhere: by Stamp, a tie by Id (AdminAbuseService's rule).
function Sync.newer(a: any, b: any): boolean
	local at, bt = tonumber(a.Stamp) or 0, tonumber(b.Stamp) or 0
	return at > bt or (at == bt and tostring(a.Id) > tostring(b.Id))
end

function Sync:_saw(packet: any)
	local st = type(packet) == "table" and tonumber(packet.Stamp)
	if st and st == st and st > self.lastStamp and st < math.huge then
		self.lastStamp = st
	end
end

function Sync:_flush()
	if self.loopback or #self.pending == 0 or not self.map then
		return
	end
	local rows = self.pending
	self.pending = {}
	local ok, err = pcall(function()
		self.map:UpdateAsync("Current", function(old: any)
			local cur = if type(old) == "table" then old else {}
			for _, r in rows do
				local have = cur[r.key]
				if type(have) ~= "table" or Sync.newer(r.packet, have) or have.Id == r.packet.Id then
					cur[r.key] = r.packet
				end
			end
			return cur
		end, Config.StateTtl)
	end)
	if not ok then
		warn("[AdminAbuse] state write will retry:", err)
		for _, r in rows do
			table.insert(self.pending, r)
		end
	end
end

function Sync:_poll()
	local cur: any = nil
	if self.loopback then
		cur = self.row
	else
		local ok, res = pcall(function()
			return self.map:GetAsync("Current")
		end)
		if not ok then
			self.failures += 1
			warn("[AdminAbuse] state read will retry:", res)
			return
		end
		self.failures = 0
		cur = res
	end
	if type(cur) ~= "table" then
		return
	end
	-- newest first: what it fences (a STOP, a newer run) is known before an older packet is looked at, which the receiver then refuses by its
	-- stamp (11-07: oldest first, a server that missed a PLAY and its STOP started the film, then stopped it)
	local list = {}
	for _, p in cur do
		if type(p) == "table" then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return (a.Stamp or 0) > (b.Stamp or 0)
	end)
	for _, p in list do
		self:_saw(p)
		self.dispatch(deepCopy(p), true)
	end
end

function Sync:start()
	self.active = true
	if self.loopback then
		self:_note("loopback (Studio or place 0): MessagingService and MemoryStore are not used")
		task.defer(function()
			self:_poll()
		end)
		return
	end
	local okMap, map = pcall(function()
		return MemoryStoreService:GetHashMap(Config.StateMap)
	end)
	self.map = if okMap then map else nil
	if not okMap then
		warn("[AdminAbuse] no MemoryStore:", map)
	end
	-- subscribe, retrying for as long as the server lives
	task.spawn(function()
		local attempt = 0
		while self.active do
			local ok, res = pcall(function()
				return MessagingService:SubscribeAsync(Config.Topic, function(message: any)
					if self.active and type(message) == "table" then
						local packet = message.Data
						self:_saw(packet)
						self.dispatch(packet, false)
						-- (Verity's Receive: what must outlive the message goes into the row from here too, so it's kept even if the server
						-- that sent it closes before its own write lands; the row keeps the newest anyway)
						if type(packet) == "table" and type(packet.Rows) == "table" and type(packet.Id) == "string" then
							for _, key in packet.Rows do
								if type(key) == "string" then
									table.insert(self.pending, { key = key, packet = deepCopy(packet) })
								end
							end
						end
					end
				end)
			end)
			if ok then
				self:_note("subscribed")
				return
			end
			attempt += 1
			warn("[AdminAbuse] subscribe will retry:", res)
			task.wait(math.min(2 ^ math.min(attempt, 5), 30))
		end
	end)
	-- the row: read at once (a new server picks up what is running), then every few seconds
	task.spawn(function()
		while self.active do
			if self.map then
				self:_flush()
				self:_poll()
			end
			-- (a failed read: 2, 4, then every 8 s, Verity's loop with a shorter cap (its 30 s kept a server on old state that long after the
			-- MemoryStore was back: sync_sim's "memory store down"); else every PollEvery + up to 2 s)
			task.wait(if self.failures > 0 then math.min(2 ^ math.min(self.failures, 3), 8) else Config.PollEvery + math.random() * 2)
		end
	end)
end

function Sync:stop()
	self.active = false
end

-- rows: which row keys this packet (or another one) fills in the state, nil = a one-shot nobody needs later
function Sync:publish(action: string, data: any, rows: { [string]: any }?): any
	-- (stamped after everything this server has seen, so a command sent here wins over what it knows of, whatever its clock: Verity's Queue)
	local stamp = math.max(DateTime.now().UnixTimestampMillis, self.lastStamp + 1)
	self.lastStamp = stamp
	local packet: any = {
		Id = HttpService:GenerateGUID(false), Sent = os.time(), Stamp = stamp,
		Action = action, Data = data,
	}
	-- the row keys this packet fills itself: every server that hears it writes them too
	if rows then
		local own = {}
		for key, p in rows do
			if p == true then
				table.insert(own, key)
			end
		end
		if #own > 0 then
			table.sort(own)
			packet.Rows = own
		end
	end
	-- this server at once
	self.dispatch(packet, false)
	if rows then
		for key, p in rows do
			local value = if p == true then packet else p
			if self.loopback then
				self.row[key] = deepCopy(value)
			else
				table.insert(self.pending, { key = key, packet = value })
			end
		end
	end
	if self.loopback then
		self:_note("publish " .. action .. " " .. packet.Id)
		task.delay(Sync.LoopDelay, function()
			if self.active then
				self.dispatch(deepCopy(packet), false)
			end
		end)
		return packet
	end
	-- the row in its own time: the broadcast doesn't wait for the MemoryStore write (11-07: a slow write held up PLAY on every other server)
	task.spawn(function()
		self:_flush()
	end)
	task.spawn(function()
		for attempt = 1, Config.PublishRetries do
			if not self.active then
				return
			end
			local ok, err = pcall(function()
				MessagingService:PublishAsync(Config.Topic, packet)
			end)
			if ok then
				return
			end
			if attempt == Config.PublishRetries then
				warn("[AdminAbuse] broadcast failed after retries (the state row still reaches other servers):", err)
			else
				task.wait(math.min(2 ^ (attempt - 1), 16))
			end
		end
	end)
	return packet
end

-- Tests: read the state as a server that has just opened would (the receiver decides what's still valid).
function Sync:debugPoll()
	self:_poll()
end
function Sync:debugRow(): any
	return if self.loopback then self.row else nil
end

return Sync
