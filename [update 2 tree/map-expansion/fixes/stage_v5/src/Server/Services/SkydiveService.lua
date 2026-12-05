--!strict
--[[
	SkydiveService (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2; SKYDIVE 3 2026-11-26, contract V3:
	[update 2 tree/map-expansion/contracts/V3_skydive_intro.md): CLOUD NINE's parachute and skydive on the server. Numbers:
	Shared/SkydiveConfig; rules: Shared/Skydive (pure).

	SKYDIVE 3: THE REAL CAR NEVER FLIES. SKYDIVE 2's ascent (the driver's client flying its own car up a timetable, judged here,
	the hand-over at the apex) is taken out. The climb is a FILM the client plays on copies (Controllers/SkydiveIntroController);
	the dive starts with the body put at the apex.

	  * THE PARACHUTE: bought once for cash (SkydiveConfig.Shop.Price): from JETT's talk card (MissionService takes the card's
	    ACCEPT and calls SkydiveService:buy) or on a launch pad (the pad's card: Net "Skydive" "offer"; the client's "buy").
	    Saved in the profile: profile.skydive = { chute, dives, best, hint, seen } (owner "SkydiveService"; the sanitizer below;
	    SKYDIVE 3: seen = the first intro's long cut was shown).
	  * THE INTRO (SkydiveService:intro(player, from, pad?)): from = "talk" (MissionService, right after LEAP OF FAITH started at
	    JETT: on foot or in a car) or "pad" (a car stopped Launch.Arm.Time s on a launch pad, the parachute owned). Refusals as
	    blockedStart (busy, chase, race, tutorial, arrest, a passenger; a car is needed only for "pad"): the Notice, nothing
	    else (from "talk" the quest stays active and the pad still works). Else the CUT: "full" (from talk, the first time ever:
	    profile.skydive.seen is set), "run" (from talk, later), "bounce" (pad 1), "jets" (pad 2); skip allowed for all but
	    "full". Player attribute SkyIntro = the server time; Net "Skydive" "intro" { cut, pad, skip, t0, apex }. Intro.Fade s
	    later (the client's screen is black): the radio carried if seated (RadioService:carry), the player unseated, the car
	    despawned, the root anchored where it stands. ReplicationFocus: the body until THE HOLD, then Stream.Focus.
	    The client sends "ready" (the hold began), "skip" (accepted when skip and SkipAfter s have passed: the hold begins at
	    once) and "dive" (accepted from Cuts[cut] - Early s, or after an accepted skip). HoldMax s after the hold began the
	    dive starts by itself. A death, a leave, a race taking the player: the intro is called off (Net "introEnd" { why }:
	    the client restores at once; the root unanchored, SkyIntro cleared; the car put back where it stood unless the player
	    died or left).
	  * THE DIVE'S START (startDive): the root unanchored, the body at Skydive.diveStart() (3 over the apex, facing
	    Skydive.courseDir, Launch.EndSpeed flat), the dive state (attribute Skydive = "Fall", SkyPaint, the profile's dive count,
	    the first dive's hint), THE LIFEJACKET on the real body (a SkyVest Model welded to the UpperTorso), SkyIntro cleared
	    after Skydive is set, Net "Skydive" "start" { ..., auto = true, intro = true }, and THE PLAYER'S CAR PUT ON THE ISLET
	    (Car.Islet) at once: it waits there (the judge counts it as the dive's own, not "another system").
	  * THE BAIL-OUT (the old way in, kept): CharacterService's EXIT asks SkydiveService:canBail(player, car) first; yes =
	    SkydiveService:bail: out where the car is, at its speed, the car taken away, Skydive = "Fall", Net "start". SKYDIVE 2b:
	    a car falling off the runway's end in the jump zone bails by itself (scanEdge).
	  * THE DIVE, judged here (client-flown, server-judged): Judge.Hz samples a second of the root: the rings on the swept path
	    (Net "ring": the client boosts on it; MissionService hears each), the flight's plausibility, the dive area, the time cap,
	    the canopy opening by itself at Canopy.AutoOpenY, and what it came down on: the islet = done (the score, Net "end"
	    { ..., need, enough }, then SKYCAR below); the sea or anything else = put back (the game's own fade; the car at the
	    runway's head, the player in it). Net "Skydive" ToServer "open" / "cut" (THE SWITCH), "land", "buy", "ready", "skip",
	    "dive".
	  * SKYCAR (SKYDIVE 3): after an islet landing the player gets into their own car themself (the game's own ENTER):
	    attribute SkyCar = true while that is owed. Driving their own car: SkyCar cleared, the lifejacket off, the radio handed
	    back, MissionService told ("car": the quest clears with `enough`). Not in the car after Intro.CarWait s, or the
	    character gone: the same (MissionService clears the quest anyway if `enough`).
	  * After any end NO skydive attribute is left (Skydive, SkyPaint, SkyIntro, SkyCar, SkyPad, SkyArm; SkyRide / SkyT0 /
	    SkyOff are never set), the focus is the body, the root is not anchored, no SkyVest, the radio is the car's again.
	SKYDIVE 4 2026-11-27 (contract V4: [update 2 tree/map-expansion/contracts/V4_skydive_high_varied.md; report reports/V4_S.md):
	  * The dive starts at y 10,000 (SkydiveConfig.Launch.Apex) over the sky stage; nothing here changes for it but: the ground
	    is asked for (askGround) ONCE, when the diver first comes under Sky.Band.top (the cloud deck's white-out), not at the
	    start (up there nothing of the ground is wanted on the client); a bail-out (low) asks at once.
	  * The rings judged with the sample's SERVER TIME (Skydive.crossed(a, b, got, t, t0): a moving ring where it was).
	  * THE SWITCH: an "open" from higher than Canopy.OpenMaxY (+ Judge.OpenSlack: the sample is a little behind the client)
	    is refused; the canopy still opens by itself at Canopy.AutoOpenY.
	  * Net "start" carries need (Mission.Need) beside total.
	RING RUN 2026-11-27 (contract A2b: [update 2 tree/map-expansion/contracts/A2b_ring_run_build.md; design reports/A2_design.md;
	report reports/A2b_S.md): Admin Abuse's third event (Server/Lib/AdminSky) runs on the skydive as it stands:
	  * SkydiveService:lend(player, on): a LENT parachute while the player is in the event; owns() = bought or lent (nothing is
	    written to the profile). Cleared when the player leaves.
	  * SkydiveService.watch(fn): every missionEvent ("bail", "ring", "land", "car", "putback") also goes to fn(player, kind,
	    data) (AdminSky counts the event's rings from "ring": the judge's own, never a client's word).
	  * SkydiveService:intro(player, from, pad?, cut?): + from "event" (AdminSky's film order; cut "event" or "run"; never
	    skipped; no car needed; no "passenger" refusal: take() unseats every occupant before the car goes; the held body gets
	    the far FILM focus (Intro.FilmFocus) ONLY after it is anchored; the hold is Intro.EventLoad s later) and "again" (DIVE
	    AGAIN, Net "Skydive" "again": cut "jets" where the player stands, allowed by AdminSky.againOk; a wait for the car
	    (SkyCar) is finished first, as "again"). Both refuse another quest ("quest"). The "intro" message adds event = true and
	    by (the state's SkyBy) for an event intro, start (the car's ground frame, else the body's) for "again".
	  * focus(player, mode): "film" (the event film's part) | "hold" (Stream.Focus) | off: the far focus only on a HELD body.
	  * The islet's car and the put-back's car go on the first free slot (Skydive.carGround(which, slot): SkydiveConfig.Car
	    IsletSlots / RunwaySlots; no car within Car.SlotClear); a lone diver gets slot 1 = the old spot.
	  * SkydiveService.introOf(player) -> from? ; SkydiveService.againCheck = AdminSky.againOk (set by AdminSky.bind).
	V5 2026-11-28 (GLIDERS; design [update 2 tree/map-expansion/reports/V5_design.md, contract contracts/V5b_gliders_build.md;
	report reports/V5_S.md):
	  * THE PARACHUTE IS A GLIDER (Shared/Config Cosmetics.Glider, bought in the shop's GLIDER tab by GarageService). owns() =
	    the profile owns at least one Glider row (the server never requires Shared/Gliders); gliderOf() = the equipped one when
	    owned, else the first owned in catalogue order. THE MIGRATION (the sanitizer, every load, idempotent, nothing taken):
	    profile.skydive.chute == true -> owned.Glider.Classic; nothing equipped and something owned -> the first owned equipped.
	    `chute` is kept as stored (an older server still reads it).
	  * NO SALE: buy / onBuy / the pad's "offer" and the "buy" word are GONE. A pad's arming without a glider ends in the notice
	    "needGlider" (once per stop). The lent parachute (lend / lentTo / lent) is GONE: RING RUN gives CLASSIC for good
	    (SkydiveService:give, Lib/AdminSky).
	  * Every dive's start (startDive, bail, the free dive) sets the player attribute SkyGlider = gliderOf(player) beside
	    SkyPaint; clearAttrs clears both (and SkyFree). Net "start" carries `glider`.
	  * THE SWITCH at any height ("open" / "cut": the height tests gone; the debounce Canopy.Cooldown - Judge.SwitchSlack); a
	    hand switch from a root at or under Canopy.AutoOpenY sets st.noAuto; the judge's fallback auto-open runs only when
	    not st.noAuto and not st.free.
	  * THE FREE DIVE (canBail outside JumpZone): a glider owned, blockedStart passes, no film (SkyIntro / AdminCine), not in
	    MONEY RUN (AdminEvent) or the CIA run (AdminRun), the car in the air (nothing within Free.AirProbe under the chassis).
	    bail: the body over the roof (Free.Out) at the car's speed + Free.Up, THE CAR KEPT (it flies on empty; the dive's own:
	    st.car), attributes Skydive "Fall", SkyPaint, SkyGlider, SkyFree; no missionEvent ever. Judged for speed only (no rings,
	    no Area: the Map's WorldMin / WorldMax; MaxTime; no server auto-open); every end (a touch-down, the judge, the bounds,
	    the time) = endFree: the dive just stops where it is (no put-back), Net "end" { result = "free", where }.
	API
	  SkydiveService:owns(player) -> boolean           (V5: owns a glider)
	  SkydiveService.gliderOf(player) -> id?           (V5)
	  SkydiveService:give(player, id, why) -> boolean  (V5: owned for good, equipped if none is, pushed, Net "AdminAbuse" "skyGlider")
	  SkydiveService:intro(player, from, pad?, cut?) -> (ok, why?)   from = "talk" | "pad" | "event" | "again" (RING RUN 2026-11-27)
	  SkydiveService.watch(fn) -> stop / SkydiveService.introOf(player) -> from?   (RING RUN)
	  SkydiveService:canBail(player, car) -> (ok, why?)
	  SkydiveService:bail(player, car) -> boolean
	  SkydiveService:canLaunch(player, car) -> (ok, why?)    (a pad's checks)
	  SkydiveService:isDiving(player) -> boolean       (an intro, a dive, a put-back or the wait for the car)
	  SkydiveService.tick(now)                         one pass: the pads, the edge, the intros, the dives, the waits
	  SkydiveService.debug(player) -> table?           (checks)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))
local Skydive = require(Shared:WaitForChild("Skydive"))
local Config = require(Shared:WaitForChild("Config")) -- V5 2026-11-28: the Glider rows (owns / gliderOf / the migration)

local K = SkydiveConfig
local SkydiveService = {}

-- the put-back's fade: MissionHud draws it from Net "Mission" "fall" by Missions.Rules.Fall's own times (FadeOut 0.25); the
-- car goes down just after the screen is black
local FADE_OUT = 0.25
-- SKYDIVE 3: s after the dive's start during which a sample far from the start (the client not yet at the apex: the server
-- moved its character) is not judged; and how far "far" is
local SETTLE_T, SETTLE_R = 2.0, 200

type DiveState = {
	phase: string, -- "fall" | "canopy"
	bailT: number, -- os.clock of the bail
	carry: number, -- the flat speed the body last took with it (the car's at the bail; Skydive.cutCarry at a cut-away)
	carryT: number, -- os.clock of that
	launch: number, -- the car's speed at the bail
	prev: Vector3?, -- the last sample
	prevT: number,
	prevS: number?, -- SKYDIVE 4: the server time of the last sample (the movers' judge)
	prev2: Vector3?, -- RING JITTER 2026-11-28: the sample before the last, and its os.clock
	prev2T: number?,
	asked: boolean, -- SKYDIVE 4: the ground has been asked for (askGround: once, under Sky.Band.top)
	samples: { { t: number, y: number } }, -- the last Judge.Window s of heights
	got: { [number]: boolean },
	count: number,
	strikes: number,
	switchT: number, -- os.clock of the last switch (open / cut away)
	ringT: number?, -- os.clock of the last ring counted (the boost's room in the speed rules)
	claimed: number?, -- os.clock the client said it touched down (nothing under it yet)
	car: Model?, -- SKYDIVE 3: the islet's car put down at the dive's start (the dive's own: the judge leaves it alone)
	start: Vector3?, -- SKYDIVE 3: where the server put the body (the settle test)
	intro: boolean, -- SKYDIVE 3: started from the intro
	over: boolean,
	noAuto: boolean, -- V5 2026-11-28: a hand switch at or under Canopy.AutoOpenY: the judge never opens it by itself
	free: boolean, -- V5 2026-11-28: THE FREE DIVE (EXIT in the air with a glider, anywhere): no rings, no quest, endFree
}
type IntroState = {
	cut: string,
	pad: number?,
	from: string,
	skip: boolean,
	t0: number, -- server time (the client's film clock)
	c0: number, -- os.clock of the same moment
	holdAt: number, -- os.clock the hold begins (c0 + Cuts[cut]; an accepted skip: then)
	taken: boolean, -- the fade's take is done (car away, body held)
	held: BasePart?, -- the root anchored by the take
	back: { cf: CFrame, seated: boolean }?, -- where the car stood when taken (put back if the intro is called off)
	paint: string?,
	ready: boolean,
	skipped: boolean,
}
type WaitState = { at: number, enough: boolean }
type ArmState = { pad: number, t0: number, done: boolean, offered: boolean }

local dives: { [Player]: DiveState } = {}
local intros: { [Player]: IntroState } = {} -- SKYDIVE 3: an intro under way
local waits: { [Player]: WaitState } = {} -- SKYDIVE 3: landed on the islet, the car owed (SkyCar)
local arms: { [Player]: ArmState } = {} -- SKYDIVE 2: a car standing on a pad
local placing: { [Player]: boolean } = {} -- a put-back under way (no new start, no CALL CAR: the attribute stays)
local focused: { [Player]: string } = {} -- SKYDIVE 2: ReplicationFocus is ours (RING RUN 2026-11-27: which: "hold" | "film")
-- (V5 2026-11-28: the `lent` table is gone: a glider is owned or not)
local watchers: { (Player, string, any?) -> () } = {} -- RING RUN 2026-11-27: SkydiveService.watch
local services: { [string]: any } = {}
local endChaseFirst: (player: Player) -> () -- (below: the chase's safety net)
local finishWait: (player: Player, why: string) -> () -- (below; RING RUN 2026-11-27: DIVE AGAIN calls it from the intro)

local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

local function tell(player: Player, key: string)
	pcall(function()
		local lib = (script.Parent.Parent :: any):FindFirstChild("Lib")
		local n = lib and lib:FindFirstChild("Notices")
		if n then
			require(n).tell(player, key)
		end
	end)
end

local function setAttr(player: Player, name: string, v: any)
	if player:GetAttribute(name) ~= v then
		player:SetAttribute(name, v)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The profile's record
---------------------------------------------------------------------------------------------------------------------
local function sanitize(raw: any): any
	local out = { chute = false, dives = 0, best = 0, hint = false, seen = false }
	if type(raw) ~= "table" then
		return out
	end
	out.chute = raw.chute == true
	out.hint = raw.hint == true
	out.seen = raw.seen == true -- SKYDIVE 3: the long intro was shown once
	local function num(v: any, hi: number): number
		if type(v) ~= "number" or v ~= v or v < 0 then
			return 0
		end
		return math.floor(math.min(v, hi))
	end
	out.dives = num(raw.dives, 1e7)
	out.best = num(raw.best, 1e6)
	return out
end
SkydiveService.sanitize = sanitize -- (checks)

local function record(player: Player): any
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	if not profile then
		return nil
	end
	local r = profile.skydive
	if type(r) ~= "table" then
		r = sanitize(nil)
		profile.skydive = r
	end
	return r
end

-- V5 2026-11-28 (design G4): THE GLIDERS. The rows are Config.Cosmetics.Glider (catalogue order); the profile's
-- owned.Glider[id] / equipped.Glider (GarageService buys and equips them, give() and the migration below too).
local GLIDER = "Glider"
local function gliderRows(): { any }
	return (Config.Cosmetics :: any)[GLIDER] or {}
end
local function profileOf(player: Player): any
	local DS = svc("DataService")
	return DS and DS.get and DS:get(player) or nil
end
-- the first owned row of a profile in catalogue order (nil = none)
local function firstOwned(profile: any): string?
	local owned = type(profile) == "table" and type(profile.owned) == "table" and profile.owned[GLIDER] or nil
	if type(owned) ~= "table" then
		return nil
	end
	for _, row in gliderRows() do
		if owned[row.id] == true then
			return row.id
		end
	end
	return nil
end
local function ownsIn(profile: any, id: any): boolean
	local owned = type(profile) == "table" and type(profile.owned) == "table" and profile.owned[GLIDER] or nil
	return type(id) == "string" and type(owned) == "table" and owned[id] == true and Config.findCosmetic(GLIDER, id) ~= nil
end

-- has a glider = the profile owns at least one Glider row (was: bought the parachute, or lent one by RING RUN)
function SkydiveService:owns(player: Player): boolean
	return firstOwned(profileOf(player)) ~= nil
end

-- the glider a dive opens: the equipped one when owned, else the first owned row, else nil
function SkydiveService.gliderOf(player: Player): string?
	local profile = profileOf(player)
	local eq = type(profile) == "table" and type(profile.equipped) == "table" and profile.equipped[GLIDER] or nil
	if ownsIn(profile, eq) then
		return eq
	end
	return firstOwned(profile)
end

-- V5 2026-11-28 (design G6): a glider GIVEN for good (RING RUN's gift of CLASSIC to a player without one; why = "event"):
-- owned, equipped when none is, the profile pushed, the player's client told (Net "AdminAbuse" "skyGlider" { id, why }).
-- false = no profile, no such row, or owned already (nothing is said twice).
function SkydiveService:give(player: Player, id: string, why: string?): boolean
	local profile = profileOf(player)
	if type(profile) ~= "table" or not Config.findCosmetic(GLIDER, id) then
		return false
	end
	profile.owned = if type(profile.owned) == "table" then profile.owned else {}
	profile.equipped = if type(profile.equipped) == "table" then profile.equipped else {}
	local owned = profile.owned[GLIDER]
	if type(owned) ~= "table" then
		owned = {}
		profile.owned[GLIDER] = owned
	end
	if owned[id] == true then
		return false
	end
	owned[id] = true
	if not ownsIn(profile, profile.equipped[GLIDER]) then
		profile.equipped[GLIDER] = id
	end
	local DS = svc("DataService")
	if DS and DS.push then
		pcall(DS.push, DS, player)
	end
	pcall(Net.fire, player, "AdminAbuse", "skyGlider", { id = id, why = why or "event" })
	return true
end

-- V5 2026-11-28 (design G2): THE MIGRATION, run by the sanitizer after profile.skydive is cleaned (DataService's cosmetics pass
-- ran before the sanitizers: profile.owned.Glider exists). Owning the old parachute = owning CLASSIC; nothing equipped and a
-- glider owned = the first owned equipped. Every load, idempotent, nothing taken (`chute` stays as stored).
local function migrate(profile: any)
	if type(profile) ~= "table" then
		return
	end
	profile.owned = if type(profile.owned) == "table" then profile.owned else {}
	profile.equipped = if type(profile.equipped) == "table" then profile.equipped else {}
	if type(profile.owned[GLIDER]) ~= "table" then
		profile.owned[GLIDER] = {}
	end
	if type(profile.skydive) == "table" and profile.skydive.chute == true and Config.findCosmetic(GLIDER, "Classic") then
		profile.owned[GLIDER].Classic = true
	end
	if not ownsIn(profile, profile.equipped[GLIDER]) then
		profile.equipped[GLIDER] = firstOwned(profile)
	end
end
SkydiveService.migrate = migrate -- (checks)

-- RING RUN 2026-11-27: fn(player, kind, data) hears every missionEvent; returns a function that stops it
function SkydiveService.watch(fn: (Player, string, any?) -> ()): () -> ()
	table.insert(watchers, fn)
	return function()
		local i = table.find(watchers, fn)
		if i then
			table.remove(watchers, i)
		end
	end
end

-- RING RUN 2026-11-27: DIVE AGAIN's permission (AdminSky.againOk, set by AdminSky.bind); nil = never
SkydiveService.againCheck = nil :: ((Player) -> boolean)?

-- anything of the skydive under way for this player (no second start of any kind meanwhile)
local function busy(player: Player): boolean
	return dives[player] ~= nil or placing[player] == true or intros[player] ~= nil or waits[player] ~= nil
end

function SkydiveService:isDiving(player: Player): boolean
	return busy(player)
end

-- (V5 2026-11-28: SkydiveService:buy is GONE: a glider is bought in the shop, GarageService)

---------------------------------------------------------------------------------------------------------------------
-- Streaming (the ground far below the hold and a high dive)
---------------------------------------------------------------------------------------------------------------------
local focusPart: BasePart? = nil
local filmPart: BasePart? = nil -- RING RUN 2026-11-27: the event film's focus (Intro.FilmFocus)
-- RING RUN 2026-11-27: a mode, not a boolean: "hold" (true: Stream.Focus, the intro's hold) | "film" (Intro.FilmFocus, an
-- event intro's film on a HELD body: take) | false / nil = the body's own. NEVER "hold" or "film" on a flying body.
local function focusAt(name: string, at: Vector3, have: BasePart?): BasePart
	if have and have.Parent then
		return have
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(at)
	part.Parent = workspace
	return part
end
local function focus(player: Player, on: any)
	local mode: string? = if on == true or on == "hold" then "hold" elseif on == "film" then "film" else nil
	if not K.Stream.Enabled or focused[player] == mode then
		return
	end
	focused[player] = mode
	pcall(function()
		if mode == "hold" then
			focusPart = focusAt("SkydiveFocus", K.Stream.Focus, focusPart)
			player.ReplicationFocus = focusPart
		elseif mode == "film" then
			local at = (K.Intro :: any).FilmFocus
			filmPart = focusAt("SkydiveFilmFocus", if typeof(at) == "Vector3" then at else K.Stream.Focus, filmPart)
			player.ReplicationFocus = filmPart
		elseif player.ReplicationFocus ~= nil and (player.ReplicationFocus == focusPart or player.ReplicationFocus == filmPart) then
			player.ReplicationFocus = nil
		end
	end)
end
SkydiveService.focusOf = function(player: Player): string? -- (checks) RING RUN 2026-11-27
	return focused[player]
end

-- SKYDIVE 3 2026-11-26 (the coordinator's test in the place): THE FOCUS IS NEVER OFF THE BODY WHILE THE BODY FLIES. With
-- ReplicationFocus on the far part a client cannot simulate its own character (it is outside its loaded area): the diver
-- hung at the apex until the judge called the dive off; the moment the focus was the body again it fell at 80 studs/s. So
-- the far focus is for the intro's HOLD only (the body stands anchored then and the film looks down from the apex: what it
-- loads stays on the client, StreamOutBehavior Default), and a dive asks for the ground by request instead.
local function askGround(player: Player)
	if not K.Stream.Enabled then
		return
	end
	local spots = { K.Stream.Focus, Vector3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z) }
	for _, at in spots do
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(at, 5)
			end)
		end)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The lifejacket on the real body (SKYDIVE 3): ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket (81_skydive_launch.lua
-- makes it; its pivot is the fitting frame: PivotTo(UpperTorso.CFrame) fits a torso 2 wide), scaled by the torso's width
-- (never narrower than the torso's own depth needs), welded to the UpperTorso, massless, no collisions, no query, no touch,
-- no shadow. A Model named Intro.Vest.Name in the character.
---------------------------------------------------------------------------------------------------------------------
local function vestOff(player: Player)
	local char = player.Character
	local v = char and char:FindFirstChild(K.Intro.Vest.Name)
	if v then
		pcall(function()
			(v :: Instance):Destroy()
		end)
	end
end

local function vestOn(player: Player)
	local char = player.Character
	if not char or char:FindFirstChild(K.Intro.Vest.Name) then
		return
	end
	local ok, err = pcall(function()
		local assets = ReplicatedStorage:FindFirstChild("RoadsterAssets")
		local props = assets and assets:FindFirstChild("SkyProps")
		local found = props and props:FindFirstChild(K.Intro.Vest.Template)
		local torsoAt = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if not found or not found:IsA("Model") or not torsoAt or not torsoAt:IsA("BasePart") then
			warn("[SkydiveService] no lifejacket put on: template", found ~= nil, "torso", torsoAt ~= nil)
			return
		end
		local template = found :: Model
		local torso = torsoAt :: BasePart
		local vest = template:Clone()
		vest.Name = K.Intro.Vest.Name
		-- the template fits a torso 2 x 2 x 1 (R6's; an R15 UpperTorso of scale 1 is about that wide and deep)
		local s = math.clamp(math.max(torso.Size.X / 2, torso.Size.Z / 1), 0.4, 3)
		if math.abs(s - 1) > 0.01 then
			vest:ScaleTo(s)
		end
		vest:PivotTo(torso.CFrame)
		for _, d in vest:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.Massless = true
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				d.CastShadow = false
				local w = Instance.new("Weld")
				w.Name = "SkyVestWeld"
				w.Part0 = torso
				w.Part1 = d
				w.C0 = torso.CFrame:ToObjectSpace(d.CFrame)
				w.C1 = CFrame.identity
				w.Parent = d
			elseif d:IsA("LuaSourceContainer") then
				d:Destroy() -- (the intake model has none: never run one on a body)
			end
		end
		vest.Parent = char
	end)
	if not ok then
		warn("[SkydiveService] lifejacket:", err)
	end
end
SkydiveService.vestOn, SkydiveService.vestOff = vestOn, vestOff -- (checks)

---------------------------------------------------------------------------------------------------------------------
-- The radio (SKYDIVE 2: it goes with the diver; SKYDIVE 3: handed back by name, the islet's car is down meanwhile)
---------------------------------------------------------------------------------------------------------------------
local function radioBack(player: Player)
	local RS = svc("RadioService")
	local VS = svc("VehicleService")
	if not RS then
		return
	end
	local car = VS and VS.getCar and VS:getCar(player) or nil
	if RS.handBack then
		local ok, err = pcall(RS.handBack, RS, player, car)
		if not ok then
			warn("[SkydiveService] radio:", err)
		end
	elseif RS.uncarry then
		pcall(RS.uncarry, RS, player)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- What every start shares
---------------------------------------------------------------------------------------------------------------------
local function rayParams(player: Player?): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	p.IgnoreWater = false
	local list: { Instance } = {}
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "MissionSpots", "MissionLocal" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	if player and player.Character and not table.find(list, player.Character) then
		table.insert(list, player.Character)
	end
	p.FilterDescendantsInstances = list
	return p
end

-- nothing solid (water counts as nothing: the car is over the sea) within JumpZone.AirProbe under the car's centre
local function airborne(ch: BasePart): boolean
	local params = rayParams(nil)
	params.IgnoreWater = true
	local res = workspace:Raycast(ch.Position, Vector3.new(0, -K.JumpZone.AirProbe, 0), params)
	return res == nil
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- what stops a start whatever the way in: (nil) or why = "off" | "busy" | "car" | "chase" | "race" | "tutorial" | "arrest" |
-- "passenger". needCar (every way but SKYDIVE 3's "talk"): the player drives their own car.
-- RING RUN 2026-11-27: opts.wait = a wait for the car (SkyCar) is no block (DIVE AGAIN finishes it first); opts.event = an
-- event intro: no "passenger" or riding refusal (take() unseats everyone; a passenger gets their own film)
local function blockedStart(player: Player, car: Model?, needCar: boolean, opts: any?): string?
	if not K.Enabled then
		return "off"
	end
	local waitOk = opts ~= nil and opts.wait == true and waits[player] ~= nil -- RING RUN 2026-11-27
	local isEvent = opts ~= nil and opts.event == true -- RING RUN 2026-11-27
	if busy(player) and not (waitOk and dives[player] == nil and placing[player] ~= true and intros[player] == nil) then
		return "busy"
	end
	local CS = svc("CharacterService")
	if needCar then
		if not car or not car.Parent or not car.PrimaryPart or car:GetAttribute("Owner") ~= player.UserId then
			return "car"
		end
		if not (CS and CS.isDriving and CS:isDriving(player)) then
			return "car"
		end
	end
	if (tonumber(player:GetAttribute("Heat")) or 0) > 0 then
		return "chase"
	end
	local Chase = svc("ChaseService")
	if Chase and Chase.isChased then
		local ok, r = pcall(Chase.isChased, Chase, player)
		if ok and r == true then
			return "chase"
		end
	end
	if player:GetAttribute("RaceState") ~= nil then
		return "race"
	end
	if player:GetAttribute("TutorialActive") == true then
		return "tutorial"
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return "arrest"
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting then
		local ok, r = pcall(AS.isArresting, AS, player)
		if ok and r == true then
			return "arrest"
		end
	end
	local seat = car and car.Parent and car:FindFirstChild("PassengerSeat")
	if not isEvent and seat and seat:IsA("Seat") and seat.Occupant ~= nil then -- (RING RUN 2026-11-27: not for an event intro)
		return "passenger"
	end
	-- SKYDIVE 3: riding along in someone else's car (from a talk) is no place to start from
	if not needCar and not isEvent and CS and CS.rideOf then -- (RING RUN 2026-11-27: an event intro unseats them)
		local ok, ride = pcall(CS.rideOf, CS, player)
		if ok and ride ~= nil and ride ~= car then
			return "busy"
		end
	end
	return nil
end

-- V5 2026-11-28 (design D14): nothing solid within Free.AirProbe under the chassis's centre (water counts as nothing)
local function airborneFree(ch: BasePart): boolean
	local F: any = (K :: any).Free
	local probe = if type(F) == "table" and type(F.AirProbe) == "number" then F.AirProbe else 16
	local params = rayParams(nil)
	params.IgnoreWater = true
	local res = workspace:Raycast(ch.Position, Vector3.new(0, -probe, 0), params)
	return res == nil
end

-- V5 2026-11-28 (design D14): the free dive's own refusals beyond blockedStart: a film on screen, MONEY RUN, the CIA run
local function freeBlocked(player: Player): string?
	if player:GetAttribute("SkyIntro") ~= nil or player:GetAttribute("AdminCine") ~= nil then
		return "film"
	end
	if player:GetAttribute("AdminEvent") == true or player:GetAttribute("AdminRun") == true then
		return "event"
	end
	return nil
end

-- (ok, why): why = blockedStart's | "zone" | "chute" | "ground"
-- V5 2026-11-28: + the free dive OUTSIDE the jump zone (ok, "free"); why = "zone" now = a free dive refused there: today's
-- EXIT (the owns test comes first outside the zone: a player without a glider never reads more than owned.Glider)
function SkydiveService:canBail(player: Player, car: Model?): (boolean, string?)
	if not K.Enabled then
		return false, "off"
	end
	if busy(player) then
		return false, "busy"
	end
	-- SKYDIVE review: the zone before everything that reads the profile, so an EXIT anywhere else never reads (or makes)
	-- profile.skydive
	local ch = car and car.PrimaryPart
	if not car or not ch or not car.Parent or car:GetAttribute("Owner") ~= player.UserId then
		return false, "car"
	end
	local CS = svc("CharacterService")
	if not (CS and CS.isDriving and CS:isDriving(player)) then
		return false, "car"
	end
	if not Skydive.inJumpZone(ch.Position) then
		-- V5 2026-11-28: THE FREE DIVE (outside the zone): a glider owned, every state free, no film / older event, in the air
		if type((K :: any).Free) ~= "table" or not SkydiveService:owns(player) then
			return false, "zone"
		end
		if blockedStart(player, car, true) or freeBlocked(player) then
			return false, "zone"
		end
		if not airborneFree(ch) then
			return false, "zone"
		end
		return true, "free"
	end
	if not SkydiveService:owns(player) then
		return false, "chute"
	end
	local why = blockedStart(player, car, true)
	if why then
		return false, why
	end
	if not airborne(ch) then
		return false, "ground"
	end
	return true, nil
end

local function missionEvent(player: Player, kind: string, data: any?)
	local MS = svc("MissionService")
	if MS and MS.skydiveEvent then
		local ok, err = pcall(MS.skydiveEvent, player, kind, data)
		if not ok then
			warn("[SkydiveService] mission", kind, err)
		end
	end
	-- RING RUN 2026-11-27: the watchers (AdminSky) hear the same
	for _, fn in table.clone(watchers) do
		local ok, err = pcall(fn, player, kind, data)
		if not ok then
			warn("[SkydiveService] watcher", kind, err)
		end
	end
end

local function clearArm(player: Player)
	arms[player] = nil
	setAttr(player, "SkyArm", nil)
	setAttr(player, "SkyPad", nil)
end

local function newDiveState(at: Vector3, vel: Vector3, now: number): DiveState
	return {
		phase = "fall", bailT = now, carry = Vector3.new(vel.X, 0, vel.Z).Magnitude, carryT = now, launch = vel.Magnitude, prev = at, prevT = now,
		prevS = workspace:GetServerTimeNow(), asked = false,
		samples = { { t = now, y = at.Y } }, got = {}, count = 0, strikes = 0, switchT = -math.huge, ringT = nil, claimed = nil,
		car = nil, start = nil, intro = false, over = false, noAuto = false, free = false,
	}
end

-- V5 2026-11-28: the attributes every dive's start sets beside Skydive: the car's paint and the glider to draw
local function setLook(player: Player, paint: any)
	setAttr(player, "SkyPaint", if type(paint) == "string" then paint else nil)
	setAttr(player, "SkyGlider", SkydiveService.gliderOf(player))
end

-- SKYDIVE 4 2026-11-27: the height under which the dive asks for the ground (the cloud deck's white-out's top)
local function groundBelow(): number
	local sky = (K :: any).Sky
	if type(sky) == "table" and type(sky.Band) == "table" and type(sky.Band.top) == "number" then
		return sky.Band.top
	end
	return math.huge -- (no sky stage: at once, as SKYDIVE 3)
end

-- the dive's book-keeping every start shares: the profile's count and the first dive's hint (true = show it)
local function countDive(player: Player): boolean
	local r = record(player)
	if r then
		r.dives = (r.dives or 0) + 1
		if not r.hint then
			r.hint = true
			return true
		end
	end
	return false
end

-- Out of the car, where it is, at its speed; the dive begins (EXIT in the jump zone, or the edge: the car taken away at
-- once). true = done.
-- V5 2026-11-28 (design D14): THE FREE DIVE's start. The radio carried, out of the seat, the body over the roof (Free.Out in the
-- chassis's frame) at the car's velocity + Free.Up up; THE CAR IS KEPT (it flies on empty: the dive's own car, so the judge's
-- "another car" rule leaves it alone); never the far focus; the ground asked for at once; no missionEvent (the quest and RING
-- RUN never hear a free dive).
local function bailFree(player: Player, car: Model): boolean
	local CS = svc("CharacterService")
	local ch = car.PrimaryPart :: BasePart
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root or not root:IsA("BasePart") or not CS then
		return false
	end
	local F: any = (K :: any).Free
	local out = if typeof(F.Out) == "Vector3" then F.Out else Vector3.new(0, 4.7, -1)
	local up = tonumber(F.Up) or 8
	local vel = ch.AssemblyLinearVelocity + Vector3.new(0, up, 0)
	local look = ch.CFrame.LookVector
	local paint = car:GetAttribute("Paint")
	local RS = svc("RadioService")
	if RS and RS.carry then
		pcall(RS.carry, RS, player)
	end
	CS:unseat(player, nil, true) -- (out of the seat where it is; the car flies on)
	local h = Skydive.flat(look) or Skydive.flat(vel) or Vector3.new(0, 0, 1)
	local at = (ch.CFrame * CFrame.new(out)).Position
	char:PivotTo(CFrame.lookAt(at, at + h))
	pcall(function()
		root.AssemblyLinearVelocity = vel
	end)
	local now = os.clock()
	local st = newDiveState(at, vel, now)
	st.free = true
	st.car = car
	dives[player] = st
	setLook(player, paint)
	setAttr(player, "SkyFree", true)
	setAttr(player, "Skydive", "Fall")
	clearArm(player)
	focus(player, false) -- (never the far focus on a flying body)
	st.asked = true -- (a free dive is low: the ground under the body is asked for at once, not the islet's)
	local under = Vector3.new(at.X, at.Y - 60, at.Z)
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(under, 5)
		end)
	end)
	vestOn(player)
	local hint = countDive(player)
	Net.fire(player, "Skydive", "start", {
		pos = at, vel = vel, look = h, hint = hint, total = 0, need = 0, auto = false, free = true,
		glider = SkydiveService.gliderOf(player),
	})
	return true
end

function SkydiveService:bail(player: Player, car: Model, _auto: boolean?): boolean
	local ok, kind = SkydiveService:canBail(player, car)
	if not ok then
		return false
	end
	if kind == "free" then -- V5 2026-11-28
		return bailFree(player, car)
	end
	local CS = svc("CharacterService")
	local VS = svc("VehicleService")
	local ch = car.PrimaryPart :: BasePart
	local pos = ch.Position
	local vel = ch.AssemblyLinearVelocity
	local look = ch.CFrame.LookVector
	local paint = car:GetAttribute("Paint")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root or not root:IsA("BasePart") then
		return false
	end
	-- SKYDIVE 2: the radio goes with the diver (before the seat is left: the Sound moves from the car to the body)
	local RS = svc("RadioService")
	if RS and RS.carry then
		pcall(RS.carry, RS, player)
	end
	CS:unseat(player, nil, true) -- (out of the seat, not placed by a door: the car is about to go)
	local h = Skydive.flat(look) or Skydive.flat(vel) or Vector3.new(0, 0, 1)
	local at = pos + Vector3.new(0, 1.5, 0)
	char:PivotTo(CFrame.lookAt(at, at + h))
	pcall(function()
		root.AssemblyLinearVelocity = vel
	end)
	local now = os.clock()
	local st = newDiveState(at, vel, now)
	dives[player] = st
	setLook(player, paint) -- V5 2026-11-28: SkyPaint + SkyGlider
	setAttr(player, "Skydive", "Fall")
	if VS and VS.despawn then
		VS:despawn(player)
	end
	clearArm(player)
	focus(player, false) -- SKYDIVE 3 2026-11-26: never the far focus on a flying body (askGround's header)
	if at.Y <= groundBelow() then -- SKYDIVE 4 2026-11-27: a bail-out is low: the ground at once
		st.asked = true
		askGround(player)
	end
	local hint = countDive(player)
	vestOn(player) -- SKYDIVE 3: the lifejacket for every dive (the old way in too)
	Net.fire(player, "Skydive", "start", { pos = at, vel = vel, look = h, hint = hint, total = #Skydive.rings(), need = K.Mission.Need, auto = false, glider = SkydiveService.gliderOf(player) })
	missionEvent(player, "bail")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- SKYDIVE 3: THE INTRO
---------------------------------------------------------------------------------------------------------------------
local NOTICE = { chase = "chase", race = "racing", tutorial = "tutorial", arrest = "arrest", quest = "quest", busy = "busy", passenger = "busy",
	chute = "needGlider" } -- V5 2026-11-28: an intro refused for want of a glider says so

-- a pad's own checks (ok, why): why = blockedStart's | "pad" | "quest" (another quest under way: its car is not taken)
function SkydiveService:canLaunch(player: Player, car: Model?): (boolean, string?)
	local why = blockedStart(player, car, true)
	if why then
		return false, why
	end
	local ch = (car :: Model).PrimaryPart :: BasePart
	if not Skydive.padAt(ch.Position) then
		return false, "pad"
	end
	local mid = player:GetAttribute("MissionId")
	if mid ~= nil and mid ~= K.Mission.Id then
		return false, "quest"
	end
	return true, nil
end

-- the ground frame a car stood on (for VehicleService:spawn: wheels level, facing on), from its chassis
local function groundOf(car: Model): CFrame?
	local ch = car.PrimaryPart
	if not ch then
		return nil
	end
	local look = Skydive.flat(ch.CFrame.LookVector) or Vector3.new(0, 0, -1)
	local res = workspace:Raycast(ch.Position, Vector3.new(0, -12, 0), rayParams(nil))
	local y = if res then res.Position.Y else ch.Position.Y - 2.2
	local p = Vector3.new(ch.Position.X, y, ch.Position.Z)
	return CFrame.lookAt(p, p + look)
end

-- Intro.Fade s into the intro (the client's screen is black): the car away, the body held where it stands
local function take(player: Player, st: IntroState)
	if st.taken then
		return
	end
	st.taken = true
	local VS = svc("VehicleService")
	local CS = svc("CharacterService")
	local car = VS and VS.getCar and VS:getCar(player)
	local seated = CS and CS.isDriving and CS:isDriving(player) or false
	if car then
		local paint = car:GetAttribute("Paint")
		st.paint = if type(paint) == "string" then paint else nil
		local cf = groundOf(car)
		if cf then
			st.back = { cf = cf, seated = seated == true }
		end
		if seated then
			local RS = svc("RadioService")
			if RS and RS.carry then
				pcall(RS.carry, RS, player)
			end
		end
	end
	if CS and CS.rideOf and CS.unseat then
		local okR, ride = pcall(CS.rideOf, CS, player)
		if okR and ride ~= nil then
			pcall(CS.unseat, CS, player, nil, true) -- (out of the seat where it is: the car is about to go)
		end
	end
	-- RING RUN 2026-11-27: an event intro takes a car that may carry others: everyone out by its doors first (each of them is
	-- in the event too and gets their own film)
	if car and st.from == "event" and CS and CS.vacate then
		pcall(CS.vacate, CS, car)
	end
	if car and VS and VS.despawn then
		pcall(VS.despawn, VS, player)
	end
	local found = rootOf(player)
	if found then
		local root: BasePart = found
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
		end)
		st.held = root
		-- RING RUN 2026-11-27: an event film looks at Cloud Nine from wherever the player is: the far focus there, only now that
		-- the body is HELD (anchored) and before the hold (judgeIntro / "ready" move it to the hold's own)
		if st.from == "event" and root.Anchored and os.clock() < st.holdAt then
			focus(player, "film")
		end
	end
end

local function unhold(st: IntroState)
	local found = st.held
	st.held = nil
	if found then
		local root: BasePart = found
		pcall(function()
			root.Anchored = false
		end)
	end
end

-- The intro is called off before a dive (why: "gone" = the character died or went, "left", "taken" = a race or the tutorial
-- took the player): the client told (it restores at once), the body free, SkyIntro cleared, the focus the body's, the radio
-- back. The car taken at the fade is put back where it stood, the player in it if they were, for any other reason (none
-- today: kept for a future caller); not for "gone" / "left" (a new character goes by a new car as always) nor "taken" (the
-- system that took the player places them and their car).
local function endIntro(player: Player, why: string)
	local st = intros[player]
	if not st then
		return
	end
	intros[player] = nil
	unhold(st)
	setAttr(player, "SkyIntro", nil)
	focus(player, false)
	if player.Parent then
		Net.fire(player, "Skydive", "introEnd", { why = why })
	end
	if why ~= "gone" and why ~= "left" and why ~= "taken" and st.back and player.Parent then
		local VS = svc("VehicleService")
		local CS = svc("CharacterService")
		if VS and VS.getCar and VS.spawn and not VS:getCar(player) then
			local okS, car = pcall(VS.spawn, VS, player, st.back.cf)
			if okS and car and st.back.seated and CS and CS.seat and rootOf(player) then
				pcall(CS.seat, CS, player, car, "DriverSeat")
			end
		end
	end
	radioBack(player)
end
SkydiveService.endIntro = endIntro -- (checks)

-- RING RUN 2026-11-27: the state's SkyBy (who pressed the event's PLAY), for the event film's call card
local function skyBy(): number?
	local f = ReplicatedStorage:FindFirstChild("AdminAbuseState")
	local v = f and f:GetAttribute("SkyBy")
	return if type(v) == "number" and v > 0 then v else nil
end

-- Start an intro (contract V3 3.1-3.2). from = "talk" | "pad"; pad = the pad's index for "pad". (ok, why)
-- RING RUN 2026-11-27: + from "event" (cut = "event" | "run", AdminSky's order) and "again" (DIVE AGAIN: cut "jets")
function SkydiveService:intro(player: Player, from: string, pad: number?, cutAsked: string?): (boolean, string?)
	local VS = svc("VehicleService")
	local car = VS and VS.getCar and VS:getCar(player) or nil
	local isEvent, isAgain = from == "event", from == "again" -- RING RUN 2026-11-27
	local why: string? = blockedStart(player, car, from == "pad", { event = isEvent, wait = isAgain })
	if not why and not SkydiveService:owns(player) then
		why = "chute"
	end
	if not why and isAgain then -- RING RUN 2026-11-27: only for a player in the event, with time left (AdminSky.againOk)
		local okA = false
		local fn = SkydiveService.againCheck
		if fn then
			local okC, res = pcall(fn, player)
			okA = okC and res == true
		end
		if not okA then
			why = "again"
		end
	end
	if not why and (isEvent or isAgain) then -- RING RUN 2026-11-27: another quest under way keeps its player
		local mid = player:GetAttribute("MissionId")
		if mid ~= nil and mid ~= K.Mission.Id then
			why = "quest"
		end
	end
	if not why and from == "pad" then
		local ch = car and car.PrimaryPart
		if not ch or not pad or Skydive.padAt(ch.Position) ~= pad then
			why = "pad"
		end
		local mid = player:GetAttribute("MissionId")
		if not why and mid ~= nil and mid ~= K.Mission.Id then
			why = "quest"
		end
	end
	if not why and not rootOf(player) then
		why = "busy"
	end
	if why then
		local key = NOTICE[why]
		if key then
			tell(player, key)
		end
		return false, why
	end
	local r = record(player)
	local cuts: any = K.Intro.Cuts
	local cut: string
	if isEvent then -- RING RUN 2026-11-27: the event's own cut ("event" = PLAY, "run" = START)
		cut = if type(cutAsked) == "string" and cuts[cutAsked] ~= nil and (cutAsked == "event" or cutAsked == "run") then cutAsked else "run"
	elseif isAgain then -- RING RUN 2026-11-27: DIVE AGAIN: the short jets cut where they stand
		cut = "jets"
	elseif from == "talk" then
		if r and not r.seen then
			cut = "full"
			r.seen = true
		else
			cut = "run"
		end
	elseif pad == 2 then
		cut = "jets"
	else
		cut = "bounce"
	end
	-- RING RUN 2026-11-27: DIVE AGAIN from the islet: where the film's copy lifts off (the car's ground, else the body's), then
	-- the wait for the car is over ("again": the quest hears "car", as when they drive it)
	local startCF: CFrame? = nil
	if isAgain then
		startCF = if car and car.Parent then groundOf(car) else nil
		if not startCF then
			local rt = rootOf(player)
			startCF = if rt then rt.CFrame else nil
		end
		if waits[player] then
			finishWait(player, "again")
		end
	end
	local now = os.clock()
	local t0 = workspace:GetServerTimeNow()
	local load = if isEvent then tonumber((K.Intro :: any).EventLoad) or 0 else 0 -- RING RUN 2026-11-27: the event film may wait for Cloud Nine
	local st: IntroState = {
		cut = cut, pad = if from == "pad" then pad else nil, from = from, skip = cut ~= "full" and cut ~= "event", t0 = t0, c0 = now,
		holdAt = now + (tonumber(cuts[cut]) or 0) + load, taken = false, held = nil, back = nil, paint = nil, ready = false, skipped = false,
	}
	intros[player] = st
	clearArm(player)
	setAttr(player, "SkyIntro", t0)
	local msg: any = { cut = cut, pad = st.pad, skip = st.skip, t0 = t0, apex = K.Launch.Apex }
	if isEvent then -- RING RUN 2026-11-27
		msg.event = true
		msg.by = skyBy()
	elseif isAgain then
		msg.start = startCF
	end
	Net.fire(player, "Skydive", "intro", msg)
	task.delay(K.Intro.Fade, function()
		if intros[player] == st then
			local ok, err = pcall(take, player, st)
			if not ok then
				warn("[SkydiveService] intro take:", err)
			end
		end
	end)
	return true, nil
end

-- RING RUN 2026-11-27 (design 3.5): the first car slot of `which` with no other car within Car.SlotClear studs (flat); all
-- taken: slot 1 (VehicleService's spawn guard finds it a clear spot). The player's own car is not counted (it goes first).
local function freeSlot(player: Player, which: string): number
	local n = Skydive.carSlots(which)
	local folder = workspace:FindFirstChild("Cars")
	if n <= 1 or not folder then
		return 1
	end
	local clear = tonumber((K.Car :: any).SlotClear) or 9
	local taken: { Vector3 } = {}
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Owner") ~= player.UserId then
			local pp = (m :: Model).PrimaryPart
			if pp then
				table.insert(taken, pp.Position)
			end
		end
	end
	for i = 1, n do
		local at = Skydive.carGround(which, i).Position
		local free = true
		for _, p in taken do
			if (Vector3.new(p.X, 0, p.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude < clear then
				free = false
				break
			end
		end
		if free then
			return i
		end
	end
	return 1
end
SkydiveService.freeSlot = freeSlot -- (checks)

-- the islet's car: put down now and waiting (the dive's own). Under pcalls: never stops a start or a landing.
local function putIsletCar(player: Player): Model?
	local VS = svc("VehicleService")
	if not VS or not VS.spawn then
		return nil
	end
	local okS, slot = pcall(freeSlot, player, "islet") -- RING RUN 2026-11-27: the first free slot
	local ok, res = pcall(VS.spawn, VS, player, Skydive.carGround("islet", if okS then slot else 1))
	if not ok then
		warn("[SkydiveService] islet car:", res)
		return nil
	end
	return res
end

-- The dive starts from the intro's hold (contract V3 3.4): on "dive", by itself HoldMax s after the hold began.
local function startDive(player: Player, st: IntroState)
	if intros[player] ~= st then
		return
	end
	if not st.taken then
		take(player, st)
	end
	local foundRoot = rootOf(player)
	local char = player.Character
	if not foundRoot or not char then
		endIntro(player, "gone")
		return
	end
	local root: BasePart = foundRoot
	intros[player] = nil
	unhold(st)
	local pos, vel, look = Skydive.diveStart()
	char:PivotTo(CFrame.lookAt(pos, pos + look))
	pcall(function()
		root.AssemblyLinearVelocity = vel
	end)
	local now = os.clock()
	local d = newDiveState(pos, vel, now)
	d.intro, d.start = true, pos
	d.prev = nil -- (the settle test takes the first sample)
	dives[player] = d
	setLook(player, st.paint) -- V5 2026-11-28: SkyPaint + SkyGlider
	setAttr(player, "Skydive", "Fall")
	setAttr(player, "SkyIntro", nil) -- (after Skydive is set: no moment with neither)
	focus(player, false) -- SKYDIVE 3 2026-11-26: the body's own again BEFORE it flies (askGround's header)
	-- SKYDIVE 4 2026-11-27: no askGround here: the dive starts over the sky stage; the judge asks once under Sky.Band.top
	if pos.Y <= groundBelow() then
		d.asked = true
		askGround(player)
	end
	local hint = countDive(player)
	vestOn(player)
	Net.fire(player, "Skydive", "start", { pos = pos, vel = vel, look = look, hint = hint, total = #Skydive.rings(), need = K.Mission.Need, auto = true, intro = true, glider = SkydiveService.gliderOf(player) })
	missionEvent(player, "bail")
	d.car = putIsletCar(player) -- (Skydive is set: RadioService keeps the radio with the diver)
end
SkydiveService.startDive = function(player: Player) -- (checks)
	local st = intros[player]
	if st then
		startDive(player, st)
	end
end

-- the client's word about the intro: "ready" | "skip" | "dive"
local function onIntroMessage(player: Player, action: string)
	local st = intros[player]
	if not st then
		return
	end
	local now = os.clock()
	local cuts: any = K.Intro.Cuts
	local due = st.c0 + (tonumber(cuts[st.cut]) or 0) - K.Intro.Early
	if action == "ready" then
		st.ready = true
		if now >= due or st.skipped then
			focus(player, true)
		end
	elseif action == "skip" then
		if st.skip and not st.skipped and now - st.c0 >= K.Intro.SkipAfter then
			st.skipped = true
			st.holdAt = math.min(st.holdAt, now)
			if not st.taken then
				take(player, st)
			end
			focus(player, true)
		end
	elseif action == "dive" then
		if now >= due or st.skipped then
			startDive(player, st)
		end
	end
end

-- ARROW PAD UP 2026-11-28 (user: "standong on the arrow -> instead of taking you skydiving again, it should take you to the top of
-- the city"): a stop on the ISLET's pad (pad 2) no longer starts a dive. The game's own fade, the car with its driver moved to
-- the runway's head on Cloud Nine (the put-back's spot, the first free slot), the fade back. No glider is needed for it. Up
-- there the runway, THE BOUNCER and pad 1 start a dive as before. Nothing else may start for the player meanwhile (`placing`).
local function toTop(player: Player, car: Model)
	local VS = svc("VehicleService")
	if not VS or not VS.teleport or not VS.getCar then
		return
	end
	placing[player] = true
	setAttr(player, "SkyArm", nil) -- (the pad's arming ring goes at once; the arm itself stays `done` until the car has left the pad)
	setAttr(player, "SkyPad", nil)
	Net.fire(player, "Mission", "fall", { id = "skydive", phase = "out" })
	task.delay(FADE_OUT + 0.05, function()
		local placed = false
		if player.Parent and car.Parent and VS:getCar(player) == car then
			local okS, slot = pcall(freeSlot, player, "runway")
			local ok, res = pcall(VS.teleport, VS, player, Skydive.carGround("runway", if okS then slot else 1))
			placed = ok and res == true
			if not ok then
				warn("[SkydiveService] to the top:", res)
			end
		end
		placing[player] = nil
		if player.Parent then
			Net.fire(player, "Mission", "fall", { id = "skydive", phase = "in", placed = placed })
		end
	end)
end
SkydiveService.toTop = toTop -- (checks)

-- the arming is over: start the intro, offer the parachute, or say why not (once per stop on the pad)
local function tryLaunch(player: Player, car: Model, arm: ArmState)
	local ok, why = SkydiveService:canLaunch(player, car)
	if not ok then
		local key = why and NOTICE[why]
		if key then
			tell(player, key)
		end
		return
	end
	if arm.pad == 2 then -- ARROW PAD UP 2026-11-28: the islet's pad takes the car to the top of the city
		toTop(player, car)
		return
	end
	if not SkydiveService:owns(player) then
		-- V5 2026-11-28 (design G5): no sale on the pad (was Net "offer"): the notice YOU NEED A GLIDER, once per stop (the arm's
		-- `done` keeps it from coming again until the car has left the pad), and nothing else
		arm.offered = true
		tell(player, "needGlider")
		return
	end
	SkydiveService:intro(player, "pad", arm.pad)
end

-- (V5 2026-11-28: onBuy, the pad card's BUY, is GONE with the sale; the "buy" word is ignored)

-- every driver's car against the pads
local function scanPads(now: number)
	local VS = svc("VehicleService")
	local CS = svc("CharacterService")
	if not K.Enabled or not VS or not VS.getCar then
		return
	end
	local A = K.Launch.Arm
	for _, player in Players:GetPlayers() do
		if busy(player) then
			continue
		end
		local car = VS:getCar(player)
		local ch = car and car.PrimaryPart
		local pad = if ch and CS and CS.isDriving and CS:isDriving(player) then Skydive.padAt(ch.Position) else nil
		local arm = arms[player]
		if not pad or not ch then
			if arm then
				clearArm(player)
			end
			continue
		end
		local still = ch.AssemblyLinearVelocity.Magnitude <= A.Still
		if arm and arm.pad ~= pad then
			clearArm(player)
			arm = nil
		end
		if not arm then
			if still then
				arms[player] = { pad = pad, t0 = now, done = false, offered = false }
				setAttr(player, "SkyPad", pad)
				setAttr(player, "SkyArm", workspace:GetServerTimeNow())
			end
		elseif not arm.done then
			if not still then
				clearArm(player) -- (rolled on: the ring starts again at the next stop)
			elseif now - arm.t0 >= A.Time then
				arm.done = true
				tryLaunch(player, car :: Model, arm)
			end
		end
		-- (arm.done: nothing more until the car has left the pad: no notice or offer twice for one stop)
	end
end

-- SKYDIVE 2b 2026-11-23, THE EDGE: a driver whose car has left the runway's end and is falling (the jump zone, sinking at
-- least JumpZone.AutoSink) dives BY ITSELF: SkydiveService:bail with every check of the EXIT way (a parachute owned, off the
-- ground, no chase / race / arrest / passenger). No parachute or any other refusal: nothing, the car falls as before.
local function scanEdge()
	local sink = (K.JumpZone :: any).AutoSink
	local VS = svc("VehicleService")
	if not K.Enabled or type(sink) ~= "number" or not VS or not VS.getCar then
		return
	end
	for _, player in Players:GetPlayers() do
		if busy(player) then
			continue
		end
		local car = VS:getCar(player)
		local ch = car and car.PrimaryPart
		if car and ch and Skydive.inJumpZone(ch.Position) and ch.AssemblyLinearVelocity.Y <= -sink then
			SkydiveService:bail(player, car)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The dive's end
---------------------------------------------------------------------------------------------------------------------
local function clearAttrs(player: Player)
	setAttr(player, "Skydive", nil)
	setAttr(player, "SkyPaint", nil)
	setAttr(player, "SkyGlider", nil) -- V5 2026-11-28
	setAttr(player, "SkyFree", nil) -- V5 2026-11-28
end

-- V5 2026-11-28 (design D14): THE FREE DIVE'S END, whatever ends it (a touch-down: where = "islet" | "sea" | "ground" | "land";
-- the judge: "judge" | "bounds" | "time"): the dive just stops where the body is (no put-back, no placing), nothing of it
-- left on the player, the radio back, the client told. No missionEvent.
local function endFree(player: Player, st: DiveState, where: string)
	st.over = true
	dives[player] = nil
	clearAttrs(player)
	vestOff(player)
	radioBack(player)
	focus(player, false)
	if player.Parent then
		Net.fire(player, "Skydive", "end", { result = "free", where = where })
	end
end
SkydiveService.endFree = function(player: Player, where: string) -- (checks)
	local st = dives[player]
	if st and st.free then
		endFree(player, st, where)
	end
end

-- V5 2026-11-28: the free dive's world: the Map's WorldMin / WorldMax (x and z both ways, y only below), as
-- VehicleService.worldBounds reads them; no attributes = no bounds
local function inWorld(p: Vector3): boolean
	local map = workspace:FindFirstChild("Map")
	local mn = map and map:GetAttribute("WorldMin")
	local mx = map and map:GetAttribute("WorldMax")
	if typeof(mn) ~= "Vector3" or typeof(mx) ~= "Vector3" then
		return true
	end
	return p.X >= mn.X and p.X <= mx.X and p.Z >= mn.Z and p.Z <= mx.Z and p.Y >= mn.Y
end

-- SKYDIVE chase-hole 2026-11-22: the safety net. ChaseService starts no chase while the attribute Skydive (or SkyIntro) is
-- set; if a diver has Heat > 0 anyway when they or their car are about to be placed, the chase ends first by ChaseService's
-- own no-pay, no-fine path (setMode "None" as from the profile), then the placing goes on as before. Under a pcall: an error
-- here never stops the put-back or the islet car.
function endChaseFirst(player: Player)
	local ok, err = pcall(function()
		local Chase = svc("ChaseService")
		local heat = tonumber(player:GetAttribute("Heat")) or 0
		if heat <= 0 and Chase and Chase.heatOf then
			heat = tonumber(Chase:heatOf(player)) or 0
		end
		if heat > 0 and Chase and Chase.setMode then
			Chase:setMode(player, "None", true)
		end
	end)
	if not ok then
		warn("[SkydiveService] chase end:", err)
	end
end
SkydiveService.endChaseFirst = endChaseFirst -- (checks)

-- the wait for the car is over (why: "car" = driving their own car, "wait" = Intro.CarWait ran out, "gone" = the character
-- died or went): SkyCar cleared, the lifejacket off, the radio back, the quest told
function finishWait(player: Player, why: string) -- (RING RUN 2026-11-27: declared at the top)
	local w = waits[player]
	if not w then
		return
	end
	waits[player] = nil
	setAttr(player, "SkyCar", nil)
	vestOff(player)
	radioBack(player)
	missionEvent(player, "car", { enough = w.enough, why = why })
end

-- Landed on the islet: the score (the bull's-eye alone), the quest told; SKYDIVE 3: the car owed (SkyCar), the car waiting
-- (put again if it is gone).
local function landIslet(player: Player, st: DiveState, pos: Vector3)
	st.over = true
	dives[player] = nil
	local enough = st.count >= K.Mission.Need
	waits[player] = { at = os.clock(), enough = enough }
	setAttr(player, "SkyCar", true) -- (before Skydive goes: no moment with neither)
	clearAttrs(player)
	focus(player, false)
	local dist = Skydive.bullDist(pos)
	local score = Skydive.score(st.count, dist)
	local r = record(player)
	local newBest = false
	if r and score > (r.best or 0) then
		r.best = score
		newBest = true
	end
	endChaseFirst(player)
	local VS = svc("VehicleService")
	local car = VS and VS.getCar and VS:getCar(player) or nil
	if not car then
		car = putIsletCar(player)
	end
	local carAt: Vector3? = nil
	if car and car.PrimaryPart then
		carAt = car.PrimaryPart.Position
	end
	Net.fire(player, "Skydive", "end", {
		result = "islet", rings = st.count, total = #Skydive.rings(), dist = math.floor(dist / K.Hud.StudsPerM + 0.5),
		score = score, best = r and r.best or score, newBest = newBest, need = K.Mission.Need, enough = enough,
	})
	missionEvent(player, "land", { rings = st.count, score = score, enough = enough, car = carAt })
end

-- The sea, anything else, the judge or the clock: the game's own fade, the car at the runway's head, the player in it.
local function putBack(player: Player, st: DiveState?, why: string)
	if st then
		st.over = true
	end
	dives[player] = nil
	placing[player] = true
	setAttr(player, "SkyPaint", nil)
	setAttr(player, "Skydive", "Back") -- (until the car is down: the client tears its rig down; no CALL CAR meanwhile)
	clearArm(player)
	focus(player, false)
	Net.fire(player, "Mission", "fall", { id = "skydive", phase = "out" })
	Net.fire(player, "Skydive", "end", { result = why, rings = st and st.count or 0, total = #Skydive.rings() })
	missionEvent(player, "putback", { why = why })
	local function place(tries: number)
		if not player.Parent then
			placing[player] = nil
			return
		end
		endChaseFirst(player)
		local VS = svc("VehicleService")
		local CS = svc("CharacterService")
		local car: Model? = nil
		if VS and VS.spawn then
			local okS, slot = pcall(freeSlot, player, "runway") -- RING RUN 2026-11-27: the first free slot
			local ok, res = pcall(VS.spawn, VS, player, Skydive.carGround("runway", if okS then slot else 1))
			car = if ok then res else nil
		end
		local seated = false
		if car and CS and CS.root and CS:root(player) then
			local ok, res = pcall(CS.seat, CS, player, car, "DriverSeat")
			seated = ok and res == true
		end
		if not seated and tries > 0 and car and CS and CS.root and CS:root(player) then
			task.delay(K.PutBack.Retry, place, tries - 1)
			return
		end
		if not seated and car and CS and CS.placeBeside then
			pcall(CS.placeBeside, CS, player, car)
		end
		placing[player] = nil
		vestOff(player) -- SKYDIVE 3 (under the fade)
		clearAttrs(player)
		radioBack(player) -- SKYDIVE 3: by name (the new car may have come while Skydive still said "Back")
		Net.fire(player, "Mission", "fall", { id = "skydive", phase = "in", placed = car ~= nil })
	end
	task.delay(FADE_OUT + 0.05, place, K.PutBack.Tries)
end
SkydiveService.putBack = function(player: Player, why: string) -- (checks)
	putBack(player, dives[player], why)
end

-- LAND HERE 2026-11-28 (user: "jumping off the floating island shouldnt fade black and teleport you back when you hit something or
-- touch ground"): a course dive that comes down on the ground, or stops on anything solid, just ENDS WHERE THE BODY IS, as a free
-- dive does: no fade, no put-back, nobody placed; nothing of the dive left on the player, the radio back. The quest and the RING RUN
-- hear "putback" as before (the rings start again / the count is kept), so nothing of theirs changes. The player's car stays where the
-- dive put it (the islet): CALL CAR brings it. The judge, the area and the clock keep the put-back. (The SEA kept it too until the same day's
-- "WATER TOO" below: now it ends in place as well.)
local function landHere(player: Player, st: DiveState, where: string)
	st.over = true
	dives[player] = nil
	setAttr(player, "SkyPaint", nil)
	clearArm(player)
	clearAttrs(player)
	vestOff(player)
	radioBack(player)
	focus(player, false)
	if player.Parent then
		Net.fire(player, "Skydive", "end", { result = where, rings = st.count, total = #Skydive.rings(), here = true })
	end
	missionEvent(player, "putback", { why = where, here = true })
end
SkydiveService.landHere = function(player: Player, where: string) -- (checks)
	local st = dives[player]
	if st and not st.free then
		landHere(player, st, where)
	end
end

-- Whatever of the skydive is under way just stops (the character died or went, another system took the player): nothing
-- placed (CharacterService puts a new character by a new car), nothing of it left on the player.
local function drop(player: Player, why: string)
	if intros[player] then
		endIntro(player, why)
	end
	local st = dives[player]
	if st then
		st.over = true
		dives[player] = nil
		clearAttrs(player)
		focus(player, false)
		vestOff(player)
		radioBack(player)
		if not st.free then -- V5 2026-11-28: nobody hears of a free dive
			missionEvent(player, "putback", { why = why })
		end
	end
	if waits[player] then
		finishWait(player, why)
	end
end
SkydiveService.drop = drop -- (checks)

---------------------------------------------------------------------------------------------------------------------
-- The judge
---------------------------------------------------------------------------------------------------------------------
-- what a ray straight down from p finds within Land.Probe: nil | { water = true } | { y }
local function below(player: Player, p: Vector3): any?
	local res = workspace:Raycast(p, Vector3.new(0, -K.Land.Probe, 0), rayParams(player))
	if not res then
		return nil
	end
	if res.Material == Enum.Material.Water then
		return { water = true }
	end
	return { y = res.Position.Y }
end

local function open(player: Player, st: DiveState, now: number)
	if st.phase ~= "fall" then
		return
	end
	st.phase = "canopy"
	st.switchT = now
	setAttr(player, "Skydive", "Canopy")
end

local function judge(player: Player, st: DiveState, now: number)
	local root = rootOf(player)
	if not root then
		drop(player, "gone")
		return
	end
	-- SKYDIVE review: a diver has no car of their own but the dive's (SKYDIVE 3: the islet's, put down at the start); one that
	-- has another car, or is in a race or its lobby, was taken over by another system: the dive just stops
	local VS = svc("VehicleService")
	local has = VS and VS.getCar and VS:getCar(player)
	if (has ~= nil and has ~= st.car) or player:GetAttribute("RaceState") ~= nil then
		drop(player, "taken")
		return
	end
	local pos = root.Position
	local nowS = workspace:GetServerTimeNow() -- SKYDIVE 4 2026-11-27: the sample's server time (the movers' judge)
	-- SKYDIVE 3: the server put the body at the apex; until its client has it there (SETTLE_R) the samples are not judged
	if st.start then
		if (pos - st.start).Magnitude <= SETTLE_R then
			st.start = nil
			st.prev, st.prevT, st.prevS = pos, now, nowS
			st.prev2, st.prev2T = nil, nil
			st.samples = { { t = now, y = pos.Y } }
		elseif now - st.bailT <= SETTLE_T then
			return
		else
			st.start = nil -- (still not there: judged from here on as any dive)
		end
	end
	-- SKYDIVE 4 2026-11-27: the ground asked for once, as the diver first comes down to the cloud deck's white-out
	if not st.asked and pos.Y <= groundBelow() then
		st.asked = true
		askGround(player)
	end
	local prev, dt = st.prev, now - st.prevT
	if prev and dt > 0 and dt <= K.Judge.MaxGap then
		-- a flight a real dive could make
		local boostAge = if st.ringT then now - st.ringT else nil
		local ok = Skydive.plausibleStep(prev, pos, dt, now - st.bailT, st.carry, st.launch, boostAge, now - st.carryT)
		-- RING JITTER 2026-11-28 (user: "some of the rings dont register when skydiving"): the body is the client's and its
		-- positions reach the server in packets: one 0.1 s sample can hold 1 or 3 packets' worth of flight, so a step read alone
		-- shows up to 1.5 x the true speed. At a full sideways track (150) the flat cap leaves 1.47 x, and the diver's own client
		-- adds a ring's boost the moment it crosses (before this judge has counted that ring: 195 against the same cap, 1.13 x):
		-- such a step was "fast", and the ring crossed in it was dropped. Now (1) a step that fails alone but is plausible
		-- together with the step before it (the same way over both steps' time) is jitter, not a cheat; (2) for COUNTING A RING
		-- the step is judged with a ring's boost room in it (the boost of the very ring being crossed). A teleport fails both.
		local p2, p2T = st.prev2, st.prev2T
		local two = p2 ~= nil and p2T ~= nil and now - (p2T :: number) <= K.Judge.MaxGap
		if not ok and two then
			ok = Skydive.plausibleStep(p2 :: Vector3, pos, now - (p2T :: number), now - st.bailT, st.carry, st.launch, boostAge, now - st.carryT)
		end
		local okRing = ok
		if not okRing then
			okRing = Skydive.plausibleStep(prev, pos, dt, now - st.bailT, st.carry, st.launch, 0, now - st.carryT)
			if not okRing and two then
				okRing = Skydive.plausibleStep(p2 :: Vector3, pos, now - (p2T :: number), now - st.bailT, st.carry, st.launch, 0, now - st.carryT)
			end
		end
		-- the rings on the swept path (only on a plausible one: never through a teleport); a ring pays nothing; the word to the
		-- client is its boost, and from now the speed rules leave room for it
		-- SKYDIVE 4: judged at the samples' server times (a moving ring where it was)
		-- V5 2026-11-28: a free dive counts no ring (speed plausibility only)
		if okRing and not st.free then
			for _, i in Skydive.crossed(prev, pos, st.got, nowS, st.prevS) do
				st.got[i] = true
				st.count += 1
				st.ringT = now
				Net.fire(player, "Skydive", "ring", { index = i, got = st.count, total = #Skydive.rings() })
				missionEvent(player, "ring", { index = i, got = st.count })
			end
		end
		table.insert(st.samples, { t = now, y = pos.Y })
		while #st.samples > 2 and now - st.samples[1].t > K.Judge.Window + 0.5 do
			table.remove(st.samples, 1)
		end
		if not ok or not Skydive.sinking(st.samples, now, st.bailT) then
			st.strikes += 1
		else
			st.strikes = 0
		end
	end
	st.prev2, st.prev2T = st.prev, st.prevT -- RING JITTER 2026-11-28: the sample before the last
	st.prev, st.prevT, st.prevS = pos, now, nowS
	-- V5 2026-11-28 (design D14): THE FREE DIVE: the judge, the world's bounds, the clock and any touch-down just end it there
	if st.free then
		if st.strikes >= K.Judge.Strikes then
			endFree(player, st, "judge")
		elseif not inWorld(pos) then
			endFree(player, st, "bounds")
		elseif now - st.bailT > K.Judge.MaxTime then
			endFree(player, st, "time")
		else
			local w = Skydive.classify(pos, below(player, pos))
			if w ~= nil then
				endFree(player, st, w :: string)
			elseif st.claimed and now - st.claimed > 1 then
				endFree(player, st, "land")
			end
		end
		return
	end
	if st.strikes >= K.Judge.Strikes then
		putBack(player, st, "judge")
		return
	end
	if not Skydive.inArea(pos) then
		putBack(player, st, "area")
		return
	end
	if now - st.bailT > K.Judge.MaxTime then
		putBack(player, st, "time")
		return
	end
	if pos.Y <= K.Stream.FocusBelow then
		focus(player, false)
	end
	-- V5 2026-11-28: the fallback auto-open only while no hand switch was made at or under the floor (st.noAuto)
	if st.phase == "fall" and pos.Y <= K.Canopy.AutoOpenY and not st.noAuto then
		open(player, st, now)
	end
	local where = Skydive.classify(pos, below(player, pos))
	if where == "islet" then
		landIslet(player, st, pos)
	elseif where == "sea" then
		-- LAND HERE, WATER TOO 2026-11-28 (user: "still after touching water when skydiving i got teleported back fix that"): the sea
		-- ends the dive where the body is as the ground does (the player swims; CALL CAR brings the car); was the put-back
		landHere(player, st, "sea")
	elseif where == "ground" then
		landHere(player, st, "ground") -- LAND HERE 2026-11-28 (was the put-back)
	elseif st.claimed and now - st.claimed > 1 then
		landHere(player, st, "stuck") -- (the client stopped on something no ray under it finds: a cliff face; LAND HERE: was the put-back)
	end
end

-- an intro's pass: the body still there, nothing else took the player, the hold's focus, the dive by itself after HoldMax
local function judgeIntro(player: Player, st: IntroState, now: number)
	if not rootOf(player) then
		endIntro(player, "gone")
		return
	end
	if player:GetAttribute("RaceState") ~= nil or player:GetAttribute("TutorialActive") == true then
		endIntro(player, "taken")
		return
	end
	if now >= st.holdAt then
		focus(player, true)
	end
	if now >= st.holdAt + K.Intro.HoldMax then
		startDive(player, st)
	end
end

-- the wait for the car: in it, out of time, or gone
local function judgeWait(player: Player, w: WaitState, now: number)
	local CS = svc("CharacterService")
	if CS and CS.isDriving and CS:isDriving(player) then
		finishWait(player, "car")
	elseif not rootOf(player) then
		finishWait(player, "gone")
	elseif now - w.at >= K.Intro.CarWait then
		finishWait(player, "wait")
	end
end

-- One pass (the loop in Start; the sim calls it with its own clock): the pads, the edge, the intros, the dives, the waits.
function SkydiveService.tick(now: number?)
	local t = now or os.clock()
	local okP, errP = pcall(scanPads, t)
	if not okP then
		warn("[SkydiveService] pads:", errP)
	end
	local okE, errE = pcall(scanEdge) -- SKYDIVE 2b 2026-11-23
	if not okE then
		warn("[SkydiveService] edge:", errE)
	end
	for player, st in intros do
		local ok, err = pcall(judgeIntro, player, st, t)
		if not ok then
			warn("[SkydiveService] intro:", err)
		end
	end
	for player, st in dives do
		if not st.over then
			local ok, err = pcall(judge, player, st, t)
			if not ok then
				warn("[SkydiveService] judge:", err)
			end
		end
	end
	for player, w in waits do
		local ok, err = pcall(judgeWait, player, w, t)
		if not ok then
			warn("[SkydiveService] wait:", err)
		end
	end
end

local function onSkydive(player: Player, action: string)
	if type(action) ~= "string" then
		return
	end
	if action == "buy" then -- V5 2026-11-28: the sale is gone: ignored
		return
	end
	if action == "ready" or action == "skip" or action == "dive" then
		onIntroMessage(player, action)
		return
	end
	if action == "again" then -- RING RUN 2026-11-27: DIVE AGAIN (the event's players only: SkydiveService.againCheck)
		SkydiveService:intro(player, "again")
		return
	end
	local st = dives[player]
	if not st or st.over then
		return
	end
	local now = os.clock()
	-- s of the cooldown a message may be early by (the client counts from its own switch). V5 2026-11-28: Judge.SwitchSlack 0.1
	-- (was 0.4: it must stay under the 0.35 s Cooldown)
	local SLACK = tonumber((K.Judge :: any).SwitchSlack) or 0.1
	-- V5 2026-11-28: a hand switch from a root at or under AutoOpenY: the judge's fallback never opens it by itself again
	local function marked(root: BasePart?)
		if root and root.Position.Y <= K.Canopy.AutoOpenY then
			st.noAuto = true
		end
	end
	if action == "open" then
		-- V5 2026-11-28 (design D10): THE SWITCH opens AT ANY HEIGHT (the OpenMaxY test is gone); only the debounce
		local root = rootOf(player)
		if not root then
			return
		end
		if st.phase == "fall" and now - st.switchT >= K.Canopy.Cooldown - SLACK then
			marked(root)
			open(player, st, now)
		end
	elseif action == "cut" then
		-- THE SWITCH back: the canopy cut away (V5 2026-11-28: at any height, only the debounce): free fall again, carrying the
		-- canopy's speed
		local root = rootOf(player)
		if st.phase == "canopy" and root and now - st.switchT >= K.Canopy.Cooldown - SLACK then
			marked(root)
			st.phase = "fall"
			st.switchT = now
			st.carry, st.carryT = Skydive.cutCarry(), now
			setAttr(player, "Skydive", "Fall")
		end
	elseif action == "land" then
		st.claimed = st.claimed or now
		local ok, err = pcall(judge, player, st, now)
		if not ok then
			warn("[SkydiveService] land:", err)
		end
	end
end
SkydiveService.onRemote = onSkydive -- (checks)

local function onLeave(player: Player)
	local it = intros[player]
	if it then
		unhold(it)
	end
	dives[player] = nil
	intros[player] = nil
	waits[player] = nil
	arms[player] = nil
	placing[player] = nil
	focused[player] = nil
end
SkydiveService.onLeave = onLeave -- (checks)

-- RING RUN 2026-11-27: the way an intro under way began ("talk" | "pad" | "event" | "again"), nil = none (AdminSky's STOP
-- calls off the event's own intros only: SkydiveService.endIntro(player, "stopped"))
function SkydiveService.introOf(player: Player): string?
	local st = intros[player]
	return if st then st.from else nil
end

-- (checks) the state of one player
function SkydiveService.debug(player: Player): any
	local st = dives[player]
	if st then
		return { phase = st.phase, count = st.count, got = table.clone(st.got), strikes = st.strikes, over = st.over, carry = st.carry, car = st.car, intro = st.intro,
			asked = st.asked, free = st.free, noAuto = st.noAuto } -- (V5 2026-11-28: + free, noAuto)
	end
	local it = intros[player]
	if it then
		return { intro = true, cut = it.cut, pad = it.pad, skip = it.skip, taken = it.taken, held = it.held ~= nil, ready = it.ready, skipped = it.skipped }
	end
	local w = waits[player]
	if w then
		return { wait = true, enough = w.enough }
	end
	local a = arms[player]
	if a then
		return { arm = true, pad = a.pad, done = a.done, offered = a.offered }
	end
	return if placing[player] then { placing = true } else nil
end
function SkydiveService.debugCount(): number
	local n = 0
	for _, t in { dives, intros, waits, arms, placing, focused } :: { any } do
		for _ in t do
			n += 1
		end
	end
	return n
end

function SkydiveService:Init()
	Net.on("Skydive", onSkydive)
	local DS = svc("DataService")
	if DS and DS.addSanitizer then
		DS:addSanitizer(function(profile: any, raw: any)
			profile.skydive = sanitize(type(raw) == "table" and raw.skydive or nil)
			migrate(profile) -- V5 2026-11-28 (design G2): the old parachute = CLASSIC; a glider equipped when one is owned
		end, "SkydiveService")
	end
	Players.PlayerRemoving:Connect(onLeave)
end

function SkydiveService:Start()
	local acc = 0
	local step = 1 / K.Judge.Hz
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= step then
			acc = 0
			SkydiveService.tick(os.clock())
		end
	end)
	-- a character that dies or goes mid-intro, mid-dive or while the car is owed: dropped (the next pass would too; this is
	-- at once)
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function()
			drop(player, "gone")
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return SkydiveService
