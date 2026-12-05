-- city agent: edit-mode previews of the ground race routes (races.rbxl only), built by the real TrackKit into
-- workspace.RacePreview_city, between undo waypoints. Nothing stays: run action "destroy" before finishing.
--   local HS = game:GetService("HttpService")
--   local P = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/city_preview.lua", true))()
--   P({ action = "build", ids = { "CityRing" } })   -- track tables from src/ (HTTP), TrackKit from a fresh clone
--   P({ action = "destroy" })
-- TrackKit is required from a clone of ReplicatedStorage.Shared made inside the preview folder (an edit-mode require of
-- the original can hand back a copy cached before the sky agent's last push); the clone goes with the folder.
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local IDS = { "CityDowntown", "CityRing", "CityCoast", "CityUptown", "CityIndustry", "CityPark", "CityViaduct" }

return function(opts: any?)
	opts = opts or {}
	if game.PlaceId ~= 0 or not string.find(string.lower(game.Name), "races", 1, true) then
		return "REFUSED: not the races.rbxl local copy"
	end
	local action = opts.action or "build"
	if action == "destroy" then
		local f = workspace:FindFirstChild("RacePreview_city")
		if not f then
			return "nothing to destroy"
		end
		CHS:SetWaypoint("Before city preview destroy")
		f:Destroy()
		CHS:SetWaypoint("City preview destroyed")
		return "RacePreview_city destroyed"
	end
	if action == "clear" then
		-- every route model and line out of the preview folder (the Shared clone stays for the next build)
		local root = workspace:FindFirstChild("RacePreview_city")
		if root then
			CHS:SetWaypoint("Before city preview clear")
			for _, c in root:GetChildren() do
				if c.Name ~= "_SharedClone" then
					c:Destroy()
				end
			end
			CHS:SetWaypoint("City preview cleared")
		end
		return "cleared"
	end
	if action == "lines" then
		-- the route lines (tools/city_paths.json) as thin orange strips 3 over the road, for top-view screenshots only
		local root = workspace:FindFirstChild("RacePreview_city")
		if not root then
			return "build first"
		end
		CHS:SetWaypoint("Before city preview lines")
		local paths = HS:JSONDecode(HS:GetAsync(BASE .. "tools/city_paths.json", true))
		local n = 0
		for _, id in opts.ids or IDS do
			local P = paths[id]
			local old = root:FindFirstChild(id .. "_Line")
			if old then
				old:Destroy()
			end
			if P then
				local m = Instance.new("Model")
				m.Name = id .. "_Line"
				local pts = P.path
				local last = if P.closed then #pts else #pts - 1
				for k = 1, last do
					local a, b = pts[k], pts[(k % #pts) + 1]
					local A = Vector3.new(a.x, a.y + 3, a.z)
					local B = Vector3.new(b.x, b.y + 3, b.z)
					if a.feature and b.feature then
						continue
					end
					local L = (B - A).Magnitude
					if L > 0.5 then
						local p = Instance.new("Part")
						p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
						p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
						p.Material = Enum.Material.SmoothPlastic
						p.Color = Color3.fromRGB(255, 120, 20)
						p.Size = Vector3.new(opts.width or 6, 0.4, L + (opts.width or 6) * 0.5)
						p.CFrame = CFrame.lookAt((A + B) / 2, B)
						p.Name = "RouteLine"
						p.Parent = m
						n += 1
					end
				end
				m.Parent = root
			end
		end
		CHS:SetWaypoint("City preview lines")
		return "route lines: " .. n .. " strips"
	end
	CHS:SetWaypoint("Before city preview build")
	local root = workspace:FindFirstChild("RacePreview_city")
	if not root then
		root = Instance.new("Folder")
		root.Name = "RacePreview_city"
		root.Parent = workspace
	end
	local lib = root:FindFirstChild("_SharedClone")
	if not lib then
		lib = RS.Shared:Clone()
		lib.Name = "_SharedClone"
		lib.Parent = root
	end
	local TrackKit = require((lib :: any).Race.TrackKit)
	local out = {}
	for _, id in opts.ids or IDS do
		local old = root:FindFirstChild(id)
		if old then
			old:Destroy()
		end
		local src = HS:GetAsync(BASE .. "src/ReplicatedStorage/Shared/Race/Tracks/" .. id .. ".lua", true)
		local fn = loadstring(src, "=" .. id)
		local track = fn and fn()
		if type(track) ~= "table" then
			table.insert(out, id .. ": did not load")
			continue
		end
		local t0 = os.clock()
		local okR, res = pcall(TrackKit.resolve, track)
		local t1 = os.clock()
		local okB, model = pcall(TrackKit.build, track, root)
		local t2 = os.clock()
		if not okR or not okB then
			table.insert(out, id .. ": " .. (if okR then "build failed: " .. tostring(model) else "resolve failed: " .. tostring(res)))
			continue
		end
		local parts, solid, shadow, touch = 0, 0, 0, 0
		for _, d in (model :: Model):GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				if d.CanCollide then
					solid += 1
				end
				if d.CastShadow then
					shadow += 1
				end
				if d.CanTouch then
					touch += 1
				end
			end
		end
		table.insert(out, string.format("%s: resolve %.0f ms, build %.0f ms, %d parts (%d collidable, %d cast shadow, %d CanTouch), %d gates, length %.0f", id, (t1 - t0) * 1000, (t2 - t1) * 1000, parts, solid, shadow, touch, #res.cps, res.length or -1))
	end
	CHS:SetWaypoint("City preview built")
	return table.concat(out, "\n")
end
