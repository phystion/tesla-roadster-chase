-- Races port check (2026-11-06): does any race track (all 15) overlap the heist's world? Runs in the races.rbxl copy (EDIT
-- mode; its map = main's map without the heist parts): puts main's collidable workspace.Map.Missions parts as plain boxes
-- (tools/city_work/heist_boxes.json, posted from the main Studio) into workspace._HeistBoxes, builds each track with TrackKit
-- (from src via tools/sky_harness.lua) into workspace._HeistOverlapTracks, lists every track part that touches a box (and the
-- route lines of the ground tracks, tools/city_paths.json, at chassis height), then deletes both (undo waypoints around it).
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/heist_overlap.lua", true))()({})
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local IDS = { "SkyLoop", "SkyHalo", "SkySpiral", "SkyForge", "SkySwitchback", "SkyCoaster", "SkyLeap", "SkyStratos",
	"CityDowntown", "CityRing", "CityCoast", "CityUptown", "CityIndustry", "CityPark", "CityViaduct" }

return function(opts: any?)
	opts = opts or {}
	if game.PlaceId ~= 0 or not string.find(string.lower(game.Name), "races", 1, true) then
		return "REFUSED: run this in the races.rbxl copy"
	end
	local rows = HS:JSONDecode(HS:GetAsync(BASE .. "tools/city_work/heist_boxes.json?x=" .. os.clock(), true))
	local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
	local TrackKit = H.load("ReplicatedStorage/Shared/Race/TrackKit")
	local paths = HS:JSONDecode(HS:GetAsync(BASE .. "tools/city_paths.json", true))
	CHS:SetWaypoint("Before heist overlap check")
	local boxes = Instance.new("Folder")
	boxes.Name = "_HeistBoxes"
	boxes.Parent = workspace
	local names = {}
	for _, r in rows do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, true, false
		p.Transparency = 1
		p.Size = Vector3.new(r.s[1], r.s[2], r.s[3])
		p.CFrame = CFrame.new(table.unpack(r.c))
		p.Parent = boxes
		names[p] = r.n
	end
	local root = Instance.new("Folder")
	root.Name = "_HeistOverlapTracks"
	root.Parent = workspace
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { boxes }
	local out = {}
	for _, id in opts.ids or IDS do
		local track = H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
		local ok, m = pcall(TrackKit.build, track, root)
		if not ok then
			table.insert(out, id .. ": build failed " .. tostring(m))
			continue
		end
		local hits = {}
		for _, d in (m :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				for _, b in workspace:GetPartsInPart(d, params) do
					hits[names[b] .. " x " .. d.Name] = true
				end
			end
		end
		-- ground tracks: the route line at chassis height (a 6 x 4 box every 4 studs)
		local P = paths[id]
		if P then
			local pts = P.path
			for i = 1, #pts - 1 + (if P.closed then 1 else 0) do
				local a = pts[i]
				local b = pts[(i % #pts) + 1]
				local A, B = Vector3.new(a.x, a.y, a.z), Vector3.new(b.x, b.y, b.z) -- (points: { x, y, z, gap, feature })
				local len = (B - A).Magnitude
				if len > 0.1 and len < 2000 then
					for s = 0, len, 4 do
						local q = A:Lerp(B, s / len) + Vector3.new(0, 2.3, 0)
						for _, bx in workspace:GetPartBoundsInBox(CFrame.lookAt(q, q + (B - A)), Vector3.new(6, 3.5, 4), params) do
							hits[names[bx] .. " x route line"] = true
						end
					end
				end
			end
		end
		local list = {}
		for k in hits do
			table.insert(list, k)
		end
		table.sort(list)
		table.insert(out, id .. ": " .. (if #list == 0 then "clear" else #list .. " overlaps: " .. table.concat(list, "; ")))
		pcall(TrackKit.destroy, m)
		if (m :: Instance).Parent then
			(m :: Instance):Destroy()
		end
	end
	root:Destroy()
	boxes:Destroy()
	CHS:SetWaypoint("Heist overlap check removed")
	return #rows .. " heist boxes\n" .. table.concat(out, "\n")
end
