--!nocheck
-- tools/z2_reallib.luau (contract Z2): a helper of the z2 tools, read only.
-- the REAL build/map/lib.lua loaded in Lune (stand-in services), for its geometry: sections, secPoint, flat, triangle,
-- quad, beam. Its parts go through `onPart(props, class)`.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local H = require("./z2_harness")
local M = {}
function M.load(onPart)
	local src = fs.readFile(H.ROOT .. "build/map/lib.lua")
	local stub = setmetatable({}, { __index = function() return function() end end })
	local env = setmetatable({
		game = { GetService = function() return stub end },
		Vector3 = H.GLOBALS.Vector3, CFrame = H.GLOBALS.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, Vector2 = roblox.Vector2,
		NumberSequence = roblox.NumberSequence, ColorSequence = roblox.ColorSequence,
		Random = H.Random, workspace = setmetatable({ Terrain = {} }, { __index = stub }), Instance = { new = function(c) return { ClassName = c } end },
		RaycastParams = { new = function() return {} end }, OverlapParams = { new = function() return {} end }, UDim2 = roblox.UDim2,
	}, { __index = _G })
	local L = luau.load(src, { debugName = "lib", environment = env })()
	L.part = function(props, class) return onPart(props, class or "Part") end
	return L
end
return M
