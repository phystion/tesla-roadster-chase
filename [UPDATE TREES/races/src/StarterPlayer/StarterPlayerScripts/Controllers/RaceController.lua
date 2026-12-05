--!strict
-- RaceController (ui agent, races local copy 2026-11-06): the client's race state, from the server's "Race" messages and the
-- Player attributes (SPEC section 4.4), and the driver of the race screens:
--   UI/RaceAlerts   invite popups, the scheduled heads-up banner (top centre)
--   UI/RaceMoments  RACE IN 3 / 2 / 1, the start lights, GO, the "1ST" moment, the results card
--   UI/RaceHud      PLACE / CHECKPOINT / TIME, the next checkpoint (3D marker, screen-edge chevron, minimap mark),
--                   the respawn sound
--   UI/RacesPanel   (PanelHost.open("Races")) reads this module and calls the senders below
-- User, 2026-11-06: "races can also be custom races with friends or inviting random people in the lobby. Players can turn this
-- off in settings ... players when races starts gets a Race in: 3, etc timer with sfx. It takes them to the game."
-- Third pass (2026-11-06): the best-time boards (user: "add leaderboards for fastest time for each map": board / boards /
-- best below, the server's RaceBoard function), and the camera facing forward at the race start (user: "when starting a race
-- player should always be looking forward in car": CameraController.snapForward from "grid" until just after GO, and again
-- at "go"; only then: the game never steers the player's camera otherwise).
-- Fourth pass (2026-11-06, user: "dont make the race automatic ... make it not skip but Join", "when you come back from race
-- have a vfx that shows the money + you got and it going into your balence"): the scheduled races are opt-in (join / joined
-- below; RaceSkip is no longer sent), and the race's winnings are held off the HUD's balance from "finish" until the trip
-- home ("end"), where RaceMoments.payout flies them into it.
--
-- API
--   RaceController.state            { lobby?, invites = { [id] = invite }, soon?, count?, grid?, goAt?, cp?, finish?, results?,
--                                     joinWant? = { on, slot, at } (my JOIN / LEAVE press while the server's answer comes),
--                                     joinNo? = { why, at } (a refused JOIN, the server's "joinNo") }
--   RaceController.attr(name)       a Player attribute (RaceState, RaceTrack, RaceNext, RaceLap, RacePos, RaceCount,
--                                     RaceStartAt, RaceInvites, RaceId, RaceJoined)
--   RaceController.nextAt() / nextTrack()   ReplicatedStorage.RaceState NextAt / NextTrack (nil = not known yet)
--   RaceController.now()            server time
--   RaceController.racesOn()        the RACES setting (profile.settings.races ~= false)
--   RaceController.tracks() / track(id)   RaceTracks + TrackKit.resolve, for display: { id, name, kind, laps, order,
--                                     allowFly, length, cps = { CFrame-bearing entries } } (an empty list while there are none)
--   RaceController.isFriend(userId) -> boolean?   (nil = still asking; cached)
--   RaceController.players() / playerById(userId)   the players in the server
--   RaceController.create(trackId) / invite(userId) / inviteAll() / reply(lobbyId, accept) / start() / leave() / join(on) /
--                     respawn()     the ToServer remotes (a remote this server doesn't have yet is not sent)
--   RaceController.joined(at?)      am I in the scheduled race at `at` (default: the next one)? The server's RaceJoined, or my
--                                     own JOIN / LEAVE press for JOIN_PENDING s while its answer comes
--   RaceController.joinedAt()       the slot RaceJoined names (a join after a count-in has begun is for the slot after)
--   RaceController.joinNoText()     a refused JOIN's short reason for a moment after "joinNo" (RaceUIConfig.JoinNo), or nil
--   RaceController.schedule()       { CountIn, Every } (RaceConfig.Schedule)
--   RaceController.on(fn(kind, data)) -> { Disconnect }    every message (and "attr" when an attribute changed; "board" (track
--                                     id) / "boards" when a best-time list came in)
--   RaceController.board(trackId) -> data?, fresh   one map's best times, never yields: { track, rows = { { rank, userId,
--                                     name, user, ms } } (fastest first, at most 10), me = { ms?, rank? } } or nil (asked, the
--                                     answer comes as "board"); cached RaceUIConfig.Board.Fresh s
--   RaceController.boards() -> data?, fresh   every map's record: { tracks = { [trackId] = { name, userId, ms } }, pending }
--   RaceController.best(trackId) -> ms?   my best on a map (profile.raceBest, or a new best from "finish" before the profile)
--   RaceController.inject(kind, data)   the same path as a server message (tools\ui_preview.lua)
--   RaceController.debugAttrs / debugState / debugTracks / debugNow / debugBoards / debugCamera   preview overrides (nil in
--                                     the game)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RaceController = {}

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RaceUIConfig = require(Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig") :: any)
local Net: any = nil

RaceController.debugAttrs = nil :: { [string]: any }?
RaceController.debugState = nil :: { [string]: any }?
RaceController.debugTracks = nil :: { any }?
RaceController.debugNow = nil :: number?
RaceController.debugUI = nil :: any

local state = {
	lobby = nil :: any,
	invites = {} :: { [string]: any },
	soon = nil :: any,
	count = nil :: any,
	grid = nil :: any,
	goAt = nil :: number?,
	cp = nil :: any,
	finish = nil :: any,
	results = nil :: any,
	joinWant = nil :: any,
	joinNo = nil :: any,
}
RaceController.state = state

local listeners: { (string, any) -> () } = {}
local uiMods: { [string]: any } = {}

local ATTRS = {
	"RaceState", "RaceId", "RaceTrack", "RaceNext", "RaceLap", "RacePos", "RaceCount", "RaceStartAt", "RaceInvites", "RaceJoined",
}

local function uiFolder(): Instance?
	local sps = player:FindFirstChildOfClass("PlayerScripts") or StarterPlayer:FindFirstChild("StarterPlayerScripts")
	return sps and sps:FindFirstChild("UI")
end

-- A race UI module, required lazily (UI modules are siblings of Controllers; the preview tool puts its own in debugUI).
local function ui(name: string): any
	if RaceController.debugUI and RaceController.debugUI[name] then
		return RaceController.debugUI[name]
	end
	local m = uiMods[name]
	if m ~= nil then
		return m or nil
	end
	local folder = (script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("UI")) or uiFolder()
	local mod = folder and folder:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, r = pcall(require, mod :: any)
	if not ok then
		warn("[RaceController] " .. name .. ":", r)
	end
	uiMods[name] = if ok then r else false
	return if ok then r else nil
end
RaceController.ui = ui

function RaceController.now(): number
	return RaceController.debugNow or workspace:GetServerTimeNow()
end

function RaceController.attr(name: string): any
	local d = RaceController.debugAttrs
	if d then
		return d[name]
	end
	return player:GetAttribute(name)
end

local function stateFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("RaceState")
end

function RaceController.nextAt(): number?
	local d = RaceController.debugState
	if d then
		return d.NextAt
	end
	local f = stateFolder()
	local v = f and f:GetAttribute("NextAt")
	return if type(v) == "number" then v else nil
end

function RaceController.nextTrack(): string?
	local d = RaceController.debugState
	if d then
		return d.NextTrack
	end
	local f = stateFolder()
	local v = f and f:GetAttribute("NextTrack")
	return if type(v) == "string" then v else nil
end

-- The profile UIController holds (the server's Profile push), or nil.
local uiCtl: any = nil
local function profile(): any
	local u = RaceController.debugUI and RaceController.debugUI.UIController
	if not u then
		if uiCtl == nil then
			local folder = uiFolder()
			local m = folder and folder:FindFirstChild("UIController")
			local ok, r = pcall(function()
				return if m then require(m :: any) else nil
			end)
			uiCtl = if ok and r then r else nil
		end
		u = uiCtl
	end
	local p = u and u.profile
	return if type(p) == "table" then p else nil
end
RaceController.profile = profile

function RaceController.racesOn(): boolean
	local p = profile()
	local s = p and type(p.settings) == "table" and p.settings or nil
	return not (s and s.races == false)
end

-- My best time on a map (ms): the profile's (the server keeps profile.raceBest), or a new best "finish" just told us about
-- (the profile push can come a moment later).
local localBest: { [string]: number } = {}
function RaceController.best(trackId: string?): number?
	if type(trackId) ~= "string" then
		return nil
	end
	local p = profile()
	local b = p and type(p.raceBest) == "table" and tonumber(p.raceBest[trackId]) or nil
	local l = localBest[trackId]
	if l and (not b or l < b) then
		return l
	end
	return b
end

-- The bests as one string (RacesPanel redraws its boards when it changes).
function RaceController.bestKey(): string
	local p = profile()
	local parts = {}
	if p and type(p.raceBest) == "table" then
		for id, ms in p.raceBest do
			table.insert(parts, tostring(id) .. "=" .. tostring(ms))
		end
	end
	for id, ms in localBest do
		table.insert(parts, "L" .. id .. "=" .. tostring(ms))
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

---------------------------------------------------------------------------------------------
-- Tracks (sky agent's RaceTracks + TrackKit; display only)
---------------------------------------------------------------------------------------------
local trackCache: { [string]: any } = {}
local trackList: { any }? = nil
local trackListAt = -math.huge

local function resolveOne(t: any, TrackKit: any): any
	local out = {
		id = t.id, name = t.name or t.id, kind = t.kind, laps = t.laps or 1, order = t.order or 99,
		allowFly = t.allowFly == true, length = 0, cps = {},
	}
	if TrackKit and TrackKit.resolve then
		local ok, r = pcall(TrackKit.resolve, t)
		if ok and type(r) == "table" then
			out.length = tonumber(r.length) or 0
			out.cps = if type(r.cps) == "table" then r.cps else {}
			out.laps = r.laps or out.laps
			out.focus = r.focus
		end
	end
	return out
end

-- Reads the tracks in its own thread: RaceTracks / TrackKit may yield on require (a missing child: WaitForChild), and the panel or
-- the HUD must never hang on it. Until the first read is done the list is empty; "tracks" is emitted when it changes.
local loading = false
local function loadTracks()
	if loading then
		return
	end
	loading = true
	task.spawn(function()
		local list = {}
		local race = Shared:FindFirstChild("Race")
		local rtMod = race and race:FindFirstChild("RaceTracks")
		local tkMod = race and race:FindFirstChild("TrackKit")
		if rtMod then
			local okR, RaceTracks = pcall(require, rtMod :: any)
			local okT, TrackKit = pcall(function()
				return if tkMod then require(tkMod :: any) else nil
			end)
			if okR and type(RaceTracks) == "table" and RaceTracks.all then
				local okA, all = pcall(RaceTracks.all)
				if okA and type(all) == "table" then
					for _, t in all do
						if type(t) == "table" and type(t.id) == "string" then
							local r = trackCache[t.id] or resolveOne(t, if okT then TrackKit else nil)
							trackCache[t.id] = r
							table.insert(list, r)
						end
					end
				end
			end
		end
		table.sort(list, function(a, b)
			return a.order < b.order
		end)
		local changed = trackList == nil or #trackList ~= #list
		trackList = list
		trackListAt = os.clock()
		loading = false
		if changed then
			RaceController.emit("tracks", #list)
		end
	end)
end

function RaceController.tracks(): { any }
	if RaceController.debugTracks then
		return RaceController.debugTracks
	end
	-- a fresh read now and then (the sky / city agents' tracks can arrive later)
	if not trackList or os.clock() - trackListAt > (if #trackList == 0 then 5 else 60) then
		loadTracks()
	end
	return trackList or {}
end

function RaceController.track(id: string?): any
	if type(id) ~= "string" then
		return nil
	end
	for _, t in RaceController.tracks() do
		if t.id == id then
			return t
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------
-- Players (the preview tool fakes a server full of them)
---------------------------------------------------------------------------------------------
RaceController.debugPlayers = nil :: { any }?

function RaceController.players(): { any }
	return RaceController.debugPlayers or Players:GetPlayers()
end

function RaceController.playerById(userId: number): any
	if RaceController.debugPlayers then
		for _, p in RaceController.debugPlayers do
			if p.UserId == userId then
				return p
			end
		end
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

---------------------------------------------------------------------------------------------
-- Friends (Player:IsFriendsWith yields: asked once per player, cached)
---------------------------------------------------------------------------------------------
local friends: { [number]: boolean } = {}
local asking: { [number]: boolean } = {}
RaceController.debugFriends = nil :: { [number]: boolean }?

function RaceController.isFriend(userId: number): boolean?
	local d = RaceController.debugFriends
	if d then
		return d[userId] == true
	end
	local v = friends[userId]
	if v ~= nil then
		return v
	end
	if not asking[userId] then
		asking[userId] = true
		task.spawn(function()
			local ok, r = pcall(function()
				return player:IsFriendsWith(userId)
			end)
			friends[userId] = ok and r == true
			asking[userId] = nil
			RaceController.emit("friends", userId)
		end)
	end
	return nil
end

---------------------------------------------------------------------------------------------
-- Best-time boards (the server's RaceBoard function, Lib/RaceBoard; user: "add leaderboards for fastest time for each map")
---------------------------------------------------------------------------------------------
-- One entry per key (a track id, or "*" = every map's record): the last good answer, when it came, whether it was fresh, when
-- a screen last asked. Asks go out one at a time, at least Board.Gap s apart (the function's rate is 3 a second), each in
-- its own thread: a screen never waits for one. A reply that isn't fresh (an older list while the server reads the store)
-- or still pending (some maps not read yet), or no reply, is asked again Board.Retry s later while a screen keeps asking.
RaceController.debugBoards = nil :: { [string]: any }? -- the preview tool: { ["*"] = summary, [trackId] = board }
local BOARD = RaceUIConfig.Board
local boardCache: { [string]: any } = {}
local boardQueue: { string } = {}
local boardPumping = false
local lastAsk = -math.huge

local function boardRemote(): boolean
	local r = ReplicatedStorage:FindFirstChild("Remotes")
	local f = r and r:FindFirstChild("RaceBoard")
	return f ~= nil and f:IsA("RemoteFunction")
end

-- The server's answer, checked field by field (a bad row is dropped, never an error in a screen).
local function cleanBoard(key: string, r: any): any
	if type(r) ~= "table" or r.ok ~= true then
		return nil
	end
	if key == "*" then
		local tracks = {}
		if type(r.tracks) == "table" then
			for id, t in r.tracks do
				local ms = type(t) == "table" and tonumber(t.ms) or nil
				if type(id) == "string" and ms then
					tracks[id] = { name = tostring(t.name or ""), userId = tonumber(t.userId) or 0, ms = ms }
				end
			end
		end
		return { tracks = tracks, pending = r.pending == true }
	end
	local rows = {}
	if type(r.rows) == "table" then
		for i, row in r.rows do
			local ms = type(row) == "table" and tonumber(row.ms) or nil
			if ms then
				table.insert(rows, {
					rank = tonumber(row.rank) or i, userId = tonumber(row.userId) or 0, name = tostring(row.name or ""),
					user = tostring(row.user or ""), ms = ms,
				})
			end
		end
	end
	-- fastest first, then the top BOARD.Rows (the server sends them in order; this only guards a reply that doesn't)
	table.sort(rows, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.ms < b.ms
	end)
	while #rows > BOARD.Rows do
		table.remove(rows)
	end
	local me = if type(r.me) == "table" then r.me else {}
	return { track = key, rows = rows, me = { ms = tonumber(me.ms), rank = tonumber(me.rank) }, fresh = r.fresh ~= false }
end

local function boardEntry(key: string): any
	local e = boardCache[key]
	if not e then
		e = { data = nil, at = -math.huge, fresh = false, asked = -math.huge, busy = false, queued = false, sig = nil }
		boardCache[key] = e
	end
	return e
end

-- What a list shows, as one string: a reply that changes nothing redraws nothing (a screen asks again every few seconds
-- while the server is still reading).
local function boardSig(key: string, d: any): string
	local parts = {}
	if key == "*" then
		for id, t in d.tracks do
			table.insert(parts, tostring(id) .. "=" .. tostring(t.ms) .. ":" .. tostring(t.userId) .. ":" .. tostring(t.name))
		end
		table.sort(parts)
		table.insert(parts, if d.pending then "pending" else "done")
	else
		for _, r in d.rows do
			table.insert(parts, tostring(r.rank) .. ":" .. tostring(r.userId) .. ":" .. tostring(r.ms) .. ":" .. tostring(r.name))
		end
		table.insert(parts, "me " .. tostring(d.me.ms) .. "/" .. tostring(d.me.rank))
		table.insert(parts, if d.fresh then "fresh" else "old")
	end
	return table.concat(parts, ",")
end

local function boardDue(e: any): boolean
	if e.busy or e.queued then
		return false
	end
	local age = os.clock() - e.at
	if e.data == nil or not e.fresh then
		return age >= BOARD.Retry - 0.05
	end
	return age >= BOARD.Fresh
end

local requestBoard: (string) -> ()
local function pumpBoards()
	if boardPumping then
		return
	end
	boardPumping = true
	task.spawn(function()
		while #boardQueue > 0 do
			local key = table.remove(boardQueue, 1) :: string
			local e = boardEntry(key)
			e.queued = false
			local pause = lastAsk + BOARD.Gap - os.clock()
			if pause > 0 then
				task.wait(pause)
			end
			local result = nil
			if Net and boardRemote() then
				e.busy = true
				lastAsk = os.clock()
				local ok, r = pcall(function()
					return Net.invoke("RaceBoard", key)
				end)
				e.busy = false
				result = if ok then cleanBoard(key, r) else nil
			end
			e.at = os.clock()
			if result then
				local sig = boardSig(key, result)
				local changed = sig ~= e.sig
				e.sig = sig
				e.data = result
				e.fresh = if key == "*" then not result.pending else result.fresh
				-- a screen redraws when the list changed, or while the server is still reading it (its redraw asks again, so
				-- the asks go on while that screen stays open); an unchanged fresh list redraws nothing
				if changed or not e.fresh then
					RaceController.emit(if key == "*" then "boards" else "board", key)
				end
			end
			if (not result or not e.fresh) and os.clock() - e.asked < BOARD.Wanted then
				task.delay(BOARD.Retry, function()
					if os.clock() - boardEntry(key).asked < BOARD.Wanted then
						requestBoard(key)
					end
				end)
			end
		end
		boardPumping = false
	end)
end

requestBoard = function(key: string)
	local e = boardEntry(key)
	if boardDue(e) then
		e.queued = true
		table.insert(boardQueue, key)
		pumpBoards()
	end
end

-- One map's best times (see the API at the top). Never yields.
function RaceController.board(trackId: string?): (any, boolean)
	if type(trackId) ~= "string" or trackId == "*" then
		return nil, false
	end
	local d = RaceController.debugBoards
	if d then
		return d[trackId], true
	end
	local e = boardEntry(trackId)
	e.asked = os.clock()
	requestBoard(trackId)
	return e.data, e.fresh
end

-- Every map's record (see the API at the top). Never yields.
function RaceController.boards(): (any, boolean)
	local d = RaceController.debugBoards
	if d then
		return d["*"], true
	end
	local e = boardEntry("*")
	e.asked = os.clock()
	requestBoard("*")
	return e.data, e.fresh
end

-- A new best on this map: the lists that hold it are asked again at the next look.
local function boardsChanged(trackId: string?)
	for _, key in { trackId, "*" } do
		local e = if type(key) == "string" then boardCache[key] else nil
		if e then
			e.at = -math.huge
		end
	end
end

---------------------------------------------------------------------------------------------
-- The camera at the race start (CameraController.snapForward)
---------------------------------------------------------------------------------------------
RaceController.debugCamera = nil :: any -- the preview tool's stand-in (records the calls)
local camMod: any = nil
local function camera(): any
	if RaceController.debugCamera then
		return RaceController.debugCamera
	end
	if camMod == nil then
		local m = script.Parent and script.Parent:FindFirstChild("CameraController")
		local ok, r = pcall(function()
			return if m then require(m :: any) else nil
		end)
		camMod = if ok and type(r) == "table" then r else false
	end
	return camMod or nil
end

-- The driving camera looks straight ahead along the car for `seconds` (third person straight behind it with no ease, first
-- person with the free look back at the middle). Only at the race start.
local function faceForward(seconds: number)
	local cam = camera()
	if cam and cam.snapForward then
		local ok, err = pcall(cam.snapForward, seconds)
		if not ok then
			warn("[RaceController] camera:", err)
		end
	end
end

---------------------------------------------------------------------------------------------
-- Senders
---------------------------------------------------------------------------------------------
RaceController.sent = {} :: { string } -- the preview tool reads these
local missingRemote: { [string]: boolean } = {}

local function send(name: string, ...: any)
	local args = table.pack(...)
	local words = { name }
	for i = 1, args.n do
		table.insert(words, tostring(args[i]))
	end
	table.insert(RaceController.sent, table.concat(words, " "))
	if #RaceController.sent > 40 then
		table.remove(RaceController.sent, 1)
	end
	if RaceController.debugAttrs or not Net then
		return
	end
	-- a remote this server doesn't have yet (a newer client than server): not sent (Net.send would wait 10 s for it, then
	-- error, in the button's own thread)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not (remotes and remotes:FindFirstChild(name)) then
		if not missingRemote[name] then
			missingRemote[name] = true
			warn("[RaceController] no " .. name .. " remote on this server yet")
		end
		return
	end
	local ok, err = pcall(function()
		Net.send(name, table.unpack(args, 1, args.n))
	end)
	if not ok then
		warn("[RaceController] " .. name .. ":", err)
	end
end

function RaceController.create(trackId: string)
	send("RaceCreate", trackId)
end
function RaceController.invite(userId: number)
	send("RaceInvite", userId)
end
function RaceController.inviteAll()
	send("RaceInvite", 0)
end
function RaceController.reply(lobbyId: string, accept: boolean)
	-- gone from the list at once (the server's inviteGone confirms)
	state.invites[lobbyId] = nil
	send("RaceReply", lobbyId, accept)
	RaceController.emit("inviteGone", { id = lobbyId })
end
function RaceController.start()
	send("RaceStart")
end
function RaceController.leave()
	send("RaceLeave")
end
function RaceController.respawn()
	send("RaceRespawn")
end

-- The scheduled races are opt-in (fourth pass, user: "dont make the race automatic ... make it not skip but Join"): JOIN
-- (RaceJoin true) any time before the race, LEAVE (RaceJoin false). The server's Player attribute RaceJoined = the NextAt of
-- the slot I'm in (nil = not joined; cleared at the count-in, on leave, when I get busy); only joined players are taken in.
-- A press shows at once: for JOIN_PENDING s my own choice stands in for the server's answer (its attribute rules once it
-- agrees, or after that time).
local JOIN_PENDING = 3
local JOIN_NO_SHOW = 3.5 -- s: a refused join's reason ("joinNo") shows this long by the JOIN button
-- leaving the world for these while joined = out of the race (the server can't see ClientMode, a client-only attribute)
local LEAVE_MODES: { [string]: boolean } = { Menu = true, Intro = true, Garage = true }

-- RaceConfig.Schedule (CountIn, Every), read once; the defaults if it can't be read
local schedule: any = nil
local function scheduleCfg(): any
	if schedule == nil then
		local ok, cfg = pcall(function()
			return require(Shared:WaitForChild("Race"):WaitForChild("RaceConfig") :: any)
		end)
		local s = ok and type(cfg) == "table" and cfg.Schedule or nil
		schedule = {
			CountIn = tonumber(s and s.CountIn) or 3,
			Every = tonumber(s and s.Every) or 900,
		}
	end
	return schedule
end
function RaceController.schedule(): any
	return scheduleCfg()
end

-- The slot the server's RaceJoined names (its NextAt), or nil.
function RaceController.joinedAt(): number?
	return tonumber(RaceController.attr("RaceJoined"))
end

local function attrJoined(at: number?): boolean
	local j = RaceController.joinedAt()
	if not j then
		return false
	end
	return at == nil or math.abs(j - at) < 1
end

function RaceController.joined(at: number?): boolean
	local slot = if at ~= nil then at else RaceController.nextAt()
	local want = state.joinWant
	if want and os.clock() - want.at < JOIN_PENDING and (want.slot == nil or slot == nil or math.abs(want.slot - slot) < 1) then
		return want.on
	end
	return attrJoined(slot)
end

function RaceController.join(on: boolean)
	local yes = on == true
	-- the slot the server will put me in: the next one, or the one after once its count-in has begun (a leave: any)
	local at = RaceController.nextAt() or (state.soon and tonumber(state.soon.at)) or nil
	local cfg = scheduleCfg()
	if yes and at and at - RaceController.now() <= cfg.CountIn then
		at += cfg.Every
	end
	local want = { on = yes, slot = if yes then at else nil, at = os.clock() }
	state.joinWant = want
	state.joinNo = nil
	send("RaceJoin", yes)
	RaceController.emit("join", yes)
	-- no answer in time (an old server, a dropped request): the screens fall back to the server's attribute
	task.delay(JOIN_PENDING + 0.05, function()
		if state.joinWant == want then
			state.joinWant = nil
			RaceController.emit("join", attrJoined(RaceController.nextAt()))
		end
	end)
end

-- A refused join's reason (RaceUIConfig.JoinNo), for JOIN_NO_SHOW s after the server's "joinNo"; nil otherwise.
function RaceController.joinNoText(): string?
	local n = state.joinNo
	if n and os.clock() - n.at < JOIN_NO_SHOW then
		local words = RaceUIConfig.JoinNo
		return words[n.why] or words.default
	end
	return nil
end

-- (the old name: a skip is a leave now; RaceSkip is not sent any more)
function RaceController.skip()
	RaceController.join(false)
end

-- ClientMode changed (MenuController): the menu / intro / garage while joined = out of the scheduled race.
function RaceController.modeChanged()
	if LEAVE_MODES[RaceController.attr("ClientMode") or ""] and RaceController.attr("RaceState") == nil and RaceController.joined() then
		RaceController.join(false)
	end
end

---------------------------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------------------------
function RaceController.on(fn: (string, any) -> ()): { Disconnect: () -> () }
	table.insert(listeners, fn)
	return {
		Disconnect = function()
			local i = table.find(listeners, fn)
			if i then
				table.remove(listeners, i)
			end
		end,
	}
end

function RaceController.emit(kind: string, data: any)
	for _, fn in table.clone(listeners) do
		local ok, err = pcall(fn, kind, data)
		if not ok then
			warn("[RaceController] listener", kind, err)
		end
	end
end

local function call(modName: string, method: string, ...: any)
	local m = ui(modName)
	if m and m[method] then
		local ok, err = pcall(m[method], ...)
		if not ok then
			warn("[RaceController] " .. modName .. "." .. method .. ":", err)
		end
	end
end

local function handle(kind: string, data: any)
	if type(kind) ~= "string" then
		return
	end
	local d = if type(data) == "table" then data else nil
	if kind == "lobby" then
		state.lobby = d
	elseif kind == "invite" and d and type(d.id) == "string" then
		state.invites[d.id] = d
		call("RaceAlerts", "invite", d)
	elseif kind == "inviteGone" and d and type(d.id) == "string" then
		state.invites[d.id] = nil
		call("RaceAlerts", "inviteGone", d.id)
	elseif kind == "soon" and d then
		-- the heads-up (only to players with NEXT RACE NOTIFICATION on): JOIN / JOINED on it (RaceAlerts; it shows only in the
		-- world HUD); in the menu / intro / garage a joined player is taken out of it
		state.soon = d
		call("RaceAlerts", "soon", d)
		RaceController.modeChanged()
	elseif kind == "joinNo" then
		-- a refused JOIN (not free: a chase, an arrest, the tutorial, a lobby ...): not joined, and the reason by the button
		-- for a moment (RaceController.joinNoText)
		state.joinWant = nil
		local n = { why = tostring(d and d.why or ""), at = os.clock() }
		state.joinNo = n
		task.delay(JOIN_NO_SHOW + 0.05, function()
			if state.joinNo == n then
				state.joinNo = nil
				RaceController.emit("joinNo", nil)
			end
		end)
	elseif kind == "soonGone" then
		state.soon = nil
		call("RaceAlerts", "soonGone")
	elseif kind == "count" and d then
		state.count, state.finish, state.results, state.cp = d, nil, nil, nil
		state.soon = nil
		call("RaceAlerts", "soonGone")
		call("RaceAlerts", "clearInvites")
		call("RaceMoments", "count", d)
	elseif kind == "grid" and d then
		state.grid = d
		state.goAt = tonumber(d.goAt)
		-- the car is put on the grid (the server places it right after this message) and held until GO: the camera looks
		-- straight ahead along it the whole time, with no swing from where it looked before
		local T = RaceUIConfig.Time
		local left = if state.goAt then state.goAt - RaceController.now() else T.GridHoldFallback
		faceForward(math.clamp(left + T.CameraHoldExtra, 0.5, T.CameraHoldMax))
		call("RaceMoments", "grid", d)
		call("RaceHud", "show", true)
	elseif kind == "go" and d then
		state.goAt = tonumber(d.at) or state.goAt
		faceForward(RaceUIConfig.Time.CameraGo)
		call("RaceMoments", "go", d)
		call("RaceHud", "show", true)
	elseif kind == "cp" and d then
		state.cp = d
		call("RaceHud", "checkpoint", d)
	elseif kind == "respawn" then
		call("RaceHud", "respawn", d)
	elseif kind == "finish" and d then
		state.finish = d
		-- a new best: shown at once on the boards (the profile push comes a moment later), and the lists that hold it are read
		-- again at the next look
		local tid = RaceController.attr("RaceTrack") or (state.grid and state.grid.track) or (state.count and state.count.track)
		if type(tid) == "string" then
			d.track = d.track or tid
			local ms = tonumber(d.ms)
			if d.best == true and ms then
				localBest[tid] = math.min(localBest[tid] or math.huge, ms)
			end
			if d.best == true then
				boardsChanged(tid)
			end
		end
		-- the winnings (paid now, the balance would show them at once): held off the HUD's balance until the trip home, where
		-- RaceMoments.payout shows them and flies them into it
		local cash = tonumber(d.cash)
		if cash and cash > 0 then
			call("RaceMoments", "holdPay", cash)
		end
		call("RaceHud", "finished", d)
		call("RaceMoments", "finish", d)
	elseif kind == "results" and d then
		state.results = d
		call("RaceMoments", "results", d)
	elseif kind == "end" then
		state.count, state.grid, state.goAt, state.cp, state.finish, state.results = nil, nil, nil, nil, nil, nil
		call("RaceMoments", "close")
		call("RaceHud", "show", false)
		-- back home: the winnings held since "finish" fly into the balance (nothing when there are none)
		call("RaceMoments", "payout")
	end
	RaceController.emit(kind, d)
end

-- The same path as a server message (the preview tool).
function RaceController.inject(kind: string, data: any)
	handle(kind, data)
end

-- An attribute changed (the server's, or the preview's fake ones).
function RaceController.attrChanged(name: string)
	if name == "RaceState" then
		local st = RaceController.attr("RaceState")
		if st == nil then
			-- out of any lobby / race: nothing of it stays on screen
			state.lobby = nil
			if state.grid or state.goAt then
				state.count, state.grid, state.goAt, state.cp, state.finish = nil, nil, nil, nil, nil
			end
			call("RaceMoments", "closeUnlessResults")
			call("RaceHud", "show", false)
		elseif st == "Grid" or st == "Racing" or st == "Finished" then
			call("RaceHud", "show", true)
		end
	elseif name == "RaceJoined" then
		local want = state.joinWant
		if want and attrJoined(want.slot) == want.on then
			state.joinWant = nil -- the server agrees: its attribute rules from here
		end
	end
	RaceController.emit("attr", name)
end

function RaceController:Init()
	for _, name in ATTRS do
		player:GetAttributeChangedSignal(name):Connect(function()
			if not RaceController.debugAttrs then
				RaceController.attrChanged(name)
			end
		end)
	end
	player:GetAttributeChangedSignal("ClientMode"):Connect(function()
		if not RaceController.debugAttrs then
			RaceController.modeChanged()
		end
	end)
	-- the server agent adds the "Race" remote (NetDefs); until it exists, look again every few seconds (Net.listen asserts)
	task.spawn(function()
		local okN, mod = pcall(function()
			return require(Shared:WaitForChild("Net") :: any)
		end)
		if not okN then
			return
		end
		Net = mod
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		while remotes and not remotes:FindFirstChild("Race") do
			task.wait(3)
		end
		local ok, err = pcall(function()
			Net.listen("Race", function(kind: any, data: any)
				handle(kind, data)
			end)
		end)
		if not ok then
			warn("[RaceController] Race remote:", err)
		end
	end)
end

function RaceController:Start()
	task.delay(2, function()
		RaceController.tracks() -- (read early, in its own thread: the RACES panel opens with them)
	end)
	task.spawn(function()
		local kit = ui("RaceKit")
		if kit and kit.preload then
			pcall(kit.preload)
		end
	end)
	-- a respawn / rejoin mid-race: the HUD comes back from the attributes alone
	local st = RaceController.attr("RaceState")
	if st == "Grid" or st == "Racing" or st == "Finished" then
		local at = RaceController.attr("RaceStartAt")
		state.goAt = if type(at) == "number" then at else nil
		call("RaceHud", "show", true)
	end
end

return RaceController
