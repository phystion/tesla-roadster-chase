-- Uploads ONE of the new moving paints' images (tools\admin_paints.py, packed by tools\paints_pack.py into admin-abuse\upload_paints\) to North &
-- Co. Games (group 427251353) as an Image, from a Studio in edit mode. Never retries: it marks the key "pending" (in _G for this Studio session,
-- so nothing is written into the place) before the call and refuses a key already marked, so a call that dies halfway can't upload twice. Run:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/paints_upload.lua", true))()("shieldTile")
-- -> one line; "STOP" on anything unexpected (then the user checks their Roblox account before anything else is uploaded).
return function(key)
	local HS = game:GetService("HttpService")
	local ES = game:GetService("EncodingService")
	local AS = game:GetService("AssetService")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/"
	_G.AdminPaintUploads = _G.AdminPaintUploads or {}
	local rec = _G.AdminPaintUploads
	if rec[key] then
		return key .. " already: " .. tostring(rec[key])
	end
	local entry
	for _, e in HS:JSONDecode(HS:GetAsync(BASE .. "upload_paints/manifest.json", true)) do
		if e.key == key then
			entry = e
		end
	end
	if not entry then
		return "STOP: " .. tostring(key) .. " not in upload_paints/manifest.json"
	end
	local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(HS:GetAsync(BASE .. entry.file, true))), Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(entry.w, entry.h)
	if buffer.len(raw) ~= entry.w * entry.h * 4 then
		return "STOP: " .. key .. " size mismatch"
	end
	local img = AS:CreateEditableImage({ Size = size })
	img:WritePixelsBuffer(Vector2.zero, size, raw)
	rec[key] = "pending"
	local ok, result, id = pcall(function()
		return AS:CreateAssetAsync(img, Enum.AssetType.Image, {
			Name = entry.name,
			Description = entry.description,
			CreatorId = 427251353,
			CreatorType = Enum.AssetCreatorType.Group,
		})
	end)
	img:Destroy()
	rec[key] = if ok and id then id else ("error: " .. tostring(result) .. " / " .. tostring(id))
	if not (ok and id and result == Enum.CreateAssetResult.Success) then
		return "STOP (anomaly): " .. key .. " ok=" .. tostring(ok) .. " result=" .. tostring(result) .. " id=" .. tostring(id)
	end
	return key .. ": uploaded id " .. tostring(id)
end
