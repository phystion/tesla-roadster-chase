--!strict
-- IntroTest: the join-flow A/B test, run as a Roblox Experiment (2026-10-28, user: "we want to add a/b
-- test for servers with intro screen + animation, and servers that go straight into the game", then
-- "we also need to see data from each of these players that experience no title screen so we need to
-- use experiences", i.e. Creator Hub Experiments; a per-server JobId split ran for a few hours before).
--   The arm is per PLAYER, from the experience config key ConfigKey (boolean):
--     true / no key  "Intro"   the main menu, and a profile's first PLAY plays the premiere, as before
--     false          "Direct"  the loading screen opens straight into the world by your car: no menu,
--                              no premiere (the DAILY reward pops up in the world instead, PanelHost,
--                              and its button sits under the minimap, UI/DailyButton)
--   A Creator Hub experiment on that key (control true, variant false) splits the players and reports
--   D1 / D7 retention, playtime, session time, ARPU and payer conversion per variant (Analytics >
--   Experiments). Server/Services/IntroTestService reads the key as a player joins
--   (ConfigService:GetConfigForPlayerAsync + GetValue, which enrolls them) and publishes the arm as the
--   player attribute Attribute. Studio: that module's attribute ForceArm = "Direct" | "Intro" sets
--   ConfigService:SetTestingValue on the key for the play session.
--   Analytics: fields(player) = { CustomField03 = arm } still tags the onboarding funnel (its first step
--   decides the breakdown) and the custom events, for the charts the Experiments page doesn't have.
local Players = game:GetService("Players")

local IntroTest = {
	ConfigKey = "ShowIntro",
	Attribute = "IntroArm",
	Field = Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
	Wait = 8, -- s the server waits for a joining player's config; later = "Intro", never enrolled
}

-- The arm for a config value: false = "Direct", anything else (true, no key) = "Intro".
function IntroTest.armOf(value: any): string
	return if value == false or value == "false" or value == "Direct" then "Direct" else "Intro"
end

-- A player's arm (the LocalPlayer on a client); nil until the server has published it.
function IntroTest.arm(player: Player?): string?
	local p = player or Players.LocalPlayer
	local a = p and p:GetAttribute(IntroTest.Attribute)
	return if a == "Intro" or a == "Direct" then a else nil
end

-- Waits up to `timeout` s for the player's arm; "Intro" if it never comes.
function IntroTest.waitArm(player: Player?, timeout: number?): string
	local t0 = os.clock()
	while not IntroTest.arm(player) and os.clock() - t0 < (timeout or IntroTest.Wait + 2) do
		task.wait(0.1)
	end
	return IntroTest.arm(player) or "Intro"
end

-- Analytics custom fields with the player's arm, on top of `extra` (copied, never changed).
function IntroTest.fields(player: Player, extra: { [string]: any }?): { [string]: any }
	local out = if extra then table.clone(extra) else {}
	out[IntroTest.Field] = IntroTest.arm(player) or "Unknown"
	return out
end

return IntroTest
