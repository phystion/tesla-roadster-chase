-- rows.lua (contract S4b, HALO ROBBERY 2026-11-25): the argument table for build/tools/push_files.lua. ONE push of the six
-- scripts (the BankHeist rows name the item kind the controller draws, the clerk look BankClerk holds, the shops StoreShops
-- holds and the badge MinimapPOI reads: they go together). No new script: every row is an existing one.
--   file = the STAGED file (path from the project root)
--   pre  = today's src\ copy in this stage's pre\src\ (Studio must equal it, or already equal the staged file)
-- Not pushed and not changed (each reads BankHeist.Places by itself): Services/BankHeistService, Services/StoreGuardService,
-- Controllers/StoreGuardController, Controllers/BankClerkController, Shared/Missions/Config (its ROBBERY PLACES loop makes
-- bankjob_halo, bankjob_halo1, bankjob_halo2 by itself), Shared/StoreGuard.
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- After it: copy the six staged files over src\ (byte for byte), python -I build\tools\pack.py; and the stored copy
-- ServerStorage.MT2Assets.MapOriginals.MinimapPOI (a StringValue: .Value) gets stored_edits.json's one edit (old -> new,
-- the old text found exactly once), with a waypoint.
-- Undo: the same push with file and pre swapped (pre\src\ back), then pack.py; the stored copy's edit back (new -> old).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_halo_robbery/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_halo_robbery/pre/src/"

return {
	name = "S4b: Halo City's bank and two shops (BankHeist rows + RoomLamps, StoreShops floors, the clerk look, the core, client lamps, the badge)",
	rows = {
		{ path = "ReplicatedStorage.Shared.StoreShops", file = ST .. "Shared/StoreShops.lua", pre = PRE .. "Shared/StoreShops.lua" },
		{ path = "ReplicatedStorage.Shared.BankHeist", file = ST .. "Shared/BankHeist.lua", pre = PRE .. "Shared/BankHeist.lua" },
		{ path = "ReplicatedStorage.Shared.BankClerk", file = ST .. "Shared/BankClerk.lua", pre = PRE .. "Shared/BankClerk.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.BankHeistController", file = ST .. "Client/Controllers/BankHeistController.lua", pre = PRE .. "Client/Controllers/BankHeistController.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.StoreShelfController", file = ST .. "Client/Controllers/StoreShelfController.lua", pre = PRE .. "Client/Controllers/StoreShelfController.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MinimapPOI", file = ST .. "Client/UI/MinimapPOI.lua", pre = PRE .. "Client/UI/MinimapPOI.lua" },
	},
	dry = false,
}
