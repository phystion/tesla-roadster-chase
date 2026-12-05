--!strict
--[[
	BankHeistController: the bank job on this client (2026-11-20, user: "bank also needs a system where players have to go
	through a lazer obvstical course, take a diamond , escape the building and escape police for x amount of time"). The
	course, the numbers and the beams' motion are Shared/BankHeist's; the rules are in its header and BankHeistService's.

	ONE PLACE AT A TIME (v8a, 2026-11-21: BankHeist.Places, a bank or a store per row; user: "add several stores/banks that
	players can rob", "make it vary per city so 1 bank, and 1-3 stores per city"). Everything below belongs to ONE current
	place: the nearest whose frame part is there and within BankHeist.Near of the camera, looked at every
	BankHeist.PickEvery s (`pick`). Nothing is built until the camera first comes that near to one. When another place takes
	over (it must be nearer by BankHeist.Swap while the camera is still within Near of the current one), or the current
	place's frame part goes or moves, the current place's effects are destroyed whole (`clear`: its one folder, with the
	rods, housings, item, countdown, lamp and sound under it) and built again for the new place's own course (`build`);
	never two places drawn at once. With the camera beyond Near of every place the last one stays built and hidden, as
	before. With one place in the list (Downtown, today) all of it is what it was.
	The item on the podium is the place's `item.kind`: ITEMS[kind] = { build, show, spin }: `diamond` (Downtown), and
	since v8c (2026-11-21, user: "Yes, own courses") `chips` (Jackpot City: a stack of gold casino chips, 8 parts) and
	`pearl` (Coral Key: a large pearl in an open shell, 6 parts), both made by `rigid` (a few plain parts as one rigid
	set turning slowly, one BulkMoveTo a frame, a light no brighter than the diamond's). Another kind is one more entry.
	v9 (2026-11-21, user: "Yes, start stores"): a STORE is a place like any other here (BankHeist.Places kind "store",
	its floor BankHeist.Store): its lasers, housings, countdown, alarm and RUN are drawn by the same code. New for it:
	its items `cashbag`, `goldbar`, `ringbox` (one per course of BankHeist.Store.Courses, 6 parts each, by `rigid`), and
	the alarm lamp hangs where the place says and reaches as far as it says (BankHeist.lamp: a bank's as before).
	v10 (2026-11-22, a bank and stores in every city): eight more item kinds, one per new place, by `rigid`: the
	banks' `torch` (Neon Harbor) and `snowflake` (Summit City), the stores' `lucky7`, `surfboard`, `fish`, `phone`,
	`skis`, `compass`. Nothing else in this file changed: a store on its own floor is drawn by the same code.
	HALO ROBBERY 2026-11-25 (contract S4b, Halo City's bank): one more item kind, `core` (by `rigid`, 6 parts); and a place
	whose row says `clientLamps` (its building lays no Light) gets its room lamps from here: BankHeist.RoomLamps' eight
	down cones, made when the camera comes within Near of it and destroyed as it leaves (setRoomLamps, at the PickEvery
	cadence). A place without `clientLamps` (all five standing banks, every shop) is drawn exactly as before.

	Drawn here, for this player only (nothing of it is in the place or replicated):
	  * the beams of the laser hall (thin Neon rods, moved on the shared server clock, so every client shows the same ones),
	    on while the job is ready for me: not on its cooldown, not carrying the diamond, not in the getaway;
	  * the item over its podium in the vault, there while the beams are on: Downtown's diamond (eight CornerWedgeParts: a
	    cut stone, turning), Jackpot City's chips, Coral Key's pearl (ITEMS below);
	    while the job is on its cooldown the time left stands over the podium instead (m:ss, the only text);
	  * a red lamp pulsing in the hall while I carry the diamond;
	  * THE ALARM's sound (2026-11-21, user: "when the bank alarm goes off play a sfx", "use sfx "7041558418""): ONE looped 3D
	    Sound "Alarm" on the lamp's Attachment (BankHeist.Alarm.Sound: SFX group RoadsterSfx, Linear roll-off), playing while
	    I carry the diamond OR a robbery getaway of mine runs (MissionId = any place's mission: BankHeist.placeOfMission;
	    the beams and the item are off for it too), with the camera within Near; stopped
	    otherwise (caught, quit, died, paid, or the camera beyond Near); from the top each time it starts again.
	    Alarm.Sound.Enabled = false: no Sound is made;
	  * "RUN" on the screen (2026-11-21, user: "and make on screen that says "RUN""): when the alarm goes off (BankDiamond
	    false -> true; once per take, not at the getaway's start), its own ScreenGui "BankAlarmRun" in PlayerGui
	    (ResetOnSpawn off, DeviceSafeInsets, Enabled only while shown): one TextLabel, top centre (BankHeist.runY: Alarm.Run.Y down
	    the safe area, its top never above Alarm.Run.MinTop), BankHeist.runPx tall, the display font, red with a darker red UIStroke, no backdrop or shadow, taking no
	    input. Moved by the clock in step (no tweens): punch-in, a pulse with the lamp, a fade, then hidden; gone at once if
	    I die or lose the diamond. Shown whatever the camera's distance (it is on the screen, not in the world);
	  * an emitter housing at both ends of every beam (2026-11-21, user: "also on left and right side have a little part where
	    the lazers come out from"): a dark box against the lane's wall (level beams) or the floor and the ceiling (upright
	    beams) with a lens on its inner face (BankHeist.Emitter), 4 parts a beam. A still beam's are placed once; a sliding /
	    rising beam's move with it (one BulkMoveTo of what moved this frame); a lens glows (Neon, the beam's colour, white in a
	    hit's flash) while its beam is on and is dark (SmoothPlastic, Emitter.lensOff) while it is off: a blink gate's gaps,
	    and the whole course off (not ready, carrying, the getaway), when the housings stay where they are, as fixtures.
	    Hidden with the beams beyond BankHeist.Near.
	Judged here: my own body against the beams (BankHeist.touched) -> a white flash and back to the lobby door; standing at the
	diamond -> remote BankDiamond (no arguments: the server knows the place from where I stand, and decides). Nothing runs
	further than BankHeist.Near from the bank but RUN (on the screen) and the look for the nearest place.
	The getaway after it is the place's chase quest (`bankjob` for Downtown; MissionController / UI/MissionChaseBar draw it).
	The countdown reads the current place's own attribute (its `readyAttr`: BankReadyAt for Downtown).
	STORES 2 (2026-11-23, contract S1; user: "make them like actual stores, no need for lazers"): a store's row is a SHOP
	now (BankHeist.Places `shop`): it has no lasers and no podium item, so this file builds no rod, no housing and the
	item kind `none` for it. What it still draws at a shop: the time left over the till while the shop is on its wait
	(the row's Diamond spot: the engine's old podium), the alarm lamp, the siren and RUN. A SHOP'S ALARM GOES OFF AS I
	LEAVE IT WITH SOMETHING TAKEN (its getaway's start: nobody "holds" a diamond in a shop), not at a take: RUN comes up
	then, the lamp pulses through the getaway, the siren as before. The things on the shelves, the prompts and the
	readout are Controllers/StoreShelfController's (it reuses this file's item drawings: BankHeistController.ITEMS);
	the guard is Controllers/StoreGuardController's. A BANK IS DRAWN EXACTLY AS BEFORE.
	API (tests): BankHeistController.debug() -> { place (the id drawn, nil = none), ready, holding, beams, shown, emitters (housing parts), lensesLit,
	  alarmSound (the Sound is playing), alarmWanted (it should be), run (RUN is showing), runAge, runPunch, runPulse,
	  runPx, runSee }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))

local player = Players.LocalPlayer
local BankHeistController = {}

local cur: any = nil -- the place drawn (a BankHeist.Places row); nil = none built
local origin: CFrame? = nil -- its frame, as it was when it was built
local lastPick = -math.huge -- os.clock() of the last look for the nearest place
local fx: Folder? = nil -- everything drawn for it
local rods: { { part: BasePart, on: boolean } } = {}
local item: any = nil -- what is on its podium (ITEMS[kind].build's)
local itemKind: any = nil -- ITEMS[its kind]
local itemAt = Vector3.zero -- the podium's spot (world)
local clockGui: BillboardGui? = nil
local clockText: TextLabel? = nil
local alarm: PointLight? = nil
local siren: Sound? = nil -- the alarm's sound (BankHeist.Alarm.Sound), on the lamp's Attachment
local sirenOn = false -- (it should be playing: the last set)
local wasHolding = false -- (BankDiamond at the last step: RUN on false -> true)
local runGui: ScreenGui? = nil
local runLabel: TextLabel? = nil
local runLine: UIStroke? = nil
local runScale: UIScale? = nil
local runFrom: number? = nil -- os.clock() when RUN came up; nil = not showing
local runState = { age = 0, punch = 1, pulse = 1, px = 0, see = 1 }
local shown = false
local safeUntil = 0
local flashUntil = 0
local flashing = false
local askedAt = 0
local lastClock = ""
local state = { ready = false, holding = false, beams = 0, lenses = 0 }
-- HALO ROBBERY 2026-11-25: the room lamps of a place whose row says `clientLamps` (Halo City's bank), made here while the
-- camera is within BankHeist.Near of it (nil = none made; a place without `clientLamps` never makes any)
local roomLamps: Folder? = nil

-- the emitter housings: one per beam slot, in the rods' order; parts = box, lens at the first end, box, lens at the other
type Housing = { parts: { BasePart }, lenses: { BasePart }, moving: boolean, lens: number, at: CFrame? }
local E = BankHeist.Emitter
local housings: { Housing } = {}
local housingParts: { BasePart } = {}
local housingShown = false
local movedParts: { BasePart } = {}
local movedCFs: { CFrame } = {}
local scratch: { CFrame } = {}

-- the SFX SoundGroup the settings' volume drives, once SettingsController has made it (BankClerkController's way)
local function sfxGroup(name: string): SoundGroup?
	local g = SoundService:FindFirstChild(name, true)
	return if g and g:IsA("SoundGroup") then g else nil
end

local function rod(parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = "Beam"
	p.Shape = Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Neon
	p.Color = BankHeist.Beam.color
	p.Transparency = 1
	p.Parent = parent
	return p
end

-- one emitter part: the dark box (X along the beam) or its lens (a disc, a Cylinder's axis X along the beam)
local function housingPart(parent: Instance, lens: boolean): BasePart
	local p = Instance.new("Part")
	p.Name = if lens then "EmitterLens" else "Emitter"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if lens then
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(E.lensDepth, E.lens, E.lens)
		p.Material = Enum.Material.SmoothPlastic
		p.Color = E.lensOff
	else
		p.Size = Vector3.new(E.depth, E.across, E.across)
		p.Material = E.material
		p.Color = E.color
	end
	p.Transparency = 1
	p.Parent = parent
	return p
end

-- the four CFrames of a beam's housings (box, lens, box, lens) into `out`: each end's box with its back on the wall / floor /
-- ceiling where the beam ends, its lens on the box's inner face; oriented as the beam's rod is
local function housingFrames(o: CFrame, rot: CFrame, upright: CFrame, b: any, out: { CFrame })
	local a, z = b.a :: Vector3, b.b :: Vector3
	local dir = (z - a).Unit
	local turn = if b.post then upright else rot
	local back, face = E.depth / 2, E.depth + E.lensDepth / 2
	local function at(p: Vector3): CFrame
		return CFrame.new(BankHeist.toWorld(o, p.X, p.Y, p.Z)) * turn
	end
	out[1] = at(a + dir * back)
	out[2] = at(a + dir * face)
	out[3] = at(z - dir * back)
	out[4] = at(z - dir * face)
end

-- a lens set: 0 dark, 1 lit, 2 lit in a hit's flash (change-only)
local function setLens(h: Housing, s: number)
	if h.lens == s then
		return
	end
	h.lens = s
	local mat = if s == 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon
	local col = if s == 0 then E.lensOff elseif s == 2 then BankHeist.Beam.hitColor else BankHeist.Beam.color
	for _, p in h.lenses do
		p.Material = mat
		p.Color = col
	end
end

local function showHousings(on: boolean)
	if housingShown ~= on then
		housingShown = on
		local t = if on then 0 else 1
		for _, p in housingParts do
			p.Transparency = t
		end
	end
end

local function darkLenses()
	if state.lenses > 0 then
		for _, h in housings do
			setLens(h, 0)
		end
		state.lenses = 0
	end
end

-- WHAT IS ON THE PODIUM, by the place's `item.kind`. Another kind = one more entry here with the same three functions:
--   build(folder, D) -> item   its parts, unseen (Transparency 1), parented to `folder`; D = the place's Diamond table
--                              (u, y, d = its spot, reach, size); whatever it returns is handed back to the other two
--   show(item, on)             seen / unseen (change-only); called every frame near the place
--   spin(item, at, now)        one frame of its motion at the podium's spot `at` (world), server time `now`; only while shown
type ItemKind = { build: (folder: Instance, D: any) -> any, show: (item: any, on: boolean) -> (), spin: (item: any, at: Vector3, now: number) -> () }
local ITEMS: { [string]: ItemKind } = {}

-- STORES 2 2026-11-23: a shop has no podium item (its things are on its shelves: Controllers/StoreShelfController)
ITEMS.none = {
	build = function(_folder: Instance, _D: any): any
		return {}
	end,
	show = function(_it: any, _on: boolean) end,
	spin = function(_it: any, _at: Vector3, _now: number) end,
}

-- the diamond: a crown of four corner wedges over a longer point of four (a CornerWedgePart's peak is its +X, +Y, -Z
-- corner), a pale light in it; it bobs and turns
ITEMS.diamond = {
	build = function(folder: Instance, D: any): any
		local parts: { BasePart } = {}
		local offsets: { CFrame } = {}
		local w, up, down = D.size * 0.62, D.size * 0.4, D.size * 0.95
		for k = 0, 3 do
			local turn = CFrame.Angles(0, k * math.pi / 2, 0)
			for _, top in { true, false } do
				local p = Instance.new("CornerWedgePart")
				p.Name = "Diamond"
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Material = Enum.Material.Glass
				p.Color = Color3.fromRGB(150, 235, 255)
				p.Reflectance = 0.25
				p.Transparency = 1
				p.Size = Vector3.new(w, if top then up else down, w)
				p.Parent = folder
				parts[#parts + 1] = p
				offsets[#offsets + 1] = if top
					then turn * CFrame.new(-w / 2, up / 2, w / 2)
					else turn * CFrame.new(-w / 2, -down / 2, -w / 2) * CFrame.Angles(math.pi, 0, 0)
			end
		end
		local gl = Instance.new("PointLight")
		gl.Color = Color3.fromRGB(150, 235, 255)
		gl.Range, gl.Brightness, gl.Shadows, gl.Enabled = 12, 2, false, false
		gl.Parent = parts[1]
		return { parts = parts, offsets = offsets, cfs = table.create(#parts), light = gl, shown = false }
	end,
	show = function(it: any, on: boolean)
		if it.shown ~= on then
			it.shown = on
			for _, p in it.parts do
				p.Transparency = if on then 0.12 else 1
			end
			it.light.Enabled = on
		end
	end,
	spin = function(it: any, at: Vector3, now: number)
		local spin = CFrame.new(at + Vector3.new(0, math.sin(now * 1.6) * 0.12, 0)) * CFrame.Angles(0, now * 0.9 % (2 * math.pi), 0)
		local cfs = it.cfs
		for k, off in it.offsets do
			cfs[k] = spin * off
		end
		workspace:BulkMoveTo(it.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end,
}

-- THE NEW BANKS' ITEMS (v8c, 2026-11-21, user, asked "Go on to each new bank's own laser course and vault item next?":
-- "Yes, own courses"; their rule: new content is never 1:1). `rigid` makes an item kind out of a list of pieces: a few
-- plain Parts, one tone a material and real shapes (no texture, no painted detail), each anchored, colliding with /
-- touching / queried by nothing, casting no shadow, unseen until shown; together one rigid set that turns slowly and
-- bobs about the podium's spot (ONE BulkMoveTo a frame, as the diamond). Its light must never be brighter than the
-- diamond's (Range 12, Brightness 2; backups/2026-11-20-garage-bank/tools/alarm_check.lua holds both to it).
--   pieces(D) -> { Piece }   where each part sits in the item's own frame (x right, y up from the podium's spot, z
--                            back), sized from D.size (the place's Diamond table: 1.5); `round` = an ellipsoid as
--                            wide, tall and deep as the part (a SpecialMesh sphere)
--   glow                     the PointLight in its first part
--   turn, bob, bobRate       rad/s about up; studs up and down; rad/s of the bob
-- WHOSE: what each item is and its part cap (chips: 8, pearl: 6) are the planning session's; every size, colour, the
-- lights and the motion are the builder's (the agent that wrote v8c).
type Piece = { name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?, round: boolean?, reflectance: number? }
local function rigid(pieces: (D: any) -> { Piece }, glow: { color: Color3, range: number, brightness: number }, turn: number, bob: number, bobRate: number): ItemKind
	return {
		build = function(folder: Instance, D: any): any
			local parts: { BasePart } = {}
			local offsets: { CFrame } = {}
			for _, pc in pieces(D) do
				local p = Instance.new("Part")
				p.Name = pc.name
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				if pc.shape then
					p.Shape = pc.shape
				end
				p.Size = pc.size
				p.Material = pc.material
				p.Color = pc.color
				p.Reflectance = pc.reflectance or 0
				p.Transparency = 1
				if pc.round then
					local m = Instance.new("SpecialMesh")
					m.MeshType = Enum.MeshType.Sphere
					m.Parent = p
				end
				p.Parent = folder
				parts[#parts + 1] = p
				offsets[#offsets + 1] = pc.at
			end
			local gl = Instance.new("PointLight")
			gl.Color = glow.color
			gl.Range, gl.Brightness, gl.Shadows, gl.Enabled = glow.range, glow.brightness, false, false
			gl.Parent = parts[1]
			return { parts = parts, offsets = offsets, cfs = table.create(#parts), light = gl, shown = false }
		end,
		show = function(it: any, on: boolean)
			if it.shown ~= on then
				it.shown = on
				for _, p in it.parts do
					p.Transparency = if on then 0 else 1
				end
				it.light.Enabled = on
			end
		end,
		spin = function(it: any, at: Vector3, now: number)
			local spin = CFrame.new(at + Vector3.new(0, math.sin(now * bobRate) * bob, 0)) * CFrame.Angles(0, now * turn % (2 * math.pi), 0)
			local cfs = it.cfs
			for k, off in it.offsets do
				cfs[k] = spin * off
			end
			workspace:BulkMoveTo(it.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end,
	}
end

-- chips (Jackpot City): a stack of gold casino chips: three lying one on another, a little out of line, and a fourth
-- thrown on top askew. A chip = a gold disc and, round its rim, a black band standing 0.03 proud of it (the bank's
-- black marble and gold): 4 x 2 = 8 parts. 1.7 across, 1.3 tall at size 1.5 (the diamond: 1.9 across, 2.0 tall); its
-- foot hangs where the diamond's point does, 1.3 under the podium's spot (just over the lectern's top).
ITEMS.chips = rigid(function(D: any): { Piece }
	local k = D.size / 1.5
	local wide, thick = 1.5 * k, 0.24 * k -- a chip
	local GOLD, BLACK = Color3.fromRGB(236, 190, 80), Color3.fromRGB(36, 34, 38)
	local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis (its X) upright: a disc lying flat
	local base = -1.3 * k -- the stack's foot under the podium's spot (the diamond's point: -1.43)
	local out: { Piece } = {}
	local function chip(n: number, at: CFrame)
		out[#out + 1] = { name = "Chip" .. n, size = Vector3.new(thick, wide, wide), at = at * FLAT, color = GOLD, material = Enum.Material.Metal, shape = Enum.PartType.Cylinder, reflectance = 0.15 }
		out[#out + 1] = { name = "ChipBand" .. n, size = Vector3.new(thick * 0.4, wide + 0.06 * k, wide + 0.06 * k), at = at * FLAT, color = BLACK, material = Enum.Material.SmoothPlastic, shape = Enum.PartType.Cylinder }
	end
	for n, shift in { Vector3.new(0.04, 0, 0), Vector3.new(-0.05, 0, 0.03), Vector3.new(0.02, 0, -0.04) } do
		chip(n, CFrame.new(shift.X * k, base + (n - 0.5) * thick, shift.Z * k))
	end
	-- the fourth: tilted 14 degrees, its low edge on the stack's top
	local tilt = math.rad(14)
	local lift = wide / 2 * math.sin(tilt) + thick / 2 * math.cos(tilt)
	chip(4, CFrame.new(0.12 * k, base + 3 * thick + lift, -0.06 * k) * CFrame.Angles(0, 0.6, 0) * CFrame.Angles(0, 0, tilt))
	return out
end, { color = Color3.fromRGB(255, 214, 130), range = 10, brightness = 1.6 }, 0.6, 0.08, 1.3)

-- pearl (Coral Key): a large pearl in an open shell: the pearl (a ball), the two shell halves (shallow ellipsoid
-- domes; the upper one stands open 75 degrees on its hinge at the back), each half's paler lining standing 0.02 out of
-- its inner face (a second tone by shape, not paint), and the hinge: 6 parts. 1.7 across, 1.8 tall at size 1.5; its
-- foot 1.3 under the podium's spot, as the chips'.
ITEMS.pearl = rigid(function(D: any): { Piece }
	local k = D.size / 1.5
	local SHELL, LINING, HINGE = Color3.fromRGB(240, 168, 148), Color3.fromRGB(252, 232, 226), Color3.fromRGB(204, 120, 104)
	local half, lining = Vector3.new(1.7, 0.5, 1.5) * k, Vector3.new(1.44, 0.3, 1.24) * k
	-- the upper half: turned `open` about the hinge line (along x at the lower half's back edge); closed, its middle
	-- would be 0.1 over the lower one's
	local open = math.rad(75)
	local drop = -0.63 * k -- (the lower half's underside 1.3 under the podium's spot)
	local hinge = Vector3.new(0, -0.42, 0.75) * k + Vector3.new(0, drop, 0)
	local up = Vector3.new(0, 0.1 * math.cos(open) + 0.75 * math.sin(open), 0.1 * math.sin(open) - 0.75 * math.cos(open)) * k
	local upper = CFrame.new(hinge + up) * CFrame.Angles(open, 0, 0)
	local SP = Enum.Material.SmoothPlastic
	return {
		{ name = "Pearl", size = Vector3.new(0.84, 0.84, 0.84) * k, at = CFrame.new(0, 0.14 * k + drop, -0.08 * k), color = Color3.fromRGB(250, 246, 238), material = SP, shape = Enum.PartType.Ball, reflectance = 0.32 },
		{ name = "ShellLower", size = half, at = CFrame.new(0, -0.42 * k + drop, 0), color = SHELL, material = SP, round = true },
		{ name = "ShellLowerLining", size = lining, at = CFrame.new(0, -0.3 * k + drop, 0), color = LINING, material = SP, round = true },
		{ name = "ShellUpper", size = half, at = upper, color = SHELL, material = SP, round = true },
		{ name = "ShellUpperLining", size = lining, at = upper * CFrame.new(0, -0.12 * k, 0), color = LINING, material = SP, round = true },
		{ name = "ShellHinge", size = Vector3.new(0.6, 0.24, 0.24) * k, at = CFrame.new(0, -0.36 * k + drop, 0.74 * k), color = HINGE, material = SP, shape = Enum.PartType.Cylinder },
	}
end, { color = Color3.fromRGB(200, 240, 235), range = 10, brightness = 1.5 }, 0.5, 0.1, 1.1)

-- THE STORES' ITEMS (v9, 2026-11-21, user: "add several stores/banks that players can rob ... to steal whatever item";
-- "Yes, start stores"): one per course of BankHeist.Store.Courses, each made by `rigid` as the banks' are, sized for a
-- store's Diamond.size (1.2), its foot 1.2 under the spot (just over the safe's top in the cashier's cage), 6 parts at
-- most. WHOSE: what each is (a cash bag; a small gold bar; a ring box) is the planning session's; every part, size,
-- colour, light and the motion are the builder's (the agent that wrote v9).

-- cashbag (MINI MART): a tied sack of cash: the sack (an ellipsoid), its neck, the cord round it standing 0.05 proud,
-- the gathered top over the cord, a bundle of notes poking out of it and a gold coin leaning at its foot: 6 parts.
-- 1.7 across with the coin, 2.0 tall.
ITEMS.cashbag = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local SACK, CORD, NOTES, GOLD = Color3.fromRGB(196, 170, 122), Color3.fromRGB(104, 76, 48), Color3.fromRGB(70, 150, 96), Color3.fromRGB(236, 190, 80)
	local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis (its X) upright
	local foot = -1.2 * k
	local FAB, SP = Enum.Material.Fabric, Enum.Material.SmoothPlastic
	return {
		{ name = "Sack", size = Vector3.new(1.5, 1.3, 1.3) * k, at = CFrame.new(0, foot + 0.65 * k, 0), color = SACK, material = FAB, round = true },
		{ name = "Neck", size = Vector3.new(0.3, 0.52, 0.52) * k, at = CFrame.new(0, foot + 1.36 * k, 0) * UPRIGHT, color = SACK, material = FAB, shape = Enum.PartType.Cylinder },
		{ name = "Cord", size = Vector3.new(0.1, 0.62, 0.62) * k, at = CFrame.new(0, foot + 1.4 * k, 0) * UPRIGHT, color = CORD, material = SP, shape = Enum.PartType.Cylinder },
		{ name = "Top", size = Vector3.new(0.84, 0.36, 0.84) * k, at = CFrame.new(0, foot + 1.62 * k, 0), color = SACK, material = FAB, round = true },
		{ name = "Notes", size = Vector3.new(0.46, 0.34, 0.2) * k, at = CFrame.new(0.1 * k, foot + 1.78 * k, 0) * CFrame.Angles(0, 0.5, math.rad(-18)), color = NOTES, material = SP },
		{ name = "Coin", size = Vector3.new(0.08, 0.56, 0.56) * k, at = CFrame.new(0.8 * k, foot + 0.26 * k, 0.1 * k) * CFrame.Angles(0, 0, math.rad(20)), color = GOLD, material = Enum.Material.Metal, shape = Enum.PartType.Cylinder, reflectance = 0.15 },
	}
end, { color = Color3.fromRGB(255, 226, 150), range = 9, brightness = 1.4 }, 0.6, 0.08, 1.4)

-- goldbar (PAWN SHOP): three small gold bars, two side by side and one across them. A bar = a base and a narrower top
-- standing on it (an ingot's sloped sides by a step, not paint): 3 x 2 = 6 parts. 1.3 across, 0.8 tall.
ITEMS.goldbar = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local GOLD = Color3.fromRGB(236, 190, 80)
	local foot = -1.2 * k
	local out: { Piece } = {}
	local function bar(n: number, at: CFrame)
		out[#out + 1] = { name = "Bar" .. n, size = Vector3.new(1.2, 0.24, 0.52) * k, at = at * CFrame.new(0, 0.12 * k, 0), color = GOLD, material = Enum.Material.Metal, reflectance = 0.2 }
		out[#out + 1] = { name = "BarTop" .. n, size = Vector3.new(1.04, 0.14, 0.38) * k, at = at * CFrame.new(0, 0.31 * k, 0), color = GOLD, material = Enum.Material.Metal, reflectance = 0.2 }
	end
	bar(1, CFrame.new(0, foot, -0.3 * k))
	bar(2, CFrame.new(0, foot, 0.3 * k))
	bar(3, CFrame.new(0, foot + 0.38 * k, 0) * CFrame.Angles(0, math.rad(64), 0))
	return out
end, { color = Color3.fromRGB(255, 214, 130), range = 9, brightness = 1.5 }, 0.5, 0.08, 1.2)

-- ringbox (JEWELER): an open ring box: the box, its pale cushion standing 0.04 out of it, the lid open on its hinge at
-- the back, a gold ring standing in the cushion (a band with its hole a darker disc 0.01 proud of both faces: a
-- second tone by shape) and the stone on it: 6 parts. 1.3 across, 1.6 tall.
ITEMS.ringbox = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local BOX, CUSHION, GOLD, STONE = Color3.fromRGB(44, 48, 104), Color3.fromRGB(240, 234, 222), Color3.fromRGB(236, 190, 80), Color3.fromRGB(206, 240, 255)
	local foot = -1.2 * k
	local SP = Enum.Material.SmoothPlastic
	local FACE = CFrame.Angles(0, math.pi / 2, 0) -- a Cylinder's axis (its X) front to back: a ring seen from the front
	local open = math.rad(100)
	-- the lid: turned `open` about the hinge line (along x at the box's back top edge); closed it would lie on the box
	local hinge = Vector3.new(0, foot + 0.5 * k, 0.55 * k)
	local lid = CFrame.new(hinge) * CFrame.Angles(open, 0, 0) * CFrame.new(0, 0.1 * k, -0.55 * k)
	local ringY = foot + 0.76 * k -- the ring's middle: it stands 0.08 into the cushion (whose top is 0.54 over the foot)
	return {
		{ name = "Box", size = Vector3.new(1.3, 0.5, 1.1) * k, at = CFrame.new(0, foot + 0.25 * k, 0), color = BOX, material = SP },
		{ name = "Cushion", size = Vector3.new(1.1, 0.14, 0.9) * k, at = CFrame.new(0, foot + 0.47 * k, 0), color = CUSHION, material = Enum.Material.Fabric },
		{ name = "Lid", size = Vector3.new(1.3, 0.2, 1.1) * k, at = lid, color = BOX, material = SP },
		{ name = "Ring", size = Vector3.new(0.12, 0.6, 0.6) * k, at = CFrame.new(0, ringY, 0) * FACE, color = GOLD, material = Enum.Material.Metal, shape = Enum.PartType.Cylinder, reflectance = 0.2 },
		{ name = "RingHole", size = Vector3.new(0.14, 0.4, 0.4) * k, at = CFrame.new(0, ringY, 0) * FACE, color = BOX, material = SP, shape = Enum.PartType.Cylinder },
		{ name = "Stone", size = Vector3.new(0.3, 0.3, 0.3) * k, at = CFrame.new(0, ringY + 0.4 * k, 0), color = STONE, material = SP, shape = Enum.PartType.Ball, reflectance = 0.35 },
	}
end, { color = Color3.fromRGB(210, 230, 255), range = 9, brightness = 1.5 }, 0.5, 0.08, 1.2)

-- THE ITEMS OF EVERY CITY (v10, 2026-11-22, contract Y: a bank and stores in every city, each its own item; the user's
-- rule: new content is never 1:1). Made by `rigid` as the others are: a few plain parts, one tone a material, real
-- shapes (no texture, no painted detail), turning slowly and bobbing about the place's spot; a bank's sized for its
-- Diamond.size 1.5 (at most 8 parts), a store's for 1.2 (at most 6); every light dimmer than the diamond's (range 12,
-- brightness 2: tools/alarm_check.lua holds them to it). WHOSE: what each item is, every part, size, colour and light
-- are the v10 agent's.
local GOLD10 = Color3.fromRGB(236, 190, 80)
local UPRIGHT10 = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's axis (its X) upright
local FACING10 = CFrame.Angles(0, math.pi / 2, 0) -- a Cylinder's axis (its X) front to back: a disc seen from the front

-- torch (NEON HARBOR's bank): a gold torch held up: the grip, a band, the wider upper handle, the cup, and the flame
-- (an outer and an inner ball, plain orange and yellow): 6 parts. 0.72 across, 2.55 tall at size 1.5; its foot 1.3 under the spot.
ITEMS.torch = rigid(function(D: any): { Piece }
	local k = D.size / 1.5
	local base = -1.3 * k
	local M, N = Enum.Material.Metal, Enum.Material.SmoothPlastic -- (the coordinator, 2026-11-22: was Neon; no item part glows by material (alarm_check's rule: the bank stays dark at night); the item's own light carries the flame)
	return {
		{ name = "Grip", size = Vector3.new(1.0, 0.24, 0.24) * k, at = CFrame.new(0, base + 0.5 * k, 0) * UPRIGHT10, color = GOLD10, material = M, shape = Enum.PartType.Cylinder, reflectance = 0.15 },
		{ name = "Band", size = Vector3.new(0.1, 0.4, 0.4) * k, at = CFrame.new(0, base + 1.0 * k, 0) * UPRIGHT10, color = Color3.fromRGB(176, 132, 52), material = M, shape = Enum.PartType.Cylinder },
		{ name = "Handle", size = Vector3.new(0.7, 0.36, 0.36) * k, at = CFrame.new(0, base + 1.35 * k, 0) * UPRIGHT10, color = GOLD10, material = M, shape = Enum.PartType.Cylinder, reflectance = 0.15 },
		{ name = "Cup", size = Vector3.new(0.3, 0.72, 0.72) * k, at = CFrame.new(0, base + 1.85 * k, 0) * UPRIGHT10, color = GOLD10, material = M, shape = Enum.PartType.Cylinder, reflectance = 0.15 },
		{ name = "Flame", size = Vector3.new(0.56, 0.62, 0.56) * k, at = CFrame.new(0, base + 2.24 * k, 0), color = Color3.fromRGB(255, 132, 40), material = N, round = true },
		{ name = "FlameCore", size = Vector3.new(0.3, 0.38, 0.3) * k, at = CFrame.new(0, base + 2.2 * k, 0), color = Color3.fromRGB(255, 226, 120), material = N, round = true },
	}
end, { color = Color3.fromRGB(255, 176, 96), range = 10, brightness = 1.6 }, 0.55, 0.08, 1.3)

-- snowflake (SUMMIT CITY's bank): a gold snowflake standing upright: three long arms crossing at 60 degrees, three
-- shorter spokes between them (at 30 degrees to the arms: twelve points in all) and an ice-blue hub in the middle:
-- 7 parts. 1.9 across, upright, at size 1.5.
ITEMS.snowflake = rigid(function(D: any): { Piece }
	local k = D.size / 1.5
	local M = Enum.Material.Metal
	local out: { Piece } = {}
	for i = 0, 2 do
		out[#out + 1] = { name = "Arm" .. (i + 1), size = Vector3.new(0.16, 1.9, 0.16) * k, at = CFrame.Angles(0, 0, math.rad(60 * i)), color = GOLD10, material = M, reflectance = 0.2 }
	end
	for i = 0, 2 do
		out[#out + 1] = { name = "Spoke" .. (i + 1), size = Vector3.new(0.12, 1.0, 0.14) * k, at = CFrame.Angles(0, 0, math.rad(60 * i + 30)), color = Color3.fromRGB(214, 160, 60), material = M, reflectance = 0.2 }
	end
	out[#out + 1] = { name = "Hub", size = Vector3.new(0.22, 0.5, 0.5) * k, at = FACING10, color = Color3.fromRGB(176, 222, 255), material = Enum.Material.Ice, shape = Enum.PartType.Cylinder }
	return out
end, { color = Color3.fromRGB(200, 230, 255), range = 10, brightness = 1.5 }, 0.5, 0.1, 1.1)

-- lucky7 (CHIP EXCHANGE): a gold seven on a black stand, a red stone set in its top bar: 4 parts. 1.2 across, 2.1 tall.
ITEMS.lucky7 = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local foot = -1.2 * k
	local tilt = math.atan2(0.6, 1.7) -- the stem's lean from upright: its top over the top bar's right end
	return {
		{ name = "Stand", size = Vector3.new(1.2, 0.25, 0.6) * k, at = CFrame.new(0, foot + 0.125 * k, 0), color = Color3.fromRGB(28, 28, 32), material = Enum.Material.SmoothPlastic },
		{ name = "TopBar", size = Vector3.new(1.0, 0.28, 0.26) * k, at = CFrame.new(0, foot + 1.96 * k, 0), color = GOLD10, material = Enum.Material.Metal, reflectance = 0.2 },
		{ name = "Stem", size = Vector3.new(0.28, 1.8, 0.26) * k, at = CFrame.new(0.2 * k, foot + 1.1 * k, 0) * CFrame.Angles(0, 0, -tilt), color = GOLD10, material = Enum.Material.Metal, reflectance = 0.2 },
		{ name = "Stone", size = Vector3.new(0.2, 0.2, 0.2) * k, at = CFrame.new(-0.3 * k, foot + 1.96 * k, -0.16 * k), color = Color3.fromRGB(214, 40, 52), material = Enum.Material.SmoothPlastic, shape = Enum.PartType.Ball, reflectance = 0.3 },
	}
end, { color = Color3.fromRGB(255, 214, 130), range = 9, brightness = 1.4 }, 0.6, 0.08, 1.4)

-- surfboard (SURF SHOP): a small gold board standing on its tail in a wooden stand, a teal stripe down its middle
-- (standing 0.02 out of both faces) and its fin: 4 parts. 0.9 across, 2.4 tall.
ITEMS.surfboard = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local foot = -1.2 * k
	return {
		{ name = "Stand", size = Vector3.new(1.0, 0.2, 0.6) * k, at = CFrame.new(0, foot + 0.1 * k, 0), color = Color3.fromRGB(110, 76, 48), material = Enum.Material.Wood },
		{ name = "Board", size = Vector3.new(0.9, 2.2, 0.18) * k, at = CFrame.new(0, foot + 1.3 * k, 0), color = GOLD10, material = Enum.Material.Metal, round = true, reflectance = 0.15 },
		{ name = "Stripe", size = Vector3.new(0.14, 1.9, 0.22) * k, at = CFrame.new(0, foot + 1.3 * k, 0), color = Color3.fromRGB(32, 148, 148), material = Enum.Material.SmoothPlastic, round = true },
		{ name = "Fin", size = Vector3.new(0.06, 0.32, 0.3) * k, at = CFrame.new(0, foot + 0.55 * k, 0.2 * k), color = Color3.fromRGB(32, 148, 148), material = Enum.Material.SmoothPlastic },
	}
end, { color = Color3.fromRGB(255, 226, 150), range = 9, brightness = 1.4 }, 0.6, 0.08, 1.3)

-- fish (FISH MARKET): a gold fish on a block of ice: the ice, the body (an ellipsoid on its belly), the tail and the
-- dorsal fin (each a square turned 45 degrees: a diamond), a black eye standing out of its side: 5 parts. 1.6 across.
ITEMS.fish = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local foot = -1.2 * k
	local DIAMOND = CFrame.Angles(0, 0, math.rad(45))
	return {
		{ name = "Ice", size = Vector3.new(1.6, 0.4, 0.9) * k, at = CFrame.new(0, foot + 0.2 * k, 0), color = Color3.fromRGB(190, 226, 240), material = Enum.Material.Ice },
		{ name = "Body", size = Vector3.new(1.2, 0.58, 0.34) * k, at = CFrame.new(0.05 * k, foot + 0.68 * k, 0), color = GOLD10, material = Enum.Material.Metal, round = true, reflectance = 0.2 },
		{ name = "Tail", size = Vector3.new(0.38, 0.38, 0.1) * k, at = CFrame.new(-0.66 * k, foot + 0.7 * k, 0) * DIAMOND, color = GOLD10, material = Enum.Material.Metal, reflectance = 0.2 },
		{ name = "DorsalFin", size = Vector3.new(0.3, 0.3, 0.08) * k, at = CFrame.new(0.05 * k, foot + 0.96 * k, 0) * DIAMOND, color = Color3.fromRGB(214, 160, 60), material = Enum.Material.Metal },
		{ name = "Eye", size = Vector3.new(0.12, 0.12, 0.38) * k, at = CFrame.new(0.42 * k, foot + 0.74 * k, 0), color = Color3.fromRGB(20, 20, 24), material = Enum.Material.SmoothPlastic, round = true },
	}
end, { color = Color3.fromRGB(220, 236, 255), range = 9, brightness = 1.4 }, 0.5, 0.08, 1.2)

-- phone (ELECTRONICS): a gold phone leaning back on its stand: the stand's foot and back, the phone, its dark screen
-- (0.01 out of the front) and the camera's lens on its back: 5 parts. 0.9 across, 1.9 tall.
ITEMS.phone = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local foot = -1.2 * k
	local lean = CFrame.Angles(math.rad(-12), 0, 0) -- (its top back, away from whoever faces it)
	local body = CFrame.new(0, foot + 1.05 * k, 0) * lean
	return {
		{ name = "Foot", size = Vector3.new(0.9, 0.12, 0.6) * k, at = CFrame.new(0, foot + 0.06 * k, 0), color = Color3.fromRGB(40, 42, 48), material = Enum.Material.Metal },
		{ name = "Back", size = Vector3.new(0.3, 0.9, 0.1) * k, at = CFrame.new(0, foot + 0.55 * k, 0.24 * k) * lean, color = Color3.fromRGB(40, 42, 48), material = Enum.Material.Metal },
		{ name = "Phone", size = Vector3.new(0.85, 1.6, 0.1) * k, at = body, color = GOLD10, material = Enum.Material.Metal, reflectance = 0.2 },
		{ name = "Screen", size = Vector3.new(0.75, 1.46, 0.02) * k, at = body * CFrame.new(0, 0, -0.06 * k), color = Color3.fromRGB(18, 22, 34), material = Enum.Material.SmoothPlastic, reflectance = 0.35 },
		{ name = "Lens", size = Vector3.new(0.04, 0.16, 0.16) * k, at = body * CFrame.new(0.24 * k, 0.6 * k, 0.07 * k) * FACING10, color = Color3.fromRGB(20, 20, 24), material = Enum.Material.SmoothPlastic, shape = Enum.PartType.Cylinder },
	}
end, { color = Color3.fromRGB(210, 230, 255), range = 9, brightness = 1.4 }, 0.6, 0.08, 1.3)

-- skis (SKI RENTAL): a pair of gold skis crossed in an X, their two poles crossed the other way behind them, a binding
-- where the skis cross: 5 parts. 1.4 across, 2.1 tall.
ITEMS.skis = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local M = Enum.Material.Metal
	local POLE = Color3.fromRGB(196, 200, 208)
	return {
		{ name = "SkiA", size = Vector3.new(0.22, 2.3, 0.08) * k, at = CFrame.Angles(0, 0, math.rad(25)), color = GOLD10, material = M, reflectance = 0.2 },
		{ name = "SkiB", size = Vector3.new(0.22, 2.3, 0.08) * k, at = CFrame.Angles(0, 0, math.rad(-25)) * CFrame.new(0, 0, 0.1 * k), color = GOLD10, material = M, reflectance = 0.2 },
		{ name = "PoleA", size = Vector3.new(2.0, 0.08, 0.08) * k, at = CFrame.new(0, 0, 0.22 * k) * CFrame.Angles(0, 0, math.rad(90 + 12)), color = POLE, material = M, shape = Enum.PartType.Cylinder },
		{ name = "PoleB", size = Vector3.new(2.0, 0.08, 0.08) * k, at = CFrame.new(0, 0, 0.3 * k) * CFrame.Angles(0, 0, math.rad(90 - 12)), color = POLE, material = M, shape = Enum.PartType.Cylinder },
		{ name = "Binding", size = Vector3.new(0.34, 0.3, 0.32) * k, at = CFrame.new(0, 0, 0.05 * k), color = Color3.fromRGB(40, 42, 48), material = Enum.Material.SmoothPlastic },
	}
end, { color = Color3.fromRGB(230, 240, 255), range = 9, brightness = 1.4 }, 0.5, 0.08, 1.2)

-- compass (AVIATOR SUPPLY): a gold compass standing upright facing out, its lid open behind it, leaning back 15
-- degrees on its hinge at the case's top: the case, the white face (0.02 out of the case), the needle's red north and
-- steel south halves, the lid: 5 parts. 1.1 across, 2.2 tall with the lid; its foot 1.3 under the spot.
ITEMS.compass = rigid(function(D: any): { Piece }
	local k = D.size / 1.2
	local M = Enum.Material.Metal
	local hinge = Vector3.new(0, -0.2, 0.09) * k
	return {
		{ name = "Case", size = Vector3.new(0.18, 1.1, 1.1) * k, at = CFrame.new(0, -0.75 * k, 0) * FACING10, color = GOLD10, material = M, shape = Enum.PartType.Cylinder, reflectance = 0.2 },
		{ name = "Face", size = Vector3.new(0.04, 0.92, 0.92) * k, at = CFrame.new(0, -0.75 * k, -0.1 * k) * FACING10, color = Color3.fromRGB(246, 242, 230), material = Enum.Material.SmoothPlastic, shape = Enum.PartType.Cylinder },
		{ name = "North", size = Vector3.new(0.09, 0.36, 0.04) * k, at = CFrame.new(0, -0.57 * k, -0.13 * k), color = Color3.fromRGB(206, 44, 52), material = Enum.Material.SmoothPlastic },
		{ name = "South", size = Vector3.new(0.09, 0.36, 0.04) * k, at = CFrame.new(0, -0.93 * k, -0.13 * k), color = Color3.fromRGB(176, 182, 190), material = M },
		{ name = "Lid", size = Vector3.new(0.12, 1.1, 1.1) * k, at = CFrame.new(hinge) * CFrame.Angles(math.rad(15), 0, 0) * CFrame.new(0, 0.55 * k, 0) * FACING10, color = GOLD10, material = M, shape = Enum.PartType.Cylinder, reflectance = 0.2 },
	}
end, { color = Color3.fromRGB(255, 226, 150), range = 9, brightness = 1.4 }, 0.5, 0.08, 1.2)

-- HALO ROBBERY 2026-11-25 BEGIN (contract S4b): core (HALO CITY's bank): a gold capsule standing on a dark foot, a cyan
-- band round its middle and a thinner magenta one above it (the Double Helix's two colours; each band 0.03 proud of the
-- body: a second tone by shape, not paint): the foot, the body, its two ball ends, the two bands: 6 parts (a bank's cap 8).
-- 0.72 across, 2.36 tall at size 1.5; its foot 1.3 under the spot, as the chips'. No part glows by material (alarm_check's
-- rule); its light is cyan and no brighter than the diamond's. WHOSE: the item and its look are the S4 designer's; every
-- size here is the S4b builder's.
ITEMS.core = rigid(function(D: any): { Piece }
	local k = D.size / 1.5
	local base = -1.3 * k
	local M, SP = Enum.Material.Metal, Enum.Material.SmoothPlastic
	local r = 0.33 * k -- the body's radius = its ends'
	local low, high = base + 0.2 * k + r, base + 0.2 * k + r + 1.5 * k -- the two ends' middles (the body runs between them)
	local mid = (low + high) / 2
	return {
		{ name = "Body", size = Vector3.new(high - low, 2 * r, 2 * r), at = CFrame.new(0, mid, 0) * UPRIGHT10, color = GOLD10, material = M, shape = Enum.PartType.Cylinder, reflectance = 0.2 },
		{ name = "EndLow", size = Vector3.new(2 * r, 2 * r, 2 * r), at = CFrame.new(0, low, 0), color = GOLD10, material = M, shape = Enum.PartType.Ball, reflectance = 0.2 },
		{ name = "EndHigh", size = Vector3.new(2 * r, 2 * r, 2 * r), at = CFrame.new(0, high, 0), color = GOLD10, material = M, shape = Enum.PartType.Ball, reflectance = 0.2 },
		{ name = "BandCyan", size = Vector3.new(0.16 * k, 2 * r + 0.06 * k, 2 * r + 0.06 * k), at = CFrame.new(0, mid, 0) * UPRIGHT10, color = Color3.fromRGB(70, 200, 230), material = SP, shape = Enum.PartType.Cylinder },
		{ name = "BandMagenta", size = Vector3.new(0.08 * k, 2 * r + 0.06 * k, 2 * r + 0.06 * k), at = CFrame.new(0, mid + 0.36 * k, 0) * UPRIGHT10, color = Color3.fromRGB(224, 68, 210), material = SP, shape = Enum.PartType.Cylinder },
		{ name = "Foot", size = Vector3.new(0.2 * k, 1.0 * k, 1.0 * k), at = CFrame.new(0, base + 0.1 * k, 0) * UPRIGHT10, color = Color3.fromRGB(36, 40, 48), material = M, shape = Enum.PartType.Cylinder },
	}
end, { color = Color3.fromRGB(110, 230, 255), range = 10, brightness = 1.6 }, 0.5, 0.08, 1.2)
-- HALO ROBBERY 2026-11-25 END

-- everything drawn for `place` (its frame `o`), unseen until step shows it: it becomes the current place
local function build(place: any, o: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "BankHeistFx"
	folder.Parent = workspace
	fx = folder
	cur, origin = place, o
	local n = 0
	for _, l in place.Lasers do
		n += if l.kind == "blink" then #l.ys else 1
	end
	for i = 1, n do
		rods[i] = { part = rod(folder), on = false }
	end
	-- the emitter housings, placed where each beam is now (a blink gate's where its bars are while on)
	local rot = o - o.Position
	local upright = rot * CFrame.Angles(0, 0, math.pi / 2)
	local now = workspace:GetServerTimeNow()
	local frames: { CFrame } = {}
	for _, l in place.Lasers do
		local t = now
		if l.kind == "blink" then
			t = (0.01 - (l.phase or 0)) * (l.on + l.off) -- a moment the gate is on
		end
		local beams = BankHeist.beams(place, l, t)
		local slots = if l.kind == "blink" then #l.ys else 1
		for k = 1, slots do
			local h: Housing = { parts = {}, lenses = {}, moving = l.kind == "sweep" or l.kind == "rise" or l.kind == "post", lens = 0, at = nil }
			for e = 1, 4 do
				local p = housingPart(folder, e % 2 == 0)
				h.parts[e] = p
				housingParts[#housingParts + 1] = p
				if e % 2 == 0 then
					h.lenses[#h.lenses + 1] = p
				end
			end
			local b = beams[k]
			if b then
				housingFrames(o, rot, upright, b, frames)
				for e = 1, 4 do
					h.parts[e].CFrame = frames[e]
				end
				h.at = frames[1]
			end
			housings[#housings + 1] = h
		end
	end
	-- the item on the podium (the place's kind; one this file does not know is drawn as the diamond)
	local D = place.Diamond
	itemKind = ITEMS[place.item.kind] or ITEMS.diamond
	item = itemKind.build(folder, D)
	itemAt = BankHeist.toWorld(o, D.u, D.y, D.d)
	-- the time left, over the podium (studs-sized: it keeps its size in the world)
	local anchor = Instance.new("Part")
	anchor.Name = "Podium"
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery, anchor.CastShadow = true, false, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(BankHeist.toWorld(o, D.u, D.y + 0.4, D.d))
	anchor.Parent = folder
	local bb = Instance.new("BillboardGui")
	bb.Name = "ReadyIn"
	bb.Size = UDim2.fromScale(5, 1.8)
	bb.LightInfluence = 0
	bb.MaxDistance = 90
	bb.Enabled = false
	bb.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 255, 255)
	t.TextStrokeColor3 = Color3.fromRGB(20, 24, 30)
	t.TextStrokeTransparency = 0
	t.Text = ""
	t.Parent = bb
	clockGui, clockText = bb, t
	-- the alarm's lamp: where the place says and reaching as far as it says (v9: BankHeist.lamp; a bank's is the middle
	-- of its hall, 9 up, Alarm.Lamp.Range, as before; a store's own, so it lights nothing outside the shop)
	local lampU, lampY, lampD, lampRange = BankHeist.lamp(place)
	local lampAt = Instance.new("Attachment")
	lampAt.Name = "Alarm"
	lampAt.Parent = anchor
	lampAt.WorldPosition = BankHeist.toWorld(o, lampU, lampY, lampD)
	local al = Instance.new("PointLight")
	al.Color = Color3.fromRGB(255, 40, 30)
	al.Range, al.Brightness, al.Shadows, al.Enabled = lampRange, 0, false, false
	al.Parent = lampAt
	alarm = al
	-- the alarm's sound: one looped 3D Sound on the lamp's Attachment (it goes with the bank's client anchor), not playing
	local AS = BankHeist.Alarm.Sound
	if AS.Enabled then
		local s = Instance.new("Sound")
		s.Name = "Alarm"
		s.SoundId = "rbxassetid://" .. tostring(AS.Id)
		s.Looped = true
		s.Volume = AS.Volume
		s.RollOffMode = Enum.RollOffMode.Linear
		-- (a place may carry its own reach: a store's is its shop, a bank's Alarm.Sound's as before)
		local reach = place.Sound
		s.RollOffMinDistance = if reach then reach.Min else AS.Min
		s.RollOffMaxDistance = if reach then reach.Max else AS.Max
		s.SoundGroup = sfxGroup(AS.Group)
		s.Parent = lampAt
		siren = s
	end
end

-- The current place's effects, gone whole: its folder (the rods, the housings, the item, the countdown, the lamp and the
-- sound are all under it; a playing sound stops with it) and every reference to them. No current place after it.
local function clear()
	if fx then
		fx:Destroy()
	end
	fx = nil
	cur, origin = nil, nil
	table.clear(rods)
	table.clear(housings)
	table.clear(housingParts)
	table.clear(movedParts)
	table.clear(movedCFs)
	item, itemKind = nil, nil
	clockGui, clockText, alarm, siren = nil, nil, nil, nil
	sirenOn, shown, housingShown, flashing = false, false, false, false
	lastClock = ""
	state.ready, state.beams, state.lenses = false, 0, 0
	roomLamps = nil -- HALO ROBBERY 2026-11-25 (they were under fx: gone with it)
end

-- HALO ROBBERY 2026-11-25 BEGIN: a `clientLamps` place's room lamps (BankHeist.RoomLamps: the bank builder's own eight
-- down cones, which its building does not lay), on (`on` true: made once, under the place's fx folder) or off (destroyed).
-- Called at the PickEvery cadence, never a frame: made when the camera comes within Near of the drawn place, destroyed as
-- it leaves (so a far player carries no light of it), with the place's other effects. A place without `clientLamps`: nothing.
local function setRoomLamps(on: boolean)
	if not on then
		if roomLamps then
			roomLamps:Destroy()
			roomLamps = nil
		end
		return
	end
	local P, o, f = cur, origin, fx
	if roomLamps or not P or not o or not f or P.clientLamps ~= true then
		return
	end
	local RL = BankHeist.RoomLamps
	local folder = Instance.new("Folder")
	folder.Name = "RoomLamps"
	local holder = Instance.new("Part")
	holder.Name = "Lamps"
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = o
	holder.Parent = folder
	for i, l in RL.List do
		local a = Instance.new("Attachment")
		a.Name = "Lamp" .. i
		a.Parent = holder
		a.WorldCFrame = CFrame.new(BankHeist.toWorld(o, l.u, l.y, l.d)) -- (upright: the cone shines straight down, as downLamp's)
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Bottom
		s.Angle, s.Range, s.Brightness, s.Shadows = l.angle, l.range, l.bright, false
		s.Color = if l.cool then RL.Cool else RL.Warm
		s.Parent = a
	end
	folder.Parent = f
	roomLamps = folder
end
-- HALO ROBBERY 2026-11-25 END

-- Which place to draw, with the camera at `pos`: the nearest whose frame part is there and within Near. What is built stays
-- while its frame is where it was and nothing else is in range (step hides it beyond Near), and while the camera is still
-- within Near of it and the other place is not nearer by Swap; otherwise it is cleared, and the nearest (if any) built.
local function pick(pos: Vector3)
	local place, o, dist = BankHeist.nearest(pos, BankHeist.Near)
	local c = cur
	if c then
		local mine = BankHeist.origin(c)
		if mine and mine == origin then
			if not place or place == c then
				return
			end
			local d = (pos - mine.Position).Magnitude
			if d < BankHeist.Near and dist and dist > d - BankHeist.Swap then
				return
			end
		end
		clear() -- (its frame part went or moved, or another place takes over)
	end
	if place and o then
		build(place, o)
	end
end

-- the alarm's sound on / off (change-only); from the top each time it starts
local function setSiren(on: boolean)
	if sirenOn == on then
		return
	end
	sirenOn = on
	local s = siren
	if not s then
		return
	end
	if on then
		if not s.SoundGroup then
			s.SoundGroup = sfxGroup(BankHeist.Alarm.Sound.Group) -- (SettingsController may make it after the build)
		end
		s.TimePosition = 0
		s:Play()
	else
		s:Stop()
	end
end

-- RUN's ScreenGui, made the first time (and again if it was removed): hidden, taking no input
local function runMake(): boolean
	local g = runGui
	if g and g.Parent and runLabel then
		return true
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return false
	end
	local R = BankHeist.Alarm.Run
	local gui = Instance.new("ScreenGui")
	gui.Name = "BankAlarmRun"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = R.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- (inside the safe area: no notch, no rounded corner)
	local t = Instance.new("TextLabel")
	t.Name = "Run"
	t.Text = R.Text
	t.Font = R.Font
	t.TextSize = 100 -- (Roblox's largest; the screen size comes from the UIScale)
	t.TextColor3 = R.Fill
	t.TextStrokeTransparency = 1 -- (no text shadow: the outline is the UIStroke)
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Active = false
	t.Selectable = false
	pcall(function()
		t.Interactable = false -- (never takes or blocks a tap)
	end)
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, R.Y) -- (each frame shown: BankHeist.runY, in px)
	t.Size = UDim2.fromOffset(0, 0)
	t.AutomaticSize = Enum.AutomaticSize.XY
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	line.Color = R.Line
	line.Thickness = 100 * R.Stroke
	line.LineJoinMode = Enum.LineJoinMode.Round
	line.Parent = t
	local sc = Instance.new("UIScale")
	sc.Parent = t
	t.Parent = gui
	gui.Parent = pg
	runGui, runLabel, runLine, runScale = gui, t, line, sc
	return true
end

local function runHide()
	runFrom = nil
	local g = runGui
	if g and g.Enabled then
		g.Enabled = false
	end
end

-- one frame of RUN at clock `clock` (os.clock), the pulse on the lamp's clock `now` (server time)
local function runStep(clock: number, now: number)
	local from, g, t, line, sc = runFrom, runGui, runLabel, runLine, runScale
	if not from or not g or not t or not line or not sc or not g.Parent then
		runHide()
		return
	end
	local age = clock - from
	local see = BankHeist.runSee(age)
	if not see then
		runHide()
		return
	end
	local screenH = g.AbsoluteSize.Y
	local px = BankHeist.runPx(screenH)
	local punch = BankHeist.runPunch(age)
	local pulse = BankHeist.runPulse(now)
	sc.Scale = px / 100 * punch * pulse
	local at = UDim2.new(0.5, 0, 0, BankHeist.runY(screenH))
	if t.Position ~= at then
		t.Position = at
	end
	if t.TextTransparency ~= see then
		t.TextTransparency = see
		line.Transparency = see
	end
	runState.age, runState.punch, runState.pulse, runState.px, runState.see = age, punch, pulse, px, see
	if not g.Enabled then
		g.Enabled = true
	end
end

local function runStart(clock: number)
	if not runMake() then
		return
	end
	runFrom = clock
end

-- alive with a body (RUN goes at once on a death, before the server's BankDiamond catches up)
local function alive(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function hideRods()
	for _, r in rods do
		if r.on then
			r.on = false
			r.part.Transparency = 1
		end
	end
	state.beams = 0
end

-- my feet on foot: (root, feet y in the world), nil in a seat or without a body
local function myBody(): (BasePart?, number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or hum.SeatPart or not root or not root:IsA("BasePart") then
		return nil, 0
	end
	return root, root.Position.Y - root.Size.Y / 2 - hum.HipHeight
end

local function step()
	local clock = os.clock()
	-- the alarm going off (BankDiamond false -> true): RUN on the screen, once per take; gone at once when the diamond is
	-- lost (BankDiamond off: died, left, or out of the building into the getaway) or I die
	local holding = player:GetAttribute("BankDiamond") == true
	-- STORES 2 2026-11-23: a shop's alarm goes off as I leave it with something taken (its getaway's start); a bank's at
	-- the take, as before (`alarmed` is `holding` for everything but a shop's getaway)
	local escaping = BankHeist.placeOfMission(player:GetAttribute("MissionId"))
	local alarmed = holding or (escaping ~= nil and escaping.shop ~= nil)
	if alarmed ~= wasHolding then
		wasHolding = alarmed
		if alarmed then
			runStart(clock)
		else
			runHide()
		end
	end
	if runFrom then
		if alive() then
			runStep(clock, workspace:GetServerTimeNow())
		else
			runHide()
		end
	end
	-- which place is drawn (every PickEvery s: the nearest within Near of the camera)
	local cam = workspace.CurrentCamera
	if cam and clock - lastPick >= BankHeist.PickEvery then
		lastPick = clock
		pick(cam.CFrame.Position)
		-- HALO ROBBERY 2026-11-25: a `clientLamps` place's room lamps, made / destroyed by the camera's distance (this cadence only)
		local c, co = cur, origin
		setRoomLamps(c ~= nil and co ~= nil and c.clientLamps == true and (cam.CFrame.Position - co.Position).Magnitude < BankHeist.Near)
	end
	local P, o = cur, origin
	if not P or not o then
		return -- (no place near, none built)
	end
	local near = cam ~= nil and (cam.CFrame.Position - o.Position).Magnitude < BankHeist.Near
	if not near then
		setSiren(false)
		if shown then
			shown = false
			hideRods()
			itemKind.show(item, false)
			if clockGui then
				clockGui.Enabled = false
			end
			if alarm then
				alarm.Enabled = false
			end
			showHousings(false)
		end
		return
	end
	if not shown then
		shown = true
		showHousings(true)
	end
	local now = workspace:GetServerTimeNow()
	local readyAt = player:GetAttribute(P.readyAttr)
	local robbed = BankHeist.placeOfMission(player:GetAttribute("MissionId"))
	local getaway = robbed ~= nil
	-- (the alarm sounds at the place that was robbed, not at another bank I pass during its getaway)
	setSiren(holding or robbed == P)
	local left = if type(readyAt) == "number" then readyAt - now else 0
	local ready = left <= 0 and not holding and not getaway
	state.ready, state.holding = ready, holding

	-- the beams
	local rot = o - o.Position
	local upright = rot * CFrame.Angles(0, 0, math.pi / 2)
	local wide = BankHeist.Beam.radius * 2
	local wantFlash = clock < flashUntil
	if wantFlash ~= flashing then
		flashing = wantFlash
		local c = if wantFlash then BankHeist.Beam.hitColor else BankHeist.Beam.color
		for _, r in rods do
			r.part.Color = c
		end
	end
	if ready then
		local i = 0
		local lit = 0
		local lensOn = if wantFlash then 2 else 1
		table.clear(movedParts)
		table.clear(movedCFs)
		for _, l in P.Lasers do
			local beams = BankHeist.beams(P, l, now)
			local slots = if l.kind == "blink" then #l.ys else 1
			for k = 1, slots do
				i += 1
				local r = rods[i]
				local b = beams[k]
				local h = housings[i]
				if h then
					setLens(h, if b then lensOn else 0)
					if b and h.moving then
						housingFrames(o, rot, upright, b, scratch)
						if h.at ~= scratch[1] then
							h.at = scratch[1]
							for e = 1, 4 do
								movedParts[#movedParts + 1] = h.parts[e]
								movedCFs[#movedCFs + 1] = scratch[e]
							end
						end
					end
				end
				if b then
					local a, c = BankHeist.toWorld(o, b.a.X, b.a.Y, b.a.Z), BankHeist.toWorld(o, b.b.X, b.b.Y, b.b.Z)
					local len = (c - a).Magnitude
					local size = Vector3.new(len, wide, wide)
					if r.part.Size ~= size then
						r.part.Size = size
					end
					local cf = CFrame.new((a + c) / 2) * (if b.post then upright else rot)
					if r.part.CFrame ~= cf then
						r.part.CFrame = cf
					end
					if not r.on then
						r.on = true
						r.part.Transparency = 0
					end
					lit += 1
				elseif r.on then
					r.on = false
					r.part.Transparency = 1
				end
			end
		end
		state.beams = lit
		state.lenses = lit
		if #movedParts > 0 then
			workspace:BulkMoveTo(movedParts, movedCFs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	else
		hideRods()
		darkLenses()
	end

	-- the item, or the time left
	itemKind.show(item, ready)
	local gemAt = itemAt
	if ready then
		itemKind.spin(item, gemAt, now)
	end
	if clockGui and clockText then
		local showClock = left > 0 and not holding and not getaway
		if clockGui.Enabled ~= showClock then
			clockGui.Enabled = showClock
		end
		if showClock then
			local s = math.max(0, math.ceil(left))
			local text = string.format("%d:%02d", s // 60, s % 60)
			if text ~= lastClock then
				lastClock = text
				clockText.Text = text
			end
		end
	end
	if alarm then
		local lampOn = holding or (robbed == P and P.shop ~= nil) -- STORES 2 2026-11-23: a shop's lamp pulses through its getaway
		if alarm.Enabled ~= lampOn then
			alarm.Enabled = lampOn
		end
		if lampOn then
			-- Low .. High as seen: the look's exposure taken out, so the night look (x 2.4) does not burn it out
			local AL = BankHeist.Alarm.Lamp
			local seen = (AL.Low + AL.High) / 2 + (AL.High - AL.Low) / 2 * math.sin(now * AL.Speed)
			alarm.Brightness = seen / 2 ^ Lighting.ExposureCompensation
		end
	end

	-- me against the beams, and at the diamond
	if not ready then
		return
	end
	local root, feetY = myBody()
	if not root then
		return
	end
	local u, _, d = BankHeist.toLocal(o, root.Position)
	local feet = feetY - o.Position.Y
	if clock >= safeUntil and BankHeist.touched(P, now, u, feet, d) then
		safeUntil = clock + 0.9
		flashUntil = clock + 0.25
		local S = P.Start
		local char = player.Character
		if char then
			local at = BankHeist.toWorld(o, S.u, 0, S.d) + Vector3.new(0, root.Position.Y - feetY, 0)
			char:PivotTo(CFrame.new(at) * rot)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return
	end
	if (root.Position - gemAt).Magnitude < P.Diamond.reach and clock - askedAt > 0.6 then
		askedAt = clock
		Net.send("BankDiamond")
	end
end

function BankHeistController.debug(): any
	return {
		place = if cur then cur.id else nil,
		ready = state.ready,
		holding = state.holding,
		beams = state.beams,
		shown = shown,
		emitters = #housingParts,
		lensesLit = state.lenses,
		alarmSound = siren ~= nil and siren.Playing,
		alarmWanted = sirenOn,
		run = runFrom ~= nil and runGui ~= nil and runGui.Enabled,
		runAge = runState.age,
		runPunch = runState.punch,
		runPulse = runState.pulse,
		runPx = runState.px,
		runSee = runState.see,
	}
end

-- STORES 2 2026-11-23: the item drawings, for Controllers/StoreShelfController (a shop's things on its shelves are
-- these same drawings, smaller, with no light)
BankHeistController.ITEMS = ITEMS

function BankHeistController:Init() end

function BankHeistController:Start()
	-- (nothing is built here: step looks for the nearest place every PickEvery s and builds it when the camera is near one)
	RunService.RenderStepped:Connect(step)
end

return BankHeistController
