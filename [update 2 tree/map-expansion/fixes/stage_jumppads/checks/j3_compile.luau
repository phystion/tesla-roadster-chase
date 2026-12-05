--!nocheck
-- fixes/stage_jumppads/checks/j3_compile.luau (J3 2026-11-28): every Lua file this job changed or wrote compiles (Lune's
-- Luau compiler), and none holds an emoji or a removed pad's name where a player could read it.
--   lune run j3_compile.luau      (exit 1 on a failure)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local MX = ROOT .. "[update 2 tree/map-expansion/"
local ST = MX .. "fixes/stage_jumppads/"
local FILES = {
	ST .. "src/Shared/Activities.lua",
	ST .. "src/Shared/ActivityRules.lua",
	ST .. "src/Shared/ActivityKinds/Golf.lua",
	ST .. "src/Server/Services/ActivityService.lua",
	ST .. "src/Server/Lib/Activity/Golf.lua",
	ST .. "src/Client/Controllers/ActivityController.lua",
	ST .. "src/Client/UI/ActivityHud.lua",
	ST .. "src/Client/UI/MapIcons.lua",
	ST .. "push_rows.lua",
	MX .. "77_activities.lua",
	MX .. "tools/j3_remove_jump_pads.lua",
}
local NAMES = { "ROAD JUMP", "MESA HOP", "FARM DARTS", "SEA DARTS", "RING TOSS", "SALT HOP", "FROST DARTS", "RIDGE HOP", "DUNE HOP", "LAGOON DARTS" }
local pass, fail = 0, 0
for _, f in FILES do
	if not fs.isFile(f) then
		fail += 1
		print("FAIL missing " .. f)
		continue
	end
	local src = fs.readFile(f)
	local ok, err = pcall(luau.compile, src)
	if ok then
		pass += 1
	else
		fail += 1
		print("FAIL " .. f .. ": " .. tostring(err))
	end
	-- no byte over 127 (no emoji, no stray symbol) in a game script
	local high = string.find(src, "[\128-\255]")
	if high and string.find(f, "/src/", 1, true) then
		fail += 1
		print(("FAIL %s: a non-ASCII byte at %d"):format(f, high))
	else
		pass += 1
	end
	if string.find(f, "/src/", 1, true) then
		for _, n in NAMES do
			if string.find(src, n, 1, true) then
				fail += 1
				print(("FAIL %s still names %s"):format(f, n))
			end
		end
		for _, id in { "PAD_ROADJUMP", "PAD_MESA", "PAD_FARMDARTS", "PAD_SEADARTS", "PAD_RINGTOSS", "PAD_SALTHOP", "PAD_FROSTDARTS", "PAD_RIDGEHOP", "PAD_DUNEHOP", "PAD_LAGOON" } do
			if string.find(src, id, 1, true) then
				fail += 1
				print("FAIL " .. f .. " still holds " .. id)
			end
		end
	end
end
print(("j3_compile: %d passed, %d failed (%d files)"):format(pass, fail, #FILES))
process.exit(if fail > 0 then 1 else 0)
