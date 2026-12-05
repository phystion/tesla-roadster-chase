-- The film against the REAL map, by code, in edit mode on the real parts (nothing changed, no test). For every shot, every 0.1 s:
--   lens: is the camera inside something?  view: is what the shot is about (the Roadster, the cruisers, the people) hidden from the camera by something real?
--   cars: does a car's box go through something real (a pole, a tree, a wall)?
-- And which of the map's buildings the film can see at all, so Config.FilmSet copies no more than it needs. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/set_check.lua", true))()({ post = "http://127.0.0.1:58799/set_check.json" })
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/AdminAbuse/"
local function source(name)
	return (string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), "\r", ""))
end

-- Catmull-Rom on a table of keys { t, ... }: a plain line is plenty for this check
local function at(keys, u, n)
	if u <= keys[1][1] then
		return keys[1]
	end
	for i = 2, #keys do
		if u <= keys[i][1] then
			local a, b = keys[i - 1], keys[i]
			local k = (u - a[1]) / math.max(b[1] - a[1], 1e-6)
			local out = { u }
			for j = 2, n or #a do
				out[j] = (a[j] or 0) + ((b[j] or a[j] or 0) - (a[j] or 0)) * k
			end
			return out
		end
	end
	return keys[#keys]
end

local function carCF(k)
	return CFrame.new(k[2], k[5] or 0, k[3]) * CFrame.Angles(0, math.rad(k[4] or 0), 0) * CFrame.Angles(math.rad(k[6] or 0), 0, math.rad(k[7] or 0))
end

return function(opts)
	opts = opts or {}
	local Shots = assert(loadstring(source("CineShots"), "CineShots"))()
	local map = workspace.Map
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	params.IgnoreWater = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { map }

	-- the buildings and other big things, each by its own box
	local items = {}
	for _, path in { "Downtown/Buildings", "Uptown/Buildings", "Downtown/ParkingGarage", "Downtown/Alley", "Downtown/PoliceHQ", "Venue", "Upgrade/TuningShop", "Home/HomeLot" } do
		local f = map
		for _, n in string.split(path, "/") do
			f = f and f:FindFirstChild(n)
		end
		if f then
			local list = if f:IsA("Folder") then f:GetChildren() else { f }
			for _, m in list do
				if m:IsA("Model") then
					local cf, size = m:GetBoundingBox()
					local parts = 0
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							parts += 1
						end
					end
					table.insert(items, { m = m, cf = cf, size = size, name = m.Name, parts = parts, seen = 0, near = math.huge, shots = {} })
				end
			end
		end
	end

	local report = { lens = {}, view = {}, cars = {}, perShot = {} }
	local function note(list, text)
		if #list < 400 then
			table.insert(list, text)
		end
	end
	local function hitName(inst)
		local n = inst.Name
		local p = inst.Parent
		while p and p ~= map do
			if p:IsA("Model") or p:IsA("Folder") then
				n = p.Name .. "/" .. n
				if #n > 40 then
					break
				end
			end
			p = p.Parent
		end
		return n
	end

	local rays = 0
	for _, shot in Shots.List do
		if opts.only and shot.id ~= opts.only then
			continue
		end
		local place = Shots.placeCF(shot.place)
		local stats = { lens = 0, view = 0, cars = 0, frames = 0 }
		local u = 0
		while u <= shot.len do
			stats.frames += 1
			-- the hero
			local heroCF
			if shot.hero == "flip" or shot.hero == "land" then
				local t = shot.t + u
				heroCF = if shot.hero == "flip" then Shots.flipPose(t) else Shots.landPose(t)
			elseif shot.hero then
				heroCF = carCF(at(shot.hero, u))
			end
			-- the camera
			local eye, look, fov
			if shot.camChase and heroCF then
				local k = at(shot.cam, u)
				eye = (heroCF * CFrame.new(0, k[3], k[2])).Position
				look = (heroCF.Position + Vector3.new(0, k[5] or 0, 0) + heroCF.LookVector * (k[4] or 0)) - eye
				fov = k[8] or 60
			elseif shot.camIn and heroCF then
				local k = at(shot.cam, u)
				local base = heroCF
				if shot.camHead then
					base = heroCF * CFrame.new(-1.3, 3.4, 1.2)
				end
				eye = (base * CFrame.new(k[2], k[3], k[4])).Position
				look = (base * CFrame.new(k[5], k[6], k[7])).Position - eye
				fov = k[8]
			else
				local k = at(shot.cam, u)
				eye = Vector3.new(k[2], k[3], k[4])
				look = Vector3.new(k[5], k[6], k[7]) - eye
				fov = k[8]
			end
			local worldEye = place * eye
			local worldLook = place:VectorToWorldSpace(look).Unit
			-- lens inside something?
			if not shot.camIn then
				local parts = workspace:GetPartBoundsInBox(CFrame.new(worldEye), Vector3.new(0.6, 0.6, 0.6), overlap)
				for _, p in parts do
					if p.Transparency < 1 and p.Name ~= "Asphalt" then
						stats.lens += 1
						note(report.lens, string.format("%s %.1f lens in %s", shot.id, u, hitName(p)))
						break
					end
				end
			end
			-- the subjects hidden?
			if not shot.camIn then
				local subjects = {}
				if heroCF then
					table.insert(subjects, { "hero", heroCF.Position + Vector3.new(0, 2, 0) })
				end
				for i, keys in shot.cops or {} do
					local k = at(keys, u)
					table.insert(subjects, { "cop" .. i, Vector3.new(k[2], (k[5] or 0) + 2.5, k[3]) })
				end
				for name, keys in shot.people or {} do
					local k = at(keys, u)
					table.insert(subjects, { name, Vector3.new(k[2], 4, k[3]) })
				end
				for _, s in subjects do
					local to = place * s[2]
					local d = to - worldEye
					-- only if it's in the picture
					if d.Unit:Dot(worldLook) > math.cos(math.rad(math.min(fov * 1.1, 80))) then
						rays += 1
						local r = workspace:Raycast(worldEye, d, params)
						if r and r.Instance.Transparency < 1 then
							stats.view += 1
							note(report.view, string.format("%s %.1f %s hidden by %s at %.0f of %.0f", shot.id, u, s[1], hitName(r.Instance), r.Distance, d.Magnitude))
						end
					end
				end
			end
			-- cars through something?
			local function carBox(name, cf)
				local w = place * cf * CFrame.new(0, 2.6, 0)
				local parts = workspace:GetPartBoundsInBox(w, Vector3.new(6.6, 3, 14), overlap)
				for _, p in parts do
					if p.Transparency < 1 and p.CanCollide and p.Size.Y > 1.2 then
						stats.cars += 1
						note(report.cars, string.format("%s %.1f %s through %s (%.0f,%.0f)", shot.id, u, name, hitName(p), p.Position.X, p.Position.Z))
						break
					end
				end
			end
			if heroCF and not (shot.hero == "flip" or shot.hero == "land") then
				carBox("hero", heroCF)
			end
			for i, keys in shot.cops or {} do
				local k = at(keys, u)
				carBox("cop" .. i, carCF(k))
			end
			-- which buildings the picture holds
			local halfV = math.rad(fov / 2)
			local tanH = math.tan(halfV) * 16 / 9 * 1.1
			local tanV = math.tan(halfV)
			local camCF = CFrame.lookAt(worldEye, worldEye + worldLook)
			for _, item in items do
				local c, s = item.cf, item.size / 2
				local any = false
				for _, q in { { 0, 0, 0 }, { 1, -0.6, 1 }, { -1, -0.6, 1 }, { 1, -0.6, -1 }, { -1, -0.6, -1 }, { 1, 0.5, 1 }, { -1, 0.5, 1 }, { 1, 0.5, -1 }, { -1, 0.5, -1 }, { 0, -0.6, 1 }, { 0, -0.6, -1 }, { 1, -0.6, 0 }, { -1, -0.6, 0 } } do
					local w = c * Vector3.new(q[1] * s.X * 0.95, q[2] * s.Y, q[3] * s.Z * 0.95)
					local v = camCF:PointToObjectSpace(w)
					if v.Z < -1 and math.abs(v.X) < -v.Z * tanH and math.abs(v.Y) < -v.Z * tanV then
						-- something real in front of it?
						rays += 1
						local r = workspace:Raycast(worldEye, (w - worldEye) * 0.995, params)
						if not r or r.Instance:IsDescendantOf(item.m) then
							any = true
							break
						end
					end
				end
				if any then
					item.seen += 1
					item.shots[shot.id] = true
					local dist = (c.Position - worldEye).Magnitude - math.max(s.X, s.Z)
					item.near = math.min(item.near, dist)
				end
			end
			u += 0.1
		end
		report.perShot[shot.id] = stats
	end
	local seen = {}
	local total, totalNear = 0, 0
	for _, item in items do
		if item.seen > 0 then
			total += item.parts
			local names = {}
			for k in item.shots do
				table.insert(names, k)
			end
			table.sort(names)
			table.insert(seen, { item.name, item.parts, math.floor(item.cf.X), math.floor(item.cf.Z), math.floor(item.near), item.seen, table.concat(names, " ") })
		end
	end
	table.sort(seen, function(a, b)
		return a[5] < b[5]
	end)
	report.seen = seen
	report.totalSeenParts = total
	report.items = #items
	report.rays = rays
	if opts.post then
		HS:PostAsync(opts.post, HS:JSONEncode(report), Enum.HttpContentType.ApplicationJson)
	end
	if opts.only then
		return report -- ({ only = "gone" }: that shot's findings, and what it can see)
	end
	return { rays = rays, seen = #seen, of = #items, parts = total, lens = #report.lens, view = #report.view, cars = #report.cars }
end
