-- fixes/stage_halo_robbery/build/s4_diet.lua (contract S4b, 2026-11-25; the plan reports/S4_design.md 4.2, the user: "Yes, build
-- it"): THE PART DIET round the Double Helix's densest points. Kit buildings of Halo City's district (Map.MXBuildings.DistrictH,
-- laid by 72_district_H.lua with Kit.build at 1.6 x the kit's own part cap) are rebuilt IN PLACE AT THE KIT'S OWN CAP: the
-- same 78_citykit.lua, the same spec read off each building's own attributes (CityKit = the look, KitSeed, KitSize = w,
-- storeys, d, Scale), only no `maxParts` (Kit.cap). The kit's lean ladder then makes the side and back walls plainer (its
-- steps 1 .. 14: the upper back corners, back walls, sides; never the plan: tools offline, check/s4b_diet_check.luau, found
-- all twelve of ORDER keep their plan, roof, style and the very same solid cores). Fronts read as before.
--   * laid exactly where the old one stands: the new model pivoted to the old one's pivot (72_district_H.lua laid it by
--     km:PivotTo(CFrame.fromMatrix((x, pad, z), u, up, -front)), and Kit.build's pivot is that frame);
--   * every attribute the old one carries that the new does not set is copied (Z5, C2Rect, RideFaces, Street, Kind, Look,
--     Style, Scale, Door, Base, MX ...); the kit's own (CityKit, KitSeed, KitSize, KitPlan, KitRoof, KitStyle, DoorHeight)
--     must come out EQUAL or the building is refused; Parts is the new count; its CollectionService tags (RideWall ...) are
--     copied, and each solid core's tags onto the new core with the same box;
--   * THE SOLID CORES must be the same boxes (size and place within 0.002): the ride faces (RideFaces, measured off them)
--     and every collision stay as they are, so no ride-walls pass is needed; a building whose cores differ is refused;
--   * the old model goes to ServerStorage.MXRemoved.HaloRobbery.Diet (attribute HaloRobberyParent); "undo" puts it back.
-- Modes (region main: _G.MX_MAIN = true, _G.MX_REGION = "main"; loads the kit through common.lua as the MX builders do):
--   C.run("fixes/stage_halo_robbery/build/s4_diet.lua", "dry")               the design's six: what an apply would do
--   C.run("fixes/stage_halo_robbery/build/s4_diet.lua", "apply")             the design's six (those not done yet)
--   C.run("fixes/stage_halo_robbery/build/s4_diet.lua", "dry" | "apply", "more", n)   the next n of ORDER not done yet
--   C.run("fixes/stage_halo_robbery/build/s4_diet.lua", "check")             read only: every building of ORDER, its parts
--                                                                            before / after, the cores, the attributes
--   C.run("fixes/stage_halo_robbery/build/s4_diet.lua", "undo")              every dieted building back as it was
-- No Light, no part outside the buildings' own models. Waypoints before and after each apply / undo.
-- WHOSE: the six and the order are the S4 designer's (by parts freed where a grid point is over 12,400); the tool is the S4b
-- builder's.
local C, mode, opt, nMore = ...
assert(C and C.region == "main", "s4_diet.lua works on Halo City's district: _G.MX_REGION = \"main\" first (through map-expansion/common.lua)")
local MODES = { dry = true, apply = true, check = true, undo = true }
assert(MODES[mode], "mode: dry | apply | check | undo (dry / apply take \"more\", n)")
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local map = C.map

-- THE FIXED ORDER (reports/S4_design.md 4.2): the design's six, then the next ones by the parts they free
local ORDER = { "H17", "H11", "H54", "H58", "H16", "H65", "H66", "H05", "H62", "H15", "H69", "H73" }
local SIX = 6
local KIT_ATTRS = { "CityKit", "KitSeed", "KitSize", "KitPlan", "KitRoof", "KitStyle", "DoorHeight" }
local REC = "Diet" -- ServerStorage.MXRemoved.HaloRobbery.Diet

local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function folderOf(): Instance?
	local mx = map:FindFirstChild("MXBuildings")
	return mx and mx:FindFirstChild("DistrictH")
end
local function record(make: boolean): Instance?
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
	local f = hr and hr:FindFirstChild(REC)
	if not f and make then
		f = Instance.new("Folder")
		f.Name = REC
		f.Parent = hr
	end
	return f
end
local function partsIn(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then n += 1 end
	end
	return n
end
local function lightsIn(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("Light") then n += 1 end
	end
	return n
end
-- a model's solid cores (the kit's parts named Core), in world space, sorted by place
local function cores(m: Instance): { BasePart }
	local list = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Core" then table.insert(list, d) end
	end
	table.sort(list, function(a, b)
		local pa, pb = a.Position, b.Position
		if math.abs(pa.X - pb.X) > 1e-3 then return pa.X < pb.X end
		if math.abs(pa.Z - pb.Z) > 1e-3 then return pa.Z < pb.Z end
		return pa.Y < pb.Y
	end)
	return list
end
-- the worst difference between two lists of cores (studs: size or place; math.huge if the counts differ)
local function coreDiff(a: { BasePart }, b: { BasePart }): number
	if #a ~= #b or #a == 0 then return math.huge end
	local worst = 0
	for i = 1, #a do
		local x, y = a[i], b[i]
		worst = math.max(worst, (x.Size - y.Size).Magnitude, (x.Position - y.Position).Magnitude)
		local r = table.pack(x.CFrame:ToObjectSpace(y.CFrame):GetComponents())
		for k, want in { 1, 0, 0, 0, 1, 0, 0, 0, 1 } do
			worst = math.max(worst, math.abs(r[3 + k] - want))
		end
		if x.CanCollide ~= y.CanCollide or x.CanQuery ~= y.CanQuery then return math.huge end
	end
	return worst
end
local Kit = nil
local function kit(): any
	if Kit == nil then
		local ok, K = pcall(C.run, "78_citykit.lua", "lib")
		assert(ok and type(K) == "table" and K.Looks and K.Looks.halo, "78_citykit.lua (lib) with its look \"halo\" did not load: " .. tostring(K))
		if K.prepare then pcall(K.prepare) end
		Kit = K
	end
	return Kit
end
-- the spec of a standing kit building, from its own attributes (no maxParts: the kit's own cap)
local function specOf(m: Instance): any?
	local size = m:GetAttribute("KitSize")
	local seed = m:GetAttribute("KitSeed")
	local look = m:GetAttribute("CityKit")
	if typeof(size) ~= "Vector3" or type(seed) ~= "number" or type(look) ~= "string" then return nil end
	return { name = m.Name, look = look, w = size.X, storeys = math.floor(size.Y + 0.5), d = size.Z, seed = seed, scale = m:GetAttribute("Scale") or 1 }
end

-- which buildings this run takes: the six, or ("more", n) the next n of ORDER that are not dieted yet
local function dieted(id: string): boolean
	local rec = record(false)
	return rec ~= nil and rec:FindFirstChild(id) ~= nil
end
local function chosen(): { string }
	local list = {}
	if opt == "more" then
		local want = tonumber(nMore) or 1
		for i = SIX + 1, #ORDER do
			if #list >= want then break end
			if not dieted(ORDER[i]) then table.insert(list, ORDER[i]) end
		end
	else
		for i = 1, SIX do
			if not dieted(ORDER[i]) then table.insert(list, ORDER[i]) end
		end
	end
	return list
end

-- one building rebuilt at the kit's own cap, NOT parented (its checks first); returns the model or nil and why
local function rebuild(old: Model): (Model?, string)
	local spec = specOf(old)
	if not spec then return nil, "no KitSize / KitSeed / CityKit attribute: not a kit building" end
	local K = kit()
	local ok, km, info = pcall(K.build, spec)
	if not ok or typeof(km) ~= "Instance" then return nil, "Kit.build failed: " .. tostring(km) end
	km:PivotTo(old:GetPivot())
	for _, a in KIT_ATTRS do
		if km:GetAttribute(a) ~= old:GetAttribute(a) then
			local why = string.format("its %s would change (%s -> %s)", a, tostring(old:GetAttribute(a)), tostring(km:GetAttribute(a)))
			km:Destroy()
			return nil, why
		end
	end
	local diff = coreDiff(cores(old), cores(km))
	if diff > 0.002 then
		local why = string.format("its solid cores would change (%d -> %d, worst %s)", #cores(old), #cores(km), if diff == math.huge then "count or collision" else string.format("%.4f", diff))
		km:Destroy()
		return nil, why
	end
	if lightsIn(km) > 0 then
		km:Destroy()
		return nil, "the rebuilt one has a light"
	end
	-- every attribute other builders read: copied where the kit does not set it (Parts is the new count)
	for k, v in old:GetAttributes() do
		if km:GetAttribute(k) == nil then km:SetAttribute(k, v) end
	end
	km:SetAttribute("S4Diet", true)
	km:SetAttribute("S4DietWas", old:GetAttribute("Parts") or partsIn(old))
	for _, t in CS:GetTags(old) do CS:AddTag(km, t) end
	km.ModelStreamingMode = old.ModelStreamingMode
	km.LevelOfDetail = old.LevelOfDetail
	-- the cores' own tags, core to core (the same boxes, the same order)
	local oc, nc = cores(old), cores(km)
	for i, c in oc do
		for _, t in CS:GetTags(c) do CS:AddTag(nc[i], t) end
	end
	km.Name = old.Name
	return km, string.format("%d -> %d parts (plan %s, roof %s, style %s; %d cores the same, worst %.4f)", old:GetAttribute("Parts") or partsIn(old), partsIn(km),
		tostring(km:GetAttribute("KitPlan")), tostring(km:GetAttribute("KitRoof")), tostring(km:GetAttribute("KitStyle")), #nc, diff)
end
-- tags on an old building's parts other than its cores (a rebuild does not carry them: listed, so a pass that set them
-- can be run again)
local function otherTags(old: Instance): { string }
	local list = {}
	for _, d in old:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Core" then
			for _, t in CS:GetTags(d) do table.insert(list, d.Name .. ":" .. t) end
		end
	end
	return list
end

local F = folderOf()
assert(F, "Map.MXBuildings.DistrictH is not in the place")

if mode == "dry" or mode == "apply" then
	local list = chosen()
	if #list == 0 then
		return "s4_diet " .. mode .. ": nothing left to take in " .. (if opt == "more" then "the order's next ones" else "the six") .. " (each is in ServerStorage.MXRemoved.HaloRobbery.Diet already)"
	end
	local made, freed, refused = {}, 0, 0
	for _, id in list do
		local old = F:FindFirstChild(id)
		if not old or not old:IsA("Model") then
			say("%s: not in Map.MXBuildings.DistrictH: left out", id)
			refused += 1
			continue
		end
		local km, line = rebuild(old)
		if not km then
			say("%s: REFUSED (left as it is): %s", id, line)
			refused += 1
			continue
		end
		local was, now = old:GetAttribute("Parts") or partsIn(old), partsIn(km)
		freed += was - now
		local other = otherTags(old)
		say("%s (%s): %s%s", id, tostring(old:GetAttribute("Street")), line, if #other > 0 then "; tags on its other parts NOT carried: " .. table.concat(other, ", ") else "")
		if mode == "dry" then
			km:Destroy()
		else
			table.insert(made, { old = old, new = km })
		end
	end
	if mode == "apply" and #made > 0 then
		C.waypoint("Before the S4b part diet (" .. #made .. " kit buildings)")
		local rec = record(true) :: Instance
		for _, e in made do
			local parent = e.old.Parent :: Instance
			e.old:SetAttribute("HaloRobberyParent", parent:GetFullName())
			e.old.Parent = rec
			e.new.Parent = parent
		end
		C.waypoint("The S4b part diet (" .. #made .. " kit buildings)")
	end
	table.insert(out, 1, string.format("s4_diet %s%s: %d building(s) %s, %d refused; %d parts %s", mode, if opt == "more" then " more " .. tostring(nMore or 1) else " (the six)",
		if mode == "apply" then #made else #list - refused, if mode == "apply" then "rebuilt at the kit's own cap" else "would be rebuilt", refused, freed, if mode == "apply" then "freed" else "would be freed"))
	return table.concat(out, "\n")
end

if mode == "undo" then
	local rec = record(false)
	local kept = if rec then rec:GetChildren() else {}
	if #kept == 0 then
		return "s4_diet undo: nothing kept in ServerStorage.MXRemoved.HaloRobbery.Diet: nothing changed"
	end
	C.waypoint("Before undoing the S4b part diet")
	local back = 0
	for _, old in kept do
		local at: Instance? = game
		for _, seg in string.split(tostring(old:GetAttribute("HaloRobberyParent")), ".") do
			at = at and at:FindFirstChild(seg)
		end
		if not at then
			say("%s: where it stood (%s) is gone: left in the record", old.Name, tostring(old:GetAttribute("HaloRobberyParent")))
			continue
		end
		local now = (at :: Instance):FindFirstChild(old.Name)
		if now and now:GetAttribute("S4Diet") == true then
			now:Destroy()
		elseif now then
			say("%s: the one standing there now is not this diet's (no S4Diet): left, the old one stays in the record", old.Name)
			continue
		end
		old:SetAttribute("HaloRobberyParent", nil)
		old.Parent = at
		back += 1
		say("%s: back (%d parts)", old.Name, partsIn(old))
	end
	C.waypoint("Undid the S4b part diet")
	table.insert(out, 1, string.format("s4_diet undo: %d building(s) back as they were", back))
	return table.concat(out, "\n")
end

-- "check": read only
local rec = record(false)
local before, after, done, bad = 0, 0, 0, 0
for i, id in ORDER do
	local now = F:FindFirstChild(id)
	local old = rec and rec:FindFirstChild(id)
	if not now then
		say("%2d %s: NOT in Map.MXBuildings.DistrictH", i, id)
		bad += 1
		continue
	end
	local pNow = partsIn(now)
	if old then
		done += 1
		local pOld = partsIn(old)
		before += pOld
		after += pNow
		local diff = coreDiff(cores(old), cores(now))
		local sameAttrs = true
		for k, v in old:GetAttributes() do
			if k ~= "Parts" and k ~= "HaloRobberyParent" and now:GetAttribute(k) ~= v then sameAttrs = false end
		end
		local tagsOk = #CS:GetTags(old) == #CS:GetTags(now)
		local ok = diff <= 0.002 and sameAttrs and tagsOk and now:GetAttribute("Parts") == pNow and lightsIn(now) == 0
		if not ok then bad += 1 end
		say("%2d %s DIETED: %d -> %d parts; cores %d, worst %s; attributes %s; tags %s; Parts attribute %s%s", i, id, pOld, pNow, #cores(now),
			if diff == math.huge then "DIFFER" else string.format("%.4f", diff), if sameAttrs then "kept" else "DIFFER", if tagsOk then "kept" else "DIFFER",
			tostring(now:GetAttribute("Parts")), if ok then "" else "   <-- PROBLEM")
	else
		local spec = specOf(now)
		local est = if spec then kit().estimate(spec) else nil
		say("%2d %s as built: %d parts (at the kit's own cap it would be %s)", i, id, pNow, tostring(est))
	end
end
table.insert(out, 1, string.format("s4_diet check: %d of %d dieted, their parts %d -> %d (%d freed); %d problem(s)", done, #ORDER, before, after, before - after, bad))
return table.concat(out, "\n")
