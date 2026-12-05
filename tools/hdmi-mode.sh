#!/usr/bin/env bash
# Tell the Due whether the Pi is on screen. Run by pi/arcade-hdmi-mode.service.
#
# The cabinet's HDMI switch only reports the selected source as connected, so
# the Pi's HDMI hotplug status says which device is showing:
#   connected    -> Pi on screen   -> GPIO17 = PI_LEVEL    -> keys go to the Pi
#   disconnected -> FPGA on screen -> GPIO17 = other level -> no keys to the Pi
# The firmware on the cabinet's Due sends keys to the Pi while D8 is LOW (the
# reverse of controllers/due_interface.c), so PI_LEVEL defaults to LOW. Set
# ARCADE_PI_LEVEL=high if the Due is reflashed with the repo's firmware.
# After the Pi comes on screen, keys stay blocked for GUARD seconds (default 2)
# before reaching the Pi. This covers the switch or monitor settling, so a
# button meant for the FPGA can't start something on the Pi menu.
# Wiring: Pi GPIO17 (header pin 11) -> resistor (5 kohm here) -> Due D8, plus a
# shared ground.
set -u
PIN="${ARCADE_MODE_GPIO:-17}"
CONNECTOR="${ARCADE_HDMI_CONNECTOR:-/sys/class/drm/card0-HDMI-A-1}"
INTERVAL="${ARCADE_HDMI_POLL:-0.25}"
GUARD="${ARCADE_PI_GUARD:-2}"   # whole seconds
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

prev=""
state=""          # blocked | waiting | allowed
since=0
while true; do
  status="$(cat "$CONNECTOR/status" 2>/dev/null || echo unknown)"
  if [ "$status" != "$prev" ]; then
    if [ "$status" = connected ]; then
      block; state=waiting; since=$(now_ms)
      say "Pi on screen: keys blocked for ${GUARD}s (GPIO$PIN $OTHER_NAME)"
    else
      block; state=blocked
      say "Pi not on screen ($status): GPIO$PIN $OTHER_NAME"
    fi
    prev="$status"
  fi
  if [ "$state" = waiting ] && [ $(( $(now_ms) - since )) -ge $(( GUARD * 1000 )) ]; then
    allow; state=allowed
    say "Pi still on screen after ${GUARD}s: GPIO$PIN $PI_NAME, keys go to the Pi"
  fi
  sleep "$INTERVAL" &
  wait $!
done
