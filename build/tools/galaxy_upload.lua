-- build/tools/galaxy_upload.lua (model agent, 2026-10-21): upload ONE packed galaxy paint tile
-- (build/tools/pack_galaxy.py) to North & Co. Games as an Image. Edit mode, execute_luau:
--   return loadstring(HttpService:GetAsync(<this file url>, true))()("Violet")
-- Records the id in the workspace attribute GalaxyUploads ("pending" before the call), skips a key
-- already recorded, never retries; returns one line (STOP on any anomaly).
return function(key)
	local HS = game:GetService("HttpService")
	local ES = game:GetService("EncodingService")
	local AS = game:GetService("AssetService")
	local BASE = "http://127.0.0.1:58761/"
	local rec = HS:JSONDecode(workspace:GetAttribute("GalaxyUploads") or "{}")
	if rec[key] then
		return key .. " already: " .. tostring(rec[key])
	end
	local entry
	for _, e in HS:JSONDecode(HS:GetAsync(BASE .. "build/upload/galaxy_manifest.json", true)) do
		if e.key == key then entry = e end
	end
	if not entry then
		return "STOP: " .. key .. " not in galaxy_manifest.json"
	end
	local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(HS:GetAsync(BASE .. entry.file, true))), Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(entry.w, entry.h)
	if buffer.len(raw) ~= entry.w * entry.h * 4 then
		return "STOP: " .. key .. " size mismatch"
	end
	local img = AS:CreateEditableImage({ Size = size })
	img:WritePixelsBuffer(Vector2.zero, size, raw)
	rec[key] = "pending"
	workspace:SetAttribute("GalaxyUploads", HS:JSONEncode(rec))
	local ok, result, id = pcall(function()
		return AS:CreateAssetAsync(img, Enum.AssetType.Image, {
			Name = "NC_TRL_Galaxy_" .. key,
			Description = "Tesla Roadster Chase: Galaxy " .. key .. " paint tile",
			CreatorId = 427251353,
			CreatorType = Enum.AssetCreatorType.Group,
		})
	end)
	img:Destroy()
	rec = HS:JSONDecode(workspace:GetAttribute("GalaxyUploads") or "{}")
	rec[key] = if ok and id then id else ("error: " .. tostring(result) .. " / " .. tostring(id))
	workspace:SetAttribute("GalaxyUploads", HS:JSONEncode(rec))
	if not (ok and id and result == Enum.CreateAssetResult.Success) then
		return "STOP (anomaly): " .. key .. " ok=" .. tostring(ok) .. " result=" .. tostring(result) .. " id=" .. tostring(id)
	end
	return key .. ": uploaded id " .. tostring(id)
end
