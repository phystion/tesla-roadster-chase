-- build_stores.lua  (STORES 2, 2026-11-23, contract S1: the stores as real shops)
-- A CHANGED COPY of backups/2026-11-20-garage-bank/build_stores.lua (v9 / v10: the laser stores), staged in
-- [update 2 tree/map-expansion/fixes/stage_stores2/build/. The original is not touched and still builds the laser stores.
--
-- User (2026-11-23, after playing the Downtown store): "as for the store itself, make them like actual stores, no need
-- for lazers, and then the ceilings are too low anyways for them making it so hard. Make it so that players caln pick
-- things off shelves up to x amount of items, theres a security guard walking around with a light in hand"; shown the
-- plan: "remember to make it use roblox assets in studio or toolbox when you can", "since you tend to lean towards making
-- everything in scratch".
--
-- WHAT IT BUILDS, in the main place's edit mode: ONE store of store_floors.lua's `stores` (this folder's, GENERATED from
-- the floors the sim proved: tools/s1_data/s1_emit.py; the game's Shared/StoreShops is written by the same run) as
-- Workspace.Map.Stores.<id>.Store, in place of the laser store of the same id:
--   * THE SHELL (plain parts of this file: the contract allows them for the shell only): the apron, the floor, two side
--     walls, the back wall, the roof, the front wall round the windows and the door, the sign band, the sign, the awning.
--     The room is the floor's (41 x 34 .. 56 x 41 inside; it was 26 x 21.5), the ceiling 16.5 clear (it was 10).
--   * THE FRONT is the city's own kit, as before: 15-wide pieces of the style's family, 15 tall with their top band.
--     A WINDOW PIECE ("W") IS MADE SEE-THROUGH (the contract's MEASURED 3): its solid `_wall` mesh and its opaque
--     `_glass` mesh are taken out of the clone (the glass's box is measured first), and this file lays its own wall
--     pieces round that opening (piers, a sill if the glass does not reach the floor, a head) and ONE see-through pane
--     in it that stops a body (PANE below). The door piece ("D") and the 7.5 pieces ("P") stay whole, with a wall behind.
--   * INSIDE, EVERY PIECE OF FURNITURE IS A CLONE of a vetted model in ServerStorage (the user's rule above), placed
--     through THE ONE TABLE `PROPS` below (name -> where it is, its scale, a yaw correction and a lift): clone,
--     ScaleTo(scale), pivot by its box onto the floor's spot, turned to the way the floor says its front looks. NO part
--     of a clone collides, is touched, is queried or casts a shadow. What stops a body is ONE INVISIBLE BOX per block of
--     the floor's data (the same blocks the guard's sight and the server's take rule use: Shared/StoreShops).
--     + ONE THIN SEEN SLAB ("Spine") in every TALL block, at its back (or between two rows standing back to back): the
--     game's on-foot camera only stops at parts that are seen and collide, so without it the camera would sit behind a
--     shelf with the player hidden. (This file's addition: SPINE.on = false leaves them out.)
--     The few pieces of the SHELL that stand on the floor (the pawn shop's partition with its archway, the chip
--     exchange's cage) are plain parts.
--   * the ceiling lamps: down cones that cannot reach outside (the bank builder's `downLamp`; the cone's foot is proven
--     inside the nearest outer wall at every build). Downtown has 3 (no extra light there: it is over the caps today).
--   * Store.Heist.Origin (Persistent): the frame, where it was (the row's `at` and `front`): the place row's mark, quest
--     and attribute do not move.
--   NOT built here (each client draws them near a shop): the N things on the shelves, their prompts, the guard, his
--   torch and its light, the bag, the alarm.
--
-- THE HELPERS are the bank builder's own, got by running backups/2026-11-20-garage-bank/build_garage_bank.lua in its
-- mode "lib" (it builds nothing), exactly as the original does.
--
-- WHICH STORE, WHICH MODE (both read once and cleared; nothing is done without a mode):
--   _G.GS_STORE = "<id of a store_floors.lua row>"   (downtown1, jackpot1, jackpot2, coral1, neon1, neon2, summit1,
--                                                     summit2, cloud1)
--   _G.GS_MODE  = "dry"      builds nothing: the frame, what stands there now, every prop of PROPS found or not, what
--                            the site look finds (an apply would refuse on any problem).
--                 "preview"  the whole store at its frame in a Folder parented NOWHERE, returned (attributes StoreId,
--                            Style, Floor, Shop, N, Numbers, Notes). Nothing in the place is touched. Whoever asks
--                            for it destroys it.
--                 "apply"    first the whole store parented nowhere and proven (a failed build changes nothing), then,
--                            between two waypoints: the store that stands there now is KEPT, not destroyed (moved to
--                            ServerStorage.MXRemoved.Stores2.<id>; a Stores 2 build that stands there is replaced), the
--                            lot's fill building and any kerb tree whose box reaches into the new footprint are moved to
--                            ServerStorage.MXRemoved.BankLots (as the banks' are), and the new store goes in. REFUSES,
--                            with nothing changed, if anything else solid or any building stands in its footprint, the
--                            ground is not the row's, its frame is not on a sidewalk's inner edge, a prop is missing,
--                            a lamp's cone would reach outside, or the budget is broken.
--                 "undo"     PUTS BACK WHAT "apply" TOOK: removes the Stores 2 build, brings the kerb trees back, and
--                            the store that stood there before (from MXRemoved.Stores2) back to Map.Stores.<id>. If no
--                            store was kept (a lot built on for the first time): the lot's fill building comes back,
--                            as the original's undo does. Between two waypoints.
--   WITHOUT A STORE:
--                 "assets"       copies the client's prop templates (store_floors.lua `clientProps`: the guard's torch
--                                and the two props some things on the shelves are clones of) from ServerStorage to
--                                ReplicatedStorage.RoadsterAssets.StoreProps (a client cannot read ServerStorage), each
--                                stripped of scripts, lights, sounds and click detectors, anchored, touching nothing.
--                 "assets-undo"  removes that folder.
-- Run (edit mode, under build\PORT_LOCK.txt; the relay serves the project root):
--   _G.GS_STORE = "downtown1"; _G.GS_MODE = "dry"; return loadstring(game:GetService("HttpService"):GetAsync(
--     "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_stores2/build/build_stores.lua", true), "=build_stores2")()
-- THE ORDER FOR THE NINE: "assets" once; then per store "dry", read it, "apply": downtown1 FIRST (look at it, correct
-- PROPS' yaw / lift / scale below and apply it again: an apply over a Stores 2 build replaces it), then jackpot1,
-- jackpot2, coral1, neon1, neon2, summit1, summit2, cloud1. reports/S1.md has the whole order with the script push.
--
-- HALO ROBBERY 2026-11-25 (contract S4b; the user saw reports/S4_plan.png: "Yes, build it"): A COPY of
-- fixes/stage_stores2/build/build_stores.lua, staged in [update 2 tree/map-expansion/fixes/stage_halo_robbery/build/ (the
-- standing file is not touched). TWO MORE SHOPS of this folder's store_floors.lua (written by the stage's gen/s4_emit.py:
-- the nine's rows byte for byte as stage_stores3's), halo1 ROBOT WORKS (floor `robots`, style `robots`) and halo2 BALLOON
-- OUTFITTER (floor `balloons`, style `balloons`). The nine are built exactly as before: their rows, floors, styles and
-- props are the standing ones, and BUILT_BY is the standing file's on purpose (an apply / undo of one of the nine by this
-- copy treats a standing Stores 2 build as its own, as the standing file does). What is new, read only for a row that
-- carries it (the two Halo rows):
--   * THE LIB is the stage's build_garage_bank.lua (its "lib" mode: the standing helpers, unchanged, + haloLotThings,
--     moveHaloThings, restoreHaloThings, trueTouch).
--   * PROPS: ToolCabinet (ROBOT WORKS' bench), BalloonBasket (the `Base` union of HotAirBalloon, laid at the box its row's
--     `resize` gives, each axis set: the stand-in's box exactly), and the client templates ToyRobot and HotAirBalloon
--     (mode "assets", with the three before).
--   * `clientLamps` (store_floors.lua's row): the floor's lamps are NOT laid (no Light: the phone light cap round Halo City;
--     each client makes them: Shared/StoreShops `lamps`, Controllers/StoreShelfController); their cones are still proven
--     inside the walls. The folder carries ClientLamps = true.
--   * `haloLot` (the row): what stands on the Double Helix's lot (Map.MXLand.DistrictH .Pavings "Lot", .Benches, .Trees,
--     found by box at run time) is left out of the site look, MOVED by "apply" to ServerStorage.MXRemoved.HaloRobbery.<id>
--     (printed) and put back by "undo"; a part whose box reaches into the footprint but whose true shape does not (the
--     district's slanted sidewalk wedges) is a note, not a problem.
--   Run:  _G.GS_STORE = "halo1"; _G.GS_MODE = "dry"; return loadstring(game:GetService("HttpService"):GetAsync(
--     "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/build_stores.lua", true), "=build_stores(halo)")()
--   ORDER: "assets" once (it copies the five templates again), then halo1 and halo2 each "dry", "apply"; then
--   tools/s1_brighten.lua "apply" (it lightens every built shop's walls; it finds no lamp in the two to turn up).

local CHS = game:GetService("ChangeHistoryService")
local Http = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local STORE, MODE = _G.GS_STORE, _G.GS_MODE
_G.GS_STORE, _G.GS_MODE = nil, nil -- (one run only: nothing left over can send a later run somewhere else)
local USAGE = "build_stores (stores 2): set _G.GS_MODE = \"dry\" | \"preview\" | \"apply\" | \"undo\" with _G.GS_STORE = \"<id>\", or \"assets\" | \"assets-undo\", before running: nothing done"
local PER_STORE = { dry = true, preview = true, apply = true, undo = true }
if not (PER_STORE[MODE] and type(STORE) == "string") and MODE ~= "assets" and MODE ~= "assets-undo" then
	return USAGE .. string.format(" (GS_STORE %s, GS_MODE %s)", tostring(STORE), tostring(MODE))
end

---------------------------------------------------------------------------------------------
-- THE ONE TABLE OF PROPS (the contract's CHANGE: every placement goes through it). name -> where the model is under
-- ServerStorage, the scale it is cloned at, `yaw` (degrees about up, added to the way the floor turns it) and `lift`
-- (studs its foot is raised). THE CONVENTION the floors were laid out by: a prop's WIDTH runs along its own X, its FRONT
-- is its own -Z (seen of `Shelf`: its goods face -Z). WHICH WAY EACH MODEL REALLY FACES WAS NOT MEASURED: after the
-- first still, a prop whose front looks the wrong way gets yaw = 180 here and the store is applied again. A prop
-- whose width turns out to run along its Z needs yaw = 90 AND its row re-fitted (s1_floors.PROPS "swap", then
-- s1_fit.py / s1_sim.py / s1_emit.py: its footprint turns with it). `scale` must stay the one the floors were fitted
-- for (store_floors.lua `props`): a different one is reported at every build.
---------------------------------------------------------------------------------------------
local PROPS = {
	Shelf = { path = { "ToolboxProps", "StoreIntake", "Shelf" }, scale = 1.3, yaw = 0, lift = 0 }, -- a shelf unit with goods (1 part): THE WORKHORSE
	Desk02 = { path = { "ToolboxProps", "StoreIntake", "Desk02" }, scale = 0.6, yaw = 0, lift = 0 }, -- the shop counter with its till (1 part)
	DisplayCase = { path = { "ToolboxProps", "StoreIntake", "DisplayCase" }, scale = 1, yaw = 0, lift = 0 }, -- a low case under glass (10 parts)
	ChipsShelf = { path = { "ToolboxProps", "StoreIntake", "ChipsShelf" }, scale = 0.03, yaw = 0, lift = 0 }, -- a low rack (1 part; stored huge)
	SlotMachineA = { path = { "ToolboxProps", "StoreIntake", "SlotMachineA" }, scale = 1.16, yaw = 0, lift = 0 }, -- (21 parts; its Light is taken out)
	SkiRackA = { path = { "ToolboxProps", "StoreIntake", "SkiRackA" }, scale = 1, yaw = 0, lift = 0 }, -- (22 parts)
	CurvedTV = { path = { "ToolboxProps", "StoreIntake", "CurvedTV" }, scale = 0.75, yaw = 0, lift = 0 }, -- (6 parts)
	CafeCounter = { path = { "ToolboxProps", "CafeCounter" }, scale = 1.1, yaw = 0, lift = 0 }, -- a long low counter (4 parts)
	FishCrates = { path = { "ToolboxProps", "FishCrates" }, scale = 1.6, yaw = 0, lift = 0 }, -- a stack of fish crates (1 part)
	Fridge = { path = { "MXKitIntake", "MXExport_House", "Fridge" }, scale = 1.25, yaw = 0, lift = 0 }, -- a cooler (5 parts)
	-- the client's templates (mode "assets" copies them to ReplicatedStorage.RoadsterAssets.StoreProps at scale 1)
	Flashlight2 = { path = { "ToolboxProps", "StoreIntake", "Flashlight2" }, scale = 1, yaw = 0, lift = 0 }, -- the guard's torch (its Light is taken out)
	SupermarketShelfA = { path = { "ToolboxProps", "StoreIntake", "SupermarketShelfA" }, scale = 1, yaw = 0, lift = 0 }, -- "goods" on the Mini Mart's shelves
	RegisterMesh = { path = { "ToolboxProps", "StoreIntake", "RegisterMesh" }, scale = 1, yaw = 0, lift = 0 }, -- a till to take (pawn shop, chip exchange)
	-- HALO ROBBERY 2026-11-25: the props that passed the coordinator's scan of the loaded models (contracts/S4b_halo_build.md:
	-- zero scripts, anchored, attribute AssetId; fronts -Z by the ray scan, reports/S4_prop_scan.png)
	ToolCabinet = { path = { "ToolboxProps", "StoreIntake", "ToolCabinet" }, scale = 0.33, yaw = 0, lift = 0 }, -- ROBOT WORKS' bench: 4.86 x 5.46 x 2.78 (1 part; its pegboard is its back)
	-- the balloon's own basket (one union): `resize` = its box as laid, world X x Y x Z as the model is stored (each axis set,
	-- not a uniform scale: a union may be resized so); its stored 9 x 4 x 9 becomes the stand-in's block, 7.5 x 3.72 x 3.84
	BalloonBasket = { path = { "ToolboxProps", "StoreIntake", "HotAirBalloon", "Base" }, scale = 1, yaw = 0, lift = 0, resize = { 7.5, 3.72, 3.84 } },
	ToyRobot = { path = { "ToolboxProps", "StoreIntake", "ToyRobot" }, scale = 1, yaw = 0, lift = 0 }, -- (client) ROBOT WORKS' robots (1 mesh, 7,956 triangles: 4 shown at most)
	HotAirBalloon = { path = { "ToolboxProps", "StoreIntake", "HotAirBalloon" }, scale = 1, yaw = 0, lift = 0 }, -- (client) BALLOON OUTFITTER's balloons (3 parts)
}
-- THE PANE in a window piece's opening. The contract's MEASURED 3 says "one Glass part"; it is SmoothPlastic here
-- because the game's own v9 rule holds (the old cage's pane): at high graphics Material Glass HIDES see-through things
-- behind it, and behind this pane are the guard's lit patch (Beams) and the "!" over his head, which a player should
-- see from the street. One line to change if the planning session wants real Glass: material = Enum.Material.Glass.
local PANE = { material = Enum.Material.SmoothPlastic, transparency = 0.55, thick = 0.2 }
-- THE SPINE of a tall block (the header): a seen, colliding slab so the on-foot camera stops at shelves
local SPINE = { on = true, thick = 0.3, tall = 6.5 }

---------------------------------------------------------------------------------------------
-- the bank builder's helpers ("lib"), and this folder's floors
---------------------------------------------------------------------------------------------
local RELAY = "http://127.0.0.1:58761/"
-- HALO ROBBERY 2026-11-25: the stage's bank builder (its lib = the standing one's helpers + the Halo lot's) and the stage's
-- floors (the nine's rows as stage_stores3's, byte for byte, + the two Halo shops)
local LIB_PATH = "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/build_garage_bank.lua"
local HERE = "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/"
local BUILT_BY = "[update 2 tree/map-expansion/fixes/stage_stores2/build/build_stores.lua"
local libSrc = Http:GetAsync(RELAY .. LIB_PATH .. "?t=" .. os.clock(), true)
if not libSrc:find('if MODE == "lib" then', 1, true) then
	return "build_stores: " .. LIB_PATH .. " (as the relay serves it) has no \"lib\" mode: not run (an older copy would rebuild the Downtown bank): nothing done"
end
local keepMode, keepBank, keepGarage = _G.GB_MODE, _G.GB_BANK, _G.GB_GARAGE
_G.GB_MODE = "lib"
local okLib, L = pcall(function()
	return assert(loadstring(libSrc, "=build_garage_bank(lib)"))()
end)
_G.GB_MODE, _G.GB_BANK, _G.GB_GARAGE = keepMode, keepBank, keepGarage
if not okLib or type(L) ~= "table" or L.lib ~= "build_garage_bank" then
	return "build_stores: the bank builder's \"lib\" mode did not hand its helpers over (" .. tostring(L):sub(1, 200) .. "): nothing done"
end
local okFl, FL = pcall(function()
	return assert(loadstring(Http:GetAsync(RELAY .. HERE .. "store_floors.lua?t=" .. os.clock(), true), "=store_floors(stores 2)"))()
end)
if not okFl or type(FL) ~= "table" or type(FL.floors) ~= "table" then
	return "build_stores: this folder's store_floors.lua did not load (" .. tostring(FL):sub(1, 200) .. "): nothing done"
end
local Map = L.Map
local RGB, V3, CF = Color3.fromRGB, Vector3.new, CFrame.new
local MAT = Enum.Material
local SH = FL.shell

local S = {}
S.floor = 1.1 -- world y of the floor's top at the datum (the sidewalk's 0.80 + one 0.3 step), as before

---------------------------------------------------------------------------------------------
-- THE STYLES: word for word the original's (backups/2026-11-20-garage-bank/build_stores.lua S.styles: colour, the sign's
-- words and font, the kit's family; the v9 and v10 agents'). Tones this file uses: apron, wall, floor, roof, shelf (the
-- spines, the cage), glass (the panes), signBoard, awning; `brick` = the kit's wall panels and this file's front wall.
---------------------------------------------------------------------------------------------
S.styles = {
	minimart = {
		sign = { text = "MINI MART", font = "FredokaOne", letters = RGB(214, 48, 44) },
		family = "C",
		brick = RGB(226, 216, 196),
		item = "cashbag", course = "minimart",
		tones = {
			apron = { RGB(150, 152, 154), MAT.Concrete },
			wall = { RGB(44, 74, 62), MAT.Concrete },
			floor = { RGB(62, 66, 68), MAT.Concrete },
			roof = { RGB(70, 74, 78), MAT.Concrete },
			shelf = { RGB(58, 62, 70), MAT.Metal },
			board = { RGB(196, 198, 200), MAT.Metal },
			counter = { RGB(46, 120, 78), MAT.SmoothPlastic },
			top = { RGB(222, 222, 216), MAT.SmoothPlastic },
			glass = { RGB(170, 210, 220), MAT.SmoothPlastic },
			steel = { RGB(120, 126, 134), MAT.Metal },
			dark = { RGB(40, 44, 50), MAT.Metal },
			brass = { RGB(214, 170, 78), MAT.Metal },
			signBoard = { RGB(244, 244, 238), MAT.SmoothPlastic },
			awning = { RGB(38, 150, 84), MAT.Fabric },
			goodsA = { RGB(214, 70, 60), MAT.SmoothPlastic },
			goodsB = { RGB(240, 196, 70), MAT.SmoothPlastic },
		},
	},
	pawn = {
		sign = { text = "PAWN SHOP", font = "SpecialElite", letters = RGB(236, 190, 80) },
		family = "B",
		brick = RGB(96, 66, 50),
		item = "goldbar", course = "pawn",
		tones = {
			apron = { RGB(132, 128, 122), MAT.Concrete },
			wall = { RGB(72, 54, 44), MAT.Concrete },
			floor = { RGB(64, 60, 58), MAT.Concrete },
			roof = { RGB(60, 58, 58), MAT.Concrete },
			shelf = { RGB(66, 56, 48), MAT.Wood },
			board = { RGB(150, 112, 74), MAT.Wood },
			counter = { RGB(104, 72, 48), MAT.Wood },
			top = { RGB(40, 38, 38), MAT.SmoothPlastic },
			glass = { RGB(190, 200, 190), MAT.SmoothPlastic },
			steel = { RGB(96, 100, 104), MAT.Metal },
			dark = { RGB(36, 36, 40), MAT.Metal },
			brass = { RGB(214, 170, 78), MAT.Metal },
			signBoard = { RGB(22, 20, 20), MAT.SmoothPlastic },
			awning = { RGB(196, 150, 46), MAT.Fabric },
			goodsA = { RGB(130, 136, 146), MAT.SmoothPlastic },
			goodsB = { RGB(176, 96, 60), MAT.SmoothPlastic },
		},
	},
	jeweler = {
		sign = { text = "JEWELER", font = "Fondamento", letters = RGB(236, 238, 244) },
		family = "B",
		brick = RGB(204, 204, 208),
		item = "ringbox", course = "jeweler",
		tones = {
			apron = { RGB(168, 168, 172), MAT.Marble },
			wall = { RGB(34, 40, 72), MAT.Concrete },
			floor = { RGB(52, 54, 66), MAT.Marble },
			roof = { RGB(56, 58, 68), MAT.Concrete },
			shelf = { RGB(40, 44, 70), MAT.SmoothPlastic },
			board = { RGB(220, 222, 230), MAT.SmoothPlastic },
			counter = { RGB(30, 36, 74), MAT.SmoothPlastic },
			top = { RGB(236, 236, 240), MAT.Marble },
			glass = { RGB(200, 220, 240), MAT.SmoothPlastic },
			steel = { RGB(150, 154, 164), MAT.Metal },
			dark = { RGB(34, 36, 48), MAT.Metal },
			brass = { RGB(206, 208, 216), MAT.Metal },
			signBoard = { RGB(24, 30, 66), MAT.SmoothPlastic },
			awning = { RGB(28, 40, 96), MAT.Fabric },
			goodsA = { RGB(120, 60, 110), MAT.SmoothPlastic },
			goodsB = { RGB(214, 216, 224), MAT.SmoothPlastic },
		},
	},
}
-- v10 (2026-11-22, contract Y): THE STYLES OF THE NEW KINDS OF SHOP (pawn and jeweler above are the two v9 kept as data;
-- they are built now, on their own floors). The same keys and the same rule (the four tones a beam is seen against
-- dark). WHOSE: every colour and font is the v10 agent's, each after its city's look (57_fill.lua's styles: the strip's
-- dark blocks and neon, the beach's pastels, the harbour's cold dark walls, the summit's stone and timber, the sky
-- city's pale stone and gold-ochre).
--   chips        CHIP EXCHANGE (Jackpot City): burgundy and gold, a casino's felt green on the counter, Bangers letters
--   surf         SURF SHOP (Coral Key): pastel coral brick, a coral awning, teal walls, plank floor, LuckiestGuy letters
--   fish         FISH MARKET (Neon Harbor): steel-blue brick, a harbour-blue awning, steel counters, Kalam letters
--   electronics  ELECTRONICS (Neon Harbor): near-black walls, cyan and magenta screens, Michroma letters
--   ski          SKI RENTAL (Summit City): timber brick and walls, a red awning, plank floor, Nunito letters
--   aviator      AVIATOR SUPPLY (Cloud Nine): pale stone brick, a khaki awning, olive walls, Antique letters
S.styles.chips = {
	sign = { text = "CHIP EXCHANGE", font = "Bangers", letters = RGB(255, 206, 92) },
	family = "C", brick = RGB(60, 40, 46), item = "lucky7", course = "chips",
	tones = {
		apron = { RGB(120, 110, 96), MAT.Marble }, wall = { RGB(40, 20, 30), MAT.Concrete }, floor = { RGB(48, 30, 36), MAT.Concrete },
		roof = { RGB(40, 36, 40), MAT.Concrete }, shelf = { RGB(30, 28, 34), MAT.SmoothPlastic }, board = { RGB(200, 170, 90), MAT.Metal },
		counter = { RGB(120, 24, 36), MAT.SmoothPlastic }, top = { RGB(32, 90, 50), MAT.Fabric }, glass = { RGB(200, 210, 220), MAT.SmoothPlastic },
		steel = { RGB(150, 140, 120), MAT.Metal }, dark = { RGB(24, 24, 28), MAT.Metal }, brass = { RGB(236, 190, 80), MAT.Metal },
		signBoard = { RGB(20, 18, 22), MAT.SmoothPlastic }, awning = { RGB(150, 20, 34), MAT.Fabric },
		goodsA = { RGB(214, 40, 52), MAT.SmoothPlastic }, goodsB = { RGB(236, 190, 80), MAT.SmoothPlastic },
	},
}
S.styles.surf = {
	sign = { text = "SURF SHOP", font = "LuckiestGuy", letters = RGB(24, 120, 140) },
	family = "C", brick = RGB(240, 214, 196), item = "surfboard", course = "surf",
	tones = {
		apron = { RGB(226, 214, 190), MAT.Concrete }, wall = { RGB(24, 86, 96), MAT.Concrete }, floor = { RGB(98, 80, 60), MAT.Wood },
		roof = { RGB(60, 70, 74), MAT.Concrete }, shelf = { RGB(70, 54, 40), MAT.Wood }, board = { RGB(220, 200, 160), MAT.Wood },
		counter = { RGB(40, 130, 140), MAT.SmoothPlastic }, top = { RGB(240, 230, 210), MAT.SmoothPlastic }, glass = { RGB(180, 220, 230), MAT.SmoothPlastic },
		steel = { RGB(130, 136, 140), MAT.Metal }, dark = { RGB(40, 44, 50), MAT.Metal }, brass = { RGB(236, 190, 80), MAT.Metal },
		signBoard = { RGB(250, 246, 236), MAT.SmoothPlastic }, awning = { RGB(240, 120, 90), MAT.Fabric },
		goodsA = { RGB(250, 160, 60), MAT.SmoothPlastic }, goodsB = { RGB(60, 180, 200), MAT.SmoothPlastic },
	},
}
S.styles.fish = {
	sign = { text = "FISH MARKET", font = "Kalam", letters = RGB(220, 240, 255) },
	family = "B", brick = RGB(70, 76, 90), item = "fish", course = "fish",
	tones = {
		apron = { RGB(130, 134, 138), MAT.Concrete }, wall = { RGB(30, 48, 64), MAT.Concrete }, floor = { RGB(60, 66, 70), MAT.Concrete },
		roof = { RGB(56, 60, 66), MAT.Concrete }, shelf = { RGB(50, 56, 64), MAT.Metal }, board = { RGB(180, 186, 190), MAT.Metal },
		counter = { RGB(150, 156, 160), MAT.DiamondPlate }, top = { RGB(220, 230, 236), MAT.SmoothPlastic }, glass = { RGB(190, 220, 235), MAT.SmoothPlastic },
		steel = { RGB(140, 146, 150), MAT.Metal }, dark = { RGB(30, 34, 40), MAT.Metal }, brass = { RGB(200, 160, 80), MAT.Metal },
		signBoard = { RGB(20, 40, 60), MAT.SmoothPlastic }, awning = { RGB(40, 90, 140), MAT.Fabric },
		goodsA = { RGB(200, 120, 90), MAT.SmoothPlastic }, goodsB = { RGB(150, 170, 180), MAT.SmoothPlastic },
	},
}
S.styles.electronics = {
	sign = { text = "ELECTRONICS", font = "Michroma", letters = RGB(90, 230, 255) },
	family = "C", brick = RGB(46, 50, 62), item = "phone", course = "electronics",
	tones = {
		apron = { RGB(110, 114, 120), MAT.Concrete }, wall = { RGB(26, 28, 36), MAT.Concrete }, floor = { RGB(40, 42, 48), MAT.Concrete },
		roof = { RGB(44, 46, 52), MAT.Concrete }, shelf = { RGB(36, 38, 46), MAT.SmoothPlastic }, board = { RGB(120, 124, 130), MAT.Metal },
		counter = { RGB(30, 32, 40), MAT.SmoothPlastic }, top = { RGB(60, 64, 72), MAT.SmoothPlastic }, glass = { RGB(150, 200, 230), MAT.SmoothPlastic },
		steel = { RGB(110, 116, 124), MAT.Metal }, dark = { RGB(12, 14, 18), MAT.SmoothPlastic }, brass = { RGB(90, 230, 255), MAT.Metal },
		signBoard = { RGB(14, 16, 22), MAT.SmoothPlastic }, awning = { RGB(30, 120, 200), MAT.Fabric },
		goodsA = { RGB(60, 160, 255), MAT.SmoothPlastic }, goodsB = { RGB(240, 80, 200), MAT.SmoothPlastic },
	},
}
S.styles.ski = {
	sign = { text = "SKI RENTAL", font = "Nunito", letters = RGB(246, 240, 226) },
	family = "B", brick = RGB(108, 76, 54), item = "skis", course = "ski",
	tones = {
		apron = { RGB(200, 204, 210), MAT.Concrete }, wall = { RGB(82, 58, 40), MAT.Concrete }, floor = { RGB(64, 52, 42), MAT.Wood },
		roof = { RGB(60, 62, 66), MAT.Concrete }, shelf = { RGB(90, 66, 46), MAT.Wood }, board = { RGB(210, 190, 160), MAT.Wood },
		counter = { RGB(110, 40, 36), MAT.Wood }, top = { RGB(220, 220, 214), MAT.SmoothPlastic }, glass = { RGB(200, 220, 236), MAT.SmoothPlastic },
		steel = { RGB(150, 154, 160), MAT.Metal }, dark = { RGB(36, 38, 42), MAT.Metal }, brass = { RGB(196, 128, 72), MAT.Metal },
		signBoard = { RGB(60, 38, 26), MAT.SmoothPlastic }, awning = { RGB(176, 40, 40), MAT.Fabric },
		goodsA = { RGB(220, 60, 50), MAT.SmoothPlastic }, goodsB = { RGB(60, 120, 200), MAT.SmoothPlastic },
	},
}
S.styles.aviator = {
	sign = { text = "AVIATOR SUPPLY", font = "Antique", letters = RGB(120, 80, 40) },
	family = "C", brick = RGB(226, 220, 206), item = "compass", course = "aviator",
	tones = {
		apron = { RGB(210, 206, 196), MAT.Marble }, wall = { RGB(44, 56, 50), MAT.Concrete }, floor = { RGB(70, 64, 56), MAT.Wood },
		roof = { RGB(64, 66, 70), MAT.Concrete }, shelf = { RGB(58, 64, 58), MAT.Metal }, board = { RGB(196, 186, 160), MAT.Wood },
		counter = { RGB(96, 72, 48), MAT.Wood }, top = { RGB(60, 44, 32), MAT.SmoothPlastic }, glass = { RGB(200, 220, 230), MAT.SmoothPlastic },
		steel = { RGB(150, 150, 140), MAT.Metal }, dark = { RGB(36, 38, 40), MAT.Metal }, brass = { RGB(214, 170, 78), MAT.Metal },
		signBoard = { RGB(236, 230, 214), MAT.SmoothPlastic }, awning = { RGB(190, 160, 80), MAT.Fabric },
		goodsA = { RGB(120, 90, 50), MAT.SmoothPlastic }, goodsB = { RGB(90, 120, 150), MAT.SmoothPlastic },
	},
}
-- HALO ROBBERY 2026-11-25: THE STYLES OF HALO CITY'S TWO SHOPS (the same keys, the same rule: the inside's tones dark enough
-- that the guard's light and the things read; tools/s1_brighten.lua lightens the walls and floor after an apply, as every
-- shop's). After the Double Helix's look (dark frames, glass, cyan and magenta). WHOSE: the S4b builder's.
--   robots    ROBOT WORKS: slate brick and walls, steel shelves, a cyan awning and cyan letters (Jura) on a near-black board
--   balloons  BALLOON OUTFITTER: cream brick, a red-orange awning (a balloon's canvas), green-grey walls, plank floor,
--             gold letters (DenkOne) on a deep-blue board (the sky)
S.styles.robots = {
	sign = { text = "ROBOT WORKS", font = "Jura", letters = RGB(110, 230, 255) },
	family = "C", brick = RGB(58, 64, 78), item = "phone", course = "electronics",
	tones = {
		apron = { RGB(130, 134, 140), MAT.Concrete }, wall = { RGB(40, 46, 58), MAT.Concrete }, floor = { RGB(70, 74, 82), MAT.Concrete },
		roof = { RGB(52, 56, 64), MAT.Concrete }, shelf = { RGB(46, 52, 62), MAT.Metal }, board = { RGB(170, 180, 192), MAT.Metal },
		counter = { RGB(34, 40, 52), MAT.SmoothPlastic }, top = { RGB(210, 214, 220), MAT.SmoothPlastic }, glass = { RGB(160, 210, 230), MAT.SmoothPlastic },
		steel = { RGB(130, 140, 150), MAT.Metal }, dark = { RGB(22, 26, 32), MAT.Metal }, brass = { RGB(70, 200, 230), MAT.Metal },
		signBoard = { RGB(16, 20, 28), MAT.SmoothPlastic }, awning = { RGB(40, 150, 190), MAT.Fabric },
		goodsA = { RGB(70, 200, 230), MAT.SmoothPlastic }, goodsB = { RGB(224, 68, 210), MAT.SmoothPlastic },
	},
}
S.styles.balloons = {
	sign = { text = "BALLOON OUTFITTER", font = "DenkOne", letters = RGB(255, 214, 120) },
	family = "B", brick = RGB(226, 214, 196), item = "compass", course = "aviator",
	tones = {
		apron = { RGB(200, 196, 186), MAT.Concrete }, wall = { RGB(60, 90, 80), MAT.Concrete }, floor = { RGB(120, 96, 70), MAT.Wood },
		roof = { RGB(70, 72, 76), MAT.Concrete }, shelf = { RGB(110, 84, 60), MAT.Wood }, board = { RGB(220, 200, 160), MAT.Wood },
		counter = { RGB(150, 60, 50), MAT.Wood }, top = { RGB(236, 226, 206), MAT.SmoothPlastic }, glass = { RGB(200, 226, 236), MAT.SmoothPlastic },
		steel = { RGB(150, 150, 144), MAT.Metal }, dark = { RGB(40, 40, 44), MAT.Metal }, brass = { RGB(236, 190, 80), MAT.Metal },
		signBoard = { RGB(36, 60, 90), MAT.SmoothPlastic }, awning = { RGB(224, 84, 60), MAT.Fabric },
		goodsA = { RGB(224, 84, 60), MAT.SmoothPlastic }, goodsB = { RGB(70, 200, 230), MAT.SmoothPlastic },
	},
}

local function find(root, path)
	local at = root
	for _, name in path do
		at = at and at:FindFirstChild(name)
	end
	return at
end
local function fontOf(name)
	local ok, f = pcall(function()
		return Enum.Font[name]
	end)
	return if ok and f then f else Enum.Font.GothamBold
end
local CANON = CF(0, S.floor, 0) -- the frame the numbers are written in: x = u, z = -d, the front faces +Z
-- the extents of everything under `inst` (or of `inst` itself) in the canonical frame: u0, u1, y0, y1 (world), d0, d1
local function extents(inst)
	local u0, u1, y0, y1, d0, d1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	local list = inst:GetDescendants()
	table.insert(list, inst)
	for _, p in list do
		if p:IsA("BasePart") then
			local c, s = p.CFrame, p.Size / 2
			local ex = math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z
			local ey = math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z
			local ez = math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
			u0, u1 = math.min(u0, c.X - ex), math.max(u1, c.X + ex)
			y0, y1 = math.min(y0, c.Y - ey), math.max(y1, c.Y + ey)
			d0, d1 = math.min(d0, -c.Z - ez), math.max(d1, -c.Z + ez)
		end
	end
	return u0, u1, y0, y1, d0, d1
end
-- a clone of a stored model made harmless: no script, light, sound, click detector, prompt or camera in it; every part
-- anchored, colliding with / touching / queried by nothing, casting no shadow. A bare part is wrapped in a Model.
-- Returns the Model and how many parts it has.
local function harmless(src)
	local c = src:Clone()
	local model = c
	if c:IsA("BasePart") then
		model = Instance.new("Model")
		model.Name = c.Name
		c.Parent = model
	end
	assert(model:IsA("Model"), src:GetFullName() .. " is neither a Model nor a part")
	local parts = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			parts += 1
		elseif d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("Sound") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("Constraint") then
			d:Destroy()
		end
	end
	assert(parts > 0, src:GetFullName() .. " has no part")
	return model, parts
end
local FACE = { N = V3(0, 0, -1), S = V3(0, 0, 1), E = V3(1, 0, 0), W = V3(-1, 0, 0) } -- (canonical: +d is -Z)
-- a model's box IN WORLD AXES, as it stands now: its middle (as a CFrame turned as the world is) and its size. (Not
-- Model:GetBoundingBox: that one turns with a PrimaryPart if the model has one; this is the same for every model. So a
-- prop's "own" X, Y, Z here are the world's, the way the model is kept in ServerStorage: the sizes the contract lists.)
local function worldBox(m)
	local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local c, s = d.CFrame, d.Size / 2
			local e = V3(
				math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z,
				math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z,
				math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
			)
			lo, hi = lo:Min(c.Position - e), hi:Max(c.Position + e)
		end
	end
	return CF((lo + hi) / 2), hi - lo
end

-- The store of `row` on its `floor`, in the canonical frame, as a Model `Store` under `root`. Returns its notes.
local function buildShop(root, row, floor)
	local ST = S.styles[row.style]
	local T = ST.tones
	local F = S.floor
	local FOOT = row.foot or -0.2
	local notes = {}
	local model = Instance.new("Model")
	model.Name = "Store"
	local function b(parent, name, u0, u1, y0, y1, d0, d1, tone, o)
		return L.box(parent, name, u0, u1, y0, y1, -d0, -d1, tone, o)
	end
	local SHADOW = { shadow = true }
	local LOOK = { collide = false, query = false }
	local U, D, outer = floor.U, floor.D, floor.outer
	local RT = F + SH.room.top
	local W0, W1 = SH.wall.d0, SH.wall.d1
	local KT = F + SH.kitTop
	local BRICK = { ST.brick, MAT.Brick }

	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	shell.Parent = model
	local kit = Instance.new("Folder")
	kit.Name = "Kit"
	kit.Parent = model
	local doors = Instance.new("Folder")
	doors.Name = "Doors"
	doors.Parent = model
	local front = Instance.new("Folder")
	front.Name = "Front"
	front.Parent = model

	-- THE FRONT: the kit's pieces left to right, each with this file's wall behind or round it
	local along = V3(1, 0, 0)
	local at = -outer
	local doorMid = nil
	local windows = 0
	for n, code in floor.front do
		if code == "W" then
			local okK, src = pcall(L.kitFind, ST.family, "Bot_15_Window", 15, SH.kitTall)
			if not okK then
				-- (the same piece by its name, wherever the kit keeps it)
				src = nil
				local want = "Bldg_" .. ST.family .. "_Bot_15_Window_a"
				for _, d in L.KIT:GetDescendants() do
					if d:IsA("Model") and d.Name == want then
						src = d
						break
					end
				end
				assert(src, "no 15-wide window piece of family " .. ST.family .. " in the kit (" .. want .. ")")
			end
			local m = L.kitPlace(kit, src, V3(at, F, -SH.face), along, ST.brick)
			local u0, u1, y0, y1, d0, d1 = extents(m)
			assert(u0 > at - 0.3 and u1 < at + 15.3 and y0 > F - 0.2 and y1 < F + SH.kitTall + 0.3 and d0 > SH.face - 0.8 and d1 < SH.face + 1.3,
				string.format("the window piece %s is not where the kit's pivot rule puts it: u %.2f .. %.2f (%.2f .. %.2f), y %.2f .. %.2f over the floor, d %.2f .. %.2f", m.Name, u0, u1, at, at + 15, y0 - F, y1 - F, d0, d1))
			local glass, gone = nil, {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					local low = d.Name:lower()
					if low:sub(-6) == "_glass" then
						glass = d
						gone[#gone + 1] = d
					elseif low:sub(-5) == "_wall" or low:sub(-12) == "_windowpanes" then
						gone[#gone + 1] = d
					end
				end
			end
			assert(glass, "the window piece " .. m.Name .. " has no part named ..._glass (the opening cannot be measured)")
			local gu0, gu1, gy0, gy1 = extents(glass)
			assert(gu1 - gu0 > 4 and gy1 - gy0 > 3 and gu0 > at and gu1 < at + 15 and gy1 < KT + 0.01,
				string.format("the window piece %s: its glass is not a window in the piece (u %.2f .. %.2f, y %.2f .. %.2f over the floor)", m.Name, gu0, gu1, gy0 - F, gy1 - F))
			for _, d in gone do
				d:Destroy()
			end
			windows += 1
			gy0 = math.max(gy0, F)
			if gu0 - at > 0.05 then
				b(shell, "Pier" .. n .. "a", at, gu0, F, KT, W0, W1, BRICK)
			end
			if at + 15 - gu1 > 0.05 then
				b(shell, "Pier" .. n .. "b", gu1, at + 15, F, KT, W0, W1, BRICK)
			end
			if gy0 - F > 0.3 then
				b(shell, "Sill" .. n, gu0, gu1, F, gy0, W0, W1, BRICK)
			else
				gy0 = F
			end
			if KT - gy1 > 0.05 then
				b(shell, "Head" .. n, gu0, gu1, gy1, KT, W0, W1, BRICK)
			end
			-- the pane: seen through, stops a body
			b(shell, "Pane" .. n, gu0, gu1, gy0, gy1, W0 + 0.4, W0 + 0.4 + PANE.thick, { T.glass[1], PANE.material }, { transparency = PANE.transparency })
			at += 15
		elseif code == "D" then
			local m = L.kitPlace(kit, L.kitFind(ST.family, "Bot_15_Door_a", 15, SH.kitTall), V3(at, F, -SH.face), along, ST.brick)
			local own = nil
			for _, d in m:GetDescendants() do
				if d:IsA("Model") and d.Name:find("Bldg_Door", 1, true) then
					own = d
					break
				end
			end
			assert(own, "the kit's store-front piece (family " .. ST.family .. ") has no Bldg_Door model")
			local du0, du1, dy0, dy1, dd0, dd1 = extents(own)
			local want = floor.door
			assert(math.abs(du0 - want[1]) < 0.02 and math.abs(du1 - want[2]) < 0.02 and math.abs(dy1 - (F + SH.doorTop)) < 0.02 and math.abs(dy0 - F) < 0.02 and math.abs((dd0 + dd1) / 2 - SH.doorD) < 0.02,
				string.format("the kit's door is not where the floor has the doorway: u %.3f .. %.3f, y %.3f .. %.3f over the floor, d %.3f (the floor: u %g .. %g, to %g, d %g)",
					du0, du1, dy0 - F, dy1 - F, (dd0 + dd1) / 2, want[1], want[2], SH.doorTop, SH.doorD))
			own:Destroy()
			doorMid = (want[1] + want[2]) / 2
			local door = L.glassDoor(doors, "FrontDoor", V3(doorMid, F, -SH.doorD), false, 1)
			door:SetAttribute("SwingNear", 5.5)
			door:SetAttribute("SwingFar", 7.5)
			-- the wall behind the piece (the kit collides with nothing): the doorway its only hole
			b(shell, "FrontA", at, want[1], F, KT, 3, W1, T.wall)
			b(shell, "FrontB", want[2], at + 15, F, KT, 3, W1, T.wall)
			b(shell, "FrontHead", want[1], want[2], F + SH.doorTop, KT, 3, W1, T.wall)
			-- the awning over the store front, as before
			local AW = SH.awning
			local deep, tall = SH.face - AW.d0, AW.y1 - AW.y0
			L.part(front, "Awning", CF(at + 7.5, F + (AW.y0 + AW.y1) / 2, -(AW.d0 + SH.face) / 2) * CFrame.Angles(0, math.pi, 0), V3(2 * AW.u, tall, deep), T.awning, { class = "WedgePart", collide = false, query = false })
			at += 15
		elseif code == "P" then
			L.kitPlace(kit, L.kitFind(ST.family, "Bot_7", 7.5, SH.kitTall), V3(at, F, -SH.face), along, ST.brick)
			b(shell, "Front" .. n, at, at + 7.5, F, KT, 3, W1, T.wall)
			at += 7.5
		else
			error("a floor's front piece is W, D or P (" .. tostring(code) .. ")")
		end
	end
	assert(math.abs(at - outer) < 1e-6 and doorMid, "the shop front is not " .. (2 * outer) .. " wide with one door")
	-- over the kit's wall line: the wall behind its top band, and the sign band over it (flush with the kit's face)
	b(shell, "FrontTop", -outer, outer, KT, F + SH.frontTop, 3, W1, T.wall, SHADOW)
	b(shell, "SignBand", -outer, outer, F + SH.kitTall, F + SH.frontTop, W0, 3, BRICK)
	-- the rest of the shell
	b(shell, "Apron", -outer - SH.apron.over, outer + SH.apron.over, FOOT, F, SH.apron.d0, W1, T.apron)
	b(shell, "WallA", -outer, -U, FOOT, RT, W1, D + SH.back, T.wall, SHADOW)
	b(shell, "WallB", U, outer, FOOT, RT, W1, D + SH.back, T.wall, SHADOW)
	b(shell, "WallBack", -U, U, FOOT, RT, D, D + SH.back, T.wall, SHADOW)
	b(shell, "Floor", -U, U, FOOT, F, W1, D, T.floor)
	local roof = b(shell, "Roof", -outer - SH.roof.over, outer + SH.roof.over, RT, RT + SH.roof.thick, W1, D + SH.back + SH.roof.over, T.roof, SHADOW)
	-- the sign on the band
	local SG = SH.sign
	local board = b(front, "SignBoard", -SG.u, SG.u, F + SG.y0, F + SG.y1, SH.face - SG.thick, SH.face, T.signBoard, LOOK)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Sign"
	sg.Face = Enum.NormalId.Back -- (+Z: toward the street)
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 1
	sg.MaxDistance = 300
	sg.Parent = board
	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Text = ST.sign.text
	txt.Font = fontOf(ST.sign.font)
	txt.TextScaled = true
	txt.TextColor3 = ST.sign.letters
	txt.Parent = sg

	-- INSIDE: the shell's own pieces, one invisible box a block, a spine in every tall one, the props
	local inner = Instance.new("Folder")
	inner.Name = "Inside"
	inner.Parent = model
	local boxes = Instance.new("Folder")
	boxes.Name = "Boxes"
	boxes.Parent = model
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = model
	local facesOf, otherThanShelf = {}, {}
	for _, p in floor.props do
		facesOf[p.of] = facesOf[p.of] or {}
		facesOf[p.of][p.face] = true
		if p.prop ~= "Shelf" then
			otherThanShelf[p.of] = true
		end
	end
	local byName = {}
	for _, k in floor.blocks do
		byName[k.name] = k
		assert(k.u0 >= -U - 0.01 and k.u1 <= U + 0.01 and k.d0 >= SH.room.d0 - 0.01 and k.d1 <= D + 0.01 and k.h <= SH.room.top + 0.01, "block " .. k.name .. " is not inside the room")
		if k.shell then
			b(inner, k.name, k.u0, k.u1, F, F + k.h, k.d0, k.d1, T[k.tone or "shelf"])
		else
			-- (not seen; stops a body. The on-foot camera does not stop at a part that is not seen: the spine is what it meets)
			b(boxes, "Box_" .. k.name, k.u0, k.u1, F, F + k.h, k.d0, k.d1, T.floor, { transparency = 1 })
			if SPINE.on and k.h >= SPINE.tall then
				-- WHERE: two shelf rows back to back: between them; one shelf row: at its back (its back board); anything
				-- else (a cooler, a crate stack, a machine, a screen wall, the ski rack): in its middle, along its length,
				-- where a solid thing hides it
				local f = facesOf[k.name] or {}
				local th, top = SPINE.thick, F + k.h - 0.3
				local alongU = (k.u1 - k.u0) >= (k.d1 - k.d0)
				local middle = otherThanShelf[k.name] or not (f.N or f.S or f.E or f.W)
				if (f.N and f.S) or (middle and not (f.E and f.W) and alongU) then
					local mid = (k.d0 + k.d1) / 2
					b(inner, "Spine_" .. k.name, k.u0 + 0.1, k.u1 - 0.1, F, top, mid - th / 2, mid + th / 2, T.shelf)
				elseif (f.E and f.W) or middle then
					local mid = (k.u0 + k.u1) / 2
					b(inner, "Spine_" .. k.name, mid - th / 2, mid + th / 2, F, top, k.d0 + 0.1, k.d1 - 0.1, T.shelf)
				elseif f.N then
					b(inner, "Spine_" .. k.name, k.u0 + 0.1, k.u1 - 0.1, F, top, k.d0 + 0.05, k.d0 + 0.05 + th, T.shelf)
				elseif f.S then
					b(inner, "Spine_" .. k.name, k.u0 + 0.1, k.u1 - 0.1, F, top, k.d1 - 0.05 - th, k.d1 - 0.05, T.shelf)
				elseif f.E then
					b(inner, "Spine_" .. k.name, k.u0 + 0.05, k.u0 + 0.05 + th, F, top, k.d0 + 0.1, k.d1 - 0.1, T.shelf)
				else
					b(inner, "Spine_" .. k.name, k.u1 - 0.05 - th, k.u1 - 0.05, F, top, k.d0 + 0.1, k.d1 - 0.1, T.shelf)
				end
			end
		end
	end
	for _, k in floor.over or {} do
		b(inner, k.name, k.u0, k.u1, F + k.y0, F + k.y1, k.d0, k.d1, T[k.tone or "wall"])
	end
	local propParts, off = 0, 0
	for i, p in floor.props do
		local P = assert(PROPS[p.prop], "PROPS has no \"" .. tostring(p.prop) .. "\"")
		local src = find(SS, P.path)
		assert(src, "the prop ServerStorage." .. table.concat(P.path, ".") .. " is not in the place")
		local m, n = harmless(src)
		propParts += n
		m:ScaleTo(m:GetScale() * P.scale)
		-- HALO ROBBERY 2026-11-25: a prop with `resize` (one part: the balloon's basket union) gets its box SET, axis by axis:
		-- each of the part's own axes lies along one of the world's (as stored), and takes that world axis' size. A part
		-- turned off the world's axes is refused (the build stops, nothing is changed).
		if P.resize then
			local only: BasePart? = nil
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					assert(only == nil, p.prop .. ": `resize` is for a prop of one part")
					only = d
				end
			end
			local q = assert(only, p.prop .. ": no part to resize")
			local want = { P.resize[1], P.resize[2], P.resize[3] }
			local sz = {}
			for i, ax in { q.CFrame.XVector, q.CFrame.YVector, q.CFrame.ZVector } do
				local comps = { math.abs(ax.X), math.abs(ax.Y), math.abs(ax.Z) }
				local k = if comps[1] > 0.999 then 1 elseif comps[2] > 0.999 then 2 elseif comps[3] > 0.999 then 3 else nil
				assert(k, p.prop .. ": its part is turned off the world's axes as stored: `resize` cannot set its box")
				sz[i] = want[k]
			end
			q.Size = V3(sz[1], sz[2], sz[3])
		end
		local cf, size = worldBox(m)
		-- its front (its own -Z) the way the floor says, then the table's correction; its box's middle on the spot
		local dir = FACE[p.face]
		local want = CFrame.lookAt(V3(p.u, F + (p.y or 0) + P.lift + size.Y / 2, -p.d), V3(p.u, F + (p.y or 0) + P.lift + size.Y / 2, -p.d) + dir) * CFrame.Angles(0, math.rad(P.yaw), 0)
		m:PivotTo(want * cf:ToObjectSpace(m:GetPivot()))
		m.Name = p.prop .. "_" .. i
		m.Parent = props
		-- where it came to stand against its block (a note, never a refusal: a yaw of 90 turns a footprint)
		local k = byName[p.of]
		if k then
			local u0, u1, _, _, d0, d1 = extents(m)
			local worst = math.max(k.u0 - u0, u1 - k.u1, k.d0 - d0, d1 - k.d1)
			if worst > 0.25 then
				off += 1
				if off <= 6 then
					notes[#notes + 1] = string.format("%s reaches %.2f out of its block %s (u %.2f .. %.2f, d %.2f .. %.2f): its PROPS yaw / scale, or the model's box", m.Name, worst, k.name, u0, u1, d0, d1)
				end
			end
		end
	end
	if off > 6 then
		notes[#notes + 1] = string.format("... and %d more props out of their blocks", off - 6)
	end
	-- the lamps: down cones from the ceiling; the cone's foot at the ground must end inside the nearest outer wall face
	local cool = RGB(210, 220, 255)
	local lampY = RT - SH.lamp
	for i, l in floor.lamps do
		local near = math.min(outer - math.abs(l.u), l.d - SH.face, D + SH.back - l.d)
		local foot = math.tan(math.rad(l.angle / 2)) * lampY
		assert(foot <= near + 1e-6, string.format("lamp %d (u %g, d %g): its cone's foot %.2f at the ground reaches past the nearest outer wall face, %.2f away", i, l.u, l.d, foot, near))
		-- (HALO ROBBERY 2026-11-25: a `clientLamps` row lays none: each client makes them, Shared/StoreShops `lamps`)
		if not row.clientLamps then
			L.downLamp(roof, V3(l.u, lampY, -l.d), l.angle, l.range, l.bright, if l.cool then cool else nil)
		end
	end
	-- the heist's frame: +X = u, -Z into the shop, Y 0 = the floor. Always on every client (Persistent).
	local heist = Instance.new("Model")
	heist.Name = "Heist"
	heist.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local origin = L.part(heist, "Origin", CANON, V3(0.4, 0.4, 0.4), T.floor, { transparency = 1, collide = false, query = false })
	heist.PrimaryPart = origin
	heist.Parent = model
	model.Parent = root
	local used = {}
	for _, p in floor.props do
		used[p.prop] = true
	end
	for name in used do
		local want = FL.props[name]
		if want and want.scale ~= PROPS[name].scale then
			notes[#notes + 1] = string.format("PROPS.%s.scale is %g; the floors were fitted for %g (its rows will not fill their blocks)", name, PROPS[name].scale, want.scale)
		end
	end
	return notes, propParts, windows
end

local function rowOf(id)
	for _, r in FL.stores do
		if r.id == id then
			return {
				id = r.id, name = r.name, parent = r.parent, style = r.style, floor = r.floor, lot = r.lot, ground = r.ground, foot = r.foot, groundIn = r.groundIn,
				haloLot = r.haloLot, clientLamps = r.clientLamps, -- (HALO ROBBERY 2026-11-25: nil on the nine's rows)
				frame = L.frameOf(V3(r.at[1], r.at[2], r.at[3]), V3(r.front[1], r.front[2], r.front[3])),
			}
		end
	end
	return nil
end

-- The whole store at its frame, in a Folder parented NOWHERE: built in the canonical frame, then moved, the move proven
-- (every part and every Model pivot, as the original's and a bank's), the budget held. Errors and leaves nothing behind
-- otherwise. Returns the folder and a line of numbers.
local function buildAt(row, floor)
	local ST = S.styles[row.style]
	local holder = Instance.new("Folder")
	holder.Name = row.parent[#row.parent]
	holder:SetAttribute("BuiltBy", BUILT_BY)
	holder:SetAttribute("StoreId", row.id)
	holder:SetAttribute("Style", row.style)
	holder:SetAttribute("Floor", row.floor)
	holder:SetAttribute("Shop", row.floor) -- (the key of Shared/StoreShops.Shops the place row names)
	holder:SetAttribute("N", floor.N)
	if row.clientLamps or row.haloLot then -- (HALO ROBBERY 2026-11-25)
		holder:SetAttribute("ClientLamps", row.clientLamps == true)
		holder:SetAttribute("StagedBy", "[update 2 tree/map-expansion/fixes/stage_halo_robbery/build/build_stores.lua")
	end
	local okBuild, notes, propParts, windows = pcall(buildShop, holder, row, floor)
	if not okBuild then
		holder:Destroy()
		error(notes, 0)
	end
	local store = holder:FindFirstChild("Store")
	local doors = store:FindFirstChild("Doors")
	local list = store:GetDescendants()
	table.insert(list, store)
	local was = {}
	for _, d in list do
		if d:IsA("BasePart") then
			was[d] = CANON:ToObjectSpace(d.CFrame)
		elseif d:IsA("Model") then
			was[d] = CANON:ToObjectSpace(d:GetPivot())
		end
	end
	local moved, turned = L.moveRigid(holder, row.frame * CANON:Inverse())
	local worstP, worstR, nParts, nPivots, worstDoor = 0, 0, 0, 0, 0
	for d, before in was do
		local p, r = L.apart(before, row.frame:ToObjectSpace(if d:IsA("BasePart") then d.CFrame else d:GetPivot()))
		worstP, worstR = math.max(worstP, p), math.max(worstR, r)
		if d:IsA("BasePart") then
			nParts += 1
		else
			nPivots += 1
			if d.Parent == doors then
				worstDoor = math.max(worstDoor, p)
			end
		end
	end
	local origin = store:FindFirstChild("Origin", true)
	local oP, oR = L.apart(row.frame, origin.CFrame)
	if worstP > 0.002 or worstR > 0.0001 or oP > 0.002 or oR > 0.0001 or moved ~= nParts then
		holder:Destroy()
		error(string.format("the move to %s's frame is not exact: worst %.5f studs, %.6f of a turn; Heist.Origin %.5f / %.6f off the frame; %d parts moved of %d", row.id, worstP, worstR, oP, oR, moved, nParts), 0)
	end
	local parts, kitParts, lights, shadows, instances = L.countsOf(holder)
	local swing = 0
	local CS = game:GetService("CollectionService")
	local solid, scripts = 0, 0
	for _, m in holder:GetDescendants() do -- (GetTagged does not see what is parented nowhere)
		if m:IsA("Model") and CS:HasTag(m, "SwingDoor") then
			swing += 1
		elseif m:IsA("LuaSourceContainer") then
			scripts += 1
		elseif m:IsA("BasePart") and m.CanCollide then
			solid += 1
		end
	end
	local Bd = SH.budget
	if row.clientLamps and lights ~= 0 then -- (HALO ROBBERY 2026-11-25: its lamps are client-made: not one Light in the build)
		holder:Destroy()
		error(string.format("the %s shop's lamps are client-made, but its build has %d lights", row.id, lights), 0)
	end
	if parts > Bd.parts or shadows > Bd.shadows or lights > Bd.lights or swing ~= Bd.doors or scripts > 0 then
		holder:Destroy()
		error(string.format("the budget is broken: %d parts (at most %d), %d casting shadows (%d), %d lights (%d), %d SwingDoors (%d), %d scripts (0)", parts, Bd.parts, shadows, Bd.shadows, lights, Bd.lights, swing, Bd.doors, scripts), 0)
	end
	local numbers = string.format("%d parts (%d of the kit, %d of %d prop clones, %d that stop a body, %d casting shadows), %d lights, %d SwingDoor, %d see-through windows, %d instances under its folder; style %s (\"%s\"), floor %s, N %d; moved to its frame: %d parts and %d Model pivots (%d set by hand) compared with the canonical frame, worst %.5f studs and %.7f of a rotation entry; the door's hinge pivot worst %.5f; Heist.Origin %.5f off the frame",
		parts, kitParts, propParts, #floor.props, solid, shadows, lights, swing, windows, instances, row.style, ST.sign.text, row.floor, floor.N, nParts, nPivots, turned, worstP, worstR, worstDoor, oP)
	holder:SetAttribute("Numbers", numbers)
	holder:SetAttribute("Notes", table.concat(notes, " | "))
	return holder, numbers, notes
end

---------------------------------------------------------------------------------------------
-- THE SITE: what stands where the store goes (nothing is changed). Returns problems (an apply refuses on any), notes,
-- the kerb trees an apply moves, and the lot's fill building(s) it moves.
--   1. this file's own look into the floor's footprint box: anything that collides, or is part of a building, is a
--      problem; left out: the store that stands there now (an apply keeps it away), the lot's fill building (moved, as
--      the original does), and KERB TREES (a child of a Map.MXLand.Palms* folder: one tree's box reaches into Summit
--      City's ski rental's: the contract's MEASURED 1): an apply moves them to ServerStorage.MXRemoved.BankLots.
--   2. the ground and 3. the sidewalk's inner edge: the bank builder's own `siteProblems`, given no footprint.
---------------------------------------------------------------------------------------------
local function kerbTree(inst)
	local at = inst
	while at and at.Parent and at.Parent ~= workspace do
		local up = at.Parent
		if up.Name:sub(1, 5) == "Palms" and up.Parent and up.Parent.Name == "MXLand" then
			return at
		end
		at = up
	end
	return nil
end
local function siteLook(row, floor)
	local problems, notes = {}, {}
	local Fr = row.frame
	local FOOT = FL.footprint(floor)
	local base = Fr.Position.Y - S.floor
	local own = L.holderOf(row)
	local lots, lotProblem, lotNote = L.lotModels(row, FOOT, base)
	if lotProblem then
		problems[#problems + 1] = lotProblem
	end
	if lotNote ~= "" then
		notes[#notes + 1] = lotNote
	end
	local isLot = {}
	for _, m in lots do
		isLot[m] = true
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local leftOut = {}
	if own then
		leftOut[#leftOut + 1] = own
	end
	for _, m in lots do
		leftOut[#leftOut + 1] = m
	end
	-- HALO ROBBERY 2026-11-25: a Halo lot's own things (its paving, benches, trees) are left out of the look (the apply moves them)
	local haloThings = if row.haloLot then L.haloLotThings(row, FOOT, base) else {}
	for _, m in haloThings do
		leftOut[#leftOut + 1] = m
		isLot[m] = true
	end
	if row.haloLot then
		local names = {}
		for _, m in haloThings do
			names[#names + 1] = m:GetFullName()
		end
		notes[#notes + 1] = string.format("the lot's own things (%d): %s: the apply moves them to ServerStorage.MXRemoved.HaloRobbery.%s, the undo puts them back", #haloThings,
			if #names > 0 then table.concat(names, ", ") else "none", row.id)
	end
	local boxOnly = {}
	op.FilterDescendantsInstances = leftOut
	local function group(inst)
		local names, building = {}, false
		local at = inst
		while at and at ~= workspace do
			table.insert(names, 1, at.Name)
			if at.Name == "MXBuildings" or at.Name == "Buildings" then
				building = true
			end
			at = at.Parent
		end
		return table.concat(names, ".", 1, math.min(#names, 4)), building
	end
	local solid, soft, seen, trees, treeSeen = {}, {}, {}, {}, {}
	for _, bx in FOOT do
		local cf = Fr * CF(0, base + (bx.y0 + bx.y1) / 2 - Fr.Position.Y, -(bx.d0 + bx.d1) / 2)
		for _, h in workspace:GetPartBoundsInBox(cf, V3(2 * bx.u, bx.y1 - bx.y0, bx.d1 - bx.d0), op) do
			if h ~= workspace.Terrain and not seen[h] and row.haloLot and not L.trueTouch(h, Fr, { bx }, base) then
				-- (HALO ROBBERY 2026-11-25: its box reaches in, its true shape does not: a note, not in the way)
				local key = group(h)
				boxOnly[key] = (boxOnly[key] or 0) + 1
				continue
			end
			if h ~= workspace.Terrain and not seen[h] then
				seen[h] = true
				local tree = kerbTree(h)
				if tree then
					if not treeSeen[tree] then
						treeSeen[tree] = true
						trees[#trees + 1] = tree
					end
				else
					local key, building = group(h)
					if h.CanCollide or building then
						solid[key] = (solid[key] or 0) + 1
					else
						soft[key] = (soft[key] or 0) + 1
					end
				end
			end
		end
	end
	local mx = Map:FindFirstChild("MXBuildings")
	local reach = 0
	for _, bx in FOOT do
		reach = math.max(reach, V3(bx.u, 0, bx.d1).Magnitude)
	end
	for _, folder in (if mx then mx:GetChildren() else {}) do
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and (m:GetPivot().Position - Fr.Position).Magnitude < reach + 400 and not (own and m:IsDescendantOf(own)) and not isLot[m] then
				local cf, size = m:GetBoundingBox()
				local u0, u1, d0, d1 = math.huge, -math.huge, math.huge, -math.huge
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local l = Fr:PointToObjectSpace(cf * V3(sx * size.X / 2, 0, sz * size.Z / 2))
						u0, u1, d0, d1 = math.min(u0, l.X), math.max(u1, l.X), math.min(d0, -l.Z), math.max(d1, -l.Z)
					end
				end
				local y0, y1 = cf.Position.Y - size.Y / 2 - base, cf.Position.Y + size.Y / 2 - base
				for _, bx in FOOT do
					if u1 > -bx.u and u0 < bx.u and d1 > bx.d0 and d0 < bx.d1 and y1 > bx.y0 and y0 < bx.y1 then
						local key = group(m)
						solid[key] = math.max(solid[key] or 0, 1)
						break
					end
				end
			end
		end
	end
	local function listed(t)
		local l = {}
		for k, v in t do
			l[#l + 1] = k .. " x" .. v
		end
		table.sort(l)
		return table.concat(l, "; ")
	end
	if next(solid) then
		problems[#problems + 1] = "in the store's footprint (solid, or a building): " .. listed(solid)
	end
	if next(soft) then
		notes[#notes + 1] = "in the footprint, not solid and no building (left where it is): " .. listed(soft)
	end
	if next(boxOnly) then -- (HALO ROBBERY 2026-11-25)
		notes[#notes + 1] = "their boxes reach into the footprint, their true shapes do not (left where they are): " .. listed(boxOnly)
	end
	for _, t in trees do
		notes[#notes + 1] = "the kerb tree " .. t:GetFullName() .. " reaches into the footprint: the apply moves it to ServerStorage.MXRemoved.BankLots (the undo brings it back)"
	end
	-- the ground and the sidewalk's edge: the bank builder's own look, with no footprint of its own
	local inst = nil
	if row.groundIn then
		local at = Map
		for _, name in row.groundIn do
			at = at and at:FindFirstChild(name)
		end
		inst = if at then { at } else { workspace.Terrain }
	end
	local g = row.ground or { -0.15, 0.05 }
	local gu = floor.outer - 1
	local p2, n2 = L.siteProblems(row, {
		footprint = {}, ground = { low = g[1], high = g[2], sidewalk = L.B.ground.sidewalk, tol = L.B.ground.tol }, floor = S.floor,
		groundU = { -gu, gu, gu / 3 }, groundD = { 1, floor.D + SH.back, 6 }, edgeU = { -(floor.outer - 4), 0, floor.outer - 4 }, groundIn = inst,
		what = "store", groundNote = string.format("the store's undersides %g, its floor 1.1", row.foot or -0.2),
	})
	for _, p in p2 do
		if p ~= lotProblem then
			problems[#problems + 1] = p
		end
	end
	for _, n in n2 do
		if not n:find("fill building", 1, true) then -- (the lot's note is this look's own, above)
			notes[#notes + 1] = n
		end
	end
	-- every prop this floor needs is in the place
	local missing = {}
	local need = {}
	for _, p in floor.props do
		need[p.prop] = true
	end
	for name in need do
		local P = PROPS[name]
		if not P then
			missing[#missing + 1] = name .. " (no row in PROPS)"
		elseif not find(SS, P.path) then
			missing[#missing + 1] = "ServerStorage." .. table.concat(P.path, ".")
		end
	end
	table.sort(missing)
	if #missing > 0 then
		problems[#problems + 1] = "props not in the place: " .. table.concat(missing, ", ")
	end
	return problems, notes, trees, lots, haloThings -- (HALO ROBBERY 2026-11-25: + the Halo lot's own things)
end

local function removedFolder(name, make)
	local removed = SS:FindFirstChild("MXRemoved")
	if not removed and make then
		removed = Instance.new("Folder")
		removed.Name = "MXRemoved"
		removed.Parent = SS
	end
	local f = removed and removed:FindFirstChild(name)
	if not f and make then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = removed
	end
	return f
end

---------------------------------------------------------------------------------------------
-- "assets" / "assets-undo": the client's prop templates
---------------------------------------------------------------------------------------------
if MODE == "assets" or MODE == "assets-undo" then
	local assets = RS:FindFirstChild("RoadsterAssets")
	if not assets then
		return "build_stores " .. MODE .. ": ReplicatedStorage.RoadsterAssets is not there: nothing done"
	end
	local had = assets:FindFirstChild("StoreProps")
	if MODE == "assets-undo" then
		if not had then
			return "assets-undo: ReplicatedStorage.RoadsterAssets.StoreProps is not there: nothing changed"
		end
		if had:GetAttribute("BuiltBy") ~= BUILT_BY then
			return "assets-undo: ReplicatedStorage.RoadsterAssets.StoreProps was not made by this file: left as it is"
		end
		CHS:SetWaypoint("Before removing the store props (stores 2)")
		local n = #had:GetChildren()
		had:Destroy()
		CHS:SetWaypoint("Removed the store props (stores 2)")
		return string.format("assets-undo: removed ReplicatedStorage.RoadsterAssets.StoreProps (%d templates)", n)
	end
	local made, lines = {}, {}
	for _, name in FL.clientProps do
		local P = PROPS[name]
		local src = P and find(SS, P.path)
		if not src then
			for _, m in made do
				m:Destroy()
			end
			return "assets: ServerStorage." .. (if P then table.concat(P.path, ".") else name .. " (no row in PROPS)") .. " is not in the place: nothing changed"
		end
		local m, parts = harmless(src)
		m.Name = name
		local _, size = worldBox(m)
		made[#made + 1] = m
		lines[#lines + 1] = string.format("%s (%d part%s, %.2f x %.2f x %.2f)", name, parts, if parts == 1 then "" else "s", size.X, size.Y, size.Z)
	end
	CHS:SetWaypoint("Before the store props (stores 2)")
	if had then
		had:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "StoreProps"
	folder:SetAttribute("BuiltBy", BUILT_BY)
	for _, m in made do
		m.Parent = folder
	end
	folder.Parent = assets
	CHS:SetWaypoint("The store props (stores 2)")
	return "assets: ReplicatedStorage.RoadsterAssets.StoreProps " .. (if had then "made again" else "made") .. ": " .. table.concat(lines, ", ") .. " (no script, light, sound or click detector in any; anchored, touching nothing)"
end

---------------------------------------------------------------------------------------------
local row = rowOf(STORE)
if not row then
	local ids = {}
	for _, r in FL.stores do
		ids[#ids + 1] = r.id
	end
	return "build_stores: no store \"" .. tostring(STORE) .. "\" in store_floors.lua (" .. table.concat(ids, ", ") .. "): nothing done"
end
local floor = FL.floors[row.floor]
if not floor or not S.styles[row.style] then
	return "build_stores: store \"" .. row.id .. "\": no floor \"" .. tostring(row.floor) .. "\" or no style \"" .. tostring(row.style) .. "\": nothing done"
end
local Fr = row.frame
local where = string.format("%s (stores 2, floor %s, room %g x %g, N %d): frame (%.3f, %.3f, %.3f), front faces (%g, %g, %g), +u (%g, %g, %g)", row.id, row.floor, 2 * floor.U, floor.D - SH.room.d0, floor.N,
	Fr.Position.X, Fr.Position.Y, Fr.Position.Z, Fr.ZVector.X, Fr.ZVector.Y, Fr.ZVector.Z, Fr.XVector.X, Fr.XVector.Y, Fr.XVector.Z)
if MODE == "preview" then
	-- the whole store at its frame, parented nowhere: nothing in the place is touched, no waypoint
	return (buildAt(row, floor))
end
local standing, path = L.holderOf(row)
local ours = standing ~= nil and standing:GetAttribute("BuiltBy") == BUILT_BY
local keptFolder = removedFolder("Stores2", false)
local kept = keptFolder and keptFolder:FindFirstChild(row.id)
local function standingLine()
	if not standing then
		return "not built"
	end
	return string.format("%s: %d parts, %d instances", if ours then "a Stores 2 build stands there" else "the laser store stands there (an apply keeps it in ServerStorage.MXRemoved.Stores2)", (L.countsOf(standing)), select(5, L.countsOf(standing)))
end
if MODE == "dry" then
	local problems, notes = siteLook(row, floor)
	local assets = RS:FindFirstChild("RoadsterAssets")
	local tmpl = assets and assets:FindFirstChild("StoreProps")
	notes[#notes + 1] = if tmpl then "the client's prop templates are in ReplicatedStorage.RoadsterAssets.StoreProps" else "the client's prop templates are NOT in ReplicatedStorage yet: run the mode \"assets\" once (no torch model and no prop clones on the shelves until then)"
	if kept then
		notes[#notes + 1] = "the store that stood there before is kept in ServerStorage.MXRemoved.Stores2." .. row.id
	end
	return string.format("dry %s; folder %s (%s); style %s\n%s\n%s", where, path, standingLine(), row.style,
		if #problems > 0 then "AN APPLY WOULD REFUSE:\n  " .. table.concat(problems, "\n  ") else "an apply would go ahead: nothing in the way",
		table.concat(notes, "\n"))
end
if MODE == "undo" then
	CHS:SetWaypoint("Before removing the " .. row.id .. " shop (stores 2)")
	local said = {}
	if standing and not ours then
		said[#said + 1] = path .. " is not a Stores 2 build (BuiltBy " .. tostring(standing:GetAttribute("BuiltBy")) .. "): left as it is"
	elseif standing then
		local n = #standing:GetDescendants() + 1
		standing:Destroy()
		standing = nil
		said[#said + 1] = string.format("removed the Stores 2 build %s (%d instances)", path, n)
	else
		said[#said + 1] = "no store stood at " .. path
	end
	-- the kerb trees this file's apply moved
	local lotsFolder = removedFolder("BankLots", false)
	local trees = 0
	for _, m in (if lotsFolder then lotsFolder:GetChildren() else {}) do
		if m:GetAttribute("BankLotFor") == row.id and m:GetAttribute("Stores2Moved") == true then
			local at = game
			for _, seg in string.split(tostring(m:GetAttribute("BankLotParent")), ".") do
				at = at and at:FindFirstChild(seg)
			end
			if at then
				m:SetAttribute("BankLotParent", nil)
				m:SetAttribute("BankLotFor", nil)
				m:SetAttribute("Stores2Moved", nil)
				m.Parent = at
				trees += 1
			else
				said[#said + 1] = "NOT BACK: " .. m.Name .. " (where it stood is gone: left in BankLots)"
			end
		end
	end
	if trees > 0 then
		said[#said + 1] = trees .. " kerb tree(s) back"
	end
	if not standing then
		if kept then
			-- the store that stood there before the apply: back where it was
			local at = Map
			for i = 1, #row.parent - 1 do
				local nextOne = at:FindFirstChild(row.parent[i])
				if not nextOne then
					nextOne = Instance.new("Folder")
					nextOne.Name = row.parent[i]
					nextOne:SetAttribute("BuiltBy", BUILT_BY)
					nextOne.Parent = at
				end
				at = nextOne
			end
			kept:SetAttribute("Stores2Kept", nil)
			kept.Parent = at
			said[#said + 1] = "the store that stood there before is back from ServerStorage.MXRemoved.Stores2 (its lot's fill building stays in BankLots, as it was)"
		else
			local back, missing = L.restoreLots(row)
			said[#said + 1] = string.format("no earlier store was kept: %d fill building(s) back from ServerStorage.MXRemoved.BankLots%s", back, if #missing > 0 then "; NOT BACK: " .. table.concat(missing, ", ") else "")
		end
		-- (HALO ROBBERY 2026-11-25) a Halo lot's own things back where they stood
		if row.haloLot then
			local back, missing = L.restoreHaloThings(row)
			said[#said + 1] = string.format("%d of the lot's own things back from ServerStorage.MXRemoved.HaloRobbery.%s%s", back, row.id, if #missing > 0 then "; NOT BACK: " .. table.concat(missing, ", ") else "")
		end
	end
	CHS:SetWaypoint("Removed the " .. row.id .. " shop (stores 2)")
	return "undo " .. row.id .. ": " .. table.concat(said, "; ")
end
-- "apply"
local problems, notes, trees, lots, haloThings = siteLook(row, floor) -- (HALO ROBBERY 2026-11-25: + haloThings)
if #problems > 0 then
	return "apply " .. where .. "\nREFUSED, nothing changed:\n  " .. table.concat(problems, "\n  ") .. "\n" .. table.concat(notes, "\n")
end
-- the whole store first, parented nowhere and proven; only then is the place touched
local okB, holder, numbers, buildNotes = pcall(buildAt, row, floor)
if not okB then
	return "apply " .. where .. "\nREFUSED, nothing changed: the build stopped: " .. tostring(holder)
end
CHS:SetWaypoint("Before the " .. row.id .. " shop (stores 2)")
local keptLine = ""
if standing then
	if ours then
		standing:Destroy() -- (an earlier Stores 2 build: replaced)
		keptLine = "\nthe earlier Stores 2 build was replaced"
	else
		local into = removedFolder("Stores2", true)
		local old = into:FindFirstChild(row.id)
		if old then
			old:Destroy() -- (a store kept by an earlier apply, since rebuilt by the original builder: the newer one is kept)
		end
		standing:SetAttribute("Stores2Kept", path)
		standing.Parent = into
		keptLine = "\nthe laser store that stood there is kept in ServerStorage.MXRemoved.Stores2." .. row.id .. " (the undo puts it back)"
	end
end
local movedLots = L.moveLots(row, lots)
local movedTrees = L.moveLots(row, trees)
for _, t in trees do
	t:SetAttribute("Stores2Moved", true)
end
-- (HALO ROBBERY 2026-11-25) a Halo lot's own things out of the way (moved, never deleted: the undo puts them back)
local haloSaid = if row.haloLot then L.moveHaloThings(row, haloThings or {}) else {}
local at = Map
for i = 1, #row.parent - 1 do
	local nextOne = at:FindFirstChild(row.parent[i])
	if not nextOne then
		nextOne = Instance.new("Folder")
		nextOne.Name = row.parent[i]
		nextOne:SetAttribute("BuiltBy", BUILT_BY)
		nextOne.Parent = at
	end
	at = nextOne
end
holder.Parent = at
CHS:SetWaypoint("The " .. row.id .. " shop (stores 2)")
return "apply " .. where .. "\n" .. path .. " built: " .. numbers .. keptLine
	.. (if movedLots > 0 then string.format("\n%d fill building(s) moved to ServerStorage.MXRemoved.BankLots", movedLots) else "")
	.. (if movedTrees > 0 then string.format("\n%d kerb tree(s) moved to ServerStorage.MXRemoved.BankLots", movedTrees) else "")
	-- (HALO ROBBERY 2026-11-25: + the Halo lot's own things)
	.. (if row.haloLot then string.format("\n%d of the lot's own things moved to ServerStorage.MXRemoved.HaloRobbery.%s: %s", #haloSaid, row.id, if #haloSaid > 0 then table.concat(haloSaid, ", ") else "none") else "")
	.. (if #buildNotes > 0 then "\nNOTES:\n  " .. table.concat(buildNotes, "\n  ") else "")
	.. "\n" .. table.concat(notes, "\n")
