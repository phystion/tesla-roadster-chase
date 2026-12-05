-- mt2/50_land.lua: the new land's trees: the old forest's own models, mix and sizes (build/map/forest.lua: Tree1 60 % /
-- Tree3 40 %, scale 1.0-1.6 by the road, 1.1-1.8 further out, the autumn palette via L.fallTree), in stands beside the
-- new roads and scattered stands in the open land. Owns Map.Loop1Land.Trees. Background: _G.MT2_Land.
local C = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local FALL = game:GetService("ServerStorage").MapProps.Fall
local rng = Random.new(771)
local state = { trees = 0, stands = 0, finished = false, err = nil }
_G.MT2_Land = state
C.waypoint("Before Loop 1 trees")
local treesF = C.own(C.landRoot(), "Trees")
local B = W.Bounds
local function ok(x: number, z: number): boolean
	if z > -2424 or W.edgeDist(x, z) < 340 or W.skateDist(x, z) < 40 then return false end
	local d, w = W.roadDist(x, z)
	if d < w / 2 + 16 then return false end
	-- the tunnel's north approach
	if math.abs(x - W.Tunnel.x) < 80 and z > -2460 then return false end
	return true
end
local function tree(x: number, z: number, near: boolean)
	local proto = if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
	local m = L.fallTree(proto, V3(x, -0.6, z), rng, if near then rng:NextNumber(1.0, 1.6) else rng:NextNumber(1.1, 1.8), treesF)
	if not near then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") then d.CastShadow = false end
		end
	end
	state.trees += 1
	if state.trees % 50 == 0 then task.wait() end
end
local function stand(cx: number, cz: number, n: number, radius: number, near: boolean)
	state.stands += 1
	for _ = 1, n do
		local a, r = rng:NextNumber(0, math.pi * 2), radius * math.sqrt(rng:NextNumber())
		local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
		if ok(x, z) then tree(x, z, near) end
	end
end
task.spawn(function()
	local good, err = pcall(function()
		-- 1. stands beside the new roads, about every 240 studs, sides in turn
		for _, ch in W.Chains do
			local carry, side = 120, 1
			for i = 1, #ch.pts - 1 do
				local a, b = ch.pts[i], ch.pts[i + 1]
				local len = (b - a).Magnitude
				local dir = (b - a).Unit
				local right = dir:Cross(Vector3.yAxis)
				while carry < len do
					local p = a + dir * carry
					local off = ch.width / 2 + rng:NextNumber(50, 170)
					local c = p + right * (side * off)
					stand(c.X, c.Z, rng:NextInteger(6, 14), rng:NextNumber(28, 70), true)
					side = -side
					carry += rng:NextNumber(190, 290)
				end
				carry -= len
			end
		end
		-- 2. stands out in the open land, so it is never bare from the air
		local made, tries = 0, 0
		while made < 70 and tries < 2000 do
			tries += 1
			local x, z = rng:NextNumber(B.x0 + 420, B.x1 - 420), rng:NextNumber(B.z0 + 420, -2500)
			if W.roadDist(x, z) > 330 and W.skateDist(x, z) > 150 then
				stand(x, z, rng:NextInteger(8, 16), rng:NextNumber(40, 95), false)
				made += 1
			end
		end
	end)
	state.err = if good then nil else tostring(err)
	state.finished = true
	C.waypoint("Loop 1 trees")
end)
return "trees started; poll _G.MT2_Land"
