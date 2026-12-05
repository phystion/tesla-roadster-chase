-- maps-server/tools/mapsetup.lua: what the game's code looks for in a map, made for the map THIS Studio has open (edit mode).
--   local run = loadstring(HttpService:GetAsync(BASE .. "tools/mapsetup.lua", true))()
--   run({ mode = "dry" })     what it would set (default)
--   run({ mode = "apply" })   makes / updates it; two undo waypoints
--   run({ mode = "undo" })    removes what it made (Workspace.Map only if this tool made it)
-- It makes:
--   * Workspace.Map (a Folder, if the place has none; marked MapsSetup = true) with the attributes WorldMin / WorldMax = the
--     playable box: the map's parts' extent + Margin sideways, from Below under the lowest ground to Above over the highest part
--     (VehicleService puts a car outside it back; FLY's ceiling is its top). Without them the game falls back to the main game's
--     own box, and on Night City (ground at y 885) took the car "back inside" it and dropped it into the void.
--   * Workspace.Map attribute IntroExit = the first SpawnLocation's top, as a CFrame: where a first PLAY puts the car.
--   * Workspace.Map.MapsSpawns: one unseen part per SpawnLocation, on its top, tagged PlayerSpawn with Area = "Home" (where the
--     game spawns and brings back a player's car), nose along the SpawnLocation's front.
--   * the map's own scripts that load code from outside or fight the game are switched off (Enabled = false, attribute
--     MapsDisabled = true; "undo" switches them on again): any Script / LocalScript that requires a module by asset id (an admin
--     loader, a remote "AntiCollide" module: code nobody here has read), and any named *AntiCollide* (the game's cars must
--     collide: police, arrests). Map effects (animated textures, signs, tunnel sound) are left running. Never the game's own
--     scripts (attribute MapsKit).
-- Refused in Tesla Roadster Chase and outside the testing experience / the four local map files (as install.lua).
local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")

local TRC_PLACE = 122379697375766
local MAPS_GAME = 10776701755
local LOCAL_NAMES = { "night city", "shuto", "big usa", "ashford", "dayton" }
local MARGIN, BELOW, ABOVE = 400, 200, 700
local FAR = 3e5 -- a part further out than this on any axis is broken, not map

local function allowed(): (boolean, string)
	if game.PlaceId == TRC_PLACE then
		return false, "this is Tesla Roadster Chase: never here"
	end
	if game.GameId == MAPS_GAME then
		return true, "[MAPS] Testing Server experience"
	end
	if game.PlaceId == 0 then
		local n = string.lower(game.Name)
		for _, w in LOCAL_NAMES do
			if string.find(n, w, 1, true) then
				return true, "local map file " .. game.Name
			end
		end
	end
	return false, "not a testing-server place"
end

local SCRIPT_HOMES = { "Workspace", "ServerScriptService", "StarterPlayer", "StarterGui", "ReplicatedFirst", "StarterPack" }
-- the map's own scripts to switch off: { script, why }
local function riskyScripts(): { { any } }
	local list = {}
	for _, name in SCRIPT_HOMES do
		for _, d in game:GetService(name):GetDescendants() do
			if (d:IsA("Script") or d:IsA("LocalScript")) and d:GetAttribute("MapsKit") == nil then
				local okS, src = pcall(function()
					return (d :: any).Source
				end)
				local why = nil
				if okS and string.find(src, "require%s*%(%s*%d") then
					why = "requires a module by asset id"
				elseif string.find(string.lower(d.Name), "anticollide", 1, true) then
					why = "AntiCollide"
				end
				if why then
					table.insert(list, { d, why })
				end
			end
		end
	end
	return list
end

return function(opts: any)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local ok, why = allowed()
	if not ok then
		return "REFUSED: " .. why
	end
	local out = {}
	local map = workspace:FindFirstChild("Map")
	if mode == "undo" then
		CHS:SetWaypoint("Before MapsSetup undone")
		if map then
			local s = map:FindFirstChild("MapsSpawns")
			if s then
				s:Destroy()
			end
			if map:GetAttribute("MapsSetup") == true then
				map:Destroy()
			else
				map:SetAttribute("WorldMin", nil)
				map:SetAttribute("WorldMax", nil)
				map:SetAttribute("IntroExit", nil)
			end
		end
		for _, name in SCRIPT_HOMES do
			for _, d in game:GetService(name):GetDescendants() do
				if (d:IsA("Script") or d:IsA("LocalScript")) and d:GetAttribute("MapsDisabled") == true then
					(d :: any).Enabled = true
					d:SetAttribute("MapsDisabled", nil)
				end
			end
		end
		CHS:SetWaypoint("MapsSetup undone")
		return "undone"
	end
	-- the box
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local parts, broken = 0, 0
	local spawns = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and not (map and d:IsDescendantOf(map) and d.Parent and d.Parent.Name == "MapsSpawns") then
			local p = d.Position
			if p.X ~= p.X or math.abs(p.X) > FAR or math.abs(p.Y) > FAR or math.abs(p.Z) > FAR then
				broken += 1
			else
				parts += 1
				lo, hi = lo:Min(p), hi:Max(p)
			end
			if d:IsA("SpawnLocation") then
				table.insert(spawns, d)
			end
		end
	end
	-- the lowest ground: rays from over the box on a grid (parts under the ground, a skybox floor, don't count as ground)
	local groundLo = math.huge
	local stepX, stepZ = math.max(100, (hi.X - lo.X) / 40), math.max(100, (hi.Z - lo.Z) / 40)
	local hits = 0
	for x = lo.X, hi.X, stepX do
		for z = lo.Z, hi.Z, stepZ do
			local h = workspace:Raycast(Vector3.new(x, hi.Y + 500, z), Vector3.new(0, -(hi.Y - lo.Y + 1000), 0))
			if h then
				hits += 1
				groundLo = math.min(groundLo, h.Position.Y)
			end
		end
	end
	if groundLo == math.huge then
		groundLo = lo.Y
	end
	local wMin = Vector3.new(math.floor(lo.X - MARGIN), math.floor(groundLo - BELOW), math.floor(lo.Z - MARGIN))
	local wMax = Vector3.new(math.ceil(hi.X + MARGIN), math.ceil(hi.Y + ABOVE), math.ceil(hi.Z + MARGIN))
	table.insert(out, ("%s in %s: %d parts (%d broken left out), extent %s .. %s; ground rays hit %d, lowest ground y %.0f"):format(mode, game.Name, parts, broken, tostring(lo), tostring(hi), hits, groundLo))
	table.insert(out, ("WorldMin %s, WorldMax %s; %d SpawnLocations"):format(tostring(wMin), tostring(wMax), #spawns))
	local risky = riskyScripts()
	for _, r in risky do
		local nm = string.gsub(string.sub(r[1]:GetFullName(), -70), "[^-V]", "?")
		table.insert(out, ("  script to switch off (%s, %s now): %s"):format(r[2], if (r[1] :: any).Enabled then "on" else "off", nm))
	end
	if mode ~= "apply" then
		return table.concat(out, "\n")
	end
	CHS:SetWaypoint("Before MapsSetup (Workspace.Map bounds + spawn spots)")
	if not map then
		map = Instance.new("Folder")
		map.Name = "Map"
		map:SetAttribute("MapsSetup", true)
		map.Parent = workspace
	end
	map:SetAttribute("WorldMin", wMin)
	map:SetAttribute("WorldMax", wMax)
	local old = map:FindFirstChild("MapsSpawns")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "MapsSpawns"
	for i, s in spawns do
		local top = s.Position + Vector3.new(0, s.Size.Y / 2, 0)
		local look = Vector3.new(s.CFrame.LookVector.X, 0, s.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
		local p = Instance.new("Part")
		p.Name = "PlayerSpawn" .. i
		p.Size = Vector3.new(8, 1, 16)
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Transparency = 1
		p.CastShadow = false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CFrame = CFrame.lookAt(top + Vector3.new(0, 0.5, 0), top + Vector3.new(0, 0.5, 0) + look)
		p:SetAttribute("Area", "Home")
		if i == 1 then
			-- where a first PLAY ends (Shared/Cinematic's exit; without it the game takes the main map's own road network and
			-- dropped the car in the air at the main map's coordinates: seen on Shuto Expressway)
			map:SetAttribute("IntroExit", CFrame.lookAt(top, top + look))
		end
		CollectionService:AddTag(p, "PlayerSpawn")
		p.Parent = folder
	end
	folder.Parent = map
	local off = 0
	for _, r in risky do
		if (r[1] :: any).Enabled then
			(r[1] :: any).Enabled = false
			r[1]:SetAttribute("MapsDisabled", true)
			off += 1
		end
	end
	table.insert(out, ("switched off %d of the map's own scripts (%d were off already)"):format(off, #risky - off))
	CHS:SetWaypoint("MapsSetup (Workspace.Map bounds + spawn spots)")
	table.insert(out, ("applied: Workspace.Map%s, %d PlayerSpawn parts"):format(if map:GetAttribute("MapsSetup") then " (made here)" else "", #spawns))
	return table.concat(out, "\n")
end
