#!/bin/sh
# ui agent: copy my pushed files from src to pushed (run after an ok push)
cd "$(dirname "$0")/.."
for p in ReplicatedStorage/Shared/Race/RaceUIConfig StarterPlayer/StarterPlayerScripts/Controllers/RaceController StarterPlayer/StarterPlayerScripts/UI/RaceKit StarterPlayer/StarterPlayerScripts/UI/RaceAlerts StarterPlayer/StarterPlayerScripts/UI/RaceMoments StarterPlayer/StarterPlayerScripts/UI/RaceHud StarterPlayer/StarterPlayerScripts/UI/RacesPanel StarterPlayer/StarterPlayerScripts/UI/PanelHost StarterPlayer/StarterPlayerScripts/Controllers/DriveController StarterPlayer/StarterPlayerScripts/Controllers/TrafficController StarterPlayer/StarterPlayerScripts/UI/RoadButton StarterPlayer/StarterPlayerScripts/Controllers/PoliceController; do
  mkdir -p "pushed/$(dirname "$p")"
  cp "src/$p.lua" "pushed/$p.lua"
done
echo copied
