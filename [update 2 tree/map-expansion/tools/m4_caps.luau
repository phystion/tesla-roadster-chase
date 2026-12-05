-- m4_caps.luau (contract M4, MAP NAMES 2026-11-24; the planning session's CHANGES: "no view may hold more street labels
-- than Downtown's worst view holds today at the same zoom on the same device"): MEASURES, with TODAY'S scripts
-- (src/Client/UI: the real WorldMap places every road label with its words and badges as obstacles), at every zoom step
-- of the world map (x1.1 a step from the whole map to the closest zoom, finer than its + / - buttons' x1.25, and both sides
-- of 0.17 / 0.24 where streets / dirt roads get names) on a PC window and on
-- a phone window: the most street labels any window holds whose middle lies in the main city (the old map's ring:
-- Downtown, Uptown, the parks), windows slid over a grid of 1/16 of a window. Writes them into map_names.lua between
-- "-- CAPS BEGIN" and "-- CAPS END" (the one table), and m4_data/caps_today.json.
-- Run: lune run m4_caps.luau <project root>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Wm = require("./m4_world")

local ROOT = process.args[1]
local MX = ROOT .. "/[update 2 tree/map-expansion/"
local CITY, DEVICES, worst = Wm.CITY, Wm.DEVICES, Wm.worst
local Caps = { steps = Wm.steps }

local out = { today = {} }
local capLines = {}
for _, dev in DEVICES do
	local name, phone, screen = dev[1], dev[2], dev[3]
	local M = Wm.open(ROOT, "src/Client/UI", phone)
	local ks, v0 = Caps.steps(M, screen)
	local rows = {}
	local steps = {}
	for _, k in ks do
		local v = M.at(k, 0, 0, screen)
		local n, bx, bz = worst(v.roads, v.k, v.winW, v.winH, CITY)
		local any = worst(v.roads, v.k, v.winW, v.winH, nil)
		table.insert(rows, { k = v.k, downtownWorst = n, at = { bx, bz }, worldWorst = any, labels = #v.roads })
		table.insert(steps, ("{ %s, %d }"):format((string.gsub(string.format("%.4f", v.k), "0+$", "")), n))
		print(("  %s k %.4f (x%.1f): Downtown's worst window %d labels (at %d, %d); worst anywhere today %d; %d labels in the world"):format(name, v.k,
			v.k / v0.kMin, n, bx, bz, any, #v.roads))
	end
	out.today[name] = { window = { v0.winW, v0.winH }, kMin = v0.kMin, kMax = v0.kMax, rows = rows }
	table.insert(capLines, ("\t\t%s = { window = { %d, %d }, steps = { %s } },"):format(name, v0.winW, v0.winH, table.concat(steps, ", ")))
end
fs.writeFile(MX .. "tools/m4_data/caps_today.json", serde.encode("json", out, true))
local path = MX .. "map_names.lua"
local src = fs.readFile(path)
local a = string.find(src, "\t-- CAPS BEGIN\n", 1, true)
local b = string.find(src, "\t-- CAPS END\n", 1, true)
assert(a and b and b > a, "map_names.lua: the CAPS markers")
local block = "\t-- CAPS BEGIN\n\t-- (measured by tools/m4_caps.luau on today's UI/MapRoadNames and UI/WorldMap; { k, the most labels in one window })\n"
	.. "\tcaps = {\n" .. table.concat(capLines, "\n") .. "\n\t},\n"
src = string.sub(src, 1, a - 1) .. block .. string.sub(src, b)
fs.writeFile(path, src)
print("m4_caps: written into map_names.lua and m4_data/caps_today.json")
