--!strict
-- RewardCodes: the codes players type in SETTINGS > CODES (CodeService). SERVER ONLY: never move this into
-- ReplicatedStorage (module source there is readable by every player, so the codes would leak before they are
-- posted in the community).
-- One row per code, keyed in CAPITALS (what a player types is put in capitals, spaces removed: CodeConfig.normalize):
--   CODE = { cash = 2500,                          -- cash added exactly (never x the cash passes or a boost)
--            crates = { Street = 3, Pro = 1 },     -- crates into the inventory (ProgressConfig.Crates ids, 1 .. 50 each; the
--                                                  -- first format, crate = "Street" + crates = n, still works)
--            boost = { mult = 2, seconds = 300 },  -- a timed cash boost (CashBoostService: x the cash earned in play, counted in
--                                                  -- play time; with the passes it multiplies)
--            items = { { "Trail", "AdminBlue" } }, -- items owned, not equipped (Config.Cosmetics slot + id)
--            expires = 1793000000,                 -- optional: os.time() (UTC seconds) after which it says EXPIRED
--          }
-- NEVER a Premium crate (user, 2026-11-07: "we should NEVER give premium crates for free"): only a Robux purchase gives one
-- (ProgressConfig.neverFree); CodeService refuses a whole row that names it (INVALID CODE, nothing given).
-- Each player can use each code once (profile.codes).
return {
	-- 2026-11-07, the user's first codes: "IWASHERE * 3 Street Crates * 1 Premium Crate" (then: "instead of premium crate for the code i
	-- meant PRO create"), "ROADSTERADMIN1 * $10,000 cash * 5 Minutes of x2 Cash * Exclusive Admin Blue Trail"
	-- (both removed 2026-11-14, user: "remove the codes add code "ADMIN2" and you get "$15,000 cash * 5 Minutes of x2 Cash"": typed now they
	-- say INVALID CODE; what players already got from them stays theirs)
	--   IWASHERE = { crates = { Street = 3, Pro = 1 } },
	--   ROADSTERADMIN1 = { cash = 10000, boost = { mult = 2, seconds = 300 }, items = { { "Trail", "AdminBlue" } } },
	-- (ADMIN2 removed 2026-11-21, user: "ADMIN2 make that code inactive too": typed now it says INVALID CODE; what players already got
	-- from it stays theirs.)
	--   ADMIN2 = { cash = 15000, boost = { mult = 2, seconds = 300 } },
	-- 2026-11-21, user: "make new code NEWMAP!! which gives 10,000 cash and 30 minutes of x2 cash". The row is NEWMAP: a code is letters,
	-- digits, _ and - only, and the code box (UI/SettingsPanel) drops any other character as it is typed, so "NEWMAP!!" typed there is NEWMAP.
	NEWMAP = { cash = 10000, boost = { mult = 2, seconds = 1800 } },
}
