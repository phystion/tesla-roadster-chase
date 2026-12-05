"""ref-map-car/tools/audit.py: scan the three maps' own scripts (tools/recv/<key>_scripts.json, written by survey.lua)
for backdoor patterns and things that would fight the kit's car. Prints one line per script + its hits;
`python -I audit.py full <key>` also prints each script's source (deduplicated).
"""
import hashlib
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PATTERNS = {
    "require(id)": r"require\s*\(\s*(0x[0-9a-fA-F]+|\d{4,})",
    "require(expr)": r"require\s*\(\s*[^)\s\"'][^)]*\)",
    "loadstring": r"\bloadstring\b",
    "getfenv/setfenv": r"\b[gs]etfenv\b",
    "HttpService": r"HttpService|GetAsync|PostAsync|RequestAsync",
    "Marketplace": r"MarketplaceService|PromptPurchase|PromptGamePass|PromptProductPurchase",
    "Teleport": r"TeleportService|TeleportAsync|:Teleport\(",
    "InsertService": r"InsertService|LoadAsset",
    "DataStore": r"DataStoreService|GetDataStore",
    "Messaging": r"MessagingService",
    "string.char/byte blob": r"string\.char\s*\(|\\\d{2,3}\\\d{2,3}\\\d{2,3}|string\.reverse",
    "long string literal": r"[\"'][A-Za-z0-9+/=]{200,}[\"']",
    "camera": r"CurrentCamera|CameraType|CameraSubject",
    "character/humanoid": r"Humanoid|CharacterAdded|LoadCharacter|WalkSpeed",
    "collision groups": r"CollisionGroup|PhysicsService",
    "vehicle/seat": r"VehicleSeat|\bSeat\b|SpawnCar|spawn.*car",
    "Lighting write": r"Lighting\.\w+\s*=|ClockTime|TimeOfDay",
    "Destroy/kick": r":Kick\(|:Destroy\(\)|ClearAllChildren",
}


def main():
    full = len(sys.argv) > 2 and sys.argv[1] == "full"
    keys = [sys.argv[2]] if full else ["night", "bigusa", "shuto"]
    for key in keys:
        path = os.path.join(HERE, "recv", key + "_scripts.json")
        scripts = json.load(open(path, encoding="utf-8"))
        print("=" * 20, key, len(scripts), "scripts")
        seen = {}
        for s in scripts:
            src = s["source"]
            h = hashlib.sha1(src.encode("utf-8", "replace")).hexdigest()[:8]
            hits = []
            for name, pat in PATTERNS.items():
                m = re.findall(pat, src)
                if m:
                    hits.append("%s x%d" % (name, len(m)))
            longest = max((len(l) for l in src.split("\n")), default=0)
            dup = seen.get(h)
            seen.setdefault(h, s["path"])
            print("%s [%s en=%s] %d B sha %s maxline %d%s" % (s["path"], s["class"], s.get("enabled"), len(src), h, longest, " (same as " + dup + ")" if dup else ""))
            if hits:
                print("     hits: " + "; ".join(hits))
            if full and not dup:
                print("-" * 8)
                print(src)
                print("-" * 8)


main()
