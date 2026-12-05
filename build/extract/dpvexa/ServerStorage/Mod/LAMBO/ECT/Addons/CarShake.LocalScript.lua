local car = script.Parent.Car.Value

game["Run Service"].RenderStepped:connect(function()
	local Drop = 3 - (script.Parent.Values.Velocity.Value.Magnitude/3)
	if Drop < 0 then
		Drop = 0
	end
	
	if script.Parent.Values.Gear.Value == 0 then
		car.Body.Sounds.Engine.BodyThrust.Force = Vector3.new((250*script.Parent.Values.Throttle.Value)*Drop,0,0)
	else
		car.Body.Sounds.Engine.BodyThrust.Force = Vector3.new(0,0,0)
	end
end)
