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
