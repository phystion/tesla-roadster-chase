--!nocheck
-- tools/s1_mission_check.luau (contract S1, phase 2, point 5: "the pay path stays the quest's, server-side"): THE REAL
-- STAGED Services/MissionService (92 KB, with its real Shared/Missions/Config, Rules, ChaseRules and the staged
-- Shared/BankHeist) in the stand-in world, with stand-ins for the two services it asks (DataService: a profile and
-- addCash; ChaseService: a chase that starts when asked and stays on). A shop's getaway is started the way
-- BankHeistService starts it (startDirect(player, mission, pay)) and DRIVEN TO ITS CLEAR by MissionService:tick on the
-- fake clock (120 s of being chased and moving): what DataService:addCash is handed is the pay of the count, once.
-- And beside it TODAY'S src MissionService through the same script: a bank's getaway pays the same in both; a store's
-- with no pay handed in pays the same in both.
-- (A world a getaway: the service looks at every player it has seen at every tick; kept apart, each run is alone.)
--   lune run tools/s1_mission_check.luau
local H = require("./s1_host")
local T = H.tally()
local V3 = H.Vector3
local WARNS = {}

local function world(stage: boolean)
	local W = H.world({ stage = stage, realMission = true, warn = function(...) table.insert(WARNS, tostring((...))) end })
	local profiles, cash = {}, {}
	W.cash = cash
	W.serviceMods.DataService = {
		get = function(_, player)
			profiles[player] = profiles[player] or { missions = { done = {}, last = {}, best = {} } }
			return profiles[player]
		end,
		addCash = function(_, player, amount, why)
			table.insert(cash, { player = player, amount = amount, why = why })
		end,
		push = function() end,
	}
	local heat = {}
	W.serviceMods.ChaseService = {
		heatOf = function(_, player) return heat[player] or 0 end,
		startChase = function(_, player) heat[player] = 1 return true end,
		isChased = function(_, player) return (heat[player] or 0) > 0 end,
		setMode = function(_, player, mode) if mode == "None" then heat[player] = 0 end end,
		difficultyOf = function() return nil end,
	}
	W.MSvc = W:service("MissionService")
	return W
end

-- one getaway driven to its end in a world of its own: returns what was paid (the addCash rows), the "complete"
-- message, the attributes seen, and the world and the player (for what a caller tries next)
local function getaway(stage, mission, pay, withPay)
	local W = world(stage)
	local player = W:player("robber", 1000)
	local ok, why
	if withPay then
		ok, why = W.MSvc.startDirect(player, mission, pay)
	else
		ok, why = W.MSvc.startDirect(player, mission)
	end
	local seen = { started = ok, why = why, payAttr = player:GetAttribute("MissionPay"), id = player:GetAttribute("MissionId"), W = W, player = player }
	if not ok then
		return seen
	end
	local x = 0
	for i = 1, 4000 do -- (a store's 120 s and a bank's 300 s of escape, at 10 ticks a second)
		x += 3 -- (30 studs/s: moving)
		player:at(V3.new(x, 3, 0))
		W:advance(0.1)
		W.MSvc:tick()
		if player:GetAttribute("MissionId") == nil then
			seen.ticks = i
			break
		end
	end
	seen.paid = {}
	for _, c in W.cash do
		table.insert(seen.paid, c.amount)
	end
	for i = #W.Net.fired, 1, -1 do
		local f = W.Net.fired[i]
		if f[1] == player and f[2] == "Mission" and f[3] == "complete" then
			seen.complete = f[4]
			break
		end
	end
	seen.payAfter = player:GetAttribute("MissionPay")
	return seen
end

local BH = H.world({ stage = true }):shared("BankHeist")

-- every count of every shop: carried out -> paid
local runs = 0
for _, place in BH.Places do
	if place.shop then
		for k = 1, place.N do
			runs += 1
			local want = BH.pay(place, k)
			local s = getaway(true, place.mission, want, true)
			T.ok(s.started == true and s.id == place.mission and s.payAttr == want, string.format("%s, %d of %d: the getaway starts with its own pay $%d on the player (MissionPay)", place.id, k, place.N, want))
			T.ok(s.paid and #s.paid == 1 and s.paid[1] == want, string.format("%s, %d of %d: the clear pays $%d, once (%s)", place.id, k, place.N, want, if s.paid then table.concat(s.paid, ",") else "never cleared"))
			T.ok(s.complete and s.complete.reward == want and s.complete.id == place.mission, place.id .. ": the MISSION COMPLETE message carries that pay")
			T.ok(s.payAfter == nil, place.id .. ": MissionPay is cleared with the quest")
			if k == place.N then
				T.ok(want == 7500, place.id .. ": all " .. place.N .. " = $7,500")
				-- the wait: the same store again at once is refused by the quest's own clock
				local ok2, why2 = s.W.MSvc.startDirect(s.player, place.mission, 7500)
				T.ok(ok2 == false and why2 == "cooldown", place.id .. ": again at once: refused, the store's 10 minutes (" .. tostring(why2) .. ")")
				local left = s.W.MSvc.cooldownLeft(s.player, place.mission)
				T.ok(type(left) == "number" and left > 590 and left <= 600, place.id .. ": cooldownLeft says 600 s (" .. tostring(left) .. ")")
			end
		end
	end
end
T.ok(runs == 68, "68 getaways driven to their clear (" .. runs .. ")")

-- a pay that is no amount is not taken: the quest's own reward
do
	local place = BH.place("coral1")
	for _, bad in { 0 / 0, -5, math.huge, "7500" } do
		local s = getaway(true, place.mission, bad, true)
		T.ok(s.started and s.payAttr == nil and s.paid and s.paid[1] == 5000, "a pay of " .. tostring(bad) .. " is not taken: the quest's own $5,000")
	end
	local s = getaway(true, place.mission, 1234.9, true)
	T.ok(s.paid and s.paid[1] == 1234, "a pay with a fraction is floored to whole dollars")
end

-- the same script through today's src and the staged service: a bank, and a store with no pay handed in
for _, case in { { "bankjob", 25000 }, { "bankjob_neon", 25000 }, { "bankjob_summit2", 5000 } } do
	local a = getaway(false, case[1], nil, false)
	local b = getaway(true, case[1], nil, false)
	T.ok(a.started and b.started and a.paid and b.paid and #a.paid == 1 and #b.paid == 1 and a.paid[1] == case[2] and b.paid[1] == case[2], string.format("%s with no pay handed in: $%d in today's service and in the staged one", case[1], case[2]))
	T.ok(a.ticks == b.ticks and a.payAttr == nil and b.payAttr == nil, case[1] .. ": the same number of ticks to the clear, no MissionPay")
	T.ok(a.complete and b.complete and a.complete.reward == b.complete.reward and a.complete.first == b.complete.first and a.complete.seconds == b.complete.seconds, case[1] .. ": the same MISSION COMPLETE message")
end
T.ok(#WARNS == 0, "no warning (" .. tostring(WARNS[1]) .. ")")

local fails = T.done("s1_mission_check")
if fails > 0 then
	error("s1_mission_check failed")
end
