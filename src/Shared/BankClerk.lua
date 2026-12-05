--!strict
--[[
	BankClerk: the bank lobby's sleeping clerk (2026-11-21, user: "in the bank lobby have a person at the desk sleeping").
	Data + the pure pose maths. Controllers/BankClerkController builds the person on each client from this; the check
	backups/2026-11-20-garage-bank/tools/clerk_check.lua builds the same person through the controller's own code and
	measures it, so the two can't drift apart.

	WHO: one person behind the lobby's reception desk (Workspace.Map.GarageBank.Bank.Props.Counter, the Creator Store
	"ReceptionDesk"), on its staff side (the plain black side, toward the east wall; the customer front with the white
	trim, the scroll and the raised ledge faces the lobby), facing the lobby across it, ASLEEP: slumped back in a plain
	dark office chair, head lolled to one side, eyes shut, mouth a little open, hands in the lap. Not moving, not a quest
	giver: no prompt, no name or health bar, on no map; it collides with nothing, touches nothing, no ray finds it.

	WHY NOT HEAD DOWN ON THE DESK (the asked-for pose; measured on this body, x1.3, by forward kinematics): the desk is
	one solid block 0.43 .. 2.79 over the floor with no knee space, so a seated person's knees (or toes) keep the hips
	1.75+ studs back from its face. From there, in the best pose whose elbows still reach the desk, the head's lowest
	point over the desk is 3.43 studs up, while resting on forearms lying on the 2.79 top (the Robloxian 2.0 forearm is
	1.06 thick) needs 3.80; a pose search with the legs turned aside got no closer without the chest going into the
	thighs. The numbers only close from about x1.6 (8.7 studs tall, a fifth taller than everyone else in the city).
	So: slumped back in the chair.

	THE FRAME: Shared/BankHeist's, of the place he is built at: (u, y, d) = u east of the bank's middle, y up from its
	floor, d into the building from the sidewalk; world = Origin.CFrame * Vector3.new(u, y, -d).
	WHICH PLACE (v8a, 2026-11-21: BankHeist.Places): a place whose row has `clerk = true` (today the Downtown bank alone,
	Bank.Heist.Origin). The controller builds ONE clerk, at the nearest such place within Near of the camera; every number
	here (the seat, the desk, the pose) is in that place's frame, so a bank built from the same floor plan anywhere, turned
	any way, seats him the same.
	WHO HE IS THERE (v8c, 2026-11-21, user: "Yes, own courses"; their rule: new content is never 1:1): a place's row may
	carry `clerkLook`, a key of BankClerk.Looks (BankClerk.lookOf(place) gives the look; no key = BankClerk.Look,
	Downtown's clerk, as before). Only the look differs: the same body, size, pose, chair, sleep effects and sound.

	THE DESK: the builder's line (backups/2026-11-20-garage-bank/build_garage_bank.lua) is
	  prop("ReceptionDesk", "Counter", 13, 23, math.pi / 2)
	(was 15.5: 1.9 studs from the east wall, no room for a chair). BankClerk.Desk mirrors it for the check only.

	THE POSE: BankClerk.Pose = degrees about X, Y, Z (CFrame.Angles order) for each R15 joint's Transform, found by an
	offline search on the measured rig (joint offsets and part sizes of the Robloxian 2.0 body at x1.3) and checked by
	clerk_check.lua. BankClerk.place puts the posed body on the seat: its lowest point of the pelvis / thighs ON the
	seat's top, its hips Seat.hips ahead of the seat's centre, facing Seat.look turned Seat.turn degrees.

	ASLEEP (2026-11-21, the user after playing: "also the sleeping guy in the bank add a little breathing animation, a
	bubble coming out of his mouth and z z z 's over his head too", then "dont make the sound too far but make the sfx
	"15933851743" loop when the guy is sleeping"): BankClerk.Sleep holds every number, the pure functions below it
	(period, breaths, breath, bubbleRadius, zLife, zPath, breathPose) say where everything is at a clock time, and the
	controller draws it. The breath moves only what is above the waist: the second pose differs from BankClerk.Pose at
	the Waist (a turn and a small lift), Neck, shoulders, elbows and wrists only, and place() seats both poses from
	BankClerk.Pose, so the pelvis, the legs and the chair are the same numbers in both. v5b (the coordinator's stills):
	the bubble is drawn (a camera-facing disc, as the Zs are), the Zs trail sideways, the breath is bigger and keeps time
	with the snore sound (three snores to one play of it).
]]

local BankClerk = {}

BankClerk.Enabled = true
BankClerk.Near = 150 -- studs from the bank's frame (the nearest place with a clerk) inside which a client builds the clerk
BankClerk.Far = 220 -- and beyond which it is removed again
BankClerk.Every = 0.5 -- s between the distance checks (nothing else runs)
BankClerk.Retry = 30 -- s before a failed build is tried again

-- The look: Roblox's own free items from IntroCast's lists (the people's free looks), nothing new: the "Man Face" head,
-- "Brown Charmer Hair", the "Pastel Starburst Top with Gray Jacket" (the grey jacket reads as an office blazer), "Black
-- Jeans". Every body part is the skin colour (the rule of 2026-11-21, PedController.lookOf: classic clothes are
-- see-through where they have no cloth, so short sleeves, the hands and the neck show skin, never a shirt colour).
BankClerk.Look = {
	head = 10725826963, -- Man Face
	hair = 376548738, -- Brown Charmer Hair
	shirt = 398634295, -- Pastel Starburst Top with Gray Jacket
	pants = 382537569, -- Black Jeans
	skin = Color3.fromRGB(236, 190, 150), -- IntroCast.Config.Skin[2]
}
-- THE OTHER BANKS' CLERKS (v8c): one row a look, the same fields as BankClerk.Look, by the key a place's row carries
-- (`clerkLook`). Roblox's own free items from IntroCast's lists only (nothing new, nothing uploaded); every body part
-- the skin colour, as above. EVERY LOOK KEEPS THE "Man Face" HEAD: the bubble's mouth corner (Sleep.Bubble.Attach /
-- Out) was measured on that head's mesh; another head needs it measured again. Hair is an accessory on the head: it
-- moves neither the mouth nor the body, and each look has ONE accessory (so the clerk is 26 parts at every bank).
--   croupier  (Jackpot City) the nearest the free lists have to a dealer's black and white: "Guitar Tee with Black
--             Jacket" (the black jacket), "Black Jeans with White Shoes", "Pal Hair" (short and black)
--   summer    (Coral Key) light and open: "Teal Shirt" (the island bank's teal), "Beautiful You Jeans" (pale blue),
--             "Blonde Spiked Hair" (short: the lists' long hair hangs 0.46 into the chair's backrest on this slumped
--             head, measured by clerk_check), a tanned skin
-- WHOSE: "a croupier-like vest look" and "a light summer look" are the planning session's; the picks are the builder's
-- (the agent that wrote v8c). The free lists have no waistcoat.
BankClerk.Looks = {
	croupier = {
		head = 10725826963, -- Man Face
		hair = 63690008, -- Pal Hair
		shirt = 4047884046, -- Guitar Tee with Black Jacket
		pants = 398633812, -- Black Jeans with White Shoes
		skin = Color3.fromRGB(170, 116, 82), -- IntroCast.Config.Skin[4]
	},
	summer = {
		head = 10725826963, -- Man Face
		hair = 376524487, -- Blonde Spiked Hair
		shirt = 382537702, -- Teal Shirt
		pants = 398634487, -- Beautiful You Jeans
		skin = Color3.fromRGB(208, 152, 114), -- IntroCast.Config.Skin[3]
	},
	-- v10 (2026-11-22, contract Y: the banks of Neon Harbor and Summit City). The same rules (IntroCast's free lists,
	-- the "Man Face" head, one accessory, hair, shirt and trousers no other bank's). WHOSE: the two ideas and the
	-- picks are the v10 agent's; tools/clerk_check.lua must measure the two hairs against the chair's backrest (the
	-- long hair of the lists hung into it on this slumped head: both picks are short).
	--   nightshift  (Neon Harbor) a night guard off duty: "Denim Jacket with White Hoodie", "Ripped Skater Pants",
	--               "True Blue Hair" (short, spiked: the night shift of a neon city)
	--   lodge       (Summit City) a ski lodge's desk: "Blue Plaid Shirt" (flannel), "Dark Green Jeans", "Cool Side
	--               Shave"
	nightshift = {
		head = 10725826963, -- Man Face
		hair = 451221329, -- True Blue Hair (the coordinator, 2026-11-22: the beanie's box stood 0.37 into the wall and 0.90 into the backrest: clerk_check)
		shirt = 398633584, -- Denim Jacket with White Hoodie
		pants = 398635338, -- Ripped Skater Pants
		skin = Color3.fromRGB(128, 86, 60), -- IntroCast.Config.Skin[5]
	},
	lodge = {
		head = 10725826963, -- Man Face
		hair = 3814474927, -- Cool Side Shave
		shirt = 398635081, -- Blue Plaid Shirt
		pants = 144076760, -- Dark Green Jeans
		skin = Color3.fromRGB(255, 214, 172), -- IntroCast.Config.Skin[1]
	},
	-- HALO ROBBERY 2026-11-25 BEGIN (contract S4b: Halo City's bank, BankHeist.Places `halo`). The same rules (IntroCast's
	-- free lists, the "Man Face" head, one accessory, hair, shirt and trousers no other bank's clerk wears).
	--   helix  (Halo City) the district's two colours: "Purple and Teal Top" (magenta and cyan), "Black Jeans with
	--          Sneakers", "Lavender Updo" (worn up: off the backrest, but tools/clerk_check.lua must measure it against the
	--          chair's back as it did every hair; if it reaches in, the coordinator's fallback is Summit's short "Cool Side
	--          Shave" 3814474927: this clerk stays his own by the top, the trousers and the skin)
	-- WHOSE: the picks are the S4 designer's (phase 1).
	helix = {
		head = 10725826963, -- Man Face
		hair = 3814474927, -- Cool Side Shave (Summit's too). Was 451220849 Lavender Updo: clerk_check in the place 2026-11-25: 0.333 into the wall, 0.042 into the backrest
		shirt = 4047886060, -- Purple and Teal Top
		pants = 382538503, -- Black Jeans with Sneakers
		skin = Color3.fromRGB(96, 64, 46), -- IntroCast.Config.Skin[6]
	},
	-- HALO ROBBERY 2026-11-25 END
} :: { [string]: any }

-- the look of the clerk at `place` (a BankHeist.Places row): its `clerkLook` row of BankClerk.Looks; BankClerk.Look
-- when it names none (Downtown) or one that is not there
function BankClerk.lookOf(place: any?): any
	local key = if type(place) == "table" then place.clerkLook else nil
	local look = if type(key) == "string" then BankClerk.Looks[key] else nil
	return look or BankClerk.Look
end

-- x1.3: the quest people's and the pedestrians' size (7.06 studs tall), so he matches everyone in the city; seated, the
-- desk's top (2.79) is then at a real desk's height for him (0.39 of his height).
BankClerk.Scale = 1.3
-- asleep (FaceControls, set once)
BankClerk.Face = { LeftEyeClosed = 1, RightEyeClosed = 1, JawDrop = 0.3 }

-- the desk as the builder places it (degrees): for the check only
BankClerk.Desk = { u = 13, d = 23, turn = 90 }

-- the seat cushion's top centre (bank frame), the way the clerk faces (the lobby: west, -u; the chair turned `turn`
-- degrees about up, a little toward the hall door) and how far his hips' pivots sit ahead of the cushion's centre (studs)
BankClerk.Seat = { u = 17.69, y = 0.989, d = 22.84, look = { u = -1, d = 0 }, turn = -23.2, hips = 0.4 }

-- the chair: a plain dark office chair, 5 parts, in the seat frame (x right, y up, z back; the seat's top at y = 0): the
-- cushion (stopping 0.06 short of his calves), the backrest leaning back as his chest does (its face on his back), the
-- bar between them, the post, a round foot (as wide as his feet allow: 0.08 clear of them)
local DARK, METAL = Color3.fromRGB(38, 40, 46), Color3.fromRGB(62, 64, 70)
BankClerk.Chair = {
	{ name = "Cushion", shape = Enum.PartType.Block, size = Vector3.new(2.3, 0.34, 1.08), at = CFrame.new(0, -0.17, 0), color = DARK, material = Enum.Material.Fabric },
	{ name = "Back", shape = Enum.PartType.Block, size = Vector3.new(2.2, 2, 0.28), at = CFrame.new(0, 1.417, 0.767) * CFrame.Angles(math.rad(18.2), 0, 0), color = DARK, material = Enum.Material.Fabric },
	{ name = "Spine", shape = Enum.PartType.Block, size = Vector3.new(0.3, 0.78, 0.18), at = CFrame.new(0, 0.22, 0.461) * CFrame.Angles(math.rad(6), 0, 0), color = METAL, material = Enum.Material.Metal },
	{ name = "Post", shape = Enum.PartType.Cylinder, size = Vector3.new(0.449, 0.38, 0.38), at = CFrame.new(0, -0.565, 0) * CFrame.Angles(0, 0, math.rad(90)), color = METAL, material = Enum.Material.Metal },
	{ name = "Base", shape = Enum.PartType.Cylinder, size = Vector3.new(0.2, 1.28, 1.28), at = CFrame.new(0, -0.889, 0) * CFrame.Angles(0, 0, math.rad(90)), color = METAL, material = Enum.Material.Metal },
} :: { any }

-- joint angles (degrees about X, Y, Z: CFrame.Angles(rx, ry, rz)) of each R15 joint's Transform. Slumped: the pelvis
-- rolled back 11, the chest 6 more (21 from upright, on the backrest), the head back 12, turned 20 and dropped 24 to
-- one side (23 from the chest's line), the arms hanging with the hands in the lap (on the thighs), the thighs level,
-- the shins near upright, the feet flat on the floor a little apart.
BankClerk.Pose = {
	Root = { 11.4, 4.7, 3.9 },
	Waist = { 5.7, 0.8, 8 },
	Neck = { 11.5, -20.2, 24.3 },
	RightShoulder = { -3.3, 1, -3.3 },
	RightElbow = { 56.9, 2.2, 0 },
	RightWrist = { 3.8, -5.1, -8.3 },
	LeftShoulder = { -14.8, -0.4, 3.3 },
	LeftElbow = { 63.8, -1.7, 0 },
	LeftWrist = { 3.6, 2.2, -12.8 },
	RightHip = { 79.5, -5, 15 },
	RightKnee = { -93.8, 0, 0 },
	RightAnkle = { 6.4, 0, -1.8 },
	LeftHip = { 85, 5.3, -18.6 },
	LeftKnee = { -101.1, 0, 0 },
	LeftAnkle = { 8.4, 0, -7.4 },
} :: { [string]: { number } }

---------------------------------------------------------------------------------------------------------------------
-- Asleep: breathing, a bubble at his mouth, Zs over his head
---------------------------------------------------------------------------------------------------------------------
-- The user (2026-11-21, after playing): "also the sleeping guy in the bank add a little breathing animation, a bubble
-- coming out of his mouth and z z z 's over his head too", and then: "dont make the sound too far but make the sfx
-- "15933851743" loop when the guy is sleeping". Drawn by each client for itself while its camera is near him
-- (Controllers/BankClerkController); everything is a function of the clock through the functions below, so it looks
-- the same at any frame rate. WHOSE NUMBERS: Near / Far, the 4 s breath, the travel limits, the bubble's 104 px disc
-- look, the sound's id / volume / 6 / 30 are the coordinator's (v5b: from edit-mode stills of v5; the sound from the
-- user's words); the bubble's radius range is the coordinator's suggestion (0.10 .. 0.40), kept; every other number is
-- the builder's (the agent that wrote this, 2026-11-21), measured as each line says.
BankClerk.Sleep = {
	Enabled = true, -- false = no breathing, bubble, Zs or sound: the frozen clerk exactly as before
	Near = 48, -- (coordinator) studs from his head: the camera nearer = drawn every frame (the lobby and the porch)
	Far = 54, -- (coordinator) ...and farther = stopped, back at rest (6 studs apart: no flutter at the edge)

	-- The snore: one looped Sound in his Head (3D), playing exactly while the rest is drawn. Its loudness, measured in
	-- edit mode (GetWaveformAsync, 48 kHz, split below 400 Hz / 400 Hz .. 4 kHz / above 4 kHz): three snores to a play,
	-- each a voiced part (strong under 400 Hz, a 164 Hz rumble in the second: the snore IN) starting at 0.30 / 2.10 /
	-- 4.00 s, then a breathy part (mid and high hiss with a ~10 Hz flutter: the breath OUT) starting at 0.80 / 2.55 /
	-- 4.45 s, then quiet; silent 4.95 s .. the end and 0 .. 0.15 s. The out-breaths start on a steady beat (Length /
	-- Cycles = 1.889 s from 0.711 s: 0.09 / 0.05 / 0.04 s off it), so the breath keeps time with it (Breath.Sync).
	Sound = {
		Enabled = true, -- false = no Sound at all (and the breath keeps Breath.Period)
		Id = 15933851743, -- (the user's) "sleeping sound effect": Audio, free and public on the Creator Store (the coordinator's check)
		Volume = 0.5, -- (coordinator)
		Min = 6, -- (coordinator) studs: full volume within this...
		Max = 30, -- (coordinator) ...and silent from this, Linear between (the desk and most of the lobby, not the street)
		Group = "RoadsterSfx", -- the SoundGroup the settings' SFX volume drives (SettingsController makes it)
		Length = 5.666, -- s, its TimeLength (measured)
		Cycles = 3, -- snores in one play of it (measured, above)
		Turn = 0.711, -- s into it where the first out-breath starts on that beat (measured, above)
		Follow = 0.3, -- s: the time constant the drawn breath closes a gap to the playing sound with (at 0.5 .. 1.5 x its pace)
	},

	Breath = {
		Period = 4, -- (coordinator) s, one breath, when it is not kept with the sound (Sync off, or no Sound)
		Sync = true, -- keep it with the sound: then one breath = Sound.Length / Sound.Cycles = 1.889 s (BankClerk.period)
		In = 0.36, -- share of the breath breathing in (0.68 s with the sound), eased; it ends where the out-snore starts
		Out = 0.46, -- share breathing out (0.87 s: the sound's mean out-part), eased; the rest (0.34 s) he lies still
		-- the breathed-in pose: degrees ADDED to BankClerk.Pose (about X, Y, Z), and for the Waist a lift (4th .. 6th:
		-- studs along the pelvis' X, Y, Z). Travel to meet (the coordinator's second set, after stills): the shoulders'
		-- tops 0.18 .. 0.24 with at least 0.07 of it UP, the head at most 0.26, the hands at most 0.05, the back never
		-- deeper into the backrest, the bubble clear of the chest and arms. A turn about the waist alone can't lift both
		-- shoulders 0.07 inside 0.24 (the pitch moves them 21 % up, 79 % toward the lobby; a roll lifts one and drops the
		-- other), so the chest is also lifted 0.065 along the pelvis (its solid and the pelvis' still overlap 0.08+ round
		-- the waist: measured on both meshes' precise shapes), pitched 4.5 forward, turned 1.5 and rolled 0.75 (the
		-- smallest lift of a search over lift / pitch / turn / roll that keeps the chest's box off the backrest). The Neck
		-- gives back 4 / 1 / 0.5 of it (the head is carried, not swung). The arms were solved on the measured rig
		-- (Levenberg-Marquardt: each hand box's 8 corners kept where the frozen pose has them): the hands stay on the lap.
		Pose = {
			Waist = { -4.5, -1.5, 0.75, 0, 0.065, 0 },
			Neck = { 4, 1, -0.5 },
			LeftShoulder = { -1.321, 1.782, 0.611 },
			LeftElbow = { 1.001, 0, 0 },
			LeftWrist = { 4.932, -1.399, 0.590 },
			RightShoulder = { 1.231, -0.735, -0.970 },
			RightElbow = { -2.109, 0, 0 },
			RightWrist = { 5.388, 1.135, -1.268 },
		} :: { [string]: { number } },
	},

	-- The bubble: grows as he breathes out, shrinks as he breathes in, always touching his LEFT MOUTH CORNER (the lower
	-- one: the head lolls to his left; and the one turned to the lobby and the front door). Where the corner is: read
	-- from the head's own mesh (the "Man Face" head 104250228361467, its file in Studio's content cache: the mouth's
	-- skin rim, deformed to this face, JawDrop 0.3, by the mesh's own FACS data; the mesh checked against the real
	-- head's precise collision surface in Studio: 119 vertices within 0.003 of it), as shares of the head's Size in the
	-- head's frame (x = his right, y = up, z = back: the face looks along -z). Out = the skin's normal round that corner
	-- (35 vertices averaged): the sphere it stands for has its centre at corner + Out x radius. v5b (the coordinator,
	-- from stills: a lit sphere read as a grey marble in the dim lobby): it is DRAWN, as the Zs are: one camera-facing
	-- board at the sphere's near point (centre + toward the camera x radius), unlit, hidden by walls, holding a round
	-- see-through disc with a ring and a glint; the radius is a UIScale on the disc (the board never changes Size).
	Bubble = {
		Attach = Vector3.new(-0.1912, -0.2804, -0.4420),
		Out = Vector3.new(-0.429, -0.032, -0.903),
		Min = 0.10, -- studs, radius at the top of the in-breath
		Max = 0.40, -- studs, radius once breathed out (half his head's width across)
		Step = 0.004, -- studs: the radius is written in steps of this (no write while it holds; a step is 1/3 of a pixel at 20 studs)
		Canvas = 128, -- (coordinator) px, the board's side
		Disc = 104, -- (coordinator) px across at Max: 130 px a stud, so the board is 0.985 studs
		Fill = Color3.fromRGB(226, 236, 255), -- (coordinator) the Zs' pale blue-white
		FillTransparency = 0.55, -- (coordinator) see-through
		Line = Color3.fromRGB(80, 108, 160), -- (coordinator) the Zs' darker blue ring
		LineThickness = 5, -- (coordinator) px
		-- (coordinator) a small white pill in the disc's upper left, tilted
		Glint = { Size = Vector2.new(22, 14), At = Vector2.new(0.30, 0.28), Turn = -35, Color = Color3.new(1, 1, 1), Transparency = 0.05 },
	},

	-- The Zs: three letters "Z", one born a breath (PerBreath: the coordinator's, see there), the first born as
	-- he starts breathing out (First = Breath.In), each living Life breaths (so 2 or 3 are up at once). They rise from
	-- just over the front of his head (From: studs from his head's frozen centre in the bank frame u, y, d = west /
	-- east, up, into the building) in a diagonal trail as seen from the lobby and the front door: up, NORTH (+d, away
	-- from the side his head lolls to) and a little west, never east; they grow, sway, fade in and out; on screen two
	-- shown Zs never overlap (the check measures it from both test cameras). Each: a camera-facing SurfaceGui on its own
	-- unseen part (the game's rule: BillboardGuis jitter), Size studs square, unlit, hidden by walls (not AlwaysOnTop),
	-- the game's display font (UIKit.F.display), a pale fill with a UIStroke the same blue, darker (the user's rule: an
	-- outline is a darker shade of what it goes round), no backdrop.
	Z = {
		Count = 3, -- the letters (parts)
		-- (coordinator, after the breath was tied to the snore: three a breath was one Z every 0.63 s, each up for 1.5 s,
		-- too busy for sleep) ONE Z a snore, each living 2.4 breaths: the same trail and the same spacing between Zs
		-- (1 / 2.4 of the path, as 1/3 of a breath in 0.8 was), a third as fast: one every 1.89 s, up for 4.5 s
		PerBreath = 1, -- born a breath
		First = 0.36, -- phase of the breath the first is born at (= Breath.In: as he starts breathing out)
		Life = 2.4, -- breaths (4.53 s with the sound); at most Count / PerBreath
		From = Vector3.new(-0.45, 1.7, -0.35), -- (u, y, d) from his head's centre: over the hair, in front of his face
		Rise = 3.0, -- studs up over a life, nearly steady (Ease)
		Ease = 0.2, -- the rise's slowing: 1.2 x the mean speed at birth, 0.8 x at the end
		North = 1.5, -- studs north (+d) over a life, steady: the trail's sideways run
		West = 0.25, -- studs west over a life, steady (toward the lobby, never toward the wall behind him)
		Sway = 7, -- degrees each way
		Swings = 0.8, -- sways a life
		Grow = { 0.45, 1 }, -- size at birth and at the end, shares of Size, steady
		FadeIn = 0.18, -- share of the life fading in
		FadeOut = 0.6, -- share of the life it starts fading out at
		Size = 1.28, -- studs, the board at full size (the letter and its outline fill it; the head is 1.5 wide)
		Pixels = 110, -- the board's canvas, px a side (86 px a stud: the letter as big as in v5)
		TextSize = 100, -- px (Roblox's largest)
		Stroke = 8, -- px, the outline (0.08 of the text: the game's titles' share)
		Fill = Color3.fromRGB(226, 236, 255), -- pale blue-white
		Line = Color3.fromRGB(80, 108, 160), -- the fill's hue, darker
		Font = Enum.Font.Michroma, -- UIKit.F.display
		Fade = 0.02, -- transparency written in steps of this (a SurfaceGui redraws its text only when something in it changes)
		Scale = 0.01, -- size written in steps of this (under a pixel from the lobby)
	},
}

---------------------------------------------------------------------------------------------------------------------
-- Pure maths
---------------------------------------------------------------------------------------------------------------------

local RAD = math.rad

export type Link = { name: string, p0: string, p1: string, c0: CFrame, c1: CFrame, motor: boolean }
export type Measure = { root: string, links: { Link }, size: { [string]: Vector3 }, parts: { [string]: BasePart } }

-- a part's key: its name, or "<accessory>.Handle" for an accessory's handle
local function keyOf(p: Instance): string
	local acc = p.Parent
	if acc and acc:IsA("Accessory") then
		return acc.Name .. "." .. p.Name
	end
	return p.Name
end
BankClerk.keyOf = keyOf

-- the rig's joints (Motor6Ds and the accessories' welds) and part sizes, read once it is built and scaled
function BankClerk.measure(model: Model): Measure
	local m: Measure = { root = "HumanoidRootPart", links = {}, size = {}, parts = {} }
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local k = keyOf(d)
			m.size[k] = d.Size
			m.parts[k] = d
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("Weld") then
			local j = d :: any
			if j.Part0 and j.Part1 then
				table.insert(m.links, { name = d.Name, p0 = keyOf(j.Part0), p1 = keyOf(j.Part1), c0 = j.C0, c1 = j.C1, motor = d:IsA("Motor6D") })
			end
		end
	end
	return m
end

-- a joint's Transform: degrees about X, Y, Z (CFrame.Angles order); a 4th to 6th number, when there is one, shifts the
-- joint too (studs along its parent's X, Y, Z: the breath's lift of the chest). Three numbers = a turn only, as always.
local function turnOf(pose: { [string]: { number } }, name: string): CFrame
	local a = pose[name]
	if not a then
		return CFrame.identity
	end
	local turn = CFrame.Angles(RAD(a[1] or 0), RAD(a[2] or 0), RAD(a[3] or 0))
	if a[4] or a[5] or a[6] then
		return CFrame.new(a[4] or 0, a[5] or 0, a[6] or 0) * turn
	end
	return turn
end

-- every part's CFrame with the root at `root`, each joint turned by `pose`: Part1 = Part0 * C0 * Transform * C1^-1
function BankClerk.solve(m: Measure, root: CFrame, pose: { [string]: { number } }): { [string]: CFrame }
	local cf: { [string]: CFrame } = { [m.root] = root }
	local left = table.clone(m.links)
	local progress = true
	while progress and #left > 0 do
		progress = false
		for i = #left, 1, -1 do
			local l = left[i]
			local t = if l.motor then turnOf(pose, l.name) else CFrame.identity
			local a, b = cf[l.p0], cf[l.p1]
			if a and not b then
				cf[l.p1] = a * l.c0 * t * l.c1:Inverse()
				table.remove(left, i)
				progress = true
			elseif b and not a then
				cf[l.p0] = b * l.c1 * t:Inverse() * l.c0:Inverse()
				table.remove(left, i)
				progress = true
			elseif a and b then
				table.remove(left, i)
			end
		end
	end
	return cf
end

-- the seat's frame: at the cushion's top centre, level, looking where the clerk looks
function BankClerk.seatFrame(origin: CFrame): CFrame
	local s = BankClerk.Seat
	local at = origin * Vector3.new(s.u, s.y, -s.d)
	local look = origin:VectorToWorldSpace(Vector3.new(s.look.u, 0, -s.look.d))
	return CFrame.lookAlong(at, look) * CFrame.Angles(0, RAD(s.turn), 0)
end

local function lowestY(cf: CFrame, size: Vector3): number
	return cf.Y - math.abs(cf.RightVector.Y) * size.X / 2 - math.abs(cf.UpVector.Y) * size.Y / 2 - math.abs(cf.LookVector.Y) * size.Z / 2
end

-- the posed body on the seat: every part's world CFrame. `pose` (BankClerk.Pose if left out) turns the joints; the
-- seating always comes from BankClerk.Pose, so another pose that only differs above the waist (breathPose) leaves the
-- pelvis and the legs exactly where the frozen pose has them (the same numbers through the same sums)
function BankClerk.place(m: Measure, origin: CFrame, pose: { [string]: { number } }?): { [string]: CFrame }
	local rel = BankClerk.solve(m, CFrame.identity, BankClerk.Pose)
	local low = math.huge
	for _, k in { "LowerTorso", "LeftUpperLeg", "RightUpperLeg" } do
		local c = rel[k]
		if c then
			low = math.min(low, lowestY(c, m.size[k]))
		end
	end
	local hips = Vector3.zero
	local n = 0
	for _, l in m.links do
		if (l.name == "LeftHip" or l.name == "RightHip") and rel[l.p0] then
			hips += (rel[l.p0] * l.c0).Position
			n += 1
		end
	end
	hips = if n > 0 then hips / n else Vector3.zero
	if low == math.huge then
		low = 0
	end
	local root = BankClerk.seatFrame(origin) * CFrame.new(-hips.X, -low, -hips.Z - BankClerk.Seat.hips)
	local posed = if pose then BankClerk.solve(m, CFrame.identity, pose) else rel
	local out: { [string]: CFrame } = {}
	for k, c in posed do
		out[k] = root * c
	end
	return out
end

-- asleep -------------------------------------------------------------------------------------------------------------

local function ease(t: number): number -- 0 -> 1, flat at both ends
	return (1 - math.cos(math.pi * t)) / 2
end

local function smooth(t: number): number -- 0 -> 1, flat at both ends
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- the breathed-in pose: BankClerk.Pose + Sleep.Breath.Pose
function BankClerk.breathPose(): { [string]: { number } }
	local out: { [string]: { number } } = {}
	for name, a in BankClerk.Pose do
		out[name] = { a[1] or 0, a[2] or 0, a[3] or 0 }
	end
	for name, d in BankClerk.Sleep.Breath.Pose do
		local a = out[name] or { 0, 0, 0 }
		local sum = { a[1] + (d[1] or 0), a[2] + (d[2] or 0), a[3] + (d[3] or 0) }
		if d[4] or d[5] or d[6] then
			sum[4], sum[5], sum[6] = (a[4] or 0) + (d[4] or 0), (a[5] or 0) + (d[5] or 0), (a[6] or 0) + (d[6] or 0)
		end
		out[name] = sum
	end
	return out
end

-- one breath, s: the snore sound's beat when the breath keeps time with it, else Breath.Period
function BankClerk.period(): number
	local S = BankClerk.Sleep
	if S.Breath.Sync and S.Sound.Enabled then
		return S.Sound.Length / S.Sound.Cycles
	end
	return S.Breath.Period
end

-- the breath's phase when the snore sound starts (0 without the sync): its first out-breath on the turn of the breath
function BankClerk.shift(): number
	local S = BankClerk.Sleep
	if S.Breath.Sync and S.Sound.Enabled then
		return S.Breath.In - S.Sound.Turn / BankClerk.period()
	end
	return 0
end

-- breaths since `t` s after the clock's zero (the sound's start, in the game): a whole number + the phase
function BankClerk.breaths(t: number): number
	return t / BankClerk.period() + BankClerk.shift()
end

-- how far in the breath is at phase ph (shares of a breath, any number: taken mod 1): 0 = breathed out (the frozen
-- pose), 1 = full in-breath. In, out, then still until the next one; flat at every turn, the loop included.
function BankClerk.breath(ph: number): number
	local B = BankClerk.Sleep.Breath
	ph %= 1
	if ph < B.In then
		return ease(ph / B.In)
	end
	ph -= B.In
	if ph < B.Out then
		return 1 - ease(ph / B.Out)
	end
	return 0
end

-- the bubble's radius at phase ph: swelling while he breathes out, shrinking while he breathes in (largest once out)
function BankClerk.bubbleRadius(ph: number): number
	local Bu = BankClerk.Sleep.Bubble
	return Bu.Min + (Bu.Max - Bu.Min) * (1 - BankClerk.breath(ph))
end

-- Z number k (1 .. Count) at `b` breaths (BankClerk.breaths): how far through its life it is (0 .. 1, nil while it
-- waits to be born again) and which life this is (an integer). Z k is born every Count / PerBreath breaths, the Zs
-- 1 / PerBreath of a breath apart, the first at phase First.
function BankClerk.zLife(k: number, b: number): (number?, number)
	local Z = BankClerk.Sleep.Z
	local every = Z.Count / Z.PerBreath
	local x = (b - Z.First - (k - 1) / Z.PerBreath) / every
	local n = math.floor(x)
	local age = (x - n) * every
	if age >= Z.Life then
		return nil, n
	end
	return age / Z.Life, n
end

-- a Z at u (0 .. 1 of its life): studs up, north and west of where it starts, its size (a share of Z.Size), how
-- see-through it is (1 at birth and at the end) and its tilt (radians)
function BankClerk.zPath(k: number, u: number): (number, number, number, number, number, number)
	local Z = BankClerk.Sleep.Z
	local up = Z.Rise * (u + Z.Ease * u * (1 - u)) -- (rising its whole life, a little slower at the end)
	local north = Z.North * u
	local west = Z.West * u
	local size = Z.Grow[1] + (Z.Grow[2] - Z.Grow[1]) * u
	local see = 0
	if u < Z.FadeIn then
		see = 1 - smooth(u / Z.FadeIn)
	elseif u > Z.FadeOut then
		see = smooth((u - Z.FadeOut) / (1 - Z.FadeOut))
	end
	local tilt = RAD(Z.Sway) * math.sin(2 * math.pi * (Z.Swings * u + (k - 1) / Z.Count))
	return up, north, west, size, see, tilt
end

return BankClerk
