--!nocheck
-- tools/h1_walldiag.luau (contract H1, a diagnosis): for the kit buildings whose back corner the fake-world check found
-- over a terrace wall, print the plan's footprint and extent, the walls near and how far each is from them.
--   lune run tools/h1_walldiag.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local lenv = setmetatable({ Vector3 = V3, CFrame = CF, Color3 = C3, _G = {} }, { __index = getfenv(1) })
local W = luau.load(fs.readFile(MX .. "layouts/east.lua"), { debugName = "east", environment = lenv })()
local ZE = W.Z4b
local plan = serde.decode("json", fs.readFile(MX .. "tools/h1_data/rebuild_plan.json"))
local WANT = { H056_057 = true, H060_061 = true, H069_070_071 = true, H107_108 = true, H140_141 = true, H220_221 = true, H223_224 = true }
-- the distance from a point to a segment
local function segD(ax, az, bx, bz, x, z)
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local t = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0
	return math.sqrt((ax + dx * t - x) ^ 2 + (az + dz * t - z) ^ 2), t
end
for _, b in plan.buildings do
	if WANT[b.name] then
		print(("%s: centre (%.1f, %.1f) foot %.2f, w %g d %g x%.2f, front (%.3f, %.3f), frontSet %s shift %s"):format(b.name, b.x, b.z, b.foot, b.w, b.d, b.scale, b.fx, b.fz, tostring(b.frontSet), tostring(b.shift)))
		local function poly(name, q)
			local s = {}
			for _, p in q do table.insert(s, ("(%.1f, %.1f)"):format(p[1], p[2])) end
			print(("   %s %s"):format(name, table.concat(s, " ")))
		end
		poly("foot4", b.foot4)
		poly("env4 ", b.env4)
		-- the walls near: each corner's distance to the wall's line less half its thickness (negative = inside)
		for i, wl in ZE.walls do
			local ax, az, bx, bz, top, bottom, t = wl[2], wl[3], wl[4], wl[5], wl[6], wl[7], wl[8]
			local best = math.huge
			for _, p in b.env4 do best = math.min(best, (segD(ax, az, bx, bz, p[1], p[2])) - t / 2) end
			if best < 12 then
				local ds = {}
				for _, p in b.foot4 do table.insert(ds, ("%.2f"):format((segD(ax, az, bx, bz, p[1], p[2])) - t / 2)) end
				print(("   wall %d (%s): (%.1f, %.1f) .. (%.1f, %.1f), top %.1f bottom %.1f, thick %.1f; env corner nearest %.2f; foot corners %s"):format(i, tostring(wl[1]), ax, az, bx, bz, top, bottom, t, best,
					table.concat(ds, " ")))
			end
		end
	end
end
