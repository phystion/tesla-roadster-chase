"""rec_from_result.py <file with upload_one.lua's returned JSON>: writes the upload's record into upload/records.json at once and
prints the verdict. Exits 1 (after writing the record: the asset exists) when the read-back is anything but "ok": STOP then."""
import json, os, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
p = os.path.join(root, "upload", "records.json")
res = json.loads(open(sys.argv[1], encoding="utf-8").read())
sent = res.get("sent")
if not isinstance(sent, dict):
    print("STOP, nothing recorded:", res.get("key"), sent)
    sys.exit(1)
key, entry = sent["key"], sent["entry"]
r = json.load(open(p, encoding="utf-8"))
assert key not in r or r[key]["id"] == entry["id"], (key, "already recorded with another id")
r[key] = entry
json.dump(r, open(p, "w", encoding="utf-8"), indent=1)
verdict = (res.get("check") or {}).get("verdict")
print("%d records; %s = %s (%s, %d tris); read-back: %s" % (len(r), key, entry["id"], entry["asset"], entry["tris"], verdict))
sys.exit(0 if verdict == "ok" else 1)
