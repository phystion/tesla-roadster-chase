--!strict
-- RaceFadeController (main session, races local copy 2026-11-06): the racer's screen fades to black and back around
-- every race respawn (user: "for races as soon as someone veers off of path either by falling or driving somewhere
-- else have the players screen fade black and fade back to correct position").
--   "fade"    (server, Flow.respawn: off the route, a fall, a catch pad, RESET CAR / TELEPORT TO ROAD, death...)
--             -> black over Respawn.FadeOut (the server moves the car once it's black)
--   "respawn" -> hold black Respawn.Settle s (the car lands, the track streams in), then back over Respawn.FadeIn
--   never black longer than Respawn.MaxBlack, and back at once when the race ends for me (RaceState gone / "end").
-- Messages come through RaceController.on (every "Race" remote message is emitted there). Numbers: RaceConfig.Respawn.
-- One full-screen Frame in its own ScreenGui above every game UI (DisplayOrder 95, ScreenInsets None, over the top bar).
-- "fade" with reason "skip" (server agent, 2026-11-06: a checkpoint missed, user "if someone goes past a checkpoint and then
-- the next one too teleport them back"): "MISSED CHECKPOINT" centred on the black, white, the display font, one line,
-- fading in and out with the cover.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local RaceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("RaceConfig"))

local RaceFadeController = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local cover: Frame? = nil
local note: TextLabel? = nil -- "MISSED CHECKPOINT"
local noteOn = false -- this fade shows it
local tween: Tween? = nil
local blackAt = 0 -- os.clock() when this fade went black (or started to)
local token = 0 -- each fade's number: an old timer never undoes a newer fade

local function ensure(): Frame
	if cover and cover.Parent then
		return cover
	end
	local g = Instance.new("ScreenGui")
	g.Name = "RaceFade"
	g.DisplayOrder = 95
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.ResetOnSpawn = false
	g.Enabled = false
	local f = Instance.new("Frame")
	f.Name = "Black"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Active = false -- never takes a tap: the race keeps its controls
	f.Parent = g
	local t = Instance.new("TextLabel")
	t.Name = "Missed"
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(0.9, 0.09)
	t.Font = Enum.Font.Michroma -- UIKit.F.display
	t.Text = "MISSED CHECKPOINT"
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	t.TextWrapped = false
	t.TextTransparency = 1
	t.Visible = false
	local tsc = Instance.new("UITextSizeConstraint")
	tsc.MaxTextSize = 44
	tsc.MinTextSize = 12
	tsc.Parent = t
	t.Parent = f
	g.Parent = player:WaitForChild("PlayerGui")
	gui, cover, note = g, f, t
	return f
end

local function to(alpha: number, seconds: number, style: Enum.EasingStyle)
	local f = ensure()
	if tween then
		tween:Cancel()
		tween = nil
	end
	if gui then
		gui.Enabled = true
	end
	local textAlpha = if noteOn then alpha else 1
	if note then
		note.Visible = noteOn or note.TextTransparency < 1
	end
	if seconds <= 0 then
		f.BackgroundTransparency = alpha
		if note then
			note.TextTransparency = textAlpha
		end
	else
		local info = TweenInfo.new(seconds, style, Enum.EasingDirection.Out)
		tween = TweenService:Create(f, info, { BackgroundTransparency = alpha })
		tween:Play()
		if note then
			TweenService:Create(note, info, { TextTransparency = textAlpha }):Play()
		end
	end
end

-- back to the race (now or after hold s); hides the gui once clear
local function clear(hold: number)
	token += 1
	local mine = token
	local R = RaceConfig.Respawn
	local function go()
		if mine ~= token then
			return
		end
		noteOn = false
		to(1, R.FadeIn, Enum.EasingStyle.Sine)
		task.delay(R.FadeIn + 0.05, function()
			if mine == token and gui and cover and cover.BackgroundTransparency >= 0.999 then
				gui.Enabled = false
				if note then
					note.Visible = false
				end
			end
		end)
	end
	if hold > 0 then
		task.delay(hold, go)
	else
		go()
	end
end

function RaceFadeController.fadeOut(seconds: number?, reason: string?)
	noteOn = reason == "skip"
	token += 1
	local mine = token
	local R = RaceConfig.Respawn
	blackAt = os.clock()
	to(0, seconds or R.FadeOut, Enum.EasingStyle.Quad)
	-- a lost "respawn" (or a race that ended meanwhile) never leaves the screen black
	task.delay(R.MaxBlack, function()
		if mine == token then
			clear(0)
		end
	end)
end

function RaceFadeController.fadeIn()
	local R = RaceConfig.Respawn
	-- the car only moves once the screen is black: if "respawn" beats the end of the fade-out, wait for it first
	local left = math.max(0, (R.FadeOut - (os.clock() - blackAt)))
	clear(left + R.Settle)
end

-- (checks) the cover's state (missed = the MISSED CHECKPOINT line's opacity)
function RaceFadeController.state(): { black: number, on: boolean, missed: number }
	return {
		black = if cover then 1 - cover.BackgroundTransparency else 0,
		on = gui ~= nil and gui.Enabled,
		missed = if note and note.Visible then 1 - note.TextTransparency else 0,
	}
end

function RaceFadeController:Init() end

function RaceFadeController:Start()
	local ok, RaceController = pcall(function()
		return require(script.Parent:WaitForChild("RaceController", 30) :: any)
	end)
	if not ok or type(RaceController) ~= "table" or not RaceController.on then
		warn("[RaceFadeController] RaceController not found:", RaceController)
		return
	end
	RaceController.on(function(kind: string, data: any)
		if kind == "fade" then
			local out = if type(data) == "table" then tonumber(data.out) else nil
			local reason = if type(data) == "table" and type(data.reason) == "string" then data.reason else nil
			RaceFadeController.fadeOut(out, reason)
		elseif kind == "respawn" then
			RaceFadeController.fadeIn()
		elseif kind == "end" then
			clear(0)
		end
	end)
	-- out of the race (left, DNF home, race over) while black: back at once
	player:GetAttributeChangedSignal("RaceState"):Connect(function()
		if player:GetAttribute("RaceState") == nil and cover and cover.BackgroundTransparency < 1 then
			clear(0)
		end
	end)
end

return RaceFadeController
