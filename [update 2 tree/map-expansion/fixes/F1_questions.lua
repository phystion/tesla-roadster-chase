-- fixes/F1_questions.lua (contract F1, 2026-11-23): read-only questions about the main place. NOT NEEDED to apply the fix
-- (74_stunt_register.lua "dry" proves its own facts and refuses what it can't prove); their answers sharpen reports/F1.md.
-- In Studio (edit mode, main place):
--   local Q = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/F1_questions.lua", true))()
--   return Q.all()
local Q = {}
local CS = game:GetService("CollectionService")
local map = workspace:WaitForChild("Map")

-- Q1: each bay loop copy: its turn from Map.StuntPark.Loop (pivots), a segment's GuideAxis against the turned one, which
-- end the highway's traffic meets (the original enters heading +Z), and where the two lanes and the boost pad lie
-- across the bay's middle line
function Q.q1_bay_loops(): string
	local out = {}
	local src = map.StuntPark:FindFirstChild("Loop")
	for _, top in map.MXLand:GetChildren() do
		if string.find(top.Name, "^StuntBays") then
			for _, bay in top:GetChildren() do
				local m = bay:FindFirstChild("Loop")
				if m and src then
					local T = m:GetPivot() * src:GetPivot():Inverse()
					local l = T.LookVector
					local apron
					for _, d in bay:GetChildren() do
						if d:IsA("BasePart") and d.Name == "Apron" and (not apron or d.Size.Z > apron.Size.Z) then apron = d end
					end
					local seg
					for _, d in m:GetChildren() do
						if d.Name == "LoopSegment" then seg = d break end
					end
					local a = seg and seg:GetAttribute("GuideAxis")
					table.insert(out, ("%s: yaw %.1f deg; src pivot %s; copy pivot %s"):format(bay:GetFullName(), math.deg(math.atan2(-l.X, -l.Z)),
						tostring(src:GetPivot()), tostring(m:GetPivot())))
					if seg and typeof(a) == "Vector3" then
						table.insert(out, ("  a segment's GuideAxis %s: . its up %.3f, . its look %.3f"):format(tostring(a), a:Dot(seg.CFrame.UpVector), a:Dot(seg.CFrame.LookVector)))
					end
					if apron then
						local td, rt = apron.CFrame.LookVector, apron.CFrame.RightVector
						table.insert(out, ("  entry heading . travel %.2f; entry lane %.1f, exit lane %.1f right of the middle line"):format(
							T:VectorToWorldSpace(Vector3.zAxis):Dot(td), ((T * Vector3.new(1080, 0.4, 175)) - apron.Position):Dot(rt),
							((T * Vector3.new(1160, 0.4, 330)) - apron.Position):Dot(rt)))
						for _, d in bay:GetChildren() do
							if d:IsA("BasePart") and d.Name == "BoostPad" then
								table.insert(out, ("  boost pad %.1f right of the middle line"):format((d.Position - apron.Position):Dot(rt)))
							end
						end
					end
				end
			end
		end
	end
	return table.concat(out, "\n")
end

-- Q2: Ramp-tagged parts by top folder under Map (where the JUMP shape can start), and StuntGate parts by top folder
function Q.q2_ramps_and_gates(): string
	local function byTop(tag: string): string
		local n = {}
		for _, p in CS:GetTagged(tag) do
			if p:IsDescendantOf(map) then
				local a = p
				while a.Parent ~= map do a = a.Parent end
				n[a.Name] = (n[a.Name] or 0) + 1
			end
		end
		local list = {}
		for k, v in n do table.insert(list, k .. " " .. v) end
		table.sort(list)
		return table.concat(list, ", ")
	end
	return "Ramp: " .. byTop("Ramp") .. "\nStuntGate: " .. byTop("StuntGate")
end

-- Q3: RideWall-tagged Models (the ROOF GAP shape's buildings) by top folder under Map, and how many building models in
-- the new cities' folders carry no RideWall tag
function Q.q3_buildings(): string
	local n, untagged = {}, {}
	for _, top in map:GetChildren() do
		for _, d in top:GetDescendants() do
			if d:IsA("Model") and CS:HasTag(d, "RideWall") then
				n[top.Name] = (n[top.Name] or 0) + 1
			end
		end
	end
	for _, name in { "MXBuildings", "City2Buildings" } do
		local f = map:FindFirstChild(name)
		for _, sub in (if f then f:GetChildren() else {}) do
			for _, m in sub:GetChildren() do
				if m:IsA("Model") and not CS:HasTag(m, "RideWall") then
					untagged[name .. "." .. sub.Name] = (untagged[name .. "." .. sub.Name] or 0) + 1
				end
			end
		end
	end
	local a, b = {}, {}
	for k, v in n do table.insert(a, k .. " " .. v) end
	for k, v in untagged do table.insert(b, k .. " " .. v) end
	table.sort(a)
	table.sort(b)
	return "RideWall models: " .. table.concat(a, ", ") .. "\nModels without RideWall (new cities): " .. table.concat(b, ", ")
end

-- Q4: every loop model under Map (LoopSegment parents) and whether its GuideAxis values fit their own segments
function Q.q4_loops(): string
	local models = {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "LoopSegment" then
			models[d.Parent] = models[d.Parent] or { n = 0, up = 0, look = 1 }
			local r = models[d.Parent]
			r.n += 1
			local a = d:GetAttribute("GuideAxis")
			if typeof(a) == "Vector3" then
				r.up = math.max(r.up, math.abs(a.Unit:Dot(d.CFrame.UpVector)))
				r.look = math.min(r.look, a.Unit:Dot(d.CFrame.LookVector))
			end
		end
	end
	local out = {}
	for m, r in models do
		table.insert(out, ("%s: %d segments, |axis.up| <= %.2f, axis.look >= %.2f"):format(m:GetFullName(), r.n, r.up, r.look))
	end
	table.sort(out)
	return table.concat(out, "\n")
end

function Q.all(): string
	local out = {}
	for _, k in { "q1_bay_loops", "q2_ramps_and_gates", "q3_buildings", "q4_loops" } do
		local ok, r = pcall(Q[k])
		table.insert(out, "== " .. k .. "\n" .. tostring(r))
	end
	return table.concat(out, "\n")
end

return Q
