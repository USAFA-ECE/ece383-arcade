#!/usr/bin/env bash
# Tell the Due whether the Pi is on screen. Run by pi/arcade-hdmi-mode.service.
#
# The cabinet's HDMI switch only reports the selected source as connected, so
# the Pi's HDMI hotplug status says which device is showing:
#   connected    -> Pi on screen   -> GPIO17 HIGH -> Due D8 HIGH -> keys go to the Pi
#   disconnected -> FPGA on screen -> GPIO17 LOW  -> Due D8 LOW  -> no keys to the Pi
# Wiring: Pi GPIO17 (header pin 11) -> 1 kohm -> Due D8, plus a shared ground.
set -u
PIN="${ARCADE_MODE_GPIO:-17}"
CONNECTOR="${ARCADE_HDMI_CONNECTOR:-/sys/class/drm/card0-HDMI-A-1}"
INTERVAL="${ARCADE_HDMI_POLL:-0.25}"

say() { echo "[hdmi-mode] $*"; }

# On exit, stop driving the pin (input, no pull). The Due's pull-up then reads
# HIGH, so keys go to the Pi: the same as before this service existed.
trap 'pinctrl set "$PIN" ip pn; say "released GPIO$PIN"; exit 0' TERM INT

prev=""
while true; do
  status="$(cat "$CONNECTOR/status" 2>/dev/null || echo unknown)"
  if [ "$status" != "$prev" ]; then
    case "$status" in
      connected) pinctrl set "$PIN" op pn dh; say "Pi on screen: GPIO$PIN HIGH" ;;
      *)         pinctrl set "$PIN" op pn dl; say "Pi not on screen ($status): GPIO$PIN LOW" ;;
    esac
    prev="$status"
  fi
  sleep "$INTERVAL" &
  wait $!
done
