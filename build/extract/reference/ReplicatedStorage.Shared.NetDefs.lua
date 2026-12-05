--!strict
-- NetDefs: the remote manifest. Net builds every remote from this at boot;
-- nothing is hand-placed in the Explorer.
-- ToServer: name -> { rate = max calls per second per player, args = expected typeof() list }

return {
	ToServer = {
		CarHorn = { rate = 3, args = {} },
		RadioStation = { rate = 4, args = { "number" } },
		RadioSkip = { rate = 2, args = {} },
		RadioRequest = { rate = 2, args = { "number", "number" } },
		SetDestination = { rate = 4, args = { "string" } },
		MakeupSave = { rate = 2, args = { "buffer", "boolean" } },
		MakeupLive = { rate = 2, args = { "buffer" } },
		ShowRate = { rate = 6, args = { "number", "number" } },
		CrewFind = { rate = 2, args = { "boolean" } },
		CrewInvite = { rate = 2, args = { "number" } },
		CrewRespond = { rate = 4, args = { "number", "boolean" } },
		CrewLeave = { rate = 2, args = {} },
		CrewSwap = { rate = 2, args = {} },
		CrewReady = { rate = 3, args = { "boolean" } },
		CrewSetCar = { rate = 3, args = { "string" } },
		TutorialStep = { rate = 8, args = { "string" } },
		TutorialSkip = { rate = 1, args = {} },
		DailyClaim = { rate = 1, args = {} },
		ShopBuy = { rate = 3, args = { "string" } },
		PassClaim = { rate = 3, args = { "number" } },
		SettingSet = { rate = 8, args = { "string", "any" } },
		Emote = { rate = 2, args = { "string" } },
	},
	ToClient = {
		"Notify",
		"CrewUpdate",
		"InviteReceived",
		"LobbyState",
		"MatchEvent",
		"ShowEvent",
		"ProfileUpdate",
		"TutorialEvent",
		"Arrival",
		"LookUpdate",
	},
	Functions = {
		GetProfile = { rate = 2, args = {} },
		GetLobbyPlayers = { rate = 2, args = {} },
		GetLeaderboards = { rate = 1, args = {} },
	},
}
