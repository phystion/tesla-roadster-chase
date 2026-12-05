-- races-tracks (tracks2): how the 7 GROUND race tracks sit in the real map (races.rbxl, EDIT mode). Builds each track with
-- TrackKit (from src via tools/sky_harness.lua, so it reads the files before a push; opts.studio = the pushed modules) into
-- workspace.RacePreview_tracks2 between undo waypoints, measures, then deletes it (between waypoints). Reports:
--   grid   each slot: flat distance to the route line (tools/city_paths.json), the surface under it (road or not), its
--          heading against the line's, how far behind the start / finish line it stands
--   gates  each street gate: the road it stands on (same-surface walk across: asphalt / dirt / deck), the gate's centre off
--          the road's centre, the road width vs the gate box and the drawn arch; every drawn part (pylons, beam, strips,
--          rings, start arch) overlapping a map part
--   rings  each Hoop feature: its radius and centre height vs the road width under it; what a car at chassis height
--          anywhere across that road would hit (inside the counting radius or not); drawn ring parts overlapping map parts
--   pads   boost plates: the plate's top vs the surface under its 4 corners and centre; on a road or not
--   floats bottom vs the ground; ramps overlapping map parts
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/tracks2_audit.lua", true))()({ ids = { "CityRing" } })
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local IDS = { "CityDowntown", "CityRing", "CityCoast", "CityUptown", "CityIndustry", "CityPark", "CityViaduct" }
local CH = 2.3 -- chassis centre over the road

local function r1(v: number): number
	return math.floor(v * 10 + 0.5) / 10
end

return function(opts: any?)
	opts = opts or {}
	local ids = opts.ids or IDS
	local TrackKit, tracks
	if opts.studio then
		local Race = game:GetService("ReplicatedStorage").Shared.Race
		TrackKit = require(Race.TrackKit)
		tracks = function(id: string)
			return require(Race.Tracks[id])
		end
	else
		local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
		TrackKit = H.load("ReplicatedStorage/Shared/Race/TrackKit")
		tracks = function(id: string)
			return H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
		end
	end
	local paths = HS:JSONDecode(HS:GetAsync(BASE .. "tools/city_paths.json", true))
	local map = workspace:FindFirstChild("Map")
	local skip = {}
	for _, c in workspace:GetChildren() do
		if c.Name == "Races" or string.sub(c.Name, 1, 12) == "RacePreview_" then
			table.insert(skip, c)
		end
	end
	local gp = RaycastParams.new()
	gp.FilterType = Enum.RaycastFilterType.Exclude
	gp.RespectCanCollide = true
	gp.FilterDescendantsInstances = skip
	local function down(p: Vector3, up: number?, len: number?): RaycastResult?
		return workspace:Raycast(p + Vector3.new(0, up or 8, 0), Vector3.new(0, -((up or 8) + (len or 30)), 0), gp)
	end
	local function isRoad(r: RaycastResult?): boolean
		if not r or r.Instance:IsA("Terrain") then
			return false
		end
		local p = r.Instance :: BasePart
		if p.MaterialVariant == "DP Road Wet" then
			return true
		end
		local roads = map and map:FindFirstChild("Roads")
		if roads and p:IsDescendantOf(roads) and (p.Material == Enum.Material.Ground or p.Material == Enum.Material.Asphalt) then
			return true
		end
		return false
	end
	local function surfName(r: RaycastResult?): string
		if not r then
			return "none"
		end
		if r.Instance:IsA("Terrain") then
			return "Terrain:" .. r.Material.Name
		end
		local p = r.Instance :: BasePart
		return p.Name .. "(" .. (if p.MaterialVariant ~= "" then p.MaterialVariant else p.Material.Name) .. ")"
	end
	-- the road across a point: walk both ways while the surface stays road and level with the start
	local function roadAcross(c: Vector3, right: Vector3): (number?, number?, number?)
		local r0 = down(c)
		if not isRoad(r0) then
			return nil
		end
		local y0 = (r0 :: RaycastResult).Position.Y
		c = Vector3.new(c.X, y0, c.Z)
		local ext = {}
		for _, s in { -1, 1 } do
			local reach = 0
			local prevY = y0
			for d = 0.5, 90, 0.5 do
				local r = down(Vector3.new(c.X, prevY, c.Z) + right * (s * d), 6, 14)
				-- (step by step: a banked corner is still the road, a kerb or a barrier is not)
				if not isRoad(r) or math.abs((r :: RaycastResult).Position.Y - prevY) > 0.35 or math.abs((r :: RaycastResult).Position.Y - y0) > 8 then
					break
				end
				prevY = (r :: RaycastResult).Position.Y
				reach = d
			end
			table.insert(ext, reach)
		end
		-- centre offset (+ = to the right), width, the surface Y
		return (ext[2] - ext[1]) / 2, ext[1] + ext[2], y0
	end
	-- every map part, CanQuery false ones too (lamp arms / heads, signal heads, sign blades, foliage), by maths
	local idx = (_G :: any).tracks2ProbeIndex
	if not idx or opts.fresh then
		local I = loadstring(HS:GetAsync(BASE .. "tools/tracks2_index.lua", true))()
		local t0 = os.clock()
		idx = I.build(nil, function()
			if os.clock() - t0 > 0.006 then
				task.wait()
				t0 = os.clock()
			end
		end)
		;(_G :: any).tracks2ProbeIndex = idx
	end
	-- a drawn part overlapping map parts (shrunk 0.1 so touching faces don't count; a pylon's foot is lifted off the
	-- surface it stands on)
	-- (minTop: ignore map parts whose top is under this world Y: the ground slab a ring's foot stands in, a sidewalk, the
	-- foot of a pipe: a big ring meets the ground on purpose)
	local function overlaps(p: BasePart, lift: number?, minTop: number?): { string }
		local size = p.Size - Vector3.new(0.1, 0.1, 0.1)
		local cf = p.CFrame
		if lift and lift > 0 then
			size -= Vector3.new(0, lift, 0)
			cf *= CFrame.new(0, lift / 2, 0)
		end
		if size.X <= 0 or size.Y <= 0 or size.Z <= 0 then
			return {}
		end
		local out = {}
		for _, h in idx:hits(cf, size, { skipTransparent = true, minTop = minTop }) do
			if h.Name ~= "Motes" and h.Name ~= "Mist" and h.Name ~= "Spray" then
				table.insert(out, h.Name .. "@" .. (h.Parent and h.Parent.Name or "?"))
			end
			if #out >= 8 then
				break
			end
		end
		return out
	end
	local function nearestOnPath(path: { any }, closed: boolean, p: Vector3): (number, Vector3, Vector3)
		local best, bp, bd = math.huge, Vector3.zero, Vector3.new(0, 0, -1)
		local n = #path
		for i = 1, (if closed then n else n - 1) do
			local a = path[i]
			local b = path[(i % n) + 1]
			local A = Vector3.new(a.x, 0, a.z)
			local B = Vector3.new(b.x, 0, b.z)
			local d = B - A
			local L = d.Magnitude
			if L > 1e-3 then
				local u = math.clamp((Vector3.new(p.X, 0, p.Z) - A):Dot(d) / (L * L), 0, 1)
				local q = A + d * u
				local dist = (Vector3.new(p.X, 0, p.Z) - q).Magnitude
				if dist < best then
					best, bp, bd = dist, q, d / L
				end
			end
		end
		return best, bp, bd
	end

	local root = workspace:FindFirstChild("RacePreview_tracks2")
	CHS:SetWaypoint("Before tracks2 audit preview")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "RacePreview_tracks2"
	root.Parent = workspace
	local report = {}
	local totals = { gridOff = 0, gatesOff = 0, gateHits = 0, ringNarrow = 0, ringHits = 0, padBad = 0 }
	for _, id in ids do
		task.wait() -- (a frame between tracks: never freezes Studio)
		local track = tracks(id)
		TrackKit.clearCache(id)
		local R = TrackKit.resolve(track)
		local m = TrackKit.build(track, root)
		local lines = {}
		local P = paths[id]
		-- GRID
		local sf = R.cps[#R.cps]
		local gridWorst = 0
		local gridRows = {}
		for i, cf in R.grid do
			local d, _, dir = nearestOnPath(P.path, P.closed, cf.Position)
			local r = down(cf.Position, 4, 10)
			local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
			local ang = math.deg(math.acos(math.clamp(math.abs(look:Dot(dir)), -1, 1)))
			local behind = -(sf.cf:PointToObjectSpace(cf.Position)).Z
			gridWorst = math.max(gridWorst, d)
			table.insert(gridRows, string.format("%d:%.0f/%s/%.0fdeg/%+.0f", i, d, if isRoad(r) then "road" else surfName(r), ang, -behind))
		end
		totals.gridOff = math.max(totals.gridOff, gridWorst)
		table.insert(lines, string.format("grid worst %.0f off the line | %s", gridWorst, table.concat(gridRows, " ")))
		-- GATES
		local gateLines = {}
		local nOff, nHit = 0, 0
		for i, cp in R.cps do
			local g = m.Gates:FindFirstChild("Gate" .. i)
			local hitsAll = {}
			if g then
				for _, part in g:GetChildren() do
					if part:IsA("BasePart") then
						for _, h in overlaps(part, if part.Name == "Pylon" then 1.0 else nil) do
							table.insert(hitsAll, part.Name .. ">" .. h)
						end
					end
				end
			end
			local off, width, note = nil, nil, ""
			if cp.style ~= "Hoop" then
				local c = cp.cf.Position
				local right = cp.cf.RightVector
				off, width = roadAcross(c, Vector3.new(right.X, 0, right.Z).Unit)
				if off then
					local aw = (cp.arch and cp.arch.w) or cp.size.X
					local ax = (cp.arch and cp.arch.x) or 0
					note = string.format("road %.0f wide, gate %+.1f off its centre, box %.0f, arch %.0f%s", width, -(off :: number), cp.size.X, aw, if cp.arch and cp.arch.w then string.format(" (arch centre %+.1f off the road's)", ax - (off :: number)) else "")
					if math.abs(off :: number) > 2 then
						nOff += 1
					end
				else
					note = "not on a road (" .. surfName(down(c)) .. ")"
				end
			else
				note = "hoop-style"
			end
			if #hitsAll > 0 then
				nHit += 1
			end
			if #hitsAll > 0 or (off and math.abs(off :: number) > 2) or opts.all then
				table.insert(gateLines, string.format("  cp%d %s%s", i, note, if #hitsAll > 0 then " HITS " .. table.concat(hitsAll, ", ") else ""))
			end
		end
		-- start / finish arch
		for _, part in m.Start:GetDescendants() do
			if part:IsA("BasePart") and part.Parent and part.Parent:IsA("Model") and part.Parent.Name ~= "Grid" then
				local h = overlaps(part, if part.Name == "Pylon" or part.Name == "Line" then 1.0 else nil)
				if #h > 0 then
					nHit += 1
					table.insert(gateLines, "  " .. part.Parent.Name .. "." .. part.Name .. " HITS " .. table.concat(h, ", "))
				end
			end
		end
		totals.gatesOff += nOff
		totals.gateHits += nHit
		table.insert(lines, string.format("gates: %d off the road centre by >2, %d with drawn parts in map parts", nOff, nHit))
		for _, l in gateLines do
			table.insert(lines, l)
		end
		-- FEATURES
		for _, f in R.features do
			if f.kind == "Hoop" then
				local r = f.r or 14
				local c = f.cf.Position
				local right = Vector3.new(f.cf.RightVector.X, 0, f.cf.RightVector.Z)
				right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
				local foot = down(c, 2, 120)
				local off, width, y0 = roadAcross(c, right)
				local hb = (f.base and f.cf.Position.Y - f.base) or nil
				local s = string.format("  ring r %.0f, centre %.1f over %s", r, c.Y - (if foot then foot.Position.Y else c.Y), surfName(foot))
				if width then
					-- how much of the road width a chassis at CH counts in (the HoopZone test: inside r + Margin of the centre)
					local dy = (y0 :: number) + CH - c.Y
					local rr = r + 2
					local half = if math.abs(dy) < rr then math.sqrt(rr * rr - dy * dy) else 0
					local covered = math.min(half - math.abs(off :: number), width / 2)
					s ..= string.format(", road %.0f wide: counts %.0f of it", width, math.max(0, 2 * covered))
					if 2 * covered < width - 1 then
						totals.ringNarrow += 1
					end
				end
				local fm = nil
				for _, mm in m.Features:GetChildren() do
					local z = mm:FindFirstChild("HoopZone")
					if z and (z.Position - c).Magnitude < 0.01 then
						fm = mm
					end
				end
				local hits, feet = {}, 0
				if fm then
					local floorTop = if type(f.floor) == "number" then f.floor + 1.0 else nil
					for _, part in fm:GetChildren() do
						if part:IsA("BasePart") and part.Name ~= "HoopZone" then
							for _, h in overlaps(part, nil, floorTop) do
								table.insert(hits, h)
							end
							if floorTop and #overlaps(part, nil) > #overlaps(part, nil, floorTop) then
								feet += 1
							end
						end
					end
				end
				if feet > 0 then
					s ..= string.format(" (%d foot segments in the ground slab / kerb: on purpose)", feet)
				end
				if #hits > 0 then
					totals.ringHits += 1
					s ..= " HITS " .. table.concat(hits, ", ")
				end
				table.insert(lines, s)
			elseif f.kind == "Boost" then
				local size = f.size or Vector3.new(12, 0.12, 26)
				local worst, onRoad = 0, true
				for _, sx in { -0.45, 0, 0.45 } do
					for _, sz in { -0.45, 0, 0.45 } do
						local p = f.cf * Vector3.new(sx * size.X, 0, sz * size.Z)
						local r = down(p, 3, 10)
						if r then
							worst = math.max(worst, math.abs(r.Position.Y - p.Y))
							onRoad = onRoad and isRoad(r)
						else
							worst = 99
						end
					end
				end
				if worst > 0.15 or opts.all then
					totals.padBad += 1
					table.insert(lines, string.format("  boost at (%.0f, %.0f) off the surface by up to %.2f%s", f.cf.X, f.cf.Z, worst, if onRoad then "" else " (not all on road)"))
				end
			elseif f.kind == "Float" then
				local size: Vector3 = f.size
				local bottom = f.cf.Y - size.Y / 2
				local r = down(Vector3.new(f.cf.X, bottom, f.cf.Z), 2, 200)
				if opts.all then
					table.insert(lines, string.format("  float at (%.0f, %.0f): bottom %.1f over %s", f.cf.X, f.cf.Z, bottom - (if r then r.Position.Y else bottom), surfName(r)))
				end
			elseif f.kind == "Ramp" then
				local fm = m.Features:FindFirstChild("Ramp")
				if fm and fm:IsA("BasePart") then
					local h = overlaps(fm, 0.3)
					table.insert(lines, string.format("  ramp at (%.0f, %.0f)%s", f.cf.X, f.cf.Z, if #h > 0 then " HITS " .. table.concat(h, ", ") else " clear"))
				end
			end
		end
		table.insert(report, id .. string.format(" (parts %s)", tostring(m:GetAttribute("Parts"))) .. "\n" .. table.concat(lines, "\n"))
	end
	CHS:SetWaypoint("tracks2 audit preview built")
	if not opts.keep then
		root:Destroy()
		CHS:SetWaypoint("tracks2 audit preview removed")
	end
	return string.format("TOTAL grid worst %.0f off the line, %d gates off-centre, %d gates with clipping parts, %d rings narrower than their road, %d rings clipping, %d pads off the surface\n", totals.gridOff, totals.gatesOff, totals.gateHits, totals.ringNarrow, totals.ringHits, totals.padBad) .. table.concat(report, "\n")
end
