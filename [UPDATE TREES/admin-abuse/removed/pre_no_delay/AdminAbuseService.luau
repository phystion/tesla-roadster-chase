--!strict
-- AdminAbuseService: the server side of Admin Abuse (2026-11-04, user: "add admin abuse panel that will apply to all
-- servers"). Modelled on +1 Jump Verity's AdminEventService, with the admin's own head in a circle and nothing of Verity.
--   * Only admins (Config.Admins, re-checked on every command): a refused call is logged. Net rate-limits and type-checks.
--   * A command becomes a packet (Lib/AdminAbuseSync): this server at once, every other server by MessagingService, late
--     ones from a MemoryStore row. dispatch() drops ids it has seen and anything too old; handlers below do the work.
--   * What's running lives as attributes on ReplicatedStorage.AdminAbuseState (Shared/AdminAbuse/State): late joiners get it.
--   * The $ multiplier is a state attribute ChaseService's passMulti reads.
--   * The cinematic runs on each client from one start time; a client asks to be frozen (Lib/AdminFreeze) as its bars close,
--     says "done" at the end, and the server lets go by itself if it never does.
--   * A server that hears of a film too late to start with the others plays it a few seconds behind them (Cine.MinLead,
--     Cine.LateWindow), whole; a server opened after it was ordered doesn't. STOP goes in the same row, so it can't be missed.
-- Test hooks: AdminAbuseService.debug (Studio only).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local State = require(AA:WaitForChild("State"))

local Lib = script.Parent.Parent:WaitForChild("Lib")
local Sync = require(Lib:WaitForChild("AdminAbuseSync"))
local Freeze = require(Lib:WaitForChild("AdminFreeze"))

local Service = {}

local folder: Folder = nil :: any
local sync: any = nil
local seen: { [string]: number } = {}
local nextAllowed: { [Player]: number } = {}
local boostStamp = 0
local countdownStamp = 0
local cineStopStamp = 0
local serverBorn = 0 -- server time this server opened
local activeCine: any = nil -- { id, start, stop, stamp, skipped }
local handlers: { [string]: (any, any, boolean) -> () } = {}

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok and type(mod) == "table" then mod else nil
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function isAdmin(player: Player): boolean
	if Config.Admins[player.UserId] then
		return true
	end
	local g = Config.AdminGroup
	if g then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(g.id)
		end)
		return ok and rank >= g.rank
	end
	return false
end

local function number(value: any, low: number, high: number): number?
	local n = tonumber(value)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return math.clamp(n, low, high)
end

local function setAttr(name: string, value: any)
	if folder:GetAttribute(name) ~= value then
		folder:SetAttribute(name, value)
	end
end

---------------------------------------------------------------------------------------------
-- Packets
---------------------------------------------------------------------------------------------
local function setBoost(mult: number, from: number, untilT: number, stamp: number)
	if stamp < boostStamp then
		return
	end
	boostStamp = stamp
	setAttr("CashMulti", mult)
	setAttr("CashFrom", from)
	setAttr("CashUntil", untilT)
end

-- From the state row (this server missed the broadcast), a one-shot only counts while it's still news.
local function stale(packet: any, recovered: boolean): boolean
	return recovered and os.time() - (tonumber(packet.Sent) or 0) > Config.RowNews
end

handlers.Message = function(data, packet, recovered)
	if stale(packet, recovered) or type(data.Text) ~= "string" then
		return
	end
	Net.fireAll("AdminAbuse", "message", { by = data.By, byId = data.ById, text = data.Text })
end

handlers.Rsvp = function(data, packet, recovered)
	if stale(packet, recovered) or type(data.Event) ~= "string" then
		return
	end
	Net.fireAll("AdminAbuse", "rsvp", data.Event)
end

handlers.Countdown = function(data, packet)
	if (packet.Stamp or 0) < countdownStamp then
		return
	end
	countdownStamp = packet.Stamp or 0
	local u = tonumber(data.Until) or 0
	setAttr("CountdownUntil", if u > now() then u else 0)
end

handlers.Boost = function(data, packet)
	local mult = number(data.Mult, 1, Config.MaxCashMulti) or 1
	local untilT = tonumber(data.Until) or 0
	if untilT <= now() and mult > 1 then
		return -- an old row: its time is over
	end
	setBoost(mult, tonumber(data.From) or 0, untilT, packet.Stamp or 0)
end

local function endCine(id: string)
	if not activeCine or activeCine.id ~= id then
		return
	end
	activeCine = nil
	setAttr("CineBy", 0)
	setAttr("CineId", "")
	Freeze.releaseAll()
end

-- A film's picture is still up on this server (past it, only its grace is left: a new one may start).
local function cineBusy(): boolean
	return activeCine ~= nil and now() < activeCine.start + Config.Cine.Length
end

handlers.Cine = function(data, packet, _recovered)
	local start = tonumber(data.Start)
	if not start or (packet.Stamp or 0) < cineStopStamp or cineBusy() then
		return -- (stopped before this reached here; or one film at a time: two admins pressing at once get the first)
	end
	if activeCine then
		endCine(activeCine.id)
	end
	local C = Config.Cine
	local t = now()
	if start - t < C.MinLead then
		-- Too late to start with the others (message lost, a slow row). Never mid film: if this server was already open when
		-- it was ordered, its players get the whole film a little behind everyone else; one opened since doesn't play it.
		if serverBorn > start - C.Lead or t > start + C.LateWindow then
			return
		end
		start = t + C.MinLead
	end
	local stop = start + C.Length + C.Grace
	activeCine = { id = packet.Id, start = start, stop = stop, stamp = packet.Stamp or 0, skipped = {} }
	setAttr("CineStart", start)
	setAttr("CineBy", tonumber(data.By) or 0)
	setAttr("CineId", packet.Id)
	-- nobody gets arrested in the last seconds before it: an arrest already running ends before the picture starts
	task.delay(math.max(0, start - t - 6), function()
		if activeCine and activeCine.id == packet.Id then
			for _, player in Players:GetPlayers() do
				if not activeCine.skipped[player] then
					Freeze.holdChase(player)
				end
			end
		end
	end)
	task.delay(stop - t, function()
		endCine(packet.Id)
	end)
end

handlers.CineStop = function(data, packet)
	local stamp = packet.Stamp or 0
	cineStopStamp = math.max(cineStopStamp, stamp)
	if activeCine and stamp >= activeCine.stamp and (data.Target == nil or data.Target == activeCine.id) then
		endCine(activeCine.id)
	end
end

local function dispatch(packet: any, recovered: boolean)
	if type(packet) ~= "table" or type(packet.Id) ~= "string" or type(packet.Data) ~= "table" then
		return
	end
	if seen[packet.Id] then
		return
	end
	if not recovered and type(packet.Sent) == "number" and math.abs(os.time() - packet.Sent) > 120 then
		return
	end
	local fn = handlers[packet.Action]
	if not fn then
		return
	end
	seen[packet.Id] = os.clock()
	local ok, err = pcall(fn, packet.Data, packet, recovered)
	if not ok then
		warn("[AdminAbuse] " .. tostring(packet.Action) .. ": " .. tostring(err))
	end
end

---------------------------------------------------------------------------------------------
-- Commands from the panel (Net "AdminAbuse")
---------------------------------------------------------------------------------------------
local function filter(player: Player, text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	local cut = string.sub(text, 1, Config.MessageMax)
	local whole, bad = utf8.len(cut)
	if not whole then
		cut = string.sub(cut, 1, (bad :: number) - 1) -- the limit fell inside a letter: the filter refuses broken text
	end
	local value = cut:match("^%s*(.-)%s*$")
	if not value or value == "" then
		return nil
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(value, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

local commands: { [string]: (Player, ...any) -> () } = {}

commands.message = function(player, text)
	local filtered = filter(player, text)
	if filtered then
		sync:publish("Message", { Text = filtered, By = player.DisplayName, ById = player.UserId }, { Message = true })
	end
end

commands.rsvp = function(_player, id)
	if id == nil or (type(id) == "string" and id:match("^%s*$")) then
		id = ProgressConfig.EventRsvp and ProgressConfig.EventRsvp.id
	end
	if type(id) ~= "string" then
		return
	end
	local digits = id:match("^%s*(%d+)%s*$") -- digits only: a typo never reaches every client's SocialService
	if digits and #digits >= 10 and #digits <= 25 then
		sync:publish("Rsvp", { Event = digits }, { Rsvp = true })
	end
end

commands.countdown = function(_player, mins, secs)
	local untilT = 0
	if mins ~= "stop" then
		local m, s = number(mins, 0, 1440) or 0, number(secs, 0, 86400) or 0
		local total = math.min(m * 60 + s, Config.MaxCountdownSeconds)
		if total <= 0 then
			return
		end
		untilT = now() + total
	end
	local data = { Until = untilT }
	sync:publish("Countdown", data, { Countdown = true })
end

commands.boost = function(_player, mult, mins, secs)
	if mult == "stop" then
		sync:publish("Boost", { Mult = 1, From = 0, Until = 0 }, { Boost = true })
		return
	end
	local m = number(mult, 1, Config.MaxCashMulti)
	if not m or m <= 1 then
		return
	end
	local total = math.min((number(mins, 0, 1440) or 0) * 60 + (number(secs, 0, 86400) or 0), Config.MaxBoostSeconds)
	if total <= 0 then
		total = 300
	end
	local t = now()
	sync:publish("Boost", { Mult = m, From = t, Until = t + total }, { Boost = true })
end

commands.cine = function(player, what)
	if what == "stop" then
		local target = activeCine and activeCine.id
		sync:publish("CineStop", { Target = target }, { Cine = true }) -- (in the row too: a server that missed it, or opens now, knows)
		return
	end
	if what ~= "play" or cineBusy() then
		return
	end
	-- By: whoever pressed PLAY always gets the film (AdminAbuseController), wherever they are in the game
	sync:publish("Cine", { Start = now() + Config.Cine.Lead, By = player.UserId }, { Cine = true })
end

local function onCommand(player: Player, cmd: string, ...: any)
	if not isAdmin(player) then
		warn(("[AdminAbuse] refused %s from %s (%d): not an admin"):format(tostring(cmd), player.Name, player.UserId))
		Service.refused += 1
		return
	end
	local fn = commands[cmd]
	if not fn then
		warn("[AdminAbuse] unknown command " .. tostring(cmd))
		return
	end
	local t = os.clock()
	if t < (nextAllowed[player] or 0) then
		return
	end
	nextAllowed[player] = t + Config.CommandGap
	fn(player, ...)
end

-- A client about its own cinematic: anyone may, it only ever holds or frees that one player, and only while one runs.
local function onCine(player: Player, what: string, id: string)
	if what == "skip" or what == "done" then
		if activeCine then
			activeCine.skipped[player] = true
		end
		Freeze.release(player)
		return
	end
	if what == "freeze" and activeCine and activeCine.id == id and now() < activeCine.stop then
		Freeze.hold(player)
	end
end

---------------------------------------------------------------------------------------------
-- The stage's buildings: one of each low-part kit building off the server's whole map (a client far from them hasn't got
-- them: streaming), tags off, into ReplicatedStorage. CineStage draws plain blocks if one isn't there.
---------------------------------------------------------------------------------------------
local function buildStageKit()
	local CollectionService = game:GetService("CollectionService")
	local kit = Instance.new("Folder")
	kit.Name = "AdminAbuseKit"
	local map = workspace:FindFirstChild("Map")
	local downtown = map and map:FindFirstChild("Downtown")
	local buildings = downtown and downtown:FindFirstChild("Buildings")
	local want = Config.StageKit
	if buildings then
		for _, name in want do
			for _, m in buildings:GetChildren() do
				if m.Name == name and m:IsA("Model") then
					local was = m.Archivable
					m.Archivable = true
					local c = m:Clone()
					m.Archivable = was
					for _, tag in CollectionService:GetTags(c) do
						c:RemoveTag(tag)
					end
					for _, d in c:GetDescendants() do
						for _, tag in CollectionService:GetTags(d) do
							d:RemoveTag(tag)
						end
						if d:IsA("LuaSourceContainer") then
							d:Destroy()
						elseif d:IsA("BasePart") then
							d.Anchored = true
							d.CanCollide = false
							d.CanTouch = false
							d.CanQuery = false
						end
					end
					c.Parent = kit
					break
				end
			end
		end
	end
	kit.Parent = ReplicatedStorage
	return #kit:GetChildren()
end

---------------------------------------------------------------------------------------------

function Service:Init()
	Service.refused = 0
	serverBorn = now()
	folder = Instance.new("Folder")
	folder.Name = State.FolderName
	folder:SetAttribute("CashMulti", 1)
	folder:SetAttribute("CashFrom", 0)
	folder:SetAttribute("CashUntil", 0)
	folder:SetAttribute("CountdownUntil", 0)
	folder:SetAttribute("CineId", "")
	folder:SetAttribute("CineStart", 0)
	folder:SetAttribute("CineBy", 0)
	folder.Parent = ReplicatedStorage
	Net.on("AdminAbuse", onCommand)
	Net.on("AdminCine", onCine)
	local function added(player: Player)
		if isAdmin(player) then
			player:SetAttribute("AdminAbuseAdmin", true)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		nextAllowed[p] = nil
		Freeze.release(p)
	end)
end

function Service:Start()
	Freeze.bind({ chase = svc("ChaseService"), police = svc("PoliceService"), character = svc("CharacterService") })
	local okKit, kitN = pcall(buildStageKit)
	if not okKit then
		warn("[AdminAbuse] stage kit:", kitN)
	end
	sync = Sync.new({ dispatch = dispatch })
	sync:start()
	-- forget old ids now and then
	task.spawn(function()
		while true do
			task.wait(60)
			local t = os.clock()
			for id, at in seen do
				if t - at > 900 then
					seen[id] = nil
				end
			end
		end
	end)
	if RunService:IsStudio() then
		Service.debug = {
			sync = sync,
			freeze = Freeze,
			seen = seen,
			state = function()
				return { cine = activeCine, refused = Service.refused, kit = kitN, log = sync.log }
			end,
			-- as a server that opened just now: nothing seen, the state row read
			lateServer = function()
				table.clear(seen)
				boostStamp, countdownStamp = 0, 0
				sync:debugPoll()
			end,
			command = onCommand,
		}
	end
end

return Service
