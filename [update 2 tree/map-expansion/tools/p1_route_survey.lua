-- p1_route_survey.lua (coordinator, 2026-11-24): THE REAL MAP ALONG EVERY CITY PED'S OWN ROUTE (edit mode, read only).
-- The user, told that 17 of 5,637 spot checks had a ped in a retaining wall or a kerb tree: "Yes, fix them".
-- For every ped of every city group: each walk / cross step of its route (ped.steps: p0 -> p1, the ped's own line with
-- its own sideways offset), a sample every STEP studs:
--   FLOOR   a ray down from 6 over the ped's level (40 long): what it stands on and how far that is from its level
--   BODY    a block 1.6 x 3.8 x 1.6 swept nowhere (GetPartBoundsInBox) from 1.9 to 5.7 over its level: any visible part
--           of the map standing where its body would be (a wall, a trunk, a pole, a sign, a prop, a building)
-- A sample is BAD when the floor is missing, more than 1.6 off, or something stands in the body box.
-- Samples are de-duplicated on a 2-stud grid. Modules from a CLONE of ReplicatedStorage.Shared.
-- Output (the read-back receiver): stage_readback\P1_survey.lua (+ _2 ..): tab-separated, one BAD sample a row:
--   group, ped id, step index, step kind, p0 x y z, p1 x y z, s along the step, sample x y z, why, floor name, floor d,
--   body part (full name under Map), body part's own size
-- and stage_readback\P1_survey_sum.lua: counts per group and per obstacle name. State: _G.P1S.
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local STEP = 5
local state = { finished = false }
_G.P1S = state
task.spawn(function()
	local sum = {}
	local tmp = Instance.new("Folder")
	tmp.Name = "P1SurveyTmp"
	tmp.Parent = game:GetService("ServerStorage")
	local ok, err = pcall(function()
		local Shared = RS.Shared:Clone()
		Shared.Parent = tmp
		-- (2026-11-24, third version) _G.P1S_WALKS = a path under the project root: THAT PedWalks is surveyed in the
		-- clone, so a staged file can be judged BEFORE it is pushed (the place's own scripts are not touched)
		local staged = _G.P1S_WALKS
		_G.P1S_WALKS = nil
		if type(staged) == "string" then
			local enc = string.gsub(staged, "[%[%] \\]", { ["["] = "%5B", ["]"] = "%5D", [" "] = "%20", ["\\"] = "/" })
			local src = string.gsub(HttpService:GetAsync("http://127.0.0.1:58761/" .. enc, true), "\r", "")
			Shared.PedWalks.Source = src
			table.insert(sum, "SURVEYED: the staged " .. staged .. " (" .. #src .. " chars), not the place's PedWalks")
		end
		local RN = require(Shared.RoadNetwork)
		local Traffic = require(Shared.Traffic)
		local PedConfig = require(Shared.PedConfig)
		local Peds = require(Shared.Peds)
		local tplan = Traffic.inflate(RN, Traffic.build(RN))
		local plan = Peds.build(RN, tplan)
		local cam = Vector3.zero
		for _ = 1, 40 do
			if not Peds.pending(plan, cam, nil) then
				break
			end
			Peds.grow(plan, RN, tplan, cam, nil, 0.004)
		end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { workspace.Map }
		local rows = { "group\tped\tstep\tkind\tp0x\tp0y\tp0z\tp1x\tp1y\tp1z\ts\tx\ty\tz\twhy\tfloor\tfloord\tbody\tbodysize" }
		local probe = Instance.new("Part")
		probe.Name = "P1SurveyProbe"
		probe.Anchored, probe.CanCollide, probe.CanTouch, probe.CanQuery, probe.Transparency = true, false, false, false, 1
		probe.Size = Vector3.new(1.6, 3.8, 1.6)
		probe.Parent = workspace
		state.probe = probe
		local seen: { [string]: boolean } = {}
		local per: { [string]: any } = {}
		local obst: { [string]: number } = {}
		local n = 0
		local function f1(v: number): string
			return string.format("%.1f", v)
		end
		for _, ped in plan.peds do
			local g = Peds.groupOf(ped.id)
			if type(g) ~= "table" then
				continue -- (Downtown / Uptown: not this job's)
			end
			local gname = tostring(g.name)
			local p = per[gname]
			if not p then
				p = { peds = 0, samples = 0, bad = 0, floor = 0, body = 0, miss = 0, badPeds = 0 }
				per[gname] = p
			end
			p.peds += 1
			local pedBad = false
			for si, st in ped.steps do
				if st.kind == "rest" or not st.p1 then
					continue
				end
				local p0: Vector3, p1: Vector3 = st.p0, st.p1
				local len = (p1 - p0).Magnitude
				local steps = math.max(1, math.ceil(len / STEP))
				for i = 0, steps do
					local at = p0:Lerp(p1, i / steps)
					local key = gname .. ":" .. math.floor(at.X / 2) .. ":" .. math.floor(at.Z / 2) .. ":" .. math.floor(at.Y / 2)
					if seen[key] then
						continue
					end
					seen[key] = true
					n += 1
					if n % 600 == 0 then
						task.wait()
					end
					p.samples += 1
					local why = {}
					local fname, fd = "-", 0
					local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), rp)
					if not hit then
						table.insert(why, "nofloor")
						p.miss += 1
					else
						fname, fd = hit.Instance.Name, hit.Position.Y - at.Y
						if math.abs(fd) > 1.6 then
							table.insert(why, "floor")
							p.floor += 1
						end
					end
					local bodyName, bodySize = "-", "-"
					if st.kind ~= "cross" or true then
						local parts = workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 3.8, 0)), Vector3.new(1.6, 3.8, 1.6), op)
						for _, part in parts do
							if part.Transparency < 0.95 and part.Size.Magnitude > 0.6 then
								-- (a true shape test for the common shapes: the box test is by bounds)
								local okIn = true
								local lp = part.CFrame:PointToObjectSpace(at + Vector3.new(0, 3.8, 0))
								local h = part.Size / 2
								if math.abs(lp.X) > h.X + 0.8 or math.abs(lp.Y) > h.Y + 1.9 or math.abs(lp.Z) > h.Z + 0.8 then
									okIn = false
								end
								if okIn then
									-- (2026-11-24, second version) THE TRUE SHAPE: a probe block the size of a body against the
									-- part's own collision shape (a pine's "Trunk" mesh box is 12 across, its trunk 3)
									probe.CFrame = CFrame.new(at + Vector3.new(0, 3.8, 0))
									local real = false
									for _, q in workspace:GetPartsInPart(probe, op) do
										if q == part then
											real = true
											break
										end
									end
									if not real then
										p.near = (p.near or 0) + 1
										continue
									end
									bodyName = string.gsub(part:GetFullName(), "^Workspace%.Map%.", "")
									bodySize = f1(part.Size.X) .. "x" .. f1(part.Size.Y) .. "x" .. f1(part.Size.Z)
									table.insert(why, "body")
									p.body += 1
									local short = part.Name .. " (" .. (part.Parent and part.Parent.Name or "?") .. ")"
									obst[gname .. " | " .. short] = (obst[gname .. " | " .. short] or 0) + 1
									break
								end
							end
						end
					end
					if #why > 0 then
						p.bad += 1
						pedBad = true
						table.insert(rows, table.concat({
							gname, tostring(ped.id), tostring(si), tostring(st.kind), f1(p0.X), f1(p0.Y), f1(p0.Z), f1(p1.X), f1(p1.Y), f1(p1.Z),
							f1(len * i / steps), f1(at.X), f1(at.Y), f1(at.Z), table.concat(why, "+"), fname, string.format("%.2f", fd), bodyName, bodySize,
						}, "\t"))
					end
				end
			end
			if pedBad then
				p.badPeds += 1
			end
		end
		for gname, p in per do
			table.insert(sum, string.format("%s: %d peds (%d with a bad sample), %d samples, %d bad: floor off %d, no floor %d, something in the body %d (by its true shape; only near by its box: %d)", gname, p.peds, p.badPeds, p.samples, p.bad, p.floor, p.miss, p.body, p.near or 0))
		end
		table.sort(sum)
		local ol = {}
		for k, v in obst do
			table.insert(ol, { k, v })
		end
		table.sort(ol, function(a, b)
			return a[2] > b[2]
		end)
		table.insert(sum, "what stands in a body, by city | part (parent): samples")
		for i = 1, math.min(#ol, 80) do
			table.insert(sum, "  " .. ol[i][1] .. ": " .. ol[i][2])
		end
		-- the rows, in posts under 800 KB
		local text = table.concat(rows, "\n")
		local i, k = 1, 0
		while i <= #text do
			local j = math.min(#text, i + 800000)
			if j < #text then
				local cut = string.find(string.sub(text, i, j), "\n[^\n]*$")
				if cut then
					j = i + cut - 1
				end
			end
			k += 1
			HttpService:PostAsync("http://127.0.0.1:58763/save/P1_survey" .. (k > 1 and ("_" .. k) or ""), string.sub(text, i, j), Enum.HttpContentType.TextPlain, false)
			i = j + 1
		end
		table.insert(sum, 1, (#rows - 1) .. " bad samples in " .. k .. " file(s); step " .. STEP .. " studs")
	end)
	if not ok then
		table.insert(sum, "ERROR " .. tostring(err))
	end
	tmp:Destroy()
	if state.probe then
		state.probe:Destroy()
		state.probe = nil
	end
	state.text = table.concat(sum, "\n")
	state.finished = true
	pcall(function()
		HttpService:PostAsync("http://127.0.0.1:58763/save/P1_survey_sum", state.text, Enum.HttpContentType.TextPlain, false)
	end)
end)
return "started"
