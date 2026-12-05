-- TALK check (edit mode; NOTHING goes in the place: the people are built in a WorldModel in CoreGui, the place is only
-- read): no person stands in the ground (user, 2026-11-06: "kenji is clipped into the ground make sure no npcs are in
-- the ground"). Re-run it whenever a spot moves (WORLD's Missions.Places) or Cast / NpcController change.
-- For every person in Missions.Config.People (or opts.ids):
--   1. built by the REAL NpcController (Studio's source, or heist/src with opts.disk): Cast.describe ->
--      Players:CreateHumanoidModelFromDescription -> Cast.dress -> its rigUp (the rigid Motor6D rig,
--      Model:ScaleTo(Cast.Npc.Scale), its standing height) -> its place() at the real spot;
--   2. every animation they can play stepped through on their own Animator (Animator:StepAnimations every opts.step s):
--      their idle loop and its variant, their extras, the wave and the emotes of their conversations (opts.emotes =
--      "all": every Cast emote; false: no conversation emotes); after each step the controller's own per-frame `plant`
--      when it has one (the lift that keeps the soles out
--      of the floor), then the feet by forward kinematics from the root (= where the engine puts them: the Motor6D
--      chain), each foot's box;
--   3. in the real place: the floor under every sole corner (a ray down from the foot's top, or from 0.6 over the spot's
--      floor point if that is higher; invisible parts, the people and players skipped; Terrain counts) for the rest
--      pose and for each animation's deepest pose (a surface more than 0.25 over the spot's floor under a sole is a prop,
--      not the ground); and every 0.1 s, any other visible part a foot's box goes into (a prop: counters, crates,
--      easels), named, with how far that prop would have to move, flat and straight away from the spot, to clear every
--      foot box sampled (or the spot as far the other way).
-- One line per person: the spot's y, the floor's y, the standing height, the gap at rest (the soles over the floor;
-- negative = in the ground) and the worst gap any animation gives (which one, when), how far the Animator alone would
-- take the soles under the rest pose (what `plant` takes out), and the props the feet touch. FAIL = a gap under
-- -opts.tol (0.04 studs), soles over opts.float (0.15) at rest, or a foot in a prop. When a spot's floor point is off,
-- the spot y that would put the soles on the floor.
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_ground_check.lua", true))()(opts)
-- opts: disk = true, ids = { "kenji", ... }, emotes = "all" | false, step = 1 / 30, tol = 0.04, float = 0.15
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist only")
	local SES = game:GetService("ScriptEditorService")
	local HS = game:GetService("HttpService")
	local RealPlayers = game:GetService("Players")
	local CoreGui = game:GetService("CoreGui")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"
	local STEP = opts.step or (1 / 30)
	local TOL = opts.tol or 0.04
	local FLOAT = opts.float or 0.15
	local PROP_EVERY = 0.1 -- s between prop checks inside an animation
	local PROP_UP = 0.25 -- studs: a surface this much over the spot's floor under a sole is a prop, not the ground
	local SHRINK = 0.03 -- studs off each side of a foot's box for the prop check (touching isn't clipping)

	local function source(path: string, inst: Instance?): string
		if opts.disk or not inst then
			return (string.gsub(HS:GetAsync(BASE .. path .. ".luau", true), "\r", ""))
		end
		return SES:GetEditorSource(inst :: any)
	end
	-- the data (fresh copies of the scripts: edit mode's require cache keeps the copy from before a push)
	local missions = game.ReplicatedStorage.Shared.Missions
	local function data(name: string): any
		local f = assert(loadstring(source("ReplicatedStorage/Shared/Missions/" .. name, missions:FindFirstChild(name)), "=" .. name))
		return f()
	end
	local Cast, Config, Places = data("Cast"), data("Config"), data("Places")

	-- the real NpcController, its builder, place() and plant() exported
	local real = game.StarterPlayer.StarterPlayerScripts.Controllers.NpcController
	local src = source("StarterPlayer/StarterPlayerScripts/Controllers/NpcController", real)
	local a = string.find(src, "\nreturn NpcController%s*$")
	assert(a, "NpcController: no final return")
	src = string.sub(src, 1, a) .. [[
return NpcController, {
	setup = function(c, g, pl, f) Cast, Config, Places, N = c, g, pl, c.Npc; folder = f end,
	newPerson = newPerson, rigUp = rigUp, place = place, plant = plant,
}
]]
	local fn, err = loadstring(src, "=NpcController(ground check)")
	assert(fn, err)
	-- (rigUp never uses the player; the module's top level only keeps it)
	local fakePlayer = { Name = "GroundCheck", GetAttribute = function() return nil end, SetAttribute = function() end }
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
	setfenv(fn, setmetatable({ game = fakeGame, script = real }, { __index = getfenv(0) }))
	local _, I = fn()
	local hasPlant = type(I.plant) == "function"

	-- an Animator only plays inside the Workspace or a WorldModel: a WorldModel in CoreGui keeps it out of the place
	local world = Instance.new("WorldModel")
	world.Name = "TALK_groundcheck"
	world.Parent = CoreGui
	I.setup(Cast, Config, Places, world)

	-- what the rays and the prop check skip: players, the game's own people folder (play only), invisible parts
	local skip = {}
	for _, pl in RealPlayers:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	local npcFolder = workspace:FindFirstChild("HeistNpcs")
	if npcFolder then
		table.insert(skip, npcFolder)
	end
	local function visible(inst: Instance): boolean
		return inst:IsA("Terrain") or (inst:IsA("BasePart") and inst.Transparency < 0.95)
	end
	-- the floor under (x, z): the first visible surface a ray down from `top` meets
	local function floorAt(x: number, z: number, top: number): (number?, Instance?)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.IgnoreWater = true
		rp.FilterDescendantsInstances = skip
		local origin = Vector3.new(x, top, z)
		for _ = 1, 12 do
			local r = workspace:Raycast(origin, Vector3.new(0, -12, 0), rp)
			if not r then
				return nil, nil
			end
			if visible(r.Instance) then
				return r.Position.Y, r.Instance
			end
			rp:AddToFilter(r.Instance)
		end
		return nil, nil
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = skip
	local function short(inst: Instance?): string
		if not inst then
			return "?"
		end
		if inst:IsA("Terrain") then
			return "Terrain"
		end
		local name = inst:GetFullName()
		return (string.gsub(name, "^Workspace%.Map%.", ""))
	end

	local animObj: { [number]: Animation } = {}
	local function anim(id: number): Animation
		local o = animObj[id]
		if not o then
			o = Instance.new("Animation")
			o.AnimationId = "rbxassetid://" .. id
			animObj[id] = o
		end
		return o
	end
	local animName: { [number]: string } = {}
	for name, e in Cast.Emotes do
		animName[e.id] = name
	end
	for style, s in Cast.Idles do
		animName[s.main] = style .. " idle"
		animName[s.alt] = style .. " idle 2"
	end

	-- the emotes each person plays in their conversations (Config.Convos lines: who = "npc" is the person the convo is
	-- with: Hello, a mission's giver for offer / progress / done / ending, its target for arrive; who = an id is that one)
	local convoEmotes: { [string]: { string } } = {}
	local owner: { [string]: string } = {}
	for pid, key in Config.Hello or {} do
		owner[key] = pid
	end
	for _, ms in Config.Missions or {} do
		local c = ms.convo or {}
		for _, k in { "offer", "progress", "done", "ending" } do
			if c[k] and ms.giver then
				owner[c[k]] = owner[c[k]] or ms.giver
			end
		end
		if c.arrive and ms.target then
			owner[c.arrive] = owner[c.arrive] or ms.target
		end
	end
	for key, lines in Config.Convos or {} do
		for _, ln in lines do
			local who = if ln.who == "npc" then owner[key] else ln.who
			if who and ln.emote then
				convoEmotes[who] = convoEmotes[who] or {}
				table.insert(convoEmotes[who], ln.emote)
			end
		end
	end

	local ids = opts.ids
	if not ids then
		ids = {}
		for id in Config.People do
			table.insert(ids, id)
		end
		table.sort(ids)
	end

	local lines = {}
	local fails = 0
	local worstAll, sinkAll = math.huge, 0
	for _, id in ids do
		local person = Config.People[id]
		local row = person and Places.Spots[person.spot]
		local cf = row and row.cf
		local look = Cast.People[id]
		if typeof(cf) ~= "CFrame" or not look then
			table.insert(lines, string.format("FAIL %-6s no spot / no Cast row", id))
			fails += 1
			continue
		end
		local p = I.newPerson(id)
		p.spot = cf
		local model: Model? = nil
		local okB, errB = pcall(function()
			local m = RealPlayers:CreateHumanoidModelFromDescription(Cast.describe(id) :: HumanoidDescription, Enum.HumanoidRigType.R15)
			model = m
			pcall(Cast.dress, id, m)
			I.rigUp(p, m)
		end)
		if not okB or not p.root or not model then
			table.insert(lines, string.format("FAIL %-6s BUILD FAILED %s", id, tostring(errB)))
			fails += 1
			if model then
				(model :: Model):Destroy()
			end
			continue
		end
		local m = model :: Model
		local root = p.root :: BasePart
		-- the legs (root -> foot Motor6D chains) for forward kinematics
		local byPart1: { [BasePart]: Motor6D } = {}
		local motors = {}
		for _, d in m:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				byPart1[d.Part1 :: BasePart] = d
				table.insert(motors, d)
			end
		end
		local legs = {}
		for _, n in { "LeftFoot", "RightFoot" } do
			local foot = m:FindFirstChild(n) :: BasePart
			local chain = {}
			local cur: BasePart? = foot
			while cur and byPart1[cur] and #chain < 8 do
				table.insert(chain, 1, byPart1[cur])
				cur = byPart1[cur].Part0
			end
			table.insert(legs, { chain = chain, foot = foot })
		end
		-- the feet's world boxes now (the joints' Transforms as they are)
		local function feet(): { { cf: CFrame, size: Vector3 } }
			local out = {}
			local rootCF = root.CFrame
			for _, leg in legs do
				local c = rootCF
				for _, j in leg.chain do
					c = c * j.C0 * j.Transform * j.C1:Inverse()
				end
				table.insert(out, { cf = c, size = leg.foot.Size })
			end
			return out
		end
		local function corners(fs): ({ Vector3 }, number, number)
			local cs, low, top = {}, math.huge, -math.huge
			for _, f in fs do
				local s = f.size / 2
				local all = {}
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local w = f.cf * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)
							table.insert(all, w)
							low = math.min(low, w.Y)
							top = math.max(top, w.Y)
						end
					end
				end
				table.sort(all, function(u, v)
					return u.Y < v.Y
				end)
				for i = 1, 4 do
					table.insert(cs, all[i])
				end
			end
			return cs, low, top
		end
		local spotY = cf.Position.Y
		local floorParts: { [Instance]: boolean } = {}
		-- props a foot's box goes into (not the floor it stands on): the parts, when first, and every foot box sampled
		-- (for how far a prop would have to move to clear them all)
		local props: { [BasePart]: string } = {}
		local allFeet = {}
		-- a pose's gap: the lowest (sole corner - the floor under it), the highest floor under it, what it stands on; a
		-- surface more than PROP_UP over the spot's floor under a sole is a prop (a crate's top), not the ground
		local function gapOf(fs, label: string?): (number, number, string)
			local cs, _, top = corners(fs)
			local from = math.max(top, spotY + 0.6) + 0.05
			local gap, high, on = math.huge, -math.huge, "?"
			for _, c in cs do
				local fy, inst = floorAt(c.X, c.Z, from)
				if fy and inst then
					if fy > spotY + PROP_UP and inst:IsA("BasePart") then
						props[inst] = props[inst] or (label or "rest")
					else
						floorParts[inst] = true
						high = math.max(high, fy)
						if c.Y - fy < gap then
							gap, on = c.Y - fy, short(inst)
						end
					end
				end
			end
			return gap, high, on
		end
		local function propCheck(fs, label: string)
			for _, f in fs do
				table.insert(allFeet, f)
				local size = f.size - Vector3.new(SHRINK * 2, SHRINK * 2, SHRINK * 2)
				for _, part in workspace:GetPartBoundsInBox(f.cf, size, op) do
					if visible(part) and not floorParts[part] then
						props[part] = props[part] or label
					end
				end
			end
		end
		-- how far a prop (its parts together) has to move, flat, straight away from the spot, until no sampled foot box
		-- touches it (27 points of each foot box tested against each part's box)
		local function clearShift(parts: { BasePart }): (number, Vector3)
			local c = Vector3.zero
			for _, part in parts do
				c += part.Position
			end
			c /= #parts
			local dir = (c - cf.Position) * Vector3.new(1, 0, 1)
			dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.xAxis
			local function hits(shift: number): boolean
				for _, part in parts do
					local box = part.CFrame + dir * shift
					local half = part.Size / 2
					for _, f in allFeet do
						local fh = f.size / 2
						for _, gx in { -1, 0, 1 } do
							for _, gy in { -1, 0, 1 } do
								for _, gz in { -1, 0, 1 } do
									local l = box:PointToObjectSpace(f.cf * Vector3.new(gx * fh.X, gy * fh.Y, gz * fh.Z))
									if math.abs(l.X) < half.X and math.abs(l.Y) < half.Y and math.abs(l.Z) < half.Z then
										return true
									end
								end
							end
						end
					end
				end
				return false
			end
			for shift = 0, 8, 0.05 do
				if not hits(shift) then
					return shift, dir
				end
			end
			return math.huge, dir
		end
		for _, mo in motors do
			mo.Transform = CFrame.identity
		end
		local restFeet = feet()
		local _, restLow = corners(restFeet)
		local restGap, restFloor, restOn = gapOf(restFeet, "rest")
		propCheck(restFeet, "rest")
		-- the animations
		local list, seen = {}, {}
		local function add(aid: number?)
			if aid and not seen[aid] then
				seen[aid] = true
				table.insert(list, aid)
			end
		end
		local idle = Cast.Idles[look.idle or "default"] or Cast.Idles.default
		add(idle.main)
		add(idle.alt)
		for _, e in look.extras or {} do
			add(Cast.Emotes[e] and Cast.Emotes[e].id)
		end
		add(Cast.Emotes.wave and Cast.Emotes.wave.id)
		if opts.emotes == "all" then
			local names = {}
			for name in Cast.Emotes do
				table.insert(names, name)
			end
			table.sort(names)
			for _, name in names do
				add(Cast.Emotes[name].id)
			end
		elseif opts.emotes ~= false then
			for _, name in convoEmotes[id] or {} do
				add(Cast.Emotes[name] and Cast.Emotes[name].id)
			end
		end
		local animator = p.animator :: Animator
		local worst, worstWhat = restGap, "rest"
		local sink, sinkWhat = 0, "-" -- the Animator alone, under the rest soles (what plant takes out)
		local loaded, failed = 0, {}
		for _, aid in list do
			local tr = p.tracks[aid]
			if not tr then
				local okL, t = pcall(function()
					return animator:LoadAnimation(anim(aid))
				end)
				tr = if okL then t else nil
			end
			local t0 = os.clock()
			while tr and tr.Length <= 0 and os.clock() - t0 < 5 do
				task.wait(0.05)
			end
			if not tr or tr.Length <= 0 then
				table.insert(failed, tostring(aid))
				continue
			end
			loaded += 1
			for _, mo in motors do
				mo.Transform = CFrame.identity
			end
			local name = animName[aid] or tostring(aid)
			tr:Play(0, 1, 1)
			animator:StepAnimations(0)
			local low, lowFeet, lowT = math.huge, nil, 0
			local t, nextProp = 0, 0
			local len = tr.Length
			while t <= len + 1e-6 do
				-- the Animator's own pose
				local _, baseLow = corners(feet())
				if restLow - baseLow > sink then
					sink, sinkWhat = restLow - baseLow, string.format("%s t%.1f", name, t)
				end
				-- the controller's frame: plant (if it has one), then the feet as the engine puts them
				if hasPlant then
					I.plant(p)
				end
				local fs = feet()
				local _, y = corners(fs)
				if y < low then
					low, lowFeet, lowT = y, fs, t
				end
				if t >= nextProp then
					propCheck(fs, string.format("%s t%.1f", name, t))
					nextProp = t + PROP_EVERY
				end
				animator:StepAnimations(STEP)
				t += STEP
			end
			tr:Stop(0)
			animator:StepAnimations(0)
			if lowFeet then
				local g = gapOf(lowFeet, string.format("%s t%.1f", name, lowT))
				if g < worst then
					worst, worstWhat = g, string.format("%s t%.1f", name, lowT)
				end
			end
		end
		-- the props, by the model under the spot's folder they belong to (a prop moves as a whole)
		local groups: { [Instance]: { parts: { BasePart }, when: string } } = {}
		for part, when in props do
			local key: Instance = part
			local cur: Instance? = part.Parent
			while cur and cur ~= workspace and cur.Parent and not (cur.Parent.Name == "Missions" or cur.Parent.Name == "Map") do
				if cur:IsA("Model") then
					key = cur
				end
				cur = cur.Parent
			end
			local gr = groups[key] or { parts = {}, when = when }
			table.insert(gr.parts, part)
			groups[key] = gr
		end
		local propList = {}
		for key, gr in groups do
			local shift, dir = clearShift(gr.parts)
			table.insert(propList, string.format("%s (%s): clear if it moves %.2f studs away (toward %.2f, %.2f), or the spot as far the other way",
				short(key), gr.when, shift, dir.X, dir.Z))
		end
		table.sort(propList)
		local bad = restGap < -TOL or worst < -TOL or restGap > FLOAT or #propList > 0
		if bad then
			fails += 1
		end
		worstAll = math.min(worstAll, worst)
		sinkAll = math.max(sinkAll, sink)
		local fix = ""
		if math.abs(restGap) > TOL and restFloor > -math.huge and not hasPlant then
			-- the spot's floor point that puts the rest soles on the floor (NpcController stands the soles on the spot)
			fix = string.format("  -> spot y %.2f", spotY + (restFloor - restLow))
		end
		table.insert(lines, string.format(
			"%s %-6s %-16s spot y %7.2f  floor %7.2f (%s)  stand %.2f  gap at rest %+.2f  worst %+.2f (%s)  Animator alone %.2f under rest (%s)  anims %d%s%s%s",
			if bad then "FAIL" else "ok  ", id, person.spot, spotY, if restFloor > -math.huge then restFloor else 0 / 0, restOn, p.stand,
			restGap, worst, worstWhat, sink, sinkWhat, loaded,
			if #failed > 0 then " (not loaded: " .. table.concat(failed, ",") .. ")" else "",
			if #propList > 0 then "  PROPS: " .. table.concat(propList, "; ") else "", fix))
		m:Destroy()
	end
	world:Destroy()
	table.insert(lines, 1, string.format(
		"ground check (%s NpcController, %s): %d people, %d FAIL; tolerance %.2f under / %.2f over; worst gap %+.2f; the Animator alone up to %.2f under the rest soles",
		if opts.disk then "disk" else "Studio's", if hasPlant then "with plant" else "no plant", #ids, fails, TOL, FLOAT, worstAll, sinkAll))
	return table.concat(lines, "\n")
end
