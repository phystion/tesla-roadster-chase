"""ref-map-car/tools/build_kit.py: assemble the kit's sources.

Reads (never writes) the main game's src/ and copies the modules the car needs, byte for byte, into
ref-map-car/src/ beside the kit's own files (ref-map-car/own/), and writes ref-map-car/manifest.json: one row per
instance of the package (its path inside the RoadsterKit folder, class, file, where it came from, bytes, sha1).
tools/install.lua builds the RoadsterKit folder from it; RoadsterKit.rbxm is that folder exported.

  python -I tools/build_kit.py          build
  python -I tools/build_kit.py check    list every name the copied modules wait for / look up, and whether the kit has it
"""
import hashlib
import json
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(KIT))  # Roadster Escape
MAIN = os.path.join(ROOT, "src")
OUT = os.path.join(KIT, "src")
OWN = os.path.join(KIT, "own")

SHARED = "RoadsterKit/Shared"
SERVER = "RoadsterKit/Server"
CLIENT = "RoadsterKit/Client"

# (path inside the package, class, main src file)
REAL = []
for n in ["DriveConfig", "CarFeelConfig", "Net", "Config", "Visuals", "RoadsterGeometry", "TrafficAtlases", "TrafficCars",
          "VfxTextures", "CosmeticTiers", "EngineVoice", "CopView", "GalaxyTiles", "EventCosmetics", "CrewConfig", "Roles",
          "DriverPose"]:
    REAL.append((SHARED + "/" + n, "ModuleScript", "Shared/%s.lua" % n))
for n in ["Arcade", "Assist", "Build", "Drive", "Ledge", "Tires", "Tune", "Units", "WallFaces", "WallRide", "WheelRay"]:
    REAL.append((SHARED + "/AChassis/" + n, "ModuleScript", "Shared/AChassis/%s.lua" % n))
REAL.append((SERVER + "/Bootstrap", "Script", "Server/Bootstrap.lua"))
for n in ["VehicleService", "CarFxService"]:
    REAL.append((SERVER + "/Services/" + n, "ModuleScript", "Server/Services/%s.lua" % n))
for n in ["DriveController", "CameraController", "CarVisualController", "EngineSoundController", "ExhaustFxController",
          "TireFxController", "CarShakeController", "AirFlowFxController", "PadRumbleController", "DriverPoseController"]:
    REAL.append((CLIENT + "/Controllers/" + n, "ModuleScript", "Client/Controllers/%s.lua" % n))
for n in ["UIKit", "TouchControls"]:
    REAL.append((CLIENT + "/UI/" + n, "ModuleScript", "Client/UI/%s.lua" % n))

# the kit's own files: (path inside the package, class, file under own/)
KIT_OWN = [
    ("RoadsterKit/Loader", "Script", "RoadsterKit/Loader.lua"),
    (SHARED + "/KitSettings", "ModuleScript", "RoadsterKit/Shared/KitSettings.lua"),
    (SHARED + "/NetDefs", "ModuleScript", "RoadsterKit/Shared/NetDefs.lua"),
    (SHARED + "/Traffic", "ModuleScript", "RoadsterKit/Shared/Traffic.lua"),
    (SHARED + "/CarPhysics", "ModuleScript", "RoadsterKit/Shared/CarPhysics.lua"),
    (SERVER + "/Services/DataService", "ModuleScript", "RoadsterKit/Server/Services/DataService.lua"),
    (SERVER + "/Services/CharacterService", "ModuleScript", "RoadsterKit/Server/Services/CharacterService.lua"),
    (SERVER + "/Services/KitService", "ModuleScript", "RoadsterKit/Server/Services/KitService.lua"),
    (CLIENT + "/Bootstrap", "Script", "RoadsterKit/Client/Bootstrap.lua"),
    (CLIENT + "/Controllers/KitClient", "ModuleScript", "RoadsterKit/Client/Controllers/KitClient.lua"),
    (CLIENT + "/Controllers/KitSelfTest", "ModuleScript", "RoadsterKit/Client/Controllers/KitSelfTest.lua"),
    (CLIENT + "/UI/KitHud", "ModuleScript", "RoadsterKit/Client/UI/KitHud.lua"),
]
FOLDERS = ["RoadsterKit", SHARED, SHARED + "/AChassis", SERVER, SERVER + "/Services", CLIENT, CLIENT + "/Controllers", CLIENT + "/UI", "RoadsterKit/Materials"]
# scripts that are not plain enabled server Scripts: the Loader switches them on at run time
PROPS = {
    SERVER + "/Bootstrap": {"enabled": False},
    CLIENT + "/Bootstrap": {"enabled": False, "runContext": "Client"},
}


def read(path):
    with open(path, "rb") as f:
        return f.read()


def norm(b):
    return b.replace(b"\r\n", b"\n")


def build():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    rows = [{"path": p, "class": "Folder"} for p in FOLDERS]
    for path, cls, rel in REAL:
        data = norm(read(os.path.join(MAIN, rel.replace("/", os.sep))))
        dst = os.path.join(OUT, path.replace("/", os.sep) + ".lua")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, "wb") as f:
            f.write(data)
        rows.append({"path": path, "class": cls, "file": "src/" + path + ".lua", "origin": "main src/" + rel, "bytes": len(data), "sha1": hashlib.sha1(data).hexdigest()})
    for path, cls, rel in KIT_OWN:
        data = norm(read(os.path.join(OWN, rel.replace("/", os.sep))))
        dst = os.path.join(OUT, path.replace("/", os.sep) + ".lua")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, "wb") as f:
            f.write(data)
        rows.append({"path": path, "class": cls, "file": "src/" + path + ".lua", "origin": "kit own/" + rel, "bytes": len(data), "sha1": hashlib.sha1(data).hexdigest()})
    for r in rows:
        if r["path"] in PROPS:
            r.update(PROPS[r["path"]])
    with open(os.path.join(KIT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"rows": rows}, f, indent=1)
    real = sum(1 for r in rows if r.get("origin", "").startswith("main"))
    own = sum(1 for r in rows if r.get("origin", "").startswith("kit"))
    total = sum(r.get("bytes", 0) for r in rows)
    print("manifest: %d rows (%d folders, %d from the game, %d the kit's own), %d bytes of source" % (len(rows), len(FOLDERS), real, own, total))


def check():
    have = set()
    for path, _, _ in REAL + KIT_OWN:
        have.add(path.split("/")[-1])
    have |= {"Shared", "AChassis", "Controllers", "UI", "Services"}
    runtime = {"Remotes", "Cars", "PlayerGui", "PlayerScripts", "PlayerModule", "Chassis", "Wheels", "FL", "FR", "RL", "RR", "#Weight"}
    pat = re.compile(r"(WaitForChild|FindFirstChild)\(\s*\"([^\"]+)\"\s*(,\s*[^)]*)?\)")
    for path, _, rel in REAL:
        src = read(os.path.join(MAIN, rel.replace("/", os.sep))).decode("utf-8", "replace")
        for i, line in enumerate(src.split("\n"), 1):
            if line.strip().startswith("--"):
                continue
            for m in pat.finditer(line):
                kind, name, timeout = m.group(1), m.group(2), m.group(3)
                looks_module = re.search(r"(Shared|script\.Parent|folder|AC|Services|Controllers)[^\n]*" + re.escape(m.group(0)), line) is not None
                if looks_module and name not in have and name not in runtime:
                    print("%-9s %-34s %s:%d  %s%s" % ("MISSING", name, rel, i, kind, " (timeout)" if timeout else ""))


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "check":
        check()
    else:
        build()
