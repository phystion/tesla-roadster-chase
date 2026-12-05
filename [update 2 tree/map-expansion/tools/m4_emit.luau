-- m4_emit.luau (contract M4, MAP NAMES 2026-11-24): makes the three map scripts' name text again OFFLINE from THE ONE
-- TABLE map_names.lua, with the same map_names_text.lua the generators run in Studio. No Studio needed.
--   lune run m4_emit.luau <project root> <UI dir in> <UI dir out> [regions = all] [mode = apply]
--   (dirs from the root or absolute; the stage: "[update 2 tree/map-expansion/fixes/stage_mapnames/src/Client/UI")
-- Also writes tools/m4_data/names_table.json (the table as JSON, for the Python picture / report tools) and refuses a
-- table that fails map_names_text.validate.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")

local ROOT, IN, OUT = process.args[1], process.args[2], process.args[3]
local REGIONS = process.args[4] or "all"
local MODE = process.args[5] or "apply"
local MX = ROOT .. "/[update 2 tree/map-expansion/"
local function abs(p: string): string
	return if string.sub(p, 2, 2) == ":" then p else ROOT .. "/" .. p
end
local function load(path: string): any
	return luau.load(fs.readFile(path), { debugName = path })()
end
local D = load(MX .. "map_names.lua")
local T = load(MX .. "map_names_text.lua")
local bad = T.validate(D)
if #bad > 0 then
	print("map_names.lua refused:\n  " .. table.concat(bad, "\n  "))
	process.exit(1)
end
local regions: any = if REGIONS == "all" then "all" else string.split(REGIONS, ",")
for _, name in { "MapRoadNames", "MinimapPOI", "MapData" } do
	local src = fs.readFile(abs(IN) .. "/" .. name .. ".lua")
	assert(not string.find(src, "\r"), name .. ": CR line ends")
	local res, note = T.emit(name, src, D, regions, MODE)
	local again = T.emit(name, res, D, regions, MODE)
	assert(again == res, name .. ": a second run changes the text (not idempotent)")
	local ok, err = pcall(function()
		return luau.compile(res)
	end)
	assert(ok, name .. " does not compile: " .. tostring(err))
	fs.writeFile(abs(OUT) .. "/" .. name .. ".lua", res)
	print(("  %s: %d -> %d bytes; %s"):format(name, #src, #res, note))
end
fs.writeFile(MX .. "tools/m4_data/names_table.json", serde.encode("json", D, true))
print("m4_emit: done -> " .. OUT)
