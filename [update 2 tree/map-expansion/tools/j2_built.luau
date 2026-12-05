--!nocheck
-- tools/j2_built.luau (contract J2, 2026-11-24): runs 82_jump_fixes.lua's own PLAN offline (mode "lib", no Studio) on
-- Halo City's two pieces as the J2 dump has them (stage_readback/J2_*), checks it, and writes what the builder would lay
-- and move to reports/J2_built_specs.json (for tools/j2_flights.py and tools/j2_picture.py). It also proves F5's eight
-- plans are unchanged: the staged 82 and pre/J2/82 (before J2) plan every F5 piece of the F5 dump to the same numbers.
--   lune run "tools/j2_built.luau" "<MX folder, forward slashes>"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local MX = process.args[1] or "."

local fails, passes = 0, 0
local function ok(cond: boolean, what: string)
	if cond then
		passes += 1
	else
		fails += 1
		print("FAIL: " .. what)
	end
end
local function lib(path: string)
	local src = fs.readFile(path)
	local okc, errc = pcall(luau.compile, src)
	ok(okc, path .. " compiles: " .. tostring(errc))
	local env = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G })
	return luau.load(luau.compile(src), { environment = env })(nil, "lib")
end
local JF = lib(MX .. "/82_jump_fixes.lua")
local JF0 = lib(MX .. "/pre/J2/82_jump_fixes.lua")

local function cfOf(c)
	return CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
end
local function part(p)
	local cf = cfOf(p.cf)
	return { Name = p.n, CFrame = cf, Position = cf.Position, Size = Vector3.new(p.s[1], p.s[2], p.s[3]), raw = p }
end
local function v3s(v)
	return { v.X, v.Y, v.Z }
end
local function cfs(cf)
	return { cf:GetComponents() }
end
local function specOut(sp)
	return { name = sp.name, class = sp.class, size = v3s(sp.size), cf = cfs(sp.cf), cc = sp.cc == true, attrs = sp.attrs, tags = sp.tags,
		query = sp.query, material = sp.material }
end

-- the dump's terrain (10-stud grid, bilinear as tools/j2_data.Grid)
local function grid(piece: string)
	local rows = {}
	for i = 1, 9 do
		local path = MX .. "/stage_readback/J2_" .. piece .. "_grid_" .. i .. ".lua"
		if not fs.isFile(path) then
			break
		end
		for _, r in serde.decode("json", fs.readFile(path)) do
			table.insert(rows, r)
		end
	end
	local x0, z0 = math.huge, math.huge
	for _, r in rows do
		x0, z0 = math.min(x0, r[1]), math.min(z0, r[2])
	end
	local T = {}
	for _, r in rows do
		T[math.floor((r[1] - x0) / 10 + 0.5) .. "," .. math.floor((r[2] - z0) / 10 + 0.5)] = r[3]
	end
	return function(x: number, z: number): number?
		local fi, fj = (x - x0) / 10, (z - z0) / 10
		local i, j = math.floor(fi), math.floor(fj)
		local a, b = fi - i, fj - j
		local v = 0
		for _, q in { { 0, 0, (1 - a) * (1 - b) }, { 1, 0, a * (1 - b) }, { 0, 1, (1 - a) * b }, { 1, 1, a * b } } do
			local t = T[(i + q[1]) .. "," .. (j + q[2])]
			if not t or t < -900 then
				return nil
			end
			v += q[3] * t
		end
		return v
	end
end

local out = {}

-- GARDENDECK ---------------------------------------------------------------------------------------------------------
do
	local head = serde.decode("json", fs.readFile(MX .. "/stage_readback/J2_GardenDeck_head.lua"))
	local ramp, deck, glow
	local planters, trunks = {}, {}
	for _, p in head.own do
		if p.n == "Ramp" then ramp = part(p) end
		if p.n == "Deck" then deck = part(p) end
		if p.n == "DeckGlow" then glow = part(p) end
		if p.n == "Planter" then table.insert(planters, part(p)) end
		if p.n == "Trunk" then table.insert(trunks, part(p)) end
	end
	ok(ramp ~= nil and deck ~= nil and glow ~= nil and #planters == 2 and #trunks == 2, "GardenDeck: the dump has the Ramp, Deck, DeckGlow, 2 Planters, 2 trees")
	local e = JF.EXPECT_J2["Landmarks/GardenDeck"]
	ok((deck.Position - Vector3.new(e.at[1], e.at[2], e.at[3])).Magnitude < 0.5, "GardenDeck: the Deck where EXPECT_J2 says")
	local D = JF.DESIGN.deck
	local ter = grid("GardenDeck")
	local f0 = JF.deckFrame(ramp, 0)
	local gtop = -math.huge
	local s = D.footS
	while s <= 15 do
		for _, t in { -D.laneHalf, 0, D.laneHalf } do
			local q = JF.at(f0, s, t, 0)
			gtop = math.max(gtop, ter(q.X, q.Z))
		end
		s += 4
	end
	-- (a tree's pivot: the dump has its parts, not the model; its trunk's position stands in for it: the move is a shift)
	local tRows = {}
	for _, tr in trunks do
		table.insert(tRows, { pivot = CFrame.new(tr.Position) })
	end
	local plan = JF.planDeck(ramp, deck, planters, tRows, glow, gtop)
	local f = plan.frame
	ok(math.abs(plan.newTop - (deck.Position.Y - 6 + D.h)) < 1e-3, "GardenDeck: the new top is the deck's old foot + h")
	ok(math.abs(plan.drop - 8) < 1e-3, "GardenDeck: the deck goes down 8 (" .. plan.drop .. ")")
	ok(math.abs(plan.faceN - 15) < 0.01, "GardenDeck: the deck's north face 15 along the travel (" .. plan.faceN .. ")")
	ok(plan.theta > 4.9 and plan.theta < 5.05, "GardenDeck: the approach 4.97 deg (" .. plan.theta .. ")")
	local w = plan.specs[1]
	ok(#plan.specs == 1 and w.name == "Approach" and w.class == "WedgePart" and w.cc == true, "GardenDeck: one solid approach wedge")
	-- its slope passes (footS, ground) and (faceN, newTop); it rises along the travel; its toe stays clear of the road
	for _, q in { JF.at(f, D.footS, 0, 0), JF.at(f, plan.faceN, 0, plan.newTop - gtop) } do
		local l = w.cf:PointToObjectSpace(q)
		ok(math.abs(l.Y / w.size.Y - l.Z / w.size.Z) < 1e-3, "GardenDeck: the approach's slope passes the design points")
	end
	ok(w.cf.ZVector:Dot(f.d) > 0.999, "GardenDeck: the approach rises along the travel")
	local toe = (w.cf.Position - f.o):Dot(f.d) - w.size.Z / 2
	ok(toe > -32.3 and toe < -32.0, "GardenDeck: the buried toe ends at -32.15 (ShoreDrive4 from -32.75 at the lane's edge): " .. toe)
	ok(math.abs(w.size.X - 18) < 1e-6, "GardenDeck: the approach 18 wide")
	local high = (w.cf.Position - f.o):Dot(f.d) + w.size.Z / 2
	ok(math.abs(high - plan.faceN) < 1e-3, "GardenDeck: the approach's high end at the deck's face")
	ok(math.abs(w.cf.Position.Y + w.size.Y / 2 - plan.newTop) < 1e-3, "GardenDeck: the approach's top = the deck's new top")
	-- the moves
	local moved = {}
	for _, mv in plan.moves do
		moved[mv.key] = mv
	end
	ok(moved.Deck and moved.DeckGlow and moved.Planter1 and moved.Planter2 and moved.Tree1 and moved.Tree2, "GardenDeck: 4 parts and 2 trees moved")
	for i = 1, 2 do
		local np = moved["Planter" .. i].cf
		local t = (np.Position - f.o):Dot(f.r)
		ok(math.abs(math.abs(t) - D.planterT) < 1e-3, "GardenDeck: planter " .. i .. " at the side (" .. t .. ")")
		ok(np.RightVector:Dot(deck.CFrame.RightVector) > 0.999, "GardenDeck: planter " .. i .. " square with the deck (the dump's matrix has 3 decimals)")
		ok(math.abs(np.Position.Y - (planters[i].Position.Y - 8)) < 1e-3, "GardenDeck: planter " .. i .. " down 8")
		local tr = moved["Tree" .. (if moved.Tree1.planter == i then 1 else 2)]
		ok(tr.planter == i and tr.dist < 0.1, "GardenDeck: a tree goes with planter " .. i .. " (" .. tr.dist .. ")")
		local shiftP = np.Position - planters[i].Position
		local tk = if tr.key == "Tree1" then 1 else 2
		local shiftT = tr.pivot.Position - tRows[tk].pivot.Position
		ok((shiftP - shiftT).Magnitude < 1e-6, "GardenDeck: the tree moves as its planter")
	end
	ok(math.abs(moved.Deck.cf.Position.Y - (deck.Position.Y - 8)) < 1e-6 and moved.Deck.cf.Rotation == deck.CFrame.Rotation, "GardenDeck: the deck straight down 8")
	local own = {}
	for _, p in head.own do
		local q = table.clone(p)
		local c = part(p)
		if p.n == "Deck" then
			q.cf = cfs(moved.Deck.cf)
		elseif p.n == "DeckGlow" then
			q.cf = cfs(moved.DeckGlow.cf)
		elseif p.n == "Planter" then
			for i = 1, 2 do
				if (planters[i].Position - c.Position).Magnitude < 1e-3 then
					q.cf = cfs(moved["Planter" .. i].cf)
				end
			end
		elseif p.n == "Trunk" or p.n == "Foliage" then
			-- with its tree (its trunk's place picks the tree)
			for k = 1, 2 do
				local d2 = math.sqrt((trunks[k].Position.X - c.Position.X) ^ 2 + (trunks[k].Position.Z - c.Position.Z) ^ 2)
				if d2 < 0.1 then
					local mv = moved["Tree" .. k]
					q.cf = cfs(c.CFrame + (mv.pivot.Position - tRows[k].pivot.Position))
				end
			end
		end
		if p.n ~= "Ramp" then
			table.insert(own, q)
		end
	end
	out.GardenDeck = { frame = { o = v3s(f.o), d = v3s(f.d), r = v3s(f.r) }, gtop = gtop, newTop = plan.newTop, drop = plan.drop, faceN = plan.faceN,
		theta = plan.theta, specs = { specOut(w) }, own_after = own, removed = { "Ramp" }, design = { footS = D.footS, laneHalf = D.laneHalf, planterT = D.planterT, h = D.h } }
	print(("GardenDeck: ground %.2f, the deck's top %.2f (down %.2f), approach %.2f deg from %.1f, its toe %.2f"):format(gtop, plan.newTop, plan.drop, plan.theta, D.footS, toe))
end

-- LABSLAUNCH ---------------------------------------------------------------------------------------------------------
do
	local head = serde.decode("json", fs.readFile(MX .. "/stage_readback/J2_LabsLaunch_head.lua"))
	local kicker
	local nOwn = #head.own
	for _, p in head.own do
		if p.n == "Kicker" then kicker = part(p) end
	end
	local e = JF.EXPECT_J2["Landmarks/LabsLaunch"]
	ok(kicker ~= nil and (kicker.Position - Vector3.new(e.at[1], e.at[2], e.at[3])).Magnitude < 0.5, "LabsLaunch: the Kicker where EXPECT_J2 says")
	local ter = grid("LabsLaunch")
	local gtop = ter(kicker.Position.X, kicker.Position.Z)
	local D = JF.DESIGN.labs
	local plan = JF.planLabs(kicker, gtop, "Landmarks/LabsLaunch")
	local f = plan.frame
	ok(#plan.specs <= nOwn, ("LabsLaunch: the part budget: %d in, %d out"):format(#plan.specs, nOwn))
	local zone, arrows = nil, 0
	for _, sp in plan.specs do
		if sp.name == "LaunchZone" then zone = sp end
		if sp.name == "Arrow" then
			arrows += 1
			ok(sp.cc == false and sp.query == false, "LabsLaunch: an arrow is not solid and not queried")
		end
	end
	ok(zone ~= nil and arrows == 2, "LabsLaunch: a zone and 2 arrows")
	ok(table.find(zone.tags, "RaceLaunch") ~= nil and zone.cc == false and zone.query == false and zone.transparent == true, "LabsLaunch: the zone: RaceLaunch, not solid, not queried, unseen")
	ok(zone.attrs.LaunchV == 120 and zone.attrs.LaunchU == 28 and zone.attrs.LaunchTime == 0.3 and zone.attrs.MinSpeed == 30 and zone.attrs.MaxAngle == 50, "LabsLaunch: the zone's numbers")
	-- the zone's arrow (its LookVector) = heading 20 (north = -Z, clockwise), level; its middle on the kicker's middle
	local a = math.rad(D.heading)
	ok(zone.cf.LookVector:Dot(Vector3.new(math.sin(a), 0, -math.cos(a))) > 0.99999, "LabsLaunch: the arrow points to heading " .. D.heading)
	local zc = zone.cf.Position
	ok(math.abs(zc.X - kicker.Position.X) < 1e-3 and math.abs(zc.Z - kicker.Position.Z) < 1e-3 and math.abs(zc.Y - (gtop + 3.5)) < 1e-3, "LabsLaunch: the zone on the kicker's middle, 3.5 over the ground")
	ok(plan.arc ~= nil and (plan.arc.p3 - plan.arc.p0).Magnitude > 140, "LabsLaunch: the arc reaches the landing")
	local specs = {}
	for _, sp in plan.specs do
		table.insert(specs, specOut(sp))
	end
	out.LabsLaunch = { frame = { o = v3s(f.o), d = v3s(f.d), r = v3s(f.r) }, gtop = gtop, specs = specs, removed = { "Kicker", "KickerGlow", "KickerGlow" },
		arc = { p0 = v3s(plan.arc.p0), p3 = v3s(plan.arc.p3), d0 = v3s(plan.arc.d0), d1 = v3s(plan.arc.d1), c = plan.arc.c },
		design = { heading = D.heading, V = D.V, U = D.U, T = D.T } }
	print(("LabsLaunch: ground %.2f, %d parts in for %d out, heading %d"):format(gtop, #plan.specs, nOwn, D.heading))
end

-- F5'S EIGHT: the same plans before and after J2 (only shared functions were touched: wedge's optional sink, lay's
-- optional `query`, layArc's optional host and its parenting order)
do
	local function units(path: string)
		local t = {}
		for _, line in string.split(fs.readFile(path), "\n") do
			line = string.gsub(line, "\r", "")
			if #line > 2 then
				local u = serde.decode("json", line)
				t[u.name] = u
			end
		end
		return t
	end
	local U = units(MX .. "/stage_readback/F5_stunts.lua")
	for k, v in units(MX .. "/stage_readback/F5_stunts_2.lua") do
		U[k] = v
	end
	local function apronTop(u)
		local best = nil
		for _, p in u.parts do
			if p.n == "Apron" and p.k == "Block" and (not best or p.s[1] * p.s[3] > best.s[1] * best.s[3]) then
				best = p
			end
		end
		return best.cf[2] + best.s[2] / 2
	end
	local function plans(L)
		local res = {}
		for id, e in L.EXPECT do
			local u = U[id]
			local top = apronTop(u)
			local plan
			if e.kind == "bay" then
				local k
				for _, p in u.parts do
					if p.n == "Kicker" then k = part(p) end
				end
				plan = L.planBay(k, top, id)
			elseif e.kind == "gap" or e.kind == "glide" then
				local w
				for _, p in u.parts do
					if p.n == "Kicker" and p.k == "WedgePart" then w = part(p) end
				end
				local tr = string.split(u.attrs.Travel, ",")
				local travel = Vector3.new(tonumber(tr[1]), tonumber(tr[2]), tonumber(tr[3]))
				plan = if e.kind == "gap" then L.planGap(w, travel, top, id) else L.planGlide(w, travel, top, id)
			else
				local panels = {}
				for _, p in u.parts do
					if p.n == "TunnelPanel" then table.insert(panels, part(p)) end
				end
				plan = L.planTube(panels, top)
			end
			local rows = {}
			for _, sp in plan.specs do
				table.insert(rows, serde.encode("json", specOut(sp)))
			end
			if plan.arc then
				table.insert(rows, serde.encode("json", { v3s(plan.arc.p0), v3s(plan.arc.p3), v3s(plan.arc.d0), v3s(plan.arc.d1), plan.arc.c }))
			end
			res[id] = table.concat(rows, "\n")
		end
		return res
	end
	local a, b = plans(JF), plans(JF0)
	local n = 0
	for id, txt in b do
		n += 1
		ok(a[id] == txt, "F5 " .. id .. ": the same plan before and after J2")
	end
	ok(n == 8, "F5: 8 pieces planned (" .. n .. ")")
	-- the F5 set is what a run with no third argument selects (EXPECT untouched)
	local ids = {}
	for id in JF.EXPECT do table.insert(ids, id) end
	ok(#ids == 8 and JF.EXPECT_J2["Landmarks/GardenDeck"] ~= nil and JF.EXPECT["Landmarks/GardenDeck"] == nil, "the F5 set is the 8, J2's two apart")
end

fs.writeFile(MX .. "/reports/J2_built_specs.json", serde.encode("json", out))
print(("RESULT: %d passed, %d failed"):format(passes, fails))
if fails > 0 then
	error("j2_built: " .. fails .. " failed")
end
