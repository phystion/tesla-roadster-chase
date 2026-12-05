-- The chief's scene, every part of him, by forward kinematics (tools/rig_check.lua's solve; the REAL CineCast.chief and CineRig; CineClips and
-- CineShots from disk): how far each part moves from one frame to the next inside each shot (60 a second), and across each cut (the last frame of one
-- shot against the first of the next, both posed at the same root), plus his face values across the cuts. A part that jumps between two frames, or a
-- face that changes at a cut between two near angles, reads as a flicker. Edit mode; nothing in the place.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/chief_jumps.lua", true))()()
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local check = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/rig_check.lua", true))()
local AA = RS.Shared.AdminAbuse
local Cast = require(AA.CineCast)

return function(opts)
	opts = opts or {}
	local Clips = check.load(false)
	local holder = Instance.new("Folder")
	holder.Name = "ChiefJumps"
	holder.Parent = CoreGui
	local rig = Cast.chief(holder)
	if not rig then
		holder:Destroy()
		return "no chief"
	end
	local root = CFrame.new(0, rig.standY or 3, 0)
	local function partsAt(clipName, t)
		rig:play(Clips[clipName], t)
		local cfs = check.solve(rig, root)
		local pos = {}
		for p, cf in cfs do
			pos[p.Name .. (if p:IsA("Accessory") then "" else "")] = cf.Position
		end
		local face = {}
		for k, v in rig.faceNow or {} do
			face[k] = v
		end
		return pos, face
	end
	local scene = opts.shots or { { "leg", "chiefWalkSlow", 3.2 }, { "rant", "chiefShout", 2.26 }, { "phone", "chiefPhone", 2.2 }, { "call", "chiefOnPhone", 2.08 }, { "point", "chiefPoint", 3.6 } }
	local out = { inside = {}, cuts = {} }
	for _, s in scene do
		local clip = Clips[s[2]]
		if not clip then
			table.insert(out.inside, s[1] .. ": no clip " .. s[2])
			continue
		end
		local worst, worstAt, worstPart = 0, 0, ""
		local prev = nil
		for i = 0, math.floor(s[3] * 60) do
			local t = i / 60
			local pos = partsAt(s[2], t)
			if prev then
				for name, p in pos do
					local q = prev[name]
					if q then
						local d = (p - q).Magnitude
						if d > worst then
							worst, worstAt, worstPart = d, t, name
						end
					end
				end
			end
			prev = pos
		end
		table.insert(out.inside, string.format("%s (%s): biggest move in one frame %.3f studs, %s at %.2f s", s[1], s[2], worst, worstPart, worstAt))
	end
	for i = 1, #scene - 1 do
		local a, b = scene[i], scene[i + 1]
		if Clips[a[2]] and Clips[b[2]] then
			local pa, fa = partsAt(a[2], a[3])
			local pb, fb = partsAt(b[2], 0)
			local worst, worstPart = 0, ""
			for name, p in pa do
				local q = pb[name]
				if q then
					local d = (p - q).Magnitude
					if d > worst then
						worst, worstPart = d, name
					end
				end
			end
			local faceDiff, faceName = 0, ""
			local names = {}
			for k in fa do
				names[k] = true
			end
			for k in fb do
				names[k] = true
			end
			for k in names do
				local d = math.abs((fa[k] or 0) - (fb[k] or 0))
				if d > faceDiff then
					faceDiff, faceName = d, k
				end
			end
			table.insert(out.cuts, string.format("%s -> %s: biggest part jump %.3f studs (%s); biggest face change %.2f (%s)", a[1], b[1], worst, worstPart, faceDiff, faceName))
		end
	end
	holder:Destroy()
	return out
end
