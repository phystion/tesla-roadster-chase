		-- crews (CrewService, CrewConfig; ported 2026-11-06 from the cops reward timer local copy): each answers
		-- { ok = true, crew = snapshot? } or { ok = false, why = ... }; CrewTop { ok, rows, mine }
		CrewCreate = { rate = 0.5, args = { "string", "string" } }, -- crew name, tag
		CrewJoin = { rate = 1, args = { "string" } }, -- invite code
		CrewLeave = { rate = 0.5, args = {} },
		CrewInfo = { rate = 2, args = {} }, -- my crew now
		CrewTop = { rate = 1, args = {} }, -- the crews' LEADERBOARD
		-- reward codes (CodeService; SETTINGS > CODES): { ok = true, cash?, crate? } or { ok = false, why = ... }
		RedeemCode = { rate = 1, args = { "string" } },
