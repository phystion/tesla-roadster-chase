--!nocheck
-- Z2 offline: 71_structure_J.lua's "plan" mode on a layout file (the real build/map/lib.lua's geometry, Roblox's datatypes
-- from @lune/roblox with the harness's CFrame.lookAt and stand-in Random): the plan as JSON (every item's footprint), and
-- its numbers. lune run tools/z2_plan.luau <layout file> <builder file> <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local H = require("./z2_harness")
local Z = require("./z2_lib")
local R = require("./z2_reallib")
local layoutPath, builderPath, outPath = process.args[1], process.args[2], process.args[3] or "zplan.json"
local W = Z.loadFile(layoutPath, "main", {})
local L = R.load(function(props, class) return props end)
local env = setmetatable({ Vector3 = H.GLOBALS.Vector3, CFrame = H.GLOBALS.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, Random = H.Random,
	UDim2 = roblox.UDim2, Vector2 = roblox.Vector2 }, { __index = _G })
local C = {}
function C.world() return W end
function C.lib() return L end
local fn = luau.load(fs.readFile(builderPath), { debugName = "71_structure_J", environment = env })
local t0 = os.clock()
local plan = fn(C, "plan")
print(("plan in %.2f s: %d items, %d claims, %d piers"):format(os.clock() - t0, #plan.items, #plan.claims, #plan.piers))
local function pt(p) return { p.X, p.Z } end
local function poly(q) local t = {} for i, p in q do t[i] = pt(p) end return t end
local out = { items = {}, claims = {}, piers = {}, keep = {}, oldPolys = {}, rejected = plan.rejected }
local kinds = {}
for _, it in plan.items do
	kinds[it.k] = (kinds[it.k] or 0) + 1
	local e = { k = it.k, group = it.group, look = it.look, model = it.model, top = it.top, name = it.name, parts = plan.partsOf(it) }
	if it.k == "slab" then
		e.poly = poly(it.poly)
		e.depth = it.depth
	elseif it.k == "box" or it.k == "cyl" then
		local cf, s = it.cf, it.size
		local c = cf.Position
		e.c = { c.X, c.Y, c.Z }
		e.size = { s.X, s.Y, s.Z }
		local corners = {}
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = cf * roblox.Vector3.new(s.X / 2 * sx, s.Y / 2 * sy, s.Z / 2 * sz)
					table.insert(corners, { w.X, w.Y, w.Z })
				end
			end
		end
		e.corners = corners
		e.deco = it.deco
		e.neon = it.neon
	elseif it.k == "bldg" then
		e.c, e.f, e.w, e.d, e.class, e.hmax, e.base, e.district = pt(it.c), pt(it.f), it.w, it.d, it.class, it.hmax, it.base, it.district
	elseif it.k == "palm" or it.k == "umbrella" or it.k == "bench" or it.k == "crate" then
		e.p = { it.p.X, it.p.Y, it.p.Z }
		e.scale, e.s, e.kind = it.scale, it.s, it.kind
	elseif it.k == "light" then
		e.at, e.range = it.at, it.range
	end
	table.insert(out.items, e)
end
for _, c in plan.claims do table.insert(out.claims, { why = c.why, poly = poly(c.poly) }) end
for _, p in plan.piers do table.insert(out.piers, { p = pt(p.p), dir = pt(p.dir), under = p.under, s = p.s }) end
for _, k in plan.keep do table.insert(out.keep, { name = k.name, poly = poly(k.poly) }) end
for _, q in plan.oldPolys do table.insert(out.oldPolys, poly(q)) end
local parts, lights, by = plan.count()
out.parts, out.lights, out.byGroup = parts, lights, by
fs.writeFile(outPath, serde.encode("json", out, false))
local ks = {}
for k, v in kinds do table.insert(ks, k .. " " .. v) end
table.sort(ks)
print("items: " .. table.concat(ks, ", "))
local gs = {}
for g, v in by do table.insert(gs, g .. " " .. v) end
table.sort(gs)
print(("parts about %d, lights %d; by group: %s"):format(parts, lights, table.concat(gs, ", ")))
local rj = {}
for k, v in plan.rejected do table.insert(rj, v .. " " .. k) end
table.sort(rj)
print("lots not used: " .. (if #rj > 0 then table.concat(rj, ", ") else "none"))
