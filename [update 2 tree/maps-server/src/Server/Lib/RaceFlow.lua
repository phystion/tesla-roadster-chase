--!strict
-- RaceFlow (server agent, races local copy 2026-11-06): one race from its count to everyone back in the city. Timing
-- (SPEC 4.5): start() at T - CountIn = state Count ("count", at = T; the track is built into workspace.Races and streaming is
-- requested round each racer's grid slot); T = Grid (teleported onto the grid, held: "grid", goAt = T + GridHold);
-- goAt = Racing ("go"); the referee samples every car (RaceConfig.Referee.Hz): "cp", laps, "finish" (cash paid then),
-- positions; the first finisher starts FinishWindow, then DNF; MaxTime ends it too; Results ("results"), ReturnDelay s
-- later everyone goes back to where they were ("end") and the track model is destroyed. A racer who leaves (RaceLeave,
-- disconnect) is DNF; a race nobody is left in ends. Respawns: back to the last checkpoint (catch pads, killY, the game's
-- RESET CAR / TELEPORT TO ROAD, water, out of bounds, a destroyed car, death; RaceRespawn), with cooldowns.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RaceConfig = require(Shared:WaitForChild("Race"):WaitForChild("RaceConfig"))
local Config = require(Shared:WaitForChild("Config"))
local Lib = ServerScriptService:WaitForChild("Lib")
local Referee = require(Lib:WaitForChild("RaceReferee"))
local Rig = require(Lib:WaitForChild("RaceRig"))
local Board = require(Lib:WaitForChild("RaceBoard"))

local Flow = {}
local seq = 0

local function userIds(race: any): { number }
	local out = {}
	for _, r in race.list do
		if not r.left then
			table.insert(out, r.userId)
		end
	end
	return out
end

local function active(race: any): { any }
	local out = {}
	for _, r in race.list do
		if not r.left then
			table.insert(out, r)
		end
	end
	return out
end

-- spec = { kind = "Scheduled" | "Custom" | "Debug", trackId, players = { Player }, T = server time of the teleport }.
-- Returns the race, or nil (no such track, TrackKit missing or failing, nobody could be taken).
function Flow.start(ctx: any, spec: any): any?
	local track = ctx.track(spec.trackId)
	local kit = ctx.kit()
	if not track or not kit or ctx.busyTracks[spec.trackId] then
		return nil
	end
	local okR, res = pcall(kit.resolve, track)
	if not okR or type(res) ~= "table" or type(res.grid) ~= "table" or #res.grid == 0 or type(res.cps) ~= "table" or #res.cps == 0 then
		warn("[RaceService] track", spec.trackId, "did not resolve:", if okR then "no grid / checkpoints" else tostring(res))
		return nil
	end
	seq += 1
	local race: any = {
		id = "R" .. seq, kind = spec.kind, trackId = spec.trackId, track = track, res = res, T = spec.T,
		state = "Count", racers = {}, list = {}, built = false, finishers = 0,
	}
	race.length = RaceConfig.raceLength(tonumber(res.length) or 0, res.laps or 1)
	race.maxTime = RaceConfig.maxTime(spec.trackId, race.length)
	race.killY = Referee.killY(res)
	race.route = Referee.route(track, kit) -- the corridor racers must stay in (RaceConfig.OffRoute); nil = none checked
	local n = 0
	for _, p in spec.players do
		if n >= RaceConfig.MaxRacers or n >= #res.grid then
			break
		end
		if p.Parent and not ctx.raceOf[p] then
			local r: any = { player = p, userId = p.UserId, name = p.DisplayName, slot = n + 1, lap = 1, next = 1, lastCp = 0, autoAt = -math.huge, askAt = -math.huge, seatAt = 0 }
			if Rig.prepare(ctx, race, r) then
				n += 1
				race.racers[p] = r
				table.insert(race.list, r)
				ctx.raceOf[p] = race
			end
		end
	end
	if n == 0 then
		return nil
	end
	pcall(Board.prefetch, race.trackId) -- the map's best-time list read now, ready for the finish messages
	race.count = n
	ctx.races[race.id] = race
	ctx.busyTracks[race.trackId] = race
	for _, r in race.list do
		local p = r.player
		ctx.attr(p, "RaceState", "Count")
		ctx.attr(p, "RaceId", race.id)
		ctx.attr(p, "RaceTrack", race.trackId)
		ctx.attr(p, "RaceCount", n)
		ctx.attr(p, "RaceStartAt", race.T + RaceConfig.GridHold)
		ctx.attr(p, "RacePos", r.slot)
		ctx.attr(p, "RaceLap", 1)
		ctx.attr(p, "RaceNext", 1)
		ctx.fire(p, "count", { id = race.id, track = race.trackId, at = race.T })
		local slotCF = res.grid[r.slot]
		task.spawn(function()
			pcall(function()
				p:RequestStreamAroundAsync(slotCF.Position, RaceConfig.StreamTimeout)
			end)
		end)
	end
	task.spawn(function()
		local ok, model = pcall(kit.build, track, ctx.folder())
		if ok and typeof(model) == "Instance" then
			race.model = model
			race.built = true
			if race.state == "Done" then
				model:Destroy()
			end
		else
			race.buildFailed = true
			warn("[RaceService] TrackKit.build failed for", race.trackId, model)
		end
	end)
	return race
end

local function cleanup(ctx: any, race: any)
	race.state = "Done"
	if race.model then
		race.model:Destroy()
		race.model = nil
	end
	ctx.races[race.id] = nil
	if ctx.busyTracks[race.trackId] == race then
		ctx.busyTracks[race.trackId] = nil
	end
end

-- Called off before the teleport (the track failed to build) or once nobody is left: everyone still in goes back.
function Flow.cancel(ctx: any, race: any)
	local moved = race.state ~= "Count"
	for _, r in active(race) do
		r.left = true
		ctx.raceOf[r.player] = nil
		Rig.restore(ctx, race, r, moved)
	end
	cleanup(ctx, race)
end

local function grid(ctx: any, race: any, now: number)
	race.state = "Grid"
	race.goAt = now + RaceConfig.GridHold
	local ids = userIds(race)
	for _, r in active(race) do
		local p = r.player
		ctx.attr(p, "RaceState", "Grid")
		ctx.attr(p, "RaceStartAt", race.goAt)
		ctx.fire(p, "grid", { id = race.id, track = race.trackId, slot = r.slot, goAt = race.goAt, racers = ids })
		task.spawn(Rig.place, ctx, race, r, race.res.grid[r.slot], true)
	end
end

local function go(ctx: any, race: any)
	race.state = "Racing"
	race.startAt = race.goAt
	race.goCount = #active(race) -- the racers at GO: the pay grows with them (RaceConfig.firstPay)
	race.deadline = race.startAt + race.maxTime
	for _, r in active(race) do
		Rig.release(ctx, r)
		ctx.attr(r.player, "RaceState", "Racing")
		ctx.fire(r.player, "go", { id = race.id, at = race.startAt })
	end
end

-- x the cash earned in play (2026-11-07: Shared/CashBoost.multi, the one place it is worked out: the cash passes x a reward code's
-- timed boost x Admin Abuse's $ multiplier; races had the passes only before); the passes alone on a check's stand-in Shared.
local CashBoost = (function()
	local m = Shared:FindFirstChild("CashBoost")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" and mod.multi then mod else nil
end)()
local function passMulti(p: Player): number
	if CashBoost then
		return CashBoost.multi(p)
	end
	local m = p:GetAttribute("CashMulti")
	return if type(m) == "number" and m == m and m >= 1 and m <= 10 then m else 1
end

-- Cash for a finisher at `pos` (paid now through DataService:addCash). Custom races count toward the repeat decay.
local function pay(ctx: any, race: any, r: any, pos: number, now: number): number
	if r.finishTime < RaceConfig.minTime(race.length) then
		warn(("[RaceService] %s finished %s in %.1f s, under the believable minimum: no pay"):format(r.player.Name, race.trackId, r.finishTime))
		return 0
	end
	local DS = ctx.svc("DataService")
	local profile = DS and DS:get(r.player)
	local mult, count = 1, 0
	if race.kind ~= "Scheduled" and type(profile) == "table" then
		local farm = profile.raceFarm
		if type(farm) == "table" then
			count = RaceConfig.decayCount(farm.n, farm.t, now)
		end
		mult = RaceConfig.decayMult(count)
	end
	local cash = RaceConfig.reward(race.kind, pos, race.goCount or race.count, race.length, mult)
	if cash <= 0 or not DS then
		return 0
	end
	cash = math.floor(cash * passMulti(r.player) * (Config.MoneyScale or 1) + 0.5)
	if race.kind ~= "Scheduled" and type(profile) == "table" then
		profile.raceFarm = { n = count + 1, t = now }
	end
	pcall(DS.addCash, DS, r.player, cash, "Race")
	return cash
end

-- k = where along the last sample segment the finish plane was crossed (Referee.crossFrac): the time is cut there, not
-- at the 15 Hz sample (fair to the millisecond, not to ~67 ms).
local function finishRacer(ctx: any, race: any, r: any, now: number, k: number?)
	r.done = true
	local from = if type(r.sampleAt) == "number" and r.sampleAt <= now then r.sampleAt else now
	r.finishTime = math.max(0, from + math.clamp(k or 1, 0, 1) * (now - from) - race.startAt)
	race.finishers += 1
	local pos = race.finishers
	r.pos = pos
	r.cash = pay(ctx, race, r, pos, now)
	-- the map's best times (every race kind counts; Board.submit checks the time against Board.MaxAvgSpeed)
	local okB, b = pcall(Board.submit, ctx, r.player, race.trackId, r.finishTime, race.length)
	b = if okB and type(b) == "table" then b else { best = false, record = false }
	r.best = b.best == true
	ctx.attr(r.player, "RaceState", "Finished")
	ctx.attr(r.player, "RacePos", pos)
	ctx.fire(r.player, "finish", { pos = pos, time = r.finishTime, cash = r.cash, ms = b.ms, best = b.best == true, prev = b.prev, rank = b.rank, record = b.record == true })
	if not race.windowEnd then
		race.windowEnd = now + RaceConfig.FinishWindow
	end
end

local function results(ctx: any, race: any, now: number)
	race.state = "Results"
	race.returnAt = now + RaceConfig.ReturnDelay
	for _, r in race.list do
		if not r.finishTime then
			r.dnf = true
			r.done = true
			if not r.left then
				ctx.attr(r.player, "RaceState", "Finished")
			end
		end
	end
	local rows = {}
	for _, r in Referee.rank(race.res, race.list) do
		table.insert(rows, { userId = r.userId, name = r.name, pos = r.pos, time = r.finishTime, dnf = r.dnf == true, cash = r.cash or 0, best = r.best == true })
	end
	race.rows = rows
	for _, r in active(race) do
		ctx.fire(r.player, "results", { id = race.id, track = race.trackId, rows = rows })
	end
end

local function backHome(ctx: any, race: any)
	for _, r in active(race) do
		r.left = true
		ctx.raceOf[r.player] = nil
		Rig.restore(ctx, race, r, true)
	end
	cleanup(ctx, race)
end

-- Back to the last checkpoint. why: "catch" | "fall" | "off" | "water" | "bounds" | "destroyed" | "death" | "skip" | "stuck"
-- (automatic; "skip" = a checkpoint missed, Referee.advance; "stuck" = RaceConfig.Stuck) or "ask" | "reset" | "road" (asked:
-- Respawn.Cooldown). Works while racing
-- and in the results (a finished racer who drops off a sky road fades back to the finish gate's respawn). Returns true when
-- it goes (or is already going).
function Flow.respawn(ctx: any, race: any, r: any, why: string): boolean
	if r.left or r.placing then
		return r.placing == true
	end
	local now = ctx.now()
	local asked = why == "ask" or why == "reset" or why == "road"
	local R = RaceConfig.Respawn
	if race.state == "Results" and race.returnAt and now + math.max(R.FadeOut, R.CatchDelay) + 1 > race.returnAt then
		return false -- everyone goes home within the second: a placement now could land after the trip home
	end
	if asked then
		if now < r.askAt + R.Cooldown then
			return false
		end
		r.askAt = now
	elseif why ~= "death" and why ~= "destroyed" and why ~= "skip" then -- a missed checkpoint always goes back
		if now < r.autoAt + R.AutoGap then
			return false
		end
	end
	r.autoAt = now
	local ground = Referee.respawnPoint(race.res, r)
	r.placing = true
	r.offSince, r.routeIdx, r.joined = nil, nil, nil -- the route search starts over from the respawn point
	-- the racer's screen fades to black first (2026-11-06, user: "have the players screen fade black and fade back to
	-- correct position"): "fade" now, the car moves once it's black, "respawn" lets the client fade back in
	ctx.fire(r.player, "fade", { reason = why, out = R.FadeOut })
	task.spawn(function()
		task.wait(if why == "catch" then math.max(R.CatchDelay, R.FadeOut) else R.FadeOut)
		r.placing = false
		if r.left or (race.state ~= "Racing" and race.state ~= "Results") then
			ctx.fire(r.player, "respawn", { reason = why, cancelled = true }) -- the race moved on: just fade back
			return
		end
		Rig.place(ctx, race, r, ground, false)
		-- the next referee sample only records where the car is: the jump from the old spot (and any late position the
		-- client still sends from there) never counts a gate or a skip, however short it is
		r.sample, r.sampleAt = nil, nil
		r.stillPos, r.stillAt = nil, nil -- the stuck clock starts over where the car was put
		ctx.fire(r.player, "respawn", { reason = why })
	end)
	return true
end

-- Every racer's sample (Racing; also in Results, where only the falls / killY / catch / seat checks run: everyone is done).
local function referee(ctx: any, race: any, now: number)
	local VS, CS = ctx.svc("VehicleService"), ctx.svc("CharacterService")
	local res = race.res
	local kit = ctx.kit()
	local racing = race.state == "Racing"
	for _, r in active(race) do
		local p = r.player
		local car = VS and VS:getCar(p)
		local ch = car and car.PrimaryPart
		if not ch or r.placing then
			continue
		end
		local pos = ch.Position
		local skipped = false
		if not r.done and r.sample and racing then
			for _, e in Referee.advance(res, r, r.sample, pos, kit) do
				if e.kind == "cp" then
					ctx.fire(p, "cp", { index = e.index, lap = e.lap, time = now - race.startAt })
				elseif e.kind == "finish" then
					finishRacer(ctx, race, r, now, e.k)
				elseif e.kind == "skip" then
					skipped = true -- missed the checkpoint due: back to the last one passed
				end
			end
			ctx.attr(p, "RaceNext", r.next)
			ctx.attr(p, "RaceLap", r.lap)
		end
		r.sample, r.sampleAt = pos, now
		local nextCp = res.cps[r.next]
		r.dist = if nextCp then (pos - nextCp.cf.Position).Magnitude else 0
		-- catch pads and killY (finished racers too: nobody drops into the city during the finish window)
		local fell = race.killY ~= nil and pos.Y < race.killY
		local caught = not fell and type(res.catch) == "table" and #res.catch > 0 and Referee.inCatch(res, pos, kit)
		-- off the route: still racing = fell off the road, or drove / flew away from it (RaceConfig.OffRoute); finished
		-- (or DNF in the results) = only a drop off a sky road (Referee.fellOff: the catch pads under sky tracks are gone)
		local off: string? = nil
		if not (fell or caught) and race.route then
			if not r.done then
				off = Referee.offPath(race.route, r, pos, now)
			elseif Referee.fellOff(race.route, r, pos) then
				off = "fall"
			end
		end
		-- stuck (2026-11-06, user: "i just got stuck in the map on one of the courses fix that"): still racing, a few seconds
		-- past GO, nothing else sending it back, and the car hasn't got anywhere for RaceConfig.Stuck.Time s: back to the last
		-- checkpoint, unless it is already sitting about there (the grid before anything is passed, or just put back)
		local stuck = false
		local S = RaceConfig.Stuck
		if racing and not r.done and not (skipped or fell or caught or off) and type(S) == "table" and now >= (race.startAt or now) + S.Grace then
			if Referee.stuck(r, pos, now) then
				r.stillPos, r.stillAt = pos, now -- the clock starts over either way
				stuck = (Referee.respawnPoint(res, r).Position - pos).Magnitude > S.Near
			end
		end
		if skipped then
			Flow.respawn(ctx, race, r, "skip")
		elseif fell or caught or off then
			Flow.respawn(ctx, race, r, if caught then "catch" elseif fell then "fall" else off :: string)
		elseif stuck then
			Flow.respawn(ctx, race, r, "stuck")
		elseif CS and now >= r.seatAt then
			-- alive but out of the car (a seat that let go): back in
			r.seatAt = now + RaceConfig.Referee.SeatCheck
			if CS:root(p) and not CS:rideOf(p) and car then
				pcall(CS.seat, CS, p, car, "DriverSeat")
			end
		end
	end
	if racing then
		for _, r in Referee.rank(res, race.list) do
			if not r.left and not r.finishTime then
				ctx.attr(r.player, "RacePos", r.pos)
			end
		end
	end
end

function Flow.tick(ctx: any, race: any, now: number)
	local st = race.state
	if st == "Count" then
		if race.buildFailed or (not race.built and now >= race.T + 15) then
			Flow.cancel(ctx, race)
		elseif now >= race.T and race.built then
			grid(ctx, race, now)
		end
	elseif st == "Grid" then
		if now >= race.goAt then
			go(ctx, race)
		end
	elseif st == "Racing" then
		if now >= (race.refAt or 0) then
			race.refAt = now + 1 / RaceConfig.Referee.Hz - 1e-3
			referee(ctx, race, now)
		end
		local left = 0
		for _, r in race.list do
			if not r.left and not r.done then
				left += 1
			end
		end
		if left == 0 or now >= race.deadline or (race.windowEnd and now >= race.windowEnd) then
			results(ctx, race, now)
		end
	elseif st == "Results" then
		if now >= race.returnAt then
			backHome(ctx, race)
		elseif now >= (race.refAt or 0) then
			race.refAt = now + 1 / RaceConfig.Referee.Hz - 1e-3
			referee(ctx, race, now) -- a finished racer who drops off a sky road meanwhile still fades back
		end
	end
end

-- A racer leaves (RaceLeave: back to the city now; removing = they left the game, nothing to move). DNF.
function Flow.leave(ctx: any, p: Player, removing: boolean)
	local race = ctx.raceOf[p]
	local r = race and race.racers[p]
	if not r then
		return
	end
	ctx.raceOf[p] = nil
	r.left = true
	if not r.finishTime then
		r.dnf = true
		r.done = true
	end
	if not removing then
		Rig.restore(ctx, race, r, race.state ~= "Count")
	end
	if #active(race) == 0 then
		if race.state == "Racing" then
			results(ctx, race, ctx.now())
		end
		cleanup(ctx, race)
	end
end

-- VehicleService / CharacterService hooks (RaceService:onCarEvent / onCharacter). true = the race handled it.
function Flow.carEvent(ctx: any, p: Player, why: string): boolean
	local race = ctx.raceOf[p]
	local r = race and race.racers[p]
	if not r or race.state == "Count" then
		return false
	end
	if race.state == "Grid" then
		return true -- held on the grid
	end
	if why == "bounds" then
		local VS = ctx.svc("VehicleService")
		local car = VS and VS:getCar(p)
		local ch = car and car.PrimaryPart
		if ch and Referee.inBounds(ch.Position, race.res.bounds, RaceConfig.Referee.BoundsMargin) then
			return true -- high over the city on a sky track: that's the track
		end
	end
	Flow.respawn(ctx, race, r, why)
	return true
end

return Flow
