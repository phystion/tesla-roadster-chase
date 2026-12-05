local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local SoundService = game:GetService("SoundService")

local localPlayer = Players.LocalPlayer

local reverbTags = {
	["Hangar"] = Enum.ReverbType.Hangar,
}

repeat wait() until game.Loaded
for i, v in pairs(game.Workspace.Regions.Reverb:GetChildren()) do
	for i1, v1 in pairs(v:GetChildren()) do
		CollectionService:AddTag(v1, v.Name)
	end
end

local parts = {}

for i, v in pairs(reverbTags) do
	for _, v1 in pairs(CollectionService:GetTagged(i)) do
		parts[v1] = v
	end
end

function positionInPart(part, position)
	local extents = part.Size / 2

	local extentsx = part.Size.x / 2
	local extentsy = part.Size.y / 2
	local extentsz = part.Size.z / 2

	if extentsx > 0 then
		extentsx = math.abs(extentsx) * -1
	end
	if extentsy > 0 then
		extentsy = math.abs(extentsy) * -1
	end
	if extentsz > 0 then
		extentsz = math.abs(extentsz) * -1
	end

	local extents2 = Vector3.new(extentsx, extentsy, extentsz)
	local offset = part.CFrame:pointToObjectSpace(position)
	return offset.x < extents.x and offset.x > extents2.x
		and offset.y < extents.y and offset.y > extents2.y
		and offset.z < extents.z and offset.z > extents2.z
end

local reverbType = SoundService.AmbientReverb

while true do 
	wait()
	if not localPlayer then
		return
	end

	local character = localPlayer.Character
	local newReverbType = Enum.ReverbType.City

	if character and character.PrimaryPart then
		local position = character.PrimaryPart.Position

		for i, v in pairs(parts) do
			if positionInPart(i, position) then
				newReverbType = v
				break
			end
		end
	end

	if newReverbType ~= reverbType then
		SoundService.AmbientReverb = newReverbType
		reverbType = newReverbType
	end
	local isOutside = SoundService.AmbientReverb == Enum.ReverbType.City
	if isOutside then
		SoundService.Ambience.Muffle.Enabled = false
	else
		SoundService.Ambience.Muffle.Enabled = true
	end
end