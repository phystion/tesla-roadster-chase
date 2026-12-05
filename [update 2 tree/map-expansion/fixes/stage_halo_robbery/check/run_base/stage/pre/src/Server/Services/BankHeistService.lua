--!strict
--[[
	BankHeistService: the server's side of the bank job (2026-11-20, user: "bank also needs a system where players have to go
	through a lazer obvstical course, take a diamond , escape the building and escape police for x amount of time", "5k every
	15 min"). Every number and the course are Shared/BankHeist's.

	ONE ENGINE OVER A LIST OF PLACES (v8a, 2026-11-21, user: "add several stores/banks that players can rob", "make it vary
	per city so 1 bank, and 1-3 stores per city"): everything below is per place of BankHeist.Places. The server knows the
	place from where the player stands (the place whose building, its Bounds, their body is in): there is no place in any
	remote. Today the list holds the Downtown bank alone, and for it nothing changed.

	The laser course itself is judged by each player's own client (Controllers/BankHeistController: a touched beam puts them
	back at the lobby door); nothing is paid for it, so the server does not re-check it. What the server decides:
	  * taking the item (remote BankDiamond, no arguments): on foot, alive, in a place's building, within its
	    Diamond.serverReach of the podium, at least the place's MinRun s after they last stood in THAT place's lobby (a walk
	    through the hall takes longer; v9: `place.MinRun`, a bank's 4 as before, a store's its own shorter walk), not in
	    the tutorial or a race, no robbery's getaway running, not carrying an item already (one
	    at a time), and that place ready (MissionService.cooldownLeft of ITS mission: never cleared, or its Cooldown s since
	    its last clear, saved in the profile: each place has its own clock). Then the player attributes BankPlace = the
	    place's id and BankDiamond = true: they carry it (their client hides the item and switches its beams off).
	  * the getaway: carrying it, their body leaves that place's building (its Bounds) -> MissionService.startDirect(the
	    place's mission): the chase quest (ESCAPE Escape s, the bar across the top, MISSION COMPLETE + Reward, or MISSION
	    FAILED when caught). Refused (a race lobby they walked into, cuffs): the item is lost, nothing else.
	  * the item is lost, with no cooldown, when they die or leave before getting out.
	Player attributes (read by the client): BankDiamond (true while carried inside), BankPlace (the id of the place it was
	taken at, while carried), and per place its `readyAttr` (server unix time that place is ready again for this player;
	nil = ready now): BankReadyAt for Downtown, BankReadyAt_<id> for any other.
	Cost: every 0.2 s one frame lookup per place (as the one before), then per player a distance per place and the Bounds
	test only for a place they are within its `reach` of; once a second one cooldownLeft per place per player.
	API (tests): BankHeistService.debug(player) -> { holding, place (id carried from), lobbyAt, lobbyPlace, readyAt
	(Downtown's), ready (place id -> time) }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))

local BankHeistService = {}

-- place = the place the item was taken at (nil = not carrying); lobbyAt / lobbyPlace = when and where they last stood in
-- a lobby; ready = place id -> the time last written to its readyAttr
type Rec = { place: any?, lobbyAt: number?, lobbyPlace: string?, ready: { [string]: number } }
local recs: { [Player]: Rec } = {}
local origins: { [string]: CFrame } = {} -- this tick's frames (BankHeist.origins)

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function recOf(player: Player): Rec
	local r = recs[player]
	if not r then
		r = { place = nil, lobbyAt = nil, lobbyPlace = nil, ready = {} }
		recs[player] = r
	end
	return r
end

-- The player's root on foot: alive, not in a seat. nil otherwise.
local function onFoot(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 or hum.SeatPart then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- carrying `place`'s item (nil = not carrying), change-only: BankPlace is there whenever BankDiamond is
local function setHolding(player: Player, r: Rec, place: any?)
	if r.place ~= place then
		r.place = place
		if place then
			player:SetAttribute("BankPlace", place.id)
			player:SetAttribute("BankDiamond", true)
		else
			player:SetAttribute("BankDiamond", nil)
			player:SetAttribute("BankPlace", nil)
		end
	end
end

local function onDiamond(player: Player)
	local r = recOf(player)
	local root = onFoot(player)
	if r.place or not root then
		return
	end
	if player:GetAttribute("TutorialActive") or player:GetAttribute("RaceState") ~= nil then
		return
	end
	if BankHeist.placeOfMission(player:GetAttribute("MissionId")) then
		return -- (a getaway is already on)
	end
	local place, origin = BankHeist.placeAt(root.Position, BankHeist.origins(origins))
	if not place or not origin then
		return -- (in no place's building)
	end
	local D = place.Diamond
	if (root.Position - BankHeist.toWorld(origin, D.u, D.y, D.d)).Magnitude > D.serverReach then
		return
	end
	-- (v9: MinRun is the place's own, filled in by BankHeist.add: every bank's is BankHeist.MinRun as before, a
	-- store's its shorter walk)
	if r.lobbyPlace ~= place.id or not r.lobbyAt or os.clock() - r.lobbyAt < place.MinRun then
		return -- (never seen in this place's lobby, or from the lobby to the vault faster than anyone can walk it)
	end
	local MS = svc("MissionService")
	local left = MS and MS.cooldownLeft and MS.cooldownLeft(player, place.mission)
	if left ~= 0 then
		return -- (on its cooldown, or the profile not loaded)
	end
	setHolding(player, r, place)
end

local acc, slow = 0, 0
local function step(dt: number)
	acc += dt
	if acc < 0.2 then
		return
	end
	acc = 0
	slow += 1
	if next(BankHeist.origins(origins)) == nil then
		return -- (no place's frame is in the map)
	end
	local MS = svc("MissionService")
	for _, player in Players:GetPlayers() do
		local r = recOf(player)
		local root = onFoot(player)
		if root then
			-- in a place's lobby (south of its hall, inside): the walk to the vault starts here
			local at, o = BankHeist.placeAt(root.Position, origins)
			if at and o then
				local _, _, d = BankHeist.toLocal(o, root.Position)
				if d < at.Hall.d0 - 1 then
					r.lobbyAt = os.clock()
					r.lobbyPlace = at.id
				end
			end
		end
		local held = r.place
		local frame = held and origins[held.id]
		if held and frame then
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local body = char and char:FindFirstChild("HumanoidRootPart")
			if not hum or hum.Health <= 0 or not body or not body:IsA("BasePart") then
				setHolding(player, r, nil) -- (died or gone: the item is lost, no cooldown)
			elseif not BankHeist.inside(held, frame, body.Position) then
				setHolding(player, r, nil)
				r.lobbyAt = nil
				r.lobbyPlace = nil
				if MS and MS.startDirect then
					local ok, started, why = pcall(MS.startDirect, player, held.mission)
					if not ok then
						warn("[BankHeistService] startDirect", started)
					elseif not started then
						warn("[BankHeistService] getaway refused:", why)
					end
				end
			end
		end
		-- when each place is ready again for this player (once a second)
		if slow % 5 == 0 and MS and MS.cooldownLeft then
			for _, place in BankHeist.Places do
				if origins[place.id] then
					local ok, left = pcall(MS.cooldownLeft, player, place.mission)
					local at: number? = nil
					if ok and type(left) == "number" and left > 0 then
						at = os.time() + left
					end
					local was = r.ready[place.id]
					if at ~= was and not (at and was and math.abs(at - was) <= 1) then
						r.ready[place.id] = at :: any
						player:SetAttribute(place.readyAttr, at)
					end
				end
			end
		end
	end
end

function BankHeistService.debug(player: Player): any
	local r = recs[player]
	if not r then
		return nil
	end
	return {
		holding = r.place ~= nil,
		place = if r.place then r.place.id else nil,
		lobbyAt = r.lobbyAt,
		lobbyPlace = r.lobbyPlace,
		readyAt = r.ready[BankHeist.place().id],
		ready = table.clone(r.ready),
	}
end

function BankHeistService:Init()
	Net.on("BankDiamond", onDiamond)
end

function BankHeistService:Start()
	Players.PlayerRemoving:Connect(function(player)
		recs[player] = nil
	end)
	RunService.Heartbeat:Connect(step)
end

return BankHeistService
