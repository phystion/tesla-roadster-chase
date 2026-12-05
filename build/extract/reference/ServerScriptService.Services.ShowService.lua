--!strict
-- ShowService: the end-of-ride runway show. Every rider is moved to the venue;
-- each crew in turn walks the runway while their look is shown on a giant glam
-- head, everyone else rates it 0-5 stars and three AI judges add theirs. Stars +
-- stop bonuses make the final leaderboard; rewards are paid out, the top three
-- crews take the podium, and the show ends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local LookCodec = require(Shared.LookCodec)
local MakeupData = require(Shared.MakeupData)

local Services = script.Parent
local CarService = require(Services.CarService)
local DataService = require(Services.DataService)
local FriendNpcService = require(Services.FriendNpcService)
local CharacterService = require(Services.CharacterService)

local ShowService = {}

type Rating = { [number]: number } -- userId -> stars
local activeShow: any = nil -- { ride, presenting = crewId, rateEndsAt, ratings = { [crewId]: Rating } }

local function isAi(m: any): boolean
	return type(m) == "string"
end

local function marker(name: string): BasePart?
	local town = workspace:FindFirstChild("Town")
	local folder = town and town:FindFirstChild("Markers")
	return folder and folder:FindFirstChild(name) :: BasePart?
end

local function markers(name: string): { BasePart }
	local list = {}
	local town = workspace:FindFirstChild("Town")
	local folder = town and town:FindFirstChild("Markers")
	if folder then
		for _, m in folder:GetChildren() do
			if m.Name == name and m:IsA("BasePart") then
				table.insert(list, m)
			end
		end
	end
	return list
end

-- the character standing in for a crew member (a player's character or an AI friend)
local function bodyOf(crew, role: string): Model?
	local m = if role == "Driver" then crew.driver else crew.artist
	if isAi(m) then
		return crew.npcs[role]
	end
	local p = m :: Player?
	return p and p.Parent and p.Character or nil
end

local function memberNames(crew): { string }
	local list = {}
	for _, m in { crew.driver, crew.artist } do
		if isAi(m) then
			table.insert(list, string.sub(m, 4))
		elseif m then
			table.insert(list, (m :: Player).DisplayName)
		end
	end
	return list
end

local function memberIds(crew): { number }
	local list = {}
	for _, m in { crew.driver, crew.artist } do
		if m and not isAi(m) then
			table.insert(list, (m :: Player).UserId)
		end
	end
	return list
end

-- AI judges ---------------------------------------------------------------------

function ShowService:Judge(look: buffer?, themeId: string, likes: string, rng: Random): number
	local decoded = look and LookCodec.decode(look)
	if not decoded then
		return 0.5
	end
	local theme = Config.themeById(themeId) or Config.Themes[1]
	local total, matchSum, sparkle = 0, 0, 0
	local cats: { [string]: boolean } = {}
	for _, s in decoded.strokes do
		local item = MakeupData.Items[s.item]
		if not item or item.kind == "wipe" or item.kind == "blend" then
			continue
		end
		local n = math.max(1, #s.points // 2)
		total += n
		cats[item.cat] = true
		local best = math.huge
		for _, c in theme.colors do
			local d = math.sqrt((s.color.R - c.R) ^ 2 + (s.color.G - c.G) ^ 2 + (s.color.B - c.B) ^ 2)
			best = math.min(best, d)
		end
		local m = 1 - math.clamp(best / 0.6, 0, 1)
		if item.cat == "Lashes" or item.name == "Eyeliner" or item.name == "Brows" then
			m = 0.65 -- dark detail work suits every theme
		end
		matchSum += m * n
		if item.kind == "glitter" or item.kind == "shimmer" or item.kind == "stamp" then
			sparkle += n
		end
	end
	if total == 0 then
		return 0.5
	end
	local coverage = math.clamp(total / 500, 0, 1)
	local themeMatch = matchSum / total
	local nCats = 0
	for _ in cats do
		nCats += 1
	end
	local variety = math.clamp(nCats / 5, 0, 1)
	local sp = math.clamp(sparkle / 80, 0, 1)
	local score
	if likes == "theme" then
		score = 0.6 + 2.6 * themeMatch + 1.8 * coverage
	elseif likes == "sparkle" then
		score = 0.6 + 1.6 * sp + 1.3 * variety + 1.5 * coverage
	else
		score = 0.6 + 1.6 * variety + 2.4 * coverage + 0.4 * themeMatch
	end
	score += rng:NextNumber(-0.3, 0.3)
	return math.clamp(math.floor(score * 2 + 0.5) / 2, 0, 5)
end

local function comment(stars: number): string
	if stars >= 4.5 then
		return "Iconic!"
	elseif stars >= 3.5 then
		return "Love it!"
	elseif stars >= 2.5 then
		return "So cute!"
	elseif stars >= 1.5 then
		return "Getting there!"
	end
	return "Brave choice!"
end

-- staging --------------------------------------------------------------------------

local function faceToward(pos: Vector3, target: Vector3): CFrame
	local look = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, 1)
	end
	return CFrame.lookAt(pos, pos + look.Unit)
end

local function walk(body: Model?, to: Vector3)
	local hum = body and body:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 14
		hum:MoveTo(to)
	end
end

function ShowService:Run(ride)
	local players = ride.players
	local runStart = marker("RunwayStart")
	local runEnd = marker("RunwayEnd")
	local spots = markers("AudienceSpot")
	local rng = Random.new(ride.id * 7919 + os.time())

	-- everyone out of the cars and into the audience
	local seatOf: { [Model]: CFrame } = {}
	local spotIndex = 0
	local runX = if runStart then runStart.Position.X else -30
	for _, crew in ride.crews do
		if crew.car and crew.car.Parent then
			CarService:Unseat(crew.car)
		end
		for _, role in { "Driver", "Artist" } do
			local body = bodyOf(crew, role)
			if body then
				spotIndex += 1
				local spot = spots[(spotIndex - 1) % math.max(1, #spots) + 1]
				local pos = if spot then spot.Position + Vector3.new(0, 3, 0) else Vector3.new(-50, 8, -600)
				local cf = faceToward(pos, Vector3.new(runX, pos.Y, pos.Z))
				seatOf[body] = cf
				CharacterService:Move(body, cf)
				if crew.npcs[role] then
					FriendNpcService:Play(body, "Idle", true)
				end
			end
		end
		if crew.car and crew.car.Parent then
			CarService:Despawn(crew.car)
			crew.car = nil
		end
	end

	local order = table.clone(ride.crews)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local summary = {}
	for _, crew in order do
		table.insert(summary, { id = crew.id, name = crew.name, members = memberNames(crew), ai = crew.ai })
	end
	activeShow = { ride = ride, presenting = nil, rateEndsAt = 0, ratings = {} }
	Net.fireList(players, "ShowEvent", "Begin", { theme = ride.theme, judges = Config.Show.Judges, crews = summary, tutorial = ride.tutorial })
	task.wait(3)

	local results = {}
	for _, crew in order do
		-- judges decide quietly first
		local judges = {}
		for _, j in Config.Show.Judges do
			local stars = self:Judge(crew.look, ride.theme, j.likes, rng)
			table.insert(judges, { name = j.name, glyph = j.glyph, stars = stars, comment = comment(stars) })
		end
		local now = workspace:GetServerTimeNow()
		local rateEnds = now + Config.Show.WalkSeconds + Config.Show.RateSeconds
		activeShow.presenting = crew.id
		activeShow.rateEndsAt = rateEnds
		activeShow.ratings[crew.id] = {}
		Net.fireList(players, "ShowEvent", "Present", {
			id = crew.id,
			name = crew.name,
			members = memberNames(crew),
			memberIds = memberIds(crew),
			look = crew.look,
			bonus = crew.bonus,
			firsts = crew.firsts,
			rateEndsAt = rateEnds,
			ai = crew.ai,
		})
		-- walk the runway side by side
		if runStart and runEnd then
			local dir = (runEnd.Position - runStart.Position).Unit
			local side = dir:Cross(Vector3.yAxis).Unit
			for i, role in { "Driver", "Artist" } do
				local body = bodyOf(crew, role)
				if body then
					local off = side * (if i == 1 then -1.8 else 1.8)
					local startPos = runStart.Position + off + Vector3.new(0, 3, 0)
					CharacterService:Move(body, CFrame.lookAt(startPos, startPos + dir))
					task.delay(0.4, walk, body, runEnd.Position + off)
				end
			end
		end
		task.wait(Config.Show.WalkSeconds)
		for _, role in { "Driver", "Artist" } do
			local npc = crew.npcs[role]
			if npc then
				FriendNpcService:Play(npc, if role == "Driver" then "Cheer" else "Wave", false)
			end
		end
		Net.fireList(players, "ShowEvent", "Pose", { id = crew.id })
		local remaining = rateEnds - workspace:GetServerTimeNow()
		if remaining > 0 then
			task.wait(remaining)
		end
		-- tally
		local sum, n = 0, 0
		for _, stars in activeShow.ratings[crew.id] do
			sum += stars
			n += 1
		end
		local judgeSum = 0
		for _, j in judges do
			judgeSum += j.stars
		end
		local judgeAvg = judgeSum / #judges
		local stars = judgeAvg
		local humanAvg = nil
		if n > 0 then
			humanAvg = sum / n
			stars = humanAvg * (1 - Config.Scoring.JudgeWeight) + judgeAvg * Config.Scoring.JudgeWeight
		end
		stars = math.floor(stars * 10 + 0.5) / 10
		local score = math.floor(stars * Config.Scoring.StarPoints + crew.bonus + 0.5)
		table.insert(results, { crew = crew, stars = stars, score = score, judges = judges, votes = n })
		Net.fireList(players, "ShowEvent", "Rated", {
			id = crew.id,
			name = crew.name,
			stars = stars,
			humanAvg = humanAvg,
			votes = n,
			judges = judges,
			bonus = crew.bonus,
			score = score,
		})
		task.wait(2.5)
		-- back to their audience spots
		for _, role in { "Driver", "Artist" } do
			local body = bodyOf(crew, role)
			local cf = body and seatOf[body]
			if body and cf then
				CharacterService:Move(body, cf)
			end
		end
	end
	activeShow.presenting = nil

	-- results + rewards
	table.sort(results, function(a, b)
		return a.score > b.score
	end)
	local standings = {}
	for rank, r in results do
		table.insert(standings, {
			rank = rank,
			id = r.crew.id,
			name = r.crew.name,
			members = memberNames(r.crew),
			stars = r.stars,
			bonus = r.crew.bonus,
			firsts = r.crew.firsts,
			score = r.score,
			ai = r.crew.ai,
		})
	end
	local rewards = Config.Rewards
	for rank, r in results do
		for _, m in { r.crew.driver, r.crew.artist } do
			if m and not isAi(m) and (m :: Player).Parent then
				local p = m :: Player
				local coins = rewards.RideCoins
					+ (rewards.RankCoins[rank] or 15)
					+ math.floor(rewards.StarCoins * r.stars)
					+ rewards.FirstPlaceCoins * r.crew.firsts
					+ math.floor(r.crew.bonus / 5)
				local xp = rewards.RideXP + math.floor(rewards.StarXP * r.stars)
				if ride.tutorial then
					coins, xp = 0, 0
				end
				if not ride.tutorial then
					DataService:Update(p, function(d)
						d.Stats.Rides += 1
						d.Stats.Stars += math.floor(r.stars + 0.5)
						d.Stats.FirstPlaces += r.crew.firsts
						if rank == 1 and #results > 1 then
							d.Stats.ShowWins += 1
						end
						d.Stats.BestStars = math.max(d.Stats.BestStars, r.stars)
						if r.crew.artist == p then
							d.Stats.Looks += 1
						end
					end)
					DataService:Reward(p, coins, xp, "ride")
				end
				Net.fire(p, "ShowEvent", "Results", { standings = standings, me = { rank = rank, coins = coins, xp = xp, stars = r.stars, crewId = r.crew.id }, tutorial = ride.tutorial })
			end
		end
	end
	-- spectators who lost their crew still see the board
	for _, p in players do
		if p.Parent then
			local inStandings = false
			for _, r in results do
				if r.crew.driver == p or r.crew.artist == p then
					inStandings = true
				end
			end
			if not inStandings then
				Net.fire(p, "ShowEvent", "Results", { standings = standings, me = nil, tutorial = ride.tutorial })
			end
		end
	end

	-- podium: top three crews
	for rank = 1, math.min(3, #results) do
		local spot = marker("PodiumSpot" .. rank)
		if spot then
			local crew = results[rank].crew
			for i, role in { "Driver", "Artist" } do
				local body = bodyOf(crew, role)
				if body then
					local pos = spot.Position + Vector3.new(if i == 1 then -1.6 else 1.6, 3, 0)
					CharacterService:Move(body, CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1)))
					if crew.npcs[role] then
						FriendNpcService:Play(body, if rank == 1 then "Dance" else "Cheer", rank == 1)
					end
				end
			end
		end
	end
	task.wait(if ride.tutorial then 8 else Config.Show.ResultsSeconds)
	Net.fireList(players, "ShowEvent", "End", {})
	activeShow = nil
	return results
end

function ShowService:Init()
	Net.on("ShowRate", function(player, crewId, stars)
		local show = activeShow
		if not show or show.presenting ~= crewId then
			return
		end
		if workspace:GetServerTimeNow() > show.rateEndsAt + 0.5 then
			return
		end
		if not table.find(show.ride.players, player) then
			return
		end
		for _, crew in show.ride.crews do
			if crew.id == crewId and (crew.driver == player or crew.artist == player) then
				return -- no voting for your own look
			end
		end
		local list = show.ratings[crewId]
		if list then
			list[player.UserId] = math.clamp(math.floor(stars + 0.5), 0, 5)
		end
	end)
end

function ShowService:Start() end

return ShowService
