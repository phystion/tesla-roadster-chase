# make_studio_checks.py  (contract S4b, 2026-11-25): THE GARAGE-BANK JOB'S STUDIO CHECKS FOR THE HALO BANK, as copies of the
# standing tools (backups/2026-11-20-garage-bank/tools: place_check, heist_check, alarm_check, clerk_check; never edited)
# with ONLY the lines below changed (each anchor must be found exactly once, or nothing is written). Writes check/studio/.
#   python -I -B check/make_studio_checks.py
# Run in Studio (edit mode, read only) as the v10 report says, from this folder through the relay, e.g.
#   _G.GB_PREVIEW = pv; _G.GB_BANK = "halo"; loadstring(game:GetService("HttpService"):GetAsync(
#     "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/check/studio/place_check.lua", true))()
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", ".."))
TOOLS = os.path.join(ROOT, "backups", "2026-11-20-garage-bank", "tools")
OUT = os.path.join(HERE, "studio")
ST = "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/src/"
M = "HALO ROBBERY 2026-11-25"

PATCHES = {
    "place_check.lua": [
        # 1. a bank whose lamps are client-made lays none (S4b), the others as before
        ('ok(lampN >= 6 and leak == 0, leak .. " of " .. lampN .. " bank lamps can reach outside")',
         'if GB:GetAttribute("ClientLamps") == true then -- (%s: its lamps are client-made: none may be laid)\n'
         '\tok(lampN == 0, lampN .. " lamps laid in a bank whose lamps are client-made (want 0)")\n'
         'else\n'
         'ok(lampN >= 6 and leak == 0, leak .. " of " .. lampN .. " bank lamps can reach outside")\n'
         'end' % M),
        # 2. Downtown's side of the comparison, for the halo shell: what the shell does not lay (the kit's pieces from y 15 up:
        #    its two upper rings and the cornice ring; the classical portico) and, with client lamps, the ceiling's lamps
        ('\t\tlocal A, X = DT:GetDescendants(), {}\n',
         '\t\tlocal A, X = DT:GetDescendants(), {}\n'
         '\t\tif GB:GetAttribute("Shell") == "halo" or GB:GetAttribute("ClientLamps") == true then -- (%s)\n'
         '\t\t\tlocal halo = GB:GetAttribute("Shell") == "halo"\n'
         '\t\t\tlocal PORTICO = { Beam = true, ReturnW = true, ReturnE = true, Cornice = true, PedimentW = true, PedimentE = true, Medallion = true }\n'
         '\t\t\tlocal DKit = DT:FindFirstChild("Kit")\n'
         '\t\t\tlocal keep, dropped = {}, 0\n'
         '\t\t\tfor _, a in A do\n'
         '\t\t\t\tlocal drop = false\n'
         '\t\t\t\tif halo then\n'
         '\t\t\t\t\tlocal nm = a.Name\n'
         '\t\t\t\t\tif a.Parent and a.Parent.Name == "Front" and (PORTICO[nm] or nm:match("^ColBase") or nm:match("^ColShaft") or nm:match("^ColCap")) then drop = true end\n'
         '\t\t\t\t\tlocal piece: Instance? = a\n'
         '\t\t\t\t\twhile piece and piece.Parent ~= DKit do piece = piece.Parent end\n'
         '\t\t\t\t\tif piece and piece:IsA("Model") and (piece :: Model):GetPivot().Position.Y >= 14.9 then drop = true end\n'
         '\t\t\t\tend\n'
         '\t\t\t\tif GB:GetAttribute("ClientLamps") == true and (a:IsA("Light") or (a:IsA("Attachment") and a.Name == "Lamp" and a.Parent ~= nil and a.Parent.Name == "Ceiling")) then drop = true end\n'
         '\t\t\t\tif drop then dropped += 1 else keep[#keep + 1] = a end\n'
         '\t\t\tend\n'
         '\t\t\tA = keep\n'
         '\t\t\tnotes[#notes + 1] = string.format("  S4b: %%d of Downtown\'s instances left out of the comparison (what the halo shell / client lamps do not lay)", dropped)\n'
         '\t\tend\n' % M),
        # 3. the halo shell's own parts (attribute HaloShell) are not Downtown's: left out, checked on their own (4)
        ('if at:GetAttribute("OpenSide") == true or at:GetAttribute("V10Plinth") == true then extra = true break end',
         'if at:GetAttribute("OpenSide") == true or at:GetAttribute("V10Plinth") == true or at:GetAttribute("HaloShell") == true then extra = true break end -- (%s: + HaloShell)' % M),
        # 4. the halo shell on its own, and 5. the BankHeist row read from the STAGE (the same file as src after the push)
        ('\t-- its row in Shared/BankHeist (disk): the path to its frame part, its mark = its front door\n',
         '\tif GB:GetAttribute("Shell") == "halo" then -- (%s) THE HALO SHELL on its own\n'
         '\t\tlocal hp, neon, lt = 0, 0, 0\n'
         '\t\tfor _, d in GB.Bank:GetDescendants() do\n'
         '\t\t\tif d:IsA("BasePart") then\n'
         '\t\t\t\tif d:GetAttribute("HaloShell") == true then hp += 1 end\n'
         '\t\t\t\tif d.Material == Enum.Material.Neon then neon += 1 end\n'
         '\t\t\telseif d:IsA("Light") then lt += 1 end\n'
         '\t\tend\n'
         '\t\tok(hp >= 36 and neon == 0 and lt == 0, string.format("S4b: the halo shell: %%d parts marked HaloShell (36; more only if the ring fell back to boxes), %%d Neon parts in the bank, %%d lights (want 0, 0)", hp, neon, lt))\n'
         '\t\tnotes[#notes + 1] = string.format("  S4b THE HALO SHELL: %%d parts marked HaloShell; Neon %%d; lights %%d", hp, neon, lt)\n'
         '\tend\n'
         '\t-- its row in Shared/BankHeist (disk): the path to its frame part, its mark = its front door\n' % M),
        ('"http://127.0.0.1:58761/src/Shared/BankHeist.lua?t="', '"http://127.0.0.1:58761/%sShared/BankHeist.lua?t="' % ST),
    ],
    "heist_check.lua": [
        ('local BH_FILE = if _G.GB_HEIST_STAGE then "backups/2026-11-20-garage-bank/stage_v10/src/Shared/BankHeist.lua" else "src/Shared/BankHeist.lua"',
         'local BH_FILE = if _G.GB_HEIST_STAGE then "%sShared/BankHeist.lua" else "src/Shared/BankHeist.lua" -- (%s: the stage\'s)' % (ST, M)),
        ('\tlast = { lane = 3, kinds = { "rise", "blink", "rise", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },\n}\n',
         '\tlast = { lane = 3, kinds = { "rise", "blink", "rise", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },\n}\n'
         '-- %s: HALO CITY\'s bank, THE DOUBLE HELIX, on the same hall (Downtown\'s rest spots); its last stretch: THE ORBIT, THE\n'
         '-- RING, THE LIFT, THE SCANNER (no bank\'s order before it)\n'
         'PLANS.halo = {\n'
         '\town = true,\n'
         '\trest = PLANS.downtown.rest,\n'
         '\tlast = { lane = 3, kinds = { "post", "blink", "rise", "sweep" }, door = PLANS.downtown.last.door, wall = 62 },\n'
         '}\n' % M),
    ],
    "alarm_check.lua": [
        ('local SRC = if STAGE10 then "backups/2026-11-20-garage-bank/stage_v10/src/" else "src/"',
         'local SRC = if STAGE10 then "%s" else "src/" -- (%s: the stage\'s)' % (ST, M)),
        ('torch = 8, snowflake = 8, lucky7 = 6,', 'torch = 8, snowflake = 8, core = 8, lucky7 = 6,'),
        ('for ix, id in { "downtown", "jackpot", "coral", "neon", "summit" } do -- (v10: + Neon Harbor\'s, Summit City\'s)',
         'for ix, id in { "downtown", "jackpot", "coral", "neon", "summit", "halo" } do -- (v10: + Neon Harbor\'s, Summit City\'s; %s: + Halo City\'s)' % M),
        ('okI(kinds.downtown == "diamond" and kinds.jackpot == "chips" and kinds.coral == "pearl" and kinds.neon == "torch" and kinds.summit == "snowflake",',
         'okI(kinds.downtown == "diamond" and kinds.jackpot == "chips" and kinds.coral == "pearl" and kinds.neon == "torch" and kinds.summit == "snowflake" and kinds.halo == "core", -- (%s: + core)' % M),
        ('attrs.BankDiamond, attrs.MissionId, attrs.BankReadyAt, attrs.BankReadyAt_jackpot, attrs.BankReadyAt_coral = nil, nil, nil, nil, nil',
         'attrs.BankDiamond, attrs.MissionId, attrs.BankReadyAt, attrs.BankReadyAt_jackpot, attrs.BankReadyAt_coral = nil, nil, nil, nil, nil\n\tattrs.BankReadyAt_halo = nil -- (%s)' % M),
    ],
    "clerk_check.lua": [
        ('local SHARED10 = if STAGE10 then "backups/2026-11-20-garage-bank/stage_v10/src/Shared/" else "src/Shared/"',
         'local SHARED10 = if STAGE10 then "%sShared/" else "src/Shared/" -- (%s: the stage\'s)' % (ST, M)),
        ('{ { "jackpot", "croupier" }, { "coral", "summer" }, { "neon", "nightshift" }, { "summit", "lodge" } } do -- (v10: + the two new banks)',
         '{ { "jackpot", "croupier" }, { "coral", "summer" }, { "neon", "nightshift" }, { "summit", "lodge" }, { "halo", "helix" } } do -- (v10: + the two new banks; %s: + Halo City\'s)' % M),
    ],
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, pats in PATCHES.items():
        text = open(os.path.join(TOOLS, name), encoding="utf-8", newline="").read()
        text = text.replace("\r\n", "\n")
        for old, new in pats:
            k = text.count(old)
            assert k == 1, "%s: the anchor is there %d times: %r" % (name, k, old[:90])
            text = text.replace(old, new)
        head = "-- %s: A COPY of backups/2026-11-20-garage-bank/tools/%s for Halo City's bank (contract S4b), written by\n" \
               "-- fixes/stage_halo_robbery/check/make_studio_checks.py: %d lines changed there (each marked %s); every other line is the standing tool's.\n" % (M, name, len(pats), M)
        open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n").write(head + text)
        print("written check/studio/%s (%d patches)" % (name, len(pats)))


if __name__ == "__main__":
    main()
