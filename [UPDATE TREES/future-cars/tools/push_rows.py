"""Rows for build/tools/push_files.lua: every script in stage/src that differs from what the local copy holds.

What the copy holds = pushed/src/<file> (the snapshot of the last push of it) if there is one, else pre/src/<file> (the baseline);
a file in neither is new. After a push that read back ok, run with --snapshot to copy the pushed files into pushed/.

python -I -X utf8 push_rows.py > ../stage/push_rows.lua     the rows as a Luau chunk the push call loads (LOCAL COPY only)
python -I -X utf8 push_rows.py --snapshot
Paths are relay paths under the project root, with "[" already escaped (push_files.lua escapes only spaces).
"""
import filecmp, json, os, shutil, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
RELAY = "%5BUPDATE TREES/future-cars/"
# new scripts are not in the game's manifest yet: their DataModel path and class
NEW = {"src/Shared/BodyKits.lua": ("ReplicatedStorage.Shared.BodyKits", "ModuleScript"),
       "src/Shared/KitCar.lua": ("ReplicatedStorage.Shared.KitCar", "ModuleScript")}

rows, changed = [], []
manifest = {m["file"]: m for m in json.load(open(os.path.join(ROOT, "build", "manifest.json")))}
for base, _, files in os.walk(os.path.join(HERE, "stage", "src")):
    for name in files:
        stage = os.path.join(base, name)
        rel = "src/" + os.path.relpath(stage, os.path.join(HERE, "stage", "src")).replace("\\", "/")
        held = next((d for d in ("pushed", "pre") if os.path.exists(os.path.join(HERE, d, rel))), None)
        if held and filecmp.cmp(os.path.join(HERE, held, rel), stage, shallow=False):
            continue
        changed.append(rel)
        path, cls = (manifest[rel]["path"], manifest[rel]["class"]) if rel in manifest else NEW[rel]
        if held:
            rows.append('{ path = "%s", file = "%sstage/%s", pre = "%s%s/%s" }' % (path, RELAY, rel, RELAY, held, rel))
        else:
            rows.append('{ path = "%s", file = "%sstage/%s", class = "%s" }' % (path, RELAY, rel, cls))

if "--snapshot" in sys.argv:
    for rel in changed:
        os.makedirs(os.path.dirname(os.path.join(HERE, "pushed", rel)), exist_ok=True)
        shutil.copyfile(os.path.join(HERE, "stage", rel), os.path.join(HERE, "pushed", rel))
    print("snapshotted", len(changed))
else:
    print("return {\n\t" + ",\n\t".join(sorted(rows)) + ",\n}")
