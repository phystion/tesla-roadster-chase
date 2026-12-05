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
	local CHANGED = { eye = true, eyePassenger = true, yoke = true, screen = true }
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
