"""Adds two notes to this job's PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes and CRLF kept): the world
layout approved 2026-11-21 ~12:18Z, and the world map's least road width pushed 12:45Z."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "THE WORLD LAYOUT CHANGED, APPROVED, NOT BUILT (same day, ~12:18Z; the user: \"put downtown dead center, and halo "
    "more top right in that gap\"; asked with the picture `[update 2 tree\\map-expansion\\frame_overview.png`: \"Yes, "
    "build this\", Coral Key \"Leave it\"): the world box is x -30,000 .. 30,000, z -12,000 .. 12,000 with Downtown at "
    "its centre; HALO CITY WILL BE MOVED AS BUILT by (+2,048, 0, -5,120) (its old ground becomes a town of houses); "
    "Jackpot City (the Las Vegas strip) north of Downtown, three towns, Neon Harbor 23,500 west, Summit City 23,500 "
    "east; every coordinate in `tools\\frame_overview.py`, the record in NOTES.md \"SECOND SESSION\" / \"AFTER THE "
    "YES\", the builders being written from `contracts\\D_halo_move.md` and `E_mainland_frame.md`. Also the user: \"if "
    "you make a neighborhood make it so you can crash into fences , etc and other items whatever you use in the "
    "cities\". PUSHED, NOT PUBLISHED (12:45Z, under the lock; code by an Opus subagent from "
    "`contracts\\F_maps_min_width.md`, read line by line): THE WORLD MAP NEVER DRAWS A ROAD UNDER A LEAST WIDTH: "
    "`UI/MapLayers` `MapLayers.LEAST = { highway = 2.0, road = 1.0, step = 1.15 }` (screen px) + `layers:zoom(px)`, "
    "called by `UI/WorldMap` on every view change; the least widths change only when the zoom crosses a x1.15 step, "
    "then only the road frames of the tiles in view are resized; the HUD minimap never calls it. `94_map_check.lua` "
    "\"stage\" (Studio's scripts against the staged ones, before the push): the minimap 0 frames differ of 619 / 570 "
    "/ 206 (PC) and 521 / 570 / 122 (phone); at zooms where the real width is larger 0 fills drawn otherwise; today's "
    "world on the phone at the whole-world zoom: a highway 1.13 -> 2.09 px, a 36 street 0.62 -> 1.05; a pretend 60,000 "
    "x 24,000 world on the phone: 0.56 -> 2.10 and 0.31 -> 1.05; one zoom step at the whole-world zoom writes up to "
    "1,584 road frames (its cost on a low-end phone is unmeasured). Not seen on screen. Before: "
    "`backups\\2026-11-21-map-expansion-stage1\\pre_minwidth\\`; undo: push those two back, or set both LEAST widths "
    "to 0. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
