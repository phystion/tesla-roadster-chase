-- TALK check (edit mode): runs the REAL NpcController source (Studio's copy) with a fake LocalPlayer, its people built
-- into a folder in CoreGui (nothing in the place, nothing in the undo list), and drives its LOD pass, per-frame update,
-- talk / mouth / emote API. Catches runtime errors a compile check can't. (An Animator can't load animations outside the
-- Workspace, so tracks are nil here: the animation calls are exercised up to that point.)
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_npc_harness.lua", true))()()
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local SES = game:GetService("ScriptEditorService")
	local HS = game:GetService("HttpService")
	local RealPlayers = game:GetService("Players")
	local CoreGui = game:GetService("CoreGui")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"
	local real = game.StarterPlayer.StarterPlayerScripts.Controllers.NpcController
	local src = if opts.disk
		then (string.gsub(HS:GetAsync(BASE .. "StarterPlayer/StarterPlayerScripts/Controllers/NpcController.luau", true), "\r", ""))
		else SES:GetEditorSource(real)
	local a, b = string.find(src, "\nreturn NpcController%s*$")
	assert(a, "no final return")
	src = string.sub(src, 1, a) .. [[
return NpcController, {
	tick = tick, frameUpdate = frameUpdate, people = function() return people end,
	setup = function(c, g, pl, f) Cast, Config, Places, N = c, g, pl, c.Npc; folder = f end,
	promptAllowed = promptAllowed, wantMark = wantMark,
	refreshOffers = refreshOffers, offers = function() return offerSet end, headIcon = HEAD_ICON, promptIcon = PROMPT_ICON,
	setMission = function(m) MissionCtl = m end, setPanel = function(m) TalkPanel = m end,
}
]]
	local fn, err = loadstring(src, "=NpcController(harness)")
	assert(fn, err)
	-- the fake player
	local attrs = { ClientMode = "OnFoot" }
	local fakeChar = Instance.new("Model")
	fakeChar.Name = "FakeCharacter"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.Parent = fakeChar
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Anchored = true
	head.Parent = fakeChar
	local hum = Instance.new("Humanoid")
	hum.Parent = fakeChar
	local folder = Instance.new("Folder")
	folder.Name = "TALK_harness"
	folder.Parent = CoreGui
	fakeChar.Parent = folder
	local fakePlayer = {
		Name = "Harness",
		Character = fakeChar,
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
	}
	local fakePlayers = setmetatable({ LocalPlayer = fakePlayer }, {
		__index = function(_, k)
			local v = (RealPlayers :: any)[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(RealPlayers, ...)
				end
			end
			return v
		end,
	})
	local fakeGame = setmetatable({}, {
		__index = function(_, k)
			if k == "GetService" then
				return function(_, name)
					if name == "Players" then
						return fakePlayers
					end
					return game:GetService(name)
				end
			end
			local v = (game :: any)[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(game, ...)
				end
			end
			return v
		end,
	})
	local env = setmetatable({ game = fakeGame, script = real }, { __index = getfenv(0) })
	setfenv(fn, env)
	local NC, I = fn()
	-- data (clones: never a stale require; or the disk files)
	local Cast, Config, Places
	if opts.disk then
		local function mod(file)
			local f = assert(loadstring((string.gsub(HS:GetAsync(BASE .. "ReplicatedStorage/Shared/Missions/" .. file .. ".luau", true), "\r", "")), "=" .. file))
			return f()
		end
		Cast, Config, Places = mod("Cast"), mod("Config"), mod("Places")
	else
		local m = game.ReplicatedStorage.Shared.Missions:Clone()
		m.Parent = CoreGui -- (not the place: nothing in the undo list)
		Cast, Config, Places = require(m.Cast), require(m.Config), require(m.Places)
		m:Destroy()
	end
	I.setup(Cast, Config, Places, folder)
	-- a fresh TalkPanel (edit mode's require cache keeps the copy from before a push), its siblings Studio's own
	local realTP = game.StarterPlayer.StarterPlayerScripts.UI.TalkPanel
	local tpSrc = if opts.disk
		then (string.gsub(HS:GetAsync(BASE .. "StarterPlayer/StarterPlayerScripts/UI/TalkPanel.luau", true), "\r", ""))
		else SES:GetEditorSource(realTP)
	local tpFn = assert(loadstring(tpSrc, "=TalkPanel(harness)"))
	setfenv(tpFn, setmetatable({ script = realTP }, { __index = getfenv(0) }))
	local TP = tpFn()
	I.setPanel(TP)
	-- a stand-in MissionController (nothing done): the real one isn't required in edit mode
	local stubMission = { state = function() return { done = {} } end }
	I.setMission(stubMission)
	local out = {}
	local errors = 0
	local function try(label, f, ...)
		local ok, e = pcall(f, ...)
		if not ok then
			errors += 1
			table.insert(out, "ERROR " .. label .. ": " .. tostring(e))
		end
		return ok
	end
	-- park the camera's position near a spot: the LOD pass builds from the camera
	local npcId = opts.npc or "rosa"
	local spot = Places.Spots[Config.People[npcId].spot].cf
	local cam = workspace.CurrentCamera
	local savedCam = cam.CFrame
	-- (the LOD pass reads the camera: point it from 30 studs off; restored at once below)
	cam.CFrame = CFrame.lookAt(spot.Position + spot.LookVector * 30 + Vector3.new(0, 8, 0), spot.Position)
	try("tick 1", I.tick)
	cam.CFrame = savedCam
	-- wait for the builds the pass started
	local t0 = os.clock()
	local p = I.people()[npcId]
	while p and p.state ~= "built" and os.clock() - t0 < 15 do
		task.wait(0.1)
	end
	local built = 0
	for _, q in I.people() do
		if q.state == "built" then
			built += 1
		end
	end
	table.insert(out, string.format("built %d (wanted %s: %s after %.1f s)", built, npcId, p and p.state or "?", os.clock() - t0))
	-- the player walks up: head 5 studs in front of them
	hrp.CFrame = CFrame.new(spot.Position + spot.LookVector * 5 + Vector3.new(0, 3, 0))
	head.CFrame = CFrame.new(spot.Position + spot.LookVector * 5 + Vector3.new(0, 4.6, 0))
	cam.CFrame = CFrame.lookAt(spot.Position + spot.LookVector * 12 + Vector3.new(0, 6, 0), spot.Position + Vector3.new(0, 4, 0))
	try("tick 2", I.tick)
	cam.CFrame = savedCam
	for _ = 1, 30 do
		try("frameUpdate", I.frameUpdate, 1 / 60)
	end
	table.insert(out, string.format("look: yaw %.2f pitch %.2f (want toward the player in front: yaw ~0)", p and p.lookYaw or -1, p and p.lookPitch or -1))
	-- a talk: body turns, mouth, emote, face
	local headPos = head.Position
	try("setTalking on", NC.setTalking, npcId, true, headPos)
	for i = 1, 20 do
		try("mouth", NC.mouth, npcId, if i % 2 == 0 then 0.7 else 0.3)
		try("frameUpdate talk", I.frameUpdate, 1 / 60)
	end
	try("emote nod", NC.emote, npcId, "nod")
	try("emote unknown", NC.emote, npcId, "nope")
	for _ = 1, 10 do
		try("frameUpdate emote", I.frameUpdate, 1 / 60)
	end
	local fp = NC.facePos(npcId)
	table.insert(out, string.format("facePos %s (spot + %.2f up); jaw %.2f; faceSet %d values", tostring(fp), fp and (fp.Y - spot.Position.Y) or -1, p and p.jaw or -1, (function()
		local n = 0
		for _ in (p and p.faceSet or {}) do
			n += 1
		end
		return n
	end)()))
	-- the head's aim at your head in a talk (after 1.5 s of frames: the body turn and the look ease in): you on foot in
	-- front, on foot 50 degrees round, in a car beside them (head 3.2 over the ground) 9 studs away at 80 degrees round,
	-- and close below (a car 6 studs away). Errors in degrees between the head's look and the line to your head; the
	-- eyes' remaining yaw / pitch
	local function around(deg: number, dist: number, up: number): Vector3
		local look = spot.LookVector * Vector3.new(1, 0, 1)
		local dir = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(deg)):VectorToWorldSpace(look.Unit)
		return spot.Position + dir * dist + Vector3.new(0, up, 0)
	end
	local aims = {}
	local worst = 0
	-- (an emote never ends here: an Animator outside the Workspace never gets its clip's length; end it, so the talk's
	-- own weight applies, as between emotes in the game)
	local q0 = I.people()[npcId]
	if q0 and q0.emote then
		q0.emote = nil
	end
	for _, c in { { "on foot, in front, 5", 0, 5, 4.6 }, { "on foot, 50 deg round, 6", 50, 6, 4.6 }, { "in a car, 80 deg round, 9", 80, 9, 3.2 }, { "in a car, close, 6", -30, 6, 3.2 } } do
		local target = around(c[2], c[3], c[4])
		head.CFrame = CFrame.new(target)
		try("setTalking aim", NC.setTalking, npcId, true, target)
		for _ = 1, 90 do
			try("setLook", NC.setLook, npcId, target)
			try("frameUpdate aim", I.frameUpdate, 1 / 60)
		end
		local okA, err, ey, ep = pcall(NC.headAim, npcId, target)
		if okA and err then
			worst = math.max(worst, err)
			local q = I.people()[npcId]
			table.insert(aims, string.format("%s: head %.1f deg off, eyes yaw %.1f pitch %.1f [body yaw %.1f want %.1f, look %.1f/%.1f w %.2f waist %.1f]", c[1], err, ey, ep,
				math.deg(q.yaw), math.deg(q.talkYaw or q.baseYaw), math.deg(q.lookYaw), math.deg(q.lookPitch), q.lookW, math.deg(q.waistYaw)))
		else
			table.insert(aims, c[1] .. ": headAim failed " .. tostring(err))
		end
	end
	table.insert(out, "talk aim: " .. table.concat(aims, " | ") .. string.format(" | worst head error %.1f deg", worst))
	try("setTalking off", NC.setTalking, npcId, false)
	try("frameUpdate after", I.frameUpdate, 1 / 60)
	-- boards
	if p and p.model then
		local name = p.model:FindFirstChild("HeistName")
		local mark = p.model:FindFirstChild("HeistMark")
		table.insert(out, string.format("boards: name %s (tag %s), mark %s enabled %s", tostring(name ~= nil), tostring(name and game:GetService("CollectionService"):HasTag(name, "WorldBillboard")), tostring(mark ~= nil), tostring(mark and mark.Enabled)))
		local parts, shadows = 0, 0
		for _, d in p.model:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				if d.CastShadow then
					shadows += 1
				end
				if d.CanCollide or d.CanQuery or d.CanTouch then
					table.insert(out, "PART NOT INERT: " .. d.Name)
				end
			end
		end
		local hrpN = p.model:FindFirstChild("HumanoidRootPart")
		table.insert(out, string.format("parts %d, shadows %d, root anchored %s, feet at spot y: root y - spot y = %.2f (stand %.2f)", parts, shadows, tostring(hrpN and hrpN.Anchored), hrpN and (hrpN.Position.Y - spot.Position.Y) or -1, p.stand))
		local humN = p.model:FindFirstChildOfClass("Humanoid")
		table.insert(out, "overhead name: " .. tostring(humN and humN.DisplayDistanceType))
		-- standing (user: "kenji is clipped into the ground"): the stand against the joints' rest pose by an independent
		-- forward kinematics here (root -> foot Motor6Ds, every Transform at rest), and the legs `plant` walks each frame
		local byPart1 = {}
		for _, d in p.model:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				byPart1[d.Part1] = d
			end
		end
		local deepest = -math.huge
		for _, n in { "LeftFoot", "RightFoot" } do
			local foot = p.model:FindFirstChild(n)
			local chain, cur = {}, foot
			while cur and byPart1[cur] do
				table.insert(chain, 1, byPart1[cur])
				cur = byPart1[cur].Part0
			end
			local c = CFrame.identity
			for _, j in chain do
				c = c * j.C0 * j.C1:Inverse()
			end
			local s = foot.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						deepest = math.max(deepest, -(c * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)).Y)
					end
				end
			end
		end
		table.insert(out, string.format("standing: stand %.3f, the joints' rest pose puts the soles %.3f under the root (independent FK), legs for plant %d",
			p.stand, deepest, #(p.legs or {})))
		if math.abs(p.stand - deepest) > 0.01 or #(p.legs or {}) ~= 2 then
			errors += 1
			table.insert(out, "ERROR standing height doesn't match the joints' rest pose")
		end
	end
	-- the head marker: who has a mission for you (MissionController's rule, its state faked here: THE BOSS is "boss" on
	-- MAP's map, so the "!" can't be read off the map marker), what each state draws, and the marker on the built person
	do
		local doneAll = {}
		for _, mid in Config.Order do
			doneAll[mid] = 1
		end
		local function offersWith(done)
			I.setMission({ state = function() return { done = done } end })
			I.refreshOffers()
			local list = {}
			for id in I.offers() do
				table.insert(list, id)
			end
			table.sort(list)
			return list
		end
		local fresh = offersWith({})
		local beforeBoss = table.clone(doneAll)
		beforeBoss.getaway = nil
		local bossOpen = offersWith(beforeBoss)
		local none = offersWith(doneAll)
		table.insert(out, "offers, nothing done: " .. table.concat(fresh, " ") .. " | all but GETAWAY done: " .. table.concat(bossOpen, " ")
			.. " | all done: [" .. table.concat(none, " ") .. "]")
		-- the built person: offer, then their talk mission's target, then nothing
		local giver = nil
		for _, mid in Config.Order do
			if Config.Missions[mid].giver == npcId then
				giver = mid
				break
			end
		end
		local function markNow(done, kind, target)
			I.setMission({ state = function() return { done = done } end })
			attrs.MissionKind, attrs.MissionTarget = kind, target
			cam.CFrame = CFrame.lookAt(spot.Position + spot.LookVector * 12 + Vector3.new(0, 6, 0), spot.Position + Vector3.new(0, 4, 0))
			try("tick mark", I.tick)
			cam.CFrame = savedCam
			local q = I.people()[npcId]
			local m = q and q.model and q.model:FindFirstChild("HeistMark")
			local icon = m and m:FindFirstChild("Icon")
			local bits = 0
			if icon then
				for _, d in icon:GetDescendants() do
					if d:IsA("GuiObject") then
						bits += 1
					end
				end
			end
			return string.format("%s -> %s (enabled %s, icon %s, %d pieces)", tostring(kind or "none"), tostring(q and q.markIcon),
				tostring(m and m.Enabled), tostring(icon ~= nil), bits)
		end
		local openDone = {}
		if giver and Config.Missions[giver].after then
			openDone[Config.Missions[giver].after] = 1
		end
		local r1 = markNow(openDone, nil, nil)
		local r2 = markNow(doneAll, "talk", npcId)
		local r3 = markNow(doneAll, nil, nil)
		attrs.MissionKind, attrs.MissionTarget = nil, nil
		I.setMission(stubMission)
		table.insert(out, string.format("marker on %s: offer %s | target %s | none %s", npcId, r1, r2, r3))
		-- what each state draws (MAP's MapIcons when it has the name, else TalkPanel's drawing), and the prompt's icon
		local MIsrc = game.StarterPlayer.StarterPlayerScripts.UI:FindFirstChild("MapIcons")
		local mapHas = {}
		if MIsrc then
			local okM, MI = pcall(function()
				local f = assert(loadstring(SES:GetEditorSource(MIsrc), "=MapIcons(harness)"))
				setfenv(f, setmetatable({ script = MIsrc }, { __index = getfenv(0) }))
				return f()
			end)
			for _, nm in { "bang", "bubble", "boss", "talkOffer", "talk" } do
				mapHas[nm] = okM and type(MI) == "table" and MI.has and MI.has(nm) or false
			end
		end
		local draws = {}
		for _, nm in { I.headIcon.offer, I.headIcon.target, I.promptIcon } do
			local holder = Instance.new("Frame")
			local okD, h = pcall(TP.icon, nm, holder, 88, Color3.fromRGB(255, 205, 60))
			local n = 0
			for _, d in holder:GetDescendants() do
				if d:IsA("GuiObject") then
					n += 1
				end
			end
			table.insert(draws, string.format("%s: %s %d pieces (MAP has it: %s)", nm, if okD and h then "drawn" else ("FAILED " .. tostring(h)), n, tostring(mapHas[nm])))
			holder:Destroy()
		end
		table.insert(out, "head icons: offer = " .. tostring(I.headIcon.offer) .. ", target = " .. tostring(I.headIcon.target) .. ", prompt = " .. tostring(I.promptIcon)
			.. " | " .. table.concat(draws, " | ") .. string.format(" | MAP has boss %s, talkOffer %s, talk %s", tostring(mapHas.boss), tostring(mapHas.talkOffer), tostring(mapHas.talk)))
	end
	-- prompt rules with the fake player
	attrs.Heat = 1
	table.insert(out, "promptAllowed in a chase: " .. tostring(I.promptAllowed()))
	attrs.Heat = nil
	attrs.TalkActive = true
	table.insert(out, "promptAllowed while talking: " .. tostring(I.promptAllowed()))
	attrs.TalkActive = nil
	table.insert(out, "promptAllowed on foot (no hud): " .. tostring(I.promptAllowed()))
	-- out of range: unbuilt
	cam.CFrame = CFrame.new(spot.Position + Vector3.new(0, 2000, 0))
	try("tick far", I.tick)
	cam.CFrame = savedCam
	table.insert(out, "after moving 2000 studs away: " .. tostring(p and p.state))
	folder:Destroy()
	table.insert(out, "errors: " .. errors)
	return table.concat(out, "\n")
end
