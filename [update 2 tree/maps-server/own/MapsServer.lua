--!strict
-- MapsServer: the [MAPS] Testing Server's own switches (this module exists only there; maps-server/tools/patches.py makes the main
-- game's scripts ask it). User, 2026-11-14: "add the npc cars from tesla roadster chase, add the hud, add the datasaves from tesla
-- roadster chase - but make it so players can adjust car/ have same car as game, and then also make it so players dont ever make /
-- lose money. so no fines, add police too"; one place per map; day / night adjustable on each.
local MapsServer = {}

MapsServer.Enabled = true

-- MONEY (user: "players dont ever make / lose money"; of a first version that gave everyone $100,000,000: "dont give everyone
-- 100million, unless thats only for me"; then, offered the real game's saves through a read-only key: "we dont need to make it
-- 1:1 with what you have we can just give the player a lot of cash its fine. For the TEST server only"). So: every player
-- holds Cash here, pinned (DataService sets it on every push); nothing is ever earned, taken or fined, and every price is paid
-- with nothing. The real game's saves are NOT read (own/MapsReal.lua is kept in the folder, not installed).
MapsServer.Cash = 100000000
function MapsServer.cashOf(_userId: number, _current: number?): number
	return MapsServer.Cash
end

-- NOTHING LOCKED (user: "dont make any thing locked this is a test server"): every profile owns every item of every slot
-- (Config.Cosmetics: paints, rims, wings, engines, the car bodies, pass and event items too), set where the profile is pushed
-- (DataService), and no police mode is locked by the car's upgrades (ChaseConfig.locked answers false here).
function MapsServer.unlockAll(profile: any, Config: any)
	if type(profile) ~= "table" or type(Config) ~= "table" or type(Config.Cosmetics) ~= "table" then
		return
	end
	if type(profile.owned) ~= "table" then
		profile.owned = {}
	end
	for slot, list in Config.Cosmetics do
		local own = profile.owned[slot]
		if type(own) ~= "table" then
			own = {}
			profile.owned[slot] = own
		end
		for _, item in list do
			if type(item) == "table" and item.id ~= nil then
				own[item.id] = true
			end
		end
	end
end

-- What is tied to the main game's own map and so off here. A map gets one back when it has what that needs:
--   tutorial   the first-play tutorial (its chase and places are the main map's)
--   missions   the story people, their quests and platforms (all at the main map's coordinates)
--   races      the scheduled and street / sky races (tracks on the main map)
--   traffic    the street cars: they drive the road network, so they need this map's own (roads)
--   roads      the road network itself: without it the police follow the trail their target drove (Lib/MapsTrail)
-- (roads / traffic: ON in a place that holds ReplicatedStorage.MapsRoads, the road network tools/mapscan.lua makes from the
-- map's scan; user: "also add cars on roads")
local hasRoads = game:GetService("ReplicatedStorage"):FindFirstChild("MapsRoads") ~= nil
MapsServer.Off = {
	tutorial = true,
	missions = true,
	races = true,
	traffic = not hasRoads,
	roads = not hasRoads,
} :: { [string]: boolean }

-- THE MAPS = the places the experience has (Services/MapsService asks Roblox for them; user: "dont make any thing locked",
-- "ok first unlock all places": no list of maps waits here for place ids any more). This only gives a place its word on the
-- map bar and in SETTINGS: by its PlaceId (Names), else by a word in the place's own name (Words), else the name itself.
-- (user, 2026-11-14, of the bar as it showed live, DAYTON / NIGHT CITY / SHUTO: "call the left one open field, middle night city,
-- right one highway"; the bar's order is by PlaceId, which is that order)
MapsServer.Names = {
	[89129405486061] = "NIGHT CITY", -- the experience's start place
	[117222574228254] = "HIGHWAY", -- Shuto Expressway (published by the user 2026-11-14 as "Cedar_RB's Place: 11142026_2")
	[79028225093682] = "OPEN FIELD", -- Ashford's Dayton County (published as "Cedar_RB's Place: 11142026_3")
} :: { [number]: string }
MapsServer.Words = {
	{ "night", "NIGHT CITY" }, { "shuto", "SHUTO" }, { "usa", "BIG USA" }, { "dayton", "DAYTON" }, { "ashford", "DAYTON" },
}
function MapsServer.label(id: number, name: string?): string
	if MapsServer.Names[id] then
		return MapsServer.Names[id]
	end
	local low = string.lower(name or "")
	for _, w in MapsServer.Words do
		if string.find(low, w[1], 1, true) then
			return w[2]
		end
	end
	local clean = string.upper((string.gsub(name or "", "%b[]", "")))
	clean = string.gsub(string.gsub(clean, "^%s+", ""), "%s+$", "")
	if #clean > 16 then
		clean = string.sub(clean, 1, 16)
	end
	return if clean == "" then "MAP" else clean
end

-- Seconds between the street cars of one route (ChaseConfig.Traffic.Express.Gap here): this map's own number, worked out by
-- tools/mapscan.lua from the length of its roads so that the plan's cap of cars covers the whole map (MapsRoads.gap).
function MapsServer.trafficGap(): { Min: number, Mean: number }
	local src = game:GetService("ReplicatedStorage"):FindFirstChild("MapsRoads")
	local ok, data = pcall(function(): any
		return if src and src:IsA("ModuleScript") then require(src) else nil
	end)
	local g = if ok and type(data) == "table" and type(data.gap) == "number" then math.clamp(data.gap, 1.4, 120) else 4
	return { Min = g * 0.6, Mean = g }
end

function MapsServer.off(what: string): boolean
	return MapsServer.Enabled and MapsServer.Off[what] == true
end

return MapsServer
