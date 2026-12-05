local car = script.Parent.Parent.Parent.Parent.Parent
local seat = car.DriveSeat
local body = car.Body
local sfxs = body.Sounds

local sounds = {}

function cloneSound(src, name, isServer)
	local s = src:Clone()
	s.Parent = sfxs.Engine
	s.Name = name
	if isServer then
		s.SetRev:Destroy()
		s.VolumeInfluence:Destroy()
	end
	sounds[name] = s
	return s
end

local a = cloneSound(script.Parent.Parent.LowOn,  "LowOnServer",  true)
local b = cloneSound(script.Parent.Parent.HighOn, "HighOnServer", true)
local c = cloneSound(script.Parent.Parent.LowOn,  "LowOnClient",  false)
local d = cloneSound(script.Parent.Parent.HighOn, "HighOnClient", false)

local e = cloneSound(script.Parent.Parent.LowOff,  "LowOffServer",  true)
local f = cloneSound(script.Parent.Parent.HighOff, "HighOffServer", true)
local g = cloneSound(script.Parent.Parent.LowOff,  "LowOffClient",  false)
local h = cloneSound(script.Parent.Parent.HighOff, "HighOffClient", false)

game.SoundService.RespectFilteringEnabled = true
script.Parent.Parent = script.Parent.Parent.Parent.Parent.Parent

script.Parent.OnServerEvent:Connect(function(_, hnv, hnd, hnp, lnv, lnd, lnp, hfv, hfd, hfp, lfv, lfd, lfp)
	if not b.IsPlaying then b:Play() end
	b.Volume = hnv
	b.flange.Depth = hnd
	b.Pitch = hnp

	if not a.IsPlaying then a:Play() end
	a.Volume = lnv
	a.flange.Depth = lnd
	a.Pitch = lnp

	if not f.IsPlaying then f:Play() end
	f.Volume = hfv
	f.flange.Depth = hfd
	f.Pitch = hfp

	if not e.IsPlaying then e:Play() end
	e.Volume = lfv
	e.flange.Depth = lfd
	e.Pitch = lfp
end)

seat.ChildRemoved:Connect(function()
	for _, s in pairs(sounds) do
		s:Stop()
	end
end)
