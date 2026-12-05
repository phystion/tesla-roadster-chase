# Roadster V2 port, follow-up (2026-11-06 ~17:5xZ): the last two images' ids, uploaded on the user's "Upload the other two" (each read back pixel-exact,
# North & Co. Games). Writes main's src (CardArt, ProgressConfig) and merge_main.py's two hunks the same way, so a re-run of merge_main.py says "already in".
#   python -I ids_followup.py [--dry]
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\src"
DRY = "--dry" in sys.argv

CARD_OLD = 'body_roadster = "", body_v2 = "rbxassetid://140418666909755",'
CARD_NEW = 'body_roadster = "rbxassetid://138251805099212", body_v2 = "rbxassetid://140418666909755",'
CARD_C_OLD = '-- Roadster V2 ("" = not uploaded: the card draws the car itself). NC_TRC_Card_Car_V2 (North & Co., read back pixel-exact)'
CARD_C_NEW = '-- Roadster V2 ("" = not uploaded: the card draws the car itself). NC_TRC_Card_Car_Roadster / _V2 (North & Co., read back pixel-exact)'
ICON_OLD = 'crate_premium = "", -- (2026-11-06, Astra: assets\\icons\\crate_premium.png; "" = the drawn crate until it is uploaded)'
ICON_NEW = 'crate_premium = "rbxassetid://105128485570932", -- (2026-11-06, Astra: assets\\icons\\crate_premium.png, NC_TRC_Icon_CratePremium on North & Co.)'


def load(p):
    s = open(p, encoding="utf-8", newline="").read()
    return s.replace("\r\n", "\n"), "\r\n" in s


def save(p, s, crlf):
    if DRY:
        return
    if crlf:
        s = s.replace("\n", "\r\n")
    open(p, "w", encoding="utf-8", newline="").write(s)


def rep(s, a, b, what):
    n = s.count(a)
    assert n == 1, (what, "count", n)
    return s.replace(a, b)


# main's src
p = os.path.join(SRC, "Client", "UI", "CardArt.lua")
s, crlf = load(p)
s = rep(s, CARD_OLD, CARD_NEW, "CardArt ids")
s = rep(s, CARD_C_OLD, CARD_C_NEW, "CardArt comment")
save(p, s, crlf)
p = os.path.join(SRC, "Shared", "ProgressConfig.lua")
s, crlf = load(p)
s = rep(s, ICON_OLD, ICON_NEW, "ProgressConfig icon")
save(p, s, crlf)

# merge_main.py: the same text inside its hunks (the icon line's backslashes are written doubled there)
p = os.path.join(HERE, "merge_main.py")
s, crlf = load(p)
s = rep(s, CARD_OLD, CARD_NEW, "merge CardArt ids")
s = rep(s, CARD_C_OLD, CARD_C_NEW, "merge CardArt comment")
s = rep(s, ICON_OLD.replace("\\", "\\\\"), ICON_NEW.replace("\\", "\\\\"), "merge icon")
save(p, s, crlf)
print("dry ok" if DRY else "written")
