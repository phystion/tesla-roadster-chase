-- The GLIDER tab's art: ONE image a call to North & Co. Games (427251353), or its read-back (2026-11-28).
-- Usage (execute_luau, edit mode): return loadstring(HttpService:GetAsync(<this file's url>, true))()(mode, key, id?)
--   "dry"    decode the packed file and compare it with the local checksums; nothing is sent
--   "upload" the same checks, then ONE AssetService:CreateAssetAsync; never a second try; no write to the place
--   "verify" GetProductInfo(id) + the pixels read back against the checksums
-- Packed files and checksums: build/tools/pack_glider_art.py -> build/upload/glider_<key>.b64, glider_checksums.json.
return function(mode: string, key: string, id: number?, sumsFile: string?) -- (sumsFile: another checksums file under build/upload/, e.g. "apr_checksums.json")
	local HS = game:GetService("HttpService")
	local ES = game:GetService("EncodingService")
	local AS = game:GetService("AssetService")
	local MS = game:GetService("MarketplaceService")
	local GROUP = 427251353
	local BASE = "http://127.0.0.1:58761/"
	local e = HS:JSONDecode(HS:GetAsync(BASE .. "build/upload/" .. (sumsFile or "glider_checksums.json") .. "?t=" .. os.clock(), true))[key]
	if not e then
		return "STOPPED: no row " .. key
	end
	local function sums(buf: buffer): (number, number, number)
		local sa, sr, op = 0, 0, 0
		for i = 0, buffer.len(buf) - 1, 4 do
			local a = buffer.readu8(buf, i + 3)
			sa += a
			sr += buffer.readu8(buf, i) * a
			if a > 128 then
				op += 1
			end
		end
		return sa, sr, op
	end
	if mode == "verify" then
		local ok, info = pcall(function()
			return MS:GetProductInfo(id :: number, Enum.InfoType.Asset)
		end)
		local ok2, img = pcall(function()
			return AS:CreateEditableImageAsync(Content.fromAssetId(id :: number))
		end)
		if not ok or not ok2 or not img then
			return ("READBACK FAILED: info %s / image %s"):format(tostring(ok and "ok" or info), tostring(ok2 and "ok" or img))
		end
		local size = img.Size
		local sa, sr, op = sums(img:ReadPixelsBuffer(Vector2.zero, size))
		img:Destroy()
		local match = sa == e.sa and sr == e.sr and op == e.op and size.X == e.w and size.Y == e.h
		return ("%s %d: %s | name %s | type %s | creator %s %s (%s) | %dx%d"):format(key, id :: number, if match then "PIXELS MATCH" else "MISMATCH",
			tostring(info.Name), tostring(info.AssetTypeId), tostring(info.Creator and info.Creator.CreatorType),
			tostring(info.Creator and info.Creator.CreatorTargetId), tostring(info.Creator and info.Creator.Name), size.X, size.Y)
	end
	if game.CreatorType ~= Enum.CreatorType.Group or game.CreatorId ~= GROUP then
		return "STOPPED: this place is not the group's"
	end
	local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(HS:GetAsync(BASE .. e.file .. "?t=" .. os.clock(), true))), Enum.CompressionAlgorithm.Zstd)
	if buffer.len(raw) ~= e.w * e.h * 4 then
		return "STOPPED: size mismatch"
	end
	local sa, sr, op = sums(raw)
	if sa ~= e.sa or sr ~= e.sr or op ~= e.op then
		return "STOPPED: the packed pixels are not the local file's"
	end
	if mode ~= "upload" then
		return ("dry %s: %s, %dx%d, pixels equal the local file; nothing sent"):format(key, e.asset, e.w, e.h)
	end
	local size = Vector2.new(e.w, e.h)
	local img = AS:CreateEditableImage({ Size = size })
	img:WritePixelsBuffer(Vector2.zero, size, raw)
	local ok, result, newId = pcall(function()
		return AS:CreateAssetAsync(img, Enum.AssetType.Image, {
			Name = e.asset, Description = e.asset, CreatorId = GROUP, CreatorType = Enum.AssetCreatorType.Group,
		})
	end)
	img:Destroy()
	local good = ok and newId and result == Enum.CreateAssetResult.Success
	return ("%s: ok=%s result=%s id=%s%s"):format(key, tostring(ok), tostring(result), tostring(newId), if good then "" else " ANOMALY, STOPPED")
end
