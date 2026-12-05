--!nocheck
-- tools/f4_rng_check.luau (contract F4): 76_scale_fix.lua's F.rng from neighbouring names: the first draws must not agree
-- (lots a digit apart chose the same plan before the seed was stirred). lune run tools/f4_rng_check.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local F = luau.load(fs.readFile(MX .. "76_scale_fix.lua"), { debugName = "76_scale_fix.lua" })(nil, "lib")
local firsts, below = {}, 0
for n = 1, 96 do
	local name = ("Workspace.Map.MXBuildings.FillTE.TE_%03d"):format(n)
	local r = F.rng(F.seedOf(name))
	local a = r()
	table.insert(firsts, a)
	if a < 0.65 then below += 1 end
end
table.sort(firsts)
print(("96 neighbouring names: first draws %.3f .. %.3f, median %.3f; under 0.65: %d (about 62 expected)"):format(firsts[1], firsts[#firsts], firsts[48], below))
