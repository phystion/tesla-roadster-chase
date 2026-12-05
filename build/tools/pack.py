"""Pack src/ into build/manifest.json for the Studio sync snippet.

Each entry: {"path": "ReplicatedStorage.Shared.Config", "class": "ModuleScript",
"file": "src/Shared/Config.lua", "len": n, "hash": adler32}. The sources are
fetched separately (one GET per script) so the manifest stays small.
"""
import json
import os
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))  # build/tools -> project
SRC = os.path.join(ROOT, "src")

# Modules kept on disk but not shipped yet.
SKIP: set = set()

MAP = [
    ("Shared", "ReplicatedStorage.Shared", "ModuleScript"),
    ("Shared/AChassis", "ReplicatedStorage.Shared.AChassis", "ModuleScript"),  # vetted A-Chassis port (README there)
    ("Shared/AdminAbuse", "ReplicatedStorage.Shared.AdminAbuse", "ModuleScript"),  # Admin Abuse (2026-11-06, admin-abuse\PORT.md)
    ("Shared/Missions", "ReplicatedStorage.Shared.Missions", "ModuleScript"),  # the heist port (2026-11-06): missions, people, places
    # the races port (2026-11-06, [UPDATE TREES\races\PORT.md): Race is a Folder, Race.TrackKit a ModuleScript with its 4 parts
    # under it (listed after it, so it exists before them), Race.Tracks a Folder of the 15 track modules
    ("Shared/Race", "ReplicatedStorage.Shared.Race", "ModuleScript"),
    ("Shared/Race/TrackKit", "ReplicatedStorage.Shared.Race.TrackKit", "ModuleScript"),
    ("Shared/Race/Tracks", "ReplicatedStorage.Shared.Race.Tracks", "ModuleScript"),
    ("Shared/ActivityKinds", "ReplicatedStorage.Shared.ActivityKinds", "ModuleScript"),  # things to do with the car (2026-11-23, contract G2)
    ("Server/Services", "ServerScriptService.Services", "ModuleScript"),
    ("Server/Lib", "ServerScriptService.Lib", "ModuleScript"),
    ("Server/Lib/Activity", "ServerScriptService.Lib.Activity", "ModuleScript"),  # the activities' six judges (2026-11-23, contract G2)
    ("Client/Controllers", "StarterPlayer.StarterPlayerScripts.Controllers", "ModuleScript"),
    ("Client/UI", "StarterPlayer.StarterPlayerScripts.UI", "ModuleScript"),
]


def adler(data: bytes) -> int:
    return zlib.adler32(data) & 0xFFFFFFFF


def main():
    entries = []
    for sub, parent, cls in MAP:
        d = os.path.join(SRC, sub)
        if not os.path.isdir(d):
            continue
        for name in sorted(os.listdir(d)):
            if not name.endswith(".lua") or name in SKIP:
                continue
            p = os.path.join(d, name)
            data = open(p, "rb").read().replace(b"\r\n", b"\n")
            entries.append({
                "path": parent + "." + name[:-4],
                "class": cls,
                "file": "src/" + sub + "/" + name,
                "len": len(data),
                "hash": adler(data),
            })
    for f, path, cls in [
        ("Server/Bootstrap.lua", "ServerScriptService.Bootstrap", "Script"),
        ("Client/Bootstrap.lua", "StarterPlayer.StarterPlayerScripts.Bootstrap", "LocalScript"),
        # the loading screen: ReplicatedFirst is the only place that runs before replication
        ("ReplicatedFirst/LoadingScreen.lua", "ReplicatedFirst.LoadingScreen", "LocalScript"),
    ]:
        p = os.path.join(SRC, f)
        data = open(p, "rb").read().replace(b"\r\n", b"\n")
        entries.append({"path": path, "class": cls, "file": "src/" + f, "len": len(data), "hash": adler(data)})
    for e in entries:
        raw = open(os.path.join(ROOT, e["file"]), "rb").read()
        if any(b > 0xEF for b in raw):
            # 4-byte UTF-8 (emoji) in a source file: allowed over HTTP, but flag it
            print("note: non-BMP bytes in", e["file"], file=sys.stderr)
    out = os.path.join(ROOT, "build", "manifest.json")
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(entries, fh, indent=1)
    for i, e in enumerate(entries, 1):
        print(f"{i:2d} {e['class']:12s} {e['path']}  ({e['len']} b)")


if __name__ == "__main__":
    main()
