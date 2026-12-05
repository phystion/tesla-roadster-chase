--!strict
-- AdminAbuse/SkyConfig (RING RUN 2026-11-27; design [update 2 tree/map-expansion/reports/A2_design.md, build contract
-- contracts/A2b_ring_run_build.md): the numbers and the rules of Admin Abuse's THIRD event, RING RUN, in one place.
-- The user: "then add an new admin abuse event a third one, where the player we have an animation where they drive up to the
-- city, then we have the regular parachute animation -> and they need to get x amount of rings in the event for a furthur rare
-- item."
--   * The admin presses PLAY (or START) on the panel's RING RUN row: on every server every free player gets the skydive's film
--     (cut "event": the drive up to Cloud Nine, then the skydive's own opening; START: the short cut "run"), then for Total s
--     they dive through the skydive's own course (Shared/SkydiveConfig), with a LENT parachute and no police.
--   * Every ring the server's judge counts (Services/SkydiveService, nothing from a client) adds 1 to the player's saved total
--     (profile.adminSky.rings). At goal() rings: the exclusive SKY RING rims; ten marks on the way (Marks).
--   * The server's side: Server/Lib/AdminSky (the event on a server), Services/AdminAbuseService (the packets, the panel),
--     Services/SkydiveService (the lent parachute, the watchers, the "event" / "again" intros). The clients: AdminAbuseController
--     (the bar's spec: barSpec()), UI/AdminEventBar, UI/AdminRunResults, UI/AdminAbusePanel, UI/SkydiveHud.
-- Every number here is the design's [MINE] unless a line says where it comes from; the contract's section 2 overrides it where
-- they differ (Total 360, goal() from the quest's Need).
--   SkyConfig.goal() -> rings                        X: ceil(GoalPerNeed x SkydiveConfig.Mission.Need) (58 at Need 23)
--   SkyConfig.markNeed(i, goal?) -> rings             the rings mark i is reached at (ceil(Marks[i].at x goal))
--   SkyConfig.marksPassed(rings, goal?) -> n          the marks that many rings have reached (0 .. #Marks)
--   SkyConfig.record(profile, id, from) -> rec?       profile.adminSky, cleaned; a fresh one for another event; nil when theirs
--                                                     is a NEWER event's (this server is behind: it leaves the record alone)
--   SkyConfig.cutSeconds(cut) -> s                    the film's length to THE HOLD (SkydiveConfig.Intro.Cuts[cut]; "run" else)
--   SkyConfig.fromFor(press, cut) -> server time      the event's clock start: press + cutSeconds(cut) + After
--   SkyConfig.isPrize(mark) -> boolean                the mark that gives the rims
--   SkyConfig.barSpec() -> spec                       what UI/AdminEventBar draws for this event (the shape: barSpec below)
-- V5 2026-11-28 (GLIDERS; design reports/V5_design.md R8, G6): THE GOAL IS 20 RINGS (Goal; goal() returns it: GoalPerNeed is
-- gone); the marks at 2, 4, .., 18 rings pay today's nine; THE TENTH MARK IS THE TARGET LANDING (Marks[10].land): an islet
-- landing with 20+ rings counted gives the ADMIN GLIDER (Config.Cosmetics.Glider.Admin) and the SKY RING rims (the row's
-- `rims`: delete it and the rims are no longer given). The parachute is no longer lent: RING RUN GIVES CLASSIC for good to
-- anyone without a glider (SkydiveService:give).
--   SkyConfig.ringMarks() -> n                        the marks a ring count can pay (the ones without `land`: 9)
--   SkyConfig.landMark() -> i                         the landing's mark (10)

local SkydiveConfig = require(script.Parent.Parent:WaitForChild("SkydiveConfig"))

local RGB = Color3.fromRGB

local SkyConfig = {}

SkyConfig.Title = "RING RUN" -- the panel row's name and the results card's title
SkyConfig.BarTitle = "FLY THROUGH THE RINGS" -- the bar's title (in the form of MONEY RUN's COLLECT THE MONEYBAGS)

-- THE CLOCK. The event runs Total s from `from` = the press + the film's cut to THE HOLD + After (the black and the build
-- before a film's picture opens: Config.Cine.DropAfter's 8 [CODE]); until = from + Total. Total 360 (the contract's 2.2: a
-- SKYDIVE 4 dive takes 119 .. 155 s; two whole dives and their films fit: 2 x (155 + 15) = 340).
-- 2026-11-28, user: "make the skydiving \"ring run\" 3 minutes": 180 (was 360). One whole dive fits (119 .. 155 s); a dive under way at
-- the end may still land and collect (Lib/AdminSky `late`), as before.
SkyConfig.Total = 180
SkyConfig.After = 8
SkyConfig.Tick = 0.25 -- s between the server's looks at each player (MONEY RUN's EventConfig.Tick)
SkyConfig.ReadyStale = 12 -- s a client's word "in the world and free" (EventReady) counts (EventConfig.ReadyStale)

-- THE FILM. PLAY = cut "event" (SkydiveConfig.Intro.Cuts.event), START = cut "run" (the shortest film that gets a car to the
-- apex: the skydive needs one). A player gets it once (saved at the order: profile.adminSky.film), when they are free, only
-- while at least the film + MinLeft s of the event is left; a refused order is asked again Retry s later, Tries times at most
-- (MONEY RUN's EventConfig.Film numbers [CODE]). After that, or with too little left: in the event with no film.
SkyConfig.Cuts = { play = "event", start = "run" }
SkyConfig.Film = { MinLeft = 45, Tries = 2, Retry = 5 }

-- DIVE AGAIN (the design's question 4, its recommended answer): Net "Skydive" "again" plays the short "jets" cut where the
-- player stands, for a player in the event while at least MinLeft s of it is left.
SkyConfig.Again = { MinLeft = 30 }

-- The results card waits until the player is on the ground and free (no Skydive / SkyIntro / SkyCar), ResultsWait s at most
-- (the client's; a dive's length).
SkyConfig.ResultsWait = 150

-- X. V5 2026-11-28 (design R8): 20 rings across a player's dives in the event (was ceil(2.5 x Need) = 58). The same number
-- as LEAP OF FAITH's Need (SkydiveConfig.Mission.Need).
SkyConfig.Goal = 20

-- THE MARKS: ten, at every tenth of X (at = the share of goal()). Their rewards are MONEY RUN's own ladder in order
-- (EventConfig.Own.Marks 1 .. 9, the same as RUN FROM THE CIA's Config.Run.Marks [CODE]).
-- In all: $56,000, 2 Street crates, 2 Pro crates. Never a Premium crate (the user's rule). Each paid once per event, written
-- into the saved record before its reward is given.
-- V5 2026-11-28: the tenth is THE TARGET LANDING (land = true): never paid by a ring count, only by an islet landing with
-- goal() rings or more counted (Server/Lib/AdminSky "land"). It gives the ADMIN GLIDER (glider) and, while `rims = true` is in
-- the row, the SKY RING rims: THE ONE ROW (delete `rims = true` and the rims are no longer given).
SkyConfig.Marks = {
	{ at = 0.1, cash = 1000 },
	{ at = 0.2, cash = 2500 },
	{ at = 0.3, crate = "Street" },
	{ at = 0.4, cash = 7500 },
	{ at = 0.5, crate = "Street" },
	{ at = 0.6, cash = 15000 },
	{ at = 0.7, crate = "Pro" },
	{ at = 0.8, cash = 30000 },
	{ at = 0.9, crate = "Pro" },
	{ at = 1.0, land = true, glider = "Admin", rims = true },
}

-- V5 2026-11-28: the landing's glider (Config.Cosmetics.Glider row; profile.owned.Glider[GliderId]); equipped only when the
-- player has none equipped.
SkyConfig.GliderSlot = "Glider"
SkyConfig.GliderId = "Admin"

-- THE RARE ITEM: Shared/Config Cosmetics.Rims row "SkyRing" (event = "Ring Run event": shown only to its owners). Granted as
-- profile.owned[RimsSlot][RimsId] = true.
SkyConfig.RimsSlot = "Rims"
SkyConfig.RimsId = "SkyRing"
SkyConfig.PrizeLabel = "EXCLUSIVE" -- under the prize, as the other events'

SkyConfig.CashReason = "Ring run" -- DataService:addCash's reason

-- THE COLOURS (UI/AdminEventBar, UI/AdminRunResults): sky blues, ice white, navy edges, in EventConfig.Theme's key names
-- (Yellow = the light end of a fill, Orange = the deep end). Every edge is a darker shade of what it goes round.
SkyConfig.Theme = {
	Yellow = RGB(226, 246, 255), -- ice white: the light end of a fill, a reached mark, the numbers
	Orange = RGB(64, 172, 255), -- sky blue: the deep end of a fill
	Edge = RGB(20, 62, 128), -- round the fills and the light words: navy
	Lip = RGB(12, 40, 88), -- the lip under a fill
	Track = RGB(16, 32, 62), -- the empty track, a mark not reached yet
	TrackEdge = RGB(7, 15, 30), -- round those
	Text = RGB(236, 247, 255), -- words over the world and on the track
	TextEdge = RGB(14, 38, 82), -- round those words, and the words on a light fill
	Dim = RGB(140, 172, 208), -- what isn't reached yet
	Ring = RGB(186, 228, 255), -- the ring of a mark not reached yet
	Panel = RGB(16, 36, 70), -- the results panel
	PanelEdge = RGB(6, 15, 32), -- round it
	Cards = {
		cash = { fill = RGB(28, 112, 196), glow = RGB(150, 220, 255), text = RGB(236, 247, 255) },
		Street = { fill = RGB(36, 84, 172), glow = RGB(140, 196, 255), text = RGB(236, 247, 255) },
		Pro = { fill = RGB(58, 66, 188), glow = RGB(160, 170, 255), text = RGB(236, 247, 255) },
		prize = { fill = RGB(124, 204, 252), glow = RGB(232, 248, 255), text = RGB(12, 40, 88), plain = true },
		none = { fill = RGB(30, 46, 74), glow = RGB(92, 122, 162), text = RGB(140, 172, 208) },
	},
}

-- PICTURES. "" = drawn by the client (the ring glyph from frames, as SkydiveHud's ringGlyph; the clock as MONEY RUN's).
-- rims: the stand-in where the 3D wheel (UI/ItemPreview "Rims", { Rims = RimsId }) can't be made: the garage's RIMS tab icon
-- (MenuKit.TabIcons.rims [CODE]). Nothing uploaded.
SkyConfig.Icons = {
	ring = "",
	clock = "",
	rims = "rbxassetid://113670776569199",
}

---------------------------------------------------------------------------------------------
-- The rules
---------------------------------------------------------------------------------------------
function SkyConfig.goal(): number
	-- V5 2026-11-28: the plain Goal (was ceil(GoalPerNeed x Need))
	return math.max(1, math.floor(tonumber(SkyConfig.Goal) or 20))
end

-- V5 2026-11-28: the marks a ring count may pay (every mark before the first `land` one) and the landing's index
function SkyConfig.ringMarks(): number
	local n = 0
	for i, m in SkyConfig.Marks do
		if m.land == true then
			break
		end
		n = i
	end
	return n
end

function SkyConfig.landMark(): number
	for i, m in SkyConfig.Marks do
		if m.land == true then
			return i
		end
	end
	return #SkyConfig.Marks + 1 -- (no landing mark: never reached)
end

function SkyConfig.markNeed(i: number, goal: number?): number
	local m = SkyConfig.Marks[i]
	if not m then
		return math.huge
	end
	local g = goal or SkyConfig.goal()
	return math.max(1, math.ceil(m.at * g - 1e-6))
end

function SkyConfig.marksPassed(rings: number, goal: number?): number
	local g = goal or SkyConfig.goal()
	local n = 0
	for i in SkyConfig.Marks do
		if rings >= SkyConfig.markNeed(i, g) then
			n = i
		else
			break
		end
	end
	return n
end

local function whole(v: any, low: number, high: number): number
	local n = tonumber(v)
	if not n or n ~= n then
		return low
	end
	return math.clamp(math.floor(n), low, high)
end

-- profile.adminSky = { id, from, film, rings, paid, best, dives } (a copy of EventRules.record's rules)
function SkyConfig.record(profile: any, id: string, from: number): any
	if type(profile) ~= "table" then
		return nil
	end
	local r = profile.adminSky
	if type(r) == "table" and r.id ~= id and (tonumber(r.from) or 0) > from then
		return nil
	end
	if type(r) ~= "table" or r.id ~= id then
		r = { id = id, from = from }
		profile.adminSky = r
	end
	r.from = from
	r.rings = whole(r.rings, 0, 1e7)
	r.paid = whole(r.paid, 0, #SkyConfig.Marks)
	r.best = whole(r.best, 0, 1e4)
	r.dives = whole(r.dives, 0, 1e5)
	r.film = if r.film == true then true else nil
	return r
end

function SkyConfig.cutSeconds(cut: string?): number
	local cuts: any = SkydiveConfig.Intro.Cuts
	local s = cut and tonumber(cuts[cut])
	return s or tonumber(cuts.run) or 9
end

function SkyConfig.fromFor(press: number, cut: string?): number
	return press + SkyConfig.cutSeconds(cut) + SkyConfig.After
end

function SkyConfig.isPrize(mark: any): boolean
	-- V5 2026-11-28: the prize is the landing's mark (was: the mark with the rims)
	return type(mark) == "table" and mark.land == true
end

-- What a mark gives, for the server's results and the client's words: { cash = $, crates = { [tier] = n }, rims = bool,
-- glider = id? (V5) } of marks 1 .. n
function SkyConfig.gifts(n: number): any
	local out: any = { cash = 0, crates = {}, rims = false, glider = nil }
	for i = 1, math.min(n, #SkyConfig.Marks) do
		local m = SkyConfig.Marks[i]
		if m.cash then
			out.cash += m.cash
		end
		if m.crate then
			out.crates[m.crate] = (out.crates[m.crate] or 0) + 1
		end
		if m.rims then
			out.rims = true
		end
		if m.glider then
			out.glider = m.glider
		end
	end
	return out
end

-- THE BAR's spec (UI/AdminEventBar: one bar for MONEY RUN and RING RUN). Its fields:
--   kind = "sky", title (the bar's title), theme (the Theme above), marks (Marks: at = share of goal; cash | crate | rims),
--   goal (X now), need(i) -> rings, passed(n) -> marks reached, short(n) -> the count as text, countIcon (an image, "" = the
--   ring glyph drawn from frames), countGlyph = "ring", clockIcon ("" = the drawn clock), isPrize(m), prizeLabel, prizeImage
--   (the rims' stand-in image), rimsId (ItemPreview.attach(holder, "Rims", { Rims = rimsId })), rimsSlot.
-- The live numbers are not in it: the state attribute SkyGoal (the server's X; use it over goal when set) and the player's
-- attributes SkyRings / SkyPaid.
function SkyConfig.barSpec(): any
	local goal = SkyConfig.goal()
	return {
		kind = "sky",
		title = SkyConfig.BarTitle,
		theme = SkyConfig.Theme,
		marks = SkyConfig.Marks,
		goal = goal,
		need = function(i: number, g: number?): number
			return SkyConfig.markNeed(i, g or goal)
		end,
		passed = function(n: number, g: number?): number
			return SkyConfig.marksPassed(n, g or goal)
		end,
		short = function(n: number): string
			return tostring(math.max(0, math.floor(tonumber(n) or 0)))
		end,
		countIcon = SkyConfig.Icons.ring,
		countGlyph = "ring",
		clockIcon = SkyConfig.Icons.clock,
		isPrize = SkyConfig.isPrize,
		prizeLabel = SkyConfig.PrizeLabel,
		prizeImage = SkyConfig.Icons.rims,
		rimsId = SkyConfig.RimsId,
		rimsSlot = SkyConfig.RimsSlot,
		prizeGlider = SkyConfig.GliderId, -- V5 2026-11-28: the 10th circle = the ADMIN GLIDER (ItemPreview "Glider")
		landMark = SkyConfig.landMark(), -- V5: the mark a landing pays (the bar pulses it while SkyRings >= goal)
		ringMarks = SkyConfig.ringMarks(), -- V5
	}
end

return SkyConfig
