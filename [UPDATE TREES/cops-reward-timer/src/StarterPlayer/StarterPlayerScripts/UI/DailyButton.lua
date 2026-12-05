--!strict
-- DailyButton: RETIRED (races local copy, 2026-11-06). It was a DAILY gift cell under the HUD minimap (or the
-- tablet grid's 4th slot) for the join-flow A/B test's "Direct" arm only (Shared/IntroTest); that experiment
-- ended, so live players never saw it. The daily reward now has its own cell for EVERY player: REWARD in the
-- HUD's second column (Hud.buildMeta: CREW / RACES / REWARD; gift icon, the DailyReady dot, press =
-- PanelHost.openDaily()). This module stays so its Bootstrap entry and test callers keep working: it never
-- mounts anything, and state() reports that.
local DailyButton = {}

-- tests: never mounted any more
function DailyButton.state(): any
	return { mounted = false }
end

function DailyButton:Start()
	-- (nothing: the REWARD cell in Hud replaces it)
end

return DailyButton
