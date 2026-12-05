# Tesla Roadster Chase

Source and working files for the Roblox game **Tesla Roadster Chase** (internal name: Roadster Escape).

## What is here

| Folder | What it holds |
| --- | --- |
| `src/` | The game's scripts, mirrored from Studio by DataModel path |
| `build/` | Build, pack, push and check tools (`build/tools/pack.py`, `verify_all.lua`, map builders) |
| `[update 2 tree/` | Map expansion, new cities, quests and their builders, contracts and reports |
| `[UPDATE TREES/` | Feature work done in local copies (cops, heist, races, future cars, admin events) |
| `[ new models/` | Car model place files |
| `assets/` | Map model files (`.rbxm`); pictures are not in the repo |
| `docs/`, `tests/`, `prompts/` | Notes, checks and briefs |
| `CLAUDE.md` | The project's running record: publish state, rules and decisions |
| `*.rbxl` | Local place files (the live place itself is on Roblox) |

## What is not here

Left on disk only, by `.gitignore`: `backups/`, `video/`, the Premiere and music folders, and all pictures, sound,
video, 3D source files and generated data caches. Add them later with Git LFS if they should be stored too.

## Notes

- Files are stored byte for byte (`.gitattributes`: no line-ending conversion).
- Never rename the data store `RoadsterEscapeOpen_v1`: that would wipe player data.
