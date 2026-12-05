-- map-expansion/common.lua: the C of the map expansion's builders: City 2's (city2/common.lua: lamp, materials, lib,
-- waypoints, ground rays), loaded past its own place guard, with this folder's base, roots and progress names.
-- Refuses any place but the main one with _G.MX_MAIN = true set by the runner, or a local copy named mapx.rbxl.
--   local C = loadstring(game:GetService("HttpService"):GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/common.lua", true))()
--   return C.run("10_clear.lua", "dry")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ROOT = "http://127.0.0.1:58761/"
local CITY2 = ROOT .. "%5Bupdate%202%20tree/city2/"
local MAIN = game.PlaceId == 122379697375766 and _G.MX_MAIN == true
assert(MAIN or (game.Name == "mapx.rbxl" and game.PlaceId == 0), "map-expansion builders refused: this Studio is '" .. game.Name .. "'")
assert(RunService:IsEdit() and not RunService:IsRunning(), "map-expansion builders refused: a test is running")
local fn, err = loadstring((string.gsub(HttpService:GetAsync(CITY2 .. "common.lua", true), "\r", "")), "=city2/common.lua")
assert(fn, err)
local C = fn(true)
C.BASE = ROOT .. "%5Bupdate%202%20tree/map-expansion/"
C.rootName = "MXSouth"
C.job, C.label = "MX", "MX South"
function C.landRoot(): Folder
	return C.lib().folder(C.map, "MXLand") :: Folder
end
function C.removed(name: string): Folder
	local L = C.lib()
	return L.folder(L.folder(ServerStorage, "MXRemoved"), name) :: Folder
end
-- out of the map into C.removed(name), with attribute MXParent = its old parent's full name; and back there
function C.takeOut(inst: Instance, name: string)
	inst:SetAttribute("MXParent", (inst.Parent :: Instance):GetFullName())
	inst.Parent = C.removed(name)
end
function C.putBack(inst: Instance)
	local parent: Instance? = game
	for _, seg in string.split(inst:GetAttribute("MXParent"), ".") do parent = parent and parent:FindFirstChild(seg) end
	assert(parent, "where " .. inst.Name .. " stood is gone: " .. inst:GetAttribute("MXParent"))
	inst:SetAttribute("MXParent", nil)
	inst.Parent = parent
end
-- a City 2 builder run with this C, so C.world() is this folder's layout
function C.city2(path: string, ...)
	local f, e = loadstring(C.fetch(CITY2 .. path), "=city2/" .. path)
	assert(f, e)
	return f(C, ...)
end
return C
