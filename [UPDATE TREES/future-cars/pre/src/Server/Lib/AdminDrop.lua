--!strict
-- AdminDrop: Admin Abuse's MONEY DROP on this server (Shared/AdminAbuse/DropConfig; Controllers/MoneyDropController
-- draws it). While a drop is on, its bags fall one by one onto a road near the players in turn (ahead of a moving car)
-- and lie there until the drop's time is up. A client says "I took bag n" (remote DropBag); it counts if that bag still
-- lies there, has landed and their car or character is near it: they get what is in it (DataService:addCash, the bag's
-- own amount, no multiplier), everyone is told it is gone. A bag's amount never leaves the server before it is taken.
-- Clients hear of every bag as it falls ("MoneyDrop": add / take / end) and ask for the ones lying there when they
-- join or come back into the world (function DropSync). What's on is also two attributes on AdminAbuseState: DropId
-- ("" = none), DropFrom / DropUntil (server time). A player's own total is their attribute DropCash.
--   Drop.bind({ vehicle =, data =, net =, set = function(name, value) end })
--   Drop.start(id, from, seconds, amount) / Drop.stop() / Drop.active() -> boolean / Drop.id() -> string?
--   Drop.claim(player, bag) / Drop.sync(player) -> any / Drop.leave(player)
--   Drop.state() -> any                             (tests)
--
-- THE SUPPLY (2026-11-13, the MONEY RUN's bags: Lib/AdminEvent, Shared/AdminAbuse/EventConfig.Bags): a second, endless way of
-- dropping, beside the drop above and never touching it (both can be on at once). No amount and no plan: while it is on a bag falls
-- every `every` s for each player its `players()` names, near them in turn (the same spots, fall and pick-up check as a drop's bag),
-- at most `maxLive` lying, each gone `life` s after it fell; its kind and cash come from `roll(rng)`. A bag is taken by a player
-- `allow(player)` says may; it pays its cash and calls `onTake(player, bag)`. Its bags are numbered from DropConfig.SupplyBase up
-- (a drop's are 1 .. 400), so "I took bag n" says which. Clients hear ("start", id, from, until, "supply"), then the same add /
-- take / end as a drop's, an add carrying the bag's life (they drop it themselves when its time is up).
--   Drop.supply({ id =, untilT =, every =, maxLive =, life =, perStep =, players = function() -> { Player }, roll = function(rng)
--     -> kind id, cash, allow = function(player) -> boolean, onTake = function(player, bag), tries = tries near players for a spot? })
--   Drop.supplyStop() / Drop.supplyId() -> string? / Drop.supplyState() -> any     (the last one: tests)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("AdminAbuse"):WaitForChild("DropConfig"))
local RoadNetwork = require(Shared:WaitForChild("RoadNetwork"))

local Drop = {}

type Bag = { id: number, pos: Vector3, value: number, kind: string, t: number }

local S: any = {}
local current: any = nil -- { id, from, untilT, amount, plan, nextI, live = { [id]: Bag }, lying, left, got = { [Player]: number }, taken }
local conn: RBXScriptConnection? = nil
local acc = 0
local rng = Random.new()
-- the supply (the MONEY RUN's bags, see the top): { id, from, untilT, every, maxLive, life, perStep, players, roll, allow, onTake,
-- live = { [n]: Bag }, order = { n } (as they fell), head, lying, nextN, due, turn, fell, taken, paid, gone }
local supply: any = nil
local supplyConn: RBXScriptConnection? = nil
local supplyAcc = 0

Drop.now = function(): number
	return workspace:GetServerTimeNow()
end
Drop.rng = function(): Random -- (tests put a seeded one here)
	return rng
end
-- a bag that should have fallen this long before this server heard of the drop still falls (at once); older ones don't
Drop.LateBags = 5

local function seedOf(id: string): number
	local h = 7
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 2147483647
	end
	return h
end

-- What a player collects with, as the server sees it: their car, else their character.
local function bodyOf(player: Player): BasePart?
	local car = S.vehicle and S.vehicle:getCar(player)
	local part = car and car.PrimaryPart
	if part then
		return part
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function near(body: BasePart?, at: Vector3): boolean
	if not body then
		return false
	end
	local d = body.Position - at
	local reach = C.ServerReach + body.AssemblyLinearVelocity.Magnitude * C.ServerPerSpeed
	return Vector3.new(d.X, 0, d.Z).Magnitude <= reach and math.abs(d.Y) <= reach
end

-- A spot on a road near this point, sideways within the road; nil if the nearest road is far from it (a player in the
-- garage or the menu stands off the map).
local function onRoad(target: Vector3, size: number): Vector3?
	local r = Drop.rng()
	local q, _, _, e = RoadNetwork.nearestOnRoad(target)
	if (Vector3.new(q.X, 0, q.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude > 420 then
		return nil
	end
	local d = RoadNetwork.Nodes[e.b] - RoadNetwork.Nodes[e.a]
	local side = Vector3.new(-d.Z, 0, d.X)
	if side.Magnitude > 0.01 then
		local half = math.max(0, (e.width or RoadNetwork.ROAD_WIDTH) / 2 - C.EdgeMargin)
		q += side.Unit * r:NextNumber(-half, half)
	end
	return Vector3.new(q.X, q.Y + RoadNetwork.ROAD_TOP + C.Lift * size, q.Z)
end

local function clearOf(pos: Vector3, live: { [number]: Bag }): boolean
	for _, b in live do
		local d = b.pos - pos
		if d.X * d.X + d.Z * d.Z < C.Apart * C.Apart and math.abs(d.Y) < 20 then
			return false
		end
	end
	return true
end

-- Where the next bag lands: near the next player in turn (ahead of a moving car), else anywhere on the roads. list: the players
-- it may land near (none given: everyone here); live: the bags it keeps apart from; whose: whose turn counter it moves on (a drop
-- and the supply each have their own). nearTries: how many tries near players (each the next player's, each looking further out)
-- before the two anywhere on the roads; none given = 6, the drop's (2026-11-14: the MONEY RUN's supply, twice as dense since, asks
-- for more, EventConfig.Bags.NearTries: with 6 a bag in 30 landed anywhere on the map when 8 parked players' roads were filling).
local function spot(size: number, list: { Player }?, live: { [number]: Bag }, whose: { turn: number }, nearTries: number?): Vector3
	local r = Drop.rng()
	local bodies: { BasePart } = {}
	for _, p in list or Players:GetPlayers() do
		local b = bodyOf(p)
		if b then
			table.insert(bodies, b)
		end
	end
	local nearN = math.max(1, math.floor(nearTries or 6))
	for try = 1, nearN + 2 do
		local pos: Vector3? = nil
		if #bodies > 0 and try <= nearN then
			whose.turn += 1
			local turn = whose.turn
			local body = bodies[(turn - 1) % #bodies + 1]
			local p = body.Position
			local v = body.AssemblyLinearVelocity
			local flat = Vector3.new(v.X, 0, v.Z)
			local dir: Vector3, dist: number
			if flat.Magnitude > C.AheadSpeed then
				local a = math.rad(r:NextNumber(-C.AheadAngle, C.AheadAngle))
				local f = flat.Unit
				dir = Vector3.new(f.X * math.cos(a) - f.Z * math.sin(a), 0, f.X * math.sin(a) + f.Z * math.cos(a))
				dist = r:NextNumber(C.Ahead[1], C.Ahead[2])
			else
				local a = r:NextNumber(0, 2 * math.pi)
				dir = Vector3.new(math.cos(a), 0, math.sin(a))
				dist = r:NextNumber(C.Near[1], C.Near[2])
			end
			-- (round a player who isn't picking them up the roads fill: each try looks further out)
			dist *= 1 + (try - 1) * C.Widen
			pos = onRoad(Vector3.new(p.X, math.min(p.Y, 30), p.Z) + dir * dist, size)
			-- (the nearest road to that point may be a long way from them: another try)
			if pos and try < nearN then
				local away = pos - p
				if Vector3.new(away.X, 0, away.Z).Magnitude > dist * C.Stray then
					pos = nil
				end
			end
		else
			local edges = RoadNetwork.Edges
			local e = edges[r:NextInteger(1, #edges)]
			local a, b = RoadNetwork.Nodes[e.a], RoadNetwork.Nodes[e.b]
			pos = onRoad(a:Lerp(b, r:NextNumber(0.05, 0.95)), size)
		end
		if pos and (try == nearN + 2 or clearOf(pos, live)) then
			return pos
		end
	end
	local e = RoadNetwork.Edges[1]
	return RoadNetwork.Nodes[e.a] + Vector3.new(0, RoadNetwork.ROAD_TOP + C.Lift * size, 0)
end

local dropTurn = { turn = 0 }

local function fall(i: number)
	local row = current.plan[i]
	local k = C.kind(row.kind)
	local pos = spot(k.size, nil, current.live, dropTurn)
	local bag: Bag = { id = i, pos = pos, value = row.value, kind = row.kind, t = Drop.now() }
	current.live[i] = bag
	current.lying += 1
	if S.net then
		S.net.fireAll("MoneyDrop", "add", current.id, i, pos.X, pos.Y, pos.Z, row.kind, bag.t)
	end
end

local function finish()
	local cur = current
	if not cur then
		return
	end
	current = nil
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if S.set then
		S.set("DropId", "")
		S.set("DropFrom", 0)
		S.set("DropUntil", 0)
	end
	if S.net then
		S.net.fireAll("MoneyDrop", "end", cur.id)
	end
end

local function step(dt: number)
	acc += dt
	if acc < 0.2 then
		return
	end
	acc = 0
	local cur = current
	if not cur then
		return
	end
	local now = Drop.now()
	if now >= cur.untilT then
		finish()
		return
	end
	local t = now - cur.from
	local dropped = 0
	while cur.nextI <= #cur.plan and cur.plan[cur.nextI].at <= t and dropped < 6 do
		local i = cur.nextI
		cur.nextI += 1
		local ok, err = pcall(fall, i)
		if not ok then
			warn("[AdminDrop] bag:", err)
		end
		dropped += 1
	end
end

function Drop.bind(services: any)
	S = services
end

function Drop.active(): boolean
	return current ~= nil
end

function Drop.id(): string?
	return current and current.id
end

-- A drop of `amount` over `seconds` from server time `from` (which may still be ahead: a film plays first). The same
-- id again is the same drop; another id replaces the one that is on.
function Drop.start(id: string, from: number, seconds: number, amount: number)
	if current and current.id == id then
		return
	end
	seconds = C.clampSeconds(seconds)
	amount = C.clampAmount(amount)
	local now = Drop.now()
	if now >= from + seconds then
		return
	end
	finish()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("DropCash", nil)
	end
	current = {
		id = id, from = from, untilT = from + seconds, amount = amount, seconds = seconds,
		plan = C.bags(amount, seconds, seedOf(id)), nextI = 1,
		live = {}, lying = 0, taken = 0, paid = 0, skipped = 0, got = {},
	}
	-- heard late (or this server opened since): the bags due before now are passed over, but for the last few seconds'
	local behind = now - from
	if behind > Drop.LateBags then
		while current.nextI <= #current.plan and current.plan[current.nextI].at < behind - Drop.LateBags do
			current.skipped += current.plan[current.nextI].value
			current.nextI += 1
		end
	end
	if S.set then
		S.set("DropFrom", from)
		S.set("DropUntil", from + seconds)
		S.set("DropId", id)
	end
	if S.net then
		S.net.fireAll("MoneyDrop", "start", id, from, from + seconds)
	end
	acc = 0
	conn = RunService.Heartbeat:Connect(step)
end

function Drop.stop()
	finish()
end

---------------------------------------------------------------------------------------------
-- The supply (2026-11-13)
---------------------------------------------------------------------------------------------
local function supplyEnd()
	local s = supply
	if not s then
		return
	end
	supply = nil
	if supplyConn then
		supplyConn:Disconnect()
		supplyConn = nil
	end
	if S.net then
		S.net.fireAll("MoneyDrop", "end", s.id)
	end
end

local function supplyFall(s: any, list: { Player })
	local kindId, cash = s.roll(Drop.rng())
	local k = C.kind(kindId)
	local pos = spot(k.size, list, s.live, s, s.tries)
	local n = s.nextN
	s.nextN += 1
	local bag: Bag = { id = n, pos = pos, value = cash, kind = k.id, t = Drop.now() }
	s.live[n] = bag
	table.insert(s.order, n)
	s.lying += 1
	s.fell += 1
	if S.net then
		S.net.fireAll("MoneyDrop", "add", s.id, n, pos.X, pos.Y, pos.Z, k.id, bag.t, s.life)
	end
end

local function supplyStep(dt: number)
	supplyAcc += dt
	if supplyAcc < 0.2 then
		return
	end
	local d = supplyAcc
	supplyAcc = 0
	local s = supply
	if not s then
		return
	end
	local now = Drop.now()
	if now >= s.untilT then
		supplyEnd()
		return
	end
	if now < s.from then
		return
	end
	-- the bags whose time is up are gone (the oldest first: they are in the order they fell; clients drop them at the same moment)
	while s.head <= #s.order do
		local b = s.live[s.order[s.head]]
		if b and now < b.t + s.life then
			break
		end
		if b then
			s.live[b.id] = nil
			s.lying -= 1
			s.gone += 1
		end
		s.head += 1
	end
	if s.head > 512 then
		s.order = table.move(s.order, s.head, #s.order, 1, {})
		s.head = 1
	end
	-- one bag every `every` s for each player it falls for
	local list = s.players()
	s.due += d * #list / s.every
	local fell = 0
	while s.due >= 1 and fell < s.perStep and s.lying < s.maxLive and #list > 0 do
		s.due -= 1
		fell += 1
		local ok, err = pcall(supplyFall, s, list)
		if not ok then
			warn("[AdminDrop] supply bag:", err)
		end
	end
	-- (the floor full, or nobody here: what was due isn't owed later)
	if s.due > s.perStep then
		s.due = s.perStep
	end
end

function Drop.supply(o: any)
	if supply and supply.id == o.id then
		return
	end
	supplyEnd()
	supply = {
		id = o.id, from = o.from or Drop.now(), untilT = o.untilT, every = math.max(0.1, o.every), maxLive = o.maxLive, life = o.life,
		perStep = math.max(1, o.perStep or 4), players = o.players, roll = o.roll, allow = o.allow, onTake = o.onTake,
		tries = if type(o.tries) == "number" then o.tries else nil, -- (tries near players for a bag's spot: nil = a drop's 6)
		live = {}, order = {}, head = 1, lying = 0, nextN = C.SupplyBase, due = 0, turn = 0, fell = 0, taken = 0, paid = 0, gone = 0,
	}
	if S.net then
		S.net.fireAll("MoneyDrop", "start", o.id, supply.from, o.untilT, "supply")
	end
	supplyAcc = 0
	supplyConn = RunService.Heartbeat:Connect(supplyStep)
end

function Drop.supplyStop()
	supplyEnd()
end

function Drop.supplyId(): string?
	return supply and supply.id
end

function Drop.supplyState(): any
	return supply
end

-- "I took bag n" for one of the supply's: the same check as a drop's bag, and the player must be one the supply allows.
local function supplyClaim(player: Player, n: number)
	local s = supply
	if not s then
		return
	end
	local bag: Bag? = s.live[n]
	if not bag then
		return
	end
	local now = Drop.now()
	if now < bag.t + C.FallTime - 0.6 or now >= bag.t + s.life then
		return -- (still in the air, or its time is up)
	end
	if not near(bodyOf(player), bag.pos) then
		return
	end
	if not (S.data and S.data:get(player)) then
		return
	end
	if s.allow and not s.allow(player) then
		return
	end
	s.live[n] = nil
	s.lying -= 1
	s.taken += 1
	s.paid += bag.value
	S.data:addCash(player, bag.value, "Money run")
	if s.onTake then
		local ok, err = pcall(s.onTake, player, bag)
		if not ok then
			warn("[AdminDrop] supply take:", err)
		end
	end
	if S.net then
		S.net.fireAll("MoneyDrop", "take", s.id, n, player.UserId, bag.value)
	end
end

-- "I took bag n."
function Drop.claim(player: Player, n: any)
	if type(n) == "number" and n >= C.SupplyBase then
		supplyClaim(player, n)
		return
	end
	local cur = current
	if not cur or type(n) ~= "number" then
		return
	end
	local bag: Bag? = cur.live[n]
	if not bag then
		return
	end
	if Drop.now() < bag.t + C.FallTime - 0.6 then
		return -- (still in the air)
	end
	if not near(bodyOf(player), bag.pos) then
		return
	end
	if not (S.data and S.data:get(player)) then
		return -- (no profile yet: nothing to pay into; the bag stays)
	end
	cur.live[n] = nil
	cur.lying -= 1
	cur.taken += 1
	cur.paid += bag.value
	S.data:addCash(player, bag.value, "Money drop")
	local total = (cur.got[player] or 0) + bag.value
	cur.got[player] = total
	player:SetAttribute("DropCash", total)
	if S.net then
		S.net.fireAll("MoneyDrop", "take", cur.id, n, player.UserId, bag.value)
	end
end

-- What lies there now, for a client that has just come in: { id, from, untilT, bags = { { id, x, y, z, kind, t } } }; with the
-- supply on, its bags too: supply = { id, from, untilT, bags = { { id, x, y, z, kind, t, life } } }
function Drop.sync(_player: Player): any
	local out: any = { id = "" }
	local cur = current
	if cur then
		local bags = {}
		for _, b in cur.live do
			table.insert(bags, { b.id, b.pos.X, b.pos.Y, b.pos.Z, b.kind, b.t })
		end
		out = { id = cur.id, from = cur.from, untilT = cur.untilT, bags = bags }
	end
	local s = supply
	if s then
		local bags = {}
		for _, b in s.live do
			table.insert(bags, { b.id, b.pos.X, b.pos.Y, b.pos.Z, b.kind, b.t, s.life })
		end
		out.supply = { id = s.id, from = s.from, untilT = s.untilT, bags = bags }
	end
	return out
end

function Drop.leave(player: Player)
	if current then
		current.got[player] = nil
	end
end

function Drop.state(): any
	return current
end

return Drop
