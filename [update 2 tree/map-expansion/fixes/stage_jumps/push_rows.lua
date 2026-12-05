-- push_rows.lua (TUBE 2026-11-24, contract F5: reports/F5.md): the argument table for build/tools/push_files.lua.
-- ONE script: AChassis/Arcade gets the opt-in tube guide (three hunks marked TUBE 2026-11-24; a part reaches it only
-- with the attribute StickGuide = "tube", which only 82_jump_fixes.lua / 61_stuntbays.lua set, on the two tunnel bays'
-- panels). Push it BEFORE or AFTER 82 "apply": without the attribute the new code is never reached; without the code the
-- attribute does nothing (the tunnels ride exactly as today).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_jumps\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_jumps/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Then copy the staged file over src\Shared\AChassis\Arcade.lua and run pack.py.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_jumps/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_jumps/pre/src/"

return {
	name = "TUBE: the opt-in corkscrew guide for the stunt bays' wall-ride tunnels (contract F5)",
	rows = {
		{ path = "ReplicatedStorage.Shared.AChassis.Arcade", file = ST .. "Shared/AChassis/Arcade.lua", pre = PRE .. "Shared/AChassis/Arcade.lua" },
	},
	dry = false,
}
