--!strict
-- ActivityHud (contract G2, 2026-11-23): what a driver sees during one of the THINGS TO DO WITH THE CAR (Shared/Activities:
-- the time trials, the jump pads, the updrafts, car golf, the ice lanes, ROADSTER LABS). The race HUD's look (RaceKit's
-- smoked glass, words and numbers, no icons) in the same slot: the HUD's chase-panel column (Hud.leftCol), free because a
-- run never starts in a chase or a race.
--   * A panel: the place's name, then up to three rows, the word on the left and the value right-aligned in fixed boxes:
--       time trial  CHECKPOINT 2/5, TIME 0:41.2, BEST 1:20.4      ZERO-G   ORBS 3/8, TIME, BEST
--       updraft     RINGS 2/5, TIME                              jump pad TIME, BEST (points on a target)
--       car golf    HOLE 2/3, STROKES (PAR 3) 1, TOTAL 4         ice lanes ROLL 2/3, PINS 7 10, TOTAL 17
--   * The next thing to reach (the controller's run.target: a gate, a ring, the ball, the cup, the landing): a marker over it
--     in the world (a BillboardGui sized in studs, always on top), a chevron at the screen's edge while it is off screen (the
--     camera is never moved) and a diamond on the minimap.
--   * The end: a card at the top centre for a few seconds: the time / score big, NEW BEST / NEW RECORD / FIRST CLEAR and the
--     cash under it; a run that ended without a result says why in two words (OFF ROUTE, MISSED ...).
-- ACTIVITIES 2 2026-11-23 (contract G2b): ARMED (the car stopped on a place's START pad; the run table has armed = true):
-- the same panel with one row, READY and the seconds left, and the marker over where the run starts (the gate, the plate,
-- the fan, the tee). A run that ended without a word (finish data `quiet`: dropped on the START pad, a chained lap nobody
-- took up) shows no card and makes no sound. An updraft's card says LANDED or MISSED first (its pay is the landing), then
-- the rings passed.
-- Readouts only (nothing here takes a touch). Driven by Controllers/ActivityController: ActivityHud.show(run),
-- ActivityHud.hide(), ActivityHud.pulse(), ActivityHud.result(data, row); every frame it reads the run table it was given.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local RaceKit = require(script.Parent:WaitForChild("RaceKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))

local C = UIKit.C
local RC = RaceUIConfig.Color
local frame, list, corner, new, tween, pad = UIKit.frame, UIKit.list, UIKit.corner, UIKit.new, UIKit.tween, UIKit.pad
local RIGHT = Enum.TextXAlignment.Right

local ActivityHud = {}

local player = Players.LocalPlayer
local ui: any = nil -- the built panel / marker, nil while hidden
local card: any = nil -- the end card (lives on after the panel is gone)
local conn: RBXScriptConnection? = nil
local run: any = nil -- the controller's run table

local FINISH = Color3.fromRGB(238, 241, 245)
local MARK = RC.cyan

-- why a run ended without a result (the server's `why`)
ActivityHud.WHY = {
	time = "TIME UP",
	off = "OFF ROUTE",
	fall = "FELL OFF",
	roll = "NO ROLL",
	skip = "MISSED A GATE",
	miss = "MISSED",
	flip = "FLIPPED",
	quick = "TOO QUICK",
	slow = "TOO SLOW",
	left = "LEFT THE COURSE",
	none = "NO ROLLS",
	car = "OUT OF THE CAR",
	busy = "STOPPED",
	error = "STOPPED",
	quit = "STOPPED", -- (G2b: never shown: a run dropped on the START pad ends without a card)
}

local function commas(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
ActivityHud.commas = commas

local function clock(s: number?): string
	return RaceUIConfig.raceTime(s)
end

local function myCar(): Model?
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
	return nil
end

---------------------------------------------------------------------------------------------
-- What each kind shows: { { label, value } x up to 3 } from the run (the controller keeps its fields)
---------------------------------------------------------------------------------------------
function ActivityHud.rows(r: any, now: number): { { string } }
	local row = r.row
	local kind = row.kind
	local t = math.max(0, now - (r.t0 or now))
	if r.armed then
		-- (G2b) armed on the START pad: the seconds left (the whole time while the car is still on the pad)
		local left = if (r.untilT or 0) > 0 then math.max(0, r.untilT - now) else (r.time or 20)
		return { { "READY", clock(left) } }
	end
	if kind == "trial" then
		local n = #row.cps
		local passed = math.clamp((r.next or 1) - 1, 0, n)
		return { { "CHECKPOINT", ("%d/%d"):format(passed, n) }, { "TIME", clock(t) }, { "BEST", r.bestText or "-" } }
	elseif kind == "orbs" then
		return { { "ORBS", ("%d/%d"):format(r.got or 0, #row.orbs) }, { "TIME", clock(t) }, { "BEST", r.bestText or "-" } }
	elseif kind == "updraft" then
		return { { "RINGS", ("%d/%d"):format(r.got or 0, #row.rings) }, { "TIME", clock(t) }, { "BEST", r.bestText or "-" } }
	elseif kind == "pad" then
		return { { "AIR", clock(t) }, { "BEST", r.bestText or "-" } }
	elseif kind == "golf" then
		local hole = row.holes[r.hole or 1]
		return {
			{ "HOLE", ("%d/%d"):format(r.hole or 1, #row.holes) },
			{ "STROKES  PAR " .. tostring(hole and hole.par or 3), tostring(r.strokes or 0) },
			{ "TOTAL", tostring(r.total or 0) },
		}
	elseif kind == "bowl" then
		local s = {}
		for _, v in r.scores or {} do
			table.insert(s, if v >= 10 then "X" else tostring(v))
		end
		local total = 0
		for _, v in r.scores or {} do
			total += v
		end
		return {
			{ "ROLL", ("%d/%d"):format(math.min(r.roll or 1, row.rolls or 3), row.rolls or 3) },
			{ "PINS", if #s > 0 then table.concat(s, " ") else "-" },
			{ "TOTAL", tostring(total) },
		}
	end
	return { { "TIME", clock(t) } }
end

-- The end card's two lines: (big, small) from the server's finish data
function ActivityHud.resultText(data: any, row: any): (string, string, Color3)
	local kind = row and row.kind or ""
	if not data.ok then
		local parts = {}
		if kind == "updraft" and (data.rings or 0) > 0 then
			table.insert(parts, ("%d/%d RINGS"):format(data.rings, #row.rings))
		end
		return ActivityHud.WHY[data.why or ""] or "MISSED", table.concat(parts, "  "), RC.police
	end
	local big = "CLEAR"
	if kind == "trial" or kind == "orbs" then
		big = clock(data.time)
	elseif kind == "golf" then
		local par = 0
		for _, h in row.holes do
			par += h.par
		end
		local d = (data.strokes or par) - par
		big = if d == 0 then "PAR" elseif d > 0 then "+" .. d else tostring(d)
		big ..= ("  %d STROKES"):format(data.strokes or 0)
	elseif kind == "bowl" then
		big = ("%d PINS"):format(data.pins or 0)
	elseif kind == "pad" then
		big = if row.target then ("%d PTS"):format(data.points or 0) else (if data.hoop then "LANDED + RING" else "LANDED")
	elseif kind == "updraft" then
		-- (G2b: the landing is the result; the rings are counted beside it)
		big = (if data.landed then "LANDED" else "MISSED") .. ("  %d/%d RINGS"):format(data.rings or 0, #row.rings)
	end
	local small = {}
	if data.record then
		table.insert(small, "NEW RECORD")
	elseif data.best then
		table.insert(small, "NEW BEST")
	end
	if data.first then
		table.insert(small, "FIRST CLEAR")
	end
	if (data.cash or 0) > 0 then
		table.insert(small, "+$" .. commas(data.cash))
	end
	local col = if data.record then RC.record elseif data.best then RC.best else RC.text
	return big, table.concat(small, "   "), col
end

---------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------
local function rowFrame(parent: Instance, i: number, h: number, labelS: number, valueS: number): any
	local r = frame(parent, { Name = "Row" .. i, Size = UDim2.new(1, 0, 0, h), LayoutOrder = i + 1 })
	local label = RaceKit.caps(r, "", labelS, RC.sub, { Name = "Label", Size = UDim2.new(1, 0, 1, 0) }, true)
	local value = RaceKit.title(r, "", valueS, RC.text, {
		Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.62, 0, 1, 0), TextXAlignment = RIGHT,
	}, true)
	value.FontFace = RaceKit.F.time
	return { frame = r, label = label, value = value, scale = new("UIScale", nil, value) }
end

local function buildPanel(root: Frame, P: boolean, name: string): any
	local W = if P then RaceUIConfig.Size.hudW.phone + 16 else RaceUIConfig.Size.hudW.pc + 24
	local panel = RaceKit.glass(root, { Name = "ActivityHud", AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(W, 0), ZIndex = 4 },
		if P then 10 else 12, RC.glass, 0.22)
	local content = frame(panel, { Name = "Content", AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0) })
	local px, py = if P then 10 else 14, if P then 6 else 9
	pad(content, px, px, py, if P then 7 else 10)
	list(content, "y", if P then 1 else 2)
	local labelS, valueS = if P then 8 else 11, if P then 14 else 19
	local rowH = if P then 17 else 24
	local title = RaceKit.title(content, string.upper(name), if P then 12 else 15, RC.cyan, {
		Name = "Title", Size = UDim2.new(1, 0, 0, if P then 16 else 21), LayoutOrder = 1, TextXAlignment = Enum.TextXAlignment.Left,
	}, true)
	local rows = {}
	for i = 1, 3 do
		rows[i] = rowFrame(content, i, rowH, labelS, valueS)
	end
	RaceKit.z(content, 4)
	return { panel = panel, title = title, rows = rows }
end

local function buildMarker(parentGui: Instance): any
	local att = Instance.new("Attachment")
	att.Name = "ActivityMark"
	att.Parent = workspace.Terrain
	local sz = RaceUIConfig.Size.marker
	local bb = new("BillboardGui", {
		Name = "ActivityMarker", Adornee = att, AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false,
		Size = UDim2.fromScale(sz.X, sz.Y), MaxDistance = 100000, Enabled = false,
	})
	local box = frame(bb, { Name = "Box", Size = UDim2.fromOffset(100, 100) })
	local sc = new("UIScale", nil, box)
	local dia = frame(box, {
		Name = "Diamond", BackgroundTransparency = 0, BackgroundColor3 = MARK, Size = UDim2.fromOffset(50, 50),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(50, 44), Rotation = 45,
	})
	corner(dia, 9)
	RaceKit.stroke(dia, RC.ink, 5)
	local chev = UIKit.chevron(box, "down", 38, 9, RC.ink, UDim2.fromOffset(50, 47))
	local plate = frame(box, {
		Name = "Finish", BackgroundTransparency = 0, BackgroundColor3 = FINISH, Size = UDim2.fromOffset(96, 38),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(50, 46), Visible = false,
	})
	corner(plate, 10)
	RaceKit.stroke(plate, RaceUIConfig.shade(FINISH, 0.35), 4)
	local word = UIKit.label(plate, "FINISH", 24, UIKit.F.display, RC.ink, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	word.FontFace = RaceKit.F.title
	word.TextSize = 24
	bb.Parent = parentGui
	return { att = att, bb = bb, box = box, scale = sc, dia = dia, chev = chev, flag = plate }
end

local function buildEdge(full: Frame): any
	local h = frame(full, { Name = "ActivityEdge", Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 3 })
	local disc = frame(h, { Name = "Disc", BackgroundTransparency = 0.06, BackgroundColor3 = RaceUIConfig.shade(MARK, 0.62), Size = UDim2.fromScale(1, 1) })
	corner(disc, "full")
	RaceKit.stroke(disc, RaceUIConfig.shade(MARK, 0.3), 2)
	local arrow = frame(h, { Name = "Arrow", Size = UDim2.fromScale(1, 1) })
	UIKit.chevron(arrow, "up", 22, 5, C.white, UDim2.fromScale(0.5, 0.42))
	local sc = new("UIScale", nil, h)
	return { holder = h, arrow = arrow, scale = sc }
end

---------------------------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------------------------
local function placePanel()
	if not ui then
		return
	end
	local hud = RaceKit.hud()
	local P = RaceKit.phone()
	local x, y = if P then 12 else 20, if P then 20 else 14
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
			Name = "ActivityNext", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(12, 12),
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

local function step(_dt: number)
	if not ui or not run then
		return
	end
	local P = RaceKit.phone()
	if P ~= ui.P then
		local r = run
		ActivityHud.hide()
		ActivityHud.show(r)
		return
	end
	local now = workspace:GetServerTimeNow()
	local clk = os.clock()
	if clk - ui.textAt >= 0.1 then
		ui.textAt = clk
		placePanel()
		local rows = ActivityHud.rows(run, now)
		for i, rw in ui.p.rows do
			local v = rows[i]
			rw.frame.Visible = v ~= nil
			if v then
				if rw.label.Text ~= v[1] then
					rw.label.Text = v[1]
				end
				if rw.value.Text ~= v[2] then
					rw.value.Text = v[2]
				end
			end
		end
	end
	-- the next thing to reach
	local target: Vector3? = run.target
	local isFinish = run.targetFinish == true
	local mk = ui.marker
	if target then
		mk.att.WorldPosition = target
		mk.bb.Enabled = true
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
	minimapMark(target, if isFinish then FINISH else MARK)
	local e = ui.edge
	local cam = workspace.CurrentCamera
	if target and cam then
		local vp = cam.ViewportSize
		local sp = cam:WorldToViewportPoint(target)
		local inside = sp.Z > 0 and sp.X >= 0 and sp.X <= vp.X and sp.Y >= 0 and sp.Y <= vp.Y
		if inside then
			e.holder.Visible = false
		else
			local s = RaceKit.scale()
			e.scale.Scale = (if P then RaceUIConfig.Size.edge.phone else RaceUIConfig.Size.edge.pc) * s / 40
			local cx, cy = vp.X / 2, vp.Y / 2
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
			e.holder.Visible = true
		end
	else
		e.holder.Visible = false
	end
end

---------------------------------------------------------------------------------------------
-- API (ActivityController)
---------------------------------------------------------------------------------------------
function ActivityHud.show(r: any)
	run = r
	if ui then
		ui.p.title.Text = string.upper(r.row.name or "")
		ui.textAt = -math.huge
		return
	end
	local P = RaceKit.phone()
	local root = RaceKit.layer("RoadsterActivity", 51)
	local full = RaceKit.layer("RoadsterActivityEdge", 49, true)
	local gui = root:FindFirstAncestorOfClass("ScreenGui")
	ui = {
		P = P, root = root, full = full, textAt = -math.huge,
		p = buildPanel(root, P, r.row.name or ""),
		marker = buildMarker((gui and gui.Parent) or root),
		edge = buildEdge(full),
	}
	placePanel()
	if not conn then
		conn = RunService.RenderStepped:Connect(function(dt)
			local ok, err = pcall(step, dt)
			if not ok then
				warn("[ActivityHud]", err)
			end
		end)
	end
	pcall(step, 0)
end

function ActivityHud.hide()
	run = nil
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
end

-- a checkpoint, ring, orb, stroke or pin count: the second row's value pops and a chime
function ActivityHud.pulse(rowIndex: number?, sound: string?)
	RaceKit.play(sound or "cp")
	if ui then
		ui.textAt = -math.huge
		local rw = ui.p.rows[rowIndex or 1]
		if rw then
			rw.scale.Scale = 1.3
			tween(rw.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

-- the end card at the top centre (its own frame: the panel may already be gone or showing the next lap)
function ActivityHud.result(data: any, row: any)
	if data.quiet then
		return -- (G2b: ended without a word)
	end
	local big, small, col = ActivityHud.resultText(data, row)
	if data.ok then
		RaceKit.play(if data.record or data.best then "win" else "finish")
	else
		RaceKit.play("whoosh")
	end
	local root = RaceKit.layer("RoadsterActivity", 51)
	if card then
		card:Destroy()
		card = nil
	end
	local P = RaceKit.phone()
	local c = RaceKit.glass(root, {
		Name = "ActivityResult", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if P then 56 else 86),
		AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), ZIndex = 6,
	}, if P then 10 else 14, RC.glass, 0.18)
	local content = frame(c, { Name = "Content", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0) })
	pad(content, if P then 14 else 22, if P then 14 else 22, if P then 6 else 10, if P then 7 else 12)
	list(content, "y", if P then 0 else 2, Enum.HorizontalAlignment.Center)
	RaceKit.title(content, string.upper(row and row.name or ""), if P then 10 else 13, RC.sub, {
		Name = "Place", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, if P then 13 else 17), LayoutOrder = 1,
	}, true)
	local bigL = RaceKit.title(content, big, if P then 24 else 34, col, {
		Name = "Big", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, if P then 28 else 40), LayoutOrder = 2,
	}, true)
	if small ~= "" then
		RaceKit.caps(content, small, if P then 10 else 13, if data.ok then RC.green else RC.sub, {
			Name = "Small", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, if P then 13 else 17), LayoutOrder = 3,
		}, true)
	end
	RaceKit.z(c, 6)
	local sc = new("UIScale", { Scale = 1.25 }, bigL)
	tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	card = c
	task.delay(4.5, function()
		if card == c then
			c:Destroy()
			card = nil
		end
	end)
end

-- (checks) the built pieces
function ActivityHud.debugParts(): any
	return ui
end

return ActivityHud
