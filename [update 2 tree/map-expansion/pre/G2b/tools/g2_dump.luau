--!nocheck
-- Contract G2 (things to do), offline (Lune 0.10.5): every standing layout's chains, grids and the side roads' places,
-- groves, rocks and boost pads, as one JSON file for the design tools (tools/g2_design.py, g2_plan.py). Read only.
--   lune run tools/g2_dump.luau <out.json>
-- Reuses contract X's loader (tools/x_lib.luau: the layouts loaded the way layout.lua / common.lua load them).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local L = require("./x_lib")
local out = process.args[1]
assert(out, "lune run g2_dump.luau <out.json>")
local REG = { "south", "main", "west", "east", "sky", "rural" }
local function v3(p) return { p.X, p.Y, p.Z } end
local world = { regions = {} }
for _, r in REG do
	local ok, w = pcall(L.load, r)
	if not ok then
		print("FAILED to load " .. r .. ": " .. tostring(w))
		continue
	end
	local chains = {}
	for _, ch in w.Chains or {} do
		local pts = {}
		for i, p in ch.pts do pts[i] = v3(p) end
		table.insert(chains, { name = ch.name, kind = ch.kind, width = ch.width, widths = ch.widths, lanes = ch.lanes,
			raised = ch.raised == true, piers = ch.piers == true, traffic = ch.traffic ~= false, closed = ch.closed == true,
			root = ch.root, pts = pts, nodes = ch.nodes, lowStart = ch.lowStart == true, endPad = ch.endPad })
	end
	local grids = {}
	for _, g in w.Grids or {} do
		table.insert(grids, { tag = g.tag, prefix = g.prefix, box = g.box })
	end
	local R = { chains = chains, grids = grids, bounds = w.Bounds, tag = w.tag, root = w.root }
	local land = w.Land or w.Island
	if land then R.land = { corners = land.corners, round = land.round } end
	if r == "rural" then
		local places = {}
		for _, p in w.Places do
			table.insert(places, { id = p.id, kind = p.kind, style = p.style, road = p.road, front = v3(p.front), n = v3(p.n),
				w = p.w, d = p.d, roadY = p.roadY, atEnd = p.atEnd, gap = p.opts and p.opts.gap, pier = p.opts and p.opts.pier })
		end
		R.places = places
		local roads = {}
		for _, rd in w.Roads do
			local pts = {}
			for i, p in rd.pts do pts[i] = v3(p) end
			table.insert(roads, { name = rd.name, region = rd.region, start = rd.start[1], finish = rd.finish[1], pts = pts, tees = rd.tees })
		end
		R.roads = roads
		R.trees = w.Trees
		R.rocks = w.Rocks
		R.boosts = w.Boosts
		R.stems = w.Stems
	end
	-- the designed ground on a 64-stud grid over the region's bounds (W.height), where the layout has one
	if type(w.height) == "function" and w.Bounds then
		local b = w.Bounds
		local step = 64
		local hs = {}
		local nx = math.floor((b.x1 - b.x0) / step) + 1
		local nz = math.floor((b.z1 - b.z0) / step) + 1
		if r ~= "rural" and r ~= "sky" then
			for iz = 0, nz - 1 do
				for ix = 0, nx - 1 do
					local x, z = b.x0 + ix * step, b.z0 + iz * step
					local okH, h = pcall(w.height, x, z)
					table.insert(hs, if okH and type(h) == "number" then math.floor(h * 10 + 0.5) / 10 else -999)
				end
			end
			R.height = { x0 = b.x0, z0 = b.z0, step = step, nx = nx, nz = nz, h = hs }
		end
	end
	world.regions[r] = R
	print(("%s: %d chains"):format(r, #chains))
end
fs.writeFile(out, serde.encode("json", world))
print("written " .. out)
