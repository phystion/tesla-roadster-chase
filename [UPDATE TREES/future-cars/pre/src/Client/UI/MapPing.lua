--!strict
-- MapPing (heist, MAP): guidance to your waypoint, the "ping" (UI/MapMarkers.setWaypoint: a tap on the world map,
-- or on a place there). User, 2026-11-06: "For pings also put a gyroscope arrow on screen and put how many m away",
-- "ping should be a billboard gui in map", then "make indicator bottom of screen not top and dont add backdrop or
-- anything behind it. should be centered arrow and m text under it".
--   * At the bottom of the screen, in the middle: a real 3D arrow (parts in a WorldModel in a ViewportFrame) that
--     turns in 3D to point at the ping as seen from your camera (left / right by the heading, tilted up or down by
--     the height, pointing at you when it's behind you), and right under it, centred, the distance in metres (the
--     game's metre: STUDS_PER_M 2.5, ProgressionService's; an exact waypoint (a real place, or a quest objective up in
--     the air: MISSION's MapMarkers.setWaypoint(pos, true, tag)) counts its real height, a tap on the open map the
--     flat distance). Nothing behind them: the text has a dark outline (the HUD's bare popup text: charcoal, 2) so it
--     reads on any background. Its own ScreenGui in the HUD's space (CoreUISafeInsets) and sized with the HUD's scale
--     (UIController's: the arrow, the text and their gaps grow with the HUD on every device), always inside the safe
--     area.
--   * Where, worked out every PLACE_EVERY s from the live HUD's real boxes (AbsolutePosition / AbsoluteSize of what
--     is on screen: the HUD (UIController.hud: the touch steering pad / joystick, GAS / BRAKE, BOOST / FLY, the speed
--     pill or dial, TELEPORT TO ROAD (RoadButton, on the HUD's drive layer), ENTER, CALL CAR, the cash ...),
--     MissionHud (its tracker and banners), Roblox's own touch controls): as low as it goes in the middle of the
--     screen, just above whatever stands there (phones: the speed pill, and TELEPORT TO ROAD on top of it while that
--     shows; it always sits right above TELEPORT TO ROAD, never in a gap under it). It goes up at once (never over a
--     button that has just appeared) and eases back down. Never higher
--     than TOP_LIMIT of the safe area (the top is the HUD's and the banners'): with no room down there it hides
--     until there is (a mission banner over a stuck car on a small phone, for a moment).
--   * In the world at the ping: a marker (a BillboardGui on a client-only part): the waypoint's pin badge on a small
--     stem, over walls (AlwaysOnTop), the same size on screen from any distance so it is seen from far (on purpose
--     not a studs-sized WorldBillboard board: those shrink away with distance). An exact waypoint's marker, arrow and
--     metres keep its real height (a token in mid-air stays in mid-air); a tap on the open map has no height (y 0), so
--     its marker stands on the ground found under it once that ground has streamed in. A click or a tap on the marker
--     clears the ping (2026-11-07, user: "make it so clicking the ping billboard gui removes it in world"; the
--     BillboardGui lives in PlayerGui, adorned to its part, for that); the arrow at the bottom isn't a button.
--   * Arrived (within ARRIVE studs on the map, and ARRIVE_UP of height for a real place) = the ping is cleared, and
--     all of it goes. (This rule was MissionController's, with its screen-edge arrow for the pin: both moved here, so
--     there is one guide for the ping; mission objectives keep their own beacon and arrow.)
--   * Hidden: in menus / the garage, in a talk (TalkActive) and while a call card is open (TalkPanel's HeistCall: a
--     talk from afar), with HIDE HUD (SettingHideHud); the on-screen part also while the world map
--     is open.
--   * Only its own marker (2026-11-07, user: "see a random ping not sure if thats from testing": an edit-mode code check
--     had left a HeistPingLocal, its marker on, at (0, 1.5, -400) in the place, and every Play copied it in): the folder
--     it makes carries this session's FOLDER_TOKEN; :Start removes every other HeistPingLocal in the Workspace, there at
--     the start or arriving later (streaming). In edit mode a build goes only where a check puts it (opts.world), never
--     into the place.
--   * The way up to a person on a climb (2026-11-07, user: "For the final quest make the ping on the start of the parkour
--     first the building not the floating patform", then "Yes, SKYE too"): a ping on THE BOSS or SKYE (the Sky Deck) points
--     its marker, arrow and metres at the top of Uptown K's east wall first, at the first jump (S1) once you're on the
--     roof, then at them (Rules.pingVia from where you are; Places climb_boss `pingVia`). The ping stays on the person (the
--     maps' pin, arrival there).
--   * Races (2026-11-07, user: "for races add the arrow at the bottom of the screen for checkpoints . so use the arrow used
--     in pings"): on the grid and from GO until your finish (RaceState Grid / Racing; ground and sky races) the same
--     arrow and metres, in the same place, point at your next checkpoint (RaceNext's gate). One arrow: meanwhile the
--     ping's own arrow and world marker don't show and nothing arrives at it; the ping is kept and comes back as it was
--     (the finish, the race over, leaving it). The gate's data at run time (RaceController.track: TrackKit.resolve's cps;
--     the track's rings), see "The race's checkpoint arrow" below.
-- Client-only, nothing on require; :Start builds it. Test hooks: MapPing.debug (tools/ping_check.lua; the race arrow:
-- backups/2026-11-07-race-arrow/tools/race_arrow_check.lua).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local FOLDER_NAME = "HeistPingLocal"
local FOLDER_TOKEN = HttpService:GenerateGUID(false) -- (this session's: a folder without it was never made here)

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MapIcons = require(script.Parent:WaitForChild("MapIcons"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local MinimapPOI = require(script.Parent:WaitForChild("MinimapPOI"))

local C, F = UIKit.C, UIKit.F
local frame, new = UIKit.frame, UIKit.new

local MapPing = {}
MapPing.debugForce = nil :: any -- (edit-mode previews: { from = Vector3, cam = CFrame }: in the world, not hidden)
MapPing.debugPlayer = nil :: any -- (code checks: a stand-in LocalPlayer: GetAttribute, FindFirstChildOfClass)
MapPing.debugInstant = false -- (code checks: no easing, the indicator is where it is going)
MapPing.debugRace = nil :: any -- (code checks: { rc = RaceController, kit = TrackKit, tracks = RaceTracks, pos = Vector3? })

MapPing.STUDS_PER_M = 2.5 -- the game's metre (ServerScriptService.Services.ProgressionService STUDS_PER_M)
local ARRIVE = 40 -- studs on the map from the ping: arrived
local ARRIVE_UP = 30 -- ...and, for a real place with its height, within this many studs up or down
local EASE = 14 -- the arrow's turn, per second (1 - e^-EASE dt of the way each frame)
local RACE_EASE = 30 -- the race arrow's (at race speed the view turns 100-300 deg/s: at 14 it trailed by up to 20 deg)
local MAX_TILT = 0.62 -- the arrow tips up / down at most this much (sine): always readable
local RENDER_NAME = "HeistMapPing"
-- the indicator, in HUD units (UIController's scale makes them screen px)
local ARROW, ARROW_PHONE = 58, 50 -- the arrow's view (square; the arrow fills about two thirds of it, room to turn)
local TEXT, TEXT_PHONE = 19, 16 -- the distance's text size
MapPing.WIDE = 96 -- the indicator's box across (the widest distance, "9,990 m", fits: tools/ping_check.lua)
local UNDER = 0.84 -- the distance's top at this share of the arrow's view (the view's lower edge is empty)
local GAP = 10 -- kept free between the indicator and what it stands above
local BOTTOM, BOTTOM_PHONE = 12, 8 -- over the safe area's bottom edge
MapPing.TOP_LIMIT = 0.35 -- never higher than this share of the safe area, from its top
local PLACE_EVERY = 0.25 -- s between placements (AbsolutePosition reads lay the HUD out: not every frame)
local EASE_DOWN = 0.18 -- s: back down when what it stood above has gone (up is at once)

local player = Players.LocalPlayer
local UI: any = nil
local G: any = nil -- the built pieces

local function lp(): any
	return MapPing.debugPlayer or player
end

local function getUI(): any
	if not UI then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("UIController") :: any) :: any
		end)
		UI = if ok then mod else nil
	end
	return UI
end

local worldMapMod: any = false
local function worldMapOpen(): boolean
	if worldMapMod == false then
		local m = script.Parent:FindFirstChild("WorldMap")
		local ok, mod = false, nil
		if m then
			ok, mod = pcall(require, m)
		end
		worldMapMod = if ok and type(mod) == "table" then mod else nil
	end
	return worldMapMod ~= nil and worldMapMod.isOpen ~= nil and worldMapMod.isOpen()
end

local function playerGui(): Instance?
	local p = lp()
	if p == nil then
		return nil
	end
	local ok, pg = pcall(function()
		return p:FindFirstChildOfClass("PlayerGui")
	end)
	return if ok then pg else nil
end

-- a layer that is on: a ScreenGui enabled, a GuiObject visible (code checks stand frames in for ScreenGuis)
local function layerOn(x: Instance): boolean
	if x:IsA("LayerCollector") then
		return x.Enabled
	elseif x:IsA("GuiObject") then
		return x.Visible
	end
	return true
end

-- "350 m", "1,240 m"
function MapPing.metres(studs: number): string
	local m = studs / MapPing.STUDS_PER_M
	local r = if m < 100 then math.floor(m + 0.5) else math.floor(m / 10 + 0.5) * 10
	return UIKit.commas(r) .. " m"
end

-- The arrow's direction in its viewport, from the camera to the ping: -Z = straight ahead of where the camera
-- looks (flat), +X = to its right, +Y = up; the tilt kept under MAX_TILT. A view turned over with the car (2026-11-07,
-- for the race arrow: CameraController rolls with the car on Stick surfaces, a loop, a wall ride) goes by the camera's
-- own axes instead (where the target is on the screen): from ROLL_FLAT of its UpVector's height down to ROLL_CAM the
-- level view hands over to it, so the arrow neither mirrors upside down nor spins as the view looks straight up. An
-- upright view (every drive off a loop or a wall, every walk) is exactly the level one, as before.
local ROLL_FLAT, ROLL_CAM = 0.8, 0.45
function MapPing.direction(camCF: CFrame, target: Vector3): Vector3
	local look = camCF.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		local up = camCF.UpVector
		flat = Vector3.new(up.X, 0, up.Z) -- (looking straight down: the screen's up is "ahead")
	end
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(0, 0, -1)
	end
	local basis = CFrame.lookAt(Vector3.zero, flat.Unit)
	local v = target - camCF.Position
	local d = basis:VectorToObjectSpace(v)
	if d.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	d = d.Unit
	local k = math.clamp((ROLL_FLAT - camCF.UpVector.Y) / (ROLL_FLAT - ROLL_CAM), 0, 1)
	if k > 0 then
		local dc = camCF:VectorToObjectSpace(v).Unit
		local mix = d:Lerp(dc, k)
		d = if mix.Magnitude > 1e-3 then mix.Unit else dc
	end
	local h = Vector2.new(d.X, d.Z)
	local y = math.clamp(d.Y, -MAX_TILT, MAX_TILT)
	local hl = math.sqrt(math.max(0, 1 - y * y))
	if h.Magnitude < 1e-3 then
		h = Vector2.new(0, -1)
	end
	h = h.Unit * hl
	return Vector3.new(h.X, y, h.Y)
end

---------------------------------------------------------------------------------------------------------------------
-- The 3D arrow (lies flat, points -Z; parts in a WorldModel so turning it every frame costs nothing)
---------------------------------------------------------------------------------------------------------------------
local function arrowModel(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Arrow"
	local t = 0.42
	local function part(name: string, size: Vector3, cf: CFrame, col: Color3, wedge: boolean)
		local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = col
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
	end
	-- one arrow: a head of two wedges (tip at z -1.5, base along z -0.1, 2.3 wide) and a shaft
	local function arrow(k: number, col: Color3, y: number, tag: string)
		local hw, d, bz = 1.15 * k, 1.4 * k, -0.1 * k
		-- right half: the wedge's triangle laid flat (its X axis down), its right angle at the base's middle
		part("HeadR" .. tag, Vector3.new(t, hw, d), CFrame.fromMatrix(Vector3.new(hw / 2, y, bz - d / 2), Vector3.new(0, -1, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)), col, true)
		part("HeadL" .. tag, Vector3.new(t, hw, d), CFrame.fromMatrix(Vector3.new(-hw / 2, y, bz - d / 2), Vector3.new(0, 1, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1)), col, true)
		local sw, sl = 0.72 * k, 1.3 * k
		part("Shaft" .. tag, Vector3.new(sw, t, sl), CFrame.new(0, y, bz + sl / 2), col, false)
	end
	arrow(1, color, 0, "")
	arrow(1.15, MapIcons.shade(color, 0.42), -0.1, "Edge") -- a darker, bigger copy under it: its edge, from any side
	m.WorldPivot = CFrame.new(0, 0, 0)
	return m
end
MapPing.arrowModel = arrowModel

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
-- a click / tap on the world marker: the ping goes, with the map's own "back" sound (WorldMap pick on the pin)
local function clearPing()
	if MapMarkers.waypoint() ~= nil then
		MapMarkers.setWaypoint(nil)
		UIKit.sound("back")
	end
end

-- opts (code checks): frame = true builds into `parent` as a plain Frame (a simulated screen's safe area) instead of
-- a ScreenGui; world = where the marker's folder goes (default workspace; checks pass nil: nothing in the place).
local function build(parent: Instance, ui: any, opts: any?): any
	local g: any = { phone = ui ~= nil and ui.phone == true }
	local root: GuiObject
	if opts and opts.frame then
		root = frame(parent, { Name = "HeistPing", Size = UDim2.fromScale(1, 1) })
		g.gui = root
	else
		local gui = new("ScreenGui", { Name = "HeistPing", ResetOnSpawn = false, DisplayOrder = 49, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = true })
		gui.IgnoreGuiInset = false
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- (the HUD's own space: the safe area)
		gui.Parent = parent
		g.gui = gui
		root = frame(gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	end
	g.root = root
	-- the indicator: no fill, no stroke, no shadow (user: "dont add backdrop or anything behind it")
	local ind = frame(root, {
		Name = "Indicator", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(MapPing.WIDE, ARROW), Visible = false,
	})
	g.scale = new("UIScale", { Scale = 1 }, ind)
	-- the arrow
	local view = new("ViewportFrame", {
		Name = "Arrow", BackgroundTransparency = 1, Size = UDim2.fromOffset(ARROW, ARROW), AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0), Ambient = Color3.fromRGB(150, 150, 158), LightColor = Color3.fromRGB(255, 250, 238),
		LightDirection = Vector3.new(-0.35, -1, -0.5), ZIndex = 2,
	}, ind)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 3.5, 4.6), Vector3.new(0, -0.25, 0))
	cam.Parent = view
	view.CurrentCamera = cam
	local wm = Instance.new("WorldModel")
	wm.Parent = view
	local arrow = arrowModel(MapMarkers.WAYPOINT_COLOR or Color3.fromRGB(255, 214, 70))
	arrow.Parent = wm
	g.view, g.arrow = view, arrow
	g.dir = Vector3.new(0, 0, -1)
	-- the distance, centred right under the arrow
	local dist = UIKit.label(ind, "", TEXT, F.body, C.silver, {
		Name = "Distance", AnchorPoint = Vector2.new(0.5, 0), TextXAlignment = UIKit.CENTER, ZIndex = 3,
	})
	g.outline = new("UIStroke", { Name = "Outline", Color = C.charcoal, Thickness = 2, Transparency = 0.15 }, dist)
	g.dist = dist
	g.ind = ind
	g.sized = nil
	-- the marker in the world
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder:SetAttribute("PingToken", FOLDER_TOKEN)
	local anchor = Instance.new("Part")
	anchor.Name = "PingAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(0, -5000, 0)
	anchor.TopSurface, anchor.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	anchor.Parent = folder
	-- (a check's own folder, else the Workspace in a running game; in edit mode nothing goes into the place)
	folder.Parent = if opts and (opts.frame or opts.world) then opts.world elseif RunService:IsRunning() then workspace else nil
	g.folder, g.anchor = folder, anchor
	g.clearPing = clearPing -- (code checks: what a click on the marker runs)
	local bb = Instance.new("BillboardGui")
	bb.Name = "PingMarker"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = math.huge
	bb.ResetOnSpawn = false
	bb.Enabled = false
	bb.Adornee = anchor
	-- (2026-11-07, user: "make it so clicking the ping billboard gui removes it in world"): a click or a tap on it clears
	-- the ping, as clearing it on the map does. A BillboardGui takes clicks only from PlayerGui, so it lives there, adorned
	-- to its part (code checks: under the part, as before)
	bb.Active = true
	bb.Parent = if opts and opts.frame then anchor else parent
	g.billboard = bb
	g.markSize = 0
	return g
end

-- the world marker's look at a size (px): the waypoint's pin badge on a stem pointing down at the spot
local function markerLook(g: any, d: number)
	if g.markSize == d then
		return
	end
	g.markSize = d
	for _, c in g.billboard:GetChildren() do
		c:Destroy()
	end
	local ptrS = math.max(6, math.floor(d * 0.34)) -- (MinimapPOI.pointer's own size rule)
	g.billboard.Size = UDim2.fromOffset(d + 6, d + ptrS + 6)
	g.billboard.SizeOffset = Vector2.new(0, 0.5) -- (its bottom, the stem's tip, on the spot)
	local color = MapMarkers.WAYPOINT_COLOR or Color3.fromRGB(255, 214, 70)
	local b = MapIcons.badge(g.billboard, d, "pin", color, UDim2.new(0.5, 0, 0, d / 2 + 2))
	b.ZIndex = 2
	local stem = MinimapPOI.pointer(g.billboard, d, color) -- (the minimap's rim pointer, turned to point down)
	stem.Name = "Stem"
	stem.Rotation = 180
	stem.AnchorPoint = Vector2.new(0.5, 1)
	stem.Position = UDim2.new(0.5, 0, 1, math.floor(ptrS * 0.45))
	stem.ZIndex = 1
	stem.Visible = true
	-- the whole marker is the button: a click or a tap clears the ping (the map's own clear: WorldMap pick on the pin).
	-- Not in a gamepad's selection (it would pull the HUD's D-pad focus into the world): on a pad the map clears it.
	local tap = new("TextButton", {
		Name = "Clear", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 5, Active = true, Selectable = false,
	}, g.billboard)
	tap.Activated:Connect(clearPing)
	g.clear = tap
end

---------------------------------------------------------------------------------------------------------------------
-- Where the indicator goes
---------------------------------------------------------------------------------------------------------------------
-- its size for the device (HUD units: its UIScale is the HUD's scale)
local function sizeIndicator(g: any, phone: boolean)
	local key = (if phone then "phone " else "wide ") .. tostring(UIKit.textK)
	if g.sized == key then
		return
	end
	g.sized = key
	local a = if phone then ARROW_PHONE else ARROW
	local t = if phone then TEXT_PHONE else TEXT
	local top = math.floor(a * UNDER + 0.5)
	local lh = math.ceil(t * 1.25)
	g.unitsH = top + lh
	g.ind.Size = UDim2.fromOffset(MapPing.WIDE, g.unitsH)
	g.view.Size = UDim2.fromOffset(a, a)
	g.dist.TextSize = if UIKit.textK ~= 1 then math.max(6, math.floor(t * UIKit.textK + 0.5)) else t
	g.dist.Size = UDim2.new(1, 0, 0, lh)
	g.dist.Position = UDim2.new(0.5, 0, 0, top)
end

type Box = { number } -- { x0, y0, x1, y1 } px, the shared GUI space (every ScreenGui's AbsolutePosition)

-- What a GuiObject tree shows: its visible children's boxes; a big see-through frame (a layer, the tablet's touch
-- cluster) is looked into instead, a big filled one blocks as a whole.
local function boxesOf(g: Instance, out: { Box }, depth: number, screen: Vector2)
	for _, c in g:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			local p, z = c.AbsolutePosition, c.AbsoluteSize
			if z.X > screen.X * 0.45 or z.Y > screen.Y * 0.45 then
				local seeThrough = (c:IsA("Frame") and c.BackgroundTransparency >= 1) or c:IsA("CanvasGroup")
				if not seeThrough then
					table.insert(out, { p.X, p.Y, p.X + z.X, p.Y + z.Y })
				elseif depth < 4 then
					boxesOf(c, out, depth + 1, screen)
				end
			elseif z.X > 1 and z.Y > 1 then
				table.insert(out, { p.X, p.Y, p.X + z.X, p.Y + z.Y })
			end
		end
	end
end

-- Everything on screen the indicator must stay clear of (the live boxes).
local function blockers(screen: Vector2): { Box }
	local out: { Box } = {}
	local ui = getUI()
	local hud = ui and ui.hud
	local hr = hud and hud.root
	if typeof(hr) == "Instance" and hr:IsA("GuiObject") and hr.Parent and hr.Visible then
		boxesOf(hr, out, 1, screen)
	end
	local pg = playerGui()
	if pg then
		for _, pair in { { "MissionHud", "Root" }, { "TouchGui", "TouchControlFrame" } } do
			local layer = pg:FindFirstChild(pair[1])
			local inner = layer and layer:FindFirstChild(pair[2])
			if layer and inner and layerOn(layer) and layerOn(inner) then
				boxesOf(inner, out, 2, screen)
			end
		end
	end
	return out
end
MapPing.blockers = blockers

-- a call card is open (TalkPanel.newCall: a person speaking from afar, its own ScreenGui "HeistCall")
local function callOpen(): boolean
	local pg = playerGui()
	local call = pg and pg:FindFirstChild("HeistCall")
	return call ~= nil and layerOn(call)
end

-- Picks the spot (px: the indicator's bottom centre) or nil if there is no room. Candidates: the bottom of the safe
-- area, and just above each box that stands in the middle column; the lowest one that touches nothing wins.
local function spot(g: any): (Vector2?, { Box })
	local ui = getUI()
	local s = math.max(0.5, (ui and ui.scale) or 1)
	local phone = ui ~= nil and ui.phone == true
	sizeIndicator(g, phone)
	if math.abs(g.scale.Scale - s) > 1e-4 then
		g.scale.Scale = s
	end
	local rp, rs = g.root.AbsolutePosition, g.root.AbsoluteSize
	local w, h = MapPing.WIDE * s, g.unitsH * s
	local gap = GAP * s
	-- across: the middle of the whole screen (UIController's back layer, no insets), kept in the safe area
	local cx = rp.X + rs.X / 2
	local back = ui and ui.backGui
	if typeof(back) == "Instance" and back:IsA("GuiBase2d") and back.AbsoluteSize.X > 10 then
		cx = back.AbsolutePosition.X + back.AbsoluteSize.X / 2
	end
	cx = math.clamp(cx, rp.X + w / 2, math.max(rp.X + w / 2, rp.X + rs.X - w / 2))
	local bottom = rp.Y + rs.Y - (if phone then BOTTOM_PHONE else BOTTOM) * s
	local highest = rp.Y + rs.Y * MapPing.TOP_LIMIT
	local all = blockers(Vector2.new(rs.X, rs.Y))
	local x0, x1 = cx - w / 2, cx + w / 2
	-- TELEPORT TO ROAD (RoadButton's holder on the HUD's drive layer) while it shows in the middle: the indicator sits
	-- right above it, never in a gap under it (on a tablet with the leaderboard on there is room under it)
	local floor = bottom
	local hud = ui and ui.hud
	local layer = hud and hud.driveLayer
	local road = typeof(layer) == "Instance" and layer:FindFirstChild("ToRoad")
	if road and road:IsA("GuiObject") and road.Visible and layer.Visible and hud.root and hud.root.Visible then
		local p, z = road.AbsolutePosition, road.AbsoluteSize
		if p.X < x1 + gap and p.X + z.X > x0 - gap then
			floor = math.min(bottom, p.Y - gap)
		end
	end
	local cands = { floor }
	for _, b in all do
		if b[1] < x1 + gap and b[3] > x0 - gap then
			table.insert(cands, math.min(floor, b[2] - gap))
		end
	end
	table.sort(cands, function(a: number, b: number)
		return a > b
	end)
	for _, yb in cands do
		local y0 = yb - h
		if y0 < highest then
			break
		end
		local free = true
		for _, b in all do
			if b[1] < x1 + gap and b[3] > x0 - gap and b[2] < yb + gap and b[4] > y0 - gap then
				free = false
				break
			end
		end
		if free then
			return Vector2.new(cx, yb), all
		end
	end
	return nil, all
end
MapPing.spot = function(): (Vector2?, { Box }?)
	if not G then
		return nil, nil
	end
	return spot(G)
end

local function placeIndicator(g: any): boolean
	local at = spot(g)
	g.room = at ~= nil
	if not at then
		return false
	end
	local rp = g.root.AbsolutePosition
	local px, py = math.floor(at.X - rp.X + 0.5), math.floor(at.Y - rp.Y + 0.5)
	local want = UDim2.fromOffset(px, py)
	local cur = g.ind.Position
	if cur == want or (g.target == want and g.tween ~= nil and g.ind.Visible) then
		g.target = want
		return true
	end
	g.target = want
	if g.tween then
		g.tween:Cancel()
		g.tween = nil
	end
	-- up (or across, or the first time): at once, never over a button that has just appeared; down: eased
	if MapPing.debugInstant or not g.ind.Visible or py <= cur.Y.Offset or math.abs(px - cur.X.Offset) > 1 then
		g.ind.Position = want
	else
		g.tween = TweenService:Create(g.ind, TweenInfo.new(EASE_DOWN, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = want })
		g.tween:Play()
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------------------------------------------------
local function rootPart(): BasePart?
	local f = MapPing.debugForce
	if f then
		return { Position = f.from } :: any
	end
	local char = typeof(player) == "Instance" and player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

-- (debugForce alone: a preview, in the world and shown; debugPlayer: a code check, its attributes decide)
local function inWorld(): boolean
	if MapPing.debugForce and not MapPing.debugPlayer then
		return true
	end
	local p = lp()
	if p == nil then
		return false
	end
	local mode = p:GetAttribute("ClientMode")
	return mode == "Driving" or mode == "OnFoot"
end

local function hidden(): boolean
	if MapPing.debugForce and not MapPing.debugPlayer then
		return false
	end
	local p = lp()
	if p == nil then
		return true
	end
	-- (not in the tutorial since 2026-11-07: the regular HUD there too; nothing sets a ping in it)
	return p:GetAttribute("TalkActive") == true or p:GetAttribute("SettingHideHud") == true
		or callOpen()
end

local function groundUnder(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if G and G.folder then
		table.insert(ignore, G.folder)
	end
	local p = lp()
	if p and typeof(p) == "Instance" and p.Character then
		table.insert(ignore, p.Character)
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		table.insert(ignore, cars)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1300, 0), params)
	return if hit then hit.Position.Y else nil
end

-- the missions' data for the guide (Places, Config.People, Rules): found without waiting (this runs in the render step),
-- looked for again every 2 s until there
local missions: any = nil
local missionsTry = -math.huge
local function missionData(): any
	if missions or os.clock() - missionsTry < 2 then
		return missions
	end
	missionsTry = os.clock()
	pcall(function()
		local sh = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
		local m = sh and sh:FindFirstChild("Missions")
		local pl, cf, ru = m and m:FindFirstChild("Places"), m and m:FindFirstChild("Config"), m and m:FindFirstChild("Rules")
		if pl and cf and ru then
			local Config = require(cf) :: any
			missions = { Places = require(pl), People = Config.People, Rules = require(ru) }
		end
	end)
	return missions
end
MapPing.debugMissions = nil :: any -- (code checks: { Places, People, Rules } to use instead)

-- where the ping's guide points instead of the waypoint (nil: at the waypoint)
local function guideOf(wp: Vector3, pos: Vector3?): Vector3?
	local d = MapPing.debugMissions or missionData()
	if not d or type(d.Rules) ~= "table" or type(d.Rules.pingVia) ~= "function" then
		return nil
	end
	local ok, at = pcall(d.Rules.pingVia, d.Places, d.People, wp, pos)
	return if ok and typeof(at) == "Vector3" then at else nil
end
MapPing.guideOf = guideOf -- (code checks)

---------------------------------------------------------------------------------------------------------------------
-- The race's checkpoint arrow
---------------------------------------------------------------------------------------------------------------------
-- (2026-11-07, user: "for races add the arrow at the bottom of the screen for checkpoints . so use the arrow used in
-- pings") While racing (RaceState Grid: on the grid; Racing: from GO until the finish) the indicator points at the
-- racer's next checkpoint: RaceNext's gate on RaceTrack (RaceController.track: TrackKit.resolve's cps, read every frame,
-- so a gate is followed wherever the track's data puts it). Not at RACE IN (Count: the car is still in the city); gone at
-- the finish (the line crossed here, the server's "finish", RaceState Finished), after the race and on leaving it.
--   * Where it points: where the car goes through. A checkpoint's cf stands on the surface the car drives on with its
--     UpVector off that surface (a loop-top gate's points down into the loop, so only a car riding the loop crosses
--     it), so the point is RIDE along it from cf (a chassis' height), across at the drawn arch's middle (arch.x); a gate
--     with nothing drawn (arch.none: a jump) at the air ring standing in its plane (a Hoop feature with no floor), else
--     halfway up its counting box. From NEAR_FAR studs before the gate in to NEAR_IN the point slides across the opening
--     and up its box to the car's own line through it (EDGE_IN inside its sides; a car jumping or flying through high
--     is followed up, not on a loop top), as far as the car is heading through the gate (ALONG_*: not one coming down a
--     loop or in from the side): no swing out to the middle or down to the road in the last moments.
--   * When it moves on: the frame the car goes through the gate here (TrackKit.crossedGate on the car's chassis going
--     forward, the referee's own test; the finish only on or past its line, as the referee), not a round trip later when
--     RaceNext comes. Not counted by the server within PREDICT_HOLD s (a miss: it sends the car back), or the car put
--     back (a jump over JUMP studs): that gate again.
--   * The metres: from the car's chassis to that point (MapPing.metres' steps), the number shown held until the distance
--     is 0.6 of a step past it (no flicker at a step's edge).
local RACE_ON = { Grid = true, Racing = true }
local RIDE = 2 -- studs off a gate's surface (along its cf's UpVector) where a car's chassis goes through
local NEAR_FAR, NEAR_IN = 90, 30 -- studs before a gate: the point starts / has finished sliding to the car's line
local EDGE_IN = 4 -- studs the point stays inside the opening's sides
local ALONG_NONE, ALONG_FULL, ALONG_EASE = 0.6, 0.9, 6 -- the car's heading against the gate's (cos): no slide / all of it;
-- how fast that follows (per second)
local PREDICT_HOLD = 1.5 -- s a gate passed here waits for the server's RaceNext
local JUMP = 260 -- studs in one frame: a put-back, never a pass (RaceConfig.Referee.JumpSkip)
local BOX_BELOW = 4 -- studs a gate's box reaches under its cf (TrackKit.inGate)
local BOX_DEFAULT = Vector3.new(46, 26, 10) -- (RaceConfig.Referee.DefaultSize: a checkpoint without a size)

-- RaceController, TrackKit and RaceTracks, found without waiting (this runs in the render step) and only while racing,
-- looked for again every 2 s until there
local raceMods: any = nil
local raceTry = -math.huge
local function raceModules(): any
	if MapPing.debugRace then
		return MapPing.debugRace
	end
	if raceMods or os.clock() - raceTry < 2 then
		return raceMods
	end
	raceTry = os.clock()
	pcall(function()
		local ctrl = script.Parent.Parent and script.Parent.Parent:FindFirstChild("Controllers")
		local rcm = ctrl and ctrl:FindFirstChild("RaceController")
		local sh = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
		local rf = sh and sh:FindFirstChild("Race")
		local tk = rf and rf:FindFirstChild("TrackKit")
		local rt = rf and rf:FindFirstChild("RaceTracks")
		if rcm and tk and rt then
			raceMods = { rc = require(rcm :: any) :: any, kit = require(tk :: any) :: any, tracks = require(rt :: any) :: any }
		end
	end)
	return raceMods
end

-- a track's air rings (its Hoop features standing on nothing: no floor), by track id
local ringCache: { [string]: { any } } = {}
local function airRings(m: any, id: string): { any }
	local list = ringCache[id]
	if list then
		return list
	end
	local out = {}
	pcall(function()
		local t = m.tracks and m.tracks.get(id)
		local R = t and m.kit and m.kit.resolve(t)
		for _, f in (R and R.features) or {} do
			if f.kind == "Hoop" and f.floor == nil and typeof(f.cf) == "CFrame" then
				table.insert(out, { c = (f.cf :: CFrame).Position, r = tonumber(f.r) or 14 })
			end
		end
	end)
	ringCache[id] = out
	return out
end

-- Where a car goes through checkpoint cp (see above): { f = a frame there on the gate's own axes, hw = how far the point
-- may slide across, lo / hi = how far down / up from f (a car flying through high, FLY works in every race) }. A gate
-- turned over (a loop top, its UpVector under 0.5 up) never slides: the car's line there is the loop's, not a straight one.
local function passOf(cp: any, rings: { any }): any
	local cf: CFrame = cp.cf
	local size: Vector3 = if typeof(cp.size) == "Vector3" then cp.size else BOX_DEFAULT
	local arch = if type(cp.arch) == "table" then cp.arch else nil
	local hx = size.X / 2
	local top = math.max(RIDE, size.Y - EDGE_IN) -- (the highest a car's own line is followed up the box)
	if arch and arch.none then
		for _, ring in rings do
			local l = cf:PointToObjectSpace(ring.c)
			if math.abs(l.Z) <= size.Z / 2 + 4 and math.abs(l.X) <= hx and l.Y >= -BOX_BELOW and l.Y <= size.Y then
				local s = math.max(0, ring.r * 0.6)
				return { f = cf * CFrame.new(l.X, l.Y, 0), hw = s, lo = -s, hi = s }
			end
		end
		local mid = (size.Y - BOX_BELOW) / 2
		return { f = cf * CFrame.new(0, mid, 0), hw = math.max(0, hx - EDGE_IN), lo = math.min(0, RIDE - mid), hi = math.max(0, top - mid) }
	end
	if cf.UpVector.Y < 0.5 then
		return { f = cf * CFrame.new(0, RIDE, 0), hw = 0, lo = 0, hi = 0 }
	end
	if cp.style == "Hoop" then
		return { f = cf * CFrame.new(0, RIDE, 0), hw = math.max(0, hx - EDGE_IN), lo = 0, hi = 0 }
	end
	local x = if arch then math.clamp(tonumber(arch.x) or 0, -hx, hx) else 0
	local w = if arch then tonumber(arch.w) or size.X else size.X
	return {
		f = cf * CFrame.new(x, RIDE, 0), hw = math.max(0, math.min(w / 2, hx - math.abs(x)) - EDGE_IN),
		lo = 0, hi = math.max(0, top - RIDE),
	}
end
MapPing.passOf = passOf -- (code checks)

-- the point of the opening the arrow aims at from pos (the slide above); along = how much the car is heading through the
-- gate (0..1: the slide only follows a car going through it, never one coming round a loop or in from the side)
local function aimOf(p: any, pos: Vector3, along: number): Vector3
	local f: CFrame = p.f
	local l = f:PointToObjectSpace(pos)
	local k = math.clamp((NEAR_FAR - math.abs(l.Z)) / (NEAR_FAR - NEAR_IN), 0, 1)
	if k <= 0 or along <= 0 then
		return f.Position
	end
	k = k * k * (3 - 2 * k) * math.min(along, 1)
	local x = math.clamp(l.X, -p.hw, p.hw) * k
	local y = math.clamp(l.Y, p.lo, p.hi) * k
	if x == 0 and y == 0 then
		return f.Position
	end
	return (f * CFrame.new(x, y, 0)).Position
end
MapPing.aimOf = aimOf -- (code checks)

-- the car's chassis (what the referee samples: its PrimaryPart), else the body
local function racePos(): Vector3?
	local m = MapPing.debugRace
	if m and typeof(m.pos) == "Vector3" then
		return m.pos
	end
	local p = lp()
	local cars = workspace:FindFirstChild("Cars")
	local car = if cars and typeof(p) == "Instance" then cars:FindFirstChild("Roadster_" .. (p :: any).UserId) else nil
	local pp = if car and car:IsA("Model") then car.PrimaryPart else nil
	if pp then
		return pp.Position
	end
	local hrp = rootPart()
	return if hrp then hrp.Position else nil
end

-- This frame's race target: the point and the studs from the car to it, or nil (no race arrow: not racing, through the
-- finish, no track yet). g.race keeps the gate passed here before the server says so (and for how long: frame time).
local function raceAim(g: any, dt: number): (Vector3?, number?)
	local m = MapPing.debugRace
	local st: any = nil
	if m then
		st = m.rc and m.rc.attr("RaceState")
	else
		local p = lp()
		st = if p then p:GetAttribute("RaceState") else nil
		if RACE_ON[st or ""] then
			m = raceModules()
		end
	end
	if not RACE_ON[st or ""] or not m or not m.rc then
		g.race = nil
		return nil, nil
	end
	local rc = m.rc
	local rs = if type(rc.state) == "table" then rc.state else {}
	if rs.finish then
		return nil, nil -- (the server's "finish" before its RaceState)
	end
	local id = rc.attr("RaceTrack") or (rs.grid and rs.grid.track) or (rs.count and rs.count.track)
	local tr = if type(id) == "string" then rc.track(id) else nil
	local cps = tr and tr.cps
	if type(cps) ~= "table" or #cps == 0 then
		return nil, nil
	end
	local n = #cps
	local due = math.clamp(math.floor(tonumber(rc.attr("RaceNext")) or 1), 1, n)
	local lap = math.max(1, math.floor(tonumber(rc.attr("RaceLap")) or 1))
	local laps = math.max(1, math.floor(tonumber(tr.laps) or 1))
	local raceId = rc.attr("RaceId")
	local R = g.race
	if not R or R.id ~= id or R.raceId ~= raceId then
		R = { id = id, raceId = raceId, pass = {} }
		g.race = R
	end
	if R.passed then
		R.passedFor += math.min(dt, 0.1)
		if R.passed ~= due or R.passedLap ~= lap or R.passedFor > PREDICT_HOLD then
			R.passed = nil -- the server has it now (or never will: the gate is due again)
		end
	end
	local pos = racePos()
	local last = R.last
	R.last = pos
	local kit = m.kit
	if pos and last then
		local move = pos - last
		if move.Magnitude > JUMP then
			R.passed = nil -- put back: never a pass
		elseif st == "Racing" and not R.passed and move.Magnitude > 1e-4 and kit and kit.crossedGate then
			local cp = cps[due]
			if type(cp) == "table" and typeof(cp.cf) == "CFrame" and move:Dot((cp.cf :: CFrame).LookVector) > 0 then
				local finish = due >= n and lap >= laps
				local ok, through = pcall(kit.crossedGate, cp, last, pos)
				if ok and through == true and (not finish or (cp.cf :: CFrame):PointToObjectSpace(pos).Z <= 0) then
					R.passed, R.passedLap, R.passedFor = due, lap, 0
				end
			end
		end
	end
	local idx = due
	if R.passed then
		if due >= n then
			if lap >= laps then
				R.idx, R.at = nil, nil
				return nil, nil -- through the finish
			end
			idx = 1
		else
			idx = due + 1
		end
	end
	local cp = cps[idx]
	if type(cp) ~= "table" or typeof(cp.cf) ~= "CFrame" or not pos then
		return nil, nil
	end
	local pp = R.pass[idx]
	if not pp or pp.cp ~= cp then
		pp = passOf(cp, airRings(m, id))
		pp.cp = cp
		R.pass[idx] = pp
	end
	-- heading through it: the car's way this frame against the gate's (full within ~26 deg, none past ~53), eased, from
	-- nothing at each new gate; standing still keeps what it had
	if R.idx ~= idx then
		R.along = 0
	end
	local want = R.along or 0
	if pos and last and (pos - last).Magnitude > 0.05 and (pos - last).Magnitude <= JUMP then
		want = math.clamp(((pos - last).Unit:Dot((cp.cf :: CFrame).LookVector) - ALONG_NONE) / (ALONG_FULL - ALONG_NONE), 0, 1)
	end
	R.along = (R.along or 0) + (want - (R.along or 0)) * (1 - math.exp(-ALONG_EASE * math.min(dt, 0.1)))
	local at = aimOf(pp, pos, R.along)
	R.idx, R.at = idx, at
	return at, (at - pos).Magnitude
end

-- the race arrow's metres: MapPing.metres' steps, the number shown held until the distance is 0.6 of a step past it
local function raceMetres(g: any, studs: number): string
	local m = studs / MapPing.STUDS_PER_M
	local unit = if m < 100 then 1 else 10
	local shown = g.raceShown
	if shown == nil or math.abs(m - shown) > unit * 0.6 then
		shown = if m < 100 then math.floor(m + 0.5) else math.floor(m / 10 + 0.5) * 10
		g.raceShown = shown
	end
	return UIKit.commas(shown) .. " m"
end

local function step(dt: number)
	local g = G
	if not g then
		return
	end
	local wp, exact = MapMarkers.waypoint()
	local world = inWorld()
	-- a race's next checkpoint (above): while that arrow shows, the ping is kept but neither shown nor arrived at
	local raceAt, raceDist = raceAim(g, dt)
	if raceAt then
		wp = nil
	else
		g.raceShown = nil
	end
	-- arrival (flat on the map; an exact one within ARRIVE_UP of its height too). The metres: an exact waypoint (a real
	-- place, or a quest objective up in the air: MISSION's setWaypoint(pos, true, tag)) counts its real height, a tap on
	-- the open map the flat distance (its ground is only found once it has streamed in)
	local hrp = rootPart()
	if wp and hrp and world then
		local p = hrp.Position
		local flat = math.sqrt((wp.X - p.X) ^ 2 + (wp.Z - p.Z) ^ 2)
		if flat < ARRIVE and (not exact or math.abs(wp.Y - p.Y) < ARRIVE_UP) then
			MapMarkers.setWaypoint(nil)
			wp = nil
		else
			g.flat = if exact then (wp - p).Magnitude else flat
		end
	end
	-- the guide (2026-11-07, user: "For the final quest make the ping on the start of the parkour first the building not
	-- the floating patform", "Yes, SKYE too"): a ping on a person up a climb with `pingVia` (THE BOSS / SKYE on the Sky Deck)
	-- shows the way up first (Rules.pingVia: the top of K's east wall, then S1 from the roof, then them): the marker, the
	-- arrow and the metres; the ping (the maps, the arrival above) stays the person
	if wp then
		local gp = guideOf(wp, if hrp then hrp.Position else nil)
		if gp then
			wp, exact = gp, true
			if hrp then
				g.flat = (gp - hrp.Position).Magnitude
			end
		end
	end
	local ui = getUI()
	local free = world and not hidden() and (ui == nil or ui.mode == nil or ui.mode == "HUD")
	local show = wp ~= nil and free
	-- the marker in the world
	local bb = g.billboard
	if show and wp then
		if g.at ~= wp or g.atExact ~= exact then
			g.at, g.atExact = wp, exact
			g.ground = if exact then wp.Y else nil -- (exact: its own height, never the ground under it)
			g.groundTry = 0
		end
		local now = os.clock()
		if g.ground == nil and now - (g.groundTry or 0) > 1 then
			g.groundTry = now
			g.ground = groundUnder(wp.X, wp.Z) -- (nil until that ground has streamed in)
		end
		local y = (g.ground or wp.Y) + 1.5
		local cf = CFrame.new(wp.X, y, wp.Z)
		if (g.anchor.Position - cf.Position).Magnitude > 0.05 then
			g.anchor.CFrame = cf
		end
		local s = math.max(0.5, (ui and ui.scale) or 1)
		markerLook(g, math.clamp(math.floor(30 * s + 0.5), 26, 54))
	end
	if bb.Enabled ~= show then
		bb.Enabled = show
	end
	-- the on-screen arrow and distance (the race's gate, else the ping): placed the moment it is wanted, then every
	-- PLACE_EVERY s (no room: hidden until there is)
	local target: Vector3? = raceAt or (if wp then Vector3.new(wp.X, g.ground or wp.Y, wp.Z) else nil)
	g.aim, g.raceOn = target, raceAt ~= nil -- (code checks: what the arrow points at, and whose it is)
	local want = free and target ~= nil and not worldMapOpen()
	if want then
		local now = os.clock()
		if not g.wanted or now - (g.placeAt or 0) >= PLACE_EVERY then
			g.placeAt = now
			placeIndicator(g)
		end
	end
	g.wanted = want
	want = want and g.room == true
	if g.ind.Visible ~= want then
		g.ind.Visible = want
	end
	if not want or not target then
		return
	end
	local text = if raceAt then raceMetres(g, raceDist or 0) else MapPing.metres(g.flat or 0)
	if g.dist.Text ~= text then
		g.dist.Text = text
	end
	local cam = workspace.CurrentCamera
	local camCF = if MapPing.debugForce and MapPing.debugForce.cam then MapPing.debugForce.cam elseif cam then cam.CFrame else nil
	if camCF then
		local aim = MapPing.direction(camCF, target)
		local a = 1 - math.exp(-(if raceAt then RACE_EASE else EASE) * math.min(dt, 0.1))
		local d = g.dir:Lerp(aim, a)
		if d.Magnitude < 1e-3 then
			d = aim
		end
		d = d.Unit
		if (d - g.dir).Magnitude > 1e-4 or not g.posed then
			g.dir = d
			g.posed = true
			local up = if math.abs(d.Y) > 0.97 then Vector3.zAxis else Vector3.yAxis
			g.arrow:PivotTo(CFrame.lookAt(Vector3.zero, d, up))
		end
	end
end

-- a HeistPingLocal this session didn't make (one saved into the place: every client would draw its marker)
local function stray(c: Instance): boolean
	return c.Name == FOLDER_NAME and c:GetAttribute("PingToken") ~= FOLDER_TOKEN
end
MapPing.stray = stray -- (code checks)

function MapPing:Start()
	if typeof(player) ~= "Instance" then
		return
	end
	local pgui = player:WaitForChild("PlayerGui")
	G = build(pgui, getUI())
	for _, c in workspace:GetChildren() do
		if stray(c) then
			c:Destroy() -- (this client's copy only)
		end
	end
	workspace.ChildAdded:Connect(function(c)
		if stray(c) then
			task.defer(function()
				if c.Parent then
					c:Destroy()
				end
			end)
		end
	end)
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 22, function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[MapPing]", err)
		end
	end)
end

-- (edit-mode previews / code checks)
MapPing.debug = {
	build = function(parent: Instance, ui: any, opts: any?): any
		UI = ui
		G = build(parent, ui, opts)
		return G
	end,
	step = function(dt: number)
		step(dt)
	end,
	state = function(): any
		return G
	end,
	place = function(): boolean
		return if G then placeIndicator(G) else false
	end,
	hidden = function(): boolean
		return hidden()
	end,
	destroy = function()
		if G then
			if G.tween then
				G.tween:Cancel()
			end
			G.gui:Destroy()
			G.folder:Destroy()
			G = nil
		end
		UI = nil
	end,
}

return MapPing
