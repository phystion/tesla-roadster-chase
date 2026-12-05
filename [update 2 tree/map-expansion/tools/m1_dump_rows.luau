-- m1_dump_rows.luau (contract M1): what Shared/Activities.Places and Shared/BankHeist.Places hold, for the map badges.
-- Run: lune run m1_dump_rows.luau <project root>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ROOT = process.args[1]
local function load(path: string): any
	local src = fs.readFile(ROOT .. "/" .. path)
	local fn = luau.load(src, { debugName = path, environment = { Vector3 = (roblox :: any).Vector3, Color3 = (roblox :: any).Color3, CFrame = (roblox :: any).CFrame, warn = print } })
	return fn()
end

local A = load("src/Shared/Activities.lua")
print("ACTIVITIES", #A.Places)
for i, row in A.Places do
	local keys = {}
	for k in row do
		table.insert(keys, k)
	end
	table.sort(keys)
	local function p3(t: any): string
		if type(t) ~= "table" then
			return "-"
		end
		local p = t.p or (t.box and t.box.p) or t
		if type(p) == "table" and type(p[1]) == "number" then
			return string.format("(%.0f, %.0f, %.0f)", p[1], p[2], p[3])
		end
		return "?"
	end
	print(string.format("%2d %-14s kind=%-8s sub=%-8s name=%-14s start=%s at=%s target=%s group=%s", i, row.id, tostring(row.kind), tostring(row.sub), tostring(row.name),
		p3(row.start), p3(row.at), tostring(row.target ~= nil), tostring(row.group or row.campus or row.labs)))
	print("     keys: " .. table.concat(keys, ","))
end
for k, v in A do
	if k ~= "Places" and k ~= "byId" and k ~= "Pay" and k ~= "Kinds" then
		print("Activities." .. tostring(k), typeof(v))
	end
end
