-- SCREEN 2026-11-24, section 8 of kit_systems_check.lua (kept as its own piece of text: build_check.py splices it into the check; it is
-- never run alone). The template cars' centre screen (BodyKits `screen`, KitCar, Visuals.Kit.buildCenterScreen), each real row that
-- carries one, built detached from the NEW files and measured in the car's own frame (the root at the identity: wheels on y 0, -Z nose).
-- Geometry = every opaque part of the BUILT car (the template's meshes, the yoke's meshes, the Roadster wheels: read back by asset id
-- with AssetService:CreateEditableMeshAsync, FixedSize, never parented, RaycastLocal; plain Parts as their boxes), glass and hidden
-- parts left out (first person hides the glass: KitCar.setInteriorView). _G.S3_TRY = { <id> = { at, yaw, tilt, width, stalk } } tries
-- other numbers on a row without a push (said in the output). _G.S3_ONLY8 = true runs this section alone.
local function screenSection(N, Config, check, note, placer, census, sameCensus)
	local AS = game:GetService("AssetService")
	_G.R6_MESHES = _G.R6_MESHES or {}
	local V3 = Vector3.new
	local function meshOf(id)
		local em = _G.R6_MESHES[id]
		if em == nil then
			local okM, r = pcall(function()
				return AS:CreateEditableMeshAsync(Content.fromUri(id), { FixedSize = true })
			end)
			em = okM and r or false
			_G.R6_MESHES[id] = em
		end
		return em or nil
	end
	-- every opaque part of a built car but `skip`: { part, cf, half, em?, sc? }
	local function world(v, skip)
		local place, list, noMesh, seeThrough = placer(), {}, {}, {}
		for _, d in v:GetDescendants() do
			if not d:IsA("BasePart") or skip[d] or string.sub(d.Name, 1, 6) == "Driver" then
				continue
			end
			-- see-through parts (glass, lenses, hidden pieces) hide nothing
			if d.Transparency >= 0.1 or d.Material == Enum.Material.Glass then
				if d.Transparency < 0.99 then
					seeThrough[d.Name] = true
				end
				continue
			end
			do
				local e = { part = d, cf = place(d), half = d.Size / 2 + V3(0.001, 0.001, 0.001) }
				if d:IsA("MeshPart") and d.MeshId ~= "" then
					local em, ms = meshOf(d.MeshId), d.MeshSize
					if em and ms.X > 0 and ms.Y > 0 and ms.Z > 0 then
						e.em = em
						e.sc = V3(d.Size.X / ms.X, d.Size.Y / ms.Y, d.Size.Z / ms.Z)
					else
						noMesh[#noMesh + 1] = d.Name
					end
				end
				list[#list + 1] = e
			end
		end
		return list, noMesh, seeThrough
	end
	local AXES = { "X", "Y", "Z" }
	local function boxHit(o, d, h) -- the segment o + t d (t 0 .. 1) against the box +-h: the entry t, or nil
		local t0, t1 = 0, 1
		for _, ax in AXES do
			local oo, dd, hh = o[ax], d[ax], h[ax]
			if math.abs(dd) < 1e-9 then
				if oo < -hh or oo > hh then
					return nil
				end
			else
				local a, b = (-hh - oo) / dd, (hh - oo) / dd
				if a > b then
					a, b = b, a
				end
				if a > t0 then
					t0 = a
				end
				if b < t1 then
					t1 = b
				end
				if t0 > t1 then
					return nil
				end
			end
		end
		return t0
	end
	-- the first thing the segment origin -> origin + dir meets: its distance and the part (nil = nothing)
	local function cast(W, origin, dir)
		local len = dir.Magnitude
		local best, bestPart = math.huge, nil
		for _, e in W do
			local o, d = e.cf:PointToObjectSpace(origin), e.cf:VectorToObjectSpace(dir)
			local t = boxHit(o, d, e.half)
			if t then
				if e.em then
					local _, pt = e.em:RaycastLocal(o / e.sc, d / e.sc)
					if pt then
						local dist = (pt * e.sc - o).Magnitude
						if dist < best then
							best, bestPart = dist, e.part
						end
					end
				elseif t * len < best then
					best, bestPart = t * len, e.part
				end
			end
		end
		if bestPart then
			return best, bestPart
		end
		return nil, nil
	end
	-- the game's first-person camera at rest (CameraController: FP_REST_PITCH -5 degrees, FP_HFOV 100, the vertical field from the aspect)
	local function inView(eye, p, aspect)
		local cam = CFrame.new(eye) * CFrame.Angles(math.rad(-5), 0, 0)
		local q = cam:PointToObjectSpace(p)
		local th = math.tan(math.rad(math.clamp(math.deg(2 * math.atan(math.tan(math.rad(50)) / aspect)), 56, 74)) / 2)
		return q.X / -q.Z / (th * aspect), q.Y / -q.Z / th, q.Z < 0
	end
	local function azEl(eye, p)
		local d = p - eye
		return math.atan2(d.X, -d.Z), math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
	end
	local function dirOf(az, el)
		return V3(math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el))
	end
	-- how far a point stands into the road view from the eye, in degrees: the sight line through it, carried on past the screen, either
	-- ends on the car (dash, cowl, bonnet: the point covers only car; the answer is minus the angle it could rise before a sight line
	-- at its bearing leaves the car) or leaves the car (it hides road or sky; the answer is the angle down to the car's own line)
	local STEP = math.rad(0.1)
	local function rise(W, eye, p)
		local az, el = azEl(eye, p)
		if cast(W, eye, dirOf(az, el) * 60) then
			for k = 1, 400 do
				if not cast(W, eye, dirOf(az, el + k * STEP) * 60) then
					return -k * 0.1
				end
			end
			return -40
		end
		for k = 1, 400 do
			if cast(W, eye, dirOf(az, el - k * STEP) * 60) then
				return k * 0.1
			end
		end
		return 40
	end
	local function segDist(p, a, b)
		local ab = b - a
		local l2 = ab:Dot(ab)
		local t = if l2 < 1e-9 then 0 else math.clamp((p - a):Dot(ab) / l2, 0, 1)
		return (p - (a + ab * t)).Magnitude
	end
	local function screenParts(v)
		local list = { CenterScreen = {}, ScreenBezel = {}, ScreenStalk = {} }
		for _, d in v:GetDescendants() do
			if list[d.Name] and d:IsA("BasePart") then
				table.insert(list[d.Name], d)
			end
		end
		return list
	end
	local function guiCensus(gui)
		local rows = {}
		for _, d in gui:GetDescendants() do
			local s = d.ClassName
			if d:IsA("GuiObject") then
				s ..= string.format(" %d,%d %dx%d %s", d.Position.X.Offset, d.Position.Y.Offset, d.Size.X.Offset, d.Size.Y.Offset, d.BackgroundColor3:ToHex())
			end
			if d:IsA("TextLabel") then
				s ..= " " .. d.Text .. " " .. d.TextSize
			end
			rows[#rows + 1] = s
		end
		return rows
	end
	-- one screen measured from an eye: what the checks below read (also run on the Roadster's own screen, the yardstick)
	local function measure(v, eye)
		local place = placer()
		local sp = screenParts(v)
		local S = sp.CenterScreen[1]
		local skip = {}
		for _, l in sp do
			for _, p in l do
				skip[p] = true
			end
		end
		local W, noMesh, seeThrough = world(v, skip)
		local Sc, Ss = place(S), S.Size
		local B = sp.ScreenBezel[1]
		local Bc, Bs = if B then place(B) else Sc, if B then B.Size else Ss
		local m = { S = S, Sc = Sc, Ss = Ss, B = B, Bc = Bc, Bs = Bs, W = W, noMesh = noMesh, seeThrough = seeThrough, stalk = sp.ScreenStalk[1], place = place }
		-- the display's face: its centre, its four corners (2 % in from the edge), a 9 x 5 grid
		local pts = { { "centre", Sc * V3(0, 0, Ss.Z / 2) } }
		for _, c in { { "top left", -1, 1 }, { "top right", 1, 1 }, { "bottom left", -1, -1 }, { "bottom right", 1, -1 } } do
			pts[#pts + 1] = { c[1], Sc * V3(c[2] * 0.98 * Ss.X / 2, c[3] * 0.98 * Ss.Y / 2, Ss.Z / 2) }
		end
		for i = 0, 8 do
			for j = 0, 4 do
				pts[#pts + 1] = { "grid", Sc * V3((i / 4 - 1) * 0.98 * Ss.X / 2, (j / 2 - 1) * 0.98 * Ss.Y / 2, Ss.Z / 2) }
			end
		end
		m.hidden, m.hiddenBy = 0, {}
		for _, e in pts do
			local to = e[2] - eye
			local d, part = cast(W, eye, to)
			if d and d < to.Magnitude - 0.01 then
				m.hidden += 1
				m.hiddenBy[e[1] .. " by " .. part.Name] = true
			end
		end
		m.points = #pts
		-- facing: the display's normal (the part's +Z, its Back face) against the line to the eye
		local toEye = (eye - pts[1][2]).Unit
		m.off = math.deg(math.acos(math.clamp(Sc.ZVector:Dot(toEye), -1, 1)))
		m.dist = (eye - pts[1][2]).Magnitude
		-- in the rest camera's picture, 16:9 and a 19.5:9 phone: the corners' reach (inside = within +-1 both ways)
		m.view = {}
		for _, aspect in { 16 / 9, 19.5 / 9 } do
			local worst, front = 0, true
			for k = 2, 5 do
				local nx, ny, f = inView(eye, pts[k][2], aspect)
				worst = math.max(worst, math.abs(nx), math.abs(ny))
				front = front and f
			end
			local cx, cy = inView(eye, pts[1][2], aspect)
			m.view[#m.view + 1] = { worst = worst, front = front, cx = cx, cy = cy }
		end
		-- the road view: the bezel's whole outline (its front face's rim: 9 points along the top and bottom, 3 up each side)
		local rim = {}
		for i = 0, 8 do
			rim[#rim + 1] = Bc * V3((i / 4 - 1) * Bs.X / 2, Bs.Y / 2, Bs.Z / 2)
			rim[#rim + 1] = Bc * V3((i / 4 - 1) * Bs.X / 2, -Bs.Y / 2, Bs.Z / 2)
		end
		for j = 1, 3 do
			rim[#rim + 1] = Bc * V3(-Bs.X / 2, (j / 2 - 1) * Bs.Y / 2, Bs.Z / 2)
			rim[#rim + 1] = Bc * V3(Bs.X / 2, (j / 2 - 1) * Bs.Y / 2, Bs.Z / 2)
		end
		m.rise = -math.huge
		for _, p in rim do
			m.rise = math.max(m.rise, rise(W, eye, p))
		end
		-- the bezel's rim seen from the eye (a buried corner would be hidden)
		m.rimHidden = 0
		for _, p in rim do
			local to = p - eye
			local d = cast(W, eye, to)
			if d and d < to.Magnitude - 0.01 then
				m.rimHidden += 1
			end
		end
		-- seated on the dash: over a 9 x 5 grid of the bezel's face, nothing of the car may stand in front of the bezel's front plane
		-- (within 0.10 of it: sunk further than the bezel is deep); behind the bezel's back the gap to the car (0 = touching, none = open)
		m.covered, m.within, m.gapMin, m.gapMax, m.gapNone = 0, 0, math.huge, 0, 0
		local zf, depth = Bs.Z / 2, Bs.Z
		for i = 0, 8 do
			for j = 0, 4 do
				local u, w = (i / 4 - 1) * Bs.X / 2, (j / 2 - 1) * Bs.Y / 2
				if cast(W, Bc * V3(u, w, zf + 0.1), Bc.ZVector * -0.1) then
					m.covered += 1
				end
				if cast(W, Bc * V3(u, w, zf), Bc.ZVector * -depth) then
					m.within += 1
				end
				local g = cast(W, Bc * V3(u, w, -zf), Bc.ZVector * -1.5)
				if g then
					m.gapMin, m.gapMax = math.min(m.gapMin, g), math.max(m.gapMax, g)
				else
					m.gapNone += 1
				end
			end
		end
		-- sample points of everything the screen is made of (bezel front and back faces, the display's face, along the stalk): { p, pad }
		m.solid = {}
		for i = 0, 8 do
			for j = 0, 4 do
				local u, w = (i / 4 - 1) * Bs.X / 2, (j / 2 - 1) * Bs.Y / 2
				m.solid[#m.solid + 1] = { Bc * V3(u, w, zf), 0 }
				m.solid[#m.solid + 1] = { Bc * V3(u, w, -zf), 0 }
				m.solid[#m.solid + 1] = { Sc * V3((i / 4 - 1) * Ss.X / 2, (j / 2 - 1) * Ss.Y / 2, Ss.Z / 2), 0 }
			end
		end
		if m.stalk then
			local c, len = place(m.stalk), m.stalk.Size.Z
			for k = 0, 6 do
				m.solid[#m.solid + 1] = { c * V3(0, 0, (k / 3 - 1) * len / 2), m.stalk.Size.X * 0.71 }
			end
		end
		return m
	end

	-- the yardstick: the Roadster's own screen from the Roadster's own eye
	local RoadsterEye = N.BodyKits.Rows.Roadster.eye
	local vR = N.Visuals.createRoadster(N.cars, Config.lookAttributes({}), Config)
	local R = measure(vR, RoadsterEye)
	local Rgui = R.S:FindFirstChild("Display")
	local RguiRows = if Rgui then guiCensus(Rgui) else {}
	note(string.format("8. the Roadster's own screen (CabinMode %s) by the same measures from its eye: %.2f studs away, %.1f deg off the display's normal; all %d display points seen: %s; corners inside the rest camera's picture 16:9 %s (reach %.2f), 19.5:9 %s (reach %.2f); its rim stands %.1f deg into the road view (negative = under the car's own line)",
		tostring(vR:GetAttribute("CabinMode")), R.dist, R.off, R.points, tostring(R.hidden == 0), tostring(R.view[1].worst <= 1 and R.view[1].front), R.view[1].worst,
		tostring(R.view[2].worst <= 1 and R.view[2].front), R.view[2].worst, R.rise))
	do
		local names = {}
		for k in R.seeThrough do
			names[#names + 1] = k
		end
		table.sort(names)
		note(string.format("8. the Roadster: %d opaque parts tested (%d as boxes for want of a mesh: %s); see-through parts left out: %s", #R.W, #R.noMesh,
			table.concat(R.noMesh, ", "), table.concat(names, ", ")))
	end
	-- the limits: the Roadster's own screen by the same measures (its right corners lie past the rest picture's edge: reach 1.20; its rim
	-- stays 4.2 degrees under its car's own line); a template car's must do at least as well, and never stand in the road view at all
	local RISE_LIMIT = math.min(R.rise, 0)
	local REACH = { math.max(R.view[1].worst, 1), math.max(R.view[2].worst, 1) }

	local ids = {}
	for id, row in N.BodyKits.Rows do
		if row.module == "KitCar" and string.sub(id, 1, 2) ~= "__" then
			ids[#ids + 1] = id
		end
	end
	table.sort(ids)
	local TRY = if type(_G.S3_TRY) == "table" then _G.S3_TRY else {}
	local withScreen = 0
	for _, id in ids do
		local row = N.BodyKits.Rows[id]
		if TRY[id] ~= nil then
			row = table.clone(row)
			row.screen = TRY[id] or nil
			N.BodyKits.Rows[id] = row
			note("8. " .. id .. ": TRYING _G.S3_TRY's screen, not the staged row's")
		end
		local eq = Config.lookAttributes({})
		eq.Body = id
		local v = N.Visuals.createRoadster(N.cars, eq, Config)
		local sp = screenParts(v)
		if not row.screen then
			check(v:GetAttribute("BodyMode") == "Kit" and #sp.CenterScreen == 0 and #sp.ScreenBezel == 0 and #sp.ScreenStalk == 0,
				string.format("8. %s (no `screen`): built by KitCar with no CenterScreen / ScreenBezel / ScreenStalk part (%d / %d / %d)", id, #sp.CenterScreen,
					#sp.ScreenBezel, #sp.ScreenStalk))
			v:Destroy()
			continue
		end
		withScreen += 1
		local want = N.BodyKits.screenFrame(row)
		local S = sp.CenterScreen[1]
		-- the parts
		local place = placer()
		local okParts = v:GetAttribute("BodyMode") == "Kit" and #sp.CenterScreen == 1 and #sp.ScreenBezel == 1 and #sp.ScreenStalk == (if want.stalk then 1 else 0)
		check(okParts, string.format("8. %s: built by KitCar with exactly one CenterScreen (%d), one ScreenBezel (%d), %d ScreenStalk (the row %s a stalk)", id, #sp.CenterScreen,
			#sp.ScreenBezel, #sp.ScreenStalk, if want.stalk then "has" else "has no"))
		if not (okParts and S) then
			v:Destroy()
			continue
		end
		local B = sp.ScreenBezel[1]
		local Sc = place(S)
		local detail = S:GetAttribute("Detail") == true and B:GetAttribute("Detail") == true and (sp.ScreenStalk[1] == nil or sp.ScreenStalk[1]:GetAttribute("Detail") == true)
		check(Sc:FuzzyEq(want.cf, 1e-4) and (S.Size - want.size).Magnitude < 1e-4 and detail and S:GetAttribute("LiveScreen") == nil,
			string.format("8. %s: CenterScreen (a %s) at BodyKits.screenFrame's frame, at (%.3f, %.3f, %.3f), %.3f x %.4f x %.2f; every screen part Detail (hidden far away) %s; no LiveScreen mark at build",
				id, S.ClassName, Sc.X, Sc.Y, Sc.Z, S.Size.X, S.Size.Y, S.Size.Z, tostring(detail)))
		check(S.Size.X >= 1.1 - 1e-6 and S.Size.X <= 1.5 + 1e-6 and math.abs(S.Size.Y / S.Size.X - 387 / 800) < 1e-6,
			string.format("8. %s: the display %.3f wide (1.1 .. 1.5), %.4f tall = width x 387 / 800", id, S.Size.X, S.Size.Y))
		-- the bezel as the Roadster's builder makes it (0.04 out all round, 0.012 deeper, 0.028 behind), the stalk from behind the display
		local Bc = place(B)
		local okBezel = (B.Size - (S.Size + V3(0.08, 0.08, 0.012))).Magnitude < 1e-4 and Bc:FuzzyEq(Sc * CFrame.new(0, 0, -0.028), 1e-4)
		local stalkTxt = "no stalk"
		if sp.ScreenStalk[1] then
			local st = sp.ScreenStalk[1]
			local c = place(st)
			local a, b2 = c * V3(0, 0, st.Size.Z / 2), c * V3(0, 0, -st.Size.Z / 2)
			local from = Sc * V3(0, -S.Size.Y * 0.12, -0.06)
			local e1 = math.min((a - from).Magnitude + (b2 - want.stalk).Magnitude, (b2 - from).Magnitude + (a - want.stalk).Magnitude)
			okBezel = okBezel and e1 < 1e-3 and math.abs(st.Size.X - 0.09) < 1e-6
			stalkTxt = string.format("the stalk 0.09 thick, %.3f long, from behind the display to the row's point (off %.4f)", st.Size.Z, e1)
		end
		check(okBezel, string.format("8. %s: ScreenBezel %.3f x %.3f x %.3f = the display + (0.08, 0.08, 0.012), 0.028 behind it; %s", id, B.Size.X, B.Size.Y, B.Size.Z, stalkTxt))
		-- the static picture: the Roadster's own (same gui tree, same canvas), on the Back face, lit by itself; a faint SurfaceLight
		local gui = S:FindFirstChild("Display")
		local rows = if gui then guiCensus(gui) else {}
		local sameGui = gui ~= nil and #rows == #RguiRows and #rows > 0
		for i = 1, #rows do
			if rows[i] ~= RguiRows[i] then
				sameGui = false
			end
		end
		check(sameGui and gui.Face == Enum.NormalId.Back and gui.CanvasSize == Vector2.new(800, 387) and gui.Enabled and gui.LightInfluence == 0
			and S:FindFirstChildOfClass("SurfaceLight") ~= nil,
			string.format("8. %s: the static picture on the Back face: SurfaceGui \"Display\" %s, canvas %s, %d pieces = the Roadster's %d piece for piece %s",
				id, if gui then gui.Face.Name else "MISSING", if gui then tostring(gui.CanvasSize) else "-", #rows, #RguiRows, tostring(sameGui)))

		-- from the driver's eye
		local eye = row.eye or N.BodyKits.Rows.Roadster.eye
		local m = measure(v, eye)
		if #m.noMesh > 0 then
			check(false, "8. " .. id .. ": no geometry read back for " .. table.concat(m.noMesh, ", ") .. " (tested as boxes)")
		end
		local by = {}
		for k in m.hiddenBy do
			by[#by + 1] = k
		end
		table.sort(by)
		check(m.hidden == 0 and Sc.ZVector:Dot(eye - Sc.Position) > 0,
			string.format("8. %s from the eye (%.2f, %.2f, %.2f): the display's centre, four corners and a 9 x 5 grid (%d points) all seen past the body, interior, seats, wheels and the unturned yoke: %d hidden%s; the display faces the eye, %.1f deg off its normal (the Roadster's %.1f), %.2f studs away (the Roadster's %.2f)",
				id, eye.X, eye.Y, eye.Z, m.points, m.hidden, if #by > 0 then " (" .. table.concat(by, "; ") .. ")" else "", m.off, R.off, m.dist, R.dist))
		check(m.off <= 45, string.format("8. %s: read at %.1f deg off the display's normal (limit 45: the picture keeps cos = %.2f of its width)", id, m.off, math.cos(math.rad(m.off))))
		check(m.view[1].front and m.view[1].worst <= REACH[1] + 1e-6 and math.abs(m.view[1].cx) < 1 and math.abs(m.view[1].cy) < 1,
			string.format("8. %s in front of the camera: in the rest camera's 16:9 picture (pitch -5, 100 deg across) the display's centre at (%.2f, %.2f) of the half picture, inside it; its four corners reach %.2f (limit = the Roadster's own %.2f; 1 = the picture's edge: over it a corner shows once the player looks at the screen)",
				id, m.view[1].cx, m.view[1].cy, m.view[1].worst, REACH[1]))
		check(m.view[2].front and m.view[2].worst <= REACH[2] + 1e-6 and math.abs(m.view[2].cx) < 1 and math.abs(m.view[2].cy) < 1,
			string.format("8. %s on a 19.5:9 phone (vertical field 57.6): the display's centre at (%.2f, %.2f), inside the picture; its corners reach %.2f (limit = the Roadster's own %.2f)",
				id, m.view[2].cx, m.view[2].cy, m.view[2].worst, REACH[2]))
		check(m.rise <= RISE_LIMIT + 1e-6,
			string.format("8. %s the road view: the bezel's rim stands %.1f deg into it at most (limit %.1f = the Roadster's own, never over 0; negative = that far under the car's own dash / cowl / bonnet line at its bearing: every sight line through the rim ends on the car)",
				id, m.rise, RISE_LIMIT))
		check(m.covered == 0 and m.rimHidden == 0,
			string.format("8. %s seated, not sunk: of 45 points over the bezel's face %d have the car standing in front of the bezel's front plane (sunk past its %.3f depth), %d of the rim's 24 points hidden from the eye; %d have the car's surface inside the bezel's own depth; behind the bezel's back the car is %s away (%d of 45 points with nothing behind within 1.5)",
				id, m.covered, B.Size.Z, m.rimHidden, m.within, if m.gapMin < math.huge then string.format("%.3f .. %.3f", m.gapMin, m.gapMax) else "nowhere", m.gapNone))
		-- the yoke's swept solid (the row's yoke turned about its own axis, a full turn: more than its +-75 degree lock)
		local frame = N.Visuals.yoke(v)
		if frame then
			local inv = frame:Inverse()
			local SL = 0.02
			local prof, zmin, zmax, Rmax, nv = {}, math.huge, -math.huge, 0, 0
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Yoke" then
					local cf = place(d)
					local list = {}
					local em = d:IsA("MeshPart") and d.MeshId ~= "" and meshOf(d.MeshId)
					if em then
						local ms = d.MeshSize
						local sc = V3(d.Size.X / ms.X, d.Size.Y / ms.Y, d.Size.Z / ms.Z)
						for _, vid in em:GetVertices() do
							list[#list + 1] = cf * (em:GetPosition(vid) * sc)
						end
					else
						local h = d.Size / 2
						for _, k in { V3(1, 1, 1), V3(1, 1, -1), V3(1, -1, 1), V3(1, -1, -1), V3(-1, 1, 1), V3(-1, 1, -1), V3(-1, -1, 1), V3(-1, -1, -1) } do
							list[#list + 1] = cf * (h * k)
						end
					end
					for _, p in list do
						local q = inv * p
						local r = math.sqrt(q.X * q.X + q.Y * q.Y)
						local s = math.floor(q.Z / SL)
						prof[s] = math.max(prof[s] or 0, r)
						zmin, zmax, Rmax = math.min(zmin, q.Z), math.max(zmax, q.Z), math.max(Rmax, r)
						nv += 1
					end
				end
			end
			local inside, near = 0, math.huge
			for _, e in m.solid do
				local q = inv * e[1]
				local r = math.sqrt(q.X * q.X + q.Y * q.Y) - e[2]
				if q.Z >= zmin - e[2] and q.Z <= zmax + e[2] then
					local s = math.floor(q.Z / SL)
					local Rs = math.max(prof[s - 1] or 0, prof[s] or 0, prof[s + 1] or 0)
					if r < Rs then
						inside += 1
					end
					near = math.min(near, r - Rs)
				else
					local dz = if q.Z < zmin then zmin - q.Z else q.Z - zmax
					near = math.min(near, math.sqrt(dz * dz + math.max(0, r - Rmax) ^ 2) - e[2])
				end
			end
			check(nv > 0 and inside == 0,
				string.format("8. %s the yoke: %d points of the screen, bezel and stalk inside the yoke's swept solid (its %d mesh points turned a full turn about its axis: radius %.3f, %.3f deep); the nearest clears it by %.3f",
					id, inside, nv, Rmax, zmax - zmin, near))
		else
			note("8. " .. id .. ": the row has no `yoke` (no yoke is drawn): nothing to clear")
		end
		-- the seated driver and passenger: stand-in capsules from DriverPose's numbers (HIP, RECLINE, the thigh's angle, YOKE.grip on the
		-- row's yoke frame or the Roadster's), with a block rig's thickness (2 x 1 torso, 1-stud limbs), fuller than any avatar part
		do
			local DP = N.DriverPose
			local rec = math.rad(DP.RECLINE)
			local up = V3(0, math.cos(rec), math.sin(rec))
			local yf = frame or N.BodyKits.yokeFrame({ yoke = { at = V3(-1.3, 2.6, -0.36) } })
			local caps = {}
			local function cap(name, a, b, r)
				caps[#caps + 1] = { name = name, a = a, b = b, r = r }
			end
			for _, who in { { "driver", 1 }, { "passenger", -1 } } do
				local H = V3(DP.HIP.X * who[2], DP.HIP.Y, DP.HIP.Z)
				for _, s in { -1, 1 } do
					cap(who[1] .. " torso", H + V3(s * 0.45, 0, 0), H + V3(s * 0.45, 0, 0) + up * 1.5, 0.55)
					local hipS = H + V3(s * 0.5, 0, 0)
					local th = math.rad(DP.POSE.thigh - 90)
					local knee = hipS + V3(0, math.sin(th), -math.cos(th)) * 1.1
					cap(who[1] .. " thigh", hipS, knee, 0.5)
					cap(who[1] .. " shin", knee, knee + V3(0, -math.sin(th), -math.cos(th)) * 1.1, 0.45)
					local shoulder = H + up * 1.45 + V3(s * 0.95, 0, 0)
					local hand
					if who[1] == "driver" then
						hand = yf * V3(s * DP.YOKE.grip.X, DP.YOKE.grip.Y, DP.YOKE.grip.Z)
					else
						hand = V3(H.X + s * 0.35, 1.75, 0)
					end
					local elbow = (shoulder + hand) / 2 + V3(s * 0.25, -0.2, 0)
					cap(who[1] .. " upper arm", shoulder, elbow, 0.5)
					cap(who[1] .. " forearm", elbow, hand, 0.45)
					cap(who[1] .. " hand", hand, hand, 0.4)
				end
				cap(who[1] .. " head", H + up * 2.05, H + up * 2.05, 0.65)
			end
			local least, leastName = math.huge, ""
			for _, e in m.solid do
				for _, c in caps do
					local d = segDist(e[1], c.a, c.b) - c.r - e[2]
					if d < least then
						least, leastName = d, c.name
					end
				end
			end
			check(least > 0, string.format("8. %s the seated driver and passenger (stand-in capsules: torso, head, thighs, shins, arms, the driver's hands on the yoke's grips): the screen's nearest point clears them by %.3f (%s)",
				id, least, leastName))
		end
		-- the passenger's eye (a note: the screen is turned to the driver)
		if row.eyePassenger then
			local to = (Sc * V3(0, 0, S.Size.Z / 2)) - row.eyePassenger
			local d = cast(m.W, row.eyePassenger, to)
			note(string.format("8. %s from the passenger's eye: the display's centre %s, %.1f deg off its normal", id, if d and d < to.Magnitude - 0.01 then "HIDDEN" else "seen",
				math.deg(math.acos(math.clamp(Sc.ZVector:Dot(-to.Unit), -1, 1)))))
		end
		-- nothing else changes: the car with its screen parts taken off = the same row built without `screen`
		do
			for _, l in sp do
				for _, p in l do
					p:Destroy()
				end
			end
			local a = census(v)
			local plain = table.clone(row)
			plain.screen = nil
			N.BodyKits.Rows[id] = plain
			local v2 = N.Visuals.createRoadster(N.cars, eq, Config)
			local b = census(v2)
			N.BodyKits.Rows[id] = row
			v2:Destroy()
			sameCensus(a, b, "8. " .. id .. " with its screen parts taken off = the row built without `screen` (\"BASE\" here = with the screen, parts removed)")
		end
		-- the functions the controllers call still run on a car with a screen
		local v3 = N.Visuals.createRoadster(N.cars, eq, Config)
		local okC, eC = pcall(function()
			N.Visuals.setInteriorView(v3, true)
			N.Visuals.animate(v3, 1 / 60, { speed = 30, steer = 0.5 })
			N.Visuals.applyCustomization(v3, eq, Config)
			N.Visuals.setInteriorView(v3, false)
		end)
		local s3 = screenParts(v3).CenterScreen[1]
		check(okC and s3 ~= nil and s3.Transparency == 0 and place ~= nil,
			"8. " .. id .. ": setInteriorView / animate / applyCustomization run and leave the screen shown" .. (if okC then "" else ": " .. tostring(eC)))
		v3:Destroy()
		v:Destroy()
	end
	vR:Destroy()
	check(withScreen > 0, "8. rows with a `screen`: " .. withScreen)
end
