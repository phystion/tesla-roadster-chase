-- maps-server/tools/traffic_try.lua: scan THIS map's roads at a spacing, then solve the game's traffic plan on them (edit mode,
-- the INSTALLED Shared modules, cloned so each try is a fresh require). Result in _G.TRAFFIC_TRY (a string) when done.
--   run({ cell = 24, spacing = 150, speed = 60, keep = true })   keep = leave MapsMap / MapsRoads as written by this try
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5Bupdate%202%20tree/maps-server/"

return function(opts: any)
	_G.TRAFFIC_TRY = nil
	task.spawn(function()
		local out = {}
		local ok, err = xpcall(function()
			if opts.scan ~= false then
				local scan = loadstring(HS:GetAsync(BASE .. "tools/mapscan.lua?t=" .. os.clock(), true))()
				scan({ mode = "scan", cell = opts.cell, spacing = opts.spacing, speed = opts.speed, all = opts.all, kind = opts.kind, deadEnds = opts.deadEnds, cars = opts.cars, minWidth = opts.minWidth, maxWidth = opts.maxWidth, fill = opts.fill, map = opts.map })
				while not _G.MAPS_SCAN.done do
					task.wait(0.3)
				end
				table.insert(out, _G.MAPS_SCAN.out[#_G.MAPS_SCAN.out - 1] or "?")
			end
			local old = game:GetService("CoreGui"):FindFirstChild("ClaudeSharedTry")
			if old then
				old:Destroy()
			end
			local copy = RS.Shared:Clone()
			copy.Name = "ClaudeSharedTry" .. tostring(math.floor(os.clock() * 1000))
			-- (every module of the copy asks the COPY's MapsServer, not the place's: Studio's edit session keeps the place's
			-- modules as they were first required, so a MapsServer changed since would be the old one)
			local real = 'game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")'
			local mine = 'game:GetService("CoreGui"):WaitForChild("' .. copy.Name .. '"):WaitForChild("MapsServer")'
			for _, d in copy:GetDescendants() do
				if d:IsA("ModuleScript") and string.find(d.Source, real, 1, true) then
					d.Source = (string.gsub(d.Source, (string.gsub(real, "[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0")), (string.gsub(mine, "%%", "%%%%"))))
				end
			end
			copy.Parent = game:GetService("CoreGui")
			local RN = require(copy.RoadNetwork) :: any
			if opts.conflicts then
				(require(copy.ChaseConfig) :: any).Traffic.ConflictGap = 7.8 -- (the main game's rule: routes may not cross at the same moment)
			end
			local Traffic = require(copy.Traffic) :: any
			local t0 = os.clock()
			local wire, info = Traffic.build(RN, 1)
			local plan = Traffic.inflate(RN, wire)
			table.insert(out, ("build %.1f s: cars %s, tours %s, dropped tours %s (share %.2f), conflicts %s, lanes %s, stop signs %s, attempt %s"):format(
				os.clock() - t0, tostring(plan and plan.cars and #plan.cars), tostring(info.tours), tostring(info.droppedTours), tonumber(info.droppedShare) or -1,
				tostring(info.conflicts), tostring(info.lanes), tostring(info.stopSigns), tostring(info.attempt)) .. " forced turns " .. tostring(info.forcedTurns) .. " mismatches " .. tostring(info.mismatches))
			-- WHERE THE CARS ARE (the user: "the cars arent driving on the ground always and within the roads ... they are clipping
			-- through walls"): `samples` car poses at random moments of the plan, each tested against the real map: the ground
			-- under its wheels (a ray down: within 1 stud = on the ground; none within 8 = over nothing), and anything solid in
			-- its box (rays 2 studs up: 4.5 to each side, 9 ahead, 9 behind = in a wall)
			if plan and plan.cars and #plan.cars > 0 then
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.RespectCanCollide = true
				rp.FilterDescendantsInstances = { workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("MapsSpawns") or workspace.Terrain }
				local rng = Random.new(7)
				local N = tonumber(opts.samples) or 3000
				local on, off, none, wall, worst = 0, 0, 0, 0, 0
				local bad = {}
				for i = 1, N do
					local car = plan.cars[rng:NextInteger(1, #plan.cars)]
					local cf = Traffic.at(car, rng:NextNumber() * 3600)
					local p0 = cf.Position
					local g = workspace:Raycast(p0 + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rp)
					if not g then
						none += 1
						if #bad < 6 then
							table.insert(bad, string.format("nothing under (%.0f, %.0f, %.0f)", p0.X, p0.Y, p0.Z))
						end
					else
						local dy = math.abs(g.Position.Y - p0.Y)
						worst = math.max(worst, dy)
						if dy <= 1 then
							on += 1
						else
							off += 1
							if #bad < 6 then
								table.insert(bad, string.format("%.1f off the ground at (%.0f, %.0f, %.0f)", g.Position.Y - p0.Y, p0.X, p0.Y, p0.Z))
							end
						end
					end
					local c = p0 + Vector3.new(0, 2, 0)
					local hit = workspace:Raycast(c, cf.RightVector * 4.5, rp) or workspace:Raycast(c, -cf.RightVector * 4.5, rp)
						or workspace:Raycast(c, cf.LookVector * 9, rp) or workspace:Raycast(c, -cf.LookVector * 9, rp)
					if hit then
						wall += 1
					end
					if i % 500 == 0 then
						task.wait()
					end
				end
				table.insert(out, ("%d car poses: on the ground %.1f %%, off it %.1f %% (worst %.1f studs), over nothing %.1f %%, in a wall %.1f %%"):format(
					N, on / N * 100, off / N * 100, worst, none / N * 100, wall / N * 100))
				if #bad > 0 then
					table.insert(out, "  e.g. " .. table.concat(bad, "; "))
				end
			end
			copy:Destroy()
		end, function(e)
			return tostring(e) .. "\n" .. debug.traceback()
		end)
		if not ok then
			table.insert(out, "ERROR " .. tostring(err))
		end
		_G.TRAFFIC_TRY = table.concat(out, "\n")
	end)
	return "started"
end
