#!/usr/bin/env bash
# Tell the Due whether the Pi is on screen. Run by pi/arcade-hdmi-mode.service.
#
# The cabinet's HDMI switch only reports the selected source as connected, so
# the Pi's HDMI hotplug status says which device is showing:
#   connected    -> Pi on screen   -> GPIO17 = PI_LEVEL    -> keys go to the Pi
#   disconnected -> FPGA on screen -> GPIO17 = other level -> no keys to the Pi
# controllers/due_interface.c sends keys to the Pi while D8 is LOW, so
# PI_LEVEL defaults to LOW. ARCADE_PI_LEVEL=high inverts it.
# After the Pi comes on screen, keys stay blocked for GUARD_MS milliseconds (default 250)
# before reaching the Pi. This covers the switch or monitor settling, so a
# button meant for the FPGA can't start something on the Pi menu.
# If ARCADE_DISPLAY_MODE is set (e.g. 1280x720), the Pi's screen is also set to
# that mode with xrandr each time it connects, retrying until the kiosk's X
# display is up. (The kernel's video= boot option does not reach X here.)
# Wiring: Pi GPIO17 (header pin 11) -> resistor (5 kohm here) -> Due D8, plus a
# shared ground.
set -u
PIN="${ARCADE_MODE_GPIO:-17}"
CONNECTOR="${ARCADE_HDMI_CONNECTOR:-/sys/class/drm/card0-HDMI-A-1}"
INTERVAL="${ARCADE_HDMI_POLL:-0.1}"
GUARD_MS="${ARCADE_PI_GUARD_MS:-250}"
DISPLAY_MODE="${ARCADE_DISPLAY_MODE:-}"        # empty = leave the resolution alone
DISPLAY_OUTPUT="${ARCADE_DISPLAY_OUTPUT:-HDMI-1}"
case "${ARCADE_PI_LEVEL:-low}" in
  high) PI_DRIVE=dh; OTHER_DRIVE=dl; PI_NAME=HIGH; OTHER_NAME=LOW ;;
  *)    PI_DRIVE=dl; OTHER_DRIVE=dh; PI_NAME=LOW;  OTHER_NAME=HIGH ;;
esac

say() { echo "[hdmi-mode] $*"; }

# On exit, stop driving the pin (input, no pull), so D8 falls back to whatever
# the Due's own pin setting gives it.
trap 'pinctrl set "$PIN" ip pn; say "released GPIO$PIN"; exit 0' TERM INT

now_ms() { local t="${EPOCHREALTIME/./}"; echo $(( t / 1000 )); }
block() { pinctrl set "$PIN" op pn "$OTHER_DRIVE"; }
allow() { pinctrl set "$PIN" op pn "$PI_DRIVE"; }

# Returns 0 once the output is in DISPLAY_MODE (already, or after switching it).
set_mode() {
  local cur
  cur="$(xrandr --current 2>/dev/null)" || return 1        # X not up yet
  if grep -q "^$DISPLAY_OUTPUT connected[^(]* ${DISPLAY_MODE}+" <<<"$cur"; then return 0; fi
  xrandr --output "$DISPLAY_OUTPUT" --mode "$DISPLAY_MODE" 2>/dev/null
}

# Wait between polls with read's timeout on a pipe that never has data:
# a builtin, so no sleep process is started for each poll.
exec {nap}<> <(:)

prev=""
state=""          # blocked | waiting | allowed
since=0
mode_ok=1         # 0 = DISPLAY_MODE still to be applied for this connection
mode_next=0       # earliest time (ms) for the next attempt
mode_tries=0
while true; do
  status=unknown; read -r status < "$CONNECTOR/status" 2>/dev/null  # builtin: no process per poll
  if [ "$status" != "$prev" ]; then
    if [ "$status" = connected ]; then
      block; state=waiting; since=$(now_ms)
      [ -n "$DISPLAY_MODE" ] && { mode_ok=0; mode_next=0; mode_tries=0; }
      say "Pi on screen: keys blocked for ${GUARD_MS} ms (GPIO$PIN $OTHER_NAME)"
    else
      block; state=blocked
      say "Pi not on screen ($status): GPIO$PIN $OTHER_NAME"
    fi
    prev="$status"
  fi
  if [ "$mode_ok" = 0 ] && [ "$status" = connected ] && [ "$(now_ms)" -ge "$mode_next" ]; then
    if set_mode; then
      mode_ok=1; say "screen set to $DISPLAY_MODE on $DISPLAY_OUTPUT"
    else
      mode_tries=$(( mode_tries + 1 )); mode_next=$(( $(now_ms) + 3000 ))
      [ "$mode_tries" = 1 ] && say "can't set $DISPLAY_MODE yet (X display not ready?); retrying every 3 s"
    fi
  fi
  if [ "$state" = waiting ] && [ $(( $(now_ms) - since )) -ge "$GUARD_MS" ]; then
    allow; state=allowed
    say "Pi still on screen after ${GUARD_MS} ms: GPIO$PIN $PI_NAME, keys go to the Pi"
  fi
  read -r -t "$INTERVAL" -u "$nap" _ || true
done
