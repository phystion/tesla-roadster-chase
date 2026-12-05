-- mounts1 (MOUNTS 2026-11-24): searches a template's REAL meshes (mounts_lib.lua) for the `plate` and `wing` spots. READ-ONLY.
-- _G.MNT_SEARCH = { body = "Solo", what = "plate" | "wing", x = 0 (plate: the column), y0, y1 (plate: the band), z0, z1 (wing: the blade
-- centre's band), wMin, wMax (wing widths) }
-- PLATE: for each height y (step 0.02) on the column x: the tail point straight from behind, the surface's own plane from four rays round
-- it (x +-0.5, y +-0.15), then the whole plate (1.5 wide, 0.44 tall, 9 x 5 points) laid in that plane: each point's ray back along the
-- normal from 0.5 out: the surface's distance off the plane (+ = in front of it: the plate sunk; - = behind: floating), the part met
-- (must be body: Paint / Trim / Interior / CabinTrim, not a lamp, Accent, glass or nothing = a gap), and from the plate's face straight
-- back (+Z, 30 studs): nothing may be met (not hidden from straight behind). Valid = every point within 0.03, on body, seen.
-- WING: a top-surface height field (rays down, every part, x step 0.1, z step 0.05); for each blade centre zc and width W (the game's wing:
-- blade W x 0.86 chord; posts at x +-1.65 W / 6.9, z zc + 0.05; endplates W / 2 .. W / 2 + 0.25 out, z zc - 0.39 .. zc + 0.15, their
-- raised bottoms at.y + 0.13): at.y = the highest surface under the stowed blade; valid when the posts' deck is solid body within 0.15 of
-- at.y, nothing under the raised endplates reaches over at.y + 0.10, the body is there under the endplates (the width fits the body), and
-- no glass under the blade. Ranked: widest, then the least gap under the stowed blade, then the rearmost.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local HS = game:GetService("HttpService")
local O = _G.MNT_SEARCH or {}
local mk = _G.MNT_LIB or loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/mounts1/tools/mounts_lib.lua?x=" .. os.clock(), true))()
_G.MNT_LIB = mk
local L = mk(O.body)
local BODY = { Paint = true, Trim = true, Interior = true, CabinTrim = true }
local out = {}
if O.what == "plate" then
	local x0 = O.x or 0
	local rows, best = {}, nil
	for y = O.y0 or 0.8, O.y1 or 3.2, 0.02 do
		local function hitAt(x, yy)
			local d, who, p = L.first(L.names, Vector3.new(x, yy, 15), Vector3.new(0, 0, -20))
			return p, who
		end
		local p, who = hitAt(x0, y)
		if not p then continue end
		local a, b = hitAt(x0 - 0.5, y), hitAt(x0 + 0.5, y)
		local c, d = hitAt(x0, y - 0.15), hitAt(x0, y + 0.15)
		if not (a and b and c and d) then continue end
		local n = (b - a):Cross(d - c)
		if n.Magnitude < 1e-6 then continue end
		n = n.Unit
		if n.Z < 0 then n = -n end
		local up = (Vector3.yAxis - n * n.Y).Unit
		local side = up:Cross(n).Unit
		local worst, offBody, hidden, gaps = 0, {}, 0, 0
		local devMin, devMax = math.huge, -math.huge
		for i = -4, 4 do
			for j = -2, 2 do
				local q = p + side * (i / 4 * 0.75) + up * (j / 2 * 0.22)
				local dd, w2 = L.first(L.names, q + n * 0.5, -n * 1.0)
				if not dd then
					gaps += 1
				else
					local dev = 0.5 - dd
					devMin, devMax = math.min(devMin, dev), math.max(devMax, dev)
					worst = math.max(worst, math.abs(dev))
					if not BODY[w2] then offBody[w2] = (offBody[w2] or 0) + 1 end
				end
				if L.first(L.names, q + n * 0.03, Vector3.new(0, 0, 30)) then
					hidden += 1
				end
			end
		end
		local offT = {}
		for k, v in offBody do offT[#offT + 1] = k .. " " .. v end
		-- (a face turned more than about 45 degrees from straight back is a deck or an underside, not a tail face)
		local facing = n.Z >= 0.7
		local ok = facing and gaps == 0 and #offT == 0 and hidden == 0 and worst <= 0.03
		rows[#rows + 1] = string.format("  y %.2f: at (%.3f, %.3f, %.4f) %s n (%.3f, %.3f, %.3f): off the plane %+.3f .. %+.3f, gaps %d, not body [%s], hidden from behind %d%s",
			y, p.X, p.Y, p.Z, string.sub(who, 1, 3), n.X, n.Y, n.Z, if devMin < math.huge then devMin else 0, if devMax > -math.huge then devMax else 0, gaps,
			table.concat(offT, ", "), hidden, if ok then "  VALID" elseif not facing then "  (not a tail face)" else "")
		if ok and (best == nil or worst < best.worst - 1e-4) then
			best = { worst = worst, y = y, p = p, n = n }
		end
		-- the least bad tail face: fewest points off body / hidden / gaps, then the least off the plane
		local bad = gaps + hidden + (function() local s = 0 for _, v in offBody do s += v end return s end)()
		if facing and (O.leastBad == nil or bad < O.leastBad.bad or (bad == O.leastBad.bad and worst < O.leastBad.worst)) then
			O.leastBad = { bad = bad, worst = worst, y = y, p = p, n = n, gaps = gaps, hidden = hidden, off = table.concat(offT, ", ") }
		end
	end
	out[#out + 1] = O.body .. " plate search on x " .. x0 .. ":"
	for _, r in rows do out[#out + 1] = r end
	out[#out + 1] = if best then string.format("BEST: at (%.3f, %.3f, %.4f) normal (%.4f, %.4f, %.4f), worst off the plane %.4f", best.p.X, best.p.Y, best.p.Z, best.n.X, best.n.Y, best.n.Z, best.worst) else "BEST: none valid"
	local lb = O.leastBad
	if lb then
		out[#out + 1] = string.format("LEAST BAD tail face: at (%.3f, %.3f, %.4f) normal (%.4f, %.4f, %.4f): worst off the plane %.4f, gaps %d, hidden %d, not body [%s]",
			lb.p.X, lb.p.Y, lb.p.Z, lb.n.X, lb.n.Y, lb.n.Z, lb.worst, lb.gaps, lb.hidden, lb.off)
	end
elseif O.what == "wing" then
	local DX, DZ = 0.1, 0.05
	local z0, z1 = O.z0 or 2.0, O.z1 or 7.4
	local H = {}
	local function key(ix, iz) return ix * 10000 + iz end
	for ix = -37, 37 do
		for iz = math.floor(z0 / DZ + 0.5) - 10, math.floor(z1 / DZ + 0.5) + 10 do
			local y, who = L.down(ix * DX, iz * DZ)
			H[key(ix, iz)] = if y then { y = y, who = who } else false
		end
	end
	local function cell(x, z)
		return H[key(math.floor(x / DX + 0.5), math.floor(z / DZ + 0.5))]
	end
	local cands = {}
	for zc = z0, z1 + 1e-6, 0.05 do
		for W = O.wMax or 6.9, O.wMin or 2.6, -0.1 do
			local half = W / 2
			local top, low, glass, holes = -math.huge, math.huge, 0, 0
			for x = -half, half + 1e-6, DX do
				for z = zc - 0.43, zc + 0.43 + 1e-6, DZ do
					local c = cell(x, z)
					if not c then
						holes += 1
					else
						top, low = math.max(top, c.y), math.min(low, c.y)
						if not BODY[c.who] then glass += 1 end
					end
				end
			end
			if top == -math.huge then continue end
			-- (the gap ignores slots: a cell more than 0.6 under the top is an opening through the deck, counted on its own)
			local slots = 0
			low = math.huge
			for x = -half, half + 1e-6, DX do
				for z = zc - 0.43, zc + 0.43 + 1e-6, DZ do
					local c = cell(x, z)
					if c then
						if top - c.y > 0.6 then slots += 1 else low = math.min(low, c.y) end
					end
				end
			end
			local px = 1.65 * W / 6.9
			local postOk, postWorst = true, 0
			for _, sx in { -1, 1 } do
				for dx = -0.05, 0.05 + 1e-6, 0.05 do
					for dz = -0.1, 0.1 + 1e-6, 0.05 do
						local c = cell(sx * px + dx, zc + 0.05 + dz)
						-- (O.postParts: the parts a post may stand in, e.g. { Paint = true } where the Trim is a louvred vent)
						if not c or not (O.postParts or BODY)[c.who] then
							postOk = false
						else
							postWorst = math.max(postWorst, math.abs(c.y - top))
						end
					end
				end
			end
			local endOver, endMissing = -math.huge, 0
			for _, sx in { -1, 1 } do
				for x = half, half + 0.25 + 1e-6, DX do
					for z = zc - 0.39, zc + 0.15 + 1e-6, DZ do
						local c = cell(sx * x, z)
						if not c then
							endMissing += 1
						else
							endOver = math.max(endOver, c.y - (top + 0.13))
						end
					end
				end
			end
			local valid = postOk and postWorst <= (O.postMax or 0.15) and endOver <= -0.03 and endMissing == 0 and glass == 0 and holes == 0
				and (top - low) <= (O.gapMax or 0.35)
			cands[#cands + 1] = { zc = zc, W = W, top = top, gap = top - low, postOk = postOk, postWorst = postWorst, endOver = endOver,
				endMissing = endMissing, glass = glass, holes = holes, valid = valid, slots = slots }
		end
	end
	-- ranked: valid first; then (O.rank == "rear") the rearmost blade, the widest, the least gap; or (default) the widest, the least gap,
	-- the rearmost
	for _, c in cands do
		-- how far the try is from the rules (0 = meets them): the gap, the posts' deck, the raised endplates' room; a blade over a hole,
		-- glass or an endplate past the body's outline is out
		c.excess = math.max(c.gap - (O.gapMax or 0.35), c.postWorst - (O.postMax or 0.15), c.endOver + 0.03, 0)
			+ (if c.postOk then 0 else 10) + (if c.endMissing > 0 or c.holes > 0 or c.glass > 0 then 100 else 0)
	end
	table.sort(cands, function(a, b)
		if a.valid ~= b.valid then return a.valid end
		if not a.valid and O.rank ~= "excess" then
			-- (the invalid ones: the nearest to the rules first)
			if math.abs(a.excess - b.excess) > 1e-4 then return a.excess < b.excess end
		end
		if O.rank == "rear" then
			if math.abs(a.zc - b.zc) > 1e-6 then return a.zc > b.zc end
			if math.abs(a.W - b.W) > 1e-6 then return a.W > b.W end
			return a.gap < b.gap
		end
		if math.abs(a.W - b.W) > 1e-6 then return a.W > b.W end
		if math.abs(a.gap - b.gap) > 1e-4 then return a.gap < b.gap end
		return a.zc > b.zc
	end)
	out[#out + 1] = string.format("%s wing search, blade centre z %.2f .. %.2f, width %.1f .. %.1f: %d tries, %d valid", O.body, z0, z1, O.wMin or 2.6, O.wMax or 6.9, #cands,
		(function() local n = 0 for _, c in cands do if c.valid then n += 1 end end return n end)())
	for i = 1, math.min(O.show or 12, #cands) do
		local c = cands[i]
		out[#out + 1] = string.format("  %s (excess %.3f) zc %.2f W %.1f: at.y %.3f, gap under the stowed blade up to %.3f, posts solid %s (off at.y %.3f), raised endplates' room %.3f (<= -0.03), endplate cells off the body %d, glass / other cells under the blade %d, holes %d, slots %d",
			if c.valid then "VALID" else "no   ", c.excess, c.zc, c.W, c.top, c.gap, tostring(c.postOk), c.postWorst, -c.endOver, c.endMissing, c.glass, c.holes, c.slots)
	end
	_G.MNT_WING_CANDS = cands
end
return table.concat(out, "\n")
