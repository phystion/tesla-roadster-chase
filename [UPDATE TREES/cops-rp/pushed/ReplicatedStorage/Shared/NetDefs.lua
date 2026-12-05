--!strict
-- NetDefs: the remote manifest. Net builds every remote from this at boot;
-- nothing is hand-placed in the Explorer.
-- ToServer: name -> { rate = max calls per second per player, args = expected typeof() list }
-- Chase state that changes continuously (heat, meters, cash at risk) travels as Player
-- attributes, not remotes; see docs/OPEN_WORLD_DESIGN.md.

return {
	ToServer = {
		Spawn = { rate = 1, args = {} }, -- leave the menu: put my car in the world
		Despawn = { rate = 1, args = {} }, -- back to the menu or garage
		EnterGarage = { rate = 1, args = {} }, -- drove onto an upgrade shop's GarageZone pad (server checks)
		ResetCar = { rate = 0.5, args = {} }, -- flip upright / unstick
		ToRoad = { rate = 0.5, args = {} }, -- TELEPORT TO ROAD: a stuck car onto the nearest road (UI/RoadButton; VehicleService:toRoad checks)
		IntroDone = { rate = 1, args = { "boolean" } }, -- cinematic finished (true) or skipped (false)
		Ability = { rate = 12, args = { "string", "boolean" } }, -- "Boost" | "Fly" held down / let go (server mirrors the meters, sets BoostActive / Flying)
		PoliceMode = { rate = 1, args = { "string" } }, -- the POLICE picker: "None" | "Normal" | "Hard" (ChaseConfig.Difficulty)
		Buy = { rate = 3, args = { "string", "any" } }, -- category, id (nil for upgrades)
		Equip = { rate = 3, args = { "string", "string" } },
		RadioStation = { rate = 4, args = { "number" } },
		RadioSkip = { rate = 2, args = {} },
		RadioSong = { rate = 6, args = { "number" } }, -- -1 / +1: previous / next song on this station
		RadioPower = { rate = 3, args = { "boolean" } }, -- (+ an unchecked true: sent by a controller's radio key)
		SettingSet = { rate = 8, args = { "string", "any" } },
		TutorialStep = { rate = 8, args = { "string" } },
		-- on foot (CharacterService)
		EnterCar = { rate = 4, args = {} }, -- get into my car (server checks range, lock, cuffs)
		ExitCar = { rate = 4, args = {} }, -- get out of the car I sit in (driver or passenger)
		RideCar = { rate = 4, args = { "number" } }, -- ride along in that player's car (owner UserId): its PassengerSeat
		CallCar = { rate = 0.5, args = {} }, -- my car back to the Home lot (not in a chase)
		DespawnCar = { rate = 1, args = {} }, -- put my car away while I stand near it (not in a chase; attribute CarNear)
		-- traffic wrecks (TrafficService): a traffic car I knocked lies here near police, so cops
		-- steer around it and can't pass through it: (car id, knock server time, box CFrame, size)
		Wreck = { rate = 4, args = { "number", "number", "CFrame", "Vector3" } },
		WreckGone = { rate = 8, args = { "number" } }, -- that wreck was cleared
		-- breakable props (PropService): my car snapped this prop; velocity = its fall direction x speed
		BreakProp = { rate = 10, args = { "Instance", "Vector3" } },
		-- car feel (CarFxService): my engine state for other players, sent on change only:
		-- ("Gear", -1..8) | ("Load", 0|1) (("Mode", ...) left with the drive modes, 2026-10-28)
		CarFx = { rate = 14, args = { "string", "number" } },
		-- hit by a car while on foot (RagdollService): ("Car", car model, speed) | ("Traffic", car id, speed)
		PedHit = { rate = 2, args = { "string", "any", "number" } },
		-- my car is ramming this cop (PoliceService flings it): (cop model, my car's velocity)
		RamCop = { rate = 4, args = { "Instance", "Vector3" } },
		-- my car in the air goes through this flying cop (EXTREME's AirPass roll, PoliceController airHit): PoliceService checks the roll and flings it
		AirPassCop = { rate = 2, args = { "Instance" } },
		-- progression (ShopService / ProgressionService; numbers in ProgressConfig)
		BuyCrate = { rate = 2, args = { "string" } }, -- buy a crate with cash and open it now
		OpenCrate = { rate = 2, args = { "string" } }, -- open one crate from my inventory (daily / quest rewards, Robux crates)
		EquipSet = { rate = 1, args = { "string" } }, -- put on every owned item of a game pass (ProgressConfig.Passes key)
		BuyStarterPack = { rate = 1, args = {} }, -- prompt the Starter Pack (server re-checks the offer window)
		AuroraTrial = { rate = 1, args = { "string" } }, -- free Aurora test drive (TrialService): "auto" | "try" | "dev" (Studio only)
		ClaimQuest = { rate = 3, args = { "string" } }, -- "1".."3" = the quest slots, "s<n>" = a starter mission, "career" = the career step, "invite"
		InviteSent = { rate = 1, args = {} }, -- Roblox's invite window closed (the Invite a friend quest)
		Bump = { rate = 6, args = { "number", "number" } }, -- I threw this traffic car (Traffic.Hits.Fly+): car id, server time (quests; TrafficService checks)
		Flip = { rate = 3, args = {} }, -- my car started a flip (quests; TrafficService checks the spin)
		Coin = { rate = 8, args = { "number" } }, -- picked up coin n (CoinConfig; CoinService checks)
		ClaimDaily = { rate = 1, args = {} },
		-- COPS RP (local copy only; Services/CopsService): the role picked after PLAY ("Cop" | "Thief"), the cop-only shop upgrade ("Arrest")
		-- and buying the cop role itself ("Role": the cash once, then the role)
		PickRole = { rate = 1, args = { "string" } },
		CopUpgrade = { rate = 3, args = { "string" } },
	},
	ToClient = {
		"Profile", -- full profile table after load and every change
		"Notify", -- short toast text
		"Event", -- { type = "Busted" | "HeatUp" | "Stunt" | "NearMiss" | "Spiked" | "Wrecked" | "Spawned" | "Garage", ... }
		"TrafficPlan", -- deterministic traffic definition (see Traffic module)
		"PropFall", -- (prop, velocity) a breakable prop snapped: every client animates the same fall
		"PropDenied", -- (prop) the server rejected my BreakProp: stand it back up
		"CrateResult", -- { crate, slot, item, dup, refund } rolled and saved before the reveal plays
		"Reward", -- { kind = "Daily" | "Quest" | "Career" | "Robux", product?, pass?, cash?, crate?, slot?, item? } a claim or purchase went through
		"PedHitFx", -- { victim, car?, traffic?, pos, speed } someone on foot was hit: thud there; the car's driver reacts
		-- COPS RP (CopsService -> cops): { type = "call" | "ping" | "end" | "arrest" | "role", thief?, name?, centre?, radius?, at?, escapeAt?,
		-- quiet?, reason?, cash?, ok?, why? }
		"Cops",
	},
	Functions = {
		GetProfile = { rate = 2, args = {} },
		-- FREE REWARD (ShopService): one CLAIM press -> { state = "join" | "like" | "granted" |
		-- "claimed" | "wait", cash? }
		ClaimFreeReward = { rate = 1, args = {} },
	},
}
