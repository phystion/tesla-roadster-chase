-- systems3 (SCREEN 2026-11-24): reads the cars stood in the LOCAL COPY cars2's Workspace.CarPreview after restand_rows.lua. Read-only.
--   1. every stood kit car whose row has `screen`: exactly one CenterScreen (+ bezel, + stalk as the row says) at BodyKits.screenFrame in
--      the car's own frame, its static picture on; a row without `screen`: none;
--   2. the real seated dummy (a default R15 posed by DriverPose in the driver's seat, in each row's <Car>_New): the nearest any of its
--      parts' boxes comes to the screen, bezel and stalk (sample points on them);
--   3. save-safety: MeshParts without an asset id under Workspace.CarPreview, ReplicatedStorage.RoadsterAssets and
--      ServerStorage.CarTemplateBackups (must be 0), scripts under CarPreview (0), sandbox folders left in ServerStorage (named).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local out, fails, passes = {}, 0, 0
local function check(ok, msg)
	if ok then passes += 1 else fails += 1 end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local function boxDist(part, p) -- a point's distance to a part's box (0 inside)
	local q = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	local d = Vector3.new(math.max(math.abs(q.X) - h.X, 0), math.max(math.abs(q.Y) - h.Y, 0), math.max(math.abs(q.Z) - h.Z, 0))
	return d.Magnitude
end
local cars = {}
local S = _G.R2_STAND
if S and S.cars then
	for _, c in S.cars do
		for label, b in c.built do
			if b.body == c.id and b.model.Parent then
				cars[#cars + 1] = { label = label, model = b.model, cf = b.cf, row = c.BodyKits.Rows[c.id], BK = c.BodyKits, dummy = b.model:FindFirstChild("SeatedDummy") }
			end
		end
	end
end
local X = _G.S3_STAND
if X and X.cars then
	for _, c in X.cars do
		if c.model.Parent then
			-- cyclone1 (CABIN 2026-11-24): a Screens car's own seated dummies too (driver, passenger)
			cars[#cars + 1] = { label = c.model.Name, model = c.model, cf = c.cf, row = c.BodyKits.Rows[c.id], BK = c.BodyKits, dummy = c.model:FindFirstChild("SeatedDummy") }
			local pd = c.model:FindFirstChild("SeatedDummyPassenger")
			if pd then
				cars[#cars + 1] = { label = c.model.Name .. " (passenger)", model = c.model, cf = c.cf, row = c.BodyKits.Rows[c.id], BK = c.BodyKits, dummy = pd }
			end
		end
	end
end
table.sort(cars, function(a, b) return a.label < b.label end)
for _, c in cars do
	local n = { CenterScreen = {}, ScreenBezel = {}, ScreenStalk = {} }
	for _, d in c.model:GetDescendants() do
		if n[d.Name] and d:IsA("BasePart") then table.insert(n[d.Name], d) end
	end
	local want = c.BK.screenFrame(c.row)
	if not want then
		check(#n.CenterScreen == 0 and #n.ScreenBezel == 0 and #n.ScreenStalk == 0, c.label .. " (row without `screen`): no screen part")
		continue
	end
	local s = n.CenterScreen[1]
	local gui = s and s:FindFirstChild("Display")
	local okS = #n.CenterScreen == 1 and #n.ScreenBezel == 1 and #n.ScreenStalk == (if want.stalk then 1 else 0)
		and c.cf:ToObjectSpace(s.CFrame):FuzzyEq(want.cf, 1e-3) and gui ~= nil and gui.Enabled and s.Anchored
	check(okS, string.format("%s: one CenterScreen at the row's frame (%.3f, %.3f, %.3f), bezel %d, stalk %d, static picture on", c.label,
		if s then c.cf:ToObjectSpace(s.CFrame).X else 0, if s then c.cf:ToObjectSpace(s.CFrame).Y else 0, if s then c.cf:ToObjectSpace(s.CFrame).Z else 0, #n.ScreenBezel, #n.ScreenStalk))
	if c.dummy and okS then
		local pts = {}
		for _, list in n do
			for _, p in list do
				local h = p.Size / 2
				for i = -4, 4 do
					for j = -2, 2 do
						for k = -1, 1, 2 do
							pts[#pts + 1] = p.CFrame * Vector3.new(i / 4 * h.X, j / 2 * h.Y, k * h.Z)
						end
					end
				end
			end
		end
		local least, who = math.huge, ""
		for _, d in c.dummy:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				for _, p in pts do
					local dist = boxDist(d, p)
					if dist < least then least, who = dist, d.Name end
				end
			end
		end
		check(least > 0.02, string.format("%s: the seated dummy (default R15, DriverPose's driver) comes no nearer the screen, bezel and stalk than %.3f (%s)", c.label, least, who))
	end
end
-- save-safety
local noId, list = 0, {}
for _, root in { workspace:FindFirstChild("CarPreview"), RS:FindFirstChild("RoadsterAssets"), SS:FindFirstChild("CarTemplateBackups") } do
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			list.n = (list.n or 0) + 1
			if d.MeshId == "" then noId += 1 end
		end
	end
end
check(noId == 0, string.format("save-safe: %d MeshParts under CarPreview / RoadsterAssets / CarTemplateBackups, %d without an asset id", list.n or 0, noId))
local scripts = 0
for _, d in workspace.CarPreview:GetDescendants() do
	if d:IsA("LuaSourceContainer") then scripts += 1 end
end
check(scripts == 0, "save-safe: scripts under Workspace.CarPreview: " .. scripts)
local boxes = {}
for _, f in SS:GetChildren() do
	if string.sub(f.Name, 1, 1) == "_" and f.Name ~= "_OldGame" then boxes[#boxes + 1] = f.Name end
end
check(#boxes == 0, "save-safe: sandbox folders in ServerStorage: " .. (if #boxes == 0 then "none" else table.concat(boxes, ", ")))
return string.format("%d passed, %d failed\n", passes, fails) .. table.concat(out, "\n")
