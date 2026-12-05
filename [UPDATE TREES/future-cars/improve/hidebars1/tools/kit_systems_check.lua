-- kit_systems_check.lua (improve\BRIEF_Systems.md, "Checks"): the template cars take part in the Roadster's systems (the deck wing,
-- the yoke, the licence plate) through Visuals' own code, and nothing changes for the Roadster, the V2 or a row without the new fields.
-- LOCAL COPY ONLY, edit mode (the command bar or an MCP run). Writes nothing that stays: two copies of ReplicatedStorage.Shared go into
-- ServerStorage._KitSys (destroyed at the end); every car is built there, detached (never in Workspace), and nothing is played.
--   BASE = the game's files as on disk  (src/Shared/Visuals.lua, KitCar.lua, BodyKits.lua)
--   NEW  = the staged files              (KitCar, BodyKits: [UPDATE TREES/future-cars/improve/systems2/stage/src/Shared/...; Visuals:
--                                         improve/systems/stage/src/Shared/Visuals.lua, which systems2 does not change)
-- both from the project's file server (http://127.0.0.1:58761/, as build\tools\push_files.lua); every other Shared module is the place's.
-- (systems2, 2026-11-23: section 7 added for the hover cars' flat wheels; user: "remember each car even floating ones need to have the
-- same tieres". The real CosmeticFxController from src is loaded beside the NEW Shared for its RIMS part.)
-- Checks:
--   1. The Roadster and the V2: BASE and NEW build the same instance tree (class, name, parent, sizes, CFrames, colours, materials,
--      welds, guis, attributes), for the plain look, a shop wing, the Admin wing; after setPlate (two names), a steer step, the wing
--      posed in / out. (The VIP plate is tried on the test row only: its shine starts a Heartbeat loop that stays for the Studio session.)
--   2. Every existing kit row (none carries the new fields): BASE and NEW build the same tree (plain look and a wing item).
--   3. A test row = a wheeled kit row + `wing` (flat, the Roadster's span), `yoke` (the Roadster's point) and `plate`: every shop WING
--      item gives the Roadster's wing placed on the mount exactly as the Roadster's stands on its deck (each Wing* part's frame in the
--      mount's frame = the Roadster's in its deck frame, out and in), the Wing attribute, the accent colour, the blade shown / hidden;
--      the Admin wing the same way; the yoke at the row's point (= the Roadster's yoke relative to its frame), Visuals.yoke returns its
--      frame, setYokeShake turns the drawn yoke by the shake (the logical turn unchanged), full lock = DriverPose.YOKE.max; the plate at
--      its frame, the owner's name, the VIP plate; CabinMode set; Interior parts Detail.
--   4. A second test row: a tilted deck normal and a narrower span: the stowed wing square to the normal, its span = the row's width.
--   5. The same kit row without the fields and every Wing item: no Wing* part, attribute Wing "None".
--   6. Every hover row (and a hover test row with the new fields): no wheel parts, and every function the controllers call runs.
--   7. Flat wheels: a hover test row with four `flat` wheels (two tilted) builds; each wheel has the Roadster wheel's parts and names
--      (the same counts as the Roadster's four), its centre at its `at`, its tyre 2 x radius across, its axle vertical within its tilt
--      and its outer face down; no part is named "WheelKnuckle" (CarVisualController pairs only that name), the row stays `hover`
--      (TireFx), steering never moves a flat wheel, hoverSpin turns each tyre about its axle (0 = never written); every shop RIMS item
--      paints its rim parts exactly as on the Roadster (the real CosmeticFxController.applyTo), the glowing rims put as many lit plates
--      on it as on the Roadster, each under its wheel; WheelMode as the Roadster's; hover rows without `wheels` are in section 2.
--   8. (systems3, SCREEN 2026-11-24; user: "wheres the screen in all the cars", "Yes, add screens") The centre screen: every real kit
--      row with `screen` builds exactly one part "CenterScreen" at BodyKits.screenFrame with the Roadster's bezel and static picture;
--      from the row's eye, by rays on the built car's real meshes: the display's centre, corners and a 9 x 5 grid all seen, facing the
--      eye, inside the rest camera's picture, nothing of it in the road view (the Roadster's own screen measured the same way is the
--      limit), seated and not sunk past its bezel, clear of the yoke's swept solid and of the seated driver and passenger; the car
--      with its screen parts taken off = the row built without `screen`; rows without `screen` build no such part. NEW = systems3's
--      three files. In section 2 a row whose only new field is `screen` is compared BASE = NEW with that field taken off (BASE has
--      no such field), and the test rows of sections 3 - 5 are built on it without the field, as before.
--   9. (cyclone1, CABIN 2026-11-24; user: "lambo especially", "wrong screen , should all have autopilot", "Yes, glass roof") The Lambro
--      Cyclone's glass-roof cabin: the row's four new entries and nothing else changed, the template's eight meshes by record, the built
--      car's glass (0.3 / 0.2), Interior in the cabin colour, dark CabinTrim with Detail, first person hiding both glass parts and giving
--      each its own transparency back, the eyes' clearance. NEW BodyKits = cyclone1's staged file (KitCar, Visuals: systems3's).
--  10. (seats1, SEATS 2026-11-24; user: "Yes, per-car seats") The per-car seats: every row without `seat` gets the Roadster's seat
--      tables (= BASE DriverPose's constants and VehicleService's old SEATS), the Cyclone's seat entry, every seat inside the cameras'
--      cabin box, the default R15 on the built Cyclone (head on headTop, hands on the yoke) and on the Roadster's seat (BASE = NEW).
--      NEW BodyKits and DriverPose = seats1's staged files; BASE DriverPose = src's (KitCar, Visuals: systems3's / src's as before).
--  11. (cabins2, CABIN2 2026-11-24; user: "Yes, per-car seats", "go") The Devlo X and Lambro Solo per-car seat cabins: the templates'
--      meshes by record (Devlo2/Trim, no Interior; Solo2/Interior), the built cars' CenterScreen and yoke, the yoke and screen adding only
--      their parts, the rest = seats2's rows built the same way, the wheels, a wing item and the plate as before, first person hiding the
--      glass only, the seated R15 (head on headTop, the driver's hands on the built yoke). NEW BodyKits = cabins2's staged file; section
--      8's stand-in seated bodies sit at each row's own seat hips. Made by cabins2\tools\make_kit_check.py.
--  12. (mounts1, MOUNTS 2026-11-24; user: "Yes, add mounts") The wing and plate mounts of the Devlo X (plate only), the Lambro Solo and the
--      Lambro Cyclone: built at the rows' frames, nothing of the body inside a wing or plate part beyond 0.03 for every wing item stowed
--      and raised, the posts' feet on the deck, the plate flat on its panel and seen from behind with a short and a long name, the VIP
--      plate on a detached test build, the rest of each car = cabins2's row built the same way. NEW BodyKits = mounts1's staged file.
--      Made by mounts1\tools\make_checks.py.
--  13. (hidebars1, HIDEBARS 2026-11-24; user: "Yes, hide bars") The Lambro Solo's canopy frame as its own template part (CanopyFrame,
--      HideInside) hidden in first person: the attribute only there, first person on every kit row hiding exactly its Glass /
--      HideInside parts and giving each its own transparency back, the Solo = its pre-split backup built the same way but for the split.
--      NEW KitCar = hidebars1's staged file; section 11's Solo template is Solo3's and its first person hides [CanopyFrame, Glass].
--      Made by hidebars1\tools\make_checks.py.
assert(game.PlaceId == 0, "local copy only: never run this in the live game's place")
local HS = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local BASE_URL = "http://127.0.0.1:58761/"
local SYS = "%5BUPDATE%20TREES/future-cars/improve/systems/stage/src/Shared/"
local SYS2 = "%5BUPDATE%20TREES/future-cars/improve/systems2/stage/src/Shared/"
local SYS3 = "%5BUPDATE%20TREES/future-cars/improve/systems3/stage/src/Shared/" -- SCREEN 2026-11-24
local CYC1 = "%5BUPDATE%20TREES/future-cars/improve/cyclone1/stage/src/Shared/" -- CABIN 2026-11-24
local SEATS1 = "%5BUPDATE%20TREES/future-cars/improve/seats1/stage/src/Shared/" -- SEATS 2026-11-24
local CAB2 = "%5BUPDATE%20TREES/future-cars/improve/cabins2/stage/src/Shared/" -- CABIN2 2026-11-24
local MNT1 = "%5BUPDATE%20TREES/future-cars/improve/mounts1/stage/src/Shared/" -- MOUNTS 2026-11-24
local HB1 = "%5BUPDATE%20TREES/future-cars/improve/hidebars1/stage/src/Shared/" -- HIDEBARS 2026-11-24
local PATHS = {
	base = { Visuals = "src/Shared/", KitCar = "src/Shared/", BodyKits = "src/Shared/", DriverPose = "src/Shared/" }, -- SEATS 2026-11-24: + DriverPose
	new = { Visuals = SYS3, KitCar = HB1, BodyKits = MNT1, DriverPose = SEATS1 }, -- HIDEBARS 2026-11-24 (KitCar was SYS3)
}
-- (round 6, 2026-11-23: the rows the place holds may be a later stage's: _G.KIT_SYS_NEW_BODYKITS = the folder path (URL form, under the
-- project root, ending in "/") of the BodyKits.lua to check as NEW; nil = systems2's. Round 6 runs it with round6's, where Orbit and
-- Nightfall are the real remodelled cars and the preview rows OrbitNew / NightfallNew are gone.)
-- (SCREEN 2026-11-24: read as _G.KIT_SYS3_NEW_BODYKITS in this file; the old name is NOT read: a value left in the Studio session by
-- an earlier round's run points at rows without BodyKits.screenFrame)
if type(_G.KIT_SYS3_NEW_BODYKITS) == "string" then
	PATHS.new.BodyKits = _G.KIT_SYS3_NEW_BODYKITS
end
local FILES = { "Visuals", "KitCar", "BodyKits", "DriverPose" } -- SEATS 2026-11-24: + DriverPose

local out, fails, passes = {}, 0, 0
local function check(ok, msg)
	if ok then
		passes += 1
	else
		fails += 1
	end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local function note(msg)
	out[#out + 1] = "     " .. msg
end
local function get(path)
	return (string.gsub(HS:GetAsync(BASE_URL .. path .. "?t=" .. tostring(os.clock()), true), "\r", ""))
end

-- a part's place from its weld chain (a detached model doesn't solve its welds; ItemVisual's bake does the same)
local function placer()
	local placed = {}
	local function place(p)
		local cf = placed[p]
		if cf then
			return cf
		end
		local w = p:FindFirstChildOfClass("Weld")
		if w and w.Part1 == p and w.Part0 and w.Part0 ~= p then
			cf = place(w.Part0) * w.C0 * w.C1:Inverse()
		else
			cf = p.CFrame
		end
		placed[p] = cf
		return cf
	end
	return place
end

local function cfText(c)
	local p = c.Position
	local x, y, z = c:ToEulerAnglesXYZ()
	return string.format("%.3f,%.3f,%.3f|%.4f,%.4f,%.4f", p.X, p.Y, p.Z, x, y, z)
end
local function v3Text(v)
	return string.format("%.3f,%.3f,%.3f", v.X, v.Y, v.Z)
end

-- one line per descendant, in tree order
local function census(m)
	local rows = {}
	local place = placer()
	for _, d in m:GetDescendants() do
		local s = d.ClassName .. " " .. d.Name .. " < " .. (if d.Parent then d.Parent.Name else "-")
		if d:IsA("BasePart") then
			s ..= " size " .. v3Text(d.Size) .. " at " .. cfText(place(d)) .. " col " .. d.Color:ToHex() .. " t " .. string.format("%.3f", d.Transparency)
				.. " " .. d.Material.Name .. " " .. d.MaterialVariant .. string.format(" r %.3f", d.Reflectance)
		elseif d:IsA("JointInstance") then
			s ..= " C0 " .. cfText(d.C0) .. " C1 " .. cfText(d.C1) .. " p0 " .. (if d.Part0 then d.Part0.Name else "nil")
		elseif d:IsA("SurfaceGui") then
			s ..= " face " .. d.Face.Name .. " on " .. tostring(d.Enabled)
		elseif d:IsA("TextLabel") then
			s ..= " text " .. d.Text .. " vis " .. tostring(d.Visible)
		elseif d:IsA("GuiObject") then
			s ..= " vis " .. tostring(d.Visible)
		elseif d:IsA("Attachment") then
			s ..= " at " .. cfText(d.CFrame)
		elseif d:IsA("Light") then
			s ..= " on " .. tostring(d.Enabled)
		end
		local keys = {}
		for k in d:GetAttributes() do
			keys[#keys + 1] = k
		end
		table.sort(keys)
		for _, k in keys do
			s ..= " @" .. k .. "=" .. tostring(d:GetAttribute(k))
		end
		rows[#rows + 1] = s
	end
	local keys = {}
	for k in m:GetAttributes() do
		keys[#keys + 1] = k
	end
	table.sort(keys)
	for _, k in keys do
		rows[#rows + 1] = "model @" .. k .. "=" .. tostring(m:GetAttribute(k))
	end
	return rows
end
local function sameCensus(a, b, label)
	local n = math.max(#a, #b)
	for i = 1, n do
		if a[i] ~= b[i] then
			check(false, string.format("%s: BASE and NEW differ at row %d of %d / %d\n       BASE %s\n       NEW  %s", label, i, #a, #b,
				tostring(a[i]), tostring(b[i])))
			return false
		end
	end
	check(true, string.format("%s: BASE = NEW, %d rows", label, #a))
	return true
end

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
				-- CABIN2 2026-11-24: each row's own seat hips (BodyKits.seat; a row without `seat` = DriverPose.HIP as before), none for a
				-- one-seat car's passenger
				local seatW = N.BodyKits.seat(id, who[1] == "passenger")
				if seatW.none then
					continue
				end
				local H = seatW.hip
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
						hand = V3(H.X + s * 0.35, H.Y + 0.4, H.Z - 0.75) -- CABIN2 2026-11-24: in the lap of its own seat (was (.., 1.75, 0) = the same for the Roadster's hips)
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

-- CABIN 2026-11-24, section 9 of cyclone1\tools\kit_systems_check.lua (make_check.py splices it in; never run alone): the Lambro Cyclone's
-- glass-roof cabin (variant B) as the game builds it from the REAL template in this place and the NEW rows (cyclone1's BodyKits).
--   the row: the four cabin entries as staged, every other field = BASE's (src's) Cyclone row
--   the template: ChassisRoot + Paint, Glass, GlassRoof, Interior, CabinTrim (Cyclone2 uploads) + Trim, HeadLamp, TailLamp (Cyclone), each
--     MeshPart's id = its record's, 0 scripts
--   the built car: KitCar, one CenterScreen, the yoke at the row's point; both glass parts Glass (24, 26, 30) at 0.3 / 0.2; Interior in the
--     player's cabin colour (Ivory by default, Sport Red when equipped, again after applyCustomization), Detail; CabinTrim dark, Detail,
--     no KitRole, never repainted; first person (Visuals.setInteriorView, the game's call) hides BOTH glass parts and nothing else, and
--     gives each its own transparency back; the eyes' clearance to every opaque surface; the glass roof straight over each eye
local function cycloneSection(N, B, Config, check, note, placer)
	local RS = game:GetService("ReplicatedStorage")
	local AS = game:GetService("AssetService")
	local V3 = Vector3.new
	_G.R6_MESHES = _G.R6_MESHES or {}
	local row, baseRow = N.BodyKits.Rows.Cyclone, B.BodyKits.Rows.Cyclone
	check(row ~= nil and row.module == "KitCar" and row.template == "Cyclone", "9. NEW BodyKits has the Cyclone row (KitCar, template Cyclone)")
	if not row then
		return
	end
	local okRow = row.eye == V3(-1.3, 3.3, 0.85) and row.eyePassenger == V3(1.3, 3.3, 0.85) and type(row.yoke) == "table"
		and row.yoke.at == V3(-1.3, 2.45, -0.56) and row.yoke.tilt == 20 and type(row.screen) == "table" and row.screen.at == V3(0.1, 2.37, -0.957)
		and row.screen.yaw == 22 and row.screen.tilt == 12 and row.screen.width == 1.1 and row.screen.stalk == V3(0.05, 2.3, -1.62)
	check(okRow, string.format("9. Cyclone row: eye %s, eyePassenger %s, yoke at %s tilt %s, screen at %s yaw %s tilt %s width %s stalk %s (REPORT_B.md section 4; the screen 0.05 lower and 1.1 wide: section 8's road-view rule)",
		tostring(row.eye), tostring(row.eyePassenger), tostring(row.yoke and row.yoke.at), tostring(row.yoke and row.yoke.tilt), tostring(row.screen and row.screen.at),
		tostring(row.screen and row.screen.yaw), tostring(row.screen and row.screen.tilt), tostring(row.screen and row.screen.width), tostring(row.screen and row.screen.stalk)))
	-- every other field = BASE's
	local function same(a, b)
		if type(a) ~= type(b) then
			return false
		end
		if type(a) ~= "table" then
			return a == b
		end
		for k, x in a do
			if not same(x, b[k]) then
				return false
			end
		end
		for k in b do
			if a[k] == nil then
				return false
			end
		end
		return true
	end
	local CHANGED = { eye = true, eyePassenger = true, yoke = true, screen = true, seat = true, wing = true, plate = true } -- SEATS 2026-11-24: + seat (section 10); MOUNTS 2026-11-24: + wing, plate (section 12)
	local differ = {}
	for k in row do
		if not CHANGED[k] and not same(row[k], baseRow[k]) then
			differ[#differ + 1] = k
		end
	end
	for k in baseRow do
		if not CHANGED[k] and row[k] == nil then
			differ[#differ + 1] = k
		end
	end
	check(#differ == 0, "9. Cyclone row: every field but eye, eyePassenger, yoke, screen = BASE's (src) row" .. (if #differ > 0 then ": DIFFER " .. table.concat(differ, ", ") else ""))

	-- the template
	local records = game:GetService("HttpService"):JSONDecode(get("%5BUPDATE%20TREES/future-cars/upload/records.json"))
	local WANT = { Paint = "Cyclone2", Glass = "Cyclone2", GlassRoof = "Cyclone2", Interior = "Cyclone2", CabinTrim = "Cyclone2", Trim = "Cyclone", HeadLamp = "Cyclone", TailLamp = "Cyclone" }
	local tpl = RS.RoadsterAssets.Bodies:FindFirstChild("Cyclone")
	local seen, bad, scripts = {}, {}, 0
	for _, d in tpl:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			scripts += 1
		end
		if d:IsA("MeshPart") then
			local key = WANT[d.Name]
			local e = key and records[key .. "/" .. d.Name]
			if not (e and d.MeshId == "rbxassetid://" .. tostring(e.id)) then
				bad[#bad + 1] = d.Name .. " " .. d.MeshId
			end
			seen[d.Name] = (seen[d.Name] or 0) + 1
		end
	end
	local missing = {}
	for n in WANT do
		if seen[n] ~= 1 then
			missing[#missing + 1] = n .. " x" .. tostring(seen[n] or 0)
		end
	end
	check(tpl and tpl.PrimaryPart and tpl.PrimaryPart.Name == "ChassisRoot" and #bad == 0 and #missing == 0 and scripts == 0,
		string.format("9. template Bodies.Cyclone: ChassisRoot + one MeshPart each of the 8 roles, every id its record's (Cyclone2: Paint, Glass, GlassRoof, Interior, CabinTrim; Cyclone: Trim, HeadLamp, TailLamp)%s%s; %d scripts",
			if #bad > 0 then "; NOT ITS RECORD: " .. table.concat(bad, ", ") else "", if #missing > 0 then "; COUNTS: " .. table.concat(missing, ", ") else "", scripts))

	-- the built car
	local function build(look)
		local eq = Config.lookAttributes(look or {})
		eq.Body = "Cyclone"
		return N.Visuals.createRoadster(N.cars, eq, Config), eq
	end
	local v, eq = build()
	local by = {}
	for _, d in v:GetDescendants() do
		if d:IsA("BasePart") then
			by[d.Name] = by[d.Name] or {}
			table.insert(by[d.Name], d)
		end
	end
	local function one(n)
		return by[n] and #by[n] == 1 and by[n][1] or nil
	end
	local place = placer()
	local frame = N.Visuals.yoke(v)
	check(v:GetAttribute("BodyMode") == "Kit" and #(by.CenterScreen or {}) == 1 and frame ~= nil and (frame.Position - row.yoke.at).Magnitude < 1e-4
		and v:GetAttribute("CabinMode") ~= nil,
		string.format("9. built Cyclone: BodyMode %s, %d CenterScreen, the yoke's frame at %s (row %s), CabinMode %s", tostring(v:GetAttribute("BodyMode")),
			#(by.CenterScreen or {}), if frame then tostring(frame.Position) else "none", tostring(row.yoke.at), tostring(v:GetAttribute("CabinMode"))))
	local GL = Color3.fromRGB(24, 26, 30)
	local g, gr = one("Glass"), one("GlassRoof")
	check(g and gr and g.Material == Enum.Material.Glass and gr.Material == Enum.Material.Glass and g.Color == GL and gr.Color == GL
		and math.abs(g.Transparency - 0.3) < 1e-6 and math.abs(gr.Transparency - 0.2) < 1e-6 and g:GetAttribute("KitRole") == nil and gr:GetAttribute("KitRole") == nil
		and not g.CastShadow and not gr.CastShadow,
		string.format("9. built Cyclone: Glass %s t %.2f, GlassRoof %s t %.2f (both Material Glass, (24, 26, 30), no KitRole, no shadow)",
			if g then g.Color:ToHex() else "MISSING", if g then g.Transparency else -1, if gr then gr.Color:ToHex() else "MISSING", if gr then gr.Transparency else -1))
	local itemColor = function(id)
		for _, it in Config.Cosmetics.Interior do
			if it.id == id then
				return Color3.fromRGB(it.color[1], it.color[2], it.color[3])
			end
		end
	end
	local ivory, red = itemColor("Ivory"), itemColor("Red")
	local inn, ct = one("Interior"), one("CabinTrim")
	check(inn and inn:GetAttribute("KitRole") == "Interior" and inn.Color == ivory and inn:GetAttribute("Detail") == true and inn.Material == Enum.Material.SmoothPlastic
		and inn.Transparency == 0,
		string.format("9. built Cyclone: Interior KitRole %s, colour %s = the default cabin item Ivory %s, Detail %s", tostring(inn and inn:GetAttribute("KitRole")),
			if inn then inn.Color:ToHex() else "MISSING", ivory:ToHex(), tostring(inn and inn:GetAttribute("Detail"))))
	local DARK = Color3.fromRGB(30, 31, 35)
	check(ct and ct.Color == DARK and ct.Material == Enum.Material.SmoothPlastic and ct.Transparency == 0 and ct:GetAttribute("Detail") == true and ct:GetAttribute("KitRole") == nil,
		string.format("9. built Cyclone: CabinTrim %s SmoothPlastic t 0, Detail %s (CarVisualController's far-away rule, as the cabin's other parts), no KitRole",
			if ct then ct.Color:ToHex() else "MISSING", tostring(ct and ct:GetAttribute("Detail"))))
	-- the cabin colour follows the equipped item; CabinTrim and glass never repainted
	local vr = build({ Interior = "Red" })
	local inR, ctR = vr:FindFirstChild("Interior", true), vr:FindFirstChild("CabinTrim", true)
	local eqRed = Config.lookAttributes({ Interior = "Red", Paint = Config.Cosmetics.Paint[#Config.Cosmetics.Paint].id })
	eqRed.Body = "Cyclone"
	N.Visuals.applyCustomization(v, eqRed, Config)
	check(inR and inR.Color == red and inn.Color == red and ctR.Color == DARK and ct.Color == DARK and g.Color == GL and gr.Color == GL
		and math.abs(g.Transparency - 0.3) < 1e-6 and math.abs(gr.Transparency - 0.2) < 1e-6,
		string.format("9. Sport Red equipped: built %s, after applyCustomization (with another paint too) %s (want %s); CabinTrim %s / %s, glass %s %.2f / %s %.2f unchanged",
			if inR then inR.Color:ToHex() else "MISSING", inn.Color:ToHex(), red:ToHex(), ctR.Color:ToHex(), ct.Color:ToHex(), g.Color:ToHex(), g.Transparency, gr.Color:ToHex(), gr.Transparency))
	vr:Destroy()
	-- first person: both glass parts and nothing else
	local function snap()
		local t = {}
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") then
				t[d] = d.Transparency
			end
		end
		return t
	end
	local before = snap()
	N.Visuals.setInteriorView(v, true)
	local on1 = snap()
	N.Visuals.setInteriorView(v, true)
	N.Visuals.animate(v, 1 / 60, { speed = 40, steer = 0.4 })
	local on2 = snap()
	N.Visuals.setInteriorView(v, false)
	local after = snap()
	local changedOn, otherOn, restored = {}, 0, true
	for p, t in before do
		if on1[p] ~= t then
			changedOn[#changedOn + 1] = string.format("%s %.2f -> %.2f", p.Name, t, on1[p])
			if not (p == g or p == gr) then
				otherOn += 1
			end
		end
		if after[p] ~= t then
			restored = false
		end
	end
	table.sort(changedOn)
	check(on1[g] == 1 and on1[gr] == 1 and on2[g] == 1 and on2[gr] == 1 and otherOn == 0,
		"9. first person (Visuals.setInteriorView(car, true), as CarVisualController calls it): Glass and GlassRoof at Transparency 1, nothing else changed; again after a second call and an animate step: "
			.. table.concat(changedOn, "; "))
	check(restored and math.abs(after[g] - 0.3) < 1e-6 and math.abs(after[gr] - 0.2) < 1e-6,
		string.format("9. out of first person (setInteriorView(car, false)): each glass part its own transparency again: Glass %.2f, GlassRoof %.2f; every other part as before: %s",
			after[g], after[gr], tostring(restored)))
	-- the eyes: clearance to every opaque surface (glass left out: first person hides it), the glass roof straight over each eye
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
	local W, Gl = {}, {}
	for _, d in v:GetDescendants() do
		if d:IsA("MeshPart") and d.MeshId ~= "" and d.Transparency < 0.99 then
			local em = meshOf(d.MeshId)
			if em then
				local ms = d.MeshSize
				local e = { part = d, cf = place(d), sc = V3(d.Size.X / ms.X, d.Size.Y / ms.Y, d.Size.Z / ms.Z), em = em }
				if d.Material == Enum.Material.Glass then
					Gl[#Gl + 1] = e
				elseif d.Transparency < 0.1 then
					W[#W + 1] = e
				end
			end
		end
	end
	local function cast(list, o, dir)
		local best, who = math.huge, nil
		for _, e in list do
			local lo, ld = e.cf:PointToObjectSpace(o) / e.sc, e.cf:VectorToObjectSpace(dir) / e.sc
			local _, pt = e.em:RaycastLocal(lo, ld)
			if pt then
				local dist = (e.cf:PointToWorldSpace(pt * e.sc) - o).Magnitude
				if dist < best then
					best, who = dist, e.part.Name
				end
			end
		end
		return if who then best else nil, who
	end
	for _, E in { { "driver", row.eye }, { "passenger", row.eyePassenger } } do
		local eye = E[2]
		local least, leastWho = math.huge, ""
		local n = 0
		for i = 0, 15 do
			local el = math.rad(-90 + i * 12)
			for j = 0, 23 do
				local az = math.rad(j * 15)
				local dir = V3(math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el)) * 1.5
				n += 1
				local d, who = cast(W, eye, dir)
				if d and d < least then
					least, leastWho = d, who
				end
			end
		end
		local up, upWho = cast(Gl, eye, V3(0, 3, 0))
		local upOpaque, upOpaqueWho = cast(W, eye, V3(0, 3, 0))
		check(least > 0.25 and up ~= nil and upWho == "GlassRoof" and (upOpaque == nil or upOpaque > up),
			string.format("9. the %s's eye %s: the nearest opaque surface (%d rays, 1.5 long) %.3f away (%s; limit 0.25); straight up the %s %.3f over it, the first opaque surface %s",
				E[1], tostring(eye), n, least, leastWho, tostring(upWho), up or -1, if upOpaque then string.format("%.3f (%s)", upOpaque, upOpaqueWho) else "none within 3"))
	end
	v:Destroy()
end

-- SEATS 2026-11-24, section 10 of seats1\tools\kit_systems_check.lua (make_check.py splices it in; never run alone): the per-car seats
-- (user: "Yes, per-car seats") with the NEW rows (seats1's BodyKits) and NEW DriverPose (seats1's), BASE = src's.
--   10.1 every row but the Cyclone has no `seat` and gets the Roadster's seat tables; those = BASE DriverPose's HIP / CUSHION_Y / ROOF_Y /
--        RECLINE and VehicleService's old SEATS numbers; NEW DriverPose's constants = BASE's
--   10.2 the Cyclone's seat: custom, headTop 3.6, the Roadster's seat place, the driver's held yoke (elbow), none for the passenger
--   10.3 every row's seats (hips, head cap) inside the cabin box the cameras test (Visuals CABIN_BOX, DriverPoseController CABIN_VIEW)
--   10.4 the NEW Cyclone as built + the default R15 seated on its seat by DriverPose (fitScale / rootIn), drawn by its joints: the head's box
--        top on headTop; the driver's hands on the yoke's grips (DriverPose.armRig with the seat's elbow, the built car's Visuals.yoke); the
--        same for the Roadster's seat with no elbow: BASE and NEW place the body the same
local function seatSection(N, B, Config, check, note)
	local V3 = Vector3.new
	local NB = N.BodyKits
	local ND, BD = N.DriverPose, B.DriverPose
	-- 10.1
	local D, P = NB.Seat.Driver, NB.Seat.Passenger
	for id, row in NB.Rows do
		if id ~= "Cyclone" and id ~= "Devlo" and id ~= "Solo" then -- CABIN2 2026-11-24: the Devlo / Solo seats: section 11
			check(row.seat == nil and NB.seat(id) == D and NB.seat(id, true) == P, "10. " .. id .. ": no `seat`, the Roadster's seat tables")
		end
	end
	check(NB.seat(nil) == D and NB.seat("NoSuchBody", true) == P, "10. no body / an unknown body: the Roadster's seat tables")
	check(D.hip == BD.HIP and D.cushion == BD.CUSHION_Y and D.roof == BD.ROOF_Y and D.recline == BD.RECLINE and P.hip == V3(1.3, 1.35, 0.75),
		"10. the Roadster's seat = BASE DriverPose's HIP / CUSHION_Y / ROOF_Y / RECLINE (passenger mirrored)")
	check(D.at == V3(-1.3, -1.25, 0.6) and P.at == V3(1.3, -1.25, 0.6) and D.maxHead == 1.98 and P.maxHead == 1.98 and D.minButt == -1.02
		and P.minButt == -1.02 and D.recline == 18, "10. the Roadster's seat = VehicleService's old SEATS (offsets, MaxHead 1.98, Recline 18, MinButt -1.02)")
	check(ND.HIP == BD.HIP and ND.CUSHION_Y == BD.CUSHION_Y and ND.ROOF_Y == BD.ROOF_Y and ND.RECLINE == BD.RECLINE, "10. NEW DriverPose constants = BASE's")
	-- 10.2
	local c, cp = NB.seat("Cyclone"), NB.seat("Cyclone", true)
	check(c.custom and cp.custom and c.headTop == 3.6 and cp.headTop == 3.6 and c.at == D.at and cp.at == P.at and c.hip == D.hip and cp.hip == P.hip
		and c.minButt == D.minButt and math.abs(c.maxHead - 1.75) < 1e-9 and c.recline == 18 and c.elbow == V3(0, -1, 0) and cp.elbow == nil
		and c.minScale == NB.Seat.MinScale and NB.Seat.MinScale == 0.6,
		string.format("10. Cyclone seat: custom, headTop %s (HeadTop attribute %.4f), the Roadster's place, recline %s, driver's elbow %s, passenger's %s, floor x%s",
			tostring(c.headTop), c.maxHead, tostring(c.recline), tostring(c.elbow), tostring(cp.elbow), tostring(c.minScale)))
	-- 10.3 (Visuals.lua / VisualsV2.lua CABIN_BOX; DriverPoseController CABIN_VIEW is larger)
	local BOX = { x = 2.7, y0 = 0.9, y1 = 4.2, z0 = -3.7, z1 = 4.2 }
	for id in NB.Rows do
		for _, pas in { false, true } do
			local s = NB.seat(id, pas)
			local top = s.headTop or s.roof
			local inside = math.abs(s.hip.X) < BOX.x and s.hip.Y > BOX.y0 and top < BOX.y1 and s.hip.Z > BOX.z0 and s.hip.Z < BOX.z1
			check(inside, string.format("10. %s %s seat: hips %s and head cap %.2f inside the camera's cabin box", id, if pas then "passenger" else "driver", tostring(s.hip), top))
		end
	end
	-- 10.4
	local Players = game:GetService("Players")
	local function rig()
		local r = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		for _, d in r:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
		r.Parent = N.cars
		return r
	end
	local function draw(r, rootCF, pose)
		local js = {}
		for _, d in r:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				js[#js + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
			elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				js[#js + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
			end
		end
		local at = { [r.HumanoidRootPart] = rootCF }
		local more = true
		while more do
			more = false
			for _, j in js do
				if at[j[1]] and not at[j[3]] then
					at[j[3]] = at[j[1]] * j[2] * (pose and pose[j[5]] or CFrame.identity) * j[4]:Inverse()
					more = true
				end
			end
		end
		for p, cf in at do
			p.CFrame = cf
		end
	end
	local function headTop(r, frame)
		local h, top = r.Head, -math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					top = math.max(top, frame:PointToObjectSpace(h.CFrame:PointToWorldSpace(Vector3.new(sx, sy, sz) * h.Size / 2)).Y)
				end
			end
		end
		return top
	end
	local eq = Config.lookAttributes({})
	eq.Body = "Cyclone"
	local v = N.Visuals.createRoadster(N.cars, eq, Config)
	local carF = v.PrimaryPart.CFrame
	local frame = N.Visuals.yoke(v)
	for _, pas in { false, true } do
		local s = NB.seat("Cyclone", pas)
		local r = rig()
		draw(r, CFrame.new(0, 900, 0), nil) -- stood on its joints
		local m = ND.measure(r)
		local k = ND.fitScale(m, s)
		r:ScaleTo(k)
		local rootCF = carF * ND.rootIn(m, k, s)
		draw(r, rootCF, ND.pose(false, s.recline, pas))
		local top = headTop(r, carF)
		check(math.abs(top - s.headTop) < 0.003, string.format("10. Cyclone %s: the default R15 at x%.4f, its head's box top %.4f = headTop %.2f (drawn by its joints)",
			if pas then "passenger" else "driver", k, top, s.headTop))
		if s.elbow then
			local arm = frame and ND.armRig(r, s.recline, carF, frame, s.elbow)
			if arm then
				draw(r, rootCF, ND.armPose(arm, 0))
			end
			local worst = 0
			for _, side in { "Left", "Right" } do
				local g = r[side .. "Hand"]:FindFirstChild(side .. "GripAttachment")
				local grip = carF * frame * V3(if side == "Right" then 0.43 else -0.43, -0.01, 0)
				worst = math.max(worst, (g.WorldPosition - grip).Magnitude)
			end
			check(arm ~= nil and worst < 0.15, string.format("10. Cyclone driver: the hands on the built car's yoke with the seat's elbow, the farther %.3f from its grip (the arms all but straight)", worst))
			-- the arms run forward to the yoke and never out toward the door (left arm: no -X): the upper arm's middle to the forearm's
			local sh = r.LeftUpperArm.Position
			local el = r.LeftLowerArm.Position
			local d = carF:VectorToObjectSpace(el - sh)
			check(d.Z < 0 and d.X > -0.05, string.format("10. Cyclone driver: the left arm runs forward, not out to the door (upper arm to forearm (%.2f, %.2f, %.2f), car axes)", d.X, d.Y, d.Z))
		end
		r:Destroy()
	end
	v:Destroy()
	-- the Roadster's seat: BASE and NEW put the same body in the same place, the same size
	for _, pas in { false, true } do
		local r = rig()
		draw(r, CFrame.new(0, 900, 0), nil)
		local mb, mn = BD.measure(r), ND.measure(r)
		local kb, kn = BD.fitScale(mb), ND.fitScale(mn, NB.seat("Roadster", pas))
		local rb, rn = BD.rootIn(mb, kb), ND.rootIn(mn, kn, NB.seat("Roadster", pas))
		check(kb == kn and rb == rn, string.format("10. the Roadster's %s seat: BASE / NEW DriverPose fit x%.4f / x%.4f, the same root frame", if pas then "passenger" else "driver", kb, kn))
		r:Destroy()
	end
end

-- CABIN2 2026-11-24, section 11 of cabins2\tools\kit_systems_check.lua (make_kit_check.py splices it in; never run alone): the Devlo X and
-- the Lambro Solo per-car seat cabins as the game builds them from the REAL templates in this place and the NEW rows (cabins2's BodyKits).
--   the template: Devlo = ChassisRoot + Paint, Accent, HeadLamp, TailLamp, Glass (Devlo/<role>) + Trim (Devlo2/Trim), NO Interior;
--     Solo = ChassisRoot + Paint, Trim, Accent, HeadLamp, TailLamp, Glass (Solo/<role>) + Interior (Solo2/Interior); ids = records, 0 scripts
--   the built car: KitCar, one CenterScreen at BodyKits.screenFrame, the yoke at the row's point, CabinMode; the yoke and the screen add only
--     their own parts (the car with them taken off = the row built without `yoke` / `screen`); without them = seats2's row built the same
--     way (its old screen taken off): the template's parts, the wheels, the lamps, the wing item, the plate all as before
--   the wheels: four knuckles at the rows' `at` (WheelOffset, SpinScale), the Roadster's wheel on each; a steer step turns the front ones
--   a wing item: as before on these rows (no `wing` entry: Wing "None", no Wing* part); setPlate / setWing / animate / applyCustomization run
--   first person: setInteriorView(true) hides the Glass part only, false gives its own transparency back
--   the seated default R15 (DriverPose.fitScale / rootIn, drawn by its joints) on the built car: head's box top on headTop; the driver's hands
--     on the BUILT yoke's grips with the seat's elbow; the Solo has no passenger; the Devlo's passenger on its own side
local function cabins2Section(N, B, Config, check, note, placer, census, sameCensus)
	local V3 = Vector3.new
	local RS = game:GetService("ReplicatedStorage")
	local HS = game:GetService("HttpService")
	local records = HS:JSONDecode(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/upload/records.json?t=" .. os.clock(), true))
	-- seats2's rows (what cars2 held before this round), as a module beside the NEW side
	local s2 = Instance.new("ModuleScript")
	s2.Name = "BodyKitsSeats2"
	s2.Source = (string.gsub(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/seats2/stage/src/Shared/BodyKits.lua?t=" .. os.clock(), true), "\r", ""))
	s2.Parent = N.cars
	local S2 = require(s2)
	local NB = N.BodyKits
	local TPL = {
		Devlo = { Paint = "Devlo", Accent = "Devlo", HeadLamp = "Devlo", TailLamp = "Devlo", Glass = "Devlo", Trim = "Devlo2" },
		Solo = { Paint = "Solo", Trim = "Solo", Accent = "Solo", HeadLamp = "Solo", TailLamp = "Solo", Glass = "Solo", Interior = "Solo3", CanopyFrame = "Solo3" }, -- HIDEBARS 2026-11-24 (Interior was Solo2)
	}
	local SCREEN_NAMES = { CenterScreen = true, ScreenBezel = true, ScreenStalk = true }
	local function strip(v, yoke, screen)
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and d.Parent then
				if (yoke and string.sub(d.Name, 1, 4) == "Yoke") or (screen and SCREEN_NAMES[d.Name]) then
					d:Destroy()
				end
			end
		end
	end
	local function build(id, row, eq)
		local kept = NB.Rows[id]
		NB.Rows[id] = row
		local ok, v = pcall(N.Visuals.createRoadster, N.cars, eq, Config)
		NB.Rows[id] = kept
		assert(ok, tostring(v))
		return v
	end
	local function look(id, wing)
		local a = Config.lookAttributes(if wing then { Wing = wing } else {})
		a.Body = id
		return a
	end
	for _, id in { "Devlo", "Solo" } do
		local row = NB.Rows[id]
		-- the template
		local tpl = RS.RoadsterAssets.Bodies:FindFirstChild(id)
		local bad, n, scripts, extra = {}, 0, 0, {}
		for _, d in tpl:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				scripts += 1
			end
			if d:IsA("MeshPart") then
				n += 1
				local key = TPL[id][d.Name]
				local e = key and records[key .. "/" .. (if d.Name == "CanopyFrame" then "Frame" else d.Name)] -- HIDEBARS 2026-11-24: the frame's record is Solo3/Frame
				if not key then
					table.insert(extra, d.Name)
				elseif not (e and d.MeshId == "rbxassetid://" .. tostring(e.id)) then
					table.insert(bad, d.Name .. " " .. d.MeshId)
				end
			end
		end
		local want = 0
		for _ in TPL[id] do
			want += 1
		end
		check(#bad == 0 and #extra == 0 and n == want and scripts == 0 and tpl.PrimaryPart and tpl.PrimaryPart.Name == "ChassisRoot",
			string.format("11. template Bodies.%s: ChassisRoot + %d MeshParts, every id its record's (%s)%s%s; no Interior: %s; %d scripts", id, n,
				if id == "Devlo" then "Devlo2: Trim; Devlo: the rest" else "Solo3: Interior, CanopyFrame (Solo3/Frame); Solo: the rest", -- HIDEBARS 2026-11-24
				if #bad > 0 then "; NOT THE RECORD: " .. table.concat(bad, ", ") else "", if #extra > 0 then "; EXTRA: " .. table.concat(extra, ", ") else "",
				if id == "Devlo" then tostring(tpl:FindFirstChild("Interior") == nil) else "n/a (the Solo keeps its Interior)", scripts))
		-- the built car
		local v = build(id, row, look(id))
		local place = placer()
		local root = v.PrimaryPart
		local screens, yokeParts = {}, 0
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "CenterScreen" then
				table.insert(screens, d)
			end
			if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Yoke" then
				yokeParts += 1
			end
		end
		local sf = NB.screenFrame(row)
		local sAt = screens[1] and root.CFrame:ToObjectSpace(place(screens[1]))
		local yf = N.Visuals.yoke(v)
		local yRow = NB.yokeFrame(row)
		check(v:GetAttribute("BodyMode") == "Kit" and #screens == 1 and sAt and sf and sAt:FuzzyEq(sf.cf, 1e-4)
			and yf and yRow and (yf.Position - yRow.Position).Magnitude < 1e-3 and v:GetAttribute("CabinMode") ~= nil and yokeParts > 0,
			string.format("11. built %s: BodyMode %s, %d CenterScreen at %s (screenFrame %s), %d yoke parts, the yoke's frame at %s (row %s), CabinMode %s", id,
				tostring(v:GetAttribute("BodyMode")), #screens, tostring(sAt and sAt.Position), tostring(sf and sf.cf.Position), yokeParts, tostring(yf and yf.Position),
				tostring(yRow and yRow.Position), tostring(v:GetAttribute("CabinMode"))))
		-- the yoke and the screen add only their own parts
		do
			local a = census(v)
			local plain = table.clone(row)
			plain.yoke, plain.screen = nil, nil
			plain.wing, plain.plate = nil, nil -- MOUNTS 2026-11-24 (section 12 checks the mounts)
			local v2 = build(id, plain, look(id))
			local b = census(v2)
			v2:Destroy()
			local rowNoMount = table.clone(row) -- MOUNTS 2026-11-24
			rowNoMount.wing, rowNoMount.plate = nil, nil
			local vx = build(id, rowNoMount, look(id))
			strip(vx, true, true)
			vx:SetAttribute("CabinMode", nil)
			local c = census(vx)
			vx:Destroy()
			sameCensus(b, c, "11. " .. id .. " with its yoke and screen parts taken off (and CabinMode) = the row built without `yoke` / `screen` (\"BASE\" here = without them)")
			-- = seats2's row (its old screen taken off) on the same template: nothing else of the car changed
			local old = S2.Rows[id]
			local oldPlain = table.clone(old)
			oldPlain.screen = nil
			local v3 = build(id, oldPlain, look(id))
			local d3 = census(v3)
			v3:Destroy()
			sameCensus(d3, b, "11. " .. id .. " built without yoke / screen = seats2's row built without its old screen (\"BASE\" = seats2's)")
			local cnt = 0
			for _ in a do
				cnt += 1
			end
			note(string.format("11. %s: built with the cabins2 row: %d census rows", id, cnt))
		end
		-- the wheels
		do
			local knuckles = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "WheelKnuckle" then
					table.insert(knuckles, d)
				end
			end
			local matched = 0
			for _, w in row.wheels do
				for _, k in knuckles do
					local wd = nil
					for _, j in root:GetChildren() do
						if j:IsA("Weld") and j.Part1 == k then
							wd = j
						end
					end
					for _, j in k:GetChildren() do
						if j:IsA("Weld") and j.Part1 == k then
							wd = j
						end
					end
					local at = root.CFrame:ToObjectSpace(place(k)).Position
					if (at - w.at).Magnitude < 1e-3 and k:GetAttribute("WheelOffset") ~= nil and k:GetAttribute("SpinScale") ~= nil then
						matched += 1
					end
				end
			end
			local okA = pcall(N.Visuals.animate, v, 1 / 60, { speed = 30, steer = 0.8, brake = true })
			check(#knuckles == 4 and matched == 4 and okA, string.format("11. %s wheels: %d knuckles, %d at their row's `at` with WheelOffset / SpinScale (the Roadster's wheel on each), a steer step runs", id, #knuckles, matched))
		end
		-- the wing item, the plate, the other calls (MOUNTS 2026-11-24: a row with mounts is section 12's)
		if row.wing == nil and row.plate == nil then
			local vw = build(id, row, look(id, "Sport"))
			local wingParts = 0
			for _, d in vw:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" then
					wingParts += 1
				end
			end
			local okC, eC = pcall(function()
				N.Visuals.setPlate(vw, "plate_check!", false)
				N.Visuals.setWing(vw, true)
				N.Visuals.animate(vw, 1 / 60, { speed = 40, steer = -0.5, wingDeploy = true })
				N.Visuals.applyCustomization(vw, look(id, "Sport"), Config)
				N.Visuals.setWing(vw, false)
			end)
			check(okC and vw:GetAttribute("Wing") == "None" and wingParts == 0 and row.wing == nil and row.plate == nil,
				string.format("11. %s with the Sport wing item: Wing %s, %d Wing* parts (the row has no `wing` / `plate` entry, as before this round); setPlate / setWing / animate / applyCustomization run%s",
					id, tostring(vw:GetAttribute("Wing")), wingParts, if okC then "" else ": " .. tostring(eC)))
			vw:Destroy()
		end
		-- first person
		do
			local before = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					before[d] = d.Transparency
				end
			end
			N.Visuals.setInteriorView(v, true)
			local hidden, wrong = {}, {}
			for d, t in before do
				if d.Transparency ~= t then
					if (d.Material == Enum.Material.Glass or d:GetAttribute("HideInside") == true) and d.Transparency == 1 then -- HIDEBARS 2026-11-24
						table.insert(hidden, d.Name)
					else
						table.insert(wrong, d.Name)
					end
				end
			end
			N.Visuals.setInteriorView(v, false)
			local back = true
			for d, t in before do
				if d.Transparency ~= t then
					back = false
				end
			end
			table.sort(hidden)
			check(#wrong == 0 and table.concat(hidden, ",") == (if id == "Solo" then "CanopyFrame,Glass" else "Glass") and back, -- HIDEBARS 2026-11-24: the Solo's frame too
				string.format("11. %s first person: setInteriorView hides [%s] only%s, and gives back every part's own transparency: %s", id, table.concat(hidden, ", "),
					if #wrong > 0 then "; ALSO CHANGED " .. table.concat(wrong, ", ") else "", tostring(back)))
		end
		-- the seated default R15 by DriverPose on the built car
		do
			local Players = game:GetService("Players")
			local ND = N.DriverPose
			local carF = root.CFrame
			local function rig()
				local r = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
				for _, d in r:GetDescendants() do
					if d:IsA("LuaSourceContainer") then
						d:Destroy()
					elseif d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
					end
				end
				r.Parent = N.cars
				return r
			end
			local function draw(r, rootCF, pose)
				local js = {}
				for _, d in r:GetDescendants() do
					if d:IsA("Motor6D") and d.Part0 and d.Part1 then
						js[#js + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
					elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
						js[#js + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
					end
				end
				local at = { [r.HumanoidRootPart] = rootCF }
				local more = true
				while more do
					more = false
					for _, j in js do
						if at[j[1]] and not at[j[3]] then
							at[j[3]] = at[j[1]] * j[2] * (pose and pose[j[5]] or CFrame.identity) * j[4]:Inverse()
							more = true
						end
					end
				end
				for p, cf in at do
					p.CFrame = cf
				end
			end
			for _, pas in { false, true } do
				local s = NB.seat(id, pas)
				if s.none then
					check(id == "Solo" and pas and NB.hasPassenger(id) == false, "11. " .. id .. ": no passenger seat (one-seat car): nobody seated there")
					continue
				end
				local r = rig()
				draw(r, CFrame.new(0, 900, 0), nil)
				local m = ND.measure(r)
				local k = ND.fitScale(m, s)
				r:ScaleTo(k)
				local rootCF = carF * ND.rootIn(m, k, s)
				draw(r, rootCF, ND.pose(false, s.recline, pas))
				local h, top = r.Head, -math.huge
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							top = math.max(top, carF:PointToObjectSpace(h.CFrame:PointToWorldSpace(V3(sx, sy, sz) * h.Size / 2)).Y)
						end
					end
				end
				local hx = carF:PointToObjectSpace(r.LowerTorso.Position).X
				check(math.abs(top - s.headTop) < 0.003 and math.abs(hx - s.hip.X) < 0.05,
					string.format("11. %s %s: the default R15 at x%.4f, its head's box top %.4f = headTop %.2f, hips at x %.3f (seat %.2f)", id, if pas then "passenger" else "driver",
						k, top, s.headTop, hx, s.hip.X))
				if s.elbow then
					local arm = yf and ND.armRig(r, s.recline, carF, yf, s.elbow)
					if arm then
						draw(r, rootCF, ND.armPose(arm, 0))
					end
					local worst = math.huge
					if arm then
						worst = 0
						for _, side in { "Left", "Right" } do
							local g = r[side .. "Hand"]:FindFirstChild(side .. "GripAttachment")
							local grip = carF * yf * V3(if side == "Right" then 0.43 else -0.43, -0.01, 0)
							worst = math.max(worst, (g.WorldPosition - grip).Magnitude)
						end
					end
					check(arm ~= nil and worst <= 0.1, string.format("11. %s driver: the hands on the BUILT car's yoke with the seat's elbow %s, the farther %.3f from its grip (limit 0.10)",
						id, tostring(s.elbow), worst))
				end
				r:Destroy()
			end
		end
		v:Destroy()
	end
	s2:Destroy()
end

-- MOUNTS 2026-11-24, section 12 of mounts1\tools\kit_systems_check.lua (make_checks.py splices it in; never run alone): the wing and plate
-- mounts (user: "Yes, add mounts"; the Cyclone's are the coordinator's addition) as the game builds them from the REAL templates and the NEW
-- rows (mounts1's BodyKits), measured against the templates' real meshes (mounts1\tools\mounts_lib.lua, read back by asset id):
--   the Devlo: no `wing` (every wing item: Wing "None", no Wing* part), its plate; the Solo and the Cyclone: wing and plate
--   every shop WING item + the Admin wing, stowed (poseWingAt 0) and raised (1): the Wing attribute; the deck wing's hinge at the row's
--     mount; every SHOWN Wing* part but the posts: no car surface more than 0.03 into it; the posts (WingUpright, the Admin wing's
--     WingAdminNeck): each side's lowest point into or touching the deck straight under it, the deck solid body
--   the plate: one LicensePlate at BodyKits.plateFrame, no car surface more than 0.03 into it, its back within 0.03 of the panel behind
--     at 9 x 5 points (+ = sunk, - = floating), every point on body, seen from straight behind; a short and a long owner name written on
--     it; the VIP plate on a DETACHED TEST BUILD only (its shine starts a Heartbeat loop per Visuals copy that lives on in edit mode)
--   the rest of the car (no wing item) with its Wing* / LicensePlate parts taken off = cabins2's row built the same way
local function mountsSection(N, B, Config, check, note, placer, census, sameCensus)
	local V3 = Vector3.new
	local HS = game:GetService("HttpService")
	local mk = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/mounts1/tools/mounts_lib.lua?x=" .. os.clock(), true))()
	local NB = N.BodyKits
	-- cabins2's rows (what cars2 held before this round)
	local c2 = Instance.new("ModuleScript")
	c2.Name = "BodyKitsCabins2"
	c2.Source = (string.gsub(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/cabins2/pushed2/src/Shared/BodyKits.lua?t=" .. os.clock(), true), "\r", ""))
	c2.Parent = N.cars
	local C2 = require(c2)
	local items = {}
	for _, it in Config.Cosmetics.Wing do
		if it.id ~= "None" then table.insert(items, it.id) end
	end
	local function look(id, wing)
		local a = Config.lookAttributes(if wing then { Wing = wing } else {})
		a.Body = id
		return a
	end
	local function build(id, row, eq)
		local kept = NB.Rows[id]
		NB.Rows[id] = row
		local ok, v = pcall(N.Visuals.createRoadster, N.cars, eq, Config)
		NB.Rows[id] = kept
		assert(ok, tostring(v))
		return v
	end
	local POST = { WingUpright = true, WingAdminNeck = true }
	local BODY = { Paint = true, Trim = true, Interior = true, CabinTrim = true }
	-- a part's depth test (a WedgePart as its wedge)
	local function depthIn(L, cf, part)
		if not part:IsA("WedgePart") then
			return L.inBox(L.names, cf, part.Size)
		end
		local h = part.Size / 2
		local nrm = V3(0, 2 * h.Z, -2 * h.Y).Unit
		local deep, who = 0, ""
		for _, A in { { cf.XVector, h.X, "Y", "Z", "X" }, { cf.YVector, h.Y, "X", "Z", "Y" }, { cf.ZVector, h.Z, "X", "Y", "Z" } } do
			for i = 0, 6 do
				for j = 0, 6 do
					local lp = { X = 0, Y = 0, Z = 0 }
					lp[A[3]] = (i / 3 - 1) * h[A[3]] * 0.999
					lp[A[4]] = (j / 3 - 1) * h[A[4]] * 0.999
					lp[A[5]] = -A[2]
					local o = cf * V3(lp.X, lp.Y, lp.Z)
					local dir = A[1] * (2 * A[2])
					local travelled, tot, oo = 0, dir.Magnitude, o
					for _ = 1, 12 do
						local d, w, p = L.first(L.names, oo, dir.Unit * (tot - travelled))
						if not d then break end
						local l = cf:PointToObjectSpace(p)
						local dep = math.min(h.X - math.abs(l.X), h.Y - math.abs(l.Y), h.Z - math.abs(l.Z), -(nrm:Dot(l - V3(0, -h.Y, -h.Z))))
						if dep > deep then deep, who = dep, w end
						travelled += d + 1e-3
						if travelled >= tot then break end
						oo = p + dir.Unit * 1e-3
					end
				end
			end
		end
		return deep, who
	end
	for _, id in { "Devlo", "Solo", "Cyclone" } do
		local row = NB.Rows[id]
		local L = mk(id)
		check(#L.unread == 0, "12. " .. id .. ": every template mesh read back (" .. table.concat(L.names, ", ") .. ")")
		-- the wing for every item, stowed and raised
		local worstPart, worstWhere, postsBad, postRows, wingAttrs = 0, "", {}, {}, {}
		for _, item in items do
			local v = build(id, row, look(id, item))
			local root = v.PrimaryPart
			local place = placer()
			local attr = v:GetAttribute("Wing")
			wingAttrs[#wingAttrs + 1] = item .. " " .. tostring(attr)
			local nWing = 0
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" then nWing += 1 end
			end
			if row.wing == nil then
				check(attr == "None" and nWing == 0, string.format("12. %s (no `wing`) with the %s item: Wing %s, %d Wing* parts", id, item, tostring(attr), nWing))
			else
				local hinge = v:FindFirstChild("WingHinge", true)
				for _, pose in { 0, 1 } do
					pcall(N.Visuals.poseWingAt, v, pose)
					local feet = {}
					for _, d in v:GetDescendants() do
						if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" and d.Name ~= "WingHinge" and d.Transparency < 1 then
							local cf = root.CFrame:ToObjectSpace(place(d))
							-- (placer caches: a part moved by the pose is placed from its weld each pose: a fresh placer per pose)
							if POST[d.Name] then
								local h = d.Size / 2
								for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
									local p = cf * V3(sx * h.X, sy * h.Y, sz * h.Z)
									local side = if cf.X < 0 then -1 else 1
									if not feet[side] or p.Y < feet[side].Y then feet[side] = p end
								end end end
							else
								local dep, who = depthIn(L, cf, d)
								if dep > worstPart then
									worstPart, worstWhere = dep, string.format("%s %s %s in %s", item, if pose == 0 then "stowed" else "raised", d.Name, who)
								end
							end
						end
					end
					for side, p in feet do
						local deck, who = L.down(p.X, p.Z)
						local okFoot = deck ~= nil and p.Y <= deck + 0.005 and BODY[who] == true
						if not okFoot then
							postsBad[#postsBad + 1] = string.format("%s %s side %d foot y %.3f deck %s (%s)", item, if pose == 0 then "stowed" else "raised", side, p.Y,
								tostring(deck and string.format("%.3f", deck)), tostring(who))
						end
						postRows[item .. side] = string.format("%s %+d: foot %.3f into %s", item, side, (deck or 0) - p.Y, tostring(who))
					end
					place = placer()
				end
				pcall(N.Visuals.poseWingAt, v, nil)
				if attr == "Track" then
					local mount = NB.wingMount(row)
					check(hinge ~= nil and mount ~= nil, string.format("12. %s %s: Wing Track, the deck wing built on the row's mount (at %s, width %s)", id, item,
						tostring(row.wing.at), tostring(row.wing.width)))
				else
					check(attr ~= nil and attr ~= "None", string.format("12. %s %s: Wing %s (an event's fixed wing)", id, item, tostring(attr)))
				end
			end
			v:Destroy()
		end
		if row.wing then
			check(worstPart <= 0.03, string.format("12. %s wing, every item stowed and raised: the deepest any car surface reaches into a shown wing part (not a post) %.3f (%s; limit 0.03)",
				id, worstPart, worstWhere))
			local pr = {}
			for _, r in postRows do pr[#pr + 1] = r end
			table.sort(pr)
			check(#postsBad == 0, string.format("12. %s wing posts: every foot into or on the deck under it, on body%s [%s]", id,
				if #postsBad > 0 then ": NOT " .. table.concat(postsBad, "; ") else "", table.concat(pr, "; ")))
		end
		-- the plate
		local v = build(id, row, look(id))
		local root = v.PrimaryPart
		local place = placer()
		local plates = {}
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "LicensePlate" then table.insert(plates, d) end
		end
		local pf = NB.plateFrame(row)
		check(#plates == 1 and pf ~= nil, string.format("12. %s: one LicensePlate (%d), the row's plate %s", id, #plates, tostring(row.plate and row.plate.at)))
		if #plates == 1 and pf then
			local lp = plates[1]
			local cf = root.CFrame:ToObjectSpace(place(lp))
			check((cf.Position - pf.Position).Magnitude < 1e-3 and cf.XVector:Dot(pf.XVector) > 0.9999, string.format("12. %s plate at BodyKits.plateFrame (%.3f, %.3f, %.4f)", id, cf.X, cf.Y, cf.Z))
			local dep, dWho = L.inBox(L.names, cf, lp.Size)
			local devMin, devMax, gaps, off, hidden = math.huge, -math.huge, 0, 0, 0
			local hx = lp.Size.X / 2
			for i = -4, 4 do
				for j = -2, 2 do
					local q = cf * V3(-hx, j / 2 * lp.Size.Y / 2 * 0.98, i / 4 * lp.Size.Z / 2 * 0.98)
					local n = cf.XVector
					local d, w = L.first(L.names, q + n * 0.5, -n * 1.0)
					if not d then
						gaps += 1
					else
						devMin, devMax = math.min(devMin, 0.5 - d), math.max(devMax, 0.5 - d)
						if not BODY[w] then off += 1 end
					end
					if L.first(L.names, cf * V3(hx + 0.002, j / 2 * lp.Size.Y / 2 * 0.98, i / 4 * lp.Size.Z / 2 * 0.98), V3(0, 0, 30)) then hidden += 1 end
				end
			end
			check(dep <= 0.03 and devMax <= 0.03 and devMin >= -0.03 and gaps == 0 and off == 0 and hidden == 0,
				string.format("12. %s plate on its panel: a car surface %.3f into it (%s); its back %+.3f .. %+.3f off the panel (limit +-0.03), gaps %d, off body %d, hidden from straight behind %d of 45",
					id, dep, dWho, devMin, devMax, gaps, off, hidden))
			-- the name as the Roadster's own plate shows it (the game's rule for long names), on this plate
			for _, name in { "PLAYER", "AVeryLongOwnerName_20" } do
				local rv = N.Visuals.createRoadster(N.cars, Config.lookAttributes({}), Config)
				pcall(N.Visuals.setPlate, rv, name, false)
				local want = {}
				for _, t in (rv:FindFirstChild("LicensePlate", true) or rv):GetDescendants() do
					if t:IsA("TextLabel") then want[#want + 1] = t.Text end
				end
				rv:Destroy()
				local okP, eP = pcall(N.Visuals.setPlate, v, name, false)
				local texts = {}
				for _, t in lp:GetDescendants() do
					if t:IsA("TextLabel") then texts[#texts + 1] = t.Text end
				end
				check(okP and #texts > 0 and table.concat(texts, "|") == table.concat(want, "|"),
					string.format("12. %s plate: setPlate(%q) writes [%s], as the Roadster's own plate [%s]%s", id, name, table.concat(texts, " | "),
						table.concat(want, " | "), if okP then "" else ": " .. tostring(eP)))
			end
		end
		-- the rest of the car = cabins2's row built the same way (the wing / plate parts taken off)
		do
			local function strip(m)
				for _, d in m:GetDescendants() do
					if d.Parent and d:IsA("BasePart") and (string.sub(d.Name, 1, 4) == "Wing" or d.Name == "LicensePlate") then d:Destroy() end
				end
			end
			local a = build(id, row, look(id))
			strip(a)
			local b = build(id, C2.Rows[id], look(id))
			strip(b)
			-- (sorted: the wing is built before the yoke and the screen, so taking its parts off leaves the others in another child order)
			local ca, cb = census(a), census(b)
			table.sort(ca)
			table.sort(cb)
			sameCensus(cb, ca, "12. " .. id .. " with its wing / plate parts taken off = cabins2's row (\"BASE\" = cabins2's; rows sorted)")
			a:Destroy()
			b:Destroy()
		end
		v:Destroy()
		-- the VIP plate, on a DETACHED TEST build only
		if row.plate then
			local tv = build(id, row, look(id))
			local okV, eV = pcall(N.Visuals.setPlate, tv, "VIPTEST", true)
			local lp = tv:FindFirstChild("LicensePlate", true)
			local col = lp and lp.Color
			local okN, eN = pcall(N.Visuals.setPlate, tv, "VIPTEST", false)
			check(okV and okN and lp ~= nil, string.format("12. %s VIP plate on a detached test build: set and cleared run (gold plate colour %s)%s", id,
				tostring(col and col:ToHex()), if okV and okN then "" else ": " .. tostring(eV) .. " / " .. tostring(eN)))
			tv:Destroy()
		end
	end
	c2:Destroy()
end

-- HIDEBARS 2026-11-24, section 13 of hidebars1's kit_systems_check.lua (spliced in by hidebars1\tools\make_checks.py; never run alone).
-- The Lambro Solo's canopy frame as its own template part, hidden in first person (user: "Yes, hide bars"):
--   a. the templates: HideInside is on ONE part of RoadsterAssets, Bodies.Solo.CanopyFrame (true, Solo3/Frame's id), and the Solo's
--      Interior is Solo3/Interior's id; no other template part carries the attribute
--   b. every real kit row built from NEW: first person (Visuals.setInteriorView(car, true), twice, then an animate step) hides exactly the
--      TEMPLATE parts that are Glass or carry HideInside and changes nothing else (KitCar's own centre screen has a Glass face and stays
--      shown, as before); out of it (false) every part has its own transparency again;
--      only the Solo has a HideInside part
--   c. the Solo built from the NEW template = the Solo built from the backup made before the split (CarTemplateBackups.
--      Solo_before_frame_split_2026_11_24, put for the build in a temporary RoadsterAssets._HB1Backup and removed after), every census row
--      but those of the Interior / CanopyFrame parts and their welds; the new Interior + CanopyFrame together fill the old Interior's box
--      (0.002) with its look (colour, material, transparency, reflectance, shadow, collision / query / touch)
local function hidebarsSection(N, Config, check, note, placer, census, sameCensus)
	local RS = game:GetService("ReplicatedStorage")
	local SS = game:GetService("ServerStorage")
	local HS = game:GetService("HttpService")
	local NB = N.BodyKits
	local records = HS:JSONDecode(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/upload/records.json?t=" .. os.clock(), true))
	local function look(id)
		local a = Config.lookAttributes({})
		a.Body = id
		return a
	end
	-- a. the templates
	do
		local marked = {}
		for _, d in RS.RoadsterAssets:GetDescendants() do
			if d:GetAttribute("HideInside") ~= nil then
				table.insert(marked, d:GetFullName() .. "=" .. tostring(d:GetAttribute("HideInside")))
			end
		end
		table.sort(marked)
		local solo = RS.RoadsterAssets.Bodies.Solo
		local fr, int = solo:FindFirstChild("CanopyFrame"), solo:FindFirstChild("Interior")
		local wantF = "rbxassetid://" .. tostring(records["Solo3/Frame"].id)
		local wantI = "rbxassetid://" .. tostring(records["Solo3/Interior"].id)
		check(#marked == 1 and marked[1] == "ReplicatedStorage.RoadsterAssets.Bodies.Solo.CanopyFrame=true" and fr and fr:IsA("MeshPart")
			and fr.MeshId == wantF and int and int:IsA("MeshPart") and int.MeshId == wantI,
			string.format("13a. HideInside in RoadsterAssets only on [%s]; Solo CanopyFrame %s (Solo3/Frame %s), Interior %s (Solo3/Interior %s)",
				table.concat(marked, ", "), tostring(fr and fr.MeshId), wantF, tostring(int and int.MeshId), wantI))
	end
	-- b. first person on every real kit row
	do
		local withMark = {}
		for id, row in NB.Rows do
			if row.module == "KitCar" and string.sub(id, 1, 2) ~= "__" then
				local okB, v = pcall(N.Visuals.createRoadster, N.cars, look(id), Config)
				if not okB then
					check(false, "13b. " .. id .. " builds: " .. tostring(v))
					continue
				end
				-- (only the TEMPLATE's parts: KitCar's own pieces, e.g. the centre screen's Glass face, are built after the glass is collected and
				-- stay shown in first person, as before this round)
				local fromTpl = {}
				local tpl = RS.RoadsterAssets:FindFirstChild(row.folder or "Bodies")
				tpl = tpl and tpl:FindFirstChild(row.template)
				for _, d in (if tpl then tpl:GetDescendants() else {}) do
					if d:IsA("BasePart") then
						fromTpl[d.Name] = true
					end
				end
				local before, want = {}, {}
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") then
						before[d] = d.Transparency
						if fromTpl[d.Name] and (d.Material == Enum.Material.Glass or d:GetAttribute("HideInside") == true) then
							want[d] = true
						end
						if d:GetAttribute("HideInside") == true then
							table.insert(withMark, id .. "." .. d.Name)
						end
					end
				end
				N.Visuals.setInteriorView(v, true)
				N.Visuals.setInteriorView(v, true)
				pcall(N.Visuals.animate, v, 1 / 60, { speed = 20, steer = 0.3 })
				local hidden, missed, wrong = {}, {}, {}
				for d, t in before do
					if want[d] then
						if d.Transparency == 1 then
							table.insert(hidden, d.Name)
						else
							table.insert(missed, d.Name)
						end
					elseif d.Transparency ~= t then
						table.insert(wrong, d.Name)
					end
				end
				N.Visuals.setInteriorView(v, false)
				local notBack = {}
				for d, t in before do
					if d.Transparency ~= t then
						table.insert(notBack, d.Name)
					end
				end
				table.sort(hidden)
				check(#missed == 0 and #wrong == 0 and #notBack == 0,
					string.format("13b. %s first person hides [%s] (every Glass / HideInside part of the template; nothing else changes)%s%s; out of it every part's own transparency again%s", id,
						table.concat(hidden, ", "), if #missed > 0 then "; NOT HIDDEN " .. table.concat(missed, ", ") else "",
						if #wrong > 0 then "; ALSO CHANGED " .. table.concat(wrong, ", ") else "",
						if #notBack > 0 then "; NOT BACK " .. table.concat(notBack, ", ") else ""))
				v:Destroy()
			end
		end
		table.sort(withMark)
		check(#withMark == 1 and withMark[1] == "Solo.CanopyFrame", "13b. built cars with a HideInside part: [" .. table.concat(withMark, ", ") .. "] (only the Solo's frame)")
	end
	-- c. the Solo from the backup made before the split
	do
		local backup = SS:FindFirstChild("CarTemplateBackups") and SS.CarTemplateBackups:FindFirstChild("Solo_before_frame_split_2026_11_24")
		if not backup then
			check(false, "13c. no ServerStorage.CarTemplateBackups.Solo_before_frame_split_2026_11_24")
			return
		end
		local tmp = RS.RoadsterAssets:FindFirstChild("_HB1Backup")
		if tmp then
			tmp:Destroy()
		end
		tmp = Instance.new("Folder")
		tmp.Name = "_HB1Backup"
		local c = backup:Clone()
		c.Name = "Solo"
		c:SetAttribute("BackupOf", nil)
		c.Parent = tmp
		tmp.Parent = RS.RoadsterAssets
		local okC, err = pcall(function()
			local row = NB.Rows.Solo
			local oldRow = table.clone(row)
			oldRow.folder = "_HB1Backup"
			local vNew = N.Visuals.createRoadster(N.cars, look("Solo"), Config)
			NB.Rows.Solo = oldRow
			local okO, vOld = pcall(N.Visuals.createRoadster, N.cars, look("Solo"), Config)
			NB.Rows.Solo = row
			assert(okO, tostring(vOld))
			local SPLIT = { Interior = true, CanopyFrame = true }
			local function rows(v)
				local r = {}
				for _, s in census(v) do
					local name, parent = string.match(s, "^%S+ (%S+) < (%S+)")
					if not (SPLIT[name] or SPLIT[parent]) then
						r[#r + 1] = s
					end
				end
				table.sort(r)
				return r
			end
			sameCensus(rows(vOld), rows(vNew), "13c. the Solo from the backup (\"BASE\") and from the split template (\"NEW\"), every census row but the Interior / CanopyFrame parts and their welds (sorted)")
			-- the two new parts fill the old Interior's box with its look
			local function box(v, names)
				local place = placer()
				local root = v.PrimaryPart
				local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
				local parts = {}
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and names[d.Name] then
						table.insert(parts, d)
						local cf = root.CFrame:ToObjectSpace(place(d))
						local h = d.Size / 2
						for _, sx in { -1, 1 } do
							for _, sy in { -1, 1 } do
								for _, sz in { -1, 1 } do
									local q = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
									lo, hi = lo:Min(q), hi:Max(q)
								end
							end
						end
					end
				end
				return lo, hi, parts
			end
			local loO, hiO, pO = box(vOld, { Interior = true })
			local loN, hiN, pN = box(vNew, SPLIT)
			local off = math.max((loO - loN).Magnitude, (hiO - hiN).Magnitude)
			local LOOK = { "Color", "Material", "Transparency", "Reflectance", "CastShadow", "CanCollide", "CanQuery", "CanTouch" }
			local differ = {}
			for _, p in pN do
				for _, k in LOOK do
					if pO[1] and p[k] ~= pO[1][k] then
						table.insert(differ, p.Name .. "." .. k)
					end
				end
			end
			check(#pO == 1 and #pN == 2 and off < 0.002 and #differ == 0,
				string.format("13c. the built Solo's Interior + CanopyFrame (%d parts) fill the old Interior's box (%d part): %s .. %s against %s .. %s, off %.4f; look differs [%s]",
					#pN, #pO, tostring(loN), tostring(hiN), tostring(loO), tostring(hiO), off, table.concat(differ, ", ")))
			vOld:Destroy()
			vNew:Destroy()
		end)
		tmp:Destroy()
		if not okC then
			check(false, "13c. ERROR " .. tostring(err))
		end
		check(RS.RoadsterAssets:FindFirstChild("_HB1Backup") == nil, "13c. the temporary RoadsterAssets._HB1Backup removed")
	end
end

local work = SS:FindFirstChild("_KitSys")
if work then
	work:Destroy()
end
work = Instance.new("Folder")
work.Name = "_KitSys"
work.Parent = SS

local ok, err = pcall(function()
	-- the two sides
	local side = {}
	for _, key in { "base", "new" } do
		local f = Instance.new("Folder")
		f.Name = key
		f.Parent = work
		local shared = RS.Shared:Clone()
		shared.Parent = f
		for _, n in FILES do
			local src = get(PATHS[key][n] .. n .. ".lua")
			local fn, e = loadstring(src, "=" .. key .. "/" .. n)
			check(fn ~= nil, key .. " " .. n .. ".lua compiles" .. (if fn then "" else ": " .. tostring(e)))
			shared[n].Source = src
		end
		local cars = Instance.new("Folder")
		cars.Name = "Cars"
		cars.Parent = f
		side[key] = {
			shared = shared, cars = cars,
			Visuals = require(shared.Visuals), BodyKits = require(shared.BodyKits), Config = require(shared.Config),
			DriverPose = require(shared.DriverPose),
		}
	end
	local B, N = side.base, side.new
	local Config = N.Config
	local K = N.Visuals.Kit
	check(type(K.WING) == "table" and type(K.YOKE) == "table" and type(K.REAR) == "table" and type(K.builder) == "function",
		"NEW Visuals.Kit exports the wing, yoke and plate pieces")

	-- the downloads (cabin meshes, wheel meshes) in on both sides before anything is compared
	for key, S in side do
		local w = S.Visuals.createRoadster(S.cars, Config.lookAttributes({}), Config)
		local t0 = os.clock()
		while os.clock() - t0 < 40 and not (S.Visuals.ensureCabin() and S.Visuals.ensureWheels()) do
			task.wait(0.25)
		end
		note(string.format("%s: cabin meshes %s, wheel meshes %s after %.1f s", key, tostring(S.Visuals.ensureCabin()), tostring(S.Visuals.ensureWheels()),
			os.clock() - t0))
		w:Destroy()
	end

	local wingItems = Config.Cosmetics.Wing
	local function look(body, wingId)
		local a = Config.lookAttributes(if wingId then { Wing = wingId } else {})
		a.Body = body
		return a
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 1. The Roadster and the V2: the same tree
	if _G.S3_ONLY8 ~= true then -- SCREEN 2026-11-24 (sections 1 - 7 as they were; closed before section 8)
	for _, body in { "Roadster", "V2" } do
		for _, wingId in { "None", "Sport", "AdminWing" } do
			local trees = {}
			for key, S in side do
				local v = S.Visuals.createRoadster(S.cars, look(if body == "V2" then "V2" else nil, wingId), Config)
				local rows = census(v)
				S.Visuals.setPlate(v, "plate_check!", false)
				S.Visuals.animate(v, 1 / 60, { speed = 30, steer = 0.6, brake = true, wingDeploy = true })
				for _, r in census(v) do rows[#rows + 1] = "after plate + step: " .. r end
				-- (the VIP plate only on the test row in section 3: its shine starts a Heartbeat loop per Visuals copy that lives on in edit mode)
				S.Visuals.setPlate(v, "second_name", false)
				S.Visuals.setWing(v, false)
				S.Visuals.poseWingAt(v, 0.5, true)
				for _, r in census(v) do rows[#rows + 1] = "after rename + wing: " .. r end
				S.Visuals.poseWingAt(v, nil)
				rows[#rows + 1] = "wingOn " .. tostring(S.Visuals.wingOn(v)) .. " yoke " .. tostring((S.Visuals.yoke(v)))
				trees[key] = rows
				v:Destroy()
			end
			sameCensus(trees.base, trees.new, body .. " with wing item " .. wingId)
		end
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 2. Every existing kit row (no new fields today): the same tree
	local kitRows, hoverRows, wheeled = {}, {}, nil
	-- (a row's template folder: `folder`, nil = Bodies; round 2's preview rows live in BodiesPreview)
	local assets = RS:FindFirstChild("RoadsterAssets")
	for id, row in N.BodyKits.Rows do
		if row.module == "KitCar" then
			local bodies = assets and assets:FindFirstChild(row.folder or "Bodies")
			if not (bodies and bodies:FindFirstChild(row.template)) then
				check(false, id .. ": template RoadsterAssets." .. tostring(row.folder or "Bodies") .. "." .. tostring(row.template)
					.. " is not in this place (run this where the templates are)")
				continue
			end
			local flat = false
			for _, w in row.wheels or {} do
				if w.flat then
					flat = true
				end
			end
			local fields = row.wing ~= nil or row.yoke ~= nil or row.plate ~= nil or flat or row.folder ~= nil
			if fields then
				-- (a remodel's numbers are in: BASE builds it without them, so the two trees are meant to differ)
				note(id .. " carries the new fields: left out of the BASE = NEW compare and of the test rows")
			else
				table.insert(kitRows, id)
			end
			if row.hover then
				table.insert(hoverRows, id)
			elseif not fields and row.wheels and #row.wheels == 4 and (wheeled == nil or id == "Solara") then
				wheeled = id
			end
		end
	end
	table.sort(kitRows)
	for _, id in kitRows do
		for _, wingId in { "None", "Track" } do
			local trees = {}
			-- SCREEN 2026-11-24: the staged row without its `screen` for this compare (section 8 proves the screen adds only its own parts)
			local kept = N.BodyKits.Rows[id]
			if kept.screen ~= nil then
				local plain = table.clone(kept)
				plain.screen = nil
				N.BodyKits.Rows[id] = plain
			end
			local keptB = B.BodyKits.Rows[id] -- CABIN 2026-11-24: src holds systems3's rows since the port: off on BASE too
			if keptB and keptB.screen ~= nil then
				local plainB = table.clone(keptB)
				plainB.screen = nil
				B.BodyKits.Rows[id] = plainB
			end
			for key, S in side do
				local v = S.Visuals.createRoadster(S.cars, look(id, wingId), Config)
				local rows = census(v)
				S.Visuals.setPlate(v, "plate_check", false)
				S.Visuals.animate(v, 1 / 60, { speed = 30, steer = 0.6, wingDeploy = true })
				for _, r in census(v) do rows[#rows + 1] = "after plate + step: " .. r end
				trees[key] = rows
				v:Destroy()
			end
			N.BodyKits.Rows[id] = kept -- SCREEN 2026-11-24
			B.BodyKits.Rows[id] = keptB -- CABIN 2026-11-24
			sameCensus(trees.base, trees.new, id .. " (no new fields" .. (if kept.screen ~= nil then "; its `screen` taken off" else "") .. ") with wing item " .. wingId)
		end
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 3. A test row with the three fields: the Roadster's pieces, placed on the row's points
	-- CABIN2 2026-11-24: every real wheeled kit row now carries new fields (the Devlo and the Solo were the last plain ones): the test
	-- rows of sections 3 - 5 stand on a sandbox copy of the Devlo's row with its yoke / screen / seat / eyePassenger taken off (its
	-- template, wheels, size, glow ... as the real row), registered as "__Plain" in the NEW rows only
	if wheeled == nil and N.BodyKits.Rows.Devlo then
		local p = table.clone(N.BodyKits.Rows.Devlo)
		p.yoke, p.screen, p.seat, p.eyePassenger = nil, nil, nil, nil
		p.wing, p.plate = nil, nil -- MOUNTS 2026-11-24: the Devlo's row has a plate now; the test rows stand on a row without mounts, as before
		N.BodyKits.Rows.__Plain = p
		wheeled = "__Plain"
		note("no real wheeled kit row without new fields is left: the test rows stand on __Plain = the Devlo's row without yoke / screen / seat / eyePassenger")
	end
	assert(wheeled, "no wheeled kit row with a template in this place")
	local YOKE_AT = Vector3.new(-1.3, 2.6, -0.36) -- the Roadster's yoke hub (Visuals YOKE_CF)
	local base = N.BodyKits.Rows[wheeled]
	local sizeZ = base.size and base.size.Z or 16
	local testA = table.clone(base)
	testA.screen = nil -- SCREEN 2026-11-24 (the test rows as before: no screen)
	testA.wing = { at = Vector3.new(0, 3.1, sizeZ / 2 - 1.2) }
	testA.yoke = { at = YOKE_AT }
	testA.plate = { at = Vector3.new(0, 1.9, sizeZ / 2 + 0.05) }
	N.BodyKits.Rows.__SysA = testA
	local testB = table.clone(base)
	testB.screen = nil -- SCREEN 2026-11-24
	testB.wing = { at = Vector3.new(0, 3.0, sizeZ / 2 - 1.3), normal = Vector3.new(0, 1, 0.18).Unit, width = 6.0 }
	N.BodyKits.Rows.__SysB = testB
	note("test rows on " .. wheeled .. "'s template: __SysA (flat deck, the Roadster's span, the Roadster's yoke point, a plate), __SysB (tilted deck, 6.0 span)")

	-- the Roadster's wing parts in its deck frame (from its hinge: the pivot is the blade's leading edge, thick / 2 + 0.01 over the deck)
	local W = K.WING
	-- (measured stowed: out, the hinge stands `lift` higher; the car's own pose is put back after)
	local function deckOfRoadster(v)
		N.Visuals.poseWingAt(v, 0)
		local p = placer()(v:FindFirstChild("WingHinge", true)).Position
		N.Visuals.poseWingAt(v, nil)
		return CFrame.new(p.X, p.Y - W.thick / 2 - 0.01, p.Z + W.chord / 2)
	end
	local function wingParts(v, prefix)
		local list = {}
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix) == prefix then
				list[#list + 1] = d
			end
		end
		return list
	end
	-- each part's frame in `frame` (and its size, transparency), in tree order
	local function rel(v, frame, prefix)
		local place, list = placer(), {}
		for _, p in wingParts(v, prefix) do
			list[#list + 1] = { name = p.Name, cf = frame:ToObjectSpace(place(p)), size = p.Size, t = p.Transparency }
		end
		return list
	end
	local function sameRel(a, b, label, sx)
		sx = sx or 1
		if #a ~= #b or #a == 0 then
			check(false, string.format("%s: %d parts on the kit, %d on the Roadster", label, #a, #b))
			return
		end
		local worst, worstName, t = 0, "", true
		for i = 1, #a do
			local A, R = a[i], b[i]
			local want = CFrame.new(R.cf.X * sx, R.cf.Y, R.cf.Z) * R.cf.Rotation
			local e = (A.cf.Position - want.Position).Magnitude + (A.cf.LookVector - want.LookVector).Magnitude + (A.cf.UpVector - want.UpVector).Magnitude
			if A.name ~= R.name then
				e = math.huge
			end
			if e > worst then
				worst, worstName = e, A.name
			end
			if A.t ~= R.t then
				t = false
			end
		end
		check(worst < 2e-3 and t, string.format("%s: %d parts, worst %.2e (%s), shown / hidden alike %s", label, #a, worst, worstName, tostring(t)))
	end

	local mountA = N.BodyKits.wingMount(testA).cf
	for _, item in wingItems do
		local vR = N.Visuals.createRoadster(N.cars, look(nil, item.id), Config)
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", item.id), Config)
		local deckR = deckOfRoadster(vR)
		local wantAttr = if item.shape == nil or item.id == "None" then "None" elseif item.shape == "Track" then "Track" else item.shape
		check(vK:GetAttribute("BodyMode") == "Kit" and vK:GetAttribute("Wing") == wantAttr and vR:GetAttribute("Wing") == wantAttr,
			string.format("__SysA wing item %s: built by KitCar, Wing attribute %s (Roadster %s, want %s)", item.id, tostring(vK:GetAttribute("Wing")),
			tostring(vR:GetAttribute("Wing")), wantAttr))
		check(N.Visuals.wingOn(vK) == N.Visuals.wingOn(vR), string.format("__SysA wing item %s: wingOn %s = the Roadster's", item.id, tostring(N.Visuals.wingOn(vK))))
		-- out (as it stands in the world), then stowed, then out again (the turntable's loop), each against the Roadster
		sameRel(rel(vK, mountA, "Wing"), rel(vR, deckR, "Wing"), "__SysA wing item " .. item.id .. ", out: every Wing* part on the mount as the Roadster's on its deck")
		N.Visuals.poseWingAt(vK, 0)
		N.Visuals.poseWingAt(vR, 0)
		sameRel(rel(vK, mountA, "Wing"), rel(vR, deckR, "Wing"), "__SysA wing item " .. item.id .. ", stowed")
		N.Visuals.poseWingAt(vK, nil)
		N.Visuals.poseWingAt(vR, nil)
		if item.shape == "Track" then
			local accent = vK:FindFirstChild("WingAccent", true)
			check(accent ~= nil and accent.Color == N.Visuals.wingAccent(item.id), "__SysA wing item " .. item.id .. ": the accent line in the finish's colour")
			local blade = vK:FindFirstChild("WingBlade", true)
			check(blade ~= nil and blade.Transparency == 0 and blade:GetAttribute("CosmeticRole") == "WingPaint",
				"__SysA wing item " .. item.id .. ": blade shown, CosmeticRole WingPaint (CosmeticFxController paints the finish)")
		elseif item.shape ~= nil and item.id ~= "None" then
			-- an event's fixed wing: its parts placed as the Roadster's, the deck wing hidden
			sameRel(rel(vK, mountA, "WingAdmin"), rel(vR, deckR, "WingAdmin"), "__SysA wing item " .. item.id .. ": the fixed wing's parts on the mount as the Roadster's")
			local blade = vK:FindFirstChild("WingBlade", true)
			check(blade ~= nil and blade.Transparency == 1, "__SysA wing item " .. item.id .. ": the deck wing hidden under the fixed wing")
		else
			local blade = vK:FindFirstChild("WingBlade", true)
			check(blade ~= nil and blade.Transparency == 1 and #wingParts(vK, "WingAdmin") == 0, "__SysA wing item None: the deck wing built and hidden, no fixed wing")
		end
		vR:Destroy()
		vK:Destroy()
	end
	-- an item change on a built car (the garage: applyCustomization again) takes the fixed wing off and the deck wing back
	do
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", "AdminWing"), Config)
		local n0 = #wingParts(vK, "WingAdmin")
		N.Visuals.applyCustomization(vK, look("__SysA", "Gold"), Config)
		local blade = vK:FindFirstChild("WingBlade", true)
		check(n0 > 0 and #wingParts(vK, "WingAdmin") == 0 and blade.Transparency == 0 and vK:GetAttribute("Wing") == "Track",
			string.format("__SysA AdminWing -> Gold on the built car: fixed wing %d -> %d parts, the deck wing back", n0, #wingParts(vK, "WingAdmin")))
		vK:Destroy()
	end

	-- the yoke
	do
		local vR = N.Visuals.createRoadster(N.cars, look(nil, "None"), Config)
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", "None"), Config)
		local frame, angle = N.Visuals.yoke(vK)
		local want = N.BodyKits.yokeFrame(testA)
		check(frame ~= nil and (frame.Position - YOKE_AT).Magnitude < 1e-6 and frame:FuzzyEq(want, 1e-6) and angle == 0,
			"__SysA Visuals.yoke returns the row's frame (" .. (if frame then cfText(frame) else "nil") .. "), turn 0")
		local fR = N.Visuals.yoke(vR)
		check(fR ~= nil and fR:FuzzyEq(frame, 1e-5), "__SysA the yoke frame at the Roadster's point = the Roadster's own yoke frame")
		local modeK, modeR = vK:GetAttribute("CabinMode"), vR:GetAttribute("CabinMode")
		check(modeK == "Mesh" or modeK == "Parts", "__SysA CabinMode " .. tostring(modeK) .. " (the Roadster's " .. tostring(modeR) .. ")")
		if modeK == modeR then
			sameRel(rel(vK, frame, "Yoke"), rel(vR, fR, "Yoke"), "__SysA every Yoke* part in the yoke frame as the Roadster's")
		else
			note("__SysA yoke mode differs from the Roadster's build (cabin meshes loaded between the builds?): part-by-part compare skipped")
		end
		local yokeParts = wingParts(vK, "Yoke")
		local detail = #yokeParts > 0
		for _, p in yokeParts do
			if p:GetAttribute("Detail") ~= true then
				detail = false
			end
		end
		check(detail, string.format("__SysA %d Yoke* parts, all Detail (hidden far away, as the Roadster's cabin)", #yokeParts))
		-- the turning piece: YokeSoft (mesh) or YokeHub (parts)
		local turning = vK:FindFirstChild("YokeSoft", true) or vK:FindFirstChild("YokeHub", true)
		local function at()
			return placer()(turning)
		end
		N.Visuals.animate(vK, 1 / 60, { speed = 0, steer = 0 })
		local c0 = at()
		check((c0.Position - YOKE_AT).Magnitude < 0.05, string.format("__SysA the yoke's %s at the row's point (off by %.3f)", turning.Name, (c0.Position - YOKE_AT).Magnitude))
		N.Visuals.setYokeShake(vK, 0.2)
		N.Visuals.animate(vK, 1 / 60, { speed = 0, steer = 0 })
		local c1 = at()
		local _, turned = (c0:Inverse() * c1):ToAxisAngle()
		local _, logical = N.Visuals.yoke(vK)
		check(math.abs(turned - 0.2) < 1e-3 and logical == 0, string.format("__SysA setYokeShake 0.2: the drawn yoke turned %.4f rad, the logical turn %s", turned, tostring(logical)))
		N.Visuals.setYokeShake(vK, 0)
		for _ = 1, 30 do
			N.Visuals.animate(vK, 1 / 60, { speed = 20, steer = 1 })
		end
		local _, lock = N.Visuals.yoke(vK)
		check(math.abs(lock + N.DriverPose.YOKE.max) < 1e-6, string.format("__SysA full right lock: the yoke's turn %.4f = -YOKE.max %.4f", lock, N.DriverPose.YOKE.max))
		check(type(N.Visuals.cameraInside(vK)) == "boolean", "__SysA cameraInside answers (" .. tostring(N.Visuals.cameraInside(vK)) .. ")")
		local interior, marked = 0, 0
		for _, d in vK:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Interior" then
				interior += 1
				if d:GetAttribute("Detail") == true then
					marked += 1
				end
			end
		end
		-- (round 2: with 0 Interior parts this proved nothing and printed "ok"; the old templates made by kit_from_meshes.lua give
		-- their Interior mesh no KitRole, so it is said plainly and the real cars are checked in round2\tools\preview_check.lua)
		if interior == 0 then
			note("__SysA Interior parts Detail: NOT TESTED here (" .. wheeled .. "'s template has no KitRole Interior part)")
		else
			check(interior == marked, string.format("__SysA Interior parts Detail: %d of %d", marked, interior))
		end
		vR:Destroy()
		vK:Destroy()
	end

	-- the plate
	do
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", "None"), Config)
		local plate = vK:FindFirstChild("LicensePlate", true)
		local want = N.BodyKits.plateFrame(testA)
		check(plate ~= nil and placer()(plate):FuzzyEq(want, 1e-4), "__SysA LicensePlate at the row's plate frame")
		N.Visuals.setPlate(vK, "plate_check!", false)
		local gui = plate and plate:FindFirstChild("PlateText")
		local label = gui and gui:FindFirstChildOfClass("TextLabel")
		check(label ~= nil and label.Text == "PLATE_CHEC", "__SysA setPlate writes the name (" .. (if label then label.Text else "nil") .. ")")
		N.Visuals.setPlate(vK, "plate_check", true)
		local badge = gui and gui:FindFirstChild("VipBadge")
		check(badge ~= nil and badge.Visible and plate.Color ~= Color3.fromRGB(196, 199, 205), "__SysA the VIP plate (badge shown, gold plate)")
		N.Visuals.setPlate(vK, "plate_check", false)
		check(badge ~= nil and not badge.Visible and plate.Color == Color3.fromRGB(196, 199, 205), "__SysA back to the plain plate")
		vK:Destroy()
		local vPlain = N.Visuals.createRoadster(N.cars, look(wheeled, "None"), Config)
		local okP = pcall(N.Visuals.setPlate, vPlain, "plate_check", true)
		check(okP and vPlain:FindFirstChild("LicensePlate", true) == nil, wheeled .. " (no plate field): no plate, setPlate a no-op")
		vPlain:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 4. A tilted deck and a narrower span
	do
		local mB = N.BodyKits.wingMount(testB)
		local s = mB.half / W.half
		local vR = N.Visuals.createRoadster(N.cars, look(nil, "Sport"), Config)
		local vK = N.Visuals.createRoadster(N.cars, look("__SysB", "Sport"), Config)
		local deckR = deckOfRoadster(vR)
		N.Visuals.poseWingAt(vK, 0)
		N.Visuals.poseWingAt(vR, 0)
		sameRel(rel(vK, mB.cf, "Wing"), rel(vR, deckR, "Wing"), string.format("__SysB stowed on a deck tilted %.1f deg, span x%.3f", math.deg(math.acos(testB.wing.normal.Y)), s), s)
		local flat = nil
		for _, p in wingParts(vK, "WingBlade") do
			if p.Shape == Enum.PartType.Block then
				flat = p
			end
		end
		check(flat ~= nil and math.abs(flat.Size.X - testB.wing.width) < 1e-3, string.format("__SysB the blade %.3f wide = the row's width %.3f", flat and flat.Size.X or -1, testB.wing.width))
		check(flat ~= nil and placer()(flat).UpVector:Dot(testB.wing.normal) > 0.9999, "__SysB the stowed blade lies square to the deck's normal")
		vR:Destroy()
		vK:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 5. No field, no wing
	for _, item in wingItems do
		local v = N.Visuals.createRoadster(N.cars, look(wheeled, item.id), Config)
		check(#wingParts(v, "Wing") == 0 and v:GetAttribute("Wing") == "None" and N.Visuals.wingOn(v) == false and N.Visuals.yoke(v) == nil,
			wheeled .. " (no wing field) wing item " .. item.id .. ": no Wing* part, Wing None, wingOn false, no yoke")
		v:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 6. Hover rows: no wheels, and every function the controllers call
	local WHEEL_NAMES = { WheelKnuckle = true, Tyre = true, RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true, WheelRim = true, WheelDisc = true,
		WheelHub = true }
	local hoverTest = {}
	for _, id in hoverRows do
		table.insert(hoverTest, id)
		local t = table.clone(N.BodyKits.Rows[id])
		local sz = t.size and t.size.Z or 16
		t.wing = { at = Vector3.new(0, 3.2, sz / 2 - 1.2) }
		t.yoke = { at = YOKE_AT }
		t.plate = { at = Vector3.new(0, 1.9, sz / 2 + 0.05) }
		N.BodyKits.Rows["__SysHover" .. id] = t
		table.insert(hoverTest, "__SysHover" .. id)
	end
	check(#hoverRows > 0, "hover rows found: " .. table.concat(hoverRows, ", "))
	for _, id in hoverTest do
		local v = N.Visuals.createRoadster(N.cars, look(id, "Sport"), Config)
		local wheels = 0
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and WHEEL_NAMES[d.Name] then
				wheels += 1
			end
		end
		-- (a hover row may carry flat wheels: section 7 checks those; a row without `wheels` has none at all)
		local rowWheels = N.BodyKits.Rows[id].wheels
		local want0 = rowWheels == nil or #rowWheels == 0
		check(v:GetAttribute("BodyMode") == "Kit" and (wheels == 0 or not want0),
			string.format("%s (hover) built by KitCar with %d wheel parts%s", id, wheels, if want0 then "" else " (flat wheels: section 7)"))
		local calls = {
			{ "setPlate", function() N.Visuals.setPlate(v, "plate_check") end },
			{ "applyCustomization", function() N.Visuals.applyCustomization(v, look(id, "AdminWing"), Config) end },
			{ "setFlight", function() N.Visuals.setFlight(v, true, false); N.Visuals.setFlight(v, false) end },
			{ "setDoors", function() N.Visuals.setDoors(v, "Open", "GullWing"); N.Visuals.setDoors(v, nil) end },
			{ "setWing / wingOn / poseWingAt", function() N.Visuals.setWing(v, true, true); N.Visuals.wingOn(v); N.Visuals.poseWingAt(v, 0.5, true); N.Visuals.poseWingAt(v, nil) end },
			{ "animate", function()
				N.Visuals.animate(v, 1 / 60, { speed = 40, steer = -0.5, thrust = 1, time = os.clock(), height = 2, brake = true, reverse = false, doors = "Open", wingDeploy = true, skipWheels = false })
				N.Visuals.animate(v, 1 / 60, { speed = -5, steer = 0.5, reverse = true, skipWheels = true })
			end },
			{ "animateJets", function() N.Visuals.animateJets(v, 1 / 60, {}) end },
			{ "setInteriorView", function() N.Visuals.setInteriorView(v, true); N.Visuals.setInteriorView(v, false) end },
			{ "yoke / setYokeShake / cameraInside", function() N.Visuals.yoke(v); N.Visuals.setYokeShake(v, 0.1); N.Visuals.setYokeShake(v, 0); N.Visuals.cameraInside(v) end },
			{ "nozzleOffsets / driftGalaxy", function() assert(#N.Visuals.nozzleOffsets(v) == #(N.BodyKits.Rows[id].jets or {})); N.Visuals.driftGalaxy(v) end },
			{ "ensureMesh / ensureCabin / ensureWheels / ready / prefetch", function()
				N.Visuals.ensureMesh(id); N.Visuals.ensureCabin(id); N.Visuals.ensureWheels(id); N.Visuals.ready(id); N.Visuals.prefetch(id)
			end },
		}
		local bad = {}
		for _, c in calls do
			local okC, e = pcall(c[2])
			if not okC then
				bad[#bad + 1] = c[1] .. ": " .. tostring(e)
			end
		end
		check(#bad == 0, id .. " (hover): every controller call runs" .. (if #bad > 0 then "\n       " .. table.concat(bad, "\n       ") else ""))
		v:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 7. Flat wheels on a hover car (user: "remember each car even floating ones need to have the same tieres")
	do
		-- a hover row to build on: one without the new fields if there is one
		local hoverBase = nil
		for _, id in hoverRows do
			if hoverBase == nil or table.find(kitRows, id) then
				hoverBase = id
			end
		end
		assert(hoverBase, "no hover row with a template in this place")
		local RIM_NAMES = { RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true }
		local NAMES = { Tyre = true, RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true }
		local R = 0.9
		local flatRow = table.clone(N.BodyKits.Rows[hoverBase])
		flatRow.wheels = {
			{ corner = "FL", at = Vector3.new(-2.5, 0.9, -4.6), radius = R, flat = true },
			{ corner = "FR", at = Vector3.new(2.5, 0.9, -4.6), radius = R, flat = true },
			{ corner = "RL", at = Vector3.new(-2.5, 0.95, 4.6), radius = R, flat = true, tilt = 15 },
			{ corner = "RR", at = Vector3.new(2.5, 0.95, 4.6), radius = R, flat = true, tilt = 15 },
		}
		flatRow.hoverSpin = 0.5
		N.BodyKits.Rows.__SysFlat = flatRow
		local stillRow = table.clone(flatRow)
		stillRow.hoverSpin = 0
		N.BodyKits.Rows.__SysFlatStill = stillRow
		note("flat-wheel test rows on " .. hoverBase .. "'s template: __SysFlat (four flat wheels, the rear two tilted 15, hoverSpin 0.5), __SysFlatStill (hoverSpin 0)")

		local vR = N.Visuals.createRoadster(N.cars, look(nil, "None"), Config)
		local vF = N.Visuals.createRoadster(N.cars, look("__SysFlat", "None"), Config)
		local function count(v)
			local c = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					c[d.Name] = (c[d.Name] or 0) + 1
				end
			end
			return c
		end
		local cR, cF = count(vR), count(vF)
		check(vF:GetAttribute("BodyMode") == "Kit" and vF:GetAttribute("WheelMode") == vR:GetAttribute("WheelMode"),
			string.format("__SysFlat built by KitCar, WheelMode %s (the Roadster's %s)", tostring(vF:GetAttribute("WheelMode")), tostring(vR:GetAttribute("WheelMode"))))
		local same, list = true, {}
		for n in NAMES do
			list[#list + 1] = string.format("%s %d/%d", n, cF[n] or 0, cR[n] or 0)
			if (cF[n] or 0) ~= (cR[n] or 0) or (cF[n] or 0) == 0 then
				same = false
			end
		end
		table.sort(list)
		check(same, "__SysFlat the Roadster wheel's parts and names, as many as on the Roadster's four wheels: " .. table.concat(list, ", "))
		check((cF.WheelKnuckle or 0) == 0 and (cF.HoverWheel or 0) == 4,
			string.format("__SysFlat no part named WheelKnuckle (%d: CarVisualController pairs only that name), 4 HoverWheel (%d)", cF.WheelKnuckle or 0, cF.HoverWheel or 0))
		check(N.BodyKits.get("__SysFlat").hover == true, "__SysFlat stays `hover` (TireFx: no tyre marks, smoke or tyre sounds; no rumble)")

		-- each wheel: its centre at `at`, 2 x radius across, the axle vertical within its tilt, the outer face (the rim pieces) down
		local function wheelsOf(v)
			local list = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "HoverWheel" then
					local tyre, rims = nil, {}
					for _, p in v:GetDescendants() do
						local w = p:IsA("BasePart") and p:FindFirstChildOfClass("Weld")
						if w and w.Part0 == d and p.Name == "Tyre" then
							tyre = p
						end
					end
					for _, p in v:GetDescendants() do
						local w = p:IsA("BasePart") and p:FindFirstChildOfClass("Weld")
						if w and tyre and w.Part0 == tyre and RIM_NAMES[p.Name] then
							rims[#rims + 1] = p
						end
					end
					list[#list + 1] = { mount = d, tyre = tyre, rims = rims }
				end
			end
			return list
		end
		local place = placer()
		for _, e in wheelsOf(vF) do
			local m = place(e.mount).Position
			local row = nil
			for _, w in flatRow.wheels do
				if (w.at - m).Magnitude < 1e-3 then
					row = w
				end
			end
			if not (row and e.tyre) then
				check(false, string.format("__SysFlat a HoverWheel at (%.3f, %.3f, %.3f) matches no row wheel or has no tyre", m.X, m.Y, m.Z))
				continue
			end
			local t = place(e.tyre)
			local tilt = math.deg(math.acos(math.clamp(math.abs(t.XVector:Dot(Vector3.yAxis)), 0, 1)))
			local below = #e.rims > 0
			for _, p in e.rims do
				if place(p).Position.Y > t.Position.Y - 0.05 then
					below = false
				end
			end
			check((t.Position - row.at).Magnitude < 1e-3 and math.abs(e.tyre.Size.Y - 2 * row.radius) < 1e-3
				and math.abs(tilt - (row.tilt or 0)) < 0.05 and below,
				string.format("__SysFlat %s: tyre centre off %.4f, %.3f across (want %.3f), axle %.2f deg from vertical (want %s), %d rim pieces all under the tyre's centre %s",
					row.corner, (t.Position - row.at).Magnitude, e.tyre.Size.Y, 2 * row.radius, tilt, tostring(row.tilt or 0), #e.rims, tostring(below)))
		end

		-- steering never moves a flat wheel; hoverSpin turns each tyre about its axle by hoverSpin x 2 pi x dt
		local function snap(v)
			local p, s = placer(), {}
			for _, e in wheelsOf(v) do
				s[#s + 1] = { mount = p(e.mount), tyre = p(e.tyre) }
			end
			return s
		end
		local s0 = snap(vF)
		N.Visuals.animate(vF, 0.1, { speed = 60, steer = 1, skipWheels = false })
		local s1 = snap(vF)
		local still, turned = true, true
		for i = 1, #s0 do
			if not s0[i].mount:FuzzyEq(s1[i].mount, 1e-5) then
				still = false
			end
			local axis, ang = (s0[i].tyre:Inverse() * s1[i].tyre):ToAxisAngle()
			if math.abs(ang - 0.5 * 2 * math.pi * 0.1) > 1e-3 or math.abs(math.abs(axis.X) - 1) > 1e-3 then
				turned = false
			end
		end
		check(#s0 == 4 and still, "__SysFlat steer 1 at 60 studs/s: no flat wheel's mount moved (not steered, not rolled, not paired)")
		check(#s0 == 4 and turned, "__SysFlat hoverSpin 0.5: each tyre turned 0.314 rad in 0.1 s about its own axle")
		local vS = N.Visuals.createRoadster(N.cars, look("__SysFlatStill", "None"), Config)
		local a0 = snap(vS)
		N.Visuals.animate(vS, 0.1, { speed = 60, steer = 1 })
		local a1 = snap(vS)
		local unmoved = #a0 == 4
		for i = 1, #a0 do
			if not a0[i].tyre:FuzzyEq(a1[i].tyre, 1e-6) then
				unmoved = false
			end
		end
		check(unmoved, "__SysFlatStill hoverSpin 0: the tyres never turn")
		vS:Destroy()

		-- (round 11b, 2026-11-23: the place's own rows now carry TILTED flat wheels (Orbit: tilt 37 on all four). The test rows above
		-- (tilt 0 / 15) never met that, and the real rows were only noted in section 2 and built in section 6. So each real row with flat
		-- wheels is built too, and its wheels get the same per-wheel check (centre at `at`, 2 x radius across, the axle's tilt = the row's,
		-- the rim pieces under the tyre's centre), plus the rim face's direction (tyre centre -> the rim pieces' centroid) against
		-- BodyKits.flatFrame's (side sin t, -cos t, 0), and the row's own hoverSpin (nil = BodyKits.HoverSpin) turning each tyre about its
		-- own tilted axle while steering moves no mount.)
		for _, id in hoverRows do
			local rrow = N.BodyKits.Rows[id]
			local nFlat = 0
			for _, w in rrow.wheels or {} do
				if w.flat then
					nFlat += 1
				end
			end
			if nFlat == 0 then
				continue
			end
			local vX = N.Visuals.createRoadster(N.cars, look(id, "None"), Config)
			local cX = count(vX)
			check((cX.WheelKnuckle or 0) == 0 and (cX.HoverWheel or 0) == nFlat,
				string.format("%s (real row) %d HoverWheel for %d flat wheels, %d WheelKnuckle", id, cX.HoverWheel or 0, nFlat, cX.WheelKnuckle or 0))
			local pl = placer()
			for _, e in wheelsOf(vX) do
				local m = pl(e.mount).Position
				local row = nil
				for _, w in rrow.wheels do
					if (w.at - m).Magnitude < 1e-3 then
						row = w
					end
				end
				if not (row and e.tyre) then
					check(false, string.format("%s a HoverWheel at (%.3f, %.3f, %.3f) matches no row wheel or has no tyre", id, m.X, m.Y, m.Z))
					continue
				end
				local t = pl(e.tyre)
				local tilt = math.deg(math.acos(math.clamp(math.abs(t.XVector:Dot(Vector3.yAxis)), 0, 1)))
				local below, c = #e.rims > 0, Vector3.zero
				for _, p in e.rims do
					local pp = pl(p).Position
					c += pp
					if pp.Y > t.Position.Y - 0.05 then
						below = false
					end
				end
				local tr = math.rad(row.tilt or 0)
				local want = Vector3.new(math.sign(row.at.X) * math.sin(tr), -math.cos(tr), 0)
				local off = 180
				if #e.rims > 0 then
					local nrm = (c / #e.rims - t.Position).Unit
					off = math.deg(math.acos(math.clamp(nrm:Dot(want), -1, 1)))
				end
				check((t.Position - row.at).Magnitude < 1e-3 and math.abs(e.tyre.Size.Y - 2 * row.radius) < 1e-3
					and math.abs(tilt - (row.tilt or 0)) < 0.05 and below and off < 0.5,
					string.format("%s %s (real row): tyre centre off %.4f, %.3f across (want %.3f), axle %.2f deg from vertical (want %s), rim face %.2f deg off (side sin t, -cos t, 0), %d rim pieces all under the tyre's centre %s",
						id, row.corner, (t.Position - row.at).Magnitude, e.tyre.Size.Y, 2 * row.radius, tilt, tostring(row.tilt or 0), off, #e.rims, tostring(below)))
			end
			local spin = if type(rrow.hoverSpin) == "number" then rrow.hoverSpin else N.BodyKits.HoverSpin
			local x0 = snap(vX)
			N.Visuals.animate(vX, 0.1, { speed = 60, steer = 1, skipWheels = false })
			local x1 = snap(vX)
			local stillX, turnedX = #x0 == nFlat, #x0 == nFlat
			for i = 1, #x0 do
				if not x0[i].mount:FuzzyEq(x1[i].mount, 1e-5) then
					stillX = false
				end
				local axis, ang = (x0[i].tyre:Inverse() * x1[i].tyre):ToAxisAngle()
				if math.abs(ang - spin * 2 * math.pi * 0.1) > 1e-3 or (spin ~= 0 and math.abs(math.abs(axis.X) - 1) > 1e-3) then
					turnedX = false
				end
			end
			check(stillX and turnedX, string.format("%s (real row) steer 1 at 60 studs/s: no mount moved %s; hoverSpin %s: each tyre turned %.3f rad in 0.1 s about its own tilted axle %s",
				id, tostring(stillX), tostring(spin), spin * 2 * math.pi * 0.1, tostring(turnedX)))
			vX:Destroy()
		end

		-- RIMS: the real CosmeticFxController paints the flat wheels' rim pieces exactly as the Roadster's, lit plates under the wheels
		local fxOk, Fx = pcall(function()
			local ctl = Instance.new("Folder")
			ctl.Name = "Controllers"
			ctl.Parent = work
			local m = Instance.new("ModuleScript")
			m.Name = "CosmeticFxController"
			m.Source = (string.gsub(get("src/Client/Controllers/CosmeticFxController.lua"), 'ReplicatedStorage:WaitForChild%("Shared"%)',
				'game:GetService("ServerStorage")._KitSys.new.Shared'))
			m.Parent = ctl
			return require(m)
		end)
		check(fxOk, "CosmeticFxController (src) loads beside the NEW Shared: " .. (if fxOk then "yes" else tostring(Fx)))
		if fxOk then
			local function rimLook(v)
				local rows = {}
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and RIM_NAMES[d.Name] then
						rows[#rows + 1] = d.Name .. " " .. d.Color:ToHex() .. " " .. d.Material.Name .. string.format(" %.3f", d.Reflectance)
					end
				end
				return rows
			end
			local function plates(v)
				local n, under = 0, true
				local p = placer()
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and d.Name == "RimGlowPlate" then
						n += 1
						local w = d:FindFirstChildOfClass("Weld")
						local tyre = w and w.Part0
						if v == vF and tyre and p(d).Position.Y > p(tyre).Position.Y - 0.05 then
							under = false
						end
					end
				end
				return n, under
			end
			for _, item in Config.Cosmetics.Rims do
				local okR, eR = pcall(Fx.applyTo, vR, Config.lookAttributes({ Rims = item.id }))
				local aF = Config.lookAttributes({ Rims = item.id })
				aF.Body = "__SysFlat"
				local okF, eF = pcall(Fx.applyTo, vF, aF)
				local lR, lF = rimLook(vR), rimLook(vF)
				local same = okR and okF and #lR == #lF and #lF > 0
				for i = 1, #lR do
					if lR[i] ~= lF[i] then
						same = false
					end
				end
				local nR, _ = plates(vR)
				local nF, under = plates(vF)
				check(same and nR == nF and under, string.format("RIMS %s on the flat wheels: %d rim pieces painted as the Roadster's %s, lit plates %d (Roadster %d), all under their wheels %s%s",
					item.id, #lF, tostring(same), nF, nR, tostring(under), if okR and okF then "" else " ERROR " .. tostring(eR) .. " / " .. tostring(eF)))
			end
		end
		vR:Destroy()
		vF:Destroy()
		-- a hover row without `wheels`: section 2 compares it BASE = NEW
		local plain = {}
		for _, id in hoverRows do
			if table.find(kitRows, id) then
				plain[#plain + 1] = id
			end
		end
		-- (round 6: a check while such a row exists; once every hover row carries flat wheels (the remodelled Orbit; the old hover Nightfall
		-- gone) there is nothing left for it to look at, and it says so instead of passing or failing on nothing)
		if #plain > 0 then
			check(true, "hover rows without the new fields or wheels, built BASE = NEW in section 2: " .. table.concat(plain, ", "))
		else
			note("hover rows without the new fields or wheels: NONE LEFT in these rows (every hover row has flat wheels): nothing to compare")
		end
	end
	end -- SCREEN 2026-11-24 (_G.S3_ONLY8)
	------------------------------------------------------------------------------------------------------------------------------
	-- 8. The centre screen (SCREEN 2026-11-24)
	screenSection(N, Config, check, note, placer, census, sameCensus)
	------------------------------------------------------------------------------------------------------------------------------
	-- 9. The Lambro Cyclone's glass-roof cabin (CABIN 2026-11-24)
	cycloneSection(N, B, Config, check, note, placer)
	------------------------------------------------------------------------------------------------------------------------------
	-- 10. The per-car seats (SEATS 2026-11-24)
	seatSection(N, B, Config, check, note)
	------------------------------------------------------------------------------------------------------------------------------
	-- 11. The Devlo X / Lambro Solo per-car seat cabins (CABIN2 2026-11-24)
	cabins2Section(N, B, Config, check, note, placer, census, sameCensus)
	------------------------------------------------------------------------------------------------------------------------------
	-- 12. The wing and plate mounts (MOUNTS 2026-11-24)
	mountsSection(N, B, Config, check, note, placer, census, sameCensus)
	------------------------------------------------------------------------------------------------------------------------------
	-- 13. The Lambro Solo's canopy frame hidden in first person (HIDEBARS 2026-11-24)
	hidebarsSection(N, Config, check, note, placer, census, sameCensus)
end)
work:Destroy()
if not ok then
	fails += 1
	out[#out + 1] = "ERROR " .. tostring(err)
end
return string.format("%d passed, %d failed\n", passes, fails) .. table.concat(out, "\n")
