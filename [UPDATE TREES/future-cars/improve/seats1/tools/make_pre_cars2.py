# seats1: rebuild cars2's own copies of VehicleService / CharacterService (they differ from src: the main place's of ~11-22) from src +
# the line hunks read from cars2 (tools\pre_cars2_hunks.json, made in Studio by comparing ScriptEditorService:GetEditorSource with src).
# Writes pre_cars2\Server\Services\<name>.lua (LF, as Studio holds it) and prints length + the push tool's sum, to compare with Studio.
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", ".."))
SEATS = os.path.abspath(os.path.join(HERE, ".."))
hunks = json.load(open(os.path.join(HERE, "pre_cars2_hunks.json"), encoding="utf-8"))
def ssum(s):
    a = 1
    for ch in s.encode("utf-8"):
        a = (a + ch) % 65521
    return a
for name, h in hunks.items():
    src = open(os.path.join(ROOT, "src", "Server", "Services", name + ".lua"), encoding="utf-8", newline="").read().replace("\r", "")
    a = src.split("\n")
    out, i = [], 1
    for hk in h["hunks"]:
        while i < hk["at"]:
            out.append(a[i - 1]); i += 1
        out.extend(hk["add"]); i += hk["del"]
    while i <= len(a):
        out.append(a[i - 1]); i += 1
    text = "\n".join(out)
    d = os.path.join(SEATS, "pre_cars2", "Server", "Services")
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, name + ".lua"), "w", encoding="utf-8", newline="").write(text)
    print(name, len(text.encode("utf-8")), ssum(text), "lines", len(out))
