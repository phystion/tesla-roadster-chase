--!strict
-- LookViewController: while you drive, the glam head on your dash shows your
-- friend's makeup as they paint it (the server forwards their look about once a
-- second). Redraws are spread over frames and only the newest look is drawn.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FaceCanvas = require(Shared.FaceCanvas)
local LookCodec = require(Shared.LookCodec)
local HeadData = require(Shared.HeadData)
local AccessoryKit = require(Shared.AccessoryKit)

local Store = require(script.Parent.Parent.UI.Store)

local LookViewController = {}

local canvas: any = nil
local canvasFor: MeshPart? = nil
local pending: any = nil
local drawing = false
local accModel: Model? = nil
local accKey = ""

local function myHead(): MeshPart?
	local car: Model? = Store.get("car")
	if not car or Store.get("role") ~= "Driver" then
		return nil
	end
	local model = car:FindFirstChild("GlamHead", true)
	return model and model:FindFirstChild("Head") :: MeshPart?
end

local function clear()
	if canvas then
		canvas:Destroy()
		canvas = nil
	end
	canvasFor = nil
	pending = nil
	if accModel then
		accModel:Destroy()
		accModel = nil
		accKey = ""
	end
end

local function drawPending()
	if drawing then
		return
	end
	drawing = true
	while pending do
		local look = pending
		pending = nil
		local hp = myHead()
		if not hp then
			break
		end
		if canvasFor ~= hp then
			if canvas then
				canvas:Destroy()
			end
			canvas = FaceCanvas.new(HeadData.paintBase(hp), HeadData.get(hp:GetAttribute("HeadId")))
			canvasFor = hp
		end
		if not canvas then
			break
		end
		canvas:setLook(look)
		canvas:redraw(500)
		hp.TextureContent = canvas:content()
		local key = table.concat(look.accessories or {}, ",")
		if key ~= accKey then
			if accModel then
				accModel:Destroy()
				accModel = nil
			end
			accKey = key
			if #(look.accessories or {}) > 0 then
				local m = AccessoryKit.build(look.accessories, hp, HeadData.get(hp:GetAttribute("HeadId")))
				m.Parent = workspace.CurrentCamera
				accModel = m
			end
		end
	end
	drawing = false
end

function LookViewController:Init() end

function LookViewController:Start()
	Net.listen("LookUpdate", function(userId, buf)
		local car: Model? = Store.get("car")
		if not car or car:GetAttribute("ArtistUserId") ~= userId then
			return
		end
		local look = LookCodec.decode(buf)
		if look then
			pending = look
			task.spawn(drawPending)
		end
	end)
	Store.observe("role", function(role)
		if role ~= "Driver" then
			clear()
		end
	end)
	RunService.RenderStepped:Connect(function()
		if accModel then
			local hp = myHead()
			if hp then
				AccessoryKit.follow(accModel, hp)
			else
				clear()
			end
		end
	end)
end

return LookViewController
