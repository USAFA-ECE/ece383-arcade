#!/usr/bin/env bash
# Run one emulator game on the Pi's screen, then hand the screen back to the menu.
#   usage: emu-launch.sh /path/to/rom
# - Freezes the kiosk browser while the game runs (frees the CPU; nothing keeps
#   running in the background) and thaws it afterwards, however the game ends.
# - Starts tools/emu-exit-watch.py so holding SELECT + START quits the game.
# - Settings, including the controller key mapping, come from
#   emulation/mednafen.settings in this repository.
# Writes /tmp/arcade-emu.pid while running and /tmp/arcade-emu.last ("exit-code seconds").
set -u
ROM="${1:?usage: emu-launch.sh ROM}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EMU=/usr/games/mednafen
PIDF=/tmp/arcade-emu.pid
LAST=/tmp/arcade-emu.last

exec 9>/tmp/arcade-emu.lock
flock -n 9 || exit 3                      # already running
[ -x "$EMU" ] || { echo "127 0" > "$LAST"; exit 127; }
[ -f "$ROM" ] || { echo "2 0" > "$LAST"; exit 2; }

export DISPLAY="${DISPLAY:-:0}" XAUTHORITY="${XAUTHORITY:-$HOME/.Xauthority}"
args=()
while read -r key value; do
  [[ -z "$key" || "$key" == \#* ]] || args+=("-$key" "$value")
done < "$ROOT/emulation/mednafen.settings"

thaw() { pkill -CONT -x chromium 2>/dev/null; rm -f "$PIDF"; }
trap thaw EXIT
trap 'exit 1' INT TERM
echo $$ > "$PIDF"; rm -f "$LAST"

sleep 0.6                                  # let the menu draw its "playing" message
pkill -STOP -x chromium 2>/dev/null
start=$(date +%s)
"$EMU" "${args[@]}" "$ROM" > /tmp/arcade-emu.log 2>&1 &
mp=$!
python3 "$ROOT/tools/emu-exit-watch.py" "$mp" 1.0 &
wp=$!
( sleep 3; xdotool search --onlyvisible --class mednafen windowfocus 2>/dev/null ) &
wait "$mp"; code=$?
wait "$wp" 2>/dev/null                      # the watcher also waits for the buttons to be released
echo "$code $(( $(date +%s) - start ))" > "$LAST"
