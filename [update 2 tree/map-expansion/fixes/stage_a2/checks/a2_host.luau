--!nocheck
-- fixes/stage_a2/checks/a2_host.luau (RING RUN 2026-11-27, contract A2b "C"): fixes/stage_skydive4/checks/v4_host.luau carried over;
-- one change: a path into the stage fixes/stage_a2/src (or its pre/src) whose file the stage does not hold reads today's file
-- from src (the stage holds only the files RING RUN changes). What follows is v4_host's header as it was:
-- tools/v2_host.luau (contract V2, 2026-11-23; Lune 0.10.5): what the V2 offline tools share: Roblox's datatypes (Lune's
-- CFrame.lookAt replaced by Roblox's rule, as tools/g2_check.luau does), the paths, and a loader that runs a staged or src
-- module with a fake `script` and environment. NOT Roblox: no physics, no parts, no engine.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local H = {}
H.ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
H.WORK = H.ROOT .. "[update 2 tree/map-expansion/"
H.ST = H.WORK .. "fixes/stage_skydive2/src/"
H.PRE = H.WORK .. "fixes/stage_skydive2/pre/src/"
H.SRC = H.ROOT .. "src/"
H.A2 = H.WORK .. "fixes/stage_a2/src/"
H.A2PRE = H.WORK .. "fixes/stage_a2/pre/src/"
-- (RING RUN: a stage path the stage lacks = today's file in src)
function H.resolve(path: string): string
	if fs.isFile(path) then
		return path
	end
	for _, base in { H.A2, H.A2PRE } do
		if string.sub(path, 1, #base) == base then
			return H.SRC .. string.sub(path, #base + 1)
		end
	end
	return path
end

local V3 = roblox.Vector3
H.Vector3 = setmetatable({ xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1), zero = V3.new(0, 0, 0), one = V3.new(1, 1, 1) }, { __index = V3 })
local CF = roblox.CFrame
local function lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or V3.new(0, 1, 0))
	if right.Magnitude < 1e-6 then
		right = look:Cross(V3.new(0, 0, 1))
	end
	right = right.Unit
	return CF.fromMatrix(at, right, right:Cross(look), -look)
end
H.CFrame = setmetatable({ lookAt = lookAt, identity = CF.new() }, { __index = CF })
H.Color3 = roblox.Color3
H.Vector2 = roblox.Vector2
H.UDim2 = roblox.UDim2

function H.read(path: string): string
	return (string.gsub(fs.readFile(H.resolve(path)), "\r", ""))
end
function H.exists(path: string): boolean
	return fs.isFile(H.resolve(path))
end
-- compile only (a syntax check): ok, err
function H.compiles(path: string): (boolean, string?)
	local ok, err = pcall(function()
		luau.compile(H.read(path))
	end)
	return ok, if ok then nil else tostring(err)
end
-- run a chunk with an environment: Lune's luau.load does not follow an environment's __index to a custom table, so the
-- environment is a plain table holding the globals a module may read
local BASE = {
	math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring,
	tonumber = tonumber, select = select, pcall = pcall, xpcall = xpcall, error = error, assert = assert, setmetatable = setmetatable,
	getmetatable = getmetatable, rawget = rawget, rawset = rawset, rawequal = rawequal, unpack = unpack, print = print, utf8 = utf8,
	bit32 = bit32, buffer = buffer, coroutine = coroutine, os = os, tick = os.clock, typeof = nil, debug = debug,
}
function H.typeof(v: any): string
	local t = type(v)
	if t == "userdata" or t == "vector" then
		local ok, name = pcall(function()
			return roblox.typeof and roblox.typeof(v)
		end)
		if ok and type(name) == "string" then
			return name
		end
		local s = tostring(v)
		-- (Lune prints datatypes as their values: tell them by what they answer to)
		local okV = pcall(function() return v.Magnitude and v.Z end)
		if okV and pcall(function() return v:Cross(v) end) then
			return "Vector3"
		end
		if pcall(function() return v.LookVector end) then
			return "CFrame"
		end
		return s
	end
	return t
end
function H.env(extra: { [string]: any }?): { [string]: any }
	local e = table.clone(BASE)
	e.typeof = H.typeof
	e.Vector3, e.CFrame, e.Color3, e.Vector2, e.UDim2 = H.Vector3, H.CFrame, H.Color3, H.Vector2, H.UDim2
	e.warn = function() end
	for k, v in extra or {} do
		e[k] = v
	end
	return e
end
function H.run(path: string, env: { [string]: any }, ...): ...any
	local fn = luau.load(H.read(path), { debugName = path, environment = env })
	return fn(...)
end

-- the two pure modules (staged), loaded once: K (SkydiveConfig), S (Skydive), V (SkydiveView, when it exists)
function H.shared(dir: string?): (any, any, any)
	local base = dir or H.ST
	local mods: { [string]: any } = {}
	local function load(name: string): any
		if mods[name] ~= nil then
			return mods[name]
		end
		local scriptObj = { Name = name, Parent = { WaitForChild = function(_, n) return { __name = n } end, FindFirstChild = function(_, n) return { __name = n } end } }
		local env = H.env({ script = scriptObj })
		env.require = function(tok: any)
			return load(tok.__name)
		end
		mods[name] = H.run(base .. "Shared/" .. name .. ".lua", env)
		return mods[name]
	end
	local K, S = load("SkydiveConfig"), load("Skydive")
	local V = if H.exists(base .. "Shared/SkydiveView.lua") then load("SkydiveView") else nil
	return K, S, V
end

return H
