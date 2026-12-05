"""Write the GLIDER tab's uploaded art ids (build/upload/glider_records.json) into src (2026-11-28).

    python -I build/tools/set_glider_art_ids.py

src/Shared/ProgressConfig.lua: Icons.glider; src/Shared/Config.lua: each Config.Cosmetics.Glider row's `card`.
Each replacement must match exactly once (a row already carrying its id is left alone).
"""
import io
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REC = json.load(open(os.path.join(ROOT, "build", "upload", "glider_records.json")))
ROWS = {"classic": "Classic", "dome": "Dome", "para": "Para", "kite": "Kite", "delta": "Delta", "twin": "Twin",
        "checker": "Checker", "neon": "Neon", "admin": "Admin"}


def edit(rel, pairs):
    path = os.path.join(ROOT, rel)
    s = io.open(path, encoding="utf-8", newline="").read()
    n = 0
    for old, new in pairs:
        if new in s and old not in s:
            continue
        assert s.count(old) == 1, (rel, old[:70], s.count(old))
        s = s.replace(old, new)
        n += 1
    io.open(path, "w", encoding="utf-8", newline="").write(s)
    print(rel, n, "changed,", len(s.encode("utf-8")), "bytes")


edit("src/Shared/ProgressConfig.lua", [
    ('\tglider = "",', '\tglider = "rbxassetid://%d",' % REC["icon"]["id"]),
    ('-- row 1). "" until it is uploaded: the tab draws its fallback (the game\'s FLY icon) and the notice the SHOP button\'s art.',
     '-- row 1; uploaded 2026-11-28, assets/icons/glider_512.png). "" = the tab draws its fallback (the game\'s FLY icon) and the\n'
     '\t-- notice the SHOP button\'s art.'),
])
cfg = io.open(os.path.join(ROOT, "src/Shared/Config.lua"), encoding="utf-8", newline="").read()
pairs = []
for key, rid in ROWS.items():
    lines = [ln for ln in cfg.splitlines() if ('{ id = "%s", name = ' % rid) in ln and "style = " in ln and "card = " in ln]
    assert len(lines) == 1, (rid, len(lines))
    old = lines[0]
    if old.rstrip().endswith("card = 0 },"):
        pairs.append((old, old.replace("card = 0 },", "card = %d }," % REC[key]["id"])))
    else:
        assert ("card = %d }" % REC[key]["id"]) in old, old
edit("src/Shared/Config.lua", pairs)
