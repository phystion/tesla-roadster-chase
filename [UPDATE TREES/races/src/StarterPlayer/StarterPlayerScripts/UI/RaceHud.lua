--!strict
-- RaceHud (ui agent, races local copy 2026-11-06): what a racer sees while racing (Player RaceState Grid / Racing / Finished).
--   * Top-left readout, in the HUD's chase-panel slot (Hud.leftCol: police are off for racers, so it is free; right of the
--     side columns on phones / tablets): a smoked-glass panel of fixed width with three rows, PLACE, CHECKPOINT and TIME:
--     the word on the left, the value right-aligned (fixed boxes: nothing in the panel moves as the numbers change).
--     PLACE "#2" in its place colour (gold / silver / bronze / white) and "/5" smaller, a pop when it gets better;
--     CHECKPOINT 3/12 (passed of the whole race); TIME m:ss.d. Fourth pass (2026-11-06, user: "Make races 1 lap. dont say
--     cp just say Checkpoint. And get rid of lap too instead make it Place # in race"): no LAP row (more laps would count on
--     in CHECKPOINT), CP spelled out, and the big "2ND /5" above the rows folded into the PLACE row (the place shows once).
--   * The next checkpoint: a marker over its gate in the world (a BillboardGui sized in studs, always on top: a diamond with a
--     chevron; the finish is a FINISH plate), a chevron at the screen edge pointing at it while it is off screen (the camera is
--     never moved), and a diamond on the minimap (on the rim when out of range).
--   * A whoosh on a respawn ("respawn" message; the black fade around it is Controllers/RaceFadeController's); a chime on
--     each checkpoint.
--   * Nothing marks FLY: FLY works in every race (third pass, 2026-11-06; the server no longer sets RaceNoFly. User: "for the
--     no fly the icon indication looks weird and the darkened circle too").
-- Redesign 2026-11-06 (user: "dont use icons ... for the ui in game and hud for racing make it look cleaner and more
-- presentible"): no podium / loop / gate / clock / flag icons; words, big numbers and a calm layout.
-- Readouts only: nothing here takes a touch (no buttons). Driven by Controllers/RaceController (RaceHud.show / checkpoint /
-- respawn / finished); everything else is read every frame from the Player attributes and the track (RaceController.track).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local RaceKit = require(script.Parent:WaitForChild("RaceKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))
local FeatureConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("FeatureConfig"))

local C = UIKit.C
local RC = RaceUIConfig.Color
local frame, list, corner, new, tween, pad = UIKit.frame, UIKit.list, UIKit.corner, UIKit.new, UIKit.tween, UIKit.pad
local RIGHT = Enum.TextXAlignment.Right

local RaceHud = {}

local player = Players.LocalPlayer
local ui: any = nil -- the built pieces, nil while hidden
local conn: RBXScriptConnection? = nil
RaceHud.debugCar = nil :: Model? -- the preview tool's stand-in car
RaceHud.debugCamera = nil :: Camera?
RaceHud.debugAttachParent = nil :: Instance? -- the preview tool's part in workspace.RacePreview_ui (edit mode)

local FINISH = Color3.fromRGB(238, 241, 245) -- the finish marker / chevron (a light plate, ink on it)

local function rc(): any
	return RaceKit.rc()
end

local function myCar(): Model?
	if RaceHud.debugCar then
		return RaceHud.debugCar
	end
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") then car else nil
end

local function here(): Vector3?
	local car = myCar()
	if car then
		local ok, cf = pcall(function()
			return car:GetPivot()
		end)
		if ok then
			return cf.Position
		end
	end
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

---------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------
-- A readout row: a short label on the left, the value right-aligned in the rest (fixed: the panel never breathes). The label's
-- box spans the row (CHECKPOINT is long on a phone); the values are short.
local function row(parent: Instance, name: string, label: string, h: number, labelS: number, valueS: number, order: number, timeFont: boolean?): (Frame, TextLabel)
	local r = frame(parent, { Name = name, Size = UDim2.new(1, 0, 0, h), LayoutOrder = order })
	RaceKit.caps(r, label, labelS, RC.sub, { Name = "Label", Size = UDim2.new(1, 0, 1, 0) }, true)
	local v = RaceKit.title(r, "", valueS, RC.text, {
		Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.75, 0, 1, 0), TextXAlignment = RIGHT,
	}, true)
	if timeFont then
		v.FontFace = RaceKit.F.time -- (upright: its digits read steadier ticking every tenth)
	end
	return r, v
end

local function buildPanel(root: Frame, P: boolean): any
	local W = if P then RaceUIConfig.Size.hudW.phone else RaceUIConfig.Size.hudW.pc
	local panel = RaceKit.glass(root, {
		Name = "RaceHud", AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(W, 0), ZIndex = 4,
	}, if P then 10 else 12, RC.glass, 0.22)
	-- (the rows live in their own frame: the glass's catch light is a child of the panel and must stay out of the list)
	local content = frame(panel, { Name = "Content", AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0) })
	local px, py = if P then 10 else 14, if P then 6 else 9
	pad(content, px, px, py, if P then 7 else 10)
	list(content, "y", if P then 1 else 2)
	local labelS, valueS = if P then 8 else 11, if P then 14 else 19
	local rowH = if P then 17 else 24
	local out: any = { panel = panel }
	-- PLACE: "#2" a little bigger than the other values, in its place colour, then "/5" smaller, on one baseline
	local placeS = valueS + (if P then 4 else 6)
	local placeH = rowH + (if P then 4 else 6)
	local pr = frame(content, { Name = "Place", Size = UDim2.new(1, 0, 0, placeH), LayoutOrder = 1 })
	RaceKit.caps(pr, "PLACE", labelS, RC.sub, { Name = "Label", Size = UDim2.new(1, 0, 1, 0) }, true)
	local valRow = frame(pr, {
		Name = "Value", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, placeH),
	})
	list(valRow, "x", if P then 2 else 3, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	out.pos = RaceKit.title(valRow, "-", placeS, RC.text, {
		Name = "Pos", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, placeH), LayoutOrder = 1,
	}, true)
	local ofS = math.max(8, math.floor(placeS * 0.58))
	local ofWrap = frame(valRow, { Name = "OfWrap", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, placeH), LayoutOrder = 2 })
	out.of = RaceKit.title(ofWrap, "", ofS, RC.sub, {
		Name = "Of", AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -math.floor((placeH - placeS) / 2 + 1)), Size = UDim2.fromOffset(0, ofS + 2),
		TextYAlignment = Enum.TextYAlignment.Bottom,
	}, true)
	out.posScale = new("UIScale", nil, valRow)
	-- CHECKPOINT / TIME
	out.cpRow, out.cp = row(content, "Checkpoint", "CHECKPOINT", rowH, labelS, valueS, 2)
	out.cpScale = new("UIScale", nil, out.cp)
	local _, t = row(content, "Time", "TIME", rowH, labelS, valueS, 3, true)
	out.time = t
	out.time.Text = "0:00.0"
	RaceKit.z(content, 4)
	return out
end

local function buildMarker(parentGui: Instance): any
	local att = Instance.new("Attachment")
	att.Name = "RaceCheckpointMark"
	att.Parent = RaceHud.debugAttachParent or workspace.Terrain
	local sz = RaceUIConfig.Size.marker
	local bb = new("BillboardGui", {
		Name = "RaceCheckpointMarker", Adornee = att, AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false,
		Size = UDim2.fromScale(sz.X, sz.Y), -- studs (memory: billboards sized in studs)
		MaxDistance = 100000, Enabled = false,
	})
	-- an offset design 100 x 100, scaled to the board's pixel size every frame
	local box = frame(bb, { Name = "Box", Size = UDim2.fromOffset(100, 100) })
	local sc = new("UIScale", nil, box)
	local dia = frame(box, {
		Name = "Diamond", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromOffset(50, 50),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(50, 44), Rotation = 45,
	})
	corner(dia, 9)
	local st = RaceKit.stroke(dia, RC.ink, 5)
	local chev = UIKit.chevron(box, "down", 38, 9, RC.ink, UDim2.fromOffset(50, 47))
	-- the finish: a light plate with the word (no flag drawing)
	local plate = frame(box, {
		Name = "Finish", BackgroundTransparency = 0, BackgroundColor3 = FINISH, Size = UDim2.fromOffset(96, 38),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(50, 46), Visible = false,
	})
	corner(plate, 10)
	RaceKit.stroke(plate, RaceUIConfig.shade(FINISH, 0.35), 4)
	local word = UIKit.label(plate, "FINISH", 24, UIKit.F.display, RC.ink, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	word.FontFace = RaceKit.F.title
	word.TextSize = 24
	-- a stem down to the gate
	local stem = frame(box, {
		Name = "Stem", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromOffset(8, 22),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(50, 77),
	})
	corner(stem, 4)
	bb.Parent = parentGui
	return { att = att, bb = bb, box = box, scale = sc, dia = dia, stroke = st, chev = chev, flag = plate, stem = stem }
end

local function buildEdge(full: Frame): any
	local h = frame(full, { Name = "RaceEdge", Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 3 })
	local disc = frame(h, { Name = "Disc", BackgroundTransparency = 0.06, BackgroundColor3 = RC.glass, Size = UDim2.fromScale(1, 1) })
	corner(disc, "full")
	local st = RaceKit.stroke(disc, RC.ink, 2)
	local arrow = frame(h, { Name = "Arrow", Size = UDim2.fromScale(1, 1) })
	local chev = UIKit.chevron(arrow, "up", 22, 5, C.white, UDim2.fromScale(0.5, 0.42))
	local sc = new("UIScale", nil, h)
	return { holder = h, disc = disc, stroke = st, arrow = arrow, chev = chev, scale = sc }
end

---------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------
local function currentTrack(): any
	local r = rc()
	if not r then
		return nil
	end
	local id = r.attr("RaceTrack") or (r.state.grid and r.state.grid.track) or (r.state.count and r.state.count.track)
	return r.track(id)
end

-- The next checkpoint: (position, isFinish) or nil.
local function nextCheckpoint(tr: any): (Vector3?, boolean)
	local r = rc()
	if not tr or not r or type(tr.cps) ~= "table" or #tr.cps == 0 then
		return nil, false
	end
	if r.attr("RaceState") == "Finished" or r.state.finish then
		return nil, false
	end
	local n = #tr.cps
	local idx = math.clamp(math.floor(tonumber(r.attr("RaceNext")) or 1), 1, n)
	local cp = tr.cps[idx]
	local cf = type(cp) == "table" and cp.cf
	if typeof(cf) ~= "CFrame" then
		return nil, false
	end
	local laps = math.max(1, tonumber(tr.laps) or 1)
	local lap = math.max(1, tonumber(r.attr("RaceLap")) or 1)
	local size = type(cp) == "table" and typeof(cp.size) == "Vector3" and cp.size or Vector3.new(40, 26, 10)
	-- Over what is drawn (main, 2026-11-06): ground boxes now reach FeatureConfig.Gate.Height 60 over the road for counting
	-- while the drawn arch stays ArchHeight 24, so the box's top put the marker ~50 studs up in the air. An arch: over its
	-- beam (TrackKit/Pieces.gate draws it arch.h over cf); a hoop: over the ring's top; no arch drawn: the box's top.
	local arch = if type(cp.arch) == "table" then cp.arch else nil
	local over = size.Y * 0.5 + RaceUIConfig.Size.markerOffset
	if cp.style == "Hoop" then
		local r = (arch and tonumber(arch.r)) or math.max(math.min(size.X, size.Y) / 2 - 1.6, 10)
		over = ((arch and tonumber(arch.cy)) or (r + 2)) + r + RaceUIConfig.Size.markerOverArch
	elseif not (arch and arch.none) then
		over = ((arch and tonumber(arch.h)) or FeatureConfig.Gate.ArchHeight) + RaceUIConfig.Size.markerOverArch
	end
	local top = (cf * CFrame.new(0, over, 0)).Position
	return top, idx == n and lap >= laps
end

local function placePanel()
	if not ui then
		return
	end
	local hud = RaceKit.hud()
	local P = RaceKit.phone()
	local m = if P then 12 else 20
	local x, y = m, if P then 20 else 14
	local col = hud and hud.leftCol
	if col and col.Parent then
		local p = RaceKit.rectIn(ui.root, col)
		if p then
			x, y = math.floor(p.X + 0.5), math.floor(p.Y + 0.5)
		end
	end
	local pos = UDim2.fromOffset(x, y)
	if ui.p.panel.Position ~= pos then
		ui.p.panel.Position = pos
	end
end

local function minimapMark(target: Vector3?, color: Color3)
	local hud = RaceKit.hud()
	local mm = hud and hud.minimap
	if not mm or not mm.root or not mm.root.Parent or not target then
		if ui and ui.mapMark then
			ui.mapMark.Visible = false
		end
		return
	end
	if not ui.mapMark or ui.mapMark.Parent ~= mm.root then
		if ui.mapMark then
			ui.mapMark:Destroy()
		end
		local d = frame(mm.root, {
			Name = "RaceNext", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(12, 12),
			AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = 6,
		})
		corner(d, 2)
		RaceKit.stroke(d, C.charcoal, 2)
		ui.mapMark = d
	end
	local me = here()
	if not me then
		ui.mapMark.Visible = false
		return
	end
	local half = (mm.size or 124) / 2
	local k = tonumber(mm.k) or (half / 400)
	local off = Vector2.new((target.X - me.X) * k, (target.Z - me.Z) * k)
	local lim = half - 9
	if off.Magnitude > lim then
		off = off.Unit * lim
	end
	ui.mapMark.Position = UDim2.fromOffset(half + off.X, half + off.Y)
	ui.mapMark.BackgroundColor3 = color
	ui.mapMark.Visible = true
end

local function step(dt: number)
	if not ui then
		return
	end
	local r = rc()
	if not r then
		return
	end
	local P = RaceKit.phone()
	if P ~= ui.P then
		-- a phone / PC switch (emulator): rebuild at the new sizes
		RaceHud.show(false)
		RaceHud.show(true)
		return
	end
	local clock = os.clock()
	local tr = currentTrack()
	-- readout at 10 Hz
	if clock - ui.textAt >= 0.1 then
		ui.textAt = clock
		placePanel()
		local p = ui.p
		local pos = tonumber(r.attr("RacePos"))
		local count = tonumber(r.attr("RaceCount"))
		local posText = if pos and pos > 0 then "#" .. tostring(pos) else "-"
		if p.pos.Text ~= posText then
			p.pos.Text = posText
			p.pos.TextColor3 = RaceUIConfig.posColor(pos)
			if ui.lastPos and pos and pos < ui.lastPos then
				p.posScale.Scale = 1.3
				tween(p.posScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			ui.lastPos = pos
		end
		p.of.Text = if count and count > 0 then "/" .. count else ""
		-- the checkpoints of the whole race (races are one lap; a track with more laps counts on, so there's no LAP row)
		local laps = math.max(1, tonumber(tr and tr.laps) or 1)
		local lap = math.clamp(tonumber(r.attr("RaceLap")) or 1, 1, laps)
		local n = if tr and type(tr.cps) == "table" then #tr.cps else 0
		local nextIdx = tonumber(r.attr("RaceNext")) or 1
		local total = n * laps
		local passed = (lap - 1) * n + math.clamp(nextIdx - 1, 0, n)
		if r.attr("RaceState") == "Finished" or r.state.finish then
			passed = total
		end
		p.cpRow.Visible = n > 0
		p.cp.Text = string.format("%d/%d", math.clamp(passed, 0, total), total)
		local goAt = r.state.goAt or tonumber(r.attr("RaceStartAt"))
		local t = 0
		if r.state.finish and tonumber(r.state.finish.time) then
			t = r.state.finish.time
		elseif goAt then
			t = math.max(0, r.now() - goAt)
		end
		p.time.Text = RaceUIConfig.raceTime(t)
	end
	-- the next checkpoint
	local target, isFinish = nextCheckpoint(tr)
	local kindCol = if tr then RaceUIConfig.kindColor(tr.kind) else RC.cyan
	local mk = ui.marker
	if target then
		mk.att.WorldPosition = target
		mk.bb.Enabled = true
		mk.dia.BackgroundColor3 = kindCol
		mk.stem.BackgroundColor3 = if isFinish then FINISH else kindCol
		mk.dia.Visible = not isFinish
		mk.chev.Visible = not isFinish
		mk.flag.Visible = isFinish
		local w = mk.bb.AbsoluteSize.X
		if w > 1 then
			mk.scale.Scale = w / 100
		end
	else
		mk.bb.Enabled = false
	end
	minimapMark(target, if isFinish then FINISH else kindCol)
	-- the screen-edge chevron while it is off screen
	local e = ui.edge
	local cam = RaceHud.debugCamera or workspace.CurrentCamera
	if target and cam then
		local vp = cam.ViewportSize
		local sp = cam:WorldToViewportPoint(target)
		local inside = sp.Z > 0 and sp.X >= 0 and sp.X <= vp.X and sp.Y >= 0 and sp.Y <= vp.Y
		if inside then
			e.holder.Visible = false
		else
			local s = RaceKit.scale()
			local sizePx = (if P then RaceUIConfig.Size.edge.phone else RaceUIConfig.Size.edge.pc) * s
			e.scale.Scale = sizePx / 40
			local cx, cy = vp.X / 2, vp.Y / 2
			-- the direction in camera space (x right, y down on the screen); behind the camera it leans to the bottom edge
			-- ("turn round"), on the side it is on
			local lp = cam.CFrame:PointToObjectSpace(target)
			local dx, dy = lp.X, -lp.Y
			if lp.Z > 0 then
				dy = math.abs(dy) + lp.Z * 0.5
			end
			if math.abs(dx) + math.abs(dy) < 1e-3 then
				dy = 1
			end
			local margin = RaceUIConfig.Size.edgeMargin * s
			local top = RaceKit.insetY() + margin
			local mx = math.max(10, cx - margin)
			local myUp, myDown = math.max(10, cy - top), math.max(10, vp.Y - margin - cy)
			local kx = mx / math.max(1e-3, math.abs(dx))
			local ky = (if dy < 0 then myUp else myDown) / math.max(1e-3, math.abs(dy))
			local k = math.min(kx, ky)
			e.holder.Position = UDim2.fromOffset(cx + dx * k, cy + dy * k)
			e.arrow.Rotation = math.deg(math.atan2(dx, -dy))
			-- the disc in the target's colour (a darker shade of it), its stroke darker still, a white chevron (ink on the finish)
			local col = if isFinish then FINISH else kindCol
			local fill = if isFinish then FINISH else RaceUIConfig.shade(kindCol, 0.62)
			e.disc.BackgroundColor3 = fill
			e.stroke.Color = RaceUIConfig.shade(fill, 0.45)
			UIKit.tint(e.chev, if isFinish then RC.ink else C.white)
			local _ = col
			e.holder.Visible = true
		end
	else
		e.holder.Visible = false
	end
end

---------------------------------------------------------------------------------------------
-- API (RaceController)
---------------------------------------------------------------------------------------------
function RaceHud.show(on: boolean)
	if on and ui then
		return
	end
	if not on then
		if conn then
			conn:Disconnect()
			conn = nil
		end
		if ui then
			ui.p.panel:Destroy()
			ui.marker.att:Destroy()
			ui.marker.bb:Destroy()
			ui.edge.holder:Destroy()
			if ui.mapMark then
				ui.mapMark:Destroy()
			end
			ui = nil
		end
		return
	end
	local P = RaceKit.phone()
	local root = RaceKit.layer("RoadsterRace", 51)
	local full = RaceKit.layer("RoadsterRaceEdge", 49, true)
	local gui = root:FindFirstAncestorOfClass("ScreenGui")
	ui = {
		P = P, root = root, full = full, textAt = -math.huge,
		p = buildPanel(root, P),
		marker = buildMarker((gui and gui.Parent) or root),
		edge = buildEdge(full),
	}
	placePanel()
	conn = RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[RaceHud]", err)
		end
	end)
	pcall(step, 0)
end

function RaceHud.checkpoint(data: any)
	RaceKit.play("cp")
	if ui then
		ui.textAt = -math.huge
		ui.p.cpScale.Scale = 1.3
		tween(ui.p.cpScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- A respawn: the whoosh only. (The white flash is gone: the server sends "fade" before a respawn and the coordinator's
-- Controllers/RaceFadeController fades the screen to black and back, which a flash would blink under / after.)
function RaceHud.respawn(_data: any)
	RaceKit.play("whoosh")
end

function RaceHud.finished(_data: any)
	if ui then
		ui.textAt = -math.huge
	end
end

-- The preview tool: run one frame now (no RenderStepped in edit mode), and the built pieces.
function RaceHud.debugStep()
	pcall(step, 0)
end
function RaceHud.debugParts(): any
	return ui
end

return RaceHud
