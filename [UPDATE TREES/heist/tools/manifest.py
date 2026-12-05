"""Write heist/manifest.json: every script file under heist/src (DataModel path -> file), for tools/verify.lua.

Run:  python -I "[UPDATE TREES]/heist/tools/manifest.py"   (from anywhere)
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent  # heist/
SRC = ROOT / "src"

entries = []
for f in sorted(SRC.rglob("*.luau")):
    rel = f.relative_to(SRC).with_suffix("")
    entries.append({
        "path": ".".join(rel.parts),          # dotted DataModel path, e.g. StarterPlayer.StarterPlayerScripts.UI.MapIcons
        "file": "/".join(f.relative_to(SRC).parts),  # under heist/src
        "bytes": len(f.read_bytes().replace(b"\r", b"")),
    })

(ROOT / "manifest.json").write_text(json.dumps(entries, indent=1), encoding="utf-8")
print(f"{len(entries)} files -> {ROOT / 'manifest.json'}")
for e in entries:
    print(f"  {e['bytes']:7d}  {e['path']}")
