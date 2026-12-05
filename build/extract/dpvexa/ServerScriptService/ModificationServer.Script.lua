local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ModifyRemote = Remotes:WaitForChild("Modify")
local PaintRemote = Remotes:WaitForChild("ApplyPaint")

ModifyRemote.OnServerEvent:Connect(function(player, carName, viewName)
	local module = require(ReplicatedStorage.Modules.Tuning:FindFirstChild(carName))
	local car = workspace.Spawned:FindFirstChild(player.Name .. "'s Vehicle")
	if not car then return end
	local body = car:FindFirstChild("Body")
	if not body then return end

	local modJoint = body:FindFirstChild("ModificationJoint")
	local exhJoint = car.Misc.Exhaust:FindFirstChild("Hinge")
	if not modJoint then return end

	local modsFolder = body:FindFirstChild("Modifications")
	if not modsFolder then return end

	local viewFolder = modsFolder:FindFirstChild(viewName)
	if not viewFolder then return end

	local originalCarFolder = ServerStorage.BodyKits:FindFirstChild(carName)
	if not originalCarFolder then return end
	local originalViewFolder = originalCarFolder:FindFirstChild(viewName)
	if not originalViewFolder then return end

	local children = originalViewFolder:GetChildren()
	table.sort(children, function(a,b)
		if a.Name == "Default" then return true end
		if b.Name == "Default" then return false end
		return tonumber(a.Name) < tonumber(b.Name)
	end)

	if viewName == "Exhaust" then
		local exhaust = car:FindFirstChild("Misc") and car.Misc:FindFirstChild("Exhaust")
		local hinge = exhaust:FindFirstChild("Hinge")
		local vib = hinge:FindFirstChild("Vib")
		vib.C0 = CFrame.new(0, 0, 0)
	end

	local currentKit = viewFolder:FindFirstChildWhichIsA("Model")
	local nextIndex = 1
	if currentKit then
		for i, c in ipairs(children) do
			if c.Name == currentKit.Name then
				nextIndex = i + 1
				break
			end
		end
	end
	if nextIndex > #children then
		nextIndex = 1
	end

	for _, c in ipairs(viewFolder:GetChildren()) do
		c:Destroy()
	end

	local clone = children[nextIndex]:Clone()
	if clone.PrimaryPart then
		clone:PivotTo(modJoint.CFrame)
		for _, part in ipairs(clone:GetDescendants()) do
			if part:IsA("BasePart") then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = part
				weld.Part1 = viewName == "Exhaust" and exhJoint or modJoint
				weld.Parent = part
				part.Anchored = false
				part.CollisionGroup = "P&V"
			end
		end
	end
	clone.Parent = viewFolder

	if viewName == "Rear Bumper" then
		local exhaust = car:FindFirstChild("Misc") and car.Misc:FindFirstChild("Exhaust")
		if exhaust then
			local hinge = exhaust:FindFirstChild("Hinge")
			if hinge then
				local vib = hinge:FindFirstChild("Vib")
				if vib then
					local offset = CFrame.new()
					vib.C0 = offset

					if module.ExhaustOffsets and module.ExhaustOffsets[clone.Name] then
						offset = module.ExhaustOffsets[clone.Name]
					elseif module.ExhaustOffsets and module.ExhaustOffsets["Default"] then
						offset = module.ExhaustOffsets["Default"]
					end

					vib.C0 = offset
				end
			end
		end
	end

	if viewName == "Exhaust" then
		local exhaust = car:FindFirstChild("Misc") and car.Misc:FindFirstChild("Exhaust")
		if exhaust then
			local hinge = exhaust:FindFirstChild("Hinge")
			if hinge then
				local vib = hinge:FindFirstChild("Vib")
				local foundPart = modsFolder["Rear Bumper"]:FindFirstChildWhichIsA("Model").Name
				if vib then
					local offset = CFrame.new()
					vib.C0 = CFrame.new()

					if module.ExhaustOffsets and module.ExhaustOffsets[foundPart] then
						offset = module.ExhaustOffsets[foundPart]
					elseif module.ExhaustOffsets and module.ExhaustOffsets["Default"] then
						offset = module.ExhaustOffsets["Default"]
					end

					vib.C0 = offset
				end
			end
		end
	end

end)

PaintRemote.OnServerEvent:Connect(function(player, viewName, newColor)
	local car = workspace.Spawned:FindFirstChild(player.Name .. "'s Vehicle")
	if not car then return end
	local body = car:FindFirstChild("Body")
	if not body then return end

	local modJoint = body:FindFirstChild("ModificationJoint")
	local exhJoint = car.Misc.Exhaust:FindFirstChild("Hinge")
	if not modJoint then return end
	
	local paintFolder = body:FindFirstChild("Paint")
	if not paintFolder then return end
	local modsFolder = body:FindFirstChild("Modifications")
	if not modsFolder then return end

	if viewName == "VIEWING" then
		for i,v in pairs(paintFolder:GetDescendants()) do
			if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then
				v.Color = newColor
			end
		end
		for i,v in pairs(modsFolder:GetDescendants()) do
			if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then
				v.Color = newColor
			end
		end
	else
		local viewFolder = modsFolder:FindFirstChild(viewName)
		if not viewFolder then return end
		for i,v in pairs(viewFolder:GetDescendants()) do
			if v:IsA("BasePart") and (v.Name == "Paint" or v.Name == "WeldIgnorance") then
				v.Color = newColor
			end
		end
	end
end)