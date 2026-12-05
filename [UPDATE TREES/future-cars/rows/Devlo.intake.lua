-- Devlo X: how its template is made from Creator Store 15681295144, in the LOCAL COPY (edit mode). Two steps, each a tool run with
-- its _G config set first; both can be re-run (each replaces what it made).
--   1. tools\toolbox_strip.lua   -> ServerStorage.CarIntake.Devlo            (visible parts only, the car frame, 0 scripts)
--   2. tools\kit_template.lua    -> ReplicatedStorage.RoadsterAssets.Bodies.Devlo
return {
	strip = { id = 15681295144, name = "Devlo", drop = { "Logo Words", "logo circles" }, scale = 0.82, mode = "apply" },
	template = {
		name = "Devlo",
		wheelPart = "rim",
		roles = {
			["Paint Job|Metal"] = "Paint",
			["Paint Job|Neon"] = "Accent", BackNeons = "Accent", ["Light Housing"] = "Accent", ["Light Shield"] = "Accent",
			["Head Lights"] = "HeadLamp",
			["Tail Lights"] = "TailLamp", ["Tail Lights 2"] = "TailLamp",
			Parts = "Trim", ["Back Vent"] = "Trim", ["Tail Bolts"] = "Trim",
		},
		mode = "apply",
	},
}
