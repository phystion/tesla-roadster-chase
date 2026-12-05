-- Verify uploaded images (ART agent, 2026-10-21): creator + type from GetProductInfo, and the pixels
-- read back as an EditableImage must match the local checksums (build/upload/cardart_checksums.json:
-- name -> { sum alpha, sum red x alpha, opaque count, w, h }).
-- Usage (execute_luau): return loadstring(HttpService:GetAsync(<this url>))()({ { name = "glow_base", id = 123 }, ... })
return function(list)
	local HS = game:GetService("HttpService")
	local AS = game:GetService("AssetService")
	local MS = game:GetService("MarketplaceService")
	local sums = HS:JSONDecode(HS:GetAsync("http://127.0.0.1:58761/build/upload/cardart_checksums.json", true))
	local out = {}
	for _, e in list do
		local want = sums[e.name]
		local ok, info = pcall(function()
			return MS:GetProductInfo(e.id, Enum.InfoType.Asset)
		end)
		local creator = ok and info and info.Creator and info.Creator.CreatorTargetId or "?"
		local name = ok and info and info.Name or "?"
		local ok2, img = pcall(function()
			return AS:CreateEditableImageAsync(Content.fromAssetId(e.id))
		end)
		if not ok2 or not img then
			table.insert(out, ("%s %d: READBACK FAILED %s (creator %s, name %s)"):format(e.name, e.id, tostring(img), tostring(creator), tostring(name)))
			continue
		end
		local size = img.Size
		local buf = img:ReadPixelsBuffer(Vector2.zero, size)
		img:Destroy()
		local sa, sr, op = 0, 0, 0
		for i = 0, buffer.len(buf) - 1, 4 do
			local a = buffer.readu8(buf, i + 3)
			sa += a
			sr += buffer.readu8(buf, i) * a
			if a > 128 then
				op += 1
			end
		end
		local match = want and sa == want[1] and sr == want[2] and op == want[3] and size.X == want[4] and size.Y == want[5]
		table.insert(out, ("%s %d: %s | creator %s (%s) type %s | %dx%d"):format(e.name, e.id, if match then "PIXELS MATCH" else "MISMATCH",
			tostring(creator), tostring(name), tostring(ok and info and info.AssetTypeId), size.X, size.Y))
	end
	return table.concat(out, "\n")
end
