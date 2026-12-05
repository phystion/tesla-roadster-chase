local Units = {}

Units.Mass_kg = 1/21.952
Units.Length_mm = 280
Units.Force_N = Units.Mass_kg * (1/(Units.Length_mm/1000))
Units.Stiffness_Ndivm = Units.Mass_kg
Units.Damping_N_sdivm = Units.Mass_kg
Units.Velocity_mdivs = 1/(Units.Length_mm/1000)
Units.Torque_nm = Units.Force_N/(Units.Length_mm/1000)

return Units
