--!strict
-- AdminAbuseService: the server side of Admin Abuse (2026-11-04, user: "add admin abuse panel that will apply to all
-- servers"). Modelled on +1 Jump Verity's AdminEventService, with the admin's own head in a circle and nothing of Verity.
--   * Only admins (Config.Admins, re-checked on every command): a refused call is logged. Net rate-limits and type-checks.
--   * A command becomes a packet (Lib/AdminAbuseSync): this server at once, every other server by MessagingService, late
--     ones from a MemoryStore row. dispatch() drops ids it has seen and anything too old; handlers below do the work.
--   * What's running lives as attributes on ReplicatedStorage.AdminAbuseState (Shared/AdminAbuse/State): late joiners get it.
--   * Rewards are paid here, once per wheel per player, kept in the profile (profile.adminEvents) so that a player who
--     changes server can't be paid twice. The $ multiplier is a state attribute ChaseService's passMulti reads.
--   * The cinematic runs on each client from one start time; a client asks to be frozen (Lib/AdminFreeze) as its bars close,
--     says "done" at the end, and the server lets go by itself if it never does.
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
local rng = Random.new()
local seen: { [string]: number } = {}
local nextAllowed: { [Player]: number } = {}
local boostStamp = 0
local countdownStamp = 0
local activeWheel: any = nil -- { id, slice, start, landing }
local activeCine: any = nil -- { id, start, stop }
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
-- Rewards
---------------------------------------------------------------------------------------------
local function alreadyPaid(profile: any, eventId: string): boolean
	return type(profile.adminEvents) == "table" and profile.adminEvents[eventId] ~= nil
end

local function markPaid(profile: any, eventId: string)
	if type(profile.adminEvents) ~= "table" then
		profile.adminEvents = {}
	end
	profile.adminEvents[eventId] = os.time()
	-- only the newest few are worth keeping
	local list = {}
	for id, at in profile.adminEvents do
		table.insert(list, { id = id, at = tonumber(at) or 0 })
	end
	if #list > 12 then
		table.sort(list, function(a, b)
			return a.at > b.at
		end)
		for i = 13, #list do
			profile.adminEvents[list[i].id] = nil
		end
	end
end

-- A wheel's crate or cash drop for one player. Once, whichever way the wheel reached this server.
local function pay(player: Player, slice: any, eventId: string)
	local DS = svc("DataService")
	if not DS or not player.Parent then
		return
	end
	DS:onReady(player, function(profile: any)
		if not player.Parent or alreadyPaid(profile, eventId) then
			return
		end
		markPaid(profile, eventId)
		if slice.kind == "crate" then
			local Shop = svc("ShopService")
			if Shop then
				Shop:giveCrate(player, slice.crate, slice.n or 1)
			end
			DS:push(player)
		elseif slice.kind == "drop" then
			DS:addCash(player, slice.cash, "AdminWheel")
		end
		Net.fire(player, "AdminAbuse", "paid", { event = eventId, slice = slice.id })
	end)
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

handlers.Message = function(data, _packet, recovered)
	if recovered or type(data.Text) ~= "string" then
		return
	end
	Net.fireAll("AdminAbuse", "message", { by = data.By, byId = data.ById, text = data.Text })
end

handlers.Rsvp = function(data, _packet, recovered)
	if recovered or type(data.Event) ~= "string" then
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

-- A wheel: every server shows the same slice from the same start, and pays at the landing.
handlers.Wheel = function(data, packet, recovered)
	local slice = Config.sliceById(data.Slice)
	local start = tonumber(data.Start)
	if not slice or not start then
		return
	end
	local landing = start + Config.wheelLands()
	local t = now()
	if slice.kind == "cash" and data.Boost then
		setBoost(data.Boost.Mult, data.Boost.From, data.Boost.Until, packet.Stamp or 0)
	end
	if t > landing + Config.Wheel.GrantGrace then
		return -- long over: a late server only needed the timer above
	end
	activeWheel = { id = packet.Id, slice = slice, start = start, landing = landing }
	if not recovered or t < landing + Config.Wheel.Hold then
		setAttr("WheelSlice", slice.id)
		setAttr("WheelStart", start)
		setAttr("WheelId", packet.Id)
	end
	if slice.kind ~= "cash" then
		task.delay(math.max(0, landing - t), function()
			for _, player in Players:GetPlayers() do
				pay(player, slice, packet.Id)
			end
		end)
	end
end

local function endCine(id: string)
	if not activeCine or activeCine.id ~= id then
		return
	end
	activeCine = nil
	setAttr("CineId", "")
	Freeze.releaseAll()
end

handlers.Cine = function(data, packet, recovered)
	local start = tonumber(data.Start)
	if not start then
		return
	end
	local t = now()
	if t >= start then
		-- this server heard too late to start with the others (or it opened afterwards): never mid film
		if recovered or t > start + 3 then
			return
		end
	end
	local stop = start + Config.Cine.Length + Config.Cine.Grace
	activeCine = { id = packet.Id, start = start, stop = stop, skipped = {} }
	setAttr("CineStart", start)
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

handlers.CineStop = function(data)
	if activeCine and (data.Target == nil or data.Target == activeCine.id) then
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
	local value = string.sub(text, 1, Config.MessageMax):match("^%s*(.-)%s*$")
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
		sync:publish("Message", { Text = filtered, By = player.DisplayName, ById = player.UserId })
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
		sync:publish("Rsvp", { Event = digits })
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

commands.wheel = function(_player, sliceId)
	if activeWheel and now() < activeWheel.landing + Config.Wheel.Hold + Config.Wheel.SlideOut then
		return -- one wheel at a time
	end
	local id = if type(sliceId) == "string" and sliceId ~= "" then sliceId else Config.rollSlice(rng)
	local slice = Config.sliceById(id)
	if not slice then
		return
	end
	local start = now() + Config.Wheel.Lead
	local data: any = { Slice = id, Start = start }
	local rows: any = { Wheel = true }
	if slice.kind == "cash" then
		local from = start + Config.wheelLands()
		data.Boost = { Mult = slice.mult, From = from, Until = from + slice.secs }
		-- its own row too: a server opening an hour later still needs the timer, not the wheel
		rows.Boost = {
			Id = game:GetService("HttpService"):GenerateGUID(false), Sent = os.time(), Stamp = DateTime.now().UnixTimestampMillis,
			Action = "Boost", Data = data.Boost,
		}
	end
	sync:publish("Wheel", data, rows)
end

commands.cine = function(_player, what)
	if what == "stop" then
		local target = activeCine and activeCine.id
		sync:publish("CineStop", { Target = target })
		return
	end
	if what ~= "play" or activeCine then
		return
	end
	sync:publish("Cine", { Start = now() + Config.Cine.Lead }, { Cine = true })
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
	folder = Instance.new("Folder")
	folder.Name = State.FolderName
	folder:SetAttribute("CashMulti", 1)
	folder:SetAttribute("CashFrom", 0)
	folder:SetAttribute("CashUntil", 0)
	folder:SetAttribute("CountdownUntil", 0)
	folder:SetAttribute("WheelId", "")
	folder:SetAttribute("WheelSlice", "")
	folder:SetAttribute("WheelStart", 0)
	folder:SetAttribute("CineId", "")
	folder:SetAttribute("CineStart", 0)
	folder.Parent = ReplicatedStorage
	Net.on("AdminAbuse", onCommand)
	Net.on("AdminCine", onCine)
	local function added(player: Player)
		if isAdmin(player) then
			player:SetAttribute("AdminAbuseAdmin", true)
		end
		-- a wheel just landed: someone joining inside the grace still gets its crate or cash
		local w = activeWheel
		if w and w.slice.kind ~= "cash" and now() < w.landing + Config.Wheel.GrantGrace then
			task.delay(math.max(0, w.landing - now()), function()
				pay(player, w.slice, w.id)
			end)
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
				return { wheel = activeWheel, cine = activeCine, refused = Service.refused, kit = kitN, log = sync.log }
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
