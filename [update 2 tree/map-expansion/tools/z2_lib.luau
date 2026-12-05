--!nocheck
-- tools/z2_lib.luau (contract Z2): a helper of the z2 tools, read only.
-- Z2 offline (Lune): loads a region's layout from a file the way layout.lua / common.lua do (loadstring, called with C;
-- the mainland's reads City 2's layout through C.city2). Read only. (After contract L's lib.luau, with a file path.)
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local CITY2 = ROOT .. "[update 2 tree/city2/"
local M = { ROOT = ROOT, WORK = WORK, V3 = roblox.Vector3 }
function M.read(path: string): string
	return fs.readFile(path)
end
-- path: a layout file; region: its W.region; flags: the _G the layout sees
function M.loadFile(path: string, region: string, flags: any?)
	local src = fs.readFile(path)
	assert(not string.find(src, "\r"), path .. " has CR line ends")
	for i = 1, #src do
		assert(string.byte(src, i) < 128, path .. " has a non-ASCII byte at " .. i)
	end
	local G = setmetatable(flags or {}, { __index = _G })
	local env = setmetatable({ Vector3 = roblox.Vector3, _G = G }, { __index = _G })
	local C = {}
	function C.city2(p: string, ...)
		local s = (string.gsub(fs.readFile(CITY2 .. p), "\r", ""))
		return luau.load(s, { debugName = "city2/" .. p, environment = setmetatable({ Vector3 = roblox.Vector3 }, { __index = _G }) })(C, ...)
	end
	local W = luau.load(src, { debugName = path, environment = env })(C)
	W.region = region
	return W
end
function M.compiles(path: string): (boolean, string?)
	local ok, err = pcall(luau.compile, fs.readFile(path))
	return ok, if ok then nil else tostring(err)
end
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
function M.flatLen(pts): number
	local len = 0
	for i = 2, #pts do len += (pts[i] - pts[i - 1]).Magnitude end
	return len
end
return M
