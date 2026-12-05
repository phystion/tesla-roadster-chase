local Tune = {}
local _MainTune = require(script.Parent)

Tune.Engine = _MainTune.Engine		

Tune.Torque = 427
Tune.Redline = _MainTune.Redline
Tune.IdleRPM = _MainTune.IdleRPM
Tune.StartRPM = _MainTune.IgnitionRPM
Tune.StartRPMAccel = _MainTune.IgnitionAccel

Tune.ShiftRPM = _MainTune.ShiftRPM
Tune.PeakRPM = Tune.ShiftRPM

Tune.ValveSprings = 9.5
Tune.ValveFloatSharpness = 3.7

Tune.VVLSharpness = .98
Tune.VVLTime = 5.4
Tune.VVLValue = 0.14

Tune.HighPerf = -.8
Tune.LowPerf = .5
Tune.LowPerfSpread = 0.6

Tune.ExhaustPressure = 1.1
Tune.HorsepowerLimit = 200

Tune.Electric = _MainTune.Electric

Tune.E_Torque = _MainTune.E_Torque
Tune.E_Redline = _MainTune.E_Redline
Tune.E_DropSlope = 0.114
Tune.E_TorqueDropRPM = _MainTune.E_TransitionRPM
Tune.E_TorqueDropCurve = 6.55	
Tune.E_TorqueDropSpread = 0.767		

Tune.Turbochargers = _MainTune.Turbochargers

Tune.T_Boost = _MainTune.T_Boost
Tune.T_ExPressFactor = 10.8
Tune.T_ExPressInf = 2.7
Tune.T_SpoolTimeOffset = 0.01
Tune.T_Efficiency = 0.06
Tune.T_WGMaxPress = 2.9
Tune.T_SpoolFactor = 1.94  
Tune.T_MinBoost = 0
Tune.T_SpoolIncrease = .7
Tune.T_SpoolDecrease = 0.95

Tune.Superchargers = _MainTune.Superchargers

Tune.S_Boost = _MainTune.S_Boost
Tune.S_HighPerf = 1.23
Tune.S_StartBoost = 8
Tune.S_Efficiency = 0.08
Tune.S_Sensitivity = 0.08

Tune.Roughness = 5

local engine = {}

local _Boost = 0
local _TBoost = 0
local _SBoost = 0

local _HP = 0
local _TQ = 0
local _NH = 0
local _NT = 0
local _EH = 0
local _ET = 0
local _TH = 0
local _TT = 0
local _SH = 0
local _ST = 0
local _BH = 0
local _BT = 0

local boolToNum = {[true] = 1, [false] = 0}

local _TBoostGoal = 0
local _SuperSpoolValue = 0
local min = math.min
local max = math.max

local N = boolToNum[Tune.Engine]
local N1 = Tune.Torque
local N2 = Tune.Redline
local N3 = Tune.IdleRPM
local N4 = Tune.ValveSprings
local N5 = Tune.ValveFloatSharpness
local N6 = Tune.VVLSharpness
local N7 = Tune.VVLTime
local N8 = Tune.VVLValue
local N9 = Tune.HighPerf
local N11 = Tune.LowPerf
local N10 = Tune.LowPerfSpread
local N12 = Tune.ExhaustPressure
local N13 = Tune.HorsepowerLimit

local E = boolToNum[Tune.Electric]
local E1 = Tune.E_Torque
local E2 = Tune.E_Redline
local E3 = Tune.E_DropSlope
local E4 = Tune.E_TorqueDropRPM
local E5 = Tune.E_TorqueDropCurve
local E6 = Tune.E_TorqueDropSpread

local T = Tune.Turbochargers
local T1 = Tune.T_Boost
local T2 = Tune.T_ExPressFactor
local T3 = Tune.T_ExPressInf
local T4 = Tune.T_SpoolTimeOffset
local T5 = Tune.T_Efficiency
local T6 = Tune.T_WGMaxPress
local T7 = Tune.T_SpoolFactor
local T8 = Tune.T_MinBoost

local S = Tune.Superchargers
local S1 = Tune.S_Boost
local S2 = Tune.S_HighPerf
local S3 = Tune.S_StartBoost
local S4 = Tune.S_Efficiency

engine.run = function(env, dt)
	local _RPM = env._RPM
	local _GThrot = env._GThrot
	local _IsOn = env._IsOn
	local _CGear = env._CGear

	if _GThrot > _SuperSpoolValue and Tune.Engine and Tune.Superchargers > 0 then
		_SuperSpoolValue = min(_SuperSpoolValue + Tune.S_Sensitivity, _GThrot)
	else
		_SuperSpoolValue = max(_SuperSpoolValue - Tune.S_Sensitivity, _GThrot)
	end

	local C1 = _SuperSpoolValue

	local x = _RPM/1000
	if Tune.Engine then
		_NT = 100*(N*max(N1/100-(N5^(x-N4)+N10^(x-N11))+(N9/10*x+max(-(1-N6)^(x-N7)+N8,0))+(math.clamp(Tune.Roughness*math.sin(250*x*tick())/math.max(100*x,1), -Tune.Roughness, Tune.Roughness)),0))*(_RPM<10 and 0 or 1)
		_NH = (_NT*x/(5252/1000))
		if Tune.Turbochargers~=0 then
			local minBoost = T8 / 100 * T1 * T
			if not _IsOn then minBoost = 0 end
			_TBoostGoal = math.max(_GThrot^Tune.T_SpoolFactor * min(max((max(N12*(_NH/100)-T4,0)^T2)+(T3*(N12*(_NH/100))),0),T*(T1+max(N12*(_NH/100)-T6,0))), minBoost)

			if _TBoostGoal > _TBoost then
				_TBoost = math.max(math.min(_TBoost + Tune.T_SpoolIncrease * _GThrot, _TBoostGoal), minBoost)
			elseif _TBoost > _TBoostGoal then
				_TBoost = math.max(math.max(_TBoost * Tune.T_SpoolDecrease, _TBoostGoal), minBoost)
			end

			_TT = max(100*T5*_TBoost,0)
			_TH = (_TT*x/(5252/1000))
		else
			_TH,_TT = 0,0
		end
		if Tune.Superchargers~=0 then
			_SBoost = C1*S*max((S1/10)*x-S2^x+S3,0)
			_ST = 100*(S4*_SBoost)
			_SH = (_ST*x/(5252/1000))
		else
			_SH,_ST = 0,0
		end
		_BH = _TH+_SH
		_BT = _TT+_ST
	else
		_NH,_NT = 0,0
		_TH,_TT = 0,0
		_SH,_ST = 0,0
		_BH,_BT = 0,0
	end

	if Tune.Electric and _CGear~=0 then
		_ET = max(100*(E*(E1/100-max(E3*x-E3*(E4/1000),0)+E5*min(E6^(x-E4/1000)-1,0))),0)
		_EH = (_ET*x/(5252/1000))
	else
		_EH,_ET = 0,0
	end

	_TQ = math.clamp(min(_NT + _BT + _ET,N13>0 and N13*(5252/1000/x) or math.huge), 0, 1e6)
	_HP = _TQ*x/(5252/1000)

	engine._Boost = _Boost
	engine._TBoost = _TBoost
	engine._SBoost = _SBoost

	engine._HP = _HP
	engine._TQ = _TQ
	engine._NH = _NH
	engine._NT = _NT
	engine._EH = _EH
	engine._ET = _ET
	engine._TH = _TH
	engine._TT = _TT
	engine._SH = _SH
	engine._ST = _ST
	engine._BH = _BH
	engine._BT = _BT
end

return engine
