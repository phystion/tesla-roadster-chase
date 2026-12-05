--!nocheck
-- tools/s3_check.luau (contract S3, 2026-11-24; Lune, run by tools/s3_checks.py from tools/s3_data/run/): THE STORES 4
-- MATHS on the real staged Shared/StoreGuard (and today's Shared/StoreShops):
--   * Rules: ChargeMax 39 (1.5 x Range), ChargeStop 0.5, ChargeRest 1.0, ChargeLag 0.1, ApexMove, ApexStep, PatchTop,
--     TorchRest; the old numbers as they were.
--   * chargeLine on EVERY free cell of all nine shops x 24 headings (+ the round's own places x 24): never longer than
--     ChargeMax; the line to its end crosses no block grown by Body and stays in the room less Body (sampled every 0.05);
--     its end is a place his body stands clear (a free spot); it is as long as it can be (0.05 more is blocked, but for
--     "max"); `why` says what stopped it (block: the end on a grown block's side; wall / door: on the room's line, door
--     = inside the doorway's span; max: = ChargeMax). Every kind is met.
--   * chargeAt lies on the line; chargeReach: a point beside the line at reach - 0.01 is reached, at reach + 1 (the
--     contract's "1 stud outside the grab reach") never, for Reach and ReachHigh, ahead / behind / past the stretch.
--   * rightTris3 on 20,000 triangles in space: the pieces add up to the triangle's area, each right-angled at F, each in
--     the triangle's plane, F on the longest side.
--   * torchRest: TorchRest's numbers in the frame, ahead along the heading, right of it.
--   lune run s3_check.luau
local H = require("./s1_host")
local T = H.tally()
local V3, CF = H.Vector3, H.CFrame

local W = H.world({ stage = true })
local Shops = W:shared("StoreShops")
local G = W:shared("StoreGuard")
local R = G.Rules

T.ok(R.ChargeMax == 39 and R.ChargeMax == 1.5 * R.Range and R.ChargeStop == 0.5 and R.ChargeRest == 1.0 and R.ChargeLag == 0.1, "Rules: ChargeMax 39 = 1.5 x Range, ChargeStop 0.5, ChargeRest 1.0, ChargeLag 0.1")
T.ok(R.ApexMove == 0.05 and R.ApexStep == 0.25 and R.PatchTop == 8 and R.TorchRest.right == 1.5 and R.TorchRest.up == 6.0 and R.TorchRest.fwd == 3.5, "Rules: ApexMove 0.05, ApexStep 0.25, PatchTop 8, TorchRest (1.5 right, 6.0 up, 3.5 ahead)")
T.ok(R.Run == 21 and R.Walk == 6 and R.Range == 26 and R.HalfAngle == 32 and R.Reach == 3.5 and R.ReachHigh == 9 and R.Notice == 0.6 and R.Alert == 0.5 and R.Body == 1.0, "the old numbers as they were (Run 21, Walk 6, Range 26, HalfAngle 32, Reach 3.5, ReachHigh 9, Notice 0.6, Alert 0.5, Body 1)")
T.ok(type(G.chargeLine) == "function" and type(G.chargeAt) == "function" and type(G.chargeReach) == "function" and type(G.rightTris3) == "function" and type(G.torchRest) == "function", "chargeLine, chargeAt, chargeReach, rightTris3, torchRest are there")

---------------------------------------------------------------------------------------------------------------------
-- THE LINE, everywhere
---------------------------------------------------------------------------------------------------------------------
local B = R.Body
local function blockedAt(shop, u, d, startInside)
	-- a body centre at (u, d): outside the room less Body, or strictly inside a block grown by Body (a block whose grown
	-- box the line started in is skipped: StoreGuard.chargeLine's graze rule)
	if u < -shop.U + B - 1e-6 or u > shop.U - B + 1e-6 or d < shop.d0 + B - 1e-6 or d > shop.D - B + 1e-6 then
		return true, "room"
	end
	for i, b in shop.blocks do
		if not startInside[i] and u > b.u0 - B + 1e-6 and u < b.u1 + B - 1e-6 and d > b.d0 - B + 1e-6 and d < b.d1 + B - 1e-6 then
			return true, "block"
		end
	end
	return false, nil
end
local kinds = { block = 0, wall = 0, door = 0, max = 0 }
local lines, badLong, badCross, badEnd, badMax, badWhy, grazes, zero, corners = 0, 0, 0, 0, 0, 0, 0, 0, 0
local notes = {}
local function note(s)
	if #notes < 6 then table.insert(notes, s) end
end
local function testLine(shop, key, u, d, h)
	local len, why = G.chargeLine(shop, u, d, h)
	lines += 1
	kinds[why] = (kinds[why] or 0) + 1
	if len > R.ChargeMax + 1e-9 or len < 0 then
		badLong += 1
		note(string.format("%s (%.2f, %.2f) h %.1f: length %.3f", key, u, d, h, len))
	end
	local inside = {}
	for i, b in shop.blocks do
		if u > b.u0 - B + 1e-6 and u < b.u1 + B - 1e-6 and d > b.d0 - B + 1e-6 and d < b.d1 + B - 1e-6 then
			inside[i] = true
			grazes += 1
		end
	end
	if len == 0 then
		zero += 1
		return
	end
	-- the way to the end: clear
	local s = 0
	while s < len - 1e-9 do
		local pu, pd = G.chargeAt(u, d, h, s)
		if blockedAt(shop, pu, pd, inside) then
			badCross += 1
			note(string.format("%s (%.2f, %.2f) h %.1f: blocked at %.2f of %.2f (%s)", key, u, d, h, s, len, why))
			return
		end
		s += 0.05
	end
	local eu, ed = G.chargeAt(u, d, h, len)
	if blockedAt(shop, eu, ed, inside) then
		badEnd += 1
		note(string.format("%s (%.2f, %.2f) h %.1f: the end (%.2f, %.2f) is not clear (%s)", key, u, d, h, eu, ed, why))
	end
	-- as long as it can be: 0.001 more is blocked (unless the length is ChargeMax; a line may only clip a grown box's
	-- corner, so a longer step could come out of it again)
	if why ~= "max" then
		local xu, xd = G.chargeAt(u, d, h, len + 0.001)
		if not blockedAt(shop, xu, xd, inside) then
			-- (a line that only clips a grown box's corner, inside it for less than 0.001: blocked 1e-5 past the end)
			local yu, yd = G.chargeAt(u, d, h, len + 1e-5)
			if why == "block" and blockedAt(shop, yu, yd, inside) then
				corners += 1
			else
				badMax += 1
				note(string.format("%s (%.2f, %.2f) h %.1f: 0.001 past the end (%s, %.2f) is still clear", key, u, d, h, why, len))
			end
		end
	end
	-- why
	local okWhy
	if why == "max" then
		okWhy = math.abs(len - R.ChargeMax) < 1e-9
	elseif why == "wall" then
		okWhy = math.abs(eu - (shop.U - B)) < 1e-6 or math.abs(eu + (shop.U - B)) < 1e-6 or math.abs(ed - (shop.D - B)) < 1e-6
			or (math.abs(ed - (shop.d0 + B)) < 1e-6 and not (eu > shop.door.u0 and eu < shop.door.u1))
	elseif why == "door" then
		okWhy = math.abs(ed - (shop.d0 + B)) < 1e-6 and eu > shop.door.u0 and eu < shop.door.u1
	else
		okWhy = false
		for i, b in shop.blocks do
			if not inside[i] and eu >= b.u0 - B - 1e-6 and eu <= b.u1 + B + 1e-6 and ed >= b.d0 - B - 1e-6 and ed <= b.d1 + B + 1e-6 then
				okWhy = true
			end
		end
	end
	if not okWhy then
		badWhy += 1
		note(string.format("%s (%.2f, %.2f) h %.1f: why %s does not fit the end (%.2f, %.2f), length %.2f", key, u, d, h, why, eu, ed, len))
	end
end
for key, shop in Shops.Shops do
	local g = G.grid(shop)
	for j = 0, g.H - 1 do
		for i = 0, g.W - 1 do
			if g.free[j * g.W + i + 1] then
				for k = 0, 23 do
					testLine(shop, key, g.u0 + i + 0.5, g.d0 + j + 0.5, k * 15 + 0.3 * (i % 3))
				end
			end
		end
	end
	-- and from the places of his round (a quarter second apart), every 15 degrees
	local P = G.patrol(shop)
	local t = 0
	while t < P.period do
		local gu, gd = G.pose0(shop, t)
		for k = 0, 23 do
			testLine(shop, key, gu, gd, k * 15 + 7.5)
		end
		t += 0.25
	end
end
print(string.format("  chargeLine: %d lines (every free cell x 24 headings, his round's places x 24); ends: block %d, wall %d, door %d, max %d; %d start inside a grown block (grazing), %d of no length (he stands against what is ahead), %d end where they clip a grown box's corner (inside it under 0.001)",
	lines, kinds.block, kinds.wall, kinds.door, kinds.max, grazes, zero, corners))
for _, s in notes do
	print("    " .. s)
end
T.ok(lines > 100000 and badLong == 0, string.format("chargeLine: %d lines, none longer than ChargeMax %d", lines, R.ChargeMax))
T.ok(badCross == 0, string.format("chargeLine: no line crosses a block (grown by Body, ANY height) or leaves the room less Body before its end (%d)", badCross))
T.ok(badEnd == 0, string.format("chargeLine: every end is a place his body stands clear (%d not)", badEnd))
T.ok(badMax == 0, string.format("chargeLine: every line but a ChargeMax one is as long as it can be: 0.001 more is blocked (%d not)", badMax))
T.ok(badWhy == 0, string.format("chargeLine: `why` fits the end every time (%d not)", badWhy))
T.ok(kinds.block > 0 and kinds.wall > 0 and kinds.door > 0 and kinds.max > 0, "chargeLine: every kind of end is met (block, wall, door, max)")
-- a hand-made case: a block straight ahead, then nothing, then the wall: the end is the block's grown face exactly
do
	local shop = { U = 20, d0 = 4, D = 40, door = { u0 = -2, u1 = 2 }, blocks = { { u0 = 5, u1 = 7, d0 = 10, d1 = 30, h = 3.7 } } }
	local L1, w1 = G.chargeLine(shop, -10, 20, 0)
	local L2, w2 = G.chargeLine(shop, -10, 35, 0)
	local L3, w3 = G.chargeLine(shop, -15, 6, 0.0)
	local L4, w4 = G.chargeLine(shop, 0, 30, -90)
	local L5, w5 = G.chargeLine(shop, -10, 6, -90)
	T.ok(math.abs(L1 - 14) < 1e-9 and w1 == "block", string.format("hand case: a LOW counter (3.7) straight ahead 15 away stops him at its grown face: 14 (%.3f, %s)", L1, w1))
	T.ok(math.abs(L2 - 29) < 1e-9 and w2 == "wall", string.format("hand case: past the block to the side wall: 29 (%.3f, %s)", L2, w2))
	T.ok(math.abs(L3 - 34) < 1e-9 and w3 == "wall", string.format("hand case: under the block's end to the wall: 34 (%.3f, %s)", L3, w3))
	T.ok(math.abs(L4 - 25) < 1e-9 and w4 == "door", string.format("hand case: out toward the doorway: stops at the floor's edge less Body: 25 (%.3f, %s)", L4, w4))
	T.ok(math.abs(L5 - 1) < 1e-9 and w5 == "wall", string.format("hand case: at the front wall beside the door: 1 (%.3f, %s)", L5, w5))
	local big = { U = 40, d0 = 4, D = 90, door = { u0 = -2, u1 = 2 }, blocks = {} }
	local L6, w6 = G.chargeLine(big, -30, 10, 45)
	T.ok(L6 == 39 and w6 == "max", string.format("hand case: open floor: ChargeMax 39 (%.3f, %s)", L6, w6))
	-- grazing: he stands 0.5 from a block's face (inside its grown box): along it, the line goes on; into it, no length
	local L7 = G.chargeLine(shop, 4.5, 20, 90)
	local L8, w8 = G.chargeLine(shop, 4.5, 20, 0)
	T.ok(L7 > 9 and L8 == 0 and w8 == "block", string.format("hand case: grazing a block's grown box: along it %.2f, into it %.2f (%s)", L7, L8, w8))
end

---------------------------------------------------------------------------------------------------------------------
-- chargeAt / chargeReach
---------------------------------------------------------------------------------------------------------------------
do
	local okOn, okReach, okFar, okOut = 0, 0, 0, 0
	local cases = 0
	for k = 0, 71 do
		local h = k * 5 + 0.1
		local u0, d0 = (k % 7) - 3, (k % 5) + 10
		local a = math.rad(h)
		local px, py = -math.sin(a), math.cos(a) -- (across the line)
		for _, reach in { R.Reach, R.ReachHigh } do
			for _, at in { 0.5, 6, 18.2, 30 } do
				cases += 1
				local cu, cd = G.chargeAt(u0, d0, h, at)
				if math.abs((cu - u0) * px + (cd - d0) * py) < 1e-9 and math.abs(math.sqrt((cu - u0) ^ 2 + (cd - d0) ^ 2) - at) < 1e-9 then okOn += 1 end
				-- beside the line at reach - 0.01: reached on a stretch that passes it; the first point at reach
				local s = G.chargeReach(u0, d0, h, 0, 39, cu + px * (reach - 0.01), cd + py * (reach - 0.01), reach)
				local half = math.sqrt(reach ^ 2 - (reach - 0.01) ^ 2)
				if s and math.abs(s - math.max(0, at - half)) < 1e-6 then okReach += 1 end
				-- 1 stud outside the reach, beside the line: never, whatever the stretch
				if G.chargeReach(u0, d0, h, 0, 39, cu + px * (reach + 1), cd + py * (reach + 1), reach) == nil
					and G.chargeReach(u0, d0, h, 0, 39, cu - px * (reach + 1), cd - py * (reach + 1), reach) == nil then okFar += 1 end
				-- on the line but past the stretch run so far / behind it: not yet / no more
				if (at <= reach + 0.5 or G.chargeReach(u0, d0, h, 0, at - reach - 0.5, cu, cd, reach) == nil)
					and (at + reach + 0.5 > 39 or G.chargeReach(u0, d0, h, at + reach + 0.5, 39, cu, cd, reach) == nil) then okOut += 1 end
			end
		end
	end
	T.ok(okOn == cases, string.format("chargeAt: %d points, all on the line at their distance (%d)", cases, okOn))
	T.ok(okReach == cases, string.format("chargeReach: beside the line at reach - 0.01 (Reach 3.5 and ReachHigh 9): reached, first where the distance is the reach (%d of %d)", okReach, cases))
	T.ok(okFar == cases, string.format("chargeReach: 1 stud outside the reach beside the line, either side: never (%d of %d)", okFar, cases))
	T.ok(okOut == cases, string.format("chargeReach: not before the stretch reaches him, not after it passed (%d of %d)", okOut, cases))
end

---------------------------------------------------------------------------------------------------------------------
-- rightTris3 on triangles in space
---------------------------------------------------------------------------------------------------------------------
do
	local seed = 12345
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local bad, worstA, worstPlane, n = 0, 0, 0, 0
	for _ = 1, 20000 do
		local a = V3.new(rnd() * 8 - 4, rnd() * 7, rnd() * 8 - 4)
		local b = V3.new(rnd() * 52 - 26, 0, rnd() * 52 - 26)
		local c = V3.new(rnd() * 52 - 26, 0, rnd() * 52 - 26)
		local area = (b - a):Cross(c - a).Magnitude / 2
		local nrm = (b - a):Cross(c - a)
		local pieces = G.rightTris3(a, b, c)
		local sum = 0
		for _, p in pieces do
			local F, U, V = p[1], p[2], p[3]
			sum += (U - F).Magnitude * (V - F).Magnitude / 2
			if math.abs((U - F).Unit:Dot((V - F).Unit)) > 1e-3 then bad += 1 end
			if nrm.Magnitude > 1e-9 then
				for _, q in { F, U, V } do
					worstPlane = math.max(worstPlane, math.abs((q - a):Dot(nrm.Unit)))
				end
			end
		end
		if area > 1e-6 then
			n += 1
			worstA = math.max(worstA, math.abs(sum - area) / area)
		end
	end
	T.ok(bad == 0 and worstA < 2e-4 and worstPlane < 2e-4, string.format("rightTris3: %d triangles in space (Vector3 is float32, as in Roblox): the pieces add up to the area (worst %.1e of it), all right-angled (%d not, cos > 1e-3), all in the triangle's plane (worst %.1e)", n, worstA, bad, worstPlane))
	-- flat: the same split as rightTris (the plane version)
	local same = 0
	for k = 1, 500 do
		local p = { rnd() * 20, rnd() * 20, rnd() * 20, rnd() * 20, rnd() * 20, rnd() * 20 }
		local t2 = G.rightTris(p[1], p[2], p[3], p[4], p[5], p[6])
		local t3 = G.rightTris3(V3.new(p[1], 0, p[2]), V3.new(p[3], 0, p[4]), V3.new(p[5], 0, p[6]))
		local ok = #t2 == #t3
		for i = 1, math.min(#t2, #t3) do
			local a2, b2 = t2[i], t3[i]
			if math.abs(a2[1] - b2[1].X) + math.abs(a2[2] - b2[1].Z) + math.abs(a2[3] - b2[2].X) + math.abs(a2[4] - b2[2].Z) + math.abs(a2[5] - b2[3].X) + math.abs(a2[6] - b2[3].Z) > 1e-4 then ok = false end
		end
		if ok then same += 1 end
	end
	T.ok(same == 500, string.format("rightTris3 on the floor plane = rightTris, piece for piece (%d of 500)", same))
end

---------------------------------------------------------------------------------------------------------------------
-- torchRest
---------------------------------------------------------------------------------------------------------------------
do
	local o = CF.new(100, 5, -40) * CF.Angles(0, math.rad(37), 0)
	local okAll = 0
	for k = 0, 23 do
		local h = k * 15
		local p = o:PointToObjectSpace(G.torchRest(o, 3, 12, h))
		local du, dd, y = p.X - 3, -p.Z - 12, p.Y
		local a = math.rad(h)
		local ahead = du * math.cos(a) + dd * math.sin(a)
		local right = du * math.sin(a) - dd * math.cos(a) -- (u, d) -> right of a heading: (sin a, -cos a)
		if math.abs(ahead - R.TorchRest.fwd) < 1e-3 and math.abs(right - R.TorchRest.right) < 1e-3 and math.abs(y - R.TorchRest.up) < 1e-3 then okAll += 1 end
	end
	T.ok(okAll == 24, string.format("torchRest: the lens %.1f ahead along the heading, %.1f right of it, %.1f over the floor, in the shop's frame (%d of 24 headings)", R.TorchRest.fwd, R.TorchRest.right, R.TorchRest.up, okAll))
end

local fails = T.done("s3_check")
if fails > 0 then
	error("s3_check failed")
end
