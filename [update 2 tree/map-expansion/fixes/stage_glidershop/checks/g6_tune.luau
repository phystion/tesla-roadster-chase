--!nocheck
-- tuning aid (not a check): candidate Glider view numbers -> per device the worst overshoot over all nine gliders (std + x1.3
-- bodies), the subject's size, the eye's place
_G.G6_FRAME_LIB = true
local L = require("./g6_lib")
local Fr = require("./g6_frame")
local V3 = L.V3

local function run(label, views, phone)
	print("== " .. label)
	for _, d in L.DEVICES do
		local pn = L.panels(d)
		if pn.phone ~= phone then
			continue
		end
		local worst, soft, hMin, wMax = -math.huge, 0, math.huge, 0
		local eyeBad = 0
		local ub = { math.huge, math.huge, -math.huge, -math.huge }
		for _, id in Fr.IDS do
			for _, bo in { {}, { k = 1.3 } } do
				local r = Fr.measure(d, id, bo, views)
				local ok, over, s = Fr.judge(d, r.box)
				worst = math.max(worst, over)
				soft = math.max(soft, s)
				hMin = math.min(hMin, r.box[4] - r.box[2])
				wMax = math.max(wMax, r.box[3] - r.box[1])
				ub[1], ub[2] = math.min(ub[1], r.box[1]), math.min(ub[2], r.box[2])
				ub[3], ub[4] = math.max(ub[3], r.box[3]), math.max(ub[4], r.box[4])
				for _, e in r.eyes do
					if math.abs(e.X) > 47 or e.Z > 41.5 or e.Z < -47.5 or e.Y > 26.5 or e.Y < 0.6 then
						eyeBad += 1
					end
				end
			end
		end
		local f = pn.free
		print(("%-15s worst %+.3f soft %.2f | union x %.3f..%.3f y %.3f..%.3f | free x %.3f..%.3f y %.3f..%.3f | min h %.3f max w %.3f eyeBad %d"):format(
			d[1], worst, soft, ub[1], ub[3], ub[2], ub[4], f[1], f[3], f[2], f[4], hMin, wMax, eyeBad))
	end
end

local cands = _G.G6_CANDS or { { "staged (non-phone)", nil, false }, { "staged (phone)", nil, true } }
for _, c in cands do
	run(c[1], c[2], c[3])
end
