-- ref-map-car/tools/guard.lua: every ref-map-car tool calls this first.
-- Guard by exclusion: the tools run in ANY place except Tesla Roadster Chase itself (PlaceId 122379697375766, or a
-- place that has ReplicatedStorage.RoadsterEscape or the game's own ServerScriptService.Services.VehicleService), and
-- writes are refused while a test runs.
--   local G = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/ref-map-car/tools/guard.lua", true))()
--   G.check("what", readOnly?) ; G.key -> the place's name as a plain word (file names)
--   G.fetch(path) / G.load(path, ...) : a file under ref-map-car/
--   G.post(name, body) : to tools/recv/<name> (recv.py, port 58764)
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local G = {}
G.ROOT = "http://127.0.0.1:58761/"
G.BASE = G.ROOT .. "%5Bupdate%202%20tree/ref-map-car/"
G.RECV = "http://127.0.0.1:58764/"
G.TAG = "RoadsterKit"
G.REAL_GAME = 122379697375766
G.key = string.lower((string.gsub((string.gsub(game.Name, "%.rbxl$", "")), "[^%w]+", "_")))

function G.realGame()
	local SSS = game:GetService("ServerScriptService")
	local services = SSS:FindFirstChild("Services")
	local kit = SSS:FindFirstChild("RoadsterKit")
	if game.PlaceId == G.REAL_GAME then
		return "PlaceId " .. G.REAL_GAME
	elseif game:GetService("ReplicatedStorage"):FindFirstChild("RoadsterEscape") then
		return "ReplicatedStorage.RoadsterEscape"
	elseif services and services:FindFirstChild("VehicleService") and not (kit and services:IsDescendantOf(kit)) then
		return "ServerScriptService.Services.VehicleService"
	end
	return nil
end

function G.check(what, readOnly)
	what = what or "tool"
	local real = G.realGame()
	assert(not real, "ref-map-car " .. what .. " refused: '" .. game.Name .. "' is Tesla Roadster Chase itself or a copy of it (" .. tostring(real) .. ")")
	if not readOnly then
		assert(RunService:IsEdit() and not RunService:IsRunning(), "ref-map-car " .. what .. " refused: a test is running in this Studio")
	end
	return true
end

function G.fetch(path)
	local src = HttpService:GetAsync(G.BASE .. path, true)
	return (string.gsub(src, "\r", ""))
end

function G.load(path, ...)
	local fn, err = loadstring(G.fetch(path), "=" .. path)
	assert(fn, err)
	return fn(...)
end

function G.post(name, body)
	return HttpService:PostAsync(G.RECV .. name, body, Enum.HttpContentType.TextPlain, false)
end

function G.json(v)
	return HttpService:JSONEncode(v)
end

return G
