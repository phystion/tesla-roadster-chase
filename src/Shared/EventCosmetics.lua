--!strict
-- EventCosmetics: what an event's own exclusive prizes need beyond their Config.Cosmetics rows (2026-11-13, the MONEY RUN: "have shared
-- rewards and an exclusive admin abuse wing at the end", and for the top individual reward "A new exclusive paint ... a new moving
-- paint made for this event"; 2026-11-20: "for the final reward make a skin for the client one thats green and then a boost thats
-- green for the group one"). The rows are Paint "AdminGold" (Admin Gold), Wing "AdminWing" (Admin Wing), Paint "AdminGreen" and
-- BoostColor "AdminGreen" (both Admin Green), Paint "AdminPurple" (Admin Purple: both events' paint since ADMIN PURPLE / ADMIN RED
-- 2026-11-28) and Trail "AdminRed" (Admin Red: the MONEY RUN's shared bar's since ADMIN RED 2026-11-28; its look is CosmeticTiers'):
-- Event items like Admin Blue, no price, crate or pass, shown in the garage only to those who own them (Config.ownedOnly); only the
-- event grants them.
--   * IMAGES: the ids of their art, in this ONE place. 0 = not uploaded: every reader falls back (below).
--   * PAINTS: each event paint's two images (keys of Images), by its row's `galaxy`.
--   * WINGS: an event's FIXED wing (a wing row whose `shape` is a key of Wings): its numbers and its build, for both bodies. Visuals /
--     VisualsV2 build it on a car the first time it wears one (WING.fixed) and keep the deck wing shut and hidden meanwhile.
-- Readers of the images: Visuals / VisualsV2 GALAXY.textures (every PAINTS tile: the car's moving tile; "" = the row's plain colour
-- with its door lines), UI/MenuKit.BucketGalaxy (every PAINTS bucket: the shop bucket's paint layer; "" = the plain paint layer in the row's
-- colour), Shared/AdminAbuse/EventConfig (the prizes' pictures on the event's bar and results card).
-- As a PRIZE's picture (an event's bar, its results card):
--   the paint  paintPrize(<its key>) (2026-11-21, both events): its own whole picture (Paints `icon`) once uploaded, else the can +
--              its bucket layer; the shop's own: UI/MenuKit.bucket(parent, size, <the row's colour>, false, <its galaxy>)
--   the wing   the real wing in 3D: UI/ItemPreview.attach(parent, "WingOnly", { WingFinish = "AdminWing" }) (the wing alone, wingModel
--              below) or attach(parent, "Wing", ...) (the car's tail wearing it, as the garage's wing cards); a ViewportFrame each
--   the boost  image("AdminGreenBoostIcon"), a whole picture ("" while it is 0)
--   the trail  image("AdminRedTrailIcon"), a whole picture ("" while it is 0: Shared/AdminAbuse/EventConfig.trailLayers' stand-in;
--              ADMIN RED 2026-11-28)
--   the word   Label, in LabelColor
local EventCosmetics = {}

---------------------------------------------------------------------------------------------
-- THE IMAGES (the user's rule for an upload: to the game's owning group, one at a time, the first checked on roblox.com before any
-- other). After an upload put its id here; nothing else changes.
--   AdminGoldTile    assets/paint/galaxy_admingold_tile.png, 1024 x 1024  ->  NC_TRL_Galaxy_AdminGold
--                    (the tile Admin Gold drifts over its base colour, 9 studs a tile, as every moving paint)
--   AdminGoldBucket  assets/icons/paintbucket/bucket_galaxy_admingold.png, 512 x 512  ->  NC_TRC_Icon_PaintBucket_GalaxyAdminGold
--                    (the shop bucket's paint layer with that tile baked in, drawn untinted over the can 122253967811150)
-- Both made by [UPDATE TREES\admin-abuse\tools\admin_gold_tile.py.
--   AdminGreenTile       assets/paint/galaxy_admingreen_tile.png, 1024 x 1024  ->  NC_TRL_Galaxy_AdminGreen
--   AdminGreenBucket     assets/icons/paintbucket/bucket_galaxy_admingreen.png, 512 x 512  ->  NC_TRC_Icon_PaintBucket_GalaxyAdminGreen
--                        (Admin Green's tile and bucket, as Admin Gold's two)
--   AdminGreenBoostIcon  assets/event/admin_green/boost_green_512.png, 512 x 512  ->  NC_TRC_Icon_AdminGreenBoost
--                        (the green BOOST as a prize's picture: the JETS icon's nozzle with a green flame)
-- These three made by backups/2026-11-20-admin-rewards/tools/admin_green_art.py.
--   AdminGreenPaintIcon  assets/event/admin_green/paint_icon_512.png, 512 x 512  ->  NC_TRC_Icon_AdminGreenPaint
--                        (2026-11-21: the Admin Green paint as a prize's picture in both events; Astra art)
-- ADMIN PURPLE 2026-11-28 (RUN FROM THE CIA's paint since; made by [update 2 tree/map-expansion/fixes/stage_adminpurple/tools/admin_purple_art.py):
--   AdminPurpleTile       assets/paint/galaxy_adminpurple_tile.png, 1024 x 1024  ->  NC_TRL_Galaxy_AdminPurple
--                         (purple storm arcs: the picked assets/paint/next/galaxy_adminviolet_tile.png, byte for byte)
--   AdminPurpleBucket     assets/icons/paintbucket/bucket_galaxy_adminpurple.png, 512 x 512  ->  NC_TRC_Icon_PaintBucket_GalaxyAdminPurple
--   AdminPurplePaintIcon  assets/event/admin_purple/paint_icon_512.png, 512 x 512  ->  NC_TRC_Icon_AdminPurplePaint
--                         (Astra art: Admin Green's can with violet paint and lightning arcs, paint_icon_storm_raw.png; the prize picture in both events)
-- ADMIN RED 2026-11-28 (made by [update 2 tree/map-expansion/fixes/stage_adminpurple/tools/admin_red_art.py):
--   AdminRedTrailIcon     assets/event/admin_red/trail_red_512.png, 512 x 512  ->  NC_TRC_Icon_AdminRedTrail
--                         (the TRAIL tab's Astra icon, its cyans turned red, with the Admin Blue trail's glint in red / white: the
--                         MONEY RUN's group reward as a prize's picture)
---------------------------------------------------------------------------------------------
EventCosmetics.Images = {
	AdminGoldTile = 104824224141695, -- uploaded 2026-11-14 to North & Co. Games (the user checked roblox.com after it: clean)
	AdminGoldBucket = 137674687297765, -- uploaded 2026-11-14 to North & Co. Games
	-- The Admin Wing as a prize's picture (user, 2026-11-14: "add an icon for the end thats astra generated"): Astra art after the
	-- garage's WING icon, the wing in carbon and gold (assets/event/money_run/admin_wing_512.png -> NC_TRC_Icon_AdminWing).
	-- 0 = not uploaded: the event's bar and results draw the real wing in 3D instead (ItemPreview "WingOnly").
	AdminWingIcon = 97170563933629, -- uploaded 2026-11-14 to North & Co. Games (512 x 512, outline 0.026 of its width)
	-- Admin Green (2026-11-20)
	AdminGreenTile = 122218318060460, -- uploaded 2026-11-20 (01:4xZ on 11-21) to North & Co. Games (pixels read back = the packed file)
	AdminGreenBucket = 103203950992226, -- uploaded 2026-11-20 (11-21 UTC) to North & Co. Games (512 x 512)
	AdminGreenBoostIcon = 84647059939513, -- uploaded 2026-11-20 (11-21 UTC) to North & Co. Games (512 x 512)
	-- The Admin Green paint as a prize's picture, ONE picture for both events (2026-11-21, user: "change the icon and color too using
	-- astra image", "this goes for both admin abuse", and of RUN FROM THE CIA's last reward: "admin green paint + astra icon for
	-- that"): Astra art, assets/event/admin_green/paint_icon_512.png -> NC_TRC_Icon_AdminGreenPaint. 0 = not uploaded: both events
	-- draw the shop's can with AdminGreenBucket over it (paintPrize, below).
	AdminGreenPaintIcon = 127888263552450, -- uploaded 2026-11-21 to North & Co. Games (512 x 512, outline 0.026 of its width)
	-- ADMIN PURPLE 2026-11-28: 0 = not uploaded. Till then the car wears the row's plain deep violet with its door lines, the shop bucket is
	-- the plain one in that violet, and the run's last circle and results card the shop's can with the plain layer tinted Config.Run.PaintColor.
	AdminPurpleTile = 118256234658334, -- uploaded 2026-11-28 to North & Co. Games (pixels read back = the packed file)
	AdminPurpleBucket = 128605276111470, -- uploaded 2026-11-28 to North & Co. Games (pixels read back = the packed file)
	AdminPurplePaintIcon = 108658962378435, -- uploaded 2026-11-28 to North & Co. Games (pixels read back = the packed file)
	-- ADMIN RED 2026-11-28: 0 = not uploaded: the shared bar's last circle and the results card draw the shop's TRAIL card art with its
	-- ribbons in the trail's red (EventConfig.trailLayers). The trail itself needs no image (it is drawn by CosmeticFxController).
	AdminRedTrailIcon = 105270515690314, -- uploaded 2026-11-28 to North & Co. Games (pixels read back = the packed file)
}

-- "rbxassetid://<id>" for an image above, "" while it is 0 (or unknown).
function EventCosmetics.image(key: string): string
	local id = (EventCosmetics.Images :: any)[key]
	if type(id) == "number" and id > 0 and id == math.floor(id) then
		return "rbxassetid://" .. string.format("%d", id)
	end
	return ""
end

-- Each event paint's images (keys of Images), by its Paint row's `galaxy` (= the row's id for both): tile = the car's moving tile,
-- bucket = its shop bucket's paint layer, icon = its own whole picture as a prize (2026-11-21; none = the can + bucket only).
EventCosmetics.Paints = {
	AdminGold = { tile = "AdminGoldTile", bucket = "AdminGoldBucket" },
	AdminGreen = { tile = "AdminGreenTile", bucket = "AdminGreenBucket", icon = "AdminGreenPaintIcon" },
	AdminPurple = { tile = "AdminPurpleTile", bucket = "AdminPurpleBucket", icon = "AdminPurplePaintIcon" }, -- ADMIN PURPLE 2026-11-28
}

-- The shop's paint can (NC_TRC_Icon_PaintBucket_Body, = UI/MenuKit.Bucket.body): a bucket layer is drawn over it.
EventCosmetics.BucketCan = "rbxassetid://122253967811150"

-- An event paint as a PRIZE's picture, the ONE helper for both Admin Abuse events (2026-11-21: RUN FROM THE CIA's last circle and
-- results card through Shared/AdminAbuse/Config.runPaintLayers, the Money Run's bar and results through EventConfig.paintLayers),
-- bottom to top as { image } rows: its own whole picture (its Paints row's `icon`) once that is uploaded; else the shop's can with
-- its bucket layer (untinted: the layer is the paint's own art) once that is; else nil, and the caller draws its own stand-in.
-- key = its key in Paints.
function EventCosmetics.paintPrize(key: string): { { string } }?
	local p = (EventCosmetics.Paints :: any)[key]
	if type(p) ~= "table" then
		return nil
	end
	local icon = if type(p.icon) == "string" then EventCosmetics.image(p.icon) else ""
	if icon ~= "" then
		return { { icon } }
	end
	local bucket = if type(p.bucket) == "string" then EventCosmetics.image(p.bucket) else ""
	if bucket ~= "" then
		return { { EventCosmetics.BucketCan }, { bucket } }
	end
	return nil
end

-- The word under an exclusive prize wherever one is shown as a reward (the event's bar and results), and its colour for these gold ones
EventCosmetics.Label = "EXCLUSIVE"
EventCosmetics.LabelColor = Color3.fromRGB(255, 214, 110)

---------------------------------------------------------------------------------------------
-- THE ADMIN WING (shape "Admin"): a tall twin-element GT wing. Two carbon planes (a main plane and a steeper flap over its
-- trailing edge, a slot between them, a gold lip along the flap's trailing edge) between two gold endplates with a raked front edge;
-- it hangs from two gold swan necks that rise ahead of the main plane and hook back over it; on each endplate's outer face the admin
-- mark, raised: a black shield with a gold lightning bolt. Real parts only (no SurfaceGui: it shows in ViewportFrames too), one
-- tone per material, no Neon. Every part: smooth, massless, no collision / touch / query, no shadow.
-- MATERIALS (2026-11-13, user: "the wing right now in live game, the material needs to be more realistic"): the car's own, nothing
-- new and nothing uploaded: the three MaterialVariants of MaterialService.RoadsterCar (build/tools/car_materials.lua), each used the
-- way the Roadster already uses it. A variant that is missing falls back to its base material.
--   carbon  the planes: Metal + RE_Carbon (the fine carbon weave, real metalness and roughness maps), the deck wing's own blade
--           (Visuals WING: its colour 40, 43, 50, its reflectance 0.08)
--   gold    the endplates, the necks, the lip and the bolt: Metal + RE_Chrome (polished metal, real metalness), the tail's chrome
--           port rims' treatment in gold; reflectance 0.18 = the body paint's gloss (more and the sky washes the gold pale)
--   enamel  the shield: SmoothPlastic + RE_Paint (the clear coat), the body's own paint treatment (its reflectance 0.18), in black
-- Numbers are in the car's frame (cars face -Z, wheels rest on y 0), studs; angles in degrees, trailing edge up.
--   bodies[<body>]: z = the main plane's leading edge, y = its height there, half = to the endplates' outer faces, neckX = the
--   swan necks. A neck's foot stands on the deck (the body's own top surface there, a little sunk in).
---------------------------------------------------------------------------------------------
EventCosmetics.Wings = {
	Admin = {
		bodies = {
			Roadster = { z = 6.62, y = 4.32, half = 3.62, neckX = 1.65 },
			V2 = { z = 6.12, y = 4.44, half = 3.45, neckX = 1.55 },
		},
		main = { chord = 1.02, thick = 0.12, aoa = 5 },
		-- lap: its leading edge this far ahead of the main plane's trailing edge; gap: the slot between the two
		flap = { chord = 0.5, thick = 0.08, aoa = 24, lap = 0.1, gap = 0.06 },
		lip = { h = 0.06, t = 0.035 },
		-- front / back: past the planes' ends; below / above: past the main plane's leading edge and the lip's top; rake: how far the
		-- front edge leans back toward the bottom; inset: how far the planes' ends sit inside the plate
		plate = { thick = 0.07, front = 0.2, back = 0.16, below = 0.46, above = 0.16, rake = 0.46, inset = 0.015 },
		-- the shoulder stands `ahead` of the leading edge and `up` over it; the foot `rake` behind the shoulder, `sink` under the
		-- deck; the neck comes down on the main plane's top at `at` of its chord
		neck = { ahead = 0.36, up = 0.38, rake = 0.34, sink = 0.12, at = 0.42, riser = { w = 0.12, d = 0.3 }, hook = { w = 0.08, d = 0.16 }, elbow = { w = 0.14, d = 0.31 } },
		-- the mark on each endplate (z, y from the plate's own middle): the shield w wide and h tall, its straight part `body` tall,
		-- t proud of the plate; the bolt on it, bh tall and bw wide each half, leaning `lean`, bt proud of the shield
		mark = { w = 0.62, h = 0.78, body = 0.44, t = 0.03, bh = 0.52, bw = 0.145, bstep = 0.035, lean = 14, bt = 0.02, up = 0.04, sink = 0.005 },
		carbon = { color = Color3.fromRGB(40, 43, 50), material = Enum.Material.Metal, variant = "RE_Carbon", reflectance = 0.08 },
		gold = { color = Color3.fromRGB(232, 178, 52), material = Enum.Material.Metal, variant = "RE_Chrome", reflectance = 0.18 },
		enamel = { color = Color3.fromRGB(14, 15, 18), material = Enum.Material.SmoothPlastic, variant = "RE_Paint", reflectance = 0.18 },
	},
}

-- The fixed wing a look asks for (a key of Wings), or nil. wingId = the look's Wing (Config.lookAttributes: the row's shape; a raw
-- equipped table: the row's id), finish = its WingFinish (the row's id).
function EventCosmetics.wingShape(wingId: any, finish: any, Config: any?): string?
	local W = EventCosmetics.Wings :: any
	if type(wingId) == "string" and W[wingId] ~= nil then
		return wingId
	end
	local find = if type(Config) == "table" then Config.findCosmetic else nil
	if type(find) == "function" then
		local item = (if type(finish) == "string" then find("Wing", finish) else nil) or (if type(wingId) == "string" then find("Wing", wingId) else nil)
		local shape = if type(item) == "table" then item.shape else nil
		if type(shape) == "string" and W[shape] ~= nil then
			return shape
		end
	end
	return nil
end

-- A wing's parts as plain rows { name, class, shape?, size, cf (car frame), color, material, variant, reflectance }: no Instances (checks
-- read these). body = "Roadster" | "V2"; deckY(x, z) = the body's top surface (RoadsterGeometry.edgeY).
function EventCosmetics.wingSpecs(shape: string, body: string, deckY: (number, number) -> number): { any }
	local S = (EventCosmetics.Wings :: any)[shape]
	assert(S, "no event wing " .. tostring(shape))
	local B = S.bodies[body] or S.bodies.Roadster
	local V3, CF = Vector3.new, CFrame.new
	local out: { any } = {}
	local function add(name: string, tone: any, size: Vector3, cf: CFrame, class: string?, partShape: Enum.PartType?)
		table.insert(out, { name = name, class = class or "Part", shape = partShape, size = size, cf = cf, color = tone.color, material = tone.material, variant = tone.variant, reflectance = tone.reflectance })
	end
	-- the side view: a point is { z, y }
	local function pt(z: number, y: number): any
		return { z = z, y = y }
	end
	local function along(p: any, dir: any, d: number): any
		return pt(p.z + dir.z * d, p.y + dir.y * d)
	end
	local function unit(a: any, b: any): (any, number)
		local dz, dy = b.z - a.z, b.y - a.y
		local len = math.sqrt(dz * dz + dy * dy)
		return pt(dz / len, dy / len), len
	end
	-- a bar w wide (across the car) and d deep whose middle line runs from a to b in the side view, centred at x
	local function beam(name: string, tone: any, x: number, w: number, a: any, b: any, d: number)
		local u, len = unit(a, b)
		local vZ = V3(0, u.y, u.z)
		add(name, tone, V3(w, d, len), CFrame.fromMatrix(V3(x, (a.y + b.y) / 2, (a.z + b.z) / 2), V3(1, 0, 0), V3(0, vZ.Z, -vZ.Y), vZ))
	end
	-- a round bar across the car (its axis along x)
	local function round(name: string, tone: any, x: number, w: number, p: any, dia: number)
		add(name, tone, V3(w, dia, dia), CF(x, p.y, p.z), "Part", Enum.PartType.Cylinder)
	end
	-- a right triangle `thick` across the car, centred at x: f = its right angle, e and r = the other two corners (the WedgePart's
	-- thin edge at e, its full face from f to r)
	local function wedge(name: string, tone: any, x: number, thick: number, e: any, f: any, r: any)
		local zu, base = unit(e, f)
		local yu, tall = unit(f, r)
		local zv, yv = V3(0, zu.y, zu.z), V3(0, yu.y, yu.z)
		add(name, tone, V3(thick, tall, base), CFrame.fromMatrix(V3(x, (e.y + r.y) / 2, (e.z + r.z) / 2), yv:Cross(zv), yv, zv), "WedgePart")
	end

	local M, F, P, N, K = S.main, S.flap, S.plate, S.neck, S.mark
	local carbon, gold, enamel = S.carbon, S.gold, S.enamel
	local span = 2 * (B.half - P.thick + P.inset) -- the planes, tip to tip (their ends inside the plates)

	-- the main plane: a rounded leading edge and the plane behind it
	local a1 = math.rad(M.aoa)
	local c1, n1 = pt(math.cos(a1), math.sin(a1)), pt(-math.sin(a1), math.cos(a1))
	local d1 = M.thick + 0.02
	local L = pt(B.z, B.y)
	local T1 = along(L, c1, M.chord - d1 / 2)
	round("WingAdminPlane", carbon, 0, span - 0.01, L, d1)
	beam("WingAdminPlane", carbon, 0, span, L, T1, M.thick)

	-- the flap: over the main plane's trailing edge, steeper, a slot between them; a gold lip on its trailing edge
	local a2 = math.rad(F.aoa)
	local c2, n2 = pt(math.cos(a2), math.sin(a2)), pt(-math.sin(a2), math.cos(a2))
	local d2 = F.thick + 0.015
	local F0 = along(along(T1, c1, -F.lap), n1, M.thick / 2 + F.gap + d2 / 2)
	local T2 = along(F0, c2, F.chord - d2 / 2)
	round("WingAdminFlap", carbon, 0, span - 0.01, F0, d2)
	beam("WingAdminFlap", carbon, 0, span, F0, T2, F.thick)
	local lipAt = along(along(T2, c2, -(S.lip.t / 2 + 0.01)), n2, F.thick / 2 - 0.005)
	beam("WingAdminLip", gold, 0, span - 0.02, lipAt, along(lipAt, n2, S.lip.h), S.lip.t)
	local top = along(lipAt, n2, S.lip.h).y

	-- the endplates: a plate with its front edge raked back toward the bottom (a block and one wedge), and the admin mark on the
	-- outer face (a shield: a block over two wedges; a bolt: two wedges)
	local zA, zB = B.z - d1 / 2 - P.front, T2.z + P.back
	local yb, yt = B.y - P.below, top + P.above
	local zc, yc = (zA + P.rake + zB) / 2, (yb + yt) / 2
	local lean = math.rad(K.lean)
	local function boltPt(p: number, q: number): any -- the bolt's own (across, up), leaning, from the shield's middle
		return pt(zc + p * math.cos(lean) + q * math.sin(lean), yc + K.up - p * math.sin(lean) + q * math.cos(lean))
	end
	for _, side in { -1, 1 } do
		local x = side * (B.half - P.thick / 2)
		add("WingAdminPlate", gold, V3(P.thick, yt - yb, zB - zA - P.rake), CF(x, (yb + yt) / 2, (zA + P.rake + zB) / 2))
		wedge("WingAdminPlate", gold, x, P.thick, pt(zA, yt), pt(zA + P.rake, yt), pt(zA + P.rake, yb))
		-- the shield
		local sx = side * (B.half + K.t / 2 - K.sink)
		local sTop, sMid, sTip = yc + K.h / 2, yc + K.h / 2 - K.body, yc - K.h / 2
		add("WingAdminMark", enamel, V3(K.t, K.body, K.w), CF(sx, (sTop + sMid) / 2, zc))
		wedge("WingAdminMark", enamel, sx, K.t, pt(zc - K.w / 2, sMid), pt(zc, sMid), pt(zc, sTip))
		wedge("WingAdminMark", enamel, sx, K.t, pt(zc + K.w / 2, sMid), pt(zc, sMid), pt(zc, sTip))
		-- the bolt: two right triangles meeting on its middle line
		local bx = side * (B.half + K.t - K.sink + K.bt / 2 - K.sink)
		wedge("WingAdminMark", gold, bx, K.bt, boltPt(-K.bw, -K.bstep), boltPt(0, -K.bstep), boltPt(0, K.bh / 2))
		wedge("WingAdminMark", gold, bx, K.bt, boltPt(K.bw, K.bstep), boltPt(0, K.bstep), boltPt(0, -K.bh / 2))
	end

	-- the swan necks: a riser from the deck up ahead of the leading edge, an elbow, a hook back down onto the main plane's top
	local shoulder = pt(B.z - d1 / 2 - N.ahead, B.y + N.up)
	local footZ = shoulder.z + N.rake
	local onPlane = along(along(L, c1, M.chord * N.at), n1, M.thick / 2)
	for _, side in { -1, 1 } do
		local x = side * B.neckX
		local foot = pt(footZ, deckY(B.neckX, footZ) - N.sink)
		beam("WingAdminNeck", gold, x, N.riser.w, foot, shoulder, N.riser.d)
		round("WingAdminNeck", gold, x, N.elbow.w, shoulder, N.elbow.d)
		beam("WingAdminNeck", gold, x, N.hook.w, shoulder, onPlane, N.hook.d)
	end
	return out
end

-- Builds a wing on a car: its parts in `model`, each welded to `root` (C0 = its place in the car's frame). Returns the parts.
function EventCosmetics.buildWing(shape: string, body: string, model: Instance, root: BasePart, deckY: (number, number) -> number): { BasePart }
	local parts: { BasePart } = {}
	for _, s in EventCosmetics.wingSpecs(shape, body, deckY) do
		local p = Instance.new(s.class) :: BasePart
		if s.shape then
			(p :: any).Shape = s.shape
		end
		p.Name = s.name
		p.Size = s.size
		p.Color = s.color
		p.Material = s.material
		p.MaterialVariant = s.variant or "" -- (one of the car's own, MaterialService.RoadsterCar; missing = the base material)
		p.Reflectance = s.reflectance
		-- A new Part has Studs on top and Inlet below: never studs (user rule).
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = root.CFrame * s.cf
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = p
		w.C0 = s.cf
		w.Parent = p
		p.Parent = model
		table.insert(parts, p)
	end
	return parts
end

-- A wing alone, for a picture of it (a ViewportFrame: an event's bar, its results card; UI/ItemPreview "WingOnly"): the same parts
-- as on the Roadster, anchored, in a Model of their own with no car under them. Its PrimaryPart is an invisible root at the car's
-- origin. The necks stand where the Roadster's deck would be (RoadsterGeometry, already loaded for every car).
function EventCosmetics.wingModel(shape: string): Model
	local model = Instance.new("Model")
	model.Name = "EventWing"
	local root = Instance.new("Part")
	root.Name = "ChassisRoot"
	root.Size = Vector3.new(0.4, 0.4, 0.4)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanTouch, root.CanQuery, root.CastShadow = false, false, false, false
	root.Parent = model
	model.PrimaryPart = root
	local Geometry = require(script.Parent:WaitForChild("RoadsterGeometry")) :: any
	for _, p in EventCosmetics.buildWing(shape, "Roadster", model, root, Geometry.edgeY) do
		p.Anchored = true
		local w = p:FindFirstChildOfClass("Weld")
		if w then
			w:Destroy()
		end
	end
	return model
end

return EventCosmetics
