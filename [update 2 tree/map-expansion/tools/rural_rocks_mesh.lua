-- rural_rocks_mesh.lua (coordinator, 2026-11-24). User, playing: "theres a lot of random just parts in random
-- fields/randomly fix that". Map.MXLand.Rural.Rocks was 355 plain BLOCK Parts (68_rural_places.lua `rocks`): boxes
-- lying in fields. This swaps each for a rock MESH of the vetted Toolbox pack kept in ServerStorage.ToolboxProps.Rocks
-- (asset 2128776869 "Low Poly Rock Pack [FREE]" by FracturedSkies: 10 MeshParts, 750 triangles in all, ZERO scripts by
-- the scan of the loaded model), same place, same footprint, same material / colour / tags / attributes.
--   _G.RR_MODE = "apply"  every Block "Rock" under Rural.Rocks -> a mesh rock; the box is kept in
--                         ServerStorage.MXRemoved.RuralRocks (attribute RockIndex pairs them)
--                "undo"   the mesh rocks destroyed, the boxes back
--                "check"  counts only
-- RUN "apply" AGAIN AFTER ANY 68_rural_places.lua "apply" (that builder lays boxes).
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local MODE = _G.RR_MODE
_G.RR_MODE = nil
local Rocks = workspace.Map.MXLand.Rural.Rocks
local pack = SS.ToolboxProps:FindFirstChild("Rocks")
local removed = SS:FindFirstChild("MXRemoved")
local keep = removed and removed:FindFirstChild("RuralRocks")
local GROW = 1.18 -- a rock fills less of its box than a box does

local function count()
	local boxes, meshes = 0, 0
	for _, p in Rocks:GetChildren() do
		if p:IsA("MeshPart") then
			meshes += 1
		elseif p:IsA("Part") then
			boxes += 1
		end
	end
	return boxes, meshes
end

if MODE == "check" then
	local b, m = count()
	return string.format("Rural.Rocks: %d boxes, %d mesh rocks; kept boxes %d; pack %s", b, m, keep and #keep:GetChildren() or 0, pack and (#pack:GetChildren() .. " meshes") or "MISSING")
elseif MODE == "apply" then
	if not pack then
		return "no ServerStorage.ToolboxProps.Rocks: nothing done"
	end
	local kinds = {}
	for _, c in pack:GetChildren() do
		if c:IsA("MeshPart") then
			table.insert(kinds, c)
		end
	end
	table.sort(kinds, function(a, b)
		return a.Name < b.Name
	end)
	if #kinds == 0 then
		return "the pack holds no MeshPart: nothing done"
	end
	if not keep then
		keep = Instance.new("Folder")
		keep.Name = "RuralRocks"
		keep.Parent = removed
	end
	CHS:SetWaypoint("Rural rocks to meshes (before)")
	local rng = Random.new(20261124)
	local n = 0
	for _, box in Rocks:GetChildren() do
		if not (box:IsA("Part") and box.Shape == Enum.PartType.Block) then
			continue
		end
		n += 1
		local src = kinds[rng:NextInteger(1, #kinds)]
		local rock = src:Clone()
		rock.Name = box.Name
		-- the mesh's own proportions squeezed into the box's (a flat box gives a flat rock), a little larger
		rock.Size = box.Size * GROW
		rock.CFrame = box.CFrame * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.new(0, -box.Size.Y * 0.06, 0)
		rock.Material, rock.Color = box.Material, box.Color
		rock.Anchored, rock.CanCollide, rock.CanQuery, rock.CanTouch = box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch
		rock.CastShadow = box.CastShadow
		rock.CollisionGroup = box.CollisionGroup
		for k, v in box:GetAttributes() do
			rock:SetAttribute(k, v)
		end
		for _, t in CS:GetTags(box) do
			CS:AddTag(rock, t)
		end
		rock:SetAttribute("RockIndex", n)
		rock:SetAttribute("RockKind", src.Name)
		box:SetAttribute("RockIndex", n)
		rock.Parent = Rocks
		box.Parent = keep
	end
	CHS:SetWaypoint("Rural rocks to meshes (coordinator)")
	local b, m = count()
	return string.format("apply: %d boxes swapped; Rural.Rocks now %d boxes, %d mesh rocks; kept %d", n, b, m, #keep:GetChildren())
elseif MODE == "undo" then
	if not keep then
		return "nothing kept: nothing done"
	end
	CHS:SetWaypoint("Rural rocks back to boxes (before)")
	local gone, back = 0, 0
	for _, p in Rocks:GetChildren() do
		if p:IsA("MeshPart") and p:GetAttribute("RockIndex") ~= nil then
			p:Destroy()
			gone += 1
		end
	end
	for _, box in keep:GetChildren() do
		box.Parent = Rocks
		back += 1
	end
	keep:Destroy()
	CHS:SetWaypoint("Rural rocks back to boxes (coordinator)")
	return string.format("undo: %d mesh rocks removed, %d boxes back", gone, back)
end
return "rural_rocks_mesh: set _G.RR_MODE = \"apply\" | \"undo\" | \"check\": nothing done"
