"""Crews + reward codes -> the main game's src (ported from the cops reward timer local copy, 2026-11-06).
Only codes and crews: the copy's police chase change (escape timers, EscapeBar, the chase panel) is never ported.

  python -I merge.py stage   main's current files + these changes -> port/stage/src/<path> (main untouched)
  python -I merge.py main    write into main's src. Only while build/PORT_LOCK.txt holds this session's line.
                             Each touched file as it was goes to port/pre_main/<path> (the push's compare-and-swap),
                             and port/push_list.json lists what to push.

Every change finds its anchor exactly once in the file as it is right now, or is already there (its marker).
In "main" mode anything else stops everything before a single file is written.
The HUD's second column (CREW / RACES / REWARD) comes with the races port; this only makes CREW open the crew panel.
"""
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
COPY = os.path.join(os.path.dirname(HERE), "src")
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
MAIN = os.path.join(ROOT, "src")
HUNKS = os.path.join(HERE, "hunks")
LOCK = os.path.join(ROOT, "build", "PORT_LOCK.txt")
ME = "Tesla Roadster chase rewards and timer"

# main's src path -> the copy's file (DataModel layout)
NEW = [
    ("Shared/CrewConfig.lua", "ReplicatedStorage/Shared/CrewConfig.lua"),
    ("Shared/CodeConfig.lua", "ReplicatedStorage/Shared/CodeConfig.lua"),
    ("Server/Lib/CrewStore.lua", "ServerScriptService/Lib/CrewStore.lua"),
    ("Server/Lib/RewardCodes.lua", "ServerScriptService/Lib/RewardCodes.lua"),
    ("Server/Services/CrewService.lua", "ServerScriptService/Services/CrewService.lua"),
    ("Server/Services/CodeService.lua", "ServerScriptService/Services/CodeService.lua"),
    ("Client/UI/TextField.lua", "StarterPlayer/StarterPlayerScripts/UI/TextField.lua"),
    ("Client/UI/CrewPanel.lua", "StarterPlayer/StarterPlayerScripts/UI/CrewPanel.lua"),
    ("Client/Controllers/CrewNametagController.lua", "StarterPlayer/StarterPlayerScripts/Controllers/CrewNametagController.lua"),
]

DM = [
    ("Shared/", "ReplicatedStorage/Shared/"),
    ("Server/Lib/", "ServerScriptService/Lib/"),
    ("Server/Services/", "ServerScriptService/Services/"),
    ("Client/UI/", "StarterPlayer/StarterPlayerScripts/UI/"),
    ("Client/Controllers/", "StarterPlayer/StarterPlayerScripts/Controllers/"),
]


def dm_path(rel):
    for a, b in DM:
        if rel.startswith(a) and "/" not in rel[len(a):]:
            return b + rel[len(a):-4]
    raise SystemExit("no DataModel path for " + rel)


def hunk(name):
    with open(os.path.join(HUNKS, name), encoding="utf-8", newline="") as f:
        return f.read().replace("\r\n", "\n")


def read(path):
    with open(path, "rb") as f:
        raw = f.read()
    text = raw.decode("utf-8")
    return text.replace("\r\n", "\n"), ("\r\n" in text), raw


class Fail(Exception):
    pass


def lines_with(text, needle, exact=False):
    out = []
    for i, line in enumerate(text.split("\n")):
        if (line.strip() == needle.strip()) if exact else (needle in line):
            out.append(i)
    return out


def after_line(text, needle, add, marker, exact=False):
    if marker in text:
        return text, "already there"
    hits = lines_with(text, needle, exact)
    if len(hits) != 1:
        raise Fail("anchor %r found %d times" % (needle, len(hits)))
    ls = text.split("\n")
    add_lines = add[:-1].split("\n") if add.endswith("\n") else add.split("\n")
    ls[hits[0] + 1:hits[0] + 1] = add_lines
    return "\n".join(ls), "added"


def before_line(text, needle, add, marker, exact=False):
    if marker in text:
        return text, "already there"
    hits = lines_with(text, needle, exact)
    if len(hits) != 1:
        raise Fail("anchor %r found %d times" % (needle, len(hits)))
    ls = text.split("\n")
    add_lines = add[:-1].split("\n") if add.endswith("\n") else add.split("\n")
    ls[hits[0]:hits[0]] = add_lines
    return "\n".join(ls), "added"


def replace(text, old, new, marker):
    if marker in text:
        return text, "already there"
    n = text.count(old)
    if n != 1:
        raise Fail("text %r found %d times" % (old[:70], n))
    return text.replace(old, new), "changed"


RACES_CREW = (
    "\tlocal function crewPress()\n"
    "\t\t-- (crew comes later, user: \"For crew we weill do that later\"; no toast, no text)\n"
    "\tend\n"
)


def edits():
    """(main src path, [(label, fn(text) -> (text, note), required)])"""
    E = {}

    def add(rel, label, fn, required=True):
        E.setdefault(rel, []).append((label, fn, required))

    add("Shared/NetDefs.lua", "crew + code remotes",
        lambda t: after_line(t, "ClaimFreeReward = { rate = 1, args = {} },", hunk("netdefs_rows.lua"), "CrewCreate = {"))
    add("Server/Services/DataService.lua", "FIELD_OWNERS crew / codes",
        lambda t: after_line(t, 'tutorial = "TutorialService"', hunk("dataservice_owner.lua"), 'crew = "CrewService"'))
    add("Client/UI/PanelHost.lua", "MODULE Crew",
        lambda t: replace(t, 'Free = "FreeRewardPanel"', 'Free = "FreeRewardPanel", Crew = "CrewPanel"', 'Crew = "CrewPanel"'))
    add("Client/UI/PanelHost.lua", "API comment",
        lambda t: before_line(t, "-- API: PanelHost.open(name)", hunk("panelhost_comment.lua"), "Crew = UI/CrewPanel"))

    def crew_icon(t):
        if "DRAW.crew =" in t:
            return t, "already there (races)"
        return before_line(t, "-- Settings: a gear (ring + eight teeth).", hunk("shopicons_crew.lua"), "DRAW.crew =", exact=True)
    add("Client/UI/ShopIcons.lua", "DRAW.crew (fallback: the races port brings it)", crew_icon)
    add("Client/UI/ShopIcons.lua", "DRAW.codes",
        lambda t: before_line(t, "-- Settings: a gear (ring + eight teeth).", hunk("shopicons_codes.lua"), "DRAW.codes =", exact=True))

    add("Client/UI/SettingsPanel.lua", "header",
        lambda t: after_line(t, "-- Rows marked gamepadOnly (VIBRATION) show only while a controller is connected.",
                             hunk("settings_header.lua"), "-- CODES (ported 2026-11-06", exact=True))

    def requires(t):
        if "CodeConfig = require" in t:
            return t, "already there"
        add_text = hunk("settings_requires.lua")
        if "local Net = require" not in t:
            add_text = 'local Net = require(UIKit.Shared:WaitForChild("Net"))\n' + add_text
        return after_line(t, 'local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))', add_text,
                          "CodeConfig = require", exact=True)
    add("Client/UI/SettingsPanel.lua", "requires", requires)
    add("Client/UI/SettingsPanel.lua", "consts + the Discord policy check",
        lambda t: before_line(t, "local function controller(): any", hunk("settings_consts.lua"), "local DISCORD_ICON", exact=True))
    add("Client/UI/SettingsPanel.lua", "render: CODES under the rows",
        lambda t: before_line(t, "body.CanvasSize = UDim2.fromOffset(0, y)", "\ty = self:renderCodes(body, W, y, rows, rowH)\n",
                              "self:renderCodes(", exact=True))
    add("Client/UI/SettingsPanel.lua", "renderCodes / showAnswer / redeem",
        lambda t: before_line(t, "return SettingsPanel", hunk("settings_methods.lua"), "function SettingsPanel:renderCodes", exact=True))

    add("Client/Controllers/CarVisualController.lua", "require CrewConfig",
        lambda t: after_line(t, 'local Geometry = require(Shared:WaitForChild("RoadsterGeometry"))',
                             'local CrewConfig = require(Shared:WaitForChild("CrewConfig")) -- (the crew tag on the name: CrewConfig.tagRich)\n',
                             "CrewConfig = require", exact=True))
    add("Client/Controllers/CarVisualController.lua", "layoutPlate(plain)",
        lambda t: replace(t, "local function layoutPlate(label: TextLabel, badge: Frame, vip: boolean)\n",
                          "-- (plain: the name's text without its RichText marks, to measure)\n"
                          "local function layoutPlate(label: TextLabel, badge: Frame, vip: boolean, plain: string?)\n",
                          "plain: string?)"))
    add("Client/Controllers/CarVisualController.lua", "measure plain",
        lambda t: replace(t, "return TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(4000, 100)).X",
                          "return TextService:GetTextSize(plain or label.Text, size, label.Font, Vector2.new(4000, 100)).X",
                          "GetTextSize(plain or label.Text"))
    add("Client/Controllers/CarVisualController.lua", "the [TAG] before the name",
        lambda t: replace(t, '\t\tlabel.Text = (if aurora then AURORA_TAG else "") .. owner.DisplayName\n', hunk("cvc_refresh.lua"),
                          "CrewConfig.tagRich(tag)"))
    add("Client/Controllers/CarVisualController.lua", "layoutPlate call",
        lambda t: replace(t, '\t\tlayoutPlate(label, badge, owner:GetAttribute("VIP") == true)\n',
                          '\t\tlayoutPlate(label, badge, owner:GetAttribute("VIP") == true, lead .. (if tagged then "[" .. tag .. "] " else "") .. owner.DisplayName)\n',
                          'lead .. (if tagged then "["'))
    add("Client/Controllers/CarVisualController.lua", "CrewTag connection",
        lambda t: after_line(t, 'table.insert(rec.conns, owner:GetAttributeChangedSignal("VIP"):Connect(refreshName))',
                             '\ttable.insert(rec.conns, owner:GetAttributeChangedSignal("CrewTag"):Connect(refreshName))\n',
                             'GetAttributeChangedSignal("CrewTag")', exact=True))

    add("Client/UI/Hud.lua", "CREW opens the crew panel (on the races column)",
        lambda t: replace(t, RACES_CREW, hunk("hud_crewpress.lua"), 'ph.open("Crew")'))

    def hud_comment(t):
        if "CREW does nothing yet" not in t:
            return t, "nothing to change"
        return t.replace("CREW does nothing yet", 'CREW opens PanelHost "Crew" (UI/CrewPanel)'), "changed"
    add("Client/UI/Hud.lua", "header: what CREW does", hud_comment, required=False)

    def crew_art(t):
        if 'crew = "rbxassetid://105899331059417"' in t:
            return t, "already there (races)"
        return after_line(t, 'building = "rbxassetid://132523423343086",',
                          '\t-- the HUD\'s CREW cell and the CREW panel\'s title: NC_TRC_Icon_Crew, assets/icons/crew.png, North & Co.\n'
                          '\tcrew = "rbxassetid://105899331059417",\n',
                          'crew = "rbxassetid://105899331059417"', exact=True)
    add("Shared/ProgressConfig.lua", "Icons.crew (fallback: the races port brings it)", crew_art)
    return E


def new_files():
    out = []
    for rel, src in NEW:
        text, _, _ = read(os.path.join(COPY, src))
        if rel == "Shared/CrewConfig.lua":
            # (live: invite codes without vowels or Y, so a random code never spells a word)
            old = ('-- invite codes: Length characters from Alphabet (no I, O, 0, 1: they read alike when typed from a screenshot)\n'
                   'CrewConfig.Code = { Length = 6, Alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" }\n')
            new = ('-- invite codes: Length characters from Alphabet (no I, O, 0, 1: they read alike when typed from a screenshot; no\n'
                   '-- vowels or Y, so a random code never spells a word: 28 characters, about 480 million codes)\n'
                   'CrewConfig.Code = { Length = 6, Alphabet = "BCDFGHJKLMNPQRSTVWXZ23456789" }\n')
            if text.count(old) != 1:
                raise Fail("CrewConfig: the invite code alphabet line not found")
            text = text.replace(old, new).replace('-- " ab-c d2 3 " -> "ABCD23"', '-- " bc-d f2 3 " -> "BCDF23"')
        if rel == "Server/Services/CrewService.lua":
            old_start = "\tlocal rows = {}\n\tfor _, e in list do\n\t\tlocal id = tostring(e.key)\n\t\tlocal i = infoOf(id)\n"
            old_end = "\ttop.rows, top.at = rows, os.clock()\n"
            a = text.find(old_start)
            b = text.find(old_end, a)
            if a < 0 or b < 0 or text.count(old_start) != 1:
                raise Fail("CrewService: readTop's loop not found")
            text = text[:a] + hunk("crewservice_readtop.lua") + text[b + len(old_end):]
        out.append((rel, text))
    return out


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "stage"
    if mode not in ("stage", "main"):
        raise SystemExit("mode: stage | main")
    if mode == "main":
        lock = open(LOCK, encoding="utf-8").read() if os.path.exists(LOCK) else ""
        if ME not in lock:
            raise SystemExit("STOPPED: build/PORT_LOCK.txt doesn't hold this session's line: %r" % lock.strip())
    report, results, problems = [], {}, []
    for rel, items in edits().items():
        path = os.path.join(MAIN, rel)
        text, crlf, raw = read(path)
        cur = text
        for label, fn, required in items:
            try:
                cur, note = fn(cur)
                report.append("%-45s %-48s %s" % (rel, label, note))
            except Fail as e:
                report.append("%-45s %-48s FAILED: %s" % (rel, label, e))
                if required:
                    problems.append("%s: %s: %s" % (rel, label, e))
        results[rel] = (cur, crlf, raw, cur != text)
    news = []
    try:
        news = new_files()
    except Fail as e:
        problems.append(str(e))
    for rel, text in news:
        path = os.path.join(MAIN, rel)
        if os.path.exists(path):
            have, _, _ = read(path)
            if have != text:
                problems.append("%s already exists in main and differs" % rel)
                report.append("%-45s %-48s EXISTS, DIFFERENT" % (rel, "new file"))
            else:
                report.append("%-45s %-48s already there" % (rel, "new file"))
        else:
            report.append("%-45s %-48s new" % (rel, "new file"))
    print("\n".join(report))
    if mode == "stage":
        base = os.path.join(HERE, "stage", "src")
        if os.path.isdir(os.path.join(HERE, "stage")):
            shutil.rmtree(os.path.join(HERE, "stage"))
        for rel, (cur, crlf, raw, changed) in results.items():
            p = os.path.join(base, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w", encoding="utf-8", newline="") as f:
                f.write(cur.replace("\n", "\r\n") if crlf else cur)
        for rel, text in news:
            p = os.path.join(base, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w", encoding="utf-8", newline="") as f:
                f.write(text)
        print("\nSTAGED in port/stage/src" + (" WITH PROBLEMS:\n- " + "\n- ".join(problems) if problems else " (no problems)"))
        return
    if problems:
        raise SystemExit("\nSTOPPED, nothing written:\n- " + "\n- ".join(problems))
    pre = os.path.join(HERE, "pre_main")
    if os.path.isdir(pre):
        shutil.rmtree(pre)
    push = []
    for rel, (cur, crlf, raw, changed) in results.items():
        if not changed:
            continue
        p = os.path.join(pre, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "wb") as f:
            f.write(raw)
        push.append({"path": dm_path(rel), "file": "src/" + rel, "expect": "pre_main/" + rel})
    for rel, text in news:
        if not os.path.exists(os.path.join(MAIN, rel)):
            push.append({"path": dm_path(rel), "file": "src/" + rel, "expect": False})
    # write: changed files first, then the new ones
    for rel, (cur, crlf, raw, changed) in results.items():
        if changed:
            with open(os.path.join(MAIN, rel), "w", encoding="utf-8", newline="") as f:
                f.write(cur.replace("\n", "\r\n") if crlf else cur)
    for rel, text in news:
        p = os.path.join(MAIN, rel)
        if not os.path.exists(p):
            with open(p, "w", encoding="utf-8", newline="") as f:
                f.write(text)
    with open(os.path.join(HERE, "push_list.json"), "w", encoding="utf-8") as f:
        json.dump(push, f, indent=1)
    print("\nWRITTEN into main's src: %d files (push_list.json)" % len(push))


if __name__ == "__main__":
    main()
