--!strict
--[[
	StoreGuardService: the shops' guards, on the server (STORES 2, 2026-11-23, contract S1). User (2026-11-23, after
	playing the Downtown store): "theres a security guard walking around with a light in hand, if he sees you with a
	stolen item he chases you, picks you up like a police man and then makes you return the items".

	ONE GUARD A SHOP (every place of Shared/BankHeist.Places that names a `shop`), AS DATA: no model, no Humanoid, no
	pathfinding, no physics on the server. Each client draws him (Controllers/StoreGuardController). Every number and all
	the geometry are Shared/StoreGuard's (the same functions the clients draw his light with and the checks hold to the
	Python sim that proved the floors); what a player holds is Services/BankHeistService's.

	WHILE HE PATROLS nothing is stepped for a shop with no player within Rules.ServerNear, and nothing is ever sent: his
	place is StoreGuard.pose(shop, server time - t0), a pure function of the clock, on the server and on every client.
	With a player near, ten times a second:
	  patrol  for every player who holds something of THIS shop (BankHeistService.bagOf), is alive, inside the shop and
	          not in his arms: in his sight (StoreGuard.seen: the torch's cone or Near all round him, a clear line over the
	          floor's own blocks; a body with its feet HighFeet up is seen over shelves) their meter fills in Notice s,
	          out of it it drains in Drain s. A full meter (the nearest, if several) -> alert. A player holding nothing
	          has no meter at all: he never reacts to them.
	  alert   he stands and turns to them ("!" over his head on every client) for Alert s -> charge; gone or empty-handed
	          before that -> back.
	  charge  STORES 4 2026-11-24 (contract S3; the user: "if caught by the guard in store, make him run straight if he
	          doesnt catch you when running in that straight line he continues back to normal roaming"; it replaces the
	          chase, which followed the carrier along the shortest way): at the alert's end he fixes ONE line, from where
	          he stands toward where that carrier is at that moment (the heading rounded to 0.1 degree, as GuardH carries
	          it), and runs it at Run studs/s; he never turns. Its length is StoreGuard.chargeLine's (the first of a block,
	          a wall, the floor's edge at the doorway, Rules.ChargeMax). His place is a pure function of the clock:
	          chargeAt(start, heading, min(length, Run x (now - start time))). THE CATCH is tested along the stretch of
	          the line he covered since the last step, ChargeLag s late (about where a client draws him): any carrier of
	          this shop (the seen one or another) within Reach of it (flat; ReachHigh for a body standing on something)
	          and no more than ReachUp over the floor -> grab; he stands where the line first came within reach of them.
	          The line ends first -> stop. The carrier leaving, dropping everything or dying does not stop him: he runs
	          the line out (with nobody to catch on it).
	  stop    he stands at the line's end ChargeStop s -> back. No new "!" before the charge's end + ChargeRest s (so no
	          second charge before then).
	  grab    at once: BankHeistService.returnItems (every item of theirs back on its shelf: only theirs), their root is
	          anchored (as the arrest holds a player) and the player attribute StoreCarried = the place's id; Grab s to
	          lift them (each client lays them over his shoulder: nothing moves the root here until the put-down).
	  carry   Carry studs/s to the door's cell, then straight out through the doorway to PorchD (he never passes it).
	  down    PutDown s, then their root is set down on the sidewalk in front of the door (PutDownD), facing the street,
	          and let go; StoreCarried cleared. No fine, no wait: the door is open at once.
	  back    Walk studs/s (in through the door if he is out) to the nearest moment of his round, then patrol again with
	          t0 set so the round goes on from there. STORES 4 2026-11-24: in stop and in back (once inside) his sight works
	          as on his round (the cone along the way he faces, Near all round, the same meter), so a carrier seen again
	          brings a new "!" and a new charge (never before the rest).
	HIS HOLD GIVES WAY TO EVERYTHING ELSE (lostHold): he never looks at, chases or catches a player the police have cuffed
	(attribute Cuffed) or who sits in a seat; and a body in his arms that is cuffed by the police, put in a seat, or moved
	more than MOVED studs by anything else (a teleport button, a race, an admin: this service leaves the root where he
	caught it until the put-down) is let go WHERE IT IS (un-anchored, StoreCarried cleared, no put-down) and he walks
	back. The things went back at the catch either way.
	WHAT A CLIENT NEEDS travels as attributes of the shop's frame part (Heist.Origin, a Persistent model: on every client),
	change-only: GuardMode (nil = patrol), GuardT0 (nil = 0), GuardWho (the UserId he is after or carries), GuardH (his
	heading, degrees) and GuardAt = Vector3(u, d, server time % 4096) while he is not on his round, once a step: clients
	draw that Rules.Behind s behind (the fast-NPC rule: an anchored walker, reports, drawn a little late).
	STORES 4 2026-11-24: in charge and stop also GuardRun = Vector3(start u, start d, start time % 4096) and GuardLen = the
	line's length (GuardH = its heading): a client draws the run from these alone, straight and smooth, Behind s late.
	A catch is measured from where he stood at the step before, so what a client sees him reach is what counted.
	Cost: per step and shop with a player near, a pose and a sight test per carrier; in a charge one distance to a line
	per carrier (no field at all); walking back a shortest-way field of the floor's grid (at most 56 x 41 cells) once.
	API: StoreGuardService.debug(placeId) -> { mode, u, d, h, t0, target, meter (the fullest), seen (steps a carrier was
	in his sight), leg, active, run = { u, d, h, len, why, at } of the last charge, restUntil, charges } (tests).
	WHOSE: the guard, the chase, the pick-up and the items going back are the user's; every number is Shared/StoreGuard's
	(the S1 agent's), "he never passes the porch" the planning session's.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BankHeist = require(Shared:WaitForChild("BankHeist"))
local StoreShops = require(Shared:WaitForChild("StoreShops"))
local StoreGuard = require(Shared:WaitForChild("StoreGuard"))

local R = StoreGuard.Rules
local STEP = 0.1 -- s between steps
local LOOK_EVERY = 0.5 -- s between looks for who is near which shop
local SIDEWALK = -0.3 -- the sidewalk's top under a shop's floor (the floor is one 0.3 step up)
local MOVED = 6 -- studs a held root may be from where he caught it before something else has plainly moved it (lostHold)

local StoreGuardService = {}

type Guard = {
	place: any,
	shop: any,
	part: BasePart?, -- the shop's frame part as found last (the attributes go on it)
	origin: CFrame?,
	active: boolean, -- a player is within ServerNear
	mode: string,
	since: number, -- server time the mode began
	t0: number, -- patrol: his round's clock is server time - t0
	u: number, -- where he is and the way he faces while he is not on his round
	d: number,
	h: number,
	target: Player?,
	lost: number,
	meters: { [Player]: number },
	field: { number }?,
	fieldCell: number,
	leg: string?, -- carry: "door" | "out"; back: "in" | "join" | "spot"
	joinT: number,
	joinU: number,
	joinD: number,
	heldRoot: BasePart?,
	heldAt: Vector3?, -- where that root was when he caught it (nothing here moves it until the put-down)
	seen: number,
	sent: { [string]: any }, -- the attributes as written last
	-- STORES 4 2026-11-24: the charge (its line: start, heading, length, why it ends; the stretch tested so far), when
	-- the next "!" may come, how many charges he has run (tests)
	runU: number,
	runD: number,
	runH: number,
	runLen: number,
	runWhy: string?,
	runS: number,
	runAt: number,
	restUntil: number,
	charges: number,
}
local guards: { Guard } = {}
local byId: { [string]: Guard } = {}

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function partOf(place: any): BasePart?
	local at: Instance? = place.root or workspace
	for _, name in place.path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return if at and at:IsA("BasePart") then at else nil
end

local function headingTo(gu: number, gd: number, pu: number, pd: number, keep: number): number
	local dx, dy = pu - gu, pd - gd
	if dx * dx + dy * dy < 1e-6 then
		return keep
	end
	return math.deg(math.atan2(dy, dx))
end

-- an attribute of the shop's frame part, written only when it changes
local function put(g: Guard, name: string, value: any)
	if g.sent[name] ~= value then
		g.sent[name] = value
		local part = g.part
		if part then
			part:SetAttribute(name, value)
		end
	end
end

local function publish(g: Guard, now: number)
	if g.mode == "patrol" then
		put(g, "GuardMode", nil)
		put(g, "GuardWho", nil)
		put(g, "GuardT0", if g.t0 ~= 0 then g.t0 else nil)
		put(g, "GuardH", nil)
		put(g, "GuardAt", nil)
	else
		put(g, "GuardMode", g.mode)
		put(g, "GuardWho", if g.target then g.target.UserId else nil)
		-- STORES 4 2026-11-24: the charge's line (charge, stop), before GuardH and GuardAt so a client has it when they land
		local running = g.mode == "charge" or g.mode == "stop"
		put(g, "GuardLen", if running then g.runLen else nil)
		put(g, "GuardRun", if running then Vector3.new(g.runU, g.runD, g.runAt % 4096) else nil)
		put(g, "GuardH", math.floor(g.h * 10 + 0.5) / 10)
		put(g, "GuardAt", Vector3.new(g.u, g.d, now % 4096)) -- (the heading first: a client reads it when this one lands)
	end
	if g.mode == "patrol" then
		put(g, "GuardLen", nil) -- STORES 4 2026-11-24
		put(g, "GuardRun", nil)
	end
end

local function setMode(g: Guard, mode: string, now: number)
	g.mode = mode
	g.since = now
end

-- The root of `player` if he may be noticed, chased or caught here: holds something of this shop, alive, on foot, not
-- in the guard's arms, not cuffed by the police (they have them: Services/ArrestService), inside the shop's building.
-- nil otherwise.
local function carrierRoot(g: Guard, player: Player?, BHS: any): (BasePart?, Humanoid?)
	if not player or player.Parent == nil or not BHS or not BHS.bagOf then
		return nil, nil
	end
	local place, count = BHS.bagOf(player)
	if place ~= g.place or count <= 0 or player:GetAttribute("StoreCarried") ~= nil or player:GetAttribute("Cuffed") ~= nil then
		return nil, nil
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or hum.SeatPart ~= nil or not root or not root:IsA("BasePart") then
		return nil, nil
	end
	local o = g.origin
	if not o or not BankHeist.inside(g.place, o, root.Position) then
		return nil, nil
	end
	return root, hum
end

-- a body's feet over the shop's floor, from its root's height there
local function feetOf(root: BasePart, hum: Humanoid?, y: number): number
	return y - root.Size.Y / 2 - (if hum then hum.HipHeight else 2)
end

-- The player in his arms set down (place = on the sidewalk in front of the door, facing the street) and let go.
local function letGo(g: Guard, place: boolean)
	local root, player = g.heldRoot, g.target
	g.heldRoot = nil
	g.heldAt = nil
	if root and root.Parent then
		local o = g.origin
		if place and o then
			local du = StoreGuard.door(g.shop)
			local char = root.Parent
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local stand = root.Size.Y / 2 + (if hum then hum.HipHeight else 2)
			local at = BankHeist.toWorld(o, du, SIDEWALK + stand + 0.2, R.PutDownD)
			root.CFrame = CFrame.lookAt(at, at + o.ZVector)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		root.Anchored = false
	end
	if player and player.Parent then
		player:SetAttribute("StoreCarried", nil)
	end
end

-- The body in his arms is no longer his to carry (the header's HIS HOLD GIVES WAY): gone, cuffed by the police, in a
-- seat, or moved by something else. The caller walks back (back lets go where the body is, with no put-down).
local function lostHold(g: Guard): boolean
	local held, player = g.heldRoot, g.target
	if not held or held.Parent == nil or not player or player.Parent == nil then
		return true -- (they left the game or their body is gone)
	end
	if player:GetAttribute("Cuffed") ~= nil then
		return true
	end
	local hum = held.Parent:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart ~= nil then
		return true
	end
	local at = g.heldAt
	return at ~= nil and (held.Position - at).Magnitude > MOVED
end

-- Give up, or done: walk back to the nearest moment of his round. (STORES 4 2026-11-24: keepMeters: from a missed
-- charge's stop, where his sight already works, the meters go on filling)
local function back(g: Guard, now: number, keepMeters: boolean?)
	if g.heldRoot then
		letGo(g, false)
	end
	g.target = nil
	g.lost = 0
	if not keepMeters then
		table.clear(g.meters)
	end
	local shop = g.shop
	local du, dd = StoreGuard.door(shop)
	local outside = g.d < dd - 0.01 -- (on the porch or in the doorway: in through the door first)
	local fromU, fromD = g.u, g.d
	if outside then
		fromU, fromD = du, dd
	end
	local t = StoreGuard.nearestOnRound(shop, fromU, fromD)
	g.joinT = t
	g.joinU, g.joinD = StoreGuard.pose0(shop, t)
	local ci, cj = StoreGuard.freeCellNear(shop, g.joinU, g.joinD)
	g.field = StoreGuard.field(shop, ci, cj, g.field)
	g.fieldCell = -1
	g.leg = if outside then "in" else "join"
	setMode(g, "back", now)
end

-- straight toward (tu, td) by `studs`; true once there
local function straight(g: Guard, tu: number, td: number, studs: number): boolean
	local dx, dy = tu - g.u, td - g.d
	local L = math.sqrt(dx * dx + dy * dy)
	if L <= studs or L < 1e-6 then
		g.u, g.d = tu, td
		if L > 1e-3 then
			g.h = math.deg(math.atan2(dy, dx))
		end
		return true
	end
	g.u += dx / L * studs
	g.d += dy / L * studs
	g.h = math.deg(math.atan2(dy, dx))
	return false
end

-- STORES 4 2026-11-24 BEGIN (contract S3): HIS SIGHT, on his round and (since STORES 4) in stop and back: every carrier's
-- meter fills in Notice s while he sees them (the cone along `gh` from (gu, gd), Near all round, a clear line) and drains
-- in Drain s; the nearest with a full meter, once the rest after a charge is over -> the player (nil: nobody yet)
local function notice(g: Guard, BHS: any, dt: number, now: number, gu: number, gd: number, gh: number): Player?
	local o = g.origin :: CFrame
	local shop = g.shop
	local best: Player?, bestDist = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root, hum = carrierRoot(g, player, BHS)
		if root then
			local pu, py, pd = BankHeist.toLocal(o, root.Position)
			local seen = StoreGuard.seen(shop, gu, gd, gh, pu, pd, feetOf(root, hum, py) >= R.HighFeet)
			local m = g.meters[player] or 0
			if seen then
				g.seen += 1
				m = math.min(1, m + dt / R.Notice)
			else
				m = math.max(0, m - dt / R.Drain)
			end
			g.meters[player] = if m > 0 then m else nil
			if m >= 1 then
				local dist = (pu - gu) ^ 2 + (pd - gd) ^ 2
				if dist < bestDist then
					best, bestDist = player, dist
				end
			end
		elseif g.meters[player] then
			g.meters[player] = nil -- (holding nothing: he does not look at them at all)
		end
	end
	if best and now < g.restUntil then
		return nil -- (the meter stays full: the "!" comes the moment the rest is over)
	end
	return best
end

-- the "!" at `player`, from where he stands now (u, d)
local function alertAt(g: Guard, player: Player, BHS: any, now: number)
	local root = carrierRoot(g, player, BHS) :: BasePart
	local pu, _, pd = BankHeist.toLocal(g.origin :: CFrame, root.Position)
	g.h = headingTo(g.u, g.d, pu, pd, g.h)
	g.target = player
	g.leg = nil
	g.field = nil
	table.clear(g.meters)
	setMode(g, "alert", now)
end

-- THE CATCH (the same as before the charge: every item back, the root held still, StoreCarried set, then the lift)
local function catch(g: Guard, player: Player, root: BasePart, pu: number, pd: number, BHS: any, now: number)
	if BHS and BHS.returnItems then
		pcall(BHS.returnItems, player) -- (every item of theirs back on its shelf: only theirs)
	end
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	g.target = player
	g.heldRoot = root
	g.heldAt = root.Position
	player:SetAttribute("StoreCarried", g.place.id)
	g.h = headingTo(g.u, g.d, pu, pd, g.h)
	g.restUntil = now + R.ChargeRest
	setMode(g, "grab", now)
end
-- STORES 4 2026-11-24 END

local function stepGuard(g: Guard, dt: number, now: number)
	local o = g.origin
	if not o then
		return
	end
	local shop = g.shop
	local BHS = svc("BankHeistService")
	local mode = g.mode
	if mode == "patrol" then
		local gu, gd, gh = StoreGuard.pose(shop, now - g.t0)
		local best = notice(g, BHS, dt, now, gu, gd, gh) -- STORES 4 2026-11-24 (the same sight, as a function)
		if best then
			g.u, g.d, g.h = gu, gd, gh
			alertAt(g, best, BHS, now)
		end
	elseif mode == "alert" then
		local root = carrierRoot(g, g.target, BHS)
		if not root then
			back(g, now)
		else
			local pu, _, pd = BankHeist.toLocal(o, root.Position)
			g.h = headingTo(g.u, g.d, pu, pd, g.h)
			if now - g.since >= R.Alert then
				-- STORES 4 2026-11-24: THE CHARGE: one line, from here toward where they are now; never turned off
				local h = math.floor(g.h * 10 + 0.5) / 10 -- (GuardH's own rounding: the server and every client run the same line)
				g.h = h
				g.runU, g.runD, g.runH = g.u, g.d, h
				g.runLen, g.runWhy = StoreGuard.chargeLine(shop, g.u, g.d, h)
				g.runS = 0
				g.runAt = now
				g.charges += 1
				g.lost = 0
				g.field = nil
				setMode(g, "charge", now)
			end
		end
	elseif mode == "charge" then
		-- STORES 4 2026-11-24 BEGIN: along the line by the clock; the catch tested on the stretch covered since the last
		-- step, ChargeLag s late (where a client draws him)
		local t = now - g.runAt
		local s1 = math.clamp(R.Run * (t - R.ChargeLag), 0, g.runLen)
		local s0 = math.min(g.runS, s1)
		local hit: Player?, hitRoot: BasePart?, hitS, hitU, hitD = nil, nil, math.huge, 0, 0
		for _, player in Players:GetPlayers() do
			local root, hum = carrierRoot(g, player, BHS)
			if root then
				local pu, py, pd = BankHeist.toLocal(o, root.Position)
				local feet = feetOf(root, hum, py)
				if feet <= R.ReachUp then
					local s = StoreGuard.chargeReach(g.runU, g.runD, g.runH, s0, s1, pu, pd, if feet >= R.HighFeet then R.ReachHigh else R.Reach)
					if s and s < hitS then
						hit, hitRoot, hitS, hitU, hitD = player, root, s, pu, pd
					end
				end
			end
		end
		g.runS = s1
		if hit and hitRoot then
			g.u, g.d = StoreGuard.chargeAt(g.runU, g.runD, g.runH, hitS)
			catch(g, hit, hitRoot, hitU, hitD, BHS, now)
		else
			g.u, g.d = StoreGuard.chargeAt(g.runU, g.runD, g.runH, math.min(g.runLen, R.Run * t))
			g.h = g.runH
			if s1 >= g.runLen - 1e-9 then
				-- the line is run out with nobody in reach: a miss
				g.u, g.d = StoreGuard.chargeAt(g.runU, g.runD, g.runH, g.runLen)
				g.target = nil
				g.restUntil = now + R.ChargeRest
				table.clear(g.meters)
				setMode(g, "stop", now)
			end
		end
	elseif mode == "stop" then
		-- he stands at the line's end; his sight works (the rest keeps a new "!" back)
		local best = notice(g, BHS, dt, now, g.u, g.d, g.h)
		if best then
			alertAt(g, best, BHS, now)
		elseif now - g.since >= R.ChargeStop then
			back(g, now, true)
		end
		-- STORES 4 2026-11-24 END
	elseif mode == "grab" then
		if lostHold(g) then
			back(g, now)
		elseif now - g.since >= R.Grab then
			local du, dd = StoreGuard.door(shop)
			local ci, cj = StoreGuard.cellOf(shop, du, dd)
			g.field = StoreGuard.field(shop, ci, cj, g.field)
			g.fieldCell = -1
			g.leg = "door"
			setMode(g, "carry", now)
		end
	elseif mode == "carry" then
		if lostHold(g) then
			back(g, now)
		else
			local du, dd = StoreGuard.door(shop)
			local g0 = StoreGuard.grid(shop)
			local ci, cj = StoreGuard.cellOf(shop, du, dd)
			local cu, cd = g0.u0 + ci + 0.5, g0.d0 + cj + 0.5
			if g.leg == "door" then
				local nu, nd, nh = StoreGuard.walk(shop, g.field :: { number }, g.u, g.d, R.Carry * dt)
				g.u, g.d = nu, nd
				if nh then
					g.h = nh
				end
				if math.abs(nu - cu) < 0.02 and math.abs(nd - cd) < 0.02 then
					g.leg = "out"
				end
			elseif straight(g, du, R.PorchD, R.Carry * dt) then
				g.h = -90 -- (facing the street)
				setMode(g, "down", now)
			end
		end
	elseif mode == "down" then
		if lostHold(g) then
			back(g, now)
		elseif now - g.since >= R.PutDown then
			letGo(g, true)
			back(g, now)
		end
	elseif mode == "back" then
		local du, dd = StoreGuard.door(shop)
		-- STORES 4 2026-11-24: his sight works on the way back (once inside), as on his round: a carrier seen again
		-- brings a new "!" (never before the rest after a charge)
		local best = if g.leg ~= "in" then notice(g, BHS, dt, now, g.u, g.d, g.h) else nil
		if best then
			alertAt(g, best, BHS, now)
		elseif g.leg == "in" then
			if straight(g, du, dd, R.Walk * dt) then
				g.leg = "join"
			end
		elseif g.leg == "join" then
			local nu, nd, nh = StoreGuard.walk(shop, g.field :: { number }, g.u, g.d, R.Walk * dt)
			if nh == nil or (math.abs(nu - g.u) < 1e-4 and math.abs(nd - g.d) < 1e-4) then
				g.leg = "spot" -- (at the cell his round's moment lies in)
			end
			g.u, g.d = nu, nd
			if nh then
				g.h = nh
			end
		elseif straight(g, g.joinU, g.joinD, R.Walk * dt) then
			g.t0 = now - g.joinT -- (his round goes on from this moment of it)
			g.leg = nil
			g.field = nil
			setMode(g, "patrol", now)
		end
	end
	publish(g, now)
end

-- which shops have a player near, and where each shop's frame part is (every LOOK_EVERY s)
local function look(now: number)
	local list = Players:GetPlayers()
	for _, g in guards do
		local part = partOf(g.place)
		if part ~= g.part then
			g.part = part
			table.clear(g.sent) -- (a new part: its attributes are written afresh)
		end
		g.origin = if part then part.CFrame else nil
		local near = false
		if part then
			local at = part.Position
			for _, player in list do
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and (root.Position - at).Magnitude <= R.ServerNear then
					near = true
					break
				end
			end
		end
		g.active = near
		if not near and g.mode ~= "patrol" then
			-- nobody is left to see it: whoever he holds is let go where they are, and he is on his round again
			if g.heldRoot then
				letGo(g, g.mode == "down")
			end
			g.target = nil
			g.leg = nil
			g.field = nil
			table.clear(g.meters)
			setMode(g, "patrol", now)
			publish(g, now)
		end
	end
end

local acc, lookIn = 0, 0
local function heartbeat(dt: number)
	acc += dt
	if acc < STEP then
		return
	end
	local took = math.min(acc, 0.5)
	acc = 0
	local now = workspace:GetServerTimeNow()
	lookIn -= took
	if lookIn <= 0 then
		lookIn = LOOK_EVERY
		look(now)
	end
	for _, g in guards do
		if g.active then
			local ok, err = pcall(stepGuard, g, took, now)
			if not ok then
				warn("[StoreGuardService]", g.place.id, err)
			end
		end
	end
end

function StoreGuardService.debug(placeId: string): any
	local g = byId[placeId]
	if not g then
		return nil
	end
	local top = 0
	for _, m in g.meters do
		top = math.max(top, m)
	end
	return { mode = g.mode, u = g.u, d = g.d, h = g.h, t0 = g.t0, target = if g.target then g.target.Name else nil, meter = top, seen = g.seen, leg = g.leg, active = g.active, since = g.since,
		run = { u = g.runU, d = g.runD, h = g.runH, len = g.runLen, why = g.runWhy, at = g.runAt }, restUntil = g.restUntil, charges = g.charges } -- (run, restUntil, charges: STORES 4 2026-11-24)
end

function StoreGuardService:Init()
	for _, place in BankHeist.Places do
		local shop = if place.shop ~= nil then StoreShops.Shops[place.shop] else nil
		if shop then
			local g: Guard = {
				place = place, shop = shop, part = nil, origin = nil, active = false, mode = "patrol", since = 0, t0 = 0, u = 0, d = 0, h = 0,
				target = nil, lost = 0, meters = {}, field = nil, fieldCell = -1, leg = nil, joinT = 0, joinU = 0, joinD = 0, heldRoot = nil, heldAt = nil, seen = 0, sent = {},
				runU = 0, runD = 0, runH = 0, runLen = 0, runWhy = nil, runS = 0, runAt = 0, restUntil = -math.huge, charges = 0, -- STORES 4 2026-11-24
			}
			table.insert(guards, g)
			byId[place.id] = g
		end
	end
end

function StoreGuardService:Start()
	Players.PlayerRemoving:Connect(function(player)
		for _, g in guards do
			g.meters[player] = nil
		end
	end)
	RunService.Heartbeat:Connect(heartbeat)
end

return StoreGuardService
