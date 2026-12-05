-- map-update/tools/guard.lua: every map-update tool that writes to Studio calls this first.
-- It refuses any place but the local copy "map update.rbxl" (PlaceId 0) and any running test.
--   local G = loadstring(HttpService:GetAsync(BASE .. "tools/guard.lua", true))()
--   G.check("what")           -- asserts the place, edit mode
--   G.BASE                    -- "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-update/"
--   G.ROOT                    -- "http://127.0.0.1:58761/" (the main project, READ ONLY)
--   G.fetch(path) / G.load(path, ...)   -- a file under map-update/
--   G.lib()                   -- build/map/lib.lua (read from main), its L.roads() pointed at the COPY's RoadNetwork
--   G.waypoint(name)          -- ChangeHistoryService:SetWaypoint
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local CHS = game:GetService("ChangeHistoryService")

local G = {}
G.ROOT = "http://127.0.0.1:58761/"
G.BASE = G.ROOT .. "%5Bupdate%202%20tree/map-update/"
G.PLACE = "map update.rbxl"

function G.check(what: string?)
	assert(game.Name == G.PLACE and game.PlaceId == 0,
		"map-update " .. (what or "tool") .. " refused: this Studio is '" .. game.Name .. "' (PlaceId " .. game.PlaceId .. "), not " .. G.PLACE)
	assert(RunService:IsEdit() and not RunService:IsRunning(), "map-update " .. (what or "tool") .. " refused: a test is running in this Studio")
	return true
end

function G.fetch(path: string): string
	local src = HttpService:GetAsync(G.BASE .. path, true)
	return (string.gsub(src, "\r", ""))
end

function G.load(path: string, ...)
	local fn, err = loadstring(G.fetch(path), "=" .. path)
	assert(fn, err)
	return fn(...)
end

-- the copy's RoadNetwork from disk (map-update/src/ReplicatedStorage/Shared/RoadNetwork.lua)
local rnCache = nil
function G.roads()
	if not rnCache then
		rnCache = G.load("src/ReplicatedStorage/Shared/RoadNetwork.lua")
	end
	return rnCache
end

-- main's build/map/lib.lua, with L.roads() returning the copy's network
function G.lib()
	local src = HttpService:GetAsync(G.ROOT .. "build/map/lib.lua", true)
	local fn, err = loadstring(src, "=build/map/lib.lua")
	assert(fn, err)
	local L = fn()
	L.roads = G.roads
	return L
end

function G.waypoint(name: string)
	CHS:SetWaypoint(name)
end

return G
