# cabins2 (CABIN2 2026-11-24): makes cabins2\tools\seats_check.lua = seats2's check (seats2\tools\seats_check.lua, sections A .. H
# unchanged: they still prove seats2's code on seats2's rows) + section I (section_i.lua): the REAL Devlo / Solo rows of cabins2's staged
# BodyKits (= what cars2 holds): every other row and body bit for bit as seats2's, the Devlo's seat parts at its own hips, the Solo a real
# one-seat row (no PassengerSeat, a ride request refused, body changes to and from it with a passenger seated), the held yoke on both.
# Every edit must match once.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "seats2", "tools", "seats_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
sec = io.open(os.path.join(here, "section_i.lua"), encoding="utf-8", newline="").read().replace("\r\n", "\n")

EDITS = [
    ("-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.SEATS2_CHECK).\n",
     "--   I       (cabins2, CABIN2 2026-11-24; user: \"Yes, per-car seats\", \"go\") the REAL Devlo X / Lambro Solo rows of cabins2's staged\n"
     "--           BodyKits (= the place's): every other row, seat table and seat bit for bit as seats2's; the Devlo's two seats at its own\n"
     "--           hips (spawn, fresh sits, the ride request); the Solo a real one-seat row (spawn without a PassengerSeat, a ride request\n"
     "--           refused, body changes Roadster / Devlo -> Solo with a passenger seated and back, fresh sits centred); the held yoke on both\n"
     "--           (hands within 0.10 of the grips); infoOf; the cameras' cabin box. Made by cabins2\\tools\\make_seats_check.py.\n"
     "-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.CABINS2_SEATS_CHECK).\n"),
    ("\tnewBK = I .. \"seats2/stage/src/Shared/BodyKits.lua\",\n",
     "\tnewBK = I .. \"seats2/stage/src/Shared/BodyKits.lua\",\n"
     "\tcabBK = I .. \"cabins2/stage/src/Shared/BodyKits.lua\", -- CABIN2 2026-11-24 (section I)\n"),
    ("\t\tif string.sub(what, 1, 2) == \"H \" then\n",
     "\t\tif string.sub(what, 1, 2) == \"H \" or string.sub(what, 1, 2) == \"I \" then -- (cabins2: section I listed too)\n"),
    ("\tcheck(math.abs(d1.hip.X) < 2.7 and d1.hip.Y > 0.9 and d1.headTop < 4.2 and d1.hip.Z > -3.7 and d1.hip.Z < 4.2, \"H the centred seat (hips, head cap) inside the cameras' cabin box\")\nend)\n",
     "\tcheck(math.abs(d1.hip.X) < 2.7 and d1.hip.Y > 0.9 and d1.headTop < 4.2 and d1.hip.Z > -3.7 and d1.hip.Z < 4.2, \"H the centred seat (hips, head cap) inside the cameras' cabin box\")\n"
     + sec + "end)\n"),
    ("result = string.format(\"seats2 seats_check: %d passed, %d failed\\n%s\", pass, fail, table.concat(lines, \"\\n\"))\n_G.SEATS2_CHECK = result\n",
     "result = string.format(\"cabins2 seats_check (seats2's A .. H + I): %d passed, %d failed\\n%s\", pass, fail, table.concat(lines, \"\\n\"))\n_G.CABINS2_SEATS_CHECK = result\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:90])
    s = s.replace(old, new)
out = os.path.join(here, "seats_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
