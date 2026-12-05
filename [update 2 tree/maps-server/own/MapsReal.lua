--!strict
-- MapsReal ([MAPS] Testing Server only): a player's REAL save of Tesla Roadster Chase, read only. User: "the data from the actual
-- game should apply to this, but not the other way around"; asked how, since one experience can't open another's DataStore:
-- "Read-only key".
-- HOW: Roblox's web API for data stores (Open Cloud v2, GetDataStoreEntry), which a game server may call through HttpService
-- with an API key kept as a Secret of this experience:
--   GET https://apis.roblox.com/cloud/v2/universes/<Universe>/data-stores/<Store>/entries/p_<UserId>     header x-api-key
-- The main game keeps { version, profile, session } under "p_<UserId>" (its DataService); this returns `profile`, as stored.
-- DataService here (maps-server/tools/patches.py) takes it in place of its own store and never saves that session, so nothing
-- of a test session is written anywhere. This module only ever sends GET; the key itself should be made read-only, which makes
-- "not the other way around" certain whatever any code does.
-- THE USER SETS UP (I can't handle keys or security settings):
--   1. an API key owned by the group, Data Stores API, experience Tesla Roadster Chase, the one operation "Read entry"
--      (universe-datastores.objects:read), accepted IPs 0.0.0.0/0;
--   2. a Secret named `Secret` below in the [MAPS] Testing Server experience (Creator Hub > the experience > Secrets), its value
--      the key, its domain apis.roblox.com;
--   3. "Allow HTTP Requests" on for the testing experience (Game Settings > Security).
-- Until all three are there every fetch fails quietly and the test server uses its own store as before.
-- Player attribute `MapsRealData` says what happened: "loaded", "none" (no save in the real game), or "off: <why>".
local HttpService = game:GetService("HttpService")

local MapsReal = {}

MapsReal.Universe = 10772217708 -- Tesla Roadster Chase (its place: 122379697375766)
MapsReal.Store = "RoadsterEscapeOpen_v1" -- the main game's STORE_NAME
MapsReal.Secret = "MainGameReadKey"
MapsReal.Tries = 3
MapsReal.last = {} :: { [number]: string } -- (checks) userId -> what the last fetch said

local function note(player: any, what: string)
	MapsReal.last[player.UserId] = what
	pcall(function()
		player:SetAttribute("MapsRealData", what)
	end)
end

-- The player's stored profile from the real game (a table as stored: DataService sanitizes it), or nil. Yields.
function MapsReal.fetch(player: any): any?
	local okS, secret = pcall(function()
		return HttpService:GetSecret(MapsReal.Secret)
	end)
	if not okS then
		note(player, "off: no secret " .. MapsReal.Secret)
		return nil
	end
	local url = ("https://apis.roblox.com/cloud/v2/universes/%d/data-stores/%s/entries/p_%d"):format(MapsReal.Universe, MapsReal.Store, player.UserId)
	local why = "no answer"
	for try = 1, MapsReal.Tries do
		local ok, res = pcall(function()
			return HttpService:RequestAsync({ Url = url, Method = "GET", Headers = { ["x-api-key"] = secret } })
		end)
		if ok and type(res) == "table" then
			if res.Success then
				local okJ, body = pcall(function()
					return HttpService:JSONDecode(res.Body)
				end)
				local value = if okJ and type(body) == "table" then body.value else nil
				if type(value) == "table" and type(value.profile) == "table" then
					note(player, "loaded")
					return value.profile
				end
				note(player, "none")
				return nil
			elseif res.StatusCode == 404 then
				note(player, "none") -- never played the real game
				return nil
			elseif res.StatusCode == 401 or res.StatusCode == 403 then
				note(player, "off: the key was refused (" .. tostring(res.StatusCode) .. ")")
				return nil
			end
			why = "HTTP " .. tostring(res.StatusCode)
		else
			why = string.sub(tostring(res), 1, 80)
			if string.find(why, "not enabled", 1, true) or string.find(why, "Http requests", 1, true) then
				break -- HttpEnabled is off: no use trying again
			end
		end
		if try < MapsReal.Tries then
			task.wait(1.5 * try)
		end
	end
	note(player, "off: " .. why)
	return nil
end

return MapsReal
