local car = script.Parent.Car.Value

while wait() do
	if script.Parent.IsOn.Value == true then
		car.Misc.Exhaust.Hinge.Vib.CurrentAngle = math.min((2/script.Parent.Values.RPM.Value), 0.025)
		wait()
		car.Misc.Exhaust.Hinge.Vib.CurrentAngle = math.max(-(2/script.Parent.Values.RPM.Value), -0.025)
	else
		car.Misc.Exhaust.Hinge.Vib.CurrentAngle = 0
	end
end