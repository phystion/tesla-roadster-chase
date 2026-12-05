# B3: two copies of tools/g2_check.luau, only the module map changed (nothing else in the file):
#   g2_src.luau  every module from today's src (ActivityService too): the baseline of today
#   g2_b3.luau   the same, with the staged Shared/ActivityKinds/Bowl, Lib/Activity/Bowl and Services/ActivityService of
#                fixes/stage_bowlpins/src in place of the originals
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
src = open(os.path.join(MX, "tools", "g2_check.luau"), "r", newline="").read()

def variant(stage_keys):
    out = src
    # every FILES entry from SRC (stage_activities2's Activities / ActivityRules / Updraft equal src: checked by the report)
    out = re.sub(r'(\["[^"]+"\] = )ST \.\. ', r'\1SRC .. ', out)
    for key, rel in stage_keys:
        pat = r'(\["' + re.escape(key) + r'"\] = )SRC \.\. "[^"]+"'
        out, n = re.subn(pat, r'\1B3 .. "' + rel + '"', out)
        assert n == 1, key
    out = out.replace('local PRE = WORK .. "fixes/stage_activities2/pre/src/"',
                      'local PRE = WORK .. "fixes/stage_activities2/pre/src/"\nlocal B3 = WORK .. "fixes/stage_bowlpins/src/"', 1)
    return out

STAGED = [
    ("ReplicatedStorage.Shared.ActivityKinds.Bowl", "Shared/ActivityKinds/Bowl.lua"),
    ("ServerScriptService.Lib.Activity.Bowl", "Server/Lib/Activity/Bowl.lua"),
    ("ServerScriptService.Services.ActivityService", "Server/Services/ActivityService.lua"),
]
for name, keys in (("g2_src.luau", []), ("g2_b3.luau", STAGED)):
    with open(os.path.join(HERE, name), "w", newline="") as f:
        f.write(variant(keys))
    print("written", name)
