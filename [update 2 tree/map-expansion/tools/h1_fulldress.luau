--!nocheck
-- tools/h1_fulldress.luau (contract H1): what a kit building costs fully dressed (every side's windows, corners, add-ons:
-- lean step 0) against its default cap (Kit.cap), for the sample sheet's buildings. For a caller who wants the backs and
-- sides dressed (spec.maxParts = the "full" number below): the price of each step is in reports/H1.md section 4.
--   lune run tools/h1_fulldress.luau   (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local E = luau.load(fs.readFile(MX .. "tools/h1_env.luau"), { debugName = "h1_env" })()
local world = E.world({ scramble = false })
local Kit = E.kit(world)
Kit.prepare()
local lines = {}
local function say(s)
	print(s)
	table.insert(lines, s)
end
say(("%-20s %-7s %-10s %3s %-8s | %8s %5s | %6s | %s"):format("building", "look", "w x d", "st", "roof", "default", "lean", "full", "x"))
local sumD, sumF = 0, 0
for _, look in Kit.SAMPLE_ORDER do
	for j, sp in Kit.SAMPLES[look] do
		local s = table.clone(sp)
		s.look = sp.look or look
		s.name = ("Sample_%s_%d"):format(look, j)
		local P = Kit.plan(s)
		local f = table.clone(s)
		f.maxParts = 100000
		local F = Kit.plan(f)
		local est = Kit.estimate(f)
		assert(est == F.parts, "estimate " .. est .. " plan " .. F.parts)
		sumD += P.parts
		sumF += F.parts
		say(("%-20s %-7s %-10s %3d %-8s | %8d %5d | %6d | %.2f"):format(s.name, s.look, ("%gx%g"):format(s.w, s.d), s.storeys, P.roofKind, P.parts, P.lean, F.parts, F.parts / P.parts))
	end
end
say(("all: default %d parts, fully dressed %d (x%.2f)"):format(sumD, sumF, sumF / sumD))
fs.writeFile(MX .. "tools/h1_data/fulldress_last.txt", table.concat(lines, "\n") .. "\n")
