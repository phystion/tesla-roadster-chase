--!strict
-- CharacterService: server-side moves of characters (players and AI friends).
-- A client owns its character's physics, so a bare server PivotTo on a moving
-- character can be overwritten by the client's next position report. Every move
-- here takes ownership first, re-places until it sticks, then gives it back.

local Players = game:GetService("Players")

local CharacterService = {}

local function rootOf(model: Model?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Frees a humanoid from whatever seat it is welded to.
function CharacterService:Unseat(humanoid: Humanoid?)
	if not humanoid then
		return
	end
	local seat = humanoid.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	humanoid.Sit = false
end

-- Moves a character model to `cframe` (feet roughly at cframe.Y - 3).
function CharacterService:Move(model: Model?, cframe: CFrame)
	if not model or not model.Parent then
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	self:Unseat(hum)
	local root = rootOf(model)
	if not root then
		model:PivotTo(cframe)
		return
	end
	local owner = Players:GetPlayerFromCharacter(model)
	if not root.Anchored then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	model:PivotTo(cframe)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	task.spawn(function()
		for _ = 1, 3 do
			task.wait(0.15)
			if not model.Parent or root.Anchored then
				return
			end
			if (root.Position - cframe.Position).Magnitude > 4 then
				model:PivotTo(cframe)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
		if owner and owner.Parent and model.Parent and not root.Anchored and not (hum and hum.SeatPart) then
			pcall(function()
				root:SetNetworkOwner(owner)
			end)
		end
	end)
end

-- Moves a player's current character.
function CharacterService:MovePlayer(player: Player, cframe: CFrame)
	self:Move(player.Character, cframe)
end

function CharacterService:Init() end
function CharacterService:Start() end

return CharacterService
