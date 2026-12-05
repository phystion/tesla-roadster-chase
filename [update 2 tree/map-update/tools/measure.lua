-- map-update/tools/measure.lua: READ ONLY. Counts of the copy for the before / after table.
-- Returns a JSON string. _G.MU_MeasureDetail = true adds per-folder rows of workspace.Map.
local HttpService = game:GetService("HttpService")
local function census(root: Instance)
	local c = { instances = 0, baseparts = 0, meshparts = 0, parts = 0, wedges = 0, unions = 0, lights = 0, shadowLights = 0,
		surfaceguis = 0, guiobjects = 0, models = 0, scripts = 0, attachments = 0, emitters = 0, decals = 0 }
	for _, d in root:GetDescendants() do
		c.instances += 1
		if d:IsA("BasePart") then
			c.baseparts += 1
			if d:IsA("MeshPart") then
				c.meshparts += 1
			elseif d:IsA("WedgePart") or d:IsA("CornerWedgePart") then
				c.wedges += 1
			elseif d:IsA("UnionOperation") then
				c.unions += 1
			elseif d:IsA("Part") then
				c.parts += 1
			end
		elseif d:IsA("Light") then
			c.lights += 1
			if d.Shadows then
				c.shadowLights += 1
			end
		elseif d:IsA("SurfaceGui") then
			c.surfaceguis += 1
		elseif d:IsA("GuiObject") then
			c.guiobjects += 1
		elseif d:IsA("Model") then
			c.models += 1
		elseif d:IsA("LuaSourceContainer") then
			c.scripts += 1
		elseif d:IsA("Attachment") then
			c.attachments += 1
		elseif d:IsA("ParticleEmitter") then
			c.emitters += 1
		elseif d:IsA("Decal") then
			c.decals += 1
		end
	end
	return c
end

local out = { place = game.Name, time = os.date("!%Y-%m-%dT%H:%M:%SZ") }
out.workspace = census(workspace)
out.map = census(workspace.Map)
out.serverStorage = census(game:GetService("ServerStorage"))
out.replicatedStorage = census(game:GetService("ReplicatedStorage"))
out.lighting = census(game:GetService("Lighting"))
local ok, cells = pcall(function()
	return workspace.Terrain:CountCells()
end)
out.terrainCells = if ok then cells else tostring(cells)
local ext = workspace.Terrain.MaxExtents
out.terrainExtents = { ext.Min.X * 4, ext.Min.Y * 4, ext.Min.Z * 4, ext.Max.X * 4, ext.Max.Y * 4, ext.Max.Z * 4 }
local persistent, pInst = 0, 0
for _, d in workspace:GetDescendants() do
	if d:IsA("Model") and d.ModelStreamingMode == Enum.ModelStreamingMode.Persistent then
		persistent += 1
		pInst += #d:GetDescendants() + 1
	end
end
out.persistentModels, out.persistentInstances = persistent, pInst
out.streaming = {
	enabled = workspace.StreamingEnabled, min = workspace.StreamingMinRadius, target = workspace.StreamingTargetRadius,
	out = workspace.StreamOutBehavior.Name, integrity = workspace.StreamingIntegrityMode.Name,
}
if _G.MU_MeasureDetail then
	out.folders = {}
	for _, c in workspace.Map:GetChildren() do
		local cc = census(c)
		out.folders[c.Name] = { cc.instances, cc.baseparts, cc.lights, cc.surfaceguis }
		if c.Name == "Roads" or c.Name == "Expansion" then
			for _, s in c:GetChildren() do
				local sc = census(s)
				out.folders[c.Name .. "." .. s.Name] = { sc.instances, sc.baseparts, sc.lights, sc.surfaceguis }
			end
		end
	end
end
return HttpService:JSONEncode(out)
