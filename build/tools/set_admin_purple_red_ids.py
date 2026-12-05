"""Write Admin Purple's and Admin Red's uploaded image ids into src/Shared/EventCosmetics.lua (2026-11-28).

    python -I build/tools/set_admin_purple_red_ids.py

Ids: build/upload/apr_records.json. Each replacement must match exactly once.
"""
import io
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REC = json.load(open(os.path.join(ROOT, "build", "upload", "apr_records.json")))
path = os.path.join(ROOT, "src", "Shared", "EventCosmetics.lua")
s = io.open(path, encoding="utf-8", newline="").read()
pairs = [("\t%s = 0," % k, "\t%s = %d, -- uploaded 2026-11-28 to North & Co. Games (pixels read back = the packed file)" % (k, REC[k]["id"]))
         for k in ("AdminPurpleTile", "AdminPurpleBucket", "AdminPurplePaintIcon", "AdminRedTrailIcon")]
pairs.append(("(Admin Green's Astra icon with its greens turned to the tile's violets; the run's prize picture)",
              "(Astra art: Admin Green's can with violet paint and lightning arcs, paint_icon_storm_raw.png; the prize picture in both events)"))
for old, new in pairs:
    assert s.count(old) == 1, (old, s.count(old))
    s = s.replace(old, new)
io.open(path, "w", encoding="utf-8", newline="").write(s)
print("ok", len(s.encode("utf-8")), "bytes")
