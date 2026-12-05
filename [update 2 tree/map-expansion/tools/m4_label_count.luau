-- m4_label_count.luau (contract M4): how many road labels the REAL UI/MapRoadNames.place lays out for the whole world
-- at each zoom with no cap (and how many the world map's cap of 400 keeps), today's file against the staged one; and
-- the most labels inside one PC window (1184 x 574 units) / one phone window (820 x 336) at that zoom.
-- Run: lune run m4_label_count.luau <project root> <MapRoadNames path> [maxLabels]
local process = require("@lune/process")
local Env = require("./m2_env")
local ROOT, MRN = process.args[1], process.args[2]
local E = Env.new({
	root = ROOT,
	ui = { UIKit = "src/Client/UI/UIKit.lua", MapRoadNames = MRN },
	shared = { RoadNetwork = "src/Shared/RoadNetwork.lua" },
})
local MRNm = E.ui("MapRoadNames")
local cap = tonumber(process.args[3]) or 400
for _, k in { 0.0251, 0.05, 0.1, 0.17, 0.2, 0.3, 0.42, 0.538, 0.85 } do
	local all = MRNm.place(k, { maxLabels = 100000 })
	local capped = MRNm.place(k, { maxLabels = cap })
	-- the densest window: labels per window over a grid of window positions
	local function densest(ww: number, wh: number): number
		local best = 0
		local W, H = ww / k, wh / k
		for cx = -19000, 24000, W / 4 do
			for cz = -10000, 10500, H / 4 do
				local n = 0
				for _, lb in all do
					if math.abs(lb.x - cx) < W / 2 and math.abs(lb.z - cz) < H / 2 then
						n += 1
					end
				end
				best = math.max(best, n)
			end
		end
		return best
	end
	print(("k %.4f: %d labels with no cap, %d with the cap of %d; most in one PC window %d, phone window %d"):format(k, #all, #capped, cap,
		densest(1184, 574), densest(820, 336)))
end
