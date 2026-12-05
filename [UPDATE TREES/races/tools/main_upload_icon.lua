-- Upload ONE packed HUD icon ([UPDATE TREES/races/upload/<key>.b64 from main_pack_icons.py) to North & Co. Games
-- (group 427251353) and read it back. One icon per call; never retries; writes nothing into the place.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/main_upload_icon.lua", true))()(
--       { key = "helmet", asset = "NC_TRC_Icon_Helmet" })
-- opts.verify = <id>: only read an uploaded id back (GetProductInfo + pixel sums against <key>.json).
local HS = game:GetService("HttpService")
local ES = game:GetService("EncodingService")
local AS = game:GetService("AssetService")
local MPS = game:GetService("MarketplaceService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/upload/"
local GROUP = 427251353

local function readBack(id: number, info: any): string
	local okI, pinfo = pcall(function()
		return MPS:GetProductInfo(id)
	end)
	local line = "info " .. (if okI then ("type " .. tostring(pinfo.AssetTypeId) .. ", creator " .. tostring(pinfo.Creator and pinfo.Creator.CreatorType) .. " " .. tostring(pinfo.Creator and pinfo.Creator.CreatorTargetId) .. ", name " .. tostring(pinfo.Name)) else ("failed " .. tostring(pinfo)))
	local okE, img = pcall(function()
		return AS:CreateEditableImageAsync(Content.fromAssetId(id))
	end)
	if not okE or not img then
		return line .. "; pixels: not readable yet (" .. tostring(img) .. ")"
	end
	local size = img.Size
	local buf = img:ReadPixelsBuffer(Vector2.zero, size)
	img:Destroy()
	local sumA, sumRA, opaque = 0, 0, 0
	for i = 0, buffer.len(buf) - 4, 4 do
		local r, a = buffer.readu8(buf, i), buffer.readu8(buf, i + 3)
		sumA += a
		sumRA += r * a
		if a >= 250 then
			opaque += 1
		end
	end
	local same = size.X == info.w and size.Y == info.h and sumA == info.sum_a and sumRA == info.sum_ra and opaque == info.opaque
	return line .. string.format("; pixels %dx%d sum_a %d (%d) sum_ra %d (%d) opaque %d (%d) %s", size.X, size.Y, sumA, info.sum_a, sumRA, info.sum_ra, opaque, info.opaque, if same then "MATCH" else "DIFFER")
end

return function(opts: any)
	local key = assert(opts.key, "key")
	local info = HS:JSONDecode(HS:GetAsync(BASE .. key .. ".json", true))
	if opts.verify then
		return key .. " " .. tostring(opts.verify) .. ": " .. readBack(opts.verify, info)
	end
	local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(HS:GetAsync(BASE .. key .. ".b64", true))), Enum.CompressionAlgorithm.Zstd)
	if buffer.len(raw) ~= info.w * info.h * 4 then
		return key .. ": size mismatch, nothing uploaded"
	end
	local size = Vector2.new(info.w, info.h)
	local img = AS:CreateEditableImage({ Size = size })
	img:WritePixelsBuffer(Vector2.zero, size, raw)
	local ok, result, id = pcall(function()
		return AS:CreateAssetAsync(img, Enum.AssetType.Image, {
			Name = opts.asset, Description = opts.description or "Tesla Roadster Chase HUD icon", CreatorId = GROUP, CreatorType = Enum.AssetCreatorType.Group,
		})
	end)
	img:Destroy()
	local line = key .. ": ok=" .. tostring(ok) .. " result=" .. tostring(result) .. " id=" .. tostring(id)
	if not (ok and id and result == Enum.CreateAssetResult.Success) then
		return line .. "\nANOMALY: stop all uploads and ask the user to check their Roblox account"
	end
	task.wait(2)
	return line .. "\n" .. readBack(id, info)
end
