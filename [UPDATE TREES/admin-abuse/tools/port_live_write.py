"""The disk side of tools/port_live.lua (Admin Abuse into Tesla Roadster Chase, 2026-11-06): the texts it posted to the save server (one file a
request, port_live_index.json) go into the main game's src, so Studio = disk stays true for every session's checks.

    python -I "[UPDATE TREES]/admin-abuse/tools/port_live_write.py" --saved <save server folder> stage
        writes them under admin-abuse/port_live/ (the main src layout) to look at; checks the main src files they replace are still the
        manifest's (nobody changed them since the dry run)
    python -I ... --saved <folder> write
        the same check, then writes them into Roadster Escape/src, adds Shared/AdminAbuse to build/tools/pack.py's MAP if it isn't there,
        runs pack.py (build/manifest.json) and checks every written file's entry
"""
import argparse
import json
import os
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
AA = os.path.normpath(os.path.join(HERE, ".."))
ROOT = os.path.normpath(os.path.join(AA, "..", ".."))  # Roadster Escape
PACK = os.path.join(ROOT, "build", "tools", "pack.py")
MAP_ROW = '    ("Shared/AdminAbuse", "ReplicatedStorage.Shared.AdminAbuse", "ModuleScript"),  # Admin Abuse (2026-11-06, admin-abuse\\PORT.md)\n'


def adler(data: bytes) -> int:
    return zlib.adler32(data) & 0xFFFFFFFF


def load(saved: str) -> dict:
    index = json.load(open(os.path.join(saved, "port_live_index.json"), encoding="utf-8"))
    texts = {}
    for file, name in index.items():
        data = open(os.path.join(saved, name), "rb").read().replace(b"\r\n", b"\n")
        texts[file] = data
    return texts


def check_unchanged(texts: dict) -> list:
    manifest = json.load(open(os.path.join(ROOT, "build", "manifest.json"), encoding="utf-8"))
    by_file = {e["file"]: e for e in manifest}
    bad = []
    for file in texts:
        p = os.path.join(ROOT, file)
        e = by_file.get(file)
        if e is None:
            if os.path.exists(p):
                bad.append(f"{file}: a new script, but the file is there already")
            continue
        data = open(p, "rb").read().replace(b"\r\n", b"\n")
        if len(data) != e["len"] or adler(data) != e["hash"]:
            bad.append(f"{file}: changed since the manifest (someone edited it): left alone")
    return bad


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--saved", required=True)
    ap.add_argument("what", choices=["stage", "write"])
    a = ap.parse_args()
    texts = load(a.saved)
    bad = check_unchanged(texts)
    for b in bad:
        print("PROBLEM", b)
    if bad:
        sys.exit(1)
    if a.what == "stage":
        for file, data in texts.items():
            p = os.path.join(AA, "port_live", file)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            open(p, "wb").write(data)
        print(f"staged {len(texts)} files under port_live/")
        return
    for file, data in texts.items():
        p = os.path.join(ROOT, file)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "wb").write(data)
    print(f"wrote {len(texts)} files into src")
    pack = open(PACK, encoding="utf-8").read()
    if '"Shared/AdminAbuse"' not in pack:
        anchor = '    ("Shared/AChassis", "ReplicatedStorage.Shared.AChassis", "ModuleScript"),'
        i = pack.index(anchor)
        j = pack.index("\n", i) + 1
        pack = pack[:j] + MAP_ROW + pack[j:]
        open(PACK, "w", encoding="utf-8", newline="").write(pack)
        print("pack.py: Shared/AdminAbuse added to its MAP")
    subprocess.run([sys.executable, "-I", PACK], check=True, cwd=ROOT)
    manifest = json.load(open(os.path.join(ROOT, "build", "manifest.json"), encoding="utf-8"))
    by_file = {e["file"]: e for e in manifest}
    missing = [f for f, d in texts.items() if f not in by_file or by_file[f]["len"] != len(d) or by_file[f]["hash"] != adler(d)]
    print(f"manifest: {len(manifest)} entries; written files not matching it: {missing or 'none'}")


if __name__ == "__main__":
    main()
