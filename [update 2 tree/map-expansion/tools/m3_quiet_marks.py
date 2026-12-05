"""m3_quiet_marks.py (coordinator, 2026-11-24): the things to do become QUIET map marks.
User, playing: "fix map, we dont need that many turbine dots. Remember the dots are things that people can do ->
interactive like quests , bank roberies etc, maybe we have like a weaker maybe no backdrops for these places to indicate
but show they arent as impoact ful as others"; asked which to take off the map: "Keep all, just weaker".
Applies old -> new text pairs (each old text exactly once) to the three staged map scripts in
fixes/stage_mapbadges2/src/Client/UI/ and writes the MinimapPOI pairs to fixes/stage_mapbadges2/edits_quiet.json (for
the stored copy ServerStorage.MT2Assets.MapOriginals.MinimapPOI).
usage: python -I tools/m3_quiet_marks.py   (from [update 2 tree/map-expansion)"""
import json
from pathlib import Path

ST = Path("fixes/stage_mapbadges2")
UI = ST / "src/Client/UI"

ICONS = [(
    "\treturn b\nend\n\nreturn MapIcons\n",
    "\treturn b\nend\n\n"
    "-- The QUIET map mark (2026-11-24; the user, of the things to do: \"maybe we have like a weaker maybe no backdrops for\n"
    "-- these places to indicate but show they arent as impoact ful as others\"): no coloured disc, no lip, rim or shadow:\n"
    "-- the icon alone in `color` on a faint dark disc (so it still reads over a road or water). The icon is 0.8 of the\n"
    "-- mark (a badge's is 0.66): a mark a step smaller than a badge carries the same picture at the same pixels.\n"
    "-- mark:FindFirstChild(\"Face\") is the faint disc, \"Icon_<name>\" the icon.\n"
    "function MapIcons.mark(parent: Instance?, size: number, name: string, color: Color3, pos: UDim2?, ink: Color3?): any\n"
    "\tlocal b = frame(parent, {\n"
    "\t\tName = \"Mark_\" .. name, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),\n"
    "\t\tPosition = pos or UDim2.fromScale(0.5, 0.5),\n"
    "\t})\n"
    "\tlocal face = frame(b, {\n"
    "\t\tName = \"Face\", BackgroundTransparency = 0.5, BackgroundColor3 = Color3.fromRGB(10, 12, 16), Size = UDim2.fromScale(1, 1),\n"
    "\t\tAnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),\n"
    "\t})\n"
    "\tcorner(face, \"full\")\n"
    "\tlocal icon = MapIcons.draw(name, face, math.floor(size * 0.8 + 0.5), ink or color)\n"
    "\ticon.ZIndex = face.ZIndex\n"
    "\treturn b\n"
    "end\n\nreturn MapIcons\n",
)]

POI = [
    (
        "MinimapPOI.STEP = 1\n"
        "function MinimapPOI.sizeOf(p: any, lit: boolean, dM: number, dQ: number): number\n"
        "\tlocal d = if lit then dM else dQ\n"
        "\tif p.minor and MinimapPOI.STEP ~= 1 then\n"
        "\t\td = math.floor(d * MinimapPOI.STEP + 0.5)\n"
        "\tend\n"
        "\treturn d\n"
        "end\n",
        "MinimapPOI.STEP = 1\n"
        "-- QUIET MARKS (2026-11-24; the user, of the things to do: \"Remember the dots are things that people can do ->\n"
        "-- interactive like quests , bank roberies etc, maybe we have like a weaker maybe no backdrops for these places to\n"
        "-- indicate but show they arent as impoact ful as others\"; asked which to take off the map: \"Keep all, just weaker\").\n"
        "-- A row with `quiet = true` (every thing to do; a store is a robbery and keeps its badge) is drawn by MapIcons.mark:\n"
        "-- its icon in its colour on a faint dark disc, QUIET_STEP of a badge across (the icon keeps its pixels: a mark's\n"
        "-- icon is 0.8 of it, a badge's 0.66).\n"
        "MinimapPOI.QUIET_STEP = 0.85\n"
        "function MinimapPOI.sizeOf(p: any, lit: boolean, dM: number, dQ: number): number\n"
        "\tlocal d = if lit then dM else dQ\n"
        "\tif p.minor and MinimapPOI.STEP ~= 1 then\n"
        "\t\td = math.floor(d * MinimapPOI.STEP + 0.5)\n"
        "\tend\n"
        "\tif p.quiet then\n"
        "\t\td = math.floor(d * MinimapPOI.QUIET_STEP + 0.5)\n"
        "\tend\n"
        "\treturn d\n"
        "end\n"
        "-- (a place's marker on either map: a quiet row's mark, else the badge)\n"
        "function MinimapPOI.draw(p: any, parent: Instance?, d: number, color: Color3, pos: UDim2?, ink: Color3?): any\n"
        "\tif p.quiet and MapIcons.mark then\n"
        "\t\treturn MapIcons.mark(parent, d, p.icon, color, pos, ink)\n"
        "\tend\n"
        "\treturn MapIcons.badge(parent, d, p.icon, color, pos, ink)\n"
        "end\n",
    ),
    (
        'id = "Act_" .. row.id, kind = "activity", icon = "act_" .. tostring(row.kind), minor = true, at = at,',
        'id = "Act_" .. row.id, kind = "activity", icon = "act_" .. tostring(row.kind), minor = true, quiet = true, at = at,',
    ),
    (
        'id = "Act_LABS", kind = "activity", icon = "act_labs", minor = true, at = sum / #ids,',
        'id = "Act_LABS", kind = "activity", icon = "act_labs", minor = true, quiet = true, at = sum / #ids,',
    ),
    (
        "\t\t\titem.badge = MapIcons.badge(mm.marks, d, p.icon, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)\n",
        "\t\t\titem.badge = MinimapPOI.draw(p, mm.marks, d, MinimapPOI.placeColor(p, lit), canvasPos(mm, at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)\n",
    ),
]

WORLD = [(
    "\tit.badge = MapIcons.badge(S.marks, d, p.icon, color, canvasPos(at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK)\n",
    "\tit.badge = MinimapPOI.draw(p, S.marks, d, color, canvasPos(at.X, at.Z), if lit then nil else MinimapPOI.GREY_INK) -- (QUIET MARKS 2026-11-24)\n",
)]


def apply(name, pairs):
    path = UI / name
    text = path.read_bytes().decode("utf-8")
    crlf = "\r\n" in text
    if crlf:
        text = text.replace("\r\n", "\n")
    for old, new in pairs:
        n = text.count(old)
        if n != 1:
            if text.count(new) == 1:
                print(f"  {name}: already applied: {old[:50]!r}")
                continue
            raise SystemExit(f"{name}: old text found {n} times: {old[:70]!r}")
        text = text.replace(old, new)
    if crlf:
        text = text.replace("\n", "\r\n")
    path.write_bytes(text.encode("utf-8"))
    print(f"{name}: {len(pairs)} pairs, {path.stat().st_size} bytes")


apply("MapIcons.lua", ICONS)
apply("MinimapPOI.lua", POI)
apply("WorldMap.lua", WORLD)
(ST / "edits_quiet.json").write_text(json.dumps([[a, b] for a, b in POI], indent=1), encoding="utf-8")
print("edits_quiet.json written")
