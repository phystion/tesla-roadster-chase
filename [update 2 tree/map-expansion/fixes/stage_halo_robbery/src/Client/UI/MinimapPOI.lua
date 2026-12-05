--!strict
-- MinimapPOI (heist, MAP; replaces the game's UI/MinimapPOI): the places on the HUD minimap.
-- 2026-11-06, round 3 (user, after a play test: "lets keep map more simple", "For places with a quest, make them have
-- a color, ones with out one make them grey", "Some things like locations no need to have icons for them just text";
-- Home / Garage: "Hide when off the minimap"):
--   * Districts are names only (DISTRICTS below: small letters on the map at their anchor, UI/MapData's), no icon.
--     Home and Garage are places with their icon (grey: no quest there), like the people; neither is pinned any more:
--     off the minimap they don't show (they ride the canvas and the window clips them).
--   * Every UI/MapMarkers marker whose kind is on (MinimapPOI.Marks: MISSION's people, the active objective, the
--     player's waypoint; the course starts are off since 2026-11-21):
--     in its own colour while it has a quest for you now (MinimapPOI.lit: a person with a quest you can start now,
--     MissionController.offers, the same set as the "!" over their head; a course while its mission is the one you are
--     on), else a smaller grey
--     badge. Pinned markers (the objective, the waypoint) stay on the window's rim with a small arrow when out of
--     range; pulse ones pulse; z orders them.
-- Unpinned badges and the names ride the minimap's canvas (they slide with the map at no cost and the window clips
-- them); pinned ones live over it and are placed after every minimap update (Minimap:hook), in step with the map.
-- A marker that would sit on a place's badge (Home, a garage, the bank) is moved to that badge's upper right so both
-- show.
-- Mounts itself into the HUD's minimap and re-mounts when the HUD is rebuilt (DayNightBadge's pattern), so Hud.lua
-- needs no hook. Hidden with the minimap while TalkActive is true (UI/Minimap hides its whole body).
-- 2026-11-21 (user, after playing: "what are these random markings in the map, only mark important things like bank,
-- interactive npcs, garage, and i think thats it"): MinimapPOI.Marks below is the ONE table of which kinds of place
-- both maps mark; PLACES holds the places with a badge (Home, the two garages, the bank) and where they are.
-- Shared with UI/WorldMap: Marks, shows(id), PLACES, places(), placePos(p), placeLit(p), placeColor(p), DISTRICTS,
-- anchor(id), lit(id, marker), LitChanged, GREY / GREY_INK; and, since 2026-11-23, STEP, sizeOf(p, lit, dM, dQ).
-- 2026-11-23, MAP POINTS (contract M1; the user, asked "Add map badges for the 9 stores and the 25 things-to-do places?":
-- "Yes, add both", then of the badges: "not badgets", "just map points"): the shops you can rob and the things to do with
-- the car are places too, MADE FROM THE GAME'S OWN DATA when this module is first required (Shared/BankHeist.Places,
-- Shared/Activities.Places: "FROM DATA" below), never positions written here. On the minimap they ride the map and are
-- never pinned to its rim (off its window they do not show); on the world map all show and a tap pings one. Each shows
-- only while its place stands in the map (standing()).
-- 2026-11-23 later, MAP BADGES (contract M2; the user, after playing with those plain points: "stores cant be a green dot
-- make it the format of the other places", "adjust purple dots i dont knwo what they are"): each of them is a BADGE in
-- the format of the bank's, Home's and the garage's (MapIcons.badge) with an icon that says what it is: a store's
-- shopping cart, a thing to do's by its kind (a chequered flag, a golf pin, a bowling pin, a ramp, a wind turbine, a lab
-- flask). The plain points are gone (point(), pointSize(), POINT with them).
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MapIcons = require(script.Parent:WaitForChild("MapIcons"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local frame = UIKit.frame

local MinimapPOI = {}

local player = Players.LocalPlayer

local okData, MapData = pcall(function()
	return require(script.Parent:WaitForChild("MapData", 5) :: any)
end)
if not okData or type(MapData) ~= "table" then
	MapData = {}
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- WHICH KINDS OF PLACE THE MAPS MARK: the minimap and the world map both read this one table; a kind set false is not
-- drawn on either map and can't be tapped on the world map (true brings it back). 2026-11-21, the coordinator's
-- decisions from the user's "only mark important things like bank, interactive npcs, garage, and i think thats it":
--   people   every person you can talk to (MISSION's MapMarkers npc_<id>), in their quest colours as before
--   bank     the walk-in bank in Downtown (PLACES.Bank)
--   garage   the drive-in tuning shop (MapData's "Garage" anchor: ROSA's bay with the GarageZone pad) and the walk-in
--            garage building in Downtown (PLACES.WalkInGarage), both with the garage icon
--   home     the player's own base (the user did not name it; kept, the coordinator tells them)
--   courses  the course starts (MISSION's course_<id>: sky / token / ring): off
--   store    (MAP POINTS 2026-11-23; badges since M2) the shops you can rob (Shared/BankHeist.Places rows of kind
--            "store"): the store badge in the stores' colour while that store's job is ready, grey during its wait and
--            its getaway (placeLit)
--   activity (MAP POINTS 2026-11-23; badges since M2) the things to do with the car (Shared/Activities.Places): a badge
--            with its kind's icon in their one colour, always (they have no wait); ROADSTER LABS is one badge
-- Not place marks, so not in this table and always drawn: the active objective "target" (a course start pinged while
-- its quest is on shows through it), the player's own ping "waypoint", the arrow, police / players / the parked car,
-- the district and street names (text). A registry id of any other kind is drawn as before (shows()).
MinimapPOI.Marks = {
	people = true,
	bank = true,
	garage = true,
	home = true,
	courses = false,
	store = true, -- (MAP POINTS 2026-11-23)
	activity = true, -- (MAP POINTS 2026-11-23)
}

-- The places with a badge (grey while they have nothing for you; the bank in its colour while its job is ready for you:
-- placeLit). Where: `anchor` = a MapData.districts anchor (y 0: a tap pings the spot on the map), or `at` = a door in
-- studs with its real height (the map is streamed: a number here, never read from a part). The two doors were measured
-- on 2026-11-21 from Workspace.Map.GarageBank (v2): the walk-in garage's glass door in its west front (Garage.Face
-- .Bldg_C_Bot_15_Door_a: z 291.65 .. 295.65, x -127.7, on its 0.85 plinth) and the bank's front door (Bank.Doors
-- .FrontDoor at x -368.5, z 102.0, the bank's floor y 2.3 = Bank.Heist.Origin's).
local BANK_COLOR = rgb(60, 205, 115) -- (2026-11-21, the map-marks agent's colour: cash green)
MinimapPOI.PLACES = {
	{ id = "Home", kind = "home", icon = "home", anchor = "Home" },
	{ id = "Garage", kind = "garage", icon = "garage", anchor = "Garage" },
	-- (no walk-in garage since 2026-11-21 later, user: "remove the garage we made, we never needed the garage since i forgot we
	-- already have one": the building is gone from the map, so its row { id = "WalkInGarage", kind = "garage", icon = "garage",
	-- at = (-127.7, 0.85, 293.65) } is too; the garage mark is the tuning shop's alone)
	{ id = "Bank", kind = "bank", icon = "bank", at = Vector3.new(-368.5, 2.3, 102.0), color = BANK_COLOR },
	-- (2026-11-22, the coordinator; the user's rule of 11-21, "only mark important things like bank, interactive npcs, garage"): the banks in
	-- Jackpot City and Coral Key (Shared/BankHeist.Places rows `jackpot` / `coral`: `at` = the row's `mark`, its front door; `ready` = its
	-- `readyAttr`, `mission` = its quest id; none = Downtown's "BankReadyAt" / BankHeist.MissionId). Copies, as Downtown's: if a bank moves,
	-- change both. Stores have no badge (the user named banks).
	{ id = "BankJackpot", kind = "bank", icon = "bank", at = Vector3.new(350.0, 2.3, -5626.0), color = BANK_COLOR, ready = "BankReadyAt_jackpot", mission = "bankjob_jackpot" },
	{ id = "BankCoral", kind = "bank", icon = "bank", at = Vector3.new(7329.0, 2.3, 6100.0), color = BANK_COLOR, ready = "BankReadyAt_coral", mission = "bankjob_coral" },
	-- (2026-11-22, contract Y, the same rule and the same way): the banks of Neon Harbor and Summit City (BankHeist.Places rows `neon` /
	-- `summit`). Stores still have none.
	{ id = "BankNeon", kind = "bank", icon = "bank", at = Vector3.new(-13856.0, 2.3, -1608.0), color = BANK_COLOR, ready = "BankReadyAt_neon", mission = "bankjob_neon" },
	{ id = "BankSummit", kind = "bank", icon = "bank", at = Vector3.new(15611.5, 2.3, 150.0), color = BANK_COLOR, ready = "BankReadyAt_summit", mission = "bankjob_summit" },
	-- HALO ROBBERY 2026-11-25 (contract S4b, the same rule and the same way): Halo City's bank (BankHeist.Places row `halo`).
	-- Its two shops' badges come from their BankHeist.Places rows by themselves, as every store's.
	{ id = "BankHalo", kind = "bank", icon = "bank", at = Vector3.new(12192.0, 2.3, -4594.0), color = BANK_COLOR, ready = "BankReadyAt_halo", mission = "bankjob_halo" },
}

-- FROM DATA (MAP POINTS 2026-11-23, contract M1). More rows of PLACES, made here when this module is first required from
-- the game's own lists, so a place that is added, moved or renamed there needs no edit here. The rows above (Home, the
-- garage, the five banks with their badge) are not touched.
--   stores      Shared/BankHeist.Places rows of kind "store": `at` = the row's `mark` (its front door), `ready` = its
--               `readyAttr`, `mission` = its quest id: lit and grey by the bank badge's rule (placeLit), each on its own
--               clock. id "Store_<row id>".
--   activities  Shared/Activities.Places: a row a place, `at` = where its run starts (the row's `start`). ROADSTER LABS
--               is ONE point for the campus (the rows whose id starts with "LABS_": the middle of their starts), none
--               for its machines. id "Act_<row id>" / "Act_LABS". No wait: always lit.
-- A row made here carries `icon` (MAP BADGES 2026-11-23: a store's "store"; a thing to do's "act_" .. its row's `kind`,
-- so a kind gets its picture by UI/MapIcons having one of that name and a kind without one shows the plain dot; the
-- LABS' "act_labs"), `minor = true` (drawn under the standing badges; on UI/WorldMap a district name is not hidden
-- for it) and `stands`: the names
-- from Workspace.Map down to its place's own folder (a store's Stores.<id>, a thing to do's MXLand.Activities.<id>; the
-- LABS: any of its machines' folders). It shows only while that stands (standing(), asked by placePos; again every 2 s:
-- watchStanding), so a place file without Map.Stores or without Map.MXLand.Activities, or without one place, shows no
-- such badge and nothing errors.
-- COLOURS (the M2 agent's; the user: stores "cant be a green dot"): stores in a shop sign's ORANGE, the warm side of
-- the wheel from the bank's green and the things to do's magenta and nothing like Home's and the garage's grey; dark ink
-- on it, as on the bank's (the two kinds of job read as one family, told apart by colour and picture). The things to do
-- keep M1's ONE magenta, a shade deeper so the white ink on it reads (240, 84, 226 gave white 3.0 : 1; this 3.5 : 1).
local STORE_COLOR = rgb(255, 146, 48)
local ACTIVITY_COLOR = rgb(224, 68, 210)
MinimapPOI.STORE_COLOR, MinimapPOI.ACTIVITY_COLOR = STORE_COLOR, ACTIVITY_COLOR
local LABS = "LABS_"

-- SIZE (MAP BADGES 2026-11-23). A badge made from data is the size of the standing ones: a map's lit size dM while it
-- has something for you, its quiet size dQ when grey (a store in its wait), exactly as a bank's. STEP is the ONE number
-- that would draw them smaller (x that size); 1 = the same. Why 1: measured on the real UI/WorldMap at its far zooms
-- (tools/m2_measure.luau), a smaller step frees nothing (at the whole-world zoom 10 pairs of badges touch at 1 and at
-- 0.9, 9 at 0.82, and 9 as M1's half-size points: the places stand that near each other), and it costs the icon the
-- pixels it needs to say what the place is (an icon is 0.66 of its badge: 12 px on the minimap's 18).
MinimapPOI.STEP = 1
-- QUIET MARKS (2026-11-24; the user, of the things to do: "Remember the dots are things that people can do ->
-- interactive like quests , bank roberies etc, maybe we have like a weaker maybe no backdrops for these places to
-- indicate but show they arent as impoact ful as others"; asked which to take off the map: "Keep all, just weaker").
-- A row with `quiet = true` (every thing to do; a store is a robbery and keeps its badge) is drawn by MapIcons.mark:
-- its icon in its colour on a faint dark disc, QUIET_STEP of a badge across (the icon keeps its pixels: a mark's
-- icon is 0.8 of it, a badge's 0.66).
MinimapPOI.QUIET_STEP = 0.85
function MinimapPOI.sizeOf(p: any, lit: boolean, dM: number, dQ: number): number
	local d = if lit then dM else dQ
	if p.minor and MinimapPOI.STEP ~= 1 then
		d = math.floor(d * MinimapPOI.STEP + 0.5)
	end
	if p.quiet then
		d = math.floor(d * MinimapPOI.QUIET_STEP + 0.5)
	end
	return d
end
-- (a place's marker on either map: a quiet row's mark, else the badge)
function MinimapPOI.draw(p: any, parent: Instance?, d: number, color: Color3, pos: UDim2?, ink: Color3?): any
	if p.quiet and MapIcons.mark then
		return MapIcons.mark(parent, d, p.icon, color, pos, ink)
	end
	return MapIcons.badge(parent, d, p.icon, color, pos, ink)
end

local function sharedData(name: string): any
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild(name, 5) :: any)
	end)
	return if ok and type(mod) == "table" then mod else nil
end

-- Does this place stand in the map? (a row without `stands`: always)
local function standing(p: any): boolean
	local path = p.stands
	if type(path) ~= "table" then
		return true
	end
	local at: Instance? = workspace:FindFirstChild("Map")
	for _, name in path do
		at = if at then at:FindFirstChild(name) else nil
	end
	if not at then
		return false
	end
	if type(p.standsAny) == "table" then
		for _, name in p.standsAny do
			if at:FindFirstChild(name) then
				return true
			end
		end
		return false
	end
	return true
end
MinimapPOI.standing = standing

do
	local places: { any } = MinimapPOI.PLACES :: any
	local BH = sharedData("BankHeist")
	if BH and type(BH.Places) == "table" then
		for _, row in BH.Places :: { any } do
			if type(row) == "table" and row.kind == "store" and type(row.id) == "string" and typeof(row.mark) == "Vector3"
				and type(row.readyAttr) == "string" and type(row.mission) == "string" then
				table.insert(places, {
					id = "Store_" .. row.id, kind = "store", icon = "store", minor = true, at = row.mark, color = STORE_COLOR, ready = row.readyAttr,
					mission = row.mission, name = row.name, stands = { "Stores", row.id },
				})
			end
		end
	end
	local AC = sharedData("Activities")
	if AC and type(AC.Places) == "table" then
		local sum, ids = Vector3.zero, {}
		for _, row in AC.Places :: { any } do
			local s = if type(row) == "table" and type(row.id) == "string" and type(row.start) == "table" then row.start.p else nil
			if type(s) == "table" and type(s[1]) == "number" and type(s[2]) == "number" and type(s[3]) == "number" then
				local at = Vector3.new(s[1], s[2], s[3])
				if string.sub(row.id, 1, #LABS) == LABS then
					sum += at
					table.insert(ids, row.id)
				else
					table.insert(places, {
						id = "Act_" .. row.id, kind = "activity", icon = "act_" .. tostring(row.kind), minor = true, quiet = true, at = at, color = ACTIVITY_COLOR, name = row.name,
						stands = { "MXLand", "Activities", row.id },
					})
				end
			end
		end
		if #ids > 0 then
			table.insert(places, {
				id = "Act_LABS", kind = "activity", icon = "act_labs", minor = true, quiet = true, at = sum / #ids, color = ACTIVITY_COLOR, name = "ROADSTER LABS",
				stands = { "MXLand", "Activities" }, standsAny = ids,
			})
		end
	end
end

-- Places drawn as names only (label = the word on the map; a row with an icon is not a name: PLACES draws those).
MinimapPOI.DISTRICTS = {
	{ id = "Downtown", label = "DOWNTOWN" },
	{ id = "Uptown", label = "UPTOWN" },
	{ id = "HaloCity", label = "HALO CITY" }, -- CITY2 ([update 2 tree/city2/75_map.lua; anchor in MapData.districts)
	{ id = "SummitCity", label = "SUMMIT CITY" }, -- MX EAST ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)
	{ id = "JackpotCity", label = "JACKPOT CITY" }, -- MX MAIN ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)
	{ id = "NeonHarbor", label = "NEON HARBOR" }, -- MX WEST ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)
	{ id = "CloudNine", label = "CLOUD NINE" }, -- MX SKY ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)
	{ id = "CoralKey", label = "CORAL KEY" }, -- MX SOUTH ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)
	{ id = "StuntPark", label = "STUNT PARK" },
	{ id = "SkatePark", label = "SKATE PARK" }, -- (2026-11-14, the map update: [update 2 tree/mt2/mapdata.lua; anchor in MapData.districts)
	{ id = "StuntYard", label = "STUNT YARD" }, -- (2026-11-14, the map update: [update 2 tree/mt2/mapdata.lua; anchor in MapData.districts)
	{ id = "SoccerField", label = "SOCCER FIELD" }, -- (2026-11-14, the map update: [update 2 tree/mt2/mapdata.lua; anchor in MapData.districts)
	{ id = "JumpLane", label = "JUMP LANE" }, -- (2026-11-14, the map update: [update 2 tree/mt2/mapdata.lua; anchor in MapData.districts)
	{ id = "SkyPark", label = "SKY PARK" }, -- (2026-11-07: build/map/skypark.lua, north of Uptown; anchor in MapData.districts)
	{ id = "Industrial", label = "INDUSTRIAL" },
	{ id = "Coast", label = "COAST" },
	{ id = "Forest", label = "FOREST" },
	{ id = "Venue", label = "VENUE" },
	{ id = "Suburbs", label = "SUBURBS" },
	-- MAP NAMES 2026-11-24 BEGIN (generated by [update 2 tree/map-expansion/map_names_text.lua from map_names.lua; anchors in MapData.districts between --[[M4<REGION>B]] .. --[[M4<REGION>E]]; never by hand)
	{ id = "TownWillowBend", label = "WILLOW BEND", rank = "town" }, -- MAP NAMES 2026-11-24 MX MAIN: town
	{ id = "TownHayfield", label = "HAYFIELD", rank = "town" }, -- MAP NAMES 2026-11-24 MX MAIN: town
	{ id = "TownSageFlats", label = "SAGE FLATS", rank = "town" }, -- MAP NAMES 2026-11-24 MX MAIN: town
	{ id = "C_SeaFan", label = "SEA FAN", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX SOUTH: Coral Key
	{ id = "J_OldTown", label = "OLD TOWN", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "J_ResortRow", label = "RESORT ROW", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "J_DesertEdge", label = "DESERT EDGE", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "J_Starburst", label = "STARBURST", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "NH_Midtown", label = "MIDTOWN", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_Village", label = "VILLAGE", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_Uptown", label = "UPTOWN", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_Docks", label = "DOCKS", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_Bowline", label = "BOWLINE", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "S_Highstep", label = "HIGHSTEP", rank = "quarter" }, -- MAP NAMES 2026-11-24 MX EAST: Summit City
	{ id = "H_DoubleHelix", label = "DOUBLE HELIX", rank = "quarter" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "C_SeaFanSquare", label = "SEA FAN SQ", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX SOUTH: Coral Key
	{ id = "C_Lagoon", label = "THE LAGOON", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX SOUTH: Coral Key
	{ id = "J_Needle", label = "THE NEEDLE", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "J_WelcomeSign", label = "WELCOME SIGN", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "J_LuckyStar", label = "LUCKY STAR", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "J_Arrow", label = "THE ARROW", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX MAIN: Jackpot City
	{ id = "NH_ClockTower", label = "CLOCK TOWER", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_MarketArch", label = "MARKET ARCH", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_Mast", label = "THE MAST", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_HarborLight", label = "HARBOR LIGHT", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_Quarterdeck", label = "QUARTERDECK", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "NH_ChandlerBridge", label = "CHANDLER BR.", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX WEST: Neon Harbor
	{ id = "S_BellSquare", label = "BELL SQUARE", rank = "landmark" }, -- MAP NAMES 2026-11-24 MX EAST: Summit City
	{ id = "H_HaloGreen", label = "HALO GREEN", rank = "landmark" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "H_TheRing", label = "THE RING", rank = "landmark" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "H_Spire", label = "THE SPIRE", rank = "landmark" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "H_BalloonField", label = "BALLOON FIELD", rank = "landmark" }, -- MAP NAMES 2026-11-24 CITY2: Halo City (its old site)
	{ id = "H_ChargePlaza", label = "CHARGE PLAZA", rank = "landmark" }, -- MAP NAMES 2026-11-24 CITY2: Halo City (its old site)
	{ id = "R_CapeLight", label = "CAPE LIGHT", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_OldQuarry", label = "OLD QUARRY", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_SaltDriveIn", label = "SALT DRIVE-IN", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_CoveHarbour", label = "COVE HARBOUR", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_JunkYard", label = "JUNK YARD", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_MillDriveIn", label = "MILL DRIVE-IN", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_NorthPier", label = "NORTH PIER", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_EastCapeLight", label = "E. CAPE LIGHT", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_NetHarbour", label = "NET HARBOUR", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_SaltPans", label = "SALT PANS", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_NorthCove", label = "NORTH COVE", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_WestLight", label = "WEST LIGHT", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_WestBoatyard", label = "WEST BOATYARD", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_SouthPier", label = "SOUTH PIER", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_Sawmill", label = "SAWMILL", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_ReefLight", label = "REEF LIGHT", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_ReefPier", label = "REEF PIER", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "R_ReefYard", label = "REEF YARD", rank = "place" }, -- MAP NAMES 2026-11-24 MX RURAL: rural
	{ id = "H_DockBridge", label = "DOCK BRIDGE", rank = "place" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "H_LabBridge", label = "LAB BRIDGE", rank = "place" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "H_CapeBridge", label = "CAPE BRIDGE", rank = "place" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	{ id = "H_GardenBridge", label = "GARDEN BRIDGE", rank = "place" }, -- MAP NAMES 2026-11-24 CITY2: Halo City
	-- MAP NAMES 2026-11-24 END
}
-- MAP NAMES 2026-11-24 (contract M4). Every word on the map has a RANK; the rows above without one (the main city's,
-- the city names) behave exactly as before. A ranked word is drawn on the world map only from its rank's zoom `k`
-- (HUD units a stud: the map's whole-world view is about 0.025 on a PC, 0.017 on a phone; it opens at about 0.54),
-- is placed after every word of a higher rank, gives way to every badge AND every quiet mark (a word without a rank
-- only moves off a mark, as before), and is written `size` x the map's word size. On the minimap only the ranks with
-- `mini` show (the main city's minimap shows its parts' names; a landmark, a thing to do or a small place there would be
-- more than the main city has). Order = priority (a higher rank wins a spot). The numbers live in map_names.lua.
-- MAP NAMES 2026-11-24 RANKS BEGIN
MinimapPOI.RANKS = {
	city = { order = 1, k = 0, size = 1, mini = true },
	town = { order = 2, k = 0.07, size = 1, mini = true },
	quarter = { order = 3, k = 0.09, size = 1, mini = true },
	landmark = { order = 4, k = 0.16, size = 0.92, mini = false },
	activity = { order = 5, k = 0.22, size = 0.92, mini = false },
	place = { order = 6, k = 0.3, size = 0.92, mini = false },
}
-- MAP NAMES 2026-11-24 RANKS END
-- the things to do: their names from the game's own data (Shared/Activities.Places' `name`, read for the badges above),
-- at their mark, rank "activity"; ROADSTER LABS one word for its four machines. Shown only while the mark's place stands.
do
	for _, p in MinimapPOI.PLACES :: { any } do
		if p.kind == "activity" and type(p.name) == "string" and p.name ~= "" and typeof(p.at) == "Vector3" then
			table.insert(MinimapPOI.DISTRICTS, { id = "Name_" .. p.id, label = string.upper(p.name), rank = "activity", at = p.at, place = p })
		end
	end
end
-- the quiet look of a place with no quest for you now: a grey disc, the icon in light grey, smaller
MinimapPOI.GREY = rgb(112, 118, 128)
MinimapPOI.GREY_INK = rgb(228, 231, 236)
MinimapPOI.QUIET = 0.82 -- grey badges are this much smaller
MinimapPOI.NAME_COLOR = rgb(196, 201, 209) -- district names
local DEFAULT_COLOR = rgb(230, 233, 237)

-- the anchor of a district (studs), from MapData
function MinimapPOI.anchor(id: string): Vector3?
	local d = type(MapData.districts) == "table" and MapData.districts[id]
	if type(d) == "table" then
		return Vector3.new(d[1], 0, d[2])
	end
	return nil
end
-- (MAP NAMES 2026-11-24) a DISTRICTS row's anchor: its own `at` (a name made from data), else MapData's; and its rank's
-- row of RANKS (nil: a row without a rank, as before)
function MinimapPOI.anchorOf(d: any): Vector3?
	if typeof(d.at) == "Vector3" then
		return Vector3.new(d.at.X, 0, d.at.Z)
	end
	return MinimapPOI.anchor(d.id)
end
function MinimapPOI.rankOf(d: any): any
	return if type(d.rank) == "string" then MinimapPOI.RANKS[d.rank] else nil
end

-- the kind of a MapMarkers marker (Marks' key); nil = not a place mark (the objective, the waypoint, anything else)
function MinimapPOI.kindOf(id: string): string?
	if string.sub(id, 1, 4) == "npc_" then
		return "people"
	elseif string.sub(id, 1, 7) == "course_" then
		return "courses"
	end
	return nil
end

-- Is this MapMarkers marker drawn on the maps? (its kind is on in Marks, or it is no place mark)
function MinimapPOI.shows(id: string): boolean
	local kind = MinimapPOI.kindOf(id)
	return kind == nil or MinimapPOI.Marks[kind] == true
end

-- where a place is (studs), nil if its anchor is missing
function MinimapPOI.placePos(p: any): Vector3?
	if not standing(p) then
		return nil -- (MAP POINTS 2026-11-23: a place made from data whose folder is not in this map)
	end
	if typeof(p.at) == "Vector3" then
		return p.at
	end
	return if p.anchor then MinimapPOI.anchor(p.anchor) else nil
end

-- the places drawn now: PLACES whose kind is on in Marks and whose spot is known
function MinimapPOI.places(): { any }
	local out = {}
	for _, p in MinimapPOI.PLACES do
		if MinimapPOI.Marks[p.kind] == true and MinimapPOI.placePos(p) then
			table.insert(out, p)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Who has a quest for you now (both maps)
---------------------------------------------------------------------------------------------------------------------
local litEvent = Instance.new("BindableEvent")
MinimapPOI.LitChanged = litEvent.Event -- fires when the mission state changed: maps re-check every marker's look
local missionCfg: any = false
local missionCtl: any = false
local offers: { [string]: boolean }? = nil

local function config(): any
	if missionCfg == false then
		local ok, mod = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Missions", 5):WaitForChild("Config", 5) :: any)
		end)
		missionCfg = if ok and type(mod) == "table" then mod else nil
	end
	return missionCfg
end

local function controller(): any
	if missionCtl == false then
		local folder = script.Parent.Parent:FindFirstChild("Controllers")
		local m = folder and folder:FindFirstChild("MissionController")
		local ok, mod = false, nil
		if m then
			ok, mod = pcall(require, m)
		end
		missionCtl = if ok and type(mod) == "table" then mod else nil
	end
	return missionCtl
end

-- the people with a mission to offer you: MissionController.offers() (since the arcs, 2026-11-07: Missions.Rules.offers, a
-- quest the player can start now, the running one left out; MISSION's map icon talkOffer and TALK's "!" over the head use
-- the same set); without it, the old rule: one they give, never done, whose "after" is done; nil = no mission data here
-- (edit-mode previews)
local function offerSet(): { [string]: boolean }?
	if offers then
		return offers
	end
	local cfg = config()
	local mc = controller()
	if mc and mc.offers then
		local okO, o = pcall(mc.offers)
		if okO and type(o) == "table" then
			local set = {}
			for npc in o do
				set[npc] = true
			end
			offers = set
			return set
		end
	end
	local done: any = nil
	if mc and mc.state then
		local ok, st = pcall(mc.state)
		if ok and type(st) == "table" then
			done = st.done
		end
	end
	if not (cfg and type(done) == "table" and type(cfg.Order) == "table" and type(cfg.Missions) == "table") then
		return nil
	end
	local set = {}
	for _, mid in cfg.Order do
		local m = cfg.Missions[mid]
		if m and m.giver and (done[mid] or 0) <= 0 and (not m.after or (done[m.after] or 0) > 0) then
			set[m.giver] = true
		end
	end
	offers = set
	return set
end

-- Does this marker have a quest for you now? (coloured on the maps; the rest grey)
function MinimapPOI.lit(id: string, mk: any?): boolean
	if id == "target" or id == MapMarkers.WAYPOINT then
		return true
	end
	local npc = string.match(id, "^npc_(.+)$")
	if npc then
		local set = offerSet()
		if set then
			return set[npc] == true
		end
		return mk ~= nil and mk.icon == "talkOffer" -- (no mission data: MISSION's icon says it)
	end
	if string.sub(id, 1, 7) == "course_" then
		local cfg = config()
		local mid = typeof(player) == "Instance" and player:GetAttribute("MissionId") or nil
		local m = if cfg and type(mid) == "string" and type(cfg.Missions) == "table" then cfg.Missions[mid] else nil
		return type(m) == "table" and m.course == id
	end
	return true
end

local function stateChanged()
	offers = nil
	litEvent:Fire()
end
MinimapPOI.debugStateChanged = stateChanged -- (previews / tests)

-- The bank job's own rule (Services/BankHeistService): player attribute BankReadyAt = the server time the job is ready
-- again (nil = ready now); during its getaway (MissionId = BankHeist.MissionId) it is not ready either.
local bankMission: any = false
local function bankMissionId(): string
	if bankMission == false then
		local ok, mod = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BankHeist", 5) :: any)
		end)
		bankMission = if ok and type(mod) == "table" and type(mod.MissionId) == "string" then mod.MissionId else "bankjob"
	end
	return bankMission
end

-- Does this place have something for you now? (coloured; else grey and smaller): the bank while its job is ready.
function MinimapPOI.placeLit(p: any): boolean
	if p.kind == "activity" then
		return true -- (MAP POINTS 2026-11-23: a thing to do has no wait: always in its colour)
	end
	-- (MAP POINTS 2026-11-23: a store by the bank's rule, on its own attribute and quest: its row's `ready` / `mission`)
	if (p.kind ~= "bank" and p.kind ~= "store") or typeof(player) ~= "Instance" then
		return false
	end
	if player:GetAttribute("MissionId") == (p.mission or bankMissionId()) then
		return false
	end
	local readyAt = player:GetAttribute(p.ready or "BankReadyAt")
	return not (type(readyAt) == "number" and readyAt > workspace:GetServerTimeNow())
end

function MinimapPOI.placeColor(p: any, lit: boolean): Color3
	return if lit then (p.color or DEFAULT_COLOR) else MinimapPOI.GREY
end

if typeof(player) == "Instance" then
	-- (the server sets it when the wait starts and clears it when it is over: both maps look again)
	player:GetAttributeChangedSignal("BankReadyAt"):Connect(stateChanged)
	for _, p in MinimapPOI.PLACES do
		if type((p :: any).ready) == "string" then
			player:GetAttributeChangedSignal((p :: any).ready):Connect(stateChanged)
		end
	end
end

local watching = false
local function watch()
	if watching then
		return
	end
	local mc = controller()
	if not mc then
		missionCtl = false -- (look again on the next tick: Controllers may load after us)
		return
	end
	watching = true
	if mc.changed then
		mc.changed:Connect(function(kind: string)
			if kind ~= "predict" and kind ~= "got" and kind ~= "ring" then
				stateChanged()
			end
		end)
	end
	if typeof(player) == "Instance" then
		player:GetAttributeChangedSignal("MissionId"):Connect(stateChanged)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The minimap's layer
---------------------------------------------------------------------------------------------------------------------
local UI: any = nil
local mounted: any = nil

-- sizes (HUD units): place badges, the active objective; grey ones x QUIET
local function sizes(phone: boolean): (number, number)
	if phone then
		return 17, 20
	end
	return 18, 22
end
local FAR = 1.6 -- badges / names further than range x FAR from the centre are hidden (no layout work for them)

local PULSE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local function pulse(badge: any)
	local sc = Instance.new("UIScale")
	sc.Parent = badge
	local tw = TweenService:Create(sc, PULSE, { Scale = 1.2 })
	tw:Play()
	return tw
end

-- The small arrow that points out of the window toward a pinned place: a triangle in the badge's colour with a
-- darker edge.
local function pointer(parent: Instance, d: number, color: Color3): any
	local s = math.max(6, math.floor(d * 0.34))
	local h = frame(parent, { Name = "Pointer", Size = UDim2.fromOffset(s * 2, s * 2), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 80 })
	for i, col in { MapIcons.shade(color, 0.42), color } do
		local k = if i == 1 then s * 1.5 else s
		local sq = frame(h, {
			BackgroundTransparency = 0, BackgroundColor3 = col, Size = UDim2.fromOffset(k, k), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, if i == 1 then 0 else math.floor(s * 0.12)), Rotation = 45, ZIndex = 80 + i,
		})
		local g = Instance.new("UIGradient")
		g.Rotation = 45
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = sq
	end
	return h
end
MinimapPOI.pointer = pointer

-- canvas Scale position of a world spot (the canvas covers the world rect X0 / Z0 / W / H)
local function canvasPos(mm: any, x: number, z: number, ox: number?, oz: number?): UDim2
	return UDim2.new((x - mm.X0) / mm.W, ox or 0, (z - mm.Z0) / mm.H, oz or 0)
end

-- a district name on the map: small, spaced capitals with a dark edge
function MinimapPOI.nameLabel(parent: Instance, text: string, size: number, pos: UDim2, z: number): any
	local w = UIKit.label(parent, text, size, UIKit.F.display, MinimapPOI.NAME_COLOR, {
		Name = "Name_" .. text, AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, math.ceil(size * 1.3)), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = z,
	})
	w.TextStrokeTransparency = 0.25
	w.TextStrokeColor3 = Color3.fromRGB(12, 14, 18)
	return w
end

local function build(mm: any): any
	local dM, dT = sizes(UI.phone == true)
	local dQ = math.floor(dM * MinimapPOI.QUIET + 0.5)
	local m = { minimap = mm, items = {}, places = {}, names = {}, markers = {}, conns = {} }
	-- districts: names
	for _, d in MinimapPOI.DISTRICTS do
		local rk = MinimapPOI.rankOf(d) -- (MAP NAMES 2026-11-24: only the ranks the main city's minimap has)
		local at = if rk and not rk.mini then nil else MinimapPOI.anchorOf(d)
		if at and not d.icon then
			local w = MinimapPOI.nameLabel(mm.marks, d.label, if UI.phone then 8 else 9, canvasPos(mm, at.X, at.Z), 8)
			table.insert(m.names, { id = d.id, pos = at, label = w })
		end
	end
	-- places (PLACES, the kinds Marks has on): grey place badges; the bank in its colour while its job is ready
	local function dropPlace(id: string)
		local item = m.places[id]
		if item then
			item.badge:Destroy()
			local i = table.find(m.items, item)
			if i then
				table.remove(m.items, i)
			end
			m.places[id] = nil
		end
	end
	local function upsertPlace(p: any)
		local at = MinimapPOI.placePos(p)
		if not at or MinimapPOI.Marks[p.kind] ~= true then
			dropPlace(p.id)
			return
		end
		local lit = MinimapPOI.placeLit(p)
		local item = m.places[p.id]
		if item and item.lit ~= lit then
			dropPlace(p.id)
			item = nil
		end
		if not item then
			-- (MAP BADGES 2026-11-23: a place made from data is a badge too, with its own icon, sizeOf across, under the
			-- standing badges)
			local d = MinimapPOI.sizeOf(p, lit, dM, dQ)
			item = { id = p.id, kind = p.kind, pos = at, d = d, lit = lit }
			item.badge = MinimapPOI.draw(p, mm.marks, d, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)
			item.badge.Name = "POI_" .. p.id
			item.badge.ZIndex = if p.minor then (if lit then 11 else 9) elseif lit then 12 else 10
			m.places[p.id] = item
			table.insert(m.items, item)
		end
	end
	for _, p in MinimapPOI.PLACES do
		upsertPlace(p)
	end
	-- MapMarkers
	local function drop(id: string)
		local it = m.markers[id]
		if it then
			if it.tween then
				it.tween:Cancel()
			end
			it.badge:Destroy()
			if it.pointer then
				it.pointer:Destroy()
			end
			m.markers[id] = nil
		end
	end
	local function place(it: any)
		if it.pinned then
			return -- (placed after each minimap update)
		end
		-- on a place's badge (Home, a garage, the bank): at that badge's upper right instead, so both show
		for _, d in m.items do
			local dx, dz = (it.pos.X - d.pos.X) * mm.k, (it.pos.Z - d.pos.Z) * mm.k
			if dx * dx + dz * dz < ((d.d + it.d) * 0.5) ^ 2 then
				local o = math.floor((d.d + it.d) * 0.36 + 0.5)
				it.badge.Position = canvasPos(mm, d.pos.X, d.pos.Z, o, -o)
				return
			end
		end
		it.badge.Position = canvasPos(mm, it.pos.X, it.pos.Z)
	end
	local function upsert(id: string)
		local mk = MapMarkers.get(id)
		if not mk or not MinimapPOI.shows(id) then
			drop(id) -- (gone, or a kind Marks has off)
			return
		end
		local it = m.markers[id]
		local lit = MinimapPOI.lit(id, mk)
		local color = if lit then (mk.color or DEFAULT_COLOR) else MinimapPOI.GREY
		local target = mk.pulse == true or id == "target"
		local d = if target then dT elseif lit then dM else dQ
		local look = mk.icon .. "|" .. tostring(color) .. "|" .. tostring(mk.pinned) .. "|" .. tostring(mk.pulse) .. "|" .. tostring(mk.z) .. "|" .. tostring(lit)
		if it and it.look ~= look then
			drop(id)
			it = nil
		end
		if not it then
			local parent = if mk.pinned then mm.overlay else mm.marks
			it = { id = id, look = look, pinned = mk.pinned == true, d = d, color = color, z = mk.z or 0 }
			it.badge = MapIcons.badge(parent, d, mk.icon, color, UDim2.fromScale(0.5, 0.5), if lit then nil else MinimapPOI.GREY_INK)
			it.badge.Name = "Marker_" .. id
			-- grey ones under the coloured ones
			it.badge.ZIndex = (if mk.pinned then 76 elseif lit then 20 else 14) + math.clamp(math.floor(it.z), -5, 30)
			if mk.pulse then
				it.tween = pulse(it.badge)
			end
			if mk.pinned then
				it.pointer = pointer(mm.overlay, d, color)
			end
			m.markers[id] = it
		end
		it.pos = mk.pos
		place(it)
	end
	for id in MapMarkers.all() do
		upsert(id)
	end
	table.insert(m.conns, MapMarkers.Changed:Connect(upsert))
	table.insert(m.conns, MinimapPOI.LitChanged:Connect(function()
		for _, p in MinimapPOI.PLACES do
			upsertPlace(p) -- (first: a marker on a place's badge sits at its upper right)
		end
		for id in MapMarkers.all() do
			upsert(id)
		end
	end))
	m.drop = drop
	m.upsert = upsert
	m.upsertPlace = upsertPlace
	-- pinned badges: on the window where in range, else on its rim with the pointer outside them
	mm:hook("MinimapPOI", function(map: any)
		local half = map.half
		local function pin(it: any)
			local rx, rz = map:toWindow(it.pos.X, it.pos.Z)
			local r = it.d / 2
			local edge = half - r - math.max(6, it.d * 0.42) -- (room for the pointer inside the window)
			local mx = math.max(math.abs(rx), math.abs(rz))
			local out = mx > edge
			if out then
				rx, rz = rx / mx * edge, rz / mx * edge
			end
			local p = UDim2.new(0.5, math.floor(rx + 0.5), 0.5, math.floor(rz + 0.5))
			if it.at ~= p then
				it.at = p
				it.badge.Position = p
			end
			local ptr = it.pointer
			if ptr then
				if ptr.Visible ~= out then
					ptr.Visible = out
				end
				if out then
					local len = math.max(1, math.sqrt(rx * rx + rz * rz))
					local ux, uz = rx / len, rz / len
					local gap = r + math.max(4, it.d * 0.22)
					ptr.Position = UDim2.new(0.5, math.floor(rx + ux * gap + 0.5), 0.5, math.floor(rz + uz * gap + 0.5))
					ptr.Rotation = math.floor(math.deg(math.atan2(uz, ux)) + 90 + 0.5)
				end
			end
		end
		-- the rest ride the canvas; far ones are hidden
		local far = (map.range * FAR) ^ 2
		local hx, hz = map.hereX, map.hereZ
		local function cull(it: any, obj: any)
			local dx, dz = it.pos.X - hx, it.pos.Z - hz
			local on = dx * dx + dz * dz < far
			if obj.Visible ~= on then
				obj.Visible = on
			end
		end
		for _, it in m.items do
			cull(it, it.badge)
		end
		for _, it in m.names do
			cull(it, it.label)
		end
		for _, it in m.markers do
			if it.pinned then
				pin(it)
			else
				cull(it, it.badge)
			end
		end
	end)
	return m
end

local function unmount()
	if mounted then
		for _, c in mounted.conns do
			c:Disconnect()
		end
		for id in mounted.markers do
			mounted.drop(id)
		end
		if mounted.minimap and mounted.minimap.hook then
			pcall(mounted.minimap.hook, mounted.minimap, "MinimapPOI", nil)
		end
		mounted = nil
	end
end

-- MAP POINTS 2026-11-23: the places made from data show only while they stand in the map. Asked again every 2 s (8 ticks);
-- when one came or went both maps look again (the signal of a quest change).
local standTick = 0
local standWas: string? = nil
local function watchStanding()
	standTick += 1
	if standTick % 8 ~= 1 then
		return
	end
	local bits = table.create(#MinimapPOI.PLACES)
	for i, p in MinimapPOI.PLACES do
		bits[i] = if standing(p) then "1" else "0"
	end
	local now = table.concat(bits)
	if standWas ~= nil and now ~= standWas then
		stateChanged()
	end
	standWas = now
end
MinimapPOI.debugWatchStanding = watchStanding -- (checks)

local function tick()
	watch()
	watchStanding()
	if not UI then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("UIController") :: any) :: any
		end)
		UI = if ok then mod else nil
		if not UI then
			return
		end
	end
	local mm = UI.hud and UI.hud.minimap
	if mounted and (mounted.minimap ~= mm or not mounted.minimap.root.Parent) then
		unmount()
	end
	if not mm or not mm.root or not mm.root.Parent or not mm.overlay then
		return
	end
	if not mounted then
		mounted = build(mm)
	end
end

function MinimapPOI:Start()
	while true do
		local ok, err = pcall(tick)
		if not ok then
			warn("[MinimapPOI]", err)
		end
		task.wait(0.25)
	end
end

-- (edit-mode previews: mount on a minimap made outside the HUD)
function MinimapPOI.mountOn(ui: any, mm: any): any
	UI = ui
	return build(mm)
end

return MinimapPOI
