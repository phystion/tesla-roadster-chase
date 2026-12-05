--!nocheck
-- tools/v2_dump.luau (contract V2, 2026-11-23; Lune): the numbers behind reports/V2_flow.png, read from the STAGED
-- Shared/SkydiveConfig + Shared/Skydive (never typed by hand): the pads, the apex, both ascents sampled, the rings, and
-- three dives flown by tools/v2_flights.luau's autopilots. Writes tools/v2_data/flow.json.
--   lune run tools/v2_dump.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local H = require("./v2_host")
local Fl = require("./v2_flights")
local K, S = H.shared()
local V3 = H.Vector3

local out: any = { pads = {}, ascents = {}, rings = {}, dives = {} }
local function p3(v)
	return { v.X, v.Y, v.Z }
end
out.apex = p3(K.Launch.Apex)
out.time = K.Launch.Time
out.islet = K.Land.Islet
out.world = { street = K.World.Street, sea = K.World.SeaY, rock = K.World.Rock, centre = p3(K.World.Centre), runway = K.World.Runway }
out.canopy = K.Canopy
out.fall = K.Fall
out.area = { p3(K.Area.min), p3(K.Area.max) }
for i, pad in K.Launch.Pads do
	out.pads[i] = { id = pad.id, pos = p3(pad.pos), r = pad.r }
	local list = {}
	local peak = 0
	for k = 0, K.Launch.Time * 8 do
		local t = k / 8
		local pos, vel = S.ascent(i, t, nil)
		peak = math.max(peak, vel.Magnitude)
		table.insert(list, { t, pos.X, pos.Y, pos.Z, vel.Magnitude })
	end
	out.ascents[i] = { samples = list, peak = peak }
end
local rings = S.rings()
for i, r in rings do
	out.rings[i] = { pos = p3(r.pos), face = p3(r.cf.LookVector), radius = r.radius, stack = r.stack }
end

local function add(name: string, plan)
	local r = Fl.fly(S, K, V3, plan)
	table.insert(out.dives, { name = name, trace = r.trace, rings = r.rings, landed = r.landed, t = r.t, strikes = r.strikes, maxFlat = r.maxFlat, maxSink = r.maxSink,
		dist = S.bullDist(r.pos) })
	print(("%-10s landed %s after %.1f s, %d rings (%s), bull %.0f, strikes %d, top flat %.0f, top sink %.0f"):format(name, tostring(r.landed), r.t, #r.rings,
		table.concat(r.rings, " "), S.bullDist(r.pos), r.strikes, r.maxFlat, r.maxSink))
	local ms = {}
	for i = 1, #rings do
		table.insert(ms, if r.miss[i] then ("%d:%.0f"):format(i, r.miss[i]) else ("%d:-"):format(i))
	end
	print("   plane crossings (ring:studs off centre): " .. table.concat(ms, " "))
	for _, b in r.bad do
		print("   bad: " .. b)
	end
end
add("easy", { pad = 1, pilot = Fl.course(S, K, V3, { 2, 5, 8, 11, 14 }, 520, { 16, 17, 18 }, false) })
add("chain", { pad = 2, pilot = Fl.course(S, K, V3, Fl.chain(S, K, V3), 520, { 16, 17, 18 }, true) })
add("nothing", { pad = 1, pilot = function() return nil end })

if not fs.isDir(H.WORK .. "tools/v2_data") then
	fs.writeDir(H.WORK .. "tools/v2_data")
end
fs.writeFile(H.WORK .. "tools/v2_data/flow.json", serde.encode("json", out))
for i, a in out.ascents do
	print(("ascent %d (%s): peak %.0f studs/s"):format(i, out.pads[i].id, a.peak))
end
print("wrote tools/v2_data/flow.json")
