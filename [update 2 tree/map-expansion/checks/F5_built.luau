--!nocheck
-- checks/F5_built.luau (contract F5 phase 2, 2026-11-24): runs 82_jump_fixes.lua's own PLAN offline (mode "lib", no
-- Studio) on the pieces as the dump has them and writes what the builder would lay to reports/F5_built_specs.json, for
-- tools/f5_built.py (the flights over the built geometry and reports/F5_built.png). Also checks the plan's geometry.
--   lune run "checks/F5_built.luau" "<MX folder, forward slashes>"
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

local src = fs.readFile(MX .. "/82_jump_fixes.lua")
local okc, errc = pcall(luau.compile, src)
ok(okc, "82_jump_fixes.lua compiles: " .. tostring(errc))
local env = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G })
local JF = luau.load(luau.compile(src), { environment = env })(nil, "lib")
for _, name in { "61_stuntbays.lua", "62_roadstunts.lua" } do
	local okg, errg = pcall(luau.compile, fs.readFile(MX .. "/" .. name))
	ok(okg, name .. " compiles: " .. tostring(errg))
end

local function units(path: string)
	local out = {}
	for _, line in string.split(fs.readFile(path), "\n") do
		line = string.gsub(line, "\r", "")
		if #line > 2 then
			local u = serde.decode("json", line)
			out[u.name] = u
		end
	end
	return out
end
local U = units(MX .. "/stage_readback/F5_stunts.lua")
for k, v in units(MX .. "/stage_readback/F5_stunts_2.lua") do
	U[k] = v
end
local function part(p)
	local c = p.cf
	local cf = CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
	return { Name = p.n, CFrame = cf, Position = cf.Position, Size = Vector3.new(p.s[1], p.s[2], p.s[3]), raw = p }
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
local function v3s(v)
	return { v.X, v.Y, v.Z }
end
local function cfs(cf)
	return { cf:GetComponents() }
end
local function specOut(sp)
	return { name = sp.name, class = sp.class, size = v3s(sp.size), cf = cfs(sp.cf), cc = sp.cc == true, attrs = sp.attrs, tags = sp.tags }
end

local out = {}
for id, e in JF.EXPECT do
	local u = U[id]
	ok(u ~= nil, id .. " in the dump")
	local top = apronTop(u)
	local rec = { id = id, kind = e.kind, top = top, specs = {}, removed = {}, moved = {} }
	if e.kind == "bay" then
		local k
		for _, p in u.parts do
			if p.n == "Kicker" then k = part(p) end
		end
		ok((k.Position - Vector3.new(e.at[1], e.at[2], e.at[3])).Magnitude < 0.5, id .. ": kicker where EXPECT says")
		local plan = JF.planBay(k, top, id)
		for _, sp in plan.specs do table.insert(rec.specs, specOut(sp)) end
		rec.frame = { o = v3s(plan.frame.o), d = v3s(plan.frame.d) }
		rec.removed = { "Kicker", "MegaLanding" }
		rec.padS = plan.padS
		-- the landing wedge's slope passes through the old high edge and the apron at highS + landLen
		local D = JF.DESIGN.bay
		for _, sp in plan.specs do
			if sp.name == "JumpLanding" then
				local hi = JF.at(plan.frame, D.highS, 0, D.highRise)
				local lo = JF.at(plan.frame, D.highS + D.landLen, 0, 0)
				-- in the wedge's frame the slope is y/H = z/L
				for _, q in { hi, lo } do
					local l = sp.cf:PointToObjectSpace(q)
					ok(math.abs(l.Y / sp.size.Y - l.Z / sp.size.Z) < 1e-3, id .. ": the landing's slope passes the design points")
				end
				ok(sp.cf.LookVector:Dot(plan.frame.d) > 0.999, id .. ": the landing's high edge is at the back (falls along the travel)")
			end
		end
	elseif e.kind == "gap" or e.kind == "glide" then
		local w
		for _, p in u.parts do
			if p.n == "Kicker" and p.k == "WedgePart" then w = part(p) end
		end
		ok((w.Position - Vector3.new(e.at[1], e.at[2], e.at[3])).Magnitude < 0.5, id .. ": kicker wedge where EXPECT says")
		local tr = string.split(u.attrs.Travel, ",")
		local travel = Vector3.new(tonumber(tr[1]), tonumber(tr[2]), tonumber(tr[3]))
		local plan = if e.kind == "gap" then JF.planGap(w, travel, top, id) else JF.planGlide(w, travel, top, id)
		for _, sp in plan.specs do table.insert(rec.specs, specOut(sp)) end
		rec.frame = { o = v3s(plan.frame.o), d = v3s(plan.frame.d) }
		rec.removed = { "Kicker", "Lip" }
		if e.kind == "glide" then
			table.insert(rec.removed, "@Boost") -- (the three Boost models' parts)
			rec.zoneLen = plan.zoneLen
		else
			rec.gate1Y = plan.gate1Y
		end
	else
		local panels, gates = {}, {}
		for _, p in u.parts do
			if p.n == "TunnelPanel" then table.insert(panels, part(p)) end
			if p.p == "F1Gates" then table.insert(gates, part(p)) end
		end
		ok(#panels == 20 and #gates == 6, id .. ": 20 panels, 6 gates")
		local plan = JF.planTube(panels, top)
		for _, sp in plan.specs do table.insert(rec.specs, specOut(sp)) end
		rec.frame = { o = v3s(plan.frame.o), d = v3s(plan.frame.d) }
		rec.removed = { "@Boost_F2" }
		rec.floorTop = plan.floorTop
		ok(math.abs(plan.floorTop - (top + 0.23)) < 0.02, id .. ": the floor stands 0.23 over the apron (" .. string.format("%.3f", plan.floorTop - top) .. ")")
		local upright = 0
		rec.gates = {}
		for _, g in gates do
			local n = JF.uprightGate(g.CFrame, plan.axisP, plan.axis)
			if n.UpVector.Y > 0.999 then upright += 1 end
			-- the gate's distance from the axis is kept
			local d0 = (g.Position - plan.axisP) - plan.axis * (g.Position - plan.axisP):Dot(plan.axis)
			local d1 = (n.Position - plan.axisP) - plan.axis * (n.Position - plan.axisP):Dot(plan.axis)
			ok(math.abs(d0.Magnitude - d1.Magnitude) < 1e-3, id .. ": a gate keeps its distance from the axis")
			table.insert(rec.gates, { name = g.Name, was = cfs(g.CFrame), now = cfs(n), size = v3s(g.Size) })
		end
		ok(upright == 6, id .. ": all 6 gates upright after the turn (" .. upright .. ")")
		-- each lead wedge: its top at the mouth = the floor's top, at its far end = the apron's top
		for _, sp in plan.specs do
			local half = panels[1].Size.Z / 2
			for _, e2 in { -1, 1 } do
				local mouth = JF.at(plan.frame, e2 * half, 0, plan.floorTop - top)
				local l = sp.cf:PointToObjectSpace(mouth)
				if math.abs(l.Z) <= sp.size.Z / 2 + 1e-3 then
					ok(math.abs(l.Y / sp.size.Y - l.Z / sp.size.Z) < 1e-3, id .. ": a lead wedge meets the floor's top at the mouth")
				end
			end
		end
	end
	out[id] = rec
	print(("%s: %d new parts planned"):format(id, #rec.specs))
end
fs.writeFile(MX .. "/reports/F5_built_specs.json", serde.encode("json", out))
print(("RESULT: %d passed, %d failed"):format(passes, fails))
if fails > 0 then
	error("F5_built: " .. fails .. " failed")
end
