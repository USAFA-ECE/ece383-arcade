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
# Wiring: Pi GPIO17 (header pin 11) -> resistor (5 kohm here) -> Due D8, plus a
# shared ground.
set -u
PIN="${ARCADE_MODE_GPIO:-17}"
CONNECTOR="${ARCADE_HDMI_CONNECTOR:-/sys/class/drm/card0-HDMI-A-1}"
INTERVAL="${ARCADE_HDMI_POLL:-0.25}"
case "${ARCADE_PI_LEVEL:-low}" in
  high) PI_DRIVE=dh; OTHER_DRIVE=dl; PI_NAME=HIGH; OTHER_NAME=LOW ;;
  *)    PI_DRIVE=dl; OTHER_DRIVE=dh; PI_NAME=LOW;  OTHER_NAME=HIGH ;;
esac

say() { echo "[hdmi-mode] $*"; }

# On exit, stop driving the pin (input, no pull), so D8 falls back to whatever
# the Due's own pin setting gives it.
trap 'pinctrl set "$PIN" ip pn; say "released GPIO$PIN"; exit 0' TERM INT

prev=""
while true; do
  status="$(cat "$CONNECTOR/status" 2>/dev/null || echo unknown)"
  if [ "$status" != "$prev" ]; then
    case "$status" in
      connected) pinctrl set "$PIN" op pn "$PI_DRIVE"; say "Pi on screen: GPIO$PIN $PI_NAME" ;;
      *)         pinctrl set "$PIN" op pn "$OTHER_DRIVE"; say "Pi not on screen ($status): GPIO$PIN $OTHER_NAME" ;;
    esac
    prev="$status"
  fi
  sleep "$INTERVAL" &
  wait $!
done
