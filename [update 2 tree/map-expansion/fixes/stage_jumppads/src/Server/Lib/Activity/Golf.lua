--!strict
-- Lib/Activity/Golf (contract G2 2026-11-23: CAR GOLF's judge; REWRITTEN J3 2026-11-28, reports\J3.md "GOLF"): CAR GOLF IS
-- NO RUN ANY MORE: THE BALLS ARE THE SERVER'S. The user: "for golf instead of making it this official thing, and remove the
-- arrow platform too, just keep it balls and players can hit it into the hole, when they do its like a goal it does the vfx
-- + sfx then teleports back". The pattern of Lib/Activity/BowlPins (the ice lanes' real pins). Every row of kind "golf"
-- (Shared/Activities) gets one ball a hole, on that hole's tee, made here at start-up into ONE folder
-- workspace.ActivityBalls.<row id> (Shared/ActivityKinds/Golf.makeBall): loose, solid, seen by everyone, knocked about by
-- any car or body at any time. No run, no start, no stroke, no score, no pay, no profile write, no remote from a client.
--   Golf.init(ctx)     makes the balls (on their tees, loose Loose s later) and starts ONE loop; idempotent
-- The loop (every Kinds.golf.Tick s; no per-frame work, no Touched, no attribute):
--   a. where every player is (the car's chassis when riding, else the HumanoidRootPart: CharacterService.bodyOf);
--   b. a course with nobody within Look of its middle and no ball away from its tee is not read at all;
--   c. a ball gone (destroyed: under the map) is made again on its tee;
--   d. A GOAL: a loose ball down in any hole's cup (Rules.golfInCup) -> "Activity" ("goal", { id, hole, at = the cup })
--      to every player within Fx.Range of the cup (their client plays the effect: Shared/ActivityKinds/Golf.play); the
--      ball anchored and hidden there Hold s, then back on its tee;
--   e. back on its tee with no word: off the course (Margin past every hole's area), fallen (Fall under its tee), or
--      ABANDONED (Moved+ from its tee with nobody within Clear of it for Abandon s);
--   f. NETWORK OWNERSHIP (a client-simulated car meets a ball its own client simulates): a loose ball's owner = the
--      nearest player within Own of it, kept until beyond OwnKeep or another is nearer by Swap; nobody -> auto. The engine
--      is called only when the wanted owner changed, never on an anchored ball, always in a pcall.
-- BACK ON ITS TEE: anchored, on its spot, no speed, seen; Loose s later (and once nobody is within SpotClear of the tee)
-- loose again. Anchoring takes the ball back from an owning client (a bare CFrame write could be overwritten by it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))
local Kind = require(Shared:WaitForChild("ActivityKinds"):WaitForChild("Golf") :: any)

local K = Activities.Kinds.golf
local AUTO = "auto"

local Golf = {}

-- what this module asks of the world (tests replace it: Golf._setDeps)
local CS: any = nil
local function defaultBody(p: Player): BasePart?
	if not CS then
		local services = ServerScriptService:FindFirstChild("Services")
		local m = services and services:FindFirstChild("CharacterService")
		if m then
			local ok, mod = pcall(require, m :: any)
			if ok and type(mod) == "table" then
				CS = mod
			end
		end
	end
	if CS and CS.bodyOf then
		local ok, b = pcall(CS.bodyOf, CS, p)
		if ok and typeof(b) == "Instance" and b:IsA("BasePart") then
			return b
		end
	end
	local ch = p.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
local deps: any = {
	players = function(): { Player }
		return Players:GetPlayers()
	end,
	bodyOf = defaultBody,
	now = os.clock,
	delay = task.delay,
	spawn = task.spawn,
	wait = task.wait,
	world = workspace,
	fireList = function(list: { Player }, ...)
		Net.fireList(list, "Activity", ...)
	end,
}
function Golf._setDeps(t: any)
	for k, v in t do
		deps[k] = v
	end
end

local started = false
local courses: { any } = {} -- { row, folder, centre, balls = { ball } }
local all: { any } = {} -- every ball: { course, k, spot, it (Kind ball), anchored, hidden, owner, gen, awayT?, standT? }
Golf._balls = function()
	return all
end
Golf._courses = function()
	return courses
end
Golf.goals = 0 -- (checks) goals seen since start-up
Golf.backs = { goal = 0, off = 0, fall = 0, gone = 0, abandoned = 0 } -- (checks) why balls went back

local function alive(p: any): boolean
	if not p or not p.Parent then
		return false
	end
	for _, q in deps.players() do
		if q == p then
			return true
		end
	end
	return false
end

local function setOwner(b: any, who: any)
	local body = b.it.body
	if b.anchored or Kind.gone(b.it) then
		return
	end
	b.owner = who
	if who == AUTO then
		pcall(function()
			body:SetNetworkOwnershipAuto()
		end)
	else
		pcall(function()
			body:SetNetworkOwner(who)
		end)
	end
end

-- seen and solid, or (a scored ball held in its cup) unseen and nothing a car can hit
local function visible(b: any, on: boolean)
	b.hidden = not on
	b.it.body.Transparency = if on then 0 else 1
	b.it.band.Transparency = if on then 0 else 1
	b.it.body.CanCollide = on
end

local function hold(b: any, cf: CFrame)
	local body, band = b.it.body, b.it.band
	body.Anchored = true
	band.Anchored = true
	b.anchored = true
	b.owner = nil -- (anchoring takes the ball back from whoever simulated it)
	body.CFrame = cf
	band.CFrame = cf
	body.AssemblyLinearVelocity = Vector3.zero
	body.AssemblyAngularVelocity = Vector3.zero
end

-- the ball on its tee: anchored now; loose from Loose s on, once nobody is within SpotClear of the tee (the loop)
local function stand(b: any)
	b.gen += 1
	if Kind.gone(b.it) then
		pcall(function()
			b.it.model:Destroy()
		end)
		b.it = Kind.makeBall(b.course.folder, "Ball" .. b.k, b.spot, b.course.d)
	end
	hold(b, CFrame.new(b.spot))
	visible(b, true)
	b.awayT = nil
	b.standT = deps.now()
end
Golf._stand = stand

local function loosen(b: any)
	b.it.body.Anchored = false
	b.it.band.Anchored = false
	b.anchored = false
	b.standT = nil
end

-- a GOAL in hole j of the ball's course: the word to everyone near, the ball held hidden in the cup, then on its tee
local function goal(b: any, j: number, here: { any })
	local row = b.course.row
	local cup = Rules.v3(row.holes[j].cup.c)
	Golf.goals += 1
	Golf.backs.goal += 1
	local near = {}
	for _, h in here do
		if (h.pos - cup).Magnitude <= K.Fx.Range then
			table.insert(near, h.p)
		end
	end
	if #near > 0 then
		local ok, err = pcall(deps.fireList, near, "goal", { id = row.id, hole = j, at = cup })
		if not ok then
			warn("[Golf] goal: " .. tostring(err))
		end
	end
	hold(b, b.it.body.CFrame)
	visible(b, false)
	b.gen += 1
	local gen = b.gen
	b.standT = nil
	deps.delay(K.Hold, function()
		if b.gen ~= gen then
			return -- (put back meanwhile)
		end
		stand(b)
	end)
end

-- the course's area: inside any hole's area grown by Margin
local function onCourse(row: any, pos: Vector3): boolean
	for _, h in row.holes do
		if Rules.inPoly(h.area, pos.X, pos.Z, K.Margin) then
			return true
		end
	end
	return false
end

local function nearestTo(here: { any }, at: Vector3): (any, number, { [any]: number })
	local best, bd = nil, math.huge
	local dist = {}
	for _, h in here do
		local d = (h.pos - at).Magnitude
		dist[h.p] = d
		if d < bd then
			best, bd = h.p, d
		end
	end
	return best, bd, dist
end

-- one look at every course (the loop's body; the tests call it directly)
local function tick()
	local now = deps.now()
	local here: { { p: any, pos: Vector3 } } = {}
	for _, p in deps.players() do
		local body = deps.bodyOf(p)
		if body then
			table.insert(here, { p = p, pos = body.Position })
		end
	end
	for _, c in courses do
		local _, cd = nearestTo(here, c.centre)
		local busy = cd <= K.Look
		if not busy then
			for _, b in c.balls do
				if b.awayT or b.standT or b.hidden or Kind.gone(b.it) then
					busy = true
					break
				end
			end
		end
		if not busy then
			-- (b. nobody near and every ball at rest on its tee: no ball is read; one a player still simulated goes back
			-- to auto, from our own record of its owner)
			for _, b in c.balls do
				if b.owner ~= nil and b.owner ~= AUTO and not b.anchored then
					setOwner(b, AUTO)
				end
			end
			continue
		end
		for _, b in c.balls do
			if b.hidden then
				continue -- (a goal: back on its tee after Hold)
			end
			if Kind.gone(b.it) then
				Golf.backs.gone += 1
				stand(b)
				continue
			end
			local _, nd = nearestTo(here, b.spot)
			if b.anchored then
				-- standing on its tee: loose after Loose s with nobody on the tee
				if b.standT and now - b.standT >= K.Loose and nd > K.SpotClear then
					loosen(b)
				else
					continue
				end
			end
			local pos = b.it.body.Position
			-- d. a goal (any hole of the course)
			local scored = nil
			for j, h in c.row.holes do
				if Rules.golfInCup(c.row, h, pos, 0) then
					scored = j
					break
				end
			end
			if scored then
				goal(b, scored, here)
				continue
			end
			-- e. off the course, fallen, abandoned
			if pos.Y < b.spot.Y - K.Fall then
				Golf.backs.fall += 1
				stand(b)
				continue
			end
			if not onCourse(c.row, pos) then
				Golf.backs.off += 1
				stand(b)
				continue
			end
			local away = (pos - b.spot).Magnitude > K.Moved
			local _, bdBall, distBall = nearestTo(here, pos)
			if away and bdBall > K.Clear then
				b.awayT = b.awayT or now
				if now - b.awayT >= K.Abandon then
					Golf.backs.abandoned += 1
					stand(b)
					continue
				end
			else
				b.awayT = nil -- (on its tee, or someone is near it: it is in play)
			end
			-- f. who simulates it: the nearest player within Own of the ball
			local cur = b.owner
			local curD = if cur ~= nil and cur ~= AUTO then distBall[cur] else nil
			local want = cur
			if cur == nil or cur == AUTO or curD == nil or curD > K.OwnKeep or not alive(cur) then
				want = nil
			end
			local nb, nbd = nil, math.huge
			for p, d in distBall do
				if d < nbd then
					nb, nbd = p, d
				end
			end
			if want then
				if nb ~= want and nbd < (curD :: number) - K.Swap then
					want = nb
				end
			elseif nb and nbd <= K.Own then
				want = nb
			end
			want = want or AUTO
			if want ~= b.owner then
				setOwner(b, want)
			end
		end
	end
end
Golf._tick = tick

local warnedAt = -math.huge
function Golf.init(_ctx: any)
	if started then
		return
	end
	started = true
	local world = deps.world
	local top = world:FindFirstChild("ActivityBalls")
	if not top then
		top = Instance.new("Folder")
		top.Name = "ActivityBalls"
		top.Parent = world
	end
	for _, row in Activities.Places do
		if row.kind ~= "golf" or type(row.holes) ~= "table" or #row.holes == 0 then
			continue
		end
		local f = top:FindFirstChild(row.id)
		if f then
			f:ClearAllChildren()
		else
			f = Instance.new("Folder")
			f.Name = row.id
			f.Parent = top
		end
		local sum = Vector3.zero
		for _, h in row.holes do
			sum += Rules.v3(h.cup.c)
		end
		local c = { row = row, folder = f, centre = sum / #row.holes, balls = {}, d = row.ball or 8 }
		for k, h in row.holes do
			local spot = Rules.v3(h.tee)
			local b = { course = c, k = k, spot = spot, it = Kind.makeBall(f, "Ball" .. k, spot, c.d), anchored = true, hidden = false,
				owner = nil, gen = 0, awayT = nil, standT = nil }
			table.insert(c.balls, b)
			table.insert(all, b)
			stand(b)
		end
		table.insert(courses, c)
	end
	deps.spawn(function()
		while true do
			deps.wait(K.Tick)
			local ok, err = pcall(tick)
			if not ok and os.clock() - warnedAt > 30 then
				warnedAt = os.clock()
				warn("[Golf] " .. tostring(err))
			end
		end
	end)
end

return Golf
