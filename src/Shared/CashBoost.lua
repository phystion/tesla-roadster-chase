--!strict
-- CashBoost: the multiplier on cash EARNED in play, worked out in this one place (2026-11-07, the codes agent; user: reward code
-- ROADSTERADMIN1 "5 Minutes of x2 Cash"). Every payout that used the cash passes' multiplier reads CashBoost.multi: ChaseService
-- (driving income, the chase pot, stunts / rings, takedowns) and Lib/RaceFlow (race pay). Quests, daily / career rewards, codes,
-- crate refunds and Robux cash are never multiplied (as before). Three parts, each written by its own owner and never by another:
--   passes  player attribute CashMulti (ShopService.applyPerks, from the perk passes: 2x Cash x2, VIP x1.5; nil = x1)
--   timed   player attributes CashBoostMulti (its x) + CashBoostUntil (workspace:GetServerTimeNow() when it ends), written by
--           CashBoostService from profile.cashBoost (a reward code's timed boost, or the Robux product Boost_2x30 since
--           2026-11-21: the same grant; it counts play time: see there)
--   event   Admin Abuse's $ multiplier (AdminAbuse/State: attributes on ReplicatedStorage.AdminAbuseState, every server)
-- They multiply: the 2x Cash pass with a code's x2 = x4 while it runs, as Admin Abuse's x2 already did with the passes.
-- Client and server read the same attributes; the HUD's chip beside the cash bar shows the timed part (UI/CashChips).
local CashBoost = {}

CashBoost.MaxPart = 10 -- each part is held to 1 .. this (a junk attribute can't pay more)
-- A saved boost never holds more than this many seconds of play (CashBoostService clips to it). The Robux product
-- Boost_2x30 (2026-11-21) is only prompted while its whole time still fits (CashBoost.fits), so a purchase is never cut.
CashBoost.MaxSeconds = 24 * 3600

local function part(v: any): number
	return if type(v) == "number" and v == v and v >= 1 then math.min(v, CashBoost.MaxPart) else 1
end

-- The clock the timed part runs on (the server's, the same on every client).
function CashBoost.now(): number
	return workspace:GetServerTimeNow()
end

-- x the perk passes (1 without).
function CashBoost.passes(player: Player): number
	return part(player:GetAttribute("CashMulti"))
end

-- x the player's own timed boost now, and the seconds it has left (1, 0 when none runs).
function CashBoost.timed(player: Player, at: number?): (number, number)
	local m, untilT = player:GetAttribute("CashBoostMulti"), player:GetAttribute("CashBoostUntil")
	if type(m) ~= "number" or type(untilT) ~= "number" or not (m > 1) then
		return 1, 0
	end
	local left = untilT - (at or CashBoost.now())
	if not (left > 0) then
		return 1, 0
	end
	return part(m), left
end

-- Would `seconds` more of a timed boost fit whole under MaxSeconds (what is left now + seconds)? The client asks before
-- prompting the Robux boost (no prompt, a notice, when it wouldn't); ShopService asks again before granting a receipt.
function CashBoost.fits(player: Player, seconds: number, at: number?): boolean
	if type(seconds) ~= "number" or seconds ~= seconds then
		return false
	end
	local _, left = CashBoost.timed(player, at)
	return left + math.floor(seconds) <= CashBoost.MaxSeconds
end

-- x Admin Abuse's $ multiplier (1 where its module isn't there; looked for again at most every 5 s until found).
local eventState: any = nil
local lookedAt = -math.huge
function CashBoost.event(): number
	if eventState == nil and os.clock() - lookedAt >= 5 then
		lookedAt = os.clock()
		local ok, m = pcall(function(): any
			local aa = script.Parent:FindFirstChild("AdminAbuse")
			local st = aa and aa:FindFirstChild("State")
			return if st then require(st :: ModuleScript) else nil
		end)
		if ok and type(m) == "table" and type(m.cashMulti) == "function" then
			eventState = m
		end
	end
	if not eventState then
		return 1
	end
	local ok, m = pcall(eventState.cashMulti)
	return if ok then part(m) else 1
end

-- The whole multiplier on cash earned in play right now: passes x timed x event.
function CashBoost.multi(player: Player): number
	local timed = CashBoost.timed(player)
	return CashBoost.passes(player) * timed * CashBoost.event()
end

return CashBoost
