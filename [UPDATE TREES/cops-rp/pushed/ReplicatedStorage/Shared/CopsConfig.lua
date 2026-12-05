--!strict
--[[
	CopsConfig: every number of COPS RP, players as cops or thieves (local copy `[UPDATE TREES\COPS RP.rbxl` only, 2026-11-06;
	never in the live game until the user says so). The design: `[UPDATE TREES\cops-rp\SPEC.md`.
	User, 2026-11-06: "make it so now players can be cops ... after pressing play it gives you an option to be a cop or be a Theif.
	with the roadster. For thiefs, make it so in police theres an option to pick Player Chase, Cops will get a call when the player
	chooses that, and then they will get a ping in a large yellow circle radius where that player is on map. Then the cop can have to
	fly to get close to the player as much as possible , and then arrests them via a bar. Cop shop shouldjust be the roadster shop for
	their car and it should match. Only thing that is different for cops is they can purchase upgrades for Arrest Speed."
	Read by: Services/CopsService (server), ChaseConfig (Difficulty.Player = PlayerChase.Difficulty, playerPhase), ChaseService, Controllers/CopsController,
	UI/RolePick + Shared/RoleScene (the pick screen), UI/CopsHud, UI/Hud (the picker's PLAYER CHASE), UI/Minimap, UI/Garage (ARREST SPEED).
]]
local Config = require(script.Parent:WaitForChild("Config"))

local CopsConfig = {}

-- Roles (player attribute Role) and their Roblox teams (Teams service; AutoAssignable off: nobody is on a team until they pick)
CopsConfig.Roles = { "Cop", "Thief" }
CopsConfig.Teams = {
	Cop = { name = "Police", color = "Bright blue" },
	Thief = { name = "Thieves", color = "Bright red" },
}

-- UI colours (RGB)
CopsConfig.Colors = {
	cop = { 70, 140, 255 }, -- cops: the light bar's blue, their minimap dots, the cop's arrest bar
	thief = { 255, 76, 86 },
	ping = { 255, 206, 46 }, -- the call's yellow circle, PLAYER CHASE in the picker
}

CopsConfig.PlayerChase = {
	-- The base table of a PLAYER CHASE (ChaseConfig.Difficulty.Player: the picker's card reads it). The chase itself runs on the AI police's
	-- table for its phase with this word, pay and fine on top (ChaseConfig.playerPhase); ChaseConfig sets Earn (NORMAL's x PayShare).
	Difficulty = {
		Stars = 0,
		Word = "PLAYER CHASE",
		PlayerChase = true,
		Color = { 255, 206, 46 }, -- the picker's tint (Hud), like EXTREME's orange / INSANE's purple
		StuntMult = 1, -- driving income and tricks go into the pot as in any chase
		Fine = 0,
		-- (kept for anything reading the base table; the chase runs on its phase's own)
		Levels = { 0, 30, 60, 120, 180 },
		Units = { 0, 0, 0, 0, 0 },
		StartGrace = 0,
		PullOver = { Hold = 1, RunTime = 0.5, DoorWait = 0, StopSpeed = 0, CopRadius = 0, OfficerSpeed = 16, FootRange = 0, Decay = 2 },
	},
	-- The pay (user, 2026-11-06: "How much do you make though, no fine, and you make like half as much as normal mode"): NORMAL's pot rate x
	-- PayShare (its Earn: $3 a second at the start with Config.MoneyScale 1.5, +2.5 % a minute), no fine, caught or not. The pot grows while the
	-- thief moves with an AI cop of theirs within the phase's Earn.Range, or (the AI police away) a player cop within EarnRange studs.
	PayShare = 0.5,
	EarnRange = 900,
	-- The AI police (user, 2026-11-06: "for the new option to get chased by police, make it so it also has normal mode police coming after
	-- you, if a person comes then the police leave. If the person leaves the police come after 30s. After 3min it goes to hard police, after 7
	-- it does to 4 star and after 10 it goes to 5"). Phases: their mode from At s of chase (each starts at its own level 1, a POLICE banner
	-- with its stars). A player cop within Takeover studs of the thief sends them away (ChaseService:chased() leaves the chase out, so
	-- PoliceService has them drive off); no player cop within Release studs for Return s and they come back. Takeover / Release: my numbers
	-- for "comes" / "leaves" (the call's circle is Ping.Radius wide). An arrest the AI police have started is let finish.
	-- (The first build had no AI police in it, HARD's pay, a 500 fine, and ESCAPED after 4:00 or 10 s with no cop online: all gone.)
	Phases = {
		{ At = 0, Mode = "Normal" },
		{ At = 180, Mode = "Hard" },
		{ At = 420, Mode = "Extreme" },
		{ At = 600, Mode = "Insane" },
	},
	Takeover = 450,
	Release = 900,
	Return = 30,
	-- The PING every cop gets: a yellow circle of Radius studs with the thief somewhere inside it (up to Offset x Radius from its centre),
	-- a new one every Every s. The first one is the CALL (a siren chirp + the call banner).
	Ping = { Every = 8, Radius = 300, Offset = 0.65 },
	Reveal = 220, -- within this many studs a cop sees the WANTED marker over the thief's car
	-- The arrest bar (0..1, player attribute CopBar on the thief and on the cop filling it): every cop within Range studs of the thief (3D: a
	-- flying cop counts) fills it at closeness / FillTime a second x their Arrest Speed; closeness = 1 within Close studs, EdgeShare at Range
	-- (straight between). Cops add up. No cop in range: it drains at Drain a second. Full = ARRESTED; the cops who filled it in the last
	-- AssistWindow s share the bounty.
	Arrest = { Range = 45, Close = 12, FillTime = 3.5, EdgeShare = 0.3, Drain = 0.25, AssistWindow = 2.5, Drop = 0.5 },
	-- The arresting cops' bounty: Base + PotShare x the thief's pot, split between them, x each cop's cash passes (CashMulti)
	Bounty = { Base = 500, PotShare = 0.25 },
}

-- The cop-only upgrade in the shop's UPGRADES tab (UI/Garage; bought with remote CopUpgrade, CopsService; saved in profile.cop.arrest).
-- The same prices as the other tracks (Config.UpgradePrices.Boost: "it should match"). Level n fills the arrest bar 1 + PerLevel x n times as fast.
-- Not in Config.UpgradePrices: those 15 levels drive the chase rules (ChaseConfig.carLevels) and the EXTREME / INSANE locks.
CopsConfig.Upgrade = {
	Arrest = {
		Prices = table.clone(Config.UpgradePrices.Boost),
		PerLevel = 0.2,
		Label = "ARREST SPEED",
		Icon = "arrestSpeed", -- ProgressConfig.Icons key ("" = ShopIcons' drawn handcuffs until the Astra art is uploaded)
	},
}

-- Becoming a cop costs cash, once (user, 2026-11-06: "also i think we need to make it so being a police officer you have to purchase for
-- $"): the pick screen's COP side shows the price until it is bought (remote CopUpgrade("Role"), CopsService: the cash, then the role;
-- saved in profile.cop.owned). Thieves are free. The price was my number (the user gave none); the user kept it. One place to change it.
CopsConfig.Unlock = { Price = 25000 }

-- Has this profile bought the cop role?
function CopsConfig.ownsCop(profile: any): boolean
	local c = type(profile) == "table" and profile.cop
	return type(c) == "table" and c.owned == true
end

-- The pick screen's scene (Shared/RoleScene, UI/RolePick; user, 2026-11-06: "after pressing play cop and thief need to be in a new
-- background -> no music. improve ui to look more like the title screen and cop is not a tesla roadster its a cop car"): the police car
-- (Shared/CopCarBody, lights flashing) and your own Roadster parked side by side in front of the Police HQ downtown, at night, the camera
-- low in front of them; the police car on the left of the screen (COP), the Roadster on the right (THIEF). Positions in the HQ lot's
-- space (Map.Downtown.PoliceHQ.Lot: its centre (470, -0.2, -538), axis-aligned; the HQ's entrance faces -X at x 449), cars on the ground
-- found under them. yaw: degrees about up (90 = nose toward -X, the camera).
CopsConfig.Scene = {
	part = { "Downtown", "PoliceHQ", "Lot" },
	fallback = CFrame.new(470, -0.2, -538), -- the lot's CFrame when it isn't streamed in yet
	look = "RolePick", -- DayNightConfig.Overrides key: night, lamps and windows on
	cop = { x = -46, z = -53.5, yaw = 72 }, -- nose a little toward the screen's left
	thief = { x = -46, z = -38.5, yaw = 108 }, -- ... and the Roadster's toward its right
	eye = Vector3.new(-77, 4.9, -46), -- (y above the lot's top; framing checked in the edit view 2026-11-06: both whole, the HQ behind)
	aim = Vector3.new(-46, 2.4, -46),
	hfov = 62, -- the horizontal view in degrees (the vertical one follows the screen's shape)
	sy = 0.16, -- where the aim sits on screen (fraction of the half height, + = up): the cars above the buttons
	drift = { amount = 1.2, period = 14 }, -- a slow sideways sway of the camera (studs, s); no shake
	focus = { shift = 2.5, rate = 3.5 }, -- a hovered side: the aim eases this many studs toward its car (4 moved it 10 % of the screen)
	spot = { height = 16, brightness = 1.6, lit = 3.2, range = 30, angle = 50 }, -- a light over each car; the hovered one brighter
	stream = 220, -- studs streamed in round the scene (RequestStreamAroundAsync), again every restream s
	restream = 12,
	-- Which scene (third change, user, 2026-11-06: "make the ui choise centered also have some backdrop of something when choosing like
	-- either camera in like a location or something or even a high view of the city"): "City" = a high view of the city at night, the
	-- camera circling slowly round it (City below), no cars; "Cars" = the police car and your Roadster at the HQ (the rows above).
	Mode = "City",
	City = {
		centre = Vector3.new(460, 0, -274), -- between Downtown and Uptown's towers (the tallest in the map, 220-244 studs)
		radius = 1150, -- the camera this far from the centre (flat) ...
		height = 430, -- ... this high
		aimY = 30, -- looking at the centre this high
		start = 300, -- degrees round the centre when it opens (from the west-south-west: Downtown in front, Uptown's towers behind;
		-- framed in the edit view at night with the lamps on, 2026-11-06)
		speed = 1.2, -- degrees a second (a whole turn in 5 minutes)
		hfov = 80,
		sy = 0.2, -- the centre above the middle of the screen: the skyline over the cards
	},
}

-- A PLAYER CHASE's AI police mode after `seconds` of chase (PlayerChase.Phases).
function CopsConfig.phaseOf(seconds: number): string
	local mode = "Normal"
	for _, ph in CopsConfig.PlayerChase.Phases do
		if seconds >= ph.At then
			mode = ph.Mode
		end
	end
	return mode
end

-- The arrest bar's speed for an Arrest Speed level (x on the fill rate).
function CopsConfig.arrestMult(level: number?): number
	local U = CopsConfig.Upgrade.Arrest
	local lv = math.clamp(math.floor(tonumber(level) or 0), 0, #U.Prices)
	return 1 + U.PerLevel * lv
end

-- The Arrest Speed level saved in a profile (profile.cop.arrest), 0 without.
function CopsConfig.arrestLevel(profile: any): number
	local c = type(profile) == "table" and profile.cop
	local lv = if type(c) == "table" then tonumber(c.arrest) else nil
	return math.clamp(math.floor(lv or 0), 0, #CopsConfig.Upgrade.Arrest.Prices)
end

-- How long the bar takes to fill from empty with one cop this close, at this Arrest Speed level (the shop's stat; s).
function CopsConfig.fillSeconds(level: number?, distance: number?): number
	local A = CopsConfig.PlayerChase.Arrest
	return A.FillTime / (CopsConfig.closeness(distance or 0) * CopsConfig.arrestMult(level))
end

-- 1 within Arrest.Close studs, EdgeShare at Arrest.Range, 0 past it.
function CopsConfig.closeness(distance: number): number
	local A = CopsConfig.PlayerChase.Arrest
	if distance > A.Range then
		return 0
	elseif distance <= A.Close then
		return 1
	end
	local k = (distance - A.Close) / math.max(1, A.Range - A.Close)
	return 1 + (A.EdgeShare - 1) * k
end

function CopsConfig.color(key: string): Color3
	local c = CopsConfig.Colors[key] or { 255, 255, 255 }
	return Color3.fromRGB(c[1], c[2], c[3])
end

return CopsConfig
