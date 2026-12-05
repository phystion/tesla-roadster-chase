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

	SHOPS (STORES 2, 2026-11-23, contract S1; user: "Make it so that players caln pick things off shelves up to x amount of
	items ... if you collect up to all the items you get 50% more of whatever we set ... so lets say its 8 items, then its
	1/8th per each item"). A store's row names a `shop` (Shared/StoreShops): N things on its shelves, no walk-up item.
	  * taking one (remote StoreTake(n)): REFUSED unless they are on foot and alive; not over the guard's shoulder, cuffed
	    or being arrested; not in the tutorial or a race; no quest of any kind running (a getaway is one); not holding a
	    bank's item; standing in a shop's building; n one of its items, not taken already; that shop ready for them
	    (MissionService.cooldownLeft of its mission, as a bank); within Take.ServerReach of the item's spot, on its shelf's
	    open side, no shelf between (StoreGuard.canTake); STORES 3 2026-11-24: the first take of a visit (nothing held) at
	    least Take.GapShare x the FIRST hold (StoreShops.holdFor) since the server first saw them within reach of THAT
	    item (sampled every 0.2 s below); a later take Take.LaterGapShare x Take.LaterHold since then (STORES 5 2026-11-25:
	    was "seen once"). Then player attributes
	    StorePlace = the place's id and StoreTaken = a bit per item taken (their own client hides those; each player has
	    their own shelves).
	  * the getaway: out of the shop's building with k things -> MissionService.startDirect(the place's mission,
	    BankHeist.pay(place, k)): the same chase quest as before, paying by the count. Nothing is paid by any remote.
	  * the things are back on their shelves (no wait) when they die, leave the game, or the guard catches them
	    (Services/StoreGuardService calls BankHeistService.returnItems).
	API (the guard): BankHeistService.bagOf(player) -> (place?, count), BankHeistService.returnItems(player) -> count.
	debug(player) also gives bag = { place, mask, count } and refused = why the last StoreTake did nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))
local StoreShops = require(Shared:WaitForChild("StoreShops")) -- STORES 2 2026-11-23
local StoreGuard = require(Shared:WaitForChild("StoreGuard")) -- STORES 2 2026-11-23

local BankHeistService = {}

-- place = the place the item was taken at (nil = not carrying); lobbyAt / lobbyPlace = when and where they last stood in
-- a lobby; ready = place id -> the time last written to its readyAttr
-- STORES 2 2026-11-23: bag = what they have taken in a shop (nil = nothing): its place, a bit per item, how many, when
-- the last was taken (os.clock); dwell = since when the server has seen them within its reach of each item of the shop
-- `dwellPlace` they have not taken; refused = why their last StoreTake did nothing (tests)
type Bag = { place: any, mask: number, count: number, last: number }
type Rec = { place: any?, lobbyAt: number?, lobbyPlace: string?, ready: { [string]: number }, bag: Bag?, dwell: { [number]: number }, dwellPlace: string?, refused: string? }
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
		r = { place = nil, lobbyAt = nil, lobbyPlace = nil, ready = {}, bag = nil, dwell = {}, dwellPlace = nil, refused = nil }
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
	if place.shop ~= nil then
		return -- STORES 2 2026-11-23: a shop has no walk-up item (StoreTake, below)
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

---------------------------------------------------------------------------------------------------------------------
-- STORES 2 2026-11-23 BEGIN (contract S1): THE SHOPS. Everything a shop needs of this service; a bank reads none of it.
---------------------------------------------------------------------------------------------------------------------
local T = StoreShops.Take

-- what they hold (nil = nothing), with the two attributes their client reads
local function setBag(player: Player, r: Rec, bag: Bag?)
	r.bag = bag
	local place: any = if bag then bag.place.id else nil
	local mask: any = if bag then bag.mask else nil
	if player:GetAttribute("StorePlace") ~= place then
		player:SetAttribute("StorePlace", place)
	end
	if player:GetAttribute("StoreTaken") ~= mask then
		player:SetAttribute("StoreTaken", mask)
	end
end

-- remote StoreTake(n): item n of the shop they stand in (the header's list of refusals, in this order)
local function onStoreTake(player: Player, index: number)
	local r = recOf(player)
	r.refused = nil
	local function no(why: string)
		r.refused = why
	end
	if index % 1 ~= 0 then
		return no("index")
	end
	local root = onFoot(player)
	if not root then
		return no("body") -- (dead, or in a seat)
	end
	if player:GetAttribute("StoreCarried") ~= nil or player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return no("held") -- (over the guard's shoulder, cuffed, or being arrested)
	end
	if player:GetAttribute("TutorialActive") or player:GetAttribute("RaceState") ~= nil then
		return no("busy")
	end
	if player:GetAttribute("MissionId") ~= nil then
		return no("quest") -- (another quest, or a robbery's getaway, is running)
	end
	if r.place then
		return no("carrying") -- (a bank's item in hand)
	end
	local place, origin = BankHeist.placeAt(root.Position, BankHeist.origins(origins))
	if not place or not origin or place.shop == nil then
		return no("outside") -- (in no shop's building)
	end
	local shop = StoreShops.Shops[place.shop]
	local bag = r.bag
	if bag and bag.place ~= place then
		return no("outside")
	end
	if index < 1 or index > shop.N then
		return no("index")
	end
	local bit = bit32.lshift(1, index - 1)
	if bag and bit32.band(bag.mask, bit) ~= 0 then
		return no("taken") -- (twice for one item)
	end
	local MS = svc("MissionService")
	local left = MS and MS.cooldownLeft and MS.cooldownLeft(player, place.mission)
	if left ~= 0 then
		return no("wait") -- (the shop is on its wait for this player, or the profile is not loaded)
	end
	local u, y, d = BankHeist.toLocal(origin, root.Position)
	if not StoreGuard.canTake(shop, index, u, y, d, T.ServerReach) then
		return no("far") -- (out of reach, on the shelf's blind side, or through a shelf)
	end
	local now = os.clock()
	-- STORES 3 2026-11-24 BEGIN (contract S2; the user: "the e timer should be a little faster initially and then instant
	-- for all the others"): the FIRST take of a visit (nothing held: no bag, also after the guard has had it all put
	-- back) must have stood within reach of that item for GapShare x the first hold (StoreShops.holdFor(shop, 0) =
	-- FirstShare x All / N); a LATER take has no time floor at all beyond the server's own 0.2 s sampler having seen
	-- the body within reach of that item at least once (r.dwell[index] set by stepShop) and the reach / line rule above
	-- now. No floor between two takes either (the remote's rate, NetDefs StoreTake 4 a second, still holds).
	local since = if r.dwellPlace == place.id then r.dwell[index] else nil
	if not since then
		return no("fast") -- (the server has not yet seen the body within reach of it: the client tries once more)
	end
	if bag == nil then
		local floor = T.GapShare * StoreShops.holdFor(shop, 0)
		if now - since < floor then
			return no("fast") -- (the first take: has not stood within reach of it for the first hold)
		end
	else
		-- STORES 5 2026-11-25 (the user: "the e bar you fill quickly you have to fill it to pick up gracery item its not
		-- that instant"): a LATER take is a short bar fill (Take.LaterHold) on the client, so the server wants the body
		-- seen within reach of that item for LaterGapShare of it (a low share: `since` is a 0.2 s sample).
		local floor = T.LaterGapShare * StoreShops.holdFor(shop, bag.mask)
		if now - since < floor then
			return no("fast") -- (a later take: pressed before the short hold could have been filled)
		end
	end
	-- STORES 3 2026-11-24 END
	local have: Bag = bag or { place = place, mask = 0, count = 0, last = now }
	have.mask = bit32.bor(have.mask, bit)
	have.count += 1
	have.last = now
	r.dwell[index] = nil
	setBag(player, r, have)
end

-- one player's shop state, every 0.2 s (from step): the bag lost or carried out, and since when they have stood
-- within the server's reach of each item they could take
local function stepShop(player: Player, r: Rec, root: BasePart?, MS: any)
	local bag = r.bag
	if bag then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local body = char and char:FindFirstChild("HumanoidRootPart")
		local frame = origins[bag.place.id]
		if not hum or hum.Health <= 0 or not body or not body:IsA("BasePart") or not frame then
			setBag(player, r, nil) -- (died, gone, or the shop left the map: the things are back, no wait)
		elseif player:GetAttribute("StoreCarried") == nil and not BankHeist.inside(bag.place, frame, body.Position) then
			-- out of the shop with something taken: the getaway, paid by the count
			local place, count = bag.place, bag.count
			setBag(player, r, nil)
			if MS and MS.startDirect then
				local ok, started, why = pcall(MS.startDirect, player, place.mission, BankHeist.pay(place, count))
				if not ok then
					warn("[BankHeistService] startDirect", started)
				elseif not started then
					warn("[BankHeistService] getaway refused:", why)
				end
			end
		end
	end
	local at: any, o: CFrame? = nil, nil
	if root then
		at, o = BankHeist.placeAt(root.Position, origins)
	end
	if root and at and o and at.shop ~= nil and (r.bag == nil or r.bag.place == at) then
		local shop = StoreShops.Shops[at.shop]
		if r.dwellPlace ~= at.id then
			r.dwellPlace = at.id
			table.clear(r.dwell)
		end
		local u, y, d = BankHeist.toLocal(o, root.Position)
		local mask = if r.bag then r.bag.mask else 0
		local now = os.clock()
		for i = 1, shop.N do
			if bit32.band(mask, bit32.lshift(1, i - 1)) == 0 and StoreGuard.canTake(shop, i, u, y, d, T.ServerReach) then
				r.dwell[i] = r.dwell[i] or now
			else
				r.dwell[i] = nil
			end
		end
	elseif r.dwellPlace then
		r.dwellPlace = nil
		table.clear(r.dwell)
	end
end

-- (Services/StoreGuardService) what `player` holds of a shop: (its place, how many); nil, 0 = nothing
function BankHeistService.bagOf(player: Player): (any?, number)
	local r = recs[player]
	local bag = r and r.bag
	if bag then
		return bag.place, bag.count
	end
	return nil, 0
end

-- (Services/StoreGuardService: the guard has caught them) every item back on its shelf; how many they were
function BankHeistService.returnItems(player: Player): number
	local r = recs[player]
	local bag = r and r.bag
	if not r or not bag then
		return 0
	end
	local n = bag.count
	setBag(player, r, nil)
	table.clear(r.dwell) -- (they are in his arms: the next take starts its own stand)
	return n
end
-- STORES 2 2026-11-23 END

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
		stepShop(player, r, root, MS) -- STORES 2 2026-11-23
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
		bag = if r.bag then { place = r.bag.place.id, mask = r.bag.mask, count = r.bag.count } else nil, -- STORES 2 2026-11-23
		refused = r.refused, -- STORES 2 2026-11-23
	}
end

function BankHeistService:Init()
	Net.on("BankDiamond", onDiamond)
	Net.on("StoreTake", onStoreTake) -- STORES 2 2026-11-23
end

function BankHeistService:Start()
	Players.PlayerRemoving:Connect(function(player)
		recs[player] = nil
	end)
	RunService.Heartbeat:Connect(step)
end

return BankHeistService
