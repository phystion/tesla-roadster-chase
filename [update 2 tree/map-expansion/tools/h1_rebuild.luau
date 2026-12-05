--!nocheck
-- tools/h1_rebuild.luau (contract H1, offline, Lune): runs 72_district_E.lua's own mode "rebuildplan" (the pure plan of
-- Highstep's city-kit buildings: kitPlan, with 78_citykit.lua's lib) on the real layout (layouts/east.lua, loaded as the
-- Z4b tools load it) and a minimal stand-in for what the builder touches at load (C, game.GetService, Enum). Writes the
-- plan to tools/h1_data/rebuild_plan.json for tools/h1_rebuild.py (its own checks and the picture) and prints a summary.
--   lune run tools/h1_rebuild.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local genv = getfenv(1)

local lenv = setmetatable({ Vector3 = V3, CFrame = CF, Color3 = C3, _G = {} }, { __index = genv })
local W = luau.load(fs.readFile(MX .. "layouts/east.lua"), { debugName = "east", environment = lenv })()
W.region = "east"
assert(W.Z4b, "layouts/east.lua has no Z4b block")

local stub = setmetatable({}, { __index = function(_, k)
	if k == "FindFirstChild" then return function() return nil end end
	if k == "GetChildren" or k == "GetDescendants" then return function() return {} end end
	return nil
end })
local fakeGame = { GetService = function() return stub end }
local Enum = { Material = setmetatable({}, { __index = function(_, k) return k end }), SurfaceType = { Smooth = "Smooth" }, PartType = { Cylinder = "Cylinder", Ball = "Ball", Block = "Block" },
	RaycastFilterType = { Exclude = 1, Include = 2 } }
local Vector3 = setmetatable({ yAxis = V3.new(0, 1, 0), xAxis = V3.new(1, 0, 0), zAxis = V3.new(0, 0, 1), zero = V3.new(0, 0, 0), new = V3.new }, { __index = V3 })
local env = setmetatable({ game = fakeGame, workspace = stub, Vector3 = Vector3, CFrame = CF, Color3 = C3, Enum = Enum }, { __index = genv })

local C = { region = "east", rootName = "MXEast", map = stub }
function C.world() return W end
function C.lib() return {} end
function C.run(path, ...)
	local src = fs.readFile(MX .. path)
	local kenv = setmetatable({ Vector3 = Vector3, CFrame = CF, Color3 = C3 }, { __index = genv })
	return luau.load(src, { debugName = path, environment = kenv })(C, ...)
end
local t0 = os.clock()
local R = luau.load(fs.readFile(MX .. "72_district_E.lua"), { debugName = "72_district_E.lua", environment = env })(C, "rebuildplan")
local dt = os.clock() - t0
assert(type(R) == "table" and R.buildings, "rebuildplan gave nothing")

local rows = {}
local kinds, storeys, roofs, sizes, scales, leans, merged = {}, {}, {}, {}, {}, {}, 0
local partsMin, partsMax = math.huge, 0
-- (what each building carries: its part-built dressing by name, its kit modules)
local WITH = { Balcony = "balcony", Chimney = "chimney", Shutter = "shutters", FlowerBox = "flower boxes", Clock = "clock", SignHang = "inn sign" }
local withN, modsN, piecesN = {}, 0, 0
for _, pb in R.buildings do
	local has = {}
	for _, e in pb.plan.pieces do
		if WITH[e.name] then has[WITH[e.name]] = true end
		piecesN += 1
	end
	modsN += #pb.plan.mods
	for k in has do withN[k] = (withN[k] or 0) + 1 end
end
for _, pb in R.buildings do
	local g = pb.group
	table.insert(rows, { name = pb.spec.name, ids = g.ids, kind = g.kind, block = g.lots[1].block, w = pb.spec.w, d = pb.spec.d, storeys = pb.spec.storeys, scale = pb.s,
		seed = pb.spec.seed, x = pb.x, z = pb.z, foot = pb.foot, level = pb.level, ux = g.ux, uz = g.uz, fx = g.fx, fz = g.fz, parts = pb.parts, roof = pb.roof, style = pb.style,
		plan = pb.planKind, lean = pb.lean, frontSet = pb.frontSet, shift = pb.shift, foot4 = pb.foot4, env4 = pb.env4, cap = pb.spec.maxParts, tried = pb.tried,
		features = pb.spec.features, garage = pb.spec.garage })
	kinds[g.kind] = (kinds[g.kind] or 0) + 1
	storeys[pb.spec.storeys] = (storeys[pb.spec.storeys] or 0) + 1
	roofs[pb.roof] = (roofs[pb.roof] or 0) + 1
	local sz = ("%gx%g"):format(pb.spec.w, pb.spec.d)
	sizes[sz] = (sizes[sz] or 0) + 1
	scales[pb.s] = (scales[pb.s] or 0) + 1
	leans[pb.lean] = (leans[pb.lean] or 0) + 1
	if #g.ids > 1 then merged += 1 end
	partsMin, partsMax = math.min(partsMin, pb.parts), math.max(partsMax, pb.parts)
end
local kept = {}
for _, g in R.kept do table.insert(kept, g.ids) end
fs.writeFile(MX .. "tools/h1_data/rebuild_plan.json", serde.encode("json", { buildings = rows, kept = kept, lots = R.lots, groups = R.groups, merged = R.merged, split = R.split,
	capScale = R.capScale, worstDelta = R.worstDelta, worstAt = R.worstAt, partsNew = R.partsNew, partsOld = R.partsOld, budget = R.budget, seconds = dt,
	pass = R.pass, maxRun = R.maxRun, maxStoreys = R.maxStoreys, worstOver = R.worstOver, worstLimit = R.worstLimit, merged3 = R.merged3 }, false))
local function dump(t)
	local ks = {}
	for k, v in t do table.insert(ks, tostring(k) .. ": " .. tostring(v)) end
	table.sort(ks)
	return table.concat(ks, ", ")
end
print(("rebuildplan in %.1f s: %d lots -> %d kit buildings (%d two lots merged), %d lots kept, %d pairs split"):format(dt, R.lots, #R.buildings, merged, #R.kept, R.split))
print(("parts: kit %d (%d .. %d each, mean %.1f), the old %d; the most added within 1,024 %d at (%d, %d), budget %s (over it by %d); pass %d (runs of up to %d lots, caps x%.2f, storeys at most %d)")
	:format(R.partsNew, partsMin, partsMax, R.partsNew / math.max(1, #R.buildings), R.partsOld, R.worstDelta, R.worstAt and R.worstAt[1] or 0, R.worstAt and R.worstAt[2] or 0,
		tostring(R.budget), math.max(0, R.worstOver), R.pass, R.maxRun, R.capScale, R.maxStoreys))
print("kinds: " .. dump(kinds))
print("storeys: " .. dump(storeys))
print("roofs: " .. dump(roofs))
print("scales: " .. dump(scales))
print("lean steps: " .. dump(leans))
print(("buildings with: %s; kit modules laid %d, part-built pieces %d"):format(dump(withN), modsN, piecesN))
print("sizes: " .. dump(sizes))
for _, k in kept do print("  KEPT: " .. table.concat(k, "+")) end
print("wrote tools/h1_data/rebuild_plan.json")
