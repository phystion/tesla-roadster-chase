--!strict
-- RaceLobby (server agent, races local copy 2026-11-06): custom races (the RACES panel). A player hosts a lobby on a track
-- (RaceCreate; the host sending it again changes the lobby's track), invites players in the server (RaceInvite UserId, or
-- 0 = INVITE ALL: up to Lobby.InviteAllMax free players with the RACE INVITES setting on, not in a lobby), who get a popup
-- for Lobby.InviteExpiry s (RaceReply id, accept). Invites only reach players with RACE INVITES on who are free (not
-- racing, chased, arrested, in the tutorial, away). The host presses START (RaceStart): the race counts in from now
-- (T = now + CountIn) with every member still free. RaceLeave leaves; a host who leaves hands the lobby to the next member;
-- an empty lobby, or one Lobby.Idle s without a START / join / invite, closes. A track that is already running a race
-- can't be picked or started. Hosting works with either race setting off (they only stop what reaches you).
-- Messages: "lobby" (to members; nil = no lobby), "invite" / "inviteGone". Player attributes: RaceState "Lobby", RaceId,
-- RaceTrack, RaceInvites (pending invites; nil at 0; false while the player's RACE INVITES setting is off, kept in sync by
-- Lobby.tick every 0.25 s, which also withdraws invites already waiting when the setting goes off).
-- A refused CREATE / INVITE / JOIN (an invite accepted) / START tells the player why (ctx.notice -> Lib/Notices -> UI/Notice;
-- 2026-11-07, user: "Notifications for whenever you can't access stuff"); a refused INVITE also answers "inviteNo" { user, why }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RaceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("RaceConfig"))
local Lib = ServerScriptService:WaitForChild("Lib")
local Flow = require(Lib:WaitForChild("RaceFlow"))
local Schedule = require(Lib:WaitForChild("RaceSchedule"))

local Lobby = {}
local seq = 0

-- A refusal's reason to the player who pressed (RaceService's ctx.notice; the races checks' fake ctx has none).
local function no(ctx: any, p: Player, why: string?)
	if why and ctx.notice then
		pcall(ctx.notice, p, why)
	end
end

local function payload(lobby: any): any
	local members, invited = {}, {}
	for _, p in lobby.members do
		table.insert(members, p.UserId)
	end
	for p in lobby.invited do
		table.insert(invited, p.UserId)
	end
	return { id = lobby.id, host = lobby.host.UserId, track = lobby.trackId, members = members, invited = invited, max = RaceConfig.MaxRacers }
end

local function push(ctx: any, lobby: any)
	local data = payload(lobby)
	for _, p in lobby.members do
		ctx.fire(p, "lobby", data)
	end
end

local function countInvites(ctx: any, p: Player)
	local n = 0
	for _ in ctx.invites[p] or {} do
		n += 1
	end
	if n > 0 then
		ctx.attr(p, "RaceInvites", n)
	elseif Schedule.invitesOff(ctx, p) then
		ctx.attr(p, "RaceInvites", false)
	else
		ctx.attr(p, "RaceInvites", nil)
	end
end

local function dropInvite(ctx: any, target: Player, lobby: any)
	local inv = ctx.invites[target]
	if inv and inv[lobby.id] then
		inv[lobby.id] = nil
		if next(inv) == nil then
			ctx.invites[target] = nil
		end
		ctx.fire(target, "inviteGone", { id = lobby.id })
		countInvites(ctx, target)
	end
	lobby.invited[target] = nil
end

local function setMember(ctx: any, p: Player, lobby: any?)
	ctx.lobbyOf[p] = lobby
	if lobby then
		ctx.attr(p, "RaceState", "Lobby")
		ctx.attr(p, "RaceId", lobby.id)
		ctx.attr(p, "RaceTrack", lobby.trackId)
	elseif not ctx.raceOf[p] then
		ctx.attr(p, "RaceState", nil)
		ctx.attr(p, "RaceId", nil)
		ctx.attr(p, "RaceTrack", nil)
	end
end

-- Close a lobby: members out ("lobby" nil; a START sends "count" right before it), invites withdrawn.
local function close(ctx: any, lobby: any)
	ctx.lobbies[lobby.id] = nil
	for target in table.clone(lobby.invited) do
		dropInvite(ctx, target, lobby)
	end
	for _, p in lobby.members do
		if ctx.lobbyOf[p] == lobby then
			setMember(ctx, p, nil)
			ctx.fire(p, "lobby", nil)
		end
	end
	lobby.members = {}
end

local function trackOk(ctx: any, trackId: string): boolean
	return ctx.track(trackId) ~= nil and ctx.kit() ~= nil and not ctx.busyTracks[trackId]
end

function Lobby.create(ctx: any, p: Player, trackId: string)
	if ctx.raceOf[p] then
		no(ctx, p, "racing")
		return
	end
	if not trackOk(ctx, trackId) then
		no(ctx, p, if ctx.busyTracks[trackId] then "mapBusy" else "tracks")
		return
	end
	local why = Schedule.busy(ctx, p)
	if why then
		no(ctx, p, why) -- (a chase, a quest, an arrest, the tutorial ...: RaceSchedule.busy's reasons are notice keys)
		return
	end
	local now = ctx.now()
	local cur = ctx.lobbyOf[p]
	if cur and cur.host == p then
		cur.trackId = trackId
		cur.touched = now
		for _, m in cur.members do
			ctx.attr(m, "RaceTrack", trackId)
		end
		push(ctx, cur)
		return
	elseif cur then
		Lobby.leave(ctx, p)
	end
	seq += 1
	local lobby = { id = "L" .. seq, host = p, trackId = trackId, members = { p }, invited = {}, touched = now }
	ctx.lobbies[lobby.id] = lobby
	setMember(ctx, p, lobby)
	push(ctx, lobby)
end

local function canInvite(ctx: any, target: Player?, lobby: any): boolean
	if not target or not target.Parent or table.find(lobby.members, target) then
		return false
	end
	local exp = lobby.invited[target]
	if exp and exp > ctx.now() then
		return false
	end
	return Schedule.invitesOn(ctx, target) and Schedule.busy(ctx, target) == nil
end

function Lobby.invite(ctx: any, p: Player, userId: number)
	local lobby = ctx.lobbyOf[p]
	if not lobby then
		return
	end
	if #lobby.members >= RaceConfig.MaxRacers then
		no(ctx, p, "full")
		return
	end
	local now = ctx.now()
	local targets: { Player } = {}
	if userId == 0 then
		local all = Players:GetPlayers()
		for i = #all, 2, -1 do
			local j = math.random(1, i)
			all[i], all[j] = all[j], all[i]
		end
		for _, t in all do
			if #targets >= RaceConfig.Lobby.InviteAllMax then
				break
			end
			if not ctx.lobbyOf[t] and canInvite(ctx, t, lobby) then
				table.insert(targets, t)
			end
		end
	else
		local t = Players:GetPlayerByUserId(math.floor(userId))
		if t and canInvite(ctx, t, lobby) then
			table.insert(targets, t)
		elseif t and t.Parent and not table.find(lobby.members, t) then
			-- refused (RACE INVITES off, racing, in a chase / a quest / an arrest ...): the host is told, and the row's INVITE comes
			-- back ("inviteNo"); an invite still waiting stays as it is
			local waiting = lobby.invited[t]
			local why = if waiting and waiting > now then nil
				elseif not Schedule.invitesOn(ctx, t) then "invitesOff"
				elseif ctx.raceOf[t] then "theyRacing"
				else "theyBusy"
			if why then
				no(ctx, p, why)
				ctx.fire(p, "inviteNo", { user = t.UserId, why = why })
			end
		end
	end
	if #targets == 0 then
		if userId == 0 then
			no(ctx, p, "noOneFree")
		end
		return
	end
	local expires = now + RaceConfig.Lobby.InviteExpiry
	for _, t in targets do
		lobby.invited[t] = expires
		ctx.invites[t] = ctx.invites[t] or {}
		ctx.invites[t][lobby.id] = expires
		ctx.fire(t, "invite", { id = lobby.id, from = p.UserId, track = lobby.trackId, expires = expires })
		countInvites(ctx, t)
	end
	lobby.touched = now
	push(ctx, lobby)
end

function Lobby.reply(ctx: any, p: Player, lobbyId: string, accept: boolean)
	local inv = ctx.invites[p]
	local exp = inv and inv[lobbyId]
	local lobby = ctx.lobbies[lobbyId]
	if lobby then
		dropInvite(ctx, p, lobby)
	elseif inv and exp then
		inv[lobbyId] = nil
		ctx.fire(p, "inviteGone", { id = lobbyId })
		countInvites(ctx, p)
	end
	if not exp or not lobby then
		if accept then
			no(ctx, p, "expired")
		end
		return
	end
	if accept and exp >= ctx.now() and #lobby.members < RaceConfig.MaxRacers and not ctx.raceOf[p] and Schedule.busy(ctx, p) == nil then
		if ctx.lobbyOf[p] then
			Lobby.leave(ctx, p)
		end
		if ctx.lobbies[lobbyId] == lobby then
			table.insert(lobby.members, p)
			setMember(ctx, p, lobby)
			lobby.touched = ctx.now()
			-- in a lobby now: the other invites go
			for id in table.clone(ctx.invites[p] or {}) do
				local other = ctx.lobbies[id]
				if other then
					dropInvite(ctx, p, other)
					push(ctx, other)
				end
			end
		end
	elseif accept then
		no(ctx, p, if exp < ctx.now() then "expired" elseif #lobby.members >= RaceConfig.MaxRacers then "full" elseif ctx.raceOf[p] then "racing" else Schedule.busy(ctx, p))
	end
	push(ctx, lobby)
end

function Lobby.start(ctx: any, p: Player)
	local lobby = ctx.lobbyOf[p]
	if not lobby or lobby.host ~= p then
		return
	end
	if not trackOk(ctx, lobby.trackId) then
		no(ctx, p, if ctx.busyTracks[lobby.trackId] then "mapBusy" else "startNo")
		return
	end
	local players = {}
	for _, m in lobby.members do
		if not ctx.raceOf[m] and Schedule.busy(ctx, m) == nil then
			table.insert(players, m)
		else
			no(ctx, m, if ctx.raceOf[m] then "racing" else Schedule.busy(ctx, m)) -- (left out: told why, the host too)
		end
	end
	if #players == 0 then
		return
	end
	local race = Flow.start(ctx, { kind = "Custom", trackId = lobby.trackId, players = players, T = ctx.now() + RaceConfig.Schedule.CountIn })
	if race then
		close(ctx, lobby)
	else
		no(ctx, p, "startNo")
	end
end

function Lobby.leave(ctx: any, p: Player)
	local lobby = ctx.lobbyOf[p]
	if not lobby then
		return
	end
	local i = table.find(lobby.members, p)
	if i then
		table.remove(lobby.members, i)
	end
	setMember(ctx, p, nil)
	ctx.fire(p, "lobby", nil)
	if #lobby.members == 0 then
		close(ctx, lobby)
		return
	end
	if lobby.host == p then
		lobby.host = lobby.members[1]
	end
	lobby.touched = ctx.now()
	push(ctx, lobby)
end

-- PlayerRemoving: out of their lobby, their invites gone, their name off other lobbies' invite lists.
function Lobby.remove(ctx: any, p: Player)
	Lobby.leave(ctx, p)
	for id in table.clone(ctx.invites[p] or {}) do
		local lobby = ctx.lobbies[id]
		if lobby then
			lobby.invited[p] = nil
			push(ctx, lobby)
		end
	end
	ctx.invites[p] = nil
end

-- The RACE INVITES setting: while off, invites waiting for this player are withdrawn and RaceInvites reads false; back on,
-- RaceInvites goes back to nil (or the count).
local function syncInvites(ctx: any)
	for _, p in Players:GetPlayers() do
		if not Schedule.invitesOff(ctx, p) then
			if p:GetAttribute("RaceInvites") == false then
				countInvites(ctx, p)
			end
		else
			for id in table.clone(ctx.invites[p] or {}) do
				local lobby = ctx.lobbies[id]
				if lobby then
					dropInvite(ctx, p, lobby)
					push(ctx, lobby)
				else
					ctx.invites[p][id] = nil
				end
			end
			if ctx.invites[p] and next(ctx.invites[p]) == nil then
				ctx.invites[p] = nil
			end
			ctx.attr(p, "RaceInvites", false)
		end
	end
end
Lobby.syncInvites = syncInvites

-- Expired invites, idle lobbies, the RACE INVITES setting.
function Lobby.tick(ctx: any, now: number)
	syncInvites(ctx)
	for _, lobby in table.clone(ctx.lobbies) do
		local changed = false
		for target, exp in table.clone(lobby.invited) do
			if now > exp or not target.Parent then
				dropInvite(ctx, target, lobby)
				changed = true
			end
		end
		if now > lobby.touched + RaceConfig.Lobby.Idle then
			close(ctx, lobby)
		elseif changed then
			push(ctx, lobby)
		end
	end
end

return Lobby
