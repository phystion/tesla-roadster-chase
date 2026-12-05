-- map-expansion/78_citykit.lua (contract H1, 2026-11-23: contracts/H1_city_kit.md): THE CITY KIT. Small buildings
-- assembled from the city's own modular building kit (ServerStorage.MapProps.Buildings.Prefab: the eleven kit designs'
-- walls, windows, doors, corners, cornices and add-ons), laid round any footprint on the kit's 7.5 grid and dressed by a
-- LOOK per land, so the small buildings stop being plain boxes. The user, shown Highstep's 10-part chalets: "these
-- building models are way too basic referenece the models in the city and make them more like that".
--
--   local Kit = C.run("78_citykit.lua", "lib")   -- the kit (also offline: Lune loads this file with C = nil, mode "lib")
--   local model, info = Kit.build(spec)          -- a Model at the origin: pivot = its foot's middle, front = its -Z face;
--                                                --   not parented; info = { parts, lights = 0, size, door, ... }
--   Kit.estimate(spec) -> parts                  -- exactly what Kit.build makes (the same plan), nothing built
--   Kit.plan(spec) -> plan                       -- the pure plan both use: module placements, part-built pieces, cores
--   Kit.Looks                                    -- the looks (alpine, casino, coast, harbor, town, sky, halo): a look is a row
--   C.run("78_citykit.lua", "sample", opt)       -- the sample street under workspace.MXSamples (opt.at: its centre;
--                                                --   default (0, 700, -9000); opt.look: that look's row alone, e.g.
--                                                --   { look = "halo" }, contract Z5): returns a text and the camera shots
--   C.run("78_citykit.lua", "unsample")          -- removes workspace.MXSamples; nothing else is touched by these two
--
-- spec = { name, w, d (studs, multiples of 7.5, 15 .. 120), storeys (1 .. 6: the ground storey + upper ones, 15 each),
--   style ("A" | "B" | "C" | "D": the kit's style for the upper storeys and caps; nil = the look's pick), look (a key of
--   Kit.Looks), roof (nil = the look's pick | "flat" | "gable" | "hip" | "shed" | "terrace"), doors (0 .. 3, on the
--   front), garage (true: one roll-up door), seed (every open choice drawn from it: same spec, same building), scale
--   (0.9 .. 1.1, Model:ScaleTo), and this file's own additions: plan (nil | "box" | "L" | "notch" | "setback" | "bay"),
--   shop (nil = the look's pick | true | false: glass shop front on the ground storey), features ({ "clock" } | { "sign" }:
--   a clock in the gable, a hanging sign: Highstep's town hall and inn) }
--
-- HOW THE KIT IS ASSEMBLED (read from fixes/kit_dump.json, the eleven designs; reports/H1.md section 1): a module's face
-- points along its local +X, it runs along its local -Z from its pivot (0 .. -w), its foot at local y 0. A corner
-- (c90o) fills the 7.5 x 7.5 square inside a convex corner: pivot on the incoming face's plane, 7.5 back from the corner
-- point, that face's turn. Ground storey = "Bot" (15: wall to 12.5 and its top trim); upper storeys = "Top" (15 a storey,
-- or 45 = three at once); caps (2.5 .. 3.5) on a wall's top. Faces are traced round the plan's cells, level by level,
-- with the outside on the right of the run; convex corners take corner modules, concave corners are butt joints (as
-- design C's), a module is laid only on a boundary edge (never on a hidden wall).
-- COLLISION (reports/H1.md section 5): every kit part CanCollide / CanQuery / CanTouch false; the body is a few SOLID
-- CORES (one per box of the plan, a plain part, 0.96 behind the facade's outer plane: behind every pane of the kit's
-- glass), their tops the flat roofs; pitched roofs are solid wedges flush with the walls (the overhang is the cover slabs,
-- not solid); a stair hut on a roof is solid. So a building is one solid body of 1 .. 6 parts for the physics, the
-- ride-wall rays (AChassis/WallFaces sees one clean box per side) and nothing of it for breakables.lua.
-- Each clone is pivoted by its reference part (the dump's numbers), so an instance whose pivot was set differently in the
-- place (design C's corner) is laid the same. Every part anchored, CanTouch off, shadows only from walls, roofs and cores,
-- no scripts, no lights.

local C, mode, opt = ...

local Kit = {}
Kit.VERSION = "H1 2026-11-23"
Kit.CELL = 7.5 -- the kit's grid
Kit.STOREY = 15 -- a storey at scale 1
Kit.CORE_IN = 0.96 -- the solid core's faces behind the facade's outer plane (the deepest pane of glass is 0.94 in)
Kit.FOOT = 2 -- the cores reach this far under the foot
Kit.DOOR = 7.5 -- a door leaf's height at scale 1 (Bldg_Door_A / _B)
local NOTES = {}
Kit.NOTES = NOTES

-- MODULES BEGIN (tools/h1_modules.py writes tools/h1_data/kit_modules.lua; tools/h1_assemble.py puts it here)
local MODULES = { -- (tools/h1_modules.py from fixes/kit_dump.json: do not edit by hand)
	["Bldg_A_Bot_7.5_Wall_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = false, w = 7.5, h = 15, parts = 2, box = { -1, 0, -7.5, 0.4, 15, 0 },
		ref = { "Bldg_A_Bot_7.5_Wall_a_wall", -0.5, 6.25, -3.75, 0 }, walls = { "Bldg_A_Bot_7.5_Wall_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Bot_15_Wall_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = false, w = 22.5, h = 15, parts = 2, box = { -1, 0, -22.5, 0.4, 15, 0 },
		ref = { "Bldg_A_Bot_15_Wall_a_wall", -0.5, 6.25, -11.25, 0 }, walls = { "Bldg_A_Bot_15_Wall_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Bot_15_Window_a"] = { from = "E.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 5, box = { -1, 0, -15, 0.8, 15, 0 },
		ref = { "Bldg_A_Bot_15_Window_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_A_Bot_15_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Bot_15_Window_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 4, box = { -1, 0, -15, 0.4, 15, 0 },
		ref = { "Bldg_B_Bot_15_Window_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_B_Bot_15_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_C_Bot_15_Window_a"] = { from = "I.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 4, box = { -1, -0.005, -15, 0.4, 15, 0 },
		ref = { "Bldg_C_Bot_15_Window_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_C_Bot_15_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_D_Bot_15_Window_a"] = { from = "C.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 5, box = { -1, 0, -15, 0.4, 15, 0 },
		ref = { "Bldg_D_Bot_15_Window_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_D_Bot_15_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Bot_15_Door_a"] = { from = "A.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 4, box = { -1, 0, -15, 0.4, 15, 0 },
		ref = { "Bldg_A_Bot_15_Door_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_A_Bot_15_Door_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Bot_15_Door_a"] = { from = "A.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 4, box = { -1, 0, -15, 0.4, 15, 0 },
		ref = { "Bldg_B_Bot_15_Door_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_B_Bot_15_Door_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_C_Bot_15_Door_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 4, box = { -1, -0.005, -15, 0.4, 15, 0 },
		ref = { "Bldg_C_Bot_15_Door_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_C_Bot_15_Door_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Bot_15_GarageDoor_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = false, w = 15, h = 15, parts = 4, box = { -1, -0.005, -15, 0.75, 15, 0 },
		ref = { "Bldg_A_Bot_15_GarageDoor_a_wall", -0.5, 6.25, -7.5, 0 }, walls = { "Bldg_A_Bot_15_GarageDoor_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Bot_c90o_Wall_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = true, w = 7.5, h = 15, parts = 2, box = { -7.5, 0, -7.9, 0.4, 15, 0 },
		ref = { "Bldg_Bot_Wall_c90_a", -3.75, 6.25, -3.75, 0 }, walls = { "Bldg_Bot_Wall_c90_a" }, accent = {  }, fabric = {  } },
	["Bldg_A_Bot_c90o_Window_a"] = { from = "A.Bldg_Bottom", kind = "bot", corner = true, w = 7.5, h = 15, parts = 5, box = { -7.5, 0, -8.295, 0.795, 15, 0 },
		ref = { "Bldg_A_Bot_c90o_Window_a_wall", -3.75, 6.25, -3.75, 0 }, walls = { "Bldg_A_Bot_c90o_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Bot_c90o_Window_a"] = { from = "F.Bldg_Bottom", kind = "bot", corner = true, w = 7.5, h = 15, parts = 4, box = { -7.5, 0, -7.9, 0.4, 15, 0 },
		ref = { "Bldg_B_Bot_c90o_Window_a_wall", -3.75, 6.25, -3.75, 0 }, walls = { "Bldg_B_Bot_c90o_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_C_Bot_c90o_Window_a"] = { from = "B.Bldg_Bottom", kind = "bot", corner = true, w = 7.5, h = 15, parts = 4, box = { -7.5, -0.005, -7.9, 0.4, 15, 0 },
		ref = { "Bldg_C_Bot_c90o_Window_a_wall", -3.75, 6.25, -3.75, 0 }, walls = { "Bldg_C_Bot_c90o_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_D_Bot_c90o_Window_a"] = { from = "C.Bldg_Bottom", kind = "bot", corner = true, w = 7.5, h = 15, parts = 5, box = { -7.5, 0, -7.9, 0.4, 15, 0 },
		ref = { "Bldg_D_Bot_c90o_Window_a_topTrim", -3.55, 13.75, -3.95, 0 }, walls = { "Bldg_D_Bot_c90o_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_7.5_WallShort_a"] = { from = "B.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 15, parts = 4, box = { -1, 0, -7.5, 0.8, 15, 0 },
		ref = { "Bldg_A_Top_7.5_WallShort_a_wall", -0.5, 7.5, -3.75, 0 }, walls = { "Bldg_A_Top_7.5_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Top_7.5_WallShort_a"] = { from = "G.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 15, parts = 4, box = { -0.8, 0, -7.5, 0, 15, 0 },
		ref = { "Bldg_B_Top_7.5_WallShort_a_wall", -0.4, 7.5, -3.75, 0 }, walls = { "Bldg_B_Top_7.5_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_C_Top_7.5_WallShort_a"] = { from = "I.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 15, parts = 3, box = { -1, 0, -7.5, 0, 15, 0 },
		ref = { "Bldg_C_Top_7.5_WallShort_a_wall", -0.5, 7.5, -3.75, 0 }, walls = { "Bldg_C_Top_7.5_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_D_Top_7.5_WallShort_a"] = { from = "B.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 15, parts = 4, box = { -1.01, 0, -7.5, 0.62, 15, 0 },
		ref = { "Bldg_D_Top_7.5_WallShort_a_trim", -0.19, 8.31, -3.75, 0 }, walls = { "Bldg_D_Top_7.5_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_30_WallShort_a"] = { from = "B.Bldg_Top", kind = "top", corner = false, w = 30, h = 15, parts = 4, box = { -1, 0, -30, 0.8, 15, 0 },
		ref = { "Bldg_A_Top_30_WallShort_a_wall", -0.5, 7.5, -15, 0 }, walls = { "Bldg_A_Top_30_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Top_30_WallShort_a"] = { from = "I.Bldg_Top", kind = "top", corner = false, w = 30, h = 15, parts = 5, box = { -0.8, 0, -30, 0.625, 15, 0 },
		ref = { "Bldg_B_Top_30_WallShort_a_wall", -0.4, 7.5, -15, 0 }, walls = { "Bldg_B_Top_30_WallShort_a_wall" }, accent = { "Bldg_B_Top_30_WallShort_a_deco" }, fabric = {  } },
	["Bldg_C_Top_30_WallShort_a"] = { from = "I.Bldg_Top", kind = "top", corner = false, w = 30, h = 15, parts = 3, box = { -1, 0, -30, 0, 15, 0 },
		ref = { "Bldg_C_Top_30_WallShort_a_wall", -0.5, 7.5, -15, 0 }, walls = { "Bldg_C_Top_30_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_D_Top_30_WallShort_a"] = { from = "B.Bldg_Top", kind = "top", corner = false, w = 30, h = 15, parts = 4, box = { -1.025, 0, -30, 0.62, 15, 0 },
		ref = { "Bldg_D_Top_30_WallShort_a_trim", -0.2, 8.31, -15, 0 }, walls = { "Bldg_D_Top_30_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_c90o_WallShort_a"] = { from = "B.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 15, parts = 4, box = { -7.5, 0, -8.295, 0.795, 15, 0 },
		ref = { "Bldg_A_Top_c90o_WallShort_a_wall", -3.75, 7.5, -3.75, 0 }, walls = { "Bldg_A_Top_c90o_WallShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Top_c90oShort_a"] = { from = "I.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 15, parts = 5, box = { -7.5, 0, -8.08, 0.58, 15, 0 },
		ref = { "Bldg_B_Top_c90oShort_a_wall", -3.75, 7.5, -3.75, 0 }, walls = { "Bldg_B_Top_c90oShort_a_wall" }, accent = { "Bldg_B_Top_c90oShort_a_deco" }, fabric = {  } },
	["Bldg_C_Top_c90oShort_a"] = { from = "I.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 15, parts = 3, box = { -7.5, 0, -7.505, 0, 15, 0 },
		ref = { "Bldg_C_Top_c90oShort_a_wall", -3.75, 7.5, -3.75, 0 }, walls = { "Bldg_C_Top_c90oShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_D_Top_c90oShort_a"] = { from = "B.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 15, parts = 4, box = { -7.5, 0, -8.12, 0.62, 15, 0 },
		ref = { "Bldg_D_Top_c90oShort_a_wall", -3.75, 7.5, -3.75, 0 }, walls = { "Bldg_D_Top_c90oShort_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_7.5_Window_a"] = { from = "B.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 45, parts = 4, box = { -1, 0, -7.5, 0.8, 45, 0 },
		ref = { "Bldg_A_Top_7.5_Window_a_wall", -0.5, 22.5, -3.75, 0 }, walls = { "Bldg_A_Top_7.5_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Top_7.5_Window_a"] = { from = "J.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 45, parts = 5, box = { -0.8, 0, -7.5, 0.58, 45, 0 },
		ref = { "Bldg_B_Top_7.5_Window_a_wall", -0.4, 22.5, -3.75, 0 }, walls = { "Bldg_B_Top_7.5_Window_a_wall" }, accent = { "Bldg_B_Top_7.5_Window_a_deco" }, fabric = {  } },
	["Bldg_C_Top_7.5_Window_a"] = { from = "I.Bldg_Top", kind = "top", corner = false, w = 7.5, h = 45, parts = 3, box = { -1, 0, -7.5, 0, 45, 0 },
		ref = { "Bldg_C_Top_7.5_Window_a_wall", -0.5, 22.5, -3.75, 0 }, walls = { "Bldg_C_Top_7.5_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_30_Wall_a"] = { from = "B.Bldg_Top", kind = "top", corner = false, w = 30, h = 45, parts = 4, box = { -1, 0, -30, 0.8, 45, 0 },
		ref = { "Bldg_A_Top_30_Wall_a_wall", -0.5, 22.5, -15, 0 }, walls = { "Bldg_A_Top_30_Wall_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Top_30_Wall_a"] = { from = "F.Bldg_Top", kind = "top", corner = false, w = 30, h = 45, parts = 5, box = { -0.8, 0, -30, 0.58, 45, 0 },
		ref = { "Bldg_B_Top_30_Wall_a_wall", -0.4, 22.5, -15, 0 }, walls = { "Bldg_B_Top_30_Wall_a_wall" }, accent = { "Bldg_B_Top_30_Wall_a_deco" }, fabric = {  } },
	["Bldg_C_Top_30_Wall_a"] = { from = "I.Bldg_Top", kind = "top", corner = false, w = 30, h = 45, parts = 3, box = { -1, 0, -30, 0, 45, 0 },
		ref = { "Bldg_C_Top_30_Wall_a_wall", -0.5, 22.5, -15, 0 }, walls = { "Bldg_C_Top_30_Wall_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_c90o_Window_a"] = { from = "B.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 45, parts = 4, box = { -7.5, 0, -8.295, 0.795, 45, 0 },
		ref = { "Bldg_A_Top_c90o_Window_a_wall", -3.75, 22.5, -3.75, 0 }, walls = { "Bldg_A_Top_c90o_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_B_Top_c90o_Window_a"] = { from = "F.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 45, parts = 5, box = { -7.5, 0, -8.08, 0.58, 45, 0 },
		ref = { "Bldg_B_Top_c90o_Window_a_wall", -3.75, 22.5, -3.75, 0 }, walls = { "Bldg_B_Top_c90o_Window_a_wall" }, accent = { "Bldg_B_Top_c90o_Window_a_deco" }, fabric = {  } },
	["Bldg_C_Top_c90o_Window_a"] = { from = "I.Bldg_Top", kind = "top", corner = true, w = 7.5, h = 45, parts = 3, box = { -7.5, 0, -7.505, 0, 45, 0 },
		ref = { "Bldg_C_Top_c90o_Window_a_wall", -3.75, 22.5, -3.75, 0 }, walls = { "Bldg_C_Top_c90o_Window_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_A_Top_7.5_Wall_a"] = { from = "C.Bldg_Top", kind = "top", corner = false, w = 15, h = 45, parts = 1, box = { -1, 0, -15, 0, 45, 0 },
		ref = { "Bldg_Top_Wall_7.5", -0.5, 22.5, -7.5, 0 }, walls = { "Bldg_Top_Wall_7.5" }, accent = {  }, fabric = {  } },
	["Bldg_A_Cap_30_Straight_a"] = { from = "B.Cornices_Caps", kind = "cap", corner = false, w = 30, h = 2.5, parts = 1, box = { -1.005, 0, -30, 1.125, 2.5, 0 },
		ref = { "Bldg_Cap_30_a", 0.06, 1.25, -15, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_A_Cap_7.5_Straight_a"] = { from = "B.Cornices_Caps", kind = "cap", corner = false, w = 7.58, h = 2.5, parts = 1, box = { -1.005, 0, -7.58, 1.125, 2.5, 0 },
		ref = { "Bldg_Cap_7.5_a", 0.06, 1.25, -3.79, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_A_Cap_c90o_a"] = { from = "B.Cornices_Caps", kind = "cap", corner = true, w = 7.5, h = 2.5, parts = 1, box = { -7.51, 0, -8.64, 1.13, 2.5, 0 },
		ref = { "Bldg_Cap_c90o_a", -3.19, 1.25, -4.32, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_B_Cap_30_Straight_a"] = { from = "I.Cornices_Caps", kind = "cap", corner = false, w = 30, h = 3, parts = 1, box = { -1, 0, -30, 1.78, 3, 0 },
		ref = { "Bldg_Cap_30_b", 0.39, 1.5, -15, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_B_Cap_7.5_Straight_a"] = { from = "G.Cornices_Caps", kind = "cap", corner = false, w = 7.5, h = 3, parts = 1, box = { -1, 0, -7.5, 1.78, 3, 0 },
		ref = { "Bldg_Cap_7.5_b", 0.39, 1.5, -3.75, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_B_Cap_c90o_a"] = { from = "I.Cornices_Caps", kind = "cap", corner = true, w = 7.5, h = 3, parts = 1, box = { -7.5, 0, -9.275, 1.78, 3, -0.005 },
		ref = { "Bldg_Cap_c90o_b", -2.86, 1.5, -4.64, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_C_Cap_30_Straight_a"] = { from = "I.Cornices_Caps", kind = "cap", corner = false, w = 30, h = 2.5, parts = 1, box = { -1, 0, -30, 0.38, 2.5, 0 },
		ref = { "Bldg_Cap_30_c", -0.31, 1.25, -15, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_C_Cap_7.5_Straight_a"] = { from = "I.Cornices_Caps", kind = "cap", corner = false, w = 7.5, h = 2.5, parts = 1, box = { -1, 0, -7.5, 0.38, 2.5, 0 },
		ref = { "Bldg_Cap_7.5_c", -0.31, 1.25, -3.75, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_C_Cap_c90o_a"] = { from = "I.Cornices_Caps", kind = "cap", corner = true, w = 7.5, h = 2.5, parts = 1, box = { -7.515, 0, -7.885, 0.375, 2.5, 0.005 },
		ref = { "Bldg_Cap_c90o_c", -3.57, 1.25, -3.94, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_D_Cap_30_Straight_a"] = { from = "B.Cornices_Caps", kind = "cap", corner = false, w = 30, h = 3.5, parts = 1, box = { -1.005, 0, -30, 2.125, 3.5, 0 },
		ref = { "Bldg_Cap_30_d", 0.56, 1.75, -15, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_D_Cap_7.5_Straight_a"] = { from = "B.Cornices_Caps", kind = "cap", corner = false, w = 7.5, h = 3.5, parts = 1, box = { -1.005, 0, -7.5, 2.125, 3.5, 0 },
		ref = { "Bldg_Cap_7.5_d", 0.56, 1.75, -3.75, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_D_Cap_c90o_a"] = { from = "B.Cornices_Caps", kind = "cap", corner = true, w = 7.5, h = 3.5, parts = 1, box = { -7.51, 0, -9.64, 2.13, 3.5, 0 },
		ref = { "Bldg_Cap_c90o_d", -2.69, 1.75, -4.82, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_Door_A"] = { from = "B.Bldg_Doors", kind = "door", corner = false, w = 4, h = 7.5, parts = 2, box = { -4, 0, -0.21, 0, 7.5, 0.21 },
		ref = { "Bldg_Door_A_frame", -2, 3.75, 0, 90 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_Door_B"] = { from = "G.Bldg_Doors", kind = "door", corner = false, w = 4, h = 7.5, parts = 3, box = { -0.28, 0, 0, 0.28, 7.5, 4 },
		ref = { "Bldg_Door_B_frame", 0, 3.75, 2, 180 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_A_Addon_15_Awning_A"] = { from = "F.Addon", kind = "addon", corner = false, w = 15.1, h = 3.86, parts = 2, box = { -0.005, 11.195, -15.05, 2.455, 15.055, 0.05 },
		ref = { "Bldg_A_Addon_15_Awning_A_fabric", 1.23, 13.13, -7.5, 0 }, walls = {  }, accent = {  }, fabric = { "Bldg_A_Addon_15_Awning_A_fabric" } },
	["Bldg_A_Addon_15_Awning_b"] = { from = "I.Addon", kind = "addon", corner = false, w = 20.03, h = 4.53, parts = 2, box = { -0.005, 15.345, -20.035, 7.345, 19.875, -0.005 },
		ref = { "Bldg_A_Addon_15_Awning_b_frame", 3.67, 17.61, -10.02, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_Addon_Balcony_A"] = { from = "H.Addon", kind = "addon", corner = false, w = 30, h = 15, parts = 2, box = { -0.015, 0, -30, 4.075, 15, 0 },
		ref = { "Bldg_Addon_Balcony_a_rails", 1.86, 5, -15.01, 0 }, walls = { "Bldg_Addon_Balcony_a_wall" }, accent = {  }, fabric = {  } },
	["Bldg_Addon_FireEscape_Lower_a"] = { from = "C.Addon", kind = "addon", corner = false, w = 15.35, h = 25.21, parts = 4, box = { -3.645, -13.205, -7.665, 3.665, 12.005, 7.685 },
		ref = { "Bldg_Addon_FireEscape_Lower_a", 0.01, -0.6, 0.01, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_Addon_FireEscape_Upper_a"] = { from = "C.Addon", kind = "addon", corner = false, w = 14.13, h = 21.2, parts = 1, box = { -2.795, -12.12, -6.595, 2.415, 9.08, 7.535 },
		ref = { "Bldg_Addon_FireEscape_Upper_a", -0.19, -1.52, 0.47, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["WindowPlanter_IvyB"] = { from = "F.Set_Dressing", kind = "dress", corner = false, w = 8.32, h = 14.17, parts = 4, box = { -2.675, -12.165, -3.9, 0.78, 2.005, 4.425 },
		ref = { "Ivy_E", -1.27, -5.15, 2.58, 90 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_Addon_RooftopUnit_A"] = { from = "C.Addon", kind = "loose", corner = false, w = 13.77, h = 7.65, parts = 1, box = { -4.645, -3.825, -6.885, 4.645, 3.825, 6.885 },
		ref = { "Bldg_Addon_RooftopUnit_A", 0, 0, 0, 0 }, walls = {  }, accent = {  }, fabric = {  } },
	["Bldg_Addon_WindowUnit_A"] = { from = "M.Addon", kind = "loose", corner = false, w = 5.39, h = 2.81, parts = 1, box = { -1.51, -1.405, -2.695, 1.51, 1.405, 2.695 },
		ref = { "Bldg_Addon_WindowUnit_A", 0, 0, 0, 0 }, walls = {  }, accent = {  }, fabric = {  } },
}
-- MODULES END
Kit.MODULES = MODULES

----------------------------------------------------------------------------------------------------------------------------
-- THE FAMILIES: which module plays which role, by the kit's style letter
----------------------------------------------------------------------------------------------------------------------------
local FAM = {
	bot = {
		wall7 = "Bldg_A_Bot_7.5_Wall_a",
		wall22 = "Bldg_A_Bot_15_Wall_a", -- (named 15, its wall is 22.5 long: laid as 22.5)
		win = { A = "Bldg_A_Bot_15_Window_a", B = "Bldg_B_Bot_15_Window_a", C = "Bldg_C_Bot_15_Window_a", D = "Bldg_D_Bot_15_Window_a" },
		door = { A = "Bldg_A_Bot_15_Door_a", B = "Bldg_B_Bot_15_Door_a", C = "Bldg_C_Bot_15_Door_a", D = "Bldg_A_Bot_15_Door_a" },
		garage = "Bldg_A_Bot_15_GarageDoor_a",
		corner = { A = "Bldg_A_Bot_c90o_Window_a", B = "Bldg_B_Bot_c90o_Window_a", C = "Bldg_C_Bot_c90o_Window_a", D = "Bldg_D_Bot_c90o_Window_a" },
		cornerPlain = "Bldg_A_Bot_c90o_Wall_a",
	},
	top = {
		win7 = { A = "Bldg_A_Top_7.5_WallShort_a", B = "Bldg_B_Top_7.5_WallShort_a", C = "Bldg_C_Top_7.5_WallShort_a", D = "Bldg_D_Top_7.5_WallShort_a" },
		win30 = { A = "Bldg_A_Top_30_WallShort_a", B = "Bldg_B_Top_30_WallShort_a", C = "Bldg_C_Top_30_WallShort_a", D = "Bldg_D_Top_30_WallShort_a" },
		corner = { A = "Bldg_A_Top_c90o_WallShort_a", B = "Bldg_B_Top_c90oShort_a", C = "Bldg_C_Top_c90oShort_a", D = "Bldg_D_Top_c90oShort_a" },
		win7x3 = { A = "Bldg_A_Top_7.5_Window_a", B = "Bldg_B_Top_7.5_Window_a", C = "Bldg_C_Top_7.5_Window_a" },
		win30x3 = { A = "Bldg_A_Top_30_Wall_a", B = "Bldg_B_Top_30_Wall_a", C = "Bldg_C_Top_30_Wall_a" },
		cornerx3 = { A = "Bldg_A_Top_c90o_Window_a", B = "Bldg_B_Top_c90o_Window_a", C = "Bldg_C_Top_c90o_Window_a" },
		plain = "Bldg_A_Top_7.5_Wall_a", -- its one plain mesh, resized: a blank wall of any length and height
	},
	cap = {
		s30 = { A = "Bldg_A_Cap_30_Straight_a", B = "Bldg_B_Cap_30_Straight_a", C = "Bldg_C_Cap_30_Straight_a", D = "Bldg_D_Cap_30_Straight_a" },
		s7 = { A = "Bldg_A_Cap_7.5_Straight_a", B = "Bldg_B_Cap_7.5_Straight_a", C = "Bldg_C_Cap_7.5_Straight_a", D = "Bldg_D_Cap_7.5_Straight_a" },
		corner = { A = "Bldg_A_Cap_c90o_a", B = "Bldg_B_Cap_c90o_a", C = "Bldg_C_Cap_c90o_a", D = "Bldg_D_Cap_c90o_a" },
	},
	doorA = "Bldg_Door_A", -- a glass shop door
	doorB = "Bldg_Door_B", -- a panel house door
	awning = "Bldg_A_Addon_15_Awning_A", -- cloth over a 15 bay
	canopy = "Bldg_A_Addon_15_Awning_b", -- glass canopy (20 wide) over an entrance
	balcony = "Bldg_Addon_Balcony_A", -- 30 wide, a storey tall
	escLow = "Bldg_Addon_FireEscape_Lower_a",
	escUp = "Bldg_Addon_FireEscape_Upper_a",
	planter = "WindowPlanter_IvyB",
	roofUnit = "Bldg_Addon_RooftopUnit_A",
	winUnit = "Bldg_Addon_WindowUnit_A",
}
Kit.FAM = FAM

----------------------------------------------------------------------------------------------------------------------------
-- THE LOOKS: one per land. Every number here is data: what the user asks for after the sample sheet is a change of rows.
--   storeys      the look's usual range (Highstep / F4 pass their own)
--   plans        weights of the plan kinds (box, L, notch, setback, bay; a pitched look never gets notch)
--   ground       style (the ground storey's windows / door / corners), shop (chance of a glass shop front: style
--                shopStyle), walls ({ material, r, g, b }: one per building), texture ("off" | "tint" | "keep": the wall
--                mesh's Texture), sides / back (the ground's side and back faces: "front1" one window at the front end,
--                "full", "plain"), backCorner ("plain": the back corners without windows), awning (cloth colours: shops)
--   upper        styles (weights of A / B / C / D), walls, texture, sides / back ("full" | "ends" | "centre" | "front1" |
--                "plain"), prefer7 (windows of 7.5 only: one window each, shutters fit)
--   accent       B's facade frame and the kit balcony's body
--   caps         style (nil = the upper style), top (caps under a pitched roof), lower (on terraces and wings)
--   roof         kinds (weights), pitch {lo, hi}, shedPitch {lo, hi}, ridge ("depth": front to back, the gable to the
--                street | "width": along the street, the eaves to it | "front": the gable to the street unless the
--                building is wider than 1.25 x its depth | "either": drawn from the seed | "long": along the longer side;
--                a spec's own ridge wins), eave, verge,
--                cover { material, r, g, b } and thick (the slabs), solid (the gable's wall: "upper" = the upper walls'
--                look | a { material, r, g, b }), ridgeCap, fascia, chimneys {lo, hi}, chimney, flat (the flat roof's
--                surface), clutter (flat roofs: unit / vents / tank / skylight / hut / sign chances), terrace (tiles)
--   extras       balcony ("timber" | "kit"), shutters, flowers, planters, fireEscape, winUnits, sign, neon, marquee,
--                porch: chances and colours
----------------------------------------------------------------------------------------------------------------------------
local LOOKS = {
	alpine = {
		land = "Summit City: stone ground storey, timber or render above, steep snow roofs with deep eaves, timber balconies, shutters, flower boxes, stone chimneys",
		storeys = { 2, 3 },
		plans = { box = 6, L = 2, bay = 2 },
		ground = { style = "A", shop = 0.12, shopStyle = "B", texture = "off", sides = "front1", back = "plain", backCorner = "plain",
			walls = { { "Slate", 150, 146, 140 }, { "Slate", 136, 132, 126 }, { "Slate", 164, 158, 148 }, { "Cobblestone", 142, 138, 132 } },
			awning = { { 120, 40, 36 }, { 46, 84, 60 } } },
		upper = { styles = { B = 6, A = 3, D = 1 }, texture = "off", sides = "ends", back = "centre", prefer7 = true,
			walls = { { "WoodPlanks", 120, 86, 60 }, { "WoodPlanks", 98, 70, 52 }, { "WoodPlanks", 136, 100, 72 }, { "WoodPlanks", 84, 62, 48 }, { "Plaster", 236, 232, 222 }, { "Plaster", 226, 218, 204 } } },
		accent = { "WoodPlanks", 70, 50, 38 },
		caps = { style = "A", top = false, lower = true },
		roof = { kinds = { gable = 8, hip = 1 }, pitch = { 38, 46 }, ridge = "front", eave = 3.5, verge = 3, cover = { "Snow", 238, 242, 246 }, thick = 1.6,
			solid = "upper", ridgeCap = { "Snow", 228, 234, 240 }, fascia = nil, chimneys = { 1, 2 }, chimney = { "Slate", 118, 114, 110 },
			flat = { "Snow", 232, 236, 240 }, clutter = { unit = 0, vents = 0.4, tank = 0, skylight = 0.3, hut = 0, sign = 0 } },
		extras = { balcony = "timber", balconyP = 0.85, wood = { 70, 50, 38 }, shutters = 0.75, shutterColours = { { 52, 84, 60 }, { 120, 44, 40 }, { 92, 64, 44 } },
			flowers = 0.65, flowerColours = { { 196, 52, 60 }, { 220, 96, 140 }, { 236, 180, 60 } } },
	},
	casino = {
		land = "Jackpot City: stucco in desert and candy colours, flat roofs with parapets, glass shop fronts, marquee canopies, neon trims and signs",
		storeys = { 1, 4 },
		plans = { box = 5, setback = 3, notch = 2, L = 1 },
		ground = { style = "D", shop = 0.85, shopStyle = "C", texture = "off", sides = "front1", back = "plain", backCorner = "plain",
			walls = { { "Plaster", 236, 226, 206 }, { "Plaster", 232, 170, 150 }, { "Plaster", 120, 196, 190 }, { "Plaster", 222, 196, 150 }, { "Plaster", 244, 240, 232 }, { "Plaster", 196, 170, 212 } },
			awning = { { 196, 32, 44 }, { 230, 180, 40 }, { 30, 30, 34 } } },
		upper = { styles = { D = 4, C = 3, A = 3 }, texture = "off", sides = "ends", back = "plain",
			walls = { { "Plaster", 236, 226, 206 }, { "Plaster", 232, 170, 150 }, { "Plaster", 120, 196, 190 }, { "Plaster", 222, 196, 150 }, { "Plaster", 244, 240, 232 }, { "Plaster", 196, 170, 212 } } },
		accent = { "Plaster", 250, 244, 230 },
		caps = { style = "D", top = true, lower = true },
		roof = { kinds = { flat = 10 }, pitch = { 0, 0 }, ridge = "long", eave = 0, verge = 0, cover = { "Concrete", 200, 196, 188 }, thick = 1,
			solid = "upper", flat = { "Concrete", 188, 184, 176 }, clutter = { unit = 0.7, vents = 0.6, tank = 0, skylight = 0.2, hut = 0.25, sign = 0.45 } },
		extras = { marquee = 0.7, neon = 0.75, neonColours = { { 255, 64, 160 }, { 64, 224, 255 }, { 255, 196, 64 }, { 160, 255, 96 } }, sign = 0.6,
			signColours = { { 30, 30, 36 }, { 250, 244, 230 }, { 140, 20, 40 } }, winUnits = 0.3 },
	},
	coast = {
		land = "Coral Key: pastel render, terracotta hip roofs or roof terraces, striped cloth awnings, balconies, white shutters",
		storeys = { 1, 3 },
		plans = { box = 6, L = 2, setback = 2, bay = 1 },
		ground = { style = "A", shop = 0.45, shopStyle = "B", texture = "off", sides = "front1", back = "plain", backCorner = "plain",
			walls = { { "Plaster", 240, 190, 196 }, { "Plaster", 186, 226, 206 }, { "Plaster", 178, 212, 236 }, { "Plaster", 238, 222, 186 }, { "Plaster", 246, 230, 160 }, { "Plaster", 246, 244, 238 } },
			awning = { { 40, 150, 160 }, { 232, 110, 96 }, { 240, 200, 80 }, { 40, 64, 110 } } },
		upper = { styles = { A = 5, D = 3, B = 2 }, texture = "off", sides = "ends", back = "centre",
			walls = { { "Plaster", 240, 190, 196 }, { "Plaster", 186, 226, 206 }, { "Plaster", 178, 212, 236 }, { "Plaster", 238, 222, 186 }, { "Plaster", 246, 230, 160 }, { "Plaster", 246, 244, 238 } } },
		accent = { "Plaster", 248, 248, 244 },
		caps = { style = "A", top = true, lower = true },
		roof = { kinds = { hip = 5, terrace = 4, gable = 1 }, pitch = { 24, 30 }, ridge = "long", eave = 2, verge = 1.5, cover = { "ClayRoofTiles", 196, 96, 64 }, thick = 0.8,
			solid = { "ClayRoofTiles", 196, 96, 64 }, ridgeCap = { "ClayRoofTiles", 176, 84, 56 }, chimneys = { 0, 1 }, chimney = { "Plaster", 240, 236, 228 },
			flat = { "Concrete", 210, 200, 186 }, terrace = { "CeramicTiles", 196, 120, 84 }, clutter = { unit = 0.3, vents = 0.4, tank = 0, skylight = 0.2, hut = 0.2, sign = 0 } },
		extras = { balcony = "kit", balconyP = 0.6, shutters = 0.45, shutterColours = { { 248, 248, 244 }, { 40, 90, 140 }, { 60, 140, 140 } }, planters = 0.35,
			flowers = 0.25, flowerColours = { { 220, 60, 120 }, { 250, 160, 60 } }, sign = 0.3, signColours = { { 40, 64, 110 }, { 248, 248, 244 } } },
	},
	harbor = {
		land = "Neon Harbor: brick, flat roofs with cornices, water tanks and AC units, fire escapes, shop fronts with cloth awnings, window units",
		storeys = { 2, 5 },
		plans = { box = 6, L = 3, setback = 1, notch = 1 },
		ground = { style = "A", shop = 0.6, shopStyle = "B", texture = "keep", sides = "front1", back = "plain", backCorner = "plain",
			walls = { { "Brick", 150, 72, 56 }, { "Brick", 124, 92, 70 }, { "Brick", 98, 60, 52 }, { "Brick", 196, 168, 120 }, { "Brick", 120, 116, 112 } },
			awning = { { 40, 80, 60 }, { 110, 36, 44 }, { 36, 48, 80 }, { 160, 120, 60 } } },
		upper = { styles = { A = 5, B = 3, D = 2 }, texture = "keep", sides = "ends", back = "ends",
			walls = { { "Brick", 150, 72, 56 }, { "Brick", 124, 92, 70 }, { "Brick", 98, 60, 52 }, { "Brick", 196, 168, 120 }, { "Brick", 120, 116, 112 } } },
		accent = { "Concrete", 196, 188, 172 },
		caps = { style = "D", top = true, lower = true },
		roof = { kinds = { flat = 10 }, pitch = { 0, 0 }, ridge = "long", eave = 0, verge = 0, cover = { "Asphalt", 40, 40, 44 }, thick = 1,
			solid = "upper", flat = { "Asphalt", 52, 52, 56 }, clutter = { unit = 0.45, vents = 0.6, tank = 0.6, skylight = 0.25, hut = 0.35, sign = 0 } },
		extras = { fireEscape = 0.65, winUnits = 0.55, sign = 0.5, signColours = { { 30, 34, 40 }, { 140, 30, 34 }, { 230, 220, 196 } } },
	},
	town = {
		land = "the three towns, the roadside stops and the side roads' hamlets: clapboard or brick, porches, shingle gables, garages",
		storeys = { 1, 2 },
		plans = { box = 6, L = 3, bay = 1 },
		ground = { style = "A", shop = 0.18, shopStyle = "B", texture = "off", sides = "front1", back = "plain", backCorner = "plain",
			walls = { { "WoodPlanks", 236, 232, 222 }, { "WoodPlanks", 236, 222, 170 }, { "WoodPlanks", 184, 204, 220 }, { "WoodPlanks", 176, 196, 164 }, { "WoodPlanks", 150, 64, 52 }, { "Brick", 150, 80, 62 } },
			awning = { { 40, 80, 60 }, { 150, 40, 40 } } },
		upper = { styles = { A = 6, B = 3, D = 1 }, texture = "off", sides = "ends", back = "centre",
			walls = { { "WoodPlanks", 236, 232, 222 }, { "WoodPlanks", 236, 222, 170 }, { "WoodPlanks", 184, 204, 220 }, { "WoodPlanks", 176, 196, 164 }, { "WoodPlanks", 150, 64, 52 }, { "Brick", 150, 80, 62 } } },
		accent = { "WoodPlanks", 240, 240, 236 },
		caps = { style = "C", top = false, lower = true },
		roof = { kinds = { gable = 7, hip = 2, shed = 1 }, pitch = { 30, 38 }, shedPitch = { 9, 13 }, ridge = "either", eave = 2.5, verge = 2, cover = { "RoofShingles", 72, 72, 76 }, thick = 0.9,
			solid = "upper", ridgeCap = { "RoofShingles", 60, 60, 64 }, fascia = { "WoodPlanks", 244, 244, 240 }, chimneys = { 0, 1 }, chimney = { "Brick", 140, 74, 58 },
			flat = { "Asphalt", 60, 60, 64 }, clutter = { unit = 0.2, vents = 0.4, tank = 0, skylight = 0, hut = 0, sign = 0 } },
		extras = { porch = 0.7, wood = { 244, 244, 240 }, shutters = 0.5, shutterColours = { { 30, 34, 36 }, { 40, 70, 50 } }, planters = 0.2, sign = 0.25,
			signColours = { { 40, 70, 50 }, { 244, 244, 240 } } },
	},
	sky = {
		land = "Cloud Nine (the sky city): white and glass, flat roofs with terraces, cyan light lines",
		storeys = { 2, 4 },
		plans = { box = 5, setback = 4, notch = 1 },
		ground = { style = "C", shop = 0.7, shopStyle = "C", texture = "off", sides = "full", back = "plain", backCorner = "plain",
			walls = { { "Plaster", 242, 244, 248 }, { "Plaster", 214, 218, 226 }, { "Plaster", 204, 222, 238 } },
			awning = { { 40, 160, 200 } } },
		upper = { styles = { C = 6, D = 4 }, texture = "off", sides = "full", back = "ends",
			walls = { { "Plaster", 242, 244, 248 }, { "Plaster", 214, 218, 226 }, { "Plaster", 204, 222, 238 } } },
		accent = { "Plaster", 250, 250, 252 },
		caps = { style = "C", top = true, lower = true },
		roof = { kinds = { terrace = 6, flat = 4 }, pitch = { 0, 0 }, ridge = "long", eave = 0, verge = 0, cover = { "Concrete", 230, 232, 236 }, thick = 1,
			solid = "upper", flat = { "Concrete", 226, 228, 232 }, terrace = { "Limestone", 232, 226, 212 }, clutter = { unit = 0.3, vents = 0.3, tank = 0, skylight = 0.4, hut = 0.2, sign = 0 } },
		extras = { neon = 0.5, neonColours = { { 80, 230, 255 } }, sign = 0.2, signColours = { { 242, 244, 248 } } },
	},
	-- (contract Z5, 2026-11-24: Halo City's DOUBLE HELIX district; the row the design proposed, reports/Z5_design.md section 6:
	-- data only, nothing else of the kit changes)
	halo = {
		land = "Halo City (DOUBLE HELIX): dark graphite and pale panel walls, glass curtain walls and ribbon windows, flat roofs and roof terraces, the Spire's cyan and the sky bridges' pink in light lines",
		storeys = { 3, 6 },
		plans = { setback = 4, notch = 3, box = 2, L = 1 },
		ground = { style = "C", shop = 0.8, shopStyle = "C", texture = "off", sides = "full", back = "plain", backCorner = "plain",
			walls = { { "Metal", 44, 50, 60 }, { "Metal", 70, 76, 86 }, { "Concrete", 196, 200, 208 } },
			awning = { { 36, 40, 48 }, { 70, 226, 255 } } },
		upper = { styles = { C = 7, D = 3 }, texture = "off", sides = "full", back = "ends",
			walls = { { "Metal", 44, 50, 60 }, { "Metal", 70, 76, 86 }, { "Concrete", 196, 200, 208 } } },
		accent = { "Metal", 196, 202, 212 },
		caps = { style = "D", top = true, lower = true },
		roof = { kinds = { flat = 6, terrace = 4 }, pitch = { 0, 0 }, ridge = "long", eave = 0, verge = 0, cover = { "Concrete", 70, 74, 82 }, thick = 1,
			solid = "upper", flat = { "Concrete", 64, 68, 76 }, terrace = { "Concrete", 150, 156, 166 }, clutter = { unit = 0.5, vents = 0.5, tank = 0, skylight = 0.3, hut = 0.3, sign = 0.2 } },
		extras = { neon = 0.9, neonColours = { { 70, 226, 255 }, { 255, 96, 200 } }, marquee = 0.4, sign = 0.25, signColours = { { 30, 34, 42 }, { 70, 226, 255 } },
			winUnits = 0.2 },
	},
}
Kit.Looks = LOOKS

----------------------------------------------------------------------------------------------------------------------------
-- A RANDOM STREAM of our own (xorshift32): the same plan in Studio and offline from one seed
----------------------------------------------------------------------------------------------------------------------------
local function stream(seed: number)
	local s = math.floor(math.abs(tonumber(seed) or 1)) % 4294967296
	if s == 0 then s = 2463534242 end
	local function step(): number
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s
	end
	for _ = 1, 3 do step() end
	local R = {}
	function R.num(a: number?, b: number?): number
		local u = step() / 4294967296
		if a == nil then return u end
		return a + ((b :: number) - a) * u
	end
	function R.int(a: number, b: number): number
		return math.min(b, a + math.floor(R.num() * (b - a + 1)))
	end
	function R.chance(p: number?): boolean
		return R.num() < (p or 0)
	end
	function R.pick(t: { any }): any
		return t[R.int(1, #t)]
	end
	function R.weighted(t: { [string]: number }): string?
		local keys, tot = {}, 0
		for k, w in t do
			if w > 0 then
				table.insert(keys, k)
				tot += w
			end
		end
		if #keys == 0 then return nil end
		table.sort(keys)
		local x = R.num() * tot
		for _, k in keys do
			x -= t[k]
			if x <= 0 then return k end
		end
		return keys[#keys]
	end
	return R
end
Kit.stream = stream
local function hash(str: string): number
	local h = 5381
	for i = 1, #str do h = (h * 33 + string.byte(str, i)) % 4294967296 end
	return h
end
Kit.hash = hash

----------------------------------------------------------------------------------------------------------------------------
-- THE SPEC
----------------------------------------------------------------------------------------------------------------------------
local function snap(v: any, lo: number): number
	return math.max(lo, Kit.CELL * math.floor((tonumber(v) or lo) / Kit.CELL + 0.5))
end
function Kit.normalise(spec: any): any
	local s = {}
	for k, v in spec or {} do s[k] = v end
	s.look = if s.look and LOOKS[s.look] then s.look else "town"
	s.w = math.min(snap(s.w or 30, 15), 120)
	s.d = math.min(snap(s.d or 30, 15), 120)
	s.storeys = math.clamp(math.floor(tonumber(s.storeys) or 2), 1, 6)
	s.scale = tonumber(s.scale) or 1
	s.doors = math.clamp(math.floor(tonumber(s.doors) or 1), 0, 3)
	s.garage = s.garage == true
	s.name = tostring(s.name or "Kit")
	s.seed = math.floor(tonumber(s.seed) or hash(s.name)) % 4294967296
	if s.style ~= nil and not (s.style == "A" or s.style == "B" or s.style == "C" or s.style == "D") then s.style = nil end
	return s
end

----------------------------------------------------------------------------------------------------------------------------
-- PURE GEOMETRY (plain tables: { x, y, z }; a turn as its three axes { X, Y, Z })
----------------------------------------------------------------------------------------------------------------------------
local function yawBasis(deg: number): { { number } }
	local r = math.rad(deg)
	local c, s = math.cos(r), math.sin(r)
	return { { c, 0, -s }, { 0, 1, 0 }, { s, 0, c } }
end
local function cross(a: { number }, b: { number }): { number }
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
-- the outward normal of an axis-aligned face -> the kit's turn for it (a module's local +X is its face)
local function yawOf(nx: number, nz: number): number
	if nx > 0.5 then return 0 elseif nx < -0.5 then return 180 elseif nz < -0.5 then return 90 end
	return -90
end
Kit.yawOf = yawOf

----------------------------------------------------------------------------------------------------------------------------
-- THE PLAN'S BOXES: cells of 7.5 (i along x from the left, k along z from the front), each box { i0, i1, k0, k1, b, t }:
-- storeys b .. t-1 (b = 1: it starts over the ground storey, an overhang)
----------------------------------------------------------------------------------------------------------------------------
local function makeBoxes(kind: string, nx: number, nz: number, S: number, pitched: boolean, R: any): ({ any }, string)
	local B = {}
	local function box(i0, i1, k0, k1, b, t, role)
		table.insert(B, { i0 = i0, i1 = i1, k0 = k0, k1 = k1, b = b, t = t, role = role })
	end
	if kind == "L" and nx >= 4 and nz >= 4 and (not pitched or S >= 2) then
		-- two boxes sharing a wall: the main one across the front, a wing behind it on one side (a notch at the back corner)
		local nw = R.int(2, math.max(2, math.floor(nx / 2)))
		local nd = R.int(2, math.max(2, nz - 2))
		local wt = S
		if pitched then wt = S - 1 elseif S >= 2 and R.chance(0.35) then wt = S - 1 end
		box(1, nx, 1, nz - nd, 0, S, "main")
		if R.chance(0.5) then box(nw + 1, nx, nz - nd + 1, nz, 0, wt, "wing") else box(1, nx - nw, nz - nd + 1, nz, 0, wt, "wing") end
		return B, "L"
	elseif kind == "notch" and nx >= 5 and nz >= 3 and not pitched then
		-- a corner entrance: a 22.5 x 7.5 notch at a front corner of the ground storey; the upper storeys carry on over it
		-- (an arcade on a corner column) when there are any
		local left = R.chance(0.5)
		box(1, nx, 2, nz, 0, S, "main")
		if left then box(4, nx, 1, 1, 0, S, "front") else box(1, nx - 3, 1, 1, 0, S, "front") end
		if S >= 2 then
			if left then box(1, 3, 1, 1, 1, S, "over") else box(nx - 2, nx, 1, 1, 1, S, "over") end
		end
		return B, "notch"
	elseif kind == "setback" and S >= 2 and nz >= 4 then
		-- the upper storeys set back from the front: the step a terrace (with its caps as the parapet)
		local nd = if nz >= 6 then R.int(1, 2) else 1
		local low = R.int(1, S - 1)
		box(1, nx, 1, nz, 0, low, "low")
		box(1, nx, nd + 1, nz, 0, S, "up")
		return B, "setback"
	elseif kind == "bay" and nx >= 4 and nz >= 3 and (not pitched or S >= 2) then
		-- a bay: the main box 7.5 back from the front line, a bay 15 (30 on a front of 45+) wide reaching it
		local bw = if nx >= 6 then 4 else 2
		local i0 = math.floor((nx - bw) / 2) + 1
		box(1, nx, 2, nz, 0, S, "main")
		box(i0, i0 + bw - 1, 1, 1, 0, if pitched then S - 1 else S, "bay")
		return B, "bay"
	end
	box(1, nx, 1, nz, 0, S, "main")
	return B, "box"
end

----------------------------------------------------------------------------------------------------------------------------
-- THE BOUNDARY of one level's occupied cells: faces { a0, b0 (its start vertex on the cell grid), a1, b1, nx, nz (its
-- outward normal), units (7.5 each), cs / ce (a convex corner at its start / end) }, the outside on the right of the run
-- (the run r = (nz, -nx), as the kit's modules run)
----------------------------------------------------------------------------------------------------------------------------
local function boundary(occ: (number, number) -> boolean, nx: number, nz: number): { any }
	local edges, keys = {}, {}
	local function add(a0, b0, a1, b1, n1, n2)
		local key = a0 * 1000 + b0
		assert(not edges[key], "the plan pinches at a vertex")
		edges[key] = { a0 = a0, b0 = b0, a1 = a1, b1 = b1, nx = n1, nz = n2 }
		table.insert(keys, key)
	end
	for i = 1, nx do
		for k = 1, nz do
			if occ(i, k) then
				if not occ(i, k - 1) then add(i, k - 1, i - 1, k - 1, 0, -1) end -- front
				if not occ(i, k + 1) then add(i - 1, k, i, k, 0, 1) end -- back
				if not occ(i - 1, k) then add(i - 1, k - 1, i - 1, k, -1, 0) end -- left
				if not occ(i + 1, k) then add(i, k, i, k - 1, 1, 0) end -- right
			end
		end
	end
	table.sort(keys)
	local faces, used = {}, {}
	for _, key in keys do
		if not used[key] then
			local loop = {}
			local k2 = key
			while not used[k2] do
				used[k2] = true
				local e = edges[k2]
				table.insert(loop, e)
				k2 = e.a1 * 1000 + e.b1
				assert(edges[k2], "an open boundary")
			end
			local n = #loop
			local s = 1
			for i = 1, n do
				local p = loop[(i - 2) % n + 1]
				if p.nx ~= loop[i].nx or p.nz ~= loop[i].nz then
					s = i
					break
				end
			end
			local lf, cur = {}, nil
			for j = 0, n - 1 do
				local e = loop[(s - 1 + j) % n + 1]
				if cur and cur.nx == e.nx and cur.nz == e.nz then
					cur.a1, cur.b1 = e.a1, e.b1
					cur.units += 1
				else
					cur = { a0 = e.a0, b0 = e.b0, a1 = e.a1, b1 = e.b1, nx = e.nx, nz = e.nz, units = 1 }
					table.insert(lf, cur)
				end
			end
			for j = 1, #lf do
				local A, B = lf[j], lf[j % #lf + 1]
				local rA1, rA2 = A.nz, -A.nx
				local rB1, rB2 = B.nz, -B.nx
				local convex = (rB1 == rA2 and rB2 == -rA1)
				A.ce = convex
				B.cs = convex
			end
			for _, f in lf do table.insert(faces, f) end
		end
	end
	return faces
end
Kit.boundary = boundary

----------------------------------------------------------------------------------------------------------------------------
-- THE PLANNER (pure: no instance touched; Lune runs it offline)
----------------------------------------------------------------------------------------------------------------------------
local function pickColour(R: any, list: { any }): any
	local c = R.pick(list)
	return { mat = c[1], col = { c[2], c[3], c[4] } }
end
local function look3(t: any): any
	return { mat = t[1], col = { t[2], t[3], t[4] } }
end

-- THE LEAN LADDER: what a building gives up, in this order, until it is within its part cap (spec.maxParts, else
-- Kit.cap: 24 + 0.22 x its ground perimeter x (1 + 0.45 x its upper storeys)); each step keeps every step before it
Kit.LEAN = {
	"the upper storeys' back corners plain (a plain wall carried round them)", -- 1
	"the upper back walls plain", -- 2
	"the upper sides: one window, at the front end", -- 3
	"the ground's sides plain", -- 4
	"no flower boxes, kit planters, window units; no roof vents or skylight", -- 5
	"the upper sides plain", -- 6
	"no shutters, no fire escape", -- 7
	"the upper storeys' front corners plain", -- 8
	"the ground's front corners plain (the kit's plain corner)", -- 9
	"the upper front windows in 30s where the style has them", -- 10
	"one door only", -- 11
	"the ground's front: windows only beside the door, the rest plain", -- 12
	"the upper fronts in 30-wide window modules only (what is left over plain)", -- 13
	"the ground's corners: its plain wall carried round them (no corner module)", -- 14
	"a plain box (no L, notch or bay)", -- 15
	"no chimneys", -- 16
	"no balcony, marquee, neon, sign, porch (the last: a look's signature)", -- 17
}
function Kit.cap(spec: any): number
	local s = Kit.normalise(spec)
	if tonumber(s.maxParts) then return math.floor(tonumber(s.maxParts) :: number) end
	return math.floor(24 + 0.22 * 2 * (s.w + s.d) * (1 + 0.45 * (s.storeys - 1)) + 0.5)
end

-- every random choice of a building, drawn first and in one order (the lean ladder never changes them)
local DECOR_ROLLS = { "balcony", "shutters", "flowers", "planters", "winUnits", "fire", "porch", "sign", "signAny", "neon", "marquee", "hut", "unit", "tank",
	"skylight", "vents", "roofSign" }
local function identity(spec: any, LK: any): any
	local R = stream(spec.seed)
	local EX, RF = LK.extras or {}, LK.roof
	local id = {}
	id.upStyle = spec.style or R.weighted(LK.upper.styles) or "A"
	id.roofKind = spec.roof or R.weighted(RF.kinds) or "flat"
	id.shopRoll = R.num()
	id.gWall = pickColour(R, LK.ground.walls)
	id.uWall = pickColour(R, LK.upper.walls)
	id.sameUp = R.num()
	id.sameAll = R.num()
	id.planKind = spec.plan or R.weighted(LK.plans) or "box"
	id.pitch = R.num(RF.pitch[1], RF.pitch[2])
	id.shedPitch = R.num((RF.shedPitch or { 9, 13 })[1], (RF.shedPitch or { 9, 13 })[2])
	id.ridgeRoll = R.num()
	id.decor = {}
	for _, k in DECOR_ROLLS do id.decor[k] = R.num() end
	id.cloth = if LK.ground.awning then R.pick(LK.ground.awning) else nil
	id.shutterCol = if EX.shutterColours then R.pick(EX.shutterColours) else nil
	id.flowerCol = if EX.flowerColours then R.pick(EX.flowerColours) else nil
	id.signCol = if EX.signColours then R.pick(EX.signColours) else nil
	id.neonCol = if EX.neonColours then R.pick(EX.neonColours) else nil
	id.chimneys = if RF.chimneys then R.int(RF.chimneys[1], RF.chimneys[2]) else 0
	id.chim = {}
	for c = 1, 2 do id.chim[c] = { R.num(), R.num(), R.num() } end
	id.geoSeed = (spec.seed * 7 + 13) % 4294967296
	id.clutterSeed = (spec.seed * 31 + 7) % 4294967296
	return id
end

local function compose(spec: any, id: any, lean: number): any
	local LK = LOOKS[spec.look]
	local EX, RF = LK.extras or {}, LK.roof
	local CELL, ST = Kit.CELL, Kit.STOREY
	local W, D, S = spec.w, spec.d, spec.storeys
	local nx, nz = math.floor(W / CELL + 0.5), math.floor(D / CELL + 0.5)
	local P = { spec = spec, mods = {}, pieces = {}, cores = {}, notes = {}, lean = lean }

	-- the building's choices
	local upStyle = id.upStyle
	local capStyle = LK.caps.style or upStyle
	local capH = MODULES[FAM.cap.s30[capStyle]].h
	local capOut = MODULES[FAM.cap.s30[capStyle]].box[4] -- (how far the cap stands proud of the face)
	local roofKind = id.roofKind
	local shop = if spec.shop ~= nil then spec.shop == true else id.shopRoll < (LK.ground.shop or 0)
	local gStyle = if shop then LK.ground.shopStyle else LK.ground.style
	local gWall, uWall = id.gWall, id.uWall
	if id.sameUp < 0.3 then uWall = gWall end -- (some buildings one colour all the way up)
	if LK.ground.texture == "keep" and LK.upper.texture == "keep" and id.sameAll < 0.5 then gWall = uWall end
	local accent = look3(LK.accent)
	P.style, P.capStyle, P.shop, P.gStyle, P.gWall, P.uWall, P.accent = upStyle, capStyle, shop, gStyle, gWall, uWall, accent
	local pitched = roofKind == "gable" or roofKind == "hip" or roofKind == "shed"
	local planKind = if lean >= 15 then "box" else id.planKind
	if pitched and planKind == "notch" then planKind = "box" end
	local boxes, used = makeBoxes(planKind, nx, nz, S, pitched, stream(id.geoSeed))
	P.boxes, P.planKind = boxes, used
	local function decor(k: string, p: number?): boolean
		return id.decor[k] < (p or 0)
	end

	-- the cells: bot / top storey of each
	local bot, top = {}, {}
	for i = 1, nx do
		bot[i], top[i] = {}, {}
		for k = 1, nz do
			bot[i][k], top[i][k] = math.huge, 0
		end
	end
	for _, b in boxes do
		for i = b.i0, b.i1 do
			for k = b.k0, b.k1 do
				bot[i][k] = math.min(bot[i][k], b.b)
				top[i][k] = math.max(top[i][k], b.t)
			end
		end
	end
	local function occ(i: number, k: number, l: number): boolean
		if i < 1 or i > nx or k < 1 or k > nz then return false end
		return bot[i][k] <= l and l < top[i][k]
	end
	P.cells = { nx = nx, nz = nz, bot = bot, top = top }

	-- the roof's rectangle: the cells at the top storey, if they make one
	local rr = nil
	do
		local i0, i1, k0, k1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, nx do
			for k = 1, nz do
				if top[i][k] == S then
					i0, i1, k0, k1 = math.min(i0, i), math.max(i1, i), math.min(k0, k), math.max(k1, k)
				end
			end
		end
		local ok = i0 <= i1
		for i = i0, i1 do
			for k = k0, k1 do
				if ok and top[i][k] ~= S then ok = false end
			end
		end
		if ok then rr = { i0 = i0, i1 = i1, k0 = k0, k1 = k1 } end
	end
	if pitched and not rr then
		roofKind = "flat"
		pitched = false
	end
	P.roofKind = roofKind

	local function X(a: number): number return -W / 2 + a * CELL end
	local function Z(b: number): number return -D / 2 + b * CELL end
	-- the faces of a level with their geometry in studs, each knowing the face before and after it
	local function facesOf(l: number): { any }
		local fs = boundary(function(i, k) return occ(i, k, l) end, nx, nz)
		local byStart = {}
		for _, f in fs do
			f.px, f.pz = X(f.a0), Z(f.b0)
			f.rx, f.rz = f.nz, -f.nx
			f.L = f.units * CELL
			f.yaw = yawOf(f.nx, f.nz)
			f.role = if f.nz < -0.5 then "front" elseif f.nz > 0.5 then "back" else "side"
			f.s0 = if f.cs then CELL else 0
			f.s1 = f.L - (if f.ce then CELL else 0)
			f.level = l
			f.key = hash(("%d:%d,%d"):format(spec.seed, f.a0, f.b0))
			byStart[f.a0 * 1000 + f.b0] = f
		end
		for _, f in fs do
			f.nxt = byStart[f.a1 * 1000 + f.b1]
			f.nxt.prv = f
		end
		return fs
	end
	local function at(f: any, s: number): (number, number)
		return f.px + f.rx * s, f.pz + f.rz * s
	end
	local function put(m: string, x: number, y: number, z: number, yaw: number, extra: any?): any
		assert(MODULES[m], "no module " .. tostring(m))
		local e = { m = m, x = x, y = y, z = z, yaw = yaw }
		if extra then
			for k, v in extra do e[k] = v end
		end
		table.insert(P.mods, e)
		return e
	end
	local function piece(cls: string, name: string, size: { number }, pos: { number }, basis: any, look: any, o: any?): any
		local e = { cls = cls, name = name, size = size, pos = pos, basis = basis, mat = look.mat, col = look.col }
		if o then
			for k, v in o do e[k] = v end
		end
		table.insert(P.pieces, e)
		return e
	end
	-- a box on a face: its depth along the normal, its height, its length along the run; centre at run s, out d, height y
	local function faceBox(f: any, name: string, depth: number, h: number, len: number, s: number, out: number, y: number, look: any, o: any?): any
		local x, z = at(f, s)
		return piece("Part", name, { depth, h, len }, { x + f.nx * out, y, z + f.nz * out }, yawBasis(f.yaw), look, o)
	end
	-- consecutive plain stretches as one
	local function merged(seq: { any }): { any }
		local out = {}
		for _, st in seq do
			local last = out[#out]
			if st[1] == "plain" and last and last[1] == "plain" then
				last[2] += st[2]
			elseif st[2] > 1e-6 then
				table.insert(out, { st[1], st[2] })
			end
		end
		return out
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE GROUND STOREY (level 0): kit corners at every convex corner (with windows at the front, the kit's plain corner
	-- behind); between them doors, shop windows, windows and plain walls (the kit's plain ground wall, resized: one
	-- stretch one module); the door on the widest front run on the front line, else another front run, else a side
	-- run, else a 7.5 run (a part-built frame round the kit's door leaf)
	------------------------------------------------------------------------------------------------------------------------
	local g = facesOf(0)
	P.faces = { [0] = g }
	local function runOf(f: any): number return f.s1 - f.s0 end
	local function frontness(f: any): number return if f.role == "front" then 2 elseif f.role == "side" then 1 else 0 end
	local doorFace, doorFace7 = nil, nil
	for _, f in g do
		local r = runOf(f)
		if r >= 15 then
			if not doorFace or frontness(f) > frontness(doorFace) or (frontness(f) == frontness(doorFace) and (f.pz < doorFace.pz - 0.1 or (math.abs(f.pz - doorFace.pz) < 0.1 and r > runOf(doorFace)))) then
				doorFace = f
			end
		elseif r >= 7.5 then
			if not doorFace7 or frontness(f) > frontness(doorFace7) then doorFace7 = f end
		end
	end
	local wantDoors = if lean >= 11 then math.min(spec.doors, 1) else spec.doors
	local garageLeft = spec.garage
	local doorSlots, shopFront, seqOf = {}, {}, {}
	for _, f in g do
		local run = runOf(f)
		local n15 = math.floor(run / 15 + 1e-6)
		local rhythm = if f.role == "front" then "full" elseif f.role == "side" then LK.ground.sides else LK.ground.back
		if f.role == "side" and lean >= 4 then rhythm = "plain" end
		local mid = {}
		if f == doorFace and wantDoors > 0 then
			local nd = math.min(wantDoors, n15)
			for _ = 1, nd do table.insert(mid, "door") end
			wantDoors -= nd
		end
		if garageLeft and #mid < n15 then
			if f.key % 2 == 0 then table.insert(mid, 1, "garage") else table.insert(mid, "garage") end
			garageLeft = false
		end
		local free = n15 - #mid
		if rhythm == "full" and lean >= 12 then
			-- (sparse: a window each side of the door on the door's face, one in the middle of another front face)
			local nw = if f == doorFace then math.min(free, 2) else math.min(free, 1)
			for _ = 1, nw do table.insert(mid, "win") end
		elseif rhythm == "full" then
			for _ = 1, free do table.insert(mid, "win") end
		elseif rhythm == "front1" and free > 0 then
			if f.nx < -0.5 then table.insert(mid, 1, "win") else table.insert(mid, "win") end
		end
		-- doors in the middle of the run's 15s
		local ordered = {}
		do
			local doors, others = {}, {}
			for _, kind in mid do
				if kind == "door" then table.insert(doors, kind) else table.insert(others, kind) end
			end
			local half = math.floor(#others / 2)
			if rhythm == "front1" and #others == 1 and others[1] == "win" and f.nx < -0.5 then half = 0 end
			for i = 1, half do table.insert(ordered, others[i]) end
			for _, d in doors do table.insert(ordered, d) end
			for i = half + 1, #others do table.insert(ordered, others[i]) end
		end
		local restU = math.floor((run - 15 * #ordered) / 7.5 + 0.5)
		local leftU = math.floor(restU / 2)
		if rhythm == "front1" and #ordered == 1 and ordered[1] == "win" then
			leftU = if f.nx < -0.5 then restU else 0
			-- (the window at the run's front end: the left side runs front to back, the right side back to front)
			if f.nx < -0.5 then leftU = 0 else leftU = restU end
		elseif restU % 2 == 1 and f.key % 3 == 0 then
			leftU = restU - leftU
		end
		local seq = {}
		-- (lean 16: the corners carried round: the face from its corner point, or to 1 short of its end's corner)
		local carried = lean >= 14
		if carried and f.cs then table.insert(seq, { "plain", f.s0 }) end
		table.insert(seq, { "plain", leftU * 7.5 })
		for _, kind in ordered do table.insert(seq, { kind, 15 }) end
		table.insert(seq, { "plain", (restU - leftU) * 7.5 })
		if carried and f.ce then table.insert(seq, { "plain", CELL - 1 }) end
		seqOf[f] = merged(seq)
	end
	-- a door nobody could take: a part-built frame on 7.5 of a plain stretch
	if wantDoors > 0 and doorFace7 then
		local seq = seqOf[doorFace7]
		for i, st in seq do
			if st[1] == "plain" and st[2] >= 7.5 - 1e-6 then
				local rest = st[2] - 7.5
				table.remove(seq, i)
				table.insert(seq, i, { "door7", 7.5 })
				if rest > 1e-6 then table.insert(seq, i + 1, { "plain", rest }) end
				wantDoors -= 1
				break
			end
		end
	end
	local doorLeaf = if shop then FAM.doorA else FAM.doorB
	local carriedG = lean >= 14
	for _, f in g do
		local s = if carriedG and f.cs then 0 else f.s0
		local sEnd = if carriedG and f.ce then f.L - 1 else f.s1
		for _, st in seqOf[f] do
			local kind, w = st[1], st[2]
			local x, z = at(f, s)
			if kind == "plain" then
				put(FAM.bot.wall7, x, 0, z, f.yaw, { band = "g", face = f.role, len = w })
			elseif kind == "door7" then
				put(FAM.bot.wall7, x, 0, z, f.yaw, { band = "g", face = f.role })
				table.insert(doorSlots, { face = f, s = s, kind = "door7" })
				faceBox(f, "DoorFrame", 0.3, 8.3, 5, s + 3.75, 0.15, 4.15, look3(LK.accent), { role = "decor" })
				local dx, dz = at(f, s + 1.75)
				put(FAM.doorB, dx + f.nx * 0.31, 0, dz + f.nz * 0.31, f.yaw - 180, { band = "door" })
			else
				local m
				if kind == "door" then
					m = FAM.bot.door[gStyle]
				elseif kind == "garage" then
					m = FAM.bot.garage
				else
					m = if shop and f.role == "front" then FAM.bot.win[LK.ground.shopStyle] else FAM.bot.win[LK.ground.style]
				end
				put(m, x, 0, z, f.yaw, { band = "g", face = f.role })
				if kind == "door" then
					table.insert(doorSlots, { face = f, s = s, kind = "door" })
					local dx, dz = at(f, s + 5.5)
					if doorLeaf == FAM.doorA then
						put(FAM.doorA, dx - f.nx * 0.6, 0, dz - f.nz * 0.6, f.yaw - 90, { band = "door" })
					else
						put(FAM.doorB, dx - f.nx * 0.67, 0, dz - f.nz * 0.67, f.yaw - 180, { band = "door" })
					end
				end
				if f.role == "front" and shop and (kind == "door" or kind == "win") then table.insert(shopFront, { face = f, s = s, kind = kind }) end
			end
			s += w
		end
		assert(math.abs(s - sEnd) < 1e-6, "a ground run does not close")
		if f.ce and not carriedG then
			local front = f.role == "front" or f.nxt.role == "front"
			local m
			if front and lean < 9 then
				m = if shop then FAM.bot.corner[LK.ground.shopStyle] else FAM.bot.corner[LK.ground.style]
			elseif front or LK.ground.backCorner ~= "plain" then
				m = if lean >= 9 or LK.ground.backCorner == "plain" then FAM.bot.cornerPlain else FAM.bot.corner[LK.ground.style]
			else
				m = FAM.bot.cornerPlain
			end
			local x, z = at(f, f.L - CELL)
			put(m, x, 0, z, f.yaw, { band = "g", face = "corner" })
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE UPPER STOREYS: levels with the same cells make a band; in a band three storeys at once (45) where the style has
	-- them, else one (15). A corner touching the front is the kit's corner module; the others a plain wall carried round
	-- (the outgoing face's plain wall takes the corner's column, the incoming one stops 1 short of it). A plain stretch is
	-- ONE resized plain wall for the whole band.
	------------------------------------------------------------------------------------------------------------------------
	local hasX3 = FAM.top.win7x3[upStyle] ~= nil
	local function sameLevel(a: number, b: number): boolean
		for i = 1, nx do
			for k = 1, nz do
				if occ(i, k, a) ~= occ(i, k, b) then return false end
			end
		end
		return true
	end
	local bands = {}
	do
		local l = 1
		while l <= S - 1 do
			local l1 = l
			while l1 + 1 <= S - 1 and sameLevel(l, l1 + 1) do l1 += 1 end
			table.insert(bands, { l0 = l, l1 = l1 })
			l = l1 + 1
		end
	end
	P.bands = bands
	local function cornerKind(f: any): string -- the convex corner at f's end
		local front = f.role == "front" or f.nxt.role == "front"
		if front then return if lean >= 8 then "plain" else "kit" end
		if LK.upper.corners == "all" and lean < 1 then return "kit" end
		return "plain"
	end
	local sideRhythm = LK.upper.sides
	if lean >= 3 and sideRhythm ~= "plain" then sideRhythm = "front1" end
	if lean >= 6 then sideRhythm = "plain" end
	local backRhythm = if lean >= 2 then "plain" else LK.upper.back
	local upperWindows = {}
	for _, bd in bands do
		local fs = facesOf(bd.l0)
		P.faces[bd.l0] = fs
		local m = bd.l1 - bd.l0 + 1
		local chunks = {}
		do
			local l, left = bd.l0, m
			while left > 0 do
				local n = if hasX3 and left >= 3 then 3 else 1
				table.insert(chunks, { l = l, n = n })
				l += n
				left -= n
			end
		end
		for _, f in fs do
			local startK = if f.cs then cornerKind(f.prv) else "concave"
			local endK = if f.ce then cornerKind(f) else "concave"
			local a = if startK == "kit" then CELL else 0
			local b = if endK == "kit" then f.L - CELL elseif endK == "plain" then f.L - 1 else f.L
			local rhythm = if f.role == "front" then "full" elseif f.role == "side" then sideRhythm else backRhythm
			local units = math.floor((f.s1 - f.s0) / 7.5 + 0.5)
			local seq = {}
			table.insert(seq, { "plain", f.s0 - a })
			if units > 0 then
				if rhythm == "full" then
					local n30 = if LK.upper.prefer7 and lean < 10 then 0 else math.floor(units / 4)
					local n7 = units - 4 * n30
					local l7 = math.floor(n7 / 2)
					-- (the last step: what the 30s leave is plain, if there is a 30 at all)
					local w7 = if lean >= 13 and n30 > 0 then "plain" else "w7"
					for _ = 1, l7 do table.insert(seq, { w7, 7.5 }) end
					for _ = 1, n30 do table.insert(seq, { "w30", 30 }) end
					for _ = 1, n7 - l7 do table.insert(seq, { w7, 7.5 }) end
				elseif rhythm == "ends" then
					if units <= 2 then
						for _ = 1, units do table.insert(seq, { "w7", 7.5 }) end
					else
						table.insert(seq, { "w7", 7.5 })
						table.insert(seq, { "plain", (units - 2) * 7.5 })
						table.insert(seq, { "w7", 7.5 })
					end
				elseif rhythm == "centre" then
					if units <= 2 then
						for _ = 1, units do table.insert(seq, { "w7", 7.5 }) end
					else
						local nw = if units % 2 == 1 then 1 else 2
						local side = (units - nw) / 2
						table.insert(seq, { "plain", side * 7.5 })
						for _ = 1, nw do table.insert(seq, { "w7", 7.5 }) end
						table.insert(seq, { "plain", side * 7.5 })
					end
				elseif rhythm == "front1" then
					if f.nx < -0.5 then
						table.insert(seq, { "w7", 7.5 })
						table.insert(seq, { "plain", (units - 1) * 7.5 })
					else
						table.insert(seq, { "plain", (units - 1) * 7.5 })
						table.insert(seq, { "w7", 7.5 })
					end
				else
					table.insert(seq, { "plain", units * 7.5 })
				end
			end
			table.insert(seq, { "plain", b - f.s1 })
			seq = merged(seq)
			local s = a
			for _, st in seq do
				local kind, len = st[1], st[2]
				local x, z = at(f, s)
				if kind == "plain" then
					put(FAM.top.plain, x, bd.l0 * ST, z, f.yaw, { band = "u", len = len, hgt = m * ST, face = f.role })
				else
					for _, ch in chunks do
						local fam = if ch.n == 3 then (if kind == "w7" then FAM.top.win7x3 else FAM.top.win30x3) else (if kind == "w7" then FAM.top.win7 else FAM.top.win30)
						put(fam[upStyle] or fam.A, x, ch.l * ST, z, f.yaw, { band = "u", face = f.role })
						for j = 0, ch.n - 1 do
							table.insert(upperWindows, { face = f, s = s + len / 2, y = (ch.l + j) * ST, w = len, style = upStyle })
						end
					end
				end
				s += len
			end
			assert(math.abs(s - b) < 1e-6, "an upper run does not close")
			if endK == "kit" then
				local x, z = at(f, f.L - CELL)
				for _, ch in chunks do
					local fam = if ch.n == 3 then FAM.top.cornerx3 else FAM.top.corner
					put(fam[upStyle] or fam.A, x, ch.l * ST, z, f.yaw, { band = "u", face = "corner" })
				end
			end
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- CAPS: on the top of every wall that ends (the cell inside it has no storey over this one), a corner cap at each
	-- convex corner, the straight ones resized to their stretch; at a concave corner where both walls end, the incoming
	-- cap stops short by its own reach (the outgoing one covers the corner); none under a pitched roof if the look says so
	------------------------------------------------------------------------------------------------------------------------
	local function underPitch(i: number, k: number): boolean
		return pitched and rr ~= nil and i >= rr.i0 and i <= rr.i1 and k >= rr.k0 and k <= rr.k1 and top[i][k] == S
	end
	local capCount = 0
	for l = 0, S - 1 do
		local fs = P.faces[l] or facesOf(l)
		P.faces[l] = fs
		local cappedOf = {}
		for _, f in fs do
			local capped = {}
			for u = 0, f.units - 1 do
				local ca = f.a0 + f.rx * (u + 0.5) - f.nx * 0.5
				local cb = f.b0 + f.rz * (u + 0.5) - f.nz * 0.5
				local i, k = math.floor(ca) + 1, math.floor(cb) + 1
				local ends = not occ(i, k, l + 1)
				if ends and l == S - 1 and underPitch(i, k) and not LK.caps.top then ends = false end
				if ends and l < S - 1 and not LK.caps.lower then ends = false end
				capped[u] = ends
			end
			cappedOf[f] = capped
		end
		for _, f in fs do
			local capped = cappedOf[f]
			local y = (l + 1) * ST
			local u = 0
			while u < f.units do
				if capped[u] then
					local u1 = u
					while u1 + 1 < f.units and capped[u1 + 1] do u1 += 1 end
					local a, b = u * CELL, (u1 + 1) * CELL
					if u == 0 and f.cs then a += CELL end
					if u1 == f.units - 1 and f.ce then b -= CELL end
					if u1 == f.units - 1 and not f.ce and cappedOf[f.nxt][0] then b -= capOut end
					if b - a > 0.01 then
						local x, z = at(f, a)
						local len = b - a
						local m = if len > 15 + 1e-6 then FAM.cap.s30[capStyle] else FAM.cap.s7[capStyle]
						put(m, x, y, z, f.yaw, { band = "cap", len = len })
						capCount += 1
					end
					if u1 == f.units - 1 and f.ce then
						local x, z = at(f, f.L - CELL)
						put(FAM.cap.corner[capStyle], x, y, z, f.yaw, { band = "cap" })
						capCount += 1
					end
					u = u1 + 1
				else
					u += 1
				end
			end
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE CORES: one solid box per box of the plan; each side 0.96 behind the facade where that side is outside at any
	-- of its storeys, else 0.96 past it (into its neighbour: no slot between two cores); the top: the flat roof (the cap's
	-- top less 1) or the pitched roof's base
	------------------------------------------------------------------------------------------------------------------------
	local roofBase = S * ST + (if LK.caps.top then capH else 0)
	local function exterior(b: any, side: string): boolean
		for l = b.b, b.t - 1 do
			if side == "front" then
				for i = b.i0, b.i1 do if not occ(i, b.k0 - 1, l) then return true end end
			elseif side == "back" then
				for i = b.i0, b.i1 do if not occ(i, b.k1 + 1, l) then return true end end
			elseif side == "left" then
				for k = b.k0, b.k1 do if not occ(b.i0 - 1, k, l) then return true end end
			else
				for k = b.k0, b.k1 do if not occ(b.i1 + 1, k, l) then return true end end
			end
		end
		return false
	end
	local function flatTop(t: number): number return t * ST + capH - 1 end
	for _, b in boxes do
		local ci = Kit.CORE_IN
		local x0 = X(b.i0 - 1) + (if exterior(b, "left") then ci else -ci)
		local x1 = X(b.i1) - (if exterior(b, "right") then ci else -ci)
		local z0 = Z(b.k0 - 1) + (if exterior(b, "front") then ci else -ci)
		local z1 = Z(b.k1) - (if exterior(b, "back") then ci else -ci)
		local y0 = if b.b == 0 then -Kit.FOOT else b.b * ST
		local isTop = b.t == S
		local y1 = if isTop and pitched then roofBase else flatTop(b.t)
		local look = if isTop and roofKind == "terrace" and RF.terrace then look3(RF.terrace)
			elseif (not isTop) and RF.terrace then look3(RF.terrace) else look3(RF.flat)
		table.insert(P.cores, piece("Part", "Core", { x1 - x0, y1 - y0, z1 - z0 }, { (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 }, yawBasis(0), look,
			{ role = "core", collide = true, shadow = true }))
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE ROOF
	------------------------------------------------------------------------------------------------------------------------
	local roofTopY = flatTop(S)
	local extentTop = S * ST + capH
	local gableFront = false -- (a gable facing the street: a clock goes in it)
	if pitched and rr then
		local x0, x1, z0, z1 = X(rr.i0 - 1), X(rr.i1), Z(rr.k0 - 1), Z(rr.k1)
		local lx, lz = x1 - x0, z1 - z0
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		local p = math.rad(if roofKind == "shed" then id.shedPitch else id.pitch)
		local tp = math.tan(p)
		local y0 = roofBase
		local solidLook = if RF.solid == "upper" then uWall else look3(RF.solid)
		local cover = look3(RF.cover)
		local t = RF.thick or 1
		local alongZ
		local ridgeRule = spec.ridge or RF.ridge
		if ridgeRule == "depth" then
			alongZ = true
		elseif ridgeRule == "width" then
			alongZ = false
		elseif ridgeRule == "either" then
			alongZ = id.ridgeRoll < 0.5
		elseif ridgeRule == "front" then
			-- the gable to the street, but a long building (wider than 1.25 x its depth) turns its eaves to it
			alongZ = lx <= lz * 1.25
		else
			alongZ = lz >= lx
		end
		gableFront = roofKind == "gable" and alongZ
		local u, v, span, len
		if alongZ then
			u, v, span, len = { 1, 0, 0 }, { 0, 0, 1 }, lx, lz
		else
			u, v, span, len = { 0, 0, 1 }, { 1, 0, 0 }, lz, lx
		end
		local a = span / 2
		local rise = a * tp
		local function P3(across: number, up: number, along: number): { number }
			return { cx + u[1] * across + v[1] * along, up, cz + u[3] * across + v[3] * along }
		end
		local verge = RF.verge or 1
		if roofKind == "gable" then
			-- two solid wedges (the attic: their ends are the gables, in the walls' plane), the cover slabs with the eaves
			-- and verges, a ridge cap, fascia boards where the look has them
			for _, sd in { 1, -1 } do
				local toR = { -u[1] * sd, 0, -u[3] * sd }
				local Xb = cross({ 0, 1, 0 }, toR)
				piece("WedgePart", "RoofSolid", { len, rise, a }, P3(sd * a / 2, y0 + rise / 2, 0), { Xb, { 0, 1, 0 }, toR }, solidLook,
					{ role = "roofsolid", collide = true, shadow = true })
				local e = RF.eave or 2
				local Ls = (a + e) / math.cos(p)
				local Xs = { u[1] * sd * math.cos(p), -math.sin(p), u[3] * sd * math.cos(p) }
				local Ys = { u[1] * sd * math.sin(p), math.cos(p), u[3] * sd * math.sin(p) }
				local Zs = cross(Xs, Ys)
				local smid = (a + e) / 2
				local base = P3(sd * smid, y0 + rise - smid * tp, 0)
				piece("Part", "RoofCover", { Ls, t, len + 2 * verge }, { base[1] + Ys[1] * t / 2, base[2] + Ys[2] * t / 2, base[3] + Ys[3] * t / 2 },
					{ Xs, Ys, Zs }, cover, { role = "roof", shadow = true })
				if RF.fascia then
					local ex = a + e
					local outv = { u[1] * sd, 0, u[3] * sd }
					piece("Part", "Fascia", { 0.35, 1.5, len + 2 * verge + 0.4 }, P3(sd * (ex + 0.1), y0 + rise - ex * tp - 0.2, 0), { outv, { 0, 1, 0 }, cross(outv, { 0, 1, 0 }) },
						look3(RF.fascia), { role = "decor" })
				end
			end
			if RF.ridgeCap then
				local ct = t * math.cos(p)
				piece("Part", "RidgeCap", { 2 * t * math.sin(p) + 0.9, ct + 0.7, len + 2 * verge + 0.3 }, P3(0, y0 + rise + ct / 2 + 0.05, 0),
					{ { u[1], 0, u[3] }, { 0, 1, 0 }, cross({ u[1], 0, u[3] }, { 0, 1, 0 }) }, look3(RF.ridgeCap), { role = "roof" })
			end
			extentTop = y0 + rise + t / math.cos(p) + 0.4
		elseif roofKind == "hip" then
			-- four corner wedges round the ridge's ends and two wedges along the ridge (a pyramid on a square): solid, on
			-- the cornice (or the wall's top), no overhang
			local look = if RF.solid ~= "upper" then look3(RF.solid) else cover
			local ridgeLen = len - span
			local function corner(sa: number, sv: number)
				local pos = P3(sa * a / 2, y0 + rise / 2, sv * (ridgeLen / 2 + a / 2))
				-- the tall edge points from the square's middle toward the ridge's end: (-sa across, -sv along) in x / z
				local dx = -sa * u[1] - sv * v[1]
				local dz = -sa * u[3] - sv * v[3]
				local th
				if dx > 0 and dz < 0 then th = 0 elseif dx > 0 and dz > 0 then th = -90 elseif dx < 0 and dz > 0 then th = 180 else th = 90 end
				piece("CornerWedgePart", "RoofSolid", { a, rise, a }, pos, yawBasis(th), look, { role = "roofsolid", collide = true, shadow = true })
			end
			corner(1, 1)
			corner(-1, 1)
			corner(1, -1)
			corner(-1, -1)
			if ridgeLen > 0.01 then
				for _, sd in { 1, -1 } do
					local toR = { -u[1] * sd, 0, -u[3] * sd }
					piece("WedgePart", "RoofSolid", { ridgeLen, rise, a }, P3(sd * a / 2, y0 + rise / 2, 0), { cross({ 0, 1, 0 }, toR), { 0, 1, 0 }, toR }, look,
						{ role = "roofsolid", collide = true, shadow = true })
				end
			end
			extentTop = y0 + rise
		else -- shed: one solid wedge rising toward the back (or a side), its cover slab with the eaves
			local hi = if alongZ then { 0, 0, 1 } else { 1, 0, 0 }
			local runL = if alongZ then lz else lx
			local wide = if alongZ then lx else lz
			local rise2 = runL * tp
			piece("WedgePart", "RoofSolid", { wide, rise2, runL }, { cx, y0 + rise2 / 2, cz }, { cross({ 0, 1, 0 }, hi), { 0, 1, 0 }, hi }, solidLook,
				{ role = "roofsolid", collide = true, shadow = true })
			local e = RF.eave or 2
			local Ls = (runL + 2 * e) / math.cos(p)
			local Xs = { -hi[1] * math.cos(p), -math.sin(p), -hi[3] * math.cos(p) }
			local Ys = { -hi[1] * math.sin(p), math.cos(p), -hi[3] * math.sin(p) }
			piece("Part", "RoofCover", { Ls, t, wide + 2 * verge }, { cx + Ys[1] * t / 2, y0 + rise2 / 2 + Ys[2] * t / 2, cz + Ys[3] * t / 2 },
				{ Xs, Ys, cross(Xs, Ys) }, cover, { role = "roof", shadow = true })
			extentTop = y0 + rise2 + t + 0.2
		end
		-- chimneys through the slopes
		local nch = if lean >= 16 then 0 else id.chimneys
		if roofKind == "shed" then nch = math.min(nch, 1) end
		for c = 1, nch do
			local rc = id.chim[c]
			local sa = if c == 1 then (if rc[1] < 0.5 then 1 else -1) else -1
			local acr = sa * a * (0.35 + 0.25 * rc[2])
			local alg = (if c == 1 then 1 else -1) * len * (0.12 + 0.18 * rc[3])
			local surf = if roofKind == "shed" then y0 + (len / 2) * tp else y0 + rise - math.abs(acr) * tp
			local yb = y0 + 1
			local yt = surf + 3.2
			piece("Part", "Chimney", { 2.6, yt - yb, 2.6 }, P3(acr, (yb + yt) / 2, alg), yawBasis(0), look3(RF.chimney or { "Slate", 118, 114, 110 }), { role = "decor" })
			piece("Part", "ChimneyCap", { 3.3, 0.5, 3.3 }, P3(acr, yt + 0.25, alg), yawBasis(0), { mat = "Slate", col = { 60, 58, 56 } }, { role = "decor" })
		end
	elseif rr then
		-- a flat roof's clutter on the top rectangle (kept 4 back from its edges): planters on a terrace, a stair hut
		-- (solid), the kit's rooftop unit, a water tank on its stand, a skylight, vents, a sign frame
		local x0, x1, z0, z1 = X(rr.i0 - 1) + 4, X(rr.i1) - 4, Z(rr.k0 - 1) + 4, Z(rr.k1) - 4
		local CL = RF.clutter or {}
		local y = roofTopY
		local RC = stream(id.clutterSeed)
		local taken = {}
		local function spot(hx: number, hz: number): (number?, number?)
			for _ = 1, 14 do
				local cx = RC.num(x0 + hx, math.max(x0 + hx, x1 - hx))
				local cz = RC.num(z0 + hz, math.max(z0 + hz, z1 - hz))
				local ok = cx - hx >= x0 - 1e-6 and cx + hx <= x1 + 1e-6 and cz - hz >= z0 - 1e-6 and cz + hz <= z1 + 1e-6
				for _, q in taken do
					if ok and math.abs(cx - q[1]) < hx + q[3] + 1.5 and math.abs(cz - q[2]) < hz + q[4] + 1.5 then ok = false end
				end
				if ok then
					table.insert(taken, { cx, cz, hx, hz })
					return cx, cz
				end
			end
			return nil, nil
		end
		if roofKind == "terrace" then
			for _ = 1, 3 do
				local cx, cz = spot(3, 1.2)
				if cx then piece("Part", "Planter", { 6, 1.6, 2.4 }, { cx, y + 0.8, cz }, yawBasis(0), { mat = "LeafyGrass", col = { 70, 130, 60 } }, { role = "decor" }) end
			end
		end
		if decor("hut", CL.hut) then
			local cx, cz = spot(4.5, 4.5)
			if cx then
				piece("Part", "StairHut", { 9, 9, 9 }, { cx, y + 4.5, cz }, yawBasis(0), { mat = uWall.mat, col = uWall.col }, { role = "hut", collide = true, shadow = true })
				piece("Part", "HutDoor", { 0.3, 7, 4 }, { cx - 4.6, y + 3.5, cz }, yawBasis(0), { mat = "Metal", col = { 70, 72, 76 } }, { role = "decor" })
			end
		end
		if decor("unit", CL.unit) then
			local cx, cz = spot(7, 7)
			if cx then put(FAM.roofUnit, cx, y + MODULES[FAM.roofUnit].h / 2 - 0.1, cz, if RC.num() < 0.5 then 0 else 90, { band = "roof" }) end
		end
		if decor("tank", CL.tank) then
			local cx, cz = spot(4.5, 4.5)
			if cx then
				piece("Part", "TankStand", { 7, 4, 7 }, { cx, y + 2, cz }, yawBasis(0), { mat = "Metal", col = { 60, 58, 56 } }, { role = "decor" })
				piece("Part", "WaterTank", { 7.5, 8, 7.5 }, { cx, y + 4 + 3.75, cz }, { { 0, 1, 0 }, { -1, 0, 0 }, { 0, 0, 1 } }, { mat = "WoodPlanks", col = { 120, 92, 66 } },
					{ role = "decor", shape = "Cylinder" })
			end
		end
		if lean < 5 and decor("skylight", CL.skylight) then
			local cx, cz = spot(3, 4)
			if cx then piece("Part", "Skylight", { 6, 1.2, 8 }, { cx, y + 0.6, cz }, yawBasis(0), { mat = "Glass", col = { 150, 196, 220 } }, { role = "decor", tr = 0.35 }) end
		end
		if lean < 5 and decor("vents", CL.vents) then
			for _ = 1, 2 do
				local cx, cz = spot(1, 1)
				if cx then piece("Part", "Vent", { 2, 2.2, 2 }, { cx, y + 1.1, cz }, yawBasis(0), { mat = "Metal", col = { 150, 152, 156 } }, { role = "decor" }) end
			end
		end
		if lean < 17 and decor("roofSign", CL.sign) then
			local w = math.min(24, (x1 - x0) * 0.7)
			piece("Part", "RoofSign", { w, 7, 0.5 }, { (x0 + x1) / 2, y + 5.5, Z(rr.k0 - 1) + 3 }, yawBasis(0), { mat = "SmoothPlastic", col = { 250, 244, 230 } }, { role = "decor" })
			piece("Part", "RoofSignPosts", { w * 0.8, 2, 0.4 }, { (x0 + x1) / 2, y + 1, Z(rr.k0 - 1) + 3.4 }, yawBasis(0), { mat = "Metal", col = { 60, 60, 64 } }, { role = "decor" })
		end
	end
	-- the terraces of lower boxes (setbacks, wings) under looks with terraces: a planter
	for _, b in boxes do
		if b.t < S and RF.terrace then
			local xs = {}
			for i = b.i0, b.i1 do
				if top[i][b.k0] == b.t then table.insert(xs, i) end
			end
			if #xs >= 2 then
				local i = xs[(id.geoSeed % #xs) + 1]
				piece("Part", "Planter", { 5, 1.5, 2 }, { (X(i - 1) + X(i)) / 2, flatTop(b.t) + 0.75, Z(b.k0 - 1) + 2.5 }, yawBasis(0), { mat = "LeafyGrass", col = { 70, 130, 60 } }, { role = "decor" })
			end
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- THE ADD-ONS (the kit's and part-built ones), by the look's chances and the lean ladder
	------------------------------------------------------------------------------------------------------------------------
	local mainFront = nil
	for _, f in g do
		if f.role == "front" and (not mainFront or f.L > mainFront.L or (f.L == mainFront.L and f.pz < mainFront.pz)) then mainFront = f end
	end
	local marquee = lean < 17 and EX.marquee ~= nil and decor("marquee", EX.marquee)
	-- shop fronts: the kit's cloth awning over each shop window, its glass canopy over the shop door (or a marquee)
	if shop then
		for _, sl in shopFront do
			if sl.kind == "door" and not marquee then
				local x, z = at(sl.face, sl.s - 2.5)
				put(FAM.canopy, x, 0, z, sl.face.yaw, { band = "addon" })
			elseif sl.kind == "win" then
				local x, z = at(sl.face, sl.s)
				put(FAM.awning, x, 0, z, sl.face.yaw, { band = "addon", len = 15, fabric = id.cloth })
			end
		end
	end
	if marquee then
		local neon = id.neonCol or { 255, 64, 160 }
		for _, ds in doorSlots do
			if ds.kind == "door" then
				local f = ds.face
				faceBox(f, "Marquee", 5, 1.4, 17, ds.s + 7.5, 2.5, 11.6, { mat = "SmoothPlastic", col = { 30, 30, 34 } }, { role = "decor" })
				faceBox(f, "MarqueeNeon", 0.3, 0.4, 17.2, ds.s + 7.5, 5.1, 11.2, { mat = "Neon", col = neon }, { role = "decor" })
			end
		end
	end
	if lean < 17 and EX.sign and mainFront and decor("sign", EX.sign) and (shop or decor("signAny", 0.4)) then
		local w = math.max(6, math.min(18, mainFront.L - 10))
		local y = if S >= 2 then ST + 2.4 else ST + capH + 1.4
		faceBox(mainFront, "SignBoard", 0.4, 2.6, w, mainFront.L / 2, if S >= 2 then 0.6 else 1.6, y, { mat = "SmoothPlastic", col = id.signCol or { 30, 30, 36 } }, { role = "decor" })
	end
	if lean < 17 and EX.neon and decor("neon", EX.neon) and mainFront then
		local neon = id.neonCol or { 255, 64, 160 }
		local Htop = 0
		for i = 1, nx do Htop = math.max(Htop, top[i][1]) end
		local fH = Htop * ST
		faceBox(mainFront, "NeonLine", 0.3, 0.35, mainFront.L - 1, mainFront.L / 2, 1.0, fH - 0.6, { mat = "Neon", col = neon }, { role = "decor" })
		if mainFront.cs and mainFront.ce and fH > 15 then
			faceBox(mainFront, "NeonEdge", 0.3, fH - 2, 0.35, 0.6, 1.0, fH / 2, { mat = "Neon", col = neon }, { role = "decor" })
			faceBox(mainFront, "NeonEdge", 0.3, fH - 2, 0.35, mainFront.L - 0.6, 1.0, fH / 2, { mat = "Neon", col = neon }, { role = "decor" })
		end
	end
	-- balconies across the upper front: timber (a deck and its rail) or the kit's (on a 30 window module)
	if lean < 17 and EX.balcony and S >= 2 and decor("balcony", EX.balconyP or 0.5) then
		if EX.balcony == "timber" then
			local wood = { mat = "WoodPlanks", col = EX.wood or { 70, 50, 38 } }
			for _, bd in bands do
				for l = bd.l0, bd.l1 do
					for _, f in P.faces[bd.l0] do
						if f.role == "front" and f.L >= 15 then
							local len = f.L - 1.5
							faceBox(f, "Balcony", 3.6, 0.6, len, f.L / 2, 1.8, l * ST - 0.3, wood, { role = "decor" })
							faceBox(f, "BalconyRail", 0.4, 2.6, len, f.L / 2, 3.4, l * ST + 1.3, wood, { role = "decor" })
						end
					end
				end
			end
		else
			for _, wnd in upperWindows do
				if wnd.face.role == "front" and wnd.w == 30 then
					local f = wnd.face
					local x, z = at(f, wnd.s - 15)
					put(FAM.balcony, x - f.nx * 2.02, wnd.y + 0.12, z - f.nz * 2.02, f.yaw, { band = "accent" })
				end
			end
		end
	end
	-- shutters beside the narrow windows (style B's 7.5 modules: the window 2.66 wide), flower boxes under the front ones
	local doShutters = lean < 7 and id.shutterCol ~= nil and decor("shutters", EX.shutters)
	local doFlowers = lean < 5 and id.flowerCol ~= nil and decor("flowers", EX.flowers)
	for _, wnd in upperWindows do
		if wnd.face.role == "front" and wnd.w == 7.5 then
			local f = wnd.face
			if doShutters and wnd.style == "B" then
				for _, sd in { -1, 1 } do
					faceBox(f, "Shutter", 0.25, 7.4, 1.3, wnd.s + sd * 2.08, 0.15, wnd.y + 9, { mat = "WoodPlanks", col = id.shutterCol }, { role = "decor" })
				end
			end
			if doFlowers then
				local wdt = if wnd.style == "B" then 3.4 else 5.2
				local sill = if wnd.style == "B" then 5.4 else 4.4
				faceBox(f, "FlowerBox", 1.1, 1.0, wdt, wnd.s, if wnd.style == "A" then 1.35 else 0.55, wnd.y + sill - 0.5, { mat = "LeafyGrass", col = id.flowerCol }, { role = "decor" })
			end
		end
	end
	if lean < 5 and EX.planters and decor("planters", EX.planters) then
		local n = 0
		for _, wnd in upperWindows do
			if n < 2 and wnd.face.role == "front" and wnd.w == 7.5 and (wnd.face.key + n) % 2 == 0 then
				local f = wnd.face
				local x, z = at(f, wnd.s - 0.24)
				put(FAM.planter, x + f.nx * 0.5, wnd.y + 4.6, z + f.nz * 0.5, f.yaw + 180, { band = "dress" })
				n += 1
			end
		end
	end
	if lean < 5 and EX.winUnits and decor("winUnits", EX.winUnits) then
		local n = 0
		for j, wnd in upperWindows do
			if n < 2 and wnd.face.role == "side" and wnd.w == 7.5 and (wnd.face.key + j) % 3 == 0 then
				local f = wnd.face
				local x, z = at(f, wnd.s)
				put(FAM.winUnit, x - f.nx * 0.45, wnd.y + 5.9, z - f.nz * 0.45, f.yaw + 180, { band = "dress" })
				n += 1
			end
		end
	end
	-- a fire escape on the widest side with a run of 15 (three storeys and up): its lower flight, an upper one a storey
	if lean < 7 and EX.fireEscape and S >= 3 and decor("fire", EX.fireEscape) and P.faces[1] then
		local best = nil
		for _, f in P.faces[1] do
			if f.role == "side" and f.s1 - f.s0 >= 15 and (not best or f.s1 - f.s0 > best.s1 - best.s0) then best = f end
		end
		if best then
			local f = best
			local x, z = at(f, f.s0 + 7.5)
			local yU = 2 * ST + 1.36
			put(FAM.escLow, x + f.nx * 3.43, yU - 5.65, z + f.nz * 3.43, f.yaw, { band = "addon" })
			for l = 2, S - 1 do
				local onIt = false
				for _, ff in P.faces[l] or {} do
					if ff.a0 == f.a0 and ff.b0 == f.b0 and ff.nx == f.nx and ff.nz == f.nz then onIt = true end
				end
				if onIt or l == 2 then put(FAM.escUp, x + f.nx * 2.78, l * ST + 1.36, z + f.nz * 2.78, f.yaw, { band = "addon" }) end
			end
		end
	end
	-- a porch at the front door (the towns): a deck, a step, two posts, its roof
	if lean < 17 and EX.porch and decor("porch", EX.porch) then
		local wood = { mat = "WoodPlanks", col = EX.wood or { 244, 244, 240 } }
		for _, ds in doorSlots do
			if ds.kind == "door" and ds.face.role == "front" then
				local f = ds.face
				local c = ds.s + 7.5
				faceBox(f, "PorchDeck", 6, 0.8, 13, c, 3, 0.4, { mat = "WoodPlanks", col = { 150, 120, 90 } }, { role = "decor" })
				faceBox(f, "PorchStep", 2, 0.4, 7, c, 7, 0.2, { mat = "WoodPlanks", col = { 150, 120, 90 } }, { role = "decor" })
				for _, sd in { -1, 1 } do
					faceBox(f, "PorchPost", 0.7, 10, 0.7, c + sd * 5.8, 5.6, 5.8, wood, { role = "decor" })
				end
				faceBox(f, "PorchRoof", 6.8, 0.6, 14, c, 3.2, 11.1, look3(RF.cover), { role = "decor" })
			end
		end
	end
	-- the corner column of a notch's arcade
	for _, b in boxes do
		if b.role == "over" then
			local xc = if b.i0 == 1 then X(0) + 0.9 else X(nx) - 0.9
			piece("Part", "Column", { 1.8, ST, 1.8 }, { xc, ST / 2, Z(0) + 0.9 }, yawBasis(0), { mat = gWall.mat, col = gWall.col }, { role = "column", collide = true, shadow = true })
		end
	end
	-- features: a clock in the front gable (or high on the front), a hanging sign (Highstep's town hall and inn)
	for _, ft in spec.features or {} do
		if ft == "clock" and mainFront then
			-- (in the gable when the gable faces the street; else high on the top storey's wall, between its windows' tops and
			-- the eave)
			local y = if gableFront then roofBase + 4.5 else S * ST - 3.2
			local cs = if gableFront then 7 else 5
			local x, z = at(mainFront, mainFront.L / 2)
			piece("Part", "Clock", { 0.4, cs, cs }, { x + mainFront.nx * 0.9, y, z + mainFront.nz * 0.9 }, yawBasis(mainFront.yaw), { mat = "SmoothPlastic", col = { 238, 230, 210 } },
				{ role = "decor", shape = "Cylinder" })
		elseif ft == "sign" and mainFront then
			faceBox(mainFront, "SignArm", 4, 0.3, 0.3, 4, 2, ST + 1.6, { mat = "Metal", col = { 50, 50, 54 } }, { role = "decor" })
			faceBox(mainFront, "SignHang", 3.4, 3.6, 0.3, 4, 3.2, ST - 0.6, { mat = "WoodPlanks", col = { 150, 40, 36 } }, { role = "decor" })
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- the plan's numbers
	------------------------------------------------------------------------------------------------------------------------
	local n = 0
	for _, e in P.mods do n += MODULES[e.m].parts end
	n += #P.pieces
	P.parts = n
	P.capCount = capCount
	P.height = extentTop
	P.door = if #doorSlots > 0 then Kit.DOOR else 0
	local over = 2.2
	if pitched then over = math.max(over, (RF.eave or 0) + 0.5, (RF.verge or 0) + 0.5) end
	P.size = { W + 2 * over, extentTop + Kit.FOOT, D + 2 * over }
	return P
end

function Kit.plan(spec0: any): any
	local spec = Kit.normalise(spec0)
	local LK = LOOKS[spec.look]
	local id = identity(spec, LK)
	local cap = Kit.cap(spec)
	local P = compose(spec, id, 0)
	if P.parts > cap then
		-- the first step of the ladder within the cap (each step keeps the ones before: the parts never grow along it, so a
		-- search by halves); the leanest one if even that is over
		local hiP = compose(spec, id, #Kit.LEAN)
		if hiP.parts > cap then
			P = hiP
		else
			local lo, hi, best = 1, #Kit.LEAN, hiP
			while lo < hi do
				local mid = (lo + hi) // 2
				local Pm = compose(spec, id, mid)
				if Pm.parts <= cap then
					best, hi = Pm, mid
				else
					lo = mid + 1
				end
			end
			P = if best.lean == lo then best else compose(spec, id, lo)
			if P.parts > cap then P = best end
		end
	end
	P.cap = cap
	P.overCap = P.parts > cap
	return P
end

function Kit.estimate(spec: any): number
	if game and Kit.ready == nil then pcall(Kit.prepare) end
	return Kit.plan(spec).parts
end

-- a plan's true extent at scale 1 in the building's own frame (x across, z toward the back, the front at -d/2): every
-- module's box (resized ones as laid) and every piece's: { x0, x1, z0, z1, y0, y1 }: what the building covers with its
-- eaves, verges, cornices, balconies, awnings and add-ons (the caller multiplies by the scale)
function Kit.extent(P: any): { number }
	local x0, x1, z0, z1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, e in P.mods do
		local M = MODULES[e.m]
		local b = M.box
		local kz = if e.len then e.len / M.w else 1
		local ky = if e.hgt then e.hgt / M.h else 1
		local r = math.rad(e.yaw)
		local c, s = math.cos(r), math.sin(r)
		for _, lx in { b[1], b[4] } do
			for _, lz in { b[3] * kz, b[6] * kz } do
				local wx = e.x + c * lx + s * lz
				local wz = e.z - s * lx + c * lz
				x0, x1, z0, z1 = math.min(x0, wx), math.max(x1, wx), math.min(z0, wz), math.max(z1, wz)
			end
		end
		y0, y1 = math.min(y0, e.y + b[2] * ky), math.max(y1, e.y + b[5] * ky)
	end
	for _, p in P.pieces do
		local B = p.basis
		local hx, hy, hz = p.size[1] / 2, p.size[2] / 2, p.size[3] / 2
		local ex = math.abs(B[1][1]) * hx + math.abs(B[2][1]) * hy + math.abs(B[3][1]) * hz
		local ey = math.abs(B[1][2]) * hx + math.abs(B[2][2]) * hy + math.abs(B[3][2]) * hz
		local ez = math.abs(B[1][3]) * hx + math.abs(B[2][3]) * hy + math.abs(B[3][3]) * hz
		x0, x1 = math.min(x0, p.pos[1] - ex), math.max(x1, p.pos[1] + ex)
		y0, y1 = math.min(y0, p.pos[2] - ey), math.max(y1, p.pos[2] + ey)
		z0, z1 = math.min(z0, p.pos[3] - ez), math.max(z1, p.pos[3] + ez)
	end
	return { x0, x1, z0, z1, y0, y1 }
end

----------------------------------------------------------------------------------------------------------------------------
-- STUDIO: the kit's modules cloned from the place (cached), pivoted by their reference parts, made inert
----------------------------------------------------------------------------------------------------------------------------
local TEMPLATES = {}
local function prefabRoot(): Instance
	local SS = game:GetService("ServerStorage")
	local mp = SS:FindFirstChild("MapProps")
	local b = mp and mp:FindFirstChild("Buildings")
	local p = b and b:FindFirstChild("Prefab")
	assert(p, "ServerStorage.MapProps.Buildings.Prefab is missing: the city kit clones its modules from there")
	return p
end
local KILL = { "LuaSourceContainer", "Light", "Sound", "ParticleEmitter", "Beam", "Trail", "ProximityPrompt", "ClickDetector", "Fire", "Smoke", "Sparkles", "Highlight" }
local function template(name: string): Model
	local t = TEMPLATES[name]
	if t then return t end
	local spec = assert(MODULES[name], "the city kit has no module " .. tostring(name))
	local root = prefabRoot()
	local design, folder = string.match(spec.from, "^([^%.]+)%.(.+)$")
	local d = design and root:FindFirstChild(design)
	local f = d and folder and d:FindFirstChild(folder)
	-- (2026-11-23, the coordinator: several pieces of one name stand in a folder and not every one holds the reference
	-- part (three WindowPlanter_IvyB in F.Set_Dressing, one without Ivy_E): the first by name failed 12 buildings of the
	-- scale fix. So: a piece of that name that HOLDS the reference part, in the named folder first, then anywhere.)
	local function holdsRef(x: Instance): boolean
		if not (x.Name == name and (x:IsA("Model") or x:IsA("BasePart"))) then return false end
		if x.Name == spec.ref[1] and x:IsA("BasePart") then return true end
		for _, d in x:GetDescendants() do
			if d.Name == spec.ref[1] and d:IsA("BasePart") then return true end
		end
		return false
	end
	local src: Instance? = nil
	for _, x in (if f then f:GetChildren() else {}) do
		if holdsRef(x) then
			src = x
			break
		end
	end
	if not src then
		for _, x in root:GetDescendants() do
			if holdsRef(x) then
				src = x
				break
			end
		end
	end
	if not src then
		-- (as before: any piece of the name, so the assert below names what is missing)
		src = f and f:FindFirstChild(name)
		if not src then
			for _, x in root:GetDescendants() do
				if x.Name == name and (x:IsA("Model") or x:IsA("BasePart")) then
					src = x
					break
				end
			end
		end
	end
	assert(src, "the kit's module " .. name .. " is not under Prefab (looked in " .. spec.from .. " and everywhere)")
	local c = src:Clone()
	local m: Model
	if c:IsA("BasePart") then
		m = Instance.new("Model")
		m.Name = name
		c.Parent = m
		m.WorldPivot = c.CFrame
	else
		m = c :: Model
	end
	for _, x in m:GetDescendants() do
		for _, cls in KILL do
			if x:IsA(cls) then
				x:Destroy()
				break
			end
		end
	end
	-- (2026-11-23, the coordinator: the PART of that name: WindowPlanter_IvyB holds a Model "Ivy_E" with the MeshPart
	-- "Ivy_E" inside it, and FindFirstChild gave the Model: 12 buildings of the scale fix failed on it.)
	local ref: Instance? = nil
	for _, d in m:GetDescendants() do
		if d.Name == spec.ref[1] and d:IsA("BasePart") then
			ref = d
			break
		end
	end
	assert(ref and ref:IsA("BasePart"), "module " .. name .. ": its reference part " .. spec.ref[1] .. " is missing")
	-- (no primary part: the pivot is the model's own, so resizing a part never moves it)
	if m.PrimaryPart then m.PrimaryPart = nil end
	local want = CFrame.new(spec.ref[2], spec.ref[3], spec.ref[4]) * CFrame.Angles(0, math.rad(spec.ref[5]), 0)
	m.WorldPivot = (ref :: BasePart).CFrame * want:Inverse()
	m:PivotTo(CFrame.new())
	local walls = {}
	for _, n in spec.walls do walls[n] = true end
	local n = 0
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			n += 1
			x.Anchored = true
			x.CanCollide = false
			x.CanQuery = false
			x.CanTouch = false
			x.CastShadow = walls[x.Name] == true
		end
	end
	if n ~= spec.parts then
		table.insert(NOTES, ("module %s: %d parts in the place, %d in the dump (the estimate uses the place's)"):format(name, n, spec.parts))
		spec.parts = n
	end
	TEMPLATES[name] = m
	return m
end
-- every module once (the estimate is exact from then on)
function Kit.prepare(): boolean
	for name in MODULES do template(name) end
	Kit.ready = true
	return true
end

local MATCACHE = {}
local function matOf(name: string): Enum.Material
	local m = MATCACHE[name]
	if m then return m end
	local ok, res = pcall(function() return (Enum.Material :: any)[name] end)
	m = if ok and res then res else Enum.Material.SmoothPlastic
	if not ok then table.insert(NOTES, "material " .. tostring(name) .. " not in this engine: SmoothPlastic") end
	MATCACHE[name] = m
	return m
end
local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end
local SMOOTH = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

-- one module placement into the model: clone, resize along its run (len) / up (hgt), turn and place, the look's colours
local function layModule(model: Model, e: any, P: any)
	local spec = MODULES[e.m]
	local c = template(e.m):Clone()
	if e.len or e.hgt then
		local kz = if e.len then e.len / spec.w else 1
		local ky = if e.hgt then e.hgt / spec.h else 1
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") then
				local lc = p.CFrame
				local pos = lc.Position
				local sz = p.Size
				p.Size = Vector3.new(sz.X, sz.Y * ky, sz.Z * kz)
				p.CFrame = CFrame.new(pos.X, pos.Y * ky, pos.Z * kz) * (lc - pos)
			end
		end
	end
	c:PivotTo(CFrame.new(e.x, e.y, e.z) * CFrame.Angles(0, math.rad(e.yaw), 0))
	-- the look: walls of the ground band / the upper band, accents, the awning's cloth
	local LK = LOOKS[P.spec.look]
	local wallLook = if e.band == "g" then P.gWall elseif e.band == "u" then P.uWall else nil
	local texMode = if e.band == "g" then LK.ground.texture elseif e.band == "u" then LK.upper.texture else "keep"
	local walls, acc, fab = {}, {}, {}
	for _, n in spec.walls do walls[n] = true end
	for _, n in spec.accent do acc[n] = true end
	for _, n in spec.fabric do fab[n] = true end
	for _, p in c:GetDescendants() do
		if p:IsA("BasePart") then
			if walls[p.Name] and wallLook then
				p.Material = matOf(wallLook.mat)
				p.Color = rgb(wallLook.col)
				for _, t in p:GetChildren() do
					if t:IsA("Texture") or t:IsA("Decal") then
						if texMode == "off" then
							t:Destroy()
						elseif texMode == "tint" then
							(t :: any).Color3 = rgb(wallLook.col)
						end
					end
				end
			elseif walls[p.Name] and e.band == "accent" then
				p.Color = rgb(P.accent.col)
			elseif acc[p.Name] then
				p.Material = matOf(P.accent.mat)
				p.Color = rgb(P.accent.col)
			elseif fab[p.Name] and e.fabric then
				p.Color = rgb(e.fabric)
			end
		end
	end
	for _, p in c:GetChildren() do p.Parent = model end
	c:Destroy()
end

local function layPiece(model: Model, e: any)
	local p = Instance.new(e.cls)
	for _, s in SMOOTH do (p :: any)[s] = Enum.SurfaceType.Smooth end
	if e.shape == "Cylinder" and p:IsA("Part") then p.Shape = Enum.PartType.Cylinder end
	p.Name = e.name
	p.Size = Vector3.new(e.size[1], e.size[2], e.size[3])
	local b = e.basis
	p.CFrame = CFrame.fromMatrix(Vector3.new(e.pos[1], e.pos[2], e.pos[3]), Vector3.new(b[1][1], b[1][2], b[1][3]), Vector3.new(b[2][1], b[2][2], b[2][3]),
		Vector3.new(b[3][1], b[3][2], b[3][3]))
	p.Material = matOf(e.mat)
	p.Color = rgb(e.col)
	p.Anchored = true
	p.CanCollide = e.collide == true
	p.CanQuery = e.collide == true
	p.CanTouch = false
	p.CastShadow = e.shadow == true
	if e.tr then p.Transparency = e.tr end
	p.Parent = model
end

function Kit.build(spec: any): (Model, any)
	local P = Kit.plan(spec)
	local s = P.spec
	local model = Instance.new("Model")
	model.Name = s.name
	for _, e in P.mods do layModule(model, e, P) end
	for _, e in P.pieces do layPiece(model, e) end
	model.WorldPivot = CFrame.new()
	local parts = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then parts += 1 end
	end
	model:SetAttribute("CityKit", s.look)
	model:SetAttribute("KitSeed", s.seed)
	model:SetAttribute("KitSize", Vector3.new(s.w, s.storeys, s.d))
	model:SetAttribute("KitPlan", P.planKind)
	model:SetAttribute("KitRoof", P.roofKind)
	model:SetAttribute("KitStyle", P.style)
	model:SetAttribute("DoorHeight", P.door * s.scale)
	model:SetAttribute("Parts", parts)
	if math.abs(s.scale - 1) > 1e-6 then model:ScaleTo(s.scale) end
	local info = { parts = parts, lights = 0, size = Vector3.new(P.size[1], P.size[2], P.size[3]) * s.scale, door = P.door * s.scale, plan = P.planKind,
		roof = P.roofKind, storeys = s.storeys, style = P.style, look = s.look, shop = P.shop, estimate = P.parts }
	if parts ~= P.parts then table.insert(NOTES, ("%s: built %d parts, planned %d"):format(s.name, parts, P.parts)) end
	return model, info
end

----------------------------------------------------------------------------------------------------------------------------
-- THE SAMPLE STREET (mode "sample" / "unsample"): for each look a row of buildings, fronts on one line, with today's
-- 10-part chalet, the kit's own Prefab M, a car-sized and a player-sized box at the row's start
----------------------------------------------------------------------------------------------------------------------------
Kit.SAMPLES = {
	alpine = {
		{ w = 30, d = 37.5, storeys = 2, plan = "box", roof = "gable", seed = 101 },
		{ w = 37.5, d = 45, storeys = 3, plan = "box", roof = "gable", seed = 102 },
		{ w = 22.5, d = 30, storeys = 2, plan = "box", roof = "gable", seed = 103, style = "A" },
		{ w = 45, d = 45, storeys = 3, plan = "L", roof = "gable", seed = 104 },
		{ w = 45, d = 37.5, storeys = 2, plan = "bay", roof = "gable", seed = 105, shop = true },
		{ w = 30, d = 30, storeys = 2, plan = "box", roof = "hip", seed = 106 },
	},
	casino = {
		{ w = 30, d = 30, storeys = 2, plan = "box", seed = 201 },
		{ w = 45, d = 45, storeys = 3, plan = "setback", seed = 202 },
		{ w = 45, d = 37.5, storeys = 4, plan = "notch", seed = 203 },
		{ w = 22.5, d = 30, storeys = 1, plan = "box", seed = 204 },
		{ w = 45, d = 52.5, storeys = 2, plan = "L", seed = 205 },
	},
	coast = {
		{ w = 30, d = 37.5, storeys = 2, plan = "box", roof = "hip", seed = 301 },
		{ w = 37.5, d = 37.5, storeys = 3, plan = "setback", roof = "terrace", seed = 302 },
		{ w = 22.5, d = 30, storeys = 2, plan = "box", roof = "gable", seed = 303 },
		{ w = 45, d = 45, storeys = 2, plan = "L", roof = "terrace", seed = 304 },
		{ w = 45, d = 37.5, storeys = 3, plan = "bay", roof = "hip", seed = 305 },
	},
	harbor = {
		{ w = 30, d = 45, storeys = 4, plan = "box", seed = 401 },
		{ w = 37.5, d = 37.5, storeys = 3, plan = "L", seed = 402 },
		{ w = 45, d = 60, storeys = 5, plan = "setback", seed = 403 },
		{ w = 22.5, d = 37.5, storeys = 3, plan = "box", seed = 404 },
		{ w = 37.5, d = 30, storeys = 2, plan = "notch", seed = 405 },
	},
	town = {
		{ w = 30, d = 37.5, storeys = 2, plan = "box", roof = "gable", seed = 501 },
		{ w = 37.5, d = 30, storeys = 1, plan = "box", roof = "hip", garage = true, seed = 502 },
		{ w = 22.5, d = 30, storeys = 2, plan = "box", roof = "gable", seed = 503 },
		{ w = 45, d = 37.5, storeys = 2, plan = "L", roof = "gable", seed = 504 },
		{ w = 30, d = 45, storeys = 2, plan = "box", roof = "shed", garage = true, seed = 505 },
	},
	sky = {
		{ w = 30, d = 30, storeys = 3, plan = "box", seed = 601 },
		{ w = 45, d = 45, storeys = 4, plan = "setback", seed = 602 },
		{ w = 22.5, d = 37.5, storeys = 2, plan = "box", seed = 603 },
		{ w = 45, d = 37.5, storeys = 3, plan = "notch", seed = 604 },
	},
	-- six of Highstep's own kit buildings exactly as 72_district_E.lua's "rebuild" plans them (tools/h1_rebuild.luau, the
	-- plan of 2026-11-23: their size, scale, seed and part cap): one lot, two lots, three lots, the town hall; the alpine
	-- look as the district's part budget leaves it (lean steps 14 .. 17)
	highstep = {
		{ look = "alpine", name = "H332", w = 22.5, d = 37.5, storeys = 2, seed = 3495969637, maxParts = 34, scale = 1, doors = 1 },
		{ look = "alpine", name = "H004", w = 37.5, d = 37.5, storeys = 2, seed = 3492306241, maxParts = 39, scale = 0.9, doors = 1 },
		{ look = "alpine", name = "H120_119", w = 75, d = 37.5, storeys = 2, seed = 2775234222, maxParts = 52, scale = 0.95, doors = 2 },
		{ look = "alpine", name = "H131_132", w = 90, d = 37.5, storeys = 2, seed = 103413643, maxParts = 57, scale = 1, doors = 2 },
		{ look = "alpine", name = "H135_136_137", w = 112.5, d = 30, storeys = 2, seed = 1570945377, maxParts = 63, scale = 1.05, doors = 3 },
		{ look = "alpine", name = "H001", w = 52.5, d = 37.5, storeys = 3, seed = 3492302974, maxParts = 54, scale = 1, doors = 1, features = { "clock" }, ridge = "depth" },
	},
	-- (contract Z5, 2026-11-24) seven of DOUBLE HELIX's own kit buildings exactly as 72_district_H.lua builds them (their size,
	-- seed and part cap from layouts/main_z5.lua's W.Z5.buildings: a court's head and two wings, the rows' four sizes):
	-- C.run("78_citykit.lua", "sample", { look = "halo" }) stands this row alone
	halo = {
		{ look = "halo", name = "H01", w = 60, d = 37.5, storeys = 5, seed = 13020, maxParts = 230, scale = 1 },
		{ look = "halo", name = "H02", w = 52.5, d = 37.5, storeys = 4, seed = 20939, maxParts = 187, scale = 1 },
		{ look = "halo", name = "H03", w = 52.5, d = 37.5, storeys = 3, seed = 28858, maxParts = 158, scale = 1 },
		{ look = "halo", name = "H53", w = 45, d = 45, storeys = 5, seed = 424808, maxParts = 216, scale = 1 },
		{ look = "halo", name = "H54", w = 45, d = 37.5, storeys = 4, seed = 432727, maxParts = 174, scale = 1 },
		{ look = "halo", name = "H55", w = 37.5, d = 37.5, storeys = 3, seed = 440646, maxParts = 139, scale = 1 },
		{ look = "halo", name = "H59", w = 30, d = 37.5, storeys = 3, seed = 472322, maxParts = 128, scale = 1 },
	},
}
Kit.SAMPLE_ORDER = { "alpine", "highstep", "casino", "coast", "harbor", "town", "sky" }
Kit.SAMPLE_GAP = 8 -- between neighbours in a row
Kit.ROW_PITCH = 170 -- between two rows' front lines

-- the sample street's layout (pure): per row its front line, every building's centre x and its spec. A row runs toward
-- -X from its start, so seen from its street (looking toward +Z, +X on the left) the scale set stands at the left
function Kit.sampleLayout(at: { number }, order: { string }?): any
	local ORDER = order or Kit.SAMPLE_ORDER -- (contract Z5: the sample mode's opt.look stands one row alone)
	local rows = {}
	local zFirst = at[3] - (#ORDER - 1) * Kit.ROW_PITCH / 2
	local longest = 0
	for _, look in ORDER do
		local len = 34 + 34 + 7 + 2 + 3 * Kit.SAMPLE_GAP + 10
		for _, sp in Kit.SAMPLES[look] do len += sp.w * (sp.scale or 1) + 5 + Kit.SAMPLE_GAP end
		longest = math.max(longest, len)
	end
	local x0 = at[1] + longest / 2
	local minX = x0
	for r, look in ORDER do
		local zf = zFirst + (r - 1) * Kit.ROW_PITCH
		local items = {}
		-- the scale set: the chalet (about 30 wide), the Prefab M (33), the car (7), the player (2)
		local x = x0
		table.insert(items, { kind = "chalet", cx = x - 17, w = 34 })
		x -= 34 + Kit.SAMPLE_GAP
		table.insert(items, { kind = "prefabM", cx = x - 17, w = 34 })
		x -= 34 + Kit.SAMPLE_GAP
		table.insert(items, { kind = "car", cx = x - 3.5, w = 7 })
		x -= 7 + 4
		table.insert(items, { kind = "player", cx = x - 1, w = 2 })
		x -= 2 + Kit.SAMPLE_GAP + 6
		for j, sp in Kit.SAMPLES[look] do
			local spec = table.clone(sp)
			spec.look = sp.look or look
			spec.name = ("Sample_%s_%d"):format(look, j)
			local wide = spec.w * (spec.scale or 1) + 5
			table.insert(items, { kind = "kit", cx = x - wide / 2, w = wide, spec = spec })
			x -= wide + Kit.SAMPLE_GAP
		end
		minX = math.min(minX, x)
		table.insert(rows, { look = look, zFront = zf, x0 = x, x1 = x0, items = items })
	end
	return { rows = rows, x0 = minX - 40, x1 = x0 + 40, z0 = zFirst - 70, z1 = zFirst + (#ORDER - 1) * Kit.ROW_PITCH + 90, y = at[2] }
end

local function sample(o: any): (string, { any })
	o = o or {}
	local atV = o.at or Vector3.new(0, 700, -9000)
	assert(o.look == nil or Kit.SAMPLES[o.look], "78_citykit.lua sample: no sample row for the look " .. tostring(o.look))
	local SL = Kit.sampleLayout({ atV.X, atV.Y, atV.Z }, if o.look then { o.look } else nil)
	local old = workspace:FindFirstChild("MXSamples")
	if old then old:Destroy() end
	local root = Instance.new("Folder")
	root.Name = "MXSamples"
	local out, shots = {}, {}
	local function part(props: any): BasePart
		local p = Instance.new("Part")
		for _, s in SMOOTH do (p :: any)[s] = Enum.SurfaceType.Smooth end
		p.Anchored = true
		p.CanTouch = false
		for k, v in props do (p :: any)[k] = v end
		return p
	end
	local y = SL.y
	-- the pad and the kerb lines
	part({ Name = "Pad", Size = Vector3.new(SL.x1 - SL.x0, 2, SL.z1 - SL.z0), CFrame = CFrame.new((SL.x0 + SL.x1) / 2, y - 1, (SL.z0 + SL.z1) / 2),
		Material = Enum.Material.Concrete, Color = Color3.fromRGB(150, 150, 154), CastShadow = false, Parent = root })
	-- the chalet to compare: one of today's (Highstep's, or the one the rebuild kept)
	local chalet: Model? = nil
	local function isChalet(m: Instance): boolean
		return m:IsA("Model") and string.match(m.Name, "^H%d+$") ~= nil and m:GetAttribute("Catalogue") == nil and m:GetAttribute("CityKit") == nil
			and m:FindFirstChild("WallTimber") ~= nil
	end
	for _, root2 in { workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("MXBuildings") and workspace.Map.MXBuildings:FindFirstChild("DistrictE"),
		game:GetService("ServerStorage"):FindFirstChild("MXRemoved") and game:GetService("ServerStorage").MXRemoved:FindFirstChild("DistrictE") } do
		if root2 and not chalet then
			for _, m in root2:GetDescendants() do
				if isChalet(m) then
					chalet = m :: Model
					break
				end
			end
		end
	end
	local prefabM = prefabRoot():FindFirstChild("M")
	local count, partsAll = 0, 0
	for _, row in SL.rows do
		local rf = Instance.new("Folder")
		rf.Name = row.look
		rf.Parent = root
		local zf = row.zFront
		part({ Name = "KerbLine", Size = Vector3.new(row.x1 - row.x0 + 20, 0.06, 0.6), CFrame = CFrame.new((row.x0 + row.x1) / 2, y + 0.03, zf - 9),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(240, 240, 236), CastShadow = false, Parent = rf })
		local rowLine = {}
		for _, it in row.items do
			if it.kind == "chalet" and chalet then
				local c = (chalet :: Model):Clone()
				-- its front (C2Rect: cx, cz, ux, uz, hw, hd; the front = (uz, -ux)) turned to -Z, its foot on the pad
				local rect = string.split(tostring(c:GetAttribute("C2Rect") or ""), ",")
				local cx, cz, ux, uz, hd = tonumber(rect[1]), tonumber(rect[2]), tonumber(rect[3]), tonumber(rect[4]), tonumber(rect[6])
				local cf, size = c:GetBoundingBox()
				local foot = cf.Position.Y - size.Y / 2
				if cx and cz and ux and uz then
					local fr = Vector3.new(uz, 0, -ux)
					local from = CFrame.lookAt(Vector3.new(cx, foot, cz), Vector3.new(cx, foot, cz) + fr)
					local to = CFrame.new(it.cx, y, zf + (hd or 15))
					c:PivotTo(to * from:Inverse() * c:GetPivot())
				else
					c:PivotTo(CFrame.new(it.cx, y + size.Y / 2, zf + size.Z / 2) * (cf - cf.Position):Inverse() * (c:GetPivot() - cf.Position))
				end
				c.Name = "TodaysChalet"
				c.Parent = rf
				table.insert(rowLine, "today's chalet " .. (chalet :: Model).Name)
			elseif it.kind == "prefabM" and prefabM then
				local c = prefabM:Clone()
				for _, d in c:GetDescendants() do
					if d:IsA("Light") or d:IsA("LuaSourceContainer") then d:Destroy() end
				end
				-- turned a quarter so its door side (the design's +X) faces the street, then its box's foot onto the pad
				local pv = c:GetPivot()
				c:PivotTo(CFrame.new(pv.Position) * CFrame.Angles(0, math.rad(90), 0) * (pv - pv.Position))
				local cf, size = c:GetBoundingBox()
				local ext = (cf - cf.Position):VectorToWorldSpace(size)
				c:PivotTo(c:GetPivot() + (Vector3.new(it.cx, y + math.abs(ext.Y) / 2, zf + math.abs(ext.Z) / 2) - cf.Position))
				c.Name = "PrefabM"
				c.Parent = rf
			elseif it.kind == "car" then
				part({ Name = "CarBox", Size = Vector3.new(7, 4, 14.6), CFrame = CFrame.new(it.cx, y + 2, zf - 3 + 7.3), Material = Enum.Material.SmoothPlastic,
					Color = Color3.fromRGB(200, 40, 40), CastShadow = true, Parent = rf })
			elseif it.kind == "player" then
				part({ Name = "PlayerBox", Size = Vector3.new(2, 5.4, 1), CFrame = CFrame.new(it.cx, y + 2.7, zf + 0.5), Material = Enum.Material.SmoothPlastic,
					Color = Color3.fromRGB(240, 200, 40), CastShadow = true, Parent = rf })
			elseif it.kind == "kit" then
				local ok, m, info = pcall(Kit.build, it.spec)
				if ok then
					m:PivotTo(CFrame.new(it.cx, y, zf + it.spec.d * (it.spec.scale or 1) / 2))
					m.Parent = rf
					count += 1
					partsAll += info.parts
					table.insert(rowLine, ("%s %gx%g %d st %s %s %s %d parts"):format(m.Name, it.spec.w, it.spec.d, info.storeys, info.plan, info.roof, info.style, info.parts))
				else
					table.insert(rowLine, "FAILED " .. it.spec.name .. ": " .. tostring(m))
				end
			end
		end
		table.insert(out, ("%s: %s"):format(row.look, table.concat(rowLine, "; ")))
		-- the shots: a street-level three-quarter view and one from above
		local mid = (row.x0 + row.x1) / 2
		local len = row.x1 - row.x0
		table.insert(shots, { name = row.look .. " street", eye = Vector3.new(row.x1 - len * 0.12, y + 9, zf - 72), at = Vector3.new(row.x1 - len * 0.45, y + 16, zf + 25) })
		table.insert(shots, { name = row.look .. " above", eye = Vector3.new(mid, y + 150, zf - 150), at = Vector3.new(mid, y, zf + 25) })
	end
	table.insert(shots, { name = "whole sheet", eye = Vector3.new((SL.x0 + SL.x1) / 2, y + 650, SL.z0 - 420), at = Vector3.new((SL.x0 + SL.x1) / 2, y, (SL.z0 + SL.z1) / 2) })
	root.Parent = workspace
	table.insert(out, 1, ("SAMPLE SHEET (78_citykit.lua): workspace.MXSamples, %d kit buildings, %d parts in them; pad %.0f x %.0f at y %.0f; today's chalet: %s; Prefab M: %s")
		:format(count, partsAll, SL.x1 - SL.x0, SL.z1 - SL.z0, y, if chalet then (chalet :: Model).Name else "NONE FOUND", if prefabM then "yes" else "missing"))
	for _, nte in NOTES do table.insert(out, "note: " .. nte) end
	return table.concat(out, "\n"), shots
end

----------------------------------------------------------------------------------------------------------------------------
-- MODES
----------------------------------------------------------------------------------------------------------------------------
if mode == nil or mode == "lib" then
	return Kit
end
assert(C, "78_citykit.lua runs through map-expansion/common.lua (C.run), or offline in mode \"lib\"")
if mode == "sample" then
	return sample(opt)
elseif mode == "unsample" then
	local f = workspace:FindFirstChild("MXSamples")
	if f then
		f:Destroy()
		return "workspace.MXSamples removed"
	end
	return "no workspace.MXSamples"
end
error("78_citykit.lua: mode lib | sample | unsample")
