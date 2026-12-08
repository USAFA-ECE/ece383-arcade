#!/usr/bin/env bash
# Installs everything the cabinet's Pi needs beyond the repo itself. Idempotent and
# cheap when nothing is missing (a dpkg query), so it is safe to run at every
# boot and after every update. Run as root:  sudo tools/arcade-setup.sh
#
# Triggered automatically by tools/arcade-update.sh (as a low-priority transient
# systemd unit) and by pi/install.sh.
set -u
USER_NAME="${ARCADE_USER:-arcade}"
HOME_DIR="$(getent passwd "$USER_NAME" | cut -d: -f6)"
# Packages: openFPGALoader for the FPGA games, mednafen (SDL, ~11 MB) for Pi games.
PACKAGES=(git php-cli openfpgaloader mednafen xdotool)
SYSTEMS=(nes gb gba pce)                 # user ROM folders: ~/roms/<system>/

say() { echo "[arcade-setup] $*"; }
[ "$(id -u)" = 0 ] || { say "must run as root"; exit 1; }

missing=()
for p in "${PACKAGES[@]}"; do
  dpkg -s "$p" >/dev/null 2>&1 || missing+=("$p")
done

if [ ${#missing[@]} -gt 0 ]; then
  say "installing: ${missing[*]}"
  if timeout 20 getent hosts deb.debian.org >/dev/null 2>&1 || timeout 20 getent hosts archive.raspberrypi.com >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    nice -n 19 ionice -c3 apt-get install -y --no-install-recommends "${missing[@]}" \
      || { say "apt-get failed; will retry next time"; exit 1; }
  else
    say "offline; will retry next time"; exit 0
  fi
fi

# Folders where people can drop their own ROMs (picked up by the Pi Games tab).
for s in "${SYSTEMS[@]}"; do
  install -d -o "$USER_NAME" -g "$USER_NAME" "$HOME_DIR/roms/$s"
done
say "ok"
