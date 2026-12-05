"""Adds upload records to upload/records.json: python -I add_record.py '<json of { "<Car>/<Role>": entry, ... }>' (the `rec` text
tools/kit_upload.lua's U.send returns, as { key = entry })."""
import json, os, sys

p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "upload", "records.json")
r = json.load(open(p, encoding="utf-8"))
new = json.loads(sys.argv[1])
for k, v in new.items():
    assert k not in r or r[k]["id"] == v["id"], (k, "already recorded with another id")
    r[k] = v
json.dump(r, open(p, "w", encoding="utf-8"), indent=1)
print(len(r), "records;", ", ".join("%s=%s" % (k, v["id"]) for k, v in new.items()))
