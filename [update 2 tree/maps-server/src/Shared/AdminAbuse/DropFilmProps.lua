--!strict
-- DropFilmProps: what the MONEY DROP's film builds and moves (2026-11-13; the film itself, its shots and sounds, is DropFilm). Loaded on
-- a client only when a film is played (DropFilm requires it inside its hooks), so the server never runs any of it.
--   build(d, film)      after the Director's own cars and cast: the bank and its lights, the jam with its lamps, the friend's Roadster
--                       with the friend in it, the money bags and banknotes, the dust, the dash screen; building A's ground floor
--                       hidden on the stage's copy of the street
--   frame(d, film, shot, t, u, dt, newShot)   every frame, after the Director's posing: all of the above at film time t. A frame is a
--                       function of t alone (the Director draws moments out of order behind the black); only bursts of particles wait
--                       for the clock to cross their moment
--   restore(d, film)    building A's ground floor back (everything built here is in d.props and goes with the Director's cast)
--   makePal(parent, d, film)   the film's one person of its own (DropFilm's cast row; the police cars are the Director's)
-- Everything stands on the film's stage only, never on the map. Coordinates are the film's place "cjam" (DropFilm): x west, z north
-- (the bank's front at z -28 looks up the street), y 0 = the road's top. Nothing collides, is touched or queried.
-- THE THIRD CUT (2026-11-14; user: "make the crash more extreme", "remove the im ok scene", "remove the running from cops animation
-- ... it should be with a car", "also make the animation at night", and of the bags "add the glow effect used for the eggs in dive
-- for eggs"): everything thrown is a row with its flights one after another (the Roadster knocks what lies in its way a second
-- time as it comes back out); nobody on foot; lamps and lights for the night; AdminAbuse/BagGlow on the bags seen at rest.
-- Parts (448 before the jam's 13 more cars of 2026-11-14, counted by the check tool, backups\2026-11-14-film2-cut3\tools\drop_stage3.lua): bank 76, the jam 129 (its 21 cars'
-- 93 and 36 lamps; + 13 cars' 50 and 12 lamps since), the friend's Roadster 164, bags 42 and their burst's holder, notes 26, unseen holders for dust and lights 10.
-- Lights: 8 (three on the bank's steps, its porch lamp / fire, two street lamps, the friend's cabin, the second police car's),
-- none casting shadows.
-- The ending's two police cars (220 parts each) are the Director's own.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config")) :: any
local Visuals = require(Shared:WaitForChild("Visuals")) :: any
local Traffic = require(Shared:WaitForChild("Traffic")) :: any
local AAConfig = require(script.Parent:WaitForChild("Config")) :: any
local DropConfig = require(script.Parent:WaitForChild("DropConfig")) :: any
local BagGlow = require(script.Parent:WaitForChild("BagGlow")) :: any
local Rig = require(script.Parent:WaitForChild("CineRig")) :: any
local Cast = require(script.Parent:WaitForChild("CineCast")) :: any
-- (each street car's outline from above, where the game has them: the lamps sit on it)
local HullsModule = Shared:FindFirstChild("TrafficHulls")
local Hulls: any = if HullsModule then (require(HullsModule) :: any).Hulls else nil

local P = {}

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad
local RGB = Color3.fromRGB
local MAT = Enum.Material
local HIDDEN = CF(0, -400, 0) -- place-local: under the stage's ground

---------------------------------------------------------------------------------------------
-- THE BANK (user: "we see it crash into a bank"). A classic front from few parts: broad steps, six columns standing proud of a
-- recessed wall, an entablature, a pediment with a brass $, tall bronze doors, BANK over the doors and BANK on the attic above the
-- pediment (the one the street's long shots read). Building A's tower stays and rises behind it: its ground floor (0..16.2) is what
-- this replaces. One tone per material, no painted shading: the depth is real.
---------------------------------------------------------------------------------------------
local BANK = {
	-- the building it stands in, on the stage's copy of the street: the model's name, its pivot on the map, and what of it is hidden
	Building = { name = "A", at = V3(108.4, 0, 444.6), within = 30, hide = { "Bldg_Bottom", "Bldg_Doors" } },
	Tones = {
		stone = { RGB(232, 227, 214), MAT.Marble }, -- steps, columns, entablature, pediment
		wall = { RGB(212, 204, 188), MAT.Concrete }, -- the body
		roof = { RGB(116, 118, 122), MAT.Slate },
		bronze = { RGB(92, 66, 42), MAT.Metal }, -- the doors
		brass = { RGB(214, 170, 78), MAT.Metal }, -- handles, the $
		glass = { RGB(34, 42, 50), MAT.Glass },
		dark = { RGB(17, 15, 15), MAT.SmoothPlastic }, -- inside the doorway
		sign = { RGB(20, 44, 34), MAT.SmoothPlastic }, -- the sign boards, dark green
	},
	Gold = RGB(236, 198, 104), -- the letters
	Columns = { -18, -10.8, -3.6, 3.6, 10.8, 18 }, -- x; the two middle ones (3, 4) are the ones the Roadster takes
	ColumnZ = -22.4,
	Floor = 2.4, -- the porch
	-- boxes: { name, x0, x1, y0, y1, z0, z1, tone, shadow? (false = none) }
	Boxes = {
		-- the body under the tower, its front wall with the doorway, its roof
		{ "Core", -30, 30, -1, 16.6, -79, -30, "wall" },
		{ "WallW", 6, 30, -1, 16.6, -30, -28, "wall" },
		{ "WallE", -30, -6, -1, 16.6, -30, -28, "wall" },
		{ "Lintel", -6, 6, 12.4, 16.6, -30, -28, "wall" },
		{ "Roof", -30.5, 30.5, 16.6, 17.3, -79.5, -27.5, "roof" },
		{ "Threshold", -6, 6, -1, 2.4, -30, -28, "stone" },
		-- the doorway: darkness behind, two bronze leaves set back from the wall's face, BANK over them
		{ "DoorDark", -6, 6, 2.4, 12.4, -30, -29.85, "dark", false },
		{ "LeafW", 0.05, 5.8, 2.4, 12.2, -29.3, -29, "bronze" },
		{ "LeafE", -5.8, -0.05, 2.4, 12.2, -29.3, -29, "bronze" },
		{ "HandleW", 0.5, 0.8, 6.4, 8, -29, -28.75, "brass", false },
		{ "HandleE", -0.8, -0.5, 6.4, 8, -29, -28.75, "brass", false },
		{ "DoorSign", -5.2, 5.2, 12.9, 15.7, -28, -27.85, "sign", false },
		-- tall windows: two under the porch, one on each wing; a stone sill under each
		{ "WinW1", 12.4, 16.4, 5, 12, -28, -27.92, "glass", false }, { "SillW1", 12, 16.8, 4.4, 5, -28, -27.5, "stone", false },
		{ "WinE1", -16.4, -12.4, 5, 12, -28, -27.92, "glass", false }, { "SillE1", -16.8, -12, 4.4, 5, -28, -27.5, "stone", false },
		{ "WinW2", 23.6, 27.6, 5, 12, -28, -27.92, "glass", false }, { "SillW2", 23.2, 28, 4.4, 5, -28, -27.5, "stone", false },
		{ "WinE2", -27.6, -23.6, 5, 12, -28, -27.92, "glass", false }, { "SillE2", -28, -23.2, 4.4, 5, -28, -27.5, "stone", false },
		-- three steps up from the street to the porch, a cheek block either side (their fronts 0.08 proud of the corner slabs'
		-- kerb at z -17.96, 0.12 of the pavement's at -18: never in one plane with either)
		{ "Step1", -21, 21, -1, 0.9, -27.98, -17.88, "stone" },
		{ "Step2", -21, 21, 0.9, 1.4, -28, -18.9, "stone" },
		{ "Step3", -21, 21, 1.4, 1.9, -28, -19.8, "stone" },
		{ "Porch", -21, 21, 1.9, 2.4, -28, -20.7, "stone" },
		{ "CheekW", 21, 23.6, -1, 3.4, -24.6, -17.88, "stone" },
		{ "CheekE", -23.6, -21, -1, 3.4, -24.6, -17.88, "stone" },
		-- the entablature on the columns (in three, the middle one goes), its returns to the wall, the cornice (the middle in two)
		{ "BeamW", 7.2, 19.6, 15.4, 18.2, -23.8, -21, "stone" },
		{ "BeamM", -7.2, 7.2, 15.4, 18.2, -23.8, -21, "stone" },
		{ "BeamE", -19.6, -7.2, 15.4, 18.2, -23.8, -21, "stone" },
		{ "ReturnW", 18.2, 19.6, 15.4, 18.2, -28, -23.8, "stone" },
		{ "ReturnE", -19.6, -18.2, 15.4, 18.2, -28, -23.8, "stone" },
		{ "CorniceW", 7.2, 20.2, 18.2, 18.8, -28, -20.4, "stone" },
		{ "CorniceMW", 0, 7.2, 18.2, 18.8, -28, -20.4, "stone" },
		{ "CorniceME", -7.2, 0, 18.2, 18.8, -28, -20.4, "stone" },
		{ "CorniceE", -20.2, -7.2, 18.2, 18.8, -28, -20.4, "stone" },
		-- the pediment's middle (its sloping parts are wedges, below)
		{ "PedBoxW", 0, 7.2, 18.8, 22.09, -28, -21, "stone" },
		{ "PedBoxE", -7.2, 0, 18.8, 22.09, -28, -21, "stone" },
		-- the attic over the pediment, against the tower, and its sign board
		{ "Attic", -13.6, 13.6, 17.3, 33.6, -29.6, -27.7, "stone" },
		{ "AtticSign", -12.4, 12.4, 25.2, 33, -27.7, -27.35, "sign", false },
	},
	-- the pediment's slopes: { name, x at the low end, x at the high end, y0, y1 } over z -28..-21 (peak 5.2 over the cornice at x 0)
	Wedges = {
		{ "PedOutW", 19.6, 7.2, 18.8, 22.09 }, { "PedOutE", -19.6, -7.2, 18.8, 22.09 },
		{ "PedTopW", 7.2, 0, 22.09, 24 }, { "PedTopE", -7.2, 0, 22.09, 24 },
	},
	WedgeZ = { -28, -21 },
	Column = { base = 0.6, shaft = 11.6, cap = 0.8, wide = 3, round = 2.4 },
	Medallion = { at = V3(0, 21.1, -20.85), wide = 3.4, thick = 0.3 }, -- the brass $ in the pediment, proud of its face
	-- signs: { part, text, pixels per stud }
	Signs = { { "AtticSign", "B A N K", 40 }, { "DoorSign", "BANK", 60 } },
	Windows = { "WinW1", "WinE1", "WinW2", "WinE2" },

	-- WHEN THE ROADSTER COMES THROUGH. Three hits (DropFilm Marks): the portico (contact), the porch floor at the doors (floor),
	-- and a moment later what the first two left hanging (after). What flies on each, and where each piece comes to rest:
	-- { part, rest x, y, z, rest turn (degrees about x, y, z), s after its hit it goes, s in the air, how high, turns in the air, hops }
	-- (2026-11-14, "make the crash more extreme": the second cut threw 14 pieces and 6 small stones: two columns, the
	-- entablature's middle, the pediment's two peaks and the doors, the furthest, a door, 52 studs. Now 20 pieces and 14 stones:
	-- four columns, the whole pediment, the doors 63 and 72 studs, the pediment's peaks and a column over 50.)
	-- WHERE THINGS MAY REST: the police cars come down the cross street in its two middle lanes (z -6 .. 6), stop at x 9 .. 26 and
	-- -26 .. -9, and swing out through the junction's middle; the Roadster comes back out down x -4.4 .. 5, spins round in the
	-- junction's middle and goes up the street's middle. So: the porch either side of the door, the road in front of the steps
	-- (z -17.8 .. -8.5) outside the Roadster's way, and the junction's two north corners (z 4.5 .. 17.5 east, 9.5 .. 17.5 west).
	Thrown = {
		-- the two middle columns: out over the junction, one to each far corner; their capitals onto the porch
		{ "Shaft4", 26.5, 1.2, 14.8, 0, 4, 0, 0, 1.5, 12, V3(0.5, 0, 1), 2 },
		{ "Shaft3", -40, 1.2, 15, 0, -5, 0, 0.04, 1.75, 14, V3(0.5, 0, -1), 2 },
		{ "Cap4", 7.5, 2.8, -25.5, 0, 30, 0, 0, 0.7, 6, V3(1, 0, 1), 0 },
		{ "Cap3", -7.3, 2.8, -22.6, 0, -15, 0, 0.03, 0.7, 6.5, V3(1, 0, -1), 0 },
		-- the next column on the east side, a moment later: over on its side, back against the bank's wall (the road in front of
		-- it is where the second police car's tail swings as it sets off)
		{ "Shaft2", -15, 3.6, -26.1, 0, 0, 0, 0.25, 0.9, 2, V3(0, 0, 0), 0 },
		{ "Cap2", -14.4, 2.8, -22.8, 0, 20, 0, 0.25, 0.75, 5, V3(1, 0, 0), 0 },
		-- the entablature's middle drops across the foot of the steps (the Roadster goes through it on its way out: Kicks)
		{ "BeamM", 0.8, 1.4, -14.2, 0, 3, 0, 0.05, 0.75, 2.5, V3(1, 0, 0), 1 },
		-- the whole pediment: its middle onto the road either side of the steps, its slopes out along the street past them, the
		-- cornice's two halves past those, its peaks to the junction's far corners
		{ "PedBoxW", 12, 1.645, -14.3, 0, 0, 0, 0.1, 1.0, 6, V3(1, 0, 0), 0 },
		{ "PedBoxE", -13, 1.645, -14.3, 0, 0, 0, 0.12, 1.05, 6.5, V3(1, 0, 0), 0 },
		{ "PedOutW", 26.5, 1.645, -14.2, 0, 90, 0, 0.08, 1.3, 9, V3(0, 1, 0), 1 },
		{ "PedOutE", -27.5, 1.645, -14.2, 0, -90, 0, 0.1, 1.35, 9.5, V3(0, -1, 0), 1 },
		{ "CorniceMW", 38, 0.3, -13.2, 0, 0, 0, 0.1, 1.5, 11, V3(1, 0, 0), 1 },
		{ "CorniceME", -39, 0.3, -13, 0, 0, 0, 0.12, 1.55, 11.5, V3(1, 0, 0), 1 },
		{ "PedTopW", 39, 0.955, 12.6, 0, 60, 0, 0.06, 1.7, 15, V3(1, 0, 1), 1 },
		{ "PedTopE", -51, 0.955, 9.6, 0, -60, 0, 0.08, 1.9, 16, V3(1, 0, -1), 1 },
		-- the $ rolls down the steps, out across the junction, and falls flat, $ up
		{ "Medallion", -19, 0.15, 8.4, 0, 0, 90, 0.05, 2.1, 2.5, V3(3, 0, 0), 2 },
	},
	-- on the second hit: the doors are blown out flat, right across the junction to its far corners
	Blown = {
		{ "LeafW", 50, 0.15, 12.4, -90, 10, 0, 0, 1.6, 10, V3(1, 0, 0), 1 },
		{ "LeafE", -62, 0.15, 11.8, -90, -12, 0, 0.03, 1.8, 11, V3(1, 0, 0), 1 },
	},
	-- the after-shock: the next column on the west side, cracked by the first hit, goes over
	Later = {
		{ "Shaft5", 14, 1.2, -9.3, 0, 0, 0, 0.05, 1.0, 3, V3(0, 0, 0), 1 },
		{ "Cap5", 13.5, 2.8, -26, 0, 15, 0, 0.05, 0.7, 4, V3(1, 0, 0), 0 },
	},
	-- crushed under it: gone on the first hit / on the second
	Gone = { "Base3", "Base4" },
	GoneLater = { "HandleW", "HandleE" },
	-- small stone thrown out with the dust: { size, which hit, rest x, y, z, yaw, s in the air, how high, kick? }. kick = where the
	-- Roadster sends it when it comes back out through it: { x, y, z, yaw }
	Rubble = {
		{ V3(1.4, 1, 1.2), "contact", 6.6, 2.9, -21.9, 20, 0.7, 5 }, { V3(1.1, 0.7, 0.9), "contact", 15.6, 2.75, -21.6, -35, 0.8, 4 },
		{ V3(1.2, 0.8, 1), "contact", -6.4, 2.8, -26.6, 50, 0.75, 4.5 }, { V3(1.3, 0.9, 1.1), "contact", 16.2, 0.45, 10.4, -15, 1.3, 11 },
		{ V3(1, 0.8, 1.4), "contact", -12.5, 0.4, 6.2, 65, 1.25, 10 }, { V3(1.2, 1, 1), "contact", 26, 0.5, -9.4, 10, 1.1, 8 },
		{ V3(1.5, 1.1, 1.3), "floor", 1.8, 0.55, -9.5, 25, 0.8, 6, { 22.5, 0.55, -9, 70 } },
		{ V3(1.2, 0.9, 1), "floor", -2.4, 0.45, -4.6, -40, 0.9, 7, { -9.6, 0.45, -10, 15 } },
		-- (two at the lens: the crash's lens stands at x 7 .. 4.6, z 18 .. 20.3)
		{ V3(1.6, 1.2, 1.4), "floor", 9.6, 0.6, 14.6, 30, 1.25, 12 }, { V3(1.3, 1, 1.2), "floor", -10.4, 0.5, 11, -20, 1.2, 11 },
		-- the after-shock's, from under the sign
		{ V3(1.2, 0.9, 1.1), "after", 10.5, 2.85, -26.2, 20, 0.6, 2 }, { V3(1.1, 0.9, 1.2), "after", -7.6, 0.45, -11.4, -30, 0.9, 4 },
		{ V3(1.3, 0.9, 1), "after", 17.9, 0.45, -13, 15, 0.9, 4 }, { V3(1.2, 0.9, 1.2), "after", -19, 0.45, -13.2, -25, 0.95, 4.5 },
	},
	RubbleFrom = { contact = V3(0, 14, -23), floor = V3(0, 7, -25), after = V3(0, 24, -27.2) }, -- where each hit's comes from (x: a third of where it lands)
	-- what the Roadster knocks away as it comes back out, by part: { rest x, y, z, rest turn, s in the air, how high, turns }
	Kicks = {
		BeamM = { -19, 1.4, 14.6, 0, 8, 0, 1.0, 9, V3(0, 1, 0) },
	},
	-- THE ATTIC'S SIGN, knocked loose (2026-11-14): it hangs from its top west corner (`hinge`: x, y). The first hit drops its
	-- east end `first` degrees; the after-shock drops it to `second` and off the wall by `off` studs, where it stays, crooked
	-- (never lower than the porch roof's edge, 17.3). swing = s each drop takes; wobble = degrees it rocks after, dying away.
	Sign = { part = "AtticSign", hinge = { 12.4, 33 }, first = 12, second = 30, off = 0.3, swing = { 0.32, 0.5 }, wobble = { 1.6, 2.4 } },
}

---------------------------------------------------------------------------------------------
-- THE JAM (user: "theres traffic we hear beeping"): the game's real street cars (Shared/Traffic's models: every mesh a SpecialMesh on
-- an anchored Part, as TrafficController builds them), standing nose to tail in both lanes of the block, the friend's Roadster among
-- them (the cross street is left clear: the police come down it). { model, x, z, yaw (0 = facing south, 180 north), tint?, creep?, lamps? }: x = the lane (9
-- southbound, -9 northbound) less or more a little (nobody stops dead on the line), tint = a Tints name (none = the car's own colours),
-- creep = { film time, studs }: it rolls up a foot on the car ahead and stops; lamps = which of its lamps are built ("both",
-- "head", "tail"; none = none: Lamps, below).
---------------------------------------------------------------------------------------------
local JAM = {
	Tints = { night = V3(0.55, 0.6, 0.72), sand = V3(1, 0.9, 0.72), rose = V3(1, 0.76, 0.76), mint = V3(0.78, 1, 0.88), sky = V3(0.76, 0.87, 1) },
	Cars = {
		-- southbound, from the stop line at 4th back to 3rd (the friend's Roadster stands at z 140.4: DropFilm FRIEND_CAR)
		{ "Korolla", 9.0, 29.0, 0, nil, nil, "both" }, { "Bettle", 9.4, 47.35, -2, "sky", nil, "both" }, { "Tesla", 8.7, 65.1, 1, nil, { 0.6, 1.1 } }, { "Supwa", 9.3, 84.2, 0, "sand" },
		{ "BKM M4", 8.8, 102.0, 2 }, { "Cully", 9.2, 120.8, -1, "night" },
		{ "Korolla", 9.1, 159.5, 0, "rose", nil, "both" }, { "Horse GT", 8.6, 177.85, 3, nil, { 2.2, 1.2 }, "tail" }, { "Boaty", 9.3, 195.7, -1, nil, nil, "tail" }, { "Tesla", 9.0, 215.2, 0, "night", nil, "tail" },
		-- the east lane: southbound too since 2026-11-14 (user, after seeing it: "cars are facing wrong way in animation", "make the cars
		-- and the intersection at a red light"): the whole street is one queue at the red light of the crossing with 4th, every car
		-- facing it. (Until then this lane stood the other way, queued for 3rd.) The same cars in the same places, turned round; their
		-- lamps on the ends the lenses see (the first shot's now sees tails here too)
		{ "Tesla", -9.1, 221.2, 0, nil, nil, "tail" }, { "Korolla", -8.8, 202.3, 1, "mint", nil, "tail" }, { "Sterlatto", -9.4, 184.05, -2, nil, nil, "tail" }, { "Cully", -9.0, 166.3, 0, nil, { 1.4, 1.0 }, "both" },
		{ "Bettle", -8.7, 147.55, 2, nil, nil, "head" }, { "Supwa", -9.3, 129.7, 0 }, { "Boaty", -9.0, 109.7, -1, "sand" }, { "Huraya", -8.6, 91.35, 3, nil, { 3.6, 1.1 } },
		{ "Korolla", -9.2, 72.7, 0 }, { "BKM M4", -9.0, 54.6, -2, "sky", nil, "head" }, { "Tesla", -8.9, 36.2, 0, nil, nil, "both" },
		-- MORE CARS AND LANES (2026-11-14, user: "As for animation make the traffic better too", then "More cars and lanes"): a second
		-- lane on each side of the block's north half, squeezed past the stuck ones with two wheels up on the kerb (the 8th value:
		-- JAM.Kerb), so the first shot's street is four lanes wide under its lens. Only there: the asphalt is 35 studs across and its
		-- middle is the ending's way out (the Roadster and both police cars go up it), and along the south half the bags lie between
		-- the cars and the kerbs. Narrow cars of few parts; x = their inner side JAM.Kerb.inner from the street's middle.
		-- the west kerb, southbound (clear of the film's street lamp at z 125)
		{ "Horse GT", 16.3, 137.0, 1, "sand", nil, nil, true }, { "Sterlatto", 16.7, 152.4, -2, nil, { 1.0, 0.9 }, nil, true }, { "ARMG GT-L", 16.4, 167.9, 0, "night", nil, nil, true },
		{ "Laventador", 16.8, 183.6, 2, nil, nil, "tail", true }, { "Gatti Vekron", 16.3, 199.3, -1, "rose", { 2.8, 1.0 }, "tail", true }, { "Mc740S", 16.7, 214.6, 0, nil, nil, "tail", true },
		-- the east kerb (southbound as the rest)
		{ "Rarri S100", -16.6, 121.0, 1, nil, nil, nil, true }, { "Huraya", -16.7, 136.6, -1, "mint", nil, nil, true }, { "Gatti Chiroko", -16.6, 151.9, 2, nil, { 1.9, 0.8 }, nil, true },
		{ "917", -16.8, 167.4, 0, "sky", nil, nil, true }, { "Rarri 444", -16.5, 182.8, -2, nil, nil, "tail", true }, { "Sterlatto", -16.7, 198.0, 1, "sand", { 3.2, 0.9 }, "tail", true },
		{ "Horse GT", -16.3, 213.3, 0, nil, nil, "tail", true },
	},
	-- a car with two wheels on the kerb: the pavement stands `up` over the road; it is rolled so the wheels on that side (its
	-- width less `inset` apart) stand on it
	Kerb = { up = 0.4, inset = 1.2 },
	CreepTime = 0.9, -- s a creep takes
	Shadow = 3, -- a part this big across casts a shadow (TrafficController's rule)
	-- THEIR LAMPS (2026-11-14, the film is at night; the game's street cars have none of their own): two head lamps and two tail
	-- lamps a car, small Neon parts on its outline (Shared/TrafficHulls; its box where it has none), no light of their own: the
	-- street's own lamps light the road. size; colour; y = how high, as a share of the car's height; across = how far out from
	-- its middle, as a share of its half width; proud = studs they stand out of the outline.
	-- Only on the ends a lens can see (a row's `lamps`): the first two cars of each lane at the junction (the crash's and the
	-- ending's lenses), the four nearest the first shot's lens in each lane (their ends toward it), the three round the friend's
	-- car. From every lens the rest of the block's lamps are behind the next car: 36 parts, not 84.
	Lamps = {
		head = { size = V3(0.95, 0.34, 0.3), color = RGB(255, 244, 214), y = 0.38 },
		tail = { size = V3(0.9, 0.3, 0.3), color = RGB(255, 44, 36), y = 0.46 },
		across = 0.66, proud = 0.13,
	},
}
-- The friend's Roadster (DropFilm Marks.friendCar): the first of these paints that isn't the viewer's own; the cabin's light on the
-- friend's face in their close-up (as the Director's in the viewer's own car: warm, steady)
local FRIEND = { paints = { "Red", "Blue", "Orange", "Green" }, fill = 0.9, fillAt = V3(0, 3.2, 0.2), fillRange = 8, fillColor = RGB(255, 232, 208) }

---------------------------------------------------------------------------------------------
-- THE MONEY (user: "money bags go everywhere and its raining money"). The bags are the event's own (DropConfig: the sack mesh, each
-- kind's size, the green $ on both broad sides, dressed as MoneyDropController dresses them: golden metal, user, 2026-11-13: "make
-- the money bags all golden too", read from DropConfig.Gold / Material / Reflectance), drawn at Scale of the event's size:
-- the event's bags are sized to be seen from a moving car (a small one stands 5.6 studs, taller than a player); beside the bank's
-- doors and the cars they are sacks someone could carry. Nothing on the stage collides, so every flight is keyed: out of the hole
-- in an arc, tumbling, one or two bounces, at rest; a pure function of the film's time.
-- (2026-11-14, "make the crash more extreme": 26 bags at 55 studs a second became 40 at 62 in a higher, wider fan, two more land on
-- the Roadster itself, and the ones lying in its way are knocked on when it comes back out.)
---------------------------------------------------------------------------------------------
local MONEY = {
	Scale = 0.6,
	Shadows = false, -- (at night: none; by day, the first two cuts, each cast one)
	From = { V3(0.4, 6.5, -26.5), V3(2.4, 2, 1) }, -- where they burst from: the hole's middle, and how far off it each starts (x, y, z)
	Speed = 62, -- studs a second along the ground: a flight takes Base + its distance / this
	Base = 0.9,
	Arc = { 7, 0.34 }, -- how high over the straight line: this + its distance x this
	Hops = { { 3, 0.45, 1.8 }, { 1, 0.25, 0.5 } }, -- after it lands: { studs on, s, how high }
	RoofHops = { { 1.1, 0.3, 1.3 }, { 0.5, 0.2, 0.4 } }, -- one that lands on a car's roof bounces there
	Stagger = 0.45, -- s over which they leave
	-- knocked on by the Roadster: a flight takes base + its distance / speed, up + its distance x arc high; one hop
	Kick = { base = 0.5, speed = 75, up = 6, arc = 0.15, hops = { { 0.9, 0.25, 0.8 } } },
	-- { kind (DropConfig.Kinds), rest x, z, how it lies ("up" on its base, "back" on a broad side, "side"), what it lies on
	-- ("road" (nil), "walk" = the pavement, or the height of what is under it: a car's roof, the porch), more? }. more:
	-- kick = { x, z, lie, on }: where the Roadster knocks it to when it comes back out through it;
	-- late = s into "burst" it lands (thrown out by the after-shock); glow = true: it wears the event's glow (AdminAbuse/BagGlow)
	Bags = {
		-- the junction's far corners, the road in front of the bank
		{ "jackpot", -32, 7.2, "up", nil, { glow = true } }, { "jackpot", 47, -12.6, "up", nil, { glow = true } },
		{ "big", 14.5, 14.5, "up", nil, { glow = true } }, { "mid", 19, 10.6, "up" }, { "small", -15.5, 5.2, "up" },
		{ "mid", -24.5, 8.6, "up", nil, { glow = true } }, { "small", 55, -13.5, "up" }, { "small", -47, -13, "back" }, { "mid", -54, -12.6, "up" },
		-- the porch, and one on each of the blocks beside the steps
		{ "small", 18.9, -25.9, "up", 2.4 }, { "small", -22.3, -21.2, "up", 3.4 }, { "small", 22.3, -21.2, "up", 3.4 },
		-- between the cars and the kerbs
		{ "small", 15.4, 30, "up" }, { "small", -15.8, 41, "back" }, { "mid", 15.9, 58, "up" }, { "small", -15.3, 74, "side" }, { "small", 15.5, 92, "up" },
		{ "mid", -15.6, 104, "up" },
		-- on the pavements
		{ "mid", 22.5, 36, "up", "walk" }, { "small", -23.5, 52, "side", "walk" }, { "big", 23, 66, "up", "walk", { glow = true } }, { "big", 22.8, 100, "up", "walk" },
		-- on three cars' roofs (the Bettle second in the southbound lane; the BKM M4 tenth and the Korolla ninth in the northbound)
		{ "small", 9.3, 46.6, "back", 4.72 }, { "small", -9.2, 55.4, "back", 4.07 }, { "small", -9.3, 73.2, "side", 4.84 },
		-- thrown out by the after-shock, onto the first two cars' roofs, under the next shot's lens
		{ "small", 9, 29.9, "back", 4.84, { late = 0.15, glow = true } }, { "small", -8.9, 36.6, "back", 4.59, { late = 0.45, glow = true } },
		-- IN THE ROADSTER'S WAY (each is knocked on as it comes back out): before the steps, in the junction's middle ...
		{ "small", -1.8, -7.6, "up", nil, { kick = { -29, -8.9, "up" } } }, { "mid", 2.6, 3.4, "up", nil, { kick = { 31, 9.2, "up" }, glow = true } },
		{ "small", -3.2, 9.6, "back", nil, { kick = { -13.2, 9.4, "up" } } },
		-- ... and up the street's middle, between the two lanes: onto the kerbs' side and the cars' roofs
		{ "small", 2.6, 27, "back", nil, { kick = { 15.2, 24.8, "up" } } }, { "mid", 2.8, 33.5, "up", nil, { kick = { -15.4, 33.6, "up" }, glow = true } },
		{ "small", 2.2, 43.5, "side", nil, { kick = { 15.6, 44, "up" } } }, { "small", -2.4, 55, "up", nil, { kick = { 8.7, 64.4, "back", 4.59 } } },
		{ "mid", 1.5, 68, "back", nil, { kick = { -23.6, 69.5, "up", "walk" } } }, { "small", -2, 81, "up", nil, { kick = { 9.3, 84.6, "back", 4.48 } } },
		{ "small", 0.6, 96, "side", nil, { kick = { -8.6, 92.9, "back", 3.6 } } }, { "mid", -1, 112, "up", nil, { kick = { 15.6, 110, "up" } } },
		{ "small", 1.8, 128, "back", nil, { kick = { 9.2, 121.6, "back", 5.74 } } }, { "small", -1.2, 141, "up", nil, { kick = { -8.7, 147.2, "back", 4.72 } } },
	},
	-- ON THE ROADSTER (the ending: it comes back out "dusty, a bag or two on it"): two small ones land on its glass roof in the wreck
	-- and ride it out. { scale against the others, where in the car's frame (x, z; y = the glass, `top`, less `drop` where it slopes
	-- down to the tail), yaw, s after the second hit it leaves the hole, off = s into the Roadster's spin it is thrown off (none =
	-- it rides to the end), where it then rests }
	Riders = {
		top = 4.02, sink = 0.1, -- the glass roof's height in the car's frame, and how far a sack sinks into its curve
		{ scale = 0.75, x = -0.6, z = 1.2, yaw = 10, at = 0.5, glow = true },
		{ scale = 0.62, x = 0.7, z = 4, yaw = -15, at = 0.8, drop = 0.45, off = 0.22, rest = { -8.9, 15.4, "back" } },
	},
	-- the event's glow on a bag: its size is the bag's own height; the film has dozens in frame, so the light set (BagGlow's
	-- `lite`), and only on the rows marked glow. Burst = the event's pick-up burst, once at the hole as the bags come out and
	-- once as the Roadster comes back out through them: { at (place), size (a bag's height it is drawn for) }
	Glow = { lite = true, Burst = { { V3(0.4, 7, -25), 12 }, { V3(0, 4, -18.5), 9 } } },
	-- banknotes: thin green parts, no image (nothing outside the game to be taken down). They burst out of the hole with the bags,
	-- up over the street, and flutter down: a pool moved in one call a frame while any is in the air
	Notes = {
		count = 16, seed = 20261113, -- (56 with the first cut's wide shot of them falling, 32 in the second)
		size = V3(2.3, 0.06, 1.05), color = RGB(104, 170, 108), material = MAT.SmoothPlastic,
		rise = { 0.7, 1.2 }, -- s from the hole to the top of its column
		top = { 20, 40 }, -- how high that is
		fall = { 6.2, 8.8 }, -- studs a second down
		sway = { 1.4, 3 }, -- studs side to side as it falls
		rate = { 3.4, 5.6 }, -- how fast it rocks
		stagger = 0.6, -- s over which they leave
		street = { -17, 17, -17, 40 }, -- where their columns stand: x0, x1, z0, z1 (more of them toward the bank)
		hole = { -6, 6, -27, -21, 3 }, -- and this many through the hole in the porch roof: x0, x1, z0, z1, count
		car = 0.6, -- none comes down inside a car's box grown by this
	},
	-- and off the Roadster as it gets away ("notes streaming off"): each lets go at its own moment from `from` s after it comes
	-- out (it is past the steps by then: they come down on the road) to `to` s before the film ends, is carried along (a share
	-- of the car's speed, dying away), and flutters down
	Trail = { count = 10, seed = 20261114, from = 0.45, to = 0.35, top = 4.3, carry = 0.55, drag = 5, lift = 2.2, fall = 5, sway = { 1, 2.2 }, rate = { 4, 6.5 } },
}

---------------------------------------------------------------------------------------------
-- DUST, GLASS, COINS: bursts on the hits, a haze over the wreck after, dark smoke up from the hole. Emitters on plain parts (under
-- an Attachment in a Model they would emit nothing). { where, size of its box }
-- (2026-11-14, "make the crash more extreme": the roof's burst 16 -> 36 puffs and half as big again, the door's 14 -> 34, a third
-- rolling out over the road, glass 34 -> 80 and the four windows', coins 40 -> 80, sparks, a column of smoke after.)
---------------------------------------------------------------------------------------------
local FX = {
	Roof = { V3(0.5, 19, -23.5), V3(14, 3, 6) }, -- the portico coming apart
	Door = { V3(0.5, 6, -25.5), V3(10, 6, 5) }, -- the doorway
	Ground = { V3(0.5, 1.4, -17), V3(26, 1.6, 4) }, -- the foot of the steps: the blast rolling out over the road
	Dust = RGB(206, 197, 178),
	Smoke = RGB(70, 66, 62),
	RoofBurst = 36, DoorBurst = 34, GroundBurst = 28, AfterBurst = 14, OutBurst = 12,
	GlassBurst = 80, WindowBurst = 14, CoinBurst = 80, SparkBurst = 50,
	CoinRate = 40, CoinFor = 1.4, -- coins keep coming this long
	Haze = { crash = 9, burst = 4, chase = 2 }, -- dust a second after the hit, by shot
	Column = 6, -- puffs of dark smoke a second up from the hole, from the hit to the end
}

---------------------------------------------------------------------------------------------
-- NIGHT (2026-11-14, user: "also make the animation at night"). The film's look is the chase's (DropFilm.Look) and the Director
-- lights its own things (the Roadster's lamps and jets, the cabin in the close-ups, each shot's fx: heroFill, fill, strobeFace).
-- What is the film's own is lit here, by few lights, none casting shadows:
--   the jam      its cars' lamps where a lens sees them (JAM.Lamps: Neon, no lights); the street's own lamps are the copied map's:
--                two in this block, both on its east side (z 75 and 175: a SpotLight of range 46 each). Two more of the film's
--                own on the west side between them (Street), so the jam stands in a pool of light every 50 studs and the
--                junction's north side is lit for the ending
--   the bank     three lamps on the steps washing the columns and the entablature; a lamp under the porch on the doors; its four
--                windows lit until the crash puts them out; the letters of both signs lit
--   the crash    the porch lamp becomes the fire in the doorway (it flares on the second hit and burns on: the dust is lit by it)
--   the police   the Director's one flashing light is kept over the first police car; one more like it rides over the second
---------------------------------------------------------------------------------------------
local NIGHT = {
	-- lamps on the steps: where (x, y, z), aimed up at the front: { x, y, z } off them; the middle one is crushed by the first hit
	Up = { { -12.5, 1.7, -19.3 }, { 0, 1.7, -19.3, middle = true }, { 12.5, 1.7, -19.3 } },
	UpAim = V3(0, 13, -5.5),
	UpLight = { brightness = 2.2, range = 32, angle = 120, color = RGB(255, 216, 164) },
	Porch = { at = V3(0, 10, -25.2), brightness = 1.3, range = 20, color = RGB(255, 208, 150) },
	-- the fire: flares to `peak` on the second hit, settles to `glow` over a second or so, wavers by `waver` of itself
	Fire = { at = V3(0.5, 5.5, -25.2), color = RGB(255, 150, 70), range = 34, peak = 5, glow = 1.6, settle = 2.5, waver = 0.12 },
	Window = { RGB(255, 206, 138), MAT.Neon }, -- a lit window
	SignGlow = 1.7, -- the signs' letters: their own light x this
	-- the film's own street lamps (light only, shining straight down, as the map's own do): where (x, y, z)
	Street = { { 18, 20, 25 }, { 18, 20, 125 } },
	StreetLight = { brightness = 3, range = 46, angle = 120, color = RGB(255, 236, 204) },
	-- the second police car's flashing light (the first's is the Director's own, fx.strobeFace): the same colours, phase and
	-- strength, `up` studs over the car
	Cop = { range = 34, up = 7, red = RGB(255, 44, 44), blue = RGB(60, 100, 255) },
}

---------------------------------------------------------------------------------------------
-- THE DASH (user: "in a spedometer closeup we see no gas error"): drawn on the Roadster's own centre screen (CenterScreen's Back
-- face, 800 x 387) in place of its static picture: the speed, big; a gauge; NO GAS. Sizes for the insert at FOV 39-42: the number is
-- a third of the picture's height, the warning a quarter.
---------------------------------------------------------------------------------------------
local DASH = {
	bg = RGB(12, 13, 15), text = RGB(232, 235, 239), dim = RGB(150, 156, 166),
	ok = RGB(96, 208, 120), low = RGB(240, 176, 48), out = RGB(232, 44, 56), back = RGB(44, 46, 52),
	cruise = 124, -- what it reads as "dash" opens (its speed there; the number follows the car's speed down)
	cruiseShare = 0.58, -- the car's share of its fly-by speed there (DropFilm SPEED)
	fuel = { { "fly", 0, 0.3 }, { "dash", 0, 0.2 } }, -- the gauge: { shot, s into it, how full }; empty at NO GAS
}
-- The Roadster's box in its own frame (its body: half its width, how far its nose and its tail reach from its middle): what it
-- knocks on its way back out
local HERO = { half = 3.86, nose = 8.33, tail = 7.89 }

---------------------------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------------------------
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Massless = true
end

-- A smooth anchored Part (a new Part comes with studs: both faces set Smooth)
local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, tone: { any }, shadow: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	plain(p)
	p.CastShadow = shadow
	p.Size = size
	p.CFrame = cf
	p.Color = tone[1]
	p.Material = tone[2]
	p.Parent = parent
	return p
end

local function holder(parent: Instance, name: string, at: CFrame, size: Vector3): Part
	local p = newPart(parent, name, size, at, { RGB(0, 0, 0), MAT.SmoothPlastic }, false)
	p.Transparency = 1
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function turn(rx: number, ry: number, rz: number): CFrame
	return CFrame.Angles(0, RAD(ry), 0) * CFrame.Angles(RAD(rx), 0, RAD(rz))
end

-- A thrown thing: from where it stood to a landing point in `fly` s over an arc `up` high, then `hops` (each { studs on, s, how
-- high }) to where it rests; tumbling `spin` turns on the way (whole turns, so it starts as it stood and ends as it rests).
type Toss = { from: CFrame, rest: CFrame, fly: number, up: number, spin: Vector3, hops: { { number } }, land: Vector3, dir: Vector3, total: number }
local function toss(from: CFrame, rest: CFrame, fly: number, up: number, spin: Vector3, hops: { { number } }): Toss
	local flat = V3(rest.X - from.X, 0, rest.Z - from.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else V3(0, 0, 1)
	local on, total = 0, fly
	for _, h in hops do
		on += h[1]
		total += h[2]
	end
	return { from = from, rest = rest, fly = fly, up = up, spin = spin, hops = hops, land = rest.Position - dir * on, dir = dir, total = total }
end

-- Where it is `since` s after it went (0 or less = where it stood; past its last hop = at rest)
local function tossAt(k: Toss, since: number): CFrame
	if since <= 0 then
		return k.from
	elseif since >= k.total then
		return k.rest
	end
	local pos: Vector3
	if since < k.fly then
		local s = since / k.fly
		pos = k.from.Position:Lerp(k.land, s) + V3(0, k.up * 4 * s * (1 - s), 0)
	else
		local left = since - k.fly
		local a = k.land
		pos = k.rest.Position
		for _, h in k.hops do
			if left < h[2] then
				local s = left / h[2]
				pos = a + k.dir * (h[1] * s) + V3(0, h[3] * 4 * s * (1 - s), 0)
				break
			end
			left -= h[2]
			a += k.dir * h[1]
		end
	end
	local s = since / k.total
	local back = 1 - s
	local rot = k.from.Rotation:Lerp(k.rest.Rotation, s) * CFrame.Angles(k.spin.X * 2 * math.pi * back, k.spin.Y * 2 * math.pi * back, k.spin.Z * 2 * math.pi * back)
	return CF(pos) * rot
end

local HOPS: { { { number } } } = { {}, { { 1.4, 0.3, 0.7 } }, { { 2.2, 0.36, 1.1 }, { 0.8, 0.2, 0.3 } } } -- a stone piece's: none, one, two

---------------------------------------------------------------------------------------------
-- WHAT FLIES (2026-11-14, the third cut). An item is one part and its flights, one after another in film time: { name, part, kind
-- ("stone" | "bag" | "rider"), before (where it is until its first flight: where it stands, or out of sight), legs { { t, k } }
-- (each from where the last one left it), on (what a bag rests on, for the check tool), ride (a bag on the Roadster: { from, to?,
-- offset }: between those times it is where the car is) }. itemAt is a pure function of the film's time.
---------------------------------------------------------------------------------------------
local function itemAt(st: any, item: any, t: number): CFrame
	local legs = item.legs
	local ride = item.ride
	for i = #legs, 1, -1 do
		local leg = legs[i]
		if t >= leg.t then
			-- (riding the car between landing on it and being thrown off)
			if ride and t >= ride.from and (ride.to == nil or t < ride.to) then
				return st.at * st.film.Shots.flight(t) * ride.offset
			end
			return tossAt(leg.k, t - leg.t)
		end
	end
	return item.before
end

-- A pool: items moved in one call. It is moved every frame while any of them is in the air (or riding), and once whenever the
-- film's time lands in another of the rests between their flights (so a frame that comes late, or a moment drawn out of order
-- behind the black, still leaves each where it belongs).
local function newPool(items: { any }): any
	local pool = { items = items, parts = table.create(#items), cfs = table.create(#items), windows = {} :: { { number } }, key = nil :: number? }
	local spans = {}
	for i, it in items do
		pool.parts[i] = it.part
		pool.cfs[i] = it.before
		for _, leg in it.legs do
			table.insert(spans, { leg.t, leg.t + leg.k.total })
		end
		if it.ride then
			table.insert(spans, { it.ride.from, it.ride.to or math.huge })
		end
	end
	table.sort(spans, function(a, b)
		return a[1] < b[1]
	end)
	for _, s in spans do
		local last = pool.windows[#pool.windows]
		if last and s[1] <= last[2] then
			last[2] = math.max(last[2], s[2])
		else
			table.insert(pool.windows, { s[1], s[2] })
		end
	end
	return pool
end

local function moveAll(parts: { BasePart }, cfs: { CFrame })
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function framePool(st: any, pool: any, t: number)
	local key = 0
	for _, w in pool.windows do
		if t < w[1] then
			break
		elseif t < w[2] then
			key = -1
			break
		end
		key += 1
	end
	if key ~= -1 and key == pool.key then
		return
	end
	pool.key = key
	local cfs = pool.cfs
	for i, it in pool.items do
		cfs[i] = itemAt(st, it, t)
	end
	moveAll(pool.parts, cfs)
end

-- When the Roadster, on its way back out, first reaches something lying at `pos` (the place's frame) of radius `grow`: its time
-- in the film, or nil if it never does
local function reachedAt(S: any, pos: Vector3, grow: number): number?
	local t = S.Marks.burst
	while t < S.Length do
		local l = S.flight(t):PointToObjectSpace(pos)
		if math.abs(l.X) < HERO.half + grow and l.Z > -HERO.nose - grow and l.Z < HERO.tail + grow then
			return t
		end
		t += 1 / 120
	end
	return nil
end

---------------------------------------------------------------------------------------------
-- The bank
---------------------------------------------------------------------------------------------
local function signOn(part: BasePart, text: string, pps: number)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = Enum.NormalId.Back -- the face toward the street (parts stand square to the place: Back = +z)
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	-- (night: the letters are lit, as a bank's are)
	g.LightInfluence = 0
	g.Brightness = NIGHT.SignGlow
	g.Parent = part
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(0.94, 0.86)
	t.Text = text
	t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
	t.TextColor3 = BANK.Gold
	t.Parent = g
end

local function buildBank(st: any, parent: Instance)
	local at: CFrame = st.at
	local M = st.film.Shots.Marks
	local f = folder(parent, "Bank")
	local parts: { [string]: BasePart } = {}
	st.bank = parts
	for _, b in BANK.Boxes do
		local size = V3(b[3] - b[2], b[5] - b[4], b[7] - b[6])
		local mid = V3((b[2] + b[3]) / 2, (b[4] + b[5]) / 2, (b[6] + b[7]) / 2)
		parts[b[1]] = newPart(f, b[1], size, at * CF(mid), BANK.Tones[b[8]], b[9] ~= false and math.max(size.X, size.Y, size.Z) > 1.2)
	end
	-- the pediment's slopes: wedges lying across the front, high toward the middle (a WedgePart rises toward its +Z)
	local z0, z1 = BANK.WedgeZ[1], BANK.WedgeZ[2]
	for _, w in BANK.Wedges do
		local low, high = w[2], w[3]
		local toward = if high < low then -1 else 1 -- which way +Z of the wedge looks along x
		local p = Instance.new("WedgePart")
		p.Name = w[1]
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		plain(p)
		p.CastShadow = true
		p.Size = V3(z1 - z0, w[5] - w[4], math.abs(high - low))
		p.Color, p.Material = BANK.Tones.stone[1], BANK.Tones.stone[2]
		local mid = V3((low + high) / 2, (w[4] + w[5]) / 2, (z0 + z1) / 2)
		p.CFrame = at * CFrame.fromMatrix(mid, V3(0, 0, -toward), V3(0, 1, 0), V3(toward, 0, 0))
		p.Parent = f
		parts[w[1]] = p
	end
	-- the columns: a square base, a round shaft, a square capital
	local C = BANK.Column
	for i, x in BANK.Columns do
		local y = BANK.Floor
		parts["Base" .. i] = newPart(f, "Base" .. i, V3(C.wide, C.base, C.wide), at * CF(x, y + C.base / 2, BANK.ColumnZ), BANK.Tones.stone, true)
		local shaft = newPart(f, "Shaft" .. i, V3(C.shaft, C.round, C.round), at * CF(x, y + C.base + C.shaft / 2, BANK.ColumnZ) * CFrame.Angles(0, 0, math.pi / 2), BANK.Tones.stone, true)
		shaft.Shape = Enum.PartType.Cylinder
		parts["Shaft" .. i] = shaft
		parts["Cap" .. i] = newPart(f, "Cap" .. i, V3(C.wide, C.cap, C.wide), at * CF(x, y + C.base + C.shaft + C.cap / 2, BANK.ColumnZ), BANK.Tones.stone, true)
	end
	-- the brass $: a disc, its round face to the street (a cylinder's flat faces are its +-X)
	local Md = BANK.Medallion
	local disc = newPart(f, "Medallion", V3(Md.thick, Md.wide, Md.wide), at * CFrame.fromMatrix(Md.at, V3(0, 0, 1), V3(0, 1, 0), V3(-1, 0, 0)), BANK.Tones.brass, false)
	disc.Shape = Enum.PartType.Cylinder
	parts.Medallion = disc
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = Enum.NormalId.Right
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 50
	g.LightInfluence = 1
	g.Parent = disc
	local dollar = Instance.new("TextLabel")
	dollar.BackgroundTransparency = 1
	dollar.Size = UDim2.fromScale(1, 1)
	dollar.Text = "$"
	dollar.TextScaled = true
	dollar.Font = Enum.Font.GothamBlack
	dollar.TextColor3 = BANK.Tones.bronze[1]
	dollar.Parent = g
	for _, s in BANK.Signs do
		signOn(parts[s[1]], s[2], s[3])
	end
	-- its windows: lit (the crash puts them out: frame)
	st.windows = {}
	for _, name in BANK.Windows do
		local p = parts[name]
		p.Color, p.Material = NIGHT.Window[1], NIGHT.Window[2]
		table.insert(st.windows, p)
	end
	st.windowsLit = true

	-- THE HITS, keyed: every piece from where it stands to where it rests
	local home: { [BasePart]: CFrame } = {}
	for _, p in parts do
		home[p] = p.CFrame
	end
	local hitAt = { contact = M.contact, floor = M.floor, after = M.after }
	local items: { any } = {}
	local function rows(list: { any }, hit: number)
		for _, r in list do
			local p = parts[r[1]]
			local rest = at * (CF(r[2], r[3], r[4]) * turn(r[5], r[6], r[7]))
			-- (the disc lies on its flat face: its own turn of a quarter about z is in the row)
			local k = toss(home[p], rest, r[9], r[10], r[11], HOPS[math.clamp(r[12], 0, 2) + 1])
			local item = { name = r[1], part = p, kind = "stone", before = home[p], legs = { { t = hit + r[8], k = k } } }
			-- knocked on by the Roadster as it comes back out
			local kick = BANK.Kicks[r[1]]
			if kick then
				local when = reachedAt(st.film.Shots, V3(r[2], r[3], r[4]), math.min(p.Size.Y, p.Size.Z) / 2)
				if when then
					item.kickAt = when
					table.insert(item.legs, { t = when, k = toss(rest, at * (CF(kick[1], kick[2], kick[3]) * turn(kick[4], kick[5], kick[6])), kick[7], kick[8], kick[9], HOPS[2]) })
				end
			end
			table.insert(items, item)
		end
	end
	rows(BANK.Thrown, M.contact)
	rows(BANK.Blown, M.floor)
	rows(BANK.Later, M.after)
	-- crushed: out of sight from their hit on (one "flight" of no time)
	local function gone(names: { string }, hit: number)
		for _, name in names do
			local p = parts[name]
			table.insert(items, { name = name, part = p, kind = "gone", before = home[p], legs = { { t = hit, k = toss(at * HIDDEN, at * HIDDEN, 0, 0, V3(0, 0, 0), {}) } } })
		end
	end
	gone(BANK.Gone, M.contact)
	gone(BANK.GoneLater, M.floor)
	-- small stone: out of sight until its hit
	local seen = { contact = 0, floor = 0, after = 0 }
	for i, r in BANK.Rubble do
		local p = newPart(f, "Rubble" .. i, r[1], at * HIDDEN, BANK.Tones.stone, false)
		local hit = r[2]
		seen[hit] += 1
		local o = BANK.RubbleFrom[hit]
		local from = at * CF(r[3] * 0.3 + o.X, o.Y, o.Z)
		local rest = at * (CF(r[3], r[4], r[5]) * turn(0, r[6], 0))
		local item = { name = "Rubble" .. i, part = p, kind = "stone", before = at * HIDDEN, legs = { { t = hitAt[hit] + 0.02 * seen[hit], k = toss(from, rest, r[7], r[8], V3(1, 0, 1), { { 0.8, 0.22, 0.4 } }) } } }
		local kick = r[9]
		if kick then
			local when = reachedAt(st.film.Shots, V3(r[3], r[4], r[5]), 0.7)
			if when then
				local to = at * (CF(kick[1], kick[2], kick[3]) * turn(0, kick[4], 0))
				local dist = (V3(kick[1], 0, kick[3]) - V3(r[3], 0, r[5])).Magnitude
				item.kickAt = when
				table.insert(item.legs, { t = when, k = toss(rest, to, 0.5 + dist / 70, 4 + dist * 0.12, V3(1, 0, 1), { { 0.8, 0.22, 0.4 } }) })
			end
		end
		table.insert(items, item)
	end
	st.stone = newPool(items)
	for _, it in items do
		table.insert(st.items, it)
	end

	-- THE SIGN on the attic: its place for a drop of `deg` degrees about its hinge, `off` studs off the wall
	local SG = BANK.Sign
	local sign = parts[SG.part]
	local signHome = at:ToObjectSpace(home[sign])
	local hinge = V3(SG.hinge[1], SG.hinge[2], signHome.Z)
	st.sign = {
		part = sign, now = -1,
		at = function(deg: number, off: number): CFrame
			return at * (CF(hinge + V3(0, 0, off)) * CFrame.Angles(0, 0, RAD(deg)) * CF(signHome.Position - hinge))
		end,
	}

	-- ITS LIGHTS (night): three lamps on the steps, aimed up at its front; the lamp under the porch, which becomes the fire
	local lights = folder(parent, "BankLights")
	st.upLights = {}
	for i, u in NIGHT.Up do
		local pos = V3(u[1], u[2], u[3])
		local lamp = holder(lights, "Uplight" .. i, at * CFrame.lookAt(pos, pos + NIGHT.UpAim), V3(0.4, 0.4, 0.4))
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Angle = NIGHT.UpLight.angle
		l.Range = NIGHT.UpLight.range
		l.Brightness = NIGHT.UpLight.brightness
		l.Color = NIGHT.UpLight.color
		l.Shadows = false
		l.Parent = lamp
		table.insert(st.upLights, { light = l, middle = (u :: any).middle == true })
	end
	local porch = holder(lights, "PorchLamp", at * CF(NIGHT.Porch.at), V3(0.4, 0.4, 0.4))
	local pl = Instance.new("PointLight")
	pl.Range = NIGHT.Porch.range
	pl.Brightness = NIGHT.Porch.brightness
	pl.Color = NIGHT.Porch.color
	pl.Shadows = false
	pl.Parent = porch
	st.porch = { part = porch, light = pl, fire = false, now = NIGHT.Porch.brightness }
	-- the street's two more lamps
	for i, row in NIGHT.Street do
		local lamp = holder(lights, "StreetLamp" .. i, at * CF(row[1], row[2], row[3]), V3(0.4, 0.4, 0.4))
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = NIGHT.StreetLight.angle
		l.Range = NIGHT.StreetLight.range
		l.Brightness = NIGHT.StreetLight.brightness
		l.Color = NIGHT.StreetLight.color
		l.Shadows = false
		l.Parent = lamp
	end
	-- the second police car's flashing light
	local cop = holder(lights, "PoliceGlow2", at * HIDDEN, V3(0.4, 0.4, 0.4))
	local cl = Instance.new("PointLight")
	cl.Range = NIGHT.Cop.range
	cl.Brightness = 0
	cl.Shadows = false
	cl.Enabled = false
	cl.Parent = cop
	st.copGlow = { part = cop, light = cl }
end

-- Building A's ground floor on the stage's copy: unseen while the film plays (the bank stands there), seen again after (the copy
-- waits for the next film, and the chase looks down this street at it). Only how they draw here is touched: nothing is moved or removed.
local function hideGroundFloor(d: any, st: any)
	st.hidden = {}
	local set = d.stage and d.stage.set
	if not set then
		return
	end
	local B = BANK.Building
	local want = (d.base * CF(B.at)).Position
	local best, bestD = nil, B.within
	for _, m in set:GetChildren() do
		if m:IsA("Model") and m.Name == B.name then
			local p = m:GetPivot().Position
			local dist = (V3(p.X, 0, p.Z) - V3(want.X, 0, want.Z)).Magnitude
			if dist < bestD then
				best, bestD = m, dist
			end
		end
	end
	if not best then
		return
	end
	for _, name in B.hide do
		local group = best:FindFirstChild(name)
		for _, p in (if group then group:GetDescendants() else {}) do
			if p:IsA("BasePart") then
				table.insert(st.hidden, { p, p.LocalTransparencyModifier, p.CastShadow })
				p.LocalTransparencyModifier = 1
				p.CastShadow = false
			end
		end
	end
end

---------------------------------------------------------------------------------------------
-- The jam
---------------------------------------------------------------------------------------------
-- Where a car's outline is at `x` across it (its own studs, from its middle): its front and its back along its length; nil
-- where the game has no outline for it, or it isn't that wide
local function outlineAt(name: string, x: number): (number?, number?)
	local list = Hulls and Hulls[name]
	if not list then
		return nil, nil
	end
	local n = #list // 2
	local front, back = nil :: number?, nil :: number?
	for i = 1, n do
		local j = i % n + 1
		local x0, z0, x1, z1 = list[2 * i - 1], list[2 * i], list[2 * j - 1], list[2 * j]
		if x0 ~= x1 and (x0 - x) * (x1 - x) <= 0 then
			local z = z0 + (z1 - z0) * (x - x0) / (x1 - x0)
			front = if front then math.min(front, z) else z
			back = if back then math.max(back, z) else z
		end
	end
	return front, back
end

-- One street car, as TrafficController's buildTemplate: an anchored Part per mesh, the car's stud-free atlas, wheels on the road;
-- and its four lamps for the night.
local function trafficCar(parent: Instance, name: string, cf: CFrame, tint: Vector3?, lamps: string?): ({ BasePart }, { CFrame })
	local m = Traffic.Models[name]
	local raw = m.raw
	local S = Traffic.Scale
	local lift = raw.size[2] * S / 2
	local parts, offsets = {}, {}
	for i, e in raw.parts do
		local size = V3(math.max(e[3] * S, 0.05), math.max(e[4] * S, 0.05), math.max(e[5] * S, 0.05))
		local p = Instance.new("Part")
		p.Name = name .. i
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		plain(p)
		p.CastShadow = size.Magnitude > JAM.Shadow
		p.Material = MAT.SmoothPlastic
		p.Color = RGB(163, 162, 165)
		p.Size = size
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://" .. tostring(e[1])
		if m.atlas then
			mesh.TextureId = "rbxassetid://" .. tostring(m.atlas)
		end
		mesh.Scale = V3(e[3] / e[9], e[4] / e[10], e[5] / e[11]) * S
		-- (wheels, round and under the middle, keep the atlas's own greys)
		local wheel = math.abs(e[4] - e[5]) < 0.3 and e[4] > 2.5 and e[7] < 0
		if tint and not wheel then
			mesh.VertexColor = tint
		end
		mesh.Parent = p
		local off = CF(e[6] * S, e[7] * S + lift, e[8] * S)
		p.CFrame = cf * off
		p.Parent = parent
		parts[i], offsets[i] = p, off
	end
	-- the lamps: on its outline at their place across it (its box's ends where there is no outline)
	local L = JAM.Lamps
	local halfW, halfL = raw.size[1] * S / 2, raw.size[3] * S / 2
	local list = Hulls and Hulls[name]
	if list then
		halfW = 0
		for i = 1, #list, 2 do
			halfW = math.max(halfW, math.abs(list[i]) * S)
		end
	end
	local x = halfW * L.across
	local front, back = outlineAt(name, x / S)
	local zFront = if front then front * S else -halfL
	local zBack = if back then back * S else halfL
	for _, row in { { "Head", L.head, zFront - L.proud + L.head.size.Z / 2, "head" }, { "Tail", L.tail, zBack + L.proud - L.tail.size.Z / 2, "tail" } } do
		local spec = row[2]
		for _, side in if lamps == "both" or lamps == row[4] then { -1, 1 } else {} do
			local off = CF(side * x, raw.size[2] * S * spec.y, row[3])
			local p = newPart(parent, name .. row[1], spec.size, cf * off, { spec.color, MAT.Neon }, false)
			table.insert(parts, p)
			table.insert(offsets, off)
		end
	end
	return parts, offsets
end

-- THE RED LIGHT (2026-11-14, user: "make the cars and the intersection at a red light"): one of the map's own traffic signals (the
-- stage's copy of the street has the pair at 3rd; a copy of one is taken) stands at the corner of the crossing with 4th, its arm over
-- the road, its heads toward the queue, red and staying red (no TrafficSignal tag: the game's signal clock leaves it alone). Which
-- kerb: the one its arm reaches the road from with its heads toward the queue (the model isn't mirrored). No signal on the stage: none.
local SIGNAL = {
	x = 21, z = 17, -- its pole, in the place's frame (x: the side is worked out)
	lit = RGB(255, 52, 40), amber = RGB(56, 38, 10), green = RGB(10, 44, 30), -- TrafficSignalController's red lit, the others dark
}
local function buildSignal(d: any, st: any, parent: Instance)
	local set = d.stage and d.stage.set
	if not set then
		return
	end
	local src: Model? = nil
	for _, m in set:GetDescendants() do
		if m:IsA("Model") and (m:HasTag("TrafficSignal") or m.Name == "TrafficSignal") and m:FindFirstChild("Pole", true) and m:FindFirstChild("Lenses", true) then
			src = m
			break
		end
	end
	if not src then
		-- (none on the stage's copy: any of the real map's that this client has)
		local map = workspace:FindFirstChild("Map")
		local furniture = map and map:FindFirstChild("StreetFurniture")
		local signals = furniture and furniture:FindFirstChild("Signals")
		for _, m in if signals then signals:GetChildren() else {} do
			if m:IsA("Model") and m:FindFirstChild("Pole", true) and m:FindFirstChild("Lenses", true) then
				src = m
				break
			end
		end
	end
	if not src then
		return
	end
	local f = folder(parent, "Signal")
	local m = src:Clone()
	m:RemoveTag("TrafficSignal")
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			plain(p)
		end
	end
	local pole = m:FindFirstChild("Pole", true) :: BasePart
	local arm = m:FindFirstChild("Arm", true)
	local gui = m:FindFirstChild("Lenses", true) :: SurfaceGui
	local head = gui.Parent :: BasePart
	local toPlace: CFrame = st.at:Inverse()
	-- its heads toward the queue: their face along the place's +z (north, the way the cars come from)
	local n = toPlace:VectorToWorldSpace(head.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face)))
	local turn = -math.atan2(n.X, n.Z)
	local about = CF(pole.Position)
	m:PivotTo(about * CFrame.Angles(0, turn, 0) * about:Inverse() * m:GetPivot())
	-- the kerb its arm reaches the road from
	local at = toPlace * pole.Position
	local side = 1
	if arm and arm:IsA("BasePart") and (toPlace * arm.Position).X > at.X then
		side = -1
	end
	m:PivotTo(m:GetPivot() + st.at:VectorToWorldSpace(V3(side * SIGNAL.x - at.X, 0, SIGNAL.z - at.Z)))
	for _, g in m:GetDescendants() do
		if g:IsA("SurfaceGui") and g.Name == "Lenses" then
			for name, color in { Red = SIGNAL.lit, Amber = SIGNAL.amber, Green = SIGNAL.green } do
				local lens = g:FindFirstChild(name)
				if lens and lens:IsA("GuiObject") then
					lens.BackgroundColor3 = color
				end
			end
		end
	end
	m.Parent = f
	st.signal = m
end

local function buildJam(st: any, parent: Instance)
	local at: CFrame = st.at
	local f = folder(parent, "Jam")
	st.creepers = {}
	st.carBoxes = {} -- { x, z, half width, half length, height, along x? } for the notes (none lands inside a car)
	for _, row in JAM.Cars do
		local m = Traffic.Models[row[1]]
		if m then
			local cf = at * (CF(row[2], 0, row[3]) * CFrame.Angles(0, RAD(row[4]), 0))
			if row[8] then
				-- two wheels up on the kerb on its side of the street: rolled about its length, its kerb side up
				local turn = CFrame.Angles(0, RAD(row[4]), 0)
				local kerbSide = if turn.RightVector.X * row[2] > 0 then 1 else -1 -- (+1: its own right side is the kerb's)
				local roll = math.atan(JAM.Kerb.up / math.max(1, m.width - JAM.Kerb.inset))
				cf = at * (CF(row[2], JAM.Kerb.up / 2, row[3]) * turn * CFrame.Angles(0, 0, kerbSide * roll))
			end
			local parts, offsets = trafficCar(f, row[1], cf, if row[5] then JAM.Tints[row[5]] else nil, row[7])
			local across = math.abs(math.sin(RAD(row[4]))) > 0.7
			table.insert(st.carBoxes, { row[2], row[3], if across then m.length / 2 else m.width / 2, if across then m.width / 2 else m.length / 2, m.height })
			if row[6] then
				table.insert(st.creepers, { parts = parts, offsets = offsets, cf = cf, at = row[6][1], by = row[6][2], now = 0, cfs = table.create(#parts) })
			end
		end
	end
end

-- The friend's Roadster, standing in the jam with its brake on, in a paint that isn't the viewer's; the friend at its wheel.
local function buildFriendCar(d: any, st: any, film: any, parent: Instance)
	local at: CFrame = st.at
	local spot = film.Shots.Marks.friendCar
	local cf = at * (CF(spot[1], 0, spot[2]) * CFrame.Angles(0, RAD(spot[3]), 0))
	st.friendCF = cf
	local mine = d.look and d.look.Paint
	local paint = FRIEND.paints[1]
	for _, p in FRIEND.paints do
		if p ~= mine then
			paint = p
			break
		end
	end
	local car = Visuals.createRoadster(parent, { Paint = paint }, GameConfig)
	local dim = (AAConfig.Cine and AAConfig.Cine.HeroLights) or 1
	for _, p in car:GetDescendants() do
		if p:IsA("BasePart") then
			if string.sub(p.Name, 1, 6) == "Driver" then
				p:Destroy() -- (the game's stand-in driver: the friend sits here)
			else
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			end
		elseif p:IsA("Light") then
			-- (its own lamps come on at night, Visuals: at the film's strength, as the viewer's car's are)
			p.Brightness *= dim
		end
	end
	Visuals.place(car, cf)
	Visuals.animate(car, 0, { speed = 0, steer = 0, time = 0, height = 0, thrust = 0, wingDeploy = false, brake = true })
	st.friendCar = car
	table.insert(st.carBoxes, { spot[1], spot[2], 3.9, 8.2, 4.1 })
	-- the cabin's light on their face for the close-up
	local lamp = holder(parent, "FriendFill", cf * CF(FRIEND.fillAt), V3(0.2, 0.2, 0.2))
	local light = Instance.new("PointLight")
	light.Range = FRIEND.fillRange
	light.Brightness = FRIEND.fill
	light.Color = FRIEND.fillColor
	light.Shadows = false
	light.Enabled = false
	light.Parent = lamp
	st.friendFill = light
	-- the friend: in the seat for the whole film; the close-up's lens from their own head
	local pal = d.people and d.people.pal
	if pal then
		pal:play(nil, 0)
		pal:place(cf * pal.seat)
		if pal.headAt then
			film.Shots.ById.friend.cam = film.Shots.friendCam(pal.headAt)
		end
	end
end

---------------------------------------------------------------------------------------------
-- The money
---------------------------------------------------------------------------------------------
-- the $ on a sack's two broad sides, and the sack: MoneyDropController's
local function bagSign(part: BasePart, normal: Enum.NormalId)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = normal
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(150, 200)
	g.LightInfluence = 0.4
	g.MaxDistance = 300
	g.Parent = part
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.64)
	t.Size = UDim2.fromScale(0.62, 0.46)
	t.Text = "$"
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = DropConfig.Sign
	t.TextStrokeColor3 = DropConfig.SignEdge
	t.TextStrokeTransparency = 0.2
	t.Parent = g
end

local function bagTemplate(): BasePart
	local ok, mesh = pcall(function()
		return AssetService:CreateMeshPartAsync(DropConfig.Mesh, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic })
	end)
	local p: BasePart
	if ok and mesh then
		p = mesh
	else
		-- (the bags still fly: a plain round sack)
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.TopSurface, b.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p = b
	end
	p.Name = "MoneyBag"
	-- (the event's own dress: DropConfig, never numbers copied here; cloth only if a config without them is ever loaded)
	p.Material = DropConfig.Material or MAT.Fabric
	p.Reflectance = DropConfig.Reflectance or 0
	plain(p)
	p.CastShadow = MONEY.Shadows
	bagSign(p, Enum.NormalId.Front)
	bagSign(p, Enum.NormalId.Back)
	return p
end

local function bagSize(kind: any): Vector3
	return DropConfig.MeshSize * (DropConfig.Height * kind.size / DropConfig.MeshSize.Y * MONEY.Scale)
end

-- How a bag lies: its turn, and how high its middle is over what it lies on
local function lie(how: string, size: Vector3, yaw: number): (CFrame, number)
	if how == "back" then
		return CFrame.Angles(0, RAD(yaw), 0) * CFrame.Angles(RAD(-90), 0, 0), size.Z / 2
	elseif how == "side" then
		return CFrame.Angles(0, RAD(yaw), 0) * CFrame.Angles(0, 0, RAD(90)), size.X / 2
	end
	return CFrame.Angles(0, RAD(yaw), 0), size.Y / 2
end

local function groundOf(on: any): number
	return if on == "walk" then 0.4 elseif type(on) == "number" then on else 0
end

-- The event's glow on a bag (the light set), off until the bag is first seen (frame)
local function glowOn(st: any, part: BasePart, item: any)
	local glow = BagGlow.add(part, part.Size.Y, MONEY.Glow.lite)
	if not glow then
		return
	end
	local emitters = {}
	for _, x in part:GetDescendants() do
		if x:IsA("ParticleEmitter") then
			x.Enabled = false
			table.insert(emitters, x)
		end
	end
	table.insert(st.glows, { item = item, glow = glow, emitters = emitters, on = false })
end

local function buildBags(st: any, parent: Instance)
	local at: CFrame = st.at
	local S = st.film.Shots
	local M = S.Marks
	local f = folder(parent, "Bags")
	local template = bagTemplate()
	local rng = Random.new(MONEY.Notes.seed + 7)
	local hole = MONEY.From[1]
	local o = MONEY.From[2]
	local function start(): CFrame
		return at * (CF(hole + V3(rng:NextNumber(-o.X, o.X), rng:NextNumber(-o.Y, o.Y), rng:NextNumber(-o.Z, o.Z))) * CFrame.Angles(0, rng:NextNumber(-3, 3), 0))
	end
	local first, later = {}, {} -- (two pools: the ones that only fly once are at rest, and left alone, long before the others)
	local n = #MONEY.Bags
	st.glows = {}
	for i, row in MONEY.Bags do
		local kind = DropConfig.kind(row[1])
		local more = row[6] or {}
		local p = template:Clone()
		p.Size = bagSize(kind)
		p.Color = DropConfig.Gold or kind.color
		local rot, up = lie(row[4], p.Size, rng:NextNumber(-180, 180))
		local rest = at * (CF(row[2], groundOf(row[5]) + up, row[3]) * rot)
		local dist = (V3(row[2], 0, row[3]) - V3(hole.X, 0, hole.Z)).Magnitude
		-- (one that lands on a roof or the porch stays near where it lands: small hops)
		local hops = if type(row[5]) == "number" then MONEY.RoofHops else MONEY.Hops
		local spin = V3(rng:NextInteger(1, 2), 0, rng:NextInteger(-1, 1))
		local t0, fly = M.floor + MONEY.Stagger * (i - 1) / n, MONEY.Base + dist / MONEY.Speed
		if more.late then
			-- thrown out by the after-shock, to land `late` s into "burst"
			t0 = M.after + 0.05 * i % 0.2
			fly = S.ById.burst.t + more.late - t0
		end
		local item: any = {
			name = "bag" .. i, part = p, kind = "bag", before = at * HIDDEN, on = row[5], row = i,
			legs = { { t = t0, k = toss(start(), rest, fly, MONEY.Arc[1] + dist * MONEY.Arc[2], spin, hops) } },
		}
		-- in the Roadster's way: knocked on when it reaches it
		local kick = more.kick
		if kick then
			local when = reachedAt(S, V3(row[2], 0, row[3]), math.min(p.Size.X, p.Size.Y) / 2)
			if when then
				local K = MONEY.Kick
				local rot2, up2 = lie(kick[3], p.Size, rng:NextNumber(-180, 180))
				local to = at * (CF(kick[1], groundOf(kick[4]) + up2, kick[2]) * rot2)
				local far = (V3(kick[1], 0, kick[2]) - V3(row[2], 0, row[3])).Magnitude
				item.kickAt = when
				item.on = kick[4]
				item.firstOn = row[5]
				table.insert(item.legs, { t = when, k = toss(rest, to, K.base + far / K.speed, K.up + far * K.arc, V3(rng:NextInteger(1, 2), 0, 1), if type(kick[4]) == "number" then MONEY.RoofHops else K.hops) })
			end
		end
		p.CFrame = at * HIDDEN
		p.Parent = f
		if more.glow then
			glowOn(st, p, item)
		end
		table.insert(if #item.legs > 1 or more.late then later else first, item)
		table.insert(st.items, item)
	end
	-- on the Roadster: out of the hole onto its glass roof in the wreck, riding it out; one is thrown off in its spin
	local R = MONEY.Riders
	local riders = {}
	local wreck = S.flight(M.rest + 0.01)
	for i, r in ipairs(R :: { any }) do
		local kind = DropConfig.kind("small")
		local p = template:Clone()
		p.Name = "RiderBag"
		p.Size = bagSize(kind) * r.scale
		p.Color = DropConfig.Gold or kind.color
		local rot, up = lie("back", p.Size, r.yaw)
		local offset = CF(r.x, R.top - R.sink - (r.drop or 0) + up, r.z) * rot
		local t0 = M.floor + r.at
		local k = toss(start(), at * wreck * offset, 0.9, 9, V3(1, 0, 0), { { 0.3, 0.2, 0.5 } })
		local item: any = { name = "rider" .. i, part = p, kind = "rider", before = at * HIDDEN, legs = { { t = t0, k = k } }, ride = { from = t0 + k.total, offset = offset } }
		if r.off then
			local when = M.spin + r.off
			local rot2, up2 = lie(r.rest[3], p.Size, rng:NextNumber(-180, 180))
			item.ride.to = when
			item.on = nil
			table.insert(item.legs, { t = when, k = toss(at * S.flight(when) * offset, at * (CF(r.rest[1], up2, r.rest[2]) * rot2), 0.75, 3.5, V3(1, 0, 1), MONEY.Kick.hops) })
		end
		p.CFrame = at * HIDDEN
		p.Parent = f
		if r.glow then
			glowOn(st, p, item)
		end
		table.insert(riders, item)
		table.insert(st.items, item)
	end
	template:Destroy()
	st.bags = newPool(first)
	st.bagsLater = newPool(later)
	st.riders = newPool(riders)
	-- the event's pick-up burst, for the hole and for the Roadster coming back out
	st.burst = BagGlow.burstPoint(f, MONEY.Glow.lite)
end

-- The banknotes: each a column over the street (or the hole in the porch roof) it is blown to the top of, then flutters down
local function buildNotes(st: any, parent: Instance)
	local at: CFrame = st.at
	local S = st.film.Shots
	local M = S.Marks
	local N = MONEY.Notes
	local f = folder(parent, "Notes")
	local rng = Random.new(N.seed)
	local notes = {}
	local function free(x: number, z: number): boolean
		for _, b in st.carBoxes do
			if math.abs(x - b[1]) < b[3] + N.car and math.abs(z - b[2]) < b[4] + N.car then
				return false
			end
		end
		return true
	end
	local tone = { N.color, N.material }
	for i = 1, N.count do
		local x, z, ground = 0, 0, 0.05
		if i <= N.hole[5] then
			x, z = rng:NextNumber(N.hole[1], N.hole[2]), rng:NextNumber(N.hole[3], N.hole[4])
			ground = BANK.Floor + 0.05
		else
			for _ = 1, 30 do
				x = rng:NextNumber(N.street[1], N.street[2])
				z = N.street[3] + (N.street[4] - N.street[3]) * rng:NextNumber() ^ 1.6
				if free(x, z) then
					break
				end
			end
		end
		local top = rng:NextNumber(N.top[1], N.top[2])
		local fall = rng:NextNumber(N.fall[1], N.fall[2])
		local sway, rate = rng:NextNumber(N.sway[1], N.sway[2]), rng:NextNumber(N.rate[1], N.rate[2])
		local ph = rng:NextNumber(0, 6.28)
		local down = (top - ground) / fall
		-- where its swaying takes it as it touches down (it rests there, flat)
		local rx = x + sway * math.sin(rate * down + ph)
		local rz = z + 0.6 * sway * math.sin(0.7 * rate * down + ph * 1.7)
		local p = newPart(f, "Note", N.size, at * HIDDEN, tone, false)
		notes[i] = {
			part = p, at = N.stagger * rng:NextNumber(), rise = rng:NextNumber(N.rise[1], N.rise[2]), from = MONEY.From[1] + V3(rng:NextNumber(-2, 2), rng:NextNumber(-1, 2), 0),
			x = x, z = z, top = top, fall = fall, sway = sway, rate = rate, ph = ph, down = down, yaw = rng:NextNumber(0, 6.28), spin = rng:NextNumber(-1.2, 1.2),
			rest = CF(rx, ground, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
		}
	end
	st.notes = notes
	st.noteParts, st.noteCFs = table.create(N.count), table.create(N.count)
	st.notePool = {}
	st.notesLast = 0
	for i, n in notes do
		st.noteParts[i] = n.part
		st.noteCFs[i] = at * HIDDEN
		st.notesLast = math.max(st.notesLast, n.at + n.rise + n.down)
	end
	-- off the Roadster as it gets away: each from where the car is as it lets go
	local TR = MONEY.Trail
	local trng = Random.new(TR.seed)
	local trail = {}
	local t0, t1 = M.burst + TR.from, S.Length - TR.to
	st.trailParts, st.trailCFs = table.create(TR.count), table.create(TR.count)
	for i = 1, TR.count do
		local when = t0 + (t1 - t0) * (i - 1 + trng:NextNumber(0.1, 0.9)) / TR.count
		local car = S.flight(when)
		local p0 = (car * CF(trng:NextNumber(-1.5, 1.5), TR.top, trng:NextNumber(0, 6))).Position
		local v = (S.flight(when + 1 / 60).Position - S.flight(when - 1 / 60).Position) * 30
		local p = newPart(f, "TrailNote", N.size, at * HIDDEN, tone, false)
		-- (how long it is in the air: until its height comes down to the road)
		local down = 0.25
		while p0.Y + TR.lift * (1 - math.exp(-4 * down)) - TR.fall * (down - 0.25) > 0.05 and down < 6 do
			down += 1 / 60
		end
		trail[i] = {
			part = p, at = when, from = p0, carry = V3(v.X, 0, v.Z) * TR.carry / TR.drag, sway = trng:NextNumber(TR.sway[1], TR.sway[2]), rate = trng:NextNumber(TR.rate[1], TR.rate[2]),
			ph = trng:NextNumber(0, 6.28), yaw = trng:NextNumber(0, 6.28), spin = trng:NextNumber(-1.5, 1.5), down = down,
		}
		st.trailParts[i] = p
		st.trailCFs[i] = at * HIDDEN
	end
	st.trail = trail
	st.trailFrom = t0
end

-- A note `since` s after the burst, in the place's frame
local function noteAt(n: any, since: number): CFrame
	local s = since - n.at
	if s <= 0 then
		return HIDDEN
	end
	if s < n.rise then
		local k = 1 - (1 - s / n.rise) ^ 2
		local top = V3(n.x + n.sway * math.sin(n.ph), n.top, n.z + 0.6 * n.sway * math.sin(n.ph * 1.7))
		return CF(n.from:Lerp(top, k)) * CFrame.Angles(s * 9, n.yaw, s * 7)
	end
	local f = s - n.rise
	if f >= n.down then
		return n.rest
	end
	local w = n.rate * f
	local pos = V3(n.x + n.sway * math.sin(w + n.ph), n.top - n.fall * f, n.z + 0.6 * n.sway * math.sin(0.7 * w + n.ph * 1.7))
	local cf = CF(pos) * CFrame.Angles(0, n.yaw + n.spin * f, 0) * CFrame.Angles(0.9 * math.sin(w + n.ph), 0, 0.7 * math.cos(1.3 * w))
	-- (flat as it touches down)
	local left = n.down - f
	if left < 0.3 then
		return cf:Lerp(n.rest, 1 - left / 0.3)
	end
	return cf
end

-- A note off the Roadster at film time t, in the place's frame: out of sight until it lets go; carried on, lifted a little by the
-- car's wake, then down, rocking, to lie on the road
local function trailAt(n: any, t: number): CFrame
	local s = t - n.at
	if s <= 0 then
		return HIDDEN
	end
	local TR = MONEY.Trail
	local landed = s >= n.down
	s = math.min(s, n.down) -- (where it touches down is where it stays)
	local carried = n.carry * (1 - math.exp(-TR.drag * s))
	local y = n.from.Y + TR.lift * (1 - math.exp(-4 * s)) - TR.fall * math.max(0, s - 0.25)
	local w = n.rate * s
	local pos = n.from + carried + V3(n.sway * math.sin(w + n.ph) * math.min(1, s * 2), 0, 0)
	if landed then
		return CF(pos.X, 0.05, pos.Z) * CFrame.Angles(0, n.yaw + n.spin * s, 0)
	end
	-- (rocking less and less over its last moments in the air, so it lies down flat)
	local rock = math.clamp((n.down - s) / 0.3, 0, 1)
	return CF(pos.X, math.max(y, 0.05), pos.Z) * CFrame.Angles(0, n.yaw + n.spin * s, 0) * CFrame.Angles(0.9 * rock * math.sin(w + n.ph), 0, 0.7 * rock * math.cos(1.3 * w))
end

---------------------------------------------------------------------------------------------
-- Dust, glass, coins
---------------------------------------------------------------------------------------------
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end
local function emitter(part: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = part
	return e
end

local function buildFx(st: any, parent: Instance)
	local at: CFrame = st.at
	local f = folder(parent, "Fx")
	-- (night: dust takes most of its light from what is near it: the bank's lamps, the fire in the doorway)
	local function dust(part: Instance, name: string, big: number, life: number, speed: number, spread: number, color: Color3?): ParticleEmitter
		return emitter(part, name, {
			Texture = SMOKE, Color = ColorSequence.new(color or FX.Dust), LightInfluence = 0.8,
			Size = NumberSequence.new({ kp(0, big * 0.35), kp(1, big) }),
			Transparency = NumberSequence.new({ kp(0, 0.35), kp(0.6, 0.6), kp(1, 1) }),
			Lifetime = NumberRange.new(life * 0.7, life), Speed = NumberRange.new(speed * 0.4, speed), SpreadAngle = Vector2.new(spread, spread),
			Drag = 2, Acceleration = V3(0, 1.5, 0), RotSpeed = NumberRange.new(-20, 20), EmissionDirection = Enum.NormalId.Back,
		})
	end
	local function glass(part: Instance): ParticleEmitter
		return emitter(part, "Glass", {
			Texture = SPARK, Color = ColorSequence.new(RGB(214, 236, 255)), LightEmission = 0.6, LightInfluence = 0.4,
			Size = NumberSequence.new({ kp(0, 0.5), kp(1, 0.1) }), Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(20, 50),
			SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, -60, 0), EmissionDirection = Enum.NormalId.Back,
		})
	end
	local roof = holder(f, "RoofDust", at * CF(FX.Roof[1]), FX.Roof[2])
	local door = holder(f, "DoorDust", at * CF(FX.Door[1]), FX.Door[2])
	local ground = holder(f, "GroundDust", at * CF(FX.Ground[1]), FX.Ground[2])
	local windows = {}
	for _, p in st.windows do
		table.insert(windows, glass(p))
	end
	st.fx = {
		roof = dust(roof, "Burst", 22, 3, 22, 75),
		door = dust(door, "Burst", 26, 3.2, 20, 70),
		ground = dust(ground, "Burst", 20, 2.6, 26, 35),
		haze = dust(door, "Haze", 12, 3.2, 3, 70),
		-- dark smoke up from the hole
		column = emitter(door, "Smoke", {
			Texture = SMOKE, Color = ColorSequence.new(FX.Smoke), LightInfluence = 0.7,
			Size = NumberSequence.new({ kp(0, 6), kp(1, 18) }), Transparency = NumberSequence.new({ kp(0, 0.45), kp(0.7, 0.7), kp(1, 1) }),
			Lifetime = NumberRange.new(3, 4.2), Speed = NumberRange.new(5, 9), SpreadAngle = Vector2.new(18, 18), Drag = 0.6,
			Acceleration = V3(0, 3, 0), RotSpeed = NumberRange.new(-15, 15), EmissionDirection = Enum.NormalId.Top,
		}),
		glass = glass(door),
		windows = windows,
		coins = emitter(door, "Coins", {
			Texture = SPARK, Color = ColorSequence.new(RGB(255, 214, 90)), LightEmission = 0.8, LightInfluence = 0.2,
			Size = NumberSequence.new({ kp(0, 0.7), kp(1, 0.25) }), Lifetime = NumberRange.new(0.9, 1.6), Speed = NumberRange.new(26, 56),
			SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, -70, 0), EmissionDirection = Enum.NormalId.Back,
		}),
		-- sparks: metal on stone, out with the dust
		sparks = emitter(door, "Sparks", {
			Texture = SPARK, Color = ColorSequence.new(RGB(255, 176, 80)), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ kp(0, 0.4), kp(1, 0.05) }), Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(30, 70),
			SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, -50, 0), EmissionDirection = Enum.NormalId.Back,
		}),
	}
end

---------------------------------------------------------------------------------------------
-- The dash
---------------------------------------------------------------------------------------------
local function buildDash(d: any, st: any)
	local screen = d.car and d.car:FindFirstChild("CenterScreen", true)
	if not screen or not screen:IsA("BasePart") then
		return
	end
	local own = screen:FindFirstChild("Display")
	local canvas = if own and own:IsA("SurfaceGui") then own.CanvasSize else Vector2.new(800, 387)
	local g = Instance.new("SurfaceGui")
	g.Name = "DropDash"
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = canvas
	g.LightInfluence = 0
	g.Brightness = 1
	g.Enabled = false
	local W, H = canvas.X, canvas.Y
	local function box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, round: number?): Frame
		local fr = Instance.new("Frame")
		fr.BorderSizePixel = 0
		fr.BackgroundColor3 = color
		fr.Position = UDim2.fromOffset(x, y)
		fr.Size = UDim2.fromOffset(w, h)
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, round)
			c.Parent = fr
		end
		fr.Parent = parent
		return fr
	end
	local function text(parent: Instance, x: number, y: number, w: number, h: number, s: string, size: number, color: Color3, align: Enum.TextXAlignment?, font: Enum.Font?): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(x, y)
		t.Size = UDim2.fromOffset(w, h)
		t.Font = font or Enum.Font.GothamBold
		t.Text = s
		t.TextSize = size
		t.TextColor3 = color
		t.TextXAlignment = align or Enum.TextXAlignment.Center
		t.Parent = parent
		return t
	end
	box(g, 0, 0, W, H, DASH.bg)
	-- the speed, big, on the left
	local speed = text(g, 20, 14, 380, 190, "0", 190, DASH.text, Enum.TextXAlignment.Center, Enum.Font.GothamBlack)
	text(g, 20, 196, 380, 34, "MPH", 30, DASH.dim)
	-- the gauge on the right: a bar, E at its empty end and F at its full one
	local gx, gy, gw, gh = 440, 70, 320, 54
	box(g, gx, gy, gw, gh, DASH.back, 12)
	local fill = box(g, gx + 6, gy + 6, gw - 12, gh - 12, DASH.low, 8)
	text(g, gx, gy + gh + 8, 40, 40, "E", 34, DASH.dim, Enum.TextXAlignment.Left)
	text(g, gx + gw - 40, gy + gh + 8, 40, 40, "F", 34, DASH.dim, Enum.TextXAlignment.Right)
	-- NO GAS: a red plate across the foot of the screen, a ! in a ring before the words
	local warn = box(g, 20, H - 134, W - 40, 114, DASH.out, 18)
	warn.Visible = false
	local ring = box(warn, 26, 17, 80, 80, DASH.text, 40)
	text(ring, 0, 0, 80, 80, "!", 64, DASH.out, nil, Enum.Font.GothamBlack)
	text(warn, 120, 0, W - 40 - 140, 114, "NO GAS", 92, DASH.text, nil, Enum.Font.GothamBlack)
	g.Parent = screen
	st.dash = { gui = g, own = own, speed = speed, fill = fill, fillFull = gw - 12, warn = warn, shown = false, speedNow = -1, fillNow = -1, warnNow = false }
end

-- The dash at film time t: on while the car flies, the game's own picture back when it isn't
local function frameDash(st: any, film: any, t: number)
	local D = st.dash
	if not D then
		return
	end
	local S = film.Shots
	local M = S.Marks
	local on = t < M.contact
	if on ~= D.shown then
		D.shown = on
		D.gui.Enabled = on
		if D.own then
			D.own.Enabled = not on
		end
	end
	if not on then
		return
	end
	local speed = math.floor(S.speedShare(t) / DASH.cruiseShare * DASH.cruise + 0.5)
	if speed ~= D.speedNow then
		D.speedNow = speed
		D.speed.Text = tostring(speed)
	end
	-- the gauge, by its keys, empty at NO GAS
	local full = 0
	if t < M.noGas then
		local keys = st.fuelKeys
		full = keys[1][2]
		for i = 2, #keys do
			local a, b = keys[i - 1], keys[i]
			if t >= a[1] then
				full = a[2] + (b[2] - a[2]) * math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
			end
		end
	end
	local px = math.floor(D.fillFull * full + 0.5)
	if px ~= D.fillNow then
		D.fillNow = px
		D.fill.Size = UDim2.fromOffset(px, D.fill.Size.Y.Offset)
		D.fill.Visible = px > 0
		D.fill.BackgroundColor3 = if full > 0.5 then DASH.ok elseif full > 0.12 then DASH.low else DASH.out
	end
	-- NO GAS: three blinks, then lit
	local warn = false
	if t >= M.noGas then
		local N = M.noGasSpec
		local s = t - M.noGas
		local i = math.floor(s / N.every)
		warn = i >= N.blinks or (s - i * N.every) < N.on
	end
	if warn ~= D.warnNow then
		D.warnNow = warn
		D.warn.Visible = warn
	end
end

---------------------------------------------------------------------------------------------
-- The film's own person
---------------------------------------------------------------------------------------------
-- The friend ("pal"): a friend in this server, else one of the viewer's friends, else the chase's stand-in; seated as a driver. Their
-- own Roadster is built after the cast (build): they wait where nothing moves them until CineCast has measured their head (0.2 s on).
function P.makePal(parent: Instance, d: any, _film: any): any
	local pick = Cast.pickFriend()
	d.palPick = pick
	local model = if pick then Rig.fromUser(pick) else nil
	if not model then
		model = Cast.standIn()
	end
	if not model then
		return nil
	end
	local rig = Cast.seated(model, parent, false, d.base * CF(40, -400, 0))
	local from = os.clock()
	while rig.room == nil and os.clock() - from < 0.8 and not d.stopped do
		task.wait(0.05)
	end
	rig.faceSkip.JawDrop = true -- their mouth is their line's ("Huh?"), and stays as it leaves it: a little open
	return rig
end

---------------------------------------------------------------------------------------------
-- The hooks
---------------------------------------------------------------------------------------------
function P.build(d: any, film: any)
	local S = film.Shots
	local st: any = { at = d.base * S.placeCF("cjam"), film = film, items = {} }
	d.drop = st
	local root: Instance = d.props
	-- (night: the Director's own night things stay as the chase has them: the flares on the lamps, the street's lamps going by
	-- in the cabin. The first two cuts, by day, switched them off here.)
	hideGroundFloor(d, st)
	buildBank(st, root)
	buildJam(st, root)
	local okSignal, errSignal = pcall(buildSignal, d, st, root)
	if not okSignal then
		warn("[DropFilm] the red light:", errSignal)
	end
	buildFriendCar(d, st, film, root)
	buildBags(st, root)
	buildNotes(st, root)
	buildFx(st, root)
	buildDash(d, st)
	-- the gauge's keys in film time
	st.fuelKeys = {}
	for _, k in DASH.fuel do
		table.insert(st.fuelKeys, { S.ById[k[1]].t + k[2], k[3] })
	end
	table.insert(st.fuelKeys, { S.Marks.noGas, 0 })
end

-- More to download behind the black: the sack, the glow's pictures (the rest is in d.props, fetched with the cast)
function P.assets(_d: any, _film: any): { any }
	local out: { any } = { DropConfig.Mesh }
	for _, id in BagGlow.assets() do
		table.insert(out, id)
	end
	return out
end

function P.settle(_d: any, _film: any) end

-- The attic's sign at film time t: how far it has dropped (degrees), and how far off the wall it hangs
local function signAt(M: any, t: number): (number, number)
	local SG = BANK.Sign
	if t < M.contact then
		return 0, 0
	end
	local function drop(s: number, len: number, from: number, to: number, wobble: number): number
		if s < len then
			local x = s / len
			return from + (to - from) * x * x -- (it falls: faster and faster, then stops dead on its last fixing)
		end
		local r = s - len
		return to + wobble * math.exp(-3 * r) * math.sin(11 * r)
	end
	if t < M.after then
		return drop(t - M.contact, SG.swing[1], 0, SG.first, SG.wobble[1]), 0
	end
	local s = t - M.after
	return drop(s, SG.swing[2], SG.first, SG.second, SG.wobble[2]), SG.off * smooth(s / SG.swing[2])
end

function P.frame(d: any, film: any, shot: any, t: number, u: number, _dt: number, newShot: boolean)
	local st = d.drop
	if not st then
		return
	end
	local S = film.Shots
	local M = S.Marks
	local at: CFrame = st.at
	-- behind the black the Director draws moments out of order: everything is posed, nothing is thrown into the air
	local quiet = d.settling == true and d.settled ~= true
	local last = st.lastT
	st.lastT = if quiet then nil else t
	local function crossed(at0: number): boolean
		return not quiet and last ~= nil and last < at0 and t >= at0 and t - last < 0.5
	end

	-- THE JAM: a car rolls up a foot and stops
	for _, c in st.creepers do
		local now = c.by * smooth((t - c.at) / JAM.CreepTime)
		if math.abs(now - c.now) > 1e-4 then
			c.now = now
			local cf = c.cf * CF(0, 0, -now)
			for i, off in c.offsets do
				c.cfs[i] = cf * off
			end
			moveAll(c.parts, c.cfs)
		end
	end

	-- THE FRIEND: in their car all through; their close-up plays their clip, lights their face and opens their car to the lens
	local pal = d.people and d.people.pal
	local palClip = film.Clips.dropFriendLook
	if pal and (shot.pal or newShot) then
		local F = S.ById.friend
		pal:play(palClip, if shot.pal then u else math.clamp(t - F.t, 0, F.len))
		pal:blink(t)
		pal:place(st.friendCF * pal.seat)
	end
	if st.friendCar and (shot.palIn or newShot) then
		if newShot then
			Visuals.setInteriorView(st.friendCar, shot.palIn == true)
			st.friendFill.Enabled = shot.palIn == true
		end
		-- (its glass turns inside out for a lens in its cabin, and back, on its own next frame)
		Visuals.animate(st.friendCar, 0, { speed = 0, steer = 0, time = t, height = 0, thrust = 0, wingDeploy = false, brake = true })
	end

	-- THE DASH
	frameDash(st, film, t)

	-- THE JETS: a cough or two after they've died
	local fxs = shot.fx
	if fxs and fxs.cough and d.heroCF then
		for _, w in fxs.cough do
			if u >= w[1] and u < w[2] then
				d:_setJets(true)
			end
		end
	end

	-- THE BANK and THE MONEY: every piece and every bag where it is by now
	framePool(st, st.stone, t)
	framePool(st, st.bags, t)
	framePool(st, st.bagsLater, t)
	framePool(st, st.riders, t)
	-- banknotes: out of the hole from the second hit; off the Roadster as it gets away
	local since = t - M.floor
	do
		local pool = st.notePool
		local on, air = since > 0, since > 0 and since < st.notesLast
		if on ~= pool.on or air or (on and not pool.rest) then
			local cfs = st.noteCFs
			for i, n in st.notes do
				cfs[i] = at * noteAt(n, since)
			end
			moveAll(st.noteParts, cfs)
		end
		pool.on, pool.rest = on, on and not air
		local out = t > st.trailFrom
		if out or st.trailOut then
			st.trailOut = out
			local cfs2 = st.trailCFs
			for i, n in st.trail do
				cfs2[i] = at * trailAt(n, t)
			end
			moveAll(st.trailParts, cfs2)
		end
	end
	-- the event's glow on the marked bags, from the moment each is first seen
	if not quiet then
		for _, g in st.glows do
			local on = t >= g.item.legs[1].t
			if on ~= g.on then
				g.on = on
				for _, e in g.emitters do
					e.Enabled = on
				end
				if on then
					BagGlow.fill(g.glow)
				end
			end
		end
	end

	-- THE ATTIC'S SIGN, knocked loose
	do
		local deg, off = signAt(M, t)
		local key = math.floor(deg * 50 + 0.5) + math.floor(off * 1000 + 0.5) * 100000
		if key ~= st.sign.now then
			st.sign.now = key
			st.sign.part.CFrame = st.sign.at(deg, off)
		end
	end

	-- NIGHT: the bank's lights. Its windows go out and its middle lamp is crushed on the first hit; the porch lamp becomes the
	-- fire in the doorway on the second.
	do
		local lit = t < M.contact
		if lit ~= st.windowsLit then
			st.windowsLit = lit
			local tone = if lit then NIGHT.Window else BANK.Tones.glass
			for _, p in st.windows do
				p.Color, p.Material = tone[1], tone[2]
			end
			for _, row in st.upLights do
				if row.middle then
					row.light.Enabled = lit
				end
			end
		end
		local Pc = st.porch
		local fire = t >= M.floor
		if fire ~= Pc.fire then
			Pc.fire = fire
			local spec = if fire then NIGHT.Fire else NIGHT.Porch
			Pc.part.CFrame = at * CF(spec.at)
			Pc.light.Color, Pc.light.Range = spec.color, spec.range
		end
		local want = NIGHT.Porch.brightness
		if fire then
			local F = NIGHT.Fire
			local s = t - M.floor
			want = (F.glow + (F.peak - F.glow) * math.exp(-F.settle * s)) * (1 + F.waver * math.sin(s * 23) * math.sin(s * 7.3))
		elseif t >= M.contact then
			want = 0 -- (between the two hits: the porch lamp is gone with the porch's roof)
		end
		want = math.floor(want * 50 + 0.5) / 50
		if want ~= Pc.now then
			Pc.now = want
			Pc.light.Brightness = want
		end
	end
	-- the police lights: the Director's flashing light kept over the first police car, the film's own over the second
	do
		local sf = (fxs and fxs.strobeFace) or 0
		local G = st.copGlow
		if shot.cops and sf > 0 then
			local C = NIGHT.Cop
			local x1, z1 = S.copAt(1, t)
			local x2, z2 = S.copAt(2, t)
			if d.glowPart then
				d.glowPart.CFrame = at * CF(x1, C.up, z1)
			end
			local phase = math.floor(t * 8) % 8
			local redOn, blueOn = phase == 0 or phase == 2, phase == 4 or phase == 6
			G.part.CFrame = at * CF(x2, C.up, z2)
			local key = if redOn then 1 elseif blueOn then 2 else 0
			if key ~= G.key then
				G.key = key
				G.light.Brightness = if key > 0 then 1.25 * sf else 0.1 * sf
				G.light.Color = if blueOn then C.blue else C.red
			end
			if not G.on then
				G.on = true
				G.light.Enabled = true
			end
		elseif G.on then
			G.on, G.key = false, nil
			G.light.Enabled = false
		end
	end

	-- DUST, GLASS, COINS (never behind the black)
	local fx = st.fx
	if crossed(M.contact) then
		fx.roof:Emit(FX.RoofBurst)
		fx.sparks:Emit(FX.SparkBurst // 2)
	end
	if crossed(M.floor) then
		fx.door:Emit(FX.DoorBurst)
		fx.ground:Emit(FX.GroundBurst)
		fx.glass:Emit(FX.GlassBurst)
		fx.coins:Emit(FX.CoinBurst)
		fx.sparks:Emit(FX.SparkBurst)
		for _, e in fx.windows do
			e:Emit(FX.WindowBurst)
		end
		local B = MONEY.Glow.Burst[1]
		BagGlow.burst(st.burst, (at * CF(B[1])).Position, B[2])
	end
	if crossed(M.after) then
		fx.roof:Emit(FX.AfterBurst)
		fx.glass:Emit(FX.GlassBurst // 4)
	end
	if crossed(M.burst) then
		fx.door:Emit(FX.OutBurst)
		fx.ground:Emit(FX.OutBurst)
		fx.coins:Emit(FX.CoinBurst // 2)
		local B = MONEY.Glow.Burst[2]
		BagGlow.burst(st.burst, (at * CF(B[1])).Position, B[2])
	end
	local coinRate = if not quiet and since > 0 and since < FX.CoinFor then FX.CoinRate else 0
	if fx.coins.Rate ~= coinRate then
		fx.coins.Rate = coinRate
	end
	local haze, column = 0, 0
	if not quiet and since > 0 then
		haze = FX.Haze[shot.id] or 0
		column = FX.Column
	end
	if fx.haze.Rate ~= haze then
		fx.haze.Rate = haze
	end
	if fx.column.Rate ~= column then
		fx.column.Rate = column
	end

	-- more jolts of the lens (the Director's own is the first hit's): each with its own strength and how fast it dies away
	if fxs and fxs.quakes then
		local cam = workspace.CurrentCamera
		for _, j in fxs.quakes do
			if u >= j.at then
				local s = u - j.at
				local k = math.exp(-j.decay * s) * j.k
				if k > 0.004 then
					cam.CFrame *= CFrame.Angles(0.05 * k * math.sin(s * 37), 0.03 * k * math.sin(s * 29), 0.03 * k * math.sin(s * 23))
				end
			end
		end
	end
end

function P.restore(d: any, _film: any)
	local st = d.drop
	if not st then
		return
	end
	d.drop = nil
	for _, row in st.hidden or {} do
		local p = row[1]
		if p.Parent then
			p.LocalTransparencyModifier = row[2]
			p.CastShadow = row[3]
		end
	end
end

-- The numbers and functions the check tools read (backups\2026-11-14-film2-cut3\tools)
P.BANK, P.JAM, P.MONEY, P.FX, P.DASH, P.FRIEND, P.NIGHT, P.HERO = BANK, JAM, MONEY, FX, DASH, FRIEND, NIGHT, HERO
P.tossAt, P.noteAt, P.trailAt, P.itemAt, P.signAt = tossAt, noteAt, trailAt, itemAt, signAt

return P
