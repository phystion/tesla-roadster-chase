local CALIBRATION_ANIMATION = true
local NEEDLE_LOCKED = false

local TACHOMETER = {
	[0] = 62;
	[1000] = 88;
	[2000] = 114;
	[3000] = 140;
	[8000] = 270;
}

local SPEEDOMETER_UNITS = "KMH"
local SPEEDOMETER = {
	[0] = 67;
	[40] = 79;
	[80] = 108;
	[120] = 137;
	[320] = 282;
}

local BOOST_UNITS = "BAR"
local BOOST = {
	[-1.0] = -45;
	[-0.5] = 0;
	[0.0] = 45;
	[2.0] = 225;
}

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Car = script.Parent.Parent.Car.Value
local IsOn = script.Parent.Parent.IsOn
local _Tune = require(Car["ECT"])
local Values = script.Parent.Parent.Values

local Conversion_Units = {
	Studs = 1;
	MPH = (10/12) * (60/88);
	KMH = (10/12) * 1.09728;
	PSI = 1;
	BAR = 0.0689476;
	KPA = 6.89476;
}

function SortTable(GaugeTable)
	local NewGauge = {}
	for GaugeValue, RotationValue in pairs(GaugeTable) do
		local NewData = {Value = GaugeValue, Rotation = RotationValue}
		if #NewGauge == 0 then
			table.insert(NewGauge, NewData)
		else
			for Index, _ in ipairs(NewGauge) do
				if Index == 1 and NewData.Value < NewGauge[Index].Value then
					table.insert(NewGauge, Index, NewData)
					break
				end
				if NewGauge[Index+1] == nil or NewData.Value < NewGauge[Index+1].Value  then
					table.insert(NewGauge, Index+1, NewData)
					break
				end
			end
		end
	end
	return NewGauge
end

function AnimateCalibration(GaugeTable, Needle)
	local MinRot = GaugeTable[1].Rotation
	local MaxRot = GaugeTable[#GaugeTable].Rotation
	Needle.Rotation = MinRot
	local Info = TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, true)
	local Tween = TweenService:Create(Needle, Info, { Rotation = MaxRot })
	return Tween
end

function CalculateRotation(Value, GaugeTable)
	local MinValue = 0
	local MaxValue
	local StartRot
	local EndRot

	for Index, Data in ipairs(GaugeTable) do
		if GaugeTable[Index+1] == nil then
			MinValue = GaugeTable[Index-1].Value
			StartRot = GaugeTable[Index-1].Rotation
			MaxValue = Data.Value
			EndRot = Data.Rotation
			break
		end
		if Value >= Data.Value then
			MinValue = Data.Value
			StartRot = Data.Rotation
		else
			MaxValue = Data.Value
			EndRot = Data.Rotation
			break
		end
	end

	local Rotation = (Value - MinValue) / (MaxValue - MinValue) * (EndRot - StartRot) + StartRot
	if NEEDLE_LOCKED then
		local MinRot = GaugeTable[1].Rotation
		Rotation = math.clamp(Rotation, MinRot, EndRot)
	end
	return Rotation
end

function RPMChanged(Value)
	local Rotation = CalculateRotation(Value, TACHOMETER)
	script.Parent.RPM.Needle.Rotation = Rotation
	local gear = Values.Gear.Value == -1 and "R" or Values.Gear.Value == 0 and "N" or Values.Gear.Value
	script.Parent.Speedo.GearLabel.Text = gear
end

function VelocityChanged(Value)
	local Speed = Value.Magnitude * Conversion_Units[SPEEDOMETER_UNITS]
	local Rotation = CalculateRotation(Speed, SPEEDOMETER)
	script.Parent.Speedo.Needle.Rotation = Rotation
end

function BoostChanged()
	local _TCount = _Tune.Turbochargers
	local _T = 0
	if _TCount~=0 then _T = _Tune.T_Boost*_TCount end
	local tboost = (Values.BoostTurbo.Value * 1.2) - (_T/5)
	local sboost = (Values.BoostSuper.Value)
	local TotalBoost = (tboost + sboost) * Conversion_Units[BOOST_UNITS]
	local Rotation = CalculateRotation(TotalBoost, BOOST)
	script.Parent.Boost.Needle.Rotation = Rotation
end

function LightingChanged()
	local IsDay = Lighting.ClockTime >= 6 and Lighting.ClockTime <= 18
	for _, Child in pairs(script.Parent:GetChildren()) do
		if Child:IsA("Frame") and Child:FindFirstChild("Needle") then
			Child.Day.Visible = IsDay
			Child.Night.Visible = not IsDay
			Child.Needle.Day.Visible = IsDay
			Child.Needle.Night.Visible = not IsDay
		end
	end
end

function updatePBrake()
	script.Parent.RPM.HandbrakeIcon.ImageTransparency = (Values.PBrake.Value == true and 0 or 0.75)
end

function updateTCS()
	script.Parent.RPM.TCSIcon.ImageTransparency = (Values.TCS.Value == false and 0 or 0.75)
end

function UpdateGaugeColors(TargetColor)
	for _, Child in pairs(script.Parent:GetChildren()) do
		if Child:IsA("Frame") then
			for _, Img in pairs(Child:GetDescendants()) do
				if Img:IsA("ImageLabel") and Img.Name ~= "HandbrakeIcon" and Img.Name ~= "TCSIcon" or Img:IsA("ImageButton") then
					TweenService:Create(Img, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {ImageColor3 = TargetColor}):Play()
				end
			end
		end
	end
end

function CarPowerChanged(value)
	if value then
		UpdateGaugeColors(Color3.fromRGB(255,255,255))
		if CALIBRATION_ANIMATION then
			AnimateCalibration(TACHOMETER, script.Parent.RPM.Needle):Play()
			AnimateCalibration(SPEEDOMETER, script.Parent.Speedo.Needle):Play()
			AnimateCalibration(BOOST, script.Parent.Boost.Needle):Play()
		end
	else
		UpdateGaugeColors(Color3.fromRGB(100,100,100))
	end
end

function Init()
	TACHOMETER = SortTable(TACHOMETER)
	SPEEDOMETER = SortTable(SPEEDOMETER)
	BOOST = SortTable(BOOST)

	Values.RPM.Changed:Connect(RPMChanged)
	Values.Velocity.Changed:Connect(VelocityChanged)
	Values.Boost.Changed:Connect(BoostChanged)
	Lighting.Changed:Connect(LightingChanged)
	Values.PBrake.Changed:Connect(updatePBrake)
	Values.TCS.Changed:Connect(updateTCS)
	IsOn.Changed:Connect(CarPowerChanged)

	CarPowerChanged(IsOn.Value)
	LightingChanged()
end

Init()
