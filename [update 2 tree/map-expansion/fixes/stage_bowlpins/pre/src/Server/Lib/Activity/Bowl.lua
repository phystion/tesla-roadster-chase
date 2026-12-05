--!strict
-- Lib/Activity/Bowl (contract G2): ICE LANES' judge. Judges shape: see Lib/Activity/Trial. The pins are each player's own:
-- their client simulates them (Shared/ActivityKinds/Bowl) and reports how many went down; the server checks the roll:
--   start   forward through a lane's start line (its box): roll 1 rolling on that lane
--   deck    the car reaches that lane's pin deck within MinRoll .. 15 s of the start line (else that roll scores 0)
--   pins    { roll, down, t }: this roll, after the deck by Settle (less 0.6 for the lag), 0 .. 10 pins; none reported
--           within Settle + 4 s of the deck = 0. Then the next roll starts at a start line (either lane); after Rolls rolls
--           the game is over (pins in all); idle 90 s between rolls: over with what was scored (none = nothing)
local Bowl = {}

function Bowl.start(ctx: any, _player: Player, row: any, s: any): any?
	if not s.prev then
		return nil
	end
	for k, lane in row.lanes do
		if ctx.Rules.crossed(lane.start.box, lane.start.size, s.prev, s.pos, 2) then
			return { row = row, t0 = s.t, roll = 1, lane = k, phase = "rolling", startT = s.t, deckT = nil, scores = {}, idleT = s.t }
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

function Bowl.sample(ctx: any, run: any, s: any): any?
	local Rules, K = ctx.Rules, ctx.K.bowl
	if run.phase == "ready" then
		if s.prev then
			for k, lane in run.row.lanes do
				if Rules.crossed(lane.start.box, lane.start.size, s.prev, s.pos, 2) then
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
				return { ok = false, why = "quick" }
			end
			run.phase, run.deckT = "deck", s.t
			ctx.event(run, "deck", { roll = run.roll })
		elseif s.t - run.startT > 15 then
			return scored(ctx, run, 0, s)
		end
	elseif run.phase == "deck" then
		if s.t - run.deckT > K.Settle + 4 then
			return scored(ctx, run, 0, s)
		end
	end
	return nil
end

function Bowl.report(ctx: any, run: any, what: string, data: any, s: any): any?
	if what ~= "pins" or type(data) ~= "table" or run.phase ~= "deck" or data.roll ~= run.roll then
		return nil
	end
	local n = tonumber(data.down)
	if not n or n ~= n or n < 0 or n > 10 or n % 1 ~= 0 then
		return nil
	end
	if s.t < run.deckT + ctx.K.bowl.Settle - 0.6 then
		return nil
	end
	return scored(ctx, run, n, s)
end

return Bowl
