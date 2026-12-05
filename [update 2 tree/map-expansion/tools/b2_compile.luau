--!nocheck
-- tools/b2_compile.luau (contract B2): every Lua file of the job compiles.   lune run tools/b2_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local W = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local bad = 0
for _, rel in {
	"fixes/stage_bankchase/src/Shared/Missions/ChaseRules.lua",
	"fixes/stage_bankchase/src/Shared/BankHeist.lua",
	"fixes/stage_bankchase/push_rows.lua",
	"tools/b2_bank_chase.luau",
	"tools/b2_host.luau",
} do
	local ok, err = pcall(function()
		luau.compile(fs.readFile(W .. rel))
	end)
	print((if ok then "ok   " else "FAIL ") .. rel .. (if ok then "" else ": " .. tostring(err)))
	if not ok then
		bad += 1
	end
end
print("b2_compile: " .. bad .. " failed")
