-- Toolbox model scan, READ-ONLY: the asset is loaded unparented, looked through and destroyed. Nothing enters the place.
-- Set _G.CAR_SCAN = { id =, parts = true | false } first. Reports: class counts, every script with the backdoor patterns it
-- matches, instances carrying attributes or tags, welds reaching outside the model, and (parts = true) every visible part.
local cfg = _G.CAR_SCAN
assert(type(cfg) == "table" and cfg.id, "set _G.CAR_SCAN")
local PATTERNS = {
	"require%s*%(%s*%d", "loadstring", "getfenv", "setfenv", "HttpService", "MarketplaceService", "InsertService", "TeleportService",
	"MessagingService", "DataStore", "JobId", "NumberPose", "%.Source%s*=", "Chatted", "PostAsync", "GetAsync", "RequestAsync",
	"LoadAsset", "GetProductInfo", "%.Description", "string%.reverse", "\\%d%d%d", "webhook", "discord", "PromptPurchase",
	"PromptGamePass", "Kick%(", "Instance%.new%(%s*[\"']Script", ":[Cc]lone%(%)%.Parent%s*=%s*workspace",
}
local objs = game:GetObjects("rbxassetid://" .. cfg.id)
local out = { top = {}, classes = {}, scripts = {}, marked = {}, outside = {}, parts = {}, names = {} }
local function path(i, root)
	local t = {}
	while i and i ~= root.Parent do
		table.insert(t, 1, i.Name)
		i = i.Parent
	end
	return table.concat(t, "/")
end
for _, o in objs do
	out.top[#out.top + 1] = o.ClassName .. " " .. o.Name
	for _, d in o:GetDescendants() do
		out.classes[d.ClassName] = (out.classes[d.ClassName] or 0) + 1
		if next(d:GetAttributes()) or #d:GetTags() > 0 then out.marked[#out.marked + 1] = path(d, o) end
		if d:IsA("LuaSourceContainer") then
			local hits = {}
			for _, p in PATTERNS do
				if string.find(d.Source, p) then hits[#hits + 1] = p end
			end
			out.scripts[#out.scripts + 1] = { path = path(d, o), class = d.ClassName, len = #d.Source, hits = hits }
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			if (d.Part0 and not d.Part0:IsDescendantOf(o)) or (d.Part1 and not d.Part1:IsDescendantOf(o)) then
				out.outside[#out.outside + 1] = path(d, o)
			end
		elseif d:IsA("BasePart") and d.Transparency < 1 then
			out.names[d.Name] = (out.names[d.Name] or 0) + 1
			if cfg.parts then
				out.parts[#out.parts + 1] = string.format("%s | %s | %.1f %.1f %.1f | %s | %d,%d,%d | t%.2f | %s", path(d.Parent, o), d.ClassName .. " " .. d.Name,
					d.Size.X, d.Size.Y, d.Size.Z, d.Material.Name, d.Color.R * 255, d.Color.G * 255, d.Color.B * 255, d.Transparency,
					d:IsA("MeshPart") and (d.MeshId .. " " .. d.TextureID) or "")
			end
		end
	end
	o:Destroy()
end
return out
