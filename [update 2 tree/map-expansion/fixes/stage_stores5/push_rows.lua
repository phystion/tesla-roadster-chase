-- push_rows.lua (STORES 5 2026-11-25, the coordinator, direct): the argument table for build/tools/push_files.lua.
-- The user: "make it so the e bar you fill quickly you have to fill it to pick up gracery item its not that instant":
-- every LATER take of a shop visit is a 0.4 s bar fill (Take.LaterHold), not a press; the server wants the body seen
-- within reach of that item for Take.LaterGapShare (0.5) of it. Two scripts; StoreShops is GENERATED
-- (tools\s1_data\s1_emit.py: LATER_HOLD / LATER_GAP_SHARE). The client reads the hold from StoreShops.holdFor already.
-- UNDO: the same rows with file = the pre copy.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores5/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores5/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "STORES 5: a later Steal is a short bar fill, not instant",
	rows = {
		row("ReplicatedStorage.Shared.StoreShops", "Shared/StoreShops.lua"),
		row("ServerScriptService.Services.BankHeistService", "Server/Services/BankHeistService.lua"),
	},
	dry = false,
}
