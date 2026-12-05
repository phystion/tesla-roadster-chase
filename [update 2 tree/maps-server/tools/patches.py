"""maps-server/tools/patches.py: what differs from the main game in the [MAPS] Testing Server (build.py applies it).

PATCHES: main src file -> [(old text, new text)], each old text exactly once in the file.
OWN_ROWS: this server's own modules: (DataModel path, class, file under own/).
SKIP: main src files left out of the testing server.

The user's rules for this server (2026-11-14): "add the npc cars from tesla roadster chase, add the hud, add the datasaves from tesla
roadster chase - but make it so players can adjust car/ have same car as game, and then also make it so players dont ever make / lose
money. so no fines, add police too"; "make it so it also can change the map" (one place per map); "shuold be able to adjust day/night
too for each of these". Never the main game's stores.
"""

MAPS = 'require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer"))'


def start_off(name, what):
    """`function <name>:Start()` returns at once while MapsServer.Off[what]."""
    head = "function %s:Start()\n" % name
    guard = "\tif " + MAPS + '.off("' + what + '") then\n\t\treturn -- ([MAPS] Testing Server: Shared/MapsServer.Off)\n\tend\n'
    return (head, head + guard)


MAPS_ROWS = """-- ([MAPS] Testing Server; user: "make it so it also can change the map", one place per map; "dont make any thing locked") THE
-- MAPS: one row per place the experience has (the ReplicatedStorage attribute MapsPlaces, kept by Services/MapsService): the
-- one you are in is cyan with a tick, each other has a button that sends you there (in Studio a teleport can't run). Nothing
-- is locked: a map that is no place of the experience yet has no row. The same as the bar at the top of the screen
-- (Controllers/MapsBarController). Day / night on every map: the NIGHT row below.
function SettingsPanel:renderMaps(body: Instance, W: number, y: number, rows: { { any } }, rowH: number, cw: number): number
	local P = self.ui.phone
	local okM, Maps = pcall(function(): any
		return require(UIKit.Shared:WaitForChild("MapsServer") :: any)
	end)
	if not okM or type(Maps) ~= "table" or not Maps.Enabled then
		return y
	end
	local RS = game:GetService("ReplicatedStorage")
	local okL, list = pcall(function(): any
		return game:GetService("HttpService"):JSONDecode(RS:GetAttribute("MapsPlaces") :: any)
	end)
	if not okL or type(list) ~= "table" or #list == 0 then
		list = { { id = game.PlaceId, name = game.Name } }
	end
	for _, m in list do
		local id = tonumber(m.id) or 0
		local here = id == game.PlaceId
		local tone = if here then C.cyan else C.silver
		local row = frame(body, { Name = "Row_map_" .. tostring(id), Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
		ShopIcons.draw("city", row, if P then 20 else 24, tone, UDim2.new(0, rowH / 2, 0.5, 0))
		label(row, Maps.label(id, tostring(m.name)), if P then 11 else 13, F.label, tone, { Size = UDim2.new(1, -(cw + rowH + 10), 1, 0), Position = UDim2.fromOffset(rowH + 2, 0) })
		local sw = if P then 64 else 76
		if here then
			ShopIcons.draw("check", row, if P then 18 else 22, C.cyan, UDim2.new(1, -4 - sw / 2, 0.5, 0))
		else
			local go = self.shell.button(row, {
				name = "map_Go_" .. tostring(id), style = "secondary", size = UDim2.fromOffset(sw, rowH - 8), radius = (rowH - 8) // 2,
				anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -4, 0.5, 0),
				onActivate = function()
					local remote = RS:FindFirstChild("MapsGo")
					if remote and remote:IsA("RemoteEvent") then
						remote:FireServer(id)
					end
				end,
			})
			UIKit.chevron(go, "right", math.floor((rowH - 8) * 0.5), if P then 3 else 4, C.silver)
			UIKit.style(go)
			table.insert(rows, { go })
		end
		y += rowH + (if P then 6 else 10)
	end
	return y
end

"""

PATCHES = {
    # ---- saves: a store of this server's own (another experience already; the name too, so nothing can ever meet the main game's),
    # and money that never moves: nothing is earned, nothing is taken, everything in the garage can be had
    "src/Server/Services/DataService.lua": [
        # (THE REAL GAME'S SAVE is not read: built as Lib/MapsReal behind a read-only key, then the user: "we dont need to make it
        # 1:1 with what you have we can just give the player a lot of cash its fine". own/MapsReal.lua stays in the folder, out
        # of the build. This experience's own store keeps each player's test profile.)
        ('local STORE_NAME = "RoadsterEscapeOpen_v1"\n',
         'local STORE_NAME = "MapsTesting_v1" -- ([MAPS] Testing Server: its own store, never the main game\'s "RoadsterEscapeOpen_v1")\n'),
        ('local BOARD_NAME = "RoadsterBestChase_v1"\n',
         'local BOARD_NAME = "MapsTestingBestChase_v1" -- ([MAPS] Testing Server: its own board)\n'),
        ("""function DataService:addCash(player: Player, amount: number, reason: string?)
	local profile = self:get(player)
""", """function DataService:addCash(player: Player, amount: number, reason: string?)
	do
		return -- ([MAPS] Testing Server, user: "players dont ever make / lose money": nothing is ever earned)
	end
	local profile = self:get(player)
"""),
        ("""function DataService:spendCash(player: Player, amount: number): boolean
	local profile = self:get(player)
	if not profile or not finite(amount) or amount < 0 or profile.cash < amount then
		return false
	end
	profile.cash -= math.floor(amount)
	self:push(player)
	return true
end
""", """function DataService:spendCash(player: Player, amount: number): boolean
	local profile = self:get(player)
	-- ([MAPS] Testing Server: every price is paid with nothing: the car can be set up as in the game, no money moves)
	if not profile or not finite(amount) or amount < 0 then
		return false
	end
	return true
end
"""),
        ("""function DataService:fine(player: Player, amount: number): number
	local profile = self:get(player)
""", """function DataService:fine(player: Player, amount: number): number
	do
		return 0 -- ([MAPS] Testing Server, user: "so no fines")
	end
	local profile = self:get(player)
"""),
        # what a profile HOLDS is pinned (MapsServer.cashOf: the owners' amount for the user, for everyone else what their profile
        # held when it loaded, which is their REAL game's cash once the real save is read; user: "dont give everyone 100million,
        # unless thats only for me"), set again on every push
        ("\tplayer:SetAttribute(\"Cash\", session.profile.cash)\n",
         "\tsession.profile.cash = math.min(MAX_CASH, " + MAPS + ".cashOf(player.UserId, session.profile.cash)) -- ([MAPS] Testing Server: pinned)\n"
         "\t" + MAPS + ".unlockAll(session.profile, Config) -- ([MAPS] Testing Server: nothing is locked)\n"
         "\tplayer:SetAttribute(\"Cash\", session.profile.cash)\n"),
    ],
    # ---- what is tied to the main game's own map is off here (Shared/MapsServer.Off says which; each can be switched on again per
    # map once that map has what it needs): the tutorial, the story people and quests, the races, the street cars, the road network
    "src/Server/Services/MissionService.lua": [start_off("MissionService", "missions")],
    "src/Client/Controllers/NpcController.lua": [start_off("NpcController", "missions")],
    "src/Server/Services/RaceService.lua": [start_off("RaceService", "races")],
    "src/Server/Services/TrafficService.lua": [start_off("TrafficService", "traffic")],
    "src/Client/Controllers/TrafficController.lua": [start_off("TrafficController", "traffic")],
    "src/Server/Services/TutorialService.lua": [
        ("""	local active = type(t) == "table" and not t.done
""", """	local active = type(t) == "table" and not t.done
	if """ + MAPS + """.off("tutorial") then
		active = false -- ([MAPS] Testing Server: no tutorial)
	end
"""),
        # ... and the profile says it is done, which is what the CLIENT reads (seen on screen in a test: the dimmed first step with
        # SKIP TUTORIAL, although TutorialActive was off)
        ("\t\tjoined(player, profile)\n\tend)\n",
         "\t\tif " + MAPS + ".off(\"tutorial\") and type(profile.tutorial) == \"table\" and profile.tutorial.done ~= true then\n"
         "\t\t\tprofile.tutorial.done = true -- ([MAPS] Testing Server: no tutorial)\n\t\t\tDataService:push(player)\n\t\tend\n"
         "\t\tjoined(player, profile)\n\tend)\n"),
    ],
    # the police drive straight at their target where a map has no road network yet (as the code does with no RoadNetwork at all)
    "src/Server/Services/PoliceService.lua": [
        ("""local function roads(): any
	if graph then
		return graph
	end
""", """-- ([MAPS] Testing Server: with no road network the road a player drove is the road: Lib/MapsTrail; user: "Follow my trail")
local MapsTrail = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("MapsTrail")) :: any
local MAPS_NO_ROADS = require(Shared:WaitForChild("MapsServer")).off("roads")
local function roads(): any
	if require(Shared:WaitForChild("MapsServer")).off("roads") then
		return nil -- ([MAPS] Testing Server: this map has no road network yet)
	end
	if graph then
		return graph
	end
"""),
        # ---- "Follow my trail": a cop may appear on the trail its target drove (a raised road has no open ground beside it:
        # no cop ever arrived on Shuto Expressway) ...
        ("\tfor i = 0, 11 do\n\t\tlocal dir = CFrame.Angles(0, math.rad(i * 30), 0) * heading\n",
         "\tif MAPS_NO_ROADS then\n\t\tfor _, c in MapsTrail.behind(player, tpos, lo, hi) do\n"
         "\t\t\ttable.insert(list, { p = c.p, dir = c.dir, score = 4 + rng:NextNumber(), trail = true } :: any)\n\t\tend\n\tend\n"
         "\tfor i = 0, 11 do\n\t\tlocal dir = CFrame.Angles(0, math.rad(i * 30), 0) * heading\n"),
        # (a crumb is a ground point already: no ray from 60 over it, which an upper deck would stop, and no level rule)
        ("\t\tlocal hit = standAt(c.p.X, c.p.Z, refY)\n\t\tif hit and math.abs(hit.Y - refY) <= tol and not SafeZone.at(hit) then\n",
         "\t\tlocal hit = if (c :: any).trail then c.p else standAt(c.p.X, c.p.Z, refY)\n"
         "\t\tif hit and ((c :: any).trail or math.abs(hit.Y - refY) <= tol) and not SafeZone.at(hit) then\n"),
        # ... and drives along it: a "route" here is the trail (CarPhysics' autopilot would route over the MAIN map's network),
        # and a cop aiming straight at its target from far back follows the trail until it is close
        ("\telseif cop.useRoute then\n\t\tthrottle, steer = CarPhysics.autopilot(sim)\n",
         "\telseif cop.useRoute and MAPS_NO_ROADS then\n"
         "\t\tlocal to = (cop.target and MapsTrail.aim(cop.target, cop.chassis.Position)) or cop.routeTarget or cop.aim\n"
         "\t\tif to then\n\t\t\tthrottle, steer = CarPhysics.steerToward(sim, to, tonumber(cop.model:GetAttribute(\"AutopilotSpeed\")) or cop.aimSpeed or 60)\n\t\tend\n"
         "\telseif cop.useRoute then\n\t\tthrottle, steer = CarPhysics.autopilot(sim)\n"),
        ("\t\tthrottle, steer = CarPhysics.steerToward(sim, cop.aim, aimSpeed)\n",
         "\t\tthrottle, steer = CarPhysics.steerToward(sim, (MAPS_NO_ROADS and cop.mode == \"pursuit\" and cop.target and MapsTrail.aim(cop.target, cop.chassis.Position)) or cop.aim, aimSpeed)\n"),
        # ... and may arrive on any solid, level ground: the main game takes only terrain and its own Map.Roads parts, and Night City's
        # ground is neither (measured: no cop ever appeared there)
        ("""	if roadsFolder and res.Instance:IsDescendantOf(roadsFolder) then
		return res.Position
	end
	return nil
end

-- The height of the ground under pos, and whether it is a road.
""", """	if roadsFolder and res.Instance:IsDescendantOf(roadsFolder) then
		return res.Position
	end
	if require(Shared:WaitForChild("MapsServer")).Enabled and res.Normal.Y >= 0.9 and res.Instance.CanCollide then
		return res.Position -- ([MAPS] Testing Server: any solid, level ground)
	end
	return nil
end

-- The height of the ground under pos, and whether it is a road.
"""),
    ],
    # ---- the Robux cash packs are the main game's products: no "+" beside the cash here
    "src/Client/UI/Hud.lua": [
        ("\tself.addCash = plus\n",
         "\tself.addCash = plus\n\tif " + MAPS + ".Enabled then\n\t\tplus.Visible = false -- ([MAPS] Testing Server: no cash packs here)\n\tend\n"),
        # (the HUD shows / hides it with the paid-items rule on every refresh)
        ("\t\tself.ui:_put(self.addCash, \"Visible\", not restricted)\n",
         "\t\tself.ui:_put(self.addCash, \"Visible\", not restricted and not " + MAPS + ".Enabled)\n"),
    ],
    # ---- the car is never sent "back to the nearest road" of the MAIN map's road network (seen on Shuto Expressway: a car put at
    # the main map's coordinates in empty air, falling, put back there, for ever): with no network it goes to a spawn spot
    "src/Server/Services/VehicleService.lua": [
        ("local function roads(): any\n\tif roadNet == nil then\n",
         "local function roads(): any\n\tif " + MAPS + ".off(\"roads\") then\n\t\treturn nil -- ([MAPS] Testing Server: this map has no road network yet)\n\tend\n\tif roadNet == nil then\n"),
        # a map's own SpawnLocation pad is where the car goes, not something in its way (the spawn guard took Shuto's visible,
        # unsolid pad for an obstacle and put the car 40 studs aside, on a barrier of the raised road)
        # a spawn pad under a roof or a road deck is still the spawn pad (the main game never spawns under cover: tunnels), and a
        # "clear spot nearby" must have something solid under it (the main map always has; Shuto's raised roads don't: the car was
        # put in the air beside the road)
        ("\t\t\tif not blockedAt(g) and not covered(g.Position) then\n",
         "\t\t\tif not blockedAt(g) and (" + MAPS + ".Enabled or not covered(g.Position)) then\n"),
        ("\t\treturn not blockedAt(g, ignore) and (allowCovered == true or not covered(g.Position, ignore))\n",
         "\t\tif " + MAPS + ".Enabled then\n\t\t\treturn workspace:Raycast(g.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), groundParams()) ~= nil and not blockedAt(g, ignore)\n\t\tend\n"
         "\t\treturn not blockedAt(g, ignore) and (allowCovered == true or not covered(g.Position, ignore))\n"),
        ("local function blocking(part: BasePart): boolean\n",
         "local function blocking(part: BasePart): boolean\n\tif part:IsA(\"SpawnLocation\") and " + MAPS + ".Enabled then\n\t\treturn false -- ([MAPS] Testing Server)\n\tend\n"),
    ],
    # ---- the minimap and the world map draw THIS map (user: "Minimap per map"): UI/MapData is replaced by own/MapData.lua (the
    # ground tools/mapscan.lua found, as rectangles), drawn by a layer of its own in the road colour ...
    "src/Client/UI/MapLayers.lua": [
        ("\t\"forest\", \"park\", \"sand\", \"water\", \"urban\", \"structures\", \"buildings\", \"paths\",\n",
         "\t\"forest\", \"park\", \"sand\", \"water\", \"urban\", \"structures\", \"buildings\", \"paths\", \"mapsGround\",\n"),
        ("local ROUND = { forest = true,",
         "(LAYER_COLOR :: any).mapsGround = C.road -- ([MAPS] Testing Server: the scanned ground of this map, MapData.mapsGround)\nlocal ROUND = { forest = true,"),
        ("\tfor _, layer in { \"forest\", \"park\", \"sand\", \"water\", \"urban\", \"structures\", \"buildings\" } do\n",
         "\tfor _, layer in { \"forest\", \"park\", \"sand\", \"water\", \"urban\", \"structures\", \"buildings\", \"mapsGround\" } do\n"),
    ],
    # ... and nothing on the client's map reads the MAIN map's road network (its roads and road names at the main map's places)
    "src/Client/UI/UIKit.lua": [
        ("function UIKit.optional(name: string): any\n",
         "function UIKit.optional(name: string): any\n\tif name == \"RoadNetwork\" and " + MAPS + ".Enabled then\n\t\treturn nil -- ([MAPS] Testing Server: the maps draw the scanned ground, never a road network)\n\tend\n"),
    ],
    # ---- STREET CARS on a scanned road network (user: "also add cars on roads"): the planner never lets two routes cross within a
    # car's width at the same moment, and a network scanned from a city's ground crosses everywhere: it left 9 routes in 10 empty
    # (Night City: 52-100 cars on 150,000+ studs of road). Here no two routes count as crossing: every route fills, and cars of
    # different routes may pass through each other at a junction.
    # (the planner adds each route's band width to the gap before comparing: a gap of 0 must mean "never")
    "src/Shared/Traffic.lua": [
        ("\t\t\t\t\t\tlocal thr2 = (thr + A.spread + B.spread) ^ 2\n",
         "\t\t\t\t\t\tlocal thr2 = if thr <= 0 then -1 else (thr + A.spread + B.spread) ^ 2 -- ([MAPS] Testing Server: ConflictGap 0 = no conflicts)\n"),
        # a band of ONE lane (a scanned road too narrow for two each way; the main game's highways always have three): the seam
        # rule "the last single car is not in the first single car's lane" removed car after car until one was left on the route
        ("\twhile #list > 1 and #list[#list].cars == 1 and #list[1].cars == 1 and list[#list].cars[1][3] == list[1].cars[1][3] do\n",
         "\twhile #band > 1 and #list > 1 and #list[#list].cars == 1 and #list[1].cars == 1 and list[#list].cars[1][3] == list[1].cars[1][3] do -- ([MAPS] Testing Server: #band > 1)\n"),
    ],
    "src/Shared/ChaseConfig.lua": [
        # NOTHING LOCKED (user: "dont make any thing locked this is a test server"): every police mode can be picked whatever the car
        ("function ChaseConfig.locked(d: any, levels: any, owned: any): boolean\n",
         "function ChaseConfig.locked(d: any, levels: any, owned: any): boolean\n\tif " + MAPS + ".Enabled then\n\t\treturn false -- ([MAPS] Testing Server: nothing is locked)\n\tend\n"),
        ("\tConflictGap = 7.8, -- paths closer than this (centre to centre) conflict\n",
         "\tConflictGap = if " + MAPS + ".Enabled then 0 else 7.8, -- ([MAPS] Testing Server: 0 = no two routes conflict) paths closer than this (centre to centre) conflict\n"),
        # ... and the express cars are spread over the whole map: the seconds between them come from the map's own road length
        # (MapsServer.trafficGap, from ReplicatedStorage.MapsRoads' `gap`), with no single cars added in the gaps: at the main
        # game's 1.4 s the plan's cap of cars was used up on the first third of the routes and the rest stood empty
        ("\t\tGap = { Min = 1.3, Mean = 1.42 },\n",
         "\t\tGap = if " + MAPS + ".Enabled then " + MAPS + ".trafficGap() else { Min = 1.3, Mean = 1.42 },\n"),
        ("\t\tFill = { Over = 1.85, Jitter = 0.1 },\n",
         "\t\tFill = { Over = if " + MAPS + ".Enabled then 1e6 else 1.85, Jitter = 0.1 },\n"),
    ],
    # ---- NO ROBUX ITEMS (user: "Hide Robux items"; the products and passes are the MAIN game's and can't be bought here):
    # no item is sold for Robux (its cash price stays). (An item only a pass gives was hidden from those without it until the user's
    # "dont make any thing locked this is a test server": now everyone owns everything, MapsServer.unlockAll.)
    "src/Shared/Config.lua": [
        ("\tSiren = \"rbxassetid://9112871822\",\n}\n\nreturn Config\n",
         "\tSiren = \"rbxassetid://9112871822\",\n}\n\nif " + MAPS + ".Enabled then\n\t-- ([MAPS] Testing Server: no Robux items)\n"
         "\tfor _, list in Config.Cosmetics do\n\t\tfor _, item in list :: any do\n\t\t\tif type(item) == \"table\" then\n"
         "\t\t\t\titem.robux = nil\n"
         "\t\t\tend\n\t\tend\n\tend\nend\n\nreturn Config\n"),
    ],
    # ... the shop has no ROBUX tab ...
    "src/Client/UI/Garage.lua": [
        ("\t{ id = \"Robux\", label = \"ROBUX\", icon = \"robux\", kind = \"robuxgrid\", view = \"Exterior\" },\n", ""),
    ],
    # ... everyone counts as "paid random items restricted": the game's own rule then hides the cash packs, the Robux crate
    # buttons, the Robux-only crate and the Starter Pack ...
    "src/Server/Services/ShopService.lua": [
        ("\t\t\tplayer:SetAttribute(\"PaidRandomRestricted\", info.ArePaidRandomItemsRestricted == true)\n",
         "\t\t\tplayer:SetAttribute(\"PaidRandomRestricted\", info.ArePaidRandomItemsRestricted == true or " + MAPS + ".Enabled)\n"),
    ],
    # ... no Quick Open pass button on a crate's roll ...
    "src/Client/UI/ShopCrates.lua": [
        ("\tcorner(qb, \"full\")\n\tstroke(qb, C.hair, 1, 0.2)\n",
         "\tcorner(qb, \"full\")\n\tstroke(qb, C.hair, 1, 0.2)\n\tqb.Visible = not " + MAPS + ".Enabled -- ([MAPS] Testing Server: no Robux items)\n"),
    ],
    # ... and no free Aurora test drive with its offer card
    "src/Server/Services/TrialService.lua": [
        ("function TrialService:start(player: Player, source: string): boolean\n",
         "function TrialService:start(player: Player, source: string): boolean\n\tif " + MAPS + ".Enabled then\n\t\treturn false -- ([MAPS] Testing Server: no Robux offers)\n\tend\n"),
    ],
    "src/Client/UI/AuroraTrial.lua": [
        ("function AuroraTrial.canTry(): boolean\n",
         "function AuroraTrial.canTry(): boolean\n\tif " + MAPS + ".Enabled then\n\t\treturn false -- ([MAPS] Testing Server: no Robux offers)\n\tend\n"),
    ],
    # ... and none on the title screen
    "src/Client/UI/UIController.lua": [
        ("\t\tplusHolder.Visible = self.player:GetAttribute(\"PaidRandomRestricted\") == false\n",
         "\t\tplusHolder.Visible = self.player:GetAttribute(\"PaidRandomRestricted\") == false and not " + MAPS + ".Enabled\n"),
    ],
    # ---- SETTINGS: one row per map of the experience (the one you are in marked, the others send you there)
    "src/Client/UI/SettingsPanel.lua": [
        ("\ty = self:renderFreeCam(body, W, y, rows, rowH, cw)\n",
         "\ty = self:renderFreeCam(body, W, y, rows, rowH, cw)\n\ty = self:renderMaps(body, W, y, rows, rowH, cw) -- ([MAPS] Testing Server)\n"),
        ("-- CODES, under the setting rows (see the top). Returns the next y.\n", MAPS_ROWS + "-- CODES, under the setting rows (see the top). Returns the next y.\n"),
    ],
}

OWN_ROWS = [
    ("ReplicatedStorage.Shared.MapsServer", "ModuleScript", "MapsServer.lua"),
    ("ServerScriptService.Services.MapsService", "ModuleScript", "MapsService.lua"),
    ("ServerScriptService.Lib.MapsTrail", "ModuleScript", "MapsTrail.lua"),
    ("StarterPlayer.StarterPlayerScripts.Controllers.MapsBarController", "ModuleScript", "MapsBarController.lua"),
    # (in place of the main game's UI/MapData, which SKIP leaves out)
    ("StarterPlayer.StarterPlayerScripts.UI.MapData", "ModuleScript", "MapData.lua"),
]

ROADS_LOADER = """----------------------------------------------------------------------------------------
-- ([MAPS] Testing Server) THIS map's roads, in place of the main game's own (everything between here and the lookup tables is
-- cut by maps-server/tools/patches.py). ReplicatedStorage.MapsRoads (made per map by maps-server/tools/mapscan.lua from its
-- scan of the drivable ground): return { speed, nodes = "x,y,z;...", edges = "a,b,width,k;..." }, nodes on the road surface,
-- k = r a road the street cars drive, x a dead end (no street cars; the police may use it). No such module in the place: no
-- roads at all (Shared/MapsServer then keeps "roads" and "traffic" off). kind = "road" (street cars, one lane each way) or
-- "highway" (the express traffic: dense, never stops; two lanes each way where the road is 40+ wide).
----------------------------------------------------------------------------------------
do
	local src = game:GetService("ReplicatedStorage"):FindFirstChild("MapsRoads")
	local okData, data = pcall(function(): any
		return if src and src:IsA("ModuleScript") then require(src) else nil
	end)
	-- (the text is in child modules N1, N2 .. and E1, E2 .., each a piece: joined before reading)
	local function gather(prefix: string): string
		local t = {}
		local i = 1
		while src do
			local c = src:FindFirstChild(prefix .. i)
			if not c or not c:IsA("ModuleScript") then
				break
			end
			table.insert(t, require(c) :: any)
			i += 1
		end
		return table.concat(t)
	end
	if okData and type(data) == "table" then
		if type(data.nodes) ~= "string" then
			data.nodes = gather("N")
		end
		if type(data.edges) ~= "string" then
			data.edges = gather("E")
		end
		local speed = tonumber(data.speed) or 60
		local kind = if data.kind == "highway" then "highway" else "road"
		local count = 0
		for x, y, z in string.gmatch(data.nodes, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)") do
			count += 1
			node("M" .. count, tonumber(x) :: number, (tonumber(y) :: number) - RoadNetwork.ROAD_TOP, tonumber(z) :: number)
		end
		for a, b, w, k in string.gmatch(if type(data.edges) == "string" then data.edges else "", "(%d+),(%d+),(%d+),(%a)") do
			if Nodes["M" .. a] and Nodes["M" .. b] then
				-- (a highway 40+ wide: two lanes each way. The express traffic never puts two single cars behind each other in one
				-- lane, so with one lane each way a whole route holds ONE car)
				local width = tonumber(w) :: number
				addEdge("M" .. a, "M" .. b, {
					kind = kind, lanes = if kind == "highway" and width >= 40 then 4 else 2, width = width, speed = speed, traffic = k == "r", road = "Road",
				})
			end
		end
	end
	local map = workspace:FindFirstChild("Map")
	local mn, mx = map and map:GetAttribute("WorldMin"), map and map:GetAttribute("WorldMax")
	RoadNetwork.WorldBounds = {
		min = if typeof(mn) == "Vector3" then mn else V(-100000, -2000, -100000),
		max = if typeof(mx) == "Vector3" then mx else V(100000, 4000, 100000),
	}
	RoadNetwork.SeaLevel = -100000
end

"""


def road_network(text):
    """Shared/RoadNetwork for the testing server: its header (constants, node / addEdge / chain), THIS map's roads loaded from
    ReplicatedStorage.MapsRoads, then the main file's own helpers from "Lookup tables" on, with no lights and no slip roads."""
    lines = text.split(chr(10))
    h_end = next(i for i, l in enumerate(lines) if l.startswith("-- City grid")) - 1
    t_start = next(i for i, l in enumerate(lines) if l.startswith("-- Lookup tables")) - 1
    tail = lines[t_start:]
    out, skip = [], False
    done = {"signals": 0, "slip": 0}
    for l in tail:
        if skip:
            if l == "}":
                skip = False
            continue
        if l.startswith("RoadNetwork.Signals = {"):
            out.append("RoadNetwork.Signals = {} -- ([MAPS] Testing Server: no lights known for this map)")
            done["signals"] += 1
        elif l.startswith("local SLIP_ROADS_BUILT = {"):
            out.append("local SLIP_ROADS_BUILT = {} -- ([MAPS] Testing Server: none)")
            done["slip"] += 1
            skip = not l.rstrip().endswith("}")
        else:
            out.append(l)
    if done != {"signals": 1, "slip": 1}:
        raise SystemExit("RoadNetwork transform: the main file changed shape: %r" % done)
    return chr(10).join(lines[:h_end]) + chr(10) + ROADS_LOADER + chr(10).join(out)


TRANSFORMS = {"src/Shared/RoadNetwork.lua": road_network}

SKIP = {"src/Client/UI/MapData.lua"}  # the MAIN map's ground: own/MapData.lua stands in its place
