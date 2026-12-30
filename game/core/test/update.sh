#!/bin/bash
# Updates a copy of the built Mac app from a local server: core/test/update.sh <empty work folder> good|bad
# HOME points into the work folder, so the player's own files stay untouched.
cd "$(dirname "$0")/../.." || exit 1
W=${1:?work folder}; KIND=${2:-good}; PORT=8765; PY=/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13
U="$W/home/Library/Application Support/Godot/app_userdata/Jetfly"
mkdir -p "$W/apps" "$U"; printf '[s]\n\nfullscreen=false\nquality=0\nvol_master=0.0\n' > "$U/settings.cfg"
[ -d "$W/apps/Jetfly.app" ] || cp -cR ../build/Jetfly.app "$W/apps/"
old=$(stat -f %i "$W/apps/Jetfly.app")
$PY core/test/update_server.py $PORT ../build/Jetfly-mac.zip Jetfly-mac.zip "$KIND" & server=$!
sleep 4
HOME="$W/home" tools/limit 570 "$W/apps/Jetfly.app/Contents/MacOS/Jetfly" --resolution 640x360 -- --update-from=http://127.0.0.1:$PORT/latest.json --update-quit > "$W/$KIND.log" 2>&1 & game=$!
for i in $(seq 560); do sleep 1; kill -0 $game 2>/dev/null || break; grep -q "UPDATE state 7" "$W/$KIND.log" && break; done
grep UPDATE "$W/$KIND.log"
pkill -P $game 2>/dev/null; wait $game 2>/dev/null; kill $server
for i in $(seq 30); do [ -f "$U/update/result.txt" ] && break; sleep 0.5; [ "$KIND" = bad ] && break; done
new=$(stat -f %i "$W/apps/Jetfly.app")
echo "result: $(cat "$U/update/result.txt" 2>/dev/null)   app folder $old -> $new"; ls -A "$W/apps"
codesign --verify --deep "$W/apps/Jetfly.app" && echo "signature ok"
