-- m4_dropped.luau (contract M4): what the per-window cap drops, by class (highway / street / lane, court ...), at a few
-- zooms on PC and phone: the staged MapRoadNames.place with the window (capped) against the same with no window.
-- Run: lune run m4_dropped.luau <project root>
local process = require("@lune/process")
local Wm = require("./m4_world")
local ROOT = process.args[1]
local STAGE = "[update 2 tree/map-expansion/fixes/stage_mapnames/src/Client/UI"
for _, dev in Wm.DEVICES do
	local name, phone, screen = dev[1], dev[2], dev[3]
	local M = Wm.open(ROOT, STAGE, phone)
	local v0 = M.at(0.0001, 0, 0, screen)
	local cls: { [string]: number } = {}
	local roads = M.MRN.roads()
	local classOf: { [string]: number } = {}
	for _, r in roads do
		if r.new then
			classOf[M.MRN.short(r.name)] = r.class
		end
	end
	for _, k in { 0.17, 0.2, 0.3, 0.538, 0.85 } do
		local capped = M.MRN.place(k, { phone = phone, maxLabels = 100000, view = { v0.winW, v0.winH } })
		local free = M.MRN.place(k, { phone = phone, maxLabels = 100000 })
		local by = { [0] = { 0, 0 }, [1] = { 0, 0 }, [2] = { 0, 0 } }
		for _, l in free do
			if l.new then
				local c = classOf[l.text] or 1
				by[c][1] += 1
			end
		end
		for _, l in capped do
			if l.new then
				local c = classOf[l.text] or 1
				by[c][2] += 1
			end
		end
		print(("%s k %.3f: new labels kept / with no cap: highways %d / %d, streets %d / %d, lanes and courts %d / %d; whole world %d labels (TextLabels made)"):format(name, k,
			by[0][2], by[0][1], by[1][2], by[1][1], by[2][2], by[2][1], #capped))
	end
end
