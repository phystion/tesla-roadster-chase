# cyclone1 (CABIN 2026-11-24): makes cyclone1\tools\stood_check.lua = systems3's stood_check.lua, with the cars of _G.S3_STAND (the
# Screens lane) also measured against their seated dummies: "SeatedDummy" (the driver) and "SeatedDummyPassenger" (stand_cyclone.lua's
# Cyclone_Screens_Dummy carries both). One marked change; the rest (screens at the row's frame, save-safety) as it was.
import io
import os

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "..", "..", "systems3", "tools", "stood_check.lua")
s = io.open(src, encoding="utf-8", newline="").read().replace("\r\n", "\n")
OLD = ("\t\tif c.model.Parent then\n"
       "\t\t\tcars[#cars + 1] = { label = c.model.Name, model = c.model, cf = c.cf, row = c.BodyKits.Rows[c.id], BK = c.BodyKits }\n"
       "\t\tend\n")
NEW = ("\t\tif c.model.Parent then\n"
       "\t\t\t-- cyclone1 (CABIN 2026-11-24): a Screens car's own seated dummies too (driver, passenger)\n"
       "\t\t\tcars[#cars + 1] = { label = c.model.Name, model = c.model, cf = c.cf, row = c.BodyKits.Rows[c.id], BK = c.BodyKits, dummy = c.model:FindFirstChild(\"SeatedDummy\") }\n"
       "\t\t\tlocal pd = c.model:FindFirstChild(\"SeatedDummyPassenger\")\n"
       "\t\t\tif pd then\n"
       "\t\t\t\tcars[#cars + 1] = { label = c.model.Name .. \" (passenger)\", model = c.model, cf = c.cf, row = c.BodyKits.Rows[c.id], BK = c.BodyKits, dummy = pd }\n"
       "\t\t\tend\n"
       "\t\tend\n")
assert s.count(OLD) == 1
s = s.replace(OLD, NEW)
out = os.path.join(here, "stood_check.lua")
io.open(out, "w", encoding="utf-8", newline="").write(s)
print("wrote", out, len(s), "bytes")
