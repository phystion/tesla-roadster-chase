# Studio rules for module agents

Studio target: the unsaved place **Place1** with `ReplicatedStorage.RoadsterEscape`.
Use only the `mcp__robloxstudio__*` tools with `instance_id = "instance:iai-msp"`. Confirm with `get_connected_instances` that this id is still named "Place1" before your first call. **Never touch any other Studio instance** (Build a car, CarPack, Dive for Eggs, and so on). Do not use `mcp__Roblox_Studio__execute_luau` (denied).

Several agents share this one Studio, so these rules prevent collisions.

1. **Never start Play or Run**, never use the device simulator, and never stop a playtest. Only the coordinator does play tests; Play mode locks the Edit DataModel for everyone.
2. **Never edit scripts in the place** (no `.Source` writes, no `UpdateSourceAsync`, no set_script_source). Edit your file under `src\`; the coordinator syncs it. Any write to script source opens editor tabs that blank everyone's screenshots.
3. **Build only inside your own lab folder** in Workspace: `workspace._CarLab`, `workspace._WorldLab`, or `StarterGui._UILab`. Delete it when you finish. Do not change Lighting, Baseplate, the RoadsterEscape folder or anything else in the place, unless your brief says so.
4. **Screen lock before anything that changes the viewport** (moving the edit camera, showing test UI). Acquire, then capture, then release, every time:
   ```lua
   -- acquire (returns "ok" or "busy <owner>"; if busy, wait ~20 s and retry)
   local ws = workspace
   local owner, untilT = ws:GetAttribute("ScreenLock"), ws:GetAttribute("ScreenLockUntil") or 0
   if owner and owner ~= "car" and os.clock() < untilT then return "busy "..owner end
   ws:SetAttribute("ScreenLock", "car"); ws:SetAttribute("ScreenLockUntil", os.clock() + 60)
   local cam = ws.CurrentCamera
   cam.Focus = CFrame.new(target)                  -- set Focus first or Studio re-aims the camera
   cam.CFrame = CFrame.lookAt(eye, target)
   return "ok"
   ```
   Then `capture_screenshot`, then release with `workspace:SetAttribute("ScreenLock", nil)`. Use your own owner name ("car", "world", "ui"). Never hold the lock longer than one capture sequence (about 60 s).
5. **Syntax check without creating scripts.** A local file server exposes the project at `http://127.0.0.1:58761/` (for example `http://127.0.0.1:58761/src/Visuals.lua`):
   ```lua
   local src = game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/src/Visuals.lua", true)
   local fn, err = loadstring(src)
   return fn and "OK" or err
   ```
   To exercise a module in Edit mode, call `fn()` to get the module table and use it. For modules that `require(script.Parent.X)`, inject what they need instead. If the file server is down, tell the coordinator rather than starting your own.
6. Never write emoji or non-BMP characters literally inside `execute_luau` code (the call hangs). Use `utf8.char(...)`.
7. Keep each `execute_luau` under about 30 s of work; yield with `task.wait()` in long builds.
8. **Creator Store assets:** only if your brief allows it. Search, then use `get_asset_details` to confirm the creator and `hasScripts = false`, then preview. Strip every Script, LocalScript, ModuleScript and PackageLink before use, and record the asset ids in your report.
