# Roadster V2 port: the staged files that are not hunks (2026-11-06). Run once more after any change to the car copy's sources:
#   stage\src\Client\Controllers\AirFlowFxController.lua = the car copy's, only on cars whose Body is "V2" (its cells are where its points are)
#   stage\src\Shared\VisualsV2.lua: its own VIP plate shine tag (both modules ran a 30 Hz loop over the same tagged plates)
import os

HERE = os.path.dirname(os.path.abspath(__file__))
CAR = os.path.dirname(HERE)
STAGE = os.path.join(HERE, "stage", "src")


def load(p):
    s = open(p, encoding="utf-8", newline="").read()
    return s.replace("\r\n", "\n"), "\r\n" in s


def save(p, s, crlf):
    if crlf:
        s = s.replace("\n", "\r\n")
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w", encoding="utf-8", newline="").write(s)


def rep(s, a, b):
    assert s.count(a) == 1, ("count", s.count(a), a[:90])
    return s.replace(a, b)


# --- AirFlowFxController
s, crlf = load(os.path.join(CAR, "src", "Client", "Controllers", "AirFlowFxController.lua"))
s = rep(s, '''-- AirFlowFxController (2026-11-05, the new car; the LOCAL copy "car model" only until the user moves it over): air streaming out of the four cells''',
        '''-- AirFlowFxController (2026-11-05, the new car in the car model local copy; in the main game since 2026-11-06 as the ROADSTER V2's: only cars whose
-- Body is "V2" get it, the points below are its cells): air streaming out of the four cells''')
s = rep(s, '''	for _, car in cars:GetChildren() do
		if not car:IsA("Model") or car:GetAttribute("AChassis") ~= true or car:GetAttribute("Police") == true then
			continue
		end
''', '''	for _, car in cars:GetChildren() do
		if not car:IsA("Model") or car:GetAttribute("AChassis") ~= true or car:GetAttribute("Police") == true then
			continue
		end
		if car:GetAttribute("Body") ~= "V2" then
			-- the Roadster V2's alone (the Roadster's tail is about a stud further back: these points would sit inside it)
			local r0 = recs[car]
			if r0 then
				destroy(r0)
				recs[car] = nil
			end
			continue
		end
''')
s = rep(s, '''		if visual ~= r.visual then
			if visual and visual.Parent and visual.PrimaryPart then
''', '''		if visual ~= r.visual then
			if visual and visual.Parent and visual.PrimaryPart and visual:GetAttribute("Body") == "V2" then
''')
save(os.path.join(STAGE, "Client", "Controllers", "AirFlowFxController.lua"), s, crlf)

# --- VisualsV2: its own plate shine tag
p = os.path.join(STAGE, "Shared", "VisualsV2.lua")
s, crlf = load(p)
if 'local PLATE_SHINE_TAG = "VipPlateShineV2"' not in s:
    s = rep(s, 'local PLATE_SHINE_TAG = "VipPlateShine"\n',
            'local PLATE_SHINE_TAG = "VipPlateShineV2" -- (its own: Visuals runs the same 30 Hz loop over "VipPlateShine", the Roadster\'s plates)\n')
    save(p, s, crlf)
print("staged ok")
