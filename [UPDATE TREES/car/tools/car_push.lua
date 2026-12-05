-- [UPDATE TREES/car/tools/car_push.lua: compare-and-swap push of the new car's scripts into the LOCAL copy only (car model.rbxl). Never the live game's place.
-- Writes only where Studio's copy still matches pre_push\ (what the local copy held before the first push), pre_v5\ (the fifth version), pre_v6\ (the sixth), the disk's
-- current file (nothing to do) or the last push of this Studio run.
-- push({ Visuals = true, RoadsterGeometry = true }) etc. (with no list a Config that already has the new wheels' row reads as changed).
--   return assert(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/car/tools/car_push.lua?x="..os.clock(), true)))()({ ... })
-- Config isn't kept in the car folder: pre_push\Config.lua with the Gloss Black row swapped (the new wheels) and, since 2026-11-05, the new car's pace (Config.NewCar).
-- AirFlowFxController (2026-11-05) is a new ModuleScript under Controllers: made if missing.
return function(only)
	local HS = game:GetService("HttpService")
	local SES = game:GetService("ScriptEditorService")
	local CHS = game:GetService("ChangeHistoryService")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/car/"
	assert(game.Name == "car model.rbxl" and game.PlaceId == 0, "not the local copy: " .. game.Name)
	local function get(url)
		local ok, text = pcall(HS.GetAsync, HS, BASE .. url .. "?x=" .. os.clock(), true)
		return if ok then (string.gsub(text, "\r", "")) else nil
	end
	local function norm(s)
		return (string.gsub(s, "\r", ""))
	end
	local function swap(text, old, new, what, out)
		local i, j = string.find(text, old, 1, true)
		if not i then
			table.insert(out, "SKIP, no " .. what)
			return nil
		end
		return string.sub(text, 1, i - 1) .. new .. string.sub(text, j + 1)
	end
	local RS = game:GetService("ReplicatedStorage")
	local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Controllers
	local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
	local OLD_ROW = [[		{ id = "Black", name = "Gloss Black", color = { 24, 25, 28 }, rarity = "Common", cost = 1800, crate = true, material = "SmoothPlastic", reflectance = 0.1 },]]
	local NEW_ROW = [[		-- (2026-11-03, the Blender wheel: was { 24, 25, 28 } SmoothPlastic 0.1, which mirrors the sky: on the new disc it
		-- read teal. Metal stays black; a shade lighter than the bars, so they still show)
		{ id = "Black", name = "Gloss Black", color = { 40, 42, 47 }, rarity = "Common", cost = 1800, crate = true, material = "Metal", reflectance = 0.14 },]]
	local OLD_STATS = [[	local topSpeed = 120 + speed * 8 + (es.top or 0) + bonus
	local accel = 38 + speed * 3 + (es.accel or 0)]]
	local NEW_STATS = [[	-- x Config.NewCar on the whole top speed and acceleration, upgrades and engines included (the Aurora pass's +10 MPH stays exactly that, on top)
	local topSpeed = (120 + speed * 8 + (es.top or 0)) * Config.NewCar.Top + bonus
	local accel = (38 + speed * 3 + (es.accel or 0)) * Config.NewCar.Accel]]
	local OLD_HEAD = [[-- Every per-level number the car uses. DriveConfig holds the base feel; these are]]
	local PREV_HEAD = [[-- The new car's pace against the old car's (2026-11-05, user: "make this car a little faster than the other but make it excellerate much much faster"):
-- Top x the top speed (stock 120 -> 130 studs/s, 108 -> 117 MPH; maxed with Hyper 180 -> 194), Accel x the acceleration (the motor's torque through
-- AChassis/Tune: the stock launch 70 -> 175 studs/s^2, as much as the tyres hold; the garage's 0-60 reads it). 1 and 1 = the old car. Police speeds
-- (ChaseConfig) don't follow: cops are as fast as before.
Config.NewCar = { Top = 1.08, Accel = 2.5 }

-- Every per-level number the car uses. DriveConfig holds the base feel; these are]]
	-- (2026-11-06, user: "make the car top speed too slightly faster too": Top 1.08 -> 1.13; PREV_HEAD above is the 11-05 one, which Studio may still hold)
	local NEW_HEAD = [[-- The new car's pace against the old car's (2026-11-05, user: "make this car a little faster than the other but make it excellerate much much faster";
-- 2026-11-06, "make the car top speed too slightly faster too": Top 1.08 -> 1.13):
-- Top x the top speed (stock 120 -> 135.6 studs/s, 108 -> 122 MPH; maxed with Hyper 180 -> 203), Accel x the acceleration (the motor's torque through
-- AChassis/Tune: the stock launch 70 -> 175 studs/s^2, as much as the tyres hold; the garage's 0-60 reads it). 1 and 1 = the old car. Police speeds
-- (ChaseConfig) don't follow: cops are as fast as before.
Config.NewCar = { Top = 1.13, Accel = 2.5 }

-- Every per-level number the car uses. DriveConfig holds the base feel; these are]]
	local list = {
		{ s = RS.Shared.Visuals, name = "Visuals", file = "src/Shared/Visuals.lua" },
		{ s = RS.Shared.RoadsterGeometry, name = "RoadsterGeometry", file = "src/Shared/RoadsterGeometry.lua" },
		{ s = Controllers.CarVisualController, name = "CarVisualController", file = "src/Client/Controllers/CarVisualController.lua" },
		{ s = Controllers.CosmeticFxController, name = "CosmeticFxController", file = "src/Client/Controllers/CosmeticFxController.lua" },
		{ s = Controllers:FindFirstChild("AirFlowFxController"), name = "AirFlowFxController", file = "src/Client/Controllers/AirFlowFxController.lua", new = true },
		{ s = RS.Shared.Config, name = "Config" },
		-- 2026-11-06 (the shop's wing loop and solid display glass): the shop's UI scripts, and WingLoop (new, under UI)
		{ s = UI:FindFirstChild("ItemVisual"), name = "ItemVisual", file = "src/Client/UI/ItemVisual.lua" },
		{ s = UI:FindFirstChild("ItemPreview"), name = "ItemPreview", file = "src/Client/UI/ItemPreview.lua" },
		{ s = UI:FindFirstChild("WingLoop"), name = "WingLoop", file = "src/Client/UI/WingLoop.lua", new = true, parent = UI },
		-- 2026-11-06 (the eleventh version's whole glass): the shop's door loop swaps it for the cut pieces while the doors are open
		{ s = UI:FindFirstChild("DoorLoop"), name = "DoorLoop", file = "src/Client/UI/DoorLoop.lua" },
		-- 2026-11-06, the fourteenth round (user: "make this car model hit cars twice as far"): the local copy's own traffic scripts (pre_v14\ = Studio's copies before it)
		{ s = Controllers:FindFirstChild("TrafficController"), name = "TrafficController", file = "src/Client/Controllers/TrafficController.lua" },
		{ s = RS.Shared:FindFirstChild("ChaseConfig"), name = "ChaseConfig", file = "src/Shared/ChaseConfig.lua" },
	}
	_G.__carPushed = _G.__carPushed or {}
	local out, jobs = {}, {}
	for _, w in ipairs(list) do
		if not only or only[w.name] then
			local new
			if w.name == "Config" then
				local pre = get("pre_push/Config.lua")
				local withRow = pre and swap(pre, OLD_ROW, NEW_ROW, "Gloss Black row in pre_push Config", out)
				local withStats = withRow and swap(withRow, OLD_STATS, NEW_STATS, "stats lines in Config", out)
				new = withStats and swap(withStats, OLD_HEAD, NEW_HEAD, "stats header in Config", out)
				local prevNew = withStats and swap(withStats, OLD_HEAD, PREV_HEAD, "the 11-05 stats header in Config", out)
				local now = norm(w.s.Source)
				if new and now ~= pre and now ~= withRow and now ~= new and now ~= prevNew and now ~= _G.__carPushed[w.name] then
					table.insert(out, "SKIP, Studio's copy changed: Config (" .. #now .. ")")
					new = nil
				end
			else
				new = get(w.file)
				if not new then
					table.insert(out, "SKIP, no file " .. w.file)
				elseif w.s then
					local now = norm(w.s.Source)
					local ok = now == new or now == _G.__carPushed[w.name]
					for _, dir in ipairs({ "pre_push/", "pre_v5/", "pre_v6/", "pre_v7/", "pre_v8/", "pre_v10/", "pre_v11/", "pre_v12/", "pre_v13/", "pre_v14/" }) do
						ok = ok or now == get(dir .. w.name .. ".lua")
					end
					if not ok then
						table.insert(out, "SKIP, Studio's copy changed: " .. w.name .. " (" .. #now .. ")")
						new = nil
					end
				elseif not w.new then
					table.insert(out, "SKIP, missing in Studio: " .. w.name)
					new = nil
				end
			end
			if new then
				local fn, err = loadstring(new, "=" .. w.name)
				if not fn then
					table.insert(out, "SKIP, does not compile: " .. w.name .. " " .. tostring(err))
				else
					table.insert(jobs, { w = w, new = new })
				end
			end
		end
	end
	if #out > 0 then
		return "NOTHING WRITTEN\n" .. table.concat(out, "\n")
	end
	CHS:SetWaypoint("Before new car push")
	for _, j in ipairs(jobs) do
		local s = j.w.s
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = j.w.name
			s.Parent = j.w.parent or Controllers
			j.w.s = s
			table.insert(out, "made " .. j.w.name)
		end
		if norm(s.Source) == j.new then
			table.insert(out, "same " .. j.w.name)
		else
			SES:UpdateSourceAsync(s, function()
				return j.new
			end)
			table.insert(out, "wrote " .. j.w.name .. " (" .. #j.new .. ")")
		end
		_G.__carPushed[j.w.name] = j.new
	end
	CHS:SetWaypoint("New car push")
	return table.concat(out, "\n")
end
