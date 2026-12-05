--!nocheck
-- tools/v4_course_dump.luau (contract V4, 2026-11-27; Lune 0.10.5): THE TWO COURSES AS DATA for the picture
-- (tools/v4_course_picture.py): today's (SKYDIVE 3: fixes/stage_skydive4/pre/src) and the new one (SKYDIVE 4:
-- fixes/stage_skydive4/src), each ring's centre, way through, radius, kind, section, branch, stage and move, from the real
-- Shared/SkydiveConfig + Shared/Skydive of each. tools/v4_skydive_sim.luau adds the autopilots' paths (v4_data/paths.json).
--   "C:/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe" run tools/v4_course_dump.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local H = require("./v2_host")
local ST = H.WORK .. "fixes/stage_skydive4/src/"
local PRE = H.WORK .. "fixes/stage_skydive4/pre/src/"
local OUT = H.WORK .. "tools/v4_data/"

local function v(p)
	return { p.X, p.Y, p.Z }
end
local function dump(K, S, new)
	local rows = {}
	for i, r in S.rings() do
		local kind = r.kind or (if r.stack == 2 then "canopy" else "line")
		local col = nil
		if new and K.Rings.Kinds and K.Rings.Kinds[kind] then
			local c = K.Rings.Kinds[kind].color
			col = { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
		end
		local mv = nil
		if r.move then
			mv = { axis = v(r.move.axis), amp = r.move.amp, period = r.move.period, phase = r.move.phase, circle = r.move.circle == true }
		end
		table.insert(rows, {
			index = i, pos = v(r.cf.Position), look = v(r.cf.LookVector), r = r.r or r.radius, kind = kind, section = r.section,
			branch = r.branch, stage = r.stage, move = mv, color = col,
		})
	end
	local apex = K.Launch.Apex
	local fwd = S.courseDir()
	return {
		rings = rows, apex = v(apex), fwd = v(fwd), right = { -fwd.Z, 0, fwd.X },
		deck = if K.Sky then K.Sky.DeckY else nil, band = if K.Sky then { K.Sky.Band.top, K.Sky.Band.bottom } else nil,
		islet = { K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z, K.Land.Islet.r }, need = K.Mission.Need, total = #S.rings(),
		openMax = K.Canopy.OpenMaxY, autoOpen = K.Canopy.AutoOpenY, rock = { K.World.Centre.X, K.World.Centre.Z, K.World.Rock.a, K.World.Rock.b, K.World.Rock.top },
		area = { v(K.Area.min), v(K.Area.max) },
	}
end
local K3, S3 = H.shared(PRE)
local K4, S4 = H.shared(ST)
local data = { old = dump(K3, S3, false), new = dump(K4, S4, true) }
if not fs.isDir(OUT) then
	fs.writeDir(OUT)
end
fs.writeFile(OUT .. "course.json", serde.encode("json", data, true))
print(("v4_course_dump: today's %d rings (need %d), the new %d rings (need %d) -> tools/v4_data/course.json"):format(#data.old.rings, data.old.need, #data.new.rings,
	data.new.need))
for _, r in data.new.rings do
	print(("%2d %s %-9s r %2d  (%6.0f, %6.0f, %6.0f)  look (%5.2f, %5.2f, %5.2f)%s%s"):format(r.index, r.section, r.kind, r.r, r.pos[1], r.pos[2], r.pos[3], r.look[1],
		r.look[2], r.look[3], if r.branch then " " .. r.branch else "", if r.move then (" moves %d / %.1f s"):format(r.move.amp, r.move.period) else ""))
end
