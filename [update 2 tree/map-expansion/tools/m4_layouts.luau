--!nocheck
-- m4_layouts.luau (contract M4, map names), offline: the parts of the standing layouts that hold NAMES or the places
-- names stand on, as JSON for m4_names.py: each region's W.Map (name, roads, row, marks), its district tables' small
-- fields (W.Z1 districts / landmarks / lots, W.Z1c, W.Z2 / Z2b, W.Z3b, W.Z4b, W.T1b, W.CloudNine), its grids, every
-- chain's name and points, the side roads' places. Depth-limited; Vector3 -> { x, y, z }; functions dropped.
--   lune run m4_layouts.luau <out.json>
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local L = require("./x_lib")
local OUT = process.args[1]

local function plain(v: any, depth: number, seen: any): any
	local t = typeof(v)
	if t == "Vector3" then
		return { v.X, v.Y, v.Z }
	elseif t == "CFrame" then
		local p = v.Position
		return { p.X, p.Y, p.Z }
	elseif t == "number" or t == "string" or t == "boolean" then
		return v
	elseif t == "table" then
		if depth <= 0 or seen[v] then
			return nil
		end
		seen[v] = true
		local out = {}
		local n = 0
		for k, x in v do
			n += 1
			if n > 3000 then
				break
			end
			local p = plain(x, depth - 1, seen)
			if p ~= nil then
				out[tostring(k)] = p
			end
		end
		seen[v] = nil
		return out
	end
	return nil
end

local REG = { "south", "main", "west", "east", "sky", "rural" }
local KEEP = { "Z1", "Z1c", "Z2", "Z2b", "Z3b", "Z4b", "T1b", "CloudNine", "City" }
local SKIP = { bays = true, walks = true, trees = true, kerb = true, props = true, walls = true, piers = true, seam = true, goneSegs = true,
	edges = true, flat = true, buildings = true, benches = true, pools = true }
local world = {}
for _, r in REG do
	local ok, w = pcall(L.load, r)
	if not ok then
		print("FAILED " .. r .. ": " .. tostring(w))
		continue
	end
	local R: any = { map = plain(w.Map, 4, {}), grids = {}, chains = {} }
	for _, g in w.Grids or {} do
		table.insert(R.grids, { tag = g.tag, prefix = g.prefix, district = g.district, box = g.box, axis = g.axis })
	end
	for _, ch in w.Chains or {} do
		local pts = {}
		for i, p in ch.pts or {} do
			pts[i] = { math.floor(p.X * 10 + 0.5) / 10, math.floor(p.Y * 10 + 0.5) / 10, math.floor(p.Z * 10 + 0.5) / 10 }
		end
		table.insert(R.chains, { name = ch.name, kind = ch.kind, width = ch.width, traffic = ch.traffic ~= false, district = ch.district, pts = pts })
	end
	for _, key in KEEP do
		local z = w[key]
		if type(z) == "table" then
			local out = {}
			for k, v in z do
				if not SKIP[k] then
					out[tostring(k)] = plain(v, 4, {})
				end
			end
			R[key] = out
		end
	end
	if r == "rural" then
		local places = {}
		for _, p in w.Places or {} do
			table.insert(places, { id = p.id, kind = p.kind, style = p.style, road = p.road, front = plain(p.front, 1, {}), w = p.w, d = p.d })
		end
		R.places = places
		local roads = {}
		for _, rd in w.Roads or {} do
			table.insert(roads, { name = rd.name })
		end
		R.roads = roads
	end
	world[r] = R
	print(("%s: %d chains, %d grids"):format(r, #R.chains, #R.grids))
end
fs.writeFile(OUT, serde.encode("json", world))
print("written " .. OUT)
