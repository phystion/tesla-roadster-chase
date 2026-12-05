-- build_garage_bank.lua  (2026-11-20 / 11-21, the garage-bank session)
-- Builds, in the main place's edit mode, two walk-in buildings in Workspace.Map.GarageBank:
--   Garage  on Downtown lot 3 (south-middle block, door to the west sidewalk of the street at x -147): the Creator Store
--           "Garage" room (13771621700, kept as ServerStorage.ToolboxProps.GarageRoom; 0 scripts) scaled 0.9 and turned so its
--           open side faces the street, closed by a front wall, a roof, lights, and collision.
--   Bank    on Downtown lot 2 (the corner at x -392 / z 112): the Admin Abuse drop film's bank front (DropFilmProps BANK:
--           steps, columns, entablature, pediment, BANK over the doors) on a three-storey body: lobby, a three-lane laser hall,
--           a vault. The lasers and the diamond are drawn by each client (Controllers/BankHeistController, Shared/BankHeist);
--           the world only holds Bank.Heist.Origin (the course's frame: +X east, -Z into the building, Y 0 = the floor).
-- v2 (2026-11-21, user: "why is the bank so small and for the doors can you actually add a transparent door model that matches
-- the theme players can walk through. outside of buildings need to be more detailed like the outside buildings of ofther
-- buildings see their doors too and make it like that"; asked how the bank should grow: "Taller, same lot"):
--   * both outsides are clad in the city's own kit (ServerStorage.MapSource "Modular Building Kit - Modern City": the wall,
--     window, roll-up door, storefront and cornice pieces Downtown's and Uptown's buildings are made of), unscaled;
--   * the bank is three storeys (45 + its cornice) and as wide as the lot (45); its walls and a top roof collide all the way
--     up, so a flying car lands on it and cannot get inside;
--   * every doorway has the kit's glass door (Bldg_Door_A), its glass see-through, colliding with nothing: walked through.
-- The kit's pieces collide with nothing here (their own collision would fill their openings); the walls behind them do.
-- v3 (2026-11-21, user, to the coordinator session: "remove the garage we made, we never needed the garage since i forgot we
-- already have one"): THE GARAGE IS OFF. A rebuild makes the bank alone. Its code stays here for the record; to bring it back
-- set _G.GB_GARAGE = true before an "apply" (the store model is fetched again if ToolboxProps.GarageRoom is gone).
-- v4 (2026-11-21, user: "make door swing open when you get close to it for all doors that are supposed to open. at night
-- the bank is way too brihgt", "in the bank lobby have a person at the desk sleeping"): the three glass doors are tagged
-- SwingDoor and pivoted on their hinges (Controllers/DoorController swings them on each client); the rooms' lamps are
-- down cones that cannot reach outside (B.lamps, downLamp); the desk stands 4.4 out from the east wall for the clerk's
-- chair behind it (the clerk and the chair are drawn by each client: Shared/BankClerk, Controllers/BankClerkController).
-- v7 (2026-11-21, user, playing in the bank: "inside the bank in the lobby make the door instead a vault door that opens"):
-- the lobby's inner door (Doors.HallDoor, into the laser hall) is a round steel VAULT DOOR built by parts (`vaultDoor`,
-- its numbers in B.vaultDoor): a disc 10.8 across on the lobby face of the wall, a brass hand wheel, bolt bars on its
-- back, two hinges on the west side, in a steel frame ring on the wall (Inside.HallDoorFrame, which does not swing). It
-- is a SwingDoor of kind "Vault" (attribute DoorKind; Shared/DoorConfig.Kinds): it only ever swings INTO the lobby and
-- comes to rest along the lobby's west wall. FrontDoor and VaultDoor (the vault room's glass door) are as they were.
-- v8b (2026-11-21, user: "make sure to add the quests, and banks/stores in each city ive said it many times"; "make it
-- vary per city so 1 bank, and 1-3 stores per city"): ONE BUILDER, A LIST OF BANKS (`B.banks`: id, frame = where its
-- front's middle meets the sidewalk's inner edge + which way the front faces, the folder under Map that holds its `Bank`,
-- its style). Every bank is built by the same `buildBank`, in Downtown's frame (the numbers below: world x = cx + u,
-- z = z0 - d), and a bank that is not Downtown's is then moved WHOLE to its own frame while it is still parented nowhere
-- (`moveRigid`: every part's CFrame and every nested Model's pivot, the three SwingDoors' hinge lines among them;
-- Attachments, lights and the sign's SurfaceGui ride on their parts; Heist.Origin lands exactly on the bank's frame).
-- `buildAt` proves the move by numbers at every build (each part and each Model pivot, in the bank's frame against what
-- it was in Downtown's: 0.002 studs / 0.0001 of a rotation-matrix entry, or it refuses) and puts the worst in its answer.
--   * Downtown stays Map.GarageBank.Bank, built by the default run exactly as before (no move, no new step).
--   * Any other bank is Map.Banks.<id>.Bank with the same inner tree: its heist frame is Map.Banks.<id>.Bank.Heist.Origin
--     (Shared/BankHeist.Places `path`).
--   * A STYLE per bank (`B.styles`: tones, the kit's brick colour, the sign's letters, text and font, the vault door's
--     metals): colour and text only, the same parts. Downtown's style is today's tables themselves. The gold "$"
--     (B.cashSign) and the hall's dark tone (the beams must read the same everywhere) are the same in every style.
--   * THE GROUND: measured 2026-11-21, Downtown's lot and both new lots are flat terrain at y 0.00 behind a sidewalk whose
--     top is 0.80; every wall, step and floor starts at y -0.2 (0.2 in the ground) and the kit stands on y 0. So a new
--     bank needs no plinth; instead `siteProblems` measures the lot before an apply (B.ground) and refuses a lot that is
--     not like that.
--   TO ADD A BANK: (1) a row in `B.banks` (measure the sidewalk's inner edge; `front` = the unit vector out of the front
--   door); (2) a style in `B.styles`, or an existing one's name; (3) a row in Shared/BankHeist.Places with `path` =
--   { "Map", "Banks", "<id>", "Bank", "Heist", "Origin" } and `mark` = frame * (0, 0, -10); (4) a PLANS row in
--   tools/heist_check.lua; then _G.GB_BANK = "<id>" with "dry", "preview" (tools/place_check.lua on it), "apply".
-- v8c (2026-11-21; the planning session, after the user's "Yes, own courses" for the new banks): THE OPEN SIDE. At
-- Downtown the +u side (east) faces a neighbour's wall 1.7 away, so the cornice ring leaves that straight out. At the
-- new lots that side stands in the open (Jackpot's faces north along the Strip, Coral Key's faces west): a B.banks row
-- with `openSide = true` gets the cornice all the way round: the four pieces the west straight has, turned round, on
-- the east straight (+4 parts: 324 a bank; each such piece carries the attribute OpenSide, and so does the bank's
-- folder, for tools/place_check.lua, which compares every OTHER part with Downtown's). Nothing else changes on that
-- side: no windows, the same plain family-E panels. Downtown's row does not have it: its bank is built as before.
-- Modes (set _G.GB_MODE before running): "apply" (default; throws the old GarageBank away and builds again: the bank, and
-- the garage only with _G.GB_GARAGE = true), "undo" (removes Map.GarageBank), "remove_garage" (takes out only
-- Map.GarageBank.Garage and ServerStorage.ToolboxProps.GarageRoom; the bank is not touched), "dry" (builds nothing, returns
-- the numbers), "vault_preview" (v7: builds ONLY the hall's vault door and its frame ring, where they will stand, into a
-- Model that is parented nowhere, and returns that Model: for checks and stills; nothing in the place is touched and no
-- waypoint is set. Whoever asks for it destroys it).
-- v8b, WHICH BANK: _G.GB_BANK = "<id of a B.banks row>", read ONCE and cleared by this run (so a later run with no
-- GB_BANK is Downtown's again, whatever was set before). Not set, or "downtown": everything above, exactly as before.
-- With another bank's id:
--   "apply"   builds THAT bank only: first the whole bank parented nowhere and proven (so a failed build changes
--             nothing), then, between two waypoints, the old Map.Banks.<id> out and the new one in. REFUSES, with
--             nothing changed, if `siteProblems` finds anything solid or any building in the bank's footprint (it lists
--             what), ground that is not the datum's, or no sidewalk edge at its frame. Never touches Map.GarageBank or
--             another bank.
--   "undo"    removes Map.Banks.<id> only (and Map.Banks itself once it is empty), between two waypoints.
--   "dry"     builds nothing: the bank's frame, folder, style, whether it stands, and what `siteProblems` finds.
--   any other mode is refused (they are Downtown's).
-- "preview" (with any id, "downtown" too): the whole bank at its frame in a Folder that is parented NOWHERE, returned
--   (attribute BankId; its child is `Bank`). Nothing in the place is touched, no waypoint. For tools/place_check.lua
--   (_G.GB_PREVIEW) and stills; whoever asks for it destroys it. An unknown id builds nothing and says so.
-- v9 (2026-11-21, the store robberies: backups/2026-11-20-garage-bank/build_stores.lua builds the stores with THIS
-- file's helpers instead of copies of them): ONE MORE MODE, "lib". It builds nothing, touches nothing in the place,
-- sets no waypoint and reads no _G.GB_BANK's bank: it returns a table of this file's helpers and constants (the
-- names at the "lib" block near the end: part, box, light, downLamp, kitFind, kitPlace, kitRing, glassDoor, ring,
-- frameOf, moveRigid, apart, countsOf, holderOf, siteProblems, B, KIT, Map). Every other mode runs exactly as before.
-- For it `siteProblems` takes an optional second argument: another builder's footprint, ground datum, floor height
-- and where to probe (left out, as every bank call leaves it out: this file's own B.footprint / B.ground / B.floor
-- and the same probe points as before, so a bank's "dry" / "apply" answers are what they were).
-- v10 (2026-11-22, contract Y: "a bank and stores to rob in every city"; user: "i dont see banks or stores in each city
-- either?"): TWO MORE BANKS, `neon` (Neon Harbor, on the map session's kept lot FillNH.NH_166, front WEST onto the avenue
-- WAv3) and `summit` (Summit City, lot FillEW.EW_033, front SOUTH onto the boulevard EWSt5_1), each in its city's own
-- style (B.styles neon: cold dark granite and cyan; summit: pale stone and dark timber). Three new things a B.banks row
-- may carry, none of which any earlier row has (Downtown, jackpot and coral are built exactly as before):
--   lot = { "<folder of Map.MXBuildings>", "<model>" }   the fill building that stands where the bank goes: left out of
--           `siteProblems`' look (an apply moves it, so it is not in the way) and, by the apply, MOVED (never deleted)
--           to ServerStorage.MXRemoved.BankLots with the attributes BankLotParent (where it stood, as v8b's two) and
--           BankLotFor (this bank's id); the bank's "undo" puts back every model there whose BankLotFor is its id. (v8b
--           moved J_025 and C_231 by hand in a take of its own; they have no BankLotFor and nothing here touches them.)
--   ground = { low = , high = }   the terrain band under the bank (Summit City is snow at y -0.22 under the lot, the
--           map session's rays: the datum's band -0.15 .. 0.05 would refuse it)
--   plinth = true   one more part, Body.Plinth: a stone slab under the whole bank, y -0.45 .. 0 over d 0.25 .. 77.45, u
--           +-22.95 (its faces in no other part's plane: its front 0.05 behind the steps' and cheeks'), so on ground that lies under the datum nothing of the bank
--           stands over a gap: its walls, steps and floors go 0.2 into the slab as they go 0.2 into the ground elsewhere,
--           the kit's feet stand on its top. Attribute V10Plinth (tools/place_check.lua leaves it out of the comparison
--           with Downtown's and checks it on its own). Summit's bank: 325 parts.
-- The bank's folder carries GroundLow / GroundHigh / Plinth for tools/place_check.lua.
-- HALO ROBBERY 2026-11-25 (contract S4b; the user saw reports/S4_plan.png: "Yes, build it"): A COPY of
-- backups/2026-11-20-garage-bank/build_garage_bank.lua (v10, Summit's 325 parts: the newest), staged in
-- [update 2 tree/map-expansion/fixes/stage_halo_robbery/build/; the standing file is not touched. ONE MORE BANK, `halo`
-- (HALO CITY, the Double Helix's bank lot: frame (12192, 2.3, -4584), front SOUTH onto Aero East, +u east), and four
-- more things a B.banks row may carry, none of which the five standing rows has (they are built exactly as before):
--   shell = "halo"   THE HALO SHELL (reports/S4_design.md 1.4): the standing bank inside and up to its ground storey,
--           part for part (so its course, walker and checks hold), but NOT the kit's two upper rings, its cornice ring
--           and the classical front (columns, beam, returns, cornice, pediment, medallion); in their place 36 plain parts,
--           EVERY ONE MARKED attribute HaloShell = true (and their folder `Halo`): a glass curtain over the upper storeys
--           (4 panes), 16 fins, 4 storey bands, 4 parapet caps, a canopy over the porch on two slim piers, and THE HALO,
--           one ring lying over the roof (this file's `ring`: one union part) on four masts. No Neon. The bank's folder
--           carries Shell = "halo" (the stage's check/studio/place_check.lua leaves out of its comparison with Downtown's
--           what the shell does not lay and every HaloShell part, and checks those on their own).
--   clientLamps = true   the rooms' eight lamps (B.lamps) are NOT laid: no Light at all in the building (the phone light
--           cap round Halo City); each client makes the same eight (Shared/BankHeist.RoomLamps holds B.lamps' numbers)
--           while it draws the place. The folder carries ClientLamps = true.
--   plinthFoot = y   (with plinth = true) the plinth's foot (Summit's is -0.45): Halo's lot is -0.22 everywhere and its back
--           corner (12167, -4664) dips to -2.47 (the coordinator's measure, 2026-11-25), so its slab reaches -2.7.
--   haloLot = true   what stands on the Double Helix's lot (its paving "Lot", benches, trees: children of
--           Map.MXLand.DistrictH.Pavings / .Benches / .Trees whose box reaches into the footprint, found at run time) is
--           left out of the site look, MOVED by "apply" to ServerStorage.MXRemoved.HaloRobbery.<id> (attribute
--           HaloRobberyParent: where it stood; the apply prints each) and put back by "undo". The look also tests a
--           district sidewalk part by its TRUE SHAPE (its corners, not its box): the sloped wedges west of the lot only
--           touch the footprint's box (the coordinator's measure: "decide by true shape").
-- The "lib" mode also hands those helpers over (haloLotThings, moveHaloThings, restoreHaloThings, trueTouch): the stage's
-- build_stores.lua loads THIS file as its lib, so the shops' rows halo1 / halo2 use the same ones.
-- Run (the halo bank):  _G.GB_BANK = "halo"; _G.GB_MODE = "dry" | "preview" | "apply" | "undo"; loadstring(game:GetService(
--   "HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/build_garage_bank.lua", true), "=build_garage_bank(halo)")()
-- Run:  _G.GB_MODE = "apply"; loadstring(game:GetService("HttpService"):GetAsync(
--          "http://127.0.0.1:58761/backups/2026-11-20-garage-bank/build_garage_bank.lua", true), "=build_garage_bank")()
-- Every part: Anchored, CanTouch off, Smooth surfaces; small parts cast no shadow. Sets its own undo waypoints.

local CHS = game:GetService("ChangeHistoryService")
local SS = game:GetService("ServerStorage")
local MODE = _G.GB_MODE or "apply"
local GARAGE = _G.GB_GARAGE == true -- (v3: off unless asked for)
local BANK = _G.GB_BANK -- (v8b) which bank of B.banks; nil = Downtown's
_G.GB_BANK = nil -- (one run only: an id left over from an earlier run can never send a Downtown run somewhere else)
local Map = workspace:WaitForChild("Map")
local RGB, V3, CF = Color3.fromRGB, Vector3.new, CFrame.new
local MAT = Enum.Material
local UP = V3(0, 1, 0)

local count = 0
local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, tone: any, o: any?): BasePart
	o = o or {}
	local p = Instance.new(o.class or "Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color, p.Material = tone[1], tone[2]
	p.CastShadow = o.shadow == true
	if o.shape then
		(p :: any).Shape = o.shape
	end
	if o.transparency then
		p.Transparency = o.transparency
	end
	if o.collide == false then
		p.CanCollide = false
	end
	if o.query == false then
		p.CanQuery = false
	end
	p.Parent = parent
	count += 1
	return p
end
-- a world box from its extents
local function box(parent, name, x0, x1, y0, y1, z0, z1, tone, o)
	return part(parent, name, CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), V3(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)), tone, o)
end
local function light(parent: BasePart, at: Vector3, range: number, bright: number, color: Color3?)
	local a = Instance.new("Attachment")
	a.Name = "Lamp"
	a.Parent = parent
	a.WorldPosition = at -- (after parenting: set before it, the world position is taken as a local one)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Shadows = range, bright, false
	l.Color = color or RGB(255, 244, 226)
	l.Parent = a
end

---------------------------------------------------------------------------------------------
-- THE CITY'S KIT. A piece's pivot is at its foot, at one end, on its wall's outer face; in the pivot's frame X points out of
-- the building, the piece runs from the pivot toward -Z, its wall is the 1.0 behind the pivot's plane and its trims stand up
-- to 0.4 proud of it. A corner piece is a 7.5 run that turns: its second leg runs 7.5 toward -X from the first one's end.
---------------------------------------------------------------------------------------------
local KIT = SS:WaitForChild("MapSource"):WaitForChild("Modular Building Kit - Modern City"):WaitForChild("Modular Building Kit"):WaitForChild("Modular Building Kit")
local kitCache: { [string]: Model } = {}
-- family "A".."E", a piece of its name, its width (the bounding box's Z in the pivot's frame) and height
local function kitFind(family: string, key: string, width: number, height: number): Model
	local id = family .. "|" .. key .. "|" .. width .. "|" .. height
	if kitCache[id] then
		return kitCache[id]
	end
	for _, m in KIT:WaitForChild("BLDG_" .. family):GetChildren() do
		if m:IsA("Model") and m.Name:find(key, 1, true) then
			local _, size = m:GetBoundingBox()
			if math.abs(size.Y - height) < 0.6 and math.abs(size.Z - width) < 0.6 then
				kitCache[id] = m
				return m
			end
		end
	end
	error("kit piece not found: " .. id)
end
local kitParts = 0
-- pos = the pivot (foot, start of the run, on the wall's outer face); heading = the way the run goes (a unit vector, level)
local function kitPlace(parent: Instance, src: Model, pos: Vector3, heading: Vector3, wallColor: Color3?): Model
	local m = src:Clone()
	local out = V3(-heading.Z, 0, heading.X)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			local isWall = d.Material == MAT.Brick and d:FindFirstChildOfClass("SurfaceAppearance") == nil
			d.CastShadow = isWall
			if isWall and wallColor then
				d.Color = wallColor
			end
			kitParts += 1
			count += 1
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	m:PivotTo(CFrame.fromMatrix(pos, out, UP, -heading))
	m.Parent = parent
	return m
end
-- one level of a rectangle of kit pieces, walked west side southward, south side eastward, east side northward, north side
-- westward. sides = { W, S, E, N }, each a list of { family, key, width } (or { skip = width }); corner = { family, key }.
-- (xw, xe, zn, zs) = the four wall planes; h = the pieces' height (15, or a cap's).
local function kitRing(parent: Instance, y: number, h: number, xw: number, xe: number, zn: number, zs: number, sides: { any }, corner: any, wallColor: Color3?)
	local heads = { V3(0, 0, 1), V3(1, 0, 0), V3(0, 0, -1), V3(-1, 0, 0) }
	local starts = { V3(xw, y, zn + 7.5), V3(xw + 7.5, y, zs), V3(xe, y, zs - 7.5), V3(xe - 7.5, y, zn) }
	for i = 1, 4 do
		local at, head = starts[i], heads[i]
		for _, p in sides[i] do
			if p.skip then
				at += head * p.skip
			else
				local piece = kitPlace(parent, kitFind(p[1], p[2], p[3], h), at, head, wallColor)
				if p.mark then
					piece:SetAttribute(p.mark, true) -- (v8c: a piece only some banks have, e.g. OpenSide)
				end
				at += head * p[3]
			end
		end
		kitPlace(parent, kitFind(corner[1], corner[2], if corner[3] then corner[3] else 7.9, h), at, head, wallColor)
	end
end
-- the kit's glass door, its glass see-through, colliding with nothing: at foot-centre `at`, across the X axis (alongZ = false)
-- or the Z axis (alongZ = true); scale 1 = 4 wide, 7.5 tall
local function glassDoor(parent: Instance, name: string, at: Vector3, alongZ: boolean, scale: number): Model
	local holder = kitFind("C", "Bot_15_Door", 15, 15)
	local src = holder:FindFirstChild("Bldg_Door_A", true)
	assert(src and src:IsA("Model"), "the kit's glass door is missing")
	local m = (src :: Model):Clone()
	m.Name = name
	m:ScaleTo(scale)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			if d.Name:lower():find("glass", 1, true) then
				d.Transparency = 0.6
			end
			count += 1
		end
	end
	local cf, size = m:GetBoundingBox()
	-- the door's leaf lies across its bounding box's wider level axis
	local leafAlongX = size.X > size.Z
	local turn = if leafAlongX == alongZ then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new()
	local want = CF(at + V3(0, size.Y / 2, 0)) * turn
	m:PivotTo(want * cf:ToObjectSpace(m:GetPivot()))
	-- v4 (2026-11-21, user: "make door swing open when you get close to it"): the door is a SwingDoor (Shared/DoorConfig,
	-- Controllers/DoorController: each client swings it by distance). The contract: the model's pivot is its hinge line
	-- (upright, at the leaf's west / north edge), the pivot's LookVector the door's normal, the leaf along the pivot's +X.
	local wide = math.max(size.X, size.Z)
	local hinge = if alongZ then CF(at - V3(0, 0, wide / 2)) * CFrame.Angles(0, -math.pi / 2, 0) else CF(at - V3(wide / 2, 0, 0))
	m.WorldPivot = hinge
	game:GetService("CollectionService"):AddTag(m, "SwingDoor")
	m.Parent = parent
	return m
end
-- a flat ring (a washer): centre cf, its axis cf's Z, radii rIn .. rOut, `deep` along Z (cf's +Z = its front). ONE part:
-- a cylinder less a cylinder (GeometryService: a UnionOperation of 24 sides, 192 triangles; its corners are on the two
-- radii, so its hole is never narrower than rIn x cos(7.5 deg)). Touches nothing, casts no shadow. If the subtraction
-- fails: `sides` boxes round it instead (their inner faces at rIn, their outer corners at rOut, every other one 0.02
-- prouder so the fronts that lap never share a plane); a box wholly under world height `cutY` is left out.
local function ring(parent: Instance, name: string, cf: CFrame, rIn: number, rOut: number, deep: number, tone: any, sides: number, cutY: number?): number
	local function blank(r: number, len: number): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size = V3(len, 2 * r, 2 * r)
		p.CFrame = cf * CFrame.Angles(0, math.pi / 2, 0)
		p.Color, p.Material = tone[1], tone[2]
		return p
	end
	local outer, hole = blank(rOut, deep), blank(rIn, deep + 1)
	local ok, res = pcall(function()
		return game:GetService("GeometryService"):SubtractAsync(outer, { hole }, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
			SplitApart = false,
		})
	end)
	outer:Destroy()
	hole:Destroy()
	local u = if ok and type(res) == "table" then res[1] else nil
	if u and #res == 1 and (u.Position - cf.Position).Magnitude < 0.01 and math.abs(u.Size.Y - 2 * rOut) < 0.02 then
		u.Name = name
		u.Anchored, u.CanCollide, u.CanTouch, u.CanQuery, u.CastShadow = true, false, false, false, false
		u.UsePartColor = true
		u.Color, u.Material = tone[1], tone[2]
		u.SmoothingAngle = 30 -- (its 24 flats shade as one curve; the square edges stay sharp)
		u:SetAttribute("RingInner", rIn)
		u:SetAttribute("RingOuter", rOut)
		u.Parent = parent
		count += 1
		return 1
	end
	if type(res) == "table" then
		for _, x in res do
			x:Destroy()
		end
	end
	local made = 0
	local half = math.pi / sides
	local aOut = rOut * math.cos(half)
	local wide = 2 * aOut * math.tan(half)
	for i = 0, sides - 1 do
		local lift = (i % 2) * 0.02
		local at = cf * CFrame.Angles(0, 0, (i + 0.5) * 2 * half) * CF(0, (rIn + aOut) / 2, lift / 2)
		local size = V3(wide, aOut - rIn, deep + lift)
		local top = at.Position.Y + math.abs(at.RightVector.Y) * size.X / 2 + math.abs(at.UpVector.Y) * size.Y / 2 + math.abs(at.LookVector.Y) * size.Z / 2
		if not cutY or top > cutY then
			part(parent, name, at, size, tone, { collide = false, query = false })
			made += 1
		end
	end
	return made
end
-- v7 (2026-11-21, user: "inside the bank in the lobby make the door instead a vault door that opens"): a round vault door
-- built by parts, a SwingDoor of kind "Vault" (Shared/DoorConfig.Kinds; Controllers/DoorController swings it on each
-- client). `base` = the middle of its doorway on the wall face it hangs on: base's -Z goes INTO the wall (the door's
-- normal), +Z out into the room it swings into, +X along the wall from the hinge side to the far side. V = its numbers
-- (B.vaultDoor). Depths below are w = out from the wall face.
--   Model `name` in `parent` (swings): the leaf and the hinges' moving halves. Its pivot is the hinge line: at the
--     floor, upright, on the main disc's FRONT face, V.hinge.x from the middle; LookVector = base's (into the wall), the
--     leaf along the pivot's +X. Kind "Vault" has Way -1: it swings to the pivot's +Z side, out into the room.
--   Model `name .. "Frame"` in `frameParent` (never moves): the frame ring on the wall and the hinges' wall halves.
-- Every part: anchored, colliding with, touching and queried by nothing, no shadow, one tone each (no textures, lights,
-- Neon or Glass); the depth is real (steps, a hub, a wheel standing off the door, bars standing on the back).
-- Returns the two models.
local function vaultDoor(parent: Instance?, name: string, base: CFrame, V: any, frameParent: Instance?): (Model, Model)
	local T = V.tones
	local door = Instance.new("Model")
	door.Name = name
	local frame = Instance.new("Model")
	frame.Name = name .. "Frame"
	local CYL = { shape = Enum.PartType.Cylinder, collide = false, query = false }
	local BOX = { collide = false, query = false }
	local FACE = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder's axis (its X) along base's Z: a disc facing the room
	local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis upright
	-- a disc facing the room: its middle at (x, y) from the doorway's middle, from depth wa out to wb
	local function disc(to: Instance, n: string, x: number, y: number, wa: number, wb: number, r: number, tone: any)
		part(to, n, base * CF(x, y, (wa + wb) / 2) * FACE, V3(wb - wa, 2 * r, 2 * r), tone, CYL)
	end
	-- the depths, from the wall out: air, the bolt work standing on the plug's back, the plug, the main disc, the front
	local wBack = V.air -- the back hub's back: the deepest the leaf goes
	local wPlug = V.air + V.back.proud -- the plug's back
	local wDisc = wPlug + V.plug.thick -- the main disc's back (in front of the frame ring's face)
	local wFace = wDisc + V.thick -- the main disc's front: the hinge plane
	local F = V.frame
	assert(wDisc >= F.proud + 0.05, "vault door: the main disc would stand in the frame ring")
	assert(V.plug.radius <= F.inner * math.cos(math.pi / 24) - 0.05, "vault door: the plug does not fit the frame ring's hole")
	assert(F.inner >= math.sqrt((V.hole.wide / 2) ^ 2 + (V.hole.tall / 2) ^ 2) / math.cos(math.pi / 24) + 0.05, "vault door: the frame ring would cover a corner of the doorway")

	-- the leaf, back to front
	disc(door, "BackHub", 0, 0, wBack, wPlug + 0.02, V.back.hub, T.gun)
	for i, turn in { math.pi / 4, -math.pi / 4 } do
		-- (two bars across the back = four bolts driven from the hub; their crossing is under the hub, 0.02 prouder)
		part(door, "BoltBar" .. i, base * CF(0, 0, (wBack + 0.02 + wPlug + 0.02) / 2) * CFrame.Angles(0, 0, turn), V3(V.back.long, V.back.wide, wPlug - wBack), T.dark, BOX)
	end
	disc(door, "Plug", 0, 0, wPlug, wDisc, V.plug.radius, T.steel)
	disc(door, "Disc", 0, 0, wDisc, wFace, V.radius, T.steel)
	disc(door, "Boss", 0, 0, wFace, wFace + V.boss.proud, V.boss.radius, T.dark)
	disc(door, "Hub", 0, 0, wFace, wFace + V.hub.proud, V.hub.radius, T.gun)
	local W = V.wheel
	local wWheel = wFace + V.hub.proud - 0.02 - W.deep / 2 -- the wheel's middle: its front 0.02 short of the hub's
	local wheelParts = ring(door, "Wheel", base * CF(0, 0, wWheel), W.radius - W.band, W.radius, W.deep, T.brass, 12)
	for i = 1, W.spokes do
		-- (each a bar right across the wheel, through the hub: two spokes)
		part(door, "Spoke" .. i, base * CF(0, 0, wWheel) * CFrame.Angles(0, 0, math.pi / 2 + (i - 1) * math.pi / W.spokes), V3(2 * W.radius - W.band, W.spoke, W.spoke), T.brass, CYL)
	end
	-- the hinges: two, V.hinge.y above and below the middle. Each a barrel of two knuckles on the hinge line: the half
	-- nearer the middle swings with the leaf, an arm from it lying on the disc's front; the outer half is the wall's, on a
	-- mount that comes out of the wall (the frame ring's rim is clear of it there).
	local H = V.hinge
	for i, s in { -1, 1 } do
		local yMove = s * (H.y - H.gap / 2 - H.tall / 2)
		local yWall = s * (H.y + H.gap / 2 + H.tall / 2)
		part(door, "Knuckle" .. i, base * CF(H.x, yMove, wFace) * UPRIGHT, V3(H.tall, 2 * H.radius, 2 * H.radius), T.gun, CYL)
		part(door, "Arm" .. i, base * CF(H.x + H.arm.long / 2, yMove, wFace + H.arm.thick / 2), V3(H.arm.long, H.arm.tall, H.arm.thick), T.gun, BOX)
		part(frame, "WallKnuckle" .. i, base * CF(H.x, yWall, wFace) * UPRIGHT, V3(H.tall, 2 * H.radius, 2 * H.radius), T.gun, CYL)
		part(frame, "HingeMount" .. i, base * CF(H.x, yWall, H.mount.deep / 2), V3(H.mount.wide, H.mount.tall, H.mount.deep), T.gun, BOX)
	end
	local floorY = base.Position.Y - V.y
	door.WorldPivot = base * CF(H.x, -V.y, wFace)
	door:SetAttribute("DoorKind", "Vault")
	door:SetAttribute("WheelParts", wheelParts) -- (1 = the wheel's rim is one union; more = the boxes it fell back to)
	game:GetService("CollectionService"):AddTag(door, "SwingDoor")

	-- the frame ring on the wall, round the doorway (its lowest part is in the floor, as the leaf's)
	local ringParts = ring(frame, "Ring", base * CF(0, 0, F.proud / 2), F.inner, F.outer, F.proud, T.dark, 16, floorY)
	frame:SetAttribute("RingParts", ringParts)
	frame:SetAttribute("Inner", F.inner)
	frame:SetAttribute("Outer", F.outer)
	frame:SetAttribute("Proud", F.proud)
	door.Parent = parent
	frame.Parent = frameParent
	return door, frame
end
-- a lamp in the ceiling that shines straight down in a cone (no shadows). v4 (2026-11-21, user: "at night the bank is way
-- too brihgt"): the rooms' lamps were PointLights of range 26-30 with no shadows, so they shone through the walls onto the
-- porch, the stone front, the west side and the sidewalk; unseen in sunlight, glaring under the night look (exposure
-- 1.25). A down cone narrow enough never to reach a wall's outer face above the ground cannot leak, whatever its range
-- (tools/place_check.lua proves it for every lamp).
local function downLamp(parent: BasePart, at: Vector3, angle: number, range: number, bright: number, color: Color3?)
	local a = Instance.new("Attachment")
	a.Name = "Lamp"
	a.Parent = parent
	a.WorldCFrame = CF(at)
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle, l.Range, l.Brightness, l.Shadows = angle, range, bright, false
	l.Color = color or RGB(255, 244, 226)
	l.Parent = a
end

---------------------------------------------------------------------------------------------
-- GARAGE
---------------------------------------------------------------------------------------------
local G = {
	scale = 0.9,
	front = -126, -- world x of the room's open side (the street side)
	zc = 290.4, -- world z of the room's middle
	bottom = -0.59, -- world y of the room mesh's underside (its floor's top is 1.44 above: 0.85, the sidewalk's 0.8)
	floor = 0.85,
	room = V3(64.117, 17.144, 40.589), -- the store room mesh, unscaled (x, y, z)
	drop = { "Camry_body", "car_wheel" }, -- the car on the lift is not the game's: out (name prefixes)
	-- the front, north to south, in the kit (60 long, about the room's middle): two roll-up doors (closed), the storefront
	-- with the glass door, a window
	face = { { "E", "Bot_15_GarageDoor", 15 }, { "E", "Bot_15_GarageDoor", 15 }, { "C", "Bot_15_Door", 15 }, { "C", "Bot_15_Window", 15 } },
	cap = { { "A", "Cap_30", 30 }, { "A", "Cap_30", 30 } },
	brick = RGB(124, 92, 70), -- the kit's own
	tones = {
		wall = { RGB(165, 166, 170), MAT.Concrete },
		roof = { RGB(96, 100, 106), MAT.Metal },
		path = { RGB(142, 146, 152), MAT.Concrete },
		core = { RGB(60, 62, 66), MAT.SmoothPlastic },
	},
}

local function buildGarage(root: Instance)
	local src = SS.ToolboxProps:FindFirstChild("GarageRoom")
	if not src then
		-- (v3: taken out with the garage; fetched again as it was first put in: 0 scripts kept, its joints removed)
		src = game:GetObjects("rbxassetid://13771621700")[1]
		assert(src, "the Creator Store garage (13771621700) could not be loaded")
		for _, d in src:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") then
				d:Destroy()
			end
		end
		for _, d in src:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanTouch, d.CanCollide, d.CanQuery, d.CastShadow, d.Massless = true, false, false, false, false, true
			end
		end
		src.Name = "GarageRoom"
		src:SetAttribute("AssetId", 13771621700)
		src:SetAttribute("Source", "Creator Store 'Garage' by 5mbag; 0 scripts; joints removed")
		src.Parent = SS.ToolboxProps
	end
	local model = Instance.new("Model")
	model.Name = "Garage"
	local s = G.scale
	local L, H, D = G.room.X * s, G.room.Y * s, G.room.Z * s -- along world z, y, x
	local x0, x1 = G.front, G.front + D
	local z0, z1 = G.zc - L / 2, G.zc + L / 2
	local top = G.bottom + H
	local T = G.tones

	-- the store room and its furniture
	local props = src:Clone()
	props.Name = "Props"
	for _, d in props:GetChildren() do
		for _, pre in G.drop do
			if d.Name:sub(1, #pre) == pre then
				d:Destroy()
				break
			end
		end
	end
	props:ScaleTo(s)
	local room: BasePart? = nil
	for _, d in props:GetChildren() do
		if d.Name:sub(1, 4) == "room" then
			room = d :: BasePart
		end
	end
	assert(room, "the room mesh is missing")
	local target = CF((x0 + x1) / 2, G.bottom + H / 2, G.zc) * CFrame.Angles(0, math.pi / 2, 0)
	local move = target * (room :: BasePart).CFrame:Inverse()
	for _, d in props:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = move * d.CFrame
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			count += 1
		end
	end
	props.Parent = model

	-- the outside: the kit along the front (its foot at the floor's height, on a plinth), its cornice
	local wx0, wx1 = x0 - 1.2, x0 -- the wall behind the kit
	local plane = wx0 - 1.0 -- the kit's wall plane (its wall fills plane .. wx0)
	local fz0 = G.zc - 30
	local face = Instance.new("Folder")
	face.Name = "Face"
	face.Parent = model
	local at = V3(plane, G.floor, fz0)
	local south = V3(0, 0, 1)
	local doorModel: Model? = nil
	for _, p in G.face do
		local m = kitPlace(face, kitFind(p[1], p[2], p[3], 15), at, south, G.brick)
		doorModel = doorModel or m:FindFirstChild("Bldg_Door_A", true) :: Model?
		at += south * p[3]
	end
	at = V3(plane, G.floor + 15, fz0)
	for _, p in G.cap do
		kitPlace(face, kitFind(p[1], p[2], p[3], 2.5), at, south, G.brick)
		at += south * p[3]
	end
	assert(doorModel, "the storefront's glass door is missing")
	local dz0, dz1, dtop = math.huge, -math.huge, -math.huge
	for _, d in (doorModel :: Model):GetDescendants() do
		if d:IsA("BasePart") then
			-- (the door stands across the street's line: its width is along world z)
			local half = math.max(d.Size.X, d.Size.Z) / 2
			dz0, dz1 = math.min(dz0, d.Position.Z - half), math.max(dz1, d.Position.Z + half)
			dtop = math.max(dtop, d.Position.Y + d.Size.Y / 2)
			if d.Name:lower():find("glass", 1, true) then
				d.Transparency = 0.6
			end
		end
	end

	-- the shell: the wall behind the kit with the doorway, a plinth under the kit, a roof, a path from the sidewalk
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	shell.Parent = model
	local wz0, wz1 = fz0, fz0 + 60
	box(shell, "FrontA", wx0, wx1, -0.2, top, wz0, dz0, T.wall)
	box(shell, "FrontHead", wx0, wx1, dtop, top, dz0, dz1, T.wall)
	box(shell, "FrontB", wx0, wx1, -0.2, top, dz1, wz1, T.wall)
	box(shell, "Plinth", plane - 0.4, wx0, -0.2, G.floor, wz0, wz1, T.path)
	box(shell, "Path", -132, plane - 0.4, -0.2, G.floor, dz0, dz1, T.path)
	box(shell, "Sill", wx0, x0, -0.2, G.floor, dz0, dz1, T.path)
	local roof = box(shell, "Roof", wx0, x1 + 0.3, top, top + 1, z0 - 0.55, z1 + 0.55, T.roof, { shadow = true })
	for _, z in { G.zc - 19, G.zc, G.zc + 19 } do
		light(roof, V3((x0 + x1) / 2, top - 3.5, z), 38, 1.2)
	end

	-- collision. The store meshes collide with nothing (their collision is one box each). The floor and the three mesh walls
	-- get an opaque core hidden inside them (so the camera stops at the walls too); the furniture gets unseen boxes.
	local col = Instance.new("Folder")
	col.Name = "Collision"
	col.Parent = model
	box(col, "Floor", x0, x1, G.floor - 1.03, G.floor - 0.03, z0, z1, T.core)
	box(col, "WallN", x0, x1, G.floor - 0.5, top, z0 + 0.6, z0 + 1.0, T.core)
	box(col, "WallS", x0, x1, G.floor - 0.5, top, z1 - 1.0, z1 - 0.6, T.core)
	box(col, "WallE", x1 - 1.0, x1 - 0.6, G.floor - 0.5, top, z0 + 0.6, z1 - 0.6, T.core)
	local xc = (x0 + x1) / 2
	-- model-local (mx, mz) of the unscaled room -> world: x = xc + s * mz, z = zc - s * mx
	local function fx(mz: number): number
		return xc + s * mz
	end
	local function fz(mx: number): number
		return G.zc - s * mx
	end
	local unseen = { transparency = 1, query = false }
	box(col, "Benches", fx(13.6), x1 - 1.0, G.floor, G.floor + 6.2, fz(30.4), fz(-17), T.core, unseen)
	box(col, "Barrels", fx(-19.1), fx(-12.4), G.floor, G.floor + 3.4, fz(-26.9), fz(-30.2), T.core, unseen)
	box(col, "Stairs", fx(-5), fx(9.5), G.floor, top, fz(-24), z1 - 1.0, T.core, unseen)
	box(col, "ToolTable", fx(-10.9), fx(-6.5), G.floor, G.floor + 3.2, fz(27.6), fz(23.2), T.core, unseen)
	for i, pt in { { 3.1, -5.3 }, { 3.1, 5.7 }, { 24.2, -5.3 }, { 24.2, 5.7 } } do
		box(col, "LiftPost" .. i, fx(pt[2]) - 0.8, fx(pt[2]) + 0.8, G.floor, top, fz(pt[1]) - 0.6, fz(pt[1]) + 0.6, T.core, unseen)
	end
	model:SetAttribute("AssetId", 13771621700)
	model:SetAttribute("DoorZ", (dz0 + dz1) / 2)
	model.Parent = root
	return { x0 = plane - 0.4, x1 = x1, z0 = wz0, z1 = wz1, top = G.floor + 17.5, door = { dz0, dz1, dtop } }
end

---------------------------------------------------------------------------------------------
-- BANK. Local frame: u = east of the middle (world x = cx + u), d = into the building, north (world z = z0 - d), y = world y.
---------------------------------------------------------------------------------------------
local B = {
	cx = -368.5, z0 = 112, -- the middle of the front, at the south sidewalk's edge
	floor = 2.3, -- three 0.5 risers up from the sidewalk (0.8)
	top = 16.6, -- the rooms' ceiling (the film's wall top)
	high = 45, -- the body's top: three storeys of the kit
	-- the kit's wall planes: 45 wide, 67.5 deep (multiples of 7.5), round the walls below
	kit = { u = 22.5, d0 = 9.5, d1 = 77 },
	stoneBrick = RGB(206, 196, 178), -- the kit's brick in the bank's stone colour
	tones = {
		stone = { RGB(232, 227, 214), MAT.Marble },
		wall = { RGB(212, 204, 188), MAT.Concrete },
		roof = { RGB(116, 118, 122), MAT.Concrete }, -- (the film's was Slate; its underside is the ceiling here)
		brass = { RGB(214, 170, 78), MAT.Metal },
		glass = { RGB(34, 42, 50), MAT.Glass },
		sign = { RGB(20, 44, 34), MAT.SmoothPlastic },
		floor = { RGB(188, 182, 170), MAT.Marble },
		hall = { RGB(58, 60, 66), MAT.Concrete }, -- the laser hall and the vault: dark, so the beams read
	},
	gold = RGB(236, 198, 104),
	-- the ceiling lamps (v4): u, d, the cone's whole angle, range, brightness. The widest angle that keeps the cone's foot
	-- inside the nearest wall plane at ground level: atan((distance to that plane) / 16.6) x 2, less a little.
	-- v7: the gold "$" on the lobby's north wall (bank frame; d = the wall face it hangs on). This session's numbers.
	cashSign = { u = 2, y = 8, d = 34, tall = 6, air = 0.03, color = RGB(255, 200, 60), reflectance = 0.12 },
	lamps = {
		{ u = -9.75, d = 23.25, angle = 74, range = 26, bright = 1.6 }, -- the lobby (12.75 from the west plane)
		{ u = 9.75, d = 23.25, angle = 74, range = 26, bright = 1.6 },
		{ u = 16.5, d = 23, angle = 38, range = 22, bright = 1.2 }, -- over the desk's staff side: the sleeping clerk (6 from the east plane)
		{ u = -13.25, d = 48.5, angle = 58, range = 26, bright = 0.9, cool = true }, -- the three lanes (9.25 from a side plane)
		{ u = 0, d = 48.5, angle = 58, range = 26, bright = 0.9, cool = true },
		{ u = 13.25, d = 48.5, angle = 58, range = 26, bright = 0.9, cool = true },
		{ u = -8, d = 68.5, angle = 54, range = 26, bright = 1.3, cool = true }, -- the vault: over the diamond (8.5 from the north plane)
		{ u = 8, d = 68.5, angle = 54, range = 26, bright = 0.9, cool = true }, -- and by its door
	},
	columns = { -13.5, -4.5, 4.5, 13.5 },
	columnD = 5.2,
	-- v7: the hall's VAULT DOOR (`vaultDoor`), on the LOBBY face of the lobby's north wall. Bank frame; y = above the floor.
	-- WHOSE: u, y, d, radius, the hinge on the west, the frame's outer 5.9 and the ring standing proud are the planning
	-- session's; the rest are the builder's (the agent that wrote this), fitted to two walls that do not move: the
	-- lobby's west wall (u -19.5) and "2 clear of the doorway's west side" (u -18). Open 92 degrees the leaf lies between
	-- them, so the whole stack (bolt work 0.12 + plug 0.13 + disc 0.45 + hub 0.36 = 1.06) must fit in 1.5 less the lean of
	-- the 2 degrees past square: hence the low relief, and the hinge line at u -18.8 (the plan said about -19.15: from
	-- there the disc's far rim is 0.04 inside the west wall at 92 degrees).
	vaultDoor = {
		u = -13.5, y = 4.5, d = 34, -- the doorway's middle, on the wall face the door hangs on
		hole = { wide = 5, tall = 9 }, -- the doorway (for the frame's own check: its corners are 5.15 from the middle)
		air = 0.03, -- between the leaf's back and the wall face
		radius = 5.4, thick = 0.45, -- the main disc (its lowest 0.9 is in the floor)
		plug = { radius = 5.15, thick = 0.13 }, -- the step on its back that sits in the frame ring's hole
		back = { proud = 0.12, hub = 0.95, long = 10, wide = 0.6 }, -- the bolt work on the plug's back: a hub and two bars
		boss = { radius = 3.7, proud = 0.08 }, -- the raised plate on the front
		hub = { radius = 0.65, proud = 0.36 }, -- the wheel's hub, from the disc's front
		wheel = { radius = 1.7, band = 0.3, deep = 0.14, spokes = 3, spoke = 0.12 }, -- brass; 3 bars = 6 spokes
		hinge = {
			x = -5.3, -- the hinge line from the middle: u -18.8, on the disc's front face (d 33.27)
			y = 3.3, -- each hinge's split, above and below the middle
			radius = 0.24, tall = 0.49, gap = 0.02, -- a knuckle
			arm = { long = 2.7, tall = 0.44, thick = 0.16 },
			mount = { wide = 0.4, tall = 0.46, deep = 0.7 },
		},
		frame = { inner = 5.3, outer = 5.9, proud = 0.2 }, -- the ring on the wall (inner: 5.2 or more, the plan's)
		tones = { -- three steels (+ the bank's brass, set below)
			steel = { RGB(168, 172, 178), MAT.Metal }, -- the disc and its plug
			dark = { RGB(96, 100, 108), MAT.Metal }, -- the frame ring, the boss, the bolt bars
			gun = { RGB(58, 61, 66), MAT.Metal }, -- the hubs and the hinges
		},
	},
}
B.vaultDoor.tones.brass = B.tones.brass -- (the hand wheel: the pediment medallion's brass)

---------------------------------------------------------------------------------------------
-- v8b: THE STYLES (one row a look; colour and text only, never a part more or less). A style's whole look is its one
-- table here. What each tone paints (buildBank):
--   tones.stone   the steps, porch, cheeks, columns, entablature, pediment, the stone face round the front door, sills
--   tones.wall    the body's walls (the lobby's own walls are their inner faces) and the lobby's north wall
--   tones.roof    the rooms' ceiling and the top roof
--   tones.brass   the pediment's medallion and the vault door's hand wheel
--   tones.glass   the two tall windows of the stone face
--   tones.sign    the plate over the front door; `letters` = its word's colour, `sign` = the word and its font
--   tones.floor   the lobby's floor
--   tones.hall    the laser hall's and the vault's floor and walls: THE SAME IN EVERY STYLE (dark, so the red beams read
--                 the same in every bank: the course must be as fair in one city as in another)
--   brick         the kit's wall panels (every plain Brick part of a kit piece)
--   vault         the hall's vault door: steel = the disc and its plug; dark = the frame ring, the boss, the bolt bars;
--                 gun = the hubs and the hinges (its brass = tones.brass, filled in below)
-- The gold "$" in the lobby (B.cashSign) is the same gold in every style. Materials are Downtown's in every style.
--   downtown  today's tables themselves (B.tones, B.stoneBrick, B.gold, B.vaultDoor.tones): cream stone, brass, a dark
--             green plate with gold Garamond letters, three steels.
--   jackpot   (JACKPOT CITY, on the Strip) black marble and gold: black stone and columns, charcoal walls, a dark kit
--             brick in place of the warm one, gold medallion and letters (Bodoni) on a black plate, bronze window
--             glass, a champagne marble floor under the lobby's lamps, a gold vault door on dark bronze.
--   coral     (CORAL KEY, the beach island) pale coral-white stone and teal: coral-white columns and walls, a pastel
--             coral kit brick, teal medallion, wheel, window glass and plate with coral-white letters (Josefin Sans),
--             a sand marble floor, a pale steel vault door on blue-grey.
-- WHOSE: "black marble + gold" and "pale coral-white stone + teal accents" are the planning session's (2026-11-21);
-- every number, both fonts and both vault doors' metals are the builder's (the agent that wrote this).
---------------------------------------------------------------------------------------------
B.styles = {
	downtown = {
		tones = B.tones,
		brick = B.stoneBrick,
		letters = B.gold,
		sign = { text = "BANK", font = Enum.Font.Garamond },
		vault = B.vaultDoor.tones,
	},
	jackpot = {
		tones = {
			stone = { RGB(36, 34, 38), MAT.Marble },
			wall = { RGB(62, 58, 60), MAT.Concrete },
			roof = { RGB(40, 40, 44), MAT.Concrete },
			brass = { RGB(236, 190, 80), MAT.Metal },
			glass = { RGB(96, 78, 40), MAT.Glass },
			sign = { RGB(12, 12, 14), MAT.SmoothPlastic },
			floor = { RGB(150, 132, 96), MAT.Marble },
			hall = B.tones.hall,
		},
		brick = RGB(50, 46, 48),
		letters = RGB(255, 206, 92),
		sign = { text = "BANK", font = Enum.Font.Bodoni },
		vault = {
			steel = { RGB(204, 166, 82), MAT.Metal },
			dark = { RGB(112, 88, 40), MAT.Metal },
			gun = { RGB(34, 32, 34), MAT.Metal },
		},
	},
	coral = {
		tones = {
			stone = { RGB(245, 228, 218), MAT.Marble },
			wall = { RGB(238, 214, 200), MAT.Concrete },
			roof = { RGB(104, 134, 136), MAT.Concrete },
			brass = { RGB(32, 148, 148), MAT.Metal },
			glass = { RGB(28, 96, 104), MAT.Glass },
			sign = { RGB(16, 92, 96), MAT.SmoothPlastic },
			floor = { RGB(226, 214, 200), MAT.Marble },
			hall = B.tones.hall,
		},
		brick = RGB(240, 204, 188),
		letters = RGB(252, 244, 236),
		sign = { text = "BANK", font = Enum.Font.JosefinSans },
		vault = {
			steel = { RGB(190, 198, 200), MAT.Metal },
			dark = { RGB(70, 86, 90), MAT.Metal },
			gun = { RGB(42, 52, 56), MAT.Metal },
		},
	},
	-- v10 (the v10 agent's colours and fonts, after the map session's city styles in 57_fill.lua):
	--   neon    (NEON HARBOR: "cold dark walls, cold neon") dark blue-grey granite, slate walls, a cold steel-blue kit
	--           brick, cyan medallion, wheel and letters (Oswald) on a midnight plate, a pale grey marble floor, a blue
	--           steel vault door.
	--   summit  (SUMMIT CITY: "pale stone and dark timber") pale granite steps and columns, dark timber-brown walls and
	--           kit brick, a copper medallion and wheel, cream letters (Merriweather) on a dark wood plate, a warm sand
	--           marble floor, a pale steel vault door on dark bronze.
	neon = {
		tones = {
			stone = { RGB(58, 64, 78), MAT.Marble },
			wall = { RGB(46, 50, 62), MAT.Concrete },
			roof = { RGB(36, 38, 46), MAT.Concrete },
			brass = { RGB(64, 206, 226), MAT.Metal },
			glass = { RGB(26, 64, 84), MAT.Glass },
			sign = { RGB(14, 18, 30), MAT.SmoothPlastic },
			floor = { RGB(150, 156, 168), MAT.Marble },
			hall = B.tones.hall,
		},
		brick = RGB(64, 70, 88),
		letters = RGB(120, 232, 255),
		sign = { text = "BANK", font = Enum.Font.Oswald },
		vault = {
			steel = { RGB(170, 182, 198), MAT.Metal },
			dark = { RGB(58, 68, 86), MAT.Metal },
			gun = { RGB(30, 34, 42), MAT.Metal },
		},
	},
	summit = {
		tones = {
			stone = { RGB(226, 222, 212), MAT.Marble },
			wall = { RGB(92, 64, 46), MAT.Concrete },
			roof = { RGB(70, 72, 78), MAT.Concrete },
			brass = { RGB(196, 128, 72), MAT.Metal },
			glass = { RGB(56, 80, 92), MAT.Glass },
			sign = { RGB(60, 38, 26), MAT.SmoothPlastic },
			floor = { RGB(196, 180, 154), MAT.Marble },
			hall = B.tones.hall,
		},
		brick = RGB(108, 76, 54),
		letters = RGB(246, 240, 226),
		sign = { text = "BANK", font = Enum.Font.Merriweather },
		vault = {
			steel = { RGB(204, 206, 212), MAT.Metal },
			dark = { RGB(108, 88, 66), MAT.Metal },
			gun = { RGB(46, 40, 34), MAT.Metal },
		},
	},
	-- HALO ROBBERY 2026-11-25: halo (HALO CITY: the Double Helix's dark frames, glass and cyan; the S4 designer's tones,
	-- reports/S4_design.md 1.4): pale steel-grey stone, dark slate walls, a cyan vault wheel, blue-black window glass, cyan
	-- letters (Sarpanch) on a near-black plate, a pale grey marble floor, a pale steel vault door on dark blue-grey. `halo`
	-- (read only by the halo shell's branch of buildBank): the shell's own tones: the curtain's glass, the fins, bands and
	-- caps (pale metal), the canopy (dark metal), the ring and its masts (the city's cyan, Metal: no Neon).
	halo = {
		tones = {
			stone = { RGB(196, 200, 208), MAT.Marble },
			wall = { RGB(52, 58, 68), MAT.Concrete },
			roof = { RGB(40, 44, 52), MAT.Concrete },
			brass = { RGB(70, 200, 230), MAT.Metal },
			glass = { RGB(30, 70, 96), MAT.Glass },
			sign = { RGB(16, 20, 28), MAT.SmoothPlastic },
			floor = { RGB(176, 182, 192), MAT.Marble },
			hall = B.tones.hall,
		},
		brick = RGB(60, 66, 80),
		letters = RGB(110, 230, 255),
		sign = { text = "BANK", font = Enum.Font.Sarpanch },
		vault = {
			steel = { RGB(196, 206, 220), MAT.Metal },
			dark = { RGB(56, 64, 80), MAT.Metal },
			gun = { RGB(30, 34, 42), MAT.Metal },
		},
		halo = {
			curtain = { RGB(30, 70, 96), MAT.Glass },
			fin = { RGB(196, 200, 208), MAT.Metal },
			band = { RGB(196, 200, 208), MAT.Metal },
			canopy = { RGB(52, 58, 68), MAT.Metal },
			ring = { RGB(70, 200, 230), MAT.Metal },
		},
	},
}
for name, st in B.styles do
	for key in B.tones do
		assert(st.tones[key], "style " .. name .. " has no tone " .. key)
	end
	assert(st.tones.hall == B.tones.hall, "style " .. name .. ": the hall's tone is one for every bank")
	assert(st.brick and st.letters and st.sign and st.vault.steel and st.vault.dark and st.vault.gun, "style " .. name .. " is not whole")
	st.vault.brass = st.tones.brass -- (the hand wheel = the medallion's metal; Downtown's is set above already: the same)
end

---------------------------------------------------------------------------------------------
-- v8b: THE BANKS. A row:
--   id      short, never changed once built (its folder, Shared/BankHeist.Places' id)
--   frame   the bank's own frame = where Heist.Origin stands: the middle of its front at the sidewalk's inner edge, y =
--           the floor (B.floor above y 0: the sidewalk's top is 0.80 at every bank), its +Z out of the front door
--           (`frameOf(at, front)`: `front` a level unit vector, written with whole 0 / 1 so the turn is exact), its +X
--           = u (to the right of someone facing the door from the street), -Z = d (into the building)
--   parent  the names under Workspace.Map of the folder that holds its `Bank`
--   style   a key of B.styles
--   openSide  (v8c) true = its +u side stands in the open: the cornice runs along that straight too (the header's
--           "THE OPEN SIDE"). Left out at Downtown (a neighbour's wall 1.7 away).
-- MEASURED 2026-11-21 in the place (rays down every stud across each sidewalk, then the Sidewalk part's own box):
--   downtown  Map.Roads.City.Road_A3_B3.Sidewalk, z 112.000 .. 122.000: inner edge z 112; front SOUTH (+Z)
--   jackpot   Map.MXLand.SidewalksJ.Sidewalk (367, -0.2, -5804) 14 x 2 x 596: x 360.000 .. 374.000, the Strip's deck
--             from x 374; inner (west) edge x 360; front EAST (+X); the lot's middle line z -5626
--   coral     Map.MXLand.SidewalksC.Sidewalk (7207, -0.2, 6083) 450 x 2 x 14: z 6076.000 .. 6090.000, the road's deck
--             to z 6076; inner (south) edge z 6090; front NORTH (-Z); the lot's middle line x 7329
--   Under each footprint (1,000 rays, the fill buildings left out): terrain at y 0.000 everywhere, nothing else.
-- A bank's parts reach, in its frame: u -22.95 .. 22.95, d 0.15 .. 77.45 up to y 19.6; the upper storeys' trims and the
-- cornice u -24.65 .. 24.65, d 7.3 .. 79.15 from y 19.6 to 48.5 (measured on Downtown's: B.footprint).
---------------------------------------------------------------------------------------------
local function frameOf(at: Vector3, front: Vector3): CFrame
	return CFrame.fromMatrix(at, UP:Cross(front), UP, front)
end
B.banks = {
	{ id = "downtown", frame = frameOf(V3(B.cx, B.floor, B.z0), V3(0, 0, 1)), parent = { "GarageBank" }, style = "downtown" },
	{ id = "jackpot", frame = frameOf(V3(360, B.floor, -5626), V3(1, 0, 0)), parent = { "Banks", "jackpot" }, style = "jackpot", openSide = true }, -- (+u = north, along the Strip)
	{ id = "coral", frame = frameOf(V3(7329, B.floor, 6090), V3(0, 0, -1)), parent = { "Banks", "coral" }, style = "coral", openSide = true }, -- (+u = west)
	-- v10, MEASURED (files only, 2026-11-22): the sidewalks' inner edges from the map session's layouts (layouts\west.lua,
	-- layouts\east.lua W.Grids) through 50_sidewalks.lua's strip logic run offline (tools\v10_lots.luau), matching the map
	-- session's ray measures (its note store-lots-from-map-session.md): neon: the avenue WAv3 (x -13906, 52 wide) and its
	-- east sidewalk x -13880 .. -13866, z -1774 .. -1522: inner edge x -13866; front WEST; the lot's middle line z -1608.
	-- summit: the boulevard EWSt5_1 (z 200, 52 wide) and its north sidewalk z 160 .. 174, x 15350 .. 15730: inner edge z
	-- 160; front SOUTH; the lot's middle line x 15611.5; snow at y -0.22 under the lot (the note's rays).
	{ id = "neon", frame = frameOf(V3(-13866, B.floor, -1608), V3(-1, 0, 0)), parent = { "Banks", "neon" }, style = "neon", openSide = true, lot = { "FillNH", "NH_166" } }, -- (+u = south)
	{ id = "summit", frame = frameOf(V3(15611.5, B.floor, 160), V3(0, 0, 1)), parent = { "Banks", "summit" }, style = "summit", openSide = true, lot = { "FillEW", "EW_033" }, ground = { low = -0.4, high = -0.05 }, plinth = true }, -- (+u = east)
	-- HALO ROBBERY 2026-11-25, MEASURED (the coordinator's stage_readback/S4b_lot_parts.lua, 2026-11-25, by the parts' true
	-- shapes): Aero East's north sidewalk z -4584 .. -4570 along the lot (its triangles' inner edge at z -4584.01 .. -4583.99,
	-- top 0.80): inner edge z -4584; front SOUTH (+Z); the lot's middle line x 12192 (Pavings "Lot" 50 x 80, x 12167 ..
	-- 12217, z -4664 .. -4584). The ground (S4b_measure.lua): -0.22 on the lot but its back-west corner (12167, -4664) at
	-- -2.47 (and -0.6 at z -4654): the band and the plinth's foot below. No fill building (the lot's own things: haloLot).
	{ id = "halo", frame = frameOf(V3(12192, B.floor, -4584), V3(0, 0, 1)), parent = { "Banks", "halo" }, style = "halo", shell = "halo", clientLamps = true, haloLot = true, ground = { low = -2.6, high = -0.05 }, plinth = true, plinthFoot = -2.7 }, -- (+u = east)
}
-- the boxes a bank fills, in its frame (u to both sides, d, world y): `siteProblems` looks for anything standing in them
B.footprint = {
	{ u = 22.95, d0 = 0.15, d1 = 77.45, y0 = 0.05, y1 = 19.6 }, -- (from just over the ground: the ground itself is B.ground's)
	{ u = 24.65, d0 = 7.3, d1 = 79.15, y0 = 19.6, y1 = 48.5 },
}
-- the ground a bank is made for (world y): terrain between `low` and `high` everywhere under it (its undersides are at
-- -0.2, the kit's foot at 0), the sidewalk's top at `sidewalk` just outside its frame and no sidewalk just inside
B.ground = { low = -0.15, high = 0.05, sidewalk = 0.8, tol = 0.03 }

local function bankVaultDoor(parent: Instance?, frameParent: Instance?, style: any?): (Model, Model)
	local V = B.vaultDoor
	if style and style.vault ~= V.tones then
		V = table.clone(V) -- (v8b: the same door in the style's metals)
		V.tones = style.vault
	end
	return vaultDoor(parent, "HallDoor", CF(B.cx + V.u, B.floor + V.y, B.z0 - V.d), V, frameParent)
end

-- (v8b: `style` = a row of B.styles, none = Downtown's; `root` may be nil: the model is then parented nowhere)
-- (v8c: `row` = the bank's B.banks row, none = Downtown's default run: only its `openSide` is read)
local function buildBank(root: Instance?, style: any?, row: any?)
	local model = Instance.new("Model")
	model.Name = "Bank"
	local ST = style or B.styles.downtown
	local T = ST.tones
	local F, TOP, HIGH = B.floor, B.top, B.high
	local FD = B.kit.d0 -- the front's face
	local function b(parent, name, u0, u1, y0, y1, d0, d1, tone, o)
		return box(parent, name, B.cx + u0, B.cx + u1, y0, y1, B.z0 - d0, B.z0 - d1, tone, o)
	end
	local front = Instance.new("Folder")
	front.Name = "Front"
	front.Parent = model
	local S = { shadow = true }
	-- steps, porch, cheeks
	b(front, "Step1", -17, 17, -0.2, 1.3, 0.2, 1.7, T.stone)
	b(front, "Step2", -17, 17, -0.2, 1.8, 1.7, 3.2, T.stone)
	b(front, "Porch", -17, 17, -0.2, F, 3.2, 11, T.stone)
	b(front, "CheekW", -19.5, -17, -0.2, 3.3, 0.2, 6, T.stone)
	b(front, "CheekE", 17, 19.5, -0.2, 3.3, 0.2, 6, T.stone)
	-- HALO ROBBERY 2026-11-25: the halo shell (row.shell == "halo") lays no classical portico (the 19 parts below)
	local HALO = row ~= nil and row.shell == "halo"
	if not HALO then
	-- columns: base, round shaft, cap
	for i, u in B.columns do
		b(front, "ColBase" .. i, u - 1.5, u + 1.5, F, F + 0.6, B.columnD - 1.5, B.columnD + 1.5, T.stone)
		part(front, "ColShaft" .. i, CF(B.cx + u, F + 0.6 + 5.8, B.z0 - B.columnD) * CFrame.Angles(0, 0, math.pi / 2), V3(11.6, 2.4, 2.4), T.stone, { shape = Enum.PartType.Cylinder, shadow = true })
		b(front, "ColCap" .. i, u - 1.5, u + 1.5, F + 12.2, F + 13, B.columnD - 1.5, B.columnD + 1.5, T.stone)
	end
	local e0 = F + 13 -- 15.3: the entablature's underside
	b(front, "Beam", -15.4, 15.4, e0, e0 + 2.8, 3.8, 6.6, T.stone, S)
	b(front, "ReturnW", -15.4, -14, e0, e0 + 2.8, 6.6, FD, T.stone)
	b(front, "ReturnE", 14, 15.4, e0, e0 + 2.8, 6.6, FD, T.stone)
	b(front, "Cornice", -16, 16, e0 + 2.8, e0 + 3.4, 3.2, FD, T.stone, S)
	-- the pediment: two wedges rising to the middle (a WedgePart's high end is its +Z)
	local py0, ph = e0 + 3.4, 5
	for _, side in { -1, 1 } do
		local mid = V3(B.cx + side * 7.7, py0 + ph / 2, B.z0 - (3.8 + FD) / 2)
		part(front, if side < 0 then "PedimentW" else "PedimentE", CFrame.lookAt(mid, mid + V3(side, 0, 0)), V3(FD - 3.8, ph, 15.4), T.stone, { class = "WedgePart", shadow = true })
	end
	part(front, "Medallion", CF(B.cx, py0 + 1.9, B.z0 - 3.72) * CFrame.Angles(0, math.pi / 2, 0), V3(0.3, 3, 3), T.brass, { shape = Enum.PartType.Cylinder })
	end -- (HALO ROBBERY 2026-11-25: not HALO)
	-- the stone face behind the columns (between the kit's two corner pieces), with the doorway; BANK over it; two tall
	-- windows with sills under the porch
	b(front, "FaceW", -15, -2.5, -0.2, 15, FD, 11, T.stone, S)
	b(front, "FaceE", 2.5, 15, -0.2, 15, FD, 11, T.stone, S)
	b(front, "FaceHead", -2.5, 2.5, F + 9, 15, FD, 11, T.stone)
	local sign = b(front, "DoorSign", -4.5, 4.5, F + 9.6, F + 12.2, FD - 0.15, FD, T.sign)
	for _, side in { -1, 1 } do
		local n = if side < 0 then "W" else "E"
		b(front, "Win" .. n, side * 8, side * 11, 5, 12, FD - 0.08, FD, T.glass)
		b(front, "Sill" .. n, side * 7.6, side * 11.4, 4.4, 5, FD - 0.5, FD, T.stone)
	end
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Sign"
	sg.Face = Enum.NormalId.Back -- (+Z: toward the street)
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 60
	sg.LightInfluence = 1
	sg.Parent = sign
	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Text = ST.sign.text
	txt.Font = ST.sign.font
	txt.TextScaled = true
	txt.TextColor3 = ST.letters
	txt.Parent = sg

	-- the body: walls that collide all the way up (behind the kit), the rooms' ceiling, the top roof
	local body = Instance.new("Folder")
	body.Name = "Body"
	body.Parent = model
	b(body, "FrontW", -21, -2.5, -0.2, HIGH, 11, 12.5, T.wall)
	b(body, "FrontE", 2.5, 21, -0.2, HIGH, 11, 12.5, T.wall)
	b(body, "Lintel", -2.5, 2.5, F + 9, HIGH, 11, 12.5, T.wall)
	b(body, "Threshold", -2.5, 2.5, -0.2, F, 11, 12.5, T.stone)
	b(body, "WallW", -21, -19.5, -0.2, HIGH, 12.5, 74, T.wall)
	b(body, "WallE", 19.5, 21, -0.2, HIGH, 12.5, 74, T.wall)
	b(body, "WallN", -21, 21, -0.2, HIGH, 74, 75.5, T.wall)
	local roof = b(body, "Ceiling", -19.5, 19.5, TOP, TOP + 0.8, 12.5, 74, T.roof)
	b(body, "RoofTop", -B.kit.u + 0.5, B.kit.u - 0.5, HIGH, HIGH + 0.8, FD + 0.5, B.kit.d1 - 0.5, T.roof, S)
	b(body, "FloorLobby", -19.5, 19.5, -0.2, F, 12.5, 34, T.floor)
	b(body, "FloorHall", -19.5, 19.5, -0.2, F, 34, 74, T.hall)
	-- (v10) a stone slab under the whole bank, for ground that lies under the datum (a B.banks row's `plinth`: the
	-- header's v10). Every other row builds no such part.
	if row and row.plinth == true then
		-- (HALO ROBBERY 2026-11-25: a row's `plinthFoot` sets its foot; Summit's row has none: -0.45 as before)
		local slab = b(body, "Plinth", -22.95, 22.95, row.plinthFoot or -0.45, 0, 0.25, 77.45, T.stone)
		slab:SetAttribute("V10Plinth", true)
	end

	-- the kit round it: ground floor (windows on the street side, plain on the two hidden sides, the stone face in front),
	-- two more storeys, the cornice. Planes: u +-22.5, d 9.5 .. 77.
	local clad = Instance.new("Folder")
	clad.Name = "Kit"
	clad.Parent = model
	local xw, xe = B.cx - B.kit.u, B.cx + B.kit.u
	local zn, zs = B.z0 - B.kit.d1, B.z0 - B.kit.d0
	local col = ST.brick
	kitRing(clad, 0, 15, xw, xe, zn, zs, {
		{ { "D", "Bot_7", 7.5 }, { "D", "Bot_15_Window", 15 }, { "D", "Bot_15_Window", 15 }, { "D", "Bot_15_Window", 15 } },
		{ { skip = 30 } },
		{ { "E", "Bot_15_Wall", 15 }, { "E", "Bot_15_Wall", 15 }, { "E", "Bot_15_Wall", 15 }, { "E", "Bot_7.5_Wall", 7.5 } },
		{ { "E", "Bot_15_Wall", 15 }, { "E", "Bot_15_Wall", 15 } },
	}, { "D", "Bot_c90o" }, col)
	-- (the street sides in 7.5 window pieces: the kit's 30-wide upper piece is half a blank panel)
	local w75 = { "D", "Top_7.5_WallShort", 7.5 }
	for _, y in (if HALO then {} else { 15, 30 }) do -- (HALO ROBBERY 2026-11-25: the halo shell lays neither upper ring)
		kitRing(clad, y, 15, xw, xe, zn, zs, {
			{ w75, w75, w75, w75, w75, w75, w75 },
			{ w75, w75, w75, w75 },
			{ { "E", "Top_30_WallShort", 30 }, { "E", "Top_7.5_WallShort", 7.5 }, { "E", "Top_7.5_WallShort", 7.5 }, { "E", "Top_7.5_WallShort", 7.5 } },
			{ { "E", "Top_30_WallShort", 30 } },
		}, { "D", "Top_c90oShort", 8.1 }, col)
	end
	if not HALO then -- (HALO ROBBERY 2026-11-25: nor the cornice ring)
	kitRing(clad, HIGH, 3.5, xw, xe, zn, zs, {
		{ { "D", "Cap_7.5", 7.5 }, { "D", "Cap_30", 30 }, { "D", "Cap_7.5", 7.5 }, { "D", "Cap_7.5", 7.5 } },
		{ { "D", "Cap_30", 30 } },
		-- (no cornice on the east side at Downtown: its 2-stud overhang would reach into the next building's wall, 1.7
		-- away. v8c: a bank whose +u side is in the open has it: the west straight's four pieces in the same places
		-- along d, walked the other way: 7.5, 7.5, 30, 7.5 from the front)
		if row and row.openSide == true
			then { { "D", "Cap_7.5", 7.5, mark = "OpenSide" }, { "D", "Cap_7.5", 7.5, mark = "OpenSide" }, { "D", "Cap_30", 30, mark = "OpenSide" }, { "D", "Cap_7.5", 7.5, mark = "OpenSide" } }
			else { { skip = 52.5 } },
		{ { "D", "Cap_30", 30 } },
	}, { "D", "Cap_c90o", 9.6 }, col)
	else
		-- HALO ROBBERY 2026-11-25 BEGIN: THE HALO SHELL (the header's `shell = "halo"`; reports/S4_design.md 1.4). Over the
		-- kit's ground storey (its top y 15) to the body's top (HIGH 45), round the kit's wall planes (u +-22.5, d 9.5 .. 77):
		-- 36 plain parts, each marked HaloShell. No two faces of them share a plane where both show (the shared corners are
		-- cut so one part ends on the other's inner face; fins and bands stand 0.05 into the panes they are on; every top
		-- and foot is 0.05 off the plane of the part beside it). The ring is this file's `ring` (one union part; its fallback
		-- boxes if the subtraction fails). No light, no Neon.
		local HT = (ST.halo or {}) :: any
		local curtain = HT.curtain or T.glass
		local fin = HT.fin or T.stone
		local band = HT.band or T.stone
		local canopyTone = HT.canopy or T.wall
		local ringTone = HT.ring or T.brass
		local halo = Instance.new("Folder")
		halo.Name = "Halo"
		halo:SetAttribute("HaloShell", true)
		halo.Parent = model
		local function mark(p: Instance): Instance
			p:SetAttribute("HaloShell", true)
			return p
		end
		local U, D0, D1 = B.kit.u, B.kit.d0, B.kit.d1 -- 22.5, 9.5, 77
		local Y0, Y1 = 15, HIGH -- the curtain: over the ground storey to the body's top
		-- the curtain: four panes 0.5 deep, standing in the kit's wall planes (the sides whole, the front and the back between them)
		mark(b(halo, "CurtainW", -U, -U + 0.5, Y0, Y1, D0, D1, curtain, S))
		mark(b(halo, "CurtainE", U - 0.5, U, Y0, Y1, D0, D1, curtain, S))
		mark(b(halo, "CurtainS", -U + 0.5, U - 0.5, Y0, Y1, D0, D0 + 0.5, curtain, S))
		mark(b(halo, "CurtainN", -U + 0.5, U - 0.5, Y0, Y1, D1 - 0.5, D1, curtain, S))
		-- sixteen fins, 0.5 across, 0.8 out of the curtain (0.05 into it), four a side
		local FY0, FY1 = Y0 + 0.05, Y1 - 0.15
		for i, d in { 18, 34.5, 51, 67.5 } do
			mark(b(halo, "FinW" .. i, -U - 0.75, -U + 0.05, FY0, FY1, d - 0.25, d + 0.25, fin))
			mark(b(halo, "FinE" .. i, U - 0.05, U + 0.75, FY0, FY1, d - 0.25, d + 0.25, fin))
		end
		for i, u in { -15, -5, 5, 15 } do
			mark(b(halo, "FinS" .. i, u - 0.25, u + 0.25, FY0, FY1, D0 - 0.75, D0 + 0.05, fin))
			mark(b(halo, "FinN" .. i, u - 0.25, u + 0.25, FY0, FY1, D1 - 0.05, D1 + 0.75, fin))
		end
		-- four storey bands at the second storey's line (y 30), 0.35 out of the curtain; the front and back ones end on the
		-- side ones' inner faces
		mark(b(halo, "BandW", -U - 0.35, -U + 0.05, 29.6, 30.4, D0 - 0.35, D1 + 0.35, band))
		mark(b(halo, "BandE", U - 0.05, U + 0.35, 29.6, 30.4, D0 - 0.35, D1 + 0.35, band))
		mark(b(halo, "BandS", -U + 0.05, U - 0.05, 29.6, 30.4, D0 - 0.35, D0 + 0.05, band))
		mark(b(halo, "BandN", -U + 0.05, U - 0.05, 29.6, 30.4, D1 - 0.05, D1 + 0.35, band))
		-- four parapet caps over the curtain's top and the roof's edge (the front and back ones between the side ones)
		mark(b(halo, "CapW", -U - 0.15, -U + 1.15, Y1 - 0.1, Y1 + 1.3, D0 - 0.15, D1 + 0.15, band, S))
		mark(b(halo, "CapE", U - 1.15, U + 0.15, Y1 - 0.1, Y1 + 1.3, D0 - 0.15, D1 + 0.15, band, S))
		mark(b(halo, "CapS", -U + 1.15, U - 1.15, Y1 - 0.1, Y1 + 1.3, D0 - 0.15, D0 + 1.15, band, S))
		mark(b(halo, "CapN", -U + 1.15, U - 1.15, Y1 - 0.1, Y1 + 1.3, D1 - 1.15, D1 + 0.15, band, S))
		-- the canopy over the porch (where the portico's entablature stood), on two slim piers standing on the porch; its
		-- underside over the sign plate's top (F + 12.2), its back 0.05 short of the stone face
		mark(b(front, "HaloCanopy", -16, 16, F + 12.25, F + 12.75, 3.4, FD - 0.05, canopyTone, S))
		for i, u in { -15.4, 15.4 } do
			mark(b(front, "HaloPier" .. i, u - 0.3, u + 0.3, F - 0.05, F + 12.3, 3.9, 4.5, band))
		end
		-- THE HALO: one ring lying over the roof's middle (its axis upright: the frame's Z = up), radius 17 .. 19, 1.0 deep,
		-- 52 over the datum, on four masts from the roof's top at its middle radius
		local ringFolder = Instance.new("Folder")
		ringFolder.Name = "Ring"
		ringFolder:SetAttribute("HaloShell", true)
		ringFolder.Parent = halo
		local rc = V3(B.cx, 52, B.z0 - 43.25)
		local ringParts = ring(ringFolder, "HaloRing", CFrame.fromMatrix(rc, V3(1, 0, 0), V3(0, 0, -1)), 17, 19, 1.0, ringTone, 16)
		for _, p in ringFolder:GetChildren() do
			mark(p)
		end
		halo:SetAttribute("RingParts", ringParts)
		local rm = 18 / math.sqrt(2) -- the masts at the ring's middle radius, on the diagonals
		for i, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local mu, md = s[1] * rm, 43.25 + s[2] * rm
			mark(b(halo, "Mast" .. i, mu - 0.35, mu + 0.35, HIGH + 0.75, 52 - 0.45, md - 0.35, md + 0.35, ringTone))
		end
		-- HALO ROBBERY 2026-11-25 END
	end

	-- inside: the lobby's north wall (door into the west lane), the two lane walls, the hall's north wall (door into the vault)
	local inner = Instance.new("Folder")
	inner.Name = "Inside"
	inner.Parent = model
	b(inner, "LobbyNorthW", -19.5, -16, F, TOP, 34, 35, T.wall)
	b(inner, "LobbyNorthE", -11, 19.5, F, TOP, 34, 35, T.wall)
	b(inner, "LobbyNorthHead", -16, -11, F + 9, TOP, 34, 35, T.wall)
	b(inner, "LaneWall1", -7, -6, F, TOP, 35, 56, T.hall)
	b(inner, "LaneWall2", 6, 7, F, TOP, 41, 62, T.hall)
	b(inner, "HallNorthW", -19.5, 10.5, F, TOP, 62, 63, T.hall)
	b(inner, "HallNorthE", 15.5, 19.5, F, TOP, 62, 63, T.hall)
	b(inner, "HallNorthHead", 10.5, 15.5, F + 9, TOP, 62, 63, T.hall)
	-- the doors (walked through; each a SwingDoor). The front's and the vault room's: the kit's glass door, see-through,
	-- 1.2 x the kit's = 4.8 x 9. The hall's (v7): the round vault door on the lobby face of its wall, its frame ring and
	-- the hinges' wall halves in Inside.HallDoorFrame.
	local doors = Instance.new("Folder")
	doors.Name = "Doors"
	doors.Parent = model
	glassDoor(doors, "FrontDoor", V3(B.cx, F, B.z0 - (FD + 0.5)), false, 1.2)
	bankVaultDoor(doors, inner, ST)
	glassDoor(doors, "VaultDoor", V3(B.cx + 13, F, B.z0 - 62.5), false, 1.2)
	-- lamps: down cones from the ceiling (no shadows, no leak: see downLamp): the lobby warm, the hall and the vault dim and
	-- cool. Each cone's angle keeps its foot inside the kit's wall planes (u +-22.5, d 9.5 .. 77) at ground level.
	local cool = RGB(210, 220, 255)
	-- (HALO ROBBERY 2026-11-25: a row with clientLamps lays none: each client makes these eight, Shared/BankHeist.RoomLamps)
	for _, l in (if row and row.clientLamps == true then {} else B.lamps) do
		downLamp(roof, V3(B.cx + l.u, TOP - 0.2, B.z0 - l.d), l.angle, l.range, l.bright, if l.cool then cool else nil)
	end
	-- furniture from the vetted store props already in the place: the counter, the diamond's podium
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = model
	local function prop(name: string, as: string, u: number, d: number, turn: number)
		local m = SS.ToolboxProps:FindFirstChild(name)
		if not m then
			return
		end
		local c = m:Clone()
		c.Name = as
		for _, p in c:GetDescendants() do
			if p:IsA("LuaSourceContainer") then
				p:Destroy()
			elseif p:IsA("BasePart") then
				p.Anchored, p.CanTouch, p.CastShadow = true, false, false
				count += 1
			end
		end
		local cf, size = c:GetBoundingBox()
		local want = CF(B.cx + u, F + size.Y / 2, B.z0 - d) * CFrame.Angles(0, turn, 0)
		c:PivotTo(want * cf:ToObjectSpace(c:GetPivot()))
		c.Parent = props
	end
	prop("ReceptionDesk", "Counter", 13, 23, math.pi / 2) -- along the east wall, 4.4 out from it: the sleeping clerk's chair behind it (Shared/BankClerk)
	-- v7 (2026-11-21, user: "rotate the diamond podium 90 degrees ... toward the door"): the podium is a lectern (its stem
	-- at the back, its sloped top's low edge at the front); its front faced south (the wall the vault's door is in), the
	-- door is east of it (u 13): a quarter turn (CFrame.Angles(0, t, 0) carries world +Z to +X) = its front faces EAST, to
	-- whoever walks in. It turns about its box's middle, where the client draws the diamond (BankHeist.Diamond): no move.
	prop("GlassPodium", "Podium", -8, 68.5, math.pi / 2)
	-- v7 (2026-11-21, user: "add a golden cash symbol in the lobby of the bank too"): a gold "$" on the lobby's north wall,
	-- straight ahead of the entrance, between the vault door's ring (to u -7.6) and the desk (from u 10.9). The store mesh
	-- "Dollar1" (asset 9204977293: one MeshPart, 0 scripts, no texture; kept in ServerStorage.ToolboxProps.DollarSign),
	-- B.cashSign.tall high, gold Metal, colliding with nothing, no shadow, no light of its own (it reads by the room's
	-- light by day and under the night look: stills). Its long axis (Z) stands up, its thin axis (Y) into the wall.
	local sign = SS.ToolboxProps:FindFirstChild("DollarSign")
	if sign and sign:IsA("MeshPart") then
		local S = B.cashSign
		local c = sign:Clone()
		c.Name = "CashSign"
		c.Size = sign.Size * (S.tall / sign.Size.Z)
		c.Color, c.Material, c.Reflectance = S.color, MAT.Metal, S.reflectance
		c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.CastShadow = true, false, false, false, false
		c.CFrame = CF(B.cx + S.u, F + S.y, B.z0 - (S.d - S.air - c.Size.Y / 2)) * CFrame.Angles(math.pi / 2, 0, 0)
		c.Parent = props
		count += 1
	end
	-- the heist's frame: +X east, -Z into the building, Y 0 = the floor. Always on every client (Persistent).
	local heist = Instance.new("Model")
	heist.Name = "Heist"
	heist.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local origin = part(heist, "Origin", CF(B.cx, F, B.z0), V3(1, 1, 1), T.hall, { transparency = 1, collide = false, query = false })
	heist.PrimaryPart = origin
	heist.Parent = model
	model.Parent = root
	return { x0 = xw - 0.4, x1 = xe + 0.4, z0 = zn - 0.4, z1 = B.z0 - 0.2, top = HIGH + 3.5 }
end

---------------------------------------------------------------------------------------------
-- v8b: A BANK AT ITS OWN FRAME (see the header). Nothing below is run by a Downtown "apply" / "undo" / "dry" /
-- "remove_garage" / "vault_preview".
---------------------------------------------------------------------------------------------
local BUILT_BY = "backups/2026-11-20-garage-bank/build_garage_bank.lua"
local CANON = B.banks[1].frame -- Downtown's frame: the one buildBank's numbers are written in
local function bankRow(id: any): any?
	for _, row in B.banks do
		if row.id == id then
			return row
		end
	end
	return nil
end
-- the folder that holds a bank's `Bank` in the place (nil = not built), and the names of the way to it
local function holderOf(row: any): (Instance?, string)
	local at: Instance? = Map
	for _, name in row.parent do
		at = if at then at:FindFirstChild(name) else nil
	end
	return at, "Map." .. table.concat(row.parent, ".")
end
-- Moves everything under `root` (parented nowhere) rigidly by `T`: every BasePart's CFrame, then every Model that has
-- no PrimaryPart gets its pivot moved the same way (such a pivot is kept in world space and does not follow its parts:
-- the swing doors' hinge lines, the kit pieces). A Model with a PrimaryPart (Heist) keeps its pivot on that part.
-- Attachments (the lamps), lights and SurfaceGuis are placed relative to their parts and need nothing.
local function moveRigid(root: Instance, T: CFrame): (number, number)
	local list = root:GetDescendants()
	table.insert(list, root)
	local pivots: { [Model]: CFrame } = {}
	for _, d in list do
		if d:IsA("Model") and d.PrimaryPart == nil then
			pivots[d] = d:GetPivot()
		end
	end
	local moved, turned = 0, 0
	for _, d in list do
		if d:IsA("BasePart") then
			d.CFrame = T * d.CFrame
			moved += 1
		end
	end
	for m, pv in pivots do
		m.WorldPivot = T * pv
		turned += 1
	end
	return moved, turned
end
-- how far CFrame b is from a: studs, and the largest difference of a rotation-matrix entry (0 = turned alike)
local function apart(a: CFrame, b: CFrame): (number, number)
	local r = table.pack(a:ToObjectSpace(b):GetComponents())
	local rot = 0
	for i, want in { 1, 0, 0, 0, 1, 0, 0, 0, 1 } do
		rot = math.max(rot, math.abs(r[3 + i] - want))
	end
	return math.sqrt(r[1] * r[1] + r[2] * r[2] + r[3] * r[3]), rot
end
local function countsOf(inst: Instance): (number, number, number, number, number)
	local parts, kit, lights, shadows = 0, 0, 0, 0
	local list = inst:GetDescendants()
	local kitFolder = inst:FindFirstChild("Kit", true)
	for _, d in list do
		if d:IsA("BasePart") then
			parts += 1
			if d.CastShadow then
				shadows += 1
			end
			if kitFolder and d:IsDescendantOf(kitFolder) then
				kit += 1
			end
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	return parts, kit, lights, shadows, #list
end
-- The whole bank of `row` at its frame, in a Folder parented NOWHERE (named as its folder in the place; attributes
-- BuiltBy, BankId). Built in Downtown's frame, then moved; the move is proven here: every part and every Model pivot,
-- in the bank's frame, against what it was in Downtown's frame before the move. Errors (and leaves nothing behind) if
-- one is further off than 0.002 studs or 0.0001 of a rotation entry, or if Heist.Origin is not on the frame.
-- Returns the folder and a line of numbers.
local function buildAt(row: any): (Folder, string)
	local holder = Instance.new("Folder")
	holder.Name = row.parent[#row.parent]
	holder:SetAttribute("BuiltBy", BUILT_BY)
	holder:SetAttribute("BankId", row.id)
	holder:SetAttribute("OpenSide", row.openSide == true) -- (v8c: tools/place_check.lua reads it)
	if row.ground or row.plinth then -- (v10: tools/place_check.lua reads them; no earlier bank has them)
		holder:SetAttribute("GroundLow", if row.ground then row.ground.low else B.ground.low)
		holder:SetAttribute("GroundHigh", if row.ground then row.ground.high else B.ground.high)
		holder:SetAttribute("Plinth", row.plinth == true)
	end
	if row.shell or row.clientLamps then -- (HALO ROBBERY 2026-11-25: the stage's check/studio/place_check.lua reads them)
		holder:SetAttribute("Shell", row.shell)
		holder:SetAttribute("ClientLamps", row.clientLamps == true)
		holder:SetAttribute("StagedBy", "[update 2 tree/map-expansion/fixes/stage_halo_robbery/build/build_garage_bank.lua")
	end
	local okBuild, err = pcall(buildBank, holder, B.styles[row.style], row)
	if not okBuild then
		holder:Destroy()
		error(err, 0)
	end
	local bank = holder:FindFirstChild("Bank") :: Model
	local doors = bank:FindFirstChild("Doors") :: Instance
	local note = "at Downtown's frame: not moved"
	if row.id ~= "downtown" then
		local list = bank:GetDescendants()
		table.insert(list, bank)
		local was: { [Instance]: CFrame } = {}
		for _, d in list do
			if d:IsA("BasePart") then
				was[d] = CANON:ToObjectSpace(d.CFrame)
			elseif d:IsA("Model") then
				was[d] = CANON:ToObjectSpace(d:GetPivot())
			end
		end
		local moved, turned = moveRigid(holder, row.frame * CANON:Inverse())
		local worstP, worstR, nParts, nPivots, worstDoor = 0, 0, 0, 0, 0
		for d, before in was do
			local p, r = apart(before, row.frame:ToObjectSpace(if d:IsA("BasePart") then d.CFrame else (d :: Model):GetPivot()))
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
		local origin = bank:FindFirstChild("Origin", true) :: BasePart
		local oP, oR = apart(row.frame, origin.CFrame)
		if worstP > 0.002 or worstR > 0.0001 or oP > 0.002 or oR > 0.0001 or moved ~= nParts then
			holder:Destroy()
			error(string.format("the move to %s's frame is not exact: worst %.5f studs, %.6f of a turn; Heist.Origin %.5f / %.6f off the frame; %d parts moved of %d", row.id, worstP, worstR, oP, oR, moved, nParts), 0)
		end
		note = string.format("moved to its frame: %d parts and %d Model pivots (%d set by hand) compared with Downtown's frame, worst %.5f studs and %.7f of a rotation entry; the doors' hinge pivots worst %.5f; Heist.Origin %.5f off the frame",
			nParts, nPivots, turned, worstP, worstR, worstDoor, oP)
	end
	local parts, kit, lights, shadows, instances = countsOf(holder)
	local numbers = string.format("%d parts (%d of the kit, %d casting shadows), %d lights, %d instances under its folder; hall vault door %d parts + frame %d; style %s; %s",
		parts, kit, shadows, lights, instances, (countsOf(bank:FindFirstChild("HallDoor", true) :: Instance)), (countsOf(bank:FindFirstChild("HallDoorFrame", true) :: Instance)), row.style, note)
	-- HALO ROBBERY 2026-11-25: the halo shell's own count, and no light where the row's lamps are client-made (refused, as a
	-- failed move is, so nothing is left behind)
	if row.shell == "halo" then
		local haloParts = 0
		for _, d in bank:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("HaloShell") == true then haloParts += 1 end
		end
		numbers ..= string.format("; THE HALO SHELL: %d parts marked HaloShell (the ring %s), %d of the kit (its ground storey only)", haloParts,
			tostring((bank:FindFirstChild("Halo") :: Instance):GetAttribute("RingParts")), kit)
	end
	if row.clientLamps == true and lights ~= 0 then
		holder:Destroy()
		error(string.format("the %s bank's lamps are client-made, but its build has %d lights: refused", row.id, lights), 0)
	end
	holder:SetAttribute("Numbers", numbers) -- (a "preview" hands back only the folder: its numbers are read here)
	return holder, numbers
end
-- What stands in the way of building `row`'s bank where its frame is (nothing is changed): `problems` (an apply
-- refuses on any) and `notes`. Its own earlier build (Map.Banks.<id>) is left out: an apply replaces it.
--   1. anything in B.footprint's boxes that collides, or is part of a building (under a folder named MXBuildings or
--      Buildings; + every Model of Map.MXBuildings whose box reaches into the footprint, should its parts not be
--      queried); what is there but neither is a note;
--   2. the terrain under the bank outside B.ground.low .. high at any of 45 points (a gap under the walls, or buried);
--   3. the sidewalk: 0.05 outside the frame's line, at three places along the front, a part named Sidewalk with its
--      top at B.ground.sidewalk; 0.05 inside it, no sidewalk.
-- (v9) `S` (optional; build_stores.lua's): { footprint = boxes as B.footprint, ground = as B.ground, floor = the floor
-- over the datum's 0 as B.floor, groundU / groundD = { from, to, step } of the ground's probe grid, edgeU = the u's the
-- sidewalk's edge is probed at, what = "store", groundNote = the words after the terrain's numbers }. Left out (every
-- bank): this file's own numbers, the same probe points and the same words as before.
-- (v10) THE LOT'S FILL BUILDING: the models of Map.MXBuildings a row's `lot` names (the header's v10): { lot folder,
-- model name } or { lot folder, "*" } = whichever ONE model of that folder reaches into the footprint `FOOT` (its box,
-- as siteProblems looks at Map.MXBuildings). Returns the models, a problem (or nil) and a note. No `lot`: nothing.
local function lotModels(row: any, FOOT: { any }, base: number): ({ Instance }, string?, string)
	local lot = row.lot
	if type(lot) ~= "table" then
		return {}, nil, ""
	end
	local mx = Map:FindFirstChild("MXBuildings")
	local folder = mx and mx:FindFirstChild(lot[1])
	local removed = SS:FindFirstChild("MXRemoved")
	local moved = removed and removed:FindFirstChild("BankLots")
	if lot[2] ~= "*" then
		local m = folder and folder:FindFirstChild(lot[2])
		if m then
			return { m }, nil, "the lot's fill building " .. m:GetFullName() .. " is left out of the look: the apply moves it to ServerStorage.MXRemoved.BankLots"
		end
		local gone = moved and moved:FindFirstChild(lot[2])
		return {}, nil, if gone then "the lot's fill building " .. lot[2] .. " is in ServerStorage.MXRemoved.BankLots already" else "the lot's fill building Map.MXBuildings." .. lot[1] .. "." .. lot[2] .. " is not in the place: nothing to move"
	end
	local F = row.frame
	local found = {}
	for _, m in (if folder then folder:GetChildren() else {}) do
		if m:IsA("Model") and (m:GetPivot().Position - F.Position).Magnitude < 600 then
			local cf, size = m:GetBoundingBox()
			local u0, u1, d0, d1 = math.huge, -math.huge, math.huge, -math.huge
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local l = F:PointToObjectSpace(cf * V3(sx * size.X / 2, 0, sz * size.Z / 2))
					u0, u1, d0, d1 = math.min(u0, l.X), math.max(u1, l.X), math.min(d0, -l.Z), math.max(d1, -l.Z)
				end
			end
			local y0, y1 = cf.Position.Y - size.Y / 2 - base, cf.Position.Y + size.Y / 2 - base
			for _, bx in FOOT do
				if u1 > -bx.u and u0 < bx.u and d1 > bx.d0 and d0 < bx.d1 and y1 > bx.y0 and y0 < bx.y1 then
					found[#found + 1] = m
					break
				end
			end
		end
	end
	if #found > 1 then
		local names = {}
		for _, m in found do names[#names + 1] = m.Name end
		return {}, "the lot \"*\" of " .. lot[1] .. " has " .. #found .. " fill buildings in the footprint (" .. table.concat(names, ", ") .. "): at most one is moved", ""
	end
	if #found == 1 then
		return found, nil, "the fill building " .. found[1]:GetFullName() .. " stands in the footprint: the apply moves it to ServerStorage.MXRemoved.BankLots"
	end
	return {}, nil, "no fill building of " .. lot[1] .. " in the footprint: nothing to move"
end
-- (v10) out of the map into ServerStorage.MXRemoved.BankLots (attributes BankLotParent = where it stood, BankLotFor =
-- the row's id), and every one there for the row's id back where it stood
local function moveLots(row: any, models: { Instance }): number
	if #models == 0 then
		return 0
	end
	local removed = SS:FindFirstChild("MXRemoved")
	if not removed then
		removed = Instance.new("Folder")
		removed.Name = "MXRemoved"
		removed.Parent = SS
	end
	local into = removed:FindFirstChild("BankLots")
	if not into then
		into = Instance.new("Folder")
		into.Name = "BankLots"
		into.Parent = removed
	end
	for _, m in models do
		m:SetAttribute("BankLotParent", (m.Parent :: Instance):GetFullName())
		m:SetAttribute("BankLotFor", row.id)
		m.Parent = into
	end
	return #models
end
local function restoreLots(row: any): (number, { string })
	local removed = SS:FindFirstChild("MXRemoved")
	local from = removed and removed:FindFirstChild("BankLots")
	local n, missing = 0, {}
	for _, m in (if from then from:GetChildren() else {}) do
		if m:GetAttribute("BankLotFor") == row.id then
			local at: Instance? = game
			for _, seg in string.split(tostring(m:GetAttribute("BankLotParent")), ".") do
				at = at and at:FindFirstChild(seg)
			end
			if at then
				m:SetAttribute("BankLotParent", nil)
				m:SetAttribute("BankLotFor", nil)
				m.Parent = at
				n += 1
			else
				missing[#missing + 1] = m.Name .. " (" .. tostring(m:GetAttribute("BankLotParent")) .. " is gone: left in BankLots)"
			end
		end
	end
	return n, missing
end
-- HALO ROBBERY 2026-11-25 BEGIN: THE DOUBLE HELIX LOT'S OWN THINGS (a row's `haloLot`; the header) and THE TRUE-SHAPE TEST.
-- A thing's world box against footprint boxes FOOT (bank or store form: u to both sides, d0 .. d1, y0 .. y1 over the
-- datum) in frame F, the datum's 0 at world y `base`: true if it reaches in
local function boxIn(inst: Instance, F: CFrame, FOOT: { any }, base: number): boolean
	local cf, size
	if inst:IsA("Model") then
		cf, size = inst:GetBoundingBox()
	elseif inst:IsA("BasePart") then
		cf, size = inst.CFrame, inst.Size
	else
		return false
	end
	local u0, u1, d0, d1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local w = cf * V3(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)
				local l = F:PointToObjectSpace(w)
				u0, u1, d0, d1 = math.min(u0, l.X), math.max(u1, l.X), math.min(d0, -l.Z), math.max(d1, -l.Z)
				y0, y1 = math.min(y0, w.Y - base), math.max(y1, w.Y - base)
			end
		end
	end
	for _, bx in FOOT do
		if u1 > -bx.u and u0 < bx.u and d1 > bx.d0 and d0 < bx.d1 and y1 > bx.y0 and y0 < bx.y1 then
			return true
		end
	end
	return false
end
-- the things standing on a Halo lot: children of Map.MXLand.DistrictH.Pavings / .Benches / .Trees (the lot's paving "Lot",
-- benches, trees: Models or parts) whose box reaches into the footprint. Found at run time, never by a list.
local HALO_LOT_FOLDERS = { "Pavings", "Benches", "Trees" }
local function haloLotThings(row: any, FOOT: { any }, base: number): { Instance }
	local out = {}
	local land = Map:FindFirstChild("MXLand")
	local dh = land and land:FindFirstChild("DistrictH")
	for _, fname in HALO_LOT_FOLDERS do
		local f = dh and dh:FindFirstChild(fname)
		for _, c in (if f then f:GetChildren() else {}) do
			local pos = if c:IsA("Model") then c:GetPivot().Position elseif c:IsA("BasePart") then c.Position else nil
			if pos and (pos - row.frame.Position).Magnitude < 250 and boxIn(c, row.frame, FOOT, base) then
				out[#out + 1] = c
			end
		end
	end
	return out
end
-- does part `p` by its TRUE SHAPE reach into a footprint box (more than 0.05)? Its corners (a WedgePart's six, a block's
-- eight; any other shape: its box's eight) in the frame; the footprint box against their hull, flat (u, d), by
-- separating axes, and against their height
local function trueTouch(p: BasePart, F: CFrame, FOOT: { any }, base: number): boolean
	local h = p.Size / 2
	local corners = {}
	if p:IsA("WedgePart") then
		for _, c in { V3(-1, -1, -1), V3(1, -1, -1), V3(-1, -1, 1), V3(1, -1, 1), V3(-1, 1, 1), V3(1, 1, 1) } do
			corners[#corners + 1] = p.CFrame * (h * c)
		end
	else
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					corners[#corners + 1] = p.CFrame * V3(sx * h.X, sy * h.Y, sz * h.Z)
				end
			end
		end
	end
	local pts, y0, y1 = {}, math.huge, -math.huge
	for _, w in corners do
		local l = F:PointToObjectSpace(w)
		pts[#pts + 1] = { l.X, -l.Z }
		y0, y1 = math.min(y0, w.Y - base), math.max(y1, w.Y - base)
	end
	local EPS = 0.05
	for _, bx in FOOT do
		if y1 > bx.y0 + EPS and y0 < bx.y1 - EPS then
			local rect = { { -bx.u, bx.d0 }, { bx.u, bx.d0 }, { bx.u, bx.d1 }, { -bx.u, bx.d1 } }
			-- the axes: the rectangle's two, and every edge of the points' pairs (a superset of the hull's edges)
			local axes = { { 1, 0 }, { 0, 1 } }
			for i = 1, #pts do
				for j = i + 1, #pts do
					local ex, ey = pts[j][1] - pts[i][1], pts[j][2] - pts[i][2]
					local len = math.sqrt(ex * ex + ey * ey)
					if len > 1e-4 then
						axes[#axes + 1] = { -ey / len, ex / len }
					end
				end
			end
			local apart = false
			for _, ax in axes do
				local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
				for _, q in pts do
					local s = q[1] * ax[1] + q[2] * ax[2]
					a0, a1 = math.min(a0, s), math.max(a1, s)
				end
				for _, q in rect do
					local s = q[1] * ax[1] + q[2] * ax[2]
					b0, b1 = math.min(b0, s), math.max(b1, s)
				end
				if a1 <= b0 + EPS or b1 <= a0 + EPS then
					apart = true
					break
				end
			end
			if not apart then
				return true
			end
		end
	end
	return false
end
-- out of the map into ServerStorage.MXRemoved.HaloRobbery.<id> (attribute HaloRobberyParent = where it stood); and every
-- one kept there for the row back where it stood. Each returns the lines it did.
local function haloRecord(id: string, make: boolean): Instance?
	local removed = SS:FindFirstChild("MXRemoved")
	if not removed and make then
		removed = Instance.new("Folder")
		removed.Name = "MXRemoved"
		removed.Parent = SS
	end
	local hr = removed and removed:FindFirstChild("HaloRobbery")
	if not hr and make then
		hr = Instance.new("Folder")
		hr.Name = "HaloRobbery"
		hr.Parent = removed
	end
	local f = hr and hr:FindFirstChild(id)
	if not f and make then
		f = Instance.new("Folder")
		f.Name = id
		f.Parent = hr
	end
	return f
end
local function moveHaloThings(row: any, things: { Instance }): { string }
	local said = {}
	if #things == 0 then
		return said
	end
	local into = haloRecord(row.id, true) :: Instance
	for _, t in things do
		local n = if t:IsA("BasePart") then 1 else 0
		for _, d in t:GetDescendants() do
			if d:IsA("BasePart") then n += 1 end
		end
		said[#said + 1] = string.format("%s (%d parts)", t:GetFullName(), n)
		t:SetAttribute("HaloRobberyParent", (t.Parent :: Instance):GetFullName())
		t.Parent = into
	end
	return said
end
local function restoreHaloThings(row: any): (number, { string })
	local from = haloRecord(row.id, false)
	local n, missing = 0, {}
	for _, t in (if from then from:GetChildren() else {}) do
		local at: Instance? = game
		for _, seg in string.split(tostring(t:GetAttribute("HaloRobberyParent")), ".") do
			at = at and at:FindFirstChild(seg)
		end
		if at then
			t:SetAttribute("HaloRobberyParent", nil)
			t.Parent = at
			n += 1
		else
			missing[#missing + 1] = t.Name .. " (" .. tostring(t:GetAttribute("HaloRobberyParent")) .. " is gone: left in MXRemoved.HaloRobbery." .. row.id .. ")"
		end
	end
	return n, missing
end
-- HALO ROBBERY 2026-11-25 END
local function siteProblems(row: any, S: any?): ({ string }, { string })
	local problems, notes = {}, {}
	local F = row.frame
	local FOOT, G, FLOOR = (S and S.footprint) or B.footprint, (S and S.ground) or B.ground, (S and S.floor) or B.floor
	-- (v10) a bank row's own ground band (a store's comes in S.ground)
	if not S and row.ground then
		G = { low = row.ground.low, high = row.ground.high, sidewalk = B.ground.sidewalk, tol = B.ground.tol }
	end
	local WHAT = (S and S.what) or "bank"
	local base = F.Position.Y - FLOOR -- world y of the datum's 0
	local own = holderOf(row)
	-- (v10) the lot's fill building is left out of the look (an apply moves it away first)
	local lots, lotProblem, lotNote = lotModels(row, FOOT, base)
	if lotProblem then
		problems[#problems + 1] = lotProblem
	end
	if lotNote ~= "" then
		notes[#notes + 1] = lotNote
	end
	local isLot: { [Instance]: boolean } = {}
	for _, m in lots do isLot[m] = true end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local leftOut: { Instance } = { own :: Instance }
	for _, m in lots do leftOut[#leftOut + 1] = m end
	-- HALO ROBBERY 2026-11-25: a Halo lot's own things are left out of the look (an apply moves them away first)
	-- (a store's call hands no footprint: its own look, build_stores.lua's siteLook, does this part)
	local haloThings = if row.haloLot and #FOOT > 0 then haloLotThings(row, FOOT, base) else {}
	for _, m in haloThings do
		leftOut[#leftOut + 1] = m
		isLot[m] = true
	end
	if row.haloLot and #FOOT > 0 then
		local names = {}
		for _, m in haloThings do names[#names + 1] = m:GetFullName() end
		notes[#notes + 1] = string.format("the lot's own things (%d): %s: the apply moves them to ServerStorage.MXRemoved.HaloRobbery.%s, the undo puts them back", #haloThings,
			if #names > 0 then table.concat(names, ", ") else "none", row.id)
	end
	local boxOnly: { [string]: number } = {}
	op.FilterDescendantsInstances = leftOut
	local function group(inst: Instance): (string, boolean)
		local names, building = {}, false
		local at: Instance? = inst
		while at and at ~= workspace do
			table.insert(names, 1, at.Name)
			if at.Name == "MXBuildings" or at.Name == "Buildings" then
				building = true
			end
			at = at.Parent
		end
		return table.concat(names, ".", 1, math.min(#names, 4)), building
	end
	local solid: { [string]: number }, soft: { [string]: number }, seen = {}, {}, {}
	for _, bx in FOOT do
		local cf = F * CF(0, base + (bx.y0 + bx.y1) / 2 - F.Position.Y, -(bx.d0 + bx.d1) / 2)
		for _, h in workspace:GetPartBoundsInBox(cf, V3(2 * bx.u, bx.y1 - bx.y0, bx.d1 - bx.d0), op) do
			if h ~= workspace.Terrain and not seen[h] and row.haloLot and not trueTouch(h, F, { bx }, base) then
				-- (HALO ROBBERY 2026-11-25: its box reaches in, its true shape does not: the district's sloped sidewalk
				-- wedges beside the lot; noted, not in the way. Not marked seen: another footprint box may still meet it.)
				local key = group(h)
				boxOnly[key] = (boxOnly[key] or 0) + 1
				continue
			end
			if h ~= workspace.Terrain and not seen[h] then
				seen[h] = true
				local key, building = group(h)
				if h.CanCollide or building then
					solid[key] = (solid[key] or 0) + 1
				else
					soft[key] = (soft[key] or 0) + 1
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
			if m:IsA("Model") and (m:GetPivot().Position - F.Position).Magnitude < reach + 400 and not (own and m:IsDescendantOf(own)) and not isLot[m] then
				local cf, size = m:GetBoundingBox()
				local u0, u1, d0, d1 = math.huge, -math.huge, math.huge, -math.huge
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local l = F:PointToObjectSpace(cf * V3(sx * size.X / 2, 0, sz * size.Z / 2))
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
	local function listed(t: { [string]: number }): string
		local l = {}
		for k, v in t do
			l[#l + 1] = k .. " x" .. v
		end
		table.sort(l)
		return table.concat(l, "; ")
	end
	if next(solid) then
		problems[#problems + 1] = "in the " .. WHAT .. "'s footprint (solid, or a building): " .. listed(solid)
	end
	if next(soft) then
		notes[#notes + 1] = "in the footprint, not solid and no building (left where it is): " .. listed(soft)
	end
	if next(boxOnly) then -- (HALO ROBBERY 2026-11-25)
		notes[#notes + 1] = "their boxes reach into the footprint, their true shapes do not (left where they are): " .. listed(boxOnly)
	end
	-- 2. the ground
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = (S and S.groundIn) or { workspace.Terrain } -- (v10: a store in the sky stands on its rock's slab)
	local gu, gd = (S and S.groundU) or { -22, 22, 11 }, (S and S.groundD) or { 1, 77, 9.5 }
	local lo, hi, bad, n = math.huge, -math.huge, 0, 0
	for u = gu[1], gu[2], gu[3] do
		for d = gd[1], gd[2], gd[3] do
			local p = F * V3(u, 0, -d)
			local r = workspace:Raycast(V3(p.X, base + 60, p.Z), V3(0, -120, 0), tp)
			local y = if r then r.Position.Y - base else -math.huge
			n += 1
			lo, hi = math.min(lo, y), math.max(hi, y)
			if y < G.low or y > G.high then
				bad += 1
			end
		end
	end
	if bad > 0 then
		problems[#problems + 1] = string.format("the ground: terrain outside y %.2f .. %.2f at %d of %d points under the %s (it is %.2f .. %.2f): a gap under the walls or a buried foot", G.low, G.high, bad, n, WHAT, lo, hi)
	end
	notes[#notes + 1] = string.format("terrain under the %s: y %.3f .. %.3f at %d points (%s)", WHAT, lo, hi, n, (S and S.groundNote) or "the bank's undersides -0.2, the kit's foot 0")
	-- 3. the sidewalk's inner edge
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { own :: Instance }
	local edge = 0
	local edgeNotes = {}
	local edgeU = (S and S.edgeU) or { -18, 0, 18 }
	for _, u in edgeU do
		local function down(d: number): RaycastResult?
			local p = F * V3(u, 0, -d)
			return workspace:Raycast(V3(p.X, base + 3, p.Z), V3(0, -6, 0), rp)
		end
		local out, inn = down(-0.05), down(0.05)
		local good = out ~= nil and out.Instance.Name == "Sidewalk" and math.abs(out.Position.Y - base - G.sidewalk) <= G.tol
			and not (inn ~= nil and inn.Instance.Name == "Sidewalk")
		if good then
			edge += 1
		end
		edgeNotes[#edgeNotes + 1] = string.format("u %d: outside %s, inside %s", u,
			if out then string.format("%s at y %.2f", out.Instance.Name, out.Position.Y - base) else "nothing",
			if inn then string.format("%s at y %.2f", inn.Instance.Name, inn.Position.Y - base) else "nothing")
	end
	if edge < #edgeU then
		problems[#problems + 1] = "the frame is not on a sidewalk's inner edge (a Sidewalk with its top at " .. G.sidewalk .. " just outside, none just inside): " .. table.concat(edgeNotes, "; ")
	end
	notes[#notes + 1] = "the sidewalk's edge at the frame: " .. table.concat(edgeNotes, "; ")
	return problems, notes
end

---------------------------------------------------------------------------------------------
-- v9: "lib". This file's helpers and constants for another builder (build_stores.lua), and nothing else: no part is
-- made, nothing in the place is read but the kit folder and Map (found at the top, as in every mode), no waypoint.
-- (`part` counts what it makes in this run's own `count`, which only this file's "apply" answers print.)
---------------------------------------------------------------------------------------------
if MODE == "lib" then
	return {
		lib = "build_garage_bank", version = 9,
		part = part, box = box, light = light, downLamp = downLamp,
		kitFind = kitFind, kitPlace = kitPlace, kitRing = kitRing, glassDoor = glassDoor, ring = ring,
		frameOf = frameOf, moveRigid = moveRigid, apart = apart, countsOf = countsOf,
		holderOf = holderOf, siteProblems = siteProblems,
		lotModels = lotModels, moveLots = moveLots, restoreLots = restoreLots, -- (v10)
		haloLotThings = haloLotThings, moveHaloThings = moveHaloThings, restoreHaloThings = restoreHaloThings, trueTouch = trueTouch, boxIn = boxIn, -- (HALO ROBBERY 2026-11-25)
		B = B, KIT = KIT, Map = Map,
	}
end

if MODE == "preview" or (BANK ~= nil and BANK ~= "downtown") then
	local row = bankRow(BANK or "downtown")
	if not row then
		local ids = {}
		for _, r in B.banks do
			ids[#ids + 1] = r.id
		end
		return "build_garage_bank: no bank \"" .. tostring(BANK) .. "\" in B.banks (" .. table.concat(ids, ", ") .. "): nothing done"
	end
	local F = row.frame
	local where = string.format("%s: frame (%.3f, %.3f, %.3f), front faces (%g, %g, %g), +u (%g, %g, %g)", row.id, F.Position.X, F.Position.Y, F.Position.Z,
		F.ZVector.X, F.ZVector.Y, F.ZVector.Z, F.XVector.X, F.XVector.Y, F.XVector.Z)
	if MODE == "preview" then
		-- the whole bank at its frame, parented nowhere: nothing in the place is touched, no waypoint
		local holder = buildAt(row)
		return holder
	end
	local standing, path = holderOf(row)
	if MODE == "dry" then
		local problems, notes = siteProblems(row)
		return string.format("dry %s; folder %s (%s); style %s\n%s\n%s", where, path,
			if standing then string.format("built: %d parts, %d instances", (countsOf(standing)), select(5, countsOf(standing))) else "not built", row.style,
			if #problems > 0 then "AN APPLY WOULD REFUSE:\n  " .. table.concat(problems, "\n  ") else "an apply would go ahead: nothing in the way",
			table.concat(notes, "\n"))
	end
	if MODE == "undo" then
		if not standing and not row.lot and not row.haloLot then -- (HALO ROBBERY 2026-11-25: a Halo lot's things may still be kept)
			return "undo " .. row.id .. ": " .. path .. " is not there: nothing changed"
		end
		CHS:SetWaypoint("Before removing the " .. row.id .. " bank")
		local n = 0
		if standing then
			n = #standing:GetDescendants() + 1
			local above = standing.Parent
			standing:Destroy()
			-- (the folders made for it go with the last bank in them; never Map itself)
			while above and above ~= Map and #above:GetChildren() == 0 and above:GetAttribute("BuiltBy") == BUILT_BY do
				local up = above.Parent
				above:Destroy()
				above = up
			end
		end
		-- (v10) the lot's fill building back where it stood
		local back, missing = restoreLots(row)
		-- (HALO ROBBERY 2026-11-25) a Halo lot's own things back where they stood
		local haloBack, haloMissing = 0, {}
		if row.haloLot then
			haloBack, haloMissing = restoreHaloThings(row)
		end
		CHS:SetWaypoint("Removed the " .. row.id .. " bank")
		return string.format("undo %s: removed %s (%d instances); %d fill building(s) back from ServerStorage.MXRemoved.BankLots%s", row.id, if standing then path else "nothing (not built)", n, back,
			if #missing > 0 then "; NOT BACK: " .. table.concat(missing, ", ") else "")
			-- (HALO ROBBERY 2026-11-25: + the Halo lot's own things)
			.. (if row.haloLot then string.format("; %d of the lot's own things back from ServerStorage.MXRemoved.HaloRobbery.%s%s", haloBack, row.id,
				if #haloMissing > 0 then "; NOT BACK: " .. table.concat(haloMissing, ", ") else "") else "")
	end
	if MODE ~= "apply" then
		return "build_garage_bank: mode \"" .. tostring(MODE) .. "\" is Downtown's; with _G.GB_BANK = \"" .. row.id .. "\" use apply / undo / dry / preview: nothing done"
	end
	local problems, notes = siteProblems(row)
	if #problems > 0 then
		return "apply " .. where .. "\nREFUSED, nothing changed:\n  " .. table.concat(problems, "\n  ") .. "\n" .. table.concat(notes, "\n")
	end
	-- the whole bank first, parented nowhere and proven; only then is the place touched
	local holder, numbers = buildAt(row)
	local lots = lotModels(row, B.footprint, row.frame.Position.Y - B.floor)
	-- (HALO ROBBERY 2026-11-25) a Halo lot's own things, found again now (the look above found the same ones)
	local haloThings = if row.haloLot then haloLotThings(row, B.footprint, row.frame.Position.Y - B.floor) else {}
	CHS:SetWaypoint("Before the " .. row.id .. " bank")
	if standing then
		standing:Destroy()
	end
	-- (v10) the lot's fill building out of the way (moved, never deleted: the undo puts it back)
	local movedLots = moveLots(row, lots)
	if movedLots > 0 then
		numbers ..= string.format("; %d fill building(s) moved to ServerStorage.MXRemoved.BankLots (%s)", movedLots, lots[1].Name)
	end
	if row.haloLot then -- (HALO ROBBERY 2026-11-25: moved, never deleted: the undo puts them back)
		local said = moveHaloThings(row, haloThings)
		numbers ..= string.format("; %d of the lot's own things moved to ServerStorage.MXRemoved.HaloRobbery.%s: %s", #said, row.id, if #said > 0 then table.concat(said, ", ") else "none")
	end
	local at: Instance = Map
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
	CHS:SetWaypoint("The " .. row.id .. " bank")
	return "apply " .. where .. "\n" .. path .. (if standing then " rebuilt: " else " built: ") .. numbers .. "\n" .. table.concat(notes, "\n")
end

---------------------------------------------------------------------------------------------
if MODE == "vault_preview" then
	-- (v7) only the hall's vault door and its frame, where they will stand, parented nowhere: nothing in the place changes
	local pv = Instance.new("Model")
	pv.Name = "VaultPreview"
	bankVaultDoor(pv, pv)
	return pv
end
if MODE == "undo" then
	CHS:SetWaypoint("Before removing the garage + bank buildings")
	local old = Map:FindFirstChild("GarageBank")
	if old then
		old:Destroy()
	end
	local pv = Map:FindFirstChild("GB_Preview")
	if pv then
		pv:Destroy()
	end
	CHS:SetWaypoint("Removed the garage + bank buildings")
	return "undo: removed " .. tostring(old ~= nil)
end
if MODE == "remove_garage" then
	local gb = Map:FindFirstChild("GarageBank")
	local garage = gb and gb:FindFirstChild("Garage")
	local room = SS.ToolboxProps:FindFirstChild("GarageRoom")
	CHS:SetWaypoint("Before removing the walk-in garage")
	local n = 0
	if garage then
		n += #garage:GetDescendants() + 1
		garage:Destroy()
	end
	local r = 0
	if room then
		r = #room:GetDescendants() + 1
		room:Destroy()
	end
	CHS:SetWaypoint("Walk-in garage removed")
	return string.format("remove_garage: %d instances out of Map.GarageBank, %d out of ServerStorage.ToolboxProps", n, r)
end
if MODE == "dry" then
	return string.format("dry: garage front x %.1f, z %.2f..%.2f; bank kit planes u +-%.1f about x %.1f, z %.1f..%.1f", G.front, G.zc - 30, G.zc + 30, B.kit.u, B.cx, B.z0 - B.kit.d1, B.z0 - B.kit.d0)
end
CHS:SetWaypoint("Before garage + bank buildings (Downtown lots 3 and 2)")
for _, n in { "GarageBank", "GB_Preview" } do
	local old = Map:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end
local root = Instance.new("Folder")
root.Name = "GarageBank"
root:SetAttribute("BuiltBy", "backups/2026-11-20-garage-bank/build_garage_bank.lua")
local g = if GARAGE then buildGarage(root) else nil
local gParts, gKit = count, kitParts
local k = buildBank(root)
root.Parent = Map
CHS:SetWaypoint("Garage + bank buildings (Downtown lots 3 and 2)")
local function partsOf(inst: Instance?): number
	local c = 0
	if inst then
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				c += 1
			end
		end
	end
	return c
end
return string.format(
	"apply: %s; bank %d parts (%d of the kit), x %.1f..%.1f z %.1f..%.1f top %.1f; hall vault door %d parts + frame %d; instances %d",
	if g then string.format("garage %d parts (%d of the kit), x %.1f..%.1f z %.1f..%.1f top %.1f, door z %.2f..%.2f to y %.2f", gParts, gKit, g.x0, g.x1, g.z0, g.z1, g.top, g.door[1], g.door[2], g.door[3]) else "no garage (v3)",
	count - gParts, kitParts - gKit, k.x0, k.x1, k.z0, k.z1, k.top,
	partsOf(root:FindFirstChild("HallDoor", true)), partsOf(root:FindFirstChild("HallDoorFrame", true)), #root:GetDescendants()
)
