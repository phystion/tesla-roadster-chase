--!strict
-- Lib/Activity/Bowl (contract G2; REAL PINS 2026-11-28, contract B3): ICE LANES' judge. Judges shape: see Lib/Activity/Trial.
-- The pins are the SERVER's (Lib/Activity/BowlPins, reached through ctx.pins: real parts everyone sees and any car knocks
-- about); this judge counts them itself, nothing a client says is asked or trusted:
--   start   forward through a lane's start line (its box) AND that lane claimed (ctx.pins.claim: its pins stood again; a
--           lane another run holds is no start: nothing happens, the other lane still works): roll 1 rolling on it
--   deck    the car reaches that lane's pin deck within MinRoll .. 15 s of the start line (else that roll scores 0)
--   count   Settle s after the deck the pins down on that lane are counted (ctx.pins.count) and scored; the lane is
--           released. Then the next roll starts at a start line (either lane, claimed as above); after Rolls rolls the
--           game is over (pins in all); idle 90 s between rolls: over with what was scored (none = nothing)
-- Without ctx.pins (the pins could not be made) no game starts.
local Bowl = {}

function Bowl.start(ctx: any, player: Player, row: any, s: any): any?
	local Pins = ctx.pins
	if not s.prev or not Pins then
		return nil
	end
	for k, lane in row.lanes do
		if ctx.Rules.crossed(lane.start.box, lane.start.size, s.prev, s.pos, 2) then
			local run = { row = row, t0 = s.t, roll = 1, lane = k, phase = "rolling", startT = s.t, deckT = nil, scores = {}, idleT = s.t, player = player }
			if Pins.claim(row, k, run) then
				return run
			end
		end
	end
	return nil
end

local function over(run: any): any
	local total, strikes = 0, 0
	for _, n in run.scores do
		total += n
		if n >= 10 then
			strikes += 1
		end
	end
	return { ok = #run.scores > 0, pins = total, strikes = strikes, rolls = #run.scores, why = if #run.scores > 0 then nil else "none" }
end

local function scored(ctx: any, run: any, n: number, s: any): any?
	table.insert(run.scores, n)
	ctx.event(run, "pins", { roll = run.roll, down = n, scores = table.clone(run.scores) })
	if run.roll >= (run.row.rolls or ctx.K.bowl.Rolls) then
		return over(run)
	end
	run.roll += 1
	run.phase = "ready"
	run.idleT = s.t
	return nil
end

local function release(ctx: any, run: any)
	if ctx.pins then
		ctx.pins.release(run)
	end
end

function Bowl.sample(ctx: any, run: any, s: any): any?
	local Rules, K = ctx.Rules, ctx.K.bowl
	if run.phase == "ready" then
		if s.prev and ctx.pins then
			for k, lane in run.row.lanes do
				if Rules.crossed(lane.start.box, lane.start.size, s.prev, s.pos, 2) and ctx.pins.claim(run.row, k, run) then
					run.phase, run.lane, run.startT, run.deckT = "rolling", k, s.t, nil
					ctx.event(run, "roll", { roll = run.roll, lane = k })
					return nil
				end
			end
		end
		if s.t - run.idleT > 90 then
			return over(run)
		end
	elseif run.phase == "rolling" then
		local lane = run.row.lanes[run.lane]
		if Rules.inBox(lane.deck.box, lane.deck.size, s.pos) then
			if s.t - run.startT < K.MinRoll then
				release(ctx, run)
				return { ok = false, why = "quick" }
			end
			run.phase, run.deckT = "deck", s.t
			ctx.event(run, "deck", { roll = run.roll })
		elseif s.t - run.startT > 15 then
			release(ctx, run)
			return scored(ctx, run, 0, s)
		end
	elseif run.phase == "deck" then
		if s.t - run.deckT >= K.Settle then
			local n = if ctx.pins then ctx.pins.count(run.row, run.lane) else 0
			release(ctx, run)
			return scored(ctx, run, math.clamp(math.floor(n), 0, #run.row.lanes[run.lane].pins), s)
		end
	end
	return nil
end

return Bowl
