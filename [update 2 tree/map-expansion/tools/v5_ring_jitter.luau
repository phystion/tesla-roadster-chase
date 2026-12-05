--!nocheck
-- tools/v5_ring_jitter.luau (2026-11-28, RING JITTER; user: "some of the rings dont register when skydiving"): how often the
-- server's judge drops a ring when the diver's positions reach it in packets, with the rule before (a ring counts only in a
-- step that is plausible read alone) and the rule now (Services/SkydiveService judge: + the step before it; + a ring's boost
-- room for the count). The real Shared/Skydive.plausibleStep and Shared/SkydiveConfig from the project's src.
--   lune run tools/v5_ring_jitter.luau
local H = require("./v2_host")
local K, S = H.shared(H.SRC)
local V3 = H.Vector3.new
math.randomseed(20261128)

local function old(prev, pos, dt, t, st, boostAge)
	return (S.plausibleStep(prev, pos, dt, t, 0, 0, boostAge, t))
end
local function new(prev, pos, dt, t, st, boostAge, p2, dt2)
	local ok = S.plausibleStep(prev, pos, dt, t, 0, 0, boostAge, t)
	if not ok and p2 then
		ok = S.plausibleStep(p2, pos, dt2, t, 0, 0, boostAge, t)
	end
	if not ok then
		ok = S.plausibleStep(prev, pos, dt, t, 0, 0, 0, t)
		if not ok and p2 then
			ok = S.plausibleStep(p2, pos, dt2, t, 0, 0, 0, t)
		end
	end
	return ok
end

-- one pass: the body flies at `flat` sideways and `sink` down; at tRing its own client adds `boost` to the flat speed (the ring's
-- boost, before the server has counted the ring). Packets every 1 / pps s; the server reads the newest packet every 0.1 s (+ jit).
local function pass(flat, sink, boost, pps, rule)
	local tRing = 5 + math.random() * 0.1
	local function at(t)
		local x = flat * t + (if t > tRing then boost * (t - tRing) else 0)
		return V3(x, -sink * t, 0)
	end
	local phase = math.random() / pps
	local function seen(t) -- the newest packet the server has at t (each packet up to 30 ms late)
		local late = math.random() * 0.03
		local k = math.floor((t - late - phase) * pps)
		return at(phase + k / pps)
	end
	local t = 4.5 + math.random() * 0.1
	local prev, prevT, p2, p2T = seen(t), t, nil, nil
	local counted, crossedStep = false, false
	while t < 5.6 do
		t += 0.1 + (math.random() - 0.5) * 0.02
		local pos = seen(t)
		local xr = at(tRing).X
		if prev.X <= xr and pos.X > xr then
			crossedStep = true
			counted = rule(prev, pos, t - prevT, t, nil, nil, p2, p2T and t - p2T)
		end
		p2, p2T = prev, prevT
		prev, prevT = pos, t
	end
	return crossedStep, counted
end

local N = 4000
print(("flat cap with no ring counted: %.0f studs/s; with one: %.0f"):format(S.speedCap(10, 0, nil), S.speedCap(10, 0, 0)))
for _, row in {
	{ "half track, level sink, 20 packets/s", 75, 110, 45, 20 },
	{ "full track, level sink, 20 packets/s", 150, 110, 45, 20 },
	{ "full track, full dive, 20 packets/s", 150, 176, 45, 20 },
	{ "full track, full dive, 30 packets/s", 150, 176, 45, 30 },
	{ "full track, full dive, 60 packets/s", 150, 176, 45, 60 },
	{ "full track, slalom ring (boost x0.3), 20 packets/s", 150, 110, 13.5, 20 },
} do
	local dOld, dNew, n = 0, 0, 0
	for _ = 1, N do
		local c1, k1 = pass(row[2], row[3], row[4], row[5], old)
		if c1 then
			n += 1
			if not k1 then dOld += 1 end
		end
	end
	local n2 = 0
	for _ = 1, N do
		local c2, k2 = pass(row[2], row[3], row[4], row[5], new)
		if c2 then
			n2 += 1
			if not k2 then dNew += 1 end
		end
	end
	print(("%-52s  rings dropped: before %5.1f %%   now %5.1f %%"):format(row[1], 100 * dOld / math.max(1, n), 100 * dNew / math.max(1, n2)))
end
-- a teleport through a ring is still refused: 600 studs in one step, and in the step after a normal one
local a, b = V3(0, 0, 0), V3(600, -11, 0)
print("teleport 600 studs in one 0.1 s step: before", old(a, b, 0.1, 10), " now", new(a, b, 0.1, 10, nil, nil, V3(-15, 11, 0), 0.2))
print("a steady 2 x speed (300 flat) over two steps: now", new(V3(30, -11, 0), V3(60, -22, 0), 0.1, 10, nil, nil, V3(0, 0, 0), 0.2))
