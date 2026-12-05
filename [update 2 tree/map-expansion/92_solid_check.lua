-- map-expansion/92_solid_check.lua (read only): is every building under Map.MXBuildings (CityC, Sample) one solid
-- body a car lands on and cannot drive through? Night City's towers fail exactly this (1,517 rays from above, 0 met
-- anything solid). Per building, its footprint from attribute C2Rect and its height from attribute Height:
--   roof    rays straight down on a 5 x 5 grid over the footprint meet its own solid parts within 3 of Height over its
--           base (the base: the bottom of its solid parts but a Foundation, on which City 2's kit towers stand 5 up)
--   walls   on every side with a road deck 40 studs out: rays from there at 6, 30 and Height - 6 over the ground, at the
--           side's middle and halfway to each end, meet it
--   ground  at its four corners: no gap under it (its lowest solid point within 0.3 over the terrain) and none of it but
--           a Foundation more than 0.3 under the terrain (City 2's rule: a Foundation reaches 1 under the ground)
--   apart   none of its solid parts is in another building's (GetPartsInPart)
-- Background job: _G.MX_SolidCheck; its report = the counts and the first 20 failures by name.
local C = ...
local V3 = Vector3.new
local root = C.map:FindFirstChild("MXBuildings")
assert(root, "no Map.MXBuildings")
local models = {}
for _, f in root:GetChildren() do
	for _, m in f:GetChildren() do
		if m:IsA("Model") then table.insert(models, m) end
	end
end
local decks = RaycastParams.new()
decks.FilterType = Enum.RaycastFilterType.Include
decks.FilterDescendantsInstances = { C.map.Roads }
local others = OverlapParams.new()
others.FilterType = Enum.RaycastFilterType.Include
others.FilterDescendantsInstances = { root }
others.RespectCanCollide = true
local function low(p: BasePart): number
	local cf, s = p.CFrame, p.Size
	return cf.Y - (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
end
-- the building a part is in: the child of one of the root's folders
local function buildingOf(p: Instance): Instance
	while p.Parent and p.Parent.Parent ~= root do p = p.Parent :: Instance end
	return p
end

local state = { done = 0, total = #models, finished = false, err = nil, report = "" }
_G.MX_SolidCheck = state
task.spawn(function()
	local ok, err = pcall(function()
		local n = { roof = 0, roofBad = 0, sides = 0, wall = 0, wallBad = 0, noStreet = 0, floating = 0, buried = 0, overlaps = 0, broken = 0 }
		local kinds, fails, seen = {}, {}, {}
		local function fail(m: Model, what: string)
			if #fails < 20 then table.insert(fails, ("%s/%s: %s"):format(m.Parent.Name, m.Name, what)) end
		end
		local clock = os.clock()
		for _, m in models do
			local kind = tostring(m:GetAttribute("MXKind"))
			kinds[kind] = (kinds[kind] or 0) + 1
			local t = string.split(tostring(m:GetAttribute("C2Rect")), ",")
			local height = m:GetAttribute("Height")
			local solids, base, foot = {}, math.huge, math.huge
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.CanCollide then
					local y = low(d)
					table.insert(solids, d)
					foot = math.min(foot, y)
					if d.Name ~= "Foundation" then base = math.min(base, y) end
				end
			end
			if #t ~= 6 or type(height) ~= "number" or base == math.huge then
				n.broken += 1
				fail(m, "no C2Rect, no Height or no solid part")
			else
				local cx, cz, ux, uz, hw, hd = tonumber(t[1]), tonumber(t[2]), tonumber(t[3]), tonumber(t[4]), tonumber(t[5]), tonumber(t[6])
				-- a point a along the width and b along the depth from the middle (City 2's pointOf)
				local function at(a: number, b: number): (number, number)
					return cx + a * ux - b * uz, cz + a * uz + b * ux
				end
				local own = RaycastParams.new()
				own.FilterType = Enum.RaycastFilterType.Include
				own.FilterDescendantsInstances = { m }
				own.RespectCanCollide = true
				local roof, bad = base + height, 0
				for _, a in { -0.8, -0.4, 0, 0.4, 0.8 } do
					for _, b in { -0.8, -0.4, 0, 0.4, 0.8 } do
						local x, z = at(a * hw, b * hd)
						local r = workspace:Raycast(V3(x, roof + 60, z), V3(0, -(height + 70), 0), own)
						if not r or math.abs(r.Position.Y - roof) > 3 then
							bad += 1
							if bad == 1 then
								fail(m, if r then ("roof %+.1f off its Height at (%.0f, %.0f)"):format(r.Position.Y - roof, x, z) else ("nothing solid under (%.0f, %.0f)"):format(x, z))
							end
						end
					end
				end
				n.roof += 25
				n.roofBad += bad
				local ground = C.groundY(cx, cz) or base
				local streets, missed = 0, 0
				for _, s in { { ux, uz, hw, hd }, { -ux, -uz, hw, hd }, { -uz, ux, hd, hw }, { uz, -ux, hd, hw } } do
					local nrm = V3(s[1], 0, s[2])
					local probe = V3(cx, 0, cz) + nrm * (s[3] + 40)
					if workspace:Raycast(V3(probe.X, ground + 60, probe.Z), V3(0, -80, 0), decks) then
						streets += 1
						local along = nrm:Cross(Vector3.yAxis)
						for _, q in { -0.5, 0, 0.5 } do
							for _, y in { 6, 30, height - 6 } do
								local o = probe + along * (q * s[4])
								if not workspace:Raycast(V3(o.X, ground + y, o.Z), -nrm * 45, own) then
									missed += 1
									if missed == 1 then fail(m, ("no wall %.0f over the ground, 40 out at (%.0f, %.0f)"):format(y, o.X, o.Z)) end
								end
							end
						end
					end
				end
				n.sides += streets
				n.wall += streets * 9
				n.wallBad += missed
				if streets == 0 then
					n.noStreet += 1
					fail(m, "no road deck 40 out on any side")
				end
				local gLo, gHi = math.huge, -math.huge
				for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
					local g = C.groundY(at(c[1] * hw, c[2] * hd))
					if g then gLo, gHi = math.min(gLo, g), math.max(gHi, g) end
				end
				if foot > gLo + 0.3 then
					n.floating += 1
					fail(m, ("%.2f over the ground at a corner"):format(foot - gLo))
				end
				if base < gHi - 0.3 then
					n.buried += 1
					fail(m, ("%.2f in the ground at a corner"):format(gHi - base))
				end
				for _, p in solids do
					for _, q in workspace:GetPartsInPart(p, others) do
						local o = buildingOf(q)
						if o ~= m then
							local a, b = m:GetFullName(), o:GetFullName()
							local key = if a < b then a .. "|" .. b else b .. "|" .. a
							if not seen[key] then
								seen[key] = true
								n.overlaps += 1
								fail(m, "overlaps " .. o.Parent.Name .. "/" .. o.Name)
							end
						end
					end
				end
			end
			state.done += 1
			if os.clock() - clock > 0.15 then
				task.wait()
				clock = os.clock()
			end
		end
		local kindText = {}
		for k, c in kinds do table.insert(kindText, k .. " " .. c) end
		table.sort(kindText)
		state.report = table.concat({
			("%d buildings (%s)"):format(#models, table.concat(kindText, ", ")),
			("roof: %d rays, %d met nothing solid or not within 3 of Height"):format(n.roof, n.roofBad),
			("walls: %d street sides, %d rays, %d met nothing; %d buildings with no street side found"):format(n.sides, n.wall, n.wallBad, n.noStreet),
			("ground: %d floating, %d buried; %d pairs overlapping; %d without C2Rect / Height / a solid part"):format(n.floating, n.buried, n.overlaps, n.broken),
			("first %d failures:"):format(#fails),
			table.concat(fails, "\n"),
		}, "\n")
	end)
	state.err = if ok then nil else tostring(err)
	state.finished = true
end)
return ("solid check started on %d buildings; poll _G.MX_SolidCheck"):format(#models)
