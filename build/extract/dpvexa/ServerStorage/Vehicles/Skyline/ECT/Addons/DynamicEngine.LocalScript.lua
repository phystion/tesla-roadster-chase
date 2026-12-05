task.wait(0.25)
local car = script.Parent.Car.Value
local seat = car.DriveSeat
local body = car.Body
local sfxs = body.Sounds

local tune = require(car.ECT)

local Config = {
	HighRPM = tune.Redline,
	TransitionInfluence = 1.25,
	TransitionOffset = 0,
	LoadSpeed = 0.25,
	BasePitchMulti = 0.65,
	BaseVolumeMulti = 1.15,
}

local sounds = {
	LowOnServer  = sfxs.Engine.LowOnServer,
	HighOnServer = sfxs.Engine.HighOnServer,
	LowOnClient  = sfxs.Engine.LowOnClient,
	HighOnClient = sfxs.Engine.HighOnClient,
	LowOffServer = sfxs.Engine.LowOffServer,
	HighOffServer= sfxs.Engine.HighOffServer,
	LowOffClient = sfxs.Engine.LowOffClient,
	HighOffClient= sfxs.Engine.HighOffClient,
}

local depths = {
	LowOn  = sounds.LowOnClient.flange.Depth,
	HighOn = sounds.HighOnClient.flange.Depth,
	LowOff = sounds.LowOffClient.flange.Depth,
	HighOff= sounds.HighOffClient.flange.Depth,
}

local throttle = script.Parent.Values.Throttle
local gear = script.Parent.Values.Gear
local rpm = script.Parent.Values.RPM
local load, influence, influenceVolume, influenceVolume2 = 0, 0, 0, 0

for _, s in pairs({sounds.LowOnClient, sounds.LowOffClient, sounds.HighOnClient, sounds.HighOffClient}) do
	s:Play()
end

throttle.Changed:Connect(function()
	if gear.Value ~= 0 and throttle.Value == 1 then
		for _, s in pairs({sounds.LowOnClient, sounds.HighOnClient, sounds.LowOffClient, sounds.HighOffClient}) do
			s.flange.depthinfluence.Value = 1
		end
	end
end)

while task.wait() do
	for _, s in pairs({sounds.LowOnServer, sounds.HighOnServer, sounds.LowOffServer, sounds.HighOffServer}) do
		s:Stop()
	end

	car.SoundUpdate:FireServer(
		sounds.HighOnClient.Volume,  sounds.HighOnClient.flange.Depth,  sounds.HighOnClient.Pitch,
		sounds.LowOnClient.Volume,   sounds.LowOnClient.flange.Depth,   sounds.LowOnClient.Pitch,
		sounds.HighOffClient.Volume, sounds.HighOffClient.flange.Depth, sounds.HighOffClient.Pitch,
		sounds.LowOffClient.Volume,  sounds.LowOffClient.flange.Depth,  sounds.LowOffClient.Pitch
	)

	if throttle.Value == 1 then
		load = math.min(load + Config.LoadSpeed, 1)
	else
		load = math.max(load - Config.LoadSpeed, 0)
	end

	influenceVolume = (1 + Config.TransitionOffset) - ((rpm.Value / Config.HighRPM) * Config.TransitionInfluence)
	influence = 1 - (rpm.Value / Config.HighRPM)
	influenceVolume2 = (influenceVolume > 0 and influenceVolume < 1) and influenceVolume or ((influenceVolume > 0.5) and 1 or 0)

	sounds.LowOnClient.Volume = (
		(((influenceVolume2 * sounds.LowOnClient.VolumeInfluence.Value) * load)
			+ (((-load) + 1) * (sounds.LowOnClient.VolumeInfluence.Value * 0.25)))
			* load
	) * Config.BaseVolumeMulti

	sounds.HighOnClient.Volume = (
		(((-influenceVolume2) + 1) * sounds.HighOnClient.VolumeInfluence.Value) * load
	) * Config.BaseVolumeMulti

	sounds.LowOnClient.Pitch  = sounds.LowOnClient.SetRev.Value  * ((-influence) + 1) * Config.BasePitchMulti
	sounds.HighOnClient.Pitch = sounds.HighOnClient.SetRev.Value * ((-influence) + 1) * Config.BasePitchMulti

	sounds.LowOnClient.flange.Depth  = depths.LowOn  * sounds.LowOnClient.flange.depthinfluence.Value
	sounds.HighOnClient.flange.Depth = depths.HighOn * sounds.HighOnClient.flange.depthinfluence.Value

	for _, s in pairs({sounds.LowOnClient, sounds.HighOnClient}) do
		s.flange.depthinfluence.Value = math.max(s.flange.depthinfluence.Value - s.flange.depthdecreasespeed.Value, 0)
	end

	sounds.LowOffClient.Volume = (
		(((influence * sounds.LowOffClient.VolumeInfluence.Value) * load)
			+ (((-load) + 1) * (sounds.LowOffClient.VolumeInfluence.Value * 0.25)))
			* ((-load) + 1)
	) * Config.BaseVolumeMulti

	sounds.HighOffClient.Volume = (
		(((-influence) + 1) * sounds.HighOffClient.VolumeInfluence.Value) * ((-load) + 1)
	) * Config.BaseVolumeMulti

	sounds.LowOffClient.Pitch  = sounds.LowOffClient.SetRev.Value  * ((-influence) + 1) * Config.BasePitchMulti
	sounds.HighOffClient.Pitch = sounds.HighOffClient.SetRev.Value * ((-influence) + 1) * Config.BasePitchMulti

	sounds.LowOffClient.flange.Depth  = depths.LowOff  * sounds.LowOffClient.flange.depthinfluence.Value
	sounds.HighOffClient.flange.Depth = depths.HighOff * sounds.HighOffClient.flange.depthinfluence.Value

	for _, s in pairs({sounds.LowOffClient, sounds.HighOffClient}) do
		s.flange.depthinfluence.Value = math.max(s.flange.depthinfluence.Value - s.flange.depthdecreasespeed.Value, 0)
	end
end
