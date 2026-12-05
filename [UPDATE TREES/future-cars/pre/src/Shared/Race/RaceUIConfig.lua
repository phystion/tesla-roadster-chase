--!strict
-- RaceUIConfig (ui agent, races local copy 2026-11-06): the numbers, colours and sounds of the race screens (UI/RacesPanel,
-- UI/RaceHud, UI/RaceAlerts, UI/RaceMoments; Controllers/RaceController) and the small display functions they share.
-- Display only: the server's numbers live in RaceConfig. Public (ReplicatedStorage).
--
-- User, 2026-11-06: "races can also be custom races with friends or inviting random people in the lobby ... players when races
-- starts gets a Race in: 3, etc timer with sfx. It takes them to the game." Design: [UPDATE TREES\races\SPEC.md section 2.
-- Redesign (2026-11-06, user: "for races -> dont use icons -> use actual low opacity screenshots as backdrop for each map.
-- Overall for the ui in game and hud for racing make it look cleaner and more presentible"): no icons in the race screens
-- (typography, layout, colour and each track's screenshot instead), the game's "Midnight Chrome" look (MenuKit).
-- Third pass (2026-11-06, user: "add leaderboards for fastest time for each map"): the LEADERBOARDS screens' sizes, the
-- board's fetch timings (RaceController.board / boards) and boardTime (m:ss.mmm).
-- Fourth pass (2026-11-06, user: "dont make the race automatic ... make it not skip but Join", "when you come back from race
-- have a vfx that shows the money + you got and it going into your balence"): JoinNo (a refused JOIN's reason) and the
-- payout's timings (Time.Payout*); SoonChip went with the RACES button's chip.

local RaceUIConfig = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Colours ("Midnight Chrome": UIKit charcoal / silver with the police red and blue; MenuKit.P)
RaceUIConfig.Color = {
	sky = rgb(96, 166, 255), -- SKY tracks: light-bar blue (MenuKit.P.blue)
	ground = rgb(255, 160, 72), -- GROUND tracks: street amber
	gold = rgb(255, 200, 70), -- 1st place, the host
	silver2 = rgb(206, 212, 220), -- 2nd
	bronze = rgb(222, 146, 88), -- 3rd
	green = rgb(92, 220, 120), -- GO, friends
	red = rgb(232, 58, 66), -- the start lights
	redOff = rgb(62, 20, 24), -- an unlit red lens
	greenOff = rgb(18, 52, 30), -- an unlit green lens
	best = rgb(95, 227, 255), -- a personal best (NEW BEST, my best on the boards): my colour, the cyan
	record = rgb(255, 200, 70), -- a map's record (NEW RECORD, a record I hold): the gold of 1st
	police = rgb(255, 76, 86), -- MenuKit.P.red: LEAVE, the light bar's red half
	blue = rgb(96, 166, 255), -- MenuKit.P.blue: small caps headings ("NEXT RACE"), the light bar's blue half
	cyan = rgb(95, 227, 255), -- the picked card / my row (the garage's selection colour)
	card = rgb(30, 35, 42), -- card face
	cardHi = rgb(42, 48, 57), -- card face, hover / my row
	well = rgb(14, 17, 21), -- a pressed-in area (the player list)
	panelTop = rgb(34, 39, 47), -- the RACES panel, top of its gradient
	panelBottom = rgb(19, 22, 27), -- ... and its bottom
	glass = rgb(16, 19, 24), -- the HUD readout, alert cards (smoked glass)
	line = rgb(58, 64, 73), -- hairlines (UIKit.C.hair)
	text = rgb(250, 251, 253), -- MenuKit.P.white: names, numbers
	sub = rgb(176, 184, 196), -- MenuKit.P.silver: details, small caps on dark glass
	faint = rgb(112, 120, 132), -- dimmed text (RACES off, skipped)
	ink = rgb(16, 19, 24), -- MenuKit.P.ink: text on light faces
	shotBase = rgb(10, 12, 15), -- under a track screenshot
	skyTint = rgb(40, 74, 128), -- the screenshot fallback (no atlas yet): SKY ...
	groundTint = rgb(112, 70, 34), -- ... GROUND
	shotLow = rgb(11, 13, 17), -- ... its dark end
}

-- A stroke is a darker shade of what it goes round (memory: ui-stroke-matches-fill).
function RaceUIConfig.shade(c: Color3, k: number?): Color3
	local f = k or 0.55
	return Color3.new(c.R * f, c.G * f, c.B * f)
end

function RaceUIConfig.kindColor(kind: string?): Color3
	return if kind == "Sky" then RaceUIConfig.Color.sky else RaceUIConfig.Color.ground
end

-- The word for a kind on cards (no icons: user, 2026-11-06).
function RaceUIConfig.kindWord(kind: string?): string
	return if kind == "Sky" then "SKY" else "GROUND"
end

-- A kind from a track id when the track table isn't loaded yet: sky ids start with "Sky" (SPEC 4.1).
function RaceUIConfig.kindOf(id: any): string
	return if type(id) == "string" and string.sub(id, 1, 3) == "Sky" then "Sky" else "Ground"
end

function RaceUIConfig.posColor(pos: number?): Color3
	local C = RaceUIConfig.Color
	return if pos == 1 then C.gold elseif pos == 2 then C.silver2 elseif pos == 3 then C.bronze else C.text
end

-- Track screenshots (the backdrop of every track card, the panel's NEXT RACE banner, the lobby, the heads-up and invite cards,
-- the results header). ONE 1024 x 1024 image, a FIXED layout (the trackshots agent shoots and packs it):
--   cell index = track.order - 1 (orders 1..15, unique), col = index % cols, row = index // cols,
--   ImageRectOffset = (col * stepX, row * stepY), ImageRectSize = size (16:9).
-- atlas = the uploaded image (North & Co. Games). "" = no image: RaceKit.trackShot then draws a dark gradient tinted for
-- SKY / GROUND instead, so nothing looks broken. A new atlas = a new id here; nothing else changes.
-- Display: the shot is drawn at low opacity over shotBase with a dark scrim under the text (transparency = ImageTransparency).
RaceUIConfig.TrackShots = {
	atlas = "rbxassetid://135683232126692", -- NC track shots (trackshots agent, uploaded 2026-11-06, read back pixel-exact)
	size = Vector2.new(340, 192),
	stepX = 342,
	stepY = 204,
	cols = 3,
	transparency = 0.42, -- a card at rest
	hover = 0.26, -- hovered / gamepad-selected
	picked = 0.12, -- the picked card
	banner = 0.32, -- the NEXT RACE banner, the lobby, alerts, results header
	dim = 0.72, -- RACES off / skipped
}

-- The atlas cell of a track (1-based order) as ImageRectOffset / ImageRectSize, or nil (no order / outside the atlas).
function RaceUIConfig.shotCell(order: number?): (Vector2?, Vector2?)
	local T = RaceUIConfig.TrackShots
	local o = tonumber(order)
	if not o or o < 1 or o > 64 or o ~= math.floor(o) then
		return nil, nil
	end
	local i = o - 1
	local col, row = i % T.cols, i // T.cols
	local off = Vector2.new(col * T.stepX, row * T.stepY)
	if off.X + T.size.X > 1024 or off.Y + T.size.Y > 1024 then
		return nil, nil
	end
	return off, T.size
end

-- Sounds: library audio that loads in any experience, checked in Studio (tools\ui_audio.lua: loads, length, A-weighted level of
-- the loudest 85 ms). Levels: the game's reward stinger (Roblox_UI_Tonal_Stinger at 0.4) reads -26.4 dBA; the race cues aim
-- there (beeps a little under: a pure tone carries). All through the SFX volume (SoundService.RoadsterSfx).
--   beep    9117060347 "Nasa Transmission Beep 1 (SFX)", Pro Sound Effects: a pure 2.5 kHz tone, 0.35 s steady, -23.0 dBA.
--           RACE IN 3 / 2 / 1 and the red lights at x0.6 (1.5 kHz, 0.58 s): 0.6 -> -27.4 dBA. GO at x1.2 (3 kHz) -> -24.9 dBA.
--   whoosh  15674975792 Roblox_UI_Whoosh_03 (Roblox-made, 1.1 s, -18.5 dBA): under GO and on a respawn, 0.35 -> -27.6 dBA.
--   cp      15675085146 Roblox_UI_Indicator (Roblox-made, a 609 Hz chime, peak at 0.28 s, -21 dBA): a checkpoint, x1.25, 0.5 -> -27 dBA.
--   alert   the same chime at x1: the heads-up banner and an invite, 0.45.
--   win     1842141543 "Victory Lap (sting)", APM (4.1 s, hits at once, -17.7 dBA, bass heavy): finishing 1ST, 0.4 -> -25.7 dBA.
--           Runner-up: 133000497392138 "Kinetic Victory (Sting)" (5 s, peak at 0.4 s).
--   finish  15675043410 Roblox_UI_Tonal_Stinger (the game's own reward sound): finishing 2nd or lower, 0.4.
RaceUIConfig.Sounds = {
	beep = { id = "rbxassetid://9117060347", volume = 0.6, speed = 0.6 },
	go = { id = "rbxassetid://9117060347", volume = 0.65, speed = 1.2 },
	whoosh = { id = "rbxassetid://15674975792", volume = 0.35, speed = 1 },
	cp = { id = "rbxassetid://15675085146", volume = 0.5, speed = 1.25 },
	alert = { id = "rbxassetid://15675085146", volume = 0.45, speed = 1 },
	win = { id = "rbxassetid://1842141543", volume = 0.4, speed = 1 },
	finish = { id = "rbxassetid://15675043410", volume = 0.4, speed = 1 },
}

-- Timings (s)
RaceUIConfig.Time = {
	InviteFallback = 20, -- an invite without `expires`: RaceConfig.Lobby.InviteExpiry
	GridHoldFallback = 2.5, -- RaceConfig.GridHold when it can't be read
	LightStepMax = 0.8, -- the red lights: one every this many seconds at most ...
	LightStepMin = 0.35, -- ... and at least this
	GoShow = 1.1, -- GO stays this long
	FinishShow = 3.2, -- the "1ST" moment, then the results card when they are in
	RespawnFlash = 0.45,
	CameraHoldExtra = 0.3, -- the race start (RaceController): the camera faces forward from "grid" until this long after GO ...
	CameraHoldMax = 8, -- ... but never longer than this ...
	CameraGo = 0.35, -- ... and again for this long at "go"
	-- back home (RaceMoments.payout): the winnings appear this long after "end" (the car is back home and seated) ...
	PayoutDelay = 0.75,
	PayoutHold = 0.9, -- ... stay in the middle this long ...
	PayoutFly = 0.6, -- ... and fly into the HUD's balance in this long (it counts up as they land)
}

-- A refused JOIN (the server's "joinNo" { why = RaceSchedule.busy's reason, "lobby" or "tracks" }): the short reason shown
-- by the JOIN button for a moment (RaceController.joinNoText).
RaceUIConfig.JoinNo = {
	chase = "END THE CHASE FIRST",
	quest = "FINISH YOUR QUEST FIRST", -- a heist quest under way (player attribute MissionId)
	arrest = "NOT WHILE ARRESTED",
	tutorial = "FINISH THE TUTORIAL",
	away = "CAR NOT READY",
	nobody = "CALL YOUR CAR FIRST",
	racing = "ALREADY RACING",
	lobby = "LEAVE THE LOBBY FIRST",
	tracks = "NO RACES YET",
	profile = "LOADING",
	default = "CAN'T JOIN NOW",
}

-- The best-time boards (RaceController.board / boards; the server's RaceBoard function, rate 3 a second): a list is kept
-- Fresh s, asked again Retry s after a reply that was not fresh / still pending (only while a screen keeps asking for it:
-- Wanted s), never two asks closer than Gap s.
RaceUIConfig.Board = {
	Fresh = 15,
	Retry = 3,
	Wanted = 8,
	Gap = 0.4,
	Rows = 10, -- the top list shown (RaceConfig.Board.Show)
}

-- Sizes (UI units: UIController's scale applies on top).
RaceUIConfig.Size = {
	-- the RACES panel's width per screen (its height follows what the screen holds; a screen too big for the view is scaled
	-- down as a whole): menu = the hub (NEXT RACE IN / INVITE TO RACE), next = the scheduled race, pick = PICK A MAP (the 15
	-- cards), invite = INVITE players, lobby = the custom race's lobby
	-- boards = LEADERBOARDS (every map's record and my best), board = one map's fastest times
	panelW = {
		menu = { pc = 820, phone = 610 },
		next = { pc = 660, phone = 560 },
		pick = { pc = 780, phone = 610 },
		invite = { pc = 620, phone = 560 },
		lobby = { pc = 620, phone = 560 },
		boards = { pc = 780, phone = 610 },
		board = { pc = 700, phone = 600 },
	},
	count = { pc = 150, phone = 104 }, -- RACE IN number text size
	lens = { pc = 44, phone = 30 }, -- a start light
	hudW = { pc = 184, phone = 132 }, -- the race readout's width (PLACE / CHECKPOINT / TIME; the word CHECKPOINT needs the room)
	alertW = { pc = 360, phone = 340 }, -- invite / heads-up cards
	marker = Vector2.new(20, 20), -- the 3D checkpoint marker, studs
	markerOffset = 22, -- studs over the top of the checkpoint's box (a gate with no arch drawn: its big ring marks it)
	markerOverArch = 10, -- studs over a gate's drawn arch beam / a hoop's top (the box itself is taller than the arch)
	edge = { pc = 34, phone = 28 }, -- the screen-edge chevron
	edgeMargin = 40, -- px-ish (UI units) from the screen edge
}

RaceUIConfig.MilesPerStud = 0.9 / 3600 -- Config.MphPerStud 0.9: 100 studs/s reads 90 MPH, so a stud is 0.9 / 3600 miles

-- "1ST", "2ND", "3RD", "4TH" ...
function RaceUIConfig.ordinal(n: number): string
	local v = math.floor(n)
	return tostring(v) .. RaceUIConfig.suffix(v)
end

-- "ST", "ND", "RD", "TH" (the HUD draws the number and its suffix apart)
function RaceUIConfig.suffix(n: number): string
	local v = math.floor(n)
	local last2 = v % 100
	if last2 >= 11 and last2 <= 13 then
		return "TH"
	end
	local last = v % 10
	return if last == 1 then "ST" elseif last == 2 then "ND" elseif last == 3 then "RD" else "TH"
end

-- Race time: m:ss.d
function RaceUIConfig.raceTime(sec: number?): string
	local s = math.max(0, tonumber(sec) or 0)
	local m = math.floor(s / 60)
	local rest = s - m * 60
	local tenths = math.floor(rest * 10) % 10
	return string.format("%d:%02d.%d", m, math.floor(rest), tenths)
end

-- A best time (the boards, NEW BEST): m:ss.mmm from milliseconds; no time = "-:--.---"
function RaceUIConfig.boardTime(ms: number?): string
	local v = tonumber(ms)
	if not v or v ~= v or v < 0 or v == math.huge then
		return "-:--.---"
	end
	local whole = math.floor(v + 0.5)
	local m = whole // 60000
	local rest = whole - m * 60000
	return string.format("%d:%02d.%03d", m, rest // 1000, rest % 1000)
end

-- How much faster a new best is: "-1.234" (seconds, from two ms times); nil when there is nothing to compare
function RaceUIConfig.gain(ms: number?, prev: number?): string?
	local a, b = tonumber(ms), tonumber(prev)
	if not a or not b or b <= a then
		return nil
	end
	return string.format("-%.3f", (b - a) / 1000)
end

-- Countdown: m:ss (rounded up, so 0:01 shows until the moment)
function RaceUIConfig.clock(sec: number?): string
	local s = math.max(0, math.ceil(tonumber(sec) or 0))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- A lap's length on a card: "0.8 MI"
function RaceUIConfig.miles(studs: number?): string
	local mi = math.max(0, tonumber(studs) or 0) * RaceUIConfig.MilesPerStud
	return string.format(if mi < 9.95 then "%.1f MI" else "%.0f MI", mi)
end

-- "3 LAPS" / "1 LAP"
function RaceUIConfig.laps(n: number?): string
	local v = math.max(1, math.floor(tonumber(n) or 1))
	return tostring(v) .. (if v == 1 then " LAP" else " LAPS")
end

return RaceUIConfig
