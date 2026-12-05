--!nocheck
-- Contract X (side roads), offline (Lune 0.10.5): loads the map expansion's layouts the way layout.lua / common.lua do
-- (loadstring, called with C; the mainland's reads City 2's layout through C.city2; the rural layout loads the four
-- standing ones through C.load) and the game's road data (src/Shared/RoadNetwork.lua, a pure module). Read only.
-- Modelled on contract L's offline loader (lib.luau in that session's scratchpad).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local CITY2 = ROOT .. "[update 2 tree/city2/"
local M = { ROOT = ROOT, WORK = WORK, V3 = roblox.Vector3 }

local function envOf(flags: any?): any
	local G = setmetatable(flags or {}, { __index = _G })
	return setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, _G = G }, { __index = _G })
end
M.envOf = envOf

-- a fake C with the loaders a layout uses (C.city2, C.load), reading this PC's files
function M.fakeC(flags: any?): any
	local C = {}
	function C.city2(p: string, ...)
		local s = (string.gsub(fs.readFile(CITY2 .. p), "\r", ""))
		return luau.load(s, { debugName = "city2/" .. p, environment = envOf(flags) })(C, ...)
	end
	function C.load(p: string, ...)
		local s = (string.gsub(fs.readFile(WORK .. p), "\r", ""))
		return luau.load(s, { debugName = p, environment = envOf(flags) })(...)
	end
	return C
end

-- a region's layout from layouts/<region>.lua (or another folder), as layout.lua returns it
function M.load(region: string, flags: any?, folder: string?): any
	local path = WORK .. (folder or "layouts") .. "/" .. region .. ".lua"
	local src = fs.readFile(path)
	assert(not string.find(src, "\r"), path .. " has CR line ends")
	for i = 1, #src do
		assert(string.byte(src, i) < 128, path .. " has a non-ASCII byte at " .. i)
	end
	local C = M.fakeC(flags)
	local W = luau.load(src, { debugName = (folder or "layouts") .. "/" .. region, environment = envOf(flags) })(C)
	W.region = region
	return W
end

-- the game's road data as it stands in src (every region's block in it)
function M.roads(path: string?): any
	local src = fs.readFile(path or (ROOT .. "src/Shared/RoadNetwork.lua"))
	src = string.gsub(src, "\r", "")
	return luau.load(src, { debugName = "RoadNetwork", environment = envOf() })()
end

function M.compiles(path: string): (boolean, string?)
	local ok, err = pcall(luau.compile, fs.readFile(path))
	return ok, if ok then nil else tostring(err)
end

-- a value as text, tables with sorted keys (functions as "<fn>"): for byte-for-byte comparisons of layouts' data
local function show(v: any, depth: number?): string
	local t = typeof(v)
	if t == "Vector3" then return ("(%.3f, %.3f, %.3f)"):format(v.X, v.Y, v.Z) end
	if t == "number" then
		if v == math.huge then return "inf" elseif v == -math.huge then return "-inf" end
		return if v % 1 == 0 then ("%d"):format(v) else ("%.4f"):format(v)
	end
	if t == "function" then return "<fn>" end
	if t ~= "table" then return tostring(v) end
	if (depth or 0) > 6 then return "{...}" end
	local n = #v
	local keys, isArray = {}, n > 0
	for k in v do
		if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then isArray = false end
		table.insert(keys, k)
	end
	local out = {}
	if isArray then
		for i = 1, n do out[i] = show(v[i], (depth or 0) + 1) end
	else
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in keys do table.insert(out, tostring(k) .. "=" .. show(v[k], (depth or 0) + 1)) end
	end
	return "{" .. table.concat(out, ", ") .. "}"
end
M.show = show
return M
