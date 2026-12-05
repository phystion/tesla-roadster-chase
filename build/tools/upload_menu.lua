-- Upload packed menu art (build/tools/pack_menu.py output) to North & Co. Games from Studio.
-- Usage (execute_luau): return loadstring(HttpService:GetAsync(<this file url>))()({
--   { key = "icon_x", name = "menu_x", asset = "NC_RE_Icon_x", desc = "..." }, ... })
-- Reads w/h from build/upload/menu_manifest.json. Records ids in workspace attribute MenuUploads
-- as it goes ("pending" before each call), skips keys already recorded, stops at the first
-- anomaly and never retries. Returns one line per item.
return function(items)
	local HS = game:GetService("HttpService")
	local ES = game:GetService("EncodingService")
	local AS = game:GetService("AssetService")
	local BASE = "http://127.0.0.1:58761/"
	local manifest = {}
	for _, e in HS:JSONDecode(HS:GetAsync(BASE .. "build/upload/menu_manifest.json", true)) do
		manifest[e.name] = e
	end
	local out = {}
	for _, it in items do
		local rec = HS:JSONDecode(workspace:GetAttribute("MenuUploads") or "{}")
		if rec[it.key] then
			table.insert(out, it.key .. " already: " .. tostring(rec[it.key]))
			continue
		end
		local e = manifest[it.name]
		if not e then
			table.insert(out, it.key .. ": not in manifest, STOPPED")
			break
		end
		local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(HS:GetAsync(BASE .. e.file, true))), Enum.CompressionAlgorithm.Zstd)
		local size = Vector2.new(e.w, e.h)
		if buffer.len(raw) ~= e.w * e.h * 4 then
			table.insert(out, it.key .. ": size mismatch, STOPPED")
			break
		end
		local img = AS:CreateEditableImage({ Size = size })
		img:WritePixelsBuffer(Vector2.zero, size, raw)
		rec[it.key] = "pending"
		workspace:SetAttribute("MenuUploads", HS:JSONEncode(rec))
		local ok, result, id = pcall(function()
			return AS:CreateAssetAsync(img, Enum.AssetType.Image, {
				Name = it.asset, Description = it.desc or it.asset, CreatorId = 427251353, CreatorType = Enum.AssetCreatorType.Group,
			})
		end)
		img:Destroy()
		rec = HS:JSONDecode(workspace:GetAttribute("MenuUploads") or "{}")
		rec[it.key] = if ok and id then id else ("error: " .. tostring(result) .. " / " .. tostring(id))
		workspace:SetAttribute("MenuUploads", HS:JSONEncode(rec))
		table.insert(out, it.key .. ": ok=" .. tostring(ok) .. " result=" .. tostring(result) .. " id=" .. tostring(id))
		if not (ok and id and result == Enum.CreateAssetResult.Success) then
			table.insert(out, "ANOMALY, STOPPED")
			break
		end
	end
	return table.concat(out, "\n")
end
