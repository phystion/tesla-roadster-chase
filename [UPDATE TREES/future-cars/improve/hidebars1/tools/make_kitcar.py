# hidebars1 (HIDEBARS 2026-11-24): makes improve\hidebars1\stage\src\Shared\KitCar.lua = systems3's staged KitCar (= what cars2 holds,
# kept as hidebars1\pre_cars2\) with ONE generic change: a template part with the attribute HideInside = true is hidden in first person and
# gets its own transparency back exactly as a Glass part is (the same st.glass table, the same KitCar.setInteriorView loop). A template
# without the attribute builds bit for bit as before. Every changed line carries "HIDEBARS 2026-11-24". Every edit must match once.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "pre_cars2", "src", "Shared", "KitCar.lua")
out = os.path.join(here, "..", "stage", "src", "Shared", "KitCar.lua")
s = io.open(src, encoding="utf-8", newline="").read()
assert "\r" not in s
M = "HIDEBARS 2026-11-24"
EDITS = [
    ("-- (made by tools\\kit_template.lua: the root, welds and KitRole / KitWheel attributes of CONTRACT 1.6) given what the game reads on a car\n",
     "-- (made by tools\\kit_template.lua: the root, welds and KitRole / KitWheel attributes of CONTRACT 1.6) given what the game reads on a car\n"
     "-- (" + M + ": a template part may also carry HideInside = true: first person hides it as it hides the glass, see the build loop and\n"
     "-- KitCar.setInteriorView; the Lambro Solo's CanopyFrame, user: \"Yes, hide bars\")\n"),
    ("\t\t\tif d.Material == Enum.Material.Glass then st.glass[d] = d.Transparency end\n",
     "\t\t\t-- " + M + ": a part marked HideInside (the template's own attribute, e.g. the Solo's canopy frame) goes with the glass in first\n"
     "\t\t\t-- person and gets its own transparency back after, exactly as a Glass part (user: \"Yes, hide bars\")\n"
     "\t\t\tif d.Material == Enum.Material.Glass or d:GetAttribute(\"HideInside\") == true then st.glass[d] = d.Transparency end -- " + M + "\n"),
    ("-- (BodyKits eye; user: \"first person in monster truck dont have the glass above in view\"); back as it was after.\n",
     "-- (BodyKits eye; user: \"first person in monster truck dont have the glass above in view\"); back as it was after.\n"
     "-- (" + M + ": st.glass also holds the template's HideInside parts: they go and come back the same way)\n"),
]
for old, new in EDITS:
    assert s.count(old) == 1, (s.count(old), old[:80])
    s = s.replace(old, new)
os.makedirs(os.path.dirname(out), exist_ok=True)
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s.encode("utf-8")), "bytes")
