local car = script.Parent.Parent
local Event = script.Parent
local ExhaustFolder = car.Misc.Exhaust:WaitForChild("ExhaustParts")

local Config = {
	FlameBuildupTime = 0.6,
	FlameFadeTime = 0.3,
	BackfireFadeIn = 1.0,
	BackfireFadeOut = 0.5,
	FlameMaxRate = 100,
}

local ExhaustRoots = {}
for _, root in ipairs(ExhaustFolder:GetChildren()) do
	if root:IsA("BasePart") then
		table.insert(ExhaustRoots, root)
	end
end

local activeFades = {}
local activeFlames = {}

function smoothAdjust(sound, targetVolume, targetSpeed, duration)
	if activeFades[sound] then
		activeFades[sound]:Disconnect()
	end
	local startVolume = sound.Volume
	local startSpeed = sound.PlaybackSpeed
	local vStep = (targetVolume - startVolume) / (duration / 0.05)
	local sStep = (targetSpeed - startSpeed) / (duration / 0.05)
	activeFades[sound] = game:GetService("RunService").Heartbeat:Connect(function()
		sound.Volume += vStep
		sound.PlaybackSpeed += sStep
		local doneV = (vStep > 0 and sound.Volume >= targetVolume) or (vStep < 0 and sound.Volume <= targetVolume)
		local doneS = (sStep > 0 and sound.PlaybackSpeed >= targetSpeed) or (sStep < 0 and sound.PlaybackSpeed <= targetSpeed)
		if doneV and doneS then
			sound.Volume = targetVolume
			sound.PlaybackSpeed = targetSpeed
			activeFades[sound]:Disconnect()
			activeFades[sound] = nil
		end
	end)
end

function startFlames(root)
	if activeFlames[root] then
		activeFlames[root]:Disconnect()
		activeFlames[root] = nil
	end

	for _, obj in ipairs(root:GetChildren()) do
		if obj:IsA("ParticleEmitter") and obj.Name ~= "Smoke" then
			obj.Enabled = true
			obj.Size = NumberSequence.new(0)
			obj.Rate = 0
		end
	end

	local t = 0
	activeFlames[root] = game:GetService("RunService").Heartbeat:Connect(function(dt)
		t += dt
		local progress = math.clamp(t / Config.FlameBuildupTime, 0, 1)
		for _, obj in ipairs(root:GetChildren()) do
			if obj:IsA("ParticleEmitter") and obj.Name ~= "Smoke" then
				obj.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.25, 0.4 * progress),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.75, 0),
					NumberSequenceKeypoint.new(1, 0)
				})
				obj.Rate = Config.FlameMaxRate * progress
			end
		end

		if progress >= 1 then
			for _, obj in ipairs(root:GetChildren()) do
				if obj:IsA("ParticleEmitter") and obj.Name ~= "Smoke" then
					obj.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.25, 0.4),
						NumberSequenceKeypoint.new(0.5, 0),
						NumberSequenceKeypoint.new(0.75, 0),
						NumberSequenceKeypoint.new(1, 0)
					})
					obj.Rate = Config.FlameMaxRate
				end
			end
			activeFlames[root]:Disconnect()
			activeFlames[root] = nil
		end
	end)
end

function stopFlames(root)
	if activeFlames[root] then
		activeFlames[root]:Disconnect()
		activeFlames[root] = nil
	end
	task.spawn(function()
		local fadeT = 0
		while fadeT < Config.FlameFadeTime do
			fadeT += task.wait()
			local progress = 1 - (fadeT / Config.FlameFadeTime)
			for _, obj in ipairs(root:GetChildren()) do
				if obj:IsA("ParticleEmitter") and obj.Name ~= "Smoke" then
					obj.Rate = Config.FlameMaxRate * progress
				end
			end
		end
		for _, obj in ipairs(root:GetChildren()) do
			if obj:IsA("ParticleEmitter") and obj.Name ~= "Smoke" then
				obj.Enabled = false
				obj.Rate = 0
				obj.Size = NumberSequence.new(0)
			end
		end
	end)
end

Event.OnServerEvent:Connect(function(player, Fnc, ...)
	if Fnc == "Ignition" then
		car.DriveSeat.StartUp:Play()

	elseif Fnc == "SmokeH" then
		local val = ...
		local rate = 100 * val + 17
		local speed = NumberRange.new(10 * val, 10 * val)
		local lifetime = NumberRange.new(0.3 * val, 0.6)
		for _, root in ipairs(ExhaustRoots) do
			for _, obj in ipairs(root:GetChildren()) do
				if obj:IsA("ParticleEmitter") and obj.Name == "Smoke" then
					obj.Rate = rate
					obj.Speed = speed
					obj.Lifetime = lifetime
				end
			end
		end

	elseif Fnc == "on" then
		for _, root in ipairs(ExhaustRoots) do
			for _, obj in ipairs(root:GetChildren()) do
				if obj:IsA("ParticleEmitter") and obj.Name == "Smoke" then
					obj.Enabled = true
				end
			end
		end

	elseif Fnc == "off" then
		for _, root in ipairs(ExhaustRoots) do
			stopFlames(root)
			for _, obj in ipairs(root:GetChildren()) do
				if obj:IsA("ParticleEmitter") and obj.Name == "Smoke" then
					obj.Enabled = false
				end
			end
		end

	elseif Fnc == "Flames" then
		local enabled = ...
		for _, root in ipairs(ExhaustRoots) do
			if enabled then
				startFlames(root)
			else
				stopFlames(root)
			end
		end

	elseif Fnc == "BackfireLoop" then
		local enable, ratio = ...
		for _, root in ipairs(ExhaustRoots) do
			for _, obj in ipairs(root:GetChildren()) do
				if obj:IsA("Sound") and obj.Name == "Backfire" then
					local maxVol = obj:GetAttribute("MaxVolume") or 1
					local maxSpeed = obj:GetAttribute("MaxPlaybackSpeed") or 1.25
					obj.Looped = true
					if enable then
						if not obj.IsPlaying then obj:Play() end
						local targetVol = maxVol * math.clamp((ratio - 0.9) / 0.1, 0, 1)
						local targetSpeed = 1 + ((maxSpeed - 1) * math.clamp((ratio - 0.9) / 0.1, 0, 1))
						smoothAdjust(obj, targetVol, targetSpeed, Config.BackfireFadeIn)
					else
						smoothAdjust(obj, 0, 1, Config.BackfireFadeOut)
					end
				end
			end
		end
	end
end)
