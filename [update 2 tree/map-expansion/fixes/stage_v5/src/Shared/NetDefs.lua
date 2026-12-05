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
		NpcHit = { rate = 6, args = { "string", "number", "number" } }, -- my car hit "ped" | "car" id at server time t (hit-and-run: WantedService checks)
		Flip = { rate = 3, args = {} }, -- my car started a flip (quests; TrafficService checks the spin)
		Coin = { rate = 8, args = { "number" } }, -- picked up coin n (CoinConfig; CoinService checks)
		ClaimDaily = { rate = 1, args = {} },
		-- missions (heist; MissionService): accept the offer a talk just made (mission id; the server re-checks range,
		-- prerequisite, cooldown) / quit the active mission (the HUD's X)
		MissionAccept = { rate = 2, args = { "string" } },
		MissionQuit = { rate = 1, args = {} },
		BankDiamond = { rate = 2, args = {} }, -- I am at the bank's diamond: take it (BankHeistService checks: on foot, beside it, the heist ready)
		-- STORES 2 2026-11-23 (contract S1): I held the prompt of item n of the shop I stand in: take it (BankHeistService
		-- checks everything: on foot, in that shop, within reach of that item and on its open side, long enough, not twice,
		-- not during its wait, another quest, a race, the tutorial, or while the guard carries me). Nothing else is sent for
		-- the shops: the guard travels as attributes on the shop's frame part, what I hold as my own attributes.
		StoreTake = { rate = 4, args = { "number" } },
		AdminAbuse = { rate = 8, args = { "string" } }, -- the admin panel's commands (AdminAbuseService: admins only, the rest logged)
		-- (RING RUN 2026-11-27: + the command "sky" ("play" | "start" | "stop"): the RING RUN row, Lib/AdminSky. EventReady below is
		-- said while the MONEY RUN or the RING RUN is on or coming, and goes to both)
		-- (V5 2026-11-28: + the command "panel" { ax, ay, k, h, order }: UI/AdminAbusePanel's layout, at most once a second, kept in
		-- the admin's profile.adminPanel by AdminAbuseService; it does not use up the commands' CommandGap. Name and rate unchanged)
		AdminCine = { rate = 3, args = { "string", "string" } }, -- my client about its own Admin Abuse film: "freeze" | "skip" | "done", film id
		DropBag = { rate = 10, args = { "number" } }, -- Admin Abuse's MONEY DROP: I ran into bag n (Lib/AdminDrop checks and pays; a MONEY RUN bag too: n from DropConfig.SupplyBase up)
		-- Admin Abuse's MONEY RUN (2026-11-13, Lib/AdminEvent): my client is in the world and free to be chased (true) or not (the menu, the
		-- garage, a film). Said on every change and again every EventConfig.ReadyEvery s while an event is on or coming
		EventReady = { rate = 2, args = { "boolean" } },
		-- races (RaceService; races local copy 2026-11-06, [UPDATE TREES\races\SPEC.md 4.4; numbers in Shared/Race/RaceConfig)
		RaceCreate = { rate = 1, args = { "string" } }, -- host a custom race on this track id (the host again: change the track)
		RaceInvite = { rate = 4, args = { "number" } }, -- invite this UserId to my lobby (0 = everyone free)
		RaceReply = { rate = 2, args = { "string", "boolean" } }, -- lobby id, accept?
		RaceStart = { rate = 1, args = {} }, -- host: start my lobby now
		RaceLeave = { rate = 1, args = {} }, -- leave my lobby / quit my race (DNF, back to the city)
		RaceJoin = { rate = 4, args = { "boolean" } }, -- true = join the next scheduled race (opt-in), false = leave it
		RaceSkip = { rate = 1, args = {} }, -- old clients' SKIP: the same as RaceJoin(false)
		RaceRespawn = { rate = 0.5, args = {} }, -- back to my last checkpoint
		-- SKYDIVE 2026-11-22 (Cloud Nine's skydive, SkydiveService): my dive's client says "open" (the canopy) or "land" (it
		-- touched something: judged at once). The old bail-out is the game's own ExitCar.
		-- SKYDIVE 2 2026-11-23 (contract V2): + "cut" (THE SWITCH pressed again: the canopy cut away, back to free fall) and "buy" (the
		-- launch pad's card: buy the parachute and launch); rate 4 -> 6 (a switch and a landing can fall in one second).
		-- SKYDIVE 3 2026-11-26 (contract V3 4): + "ready" (the intro's film reached THE HOLD), "skip" (SKIP pressed, when the
		-- intro said skip = true), "dive" (the SKY DIVE button). "buy" now starts the intro (cut "bounce" / "jets"). Rate unchanged.
		-- SKYDIVE 4 2026-11-27 (contract V4): "open" from higher than SkydiveConfig.Canopy.OpenMaxY is refused (THE SWITCH is
		-- locked up there). Names and rate unchanged.
		-- RING RUN 2026-11-27 (Admin Abuse's third event): + "again" (DIVE AGAIN: the short "jets" film where I stand; only while
		-- I am in the RING RUN with time left: Lib/AdminSky.againOk). Rate unchanged.
		-- V5 2026-11-28 (GLIDERS): "buy" is IGNORED (the sale is gone: a glider is bought in the shop, the "Buy" remote above);
		-- "open" / "cut" are taken at ANY height (only the 0.35 s debounce). Names and rate unchanged.
		Skydive = { rate = 6, args = { "string" } },
		-- ACTIVITIES 2026-11-23 (contract G2, ActivityService): my client's report on the run I'm in: "stroke" | "out" | "holed"
		-- (car golf: { hole, at = the ball's Vector3, t = server time }), "pins" (car bowling: { roll, down, t }). Checked there.
		ActivityReport = { rate = 8, args = { "string", "table" } },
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
		"Mission", -- (kind, data) missions (heist; MissionService): start / got / ring / complete / fail / quit / state
		"JetsRefill", -- () BOOST and FLY full on this client at once (VehicleService:refillJets: a quest's ring, a fall's respawn, bonus rings)
		"PedHitFx", -- { victim, car?, traffic?, pos, speed } someone on foot was hit: thud there; the car's driver reacts
		-- ("message" | "rsvp" | "runPaid", data): Admin Abuse one-shots (AdminAbuseController). The MONEY RUN's (2026-11-13, Lib/AdminEvent):
		-- ("eventPaid", { kind = "own" | "shared", from, to }) marks from..to of EventConfig.Own / Shared just paid to me; ("eventOver",
		-- { id, why, bags, cash, own, shared, best, total, goal }) it ended: my results; ("eventLate", { kind = "shared", from, to }) shared
		-- marks the last pick-ups reached after its end
		-- RING RUN 2026-11-27 (Lib/AdminSky): ("skyPaid", { from, to }) marks from..to of SkyConfig.Marks just paid to me; ("skyOver",
		-- { id, why = "time" | "stop" | "replaced", rings, paid, best, dives, goal }) the RING RUN ended: my results
		-- V5 2026-11-28 (GLIDERS): ("skyGlider", { id, why = "event" }) a glider was GIVEN to me for good (SkydiveService:give: RING
		-- RUN's CLASSIC); "skyPaid" { from = 10, to = 10 } = the target landing's mark (the ADMIN GLIDER); "skyOver" adds glider (the
		-- landing's glider id) once that mark is paid, and may come after the event's end (a dive under way at the end: its landing)
		"AdminAbuse",
		"Notice", -- (key, n?) a "why you can't do that" notice: a Shared/NoticeConfig key (Lib/Notices.tell -> UI/Notice)
		-- Admin Abuse's MONEY DROP (Lib/AdminDrop -> MoneyDropController): ("start", id, from, until) | ("add", id, bag, x, y, z,
		-- kind, t) | ("take", id, bag, userId, value) | ("end", id). The MONEY RUN's bags (its supply, 2026-11-13) the same way:
		-- ("start", id, from, until, "supply"), an add with the bag's life as a ninth value
		"MoneyDrop",
		-- the chase's police helicopters (Services/HeliService -> Controllers/HeliController, the chased player only, every
		-- HeliConfig.Sync s): (serverTime, count, rows) with a row { slot, mode, pos, vel, floor | false, hover | false, rope | false,
		-- leaveTo | false } for each of theirs
		"Heli",
		"Race", -- (kind, data) races (RaceService): "lobby" | "invite" | "inviteGone" | "soon" | "soonGone" | "count" | "grid" |
		-- "go" | "cp" | "fade" | "respawn" | "finish" | "results" | "end" (SPEC 4.4). "fade" reason "skip" = a missed
		-- checkpoint; "finish" adds ms, best, prev, rank, record; "results" rows add best (the map best times, Lib/RaceBoard);
		-- "soon" { at, track, joined } (scheduled races are opt-in: RaceJoin, player attribute RaceJoined); "joinNo" { why }
		-- = a refused RaceJoin(true); "inviteNo" { user, why } = a refused RaceInvite (the row's INVITE comes back; the
		-- reason itself comes as a Notice)
		-- SKYDIVE 2026-11-22 (SkydiveService -> Controllers/SkydiveController, the diver only): ("start", { pos, vel, look, hint, total })
		-- the bail-out was taken: fly from there; ("ring", { index, got, total }) a ring passed; ("end", { result = "islet" | "sea" |
		-- "ground" | "judge" | "area" | "time" | "stuck", rings, total, dist?, score?, best?, newBest? }) the dive is over
		-- SKYDIVE 2 2026-11-23 (contract V2): + ("offer", { price, pad }) armed on a launch pad without a parachute: the pad's card;
		-- ("launch", { pad, t0, off, time, hint }) the ascent began (the client flies its own car up Skydive.ascent's timetable);
		-- "start" adds auto (thrown out at the apex); a "ring" is now the word to boost; "end" result adds "ride"
		-- SKYDIVE 3 2026-11-26 (contract V3 4): ("intro", { cut = "full" | "run" | "bounce" | "jets", pad?, skip, t0 = server time,
		-- apex }) the intro's film begins; ("introEnd", { why }) it was called off before a dive: restore everything at once;
		-- "start" adds intro = true (the dive began at the apex from the film's hold: auto = true too); "end" (result "islet")
		-- adds need, enough. "launch" is never sent any more (the real car never flies); "end" result "ride" neither.
		-- SKYDIVE 4 2026-11-27 (contract V4 3): "start" adds need (the quest's: a majority of total); "ring" { index, got, total }
		-- as before (index = the ring's place in Skydive.rings(): the sky stage's rings are the diver's client's own drawing).
		-- RING RUN 2026-11-27 (Admin Abuse's third event, Lib/AdminSky): "intro" cut may be "event" (the RING RUN's PLAY film: never
		-- skipped; its hold comes up to SkydiveConfig.Intro.EventLoad s later) and adds event = true and by (the presser's user id)
		-- for the event's own film (cut "event" or "run"); DIVE AGAIN's intro is cut "jets" and adds start (the CFrame the copy lifts
		-- off from: the car's ground, else the body's). "introEnd" why may be "stopped" (the admin's STOP: the car is put back).
		-- V5 2026-11-28 (GLIDERS): "offer" is NEVER sent (no sale on a pad: the Notice "needGlider"); "start" adds glider (the id
		-- the dive opens, = the player attribute SkyGlider) and free = true for THE FREE DIVE (EXIT in the air with a glider,
		-- anywhere: total = 0, need = 0, no rings, no target); "end" result "free" { where = "islet" | "sea" | "ground" | "land" |
		-- "judge" | "bounds" | "time" } = a free dive's end (it just stops there: no put-back).
		"Skydive",
		-- ACTIVITIES 2026-11-23 (contract G2: ActivityService -> Controllers/ActivityController, the player whose run it is):
		-- (kind, data), data.id = the place: "start" { t0, kind, chained? } | "cp" { index, of, time } | "ring" { index, got, of } |
		-- "orb" { index, got, of } | "hoop" | "touch" | "stroke" { hole, n, out? } | "holed" { hole, n, par } | "hole" { hole, par,
		-- tee, scores } | "roll" { roll, lane } | "deck" { roll } | "pins" { roll, down, scores } | "finish" { ok, why?, time?, ms?,
		-- best?, prev?, rank?, record?, points?, strokes?, pins?, strikes?, rings?, landed?, got?, hoop?, cash, first? }
		"Activity",
	},
	Functions = {
		GetProfile = { rate = 2, args = {} },
		-- the MONEY DROP's bags lying there now: { id, from, untilT, bags = { { id, x, y, z, kind, t } } } (id "" = none); with the MONEY RUN
		-- on, its bags too: supply = { id, from, untilT, bags = { { id, x, y, z, kind, t, life } } }
		DropSync = { rate = 1, args = {} },
		-- FREE REWARD (ShopService): one CLAIM press -> { state = "join" | "like" | "granted" |
		-- "claimed" | "wait", cash? }
		ClaimFreeReward = { rate = 1, args = {} },
		-- crews (CrewService, CrewConfig; ported 2026-11-06 from the cops reward timer local copy): each answers
		-- { ok = true, crew = snapshot? } or { ok = false, why = ... }; CrewTop { ok, rows, mine }
		CrewCreate = { rate = 0.5, args = { "string", "string" } }, -- crew name, tag (+ since 11-07 a CrewConfig.Colors id and a picture id, 0 = none: checked by CrewService)
		CrewJoin = { rate = 1, args = { "string" } }, -- invite code
		CrewLeave = { rate = 0.5, args = {} },
		-- the leader's options (2026-11-12; CrewConfig.Manage): a member's UserId -> { ok, crew = snapshot } or { ok = false,
		-- why = "owner" | "member" (not in the crew, or yourself) | "nocrew" | "try" | "busy", crew? }
		CrewKick = { rate = 1, args = { "number" } },
		CrewLeader = { rate = 1, args = { "number" } },
		CrewInfo = { rate = 2, args = {} }, -- my crew now
		CrewTop = { rate = 1, args = {} }, -- the crews' LEADERBOARD
		-- the crew's picture (11-07): the owner's Image or Decal asset id, 0 = none -> { ok, crew = snapshot } or { ok = false,
		-- why = "owner" | "picid" | "pictype" | "picnone" | "nocrew" | "try" | "busy" } (CrewService setPicture)
		CrewImage = { rate = 1, args = { "number" } },
		-- the crew's colour (11-07): the owner's pick, a CrewConfig.Colors id -> { ok, crew = snapshot } or { ok = false, why =
		-- "owner" | "color" | "nocrew" | "try" | "busy" } (CrewService setColor)
		CrewColor = { rate = 2, args = { "string" } },
		CrewView = { rate = 2, args = { "string" } }, -- one crew from the LEADERBOARD by id: { ok, crew = { id, name, tag, total, count, max, members } } (no invite code) or { ok = false, why = "gone" | "try" | "busy" }
		-- reward codes (CodeService; SETTINGS > CODES): { ok = true, cash?, crate? } or { ok = false, why = ... }
		RedeemCode = { rate = 1, args = { "string" } },
		-- missions (heist; MissionService): talk to a person (npc id) -> { ok, npc, convo, offer?, reward?, time?, ... }
		-- or { ok = false, reason = "far" | "chase" | "busy" | "tutorial" }
		MissionTalk = { rate = 2, args = { "string" } },
		-- races' best times (RaceService / Lib/RaceBoard; races local copy 2026-11-06): a track id -> { ok, track, rows =
		-- { { rank, userId, name, user, ms } } (fastest first, at most RaceConfig.Board.Show), me = { ms?, rank? }, fresh },
		-- unknown track { ok = false, why = "track" }; "*" -> { ok, tracks = { [trackId] = { name, userId, ms } }, pending }
		RaceBoard = { rate = 3, args = { "string" } },
		-- ACTIVITIES 2026-11-23 (contract G2, ActivityService): a place's board by its id -> a time trial / ZERO-G: Lib/RaceBoard's
		-- answer + kind = "time"; the rest: { ok, kind = "score", rows = { { rank, name, score, userId } } (this server's best five),
		-- me = { score? } }; an unknown id { ok = false }
		ActivityBoard = { rate = 2, args = { "string" } },
	},
}
