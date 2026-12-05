# Blender background runner: rebuilds and exports the rear meshes AND the nose's mouth. A scratch scene, nothing saved.
import bpy, json
path = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\tools\rear_model.py"
g = {"__name__": "rear_model"}
exec(compile(open(path, encoding="utf-8").read(), "rear_model.py", "exec"), g)
counts = g["build_rear"]()
man = g["export_rear"]()
front = g["build_front"]()
fman = g["export_front"]()
print("RESULT", json.dumps({"counts": counts, "manifest": man, "front": front, "frontManifest": fman}))
