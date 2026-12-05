"""Round 15 (2026-11-07) into the main place's src: the films a little faster, the verified badge, the all-servers fixes, the crowd's full wait.

    python -I port_round15.py stage   works out every new text into admin-abuse/port_live/round15/ (pre/ = main's file as it is now, new/ = what
                                      goes in, index.json), checking main's Admin Abuse files are still my round-15 base (removed/pre_round15/)
    python -I port_round15.py write   (under build/PORT_LOCK.txt) checks main's files are still the staged pre/ texts, writes new/ into
                                      Roadster Escape/src, runs build/tools/pack.py and checks each written file's manifest entry
    python -I port_round15.py undo    puts pre/ back (then pack.py)

Main's Admin Abuse Config keeps its own two live lines (OpenToAll = nil, TestTools = nil): every other line is admin-abuse/src's.
The intro's three files get tools/intro_rate.py's hunks on main's own text.
"""
import json
import os
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
AA = os.path.normpath(os.path.join(HERE, ".."))
ROOT = os.path.normpath(os.path.join(AA, "..", ".."))  # Roadster Escape
STAGE = os.path.join(AA, "port_live", "round15")
PACK = os.path.join(ROOT, "build", "tools", "pack.py")
sys.path.insert(0, HERE)
import intro_rate  # noqa: E402

# (DataModel path, main src file, admin-abuse src file or None for the intro hunks)
FILES = [
    ("ReplicatedStorage.Shared.AdminAbuse.Config", "src/Shared/AdminAbuse/Config.lua", "src/ReplicatedStorage/Shared/AdminAbuse/Config.luau"),
    ("ReplicatedStorage.Shared.AdminAbuse.CineDirector", "src/Shared/AdminAbuse/CineDirector.lua", "src/ReplicatedStorage/Shared/AdminAbuse/CineDirector.luau"),
    ("ReplicatedStorage.Shared.AdminAbuse.CineAudio", "src/Shared/AdminAbuse/CineAudio.lua", "src/ReplicatedStorage/Shared/AdminAbuse/CineAudio.luau"),
    ("ReplicatedStorage.Shared.IntroCast", "src/Shared/IntroCast.lua", "src/ReplicatedStorage/Shared/IntroCast.luau"),
    ("ServerScriptService.Services.AdminAbuseService", "src/Server/Services/AdminAbuseService.lua", "src/ServerScriptService/Services/AdminAbuseService.luau"),
    ("ServerScriptService.Lib.AdminAbuseSync", "src/Server/Lib/AdminAbuseSync.lua", "src/ServerScriptService/Lib/AdminAbuseSync.luau"),
    ("ServerScriptService.Lib.AdminRun", "src/Server/Lib/AdminRun.lua", "src/ServerScriptService/Lib/AdminRun.luau"),
    ("StarterPlayer.StarterPlayerScripts.UI.AdminAbusePanel", "src/Client/UI/AdminAbusePanel.lua", "src/StarterPlayer/StarterPlayerScripts/UI/AdminAbusePanel.luau"),
    ("ReplicatedStorage.Shared.Cinematic", "src/Shared/Cinematic.lua", None),
    ("ReplicatedStorage.Shared.IntroAudio", "src/Shared/IntroAudio.lua", None),
    ("ReplicatedStorage.Shared.IntroAudioConfig", "src/Shared/IntroAudioConfig.lua", None),
]
LIVE_LINES = ("Config.OpenToAll = ", "Config.TestTools = ")


def read(path):
    with open(path, "rb") as f:
        return f.read().replace(b"\r\n", b"\n").decode("utf-8")


def write_text(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def live_config(mine, main):
    """My Config with main's own OpenToAll / TestTools lines."""
    main_lines = {k: next((l for l in main.split("\n") if l.startswith(k)), None) for k in LIVE_LINES}
    out = []
    for line in mine.split("\n"):
        for k in LIVE_LINES:
            if line.startswith(k):
                if not main_lines[k]:
                    raise SystemExit(f"main's Config has no {k!r} line")
                line = main_lines[k]
        out.append(line)
    text = "\n".join(out)
    for k in LIVE_LINES:
        line = next(l for l in text.split("\n") if l.startswith(k))
        if not line.startswith(k + "nil"):
            raise SystemExit(f"the live Config's {k!r} line isn't nil: {line}")
    return text


def stage():
    rows = []
    for dm, main_rel, mine_rel in FILES:
        main_text = read(os.path.join(ROOT, main_rel))
        if mine_rel:
            base_path = os.path.join(AA, "removed", "pre_round15", os.path.basename(mine_rel))
            base = read(base_path)
            mine = read(os.path.join(AA, mine_rel))
            if main_rel.endswith("AdminAbuse/Config.lua"):
                if live_config(base, main_text) != main_text:
                    raise SystemExit(f"{main_rel}: main changed since my round-15 base (other than its live lines): nothing staged")
                new = live_config(mine, main_text)
            else:
                if base != main_text:
                    raise SystemExit(f"{main_rel}: main changed since my round-15 base: nothing staged")
                new = mine
        else:
            new, report = intro_rate.apply(main_text, intro_rate.HUNKS[os.path.basename(main_rel)], os.path.basename(main_rel))
            print("\n".join(report))
        if new == main_text:
            raise SystemExit(f"{main_rel}: no change?")
        write_text(os.path.join(STAGE, "pre", main_rel), main_text)
        write_text(os.path.join(STAGE, "new", main_rel), new)
        rows.append({"path": dm, "file": main_rel})
        print(f"staged {main_rel}: {len(main_text)} -> {len(new)} chars")
    with open(os.path.join(STAGE, "index.json"), "w", encoding="utf-8") as f:
        json.dump(rows, f, indent=1)
    print(f"{len(rows)} files staged in {STAGE}")


def adler(data):
    return zlib.adler32(data) & 0xFFFFFFFF


def put(which):
    rows = json.load(open(os.path.join(STAGE, "index.json"), encoding="utf-8"))
    other = "new" if which == "pre" else "pre"
    # compare-and-swap on disk: every main file still the text this goes over
    for r in rows:
        now = read(os.path.join(ROOT, r["file"]))
        expect = read(os.path.join(STAGE, other, r["file"]))
        if now != expect:
            raise SystemExit(f"{r['file']}: not the staged {other}/ text (someone changed it): nothing written")
    for r in rows:
        write_text(os.path.join(ROOT, r["file"]), read(os.path.join(STAGE, which, r["file"])))
        print("wrote", r["file"])
    res = subprocess.run([sys.executable, "-I", PACK], cwd=ROOT, capture_output=True, text=True)
    print(res.stdout.strip()[-600:])
    if res.returncode != 0:
        print(res.stderr[-2000:])
        raise SystemExit("pack.py failed")
    manifest = json.load(open(os.path.join(ROOT, "build", "manifest.json"), encoding="utf-8"))
    by_file = {e["file"]: e for e in manifest}
    for r in rows:
        e = by_file.get(r["file"])
        data = read(os.path.join(ROOT, r["file"])).encode("utf-8")
        if not e or e.get("path") != r["path"]:
            raise SystemExit(f"{r['file']}: manifest entry missing or another path: {e}")
        if e.get("hash") != adler(data) or e.get("len") != len(data):
            raise SystemExit(f"{r['file']}: manifest hash / len {e.get('hash')} / {e.get('len')} isn't the file's {adler(data)} / {len(data)}")
    print(f"manifest: {len(manifest)} entries, the {len(rows)} files in it")


def stage_15b():
    """Round 15b (11-07, after the asset audit): IntroCast's hair list only (Brown Hair's texture is gone from Roblox: True Blue Hair instead).
    pre = main's IntroCast as round 15 left it, new = admin-abuse/src's."""
    global STAGE
    rel = "src/Shared/IntroCast.lua"
    main_text = read(os.path.join(ROOT, rel))
    r15 = read(os.path.join(STAGE, "new", rel))
    if main_text != r15:
        raise SystemExit(f"{rel}: main isn't round 15's text any more: nothing staged")
    new = read(os.path.join(AA, "src/ReplicatedStorage/Shared/IntroCast.luau"))
    if new == main_text:
        raise SystemExit("no change?")
    STAGE = os.path.join(AA, "port_live", "round15b")
    write_text(os.path.join(STAGE, "pre", rel), main_text)
    write_text(os.path.join(STAGE, "new", rel), new)
    with open(os.path.join(STAGE, "index.json"), "w", encoding="utf-8") as f:
        json.dump([{"path": "ReplicatedStorage.Shared.IntroCast", "file": rel}], f, indent=1)
    print(f"staged {rel}: {len(main_text)} -> {len(new)} chars in {STAGE}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if len(sys.argv) > 2:
        STAGE = os.path.join(AA, "port_live", sys.argv[2])  # e.g. round15b
    if cmd == "stage":
        stage()
    elif cmd == "stage15b":
        stage_15b()
    elif cmd == "write":
        put("new")
    elif cmd == "undo":
        put("pre")
    else:
        raise SystemExit(__doc__)
